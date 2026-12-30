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

int _versionOf(JsonRow row) => (row['version']! as num).toInt();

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
    final local = await _store.getRow(table, id);
    if (local != null && _versionOf(server) < _versionOf(local)) {
      return; // 그사이 더 새 것을 받았다
    }
    // 살아 있는 서버 행이 왔고 보낼 삭제도 없다: 내 삭제는 취소됐다(충돌·거절). 그 뒤의 삭제는 내 것이 아니다.
    if (table == 'tasks' &&
        server.containsKey('deleted_at') &&
        server['deleted_at'] == null &&
        _pendingDelete(later, table, id) == _PendingDelete.none) {
      _deletedHere.remove(id);
    }
    final next = _overlayPending(table, server, later, local: local);
    await _noteSwitchedAway(table, local, next, later);
    await _store.putRow(table, next);
  }

  /// 서버 행을 넣는 곳이 부른다: 이 기기가 체크리스트로 보던 할 일([local])이 [next] 에서 글 모드·노트가 된다. 내가 바꾼
  /// 모드를 아직 보내지 않았으면 내 것이라 적지 않는다(내가 바꾼 뒤에는 [local] 이 이미 새 모드다). 여기서 적어 두는 까닭은
  /// 내가 끊긴 채 더한 항목은 당겨와 「처음 본 것」이 아니어서다 (Q220, 사람 결정 2026-12-30).
  Future<void> _noteSwitchedAway(
    String table,
    JsonRow? local,
    JsonRow next,
    List<QueueEntry> pending,
  ) async {
    if (table != 'tasks' || local == null || next['kind'] == null) {
      return;
    }
    final id = next['id']! as String;
    if (next['kind'] == 'checklist') {
      if (local['kind'] != 'checklist') {
        await _endHiddenEpisode(id);
      }
      return;
    }
    if (local['kind'] != 'checklist') {
      return;
    }
    if (!pending.any((entry) => _changesModeOf(entry, id))) {
      _switchedAway.add(id);
    }
  }

  /// [entry] 가 [taskId] 의 모드를 바꾸는 내 쓰기인가.
  bool _changesModeOf(QueueEntry entry, String taskId) => switch (entry.kind) {
    queueUpdateRow =>
      entry.payload['table'] == 'tasks' &&
          entry.payload['id'] == taskId &&
          (entry.payload['changes']! as Map).containsKey('kind'),
    queueRpc =>
      entry.payload['name'] == 'switch_task_to_checklist' &&
          (entry.payload['target'] as Map?)?['id'] == taskId,
    _ => false,
  };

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
        // [also] 가 뒤 항목에서 값을 뺐을 수 있다: 덮어 입히기는 고친 대기열로 한다.
        final pending = also == null ? later : await _pendingAfter(seq);
        for (final item in rows) {
          final row = item.row;
          if (row != null) {
            await _putServerRow(item.table, row, pending);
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

/// 뒤에 선 휴지통 보내기의 기대 version 맞추기 (00 §8.1·§8.3, H3).
///
/// 「고치고 바로 지움」은 휴지통 보내기의 기대 version 이 고치기 전 값이라, 내 수정이 올린 version 때문에 충돌로 읽혀 삭제가 취소된다.
/// **내 쓰기가 올린 만큼만** 올린다: 휴지통 항목이 바로 그 시작 값을 기대할 때만 바꾸고, 다른 기기가 고쳤을 수 있으면 올리지 않는다
/// (충돌이 되어 삭제가 취소된다).
extension SyncEngineTrashVersions on SyncEngine {
  /// [afterSeq] 뒤의 휴지통 보내기 가운데 [id] 를 [from] 으로 기대하는 것을 [to] 로 올린다.
  ///
  /// [shownOnly] 면 누를 때 남의 글이 가려져 있던 것([_hiddenKey])은 두어 충돌로 돌아오게 한다.
  Future<void> _bumpLaterTrash(
    int afterSeq,
    String id, {
    required int from,
    required int to,
    bool shownOnly = false,
  }) async {
    if (from == to) {
      return;
    }
    for (final plan in _heldDeletes) {
      _raisePlan(
        plan._versions,
        plan._hidden,
        plan._unseen,
        id,
        from: from,
        to: to,
        shownOnly: shownOnly,
      );
    }
    // 저장소의 줄: 다른 엔진이 준비한 삭제도 내 쓰기만큼 올린다.
    await _store.transaction(() async {
      final put = <String, JsonRow>{};
      for (final MapEntry(:key, :value) in (await _planRows()).entries) {
        final versions = {
          for (final row in (value['versions']! as Map).entries)
            row.key as String: (row.value as num).toInt(),
        };
        final hidden = (value['hidden']! as List).cast<String>().toSet();
        final unseen = (value['unseen']! as List).cast<String>().toSet();
        if (_raisePlan(
          versions,
          hidden,
          unseen,
          id,
          from: from,
          to: to,
          shownOnly: shownOnly,
        )) {
          put[key] = {
            'versions': versions,
            'hidden': hidden.toList(),
            'unseen': unseen.toList(),
          };
        }
      }
      if (put.isNotEmpty) {
        await _store.applyDrafts(put: put);
      }
    });
    for (final other in await _pendingAfter(afterSeq)) {
      final versions = other.payload['expected_versions'];
      if (other.kind != queueTrashTasks || versions is! Map) {
        continue;
      }
      // 지운 뒤에 늦은 답이 온 내 쓰기: 가린 것이 아니었다.
      if (!shownOnly && (versions[id] as num?)?.toInt() == to) {
        final payload = {...other.payload};
        for (final key in [_hiddenKey, _unseenKey]) {
          if (payload[key] case final List<Object?> list
              when list.contains(id)) {
            payload[key] = [
              for (final other in list)
                if (other != id) other,
            ];
          }
        }
        await _store.replaceQueueEntry(other.seq, payload: payload);
        continue;
      }
      if ((versions[id] as num?)?.toInt() != from ||
          (shownOnly &&
              (other.payload[_hiddenKey] as List?)?.contains(id) == true)) {
        continue;
      }
      await _store.replaceQueueEntry(
        other.seq,
        payload: {
          ...other.payload,
          'expected_versions': {...Map<String, Object?>.from(versions), id: to},
        },
      );
    }
  }

  /// 서버가 돌려준 할 일([server])의 사용자 값이 로컬과 같은가. 뒤에 선 내 쓰기가 바꾸는 값과 [except] 는 보지 않는다.
  /// 다르면 그 version 에 다른 기기의 수정이 섞였을 수 있다. 서버 행에 없는 열은 비교하지 않는다.
  Future<bool> _sameUserFields(
    int seq,
    String taskId,
    JsonRow server, {
    Set<String> except = const {},
    List<String> Function(List<String>)? retag,
  }) async {
    final local = await _store.getRow('tasks', taskId);
    if (local == null) {
      return false;
    }
    final skip = {...except};
    for (final entry in await _pendingAfter(seq)) {
      final payload = entry.payload;
      if (entry.kind == queueUpdateRow &&
          payload['table'] == 'tasks' &&
          payload['id'] == taskId) {
        skip.addAll((payload['changes']! as Map).keys.cast<String>());
      } else if (entry.kind == queueRpc && entry.rowIds.contains(taskId)) {
        switch (payload['name']) {
          case SyncEngine._renameTagRpcName || SyncEngine._deleteTagRpcName:
            skip.add('tags');
          case SyncEngine._modeSwitchRpcName:
            skip.addAll(['kind', 'content']);
          case SyncEngine._deleteListRpcName:
            skip.add('parent_id');
          case SyncEngine._repeatScopeRpcName:
            skip.addAll(_taskChangesOf(payload).keys);
          default:
            skip.addAll(['status', 'progress']);
        }
      }
    }
    for (final field in SyncEngine._userFields) {
      if (skip.contains(field) || !server.containsKey(field)) {
        continue;
      }
      if (field == 'tags') {
        final theirs = {...?(server[field] as List?)};
        final current = [...?(local[field] as List?)].cast<String>();
        // 지금 처리한 태그 작업은 로컬에 다시 입혀지지 않았을 수 있다 (앞 쓰기의 결과가 옛 태그를 다시 넣었을 때).
        final mine = {...retag == null ? current : retag(current)};
        if (theirs.length != mine.length || !theirs.containsAll(mine)) {
          return false;
        }
      } else if (!_sameColumn(field, server[field], local[field])) {
        return false;
      }
    }
    return true;
  }

  /// RPC 응답의 [task] version 이 내 RPC 가 [from] 에서 올린 것뿐인가. 다시 보낸 호출은 서버가 저장된 결과와 함께
  /// **지금의** 행을 돌려줄 수 있어, 그 사이 남의 수정이 섞인다.
  bool _isOwnRpcVersion(QueueEntry entry, int from, JsonRow task) {
    final to = _versionOf(task);
    if (entry.payload['name'] != SyncEngine._modeSwitchRpcName) {
      return entry.attempts == 0 || to == from + 1;
    }
    // R10: 유실된 첫 시도의 본문 비우기까지 반영돼 있으면 두 번 올라 있다.
    final then = entry.payload['then'];
    return to == from + 1 ||
        (entry.attempts > 0 &&
            to == from + 2 &&
            then is Map &&
            task['content'] == then['content'] &&
            // 남이 본문을 비우며 다른 값도 바꾼 것은 내 비우기가 아니다.
            _unchangedSince(entry, task));
  }

  /// [afterSeq] 뒤의 같은 행 수정 가운데 [from] 을 기대하는 것만 [to] 로 올린다. 다른 값을 기대하는 것은 두어
  /// 충돌에서 견준다 (00 §8.3: 내 쓰기가 올린 만큼만). [lowerAhead] 면 [to] 보다 앞선 값을 기대하는 것도 [to] 로 내린다:
  /// [to] 를 만든 쓰기가 덮인 채 당겨온 행의 version 이라, 그 사이의 남의 변경을 견주지 않게 된다.
  Future<void> _bumpLaterEdits(
    int afterSeq,
    String table,
    String id, {
    required int from,
    required int to,
    bool raise = true,
    bool lowerAhead = false,
  }) async {
    for (final other in await _laterUpdates(afterSeq, table, id)) {
      final expected = (other.payload['expected_version'] as num?)?.toInt();
      if (!(raise && expected == from) &&
          !(lowerAhead && expected != null && expected > to)) {
        continue;
      }
      await _store.replaceQueueEntry(
        other.seq,
        payload: {...other.payload, 'expected_version': to},
      );
    }
  }

  /// [_bumpLaterEdits] 와 함께 로컬 행의 version 도 같은 조건으로 올린다. 조건이 안 맞는데 올리면 옛 글이 새 version 이 돼
  /// 다음 저장이 견주지 않고 덮는다. 트랜잭션 안에서 부른다.
  ///
  /// [server] 는 서버가 돌려준 그 행이다. 서버는 반복인데 로컬이 아직 모르면 로컬을 올리지 않는다 ([_repeatNotReceived]).
  /// 올릴 때는 뒤에 선 완료의 기록도 함께 올린다 ([_raiseLocalVersion]).
  Future<void> _bumpOwnVersion(
    int afterSeq,
    String table,
    String id, {
    required int from,
    required int to,
    required Map<Object?, Object?> server,
  }) async {
    await _bumpLaterEdits(afterSeq, table, id, from: from, to: to);
    if (table == 'tasks') {
      // 로컬이 당겨오기로 앞서 있어도 내 쓰기가 올린 것은 기록에 남긴다.
      await _raiseRecords(id, from, to, server: server);
    }
    final local = await _store.getRow(table, id);
    if (local != null &&
        _versionOf(local) == from &&
        !_repeatNotReceived(table, local, server)) {
      await _raiseLocalVersion(table, local, to, server: server);
    }
  }

  /// R1·R10 성공: 대상 할 일의 뒤 휴지통 보내기를 서버가 돌려준 version 으로 올린다.
  Future<void> _bumpTrashAfterRpc(
    QueueEntry entry,
    String id,
    JsonRow task,
  ) async {
    final args = entry.payload['args'];
    final from = args is Map
        ? (args['p_expected_version'] as num?)?.toInt()
        : null;
    if (from == null) {
      return;
    }
    if (_isOwnRpcVersion(entry, from, task)) {
      await _bumpLaterTrash(entry.seq, id, from: from, to: _versionOf(task));
    }
  }

  /// R12 태그 이름 바꾸기·지우기 성공: 붙어 있던 할 일마다 서버 version 이 올랐는데 결과에 실리지 않는다. 뒤에 그 할 일의
  /// 보류 쓰기가 있으면 다시 읽어, 내 태그 작업만 반영된 것으로 보일 때 기대 version 을 올린다. 읽지 못하면 그대로 둔다.
  Future<void> _bumpAfterTagRpc(QueueEntry entry) async {
    final name = entry.payload['name'];
    final effect = entry.payload['effect'];
    final args = entry.payload['args'];
    if ((name != SyncEngine._renameTagRpcName &&
            name != SyncEngine._deleteTagRpcName) ||
        effect is! Map ||
        args is! Map) {
      return;
    }
    for (final ref in (effect['changed'] as List?) ?? const []) {
      if (ref is! Map || ref['table'] != 'tasks') {
        continue;
      }
      final id = ref['id']! as String;
      final waiting =
          (await _planRows()).values.any(
            (row) => (row['versions']! as Map).containsKey(id),
          ) ||
          (await _pendingAfter(entry.seq)).any(
            (other) =>
                other.rowIds.contains(id) ||
                (other.payload['task_ids'] as List?)?.contains(id) == true,
          );
      if (!waiting) {
        continue;
      }
      JsonRow? server;
      try {
        server = await _remote.fetchRow('tasks', id);
      } on RemoteException {
        continue; // RPC 는 이미 반영됐다. 올리지 못하면 뒤의 쓰기가 충돌로 읽힌다
      }
      if (server == null) {
        continue;
      }
      final tags = (server['tags'] as List?) ?? const [];
      final applied = name == SyncEngine._renameTagRpcName
          ? tags.contains(args['p_new_name']) && !tags.contains(args['p_name'])
          : !tags.contains(args['p_name']);
      final to = _versionOf(server);
      final fetched = server;
      List<String> retag(List<String> tags) =>
          name == SyncEngine._renameTagRpcName
          ? renameTagInList(
              tags,
              args['p_name']! as String,
              args['p_new_name']! as String,
            )
          : removeTagFromList(tags, args['p_name']! as String);
      await _store.transaction(() async {
        // 태그 작업은 한 번 올린다. 그보다 많이 올랐으면 남의 수정이 섞인 것이다 (같은 칸은 아래 비교가 가리지 못한다).
        final before = await _recordedVersion(entry.seq, _tagVersionsKey, id);
        if (!applied ||
            before != to - 1 ||
            !await _sameUserFields(entry.seq, id, fetched, retag: retag)) {
          return;
        }
        await _bumpExpected(
          entry.seq,
          id,
          from: to - 1,
          to: to,
          server: fetched,
        );
      });
    }
  }

  /// 할 일 [id] 를 [from] 으로 기대하는 뒤 보류 쓰기(수정·RPC·휴지통)와 로컬 version 을 [to] 로 올린다.
  Future<void> _bumpExpected(
    int afterSeq,
    String id, {
    required int from,
    required int to,
    JsonRow? server,
  }) async {
    for (final other in await _pendingAfter(afterSeq)) {
      final payload = other.payload;
      if (other.kind == queueUpdateRow &&
          payload['table'] == 'tasks' &&
          payload['id'] == id &&
          payload['expected_version'] == from) {
        await _store.replaceQueueEntry(
          other.seq,
          payload: {...payload, 'expected_version': to},
        );
      } else if (other.kind == queueRpc) {
        final target = payload['target'];
        final args = payload['args'];
        if (target is Map &&
            target['table'] == 'tasks' &&
            target['id'] == id &&
            args is Map &&
            args['p_expected_version'] == from) {
          await _store.replaceQueueEntry(
            other.seq,
            payload: {
              ...payload,
              'args': {
                ...Map<String, Object?>.from(args),
                'p_expected_version': to,
              },
            },
          );
        }
      }
    }
    await _bumpLaterTrash(afterSeq, id, from: from, to: to);
    await _raiseRecords(id, from, to, server: server);
    final local = await _store.getRow('tasks', id);
    if (local != null && _versionOf(local) == from) {
      await _raiseLocalVersion('tasks', local, to, server: server);
    }
  }

  /// 로컬 행의 **version 만** 올린다(내 쓰기가 서버에서 올린 만큼). 내용은 그대로이므로, 뒤에 선 완료가 함께 닫으며 적어 둔
  /// 그 할 일의 version 도 같이 올린다. 안 올리면 닫기를 뺄 때 남의 것으로 보아 로컬을 다시 열지 않는다 ([_reopenLocally]).
  /// [server] 가 열려 있지 않으면(다른 기기가 완료한 것) 기록은 그대로 둔다. 트랜잭션 안에서 부른다.
  Future<void> _raiseLocalVersion(
    String table,
    JsonRow local,
    int to, {
    Map<Object?, Object?>? server,
  }) async {
    await _store.putRow(table, {...local, 'version': to});
    if (table != 'tasks') {
      return;
    }
    await _raiseRecords(
      local['id']! as String,
      _versionOf(local),
      to,
      server: server,
    );
  }

  /// 내 쓰기가 할 일 [id] 를 [from] 에서 [to] 로 올렸다: 뒤에 선 완료([_closedVersionsKey])와 태그 작업([_tagVersionsKey])이
  /// 적어 둔 version 도 올린다. [server] 가 열려 있지 않으면 완료의 기록은 그대로 둔다. 트랜잭션 안에서 부른다.
  Future<void> _raiseRecords(
    String id,
    int from,
    int to, {
    Map<Object?, Object?>? server,
  }) async {
    final open = (server?['status'] ?? 'open') == 'open';
    for (final entry in await _store.queueEntries()) {
      if (!entry.isPending) {
        continue;
      }
      var payload = entry.payload;
      for (final key in [if (open) _closedVersionsKey, _tagVersionsKey]) {
        final versions = payload[key];
        if (versions is Map && versions[id] == from) {
          payload = {
            ...payload,
            key: {...Map<String, Object?>.from(versions), id: to},
          };
        }
      }
      if (!identical(payload, entry.payload)) {
        await _store.replaceQueueEntry(entry.seq, payload: payload);
      }
    }
  }

  /// 화면이 할 일 [id] 의 남의 글을 내 글로 덮어 보이고 있는가: 그 할 일을 향한 보류 수정·RPC 가 로컬 version [local] 보다
  /// 낮은 것을 기대한다 (그 뒤의 것을 당겨와 그 위에 내 값을 다시 입혔다).
  bool _masks(Iterable<QueueEntry> entries, String id, int local) =>
      entries.any((other) {
        if (!other.isPending) {
          return false;
        }
        final payload = other.payload;
        Object? expected;
        if (other.kind == queueUpdateRow) {
          if (payload['table'] == 'tasks' && payload['id'] == id) {
            expected = payload['expected_version'];
          }
        } else if (other.kind == queueRpc) {
          final target = payload['target'];
          final args = payload['args'];
          if (target is Map &&
              target['table'] == 'tasks' &&
              target['id'] == id &&
              args is Map) {
            expected = args['p_expected_version'];
          }
        }
        return expected is num && expected < local;
      });

  /// 보내기 시작하는 [entry] 가 함께 올리는 할 일들의 지금 version 을 적는다 ([_sentVersionsKey]). 시도마다 새로 적는다.
  /// 남의 글이 가려진 할 일은 넣지 않는다. 트랜잭션 안에서 부른다.
  Future<QueueEntry> _recordSentVersions(QueueEntry entry) async {
    if (entry.kind != queueRpc) {
      return entry;
    }
    final ids = {
      ...?(entry.payload[_closedVersionsKey] as Map?)?.keys.cast<String>(),
    };
    if (ids.isEmpty) {
      return entry;
    }
    final others = [
      for (final other in await _store.queueEntries())
        if (other.seq != entry.seq) other,
    ];
    final sent = <String, int>{};
    for (final row in await _store.allRows('tasks')) {
      final id = row['id']! as String;
      if (ids.contains(id) && !_masks(others, id, _versionOf(row))) {
        sent[id] = _versionOf(row);
      }
    }
    await _store.replaceQueueEntry(
      entry.seq,
      payload: {...entry.payload, _sentVersionsKey: sent},
    );
    return (await _store.queueEntries()).firstWhere((e) => e.seq == entry.seq);
  }

  /// 대기열의 [seq] 항목이 지금 적어 둔 할 일 [id] 의 version.
  Future<int?> _recordedVersion(int seq, String key, String id) async {
    for (final entry in await _store.queueEntries()) {
      if (entry.seq == seq) {
        return ((entry.payload[key] as Map?)?[id] as num?)?.toInt();
      }
    }
    return null;
  }
}
