part of 'sync_engine.dart';

/// 일정(날짜·반복) 저장과 그 충돌 (00 §8.3 「일정 열은 한 묶음」, R3 「이 회차 빼기」).
///
/// - 일정 열을 바꾼 `update_row` 는 고치기 전 묶음 전체를 [_scheduleBaseKey] 에 둔다. 보내는 열은 바꾼 것뿐이다 (Q210).
/// - 「반복 건너뛰기」는 R3 호출이고 같은 열을 쓴다.
/// - 서버의 묶음이 내가 견준 것 어느 것과도 다르면, 쌓인 일정 수정을 **모두** 버리고 안내한다. 앞의 것만 버리면 뒤의 것이
///   올라간 version 으로 나가 두 기기의 값이 섞인다.

/// 고치기 전 일정 묶음을 담는 `payload` 키.
const String _scheduleBaseKey = 'schedule_base';

/// 일정 열 없이 알림만 바꾼 `update_row` 가 견줄 것: 고치기 전 `reminders` 와 그때 시각이 있었는지([_hasTime]).
const String _reminderBaseKey = 'reminder_base';

/// 건너뛰기가 바꾼 체크 항목의 고치기 전 값: `[{id, version, before}]`.
const String _revertItemsKey = 'revert_items';

/// 부모 완료가 로컬에서 함께 닫은 할 일의 그때 version: `{id: version}`.
const String _closedVersionsKey = 'closed_versions';

/// 태그 RPC 를 넣을 때 적어 둔 할 일별 version. 응답 뒤 다시 읽은 version 이 그보다 하나 높을 때만 내 것으로 본다.
const String _tagVersionsKey = 'tag_versions';

/// 부모 완료를 **보내기 시작할 때**의 함께 닫을 하위의 로컬 version (할 일 ID → version, Q224 합9). 넣을 때 적은
/// [_closedVersionsKey] 는 앞의 내 쓰기와 당겨온 변경을 따라가지 못해, 남의 글이 없는데도 뒤의 삭제가 취소됐다. 서버가
/// **실제로 닫았다고 돌려준** 하위(`completedChildIds`)의 뒤 휴지통을 올리는 데에만 쓴다. 글 수정과 로컬 version 은 옛 기록으로만
/// 올린다. 태그 작업에는 쓰지 않는다: 서버가 어느 할 일을 올렸는지 답에 없어, 남이 먼저 태그를 뗀 할 일의 수정이 내 것으로 보인다.
const String _sentVersionsKey = 'sent_versions';

/// 완료·되돌리기와 마지막 항목 체크를 누를 때 **화면에 보이던** 할 일의 상태 (Q225). 서버가 그것과 다르면 남이 바꾼 것이라
/// 내 것으로 덮지 않는다.
const String _seenStatusKey = 'seen_status';

/// 완료한 할 일의 항목 체크를 풀어 할 일이 다시 열리는 항목 체크(R9)에 적는다.
const String _reopensKey = 'reopens_task';

/// 휴지통 항목에서, 누를 때 화면이 남의 글을 내 글로 덮어 보이던 할 일. [_sentVersionsKey] 로는 올리지 않는다.
const String _hiddenKey = 'hidden_ids';

/// 반복 건너뛰기의 응답을 받았다: 대기열에서 빠지기 전의 당겨오기가 다시 덮어 입히지 않는다.
const String _appliedKey = '_applied';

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

/// 내 수정이 [taskId] 의 알림만 바꾼 것인가.
bool _isReminderEdit(QueueEntry entry, String taskId) =>
    entry.kind == queueUpdateRow &&
    entry.payload['table'] == 'tasks' &&
    entry.payload['id'] == taskId &&
    entry.payload[_reminderBaseKey] is Map;

bool _hasTime(Map<Object?, Object?> row) =>
    row['start_local'] != null && row['is_all_day'] != true;

/// 시각이 생기거나 없어지거나, 있던 시작이 없어지는가. 그러면 알림이 따라 바뀌므로 알림도 견준다 (§5.10.3, D-76).
bool _movesReminders(
  Map<String, Object?> before,
  Map<String, Object?> changes,
) {
  final after = {...before, ...changes};
  return _hasTime(after) != _hasTime(before) ||
      (before['start_local'] != null && after['start_local'] == null);
}

/// 이 수정이 고치기 전에 견준 값.
JsonRow _editBase(JsonRow payload) => Map<String, Object?>.from(
  (payload[_scheduleBaseKey] ?? payload[_reminderBaseKey])! as Map,
);

/// 이 수정이 알림을 함께 견주는가: 알림을 바꿨거나 시각이 생기거나 없어졌다.
bool _caresReminders(JsonRow payload) =>
    (payload[_scheduleBaseKey] is Map || payload[_reminderBaseKey] is Map) &&
    _editBase(payload).containsKey('reminders');

/// 서버 행([server])의 알림이 [edits](내 일정·알림 수정, 보내는 순서)가 아는 것과 다른가. 알림을 견주는 수정이 없으면
/// false (남의 알림 변경과 내 날짜 옮기기는 둘 다 남는다). 알림만 바꾼 수정은 시각의 있고 없음도 견준다: 남이 시각을
/// 지웠거나 넣었으면 내 알림을 그 위에 얹지 않는다.
bool _remindersMoved(JsonRow server, List<JsonRow> edits) {
  if (!server.containsKey('reminders') || !edits.any(_caresReminders)) {
    return false;
  }
  final values = <Object?>[];
  final timed = <bool>{};
  for (final payload in edits) {
    final before = _editBase(payload);
    final after = {...before, ..._taskChangesOf(payload)};
    timed
      ..add(_hasTime(before))
      ..add(_hasTime(after));
    if (before.containsKey('reminders')) {
      values
        ..add(before['reminders'])
        ..add(after['reminders']);
    }
  }
  return !values.any(
        (value) => sameScheduleValue('reminders', server['reminders'], value),
      ) ||
      (edits.any((payload) => payload[_reminderBaseKey] is Map) &&
          !timed.contains(_hasTime(server)));
}

/// 서버 행의 일정 묶음이 [edits] 가운데 일정 수정이 아는 것과 다른가.
bool _bundleMoved(JsonRow server, List<JsonRow> edits) {
  final scheduled = [
    for (final payload in edits)
      if (payload[_reminderBaseKey] is! Map) payload,
  ];
  return scheduled.isNotEmpty &&
      !sameSchedule(server, _editBase(scheduled.first)) &&
      !scheduled.any(
        (payload) => sameSchedule(server, {
          ..._editBase(payload),
          ..._taskChangesOf(payload),
        }),
      );
}

/// 이 수정이 알림을 더 견주지 않게 한 것. 당겨온 행 위에 다시 입힐 때 옛 알림이 돌아오지 않는다.
JsonRow _withoutReminders(JsonRow payload) => {
  ...payload,
  if (payload[_scheduleBaseKey] case final Map<dynamic, dynamic> base)
    _scheduleBaseKey: Map<String, Object?>.from(base)..remove('reminders'),
}..remove(_reminderBaseKey);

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
    String? bulk,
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
      // 알림을 바꾸거나 시각이 생기고 없어지는(시작이 없어지는) 저장은 알림도 연 순간과 견준다 (D-76).
      final touchesReminders =
          changes.containsKey('reminders') || _movesReminders(seen, changes);
      if (!sameSchedule(row, seen) ||
          (touchesReminders &&
              !sameScheduleValue(
                'reminders',
                row['reminders'],
                seen['reminders'],
              ))) {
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
      result =
          await _updateRowInTransaction('tasks', taskId, changes, bulk: bulk)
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
      // 화면을 연 뒤 다른 기기가 닫은 것도 그 사이의 변경이다.
      if (!sameSchedule(row, seen) ||
          (row['status'] != seen['status'] && row['status'] != 'open')) {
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

  /// 충돌한 수정([head])과 뒤에 선 일정·알림 수정을 한 번에 판정한다. 트랜잭션 안에서 부른다.
  ///
  /// 서버의 값이 내가 처음 견준 것이나 내 수정이 만든 것 가운데 하나면 남의 변경이 아니다. 아니면 수정을 버리고
  /// [resolution] 에 서버가 이긴 것으로 적는다(안내). 일정 묶음은 같은데 알림만 남의 것이면 필드 단위다 (00 §8.3):
  /// 내 `reminders` 만 빼고 날짜 옮기기·건너뛰기는 남긴다. 시각이 생기거나 없어지는 수정과 그 위에 쌓인 것은 통째로
  /// 버린다. [head] 에서 알림만 뺐으면 true (부르는 쪽이 다시 보낼 때 알림을 견주지 않게).
  Future<bool> _settleSchedule({
    required int seq,
    required String id,
    required JsonRow head,
    required JsonRow server,
    required ConflictResolution resolution,
  }) async {
    final later = [
      for (final other in await _pendingAfter(seq))
        if (_isScheduleEdit(other, id) || _isReminderEdit(other, id)) other,
    ];
    final headEdit =
        head[_scheduleBaseKey] is Map || head[_reminderBaseKey] is Map;
    final edits = [
      if (headEdit) head,
      for (final other in later) other.payload,
    ];
    if (edits.isEmpty) {
      return false;
    }
    final mine = headEdit
        ? {
            for (final entry in (head['changes']! as Map).entries)
              if (_followsSchedule(entry.key as String))
                entry.key as String: entry.value,
          }
        : <String, Object?>{};
    final bundleMoved = _bundleMoved(server, edits);
    final remindersMoved = _remindersMoved(server, edits);
    // 통째로 버리기 시작하는 자리 ([edits] 안). 없으면 -1.
    final cut = !remindersMoved
        ? -1
        : edits.indexWhere(
            (payload) =>
                _movesReminders(_editBase(payload), _taskChangesOf(payload)),
          );
    if (bundleMoved || (cut == 0 && headEdit)) {
      for (final field in mine.keys) {
        resolution.resend.remove(field);
      }
      resolution.serverWins.add(scheduleBundleColumns.first);
      await _dropScheduleEdits(later);
      return false;
    }
    var stripped = false;
    if (remindersMoved) {
      final offset = headEdit ? 1 : 0;
      final from = cut < 0 ? later.length : cut - offset;
      await _dropReminders(later.sublist(0, from));
      await _dropScheduleEdits(later.sublist(from));
      stripped = mine.containsKey('reminders');
      mine.remove('reminders');
      resolution.resend.remove('reminders');
      resolution.serverWins.add('reminders');
    }
    for (final MapEntry(key: field, value: value) in mine.entries) {
      resolution.serverWins.remove(field);
      if (sameScheduleValue(field, server[field], value)) {
        resolution.resend.remove(field);
      } else {
        resolution.resend[field] = value;
      }
    }
    return stripped;
  }

  /// [entries] 에서 알림만 뺀다: 날짜 옮기기·건너뛰기 같은 나머지는 남는다. 바꿀 것이 없어진 수정은 대기열에서 뺀다.
  Future<void> _dropReminders(List<QueueEntry> entries) async {
    for (final entry in entries) {
      if (entry.kind != queueUpdateRow) {
        continue; // 건너뛰기는 알림을 싣지 않는다.
      }
      final payload = entry.payload;
      final changes = Map<String, Object?>.from(payload['changes']! as Map)
        ..remove('reminders');
      if (changes.isEmpty) {
        await _store.removeQueueEntry(entry.seq);
      } else {
        await _store.replaceQueueEntry(
          entry.seq,
          payload: _withoutReminders({
            ...payload,
            'changes': changes,
            'base': Map<String, Object?>.from(payload['base']! as Map)
              ..remove('reminders'),
          }),
        );
      }
    }
  }

  /// 서버 행([server])의 일정·알림이 [seq] 뒤에 선 내 수정이 아는 것과 다른가. 다르면 그 version 을 뒤의 쓰기에 올려 주지
  /// 않는다: 올리면 남의 날짜·알림을 견주지 않고 덮는다. 올리지 않은 쓰기는 충돌로 돌아와 [_settleSchedule] 이 가린다.
  Future<bool> _scheduleMoved(
    int seq,
    String taskId,
    Map<Object?, Object?> server,
  ) async {
    if (!server.containsKey('start_local')) {
      return false;
    }
    final row = Map<String, Object?>.from(server);
    final edits = [
      for (final other in await _pendingAfter(seq))
        if (_isScheduleEdit(other, taskId) || _isReminderEdit(other, taskId))
          other.payload,
    ];
    final moved = _bundleMoved(row, edits) || _remindersMoved(row, edits);
    // version 은 올리지 않아도, 다른 행의 닫기에 얹힌 것은 막히지 않는다.
    if (moved && _isRepeating(row)) {
      await _keepLaterRepeatingOpen(seq, taskId, row);
    }
    return moved;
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
          payload:
              {
                  ...payload,
                  'changes': changes,
                  'base': Map<String, Object?>.from(payload['base']! as Map)
                    ..removeWhere((field, _) => _followsSchedule(field)),
                }
                ..remove(_scheduleBaseKey)
                ..remove(_reminderBaseKey),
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

  /// [afterSeq] 뒤에 선 건너뛰기가 적어 둔 항목 [id] 의 version 을 올린다. 앞의 내 쓰기가 올린 만큼 따라가지 않으면
  /// 건너뛰기가 반영된 뒤 [_bumpSkipItems] 가 그 항목의 뒤 쓰기에 새 version 을 넘기지 못한다. 트랜잭션 안에서 부른다.
  Future<void> _bumpReverts(int afterSeq, String id, int from, int to) async {
    for (final other in await _pendingAfter(afterSeq)) {
      final reverts = other.payload[_revertItemsKey];
      if (reverts is List) {
        await _store.replaceQueueEntry(
          other.seq,
          payload: {
            ...other.payload,
            _revertItemsKey: [
              for (final ref in reverts)
                (ref as Map)['id'] == id && ref['version'] == from
                    ? {...ref, 'version': to}
                    : ref,
            ],
          },
        );
      }
    }
  }

  /// 건너뛰기의 응답을 받았다. 이 항목은 더는 로컬에 덮어 입히지 않는다. 응답을 기다리는 사이 더 새 행을 당겨왔으면 로컬은
  /// 내 날짜가 덮인 채 version 만 새것이다: 수정의 응답([_applyUpdateResult])과 같이 뒤 수정은 응답의 version 으로 내려
  /// 충돌에서 견주게 하고, 로컬은 응답의 행으로 되돌리며 커서를 되감아 새 행을 다시 받는다. 트랜잭션 안에서 부른다.
  Future<void> _settleSkipMask(
    QueueEntry entry,
    String table,
    String id,
    Map<Object?, Object?> task,
  ) async {
    await _store.replaceQueueEntry(
      entry.seq,
      payload: {...entry.payload, _appliedKey: true},
    );
    final server = Map<String, Object?>.from(task);
    // 덮였던 건너뛰기가 항목의 체크도 되돌렸으면 당겨온 항목도 다시 받는다.
    if (((entry.payload[_revertItemsKey] as List?) ?? const []).isNotEmpty) {
      await _rewindCursor('checklist_items', server['changed_at']);
    }
    final version = (server['version']! as num).toInt();
    final local = await _store.getRow(table, id);
    if (local == null || (local['version']! as num).toInt() <= version) {
      return;
    }
    await _bumpLaterEdits(
      entry.seq,
      table,
      id,
      from: version,
      to: version,
      raise: false,
      lowerAhead: true,
    );
    await _store.putRow(
      table,
      _overlayPending(
        table,
        server,
        await _pendingAfter(entry.seq),
        local: local,
      ),
    );
    await _rewindCursor(table, server['changed_at']);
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
        await _bumpLaterRpcs(
          entry.seq,
          'checklist_items',
          id,
          from + 1,
          server: local, // 항목 행에는 반복이 없다
        );
        await _bumpReverts(entry.seq, id, from, from + 1);
        await _store.putRow('checklist_items', {...local, 'version': from + 1});
      }
    });
  }
}

bool _isRepeating(Map<Object?, Object?> row) =>
    '${row['repeat_rule'] ?? ''}'.isNotEmpty;

/// 서버 행은 반복인데 로컬 행은 아직 모른다. 이때 로컬 version 만 올리면, 당겨오기 전에 누른 완료가 새 version 으로 가서
/// 시리즈를 닫는다: 올리지 않고 당겨오기가 행 전체를 받게 둔다.
bool _repeatNotReceived(
  String table,
  JsonRow local,
  Map<Object?, Object?> server,
) => table == 'tasks' && _isRepeating(server) && !_isRepeating(local);

/// 반복 할 일이 다음 회차 없이 닫히지 않게 한다 (§5.9.7). R1 의 닫기는 기대 version 이 막지만, R9 의 `p_task_status`(마지막
/// 항목 체크)와 R1 의 `p_completed_child_ids`(부모 완료)는 서버가 그 할 일의 version 을 보지 않아 보내는 쪽에서 뺀다.
extension SyncEngineRepeatGuard on SyncEngine {
  /// 서버 행([server])으로 [taskId] 가 반복인 것을 알았다: [afterSeq] 뒤의 보류 RPC 에서 그 할 일 닫기를 뺀다. 그 앞에 내
  /// 반복 지우기가 남아 있으면 그대로 둔다. 트랜잭션 안에서 부른다.
  Future<void> _keepLaterRepeatingOpen(
    int afterSeq,
    String taskId,
    Map<Object?, Object?> server,
  ) async {
    for (final other in await _pendingAfter(afterSeq)) {
      if (_isScheduleEdit(other, taskId)) {
        final changes = _taskChangesOf(other.payload);
        if (changes.containsKey('repeat_rule') && !_isRepeating(changes)) {
          return;
        }
      }
      if (other.kind == queueRpc &&
          await _withoutClosing(other, taskId) != null) {
        // 먼저 완료로 보였던 로컬 행을 서버 값으로 돌리고 알린다.
        final local = await _store.getRow('tasks', taskId);
        if (local != null && local['status'] != server['status']) {
          await _store.putRow('tasks', {
            ...local,
            'status': server['status'],
            'completed_at': server['completed_at'],
          });
        }
        _notice(SyncNoticeKind.changedElsewhere, table: 'tasks', rowId: taskId);
      }
    }
  }

  /// 보내기 직전: 당겨오기로 반복인 것을 이미 받은 할 일은 [entry] 가 닫지 않는다. 뒤에 선 내 수정이 만든 반복은 닫기보다
  /// 나중이라 보지 않는다. 보낼 항목을 돌려준다.
  Future<QueueEntry> _keepReceivedRepeatingOpen(QueueEntry entry) async {
    var result = entry;
    final args = entry.payload['args'];
    if (args is! Map) {
      return result;
    }
    final closing = [
      if (entry.payload['name'] == SyncEngine._checkRpcName &&
          entry.payload['task_id'] is String)
        entry.payload['task_id']! as String,
      for (final id in (args['p_completed_child_ids'] as List?) ?? const [])
        '$id',
    ];
    for (final taskId in closing) {
      var dropped = false;
      await _store.transaction(() async {
        final local = await _store.getRow('tasks', taskId);
        if (local == null || !_isRepeating(local)) {
          return;
        }
        for (final other in await _pendingAfter(entry.seq)) {
          if (_isScheduleEdit(other, taskId) &&
              _isRepeating(_taskChangesOf(other.payload))) {
            return;
          }
        }
        final open = await _withoutClosing(result, taskId);
        if (open != null) {
          result = open;
          dropped = true;
        }
      });
      if (dropped) {
        _notice(SyncNoticeKind.changedElsewhere, table: 'tasks', rowId: taskId);
      }
    }
    return result;
  }

  /// 보내기 직전: 마지막 항목 체크(R9)는 할 일의 version 을 받지 않고 닫는다 (§5.5, Q225). 누를 때 본 상태와 서버의 상태가
  /// 다르면 닫기를 빼고 항목 체크만 보낸다. 읽지 못하면 던져 다시 시도한다. 읽기와 보내기 사이에 바뀌는 틈은 남는다.
  Future<QueueEntry> _keepOthersStatus(QueueEntry entry) async {
    final seen = entry.payload[_seenStatusKey];
    final args = entry.payload['args'];
    final taskId = entry.payload['task_id'];
    if (entry.payload['name'] != SyncEngine._checkRpcName ||
        seen is! String ||
        args is! Map ||
        args['p_task_status'] == null ||
        taskId is! String) {
      return entry;
    }
    final server = await _remote.fetchRow('tasks', taskId);
    final status = server?['status'];
    if (status == null || status == seen) {
      return entry;
    }
    // 남이 먼저 완료했으면 닫기를 빼도 누른 것과 같다. 내 앞선 시도가 닫은 것일 수도 있으면 그대로 둔다 (항목 version 이 막는다).
    final reached = status == args['p_task_status'];
    if (reached && entry.attempts > 0) {
      return entry;
    }
    var result = entry;
    await _store.transaction(() async {
      final open = await _withoutClosing(entry, taskId);
      if (open == null) {
        return;
      }
      // `attempts` 는 올리기 전 값 그대로 둔다: 0 보다 크면 앞서 보낸 적이 있다는 뜻이다.
      result = QueueEntry(
        seq: open.seq,
        kind: open.kind,
        rowIds: open.rowIds,
        payload: open.payload,
        status: open.status,
        errorCode: open.errorCode,
        attempts: entry.attempts,
      );
      final local = await _store.getRow('tasks', taskId);
      if (local != null) {
        await _store.putRow('tasks', {
          ...local,
          'status': status,
          'completed_at': server!['completed_at'],
        });
        await _refetchClosed([taskId]);
      }
    });
    if (!reached) {
      _notice(SyncNoticeKind.changedElsewhere, table: 'tasks', rowId: taskId);
    }
    return result;
  }

  /// 보내기 직전: [entry] 가 할 일을 통째로 닫는 R1 인데 로컬이 그 할 일을 반복으로 아는가. 앞의 반복 지우기가 거절되면
  /// version 이 그대로라 서버가 시리즈를 닫는다 (§5.9.7). 뒤에 선 내 수정이 만든 반복은 닫기보다 나중이라 보지 않는다.
  Future<bool> _wouldCloseSeries(QueueEntry entry) async {
    final target = entry.payload['target'];
    if (target is! Map ||
        entry.payload['args'] is! Map ||
        !SyncEngine._closesWholeTask(entry.payload)) {
      return false;
    }
    final taskId = target['id']! as String;
    final local = await _store.getRow('tasks', taskId);
    if (local == null || !_isRepeating(local)) {
      return false;
    }
    for (final other in await _pendingAfter(entry.seq)) {
      if (_isScheduleEdit(other, taskId) &&
          _isRepeating(_taskChangesOf(other.payload))) {
        return false;
      }
    }
    return true;
  }

  /// RPC 항목 [entry] 에서 [taskId] 를 닫는 부분을 빼고 저장한다. 뺄 것이 없으면 null.
  Future<QueueEntry?> _withoutClosing(QueueEntry entry, String taskId) async {
    final payload = entry.payload;
    final args = payload['args'];
    if (args is! Map) {
      return null;
    }
    final Map<String, Object?> next;
    List<String>? rowIds;
    if (payload['name'] == SyncEngine._checkRpcName) {
      final status = args['p_task_status'];
      if (payload['task_id'] != taskId || status == null || status == 'open') {
        return null;
      }
      next = {
        ...payload,
        'args': {...Map<String, Object?>.from(args), 'p_task_status': null},
        // 완료가 빠진 만큼 서버가 부모를 덜 올린다.
        'task_bump': ((payload['task_bump'] as num?)?.toInt() ?? 1) - 1,
      };
    } else {
      final children = args['p_completed_child_ids'];
      if (children is! List) {
        return null;
      }
      // [taskId] 가 이 완료가 닫는 쪽(그 할 일의 자손)일 때만 뺀다. 조상이 반복인 것은 상관없다.
      final target = (payload['target']! as Map)['id']! as String;
      if (!children.contains(taskId) && !await _isUnder(taskId, target)) {
        return null;
      }
      // 반복이 된 할 일의 아래도 닫지 않는다 (§5.5, A40).
      final below = await _descendantIds(taskId);
      final drop = {taskId, ...below};
      if (!children.any(drop.contains)) {
        return null;
      }
      final rest = [
        for (final id in children)
          if (!drop.contains(id)) id,
      ];
      await _reopenLocally(payload, {
        for (final id in children)
          if (below.contains(id)) id as String,
      });
      // 뺀 할 일은 이 완료가 더는 건드리지 않는다: 대기 항목의 행에서도 빼야 당겨오기가 그 행을 넣는다.
      final dropped = [
        for (final id in children)
          if (drop.contains(id)) id as String,
      ];
      rowIds = [
        for (final id in entry.rowIds)
          if (!dropped.contains(id)) id,
      ];
      await _refetchClosed(dropped);
      final effect = Map<String, Object?>.from(payload['effect']! as Map);
      next = {
        ...payload,
        'args': {
          ...Map<String, Object?>.from(args),
          'p_completed_child_ids': rest.isEmpty ? null : rest,
        },
        'effect': {
          ...effect,
          'changed': [
            for (final ref in (effect['changed'] as List?) ?? const [])
              if (!drop.contains((ref as Map)['id'])) ref,
          ],
        },
      };
    }
    await _store.replaceQueueEntry(entry.seq, payload: next, rowIds: rowIds);
    return (await _store.queueEntries()).firstWhere((e) => e.seq == entry.seq);
  }

  /// 로컬의 부모 연결로 본 [taskId] 의 자손.
  Future<Set<String>> _descendantIds(String taskId) async {
    final byParent = <String, List<String>>{};
    for (final row in await _store.allRows('tasks')) {
      final parent = row['parent_id'];
      if (parent is String) {
        byParent.putIfAbsent(parent, () => []).add(row['id']! as String);
      }
    }
    final result = <String>{};
    void walk(String id) {
      for (final child in byParent[id] ?? const <String>[]) {
        if (result.add(child)) {
          walk(child);
        }
      }
    }

    walk(taskId);
    return result;
  }

  /// 로컬의 부모 연결로 [taskId] 가 [ancestorId] 의 자손인가.
  Future<bool> _isUnder(String taskId, String ancestorId) async {
    final seen = {taskId};
    var id = taskId;
    while (true) {
      final parent = (await _store.getRow('tasks', id))?['parent_id'];
      if (parent == ancestorId) {
        return true;
      }
      if (parent is! String || !seen.add(parent)) {
        return false;
      }
      id = parent;
    }
  }

  /// 닫기에서 뺀 할 일을 다음 당겨오기가 다시 받게 커서를 되돌린다. 아래 [_reopenLocally] 는 내가 닫은 그대로인 행만 여는데,
  /// 그 전의 내 쓰기(완료 → 되돌리기 등)의 응답이 로컬을 앞 값에 둘 수 있고, 대기 중에 지나간 당겨오기는 그 행을 다시 주지
  /// 않아 이 기기에서만 완료로 남는다. 트랜잭션 안에서 부른다.
  Future<void> _refetchClosed(Iterable<String> ids) async {
    for (final id in ids) {
      final local = await _store.getRow('tasks', id);
      if (local != null) {
        await _rewindCursor('tasks', local['changed_at']);
      }
    }
  }

  /// 닫기에서 뺀 자손을 로컬에서 다시 연다: 서버에서 바뀌지 않는 행이라 당겨오기가 덮어 주지 않는다. 내가 닫아 둔
  /// 그대로인 행만 연다(완료 시각이 이 호출의 것이고 version 이 그때 그대로). 그 뒤에 받은 서버의 완료나 내가 다시 한 완료는
  /// 덮지 않는다(서버에서 바뀐 행은 당겨오기가 맞춘다).
  Future<void> _reopenLocally(JsonRow payload, Set<String> ids) async {
    final versions = payload[_closedVersionsKey];
    final completedAt = (payload['args']! as Map)['p_completed_at'];
    for (final id in ids) {
      final local = await _store.getRow('tasks', id);
      if (local != null &&
          versions is Map &&
          local['version'] == versions[id] &&
          local['completed_at'] == completedAt) {
        await _store.putRow('tasks', {
          ...local,
          'status': 'open',
          'completed_at': null,
        });
      }
    }
  }
}
