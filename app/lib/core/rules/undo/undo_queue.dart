/// 삭제 대기 묶음과 ↶(되돌리기) — spec.md F8·F9, §5.11.6·§5.11.7 / 00 §8.5 / 6A 계약 D2·D4·D5·D6, 결A1·A2·A11·A12·A15.
///
/// 순수 Dart. 메모리에만 둔다(로컬 DB·서버에 쓰지 않는다). 시각과 예약은 [Clock]·[Scheduler] 를 받는다.
/// - 삭제 묶음은 저마다 [undoNoticeDuration] 을 가지며 그 시간이 지나면 확정한다.
/// - ↶ 는 **가장 최근의** 완료·포기·삭제 하나만 가리킨다. 누르면 사라지고, 앞의 삭제 묶음은 자기 시간이 끝나면 확정한다.
/// - 확정은 주입한 `confirm` 이 한다(로컬 확정 + 쓰기 대기열). 확정이 끝날 때까지 그 ID 는 [UndoQueue.hiddenIds] 에 남는다.
/// - 강제 종료·탭 닫기: 아무것도 부르지 않으면 대기 묶음은 사라지고 할 일은 남는다 (§5.11.7 [확인]).
library;

import 'dart:async';

import '../../clock/clock.dart';
import '../../clock/scheduler.dart';
import '../policies/policies.dart';

/// §5.11.7 [확인] 선택 삭제에서 확인 창을 띄우는 개수.
const int bulkDeleteConfirmThreshold = 50;

/// §5.11.7 [확인] 「50개 이상이면 개수를 넣은 확인 대화상자」. [selectedCount] 는 [deleteConfirmCountsSelectedOnly] 를 따른 개수다.
bool needsDeleteConfirm(int selectedCount) =>
    selectedCount >= bulkDeleteConfirmThreshold;

/// 화면 위를 덮거나 화면을 가리는 것. 어느 것이 「목록 화면이 안 보임」인지는 [listLeftSurfaces] 가 정한다.
enum ListCover {
  appHidden,
  settingsScreen,
  fullScreenDetail,
  halfSheetDetail,
  sidePanelDetail,
  popup,
  dialog,
  drawer,
  otherList,
}

/// [cover] 가 뜨면 가장 최근 삭제 묶음을 확정해야 하는가 (결A15). 참이면 [UndoQueue.listLeft] 를 한 번 부른다.
bool leavesList(ListCover cover) => listLeftSurfaces.contains(cover.name);

/// 완료·포기·뒤집기 전의 상태 하나 (되돌릴 때 `completed_at` 은 원래 값으로, 6A D11).
class StatusBefore {
  const StatusBefore({
    required this.id,
    required this.status,
    this.completedAt,
  });

  final String id;

  /// 0 미완료, 2 완료, −1 포기.
  final int status;
  final DateTime? completedAt;
}

/// ↶ 가 가리킬 수 있는 동작.
sealed class UndoAction {
  UndoAction({required Iterable<String> rowIds, this.payload})
    : rowIds = List.unmodifiable(rowIds);

  /// 이 동작이 건드린 행 (삭제면 자손까지, 6A D3).
  final List<String> rowIds;

  /// 부르는 쪽이 되돌리거나 확정할 때 쓰는 값. 규칙은 들여다보지 않는다.
  final Object? payload;
}

/// 아직 아무것도 저장하지 않은 삭제 묶음. 되돌리면 대기열에서 빠질 뿐이다 (§5.11.7 [확인]).
final class PendingDelete extends UndoAction {
  PendingDelete({
    required super.rowIds,
    Map<String, int> expectedVersions = const {},
    int? selectedCount,
    Iterable<String>? rootIds,
    super.payload,
  }) : _expectedVersions = Map.of(expectedVersions),
       rootIds = List.unmodifiable(rootIds ?? rowIds),
       selectedCount = selectedCount ?? rowIds.length;

  /// 사람이 지우려고 고른 행 (자손 제외). 안 주면 [rowIds] 전부. 같은 것을 두 번 넣었는지 보는 데 쓴다.
  final List<String> rootIds;

  final Map<String, int> _expectedVersions;

  /// 지울 때의 version (6A D6). 내 쓰기가 성공할 때만 [UndoQueue.bumpExpectedVersion] 이 올린다.
  Map<String, int> get expectedVersions => Map.unmodifiable(_expectedVersions);

  /// 사람이 고른 수 (자손 제외).
  final int selectedCount;
}

enum AppliedKind { complete, abandon, toggle, occurrenceDelete }

/// 이미 저장한 동작(완료·포기·뒤집기·반복 「이 회차만」 삭제). 되돌리기는 부르는 쪽이 원래 값을 다시 쓴다.
final class AppliedChange extends UndoAction {
  AppliedChange({
    required this.kind,
    required super.rowIds,
    List<StatusBefore> before = const [],
    super.payload,
  }) : before = List.unmodifiable(before);

  final AppliedKind kind;
  final List<StatusBefore> before;
}

class _Waiting {
  _Waiting(this.batch, this.deadline);

  final PendingDelete batch;
  final DateTime deadline;
  late final ScheduledTask task;
}

/// 세션에 하나 두는 대기열 (화면 State 밖, 6A D1).
class UndoQueue {
  UndoQueue({
    required Clock clock,
    required Scheduler scheduler,
    required FutureOr<void> Function(PendingDelete batch) confirm,
    required void Function(Object error, StackTrace stack, PendingDelete batch)
    onConfirmError,
    void Function()? onChanged,
    Duration duration = undoNoticeDuration,
  }) : _clock = clock,
       _scheduler = scheduler,
       _confirm = confirm,
       _onConfirmError = onConfirmError,
       _onChanged = onChanged,
       _duration = duration;

  final Clock _clock;
  final Scheduler _scheduler;
  final FutureOr<void> Function(PendingDelete) _confirm;
  final void Function(Object, StackTrace, PendingDelete) _onConfirmError;
  final void Function()? _onChanged;
  final Duration _duration;

  /// 만든 순서 (뒤가 최근).
  final List<_Waiting> _waiting = [];

  /// 확정 중인 묶음.
  final Map<PendingDelete, Future<void>> _confirming = {};

  UndoAction? _target;
  DateTime? _targetDeadline;
  ScheduledTask? _targetTask;

  /// 목록 화면이 보이는가. [listLeft] 로 거짓, [listShown] 으로 참.
  bool _visible = true;
  bool _disposed = false;

  /// ↶ 가 가리키는 동작. null 이면 ↶ 를 보이지 않는다.
  UndoAction? get undoTarget => _target;

  /// 아직 확정하지 않은 묶음 (오래된 것부터). [PendingDelete.expectedVersions] 는 [bumpExpectedVersion] 으로 바뀔 수
  /// 있으므로 확정하는 쪽은 **보내기 직전에** 읽는다.
  List<PendingDelete> get pending => [for (final w in _waiting) w.batch];

  /// 목록·메뉴 개수·후보에서 뺄 ID: 대기 중이거나 확정하는 중인 것 (00 §8.5 「목록 데이터를 만들 때 대기 ID 를 뺀다」).
  Set<String> get hiddenIds => {
    for (final w in _waiting) ...w.batch.rowIds,
    for (final b in _confirming.keys) ...b.rowIds,
  };

  /// 삭제를 대기열에 넣고 ↶ 가 가리키게 한다. 저장은 하지 않는다.
  ///
  /// 고른 행([PendingDelete.rootIds])이 **모두** 이미 대기·확정 중이면 받지 않고 false. 받으면 ↶ 가 뒤 묶음만 빼서
  /// 앞 묶음이 그대로 지운다 (§5.11.7 [확인] 「되돌리면 저장소에 남는 흔적이 없다」).
  /// 자식을 먼저 지우고 부모를 지우는 것은 받는다 (결A2).
  /// [dispose] 뒤(로그아웃 뒤에 늦게 끝난 동작)에도 받지 않는다. 치운 저장소에 쓰지 않고 할 일이 남는다.
  bool delete(PendingDelete batch) {
    if (_disposed) {
      return false;
    }
    _expire();
    // 지난 묶음을 확정하는 안에서 치웠을 수 있다.
    if (_disposed) {
      return false;
    }
    final hidden = hiddenIds;
    if (batch.rootIds.every(hidden.contains)) {
      return false;
    }
    final entry = _Waiting(batch, _clock.now().add(_duration));
    _waiting.add(entry);
    entry.task = _scheduler.after(_duration, () {
      if (_waiting.contains(entry)) {
        _confirmEntry(entry);
        _changed();
      }
    });
    _point(batch);
    _changed();
    return true;
  }

  /// 이미 저장한 완료·포기 등을 ↶ 가 가리키게 한다 (결A1·A2). 앞의 삭제 묶음은 자기 시간에 확정한다.
  /// [dispose] 뒤에는 아무것도 하지 않는다.
  void applied(AppliedChange change) {
    _expire();
    if (_disposed) {
      return;
    }
    _point(change);
    _targetTask = _scheduler.after(_duration, () {
      if (identical(_target, change)) {
        _clearTarget();
        _changed();
      }
    });
    _changed();
  }

  /// ↶ 를 누름. 가리키던 동작을 돌려준다. [PendingDelete] 는 대기열에서 빠졌으므로 할 일이 없고,
  /// [AppliedChange] 는 부르는 쪽이 되돌린다.
  ///
  /// §5.11.7 [확인] 「안내가 사라질 때까지 되돌릴 수 있다」: 예약이 늦어 3초가 지났어도 ↶ 가 아직 가리키면 되돌린다.
  UndoAction? undo() {
    final target = _target;
    if (target is PendingDelete) {
      final entry = _waiting.firstWhere((w) => identical(w.batch, target));
      entry.task.cancel();
      _waiting.remove(entry);
    }
    _clearTarget();
    // 시간이 지난 다른 묶음은 여기서 확정한다.
    _expire();
    if (target != null) {
      _changed();
    }
    return target;
  }

  /// 목록 화면이 안 보이게 됨: **가장 최근 묶음 하나**를 확정한다 (§5.11.7 [확인], 결A11).
  /// 다시 [listShown] 이 올 때까지의 부름은 아무것도 하지 않는다. 완료의 ↶ 는 그대로 둔다.
  Future<void> listLeft() async {
    if (!_visible) {
      return;
    }
    _visible = false;
    _expire();
    if (_waiting.isEmpty) {
      return;
    }
    final future = _confirmEntry(_waiting.last);
    _changed();
    await future.then((_) {}, onError: (Object _) {});
  }

  /// 다시 보임: 안 보이는 동안 타이머가 돌지 못해 시간이 지난 것을 바로 확정하고, 지난 ↶ 는 없앤다 (6A D4).
  void listShown() {
    _visible = true;
    _expire();
    final deadline = _targetDeadline;
    if (deadline != null && !_clock.now().isBefore(deadline)) {
      _clearTarget();
      _changed();
    }
  }

  /// 로그아웃·계정 전환 (결A12, 6A D5): 모든 묶음을 확정하고 **확정 중인 것까지** 기다린다. ↶ 는 없앤다.
  /// 기다리는 사이 새로 지운 것도 확정한 뒤에 끝난다. 하나라도 실패하면 오류로 끝난다 (나머지는 끝까지 기다린다).
  Future<void> confirmAll() async {
    Object? failure;
    StackTrace? trace;
    while (true) {
      for (final entry in List.of(_waiting)) {
        unawaited(_confirmEntry(entry));
      }
      _clearTarget();
      _changed();
      if (_confirming.isEmpty) {
        break;
      }
      try {
        await Future.wait(_confirming.values.toList());
      } catch (error, stack) {
        failure ??= error;
        trace ??= stack;
      }
    }
    if (failure != null) {
      Error.throwWithStackTrace(failure, trace!);
    }
  }

  /// 대기·확정 중에 **내 쓰기가 성공해** 서버 version 이 [from] → [to] 가 된 행 (6A D6·A17). 기대값이 [from] 인 묶음만 올린다.
  void bumpExpectedVersion(String id, {required int from, required int to}) {
    for (final batch in [...pending, ..._confirming.keys]) {
      if (batch._expectedVersions[id] == from) {
        batch._expectedVersions[id] = to;
      }
    }
  }

  /// 예약만 지운다. 확정하지 않는다. 뒤에 확정이 끝나도 화면에 알리지 않는다(실패는 알린다).
  void dispose() {
    _disposed = true;
    for (final w in _waiting) {
      w.task.cancel();
    }
    _waiting.clear();
    _clearTarget();
  }

  void _point(UndoAction action) {
    _targetTask?.cancel();
    _targetTask = null;
    _target = action;
    _targetDeadline = _clock.now().add(_duration);
  }

  void _clearTarget() {
    _targetTask?.cancel();
    _targetTask = null;
    _target = null;
    _targetDeadline = null;
  }

  /// 예약이 아직 돌지 않았어도 시간이 지난 삭제 묶음을 확정한다. 그 묶음을 가리키던 ↶ 도 사라진다.
  void _expire() {
    final now = _clock.now();
    var changed = false;
    for (final entry in List.of(_waiting)) {
      if (!now.isBefore(entry.deadline)) {
        _confirmEntry(entry);
        changed = true;
      }
    }
    if (changed) {
      _changed();
    }
  }

  Future<void> _confirmEntry(_Waiting entry) {
    final batch = entry.batch;
    entry.task.cancel();
    // `confirm` 이 바로 [listShown] 등을 부르면, 훑던 쪽이 이미 확정한 묶음을 다시 넘긴다.
    if (!_waiting.remove(entry)) {
      return _confirming[batch] ?? Future<void>.value();
    }
    if (identical(_target, batch)) {
      _clearTarget();
    }
    // confirm 을 부르기 전에 「확정 중」에 넣어, 그 안에서 목록을 다시 그려도 행이 보이지 않게 한다.
    final done = Completer<void>();
    final future = done.future;
    _confirming[batch] = future;
    future.then(
      (_) {
        _confirming.remove(batch);
        _changed();
      },
      onError: (Object error, StackTrace stack) {
        _confirming.remove(batch);
        _changed();
        _onConfirmError(error, stack, batch);
      },
    );
    done.complete(Future<void>.sync(() => _confirm(batch)));
    return future;
  }

  void _changed() {
    if (!_disposed) {
      _onChanged?.call();
    }
  }
}
