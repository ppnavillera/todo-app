part of 'sync_engine.dart';

/// 일정(날짜·반복) 저장과 그 충돌 (00 §8.3 「일정 열은 한 묶음」, R3 「이 회차 빼기」).
///
/// - 일정 열을 바꾼 `update_row` 는 고치기 전 묶음 전체를 [_scheduleBaseKey] 에 둔다. 보내는 열은 바꾼 것뿐이다 (Q210).
/// - 「반복 건너뛰기」는 R3 호출이고 같은 열을 쓴다.
/// - 서버의 묶음이 내가 견준 것 어느 것과도 다르면, 쌓인 일정 수정을 **모두** 버리고 안내한다. 앞의 것만 버리면 뒤의 것이
///   올라간 version 으로 나가 두 기기의 값이 섞인다.

/// 고치기 전 일정 묶음을 담는 `payload` 키.
const String _scheduleBaseKey = 'schedule_base';

/// 건너뛰기가 바꾼 체크 항목의 고치기 전 값: `[{id, version, before}]`.
const String _revertItemsKey = 'revert_items';

/// 일정 저장의 결과.
enum ScheduleSaveResult {
  /// 로컬에 저장했고 보낼 것이 쌓였다.
  saved,

  /// 바뀐 것이 없다.
  unchanged,

  /// 화면을 연 뒤 일정이 다른 값이 됐다. 아무것도 쓰지 않았고 「다른 기기에서 바뀜」을 냈다.
  conflict,

  /// 저장할 수 없다 (행이 없음, 읽지 못한 날짜, 건너뛸 다음 회차 없음).
  unavailable,
}

/// 내 일정 수정이 `update_row` 의 [_scheduleBaseKey] 를 가진 것이거나 건너뛰기인가 ([taskId] 의 것).
bool _isScheduleEdit(QueueEntry entry, String taskId) {
  final payload = entry.payload;
  if (entry.kind == queueUpdateRow) {
    return payload['table'] == 'tasks' &&
        payload['id'] == taskId &&
        payload[_scheduleBaseKey] is Map;
  }
  return entry.kind == queueRpc &&
      payload['name'] == SyncEngine._repeatScopeRpcName &&
      (payload['target'] as Map?)?['id'] == taskId;
}

/// 건너뛰기 호출의 `repeatResult`.
Map<String, Object?> _repeatResultOf(JsonRow payload) =>
    Map<String, Object?>.from(
      (payload['args']! as Map)['p_repeat_result']! as Map,
    );

/// 이 일정 수정이 바꾸는 `tasks` 열.
Map<String, Object?> _taskChangesOf(JsonRow payload) => payload['name'] == null
    ? Map<String, Object?>.from(payload['changes']! as Map)
    : Map<String, Object?>.from(_repeatResultOf(payload)['task']! as Map);

/// 일정 묶음을 따라가는 열: 묶음과, 날짜를 바꾸면서 함께 바뀐 알림.
bool _followsSchedule(String field) =>
    field == 'reminders' || scheduleBundleColumns.contains(field);

/// 「이미 반영됐는가」를 열마다 견준다. 일정 열은 서버 표기가 달라도 같게 본다.
bool _sameColumn(String column, Object? a, Object? b) =>
    scheduleBundleColumns.contains(column) || column == 'completed_at'
    ? sameScheduleValue(column, a, b)
    : deepEquals(a, b);

extension SyncEngineSchedule on SyncEngine {
  /// 날짜 화면에서 고른 일정을 저장한다. [seen] 은 **화면을 열 때의** 행이다.
  ///
  /// 그 사이 일정이 달라졌으면(다른 기기의 값을 당겨옴) 덮지 않고 안내한다. [appZoneName] 은
  /// `timeZones.timeZoneForNewSchedule()` 의 값.
  Future<ScheduleSaveResult> saveSchedule(
    String taskId, {
    required JsonRow seen,
    required ScheduleDraft draft,
    required String? appZoneName,
    required tz.Location deviceZone,
  }) async {
    var result = ScheduleSaveResult.unavailable;
    await _store.transaction(() async {
      final row = await _store.getRow('tasks', taskId);
      if (row == null ||
          ScheduleColumns.fromRow(row).unreadable ||
          ScheduleColumns.fromRow(seen).unreadable) {
        return;
      }
      final changes = scheduleChanges(
        seen,
        draft,
        appZoneName: appZoneName,
        now: _clock.now(),
        deviceZone: deviceZone,
      );
      if (changes.isEmpty) {
        result = ScheduleSaveResult.unchanged;
        return;
      }
      if (!sameSchedule(row, seen)) {
        result =
            changes.entries.every(
              (e) => _sameColumn(e.key, row[e.key], e.value),
            )
            ? ScheduleSaveResult.unchanged
            : ScheduleSaveResult.conflict;
        return;
      }
      if (changes.containsKey('start_local') &&
          changes['start_local'] == null &&
          (row['reminders'] as List?)?.isNotEmpty == true) {
        changes['reminders'] = <String>[];
      }
      result = await _updateRowInTransaction('tasks', taskId, changes)
          ? ScheduleSaveResult.saved
          : ScheduleSaveResult.unchanged;
    });
    if (result == ScheduleSaveResult.saved) {
      _afterWrite();
    } else if (result == ScheduleSaveResult.conflict) {
      _notice(SyncNoticeKind.changedElsewhere, table: 'tasks', rowId: taskId);
    }
    return result;
  }

  /// 「반복 건너뛰기」 (§5.9.3·§5.9.8 「이 회차 빼기」): 할 일과 체크 항목을 R3 한 번으로 바꾼다. 새 행은 생기지 않는다.
  /// [seen] 은 화면을 열 때의 행이다.
  Future<ScheduleSaveResult> skipRepeat(
    String taskId, {
    required JsonRow seen,
    required tz.Location deviceZone,
  }) async {
    var result = ScheduleSaveResult.unavailable;
    await _store.transaction(() async {
      final row = await _store.getRow('tasks', taskId);
      if (row == null) {
        return;
      }
      if (!sameSchedule(row, seen)) {
        result = ScheduleSaveResult.conflict;
        return;
      }
      final items = [
        for (final item in await _store.allRows('checklist_items'))
          if (item['task_id'] == taskId && item['deleted_at'] == null) item,
      ];
      final plan = skipPlan(
        row,
        items,
        now: _clock.now(),
        deviceZone: deviceZone,
      );
      if (plan == null) {
        return;
      }
      final changed = [
        for (final item in items)
          if (plan.items.containsKey(item['id'])) item,
      ];
      await _applyRpcInTransaction(
        Rpc.applyRepeatScope(
          taskId: taskId,
          expectedVersion: _versionOf(row),
          scope: 'this',
          op: 'delete',
          repeatResult: {
            'task': plan.task,
            if (changed.isNotEmpty)
              'checklistItems': [
                for (final item in changed)
                  {'id': item['id'], ...plan.items[item['id']]!},
              ],
          },
        ),
        targetTable: 'tasks',
        targetId: taskId,
        effect: LocalEffect(
          updates: [
            (table: 'tasks', row: {...row, ...plan.task}),
            for (final item in changed)
              (
                table: 'checklist_items',
                row: {...item, ...plan.items[item['id']]!},
              ),
          ],
        ),
        extra: {
          _scheduleBaseKey: {
            for (final column in scheduleBundleColumns) column: row[column],
          },
          _revertItemsKey: [
            for (final item in changed)
              {
                'id': item['id'],
                'version': item['version'],
                'before': {
                  for (final column in plan.items[item['id']]!.keys)
                    column: item[column],
                },
              },
          ],
        },
      );
      result = ScheduleSaveResult.saved;
    });
    if (result == ScheduleSaveResult.saved) {
      _afterWrite();
    } else if (result == ScheduleSaveResult.conflict) {
      _notice(SyncNoticeKind.changedElsewhere, table: 'tasks', rowId: taskId);
    }
    return result;
  }

  /// 충돌한 수정([head])과 뒤에 선 일정 수정을 한 번에 판정한다. 트랜잭션 안에서 부른다.
  ///
  /// 서버의 묶음이 내가 처음 견준 것이나 내 수정이 만든 것 가운데 하나면 남의 변경이 아니다. 아니면 일정 수정을 모두 버리고
  /// [resolution] 에 서버가 이긴 것으로 적는다(안내).
  Future<void> _settleSchedule({
    required int seq,
    required String id,
    required JsonRow head,
    required JsonRow server,
    required ConflictResolution resolution,
  }) async {
    final later = [
      for (final other in await _pendingAfter(seq))
        if (_isScheduleEdit(other, id)) other,
    ];
    final headScheduled = head[_scheduleBaseKey] is Map;
    final scheduled = [
      if (headScheduled) head,
      for (final other in later) other.payload,
    ];
    if (scheduled.isEmpty) {
      return;
    }
    JsonRow baseOf(JsonRow payload) =>
        Map<String, Object?>.from(payload[_scheduleBaseKey]! as Map);
    final mine = headScheduled
        ? {
            for (final entry in (head['changes']! as Map).entries)
              if (_followsSchedule(entry.key as String))
                entry.key as String: entry.value,
          }
        : const <String, Object?>{};
    final ownStates = [
      baseOf(scheduled.first),
      for (final payload in scheduled)
        {...baseOf(payload), ..._taskChangesOf(payload)},
    ];
    if (ownStates.any((state) => sameSchedule(server, state))) {
      for (final MapEntry(key: field, value: value) in mine.entries) {
        resolution.serverWins.remove(field);
        if (sameScheduleValue(field, server[field], value)) {
          resolution.resend.remove(field);
        } else {
          resolution.resend[field] = value;
        }
      }
      return;
    }
    for (final field in mine.keys) {
      resolution.resend.remove(field);
    }
    resolution.serverWins.add(scheduleBundleColumns.first);
    await _dropScheduleEdits(later);
  }

  /// 서버 행([server])의 일정이 [seq] 뒤에 선 내 일정 수정이 아는 것과 다른가. 다르면 그 version 을 뒤의 쓰기에 올려 주지
  /// 않는다: 올리면 남의 날짜를 견주지 않고 덮는다. 올리지 않은 쓰기는 충돌로 돌아와 [_settleSchedule] 이 가린다.
  Future<bool> _scheduleMoved(
    int seq,
    String taskId,
    Map<Object?, Object?> server,
  ) async {
    if (!server.containsKey('start_local')) {
      return false;
    }
    final row = Map<String, Object?>.from(server);
    final scheduled = [
      for (final other in await _pendingAfter(seq))
        if (_isScheduleEdit(other, taskId)) other.payload,
    ];
    if (scheduled.isEmpty) {
      return false;
    }
    final base = Map<String, Object?>.from(
      scheduled.first[_scheduleBaseKey]! as Map,
    );
    return !sameSchedule(row, base) &&
        !scheduled.any(
          (payload) => sameSchedule(row, {
            ...Map<String, Object?>.from(payload[_scheduleBaseKey]! as Map),
            ..._taskChangesOf(payload),
          }),
        );
  }

  /// 버리기로 한 일정 수정([entries], 순서대로)을 대기열에서 뺀다. 건너뛰기가 바꾼 항목은 뒤의 것부터 되돌린다
  /// (할 일 행은 부르는 쪽이 서버 행으로 바꾼다). 트랜잭션 안에서 부른다.
  Future<void> _dropScheduleEdits(List<QueueEntry> entries) async {
    for (final entry in entries.reversed) {
      final payload = entry.payload;
      if (entry.kind == queueRpc) {
        for (final item in (payload[_revertItemsKey] as List?) ?? const []) {
          final ref = item as Map;
          final local = await _store.getRow(
            'checklist_items',
            ref['id']! as String,
          );
          if (local != null && local['version'] == ref['version']) {
            await _store.putRow('checklist_items', {
              ...local,
              ...Map<String, Object?>.from(ref['before']! as Map),
            });
          }
        }
        await _store.removeQueueEntry(entry.seq);
        continue;
      }
      final changes = Map<String, Object?>.from(payload['changes']! as Map)
        ..removeWhere((field, _) => _followsSchedule(field));
      if (changes.isEmpty) {
        await _store.removeQueueEntry(entry.seq);
      } else {
        await _store.replaceQueueEntry(
          entry.seq,
          payload: {
            ...payload,
            'changes': changes,
            'base': Map<String, Object?>.from(payload['base']! as Map)
              ..removeWhere((field, _) => _followsSchedule(field)),
          }..remove(_scheduleBaseKey),
        );
      }
    }
  }

  /// 서버 행([rows])이 건너뛰기가 보낸 결과 그대로인가 (응답만 잃고 다시 보낸 것).
  bool _skipReached(JsonRow payload, Map<String, JsonRow?> rows) {
    final result = _repeatResultOf(payload);
    bool matches(JsonRow? row, Map<String, Object?> patch) =>
        row != null &&
        patch.entries.every(
          (e) => e.key == 'id' || _sameColumn(e.key, row[e.key], e.value),
        );
    final id = (payload['target']! as Map)['id'];
    return matches(
          rows['tasks/$id'],
          Map<String, Object?>.from(result['task']! as Map),
        ) &&
        [
          for (final item in (result['checklistItems'] as List?) ?? const [])
            Map<String, Object?>.from(item as Map),
        ].every((item) => matches(rows['checklist_items/${item['id']}'], item));
  }

  /// 건너뛰기가 서버에 반영됐다: 서버가 올린 항목 version 을 뒤에 선 그 항목의 쓰기에도 올린다.
  Future<void> _bumpSkipItems(QueueEntry entry) async {
    await _store.transaction(() async {
      for (final item
          in (entry.payload[_revertItemsKey] as List?) ?? const []) {
        final id = (item as Map)['id']! as String;
        final from = (item['version'] as num?)?.toInt();
        final local = await _store.getRow('checklist_items', id);
        if (from == null || local == null || local['version'] != from) {
          continue; // 그사이 더 새 것을 받았다: 뒤의 쓰기는 충돌 처리가 맡는다
        }
        for (final other in await _laterUpdates(
          entry.seq,
          'checklist_items',
          id,
        )) {
          if (other.payload['expected_version'] == from) {
            await _store.replaceQueueEntry(
              other.seq,
              payload: {...other.payload, 'expected_version': from + 1},
            );
          }
        }
        await _bumpLaterRpcs(entry.seq, 'checklist_items', id, from + 1);
        for (final other in await _pendingAfter(entry.seq)) {
          final reverts = other.payload[_revertItemsKey];
          if (reverts is List) {
            await _store.replaceQueueEntry(
              other.seq,
              payload: {
                ...other.payload,
                _revertItemsKey: [
                  for (final ref in reverts)
                    (ref as Map)['id'] == id && ref['version'] == from
                        ? {...ref, 'version': from + 1}
                        : ref,
                ],
              },
            );
          }
        }
        await _store.putRow('checklist_items', {...local, 'version': from + 1});
      }
    });
  }
}
