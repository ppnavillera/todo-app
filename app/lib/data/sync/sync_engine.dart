import 'dart:async';

import '../../core/clock/clock.dart';
import '../../core/clock/scheduler.dart';
import '../../core/errors/error_codes.dart';
import '../../core/rules/policies/policies.dart';
import '../local/local_store.dart';
import '../remote/remote.dart';
import 'id_generator.dart';
import 'timestamps.dart';

/// 만료된 접근 토큰(401)을 받았을 때 세션을 갱신한다 (00 §6 「Supabase 세션, SDK 가 저장·자동 갱신」).
/// 갱신에 성공하면 true.
abstract interface class SessionRefresher {
  Future<bool> refreshSession();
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
  })  : _remote = remote,
        _store = store,
        _clock = clock,
        _scheduler = scheduler,
        _sessions = sessions,
        _newId = newId;

  final String userId;
  final Remote _remote;
  final LocalStore _store;
  final Clock _clock;
  final Scheduler _scheduler;
  final SessionRefresher _sessions;
  final IdGenerator _newId;

  /// 로컬 DB 에 있고 당겨오는 테이블들 (00 §8.2). `deletions` 는 묘비 (00 §2.2).
  static const List<String> _pulledTables = ['lists', 'tasks', 'deletions'];

  bool _foreground = false;
  bool _disposed = false;
  SignalSubscription? _subscription;
  ScheduledTask? _collectTask;
  ScheduledTask? _retryTask;

  Future<void>? _pulling;
  bool _pullAgain = false;
  Future<void>? _flushing;
  bool _flushAgain = false;

  // ── 시작·생명주기 ─────────────────────────────────────────────────

  /// 앱 시작 (로그인된 상태로 열림): 구독하고 한 번 당겨오며, 지난 실행에서 남은 대기열을 다시 보낸다.
  void start() {
    _foreground = true;
    _subscribe();
    unawaited(pull());
    unawaited(flush(force: true));
  }

  /// 앞에 보이는지 바꾼다 (웹: 탭이 보이는 동안만, 안드로이드: 앱이 앞에 있는 동안만, 00 §8.1).
  /// 숨겨지면 구독을 해제하고, 다시 보이면 (재)구독하며 당겨온다.
  /// Flutter 생명주기 → 이 값의 변환은 `sync_lifecycle.dart` (`hidden`·`paused`·`detached` 만 숨김, `inactive` 는 유지).
  void setForeground(bool foreground) {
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

  /// 네트워크가 복구됐다 (00 §8.1 당겨오는 때). 대기열도 다시 보낸다.
  void networkRecovered() {
    unawaited(flush(force: true));
    unawaited(pull());
  }

  void dispose() {
    _disposed = true;
    _collectTask?.cancel();
    _retryTask?.cancel();
    unawaited(_unsubscribe());
  }

  /// 진행 중인 당겨오기·전송이 모두 끝날 때까지 기다린다 (테스트용).
  Future<void> idle() async {
    while (_pulling != null || _flushing != null) {
      await Future.wait([?_pulling, ?_flushing]);
    }
  }

  // ── 실시간 신호 (00 §8.1) ─────────────────────────────────────────

  void _subscribe() {
    if (_subscription != null || !_foreground || _disposed) {
      return;
    }
    _subscription = _remote.subscribeSignals(onSignal: _onSignal, onConnected: _onConnected);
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
    _collectTask = _scheduler.after(const Duration(milliseconds: signalCollectMs), () {
      _collectTask = null;
      unawaited(pull());
    });
  }

  /// 구독이 (재)연결됐다: 끊긴 동안의 신호를 놓쳤을 수 있어 당겨온다 (Q31 (1)).
  void _onConnected() => unawaited(pull());

  // ── 쓰기 (로컬 먼저, 00 §8.1) ─────────────────────────────────────

  /// 받은편지함에 제목만 있는 할 일을 만든다. 한 번의 로컬 트랜잭션으로 행과 대기열 `insert_task` 1건을 넣고
  /// 서버를 기다리지 않는다. 받은편지함 행이 로컬에 아직 없으면 만들지 않고 null.
  Future<String?> createTask(String title) async {
    final inbox = await _store.inboxList();
    if (inbox == null) {
      return null;
    }
    final id = _newId();
    final now = _nowText();
    await _store.transaction(() async {
      await _store.putRow('tasks', {
        'id': id,
        'user_id': userId,
        'created_at': now,
        'updated_at': now,
        'changed_at': now,
        'version': 1,
        'list_id': inbox.id,
        'title': title,
        'status': 'open',
        'deleted_at': null,
      });
      // 서버로 보내는 내용: ID 는 클라이언트가 만든 것, user_id 는 보내지 않는다 (서버 기본값 = 로그인 사용자).
      await _store.enqueue(
        kind: queueInsertTask,
        rowIds: [id],
        payload: {'id': id, 'list_id': inbox.id, 'title': title, 'status': 'open'},
      );
    });
    unawaited(flush());
    return id;
  }

  /// 삭제 버튼 (**1T 임시**: spec §5.11.7 과 달리 되돌리기 대기 없이 바로 R4. 6단계에서 00 §8.5 로 바꾼다).
  /// 한 번의 로컬 트랜잭션으로 `deleted_at` 을 켜고(`status` 는 그대로) 대기열에 `trash_tasks` 를 넣고 바로 보낸다.
  Future<void> deleteTask(String id) async {
    var queued = false;
    await _store.transaction(() async {
      final row = await _store.getRow('tasks', id);
      if (row == null) {
        return;
      }
      final version = (row['version'] as num).toInt();
      row['deleted_at'] = _nowText();
      await _store.putRow('tasks', row);
      await _store.enqueue(
        kind: queueTrashTasks,
        rowIds: [id],
        payload: {
          'task_ids': [id],
          'expected_versions': {id: version},
        },
      );
      queued = true;
    });
    if (queued) {
      unawaited(flush());
    }
  }

  String _nowText() => formatTimestampMicros(_clock.now().toUtc().microsecondsSinceEpoch);

  // ── 쓰기 대기열 전송 (Q28) ────────────────────────────────────────

  /// 대기열을 순서대로 하나씩 보낸다. 이미 돌고 있으면 끝난 뒤 한 번 더 확인한다.
  ///
  /// 일시 오류로 멈춰 재시도 시간이 예약돼 있으면 새 쓰기가 불러도 그 시간 전에는 다시 보내지 않는다.
  /// [force] 는 재시도 시간·앱 시작·앞으로 옴·네트워크 복구에서 쓴다 (예약을 취소하고 바로 보낸다).
  Future<void> flush({bool force = false}) {
    if (force) {
      _retryTask?.cancel();
      _retryTask = null;
    } else if (_retryTask?.isActive ?? false) {
      return _flushing ?? Future<void>.value();
    }
    final running = _flushing;
    if (running != null) {
      _flushAgain = true;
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
  Future<bool> _flushOnce() async {
    var refreshed = false;
    while (!_disposed) {
      final entries = await _store.queueEntries();
      // 실패한 항목이 걸린 행: 같은 행에 걸린 뒤 항목도 함께 실패로 둔다 (다른 행은 계속 보낸다).
      final blocked = <String, String>{};
      for (final entry in entries) {
        if (!entry.isPending) {
          for (final rowId in entry.rowIds) {
            blocked[rowId] = entry.errorCode ?? 'ERROR';
          }
        }
      }
      QueueEntry? next;
      for (final entry in entries) {
        if (!entry.isPending) {
          continue;
        }
        final code = entry.rowIds.map((id) => blocked[id]).whereType<String>().firstOrNull;
        if (code != null) {
          await _store.markQueueEntryFailed(entry.seq, code);
          for (final rowId in entry.rowIds) {
            blocked[rowId] = code;
          }
          continue;
        }
        next = entry;
        break;
      }
      if (next == null) {
        return true;
      }

      try {
        await _store.bumpQueueAttempts(next.seq);
        await _send(next);
        await _store.removeQueueEntry(next.seq);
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
        if (_isPermanent(e)) {
          // 영구 오류: 이 항목만 failed 로 표시한다. 로컬 행은 지우지 않는다 (사용자가 만든 글을 잃지 않게).
          await _store.markQueueEntryFailed(next.seq, e.message.trim());
          unawaited(pull()); // 보류가 아니게 됐으므로 서버 값으로 되돌릴 수 있다 (실패한 trash_tasks)
          continue;
        }
        // 일시 오류(네트워크·408·401 반복·429·5xx, 분류표에 없는 모든 것): 남기고 멈춘다. 뒤 항목은 보내지 않는다.
        _scheduleRetry();
        return false;
      }
    }
    return true;
  }

  Future<void> _send(QueueEntry entry) {
    switch (entry.kind) {
      case queueInsertTask:
        return _remote.insertTask(entry.payload);
      case queueTrashTasks:
        final ids = [for (final id in entry.payload['task_ids']! as List) id as String];
        final versions = <String, int>{
          for (final item in (entry.payload['expected_versions']! as Map).entries)
            item.key as String: (item.value as num).toInt(),
        };
        return _remote.trashTasks(taskIds: ids, expectedVersions: versions);
      default:
        throw RemoteException(status: 400, message: 'VALIDATION');
    }
  }

  /// 영구 오류 = HTTP 400·403·404·409·422 **이고** 메시지가 spec §7.1 코드 문자열일 때만 (Q28).
  bool _isPermanent(RemoteException e) =>
      !e.isNetwork &&
      e.status != null &&
      permanentErrorStatuses.contains(e.status) &&
      permanentErrorCodes.contains(e.message.trim());

  void _scheduleRetry() {
    if (_disposed || (_retryTask?.isActive ?? false)) {
      return;
    }
    _retryTask = _scheduler.after(const Duration(milliseconds: syncRetryIntervalMs), () {
      _retryTask = null;
      unawaited(flush(force: true));
      unawaited(pull());
    });
  }

  // ── 변경분 당겨오기 (00 §8.2) ─────────────────────────────────────

  /// 변경분을 당겨온다. 이미 돌고 있으면 끝난 뒤 한 번 더 한다. 실패하면 로컬도 커서도 바꾸지 않고 재시도를 예약한다.
  Future<void> pull() {
    final running = _pulling;
    if (running != null) {
      _pullAgain = true;
      return running;
    }
    final future = _runPull().whenComplete(() => _pulling = null);
    _pulling = future;
    return future;
  }

  Future<void> _runPull() async {
    do {
      _pullAgain = false;
      try {
        await _pullOnce();
      } on Object {
        // 읽다가 실패하면 아무것도 바꾸지 않았다. 재시도 간격 뒤 다시 한다.
        _scheduleRetry();
        return;
      }
    } while (_pullAgain && !_disposed);
  }

  Future<void> _pullOnce() async {
    var refreshed = false;
    final fetched = <String, List<JsonRow>>{};
    final cursors = <String, String?>{};
    for (final table in _pulledTables) {
      while (true) {
        try {
          cursors[table] = await _store.cursor(table);
          fetched[table] = await _fetchAll(table, cursors[table]);
          break;
        } on RemoteException catch (e) {
          if (e.status == 401 && !refreshed && await _sessions.refreshSession()) {
            refreshed = true;
            continue;
          }
          rethrow;
        }
      }
    }

    // 한 트랜잭션으로 적용한다. 도중에 실패하면 로컬도 커서도 그대로다.
    await _store.transaction(() async {
      final pending = await _store.pendingRowIds();
      for (final table in _pulledTables) {
        final rows = fetched[table]!;
        for (final row in rows) {
          if (table == 'deletions') {
            await _applyDeletion(row);
          } else {
            await _applyRow(table, row, pending);
          }
        }
        // 커서는 서버가 준 행의 changed_at 에서만 정한다. 줄어들지 않는다.
        final next = advanceCursor(cursors[table], [for (final row in rows) row['changed_at']! as String]);
        if (next != null && next != cursors[table]) {
          await _store.setCursor(table, next);
        }
      }
    });
  }

  /// `changed_at > 커서 − 겹침 시간` 인 행을 `(changed_at, id)` 순서로 쪽 단위로 모두 읽는다.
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
      afterId = page.last['id']! as String;
    }
  }

  /// 같은 행을 두 번 받을 때 (00 §8.2-2, Q29 임시): `version` 이 로컬보다 크면 서버 행으로 덮어쓰고,
  /// 작으면 로컬을 남긴다. 같으면 서버 값이 진실이라 덮어쓰되, 그 행에 보류 중인 대기열 항목이 있으면 덮어쓰지 않는다.
  Future<void> _applyRow(String table, JsonRow server, Set<String> pending) async {
    final id = server['id']! as String;
    final local = await _store.getRow(table, id);
    if (local == null) {
      await _store.putRow(table, server);
      return;
    }
    final serverVersion = (server['version']! as num).toInt();
    final localVersion = (local['version']! as num).toInt();
    if (serverVersion > localVersion || (serverVersion == localVersion && !pending.contains(id))) {
      await _store.putRow(table, server);
    }
  }

  /// 묘비 (00 §8.2-3): `tasks`·`lists` 면 로컬에서 그 행을 지운다. 로컬에 없거나 로컬 테이블이 없는 이름이면 넘긴다.
  Future<void> _applyDeletion(JsonRow tombstone) async {
    final table = tombstone['table_name'];
    final rowId = tombstone['row_id'];
    if ((table == 'tasks' || table == 'lists') && rowId is String) {
      await _store.deleteRow(table as String, rowId);
    }
  }
}
