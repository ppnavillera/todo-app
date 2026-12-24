/// 없어진 것(목록·부모·그룹·할 일)을 가리켜 RLS 로 거절된 쓰기: 그 부분만 바꿔 다시 보낸다 (00 §8.3, 3C H1).
///
/// - 「없다」는 서버에서 읽히지 않고 지금 넣는 중도 아닌 것이다. 거절된 새 목록처럼 삭제 기록이 없어도 된다.
/// - 진단에 필요한 읽기가 실패하면 아무것도 바꾸지 않는다 (`_handleRejected` 가 다시 보냄으로 둔다). 그래서 읽기를 모두 마친 뒤에 쓴다.
part of 'sync_engine.dart';

extension SyncEngineRetarget on SyncEngine {
  /// 이 행을 넣는 쓰기가 아직 보류 중인가.
  Future<bool> _insertPending(String table, String id) async =>
      (await _store.queueEntries()).any((entry) {
        if (!entry.isPending) {
          return false;
        }
        final payload = entry.payload;
        return switch (entry.kind) {
          queueInsertTask => table == 'tasks' && payload['id'] == id,
          queueInsertRow =>
            payload['table'] == table && (payload['row'] as Map?)?['id'] == id,
          queueRpc =>
            (((payload['effect'] as Map?)?['inserted'] as List?) ?? const [])
                .any(
                  (ref) =>
                      ref is Map && ref['table'] == table && ref['id'] == id,
                ),
          _ => false,
        };
      });

  Future<bool> _gone(String table, String id) async =>
      !await _insertPending(table, id) &&
      await _remote.fetchRow(table, id) == null;

  /// 새 할 일이 RLS 로 거절됐다. 목록이 없으면 받은편지함(하위는 부모의 목록), 부모가 없으면 연결을 비운다.
  /// 설명되지 않으면(목록·부모가 다 있다 = 세션이 흔들렸을 수 있다) 넘긴다.
  Future<_Handled> _retargetNewTask(QueueEntry entry) async {
    final payload = entry.payload;
    final id = payload['id']! as String;
    final listId = payload['list_id'] as String?;
    final parentId = payload['parent_id'] as String?;
    if ((listId != null && await _insertPending('lists', listId)) ||
        (parentId != null && await _insertPending('tasks', parentId))) {
      return _Handled.skip;
    }
    final parent = parentId == null
        ? null
        : await _remote.fetchRow('tasks', parentId);
    var newParent = parent == null ? null : parentId;
    var newList = listId;
    var toInbox = false;
    if (listId != null && await _remote.fetchRow('lists', listId) == null) {
      final parentList = parent?['deleted_at'] == null
          ? (parent?['list_id'] as String?)
          : null;
      if (parentList != null &&
          parentList != listId &&
          await _remote.fetchRow('lists', parentList) != null) {
        newList = parentList;
      } else {
        newList = (await _store.inboxList())?.id;
        newParent = null;
        toInbox = true;
      }
    }
    if (newList == null || (newList == listId && newParent == parentId)) {
      return _Handled.skip;
    }
    await _store.transaction(() async {
      await _store.replaceQueueEntry(
        entry.seq,
        payload: {...payload, 'list_id': newList, 'parent_id': newParent},
      );
      final local = await _store.getRow('tasks', id);
      if (local != null) {
        await _store.putRow('tasks', {
          ...local,
          // 그사이 화면에서 다시 옮겼으면(뒤의 보류 수정) 그 값을 둔다.
          if (local['list_id'] == listId) 'list_id': newList,
          if (local['parent_id'] == parentId) 'parent_id': newParent,
        });
      }
    });
    if (toInbox) {
      _notice(SyncNoticeKind.movedToInbox, table: 'tasks', rowId: id);
    }
    return _Handled.done;
  }

  /// 수정·넣기·정렬 저장이 없어진 것을 가리켜 거절됐으면 그 부분을 바꾼다. 그런 경우가 아니면 null.
  Future<_Handled?> _retargetWrite(QueueEntry entry, RemoteException e) async {
    if (e.code != _rlsCode) {
      return null;
    }
    final table = entry.payload['table'];
    return switch ((entry.kind, table)) {
      (queueUpdateRow, 'tasks') => _retargetMove(entry),
      (queueUpdateRow || queueInsertRow, 'lists') => _retargetGroup(entry),
      (queueUpsertRows, 'sort_orders') => _retargetSortRows(entry),
      _ => null,
    };
  }

  /// 기존 할 일을 없어진 목록으로 옮겼다: 원래 목록에 두고 나머지 변경은 보낸다. 원래 목록도 없으면 받은편지함.
  /// 할 일이 이미 휴지통에 있으면 null (되돌리고 글을 보관한다).
  Future<_Handled?> _retargetMove(QueueEntry entry) async {
    final payload = entry.payload;
    final id = payload['id']! as String;
    final changes = Map<String, Object?>.from(payload['changes']! as Map);
    final target = changes['list_id'] as String?;
    if (target == null) {
      return null;
    }
    if (await _insertPending('lists', target)) {
      return _Handled.skip;
    }
    if (await _remote.fetchRow('lists', target) != null) {
      return null;
    }
    final server = await _remote.fetchRow('tasks', id);
    if (server == null || server['deleted_at'] != null) {
      return null;
    }
    final origin = server['list_id'] as String?;
    if (origin != null && await _remote.fetchRow('lists', origin) != null) {
      // 옮기며 상위에서 뗀 것도 옮기기의 일부다: 함께 뺀다.
      await _dropChanges(entry, server, [
        'list_id',
        if (changes.containsKey('parent_id') && changes['parent_id'] == null)
          'parent_id',
      ]);
      _notice(SyncNoticeKind.saveFailed, table: 'tasks', rowId: id);
      return _Handled.done;
    }
    final inbox = (await _store.inboxList())?.id;
    if (inbox == null || inbox == target) {
      return null;
    }
    await _store.transaction(() async {
      await _store.replaceQueueEntry(
        entry.seq,
        payload: {
          ...payload,
          'changes': {...changes, 'list_id': inbox},
        },
      );
      final local = await _store.getRow('tasks', id);
      if (local != null && local['list_id'] == target) {
        await _store.putRow('tasks', {...local, 'list_id': inbox});
      }
    });
    _notice(SyncNoticeKind.movedToInbox, table: 'tasks', rowId: id);
    return _Handled.done;
  }

  /// 수정 [entry] 에서 [fields] 를 빼고 로컬을 서버 값으로 둔다 (뒤의 보류 수정이 바꾼 필드는 둔다). 남는 변경이 없으면 항목을 지운다.
  Future<void> _dropChanges(
    QueueEntry entry,
    JsonRow server,
    List<String> fields,
  ) async {
    final payload = entry.payload;
    final table = payload['table']! as String;
    final id = payload['id']! as String;
    final changes = Map<String, Object?>.from(payload['changes']! as Map);
    final base = Map<String, Object?>.from((payload['base'] as Map?) ?? {});
    for (final field in fields) {
      changes.remove(field);
      base.remove(field);
    }
    await _store.transaction(() async {
      final later = {
        for (final other in await _pendingAfter(entry.seq))
          if (other.kind == queueUpdateRow && other.payload['id'] == id)
            ...(other.payload['changes']! as Map).keys,
      };
      final local = await _store.getRow(table, id);
      if (local != null) {
        await _store.putRow(table, {
          ...local,
          for (final field in fields)
            if (!later.contains(field)) field: server[field],
        });
      }
      if (changes.isEmpty) {
        await _store.removeQueueEntry(entry.seq);
      } else {
        await _store.replaceQueueEntry(
          entry.seq,
          payload: {...payload, 'changes': changes, 'base': base},
        );
      }
    });
  }

  /// 목록 쓰기가 지워진 폴더를 가리킨다: 폴더 없이 보낸다.
  Future<_Handled?> _retargetGroup(QueueEntry entry) async {
    final payload = entry.payload;
    final insert = entry.kind == queueInsertRow;
    final values = Map<String, Object?>.from(
      payload[insert ? 'row' : 'changes']! as Map,
    );
    final group = values['group_id'] as String?;
    if (group == null) {
      return null;
    }
    if (await _insertPending('list_groups', group)) {
      return _Handled.skip;
    }
    if (await _remote.fetchRow('list_groups', group) != null) {
      return null;
    }
    final id = (insert ? values['id'] : payload['id'])! as String;
    await _store.transaction(() async {
      await _store.replaceQueueEntry(
        entry.seq,
        payload: {
          ...payload,
          insert ? 'row' : 'changes': {...values, 'group_id': null},
        },
      );
      final local = await _store.getRow('lists', id);
      if (local != null && local['group_id'] == group) {
        await _store.putRow('lists', {...local, 'group_id': null});
      }
    });
    return _Handled.done;
  }

  /// 수동 정렬 묶음에 없는 할 일이 섞였다: 그 줄만 빼고 보낸다.
  Future<_Handled?> _retargetSortRows(QueueEntry entry) async {
    final gone = <String>{};
    for (final row in entry.payload['rows']! as List) {
      final taskId = (row as Map)['task_id'] as String?;
      if (taskId != null && await _gone('tasks', taskId)) {
        gone.add(taskId);
      }
    }
    if (gone.isEmpty) {
      return null;
    }
    await _store.transaction(() async {
      if (await _stripSortRows(entry, gone)) {
        await _store.removeQueueEntry(entry.seq);
      }
      for (final row in await _store.allRows('sort_orders')) {
        if (gone.contains(row['task_id'])) {
          await _store.deleteRow('sort_orders', keyOf('sort_orders', row));
        }
      }
    });
    return _Handled.done;
  }
}
