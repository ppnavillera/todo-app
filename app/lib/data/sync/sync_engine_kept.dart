/// 화면에 남은(`kept`) 행을 다시 보낸다 (00 §8.3, 3C C2·C3·C5).
///
/// - **때**: 그 할 일(남은 하위·항목 포함)이 상세에서 빠질 때와 목록을 옮긴 때에 한 번. 자동 저장으로는 보내지 않는다.
///   담긴 목록이 지워지거나 보관되면 받은편지함으로 옮겨 바로 보낸다.
/// - **바뀐 것이 있을 때만**: 남은 항목의 `payload` 에 그때의 내용을 적어 두고(`_snapshot`) 지금 내용과 견준다. 저장되므로 앱을 다시 켜도 안다.
/// - **다시 만들기**: 처음 `payload` 가 아니라 지금의 로컬 행과 딸린 행으로 넣기를 새로 만든다. 새 항목은 「남은 것 출신」
///   표시(`_from_kept`)를 달아 「동기화 오류」 줄과 지우기 확인을 유지한다. 서버에 그 ID 가 이미 있으면 차이를 수정으로 보낸다.
part of 'sync_engine.dart';

/// 남은 항목의 `payload` 에 적는 「견줄 내용」. `_` 로 시작하므로 서버로 가지 않는다.
const String _snapshotKey = '_snapshot';

/// 서버에 넣는 열. 나머지(`user_id`·시각·`version`·`deleted_at`)는 서버가 정한다.
const Map<String, List<String>> _insertColumns = {
  'tasks': [
    'id',
    'list_id',
    'parent_id',
    'title',
    'content',
    'kind',
    'tags',
    'priority',
    'progress',
    'start_local',
    'due_local',
    'time_zone',
    'is_all_day',
    'is_floating',
    'repeat_rule',
    'repeat_basis',
    'repeat_first_date',
    'ex_dates',
    'reminders',
    'next_occurrence_at',
    'status',
    'completed_at',
    'is_collapsed',
    'pinned_at',
    'sort_order',
  ],
  'checklist_items': [
    'id',
    'task_id',
    'title',
    'is_checked',
    'sort_order',
    'is_all_day',
    'start_local',
    'time_zone',
    'completed_at',
  ],
};

/// 넣는 열 가운데 비울 수 있는 것.
const Set<String> _nullableColumns = {
  'parent_id',
  'start_local',
  'due_local',
  'time_zone',
  'repeat_rule',
  'repeat_basis',
  'repeat_first_date',
  'next_occurrence_at',
  'completed_at',
  'pinned_at',
};

JsonRow _insertValues(String table, JsonRow row) => {
  for (final column in _insertColumns[table]!)
    if (row[column] != null) column: row[column],
};

extension SyncEngineKept on SyncEngine {
  /// 서버에 저장된 적이 확인되지 않은 할 일: 남은 것과 남은 것 출신으로 다시 보내는 중인 것.
  Future<Set<String>> _unsavedTaskIds() async {
    final entries = await _store.queueEntries();
    return {
      ..._keptIn(entries).tasks,
      for (final entry in entries)
        if (entry.kind == queueInsertTask && entry.isResending)
          entry.payload['id']! as String,
    };
  }

  /// 넣기가 아직 대기열에 있는 할 일 (보류·남은 것·옛 `failed`): 서버에 있다고 확인되지 않았다.
  Future<Set<String>> _queuedTaskIds() async => {
    for (final entry in await _store.queueEntries())
      if (entry.kind == queueInsertTask && entry.status != queueHeld)
        entry.payload['id']! as String,
  };

  /// [rootId] 와 그 밑의 [among] 에 든 할 일. 부모가 먼저다.
  List<String> _subtree(String rootId, List<JsonRow> rows, Set<String> among) {
    final ids = [rootId];
    for (var i = 0; i < ids.length; i++) {
      for (final row in rows) {
        final id = row['id']! as String;
        if (row['parent_id'] == ids[i] &&
            among.contains(id) &&
            !ids.contains(id)) {
          ids.add(id);
        }
      }
    }
    return ids;
  }

  /// 할 일 [taskId] 의 지워지지 않은 체크 항목 (화면 순서).
  Future<List<JsonRow>> _liveItems(String taskId) async => [
    for (final item in await _store.allRows('checklist_items'))
      if (item['task_id'] == taskId && item['deleted_at'] == null) item,
  ]..sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));

  Future<String> _checklistSnapshot(String taskId) async => jsonEncode([
    for (final item in await _liveItems(taskId))
      _insertValues('checklist_items', item),
  ]);

  /// [rootId] 와 그 밑의 모든 할 일·항목의 내용.
  Future<String> _treeSnapshot(String rootId) async {
    final rows = await _store.allRows('tasks');
    final ids = _subtree(rootId, rows, {
      for (final row in rows)
        if (row['deleted_at'] == null) row['id']! as String,
    })..sort();
    // 컬렉션 리터럴 안에서 `for` 를 겹쳐 쓰며 `await` 하면 디버그 웹 컴파일러(DDC)가 잘못 컴파일한다. 풀어 쓴다.
    final contents = <Object>[];
    for (final id in ids) {
      for (final row in rows) {
        if (row['id'] == id) {
          contents.add(_insertValues('tasks', row));
          contents.add(await _checklistSnapshot(id));
        }
      }
    }
    return jsonEncode(contents);
  }

  /// 상세에서 [taskIds] 가 빠졌거나 목록을 옮겼다: 남은 것 가운데 내용이 바뀐 것을 한 번 다시 보낸다. 하위는 가장 위의
  /// 남은 부모부터 묶는다. 다음에 닫을 때 다시 볼 수 있으므로 실패는 삼킨다 (닫는 길을 막지 않는다).
  Future<void> resendKept(Iterable<String> taskIds) async {
    if (_disposed) {
      return;
    }
    try {
      // 남은 것이 없는 보통의 닫기는 트랜잭션을 열지 않는다.
      if (!(await _store.queueEntries()).any((e) => e.keptRowId != null)) {
        return;
      }
      var changed = false;
      await _store.transaction(() async {
        await _absorbKeptWrites();
        for (final taskId in taskIds) {
          final entries = await _store.queueEntries();
          final kept = _keptIn(entries);
          if (kept.tasks.contains(taskId)) {
            final rows = await _store.allRows('tasks');
            var root = taskId;
            final seen = <String>{};
            while (seen.add(root)) {
              final parent = rows
                  .where((r) => r['id'] == root)
                  .firstOrNull?['parent_id'];
              if (parent is! String || !kept.tasks.contains(parent)) {
                break;
              }
              root = parent;
            }
            final sent = entries
                .where((e) => e.keptRowId == root)
                .firstOrNull
                ?.payload[_snapshotKey];
            if (sent != null && sent != await _treeSnapshot(root)) {
              await _rebuildTree(root);
              changed = true;
            }
          } else {
            final items = [
              for (final entry in entries)
                if (entry.kind == queueInsertRow &&
                    entry.keptRowId != null &&
                    (entry.payload['row']! as Map)['task_id'] == taskId)
                  entry,
            ];
            if (items.isEmpty) {
              continue;
            }
            final now = await _checklistSnapshot(taskId);
            if (items.any(
              (e) =>
                  e.payload[_snapshotKey] != null &&
                  e.payload[_snapshotKey] != now,
            )) {
              for (final entry in items) {
                await _rebuildItem(entry, now);
              }
              changed = true;
            }
          }
        }
      });
      if (changed) {
        _afterWrite();
      }
    } on Object {
      // 다음에 다시 본다.
    }
  }

  /// 남은 할 일 [rootId] 와 남은 하위·항목·정렬 값의 넣기를 지금 내용으로 다시 만든다 (트랜잭션 안에서 부른다).
  Future<void> _rebuildTree(String rootId) async {
    final entries = await _store.queueEntries();
    final rows = await _store.allRows('tasks');
    final ids = _subtree(rootId, rows, _keptIn(entries).tasks);
    for (final entry in entries) {
      final mine = switch (entry.kind) {
        queueInsertTask => ids.contains(entry.payload['id']),
        queueInsertRow =>
          entry.payload['table'] == 'checklist_items' &&
              ids.contains((entry.payload['row'] as Map?)?['task_id']),
        _ => false,
      };
      if (mine && entry.status != queueHeld) {
        await _store.removeQueueEntry(entry.seq);
      }
    }
    for (final id in ids) {
      final row = rows.where((r) => r['id'] == id).first;
      await _store.enqueue(
        kind: queueInsertTask,
        rowIds: [id],
        payload: {
          ..._insertValues('tasks', row),
          fromKeptKey: true,
          _snapshotKey: await _treeSnapshot(id),
        },
      );
    }
    for (final id in ids) {
      final snapshot = await _checklistSnapshot(id);
      final items = await _liveItems(id)
        ..sort(
          (a, b) => ((a['sort_order'] as num?) ?? 0).compareTo(
            (b['sort_order'] as num?) ?? 0,
          ),
        );
      for (final item in items) {
        await _store.enqueue(
          kind: queueInsertRow,
          rowIds: [item['id']! as String, id],
          payload: {
            'table': 'checklist_items',
            'row': _insertValues('checklist_items', item),
            fromKeptKey: true,
            _snapshotKey: snapshot,
          },
        );
      }
    }
    final sorted = [
      for (final row in await _store.allRows('sort_orders'))
        if (ids.contains(row['task_id'])) row,
    ];
    if (sorted.isNotEmpty) {
      await _store.enqueue(
        kind: queueUpsertRows,
        rowIds: [for (final row in sorted) keyOf('sort_orders', row)],
        payload: {
          'table': 'sort_orders',
          'on_conflict': 'user_id,view_key,task_id',
          'rows': [
            for (final row in sorted)
              {
                'view_key': row['view_key'],
                'task_id': row['task_id'],
                'sort_order': row['sort_order'],
              },
          ],
          'created': <String>[],
          'previous': <Object>[],
        },
      );
    }
  }

  /// 남은 체크 항목 하나의 넣기를 지금 내용으로 다시 만든다 (트랜잭션 안에서 부른다).
  Future<void> _rebuildItem(QueueEntry entry, String snapshot) async {
    final id = (entry.payload['row']! as Map)['id']! as String;
    final item = await _store.getRow('checklist_items', id);
    await _store.removeQueueEntry(entry.seq);
    if (item == null || item['deleted_at'] != null) {
      return;
    }
    await _store.enqueue(
      kind: queueInsertRow,
      rowIds: [id, item['task_id']! as String],
      payload: {
        'table': 'checklist_items',
        'row': _insertValues('checklist_items', item),
        fromKeptKey: true,
        _snapshotKey: snapshot,
      },
    );
  }

  Future<void> _flushIfKept() async {
    try {
      if (!_disposed &&
          (await _store.queueEntries()).any((e) => e.status == queueKept)) {
        await flush();
      }
    } on Object {
      // 다음 당겨오기나 보내기에서 다시 본다.
    }
  }

  /// 담긴 목록이 없어진 남은 뿌리 할 일 [row] 가 갈 곳: 상위가 살아 있으면 상위의 목록, 아니면 상위를 떼고 받은편지함
  /// (00 §8.3, 계약 E3). 받은편지함을 아직 모르면 null.
  Future<({String listId, Object? parentId, bool inbox})?> _homeFor(
    JsonRow row,
  ) async {
    final parentId = row['parent_id'];
    if (parentId is String) {
      final parent = await _store.getRow('tasks', parentId);
      if (parent != null && parent['deleted_at'] == null) {
        final list = await _store.getRow('lists', '${parent['list_id']}');
        if (list != null && list['is_closed'] != true) {
          return (
            listId: parent['list_id']! as String,
            parentId: parentId,
            inbox: false,
          );
        }
      }
    }
    final inbox = await _store.inboxList();
    return inbox == null
        ? null
        : (listId: inbox.id, parentId: null, inbox: true);
  }

  /// 남은 할 일의 목록이 지워지거나 보관됐으면 받은편지함으로 옮겨 다시 보낸다 (C3). 옮긴 것이 있으면 true.
  Future<bool> _rehomeKept() async {
    // 옛 `failed` 는 정리(2.6)가 먼저 본다.
    if (!(await _store.queueEntries()).any((e) => e.status == queueKept)) {
      return false;
    }
    final moved = <String>[];
    var rebuilt = false;
    await _store.transaction(() async {
      final current = _keptIn([
        for (final entry in await _store.queueEntries())
          if (entry.status == queueKept) entry,
      ]).tasks;
      for (final id in current) {
        final rows = await _store.allRows('tasks');
        final row = rows.where((r) => r['id'] == id).firstOrNull;
        if (row == null || current.contains(row['parent_id'])) {
          continue; // 하위는 위의 남은 부모와 함께 옮긴다.
        }
        final list = await _store.getRow('lists', '${row['list_id']}');
        final gone = list == null || list['is_closed'] == true;
        // 목록 지우기는 안의 할 일에 삭제 표시를 켠다. 남은 할 일에는 휴지통이 없으므로 사용자의 지우기가 아니다.
        final marked = row['deleted_at'] != null;
        if (!gone && !marked) {
          continue;
        }
        final home = await _homeFor(row);
        if (home == null) {
          continue;
        }
        for (final member in _subtree(id, rows, current)) {
          final task = rows.where((r) => r['id'] == member).first;
          await _store.putRow('tasks', {
            ...task,
            'list_id': home.listId,
            if (member == id) 'parent_id': home.parentId,
            'deleted_at': null,
          });
        }
        await _rebuildTree(id);
        if (home.inbox) {
          moved.add(id);
        }
        rebuilt = true;
      }
    });
    for (final id in moved) {
      _notice(SyncNoticeKind.movedToInbox, table: 'tasks', rowId: id);
    }
    return rebuilt;
  }

  /// 「남은 것 출신」의 넣기: 앞선 시도가 반영되고 응답만 잃었으면 그 뒤에 고친 것이 버려지지 않게 차이를 수정으로 보낸다.
  Future<void> _sendRebuilt(QueueEntry entry) async {
    final task = entry.kind == queueInsertTask;
    final table = task ? 'tasks' : entry.payload['table']! as String;
    final values = task
        ? <String, Object?>{
            for (final field in entry.payload.entries)
              if (!field.key.startsWith('_') && field.key != _heldKey)
                field.key: field.value,
          }
        : Map<String, Object?>.from(entry.payload['row']! as Map);
    final id = values['id']! as String;
    final server = await _remote.fetchRow(table, id);
    if (server == null) {
      return task
          ? _remote.insertTask(values)
          : _remote.insertRow(table, values);
    }
    // 넣은 뒤 누가 고쳤으면(version 이 처음 값이 아니면) 내 값으로 덮지 않는다 (00 §8.3).
    if ((server['version']! as num).toInt() != 1) {
      return _keepServer(entry, table, id, values);
    }
    // 비운 값은 넣기에 싣지 않으므로, 비울 수 있는 열은 없는 것도 견준다.
    final changes = <String, Object?>{
      for (final column in _insertColumns[table]!)
        if (column != 'id' &&
            (values[column] != null || _nullableColumns.contains(column)) &&
            !deepEquals(server[column], values[column]))
          column: values[column],
    };
    if (changes.isNotEmpty) {
      await _remote.updateRow(
        table,
        id,
        expectedVersion: (server['version']! as num).toInt(),
        changes: changes,
      );
    }
  }

  /// 넣기는 반영됐는데 그 뒤에 서버의 행이 바뀌었다: 서버 값을 두고, 다른 글은 보관하고 「다른 기기에서 바뀜」을 알린다.
  Future<void> _keepServer(
    QueueEntry entry,
    String table,
    String id,
    Map<String, Object?> values,
  ) async {
    String plain(Object? text) =>
        '${text ?? ''}'.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    JsonRow? server;
    var differs = false;
    final stored = await _storeServerRows(
      seq: entry.seq,
      mark: await _deletionsMark(),
      rereadIfOlder: true,
      read: (_) async {
        server = await _remote.fetchRow(table, id);
        return [(table: table, id: id, row: server)];
      },
      also: (rows, later) async {
        final text = _textOf(table, id, {
          for (final field in const ['title', 'content'])
            if (plain(server?[field]) != plain(values[field]))
              field: values[field],
        });
        if (server == null) {
          await _store.deleteRow(table, id);
        }
        differs = text != null;
        if (text != null) {
          await _holdText(table, id, text);
        }
      },
    );
    if (!stored) {
      // 읽는 사이가 계속 바뀐다: 항목을 두고 다음에 다시 보낸다.
      throw const RemoteException.network();
    }
    if (differs) {
      _notice(SyncNoticeKind.changedElsewhere, table: table, rowId: id);
    }
  }
}
