part of 'sync_engine.dart';

/// 「저장 후 새로 만들기」의 결과 갈래.
enum SaveAndNewOutcome {
  /// 새 빈 행을 만들었다 ([SaveAndNewResult.taskId]).
  created,

  /// 새 행이 들어갈 목록이 한도에 닿아 아무것도 만들지 않았다 (H-m, Q118).
  limitReached,

  /// 이전 할 일이 없거나 휴지통에 있거나 목록이 닫혀 있어 만들지 않았다.
  notAllowed,
}

/// 「저장 후 새로 만들기」 결과. 한도에 막혔을 때 안내 문구에 쓸 Pro 한도는 화면이 `proTaskLimitOf` 로 읽는다.
class SaveAndNewResult {
  const SaveAndNewResult(this.outcome, [this.taskId]);

  final SaveAndNewOutcome outcome;
  final String? taskId;
}

/// 새 할 일·정리에 쓰는 쓰기와 읽기 (4B-2 단계 2, ITEM-142·159). 판정은 `list_rules/` 의 순수 규칙이 하고 이 파일은 읽기·쓰기만 한다.
extension SyncEngineCreate on SyncEngine {
  /// 「저장 후 새로 만들기」 (spec §5.3, F4 3~6, Q118·Q125): 이전 할 일 [previousId] 의 목록·모드·노트 여부를 물려받은 **빈 제목의 새 행**을
  /// 이전 할 일 **바로 뒤**에 만든다 (한 번의 로컬 트랜잭션, 대기열 `insert_task` 1건). 새 상세를 **열 때** 행을 만든다 (`newTaskInsertsRowOnOpen`, H-b).
  ///
  /// 한도는 새 행이 들어갈 목록의 미완료 수 + 1 로 검사한다 (`saveAndNewLimitCheck`, 상세를 연 보기가 전체 보기이면 [openedFromAllView] 로 Pro 한도).
  /// 한도에 닿으면 아무것도 만들지 않는다. 서버 T5 가 행의 실제 목록으로 나중에 거절하면(로컬 수가 낡았을 때 등) 로컬 행을 지우고 안내한다 (`revertOnReject`).
  /// 부르기 전에 이전 할 일의 예약된 저장을 먼저 실행해 둬야 한다 (§5.3 2, 화면 몫).
  Future<SaveAndNewResult> createTaskAfter(
    String previousId, {
    bool openedFromAllView = false,
  }) async {
    var outcome = SaveAndNewOutcome.notAllowed;
    String? newId;
    final id = _newId();
    await _store.transaction(() async {
      final previous = await _store.getRow('tasks', previousId);
      if (previous == null || previous['deleted_at'] != null) {
        return;
      }
      final inherit = newTaskInheritFrom(
        previousListId: '${previous['list_id']}',
        previousKind: '${previous['kind'] ?? 'text'}',
      );
      final target = await _store.getRow('lists', inherit.listId);
      if (target == null || target['is_closed'] == true) {
        return;
      }
      final rows = await _store.allRows('tasks');
      final limits = await _limitOf('max_tasks_per_list');
      final free = limits.free;
      final pro = limits.pro;
      if (free != null && pro != null) {
        var openCount = 0;
        for (final row in rows) {
          if (row['list_id'] == inherit.listId &&
              row['status'] == 'open' &&
              row['deleted_at'] == null) {
            openCount++;
          }
        }
        final check = saveAndNewLimitCheck(
          openCount: openCount,
          isPro: limits.isPro,
          targetIsInbox: target['is_inbox'] == true,
          openedFromAllView: openedFromAllView,
          freeLimit: free,
          proLimit: pro,
        );
        if (!check.allowed) {
          outcome = SaveAndNewOutcome.limitReached;
          return;
        }
      }
      final order = await _orderAfter(previous, rows);
      final now = _nowText();
      await _store.putRow('tasks', {
        'id': id,
        'user_id': userId,
        'created_at': now,
        'updated_at': now,
        'changed_at': now,
        'version': 1,
        'list_id': inherit.listId,
        'title': '',
        'status': 'open',
        'kind': inherit.kind,
        'deleted_at': null,
        'sort_order': order,
      });
      await _store.enqueue(
        kind: queueInsertTask,
        rowIds: [id],
        payload: {
          'id': id,
          'list_id': inherit.listId,
          'title': '',
          'status': 'open',
          'kind': inherit.kind,
          'sort_order': order,
        },
      );
      outcome = SaveAndNewOutcome.created;
      newId = id;
    });
    if (outcome == SaveAndNewOutcome.created) {
      _revertOnRejectInserts.add(id);
      _afterWrite();
    }
    return SaveAndNewResult(outcome, newId);
  }

  /// 이전 할 일 바로 뒤 정렬 값: 이전 할 일이 있는 목록의 열린 줄들을 보이는 순서(`sort_orders` 덮어쓰기를 반영한 실제 값, 같으면 만든 순서·ID)로 늘어놓고 [newTaskOrderAfter] 로 정한다.
  Future<double> _orderAfter(JsonRow previous, List<JsonRow> rows) async {
    final listId = '${previous['list_id']}';
    final overrides = <String, double>{};
    for (final row in await _store.allRows('sort_orders')) {
      if (row['view_key'] == listViewKey(listId) && row['task_id'] is String) {
        overrides[row['task_id']! as String] =
            (row['sort_order'] as num?)?.toDouble() ?? 0;
      }
    }
    final visible = [
      for (final row in rows)
        if (row['list_id'] == listId &&
            row['status'] == 'open' &&
            row['deleted_at'] == null)
          row,
    ];
    double orderOf(JsonRow row) => effectiveOrder(
      row['id']! as String,
      (row['sort_order'] as num?)?.toDouble() ?? 0,
      overrides,
    );
    visible.sort((a, b) {
      final byOrder = orderOf(a).compareTo(orderOf(b));
      if (byOrder != 0) {
        return byOrder;
      }
      final byCreated = '${a['created_at'] ?? ''}'.compareTo(
        '${b['created_at'] ?? ''}',
      );
      return byCreated != 0 ? byCreated : '${a['id']}'.compareTo('${b['id']}');
    });
    return newTaskOrderAfter(
      previousId: previous['id']! as String,
      visibleInOrder: [
        for (final row in visible)
          OrderedRow(row['id']! as String, orderOf(row)),
      ],
      fallbackPreviousOrder: orderOf(previous),
    );
  }

  /// 딸린 행이 있는가 (빈 할 일 정리의 보호, §5.2·Q117): 삭제 표시가 아닌 체크리스트 항목이나 하위 할 일이 하나라도 있으면 true.
  Future<bool> taskHasDependents(String taskId) async {
    for (final item in await _store.allRows('checklist_items')) {
      if (item['task_id'] == taskId && item['deleted_at'] == null) {
        return true;
      }
    }
    for (final task in await _store.allRows('tasks')) {
      if (task['parent_id'] == taskId && task['deleted_at'] == null) {
        return true;
      }
    }
    return false;
  }
}
