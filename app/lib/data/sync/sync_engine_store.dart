part of 'sync_engine.dart';

/// 서버에서 받은 행을 로컬에 넣는 규칙 (00 §8.2·§8.3, Q151). 당겨오기 밖에서 서버 행을 넣는 곳(수정 결과·충돌·되돌리기·첨부)은 모두
/// 여기를 지나고, 당겨오기도 덮어 입히기와 「대기 중인 내 삭제」 판정을 같이 쓴다.
///
/// - 대기 중인 내 삭제가 지운 행은 넣지 않고, 휴지통으로 보낸 행은 `deleted_at` 을 다시 입힌다.
/// - 로컬에 없는 행은 요청한 뒤 삭제 기록이 반영됐으면(`deletions` 커서가 옮겨 감) 낡았을 수 있어 다시 읽는다. 없으면 넣지 않는다.
/// - 충돌·되돌리기는 받은 행의 version 이 로컬보다 낮아도 다시 읽는다. 그냥 건너뛰면 그 위에 입힌 내 값이 남는다.
/// - 다시 읽기는 [pullStaleRetryMax] 번까지다. 넘으면 아무것도 쓰지 않고 항목을 남긴다.

/// 대기 중인 내 삭제가 한 행에 하는 일.
enum _PendingDelete { none, gone, trashed }

/// 서버에서 읽은 행 하나 (`row` 가 null 이면 서버에 없다).
typedef _ServerRow = ({String table, String id, JsonRow? row});

extension SyncEngineStore on SyncEngine {
  /// 서버에 요청하기 **전에** 읽어 둔다.
  Future<String?> _deletionsMark() => _store.cursor('deletions');

  /// 지금 처리 중인 항목([seq]) **뒤의** 보류 항목. 당겨오기는 0 을 줘 전부를 본다.
  Future<List<QueueEntry>> _pendingAfter(int seq) async => [
    for (final entry in await _store.queueEntries())
      if (entry.isPending && entry.seq > seq) entry,
  ];

  _PendingDelete _pendingDelete(
    List<QueueEntry> pending,
    String table,
    String id,
  ) {
    var result = _PendingDelete.none;
    bool refers(Object? refs) =>
        refs is List &&
        refs.any(
          (ref) => ref is Map && ref['table'] == table && ref['id'] == id,
        );
    for (final entry in pending) {
      switch (entry.kind) {
        case queueDeleteRow:
          if (entry.payload['table'] == table && entry.payload['id'] == id) {
            return _PendingDelete.gone;
          }
        case queueRpc:
          final effect = entry.payload['effect'];
          if (effect is! Map) {
            continue;
          }
          if (refers(effect['deleted'])) {
            return _PendingDelete.gone;
          }
          // 목록 지우기(R7)는 안의 할 일을 휴지통으로 보낸다.
          if (entry.payload['name'] == SyncEngine._deleteListRpcName &&
              table == 'tasks' &&
              refers(effect['changed'])) {
            result = _PendingDelete.trashed;
          }
        case queueTrashTasks:
          final ids = entry.payload['task_ids'];
          if (table == 'tasks' && ids is List && ids.contains(id)) {
            result = _PendingDelete.trashed;
          }
      }
    }
    return result;
  }

  static int _versionOf(JsonRow row) => (row['version']! as num).toInt();

  /// 받은 [server] 행을 지금 넣으면 안 되는가 (다시 읽어야 한다). 트랜잭션 안에서 부른다.
  Future<bool> _isStaleRow(
    String table,
    String id,
    JsonRow server, {
    required String? mark,
    required List<QueueEntry> later,
    required bool rereadIfOlder,
  }) async {
    if (_pendingDelete(later, table, id) == _PendingDelete.gone) {
      return false; // 어차피 넣지 않는다
    }
    final local = await _store.getRow(table, id);
    if (local == null) {
      return await _deletionsMark() != mark;
    }
    return rereadIfOlder && _versionOf(server) < _versionOf(local);
  }

  /// 서버 행을 넣는다: 내가 지운 것은 넣지 않고, 뒤의 보류 변경은 그 위에 다시 입힌다. 낡음 판정을 마친 트랜잭션 안에서 부른다.
  Future<void> _putServerRow(
    String table,
    JsonRow server,
    List<QueueEntry> later,
  ) async {
    final id = keyOf(table, server);
    if (_pendingDelete(later, table, id) == _PendingDelete.gone) {
      return;
    }
    await _store.putRow(
      table,
      _overlayPending(
        table,
        server,
        later,
        local: await _store.getRow(table, id),
      ),
    );
  }

  /// [read] 로 읽은 행들을 낡지 않았을 때 한 트랜잭션으로 넣는다. [seq] 항목이 함께 할 일([also])도 같은 트랜잭션이다.
  /// [mark] 는 첫 읽기(오류 details 로 온 행 포함)를 요청하기 전의 삭제 기록 커서다. 다시 읽을 때는 그때 새로 잡는다.
  /// 상한까지 다시 읽어도 낡았으면 아무것도 쓰지 않고 false.
  Future<bool> _storeServerRows({
    required int seq,
    required String? mark,
    required Future<List<_ServerRow>> Function(int attempt) read,
    required bool rereadIfOlder,
    Future<void> Function(List<_ServerRow> rows, List<QueueEntry> later)? also,
  }) async {
    var since = mark;
    for (var attempt = 0; attempt <= pullStaleRetryMax; attempt++) {
      if (attempt > 0) {
        since = await _deletionsMark();
      }
      final rows = await read(attempt);
      final stored = await _store.transaction(() async {
        final later = await _pendingAfter(seq);
        for (final item in rows) {
          final row = item.row;
          if (row != null &&
              await _isStaleRow(
                item.table,
                item.id,
                row,
                mark: since,
                later: later,
                rereadIfOlder: rereadIfOlder,
              )) {
            return false;
          }
        }
        await also?.call(rows, later);
        for (final item in rows) {
          final row = item.row;
          if (row != null) {
            await _putServerRow(item.table, row, later);
          }
        }
        return true;
      });
      if (stored) {
        return true;
      }
    }
    return false;
  }
}
