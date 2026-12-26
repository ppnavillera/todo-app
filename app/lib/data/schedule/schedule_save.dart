/// 일정을 저장할 때 무엇을 쓰는가 (00 §8.3 「일정 열은 한 묶음」, spec §5.9.4·§5.9.8). 순수 계산 — 로컬 DB·서버에 쓰지 않는다.
///
/// - 쓰는 값은 **바꾼 열만**이다. 화면에서 바꾸지 않은 값을 함께 보내지 않는다 (Q210).
/// - 병합은 묶음 전체로 본다: 견줄 때는 [sameSchedule] 이 [scheduleBundleColumns] 를 모두 본다.
library;

import 'package:timezone/timezone.dart' as tz;

import '../../core/clock/device_time_zones.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/recurrence/normalize.dart';
import '../../core/rules/recurrence/occurrences.dart';
import '../../core/rules/recurrence/remove_occurrence.dart';
import '../../core/rules/recurrence/repeat_preview.dart';
import '../../core/rules/recurrence/repeat_rule.dart';
import '../../core/rules/recurrence/repeat_task.dart';
import '../../core/rules/schedule/schedule_draft.dart';
import '../../core/rules/time/wall_clock.dart';
import '../remote/remote.dart';
import '../sync/timestamps.dart';
import 'schedule_columns.dart';

/// 한 묶음으로 병합하는 `tasks` 열 (00 §8.3).
const List<String> scheduleBundleColumns = [
  'start_local',
  'due_local',
  'is_all_day',
  'is_floating',
  'time_zone',
  'repeat_rule',
  'repeat_basis',
  'repeat_first_date',
  'ex_dates',
  'next_occurrence_at',
];

/// 두 열 값이 같은 뜻인가. 서버가 돌려주는 시각 표기(초, `+00:00`)는 내가 쓴 표기와 다를 수 있다.
bool sameScheduleValue(String column, Object? a, Object? b) {
  switch (column) {
    case 'start_local' || 'due_local' || 'repeat_first_date':
      final left = wallFromColumn(a);
      final right = wallFromColumn(b);
      return left == null || right == null ? a == b : left == right;
    case 'next_occurrence_at':
      if (a is! String || b is! String) {
        return a == b;
      }
      try {
        return parseTimestampMicros(a) == parseTimestampMicros(b);
      } on FormatException {
        return a == b;
      }
    case 'ex_dates' || 'reminders':
      final left = a is List ? a : const <Object?>[];
      final right = b is List ? b : const <Object?>[];
      if (left.length != right.length) {
        return false;
      }
      for (var i = 0; i < left.length; i++) {
        if ('${left[i]}' != '${right[i]}') {
          return false;
        }
      }
      return true;
    case 'is_all_day' || 'is_floating' || 'is_checked':
      return (a == true) == (b == true);
    case 'completed_at':
      return (a == null) == (b == null);
    default:
      return a == b;
  }
}

/// 두 행의 일정 묶음이 같은가.
bool sameSchedule(JsonRow a, JsonRow b) => scheduleBundleColumns.every(
  (column) => sameScheduleValue(column, a[column], b[column]),
);

/// 행에서 날짜 화면이 처음 잡는 값. 반복 기준은 저장 값(`"0"`·`"1"`·`"2"`)이다.
ScheduleDraft scheduleDraftFromRow(JsonRow row) {
  final columns = ScheduleColumns.fromRow(row);
  return ScheduleDraft(
    date: columns.date,
    rule: columns.repeatRule,
    basis: columns.storedBasis,
    reminders: _remindersOf(row['reminders']),
  );
}

List<String> _remindersOf(Object? value) => [
  if (value is List) ...value.whereType<String>(),
];

/// 할 일의 시간대. 이름이 없거나 모르면 기기 시간대.
tz.Location _taskZone(String? name, tz.Location deviceZone) {
  final known = knownTimeZoneName(name);
  return known == null ? deviceZone : tz.getLocation(known);
}

/// `next_occurrence_at` 열의 값: 규칙 모듈의 다음 발생일을 그 할 일 시간대의 시점으로. 없으면 null.
String? nextOccurrenceColumn({
  required String? rule,
  required String? storedBasis,
  required DateTime? start,
  required List<DateTime> exDates,
  required String? timeZone,
  required bool isFloating,
  required DateTime now,
  required tz.Location deviceZone,
}) {
  if (rule == null || start == null) {
    return null;
  }
  final zone = isFloating ? deviceZone : _taskZone(timeZone, deviceZone);
  final next = nextOccurrence(
    ruleText: rule,
    start: start,
    basis: storedBasis,
    today: recurrenceNow(
      now,
      basis: storedBasis,
      taskZone: zone,
      deviceZone: deviceZone,
    ),
    exDates: exDates,
  );
  return next == null
      ? null
      : formatTimestampMicros(
          instantOf(next, zone).toUtc().microsecondsSinceEpoch,
        );
}

/// 새 할 일을 [draft] 일정으로 만들 때 함께 넣을 열 (빠른 추가, 5A 계약 A23). 날짜가 없으면 빈 맵.
JsonRow newScheduleColumns(
  ScheduleDraft draft, {
  required String? appZoneName,
  required DateTime now,
  required tz.Location deviceZone,
}) => draft.date.start == null
    ? const {}
    : {
        ...scheduleChanges(
          const {},
          draft,
          appZoneName: appZoneName,
          now: now,
          deviceZone: deviceZone,
        ),
        'is_all_day': draft.date.isAllDay,
      };

/// [seen](날짜 화면을 열 때의 행)에서 [draft] 로 바꿀 때 쓸 열과 값. 바뀐 것이 없으면 빈 맵.
///
/// [appZoneName] 은 `time_zone` 이 없는 할 일에 날짜를 줄 때 적는 이름 (이미 있으면 그대로, 00 §8.4).
/// 날짜를 지우면 반복·제외 날짜·다음 발생일·알림도 지운다. 날짜·반복 규칙·기준을 바꾸면 제외 날짜를 비운다 (§5.9.4·§5.9.8).
JsonRow scheduleChanges(
  JsonRow seen,
  ScheduleDraft draft, {
  required String? appZoneName,
  required DateTime now,
  required tz.Location deviceZone,
}) {
  if (draft == scheduleDraftFromRow(seen)) {
    return const {};
  }
  final before = ScheduleColumns.fromRow(seen);
  final initial = scheduleDraftFromRow(seen);
  final dateChanged = draft.date != initial.date;
  final ruleChanged = draft.rule != initial.rule;
  final basisChanged = draft.basis != initial.basis;
  final start = draft.date.start;
  final rule = start == null ? null : draft.rule;
  final reminders = start == null ? const <String>[] : draft.reminders;
  final reminderChange = sameScheduleValue(
    'reminders',
    seen['reminders'],
    reminders,
  )
      ? const <String, Object?>{}
      : {'reminders': reminders};
  // 알림만 바꾼 것: 일정 열은 건드리지 않는다 (§5.9.8, `next_occurrence_at` 도 다시 계산해 보내지 않는다).
  if (!dateChanged && !ruleChanged && !basisChanged) {
    return reminderChange;
  }
  final startChanged = start != before.date.start;

  // 알림만 바꾼 것이 아니면 제외 날짜를 비운다 (§5.9.8): 날짜·규칙·기준 가운데 하나라도.
  final exDates = dateChanged || ruleChanged || basisChanged || rule == null
      ? const <DateTime>[]
      : before.exDates;
  final repeatBasis = rule == null
      ? null
      : (ruleChanged || basisChanged
            ? apiBasisOf(draft.basis, rule)
            : before.repeatBasis);
  final firstDate = rule == null
      ? null
      : (startChanged || before.repeatRule == null
            ? start
            : before.repeatFirstDate);

  var after = ScheduleColumns(
    date: draft.date,
    timeZone: before.timeZone,
    isFloating: before.isFloating,
    repeatRule: rule,
    repeatBasis: repeatBasis,
    repeatFirstDate: firstDate,
    exDates: exDates,
  );
  if (dateChanged) {
    after = after.withTimeZoneIfMissing(appZoneName);
  }
  final row = after.toRow();
  row['next_occurrence_at'] = nextOccurrenceColumn(
    rule: rule,
    storedBasis: storedBasisOf(repeatBasis),
    start: start,
    exDates: exDates,
    timeZone: after.timeZone,
    isFloating: after.isFloating,
    now: now,
    deviceZone: deviceZone,
  );

  return {
    for (final column in scheduleBundleColumns)
      if (!sameScheduleValue(column, seen[column], row[column]))
        column: row[column],
    ...reminderChange,
  };
}

bool _isClosed(JsonRow task) => (task['status'] ?? 'open') != 'open';

/// 「반복 건너뛰기」 한 번이 쓰는 것 (R3 `this`/`delete`).
class SkipPlan {
  const SkipPlan({required this.task, required this.items});

  /// 할 일에서 바뀌는 열.
  final JsonRow task;

  /// 바뀌는 체크 항목: id → 바뀌는 열.
  final Map<String, JsonRow> items;
}

/// [task] 를 다음 회차로 옮긴다. 건너뛸 수 없으면(닫힌 할 일, 반복 아님, 다음 발생일 없음, 읽지 못한 날짜) null.
/// [items] 는 그 할 일의 살아 있는 체크 항목 행.
SkipPlan? skipPlan(
  JsonRow task,
  List<JsonRow> items, {
  required DateTime now,
  required tz.Location deviceZone,
}) {
  final schedule = ScheduleColumns.fromRow(task);
  final rule = RepeatRule.tryParse(schedule.repeatRule);
  final start = schedule.date.start;
  // 완료·포기한 할 일은 회차를 넘기지 않는다 (§5.9.7).
  if (_isClosed(task) ||
      schedule.unreadable || rule == null || rule.isNone || start == null) {
    return null;
  }
  final RepeatTask repeating;
  try {
    repeating = repeatTaskFromRow(task, items: items);
  } on StateError {
    return null;
  }
  final zone = schedule.isFloating
      ? deviceZone
      : _taskZone(schedule.timeZone, deviceZone);
  if (!canSkipOccurrence(
    task: repeating,
    now: now,
    taskZone: zone,
    deviceZone: deviceZone,
  )) {
    return null;
  }
  final result = removeOccurrence(
    task: repeating,
    occurrenceStart: start,
    isFirstOccurrence: true,
    today: recurrenceNow(
      now,
      basis: repeating.basis,
      taskZone: zone,
      deviceZone: deviceZone,
    ),
    reduceCountOnRemove: quickSkipReducesCount,
    raiseCompletedCount: quickSkipRaisesCompletedCount,
  );
  final next = result.task;
  final after = <String, Object?>{
    'start_local': formatWall(next.start!),
    'due_local': next.due == null ? null : formatWall(next.due!),
    'repeat_rule': next.rule,
    'repeat_first_date': formatWall(next.repeatFirstDate!),
    'progress': next.progress,
    'next_occurrence_at': nextOccurrenceColumn(
      rule: next.rule,
      storedBasis: next.basis,
      start: next.start,
      exDates: next.exDates,
      timeZone: schedule.timeZone,
      isFloating: schedule.isFloating,
      now: now,
      deviceZone: deviceZone,
    ),
  };

  final itemPatches = <String, JsonRow>{};
  for (var i = 0; i < items.length && repeating.isChecklist; i++) {
    final row = items[i];
    final moved = next.items[i].date;
    final patch =
        <String, Object?>{
          'start_local': moved == null ? null : formatWall(moved),
          'is_checked': false,
          'completed_at': null,
        }..removeWhere(
          (column, value) =>
              !row.containsKey(column) && value == null ||
              sameScheduleValue(column, row[column], value),
        );
    if (patch.isNotEmpty) {
      itemPatches[row['id']! as String] = patch;
    }
  }
  return SkipPlan(
    task: {
      for (final entry in after.entries)
        if (!sameScheduleValue(entry.key, task[entry.key], entry.value))
          entry.key: entry.value,
    },
    items: itemPatches,
  );
}
