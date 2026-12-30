part of 'sync_engine.dart';

/// 할 일 상세가 쓰는 쓰기 (4B-1 단계 4·5): 모드 변환(R10), 체크리스트 항목(넣기·고치기·지우기·체크 R9), 이동·고정(일반 수정 N 건).
/// 모두 로컬 먼저 → 대기열 → 서버이고, 서버가 영구히 거절하면 로컬을 되돌리고 안내한다 (§7.1).
/// 한도·자손 대상은 순수 규칙(`list_rules/`)이 정하고 이 파일은 읽기·쓰기만 한다.

/// 텍스트 → 체크리스트 결과.
enum ModeSwitchResult {
  /// 바뀌었다 (로컬 먼저, 서버는 R10).
  switched,

  /// 무료 한도에 걸려 아무것도 쓰지 않았다 (모드·본문 그대로).
  limitReached,

  /// 텍스트 할 일이 아니거나(노트·이미 체크리스트·없음·휴지통) 목록이 닫혀 있다.
  notAllowed,
}

/// 항목 넣기 결과.
enum AddItemResult { added, limitReached, notAllowed }

/// 목록 이동 결과.
/// 이동의 결과. [targetGone] 은 고른 목록이 그사이 지워졌거나 보관된 것이다 (화면이 알린다, A96).
enum MoveResult { moved, limitReached, targetGone, notAllowed }

/// 항목 체크 결과: 부모가 같이 바뀌었는가.
class CheckResult {
  const CheckResult({
    required this.changed,
    this.parentCompleted = false,
    this.parentReopened = false,
    this.completionBlocked = false,
  });

  /// 항목 상태가 실제로 바뀌었다 (같은 값이면 false).
  final bool changed;

  /// 마지막 항목을 체크해 할 일도 완료했다 (R9 `p_task_status`).
  final bool parentCompleted;

  /// 항목을 되돌려 완료였던 부모를 미완료로 되돌렸다.
  final bool parentReopened;

  /// 열린 반복 할 일의 마지막 항목을 체크했다: 할 일은 완료하지 않는다 (5A 계약 3장, A41). 화면이 안내한다.
  final bool completionBlocked;
}

extension SyncEngineDetail on SyncEngine {
  static int _statusCode(Object? status) => switch (status) {
    'completed' => 2,
    'abandoned' => -1,
    _ => 0,
  };

  Future<List<ChildNode>> _childNodes() async => [
    for (final task in await _store.allRows('tasks'))
      ChildNode(
        id: task['id']! as String,
        parentId: task['parent_id'] as String?,
        status: _statusCode(task['status']),
        isDeleted: task['deleted_at'] != null,
      ),
  ];

  Future<({bool isPro, int? free, int? pro})> _limitOf(String column) async {
    final plan = (await _store.allRows(
      'entitlements',
    )).map((e) => e['plan']).firstWhere((p) => p != null, orElse: () => 'free');
    final free = (await _store.getRow('plan_limits', 'free'))?[column];
    final pro = (await _store.getRow('plan_limits', 'pro'))?[column];
    return (
      isPro: plan == 'pro',
      free: free is num ? free.toInt() : null,
      pro: pro is num ? pro.toInt() : null,
    );
  }

  Future<List<JsonRow>> _itemsOf(String taskId) async =>
      [
        for (final item in await _store.allRows('checklist_items'))
          if (item['task_id'] == taskId && item['deleted_at'] == null) item,
      ]..sort(
        (a, b) => ((a['sort_order'] as num?) ?? 0).compareTo(
          (b['sort_order'] as num?) ?? 0,
        ),
      );

  JsonRow _itemRow(
    String id,
    String taskId,
    String title,
    double sortOrder,
    String now,
  ) => {
    'id': id,
    'user_id': userId,
    'created_at': now,
    'updated_at': now,
    'changed_at': now,
    'version': 1,
    'task_id': taskId,
    'title': title,
    'is_checked': false,
    'sort_order': sortOrder,
    'is_all_day': false,
    'start_local': null,
    'time_zone': null,
    'completed_at': null,
    'deleted_at': null,
  };

  // ── 텍스트 ↔ 체크리스트 (ITEM-144, §5.4, Q106) ──────────────────────

  /// 텍스트 할 일을 체크리스트로 바꾼다. 본문을 항목으로 나눠(`splitContentToItems`) 로컬에서 모드·항목·본문 비움(Q106)을 한꺼번에 쓰고
  /// 대기열에 R10 을 넣는다. **R10 은 본문을 받지 않으므로** 본문 비우기는 R10 이 성공한 뒤의 별도 수정이다 (보내기 단계가 이어서 보낸다).
  /// 서버가 거절하면 로컬의 모드·항목·본문이 모두 되돌아간다. 무료 한도에 걸리면 아무것도 쓰지 않는다 (`checklistConversionAllowed`).
  /// 부르기 전에 예약된 본문 저장을 먼저 실행해 둬야 한다 (§5.4 「본문 반영」이 먼저, 화면 몫).
  Future<ModeSwitchResult> switchToChecklist(String taskId) async {
    var result = ModeSwitchResult.notAllowed;
    await _store.transaction(() async {
      final row = await _store.getRow('tasks', taskId);
      if (row == null || row['deleted_at'] != null || row['kind'] != 'text') {
        return;
      }
      if ((await _store.getRow('lists', '${row['list_id']}'))?['is_closed'] ==
          true) {
        return;
      }
      final titles = splitContentToItems('${row['content'] ?? ''}');
      final limits = await _limitOf('max_checklist_items');
      final free = limits.free;
      if (free != null &&
          !checklistConversionAllowed(
            itemCount: titles.length,
            isPro: limits.isPro,
            subtaskLimit: free,
          )) {
        result = ModeSwitchResult.limitReached;
        return;
      }
      final now = _nowText();
      final items = [
        for (var i = 0; i < titles.length; i++)
          _itemRow(_newId(), taskId, titles[i], (i + 1).toDouble(), now),
      ];
      final hadContent = '${row['content'] ?? ''}'.isNotEmpty;
      await _applyRpcInTransaction(
        Rpc.switchTaskToChecklist(
          taskId: taskId,
          expectedVersion: (row['version'] as num).toInt(),
          items: [
            for (final item in items)
              {
                'id': item['id'],
                'title': item['title'],
                'sort_order': item['sort_order'],
                'is_checked': false,
              },
          ],
        ),
        targetTable: 'tasks',
        targetId: taskId,
        effect: LocalEffect(
          inserts: [
            for (final item in items) (table: 'checklist_items', row: item),
          ],
          updates: [
            (table: 'tasks', row: {...row, 'kind': 'checklist', 'content': ''}),
          ],
        ),
        extra: {
          // 거절 안내는 「하위 할일」 문구 (대상 = 체크리스트 항목, 행 = 이 할 일).
          'notice_table': 'checklist_items',
          'notice_row_id': taskId,
          // R10 성공 뒤에 보낼 본문 비우기 (§5.4 순서).
          if (hadContent) 'then': {'content': ''},
          _fromContentKey: '${row['content'] ?? ''}',
          // 본문 비우기의 답을 잃었는지 가릴 때 견준다: 그 사이 남이 다른 값을 바꾸지 않았는가.
          _fromTaskKey: {
            for (final field in SyncEngine._userFields)
              if (field != 'content' && field != 'kind') field: row[field],
          },
        },
      );
      result = ModeSwitchResult.switched;
    });
    if (result == ModeSwitchResult.switched) {
      _afterWrite();
    }
    return result;
  }

  /// 체크리스트 할 일을 텍스트로 바꾼다 (확인 없이 바로, Q106): 항목 제목을 줄바꿈으로 본문 뒤에 붙이고(정책 `checklistToTextAppendsItemsToBody`)
  /// 항목은 삭제 표시한다. 일반 수정 N 건 (할 일 `kind`·`content` 먼저, 그다음 항목 `deleted_at`). 바뀌었으면 true.
  Future<bool> switchToText(String taskId) async {
    var done = false;
    await _store.transaction(() async {
      final row = await _store.getRow('tasks', taskId);
      if (row == null ||
          row['deleted_at'] != null ||
          row['kind'] != 'checklist') {
        return;
      }
      final items = await _itemsOf(taskId);
      final content = joinItemsToContent('${row['content'] ?? ''}', [
        for (final item in items) '${item['title'] ?? ''}',
      ]);
      await _updateRowInTransaction('tasks', taskId, {
        'kind': 'text',
        'content': content,
      });
      final now = _nowText();
      for (final item in items) {
        // 남은 항목(C5)은 글이 본문으로 갔으니 로컬에서 지운다.
        if (await _removeKeptItem(item['id']! as String)) {
          continue;
        }
        await _updateRowInTransaction(
          'checklist_items',
          item['id']! as String,
          {'deleted_at': now},
        );
      }
      done = true;
    });
    if (done) {
      _afterWrite();
    }
    return done;
  }

  /// 남 때문에 글 모드·노트가 된 할 일([_switchedAway])의 살아 있는 항목 가운데 이 기기가 더한 것([_addedItems]·보내지 않은
  /// 넣기 [pending])을 [_newItems] 에 옮긴다. 당겨오기가 모든 표를 반영한 트랜잭션 안에서 부른다(지워진 항목이 먼저 빠진다).
  Future<void> _collectSwitchedAway(List<QueueEntry> pending) async {
    if (_switchedAway.isEmpty) {
      return;
    }
    final mine = {
      ..._addedItems,
      for (final entry in pending)
        if (entry.kind == queueInsertRow &&
            entry.payload['table'] == 'checklist_items')
          (entry.payload['row']! as Map)['id'],
    };
    if (mine.isNotEmpty) {
      final kept = await _keptItemIds(); // 서버에 없는 항목은 「동기화 오류」로 이미 보인다.
      for (final taskId in _switchedAway) {
        for (final item in await _itemsOf(taskId)) {
          if (mine.contains(item['id']) && !kept.contains(item['id'])) {
            _newItems.add(item['id']! as String);
          }
        }
      }
    }
    _switchedAway.clear();
  }

  /// 체크 항목 넣기가 성공했다. 거절돼 남았던 항목은 그사이 남이 글 모드로 바꿨을 때 [_collectSwitchedAway] 가 지나쳤다:
  /// 이때 할 일이 체크리스트가 아니면 다음 당겨오기에서 본다 (Q220).
  Future<void> _noteSentItem(QueueEntry entry) async {
    if (entry.kind != queueInsertRow ||
        entry.payload['table'] != 'checklist_items') {
      return;
    }
    final row = entry.payload['row']! as Map;
    final id = row['id']! as String;
    _addedItems.add(id);
    final task = await _store.getRow('tasks', row['task_id']! as String);
    if (task != null && task['kind'] != 'checklist') {
      _newItems.add(id);
    }
  }

  /// 내 체크리스트 전환([entry])이 거절·충돌로 버려져 글 모드로 돌아간다: 그 뒤에 더해 아직 보내지 않은 항목은 안 보이게
  /// 된다. 남이 바꾼 것이 아니므로 「다른 기기에서 바뀜」 없이 글만 보관한다(전환의 안내는 따로 난다). 서버 행을 넣는
  /// 트랜잭션 안에서 부른다.
  Future<void> _holdUnderFailedSwitch(
    QueueEntry entry,
    List<_ServerRow> rows,
    List<QueueEntry> later,
  ) async {
    if (entry.kind != queueRpc ||
        entry.payload['name'] != 'switch_task_to_checklist') {
      return;
    }
    final taskId = (entry.payload['target'] as Map?)?['id'];
    final server = rows
        .where((r) => r.table == 'tasks' && r.id == taskId)
        .firstOrNull
        ?.row;
    if (server == null || server['kind'] == 'checklist') {
      return; // 남이 체크리스트로 바꿨으면 항목은 보인다.
    }
    for (final other in later) {
      if (other.kind != queueInsertRow ||
          other.payload['table'] != 'checklist_items' ||
          (other.payload['row']! as Map)['task_id'] != taskId) {
        continue;
      }
      final added = other.payload['row']! as Map;
      final id = added['id']! as String;
      final item = await _store.getRow('checklist_items', id);
      if (item == null || item['deleted_at'] != null) {
        continue;
      }
      final text = _textOf('checklist_items', id, item);
      if (text != null) {
        await _holdText('checklist_items', id, text, hiddenItem: true);
      }
    }
  }

  /// 당겨와 처음 본 항목([_newItems])과, 남 때문에 글 모드·노트가 된 할 일([_switchedAway])의 살아 있는 항목 가운데
  /// 이 기기가 더한 것([_addedItems]·보내지 않은 넣기) 중, 화면에 안 보이는 것의 글을 보관하고 알린다 (사람 결정 2026-12-26·12-30, Q220). 모드를 바꾼 기기가 보지 못한 항목이다:
  /// 그 기기가 더했거나 이 기기가 끊긴 채 더했다. 본문에는 붙이지 않고 항목도 지우지 않는다. 글이 본문의 한 줄에 있으면
  /// 안 보이는 것이 아니다. 항목 하나는 한 번만 알린다(보관한 줄의 [_hiddenItemKey] 로, 다시 켜도 남는다).
  Future<void> _holdHiddenItems() async {
    for (final itemId in _newItems.toList()) {
      final item = await _store.getRow('checklist_items', itemId);
      final taskId = item?['task_id'];
      final task = taskId is String
          ? await _store.getRow('tasks', taskId)
          : null;
      final title = '${item?['title'] ?? ''}';
      if (item == null ||
          item['deleted_at'] != null ||
          task == null ||
          task['deleted_at'] != null ||
          task['kind'] == 'checklist' ||
          splitContentToItems(
            '${task['content'] ?? ''}',
          ).any((line) => sameText(line, title))) {
        _newItems.remove(itemId);
        continue;
      }
      // 표를 읽는 사이 남이 체크리스트로 바꿨을 수 있다: 서버의 모드를 확인한다. 내가 바꾼 모드를 아직 보내지 않았으면
      // 로컬이 맞다.
      final mine = (await _store.queueEntries()).any(
        (e) => e.isPending && _changesModeOf(e, taskId! as String),
      );
      if (!mine) {
        final JsonRow? server;
        try {
          server = await _remote.fetchRow('tasks', taskId! as String);
        } on RemoteException {
          continue; // 다음 당겨오기에서 다시 본다.
        }
        if (server == null || server['kind'] == 'checklist') {
          _newItems.remove(itemId);
          continue;
        }
      }
      var notify = false;
      await _store.transaction(() async {
        final told = (await _store.queueEntries()).any(
          (e) =>
              e.status == queueHeld &&
              e.payload[_hiddenItemKey] == true &&
              e.payload['id'] == itemId,
        );
        final text = _textOf('checklist_items', itemId, {'title': title});
        notify =
            !told &&
            text != null &&
            await _holdText(
              'checklist_items',
              itemId,
              text,
              fromOther: true,
              hiddenItem: true,
            );
      });
      _newItems.remove(itemId);
      if (notify) {
        _notice(
          SyncNoticeKind.changedElsewhere,
          table: 'checklist_items',
          rowId: itemId,
        );
      }
    }
  }

  // ── 체크리스트 항목 (ITEM-147·149) ──────────────────────────────────

  /// 항목 하나 더하기 (로컬 먼저). 한도(무료 19·Pro 199, 읽은 `plan_limits`)에 닿았으면 넣지 않는다.
  /// 서버가 `LIMIT_EXCEEDED` 로 거절하면 보내기 단계가 로컬 항목을 지우고 안내한다 (유령 항목 없음). 새 항목의 ID.
  /// [id] 를 주면 그 ID 로 더한다(치던 「항목 추가」 글, Q176). 그 ID 의 행이 이미 있으면(지웠어도) 더한 것으로 보고
  /// 아무것도 쓰지 않는다: 같은 글이 두 번 들어가지 않는다.
  /// 새 항목의 ID. 더하기 전에 글을 남겨 두는 쪽이, 더해졌는지를 이 ID 로 알아본다.
  String newItemId() => _newId();

  /// [taskId] 에 항목을 더 더할 수 없다(한도). 되살린 글에 까닭을 알릴지 정한다.
  Future<bool> checklistIsFull(String taskId) async {
    final limits = await _limitOf('max_checklist_items');
    final free = limits.free;
    final pro = limits.pro;
    if (free == null || pro == null) {
      return false;
    }
    final keptItems = await _keptItemIds();
    final items = await _itemsOf(taskId);
    return !checklistItemAddAllowed(
      itemCount: items.where((i) => !keptItems.contains(i['id'])).length,
      isPro: limits.isPro,
      freeLimit: free,
      proLimit: pro,
    );
  }

  Future<(AddItemResult, String?)> addChecklistItem(
    String taskId,
    String title, {
    String? id,
  }) async {
    final text = title.trim();
    var result = AddItemResult.notAllowed;
    String? newId;
    var existed = false;
    await _store.transaction(() async {
      if (id != null && await _store.getRow('checklist_items', id) != null) {
        newId = id;
        existed = true;
        result = AddItemResult.added;
        return;
      }
      final task = await _store.getRow('tasks', taskId);
      if (task == null ||
          task['deleted_at'] != null ||
          task['kind'] != 'checklist' ||
          text.isEmpty) {
        return;
      }
      final items = await _itemsOf(taskId);
      final limits = await _limitOf('max_checklist_items');
      final free = limits.free;
      final pro = limits.pro;
      final keptItems = await _keptItemIds();
      if (free != null &&
          pro != null &&
          !checklistItemAddAllowed(
            // 서버에 없는 남은 항목은 서버 한도에 세지 않는다 (C5).
            itemCount: items.where((i) => !keptItems.contains(i['id'])).length,
            isPro: limits.isPro,
            freeLimit: free,
            proLimit: pro,
          )) {
        result = AddItemResult.limitReached;
        return;
      }
      var highest = 0.0;
      for (final item in items) {
        final order = (item['sort_order'] as num?)?.toDouble() ?? 0;
        if (order > highest) {
          highest = order;
        }
      }
      newId = id ?? _newId();
      _addedItems.add(newId!);
      final now = _nowText();
      final row = _itemRow(newId!, taskId, text, highest + 1, now);
      await _store.putRow('checklist_items', row);
      await _store.enqueue(
        kind: queueInsertRow,
        rowIds: [newId!, taskId],
        payload: {
          'table': 'checklist_items',
          'row': {
            for (final entry in row.entries)
              if (entry.key != 'user_id') entry.key: entry.value,
          },
        },
      );
      result = AddItemResult.added;
    });
    if (result == AddItemResult.added && !existed) {
      _afterWrite();
    }
    return (result, newId);
  }

  /// 항목 제목 고치기. 비우면 삭제 표시한다 (H-i). 같은 값이면 아무것도 하지 않는다. [seen] 은 [updateRow] 의 것과 같다:
  /// 치던 칸이 보던 제목. [autosave] 는 화면에서 치던 글이다: 앱을 켠 동안은 version 충돌에서도 내 글이 이기고 덮이는
  /// 남의 글은 보관·안내한다 (00 §8.3, 사람 결정 2026-12-25 Q215). 되살린 기록(`typed_replay`)은 넘기지 않는다.
  Future<void> renameChecklistItem(
    String itemId,
    String title, {
    String? seen,
    bool autosave = false,
  }) async {
    final text = title.trim();
    final seenTitle = seen == null ? null : {'title': seen};
    if (text.isEmpty) {
      var keptTheirs = false;
      if (seenTitle != null) {
        await _store.transaction(() async {
          keptTheirs = await _holdOverwritten('checklist_items', itemId, {
            'title': text,
          }, seenTitle);
        });
      }
      if (keptTheirs) {
        _notice(
          SyncNoticeKind.changedElsewhere,
          table: 'checklist_items',
          rowId: itemId,
        );
      }
      await deleteChecklistItem(itemId);
      return;
    }
    await _store.transaction(() => _refreshHiddenText(itemId, text));
    await updateRow(
      'checklist_items',
      itemId,
      {'title': text},
      autosave: autosave,
      seen: seenTitle,
    );
  }

  /// 다시 읽은 치던 글을 저장하지 않았다(다른 곳에서 바뀌었거나 지워졌다, Q176): 글은 보관하고(00 §8.3) 알린다.
  Future<void> holdTypedText(
    String table,
    String id,
    Map<String, Object?> text,
  ) async {
    var refreshed = false;
    await _store.transaction(() async {
      final title = text['title'];
      refreshed =
          table == 'checklist_items' &&
          title is String &&
          await _refreshHiddenText(id, title);
      if (!refreshed) {
        await _holdText(table, id, text);
      }
    });
    if (!refreshed) {
      _notice(SyncNoticeKind.changedElsewhere, table: table, rowId: id);
    }
  }

  /// 화면에서 치던 체크 항목 글을 저장할 수 없게 됐다(항목이 지워졌다, 할 일이 글 모드·휴지통·보관·영구 삭제됐다): 보관하고
  /// 알린다 (00 §8.3, S18·P3). [itemId] 는 고치던 항목(「항목 추가」 글은 그 글의 ID 가 있으면 그것). 빈 글, 그 항목의 지금
  /// 제목과 같은 글은 보관하지 않는다. 내가 지운 할 일의 글은 [_holdTyped] 를 따른다.
  Future<void> keepTypedItem(
    String taskId,
    String title, {
    String? itemId,
  }) async {
    final text = title.trim();
    if (text.isEmpty) {
      return;
    }
    final id = itemId ?? _newId();
    var notify = false;
    await _store.transaction(() async {
      if (await _refreshHiddenText(id, text)) {
        return; // 이미 알린 가려진 항목이다.
      }
      final item = await _store.getRow('checklist_items', id);
      if (item != null && sameText(item['title'], text)) {
        return;
      }
      notify = await _holdTyped(taskId, 'checklist_items', id, {'title': text});
    });
    if (notify) {
      _notice(
        SyncNoticeKind.changedElsewhere,
        table: 'checklist_items',
        rowId: id,
      );
    }
  }

  /// 상세를 닫으며 낸 새 항목이 한도에 걸렸다(보내지 않았다): 상세가 없어도 목록 화면의 안내 줄에 한도 안내를 보인다 (S18·P3).
  void noticeChecklistLimit() => _notice(
    SyncNoticeKind.saveFailed,
    table: 'checklist_items',
    code: ErrorCode.limitExceeded.code,
  );

  /// 고치던 할 일이 없어져(영구 삭제) 고른 것을 저장하지 못했다: 상세가 없어도 목록 화면의 안내 줄에 보인다 (00 §8.3).
  void noticeTaskGone(String taskId) =>
      _notice(SyncNoticeKind.taskGone, table: 'tasks', rowId: taskId);

  /// 고른 것을 저장하지 못했는데 부른 화면이 이미 없다: 목록 화면의 안내 줄에 보인다.
  void noticeSaveFailed(String taskId) =>
      _notice(SyncNoticeKind.saveFailed, table: 'tasks', rowId: taskId);

  /// 항목 삭제 표시 (`deleted_at`).
  /// 서버에 간 적 없이 남은 항목은 로컬에서 바로 지운다 (C5).
  Future<void> deleteChecklistItem(String itemId) async {
    var removed = false;
    await _store.transaction(() async {
      removed = await _removeKeptItem(itemId);
    });
    if (!removed) {
      await updateRow('checklist_items', itemId, {'deleted_at': _nowText()});
    }
  }

  /// 항목 체크 바꾸기 (R9, 로컬 먼저): 체크·완료 시각을 넣고(되돌리면 지운다), 진행률을 다시 계산하고(`checklistProgress`),
  /// 마지막 항목을 체크해 할 일이 미완료이고 하위 할 일이 모두 완료돼 있으면 할 일도 완료한다(`shouldAutoComplete`, 반복 할 일은 이번 스프린트에
  /// 자동 완료하지 않는다 — ITEM-192). 항목을 되돌리면 모든 항목이 완료돼 있던 완료 할 일은 **먼저** 미완료로 되돌린다.
  Future<CheckResult> setChecklistItemChecked(
    String itemId, {
    required bool checked,
  }) async {
    var result = const CheckResult(changed: false);
    await _store.transaction(() async {
      final item = await _store.getRow('checklist_items', itemId);
      if (item == null ||
          item['deleted_at'] != null ||
          (item['is_checked'] == true) == checked) {
        return;
      }
      final taskId = item['task_id']! as String;
      final task = await _store.getRow('tasks', taskId);
      if (task == null || task['deleted_at'] != null) {
        return;
      }
      // 서버에 간 적 없이 남은 항목(C5)은 서버가 모른다: 그 항목의 체크는 항목 행만 바꾸고, 다른 항목의 진행률·자동 완료에서 뺀다.
      final keptItems = await _keptItemIds();
      if (keptItems.contains(itemId)) {
        await _store.putRow('checklist_items', {
          ...item,
          'is_checked': checked,
          'completed_at': checked ? _nowText() : null,
        });
        result = const CheckResult(changed: true);
        return;
      }
      final items = [
        for (final i in await _itemsOf(taskId))
          if (!keptItems.contains(i['id'])) i,
      ];
      final allBefore =
          items.isNotEmpty && items.every((i) => i['is_checked'] == true);
      final after = [
        for (final i in items)
          i['id'] == itemId ? {...i, 'is_checked': checked} : i,
      ];
      final allAfter = after.every((i) => i['is_checked'] == true);
      final now = _nowText();
      final taskOpen = task['status'] == 'open';
      final reopen =
          !checked &&
          reopenParentFirst(
            parentCompleted: task['status'] == 'completed',
            allItemsCheckedBefore: allBefore,
          );
      final progress = checklistProgress(
        checked: after.where((i) => i['is_checked'] == true).length,
        total: after.length,
        alreadyCompleted: !taskOpen && !reopen,
        current: (task['progress'] as num?)?.toInt() ?? 0,
      );
      final nodes = await _childNodes();
      final allChildrenDone = nodes
          .where((n) => n.parentId == taskId && !n.isDeleted)
          .every((n) => n.status != 0);
      final isRepeating = '${task['repeat_rule'] ?? ''}'.isNotEmpty;
      final complete =
          checked &&
          !isRepeating &&
          shouldAutoComplete(
            allItemsChecked: allAfter,
            taskOpen: taskOpen,
            hasSavedId: true,
            allChildrenDone: allChildrenDone,
          );
      final newTask = {
        ...task,
        'progress': progress,
        if (complete) ...{'status': 'completed', 'completed_at': now},
        if (reopen) ...{'status': 'open', 'completed_at': null},
      };
      final taskChanged =
          progress != ((task['progress'] as num?)?.toInt() ?? 0) ||
          complete ||
          reopen;
      // R9 는 부모를 고치는 UPDATE 마다 version 을 올린다 (되돌림·진행률·완료). 응답에 실린 version 이 내 것인지 볼 때 쓴다 (H3).
      final taskBump =
          (reopen ? 1 : 0) +
          (progress != ((task['progress'] as num?)?.toInt() ?? 0) ? 1 : 0) +
          (complete ? 1 : 0);
      await _applyRpcInTransaction(
        Rpc.setChecklistItemChecked(
          itemId: itemId,
          expectedVersion: (item['version'] as num).toInt(),
          isChecked: checked,
          progress: taskChanged ? progress : null,
          taskStatus: complete ? 'completed' : null,
        ),
        targetTable: 'checklist_items',
        targetId: itemId,
        effect: LocalEffect(
          updates: [
            (
              table: 'checklist_items',
              row: {
                ...item,
                'is_checked': checked,
                'completed_at': checked ? now : null,
              },
            ),
            if (taskChanged) (table: 'tasks', row: newTask),
          ],
        ),
        extra: {
          'task_id': taskId,
          'task_bump': taskBump,
          if (complete) _seenStatusKey: task['status'],
          if (reopen) _reopensKey: true,
        },
      );
      result = CheckResult(
        changed: true,
        parentCompleted: complete,
        parentReopened: reopen,
        completionBlocked: checked && isRepeating && allAfter && taskOpen,
      );
    });
    if (result.changed) {
      _afterWrite();
    }
    return result;
  }

  // ── 이동·고정 (ITEM-152·153) ────────────────────────────────────────

  /// 다른 목록으로 옮긴다. 자기와 자손(정책 `movedTaskTakesDescendants`)의 `list_id` 를 일반 수정 N 건으로 바꾼다.
  /// 대상 목록의 미완료 수가 한도에 닿으면 아무것도 옮기지 않는다 (`moveWithinLimit`, 받은편지함은 무료여도 Pro 한도). 한도 값을 아직 못 읽었으면 서버가 판정한다.
  /// 일부만 성공할 수 있다: 서버가 N 건 중 일부를 거절하면(T5 한도 등) 그 행만 로컬이 서버 상태로 돌아오고 안내가 난다.
  Future<MoveResult> moveTaskToList(String taskId, String listId) =>
      moveTasksToList([taskId], listId);

  /// [moveTaskToList] 를 여러 할 일에 한 번에 한다 (선택 「이동」, 6A D10). 한도는 모두를 더해 한 번 본다: 넘으면 하나도
  /// 옮기지 않는다. 지워졌거나 이미 그 목록에 있는 것은 건너뛴다.
  Future<MoveResult> moveTasksToList(
    List<String> taskIds,
    String listId, {
    String? bulk,
  }) async {
    var result = MoveResult.notAllowed;
    final moved = <String>[];
    await _store.transaction(() async {
      final target = await _store.getRow('lists', listId);
      if (target == null ||
          target['deleted_at'] != null ||
          target['is_closed'] == true) {
        result = MoveResult.targetGone;
        return;
      }
      final nodes = await _childNodes();
      final ids = <String>{};
      for (final taskId in taskIds) {
        final task = await _store.getRow('tasks', taskId);
        if (task == null ||
            task['deleted_at'] != null ||
            !canMoveTo(
              currentListId: task['list_id'] as String?,
              targetId: listId,
            )) {
          continue;
        }
        moved.add(taskId);
        ids.addAll(moveTargets(taskId, nodes));
      }
      if (moved.isEmpty) {
        return;
      }
      final limits = await _limitOf('max_tasks_per_list');
      final free = limits.free;
      final pro = limits.pro;
      if (free != null && pro != null) {
        final kept = await keptTaskIds();
        var openCount = 0;
        for (final row in await _store.allRows('tasks')) {
          if (row['list_id'] == listId &&
              row['status'] == 'open' &&
              row['deleted_at'] == null &&
              !kept.contains(row['id'])) {
            openCount++;
          }
        }
        if (!moveWithinLimit(
          targetOpenCount: openCount,
          moving: openCountToMove([...ids], nodes),
          isPro: limits.isPro,
          targetIsInbox: target['is_inbox'] == true,
          freeLimit: free,
          proLimit: pro,
        )) {
          result = MoveResult.limitReached;
          return;
        }
      }
      for (final id in ids) {
        await _updateRowInTransaction('tasks', id, {
          'list_id': listId,
        }, bulk: bulk);
      }
      result = MoveResult.moved;
    });
    if (result == MoveResult.moved) {
      _afterWrite();
      await resendKept(moved); // 남은 것은 목록을 옮긴 때 한 번 다시 보낸다 (C2)
    }
    return result;
  }

  /// 상단 고정: 자기와 모든 자손의 `pinned_at` 을 넣는다. 고정한 할 일 ID 들.
  Future<List<String>> pinTask(String taskId) => _setPinned(taskId, pin: true);

  /// 고정 해제: 정책(`unpinAlsoUnpinsDescendants`)대로 자손도 푼다. 푼 할 일 ID 들.
  Future<List<String>> unpinTask(String taskId) =>
      _setPinned(taskId, pin: false);

  Future<List<String>> _setPinned(String taskId, {required bool pin}) async {
    var ids = <String>[];
    await _store.transaction(() async {
      final task = await _store.getRow('tasks', taskId);
      if (task == null || task['deleted_at'] != null) {
        return;
      }
      final nodes = await _childNodes();
      ids = pin ? pinTargets(taskId, nodes) : unpinTargets(taskId, nodes);
      final now = _nowText();
      for (final id in ids) {
        await _updateRowInTransaction('tasks', id, {
          'pinned_at': pin ? now : null,
        });
      }
    });
    if (ids.isNotEmpty) {
      _afterWrite();
    }
    return ids;
  }

  // ── 우선순위·태그·변환 (ITEM-146·150·151) ────────────────────────────

  /// 우선순위 즉시 저장 (`priority`).
  Future<void> setTaskPriority(String taskId, int priority) =>
      updateRow('tasks', taskId, {'priority': priority});

  /// 태그를 이름으로 붙인다: 이름 규칙(`normalizeTagName`)을 거치고, 같은 이름(대소문자 무시)의 태그가 이미 있으면 그 이름을 쓰며, 없으면 `tags` 행을 만든다.
  /// 할 일의 `tags`(이름 배열)에 이미 있으면 아무것도 하지 않는다. 붙은 이름 (못 붙이면 null).
  Future<String?> attachTag(String taskId, String input) async {
    final name = normalizeTagName(input);
    if (name == null) {
      return null;
    }
    final task0 = await _store.getRow('tasks', taskId);
    if (task0 == null || task0['deleted_at'] != null) {
      return null;
    }
    final existing = [
      for (final row in await _store.allRows('tags'))
        if (row['name'] is String) row['name']! as String,
    ];
    final canonical =
        existing.where((t) => tagKey(t) == tagKey(name)).firstOrNull ?? name;
    if (!existing.any((t) => tagKey(t) == tagKey(name))) {
      await createTag(canonical); // 자기 트랜잭션을 가진다: 아래 수정과 한 트랜잭션으로 묶지 않는다
    }
    var changed = false;
    await _store.transaction(() async {
      final task = await _store.getRow('tasks', taskId);
      if (task == null) {
        return;
      }
      final tags = [for (final t in (task['tags'] as List? ?? const [])) '$t'];
      if (!tags.any((t) => tagKey(t) == tagKey(canonical))) {
        changed = await _updateRowInTransaction('tasks', taskId, {
          'tags': [...tags, canonical],
        });
      }
    });
    if (changed) {
      _afterWrite();
    }
    return canonical;
  }

  /// 태그를 뗀다 (대소문자 무시).
  Future<void> detachTag(String taskId, String name) async {
    final task = await _store.getRow('tasks', taskId);
    if (task == null) {
      return;
    }
    final tags = [for (final t in (task['tags'] as List? ?? const [])) '$t'];
    await updateRow('tasks', taskId, {'tags': removeTagFromList(tags, name)});
  }

  /// 노트 ↔ 할 일 변환 (`kind`, 일반 수정). 하위 할 일이 있는 할 일을 노트로 바꾸려 하면 false (막힘). 체크리스트 모드는 노트로 바꿀 수 없다.
  Future<bool> convertKind(String taskId, {required bool toNote}) async {
    var done = false;
    await _store.transaction(() async {
      final task = await _store.getRow('tasks', taskId);
      if (task == null || task['deleted_at'] != null) {
        return;
      }
      if (toNote) {
        if (task['kind'] != 'text') {
          return;
        }
        final nodes = await _childNodes();
        if (nodes.any((n) => n.parentId == taskId && !n.isDeleted)) {
          return;
        }
      } else if (task['kind'] != 'note') {
        return;
      }
      await _updateRowInTransaction('tasks', taskId, {
        'kind': toNote ? 'note' : 'text',
      });
      done = true;
    });
    if (done) {
      _afterWrite();
    }
    return done;
  }

  // ── 보내기 쪽 ───────────────────────────────────────────────────────

  /// 전환을 누를 때의 값([_fromTaskKey])이 서버 행 [task] 에 그대로인가.
  bool _unchangedSince(QueueEntry entry, Map<Object?, Object?> task) {
    final from = entry.payload[_fromTaskKey];
    if (from is! Map) {
      return false;
    }
    for (final MapEntry(:key, :value) in from.entries) {
      final field = key as String;
      if (!task.containsKey(field)) {
        continue;
      }
      final same = field == 'tags'
          ? deepEquals(value ?? const [], task[field] ?? const [])
          : _sameColumn(field, task[field], value);
      if (!same) {
        return false;
      }
    }
    return true;
  }

  /// RPC 한 건 보내기와 그 결과 처리. R9·R10 은 자기 결과 모양(`item`/`task`/`parentTask`)이 있어 따로 처리한다.
  Future<Object?> _sendRpcBody(QueueEntry entry, String? mark) async {
    final name = entry.payload['name']! as String;
    final result = await _remote.rpc(
      name,
      Map<String, Object?>.from(entry.payload['args']! as Map),
    );
    switch (name) {
      case SyncEngine._checkRpcName:
        await _applyChecklistCheckedResult(entry, result);
      case SyncEngine._modeSwitchRpcName:
        await _applyRpcResult(entry, result);
        await _sendContentClear(entry, result, mark);
      case SyncEngine._repeatScopeRpcName:
        await _applyRpcResult(entry, result);
        await _bumpSkipItems(entry);
      default:
        await _applyRpcResult(entry, result);
    }
    return result;
  }

  /// R9 성공: 항목·할 일(`task` 또는 `parentTask`)의 version 을 뒤 보류 쓰기의 기대 version 으로 올린다.
  /// R9 는 **항목** version 만 견주므로 응답의 할 일에는 남의 수정이 섞일 수 있다: 할 일의 뒤 수정과 로컬 version 은
  /// 내가 올린 만큼(`task_bump`)일 때만 올린다 (00 §8.3).
  Future<void> _applyChecklistCheckedResult(
    QueueEntry entry,
    Object? result,
  ) async {
    if (result is! Map) {
      return;
    }
    final target = entry.payload['target'];
    if (target is Map && result['item'] is Map) {
      await _bumpTo(
        entry.seq,
        'checklist_items',
        target['id']! as String,
        result['item']! as Map<Object?, Object?>,
      );
    }
    final task = result['task'] ?? result['parentTask'];
    if (task is Map && task['id'] is String) {
      await _bumpTrashAfterCheck(
        entry,
        task['id']! as String,
        Map<String, Object?>.from(task),
      );
      final version = task['version'];
      if (version is! num) {
        return;
      }
      final taskId = task['id']! as String;
      final bump = (entry.payload['task_bump'] as num?)?.toInt() ?? 0;
      await _store.transaction(() async {
        if (await _scheduleMoved(entry.seq, taskId, task)) {
          return;
        }
        await _bumpOwnVersion(
          entry.seq,
          'tasks',
          taskId,
          from: version.toInt() - bump,
          to: version.toInt(),
          server: task,
        );
        final args = entry.payload['args'];
        await _bumpLaterRpcs(
          entry.seq,
          'tasks',
          taskId,
          version.toInt(),
          server: task,
          // 이 체크가 할 일을 닫았거나 다시 열었고 서버의 상태가 그 결과일 때만 내가 만든 것이다. 다르면 그 사이 남이 바꿨다.
          ownStatus:
              (args is Map &&
                  args['p_task_status'] != null &&
                  task['status'] == args['p_task_status']) ||
              (entry.payload[_reopensKey] == true && task['status'] == 'open'),
        );
      });
    }
  }

  Future<void> _bumpTo(
    int seq,
    String table,
    String id,
    Map<Object?, Object?> row,
  ) async {
    final version = row['version'];
    if (version is! num) {
      return;
    }
    await _store.transaction(() async {
      if (table == 'tasks' && await _scheduleMoved(seq, id, row)) {
        return;
      }
      for (final other in await _laterUpdates(seq, table, id)) {
        await _store.replaceQueueEntry(
          other.seq,
          payload: {...other.payload, 'expected_version': version.toInt()},
        );
      }
      await _bumpLaterRpcs(seq, table, id, version.toInt(), server: row);
      if (table == 'checklist_items') {
        await _bumpReverts(seq, id, version.toInt() - 1, version.toInt());
      }
      final local = await _store.getRow(table, id);
      if (local != null &&
          (local['version'] as num) < version &&
          !_repeatNotReceived(table, local, row)) {
        await _raiseLocalVersion(table, local, version.toInt(), server: row);
      }
    });
  }

  /// R10 성공 뒤의 별도 수정 (본문 비우기, Q106): R10 이 돌려준 할 일 version 으로 보낸다. 버전 충돌이면 서버 version 을 다시 읽어 상한까지 다시 보낸다.
  /// R10 은 첫 항목 ID 가 이미 있으면 저장된 결과를 돌려주므로 이 수정이 실패해 항목이 다시 보내져도 항목은 두 번 생기지 않는다.
  Future<void> _sendContentClear(
    QueueEntry entry,
    Object? result,
    String? mark,
  ) async {
    final then = entry.payload['then'];
    final target = entry.payload['target'];
    if (then is! Map ||
        target is! Map ||
        result is! Map ||
        result['task'] is! Map) {
      return;
    }
    final id = target['id']! as String;
    var version = ((result['task'] as Map)['version']! as num).toInt();
    final from = entry.payload[_fromContentKey];
    // 전환 직전의 본문도 비운 값도 아니면 그 사이 남이 쓴 본문이다 (Q212).
    bool moved(Object? content) =>
        !sameText(content, then['content']) &&
        (from == null || !sameText(content, from));
    // 비우지 않는다: 서버 행을 받고, 뒤의 보류 쓰기는 **내 전환 바로 뒤의 version** 에 두어 남의 본문과 견주게 한다.
    // 남의 본문이 전환보다 먼저 서버에 있었는데 전환이 지나갔으면(당겨온 뒤라 기대 version 이 그것을 품었다) 지금 서버
    // version 이 곧 그 값이다: 뒤 수정은 그 앞에 두어야 충돌해 견줘진다 (00 §8.3).
    Future<void> keepTheirs(int seen) async {
      final args = entry.payload['args']! as Map;
      final mine = (args['p_expected_version']! as num).toInt() + 1;
      final reported = entry.payload[_staleSwitchKey] == true;
      final stored = await _storeServerRows(
        seq: entry.seq,
        mark: await _deletionsMark(),
        rereadIfOlder: true,
        read: (_) async => [
          (table: 'tasks', id: id, row: await _remote.fetchRow('tasks', id)),
        ],
        also: (rows, _) async {
          final server = rows.single.row;
          final behind = server != null && _versionOf(server) <= mine
              ? _versionOf(server) - 1
              : mine;
          for (final other in await _laterUpdates(entry.seq, 'tasks', id)) {
            await _store.replaceQueueEntry(
              other.seq,
              payload: {
                ...other.payload,
                'expected_version': behind,
                if (reported) _reportedKey: true,
              },
            );
          }
          await _bumpLaterRpcs(
            entry.seq,
            'tasks',
            id,
            mine,
            server: rows.single.row ?? const {},
          );
          await _bumpLaterTrash(entry.seq, id, from: seen, to: mine);
        },
      );
      if (!stored) {
        throw const RemoteException.network('stale server row');
      }
      if (!reported) {
        _notice(SyncNoticeKind.changedElsewhere, table: 'tasks', rowId: id);
      }
    }

    // 응답을 잃고 다시 보낸 전환은 **지금의** 할 일 행을 돌려준다: 첫 비우기 전에도 본다.
    if (from != null && moved((result['task'] as Map)['content'])) {
      await keepTheirs(version);
      return;
    }
    // 다시 보낸 전환의 행이 전환 뒤 한 번 더 올랐고 본문이 비어 있으면 앞 시도의 비우기가 반영되고 답만 잃은 것이다:
    // 뒤의 삭제에 그만큼 올려 준다 (A120).
    final switched =
        ((entry.payload['args']! as Map)['p_expected_version']! as num)
            .toInt() +
        1;
    if (entry.attempts > 0 &&
        version == switched + 1 &&
        (result['task'] as Map)['content'] == then['content'] &&
        // 그 한 번이 남의 다른 수정이면 올리지 않는다.
        _unchangedSince(entry, result['task'] as Map)) {
      await _store.transaction(
        () => _bumpLaterTrash(entry.seq, id, from: switched, to: version),
      );
    }
    var since = mark;
    for (var attempt = 0; ; attempt++) {
      if (attempt > 0) {
        since = await _deletionsMark();
      }
      try {
        final row = await _remote.updateRow(
          'tasks',
          id,
          expectedVersion: version,
          changes: Map<String, Object?>.from(then),
        );
        await _applyUpdateResult(
          entry.seq,
          'tasks',
          id,
          row,
          sentVersion: version,
          mark: since,
        );
        return;
      } on RemoteException catch (e) {
        if (!_isVersionConflict(e) || attempt >= conflictRetryMax) {
          rethrow;
        }
        final details = serverRowOf(e); // 일부 열만 올 수 있다
        final server = details != null && details.containsKey('content')
            ? details
            : await _remote.fetchRow('tasks', id);
        if (server == null) {
          throw const RemoteException(status: 404, message: 'NOT_FOUND');
        }
        if (moved(server['content'])) {
          await keepTheirs(version);
          return;
        }
        final current = (server['version']! as num).toInt();
        // 앞선 시도의 본문 비우기가 반영되고 응답만 잃었으면 그만큼 뒤 휴지통 보내기를 올린다 (H3).
        if (entry.attempts > 0 &&
            current == version + 1 &&
            server['content'] == then['content']) {
          await _bumpLaterTrash(entry.seq, id, from: version, to: current);
        }
        version = current;
      }
    }
  }
}
