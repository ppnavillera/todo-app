part of 'sync_engine.dart';

/// 거절된 쓰기 (00 §8.3, 3C 후속, 사람 결정 2026-12-24).
///
/// - 서버에 간 적 없는 새 할 일·체크 항목은 `kept`: 행이 화면에 남고 「동기화 오류」를 보인다. 그 행을 향한 뒤 쓰기는 보내지 않는다
///   (로컬에 먼저 썼으므로 행에는 이미 반영돼 있다).
/// - 서버에 있던 행의 거절된 수정은 서버 상태로 되돌리고 안내하며, 사용자가 쓴 글은 `held` 로 보관한다.
/// - 거절은 세션을 확인하고(내 받은편지함 행 읽기) 같은 쓰기를 한 번 더 보내 같은 오류일 때만 믿는다 (`_flushOnce`).

/// 거절 처리의 결과.
enum _Handled {
  /// 끝냈거나 고쳐 두었다: 다음 항목으로.
  done,

  /// 필요한 것을 읽지 못했다: 아무것도 바꾸지 않았고 잠시 뒤 다시.
  resend,

  /// 지금은 알 수 없다: 이번 회차만 넘긴다.
  skip,
}

/// 보관한 글의 항목 내용 (`held`). 다시 시도·버리기 화면은 스프린트 9.
/// 「영구 삭제」 확인 창이 가리키는 것: 노트인가, 지워지는 할 일 수(자신 + 하위).
typedef PermanentDelete = ({bool note, int count});

const String _heldKey = 'held';
const String _fromOtherKey = 'from_other';

// 가려진 체크 항목(Q220)의 보관 줄 표시. 뜻은 `harness/reviews/sprint-6a-wire.md` 의 표와 같다.

/// 이번 가려짐의 보관 글이다: 그 뒤에 친 글로 바꿀 수 있다. 할 일이 체크리스트가 되면 뗀다.
const String _hiddenItemKey = 'hidden_item';

/// 이 항목이 가려졌다고 알렸다. 떼지 않는다: 같은 항목은 다시 알리지 않는다.
const String _hiddenToldKey = 'hidden_told';

/// 내 전환이 버려져 가려진 것이라 알리지 않는다. 할 일이 체크리스트가 되면 뗀다.
const String _hiddenQuietKey = 'hidden_quiet';

/// 안내 없이 보관한 줄이다. 떼지 않는다: 같은 글이 이미 있어 줄을 더하지 않아도 뒤의 안내를 막지 않는다.
const String _heldQuietlyKey = 'held_quietly';
const String _fromTitleKey = 'from_title';

/// 자동 저장 항목에 적는 실행 ID (`run_presence.dart`).
const String _runKey = 'run';

/// 체크리스트 전환 RPC 의 `payload`(인자 밖)에 적는 전환 직전 본문. 전환은 본문을 비우므로, 다른 곳이 그사이 본문을 바꿨는지 본다.
const String _fromContentKey = 'from_content';
const String _fromTaskKey = 'from_task';

/// 다른 곳이 본문을 바꾼 것을 알게 된 전환 RPC. 이 항목과 그 뒤의 같은 행 쓰기는 version 을 올려 주지 않는다:
/// 올리면 전환이 남의 본문을 지운다. 충돌로 돌아와 「다른 기기에서 바뀜」으로 끝난다.
const String _staleSwitchKey = 'stale_content';

/// 위의 전환이 서버를 지나갔을 때 그 뒤의 수정에 적는다. 남의 본문은 앞 충돌이 이미 알렸으니, 이미 보관한 글이 다시 지기만
/// 하면 알리지 않는다.
const String _reportedKey = 'switch_reported';

/// [_staleSwitchKey] 를 적은 전환에, 그 할 일의 「다른 기기에서 바뀜」을 앞 충돌이 이미 알렸다고 적는다. 그 전환이 취소될 때 같은
/// 안내를 또 하지 않는다 (Q227).
const String _toldKey = 'switch_told';

/// Postgres 의 RLS 위반 코드. 없어진 목록·부모·그룹을 가리키는 쓰기가 받는다 (`…0003` 의 정책과 `t0_refs`).
const String _rlsCode = '42501';

/// 화면에 남은 행.
typedef _Kept = ({Set<String> tasks, Set<String> items});

extension SyncEngineReject on SyncEngine {
  // ── 남은 행 ───────────────────────────────────────────────────────

  _Kept _keptIn(List<QueueEntry> entries) {
    final tasks = <String>{};
    final items = <String>{};
    for (final entry in entries) {
      final id = entry.keptRowId;
      if (id != null) {
        (entry.kind == queueInsertTask ? tasks : items).add(id);
      }
    }
    return (tasks: tasks, items: items);
  }

  /// 서버에 간 적 없이 화면에 남은 할 일 ID 들. 로컬 한도 검사·상위 연결 후보·첨부·지우기가 따로 다룬다.
  Future<Set<String>> keptTaskIds() async =>
      _keptIn(await _store.queueEntries()).tasks;

  Future<Set<String>> _keptItemIds() async =>
      _keptIn(await _store.queueEntries()).items;

  /// [taskId] 를 지우기 전에 「영구 삭제」 확인이 필요한가 (00 §8.3): 거절돼 서버에 없는 할 일만이고, 제목·본문·항목·
  /// 하위·첨부가 모두 빈 것은 묻지 않는다. 필요 없으면 null (아직 보내지 않은 새 할 일도 null).
  Future<PermanentDelete?> permanentDeleteOf(String taskId) async {
    if (!(await _unsavedTaskIds()).contains(taskId)) {
      return null;
    }
    final row = await _store.getRow('tasks', taskId);
    if (row == null || row['deleted_at'] != null) {
      return null;
    }
    // 세는 것과 지우는 것([_deleteKept])은 같다: 자신과 서버에 아직 없는 하위.
    final rows = await _store.allRows('tasks');
    final gone = {
      for (final other in rows)
        if (other['deleted_at'] != null) other['id'],
    };
    final ids = [
      for (final id in _subtree(taskId, rows, await _queuedTaskIds()))
        if (!gone.contains(id)) id,
    ];
    if (ids.length == 1 &&
        '${row['title'] ?? ''}'.trim().isEmpty &&
        '${row['content'] ?? ''}'.trim().isEmpty &&
        !await taskHasDependents(taskId) &&
        await taskAttachmentCount(taskId) == 0) {
      return null;
    }
    return (note: row['kind'] == 'note', count: ids.length);
  }

  /// 남은 행을 향한 보류 쓰기를 치운다. 보내기 전에, 그리고 남은 행을 다루기 전에 부른다.
  Future<void> _absorbKeptWrites() async {
    if (!(await _store.queueEntries()).any((e) => e.status == queueKept)) {
      return;
    }
    await _store.transaction(() async {
      // 옛 `failed` 넣기는 여기서 다루지 않는다: 그 행의 삭제 항목은 정리(2.6)가 사용자의 지우기를 가르는 근거다.
      final kept = _keptIn([
        for (final entry in await _store.queueEntries())
          if (entry.status == queueKept) entry,
      ]);
      await _dropWritesFor(kept.tasks, kept.items, removeInserts: false);
    });
  }

  /// [tasks]·[items] 를 향한 대기열 항목을 치운다 (트랜잭션 안에서 부른다).
  ///
  /// [removeInserts] 가 거짓이면(남은 행) 새 하위 할 일의 넣기는 함께 남기고(`kept`), 남은 부모에 연결한 **서버의** 할 일은 연결을
  /// 되돌리고 안내한다. 참이면(남은 행을 지움) 그 행의 넣기까지 모두 지운다.
  Future<void> _dropWritesFor(
    Set<String> tasks,
    Set<String> items, {
    required bool removeInserts,
  }) async {
    Future<bool> itemOfDeadTask(String itemId) async {
      final item = await _store.getRow('checklist_items', itemId);
      return item != null && tasks.contains(item['task_id']);
    }

    for (final entry in await _store.queueEntries()) {
      if (entry.status == queueHeld) {
        continue;
      }
      final payload = entry.payload;
      var drop = false;
      switch (entry.kind) {
        case queueInsertTask:
          if (removeInserts) {
            drop = tasks.contains(payload['id']);
          } else if (entry.isPending && tasks.contains(payload['parent_id'])) {
            // 남은 할 일 밑의 새 하위: 서버에 부모가 없다. 함께 남긴다 (C1).
            tasks.add(payload['id']! as String);
            await _store.markQueueEntry(entry.seq, queueKept);
          }
        case queueInsertRow:
          if (payload['table'] == 'checklist_items') {
            final row = payload['row']! as Map;
            drop =
                tasks.contains(row['task_id']) ||
                (removeInserts && items.contains(row['id']));
          }
        case queueUpdateRow:
          final table = payload['table']! as String;
          final id = payload['id']! as String;
          if (table == 'tasks') {
            if (tasks.contains(id)) {
              drop = true;
            } else if (tasks.contains(
              (payload['changes']! as Map)['parent_id'],
            )) {
              await _unlinkFromKept(entry);
            }
          } else if (table == 'checklist_items') {
            drop = items.contains(id) || await itemOfDeadTask(id);
          }
        case queueDeleteRow:
          drop = tasks.contains(payload['id']) || items.contains(payload['id']);
        case queueTrashTasks:
          final gone = {
            for (final id in (payload['task_ids']! as List).cast<String>())
              if (tasks.contains(id)) id,
          };
          if (gone.isNotEmpty) {
            await _writeTrashEntry(_withoutTrashIds(entry, gone), entry.seq);
          }
        case queueRpc:
          final target = payload['target'] as Map?;
          final id = target?['id'];
          final table = target?['table'];
          if ((table == 'tasks' && tasks.contains(id)) ||
              (table == 'checklist_items' &&
                  (items.contains(id) || await itemOfDeadTask('$id')))) {
            drop = true;
          } else {
            await _stripRefs(entry, {...tasks, ...items});
          }
        case queueUpsertRows:
          drop = await _stripSortRows(entry, tasks);
      }
      if (drop) {
        await _store.removeQueueEntry(entry.seq);
      }
    }
  }

  /// 남은 부모에 연결한 수정: 서버가 받을 수 없으므로 연결만 되돌리고 안내한다. 함께 바꾼 값은 보낸다.
  Future<void> _unlinkFromKept(QueueEntry entry) async {
    final payload = entry.payload;
    final id = payload['id']! as String;
    final changes = Map<String, Object?>.from(payload['changes']! as Map)
      ..remove('parent_id');
    final base = Map<String, Object?>.from(payload['base']! as Map);
    final before = base.remove('parent_id');
    final local = await _store.getRow('tasks', id);
    if (local != null) {
      await _store.putRow('tasks', {...local, 'parent_id': before});
    }
    if (changes.isEmpty) {
      await _store.removeQueueEntry(entry.seq);
    } else {
      await _store.replaceQueueEntry(
        entry.seq,
        payload: {...payload, 'changes': changes, 'base': base},
      );
    }
    _notice(SyncNoticeKind.saveFailed, table: 'tasks', rowId: id);
  }

  /// RPC 의 로컬 효과 목록에서 남은 행을 뺀다: 충돌·되돌리기가 서버에 없는 행을 다시 읽어 지우지 않게.
  Future<void> _stripRefs(QueueEntry entry, Set<String> ids) async {
    final effect = entry.payload['effect'];
    if (effect is! Map || !entry.rowIds.any(ids.contains)) {
      return;
    }
    List<Object?> rest(Object? refs) => [
      for (final ref in (refs as List?) ?? const [])
        if (ref is! Map || !ids.contains(ref['id'])) ref,
    ];
    await _store.replaceQueueEntry(
      entry.seq,
      rowIds: [
        for (final id in entry.rowIds)
          if (!ids.contains(id)) id,
      ],
      payload: {
        ...entry.payload,
        'effect': {
          'inserted': rest(effect['inserted']),
          'changed': rest(effect['changed']),
          'deleted': rest(effect['deleted']),
        },
      },
    );
  }

  /// 수동 정렬 묶음에서 [tasks] 의 줄을 뺀다. 남는 줄이 없으면 true (항목을 지운다).
  Future<bool> _stripSortRows(QueueEntry entry, Set<String> tasks) async {
    final payload = entry.payload;
    if (payload['table'] != 'sort_orders') {
      return false;
    }
    final rows = payload['rows']! as List;
    // `rows` 와 `rowIds` 는 같은 순서다 (`saveSortOrders`).
    final keep = [
      for (var i = 0; i < rows.length; i++)
        if (!tasks.contains((rows[i] as Map)['task_id'])) i,
    ];
    if (keep.length == rows.length) {
      return false;
    }
    if (keep.isEmpty) {
      return true;
    }
    final rowIds = [
      for (final i in keep)
        if (i < entry.rowIds.length) entry.rowIds[i],
    ];
    await _store.replaceQueueEntry(
      entry.seq,
      rowIds: rowIds,
      payload: {
        ...payload,
        'rows': [for (final i in keep) rows[i]],
        'created': [
          for (final id in (payload['created'] as List?) ?? const [])
            if (rowIds.contains(id)) id,
        ],
        'previous': [
          for (final prev in (payload['previous'] as List?) ?? const [])
            if (prev is Map && rowIds.contains(prev['id'])) prev,
        ],
      },
    );
    return false;
  }

  /// 남은 할 일을 지운다 (트랜잭션 밖에서 부른다): 자기와 남은 하위·체크 항목·정렬 값·대기열 항목을 로컬에서 바로 지운다.
  /// 휴지통은 없다. 다시 보내는 중이라 요청이 이미 나갔으면 서버에서도 영구 삭제한다 (없는 ID 면 서버는 아무것도 하지 않는다).
  Future<void> _deleteKept(String id) async {
    await _absorbKeptWrites();
    var purging = false;
    await _store.transaction(() async {
      final ids = _subtree(
        id,
        await _store.allRows('tasks'),
        await _queuedTaskIds(),
      ).toSet();
      final sent = [
        for (final entry in await _store.queueEntries())
          if (entry.kind == queueInsertTask &&
              entry.isPending &&
              entry.attempts > 0 &&
              ids.contains(entry.payload['id']))
            entry.payload['id']! as String,
      ];
      _deletedHere.addAll(ids);
      await _removeLocalTasks(ids);
      if (sent.isNotEmpty) {
        await _applyRpcInTransaction(
          Rpc.purgeTasks(taskIds: sent, skipTrash: true),
          targetTable: 'tasks',
          targetId: sent.first,
          effect: LocalEffect(
            deletes: [for (final sentId in sent) (table: 'tasks', id: sentId)],
          ),
        );
        purging = true;
      }
    });
    if (purging) {
      _afterWrite();
    }
  }

  /// 서버에 없는 할 일들을 로컬에서 지운다 (딸린 항목·정렬 값·대기열 항목까지). 트랜잭션 안에서 부른다.
  Future<void> _removeLocalTasks(Set<String> ids) async {
    final items = {
      for (final item in await _store.allRows('checklist_items'))
        if (ids.contains(item['task_id'])) item['id']! as String,
    };
    await _dropWritesFor(ids, items, removeInserts: true);
    for (final item in items) {
      await _store.deleteRow('checklist_items', item);
    }
    for (final row in await _store.allRows('sort_orders')) {
      if (ids.contains(row['task_id'])) {
        await _store.deleteRow('sort_orders', keyOf('sort_orders', row));
      }
    }
    for (final id in ids) {
      await _store.deleteRow('tasks', id);
    }
  }

  /// 남은 체크 항목을 지운다 (트랜잭션 안에서 부른다). 남은 것이 아니면 false.
  Future<bool> _removeKeptItem(String itemId) async {
    if (!(await _keptItemIds()).contains(itemId)) {
      return false;
    }
    await _dropWritesFor({}, {itemId}, removeInserts: true);
    await _store.deleteRow('checklist_items', itemId);
    return true;
  }

  // ── 거절 처리 ─────────────────────────────────────────────────────

  /// 같은 세션으로 내 받은편지함 행이 읽히는가. 세션 없음·갱신 중·계정 전환을 거절로 읽지 않게 한다 (3C 3.2).
  Future<bool> _confirmSession() async {
    final inbox = await _store.inboxList();
    if (inbox == null) {
      return false;
    }
    try {
      return await _remote.fetchRow('lists', inbox.id) != null;
    } on RemoteException {
      return false;
    }
  }

  /// 확인까지 마친 거절 [e] 를 [entry] 의 종류대로 처리한다.
  Future<_Handled> _handleRejected(QueueEntry entry, RemoteException e) async {
    // 처리하는 사이 지워진 항목(남은 것 지우기)은 버린다.
    if (!(await _store.queueEntries()).any((q) => q.seq == entry.seq)) {
      return _Handled.done;
    }
    final code = e.message.trim();
    try {
      switch (entry.kind) {
        case queueInsertTask:
          return await _rejectedNewTask(entry, e);
        case queueInsertRow:
          if (entry.payload['table'] == 'checklist_items') {
            return await _rejectedNewItem(entry, e);
          }
          return await _retargetWrite(entry, e) ??
              await _rejectedWrite(entry, await _noticeCode(entry, e));
        case queueRpc:
          return await _rejectedRpc(entry, code);
        default:
          if (code == 'NOT_FOUND' && await _dropItemDelete(entry)) {
            return _Handled.done;
          }
          return await _retargetWrite(entry, e) ??
              await _rejectedWrite(entry, await _noticeCode(entry, e));
      }
    } on RemoteException {
      // 진단에 필요한 읽기가 실패했다: 아무것도 바꾸지 않고 다시 보낸다.
      return _Handled.resend;
    }
  }

  /// 안내·남은 줄에 적을 코드. 할 일 쓰기의 `limit` 이 알림 한도 값이고 할 일 수 한도 값이 아니면 알림 때문의
  /// 거절이다 (Q258). 가릴 수 없으면 서버가 준 코드 그대로.
  Future<String> _noticeCode(QueueEntry entry, RemoteException e) async {
    final code = e.message.trim();
    final detail = limitDetailOf(e);
    if (detail == null || entry.rejectedTable != 'tasks') {
      return code;
    }
    var reminder = false;
    for (final plan in const ['free', 'pro']) {
      final row = await _store.getRow('plan_limits', plan);
      if (row?['max_tasks_per_list'] == detail.limit) {
        return code;
      }
      reminder |= row?['max_reminders'] == detail.limit;
    }
    return reminder ? '$reminderLimitCodePrefix${detail.limit}' : code;
  }

  /// 서버에 없는 체크 항목의 **삭제만** 담은 수정은 이미 끝난 것이다: 글이 없고 누른 대로 없다. 취소된 전환이 만들려던 항목의
  /// 지우기(체크리스트로 바꿨다 되돌리기)가 여기에 온다 (Q236). 다른 것이면 false.
  Future<bool> _dropItemDelete(QueueEntry entry) async {
    final changes = entry.payload['changes'];
    if (entry.kind != queueUpdateRow ||
        entry.payload['table'] != 'checklist_items' ||
        changes is! Map ||
        changes.keys.any((key) => key != 'deleted_at') ||
        changes['deleted_at'] == null) {
      return false;
    }
    await _store.transaction(() async {
      await _store.removeQueueEntry(entry.seq);
      await _store.deleteRow('checklist_items', entry.payload['id']! as String);
    });
    return true;
  }

  /// 서버 상태로 되돌리고 안내한다. 사용자가 쓴 글이 있으면 보관한다.
  Future<_Handled> _rejectedWrite(QueueEntry entry, String code) async =>
      await _revert(entry, code: code, strict: true, held: _heldOf(entry))
      ? _Handled.done
      : _Handled.resend;

  /// 보관할 글. 할 일의 제목·본문, 체크 항목의 글. 목록·태그 이름, 삭제·완료·정렬·고정은 글이 아니다.
  Map<String, Object?>? _textOf(String table, Object? id, Object? values) {
    if ((table != 'tasks' && table != 'checklist_items') || values is! Map) {
      return null;
    }
    final text = <String, Object?>{
      for (final field in const ['title', 'content'])
        if ('${values[field] ?? ''}'.trim().isNotEmpty) field: values[field],
    };
    return text.isEmpty ? null : {'table': table, 'id': id, ...text};
  }

  /// 이 쓰기가 보내려던 글.
  Map<String, Object?>? _heldOf(QueueEntry entry) {
    final payload = entry.payload;
    return switch (entry.kind) {
      queueInsertTask => _textOf('tasks', payload['id'], payload),
      queueInsertRow => _textOf(
        payload['table']! as String,
        (payload['row'] as Map?)?['id'],
        payload['row'],
      ),
      queueUpdateRow => _textOf(
        payload['table']! as String,
        payload['id'],
        payload['changes'],
      ),
      _ => null,
    };
  }

  /// 새 행의 넣기를 버릴 때 보관할 글: 처음 `payload` 가 아니라 **마지막에 친 글**(로컬 행, 행이 이미 없으면 뒤의 수정까지).
  Future<Map<String, Object?>?> _heldNow(QueueEntry entry) async {
    final task = entry.kind == queueInsertTask;
    final table = task ? 'tasks' : entry.payload['table']! as String;
    final values = task ? entry.payload : entry.payload['row']! as Map;
    final id = values['id']! as String;
    var row = await _store.getRow(table, id);
    if (row == null) {
      row = Map<String, Object?>.from(values);
      for (final other in await _store.queueEntries()) {
        if (other.kind == queueUpdateRow &&
            other.status != queueHeld &&
            other.payload['table'] == table &&
            other.payload['id'] == id) {
          row.addAll(
            Map<String, Object?>.from(other.payload['changes']! as Map),
          );
        }
      }
    }
    return _textOf(table, id, row);
  }

  /// [held] 가운데 아직 보관하지 않은 글. 같은 행·필드·글이 이미 있으면 뺀다(대기열의 수정과 치던 글 기록이 같은 글을
  /// 함께 가질 수 있다). 남는 글이 없으면 null.
  Future<Map<String, Object?>?> _notYetHeld(Map<String, Object?> held) async {
    final rest = Map<String, Object?>.from(held);
    for (final entry in await _store.queueEntries()) {
      final other = entry.payload[_heldKey];
      if (entry.status != queueHeld ||
          other is! Map ||
          other['table'] != held['table'] ||
          other['id'] != held['id']) {
        continue;
      }
      rest.removeWhere(
        (field, value) =>
            field != 'table' &&
            field != 'id' &&
            other.containsKey(field) &&
            sameText(other[field], value),
      );
    }
    return rest.keys.any((field) => field != 'table' && field != 'id')
        ? rest
        : null;
  }

  /// 글만 담은 보관 항목을 더한다 (트랜잭션 안에서 부른다). 새로 더했으면 true (같은 글이 이미 있으면 false).
  /// [fromOther] 는 내 글이 아니라 내 글에 덮인 남의 글이라는 표시다.
  Future<bool> _holdText(
    String table,
    String id,
    Map<String, Object?> text, {
    bool fromOther = false,
    Set<String> marks = const {},
  }) async {
    final held = await _notYetHeld({'table': table, 'id': id, ...text});
    if (held == null) {
      return false;
    }
    final seq = await _store.enqueue(
      kind: queueUpdateRow,
      rowIds: [id],
      payload: {
        'table': table,
        'id': id,
        _heldKey: held,
        if (fromOther) _fromOtherKey: true,
        for (final mark in marks) mark: true,
      },
    );
    await _store.markQueueEntry(seq, queueHeld);
    return true;
  }

  /// 항목 [itemId] 의 보관 줄.
  Future<List<QueueEntry>> _heldItemEntries(String itemId) async => [
    for (final entry in await _store.queueEntries())
      if (entry.status == queueHeld &&
          entry.payload['table'] == 'checklist_items' &&
          entry.payload['id'] == itemId)
        entry,
  ];

  Future<void> _replaceHeld(
    QueueEntry entry, {
    String? title,
    Set<String> add = const {},
    Set<String> drop = const {},
  }) => _store.replaceQueueEntry(
    entry.seq,
    payload: {
      for (final field in entry.payload.entries)
        if (!drop.contains(field.key)) field.key: field.value,
      for (final mark in add) mark: true,
      if (title != null)
        _heldKey: {...entry.payload[_heldKey]! as Map, 'title': title},
    },
  );

  /// 화면에 안 보이게 된 항목의 글을 보관한다 (트랜잭션 안에서 부른다). [quiet] 는 내 전환이 버려져 안 보이는 것이다.
  /// 「다른 기기에서 바뀜」을 알려야 하면 true.
  Future<bool> _keepHidden(
    String itemId,
    String title, {
    bool quiet = false,
  }) async {
    final entries = await _heldItemEntries(itemId);
    bool has(QueueEntry entry, String mark) => entry.payload[mark] == true;
    if (!quiet &&
        entries.any(
          (e) => has(e, _hiddenToldKey) || has(e, _hiddenQuietKey),
        )) {
      return false;
    }
    final text = _textOf('checklist_items', itemId, {'title': title});
    if (text == null) {
      return false;
    }
    final marks = {
      _hiddenItemKey,
      if (quiet) _hiddenQuietKey else _hiddenToldKey,
    };
    final added = await _holdText(
      'checklist_items',
      itemId,
      text,
      marks: {...marks, if (quiet) _heldQuietlyKey},
    );
    if (added) {
      return !quiet;
    }
    // 같은 글이 이미 있다. 안내 없이 보관한 것이거나 내 전환 때문이면 표시를 더한다.
    final same = entries
        .where((e) => sameText((e.payload[_heldKey]! as Map)['title'], title))
        .firstOrNull;
    if (same == null) {
      return false;
    }
    await _replaceHeld(same, add: marks);
    return !quiet && has(same, _heldQuietlyKey);
  }

  /// 이번 가려짐의 보관 글을 마지막에 친 [title] 로 바꾼다 (트랜잭션 안에서 부른다). 바꿨으면 true: 안내는 다시 하지
  /// 않는다. 항목이 지워졌거나 할 일이 다시 체크리스트면 false 다. 그 글은 저장할 수 없는 글의 길(S18)로 간다.
  Future<bool> _refreshHiddenText(String itemId, String title) async {
    final item = await _store.getRow('checklist_items', itemId);
    if (item == null || item['deleted_at'] != null) {
      return false;
    }
    final task = await _store.getRow('tasks', '${item['task_id']}');
    if (task == null ||
        task['deleted_at'] != null ||
        task['kind'] == 'checklist') {
      return false;
    }
    final entry = (await _heldItemEntries(
      itemId,
    )).where((e) => e.payload[_hiddenItemKey] == true).firstOrNull;
    if (entry == null) {
      return false;
    }
    await _replaceHeld(entry, title: title);
    return true;
  }

  /// 할 일 [taskId] 가 체크리스트가 됐다 (트랜잭션 안에서 부른다): 항목이 다시 보이므로 이번 가려짐이 끝났다.
  Future<void> _endHiddenEpisode(String taskId) async {
    for (final entry in await _store.queueEntries()) {
      if (entry.status != queueHeld ||
          (entry.payload[_hiddenItemKey] != true &&
              entry.payload[_hiddenQuietKey] != true)) {
        continue;
      }
      final item = await _store.getRow(
        'checklist_items',
        '${entry.payload['id']}',
      );
      if (item?['task_id'] == taskId) {
        await _replaceHeld(entry, drop: {_hiddenItemKey, _hiddenQuietKey});
      }
    }
  }

  /// 함께 지워지는 체크 항목의 글을 보관한다 (트랜잭션 안에서 부른다).
  Future<void> _holdItemsOf(String taskId) async {
    for (final item in await _liveItems(taskId)) {
      final id = item['id']! as String;
      final held = _textOf('checklist_items', id, item);
      if (held != null) {
        await _holdText('checklist_items', id, held);
      }
    }
  }

  /// 할 일이 다른 곳에서 영구 삭제됐다: 그 밑의 남은 새 체크 항목은 글만 보관한다 (00 §8.3, C5).
  Future<void> _holdKeptItemsOf(Set<String> taskIds) async {
    if (taskIds.isEmpty) {
      return;
    }
    for (final entry in await _store.queueEntries()) {
      final row = entry.payload['row'];
      if (entry.status != queueKept ||
          entry.kind != queueInsertRow ||
          entry.payload['table'] != 'checklist_items' ||
          row is! Map ||
          !taskIds.contains(row['task_id'])) {
        continue;
      }
      await _holdOrRemove(entry, await _heldNow(entry), null);
      await _store.deleteRow('checklist_items', row['id']! as String);
    }
  }

  /// [seq] 항목을 보관한 글로 바꾼다. 보관할 글이 없으면 지운다.
  Future<void> _holdOrRemove(
    QueueEntry entry,
    Map<String, Object?>? text,
    String? code,
  ) async {
    final held = text == null ? null : await _notYetHeld(text);
    if (held == null) {
      await _store.removeQueueEntry(entry.seq);
      return;
    }
    await _store.replaceQueueEntry(
      entry.seq,
      payload: {...entry.payload, _heldKey: held},
    );
    await _store.markQueueEntry(entry.seq, queueHeld, errorCode: code);
  }

  /// 새 행의 넣기를 화면에 남긴다. 남은 것을 다시 보냈다가 또 거절된 것은 안내 없이 남긴다.
  Future<void> _markKept(QueueEntry entry, String code) async {
    if (entry.payload[fromKeptKey] == true) {
      // 견줄 내용은 보낸 때의 것 그대로다: 보낸 뒤에 고친 것은 다음에 닫을 때 다시 간다.
      await _store.markQueueEntry(entry.seq, queueKept, errorCode: code);
      return;
    }
    await _store.transaction(() async {
      await _store.replaceQueueEntry(
        entry.seq,
        payload: {
          ...entry.payload,
          _snapshotKey: entry.kind == queueInsertTask
              ? await _treeSnapshot(entry.payload['id']! as String)
              : await _checklistSnapshot(
                  (entry.payload['row']! as Map)['task_id']! as String,
                ),
        },
      );
      await _store.markQueueEntry(entry.seq, queueKept, errorCode: code);
    });
    _notice(
      SyncNoticeKind.saveFailed,
      table: entry.rejectedTable,
      rowId: entry.rejectedRowId,
      code: code,
    );
  }

  /// 다시 보내지 못한 남은 것 출신: 다시 남긴다. 보내지 못했으므로 다음에 닫을 때 다시 시도하게 견줄 내용을 비운다.
  Future<void> _keepUnsent(QueueEntry entry) async {
    await _store.transaction(() async {
      await _store.replaceQueueEntry(
        entry.seq,
        payload: {...entry.payload, _snapshotKey: ''},
      );
      await _store.markQueueEntry(entry.seq, queueKept);
    });
  }

  /// 새 할 일의 넣기가 거절됐다.
  Future<_Handled> _rejectedNewTask(QueueEntry entry, RemoteException e) async {
    final code = e.message.trim();
    final id = entry.payload['id']! as String;
    final row = await _store.getRow('tasks', id);
    final userDeleted =
        row == null ||
        (await _pendingAfter(entry.seq)).any(
          (other) =>
              (other.kind == queueTrashTasks &&
                  (other.payload['task_ids']! as List).contains(id)) ||
              (other.kind == queueDeleteRow && other.payload['id'] == id),
        );
    // 고른 것이 아니라 함께 지우던 새 하위다: 글은 보관되는데 알리지 않으면 모른다.
    final deletedAlong = (await _pendingAfter(entry.seq)).any((other) {
      final root = (other.payload[_rootsKey] as Map?)?[id];
      return other.kind == queueTrashTasks && root != null && root != id;
    });
    if (await _remote.fetchRow('tasks', id) != null) {
      // 다시 보내기의 차이 수정이 거절됐다.
      if (entry.payload[fromKeptKey] == true) {
        return _rejectedDiff(entry, e, 'tasks', id);
      }
      // 앞선 시도가 반영되고 응답만 잃었다: 성공이다.
      await _store.removeQueueEntry(entry.seq);
      return _Handled.done;
    }
    final noticeCode = await _noticeCode(entry, e);
    final purged = await _remote.hasDeletion('tasks', id);
    if (userDeleted || purged) {
      // 올라가기 전에 지운 할 일: 오류 줄 없이 버리고 글만 보관한다. 다른 곳에서 영구 삭제된 것은 되살리지 않고 안내한다.
      if (!userDeleted || deletedAlong) {
        _notice(
          SyncNoticeKind.saveFailed,
          table: 'tasks',
          rowId: id,
          code: noticeCode,
        );
      }
      await _store.transaction(() async {
        await _holdOrRemove(entry, await _heldNow(entry), noticeCode);
        await _holdItemsOf(id);
        await _removeLocalTasks({id});
      });
      return _Handled.done;
    }
    // Q125 (4B-2 A10(3)·A26): 새 상세를 열 때 만든 **빈** 행의 넣기가 한도·깊이로 거절되면 행을 지운다.
    if (SyncEngine._insertRevertCodes.contains(code) &&
        _revertOnRejectInserts.contains(id) &&
        await _isStillEmpty(id)) {
      _revertOnRejectInserts.remove(id);
      return await _revert(entry, code: noticeCode) ? _Handled.done : _Handled.resend;
    }
    // 없어진 목록·부모를 가리키면 RLS(42501)로 거절된다.
    if (e.code == _rlsCode) {
      return _retargetNewTask(entry);
    }
    _revertOnRejectInserts.remove(id);
    await _markKept(entry, noticeCode);
    return _Handled.done;
  }

  /// 새로 만든 행에 아직 아무 글도 없는가. 열린 상세의 저장 전 입력을 먼저 로컬에 넣은 뒤 본다.
  Future<bool> _isStillEmpty(String id) async {
    var typing = false;
    for (final flush in _inputFlushers.toList()) {
      typing = await flush(id) || typing;
    }
    if (typing) {
      return false;
    }
    final row = await _store.getRow('tasks', id);
    return row != null &&
        '${row['title'] ?? ''}'.trim().isEmpty &&
        '${row['content'] ?? ''}'.trim().isEmpty &&
        !await taskHasDependents(id) &&
        await taskAttachmentCount(id) == 0;
  }

  /// 새 체크 항목의 넣기가 거절됐다 (C5: 화면에 남긴다). 할 일이 영구 삭제됐으면 글만 보관한다.
  Future<_Handled> _rejectedNewItem(QueueEntry entry, RemoteException e) async {
    final code = e.message.trim();
    final row = entry.payload['row']! as Map;
    final id = row['id']! as String;
    final local = await _store.getRow('checklist_items', id);
    if (await _remote.fetchRow('checklist_items', id) != null) {
      if (entry.payload[fromKeptKey] == true) {
        return _rejectedDiff(entry, e, 'checklist_items', id);
      }
      await _store.removeQueueEntry(entry.seq);
      return _Handled.done;
    }
    if (local == null || local['deleted_at'] != null) {
      await _store.transaction(() async {
        await _store.removeQueueEntry(entry.seq);
        await _store.deleteRow('checklist_items', id);
      });
      return _Handled.done;
    }
    if (await _remote.hasDeletion('checklist_items', id) ||
        await _gone('tasks', row['task_id']! as String)) {
      _notice(
        SyncNoticeKind.saveFailed,
        table: 'checklist_items',
        rowId: id,
        code: code,
      );
      await _store.transaction(() async {
        await _holdOrRemove(entry, await _heldNow(entry), code);
        await _store.deleteRow('checklist_items', id);
      });
      return _Handled.done;
    }
    // 할 일이 있는데 RLS 로 거절됐다: 까닭을 알 수 없으므로 거절로 보지 않고 넘긴다.
    if (e.code == _rlsCode) {
      return _Handled.skip;
    }
    await _markKept(entry, code);
    return _Handled.done;
  }

  /// 서버에 이미 있는 행으로 보낸 차이 수정([_sendRebuilt])이 거절됐다: 다른 거절된 수정처럼 서버 값으로 되돌리고
  /// 안내하며 글은 보관한다. version 충돌은 그 사이 서버가 바뀐 것이라 다시 견줘 보낸다.
  Future<_Handled> _rejectedDiff(
    QueueEntry entry,
    RemoteException e,
    String table,
    String id,
  ) async {
    if (_isVersionConflict(e)) {
      return _Handled.resend;
    }
    final code = await _noticeCode(entry, e);
    final mine =
        (entry.kind == queueInsertTask ? entry.payload : entry.payload['row'])!
            as Map;
    JsonRow? server;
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
            if (server?[field] != mine[field]) field: mine[field],
        });
        await _holdOrRemove(entry, text, code);
        if (server == null) {
          await _store.deleteRow(table, id);
        }
      },
    );
    if (!stored) {
      return _Handled.resend;
    }
    _notice(SyncNoticeKind.saveFailed, table: table, rowId: id, code: code);
    return _Handled.done;
  }

  /// RPC 가 거절됐다.
  Future<_Handled> _rejectedRpc(QueueEntry entry, String code) async {
    final name = entry.payload['name'];
    if (code == 'NOT_FOUND') {
      // 빈 할 일 정리: 서버에 이미 없으면 끝난 것이다.
      if (name == SyncEngine._purgeRpcName) {
        await _store.removeQueueEntry(entry.seq);
        return _Handled.done;
      }
      // 이름 바꾸기·지우기의 재전송: 대상 ID 의 서버 상태가 이미 그것이면 성공이다.
      if (await _rpcAlreadyDone(entry)) {
        await _applyRpcResult(entry, null);
        await _store.removeQueueEntry(entry.seq);
        unawaited(pull()); // 성공한 쓰기다 (00 §8.1 「내 쓰기 뒤」)
        return _Handled.done;
      }
    }
    final result = await _rejectedWrite(entry, code);
    if (result == _Handled.done && name == SyncEngine._renameTagRpcName) {
      await _restorePinnedTagName(entry);
    }
    return result;
  }

  Future<bool> _rpcAlreadyDone(QueueEntry entry) async {
    final name = entry.payload['name'];
    final target = entry.payload['target'];
    final args = entry.payload['args'];
    if (target is! Map || args is! Map) {
      return false;
    }
    final table = target['table']! as String;
    final id = target['id']! as String;
    switch (name) {
      case SyncEngine._renameTagRpcName:
        return (await _remote.fetchRow(table, id))?['name'] ==
            args['p_new_name'];
      case SyncEngine._deleteTagRpcName || SyncEngine._deleteListRpcName:
        return await _remote.fetchRow(table, id) == null;
    }
    return false;
  }

  /// 거절된 태그 이름 바꾸기 뒤에 대기 중인 고정 저장은 새 이름을 싣고 있다: 옛 이름으로 고쳐 보낸다.
  Future<void> _restorePinnedTagName(QueueEntry rename) async {
    final args = rename.payload['args']! as Map;
    final from = args['p_new_name'];
    final to = args['p_name'];
    await _store.transaction(() async {
      for (final entry in await _pendingAfter(rename.seq)) {
        if (entry.kind != queueRpc || entry.payload['name'] != 'put_pins') {
          continue;
        }
        final pinArgs = entry.payload['args']! as Map;
        await _store.replaceQueueEntry(
          entry.seq,
          payload: {
            ...entry.payload,
            'args': {
              ...Map<String, Object?>.from(pinArgs),
              'p_items': [
                for (final item in pinArgs['p_items']! as List)
                  item is Map && item['type'] == 'tag' && item['id'] == from
                      ? {...item, 'id': to}
                      : item,
              ],
            },
          },
        );
      }
      for (final pin in await _store.allRows('pins')) {
        if (pin['type'] == 'tag' && pin['ref_id'] == from) {
          await _store.putRow('pins', {...pin, 'ref_id': to});
        }
      }
    });
  }
}
