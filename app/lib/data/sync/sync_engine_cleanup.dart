/// 3C 전의 코드가 `failed` 로 남긴 항목의 정리 (계약 2.6). 지금 코드는 `failed` 를 만들지 않는다.
///
/// - 옛 항목을 그대로 다시 보내지 않는다(옛 삭제가 지금 실행되거나 옛 글이 새 글을 덮는다). 서버 상태를 보고 정한다.
/// - 읽기가 실패하면 그 자리에서 멈춘다. 남은 것은 다음 보내기에서 다시 본다(여러 번 돌려도 같다).
part of 'sync_engine.dart';

extension SyncEngineCleanup on SyncEngine {
  Future<void> _cleanupFailed() async {
    Future<List<QueueEntry>> failed() async => [
      for (final entry in await _store.queueEntries())
        if (entry.status == queueFailed) entry,
    ];
    if ((await failed()).isEmpty || !await _confirmSession()) {
      return;
    }
    try {
      // 1) 사용자가 지운 새 행과 서버에 이미 있는 새 행을 먼저 가른다 (다시 만들기가 지운 것을 되살리지 않게).
      for (final entry in await failed()) {
        if (entry.keptRowId != null) {
          await _cleanupGoneInsert(entry);
        }
      }
      // 2) 남은 새 행은 지금 내용으로 다시 만들어 보낸다.
      for (final entry in await failed()) {
        // 앞의 다시 만들기가 함께 가져갔으면 건너뛴다.
        final still = (await failed()).any((e) => e.seq == entry.seq);
        if (still && entry.keptRowId != null) {
          await _cleanupUnsentInsert(entry);
        }
      }
      // 3) 수정은 행마다 필드별로.
      final updates = <(String, String), List<QueueEntry>>{};
      for (final entry in await failed()) {
        if (entry.kind == queueUpdateRow) {
          updates
              .putIfAbsent((
                entry.payload['table']! as String,
                entry.payload['id']! as String,
              ), () => [])
              .add(entry);
        }
      }
      for (final MapEntry(key: (table, id), value: entries)
          in updates.entries) {
        await _cleanupUpdates(table, id, entries);
      }
      // 4) 삭제·RPC·정렬은 다시 실행하지 않고 로컬을 서버 상태로 둔다.
      for (final entry in await failed()) {
        if (entry.keptRowId == null && entry.kind != queueUpdateRow) {
          await _revert(entry, strict: true);
        }
      }
    } on RemoteException {
      // 다음에 다시 본다.
    }
  }

  /// 옛 넣기 하나: 서버에 있으면 끝, 사용자가 지웠거나 영구 삭제됐으면 치운다. 그 밖은 그대로 둔다.
  Future<void> _cleanupGoneInsert(QueueEntry entry) async {
    final task = entry.kind == queueInsertTask;
    final table = task ? 'tasks' : 'checklist_items';
    final id = entry.keptRowId!;
    final local = await _store.getRow(table, id);
    // 할 일의 삭제 표시만으로는 사용자의 지우기가 아니다(목록 지우기도 켠다): 지우는 항목이 있어야 한다.
    final userDeleted =
        local == null ||
        (!task && local['deleted_at'] != null) ||
        (await _store.queueEntries()).any(
          (other) =>
              (other.kind == queueTrashTasks &&
                  (other.payload['task_ids']! as List).contains(id)) ||
              (other.kind == queueDeleteRow && other.payload['id'] == id),
        );
    if (await _remote.fetchRow(table, id) != null) {
      await _store.removeQueueEntry(entry.seq);
      return;
    }
    final purged = !userDeleted && await _remote.hasDeletion(table, id);
    if (!userDeleted && !purged) {
      return;
    }
    final held = purged ? _heldOf(entry) : null;
    await _store.transaction(() async {
      await _holdOrRemove(entry, held, null);
      if (task) {
        await _removeLocalTasks({id});
      } else {
        await _dropWritesFor({}, {id}, removeInserts: true);
        await _store.deleteRow(table, id);
      }
    });
  }

  /// 서버에 간 적 없는 옛 넣기: 지금 로컬 내용으로 다시 만든다. 또 거절되면 화면에 남는다.
  Future<void> _cleanupUnsentInsert(QueueEntry entry) async {
    if (entry.kind == queueInsertTask) {
      await _store.transaction(() async {
        final unsent = _keptIn(await _store.queueEntries()).tasks;
        final rows = await _store.allRows('tasks');
        var root = entry.keptRowId!;
        final seen = <String>{};
        while (seen.add(root)) {
          final parent = rows
              .where((r) => r['id'] == root)
              .firstOrNull?['parent_id'];
          if (parent is! String || !unsent.contains(parent)) {
            break;
          }
          root = parent;
        }
        // 목록 지우기가 켠 삭제 표시는 넣을 내용이 아니다. 목록이 없으면 받은편지함으로.
        final inbox = await _store.inboxList();
        for (final member in _subtree(root, rows, unsent)) {
          final row = rows.where((r) => r['id'] == member).first;
          final list = await _store.getRow('lists', '${row['list_id']}');
          await _store.putRow('tasks', {
            ...row,
            'deleted_at': null,
            if (list == null && inbox != null) 'list_id': inbox.id,
          });
        }
        // 다시 만든 넣기는 대기열 뒤에 선다: 앞에 남은 이 행들의 쓰기는 로컬 행에 이미 있으므로 치운다.
        await _dropWritesFor(
          _subtree(root, rows, unsent).toSet(),
          {},
          removeInserts: false,
        );
        await _rebuildTree(root);
      });
      return;
    }
    final taskId = (entry.payload['row']! as Map)['task_id']! as String;
    if (_keptIn(await _store.queueEntries()).tasks.contains(taskId)) {
      return; // 남은 할 일의 항목은 그 할 일과 함께 다시 만든다.
    }
    if (await _gone('tasks', taskId)) {
      await _store.transaction(() async {
        await _holdOrRemove(entry, _heldOf(entry), null);
        await _store.deleteRow('checklist_items', entry.keptRowId!);
      });
      return;
    }
    await _store.transaction(() async {
      await _dropWritesFor({}, {entry.keptRowId!}, removeInserts: false);
      await _rebuildItem(entry, await _checklistSnapshot(taskId));
    });
  }

  /// 한 행의 옛 수정들 (`seq` 순서). 서버가 안 바꾼 필드만 다시 보내고, 서버가 바꾼 필드는 서버 값을 두고 글을 보관한다.
  Future<void> _cleanupUpdates(
    String table,
    String id,
    List<QueueEntry> entries,
  ) async {
    Future<void> drop() async {
      for (final entry in entries) {
        await _store.removeQueueEntry(entry.seq);
      }
    }

    // 서버에 간 적 없는 행의 수정: 로컬 행에 이미 있고 다시 만들기가 가져간다.
    if ((await _unsavedTaskIds()).contains(id) ||
        await _insertPending(table, id) ||
        (await _keptItemIds()).contains(id)) {
      await drop();
      return;
    }
    final server = await _remote.fetchRow(table, id);
    final mine = <String, Object?>{};
    final base = <String, Object?>{};
    for (final entry in entries) {
      for (final change in (entry.payload['changes']! as Map).entries) {
        mine['${change.key}'] = change.value;
        base.putIfAbsent(
          '${change.key}',
          () => (entry.payload['base'] as Map?)?[change.key],
        );
      }
    }
    final resend = <String, Object?>{};
    final lost = <String, Object?>{};
    for (final field in mine.keys) {
      if (server != null && deepEquals(server[field], mine[field])) {
        continue;
      }
      if (server != null && deepEquals(server[field], base[field])) {
        resend[field] = mine[field];
      } else {
        lost[field] = mine[field];
      }
    }
    final text = <String, Object?>{
      if (table == 'tasks' || table == 'checklist_items')
        for (final field in const ['title', 'content'])
          if ('${lost[field] ?? ''}'.trim().isNotEmpty) field: lost[field],
    };
    await _store.transaction(() async {
      if (server == null) {
        await _store.deleteRow(table, id);
      } else {
        final later = <String, Object?>{
          for (final other in await _store.queueEntries())
            if (other.isPending &&
                other.kind == queueUpdateRow &&
                other.payload['id'] == id)
              ...Map<String, Object?>.from(other.payload['changes']! as Map),
        };
        await _store.putRow(table, {...server, ...resend, ...later});
      }
      if (resend.isEmpty) {
        await drop();
      } else {
        final first = entries.first;
        await _store.replaceQueueEntry(
          first.seq,
          payload: {
            'table': table,
            'id': id,
            'expected_version': (server!['version']! as num).toInt(),
            'changes': resend,
            'base': {for (final field in resend.keys) field: server[field]},
            'autosave': false,
          },
        );
        await _store.markQueueEntry(first.seq, queuePending);
        for (final entry in entries.skip(1)) {
          await _store.removeQueueEntry(entry.seq);
        }
      }
      if (text.isNotEmpty) {
        final seq = await _store.enqueue(
          kind: queueUpdateRow,
          rowIds: [id],
          payload: {
            'table': table,
            'id': id,
            _heldKey: {'table': table, 'id': id, ...text},
          },
        );
        await _store.markQueueEntry(seq, queueHeld);
      }
    });
  }
}
