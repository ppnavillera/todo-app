import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:timezone/timezone.dart' as tz;

import '../../core/clock/clock.dart';
import '../../core/clock/scheduler.dart';
import '../../core/errors/error_codes.dart';
import '../../core/rules/list_rules/attachment_lines.dart';
import '../../core/rules/list_rules/attachment_mime.dart';
import '../../core/rules/list_rules/attachment_rules.dart';
import '../../core/rules/list_rules/checklist_progress.dart';
import '../../core/rules/list_rules/checklist_split.dart';
import '../../core/rules/list_rules/checklist_uncheck.dart';
import '../../core/rules/list_rules/complete_children.dart';
import '../../core/rules/list_rules/custom_order.dart';
import '../../core/rules/list_rules/limits.dart';
import '../../core/rules/list_rules/move_target.dart';
import '../../core/rules/list_rules/new_task_inherit.dart';
import '../../core/rules/list_rules/order_after.dart';
import '../../core/rules/list_rules/parent_candidates.dart';
import '../../core/rules/list_rules/pin_targets.dart';
import '../../core/rules/list_rules/tag_name.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/schedule/schedule_draft.dart';
import '../../core/rules/undo/delete_tree.dart';
import '../../platform/files/file_picker_port.dart';
import '../../platform/links/link_opener_port.dart';
import '../local/local_store.dart';
import '../local/table_keys.dart';
import '../remote/error_mapping.dart';
import '../remote/remote.dart';
import '../remote/rpc_calls.dart';
import '../schedule/schedule_columns.dart';
import '../schedule/schedule_save.dart';
import 'conflict.dart';
import 'delete_journal.dart';
import 'guarded_remote.dart';
import 'id_generator.dart';
import 'run_presence.dart';
import 'send_lock.dart';
import 'sync_notice.dart';
import 'timestamps.dart';
import 'typed_journal.dart' show JournalStorage;
import 'write_errors.dart';

part 'sync_engine_attachment.dart';
part 'sync_engine_create.dart';
part 'sync_engine_delete.dart';
part 'sync_engine_detail.dart';
part 'sync_engine_cleanup.dart';
part 'sync_engine_kept.dart';
part 'sync_engine_plan.dart';
part 'sync_engine_reject.dart';
part 'sync_engine_retarget.dart';
part 'sync_engine_schedule.dart';
part 'sync_engine_store.dart';

/// 만료된 접근 토큰(401)을 받았을 때 세션을 갱신한다 (00 §6 「Supabase 세션, SDK 가 저장·자동 갱신」).
/// 갱신에 성공하면 true.
abstract interface class SessionRefresher {
  Future<bool> refreshSession();
}

/// 당겨오기를 [pullStaleRetryMax] 번 다시 해도 읽는 동안 다른 당겨오기가 먼저 반영해, 아무것도 반영하지 않고 그만뒀다 (00 §8.2, Q150).
/// 이름은 주기 작업의 `end error` 표지에 그대로 나온다.
class StalePullException implements Exception {
  const StalePullException();
}

/// 동기화 엔진 (00 §8, B-flutter §4.3): 로컬 DB 우선 쓰기 + 쓰기 대기열 + 변경분 당겨오기 + 실시간 신호.
///
/// 원격·로컬 저장소·시계·예약 실행기를 모두 받는다. `DateTime.now()`·`Timer`·`Future.delayed` 를 직접 쓰지 않는다
/// (CLAUDE.md §3), 그래서 가짜 원격·가짜 시계로 실제로 기다리지 않고 돌릴 수 있다.
class SyncEngine {
  SyncEngine({
    required this.userId,
    required Remote remote,
    required LocalStore store,
    required Clock clock,
    required Scheduler scheduler,
    required SessionRefresher sessions,
    required IdGenerator newId,
    SendLock? sendLock,
    RunPresence? runs,
    Future<bool> Function()? isOnline,
    JournalStorage? deleteStorage,
  }) : _deleteJournal = deleteStorage == null
           ? null
           : DeleteJournal(deleteStorage, userId),
       _remote = GuardedRemote(
         remote,
         scheduler: scheduler,
         timeout: const Duration(milliseconds: remoteRequestTimeoutMs),
       ),
       _store = store,
       _clock = clock,
       _scheduler = scheduler,
       _sessions = sessions,
       _newId = newId,
       _lock = sendLock ?? const AlwaysSendLock(),
       _runs = runs ?? OwnRunOnly(secureUuidGenerator()()),
       _isOnline = isOnline,
       _permission = !(sendLock?.isCoordinated ?? false);

  final String userId;

  /// 받은 원격을 [GuardedRemote] 로 감싼 것: 요청마다 시간 제한(`remoteRequestTimeoutMs`)과 복구 때 끊기가 걸린다 (Q74).
  final Remote _remote;
  final LocalStore _store;
  final Clock _clock;
  final Scheduler _scheduler;
  final SessionRefresher _sessions;
  final IdGenerator _newId;
  final SendLock _lock;

  /// 자동 저장을 친 실행이 켜져 있는가 (00 §8.3 예외, Q179).
  final RunPresence _runs;

  /// 지금 인터넷에 연결돼 있는가 (첨부는 온라인에서만, Q122 (1)). 없으면 늘 연결된 것으로 본다 (서버 요청이 실패로 알린다).
  final Future<bool> Function()? _isOnline;

  /// 첨부 올리는 중 표지·서명 주소 보관 (메모리, 4B-3).
  final _AttachmentState _attachmentState = _AttachmentState();

  /// 아직 확정하지 않은 삭제. 내 쓰기가 올린 version 을 함께 받는다 (`_bumpLaterTrash`).
  final List<DeletePlan> _heldDeletes = [];

  /// 삭제 확정의 동기 기록 (6A D21). 저장소가 없는 곳(안드로이드)은 null.
  final DeleteJournal? _deleteJournal;

  /// 이 실행에서 내가 지운 할 일 ([_deletedByMe]). 삭제 충돌·거절로 살아 있는 서버 행이 들어오면 뺀다.
  final Set<String> _deletedHere = {};

  /// 당겨와 처음 본 체크 항목 가운데 아직 [SyncEngineDetail._holdHiddenItems] 가 보지 않은 것 (Q220).
  final Set<String> _newItems = {};

  /// 이 기기가 체크리스트로 보던 할 일 가운데 남 때문에 글 모드·노트가 된 것 ([SyncEngineStore._noteSwitchedAway]).
  /// [SyncEngineDetail._holdHiddenItems] 가 그 살아 있는 항목을 [_newItems] 에 옮긴다.
  final Set<String> _switchedAway = {};

  /// 이 실행에서 내가 더했거나 넣기를 보낸 체크 항목. [_switchedAway] 의 항목 가운데 이것과 아직 보내지 않은 넣기만 알린다:
  /// 남이 모드를 바꾸기 전부터 여러 기기가 알던 항목은 「더한 기기」만 알면 된다. 다시 켜도 끊긴 채 더한 것은 보내기가 적는다.
  final Set<String> _addedItems = {};

  final StreamController<SyncNotice> _notices =
      StreamController<SyncNotice>.broadcast();
  final StreamController<bool> _permissionChanges =
      StreamController<bool>.broadcast();

  /// 화면에 알릴 안내 (「다른 기기에서 바뀜」·「저장 못 함」).
  Stream<SyncNotice> get notices => _notices.stream;

  /// 일괄 동작 하나의 묶음 표시를 담는 `payload` 키 (결A14).
  static const _bulkKey = '_bulk';

  /// 실패 개수를 아직 알리지 않은 일괄 묶음. 메모리에만 둔다: 다 보내기 전에 앱을 끄면 개수 안내는 없고 할 일마다의 안내만 남는다.
  final Map<String, _Bulk> _bulks = {};
  int _bulkCount = 0;

  /// 일괄 동작을 시작한다. 그 동작의 쓰기마다 돌려준 값을 `bulk` 로 넘기고, 다 넣은 뒤 [endBulk] 를 부른다.
  /// 실패 개수는 [targets](고른 할 일) 가운데서만 센다.
  String beginBulk(Iterable<String> targets) {
    final id = '${_newId()}|${_bulkCount++}';
    _bulks[id] = _Bulk({...targets});
    return id;
  }

  /// 다 넣었다. [failed] 는 넣지 못한 것의 수.
  Future<void> endBulk(String bulk, {int failed = 0}) async {
    final group = _bulks[bulk];
    if (group == null) {
      return;
    }
    group.open = false;
    group.local = failed;
    await _settleBulks();
  }

  /// 일괄 되돌리기에서 되돌리지 못한 수를 알린다.
  void noticeBulkFailed(int count) {
    if (!_notices.isClosed) {
      _notices.add(SyncNotice(SyncNoticeKind.bulkFailed, count: count));
    }
  }

  void _missBulk(QueueEntry entry) {
    final group = _bulks[entry.payload[_bulkKey]];
    if (group != null) {
      group.missed.addAll(entry.rowIds);
    }
  }

  /// 다 보낸 묶음에 실패가 있으면 개수를 한 번 알린다. 할 일마다의 안내를 덮도록 뒤에 낸다.
  Future<void> _settleBulks() async {
    if (_disposed || !_bulks.values.any((group) => !group.open)) {
      return;
    }
    final waiting = {
      for (final entry in await _store.queueEntries())
        if (entry.isPending) entry.payload[_bulkKey],
    };
    for (final id in [..._bulks.keys]) {
      final group = _bulks[id];
      if (group == null || group.open || waiting.contains(id)) {
        continue;
      }
      _bulks.remove(id);
      final count =
          group.missed.intersection(group.targets).length + group.local;
      if (count > 0 && !_notices.isClosed) {
        _notices.add(SyncNotice(SyncNoticeKind.bulkFailed, count: count));
      }
    }
  }

  /// 이 엔진이 대기열을 서버로 보낼 권한을 가졌는가 (Q33). 조율하지 않는 잠금이면 늘 true.
  bool get hasSendPermission => _permission;

  /// 보내기 권한이 바뀔 때의 새 값.
  Stream<bool> get sendPermissionChanges => _permissionChanges.stream;

  /// 가장 최근 변경분 당겨오기가 실패했는가 (Q79: 첫 당겨오기 실패 안내와 「다시 시도」). 다음 당겨오기가 성공하면 false.
  bool get pullFailed => _pullFailed;

  /// [pullFailed] 가 바뀔 때의 새 값.
  Stream<bool> get pullFailedChanges => _pullFailedChanges.stream;

  final StreamController<bool> _pullFailedChanges =
      StreamController<bool>.broadcast();
  bool _pullFailed = false;

  void _setPullFailed(bool value) {
    if (_pullFailed == value) {
      return;
    }
    _pullFailed = value;
    if (!_pullFailedChanges.isClosed) {
      _pullFailedChanges.add(value);
    }
  }

  /// 보내기 잠금이 탭 사이를 조율하는가 (화면의 「담당 탭/대기 탭」 표시 여부).
  bool get sendLockIsCoordinated => _lock.isCoordinated;

  bool _permission;
  StreamSubscription<void>? _queueWatch;
  ScheduledTask? _lockCheck;

  void _notice(
    SyncNoticeKind kind, {
    String? table,
    String? rowId,
    String? code,
  }) {
    if (!_notices.isClosed) {
      _notices.add(SyncNotice(kind, table: table, rowId: rowId, code: code));
    }
  }

  void _setPermission(bool value) {
    if (_permission == value) {
      return;
    }
    _permission = value;
    if (!_permissionChanges.isClosed) {
      _permissionChanges.add(value);
    }
  }

  bool _foreground = false;

  /// [setForeground] 로 마지막에 받은 값. [start] 전에 받은 「뒤」를 시작이 덮지 않는다.
  bool? _reportedForeground;
  bool _disposed = false;

  /// [stopSync] 를 불렀다.
  bool _stopped = false;
  SignalSubscription? _subscription;
  ScheduledTask? _collectTask;
  ScheduledTask? _retryTask;

  /// 건너뛴 쓰기를 다시 보내 볼 예약. 새 쓰기를 막지 않도록 [_retryTask] 와 따로 둔다 (3C 3.2).
  ScheduledTask? _skipTask;

  /// 열린 상세가 등록하는 「저장 전 입력 내보내기」. 빈 새 행의 거절을 판정하기 전에 부른다 (3C 4.1).
  /// 받은 할 일이 자기 것이면 치던 제목·본문을 저장하고, 아직 더하지 않은 글이 있으면 true.
  final Set<Future<bool> Function(String taskId)> _inputFlushers = {};

  void addInputFlusher(Future<bool> Function(String taskId) flusher) =>
      _inputFlushers.add(flusher);

  void removeInputFlusher(Future<bool> Function(String taskId) flusher) =>
      _inputFlushers.remove(flusher);

  Future<void>? _pulling;
  bool _pullAgain = false;

  /// 앞 실행의 삭제를 다시 넣는 중([SyncEngineDelete.replayDeletes]): 그 삭제보다 먼저 보내거나 당겨오지 않는다.
  bool _replaying = false;

  final Completer<bool> _firstPull = Completer<bool>();

  /// 이 엔진의 당겨오기가 처음 성공했을 때 true, 성공하기 전에 닫히면 false. 당겨오기를 새로 시작하지 않는다.
  Future<bool> get firstPulled => _firstPull.future;

  /// 지금 돌고 있는 당겨오기가 끝날 때. 없으면 바로. 당겨오기를 새로 시작하지 않는다.
  Future<void> get runningPull => _pulling ?? Future<void>.value();

  void _settleFirstPull(bool pulled) {
    if (!_firstPull.isCompleted) {
      _firstPull.complete(pulled);
    }
  }

  /// 당겨오는 중에 네트워크 복구 신호가 왔다: 지금 당겨오기가 (끊겨서) 실패해도 재시도 시간을 기다리지 않고 바로 다시 당겨온다 (Q74).
  bool _pullForceAgain = false;
  Future<void>? _flushing;
  bool _flushAgain = false;
  bool _forceAgain = false;

  // ── 시작·생명주기 ─────────────────────────────────────────────────

  /// 앱 시작 (로그인된 상태로 열림): 구독하고 한 번 당겨오며, 지난 실행에서 남은 대기열을 다시 보낸다.
  void start() {
    _foreground = _reportedForeground ?? true;
    _startSending();
    if (_foreground) {
      _subscribe();
      unawaited(pull()); // 뒤에 있으면 앞으로 올 때 당겨온다 ([setForeground])
    }
    unawaited(flush(force: true));
  }

  /// 보내기 권한을 얻는다. 조율하지 않는 잠금은 바로 권한이 있다(동기). 탭 사이를 조율하는 잠금은 DB 가 열려 영속 여부가
  /// 확정된 뒤에 요청한다 — 메모리 DB 모드는 대기열이 탭마다 따로라 잠금을 걸지 않는다 (Q63 (4)).
  void _startSending() {
    if (!_lock.isCoordinated) {
      _setPermission(true);
      return;
    }
    unawaited(_requestLock());
  }

  Future<void> _requestLock() async {
    try {
      await _store.ensureOpen();
    } on Object {
      // 열기 실패는 아래 읽기에서 드러난다. 잠금 없이 계속한다.
    }
    if (_disposed || _stopped) {
      return;
    }
    if (!_store.isPersistent) {
      _setPermission(true);
      unawaited(flush(force: true));
      return;
    }
    _queueWatch = _store.watchQueue().listen((_) {
      if (_permission) {
        unawaited(flush());
      }
    });
    _lock.acquire(
      onGranted: () {
        if (_disposed) {
          return;
        }
        if (_stopped) {
          unawaited(_lock.release()); // 멈춘 뒤에 차례가 왔다
          return;
        }
        _setPermission(true);
        unawaited(flush(force: true));
        unawaited(pull());
        _armLockCheck();
      },
      onRevoked: () {
        _setPermission(false);
        _lockCheck?.cancel();
        _lockCheck = null;
      },
    );
  }

  /// 탭 사이 변화 알림이 닿지 않는 경우에도 재시도 간격 안에 보내도록 권한이 있으면 주기적으로 한 번 확인한다 (Q63 (5)).
  void _armLockCheck() {
    _lockCheck?.cancel();
    if (_disposed) {
      return;
    }
    _lockCheck = _scheduler.after(
      const Duration(milliseconds: syncRetryIntervalMs),
      () {
        _lockCheck = null;
        if (_permission && !_disposed) {
          unawaited(flush());
        }
        _armLockCheck();
      },
    );
  }

  /// 앞에 보이는지 바꾼다 (웹: 탭이 보이는 동안만, 안드로이드: 앱이 앞에 있는 동안만, 00 §8.1).
  /// 숨겨지면 구독을 해제하고, 다시 보이면 (재)구독하며 당겨온다.
  /// Flutter 생명주기 → 이 값의 변환은 `sync_lifecycle.dart` (`hidden`·`paused`·`detached` 만 숨김, `inactive` 는 유지).
  void setForeground(bool foreground) {
    _reportedForeground = foreground;
    if (_foreground == foreground) {
      return;
    }
    _foreground = foreground;
    if (foreground) {
      _subscribe();
      unawaited(pull());
      unawaited(flush(force: true));
    } else {
      _collectTask?.cancel();
      _collectTask = null;
      unawaited(_unsubscribe());
    }
  }

  /// 받은편지함 화면에 들어왔다 (00 §8.1 당겨오는 때 「화면 진입」).
  void screenEntered() => unawaited(pull());

  /// 네트워크가 복구됐거나(연결 없음 → 연결됨) 연결된 채 연결 종류가 바뀌었다(mobile → wifi, Q75) (00 §8.1 당겨오는 때). 대기열도 다시 보낸다.
  ///
  /// 끊기기 전에 열어 둔 연결로 나간 요청은 복구 뒤에도 끝나지 않고 걸려 있을 수 있다(안드로이드에서 기기 주소가 바뀜). 그래서 먼저
  /// 진행 중인 요청을 끊고 HTTP 연결 묶음을 새로 만든다(옛 연결은 다시 쓰지 않는다). 끊긴 요청의 항목은 대기열에 그대로 있으므로
  /// 대기열은 처음 항목부터 순서대로 다시 나간다 (Q74). 끊긴 요청이 서버에 닿았으면 다시 보낸 요청의 충돌은 충돌 처리가 가른다.
  void networkRecovered() {
    if (_pulling != null) {
      _pullForceAgain = true;
    }
    _remote.resetConnections();
    unawaited(
      flush(force: true),
    ); // 보내는 중이면 _forceAgain: 끊겨 일시 오류로 멈춰도 바로 한 번 더 보낸다
    unawaited(pull());
  }

  /// 세션이 끝났다(로그아웃·끊김·계정 전환): 더는 보내거나 당겨오지 않는다. 로컬 DB 에 쓰는 것은 [dispose] 까지 된다.
  /// 보내기 잠금은 [dispose] 를 기다리지 않고 놓는다: 숨은 웹 탭은 다시 그려질 때까지 [dispose] 가 오지 않아, 쥐고 있으면 다른
  /// 탭이 보내지 못한다 (Q33).
  void stopSync() {
    _stopped = true;
    _collectTask?.cancel();
    _retryTask?.cancel();
    _skipTask?.cancel();
    _lockCheck?.cancel();
    _lockCheck = null;
    unawaited(_unsubscribe());
    _remote.close(); // 걸린 요청을 끊는다
    unawaited(_releaseAfterSending());
  }

  /// 보내던 요청이 끝난 뒤에 놓는다: 다음 탭이 같은 항목을 겹쳐 보내지 않게.
  Future<void> _releaseAfterSending() async {
    try {
      await _flushing;
    } on Object {
      // 보내다 만 항목은 대기열에 남는다.
    }
    await _lock.release();
  }

  void dispose() {
    _disposed = true;
    _settleFirstPull(false);
    _collectTask?.cancel();
    _retryTask?.cancel();
    _skipTask?.cancel();
    _lockCheck?.cancel();
    unawaited(_queueWatch?.cancel());
    unawaited(_lock.release());
    unawaited(_unsubscribe());
    _remote.close(); // 걸린 요청을 끊고 연결 묶음을 닫는다
    unawaited(_notices.close());
    unawaited(_permissionChanges.close());
    unawaited(_pullFailedChanges.close());
    _attachmentState.dispose();
  }

  /// 진행 중인 당겨오기·전송이 모두 끝날 때까지 기다린다 (테스트용).
  Future<void> idle() async {
    while (_pulling != null || _flushing != null) {
      await Future.wait([?_pulling, ?_flushing]);
    }
  }

  // ── 실시간 신호 (00 §8.1) ─────────────────────────────────────────

  void _subscribe() {
    if (_subscription != null || !_foreground || _disposed || _stopped) {
      return;
    }
    _subscription = _remote.subscribeSignals(
      onSignal: _onSignal,
      onConnected: _onConnected,
      onReady: _onReady,
    );
  }

  Future<void> _unsubscribe() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  /// 신호의 내용은 읽지 않는다. 첫 신호부터 [signalCollectMs] 동안 모아 당겨오기를 한 번 한다.
  /// 당겨오는 도중 온 신호는 끝난 뒤 한 번 더 당겨오게 표시만 한다.
  void _onSignal() {
    if (_disposed) {
      return;
    }
    if (_pulling != null) {
      _pullAgain = true;
      return;
    }
    if (_collectTask?.isActive ?? false) {
      return;
    }
    _collectTask = _scheduler.after(
      const Duration(milliseconds: signalCollectMs),
      () {
        _collectTask = null;
        unawaited(pull());
      },
    );
  }

  /// 구독이 (재)연결됐다: 끊긴 동안의 신호를 놓쳤을 수 있어 당겨온다 (Q31 (1)).
  void _onConnected() => unawaited(pull());

  /// 서버가 postgres 변경 구독을 확인했다: 가입 응답 뒤 이 확인 전에 커밋된 변경은 신호가 오지 않으므로 한 번 더 당겨온다
  /// (00 §8.1 구독 신호, 3B 검수 1회차). 당겨오는 중이면 [pull] 이 그 뒤에 한 번 더 하므로 다시 읽기는 늘 이 확인 뒤에 시작한다.
  void _onReady() {
    if (_disposed) {
      return;
    }
    unawaited(pull());
  }

  // ── 쓰기 (로컬 먼저, 00 §8.1) ─────────────────────────────────────

  /// 쓰기 직후 보낸다. 메모리 DB 모드는 온라인 우선처럼 재시도 대기 없이 곧바로 보낸다 (B-flutter §4.3, Q62).
  void _afterWrite() => unawaited(flush(force: !_store.isPersistent));

  /// 목록에 할 일을 만든다. 한 번의 로컬 트랜잭션으로 행과 대기열 `insert_task` 1건을 넣고
  /// 서버를 기다리지 않는다. [listId] 를 주지 않으면 받은편지함에 넣고, 받은편지함 행이 로컬에 아직 없으면 만들지 않고 null.
  /// [id] 를 주면 그 ID 로 만든다([newTaskId]).
  /// [atTop] 이면 그 목록 보이는 줄들의 순서 값(`sort_orders` 의 `list:{id}` 값이 있으면 그것, 없으면 `tasks.sort_order`)의 최솟값보다 작은 값을
  /// `tasks.sort_order` 로 함께 넣는다 — 새 할 일은 목록 맨 위 (`custom_order.dart` 의 `newTaskOrderAtTop`, Q83 4·D-20). 같은 로컬 트랜잭션에서 읽어
  /// 바로 앞에 넣은 할 일도 센다. 끄면 서버 기본값(0)이다.
  ///
  /// 4B-2 에서 더한 인자: [sortOrder] 는 정렬 값을 직접 정한다([atTop] 보다 먼저, 「저장 후 새로 만들기」의 이전 할 일 바로 뒤), [kind] 는 `text`·`checklist`·`note`,
  /// [parentId] 는 하위 할 일의 부모, [tags]·[startLocal]·[isAllDay]·[timeZone] 은 빠른 추가의 초기값.
  /// [schedule] 은 날짜 화면에서 고른 일정 열(`newScheduleColumns`)이고 [startLocal]·[isAllDay]·[timeZone] 대신 쓴다.
  /// [revertOnReject] 가 참이면 서버가 이 넣기를 영구히 거절할 때(T4·T5: `DEPTH_EXCEEDED`·`LIMIT_EXCEEDED`) 대기열 항목을 지우고 로컬 행도 지운 뒤
  /// 거절 코드를 실은 안내를 낸다 (새 상세를 열 때 만든 행, Q125). 표시는 메모리에만 있어 앱을 다시 켜면 이 행은 기존 규칙(항목을 실패로 표시)을 따른다.
  Future<String?> createTask(
    String title, {
    String? id,
    String? listId,
    bool atTop = false,
    double? sortOrder,
    String? kind,
    String? parentId,
    List<String> tags = const [],
    String? startLocal,
    bool? isAllDay,
    String? timeZone,
    Map<String, Object?> schedule = const {},
    bool revertOnReject = false,
  }) async {
    final targetListId = listId ?? (await _store.inboxList())?.id;
    if (targetListId == null) {
      return null;
    }
    final taskId = id ?? _newId();
    final now = _nowText();
    await _store.transaction(() async {
      final order =
          sortOrder ?? (atTop ? await _topSortOrder(targetListId) : null);
      final extra = <String, Object?>{
        'sort_order': ?order,
        'kind': ?kind,
        'parent_id': ?parentId,
        if (tags.isNotEmpty) 'tags': tags,
        'start_local': ?startLocal,
        'is_all_day': ?isAllDay,
        'time_zone': ?timeZone,
        ...schedule,
      };
      await _store.putRow('tasks', {
        'id': taskId,
        'user_id': userId,
        'created_at': now,
        'updated_at': now,
        'changed_at': now,
        'version': 1,
        'list_id': targetListId,
        'title': title,
        'status': 'open',
        'deleted_at': null,
        ...extra,
      });
      // 서버로 보내는 내용: ID 는 클라이언트가 만든 것, user_id 는 보내지 않는다 (서버 기본값 = 로그인 사용자).
      await _store.enqueue(
        kind: queueInsertTask,
        rowIds: [taskId],
        payload: {
          'id': taskId,
          'list_id': targetListId,
          'title': title,
          'status': 'open',
          ...extra,
        },
      );
    });
    if (revertOnReject) {
      _revertOnRejectInserts.add(taskId);
    }
    _afterWrite();
    return taskId;
  }

  /// [createTask] 의 `id` 로 넘길 새 ID. 만들기 전에 어디에 적어 둘 때 쓴다.
  String newTaskId() => _newId();

  /// 서버 거절 때 로컬 행을 되돌릴 넣기들 (메모리에만 있다, [createTask] 의 `revertOnReject`).
  final Set<String> _revertOnRejectInserts = {};

  /// 그 목록 맨 위에 넣을 순서 값 (열린 미완료·지워지지 않은 할 일만 센다, 사용자 지정 순서 값 합치기 §4.10).
  Future<double> _topSortOrder(String listId) async {
    final overrides = <String, double>{};
    for (final row in await _store.allRows('sort_orders')) {
      if (row['view_key'] == listViewKey(listId) && row['task_id'] is String) {
        overrides[row['task_id']! as String] =
            (row['sort_order'] as num?)?.toDouble() ?? 0;
      }
    }
    final existing = <double>[];
    for (final row in await _store.allRows('tasks')) {
      if (row['list_id'] == listId &&
          row['status'] == 'open' &&
          row['deleted_at'] == null) {
        existing.add(
          effectiveOrder(
            row['id']! as String,
            (row['sort_order'] as num?)?.toDouble() ?? 0,
            overrides,
          ),
        );
      }
    }
    return newTaskOrderAtTop(existing);
  }

  /// 바로 삭제 (**1T 임시 단추**가 부른다. spec §5.11.7 의 ↶ 대기는 화면을 이을 때 [SyncEngineDelete.planDelete] 를 쓴다).
  /// 준비와 확정을 한 번에 한다: 자손까지 R4 하나 (6A D3).
  ///
  /// **중복 방지 (Q33 (1))**: 이미 `deleted_at` 이 켜졌거나 보류 중인 `trash_tasks` 에 든 행은 다시 넣지 않는다.
  Future<void> deleteTask(String id) async {
    final plan = await _planDelete([id], stored: false);
    if (plan != null) {
      await confirmDelete(plan);
    }
  }

  /// 빈 할 일 정리 (ITEM-142, spec §5.2 · R6 `p_empty_task_only`): 제목·본문이 모두 비고 바뀐 것이 없는 새 할 일을 **휴지통을 거치지 않고**
  /// 영구 삭제한다. 로컬 행은 바로 지우고(체크리스트 항목·태그 연결 등 딸린 행은 만들지 않았으므로 없다) 대기열에 R6 호출을 넣는다.
  /// 서버가 거절하면(영구 오류) 로컬을 서버 행으로 되돌린다 (`_revert`). 이미 서버에 없으면(`NOT_FOUND`) 끝난 것으로 본다.
  /// 판정(비었는가)은 호출하는 쪽이 `shouldPurgeEmptyTask` 로 한다. 4B-1 에는 부르는 화면이 없다 (연결은 4B-2).
  Future<void> purgeEmptyTask(String id) async {
    if ((await _unsavedTaskIds()).contains(id)) {
      await _deleteKept(id);
      return;
    }
    final row = await _store.getRow('tasks', id);
    if (row == null) {
      return;
    }
    await applyRpc(
      Rpc.purgeTasks(taskIds: [id], emptyTaskOnly: true),
      targetTable: 'tasks',
      targetId: id,
      effect: LocalEffect(deletes: [(table: 'tasks', id: id)]),
    );
  }

  /// 할 일 수정 (ITEM-104·105): 한 트랜잭션으로 행을 바꾸고(version 은 올리지 않는다, 서버가 올림) 대기열에 `update_row`
  /// (`base` = 바꾸기 전 값, 기대 version = 로컬 version)를 넣고 바로 보낸다. 같은 값으로 고치면 아무것도 안 넣는다.
  /// [autosave] 이면 충돌 때 제목·본문은 내 값을 다시 적용한다 (00 §8.3 예외, 안내 없음).
  /// 화면에서 부르는 곳은 3B 의 수정 UI 이다.
  Future<void> updateTask(
    String id,
    Map<String, Object?> changes, {
    bool autosave = false,
    Map<String, Object?>? seen,
  }) => updateRow('tasks', id, changes, autosave: autosave, seen: seen);

  /// 하위 할 일 접기·펼치기 (ITEM-138): `tasks.is_collapsed` 만 바꾼다. 서버 T1 이 이 열만 바뀐 쓰기에는 `updated_at` 을 그대로 둔다 (00 §3).
  Future<void> setTaskCollapsed(String id, {required bool collapsed}) =>
      updateRow('tasks', id, {'is_collapsed': collapsed});

  /// 일반 목록(기본함 포함)의 정렬·그룹·방향 저장 (ITEM-136, K1): `lists.group_by`·`sort_by`·`sort_dir` 만 바꾼다.
  /// 값은 `sort_choices.dart` 의 저장 문자열(N4)이다. 같은 값이면 아무것도 보내지 않는다.
  Future<void> setListViewSettings(
    String listId, {
    required String groupBy,
    required String sortBy,
    required String sortDir,
  }) => updateRow('lists', listId, {
    'group_by': groupBy,
    'sort_by': sortBy,
    'sort_dir': sortDir,
  });

  /// 일반 목록이 아닌 보기의 정렬·그룹·방향 저장 (K1 (가)): `user_settings.data.listView.views.{viewKey}` 를 바꾼다.
  /// `data` 는 한 열이라 로컬 `data` 전체를 읽어 그 보기 항목만 바꾼 값을 보낸다. 다른 기기가 같은 때에 `data` 를 바꿨으면
  /// 기존 충돌 규칙(U1~U3)을 따른다.
  Future<void> setViewSettings(
    String viewKey, {
    required String groupBy,
    required String sortBy,
    required String sortDir,
  }) => _changeUserSettingsData((data) {
    final listView = _asMap(data['listView']);
    final views = _asMap(listView['views']);
    views[viewKey] = {'groupBy': groupBy, 'sortBy': sortBy, 'sortDir': sortDir};
    listView['views'] = views;
    data['listView'] = listView;
  });

  /// ⋮ 「완료된 할일 숨기기」·「완료된 할일 보이기」 (Q87): `user_settings.data.showCompleted` 를 바꾼다. 모든 목록이 같은 설정을 쓴다.
  Future<void> setShowCompleted({required bool show}) =>
      _changeUserSettingsData((data) => data['showCompleted'] = show);

  /// 빠른 지정 팝업의 모드 (`user_settings.data.quickDate.mode`, §7.4). `quickDate` 의 다른 키는 그대로 둔다.
  Future<void> setQuickDateMode(String mode) => _changeUserSettingsData(
    (data) => data['quickDate'] = {..._asMap(data['quickDate']), 'mode': mode},
  );

  /// 최근 사용 알림 (`user_settings.data.recentReminders`, §7.4). 다른 쪽(종일·시간 지정) 목록은 그대로 둔다.
  Future<void> setRecentReminders({
    required bool isAllDay,
    required List<String> reminders,
  }) => _changeUserSettingsData(
    (data) => data['recentReminders'] = {
      ..._asMap(data['recentReminders']),
      isAllDay ? 'allDay' : 'timed': reminders,
    },
  );

  /// 로컬 `user_settings` 행(사용자당 한 행)의 `data` 를 복사해 [change] 로 고친 뒤 한 번 쓴다. 행이 아직 없으면 새로 넣는다.
  Future<void> _changeUserSettingsData(
    void Function(Map<String, Object?> data) change,
  ) async {
    final rows = await _store.allRows('user_settings');
    final row = rows.isEmpty ? null : rows.first;
    final data = _asMap(row?['data']);
    change(data);
    if (row == null) {
      await createRow('user_settings', {'data': data});
    } else {
      await updateRow('user_settings', keyOf('user_settings', row), {
        'data': data,
      });
    }
  }

  /// JSON 객체를 깊이 복사한다 (바꾸는 쪽이 로컬 행의 원본 맵을 건드리지 않게). 객체가 아니면 빈 맵.
  static Map<String, Object?> _asMap(Object? value) => value is Map
      ? {
          for (final entry in value.entries)
            entry.key as String: entry.value is Map
                ? _asMap(entry.value)
                : entry.value,
        }
      : <String, Object?>{};

  // ── 완료·되돌리기 (R1, 4A-2 단계 4, ITEM-185·188) ─────────────────────

  /// 체크 상자로 할 일을 완료한다 (R1 `set_task_status`, 로컬 먼저). 같이 닫을 미완료 하위 할 일(자손 전부, `complete_children`)도
  /// 같은 호출의 `p_completed_child_ids` 로 보내고 로컬에서도 함께 완료로 바꾼다. 닫은 ID 들(자기 + 자손)을 돌려준다.
  /// 이미 열려 있지 않은 것·노트·반복 할 일(6단계)·없는 행이면 아무것도 하지 않고 빈 목록을 돌려준다.
  /// [skip] 은 지금의 할 일 행 가운데 함께 닫지 않을 하위(삭제 대기 중인 것, §5.11.7)를 고른다. 저장하는 트랜잭션 안에서 부른다.
  /// 그 아래도 [skip] 에 들어 있어야 한다. [id] 자신에는 적용하지 않는다.
  Future<List<String>> completeTask(
    String id, {
    Set<String> Function(List<JsonRow> tasks)? skip,
    String? bulk,
  }) async {
    var closed = <String>[];
    await _store.transaction(() async {
      final row = await _store.getRow('tasks', id);
      if (row == null ||
          row['deleted_at'] != null ||
          row['status'] != 'open' ||
          row['kind'] == 'note') {
        return;
      }
      if ('${row['repeat_rule'] ?? ''}'.isNotEmpty) {
        return; // 반복 할 일 완료는 6단계
      }
      final all = await _store.allRows('tasks');
      final skipped = skip?.call(all) ?? const <String>{};
      final childIds = descendantsToClose(id, [
        for (final task in all)
          if (!skipped.contains(task['id']))
            ChildNode(
              id: task['id']! as String,
              parentId: task['parent_id'] as String?,
              status: switch (task['status']) {
                'completed' => 2,
                'abandoned' => -1,
                _ => 0,
              },
              isDeleted: task['deleted_at'] != null,
              hasRepeat: '${task['repeat_rule'] ?? ''}'.isNotEmpty,
            ),
      ]);
      final now = _nowText();
      final byId = {for (final task in all) task['id']! as String: task};
      closed = [id, ...childIds];
      final updates = [
        for (final taskId in closed)
          if (byId[taskId] != null)
            (
              table: 'tasks',
              row: {
                ...byId[taskId]!,
                'status': 'completed',
                'completed_at': now,
              },
            ),
      ];
      await _applyRpcInTransaction(
        Rpc.setTaskStatus(
          taskId: id,
          expectedVersion: (row['version'] as num).toInt(),
          newStatus: 'completed',
          completedAt: now,
          completedChildIds: childIds.isEmpty ? null : childIds,
        ),
        targetTable: 'tasks',
        targetId: id,
        goal: const RpcGoal.statusEquals('completed'),
        effect: LocalEffect(updates: updates),
        extra: {
          _seenStatusKey: row['status'],
          _bulkKey: ?bulk,
          if (childIds.isNotEmpty)
            _closedVersionsKey: {
              for (final child in childIds)
                if (byId[child] != null) child: byId[child]!['version'],
            },
        },
      );
    });
    if (closed.isNotEmpty) {
      _afterWrite();
    }
    return closed;
  }

  /// 「되돌리기」·완료 칸의 체크 해제: **그 할 일만** 미완료로 돌린다 (R1 `open`, Q85 (1), 같이 닫힌 하위 할 일은 완료로 남는다).
  /// 되돌려도 목록 한도를 넘지 않는지 로컬 값으로 먼저 본다 (§5.11.5, A51): 넘으면 아무것도 하지 않고 false 를 돌려준다
  /// (화면은 목록만 다시 그린다). 서버가 그래도 거절하면(A52) 보내기 단계가 로컬을 서버 값으로 되돌리고 안내한다.
  Future<bool> reopenTask(String id, {String? bulk}) async {
    var done = false;
    await _store.transaction(() async {
      final row = await _store.getRow('tasks', id);
      if (row == null ||
          row['deleted_at'] != null ||
          row['status'] == 'open' ||
          row['kind'] == 'note') {
        return;
      }
      if (!await _reopenAllowed(row)) {
        return;
      }
      await _applyRpcInTransaction(
        Rpc.setTaskStatus(
          taskId: id,
          expectedVersion: (row['version'] as num).toInt(),
          newStatus: 'open',
        ),
        targetTable: 'tasks',
        targetId: id,
        extra: {_seenStatusKey: row['status'], _bulkKey: ?bulk},
        goal: const RpcGoal.statusEquals('open'),
        effect: LocalEffect(
          updates: [
            (
              table: 'tasks',
              row: {...row, 'status': 'open', 'completed_at': null},
            ),
          ],
        ),
      );
      done = true;
    });
    if (done) {
      _afterWrite();
    }
    return done;
  }

  /// 그 할 일만 [from] 에서 [to] 로 바꾼다 (R1, 하위는 그대로): 「계획 취소」와 ↶ 가 쓴다 (§5.11.6, 6A D11). 지금 상태가
  /// [from] 이 아니면(남이 바꿨다) 아무것도 하지 않고 false. 닫힌 상태로 되돌릴 때 [completedAt] 은 원래 완료 시각이고, 없으면
  /// 지금이다. 반복 할 일은 닫지 않는다 (6A-2 까지).
  Future<bool> changeStatus(
    String id, {
    required String from,
    required String to,
    String? completedAt,
  }) async {
    if (to == 'open') {
      final row = await _store.getRow('tasks', id);
      return row?['status'] == from && await reopenTask(id);
    }
    var done = false;
    await _store.transaction(() async {
      final row = await _store.getRow('tasks', id);
      if (row == null ||
          row['deleted_at'] != null ||
          row['status'] != from ||
          row['kind'] == 'note' ||
          '${row['repeat_rule'] ?? ''}'.isNotEmpty) {
        return;
      }
      final at = completedAt ?? _nowText();
      await _applyRpcInTransaction(
        Rpc.setTaskStatus(
          taskId: id,
          expectedVersion: (row['version'] as num).toInt(),
          newStatus: to,
          completedAt: at,
        ),
        targetTable: 'tasks',
        targetId: id,
        goal: RpcGoal.statusEquals(to),
        effect: LocalEffect(
          updates: [
            (table: 'tasks', row: {...row, 'status': to, 'completed_at': at}),
          ],
        ),
        extra: {_seenStatusKey: row['status']},
      );
      done = true;
    });
    if (done) {
      _afterWrite();
    }
    return done;
  }

  /// 되돌리면 그 목록의 미완료 수가 한도를 넘는가 (`uncompleteAllowed`). 한도 값은 읽어 둔 `plan_limits` 에서 온다.
  /// 한도 값을 아직 못 읽었으면 막지 않는다 (서버가 판정한다).
  Future<bool> _reopenAllowed(JsonRow row) async {
    final listId = row['list_id'] as String?;
    // 서버에 없는 남은 할 일은 서버 한도에 세지 않는다: 자기 되돌리기는 검사하지 않고, 남의 검사에서도 뺀다 (3C 4.2-3).
    final kept = await keptTaskIds();
    if (listId == null || kept.contains(row['id'])) {
      return true;
    }
    final plan = (await _store.allRows(
      'entitlements',
    )).map((e) => e['plan']).firstWhere((p) => p != null, orElse: () => 'free');
    final free = (await _store.getRow(
      'plan_limits',
      'free',
    ))?['max_tasks_per_list'];
    final pro = (await _store.getRow(
      'plan_limits',
      'pro',
    ))?['max_tasks_per_list'];
    if (free is! num || pro is! num) {
      return true;
    }
    final list = await _store.getRow('lists', listId);
    var openCount = 0;
    for (final task in await _store.allRows('tasks')) {
      if (task['list_id'] == listId &&
          task['status'] == 'open' &&
          task['deleted_at'] == null &&
          !kept.contains(task['id'])) {
        openCount++;
      }
    }
    return uncompleteAllowed(
      openCount: openCount,
      isPro: plan == 'pro',
      isInbox: list?['is_inbox'] == true,
      isAllView: false,
      freeLimit: free.toInt(),
      proLimit: pro.toInt(),
    );
  }

  /// [updateTask] 의 일반형 (모든 사용자 테이블).
  ///
  /// [seen] 은 화면에서 친 글일 때 그 칸이 치기 시작하며 보던 값이다. 로컬 값이 그 값도 새 값도 아니면 그 사이 남이 쓴
  /// 글을 덮는 것이므로 보관하고 알린다 (00 §8.3, Q210). 저장할 행이 이미 없으면 쓰지 않고 친 글을 보관하고 알린다.
  Future<void> updateRow(
    String table,
    String id,
    Map<String, Object?> changes, {
    bool autosave = false,
    Map<String, Object?>? seen,
  }) async {
    var queued = false;
    var held = false;
    await _store.transaction(() async {
      if (seen != null) {
        final row = await _store.getRow(table, id);
        if (_isGone(table, row, changes)) {
          held = await _holdTypedOnGone(table, id, row, changes, seen);
          return;
        }
        held = await _holdOverwritten(table, id, changes, seen);
      }
      queued = await _updateRowInTransaction(
        table,
        id,
        changes,
        autosave: autosave,
      );
    });
    if (held) {
      _notice(SyncNoticeKind.changedElsewhere, table: table, rowId: id);
    }
    if (queued) {
      _afterWrite();
    }
  }

  /// 화면에서 친 글을 쓸 행이 없는가: 다른 곳에서 영구 삭제됐거나, 지워진 체크 항목이다 (지워진 행의 글은 보이지 않는다).
  static bool _isGone(
    String table,
    JsonRow? row,
    Map<String, Object?> changes,
  ) =>
      _textFieldsOf(table).isNotEmpty &&
      (row == null ||
          (table == 'checklist_items' &&
              row['deleted_at'] != null &&
              !changes.containsKey('deleted_at')));

  /// [taskId] 가 내가 지워서 지금 없는 할 일인가 (자신이나 함께 휴지통에 간 부모를 내가 지웠다). 그 치던 글은 다른 기기
  /// 때문에 사라진 것이 아니라 안내하지 않는다 ([_holdTyped]). 살아 있으면 아니다.
  Future<bool> _deletedByMe(Object? taskId) async {
    final seen = <String>{};
    var id = taskId;
    while (id is String && seen.add(id)) {
      final row = await _store.getRow('tasks', id);
      if (row != null && row['deleted_at'] == null) {
        return false;
      }
      if (_deletedHere.contains(id)) {
        return true;
      }
      id = row?['parent_id'];
    }
    return false;
  }

  /// 화면에서 쳤지만 저장할 수 없는 글을 보관한다 (트랜잭션 안에서 부른다). 알려야 하면 true (새로 보관했고 내 삭제가 아님).
  /// 내가 휴지통으로 보낸 할 일([taskId])의 글은 안내 없이 보관한다: 삭제가 취소되면 할 일은 돌아오고 글만 없어진다.
  /// 내가 영구 삭제한 것은 보관하지 않는다.
  Future<bool> _holdTyped(
    Object? taskId,
    String table,
    String id,
    Map<String, Object?> text,
  ) async {
    final mine = await _deletedByMe(taskId);
    if (mine && await _store.getRow('tasks', taskId! as String) == null) {
      return false;
    }
    final kept = await _holdText(table, id, text);
    return kept && !mine;
  }

  /// [_isGone] 인 행에 친 글을 보관한다 (트랜잭션 안에서 부른다). 알려야 하면 true.
  Future<bool> _holdTypedOnGone(
    String table,
    String id,
    JsonRow? row,
    Map<String, Object?> changes,
    Map<String, Object?> seen,
  ) async {
    final mine = _textOf(table, id, {
      for (final field in _textFieldsOf(table))
        if (changes.containsKey(field) &&
            !sameText(changes[field], seen[field]) &&
            !sameText(changes[field], row?[field]))
          field: changes[field],
    });
    return mine != null &&
        await _holdTyped(
          table == 'tasks' ? id : row?['task_id'],
          table,
          id,
          mine,
        );
  }

  /// [changes] 가 덮는 남의 글을 보관한다 (트랜잭션 안에서 부른다). 새로 보관했으면 true.
  Future<bool> _holdOverwritten(
    String table,
    String id,
    Map<String, Object?> changes,
    Map<String, Object?> seen,
  ) async {
    final row = await _store.getRow(table, id);
    if (row == null) {
      return false;
    }
    final theirs = _textOf(table, id, {
      for (final field in _textFieldsOf(table))
        if (changes.containsKey(field) &&
            seen.containsKey(field) &&
            !sameText(row[field], seen[field]) &&
            !sameText(row[field], changes[field]))
          field: row[field],
    });
    return theirs != null &&
        await _holdText(table, id, theirs, fromOther: true);
  }

  /// [updateRow] 의 본문 — 이미 열린 트랜잭션 안에서 로컬 행을 바꾸고 대기열에 `update_row` 를 넣는다. 넣었으면 true.
  Future<bool> _updateRowInTransaction(
    String table,
    String id,
    Map<String, Object?> changes, {
    bool autosave = false,
    String? bulk,
  }) async {
    final row = await _store.getRow(table, id);
    if (row == null) {
      return false;
    }
    final actual = <String, Object?>{
      for (final entry in changes.entries)
        if (!deepEquals(row[entry.key], entry.value)) entry.key: entry.value,
    };
    if (actual.isEmpty) {
      return false;
    }
    final base = {for (final field in actual.keys) field: row[field]};
    await _store.putRow(table, {...row, ...actual});
    await _store.enqueue(
      kind: queueUpdateRow,
      rowIds: [id],
      payload: {
        'table': table,
        'id': id,
        'expected_version': (row['version'] as num).toInt(),
        'changes': actual,
        'base': base,
        _bulkKey: ?bulk,
        // 일정 열을 바꾼 수정은 묶음 전체를 견준다 (00 §8.3). 알림을 바꾸거나 시각이 생기고 없어지면 알림도 함께 (D-76).
        if (table == 'tasks' && actual.keys.any(scheduleBundleColumns.contains))
          _scheduleBaseKey: {
            for (final column in scheduleBundleColumns) column: row[column],
            if (actual.containsKey('reminders') || _movesReminders(row, actual))
              'reminders': row['reminders'],
          }
        else if (table == 'tasks' && actual.containsKey('reminders'))
          _reminderBaseKey: {
            for (final column in ['start_local', 'is_all_day', 'reminders'])
              column: row[column],
          },
        'autosave': autosave,
        if (autosave) _runKey: _runs.runId,
        // 항목을 지울 때 보던 제목: 충돌 때 남이 바꾼 제목인지 가린다.
        if (table == 'checklist_items' && actual['deleted_at'] != null)
          _fromTitleKey: '${row['title'] ?? ''}',
      },
    );
    return true;
  }

  /// 일반 넣기 (모든 사용자 테이블): 로컬 행과 대기열 `insert_row` 를 한 트랜잭션으로 넣는다. [row] 에 `id` 가 없으면 만든다.
  /// 자연 키가 같은 다른 로컬 행이 이미 있으면 넣지 않고 그 행의 ID 를 돌려준다 (`tags` 같은 이름은 한 행).
  Future<String> createRow(String table, JsonRow row) async {
    var resultId = '';
    var queued = false;
    await _store.transaction(() async {
      final existing = await _store.findByNaturalKey(table, row);
      if (existing != null) {
        resultId = keyOf(table, existing);
        return;
      }
      final id = (row['id'] as String?) ?? _newId();
      final now = _nowText();
      final full = <String, Object?>{
        ...row,
        'id': id,
        'user_id': userId,
        'created_at': row['created_at'] ?? now,
        'updated_at': row['updated_at'] ?? now,
        'changed_at': row['changed_at'] ?? now,
        'version': 1,
      };
      await _store.putRow(table, full);
      await _store.enqueue(
        kind: queueInsertRow,
        rowIds: [id],
        payload: {
          'table': table,
          'row': {
            for (final entry in row.entries)
              if (entry.key != 'user_id') entry.key: entry.value,
            'id': id,
          },
        },
      );
      resultId = id;
      queued = true;
    });
    if (queued) {
      _afterWrite();
    }
    return resultId;
  }

  /// 수동 정렬 저장 (`PUT /sort-orders/{viewKey}`, 00 §5.3): 여러 행 upsert 를 요청 한 번으로 보낸다.
  /// 로컬은 (`view_key`, `task_id`) 가 같은 행을 바꾸고 없으면 새 행을 넣는다 (서버의 유일 제약과 같은 키, Q59).
  /// 서버로 보내는 본문에는 `id` 를 넣지 않는다 (겹쳐도 서버 행의 `id` 가 바뀌지 않게).
  Future<void> saveSortOrders(
    String viewKey,
    Map<String, double> orderByTaskId,
  ) async {
    if (orderByTaskId.isEmpty) {
      return;
    }
    await _store.transaction(() async {
      final now = _nowText();
      final created = <String>[];
      final previous = <Object?>[];
      final rowIds = <String>[];
      final rows = <Object?>[];
      for (final entry in orderByTaskId.entries) {
        final probe = {'view_key': viewKey, 'task_id': entry.key};
        final existing = await _store.findByNaturalKey('sort_orders', probe);
        if (existing == null) {
          final id = _newId();
          created.add(id);
          rowIds.add(id);
          await _store.putRow('sort_orders', {
            'id': id,
            'user_id': userId,
            'created_at': now,
            'updated_at': now,
            'changed_at': now,
            'version': 1,
            ...probe,
            'sort_order': entry.value,
          });
        } else {
          final id = keyOf('sort_orders', existing);
          rowIds.add(id);
          previous.add({'id': id, 'sort_order': existing['sort_order']});
          await _store.putRow('sort_orders', {
            ...existing,
            'sort_order': entry.value,
          });
        }
        rows.add({...probe, 'sort_order': entry.value});
      }
      await _store.enqueue(
        kind: queueUpsertRows,
        rowIds: rowIds,
        payload: {
          'table': 'sort_orders',
          'on_conflict': 'user_id,view_key,task_id',
          'rows': rows,
          'created': created,
          'previous': previous,
        },
      );
    });
    _afterWrite();
  }

  /// 목록 그룹 지우기 (00 §2.2 메모 「그룹을 지우면 `group_id` 를 비운다」, Q66 임시): 로컬 그룹 행을 지우고
  /// 그 그룹을 가리키던 로컬 목록의 `group_id` 도 같이 비운다 (서버가 바꾼 목록 행이 당겨져 오기 전까지 없는 그룹을 가리키지 않게).
  Future<void> deleteListGroup(String id) async {
    await _store.transaction(() async {
      for (final list in await _store.allRows('lists')) {
        if (list['group_id'] == id) {
          await _store.putRow('lists', {...list, 'group_id': null});
        }
      }
      await _store.deleteRow('list_groups', id);
      await _store.enqueue(
        kind: queueDeleteRow,
        rowIds: [id],
        payload: {'table': 'list_groups', 'id': id},
      );
    });
    _afterWrite();
  }

  /// 이름만 있는 새 일반 목록 (4A-1 「새로 만들기」, 색·폴더·한도 안내는 4A-2). 정렬 순서는 맨 뒤. 만든 목록의 ID.
  Future<String> createList(String name) async => createRow('lists', {
    'name': name.trim(),
    'sort_order': await _nextSortOrder('lists'),
  });

  /// 이름만 있는 새 태그 (앞뒤 공백을 지운다, 00 §2.2). 같은 이름(대소문자 무시)이 이미 있으면 그 행의 ID.
  Future<String> createTag(String name) async => createRow('tags', {
    'name': name.trim(),
    'color': null,
    'sort_order': await _nextSortOrder('tags'),
  });

  /// 새 일반 목록 (4A-2 「목록 추가」, ITEM-124): 이름·색·폴더·「스마트 목록에 표시」 값만 보내고 정렬 열은 서버 기본값(`custom`·`none`·`asc`)에 맡긴다.
  /// 색과 폴더가 없으면 그 열은 보내지 않는다. 서버가 한도(`LIMIT_EXCEEDED`)로 거절하면 [_revert] 가 로컬 행을 지우고 안내를 낸다.
  Future<String> createListWith({
    required String name,
    String? color,
    String? groupId,
    int smartListMode = 1,
  }) async => createRow('lists', {
    'name': name.trim(),
    'color': ?color,
    'group_id': ?groupId,
    'smart_list_mode': smartListMode,
    'sort_order': await _nextSortOrder('lists'),
  });

  /// 목록 보관 (ITEM-126): `is_closed` 를 켠다. 보관 해제 화면은 E3 에 있다.
  Future<void> archiveList(String id) =>
      updateRow('lists', id, {'is_closed': true});

  /// 목록 지우기 (R7, ITEM-127): 서버 `delete_list` 와 같은 로컬 효과를 먼저 쓴다 — 안의 할 일은 부모 연결을 끊고(`parent_id` 비움)
  /// 휴지통으로 가고(`deleted_at`), 목록 행은 지워진다 (받은편지함으로 옮기지 않는다). 받은편지함은 지울 수 없다.
  Future<void> deleteList(String id) async {
    var queued = false;
    // 읽기와 쓰기가 한 트랜잭션이다: 따로면 그 사이의 당겨오기가 지운 할 일을 다시 넣는다 (Q151).
    await _store.transaction(() async {
      final list = await _store.getRow('lists', id);
      if (list == null || list['is_inbox'] == true) {
        return;
      }
      final now = _nowText();
      final updates = <({String table, JsonRow row})>[];
      for (final task in await _store.allRows('tasks')) {
        if (task['list_id'] != id) {
          continue;
        }
        final changed = {...task, 'parent_id': null};
        if (task['deleted_at'] == null) {
          changed['deleted_at'] = now;
        }
        updates.add((table: 'tasks', row: changed));
        _deletedHere.add(task['id']! as String);
      }
      await _applyRpcInTransaction(
        Rpc.deleteList(
          listId: id,
          expectedVersion: (list['version'] as num?)?.toInt(),
        ),
        targetTable: 'lists',
        targetId: id,
        effect: LocalEffect(
          updates: updates,
          deletes: [(table: 'lists', id: id)],
        ),
      );
      queued = true;
    });
    if (queued) {
      _afterWrite();
    }
  }

  /// 새 폴더(`list_groups`, ITEM-128). 정렬 순서는 맨 뒤. 폴더 안에 폴더는 없다 (00 §2.2).
  Future<String> createListGroup(String name) async => createRow(
    'list_groups',
    {'name': name.trim(), 'sort_order': await _nextSortOrder('list_groups')},
  );

  /// 폴더 이름 바꾸기.
  Future<void> renameListGroup(String id, String name) =>
      updateRow('list_groups', id, {'name': name.trim()});

  /// 태그 이름 바꾸기 (R12, ITEM-130): 태그 행 이름과 모든 로컬 할 일의 태그 배열을 먼저 바꾸고 `rename_tag` 를 대기열에 넣는다.
  /// 이름 바꾸기가 `pins` 를 고치지 않으므로(Q88) 그 태그가 고정돼 있었으면 이어서 새 이름으로 R13 을 저장한다 (K5 (가), 임시).
  /// [newName] 은 호출하는 쪽이 `checkTagName` 으로 검증한 정리된 이름이다.
  Future<void> renameTag(String oldName, String newName) async {
    Map<String, Object?>? renamed;
    var pins = const <JsonRow>[];
    await _store.transaction(() async {
      final tag = await _tagRowOf(oldName);
      if (tag == null) {
        return;
      }
      pins = await _store.allRows('pins');
      final updates = <({String table, JsonRow row})>[
        (table: 'tags', row: {...tag, 'name': newName}),
        for (final task in await _store.allRows('tasks'))
          if (task['tags'] is List &&
              _hasTag(task['tags']! as List<Object?>, oldName))
            (
              table: 'tasks',
              row: {
                ...task,
                'tags': renameTagInList(
                  _strings(task['tags']! as List<Object?>),
                  oldName,
                  newName,
                ),
              },
            ),
      ];
      await _applyRpcInTransaction(
        Rpc.renameTag(name: oldName, newName: newName),
        targetTable: 'tags',
        targetId: keyOf('tags', tag),
        effect: LocalEffect(updates: updates),
        extra: {
          _tagVersionsKey: {
            for (final update in updates)
              if (update.table == 'tasks')
                update.row['id']! as String: update.row['version'],
          },
        },
      );
      renamed = tag;
    });
    final tag = renamed;
    if (tag == null) {
      return;
    }
    _afterWrite();
    final pinned = pins.any(
      (p) => p['type'] == 'tag' && p['ref_id'] == tag['name'],
    );
    if (pinned) {
      final items = [
        for (final p
            in [...pins]..sort(
              (a, b) => ((a['position'] as num?) ?? 0).compareTo(
                (b['position'] as num?) ?? 0,
              ),
            ))
          (
            type: p['type']! as String,
            id: p['type'] == 'tag' && p['ref_id'] == tag['name']
                ? newName
                : p['ref_id']! as String,
          ),
      ];
      await savePins(items);
    }
  }

  /// 태그 지우기 (R12, ITEM-130): 태그 행을 지우고 모든 로컬 할 일의 태그 배열에서 뺀다. 고정돼 있었으면 고정에서도 뺀다.
  Future<void> deleteTag(String name) async {
    Map<String, Object?>? deleted;
    var pins = const <JsonRow>[];
    await _store.transaction(() async {
      final tag = await _tagRowOf(name);
      if (tag == null) {
        return;
      }
      pins = await _store.allRows('pins');
      final updates = <({String table, JsonRow row})>[
        for (final task in await _store.allRows('tasks'))
          if (task['tags'] is List &&
              _hasTag(task['tags']! as List<Object?>, name))
            (
              table: 'tasks',
              row: {
                ...task,
                'tags': removeTagFromList(
                  _strings(task['tags']! as List<Object?>),
                  name,
                ),
              },
            ),
      ];
      await _applyRpcInTransaction(
        Rpc.deleteTag(name: name),
        targetTable: 'tags',
        targetId: keyOf('tags', tag),
        effect: LocalEffect(
          updates: updates,
          deletes: [(table: 'tags', id: keyOf('tags', tag))],
        ),
        extra: {
          _tagVersionsKey: {
            for (final update in updates)
              if (update.table == 'tasks')
                update.row['id']! as String: update.row['version'],
          },
        },
      );
      deleted = tag;
    });
    final tag = deleted;
    if (tag == null) {
      return;
    }
    _afterWrite();
    final pinned = pins.any(
      (p) => p['type'] == 'tag' && p['ref_id'] == tag['name'],
    );
    if (pinned) {
      await savePins([
        for (final p
            in [...pins]..sort(
              (a, b) => ((a['position'] as num?) ?? 0).compareTo(
                (b['position'] as num?) ?? 0,
              ),
            ))
          if (!(p['type'] == 'tag' && p['ref_id'] == tag['name']))
            (type: p['type']! as String, id: p['ref_id']! as String),
      ]);
    }
  }

  Future<JsonRow?> _tagRowOf(String name) async {
    final key = tagKey(name);
    for (final row in await _store.allRows('tags')) {
      final n = row['name'];
      if (n is String && tagKey(n) == key) {
        return row;
      }
    }
    return null;
  }

  static bool _hasTag(List<Object?> tags, String name) {
    final key = tagKey(name);
    return tags.any((t) => t is String && tagKey(t) == key);
  }

  static List<String> _strings(List<Object?> values) => [
    for (final v in values)
      if (v is String) v,
  ];

  Future<double> _nextSortOrder(String table) async {
    var highest = 0.0;
    for (final row in await _store.allRows(table)) {
      final value = (row['sort_order'] as num?)?.toDouble() ?? 0;
      if (value > highest) {
        highest = value;
      }
    }
    return highest + 1;
  }

  /// 고정 항목 저장 (R13, 00 §5.1·§8.5): 고정 목록을 통째로 바꾼다. 로컬 `pins` 행을 모두 새 행(클라이언트가 만든 ID)으로 바꾸고
  /// 대기열에 `put_pins` 를 넣는다. 서버는 새 ID 로 행을 다시 만들므로 당겨오면 같은 (유형, 대상)의 서버 행이 들어오고,
  /// 그때 이 로컬 행은 지워진다 (`_dropPinDuplicates`). 항목은 `{type, id}` (spec §7.5).
  Future<void> savePins(List<({String type, String id})> items) async {
    final now = _nowText();
    final fresh = [
      for (var i = 0; i < items.length; i++)
        (
          table: 'pins',
          row: <String, Object?>{
            'id': _newId(),
            'user_id': userId,
            'created_at': now,
            'updated_at': now,
            'changed_at': now,
            'version':
                0, // 서버가 확정하기 전의 로컬 행 표시 (서버 행은 1 이상). 당겨오면 같은 대상의 서버 행으로 바뀐다.
            'position': i + 1,
            'type': items[i].type,
            'ref_id': items[i].id,
          },
        ),
    ];
    final old = [
      for (final row in await _store.allRows('pins')) keyOf('pins', row),
    ];
    await applyRpc(
      Rpc.putPins(
        items: [
          for (final item in items) {'type': item.type, 'id': item.id},
        ],
      ),
      targetTable: 'pins',
      targetId: fresh.isNotEmpty
          ? keyOf('pins', fresh.first.row)
          : (old.isNotEmpty ? old.first : 'pins'),
      effect: LocalEffect(
        inserts: fresh,
        deletes: [for (final id in old) (table: 'pins', id: id)],
      ),
    );
  }

  /// 서버 고정 행이 들어오면, 같은 (유형, 대상)을 가리키는 다른 ID 의 **서버 확정 전 로컬 행**(`version` 0, [savePins] 가 만든 것)을 지운다.
  /// 아직 보내지 않은 대기열 항목이 가리키는 행은 둔다. 서버 행끼리는 건드리지 않는다.
  Future<void> _dropPinDuplicates(
    JsonRow server,
    List<QueueEntry> pending,
  ) async {
    final key = keyOf('pins', server);
    for (final local in await _store.allRows('pins')) {
      final id = keyOf('pins', local);
      if (id != key &&
          local['version'] == 0 &&
          local['type'] == server['type'] &&
          local['ref_id'] == server['ref_id'] &&
          !pending.any((entry) => entry.rowIds.contains(id))) {
        await _store.deleteRow('pins', id);
      }
    }
  }

  /// RPC 도 로컬 먼저 (ITEM-102, 00 §5.1): 로컬 효과를 한 트랜잭션으로 쓰고 같은 트랜잭션에서 대기열에 RPC 호출을 넣는다.
  /// 서버를 기다리지 않는다. 새로 생기는 행의 ID(완료 사본 등)와 계산값은 **호출하는 쪽이 만들어 넘긴다**.
  /// 반복 할 일을 R1 로 완료하는 호출이면 `repeatResult.completedInstance.id` 가 [effect] 로 넣는 완료 사본 행의 `id` 와 같아야 한다
  /// (서버 멱등이 이 키 경로에만 걸린다). 규칙 결과 ↔ 행 변환 어댑터는 6단계(F8)가 만든다 (Q56).
  ///
  /// [target] 은 RPC 의 대상 행. [goal] 은 「서버 행이 이미 목표 상태」 판정(클라이언트가 만든 ID 가 없는 호출에만 쓴다, Q60).
  Future<int> applyRpc(
    RpcCall call, {
    required String targetTable,
    required String targetId,
    RpcGoal? goal,
    LocalEffect effect = const LocalEffect(),
  }) async {
    late int seq;
    await _store.transaction(() async {
      seq = await _applyRpcInTransaction(
        call,
        targetTable: targetTable,
        targetId: targetId,
        goal: goal,
        effect: effect,
      );
    });
    _afterWrite();
    return seq;
  }

  /// [applyRpc] 의 본문 — 이미 열린 트랜잭션 안에서 로컬 효과와 대기열 항목을 쓴다.
  Future<int> _applyRpcInTransaction(
    RpcCall call, {
    required String targetTable,
    required String targetId,
    RpcGoal? goal,
    LocalEffect effect = const LocalEffect(),
    Map<String, Object?> extra = const {},
  }) async {
    for (final item in effect.inserts) {
      await _store.putRow(item.table, item.row);
    }
    for (final item in effect.updates) {
      await _store.putRow(item.table, item.row);
    }
    for (final item in effect.deletes) {
      await _store.deleteRow(item.table, item.id);
    }
    final inserted = [
      for (final item in effect.inserts)
        {'table': item.table, 'id': keyOf(item.table, item.row)},
    ];
    final changed = [
      for (final item in effect.updates)
        {'table': item.table, 'id': keyOf(item.table, item.row)},
    ];
    final deleted = [
      for (final item in effect.deletes) {'table': item.table, 'id': item.id},
    ];
    return _store.enqueue(
      kind: queueRpc,
      rowIds: {
        targetId,
        for (final item in [...inserted, ...changed]) item['id']!,
      }.toList(),
      payload: {
        'name': call.name,
        'args': call.args,
        'target': {'table': targetTable, 'id': targetId},
        'effect': {
          'inserted': inserted,
          'changed': changed,
          'deleted': deleted,
        },
        if (goal != null) 'goal': goal.toJson(),
        ...extra,
      },
    );
  }

  String _nowText() =>
      formatTimestampMicros(_clock.now().toUtc().microsecondsSinceEpoch);

  // ── 쓰기 대기열 전송 (Q28) ────────────────────────────────────────

  /// 대기열을 순서대로 하나씩 보낸다. 이미 돌고 있으면 끝난 뒤 한 번 더 확인한다.
  /// 보내기 권한이 없는 엔진(다른 탭이 담당, Q33)은 보내지 않는다.
  ///
  /// 일시 오류로 멈춰 재시도 시간이 예약돼 있으면 새 쓰기가 불러도 그 시간 전에는 다시 보내지 않는다.
  /// [force] 는 재시도 시간·앱 시작·앞으로 옴·네트워크 복구에서 쓴다 (예약을 취소하고 바로 보낸다).
  Future<void> flush({bool force = false}) {
    if (!_permission || _stopped || _replaying) {
      return Future<void>.value();
    }
    if (force) {
      _retryTask?.cancel();
      _retryTask = null;
    } else if (_retryTask?.isActive ?? false) {
      return _flushing ?? Future<void>.value();
    }
    final running = _flushing;
    if (running != null) {
      _flushAgain = true;
      if (force) {
        _forceAgain = true; // 보내는 중에 강제 요청이 왔다: 지금 보내기가 일시 오류로 끝나도 한 번 더 바로 보낸다
      }
      return running;
    }
    final future = _runFlush().whenComplete(() => _flushing = null);
    _flushing = future;
    return future;
  }

  Future<void> _runFlush() async {
    try {
      do {
        _flushAgain = false;
        if (!await _flushOnce()) {
          if (_forceAgain && !_disposed) {
            // 일시 오류로 멈추면서 재시도를 예약했지만, 그 사이 강제 요청(복구·앞으로 옴 등)이 왔다: 예약을 취소하고 한 번 더 간다.
            _forceAgain = false;
            _retryTask?.cancel();
            _retryTask = null;
            _flushAgain = true;
            continue;
          }
          return; // 일시 오류로 멈췄다: 재시도 시간이 예약돼 있다
        }
      } while (_flushAgain && !_disposed);
    } on Object {
      // 세션을 닫는 중(로그아웃·사용자 바뀜)에 로컬 DB 가 닫히면서 걸려 있던 읽기·쓰기가 실패한 것은 정상이다.
      // 보내다 만 항목은 대기열에 남아 있고 서버 쪽 넣기는 같은 ID 로 다시 보내도 한 번만 반영된다 (00 §8.1).
      // 닫는 중이 아닐 때의 오류는 숨기지 않는다.
      if (!_disposed) {
        rethrow;
      }
    }
  }

  /// 보낼 수 있는 항목을 모두 보낸다. 일시 오류로 멈췄으면 false.
  ///
  /// 거절인지 알 수 없는 항목은 이번 회차만 넘기고, 거기에 기대는 뒤 항목도 함께 넘긴 뒤 나머지를 보낸다 (00 §8.3, 3C 3.2).
  /// 거절은 세션을 확인하고 같은 쓰기를 한 번 더 보내 같은 오류일 때만 처리한다.
  Future<bool> _flushOnce() async {
    var refreshed = false;
    final skipped = <int>{};
    final skippedRows = <String>{};
    ({int seq, String error})? confirmed;
    await _cleanupFailed(); // 3C 전의 `failed` 항목 (계약 2.6)
    while (!_disposed && !_stopped && _permission) {
      // 남은 행을 향한 쓰기를 치우는 것과 다음 항목을 고르는 것을 한 트랜잭션으로 한다: 그 사이에 화면이 넣은 남은 행의
      // 수정이 서버로 나가지 않게.
      final next = await _store.transaction(() async {
        await _absorbKeptWrites();
        await _rehomeKept();
        for (final entry in await _store.queueEntries()) {
          if (!entry.isPending) {
            continue;
          }
          if (skipped.contains(entry.seq) ||
              referencedIds(entry).any(skippedRows.contains)) {
            skipped.add(entry.seq);
            skippedRows.addAll(entry.rowIds);
            continue;
          }
          final sending = await _recordSentVersions(entry);
          await _store.bumpQueueAttempts(entry.seq);
          return sending;
        }
        return null;
      });
      if (next == null) {
        _scheduleSkipRetry(needed: skipped.isNotEmpty);
        await _settleBulks();
        return true;
      }
      void skip(QueueEntry entry) {
        skipped.add(entry.seq);
        skippedRows.addAll(entry.rowIds);
      }

      try {
        await _send(next, await _deletionsMark());
        await _store.removeQueueEntry(next.seq);
        await _noteSentItem(next);
        await _settleBulks();
        refreshed = false;
        unawaited(pull()); // 내 쓰기가 성공했다 (00 §8.1 당겨오는 때 「내 쓰기 뒤」)
      } on RemoteException catch (e) {
        if (e.status == 401 && !refreshed) {
          // 만료된 접근 토큰: 세션을 갱신한 뒤 같은 항목을 다시 보낸다. 갱신이 실패하면 보류로 남긴다.
          refreshed = true;
          if (await _sessions.refreshSession()) {
            continue;
          }
          _scheduleRetry();
          return false;
        }
        if (_isUniqueViolation(e) && next.kind == queueInsertRow) {
          // 서버에 같은 자연 키의 다른 ID 행이 있다 (Q59 P2): 서버 값을 따른다. 이 넣기 항목은 지우고
          // 그 테이블을 처음부터 다시 읽어 서버 행으로 로컬 행을 바꾼다. 대기열 머리를 막지 않는다.
          await _store.removeQueueEntry(next.seq);
          final table = next.payload['table']! as String;
          await _store.deleteCursor(table);
          unawaited(pull());
          continue;
        }
        final failure = classifyWriteFailure(e);
        if (failure != WriteFailure.reject && !_store.isPersistent) {
          // 메모리 DB 모드 (온라인 우선처럼, Q62): 서버의 거절이 아닌 실패는 항목을 지우고 로컬 변경을 되돌린 뒤 「저장 못 함」 안내.
          // 남은 것 출신은 되돌리지 않고 다시 남긴다 (화면의 글을 지우지 않는다, C4).
          if (next.payload[fromKeptKey] == true) {
            await _keepUnsent(next);
            continue;
          }
          if (!await _revert(
            next,
            code: e.isNetwork ? null : e.message.trim(),
          )) {
            return _retryLater();
          }
          _missBulk(next);
          await _settleBulks();
          continue;
        }
        if (failure == WriteFailure.resend) {
          // 일시 오류: 남기고 멈춘다. 뒤 항목은 보내지 않는다.
          _scheduleRetry();
          return false;
        }
        if (failure == WriteFailure.skip) {
          skip(next);
          continue;
        }
        final error = '${e.status}|${e.code}|${e.message}';
        // version 충돌의 상한 초과는 서버가 행을 돌려준 것이라 세션을 다시 확인하지 않는다.
        if (!_isVersionConflict(e)) {
          if (confirmed?.seq != next.seq) {
            if (!await _confirmSession()) {
              return _retryLater();
            }
            confirmed = (seq: next.seq, error: error);
            continue; // 같은 쓰기를 한 번 더 보낸다
          }
          if (confirmed!.error != error) {
            skip(next);
            continue;
          }
        }
        switch (await _handleRejected(next, e)) {
          case _Handled.done:
            confirmed = null;
            // 거절로 끝났다. 고쳐서 다시 보낼 것은 아직 실패가 아니다.
            if (!(await _store.queueEntries()).any(
              (q) => q.seq == next.seq && q.isPending,
            )) {
              _missBulk(next);
            }
            await _settleBulks();
          case _Handled.resend:
            return _retryLater();
          case _Handled.skip:
            skip(next);
        }
      }
    }
    return true;
  }

  void _scheduleSkipRetry({required bool needed}) {
    if (!needed) {
      _skipTask?.cancel();
      _skipTask = null;
      return;
    }
    if (_disposed || _stopped || (_skipTask?.isActive ?? false)) {
      return;
    }
    _skipTask = _scheduler.after(
      const Duration(milliseconds: syncRetryIntervalMs),
      () {
        _skipTask = null;
        unawaited(flush());
      },
    );
  }

  /// 되돌리기가 상한까지 다시 읽고도 낡아 항목을 남겼다: 재시도를 예약하고 멈춘다.
  bool _retryLater() {
    _scheduleRetry();
    return false;
  }

  /// [mark] 는 이 항목을 보내기 전의 삭제 기록 커서다 (Q151).
  Future<void> _send(QueueEntry entry, String? mark) {
    if (entry.payload[fromKeptKey] == true) {
      return _sendRebuilt(entry);
    }
    switch (entry.kind) {
      case queueInsertTask:
        // 넣기의 내용은 서버로 가는 행 그대로다: `_` 로 시작하는 로컬 표시는 뺀다.
        return _remote.insertTask({
          for (final field in entry.payload.entries)
            if (!field.key.startsWith('_') && field.key != _heldKey)
              field.key: field.value,
        });
      case queueInsertRow:
        if (entry.payload['table'] == 'checklist_items') {
          _addedItems.add((entry.payload['row']! as Map)['id']! as String);
        }
        return _remote.insertRow(
          entry.payload['table']! as String,
          Map<String, Object?>.from(entry.payload['row']! as Map),
        );
      case queueTrashTasks:
        return _sendTrash(entry, mark);
      case queueRpc:
        return _sendRpc(entry, mark);
      case queueUpdateRow:
        return _sendUpdate(entry, mark);
      case queueUpsertRows:
        return _remote.upsertRows(entry.payload['table']! as String, [
          for (final row in entry.payload['rows']! as List)
            Map<String, Object?>.from(row as Map),
        ], onConflict: entry.payload['on_conflict']! as String);
      case queueDeleteRow:
        return _remote.deleteRow(
          entry.payload['table']! as String,
          entry.payload['id']! as String,
        );
      default:
        throw const RemoteException(status: 400, message: 'VALIDATION');
    }
  }

  Future<void> _sendRpc(QueueEntry entry, String? mark) async {
    final open = await _keepOthersStatus(
      await _keepReceivedRepeatingOpen(entry),
    );
    await _sendWithRpcConflict(open, mark, () async {
      // 반복 할 일을 통째로 닫게 되면 보내지 않고 충돌과 같이 다룬다: 서버 값으로 되돌리고 알린다.
      if (await _wouldCloseSeries(open)) {
        throw RemoteException(
          status: ErrorCode.versionConflict.httpStatus,
          message: ErrorCode.versionConflict.code,
        );
      }
      await _sendRpcBody(open, mark);
      return null;
    });
  }

  /// R7 의 서버 함수 이름 (`Rpc.deleteList`).
  static const _deleteListRpcName = 'delete_list';

  /// R6 의 서버 함수 이름 (`Rpc.purgeTasks`).
  static const _purgeRpcName = 'purge_tasks';
  static const _checkRpcName = 'set_checklist_item_checked';
  static const _modeSwitchRpcName = 'switch_task_to_checklist';

  static const _repeatScopeRpcName = 'apply_repeat_scope';
  static const _setStatusRpcName = 'set_task_status';

  static const _renameTagRpcName = 'rename_tag';
  static const _deleteTagRpcName = 'delete_tag';

  /// 사용자가 고치는 `tasks` 열. 내 RPC 뒤의 서버 행에 다른 기기의 수정이 섞였는지 볼 때 비교한다 (H3).
  static const _userFields = [
    'title',
    'content',
    'kind',
    'status',
    'priority',
    'progress',
    'list_id',
    'parent_id',
    'tags',
    ...scheduleBundleColumns,
  ];

  /// 4B-2: 새 행 넣기를 되돌리는 거절 코드 (T5 목록 한도, T4 깊이).
  static const _insertRevertCodes = {'LIMIT_EXCEEDED', 'DEPTH_EXCEEDED'};

  bool _isUniqueViolation(RemoteException e) =>
      !e.isNetwork && e.code == uniqueViolationCode;

  bool _isVersionConflict(RemoteException e) =>
      !e.isNetwork &&
      e.status == ErrorCode.versionConflict.httpStatus &&
      errorCodeOf(e) == ErrorCode.versionConflict;

  void _scheduleRetry() {
    if (_disposed || _stopped || (_retryTask?.isActive ?? false)) {
      return;
    }
    _retryTask = _scheduler.after(
      const Duration(milliseconds: syncRetryIntervalMs),
      () {
        _retryTask = null;
        unawaited(flush(force: true));
        unawaited(pull());
      },
    );
  }

  // ── 충돌 처리 (00 §8.3, ITEM-104~106, Q60) ────────────────────────

  /// 일반 수정 보내기. `VERSION_CONFLICT`(서버 행 포함)를 받으면 `base`·서버 행·내 값을 필드별로 병합한다 (`conflict.dart`):
  /// 서버가 안 바꾼 필드는 내 값을 서버 행 version 으로 다시 보내고, 같은 필드를 서버도 바꿨으면 서버 값을 두고 안내한다.
  /// 다시 보낸 수정이 또 충돌하면 반복하되 [conflictRetryMax] 를 넘으면 `failed` `VERSION_CONFLICT` 로 끝난다.
  Future<void> _sendUpdate(QueueEntry entry, String? mark) async {
    var payload = Map<String, Object?>.from(entry.payload);
    final table = payload['table']! as String;
    final id = payload['id']! as String;
    var since = mark;
    for (var attempt = 0; ; attempt++) {
      if (attempt > 0) {
        since = await _deletionsMark();
      }
      final sent = (payload['expected_version']! as num).toInt();
      try {
        final row = await _remote.updateRow(
          table,
          id,
          expectedVersion: sent,
          changes: Map<String, Object?>.from(payload['changes']! as Map),
        );
        await _applyUpdateResult(
          entry.seq,
          table,
          id,
          row,
          sentVersion: sent,
          mark: since,
        );
        return;
      } on RemoteException catch (e) {
        if (!_isVersionConflict(e)) {
          rethrow;
        }
        if (attempt >= conflictRetryMax) {
          rethrow; // 상한을 넘었다: 바깥이 failed VERSION_CONFLICT 로 표시한다
        }
        final fromDetails = serverRowOf(e);
        late ConflictResolution resolution;
        var deadRuns = <String>{};
        var lost = <String, Object?>{};
        var keptTheirs = false; // 덮이는 남의 글을 새로 보관했다
        var keptMine = false; // 진 내 글을 새로 보관했다
        var myOwn = false;
        late JsonRow compared; // 견준 서버 행 (내 값을 입히기 전)
        final stored = await _storeServerRows(
          seq: entry.seq,
          mark: since,
          rereadIfOlder: true,
          read: (reread) async {
            final server = reread == 0 && fromDetails != null
                ? fromDetails
                : await _remote.fetchRow(table, id);
            if (server == null) {
              throw const RemoteException(status: 404, message: 'NOT_FOUND');
            }
            compared = server;
            // 앞선 보내기가 반영되고 응답만 잃었으면: 한 번 올라 있고 내가 보낸 값이 모두 그대로다.
            myOwn =
                entry.attempts > 0 &&
                server['version'] == sent + 1 &&
                (payload['changes']! as Map).entries.every(
                  (change) => _sameColumn(
                    change.key as String,
                    server[change.key],
                    change.value,
                  ),
                );
            // 실행이 켜져 있는지는 트랜잭션 밖에서 본다.
            deadRuns = await _deadRuns([
              payload,
              for (final other in await _pendingAfter(entry.seq)) other.payload,
            ]);
            resolution = resolveFieldConflict(
              base: Map<String, Object?>.from(payload['base']! as Map),
              mine: Map<String, Object?>.from(payload['changes']! as Map),
              server: server,
              autosave: _typingNow(payload, deadRuns),
            );
            // 서버 행(오류 details 가 일부 열만 줄 수도 있다)을 로컬 행 위에 얹는다. 내가 다시 적용할 값은 아래에서 입히고,
            // 뒤의 보류 변경은 저장할 때 다시 입힌다.
            final current = await _store.getRow(table, id);
            return [
              (table: table, id: id, row: {...?current, ...server}),
            ];
          },
          also: (rows, later) async {
            // 같은 행의 쌓인 수정을 한 번에 본다: 글은 뒤의 수정이 견주지 않고 덮지 않는다 (Q178).
            final settled = await _settleTextChain(
              seq: entry.seq,
              table: table,
              id: id,
              head: payload,
              later: later,
              server: compared,
              deadRuns: deadRuns,
              resolution: resolution,
            );
            lost = settled.lost;
            var strippedReminders = false;
            if (table == 'tasks') {
              strippedReminders = await _settleSchedule(
                seq: entry.seq,
                id: id,
                head: payload,
                server: compared,
                resolution: resolution,
              );
            }
            final theirs = _textOf(table, id, settled.overwritten);
            keptTheirs =
                theirs != null &&
                await _holdText(table, id, theirs, fromOther: true);
            if (table == 'checklist_items' &&
                await _holdDeletedTitle(id, payload, later, compared)) {
              keptTheirs = true;
            }
            rows[0] = (
              table: table,
              id: id,
              row: resolution.localRow(rows.single.row!),
            );
            final serverVersion = (rows.single.row!['version']! as num).toInt();
            for (final other in await _laterUpdates(entry.seq, table, id)) {
              await _store.replaceQueueEntry(
                other.seq,
                payload: {...other.payload, 'expected_version': serverVersion},
              );
            }
            await _bumpLaterRpcs(
              entry.seq,
              table,
              id,
              serverVersion,
              server: compared,
            );
            if (myOwn && table == 'tasks') {
              await _bumpLaterTrash(entry.seq, id, from: sent, to: sent + 1);
            }
            if (resolution.resend.isEmpty) {
              await _store.removeQueueEntry(entry.seq);
            } else {
              payload = {
                ...payload,
                'expected_version': serverVersion,
                'changes': resolution.resend,
                'base': {
                  for (final field in resolution.resend.keys)
                    field: compared[field],
                },
              };
              if (!resolution.resend.keys.any(scheduleBundleColumns.contains)) {
                payload.remove(_scheduleBaseKey);
              }
              if (!resolution.resend.containsKey('reminders')) {
                payload.remove(_reminderBaseKey);
              }
              if (strippedReminders) {
                payload = _withoutReminders(payload);
              }
              await _store.replaceQueueEntry(entry.seq, payload: payload);
            }
            // 진 글은 마지막 것만 보관한다. 비었거나 서버와 같으면 보관하지 않는다 (§8.3).
            final text = _textOf(table, id, lost);
            keptMine = text != null && await _holdText(table, id, text);
          },
        );
        if (!stored) {
          throw const RemoteException.network('stale server row');
        }
        // 일괄로 바꾼 칸을 서버 값이 이겼으면 그 할 일은 바꾸지 못한 것이다.
        final asked = entry.payload['changes']! as Map;
        if (resolution.serverWins.any(asked.containsKey)) {
          _missBulk(entry);
        }
        final told =
            payload[_reportedKey] == true &&
            !keptMine &&
            resolution.serverWins.every(_textFieldsOf(table).contains);
        if ((resolution.notice && !told) || keptTheirs) {
          _notice(SyncNoticeKind.changedElsewhere, table: table, rowId: id);
          // 듣는 화면이 없으면 알린 것이 아니다: 뒤에서 다시 알린다.
          if (table == 'tasks' && _notices.hasListener) {
            await _markSwitchTold(entry.seq, id);
          }
        }
        if (resolution.resend.isEmpty) {
          return; // 보낼 것이 없다: 항목을 끝낸다
        }
      }
    }
  }

  /// 이 항목을 지우는 저장이 남이 바꾼 제목까지 지우면 그 제목을 보관한다 (00 §8.3). 새로 보관했으면 true.
  Future<bool> _holdDeletedTitle(
    String id,
    JsonRow head,
    List<QueueEntry> later,
    JsonRow server,
  ) async {
    final edits = [
      head,
      for (final other in later)
        if (other.kind == queueUpdateRow &&
            other.payload['table'] == 'checklist_items' &&
            other.payload['id'] == id)
          other.payload,
    ];
    if (!edits.any((edit) => (edit['changes']! as Map)['deleted_at'] != null)) {
      return false;
    }
    final mine = [
      for (final edit in edits) ...[
        edit[_fromTitleKey],
        (edit['base']! as Map)['title'],
        (edit['changes']! as Map)['title'],
      ],
    ];
    if (mine.any(
      (title) => title != null && sameText(title, server['title']),
    )) {
      return false;
    }
    final theirs = _textOf('checklist_items', id, {'title': server['title']});
    return theirs != null &&
        await _holdText('checklist_items', id, theirs, fromOther: true);
  }

  /// 글 필드: 지면 내 글을 보관하는 것 (00 §8.3). 목록·태그 이름은 글이 아니다.
  static Set<String> _textFieldsOf(String table) => switch (table) {
    'tasks' => const {'title', 'content'},
    'checklist_items' => const {'title'},
    _ => const {},
  };

  Future<Set<String>> _deadRuns(List<JsonRow> payloads) async {
    final dead = <String>{};
    for (final run in {
      for (final payload in payloads)
        if (payload['autosave'] == true && payload[_runKey] is String)
          payload[_runKey]! as String,
    }) {
      var alive = false;
      try {
        alive = await _runs.isAlive(run);
      } on Object {
        // 알 수 없으면 견주는 쪽.
      }
      if (!alive) {
        dead.add(run);
      }
    }
    return dead;
  }

  /// 켜져 있는 실행이 친 자동 저장인가 (§8.3 예외). 실행 표시가 없는 옛 항목은 지난 실행이다.
  /// [deadRuns] 를 본 뒤에 새로 들어온 항목의 실행은 방금 친 것이라 켜져 있다.
  static bool _typingNow(JsonRow payload, Set<String> deadRuns) =>
      payload['autosave'] == true &&
      payload[_runKey] is String &&
      !deadRuns.contains(payload[_runKey]);

  /// 충돌한 수정([head])과 뒤에 선 같은 행의 수정([later])을 한 번에 판정해, 진 글 필드를 모두에게서 뺀다
  /// ([resolution] 도 고친다). 트랜잭션 안에서 부른다. 돌려주는 값은 `lost`(진 필드 → 내가 마지막에 쓴 값)와
  /// `overwritten`(치는 글에 덮이는 필드 → 서버 값).
  Future<({Map<String, Object?> lost, Map<String, Object?> overwritten})>
  _settleTextChain({
    required int seq,
    required String table,
    required String id,
    required JsonRow head,
    required List<QueueEntry> later,
    required JsonRow server,
    required Set<String> deadRuns,
    required ConflictResolution resolution,
  }) async {
    final fields = {
      ..._textFieldsOf(table),
      if (table == 'tasks') ...chainValueFields,
    };
    if (fields.isEmpty) {
      return (lost: <String, Object?>{}, overwritten: <String, Object?>{});
    }
    QueuedEdit edit(JsonRow payload, {required bool afterModeSwitch}) {
      final changes = Map<String, Object?>.from(payload['changes']! as Map);
      if (afterModeSwitch) {
        changes.remove('content'); // 모드 전환이 본문을 바꾼 뒤의 값은 서버와 다른 것이 정상이다
      }
      return (
        base: Map<String, Object?>.from(payload['base']! as Map),
        changes: changes,
        typingNow: _typingNow(payload, deadRuns),
      );
    }

    final chain = [edit(head, afterModeSwitch: false)];
    final switches = <QueueEntry>[]; // 다른 곳이 바꾼 본문 위에 올리면 안 되는 전환
    final compared = <QueueEntry, Set<String>>{}; // 뒤 항목 → 판정에 든 글 필드
    var switched = false;
    for (final other in later) {
      final payload = other.payload;
      if (other.kind == queueRpc &&
          payload['name'] == _modeSwitchRpcName &&
          (payload['target'] as Map?)?['id'] == id) {
        switched = true;
        if (_contentMoved(payload, chain, server)) {
          switches.add(other);
        }
      } else if (other.kind == queueUpdateRow &&
          payload['table'] == table &&
          payload['id'] == id) {
        final next = edit(payload, afterModeSwitch: switched);
        chain.add(next);
        compared[other] = fields.intersection(next.changes.keys.toSet());
      }
    }
    final verdict = judgeTextChain(
      chain: chain,
      server: server,
      fields: fields,
    );
    // 다른 곳에서 지운 항목: 내 이름을 지워진 행에 붙이면 어디에도 보이지 않는다. 진 글로 다룬다 (00 §8.3).
    // 내가 함께 지운 항목은 빼고, 서버 제목과 같으면 보관할 것이 없다.
    final titles = [
      for (final edit in chain)
        if (edit.changes.containsKey('title')) edit.changes['title'],
    ];
    if (table == 'checklist_items' &&
        server['deleted_at'] != null &&
        !chain.any((edit) => edit.changes['deleted_at'] != null) &&
        titles.isNotEmpty &&
        !sameText(titles.last, server['title'])) {
      verdict.kept.remove('title');
      verdict.overwritten.remove('title');
      verdict.lost['title'] = titles.last;
    }
    for (final other in switches) {
      await _store.replaceQueueEntry(
        other.seq,
        payload: {...other.payload, _staleSwitchKey: true},
      );
    }
    // 글 필드의 안내는 진 것만이다. 서버 값이 고치기 전 값과 모양만 다르면(줄바꿈, 없음·빈 글) 남의 변경이 아니니 다시 보낸다.
    final headChanges = Map<String, Object?>.from(head['changes']! as Map);
    final headBase = Map<String, Object?>.from(head['base']! as Map);
    for (final field in verdict.kept) {
      resolution.serverWins.remove(field);
      if (headChanges.containsKey(field) &&
          sameText(server[field], headBase[field])) {
        resolution.resend[field] = headChanges[field];
      }
    }
    for (final field in verdict.lost.keys) {
      resolution.resend.remove(field);
      if (field == 'list_id') {
        resolution.resend.remove('parent_id');
      }
      resolution.serverWins.add(field);
    }
    for (final MapEntry(key: other, value: judged) in compared.entries) {
      final drop = judged.intersection(verdict.lost.keys.toSet());
      if (drop.isEmpty) {
        continue;
      }
      // 목록 이동이 지면 함께 바꾼 부모 연결도 뺀다: 다른 목록의 부모를 가리키게 두지 않는다.
      if (drop.contains('list_id')) {
        drop.add('parent_id');
      }
      final changes = Map<String, Object?>.from(
        other.payload['changes']! as Map,
      )..removeWhere((field, _) => drop.contains(field));
      if (changes.isEmpty) {
        await _store.removeQueueEntry(other.seq);
      } else {
        await _store.replaceQueueEntry(
          other.seq,
          payload: {
            ...other.payload,
            'changes': changes,
            'base': Map<String, Object?>.from(other.payload['base']! as Map)
              ..removeWhere((field, _) => drop.contains(field)),
          },
        );
      }
    }
    return (lost: verdict.lost, overwritten: verdict.overwritten);
  }

  /// 할 일 [id] 의 충돌을 방금 알렸다. 남의 본문 때문에 취소될 전환이 뒤에 있으면, 그 전환과 그 뒤의 수정(되돌리기의 본문
  /// 등)이 새로 잃는 글 없이 지기만 할 때는 다시 알리지 않는다 (Q227, Q236).
  Future<void> _markSwitchTold(int afterSeq, String id) =>
      _store.transaction(() async {
        var switched = false;
        for (final other in await _store.queueEntries()) {
          if (other.seq <= afterSeq || !other.isPending) {
            continue;
          }
          final String key;
          if (_isStaleSwitch(other, 'tasks', id)) {
            switched = true;
            key = _toldKey;
          } else if (switched &&
              other.kind == queueUpdateRow &&
              other.payload['table'] == 'tasks' &&
              other.payload['id'] == id) {
            key = _reportedKey;
          } else {
            continue;
          }
          await _store.replaceQueueEntry(
            other.seq,
            payload: {...other.payload, key: true},
          );
        }
      });

  /// 전환 RPC 가 알던 본문(전환 직전의 값, [chain] 의 내 값) 말고 다른 본문이 서버에 있는가.
  static bool _contentMoved(
    JsonRow switchPayload,
    List<QueuedEdit> chain,
    JsonRow server,
  ) {
    if (!server.containsKey('content')) {
      return false;
    }
    final known = [
      if (switchPayload.containsKey(_fromContentKey))
        switchPayload[_fromContentKey],
      for (final edit in chain)
        if (edit.changes.containsKey('content')) ...[
          edit.base['content'],
          edit.changes['content'],
        ],
    ];
    return !known.any((value) => sameText(value, server['content']));
  }

  static bool _isStaleSwitch(QueueEntry entry, String table, String id) {
    final target = entry.payload['target'];
    return entry.kind == queueRpc &&
        entry.payload[_staleSwitchKey] == true &&
        target is Map &&
        target['table'] == table &&
        target['id'] == id;
  }

  /// 같은 행의 뒤쪽 보류 수정들 (순서대로). version 을 올려 주지 않을 전환 뒤의 것은 넣지 않는다.
  Future<List<QueueEntry>> _laterUpdates(
    int afterSeq,
    String table,
    String id,
  ) async {
    final result = <QueueEntry>[];
    for (final other in await _store.queueEntries()) {
      if (other.seq <= afterSeq || !other.isPending) {
        continue;
      }
      if (_isStaleSwitch(other, table, id)) {
        break;
      }
      if (other.kind == queueUpdateRow &&
          other.payload['table'] == table &&
          other.payload['id'] == id) {
        result.add(other);
      }
    }
    return result;
  }

  /// [afterSeq] 뒤에서 할 일 [id] 의 상태를 **처음** 바꾸는 보류 호출이 누를 때 본 상태와 [server] 의 상태가 다른가: 남이 바꾼
  /// 것이다. 그 뒤의 호출이 본 상태는 앞의 내 호출이 만든 것이라 견주지 않는다 (「부모 완료 → 하위 되돌리기」의 되돌리기가 본
  /// 「완료」는 서버에 아직 없다).
  bool _statusMoved(
    Iterable<QueueEntry> entries,
    int afterSeq,
    String id,
    Map<Object?, Object?> server,
  ) {
    if (!server.containsKey('status')) {
      return false;
    }
    for (final entry in entries) {
      if (entry.seq <= afterSeq || !entry.isPending || entry.kind != queueRpc) {
        continue;
      }
      final payload = entry.payload;
      // 부모 완료가 함께 닫는 하위는 누를 때 열려 있었다.
      if ((payload[_closedVersionsKey] as Map?)?.containsKey(id) == true) {
        return server['status'] != 'open';
      }
      final target = payload['target'];
      // 항목 체크(R9)는 보지 않는다: 그 응답이 할 일의 새 version 으로 뒤의 것을 다시 올린다. 적어 두지 않은 옛 상태
      // RPC 는 전처럼 올린다.
      if (payload['name'] == _setStatusRpcName &&
          target is Map &&
          target['table'] == 'tasks' &&
          target['id'] == id) {
        final seen = payload[_seenStatusKey];
        return seen is String && server['status'] != seen;
      }
    }
    return false;
  }

  /// 같은 행을 대상으로 하는 뒤쪽 보류 RPC 들의 기대 version 을 [version] 으로 올린다. 앞의 쓰기(수정·다른 RPC)가 서버에서 version 을
  /// 올렸으므로, 그대로 두면 오프라인에서 쌓인 「완료 → 되돌리기」「수정 → 완료」가 충돌로 읽힌다 (00 §8.1, 4A-2 A46).
  ///
  /// [server] 는 그 행의 서버 값이다(반복이 없는 표는 그 행). 반복 할 일이면 뒤에 선 「닫기」의 version 은 올리지 않는다
  /// (§5.9.7): R1 은 `p_repeat_result` 없는 닫기로 시리즈를 통째로 닫는다. 올리지 않은 닫기는 충돌로 돌아와 되돌리고 안내한다.
  /// 뒤의 내 수정이 반복을 지우면 그 수정이 반영된 서버 값으로 다시 불려 그때 올라간다. 다른 행의 닫기에 얹혀 닫는 것은
  /// version 이 막지 못하므로 그 자리에서 뺀다 ([_keepLaterRepeatingOpen]).
  Future<void> _bumpLaterRpcs(
    int afterSeq,
    String table,
    String id,
    int version, {
    required Map<Object?, Object?> server,
    bool ownStatus = false,
  }) async {
    final repeating = table == 'tasks' && _isRepeating(server);
    // 닫힌 할 일에 건너뛰기를 올려 주면 완료된 채 날짜가 옮겨진다: 올리지 않아 충돌로 돌아오게 한다.
    final closed = table == 'tasks' && (server['status'] ?? 'open') != 'open';
    if (repeating) {
      await _keepLaterRepeatingOpen(afterSeq, id, server);
    }
    final entries = await _store.queueEntries();
    // 남이 상태를 바꿨으면 뒤의 상태 RPC 를 올리지 않아 충돌로 돌아오게 한다 (Q225).
    final moved =
        !ownStatus &&
        table == 'tasks' &&
        _statusMoved(entries, afterSeq, id, server);
    // 내 상태 호출이 들어간 직후의 상태는 내가 만든 것이다: 뒤의 첫 상태 호출이 견줄 상태를 그것으로 바꾼다. 누를 때
    // 화면의 상태는 낡았을 수 있어(보류 중인 되돌리기가 화면에서 잠깐 빠진 사이의 누름) 그대로 두면 거짓 취소된다.
    var rebase = ownStatus && server.containsKey('status');
    for (final other in entries) {
      if (other.seq <= afterSeq || !other.isPending || other.kind != queueRpc) {
        continue;
      }
      if (_isStaleSwitch(other, table, id)) {
        break;
      }
      // 뒤에 선 내 부모 완료가 이 하위를 함께 닫는다: 그 뒤의 호출이 본 상태는 그 완료의 결과라 여기서 바꾸지 않는다.
      if (table == 'tasks' &&
          (other.payload[_closedVersionsKey] as Map?)?.containsKey(id) ==
              true) {
        rebase = false;
      }
      final target = other.payload['target'];
      final args = other.payload['args'];
      if (target is Map &&
          target['table'] == table &&
          target['id'] == id &&
          args is Map &&
          args.containsKey('p_expected_version')) {
        if (moved && other.payload['name'] == _setStatusRpcName) {
          continue;
        }
        if ((repeating && _closesWholeTask(other.payload)) ||
            (closed && other.payload['name'] == _repeatScopeRpcName)) {
          continue;
        }
        final rebased = rebase && other.payload['name'] == _setStatusRpcName;
        if (rebased) {
          rebase = false;
        }
        await _store.replaceQueueEntry(
          other.seq,
          payload: {
            ...other.payload,
            if (rebased) _seenStatusKey: server['status'],
            'args': {
              ...Map<String, Object?>.from(args),
              'p_expected_version': version,
            },
          },
        );
      }
    }
  }

  /// 다음 회차 없이 할 일을 닫는 R1 호출인가.
  static bool _closesWholeTask(JsonRow payload) {
    final args = payload['args']! as Map;
    return payload['name'] == _setStatusRpcName &&
        args['p_new_status'] != 'open' &&
        args['p_repeat_result'] == null;
  }

  /// 충돌로 돌아온 R1·R9 가 실은 내 앞선 시도의 결과이면(응답 유실) 뒤 휴지통 보내기를 올린다. [rows] 는 `표/id` 별 서버 행.
  Future<void> _bumpTrashAfterLostRpc(
    QueueEntry entry,
    Map<String, JsonRow?> rows, {
    required bool reachedGoal,
  }) async {
    final args = entry.payload['args'];
    final target = entry.payload['target'];
    if (args is! Map || target is! Map) {
      return;
    }
    final expected = (args['p_expected_version'] as num?)?.toInt();
    final targetRow = rows['${target['table']}/${target['id']}'];
    if (entry.payload['name'] == _checkRpcName) {
      if (expected != null &&
          targetRow != null &&
          targetRow['is_checked'] == args['p_is_checked'] &&
          targetRow['version'] == expected + 1) {
        final taskId = entry.payload['task_id'] as String?;
        final task = rows['tasks/$taskId'];
        if (taskId != null && task != null) {
          await _bumpTrashAfterCheck(entry, taskId, task);
        }
      }
      return;
    }
    if (!reachedGoal || target['table'] != 'tasks') {
      return;
    }
    if (expected != null && targetRow?['version'] == expected + 1) {
      await _bumpLaterTrash(
        entry.seq,
        target['id']! as String,
        from: expected,
        to: expected + 1,
      );
    }
    // 함께 닫은 하위 할 일: 닫기는 한 번 올린다.
    final effect = entry.payload['effect'];
    for (final ref
        in (effect is Map ? effect['changed'] as List? : null) ?? const []) {
      final row = ref is Map ? rows['${ref['table']}/${ref['id']}'] : null;
      if (ref is Map && ref['table'] == 'tasks' && row != null) {
        final version = (row['version']! as num).toInt();
        final childId = ref['id']! as String;
        // 대상 행은 위에서 올렸다(기록에 없다). 하위는 닫기 전에 적어 둔 값에서 하나 오른 것일 때만 내 것이다.
        final closedFrom = await _recordedVersion(
          entry.seq,
          _closedVersionsKey,
          childId,
        );
        if (closedFrom != version - 1) {
          continue;
        }
        await _bumpLaterTrash(
          entry.seq,
          childId,
          from: version - 1,
          to: version,
        );
      }
    }
  }

  /// R9 가 부모를 올린 만큼(`task_bump`: 되돌림·진행률·완료 각각 1) 뒤 휴지통 보내기를 올린다.
  Future<void> _bumpTrashAfterCheck(
    QueueEntry entry,
    String taskId,
    JsonRow task,
  ) async {
    final bump = (entry.payload['task_bump'] as num?)?.toInt() ?? 0;
    if (bump == 0 ||
        !await _sameUserFields(
          entry.seq,
          taskId,
          task,
          except: const {'status', 'progress'},
        )) {
      return;
    }
    final version = (task['version']! as num).toInt();
    await _bumpLaterTrash(entry.seq, taskId, from: version - bump, to: version);
  }

  /// R1 가 성공했다: 서버가 돌려준 대상 행의 version 을 뒤 보류 항목(수정·RPC)의 기대 version 으로 올리고 로컬 행의 version 도 맞춘다.
  /// 뒤의 **수정**과 로컬 version 은 그 version 이 내 RPC 만큼 오른 것일 때만 올린다 ([_isOwnRpcVersion], 00 §8.3).
  /// 돌려준 값에 행이 없으면(다른 RPC) 아무것도 하지 않는다.
  Future<void> _applyRpcResult(QueueEntry entry, Object? result) async {
    final target = entry.payload['target'];
    final task = result is Map ? result['task'] : null;
    if (target is! Map || task is! Map || task['version'] is! num) {
      await _bumpAfterTagRpc(entry);
      return;
    }
    final table = target['table']! as String;
    final id = target['id']! as String;
    final version = (task['version']! as num).toInt();
    final args = entry.payload['args'];
    final from = args is Map
        ? (args['p_expected_version'] as num?)?.toInt()
        : null;
    await _store.transaction(() async {
      if (entry.payload['name'] == _repeatScopeRpcName) {
        await _settleSkipMask(entry, table, id, task);
      }
      // 다시 보낸 R10 은 지금 행을 돌려준다: 남이 일정을 바꿨으면 뒤의 일정 수정이 그것과 견주게 둔다.
      if (table == 'tasks' && await _scheduleMoved(entry.seq, id, task)) {
        return;
      }
      // 남의 수정이 섞였으면 두어, 뒤의 수정이 충돌에서 견준다.
      if (from == null ||
          _isOwnRpcVersion(entry, from, Map<String, Object?>.from(task))) {
        await _bumpOwnVersion(
          entry.seq,
          table,
          id,
          from: from ?? version - 1,
          to: version,
          server: task,
        );
      }
      await _bumpLaterRpcs(
        entry.seq,
        table,
        id,
        version,
        server: Map<String, Object?>.from(task),
        ownStatus:
            entry.payload['name'] == _setStatusRpcName &&
            (from == null ||
                _isOwnRpcVersion(entry, from, Map<String, Object?>.from(task))),
      );
      if (table == 'tasks') {
        await _bumpTrashAfterRpc(entry, id, Map<String, Object?>.from(task));
      }
    });
    // 같이 닫힌 하위 할 일: 서버가 그 version 도 올렸다. 뒤에 그 행의 보류 쓰기가 있으면(오프라인에서 완료 칸의 체크를 푼 경우 등)
    // 새 version 을 다시 읽어 맞춘다. 읽기가 실패하면 그대로 두고, 그 쓰기가 충돌로 돌아오면 충돌 처리가 맡는다.
    final children = result is Map ? result['completedChildIds'] : null;
    for (final child in children is List ? children : const []) {
      if (child is! String) {
        continue;
      }
      try {
        final row = await _remote.fetchRow(table, child);
        final childVersion = row?['version'];
        if (childVersion is num) {
          await _store.transaction(() async {
            // 뒤에 선 것이 있는지는 읽은 **뒤에** 본다: 읽는 사이에 누른 되돌리기도 여기에 든다.
            final later = await _pendingAfter(entry.seq);
            final waiting = later.any(
              (other) =>
                  (other.kind == queueUpdateRow &&
                      other.payload['table'] == table &&
                      other.payload['id'] == child) ||
                  (other.kind == queueRpc &&
                      (other.payload['target'] as Map?)?['id'] == child) ||
                  (other.kind == queueTrashTasks &&
                      (other.payload['task_ids']! as List).contains(child)),
            );
            if (!waiting) {
              // 서버 행을 받는다. version 이 뒤처진 채면 당겨오기 전에 누른 되돌리기가 충돌로 버려진다.
              await _applyRow(table, row!, later);
              // 대기 중인 삭제(아직 대기열에 없다)는 함께 닫은 것만큼 올려 준다 (A51).
              final closed = await _recordedVersion(
                entry.seq,
                _closedVersionsKey,
                child,
              );
              final sent = await _recordedVersion(
                entry.seq,
                _sentVersionsKey,
                child,
              );
              final from = childVersion.toInt() - 1;
              if (closed == from || sent == from) {
                await _bumpLaterTrash(
                  entry.seq,
                  child,
                  from: from,
                  to: childVersion.toInt(),
                  shownOnly: closed != from,
                );
              }
              return;
            }
            if (await _scheduleMoved(entry.seq, child, row!)) {
              return;
            }
            // 서버는 하위의 version 을 보지 않고 닫는다. 닫기 전에 적어 둔 값에서 하나 오른 것일 때만 내 것이다: 그보다 많이
            // 올랐으면 남의 수정이 섞인 것이다. 다시 읽은 값에서 1 을 빼는 것으로는 닫은 **뒤의** 수정을 가리지 못한다.
            final closedFrom = await _recordedVersion(
              entry.seq,
              _closedVersionsKey,
              child,
            );
            final mine = closedFrom == childVersion.toInt() - 1;
            if (mine) {
              await _bumpOwnVersion(
                entry.seq,
                table,
                child,
                from: childVersion.toInt() - 1,
                to: childVersion.toInt(),
                server: row,
              );
            }
            await _bumpLaterRpcs(
              entry.seq,
              table,
              child,
              childVersion.toInt(),
              server: row,
              // 닫았다고 돌려준 하위의 상태는 내가 만든 것이다. 그 뒤 남이 바꿨으면 version 이 둘 올라 아래에 걸리지 않는다.
              ownStatus:
                  await _recordedVersion(
                    entry.seq,
                    _closedVersionsKey,
                    child,
                  ) ==
                  childVersion.toInt() - 1,
            );
            // 보낸 때의 값에서 하나 올랐으면 그 사이 남의 수정이 없다: 뒤의 삭제는 그대로 들어간다.
            if (mine ||
                await _recordedVersion(entry.seq, _sentVersionsKey, child) ==
                    childVersion.toInt() - 1) {
              await _bumpLaterTrash(
                entry.seq,
                child,
                from: childVersion.toInt() - 1,
                to: childVersion.toInt(),
                shownOnly: !mine,
              );
            }
          });
        }
      } on RemoteException {
        // 네트워크 오류 등: 위 설명대로 그대로 둔다.
      }
    }
  }

  /// 수정이 서버에 반영됐다: 서버가 돌려준 행(트리거가 올린 version, T7 보정 결과 포함)을 로컬 행에 반영하고 그 항목을 뺀다.
  /// 같은 행의 뒤 보류 수정은 기대 version 을 서버 version 으로 올려 충돌 없이 둘 다 반영되게 하고(00 §8.1),
  /// 그 변경을 화면에 다시 입혀 둔다. [mark] 는 보내기 전의 삭제 기록 커서다 (Q151).
  ///
  /// 응답을 기다리는 사이 더 새 행(다른 기기의 글)을 당겨왔으면 로컬은 내 값이 덮인 채 version 만 새것이다. 그대로 두면
  /// 뒤의 저장이 견주지 않고 남의 글을 덮는다 (00 §8.3). 그래서 그보다 앞선 version 을 기대하는 뒤 수정은 응답의 version 으로
  /// 내려 충돌에서 견주게 하고, 로컬 행은 서버가 확인해 준 행으로 되돌리며 그 표의 당겨오기 커서도 그 행의 때로 되돌려
  /// 더 새 행을 다시 받는다. 대기열에서 빼는 것도 같은 트랜잭션이다: 사이에 당겨오기가 끼면 이미 보낸 값이 새 행 위에
  /// 다시 덮인다.
  Future<void> _applyUpdateResult(
    int seq,
    String table,
    String id,
    JsonRow serverRow, {
    required int sentVersion,
    required String? mark,
  }) async {
    final version = (serverRow['version']! as num).toInt();
    final stored = await _storeServerRows(
      seq: seq,
      mark: mark,
      rereadIfOlder: false,
      read: (reread) async => [
        (
          table: table,
          id: id,
          row: reread == 0 ? serverRow : await _remote.fetchRow(table, id),
        ),
      ],
      // 뒤 보류 쓰기의 기대 version 올리기와 행 넣기가 한 트랜잭션이다: 사이에 끼는 지우기·당겨오기가 반쪽만 보지 않는다.
      also: (rows, _) async {
        final row = rows.single.row;
        // 응답에 남의 일정이 섞였으면 올리지 않는다(뒤의 일정 수정이 충돌에서 견준다). 앞선 값 내리기, 로컬 되돌리기,
        // 대기열에서 빼기는 그래도 한다.
        final moved =
            table == 'tasks' &&
            row != null &&
            await _scheduleMoved(seq, id, row);
        await _bumpLaterEdits(
          seq,
          table,
          id,
          from: sentVersion,
          to: version,
          raise: !moved,
          lowerAhead: true,
        );
        if (!moved) {
          await _bumpLaterRpcs(
            seq,
            table,
            id,
            version,
            server: row ?? serverRow,
          );
          if (table == 'tasks') {
            await _bumpLaterTrash(seq, id, from: sentVersion, to: version);
            await _raiseRecords(id, sentVersion, version, server: row);
          }
          if (table == 'checklist_items') {
            await _bumpReverts(seq, id, sentVersion, version);
          }
        }
        final local = await _store.getRow(table, id);
        if (local != null && row != null && _versionOf(local) > version) {
          await _noteSwitchedAway(table, local, row, await _pendingAfter(seq));
          await _store.putRow(table, row); // 뒤의 보류 변경은 바로 이어서 다시 입힌다
          await _rewindCursor(table, row['changed_at']);
        }
        await _store.removeQueueEntry(seq);
      },
    );
    if (!stored) {
      throw const RemoteException.network('stale server row');
    }
  }

  /// 다음 당겨오기가 [changedAt] 뒤의 행을 다시 받게 커서를 되돌린다 (커서가 이미 지나간 행은 다시 오지 않는다).
  /// 트랜잭션 안에서 부른다: 그때 돌던 당겨오기는 커서가 바뀐 것을 보고 다시 읽는다 (00 §8.2).
  Future<void> _rewindCursor(String table, Object? changedAt) async {
    final cursor = await _store.cursor(table);
    if (cursor != null &&
        changedAt is String &&
        compareTimestamps(changedAt, cursor) < 0) {
      await _store.setCursor(table, changedAt);
    }
  }

  /// R4 `trash_tasks` 와 모든 RPC 보내기. `VERSION_CONFLICT` 이면 **다시 계산해 보내지 않는다** (00 §8.3):
  /// 서버 행으로 로컬을 바꾸고 안내하며 항목은 `failed` 가 아니라 끝난 것으로 지운다. 단 클라이언트가 만든 ID 가 없는 호출은
  /// 서버 행이 이미 목표 상태면 성공으로 보고 안내하지 않는다 (재전송, Q60 (4)).
  Future<void> _sendWithRpcConflict(
    QueueEntry entry,
    String? mark,
    Future<Object?> Function() send,
  ) async {
    try {
      await send();
    } on RemoteException catch (e) {
      if (!_isVersionConflict(e)) {
        rethrow;
      }
      await _handleRpcConflict(entry, e, mark);
    }
  }

  Future<void> _handleRpcConflict(
    QueueEntry entry,
    RemoteException e,
    String? mark,
  ) async {
    final payload = entry.payload;
    final target = payload['target'] as Map?;
    final effect = (payload['effect'] as Map?) ?? const {};
    List<Map<String, Object?>> refs(String key) => [
      for (final item in (effect[key] as List?) ?? const [])
        Map<String, Object?>.from(item as Map),
    ];
    final inserted = refs('inserted');
    final restorable = <Map<String, Object?>>[
      if (target != null) {'table': target['table'], 'id': target['id']},
      ...refs('changed'),
      ...refs('deleted'),
    ];
    // 서버 행: 오류 details 에 있으면 그것(대상 행), 나머지는 다시 읽는다. 다시 읽기가 실패하면(네트워크) 오류가 그대로 나가
    // 항목은 보류로 남는다 — 서버 RPC 는 원자적이라 다시 보내도 충돌로 돌아온다 (Q60).
    final fromDetails = serverRowOf(e);
    Future<List<_ServerRow>> read(int reread) async {
      final server = <String, _ServerRow>{};
      for (final ref in restorable) {
        final table = ref['table']! as String;
        final rowId = ref['id']! as String;
        final mapKey = '$table/$rowId';
        if (server.containsKey(mapKey)) {
          continue;
        }
        server[mapKey] = (
          table: table,
          id: rowId,
          row:
              reread == 0 &&
                  fromDetails != null &&
                  fromDetails[keyColumnOf(table)] == rowId
              ? fromDetails
              : await _remote.fetchRow(table, rowId),
        );
      }
      return server.values.toList();
    }

    var reachedGoal = false;
    final goal = RpcGoal.fromJson(payload['goal']);
    final stored = await _storeServerRows(
      seq: entry.seq,
      mark: mark,
      read: read,
      rereadIfOlder: true,
      also: (rows, later) async {
        final byKey = {
          for (final item in rows) '${item.table}/${item.id}': item.row,
        };
        final targetRow = target == null
            ? null
            : byKey['${target['table']}/${target['id']}'];
        final isSkip = payload['name'] == _repeatScopeRpcName;
        reachedGoal = isSkip
            ? _skipReached(payload, byKey)
            : inserted.isEmpty &&
                  goal != null &&
                  targetRow != null &&
                  [
                    for (final ref in refs('changed'))
                      byKey['${ref['table']}/${ref['id']}'],
                  ].every((row) => row != null && goal.matches(row));
        if (isSkip) {
          final id = target!['id']! as String;
          final expected =
              ((payload['args']! as Map)['p_expected_version'] as num).toInt();
          if (!reachedGoal) {
            // 뒤의 일정 수정은 이 건너뛰기 위에 만든 것이라 함께 버린다.
            await _dropScheduleEdits([
              for (final other in later)
                if (_isScheduleEdit(other, id)) other,
            ]);
          } else if (entry.attempts > 0 &&
              targetRow?['version'] == expected + 1) {
            // 앞선 보내기가 반영되고 응답만 잃었다: 뒤의 쓰기(두 번째 건너뛰기 등)가 그 version 을 잇는다.
            await _bumpExpected(
              entry.seq,
              id,
              from: expected,
              to: expected + 1,
            );
            await _bumpSkipItems(entry);
          }
        }
        // 앞선 보내기가 반영되고 응답만 잃은 R1·R9 는 뒤 휴지통 보내기의 기대 version 을 맞춘다.
        if (entry.attempts > 0) {
          await _bumpTrashAfterLostRpc(entry, byKey, reachedGoal: reachedGoal);
        }
        if (!reachedGoal) {
          for (final ref in inserted) {
            await _store.deleteRow(
              ref['table']! as String,
              ref['id']! as String,
            ); // 서버에 없는 사본은 로컬에서 지운다
          }
        }
        if (payload['name'] == _modeSwitchRpcName && targetRow != null) {
          await _compareEditsAfterSwitch(entry, targetRow);
        }
        if (!reachedGoal) {
          await _holdUnderFailedSwitch(entry, rows);
        }
        // 행 저장과 항목 지우기가 한 트랜잭션이다: 사이에 당겨오기가 끼면 끝난 삭제를 다시 입힌다.
        await _store.removeQueueEntry(entry.seq);
      },
    );
    if (!stored) {
      throw const RemoteException.network('stale server row');
    }
    if (entry.kind == queueTrashTasks && !reachedGoal) {
      await _store.transaction(() => _reattach(payload));
    }
    // 앞 충돌이 이미 알린 전환은 취소만 한다 (Q227).
    final told =
        payload['name'] == _modeSwitchRpcName && payload[_toldKey] == true;
    if (!reachedGoal) {
      _missBulk(entry);
    }
    if (!reachedGoal && !told) {
      _notice(
        SyncNoticeKind.changedElsewhere,
        table: target?['table'] as String?,
        rowId: target?['id'] as String?,
      );
    }
  }

  /// 체크리스트 전환이 충돌로 끝났고 서버 본문이 전환 직전의 것이 아니면, 전환 뒤의 본문 수정은 그 남의 본문을 모르고 썼을 수
  /// 있다: 당겨온 뒤에도 앞의 보류 수정이 화면에 내 글을 덮어 둔다. 그 수정은 기대 version 이 남의 본문을 품었으니 그 앞에 두어
  /// 충돌에서 견주게 한다 (00 §8.3). 남의 본문을 보고 쓴 것은 고치기 전 값이 서버 값과 같아 그대로 다시 간다.
  /// 트랜잭션 안에서 부른다.
  Future<void> _compareEditsAfterSwitch(
    QueueEntry entry,
    JsonRow server,
  ) async {
    final from = entry.payload[_fromContentKey];
    if (from == null ||
        !server.containsKey('content') ||
        sameText(server['content'], from)) {
      return;
    }
    final version = _versionOf(server);
    final id = server['id']! as String;
    for (final other in await _laterUpdates(entry.seq, 'tasks', id)) {
      final changes = other.payload['changes']! as Map;
      final expected = (other.payload['expected_version']! as num).toInt();
      if (changes.containsKey('content') && expected >= version) {
        await _store.replaceQueueEntry(
          other.seq,
          payload: {
            ...other.payload,
            'expected_version': version - 1,
            _reportedKey: true,
          },
        );
      }
    }
  }

  /// 항목의 로컬 변경을 되돌린다: 넣은 행은 지우고, 바꾼 행은 서버 행으로 복원한다. 그리고 「저장 못 함」 안내.
  ///
  /// - [strict] 가 거짓(메모리 DB 모드의 보내기 실패, Q62): 서버에 닿지 못하면 고치기 전 값 `base` 로 되돌린다.
  /// - 참(서버의 거절, 00 §8.3): 서버 행을 읽지 못하면 아무것도 바꾸지 않고 false. 서버에 없는 행은 로컬에서 지운다 (영구 삭제된 것은
  ///   되살리지 않는다). [held] 가 있으면 항목을 지우지 않고 그 글을 보관한다.
  Future<bool> _revert(
    QueueEntry entry, {
    String? code,
    bool strict = false,
    Map<String, Object?>? held,
  }) async {
    final payload = entry.payload;
    Future<JsonRow?> tryFetch(String table, String id) async {
      try {
        return await _remote.fetchRow(table, id);
      } on Object {
        if (strict) {
          rethrow;
        }
        return null;
      }
    }

    // 넣은 할 일이 거절됐으면 안내를 행 지우기보다 먼저 낸다: 그 행을 연 상세가 「행이 사라짐」보다 먼저 거절을 알아 안내를 보이고 나서 닫힌다 (4B-2 Q125).
    final noticeFirst = entry.kind == queueInsertTask;
    if (noticeFirst) {
      _notice(
        SyncNoticeKind.saveFailed,
        table: entry.rejectedTable,
        rowId: entry.rejectedRowId,
        code: code,
      );
    }

    // 다시 읽을 서버 행.
    final refs = <({String table, String id})>[];
    switch (entry.kind) {
      case queueUpdateRow || queueDeleteRow:
        refs.add((
          table: payload['table']! as String,
          id: payload['id']! as String,
        ));
      case queueTrashTasks || queueRpc:
        final effect = (payload['effect'] as Map?) ?? const {};
        for (final key in ['changed', 'deleted']) {
          for (final item in (effect[key] as List?) ?? const []) {
            final ref = item as Map;
            refs.add((
              table: ref['table']! as String,
              id: ref['id']! as String,
            ));
          }
        }
    }
    final stored = await _storeServerRows(
      seq: entry.seq,
      mark: await _deletionsMark(),
      rereadIfOlder: true,
      read: (_) async => [
        for (final ref in refs)
          (
            table: ref.table,
            id: ref.id,
            row: await tryFetch(ref.table, ref.id),
          ),
      ],
      also: (rows, later) async {
        switch (entry.kind) {
          case queueInsertTask:
            await _store.deleteRow('tasks', payload['id']! as String);
          case queueInsertRow:
            final table = payload['table']! as String;
            await _store.deleteRow(
              table,
              keyOf(table, Map<String, Object?>.from(payload['row']! as Map)),
            );
          case queueUpdateRow:
            // 서버에 닿지 못했으면 고치기 전 값으로. 그사이 지워진 행은 다시 만들지 않는다.
            final table = payload['table']! as String;
            final local = await _store.getRow(table, payload['id']! as String);
            if (!strict && rows.single.row == null && local != null) {
              await _store.putRow(table, {
                ...local,
                ...Map<String, Object?>.from(payload['base']! as Map),
              });
            }
          case queueTrashTasks || queueRpc:
            final effect = (payload['effect'] as Map?) ?? const {};
            for (final item in (effect['inserted'] as List?) ?? const []) {
              final ref = item as Map;
              await _store.deleteRow(
                ref['table']! as String,
                ref['id']! as String,
              );
            }
          case queueUpsertRows:
            final table = payload['table']! as String;
            for (final id in (payload['created'] as List?) ?? const []) {
              await _store.deleteRow(table, id as String);
            }
            for (final item in (payload['previous'] as List?) ?? const []) {
              final prev = item as Map;
              final local = await _store.getRow(table, prev['id']! as String);
              if (local != null) {
                await _store.putRow(table, {
                  ...local,
                  'sort_order': prev['sort_order'],
                });
              }
            }
        }
        if (strict) {
          // 서버에 없는 행은 지운다. 아직 넣는 중이거나 화면에 남긴 행은 서버에 없는 것이 당연하다.
          final unsent = {
            for (final other in await _store.queueEntries())
              if (other.seq != entry.seq && other.kind == queueInsertTask)
                other.payload['id']
              else if (other.seq != entry.seq && other.kind == queueInsertRow)
                (other.payload['row'] as Map?)?['id'],
          };
          for (final item in rows) {
            if (item.row == null && !unsent.contains(item.id)) {
              await _store.deleteRow(item.table, item.id);
            }
          }
        }
        await _holdOrRemove(entry, held, code);
        await _holdUnderFailedSwitch(entry, rows);
      },
    );
    if (!stored) {
      return false;
    }
    // 수정 쓰기가 되돌려진 거면 어느 행인지 안내에 싣는다 (열려 있는 상세가 자기 행인지 알아 토스트를 띄운다, 4B-1).
    if (!noticeFirst) {
      _notice(
        SyncNoticeKind.saveFailed,
        table: entry.rejectedTable,
        rowId: entry.rejectedRowId,
        code: code,
      );
    }
    if (entry.kind == queueTrashTasks) {
      // 거절된 삭제: 떼어 낸 남은 하위를 돌려놓는다. 서버 행을 넣은 뒤라야 부모가 살아 있는 것이 보인다.
      await _store.transaction(() => _reattach(payload));
    }
    unawaited(pull());
    return true;
  }

  // ── 변경분 당겨오기 (00 §8.2) ─────────────────────────────────────

  /// 변경분을 당겨온다. 이미 돌고 있으면 끝난 뒤 한 번 더 한다. 실패하면 로컬도 커서도 바꾸지 않고 재시도를 예약한다.
  Future<void> pull() {
    if (_stopped || _replaying) {
      return Future<void>.value();
    }
    final running = _pulling;
    if (running != null) {
      _pullAgain = true;
      return running;
    }
    final future = _runPull().whenComplete(() {
      _pulling = null;
      _pullForceAgain = false;
    });
    _pulling = future;
    return future;
  }

  /// 백그라운드 주기 작업용 「당겨오기만」 (00 §8.1 당겨오는 때 「주기 작업」, Q65 (2)·Q69·Q76): 변경분을 **한 번만** 당겨온다.
  /// 구독·대기열 보내기·재시도 타이머를 쓰지 않는다 — 실패하면 로컬도 커서도 그대로이고 예외가 호출한 쪽으로 나간다
  /// (다음 주기가 다시 한다). 읽는 일은 [pull] 과 같은 [_pullOnce] 한 곳이다.
  Future<void> pullOnce() => _pullOnce();

  Future<void> _runPull() async {
    do {
      _pullAgain = false;
      try {
        await _pullOnce();
      } on StalePullException {
        // 상한까지 다시 읽어도 낡았다 (Q150): 아무것도 반영하지 않았다. 성공도 통신 실패도 아니므로 실패 표시는 그대로 두고 재시도로 넘긴다.
        _scheduleRetry();
        return;
      } on Object {
        // 읽다가 실패하면 아무것도 바꾸지 않았다. 재시도 간격 뒤 다시 한다.
        if (_pullForceAgain && !_disposed) {
          // 복구 신호가 진행 중인 요청을 끊었다 (Q74): 재시도 시간을 기다리지 않고 바로 다시 당겨온다.
          _pullForceAgain = false;
          _pullAgain = true;
          continue;
        }
        _setPullFailed(true);
        _scheduleRetry();
        return;
      }
      _setPullFailed(false);
      _settleFirstPull(true);
      // 남은 할 일이 담긴 목록이 다른 곳에서 지워지거나 보관됐을 수 있다 (C3).
      // 당겨오기를 붙잡지 않는다. 남은 것이 있으면 보내기를 돌려 거기서 옮긴다.
      unawaited(_flushIfKept());
    } while (_pullAgain && !_disposed && !_stopped);
  }

  Future<void> _pullOnce() async {
    var refreshed = false;
    // 만료된 접근 토큰(401)이면 이번 당겨오기에서 한 번만 세션을 갱신하고 같은 읽기를 다시 한다.
    Future<T> read<T>(Future<T> Function() call) async {
      while (true) {
        try {
          return await call();
        } on RemoteException catch (e) {
          if (e.status == 401 &&
              !refreshed &&
              await _sessions.refreshSession()) {
            refreshed = true;
            continue;
          }
          rethrow;
        }
      }
    }

    // 00 §8.2 (Q150): 모든 표의 커서를 **첫 요청 전에** 읽고 이 값으로 받는다. 표를 읽을 때마다 읽으면, 앞 표를 받은 뒤
    // 다른 당겨오기가 옮긴 `deletions` 커서로 읽어 그 사이의 삭제 기록을 놓치고도 반영 때의 비교를 통과한다.
    // 조회는 한 번이다: 켜자마자 목록을 그리는 동안에는 조회마다 밀려 첫 요청이 늦는다.
    var cursors = await _store.cursors();
    var firstPull = await _isFirstPull(cursors);
    for (var attempt = 0; attempt <= pullStaleRetryMax; attempt++) {
      if (attempt > 0) {
        cursors = await _store.cursors();
      }

      // 00 §8.2-3: 첫 당겨오기는 다른 표를 읽기 **전에** 가장 최근 삭제 기록을 기준점으로 잡는다. 뒤에 잡으면 읽는 동안
      // 지워진 행의 기록이 기준점보다 앞이 되어 빠질 수 있다. 삭제 기록이 없으면(null) 아래에서 처음부터 읽는다.
      final baseline = firstPull
          ? await read(() => _remote.fetchLatestChangedAt('deletions'))
          : null;

      final fetched = <String, List<JsonRow>>{};
      final from = <String, String?>{};
      for (final table in pulledTables) {
        from[table] = firstPull && table == 'deletions'
            ? baseline
            : cursors[table];
        fetched[table] = await read(() => _fetchAll(table, from[table]));
      }

      // 한 트랜잭션으로 적용한다. 도중에 실패하면 로컬도 커서도 그대로다.
      final applied = await _store.transaction(() async {
        // 읽은 뒤 다른 당겨오기(백그라운드 작업·웹의 다른 탭)가 반영했으면 받은 것은 낡았을 수 있다: 그쪽이 지운 행을
        // 되살리거나(그 삭제 기록은 커서가 지나가 다시 오지 않는다) 옛 행으로 덮을 수 있다 (Q150). 아무것도 쓰기 전에 버린다.
        final current = await _store.cursors();
        for (final table in pulledTables) {
          if (current[table] != cursors[table]) {
            return false;
          }
        }
        // 첫 당겨오기로 읽는 동안 다른 당겨오기(백그라운드 작업·웹의 다른 탭)나 내 쓰기가 로컬을 바꿨으면 받은 것을 버린다.
        // 그쪽이 넣은 행이 이번 기준점보다 앞서 지워졌으면, 그대로 반영할 때 그 삭제 기록을 건너뛴 채 커서가 넘어간다.
        if (firstPull && !await _isFirstPull(current)) {
          return false;
        }
        final pending = [
          for (final entry in await _store.queueEntries())
            if (entry.isPending) entry,
        ];
        for (final table in pulledTables) {
          final rows = fetched[table]!;
          if (table == 'deletions') {
            await _applyDeletions(rows);
          } else {
            for (final row in rows) {
              // 이 기기가 처음 보는 살아 있는 항목 (Q220). 첫 당겨오기는 모두 처음이라 「남이 더함」을 가릴 수 없다.
              if (table == 'checklist_items' &&
                  !firstPull &&
                  row['deleted_at'] == null &&
                  await _store.getRow(table, row['id']! as String) == null) {
                _newItems.add(row['id']! as String);
              }
              await _applyRow(table, row, pending);
            }
          }
          // 커서는 서버가 준 changed_at 에서만 정한다(받은 행과 첫 당겨오기의 기준점). 줄어들지 않는다.
          final next = advanceCursor(from[table], [
            for (final row in rows) row['changed_at']! as String,
          ]);
          // 행을 넣다가 커서를 되돌렸으면([_refetchClosed]) 그대로 둔다: 덮으면 다시 받지 않는다.
          if (next != null &&
              next != cursors[table] &&
              await _store.cursor(table) == cursors[table]) {
            await _store.setCursor(table, next);
          }
        }
        await _collectSwitchedAway(pending);
        return true;
      });
      if (applied) {
        // 모든 표를 반영한 뒤에 본다: 할 일의 모드와 항목이 서로 다른 표다.
        await _holdHiddenItems();
        return;
      }
      firstPull = false; // 보통 당겨오기로 다시 읽는다
    }
    throw const StalePullException();
  }

  /// 「로컬이 빈 첫 당겨오기」인가 (00 §8.2-3): 모든 표의 커서가 없고, 쓰기 대기열에 항목이 하나도 없고(실패 항목 포함),
  /// 로컬 표가 모두 비었다. `deletions` 커서만 보면 삭제 기록이 0개였던 계정은 늘 첫 당겨오기가 되어 이후의 삭제를 놓친다.
  Future<bool> _isFirstPull(Map<String, String> cursors) async {
    if (pulledTables.any(cursors.containsKey)) {
      return false;
    }
    if ((await _store.queueEntries()).isNotEmpty) {
      return false;
    }
    for (final table in localTables) {
      if ((await _store.allRows(table)).isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  /// `changed_at > 커서 − 겹침 시간` 인 행을 `(changed_at, 키)` 순서로 쪽 단위로 모두 읽는다 (키는 `id`, `plan_limits` 만 `plan`).
  Future<List<JsonRow>> _fetchAll(String table, String? cursor) async {
    final lower = pullLowerBound(cursor, overlapMs: pullOverlapMs);
    final rows = <JsonRow>[];
    String? afterChangedAt;
    String? afterId;
    while (true) {
      final page = await _remote.fetchChanges(
        table,
        changedAfter: lower,
        afterChangedAt: afterChangedAt,
        afterId: afterId,
        limit: pullPageSize,
      );
      rows.addAll(page);
      if (page.length < pullPageSize) {
        return rows;
      }
      afterChangedAt = page.last['changed_at']! as String;
      afterId = keyOf(table, page.last);
    }
  }

  /// 같은 행을 두 번 받을 때 (00 §8.2-2, Q29 임시): `version` 이 로컬보다 크면 서버 행으로 덮어쓰고,
  /// 작으면 로컬을 남긴다. 같으면 서버 값이 진실이라 덮어쓰되, 그 행에 보류 중인 대기열 항목이 있으면 덮어쓰지 않는다.
  /// 덮어쓸 때 보류 중인 내 수정(`update_row`·수동 정렬 upsert)의 변경은 서버 행 위에 다시 입힌다 (Q60 (5)).
  ///
  /// 서버 행과 **자연 키가 같고 ID 가 다른 로컬 행**(`sort_orders`·`tags` 를 로컬에서 먼저 쓴 경우)은 서버 행으로 바꾼다 (Q59).
  /// 그 로컬 행 ID 만 가리키던 보류 넣기·수정·지우기 항목은 지운다 (서버 값을 따르고, 대기열 머리를 막지 않는다).
  Future<void> _applyRow(
    String table,
    JsonRow server,
    List<QueueEntry> pending,
  ) async {
    final key = keyOf(table, server);
    // 내가 지우는 중인 행은 서버에 아직 있어도 넣지 않는다. 자연 키 교체보다 먼저다: 지우고 같은 이름으로 다시 만든 태그가
    // 옛 행으로 바뀌면 지우기를 보낸 뒤 새 태그까지 사라진다 (Q151).
    if (_pendingDelete(pending, table, key) == _PendingDelete.gone) {
      return;
    }
    if (naturalKeyOf(table, server) != null) {
      final other = await _store.findByNaturalKey(table, server);
      if (other != null && keyOf(table, other) != key) {
        await _replaceByNaturalKey(table, keyOf(table, other), server, pending);
        return;
      }
    }
    var local = await _store.getRow(table, key);
    // 내가 지운 할 일이 다른 곳에서 복원됐다: 그 뒤의 삭제는 내 것이 아니다 (Q221, `_putServerRow` 와 같은 조건).
    if (table == 'tasks' &&
        server.containsKey('deleted_at') &&
        server['deleted_at'] == null &&
        (local == null ||
            (server['version']! as num) > (local['version']! as num)) &&
        _pendingDelete(pending, table, key) == _PendingDelete.none) {
      _deletedHere.remove(key);
    }
    // 보류 중인 일정 수정을 덮어 입히면 반복인 것이 가려진다: 받은 서버 행을 보고 뒤의 닫기를 먼저 뺀다 (§5.9.7).
    // 로컬보다 낡은 행(내 반복 지우기가 반영되기 전에 읽은 것)은 보지 않는다.
    if (table == 'tasks' &&
        _isRepeating(server) &&
        (server['status'] ?? 'open') == 'open' &&
        (local == null ||
            (server['version']! as num) >= (local['version']! as num)) &&
        pending.any((entry) => entry.kind == queueRpc)) {
      await _keepLaterRepeatingOpen(0, key, server);
      local = await _store.getRow(table, key);
    }
    if (local == null) {
      await _store.putRow(table, _overlayPending(table, server, pending));
      if (table == 'pins') {
        await _dropPinDuplicates(server, pending);
      }
      return;
    }
    final serverVersion = (server['version']! as num).toInt();
    final localVersion = (local['version']! as num).toInt();
    final hasPending = pending.any((entry) => entry.rowIds.contains(key));
    if (serverVersion > localVersion) {
      final next = _overlayPending(table, server, pending, local: local);
      await _noteSwitchedAway(table, local, next, pending);
      await _store.putRow(table, next);
    } else if (serverVersion == localVersion && !hasPending) {
      await _store.putRow(table, server);
    }
  }

  /// 보류 중인 내 변경을 서버 행 위에 다시 입힌다 (보류 순서대로). 휴지통으로 보내는 중이면 `deleted_at` 도 입힌다 —
  /// 값은 서버 행 것, 없으면 [local] 것, 그것도 없으면 지금이다.
  JsonRow _overlayPending(
    String table,
    JsonRow server,
    List<QueueEntry> pending, {
    JsonRow? local,
  }) {
    var result = server;
    final key = keyOf(table, server);
    final natural = naturalKeyOf(table, server);
    for (final entry in pending) {
      if (entry.kind == queueUpdateRow &&
          entry.payload['table'] == table &&
          entry.payload['id'] == key) {
        // 일정 수정은 내가 고른 묶음 전체를 보인다: 바꾼 열만 얹으면 남의 값과 섞인 일정(마감 < 시작 등)이 보인다.
        result = {
          ...result,
          if (entry.payload[_scheduleBaseKey]
              case final Map<dynamic, dynamic> base)
            ...Map<String, Object?>.from(base),
          ...Map<String, Object?>.from(entry.payload['changes']! as Map),
        };
      } else if (entry.kind == queueUpsertRows &&
          entry.payload['table'] == table &&
          natural != null) {
        for (final item in entry.payload['rows']! as List) {
          final row = Map<String, Object?>.from(item as Map);
          if (naturalKeyOf(table, row) == natural) {
            result = {...result, ...row, 'id': result['id']};
          }
        }
      } else if (entry.kind == queueRpc &&
          entry.payload['name'] == _repeatScopeRpcName &&
          entry.payload[_appliedKey] != true) {
        final patch = _repeatResultOf(entry.payload);
        if (table == 'tasks' &&
            (entry.payload['target']! as Map)['id'] == key) {
          result = {
            ...result,
            ...Map<String, Object?>.from(patch['task']! as Map),
          };
        } else if (table == 'checklist_items') {
          for (final item in (patch['checklistItems'] as List?) ?? const []) {
            final row = Map<String, Object?>.from(item as Map);
            if (row['id'] == key) {
              result = {...result, ...row};
            }
          }
        }
      } else if (table == 'tasks' &&
          _pendingDelete([entry], table, key) == _PendingDelete.trashed) {
        result = {
          ...result,
          'deleted_at':
              result['deleted_at'] ?? local?['deleted_at'] ?? _nowText(),
          if (entry.kind == queueRpc) 'parent_id': null, // R7 은 부모 연결도 끊는다
        };
      }
    }
    return result;
  }

  Future<void> _replaceByNaturalKey(
    String table,
    String oldKey,
    JsonRow server,
    List<QueueEntry> pending,
  ) async {
    await _store.deleteRow(table, oldKey);
    await _store.putRow(table, _overlayPending(table, server, pending));
    final newKey = keyOf(table, server);
    for (final entry in pending) {
      if (!entry.rowIds.contains(oldKey)) {
        continue;
      }
      if (entry.kind == queueUpsertRows) {
        // 자연 키로 upsert 하는 항목은 그대로 유효하다: 대상 행 ID 만 서버 행 ID 로 옮긴다.
        await _store.replaceQueueEntry(
          entry.seq,
          rowIds: [for (final id in entry.rowIds) id == oldKey ? newKey : id],
        );
      } else if (entry.rowIds.length == 1 &&
          (entry.kind == queueInsertRow ||
              entry.kind == queueUpdateRow ||
              entry.kind == queueDeleteRow)) {
        await _store.removeQueueEntry(entry.seq);
      }
    }
  }

  /// 묘비 (00 §8.2-3): 로컬에 있는 어느 테이블이든 `row_id` 로 그 행을 지운다. 로컬에 없거나 로컬 테이블이 없는 이름이면 넘긴다.
  /// 표마다 모아 한 번에 지운다 — 한 행씩 지우면 묘비가 많은 계정에서 반영이 몇 초씩 걸리고, 그동안 새 행도 보이지 않는다.
  Future<void> _applyDeletions(List<JsonRow> tombstones) async {
    final idsByTable = <String, List<String>>{};
    for (final tombstone in tombstones) {
      final table = tombstone['table_name'];
      final rowId = tombstone['row_id'];
      if (table is String && rowId is String && localTables.contains(table)) {
        if (table == 'attachments') {
          _attachmentState.unconfirmed.remove(
            rowId,
          ); // 다른 곳에서 지웠다: 더는 딸린 첨부가 아니다
        }
        (idsByTable[table] ??= []).add(rowId);
      }
    }
    for (final MapEntry(key: table, value: ids) in idsByTable.entries) {
      await _store.deleteRows(table, ids);
    }
    await _holdKeptItemsOf({...?idsByTable['tasks']});
  }
}

/// RPC 의 로컬 효과 (00 §5.1 「RPC 도 로컬 먼저」): 새로 넣는 행(완료 사본 등), 바뀐 기존 행(바뀐 뒤 전체 행), 지우는 행.
class LocalEffect {
  const LocalEffect({
    this.inserts = const [],
    this.updates = const [],
    this.deletes = const [],
  });

  final List<({String table, JsonRow row})> inserts;
  final List<({String table, JsonRow row})> updates;
  final List<({String table, String id})> deletes;
}

/// 「서버 행이 이미 목표 상태」 판정 (Q60 (4)): 클라이언트가 만든 ID 가 없는 호출(R4, 반복이 아닌 R1)의 재전송이
/// `VERSION_CONFLICT` 로 왔을 때 쓴다. R4 = 서버 행 `deleted_at` 이 켜짐, 반복이 아닌 R1 = 서버 행 `status` 가 요청한 값.
/// 반복 할 일의 R1 은 원본 `status` 가 바뀌지 않으므로 쓰지 않는다.
class RpcGoal {
  const RpcGoal._(this.field, this.op, [this.value]);

  /// `field` 가 비어 있지 않다(켜졌다).
  const RpcGoal.deletedAtSet() : this._('deleted_at', 'set');

  /// `status` 가 [value] 다.
  const RpcGoal.statusEquals(String value) : this._('status', 'equals', value);

  final String field;
  final String op;
  final Object? value;

  bool matches(JsonRow serverRow) =>
      op == 'set' ? serverRow[field] != null : serverRow[field] == value;

  Map<String, Object?> toJson() => {
    'field': field,
    'op': op,
    if (value != null) 'value': value,
  };

  static RpcGoal? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    return RpcGoal._(
      json['field']! as String,
      json['op']! as String,
      json['value'],
    );
  }
}

/// 일괄 동작 하나의 실패 셈 (결A14).
class _Bulk {
  _Bulk(this.targets);

  /// 고른 할 일. 함께 바뀌는 하위는 세지 않는다.
  final Set<String> targets;

  /// 아직 쓰기를 넣는 중.
  bool open = true;

  /// 넣지 못한 것의 수.
  int local = 0;

  /// 보낸 뒤 바꾸지 못한 행.
  final Set<String> missed = {};
}
