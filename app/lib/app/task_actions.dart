import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/clock/clock.dart';
import '../core/clock/scheduler.dart';
import '../core/rules/undo/undo_queue.dart';
import '../data/local/local_store.dart';
import '../data/remote/remote.dart';
import '../data/sync/sync_engine.dart';

/// ↶ 가 되돌릴 상태 바꾸기 하나: [now] 로 만든 것을 [was] 로. ↶ 하나가 여럿을 가질 수 있다 (일괄).
typedef _Change = ({String id, String now, String was, String? completedAt});

/// 지울 것이 열려 있는 화면에 「치던 글을 저장하고 닫으라」고 한다. 저장하지 못했으면 false: 그러면 지우지 않는다 (6A D20).
typedef DeleteCloser = Future<bool> Function(Set<String> ids);

/// 로그인한 묶음의 삭제 대기와 ↶ (spec §5.11.6·§5.11.7, 00 §8.5, 6A D1·D2). 화면 State 밖에 있어 보기를 바꿔도 남는다.
class TaskActions extends ChangeNotifier {
  TaskActions({
    required SyncEngine engine,
    required LocalStore store,
    required Clock clock,
    required Scheduler scheduler,
    required void Function(Future<void> work) track,
  }) : _engine = engine,
       _store = store,
       _track = track {
    _queue = UndoQueue(
      clock: clock,
      scheduler: scheduler,
      confirm: (batch) {
        // 첫 await 전에 동기 기록을 적어야 한다 (D21): 사이에 아무것도 기다리지 않는다.
        final work = _engine
            .confirmDelete(batch.payload! as DeletePlan)
            .then((_) => _rereadTasks());
        _track(work);
        return work;
      },
      onConfirmError: (_, _, batch) {
        // 지우지 못했다고 알렸으므로 뒤에 몰래 지우지 않는다: 할 일은 남고 다시 지울 수 있다.
        _engine.discardDelete(batch.payload! as DeletePlan);
        _fail();
      },
      onChanged: _changed,
    );
  }

  /// 확정한 뒤 할 일을 한 번 읽고 나서 대기를 푼다: 화면의 읽기 스트림이 지운 표시를 받기 전에 풀면 줄이 잠깐 다시 보인다.
  /// 읽지 못해도 확정은 끝난 것이다.
  Future<void> _rereadTasks() async {
    try {
      await _store.allRows('tasks');
    } on Object {
      // 대기를 그대로 푼다.
    }
  }

  final SyncEngine _engine;
  final LocalStore _store;
  final void Function(Future<void> work) _track;
  late final UndoQueue _queue;
  final List<DeleteCloser> _closers = [];
  bool _disposed = false;
  bool _notifying = false;

  /// 확정에 실패한 횟수. 목록 화면이 듣고 저장 오류 줄을 띄운다.
  final ValueNotifier<int> failures = ValueNotifier(0);

  /// 누른 삭제·포기를 하지 못했는데 누른 화면이 이미 닫혔다: 목록의 오류 줄로 알린다.
  void reportFailure() => _fail();

  /// ↶ 를 보일 것인가.
  bool get canUndo => !_disposed && _queue.undoTarget != null;

  /// 대기 중이거나 확정하는 중인 삭제의 행 (자손까지).
  Set<String> get hiddenIds => _queue.hiddenIds;

  /// 목록·메뉴 개수·후보에서 뺄 행 (00 §8.5, 6A D1): [tasks] 가운데 자신이나 조상이 대기·확정 중인 것. 대기 중에 당겨온 새
  /// 하위도 화면에서만 뺀다. 지우는 대상([hiddenIds])에는 넣지 않는다. 갖고 있지 않고 그때그때 센다: 삭제가 없어지면 바로 보인다.
  Set<String> hiddenAmong(Iterable<JsonRow> tasks) {
    final pending = hiddenIds;
    if (pending.isEmpty) {
      return const {};
    }
    final parents = {
      for (final row in tasks)
        row['id']! as String: row['parent_id'] as String?,
    };
    return {
      for (final id in parents.keys)
        if (_under(pending, id, (at) => parents[at])) id,
    };
  }

  static bool _under(
    Set<String> ids,
    String id,
    String? Function(String id) parentOf,
  ) {
    final seen = <String>{};
    for (String? at = id; at != null && seen.add(at); at = parentOf(at)) {
      if (ids.contains(at)) {
        return true;
      }
    }
    return false;
  }

  /// 부모를 완료해도 함께 닫지 않을 행: 대기·확정 중이거나 대기에 들려는 삭제와 그 자손 (§5.11.7: 되돌리면 흔적이 없고, 확정은
  /// 완료 상태를 바꾸지 않는다). 완료를 부르는 모든 곳이 `SyncEngine.completeTask` 에 넘긴다.
  Set<String> keptFromClosing(Iterable<JsonRow> tasks) {
    final doomed = {...hiddenIds, ..._preparing.keys};
    if (doomed.isEmpty) {
      return const {};
    }
    final parents = {
      for (final row in tasks)
        row['id']! as String: row['parent_id'] as String?,
    };
    return {
      for (final id in parents.keys)
        if (_under(doomed, id, (at) => parents[at])) id,
    };
  }

  /// [id] 나 그 조상이 대기 중이거나 대기에 들려는 삭제에 들었는가. 조상까지 보므로 대기 중에 생긴 새 하위도 든다.
  bool isPendingDelete(String id, String? Function(String id) parentOf) {
    final hidden = {...hiddenIds, ..._preparing.keys};
    return hidden.isNotEmpty && _under(hidden, id, parentOf);
  }

  /// [isPendingDelete] 를 지금의 저장소 행으로 본다 (화면의 목록을 아직 읽지 않았을 수 있는 곳: 알림).
  Future<bool> isPendingDeleteNow(String id) async {
    if (hiddenIds.isEmpty && _preparing.isEmpty) {
      return false;
    }
    final parents = {
      for (final row in await _store.allRows('tasks'))
        row['id']! as String: row['parent_id'] as String?,
    };
    return isPendingDelete(id, (at) => parents[at]);
  }

  /// 대기에 들기 전인 삭제의 ID → 그 ID 를 준비하는 삭제의 수.
  final _preparing = <String, int>{};

  void addDeleteCloser(DeleteCloser closer) => _closers.add(closer);

  void removeDeleteCloser(DeleteCloser closer) => _closers.remove(closer);

  /// [ids] 를 삭제 대기에 넣는다 (자손까지). 열린 상세를 먼저 저장하고 닫는다. 넣었으면 true.
  /// [confirmPermanent] 는 서버에 없는 할 일의 영구 삭제를 묻는다 (00 §8.3). 치던 글이 저장된 **뒤의** 값으로 판정한다.
  Future<bool> delete(
    Iterable<String> ids, {
    Future<bool> Function(PermanentDelete target)? confirmPermanent,
  }) async {
    final wanted = {...ids};
    if (_disposed ||
        wanted.every(
          (id) => hiddenIds.contains(id) || _preparing.containsKey(id),
        )) {
      return false;
    }
    // 첫 await 전에 적는다: 닫기·확인·준비를 기다리는 동안에도 다시 열지 못한다. 취소·실패면 풀린다.
    // 겹친 삭제(목록의 선택과 열린 상세)가 서로의 표시를 풀지 않게 횟수로 센다.
    for (final id in wanted) {
      _preparing.update(id, (n) => n + 1, ifAbsent: () => 1);
    }
    try {
      return await _delete(wanted, confirmPermanent);
    } finally {
      for (final id in wanted) {
        final left = _preparing[id]! - 1;
        if (left == 0) {
          _preparing.remove(id);
        } else {
          _preparing[id] = left;
        }
      }
    }
  }

  Future<bool> _delete(
    Set<String> wanted,
    Future<bool> Function(PermanentDelete target)? confirmPermanent,
  ) async {
    for (final closer in [..._closers]) {
      if (!await closer(wanted)) {
        return false;
      }
    }
    if (confirmPermanent != null) {
      for (final id in wanted) {
        final permanent = await _engine.permanentDeleteOf(id);
        if (permanent != null && !await confirmPermanent(permanent)) {
          return false;
        }
      }
    }
    // 기다리는 사이 같은 것을 또 눌러 이미 대기에 들어갔을 수 있다.
    if (_disposed || wanted.every(hiddenIds.contains)) {
      return false;
    }
    final DeletePlan? plan;
    try {
      plan = await _engine.planDelete(wanted);
    } on Object {
      _fail(); // 상세가 이미 닫혔을 수 있어 목록의 오류 줄로 알린다
      return false;
    }
    if (plan == null) {
      return false;
    }
    final accepted = _queue.delete(
      PendingDelete(
        rowIds: plan.rowIds,
        rootIds: plan.selectedIds,
        payload: plan,
      ),
    );
    if (!accepted) {
      _engine.discardDelete(plan);
    }
    return accepted;
  }

  /// 로그아웃·세션 끝 (D5): 대기 중인 묶음을 모두 대기열에 넣는다. 던지지 않는다: 못 넣은 것은 버려지고 할 일이 남는다.
  /// 첫 await 전에 확정을 모두 부르므로 바로 뒤에 [close] 해도 된다.
  Future<void> confirmAll() async {
    try {
      await _queue.confirmAll();
    } on Object {
      // [onConfirmError] 가 이미 버리고 알렸다.
    }
  }

  /// 체크 상자·알림의 완료. 닫은 ID 들 (완료하지 않았으면 빈 목록). 지우려는 할 일은 완료하지 않는다.
  Future<List<String>> complete(String id) async {
    if (await isPendingDeleteNow(id)) {
      return const [];
    }
    final closed = await _engine.completeTask(id, skip: keptFromClosing);
    if (closed.isNotEmpty) {
      _applied(AppliedKind.complete, closed, [
        (id: id, now: 'completed', was: 'open', completedAt: null),
      ]);
    }
    return closed;
  }

  /// 「계획 취소」. 열려 있지 않거나 반복 할 일이면 false.
  Future<bool> abandon(String id) async {
    final done = await _engine.changeStatus(id, from: 'open', to: 'abandoned');
    if (done) {
      _applied(
        AppliedKind.abandon,
        [id],
        [(id: id, now: 'abandoned', was: 'open', completedAt: null)],
      );
    }
    return done;
  }

  void _applied(AppliedKind kind, List<String> rowIds, List<_Change> changes) {
    if (!_disposed) {
      _queue.applied(
        AppliedChange(kind: kind, rowIds: rowIds, payload: changes),
      );
    }
  }

  /// 일괄 동작의 대상: [ids] 가운데 지금 있고 삭제를 기다리지 않는 것 (고른 순서), 그리고 모든 할 일 행.
  Future<({List<JsonRow> targets, Map<String, JsonRow> rows})> _targets(
    Iterable<String> ids,
  ) async {
    final rows = {
      for (final row in await _store.allRows('tasks'))
        row['id']! as String: row,
    };
    final targets = [
      for (final id in {...ids})
        if (rows[id] != null &&
            rows[id]!['deleted_at'] == null &&
            !isPendingDelete(id, (at) => rows[at]?['parent_id'] as String?))
          rows[id]!,
    ];
    return (targets: targets, rows: rows);
  }

  static int _depth(String id, Map<String, JsonRow> rows) {
    final seen = <String>{};
    for (
      var at = rows[id]?['parent_id'];
      at is String && seen.add(at);
      at = rows[at]?['parent_id']
    ) {}
    return seen.length;
  }

  /// 선택 모드의 「완료」·「취소 완료」 (§5.11.6, 6A D9~D11): 각각의 상태를 뒤집고 ↶ 하나로 묶는다. 할 일마다 따로 보낸다.
  /// 반복 할 일은 완료하지 않고 (6A V5) 그 수를 돌려준다. 노트는 상태가 없어 건너뛴다. 바꾸지 못한 것은 다 보낸 뒤
  /// 개수를 알린다 (결A14).
  Future<int> toggleStatus(Iterable<String> ids) async {
    final (:targets, :rows) = await _targets(ids);
    var repeating = 0;
    final completing = <String>[];
    final reopening = <JsonRow>[];
    for (final row in targets) {
      if (row['kind'] == 'note') {
        continue;
      }
      if (row['status'] != 'open') {
        reopening.add(row);
      } else if ('${row['repeat_rule'] ?? ''}'.isNotEmpty) {
        repeating++;
      } else {
        completing.add(row['id']! as String);
      }
    }
    // 하위부터: 부모가 먼저 닫으면 고른 하위에 자기 완료가 남지 않는다.
    completing.sort((a, b) => _depth(b, rows).compareTo(_depth(a, rows)));
    final bulk = _engine.beginBulk([
      for (final row in targets) row['id']! as String,
    ]);
    final changes = <_Change>[];
    var failed = 0;
    for (final id in completing) {
      try {
        final closed = await _engine.completeTask(
          id,
          skip: keptFromClosing,
          bulk: bulk,
        );
        if (closed.isNotEmpty) {
          changes.add((
            id: id,
            now: 'completed',
            was: 'open',
            completedAt: null,
          ));
        } else if ((await _store.getRow('tasks', id))?['status'] == 'open') {
          failed++;
        }
      } on Object {
        failed++;
      }
    }
    for (final row in reopening) {
      final id = row['id']! as String;
      try {
        if (await _engine.reopenTask(id, bulk: bulk)) {
          changes.add((
            id: id,
            now: 'open',
            was: row['status']! as String,
            completedAt: row['completed_at'] as String?,
          ));
        } else if ((await _store.getRow('tasks', id))?['status'] != 'open') {
          failed++; // 목록 한도
        }
      } on Object {
        failed++;
      }
    }
    await _engine.endBulk(bulk, failed: failed);
    if (changes.isNotEmpty) {
      _applied(AppliedKind.toggle, [for (final c in changes) c.id], changes);
    }
    return repeating;
  }

  /// 선택 모드의 「이동」 (§5.11.11, Q105). 한도에 닿으면 하나도 옮기지 않는다. [gone] 은 고른 뒤 창을 연 사이 보기에서
  /// 사라진 것의 수: 지워진 것과 함께 바꾸지 못한 수에 든다 (결A14).
  Future<MoveResult> move(
    Iterable<String> ids,
    String listId, {
    int gone = 0,
  }) async {
    final wanted = {...ids};
    final (:targets, rows: _) = await _targets(wanted);
    final moving = [for (final row in targets) row['id']! as String];
    final bulk = _engine.beginBulk(moving);
    try {
      return await _engine.moveTasksToList(moving, listId, bulk: bulk);
    } finally {
      await _engine.endBulk(bulk, failed: gone + wanted.length - moving.length);
    }
  }

  /// ↶: 가장 최근의 삭제·완료·포기 하나를 되돌린다. 못 되돌렸으면(삭제의 확정이 이미 시작됨, 그사이 상태가 달라짐) false.
  /// 되돌린 상태 바꾸기의 할 일 ID 는 [onRestore] 로 먼저 알린다.
  Future<bool> undo({void Function(String id)? onRestore}) async {
    try {
      return await _undo(onRestore);
    } on Object {
      _fail();
      return false;
    }
  }

  Future<bool> _undo(void Function(String id)? onRestore) async {
    final target = _queue.undo();
    switch (target) {
      case PendingDelete(:final payload):
        return _engine.discardDelete(payload! as DeletePlan);
      case AppliedChange(:final payload):
        final changes = payload! as List<_Change>;
        var restored = false;
        var failed = 0;
        // 완료한 순서의 거꾸로 (부모부터).
        for (final change in changes.reversed) {
          onRestore?.call(change.id);
          if (await _engine.changeStatus(
            change.id,
            from: change.now,
            to: change.was,
            completedAt: change.completedAt,
          )) {
            restored = true;
          } else if (changes.length > 1 &&
              (await _store.getRow('tasks', change.id))?['status'] ==
                  change.now) {
            // 상태가 그대로인데 되돌리지 못했다 (목록 한도, 닫힌 반복 할 일). 남이 바꾼 것은 그 값을 둔다.
            failed++;
          }
        }
        if (failed > 0) {
          _engine.noticeBulkFailed(failed);
        }
        return restored;
      case null:
        return false;
    }
  }

  /// 목록 화면이 안 보이게 됐다: 가장 최근 삭제를 확정한다 (§5.11.7, 결A11·A15).
  void listLeft() {
    if (!_disposed) {
      unawaited(_queue.listLeft());
    }
  }

  void listShown() {
    if (!_disposed) {
      _queue.listShown();
    }
  }

  void _fail() {
    if (!_disposed) {
      failures.value++;
    }
  }

  /// 화면을 내리는 중([listShown])에도 불리므로 알림은 한 박자 늦춘다.
  void _changed() {
    if (_notifying) {
      return;
    }
    _notifying = true;
    scheduleMicrotask(() {
      _notifying = false;
      if (!_disposed) {
        notifyListeners();
      }
    });
  }

  /// 세션이 끝났다: 예약을 지운다. 확정하지 않으므로 대기 중인 할 일은 남는다 (로그아웃의 확정은 다음 단계).
  /// 열려 있던 화면이 뒤에 듣기를 그만둘 수 있어 알림 객체 자체는 버리지 않는다.
  void close() {
    _disposed = true;
    _queue.dispose();
    _closers.clear();
  }
}
