/// `tasks` 의 일정 열 ↔ 규칙 모듈의 값 (00 §2.3, spec §4.5·§5.9.5). 행과 규칙 값 사이의 변환은 이 파일 한 곳이다.
///
/// - 시작·마감은 시간대 없는 벽시계 문자열(`start_local`·`due_local`)이고 규칙에는 UTC 플래그 `DateTime` 으로 넘긴다.
/// - `repeat_basis` 는 서버에 API 이름(`due`/`completion`/`dates`/`preset`)으로 두고, 규칙 모듈은 저장 값(`"0"`/`"1"`/`"2"`)을 쓴다.
/// - 읽고 쓰기만 한다. 서버에 보내기·병합은 동기화 층의 일이다.
library;

import '../../core/rules/quick_date/quick_date.dart';
import '../../core/rules/recurrence/repeat_basis.dart';
import '../../core/rules/recurrence/repeat_rule.dart';
import '../../core/rules/recurrence/repeat_task.dart';
import '../../core/rules/time/wall_clock.dart';
import '../remote/remote.dart';

/// API 이름 → 규칙 모듈의 저장 값. 비었거나 모르는 이름이면 null.
String? storedBasisOf(String? apiBasis) =>
    RepeatBasis.values.asNameMap()[apiBasis]?.stored;

/// 저장 값 → API 이름. 값이 없으면 null 을 그대로 둔다 (`basisFromStored` 는 null 을 `due` 로 보지만, 프리셋 목록의 체크는 null 을 `"2"` 로 본다, §5.9.3).
/// 규칙이 날짜 목록 모드면 `dates`.
String? apiBasisOf(String? storedBasis, String? ruleText) => storedBasis == null
    ? null
    : basisFromStored(storedBasis, RepeatRule.tryParse(ruleText)).name;

/// 벽시계 문자열을 값으로. 문자열이 아니거나 읽을 수 없으면 null.
DateTime? wallFromColumn(Object? value) {
  if (value is! String) {
    return null;
  }
  try {
    return parseWall(value);
  } on FormatException {
    return null;
  }
}

/// `ex_dates`(`date[]`) → 벽시계 날짜 목록. 읽을 수 없는 값은 뺀다.
List<DateTime> exDatesFromColumn(Object? value) => [
  if (value is List)
    for (final item in value) ?wallFromColumn(item),
];

/// 벽시계 날짜 → `yyyy-mm-dd`.
String dateColumnOf(DateTime wall) => formatWall(wall).substring(0, 10);

/// `tasks` 의 일정 열 묶음 (00 §8.3 「일정 열은 한 묶음」의 열).
class ScheduleColumns {
  const ScheduleColumns({
    this.date = const DateSpec(),
    this.timeZone,
    this.isFloating = false,
    this.repeatRule,
    this.repeatBasis,
    this.repeatFirstDate,
    this.exDates = const [],
    this.nextOccurrenceAt,
    this.unreadable = false,
  });

  factory ScheduleColumns.fromRow(JsonRow row) => ScheduleColumns(
    date: DateSpec(
      start: wallFromColumn(row['start_local']),
      due: wallFromColumn(row['due_local']),
      isAllDay: row['is_all_day'] == true,
    ),
    timeZone: row['time_zone'] as String?,
    isFloating: row['is_floating'] == true,
    repeatRule: row['repeat_rule'] as String?,
    repeatBasis: row['repeat_basis'] as String?,
    repeatFirstDate: wallFromColumn(row['repeat_first_date']),
    exDates: exDatesFromColumn(row['ex_dates']),
    nextOccurrenceAt: row['next_occurrence_at'] as String?,
    unreadable: _hasUnreadableDate(row),
  );

  final DateSpec date;
  final String? timeZone;
  final bool isFloating;
  final String? repeatRule;

  /// API 이름 (열에 든 그대로).
  final String? repeatBasis;
  final DateTime? repeatFirstDate;
  final List<DateTime> exDates;

  /// `timestamptz` 문자열 그대로.
  final String? nextOccurrenceAt;

  /// 값이 있는데 읽지 못한 날짜가 있다 (값 없음과 다르다). 이런 행은 [toRow] 로 다시 쓰지 않는다.
  final bool unreadable;

  /// 규칙 모듈이 쓰는 저장 값.
  String? get storedBasis => storedBasisOf(repeatBasis);

  /// 열 이름 → 값. 일정 열 전부를 넣는다(빈 값은 null, 빈 제외 날짜는 빈 목록).
  /// [unreadable] 이면 [StateError]: 읽지 못한 값이 null 로 나가 서버의 날짜를 지우지 않게 한다. 부르는 쪽이 먼저 본다.
  JsonRow toRow() => unreadable
      ? throw StateError('읽지 못한 날짜가 있는 행은 다시 쓰지 않는다')
      : {
    'start_local': date.start == null ? null : formatWall(date.start!),
    'due_local': date.due == null ? null : formatWall(date.due!),
    'is_all_day': date.isAllDay,
    'time_zone': timeZone,
    'is_floating': isFloating,
    'repeat_rule': repeatRule,
    'repeat_basis': repeatBasis,
    'repeat_first_date': repeatFirstDate == null
        ? null
        : formatWall(repeatFirstDate!),
    'ex_dates': [for (final d in exDates) dateColumnOf(d)],
    'next_occurrence_at': nextOccurrenceAt,
  };

  /// 날짜가 있는데 `time_zone` 이 없으면 앱 시간대를 채운다. 이미 있으면 그대로 둔다 (00 §8.4).
  /// 앱 시간대의 이름을 모르면([appZoneName] 이 null) 채우지 않는다.
  ScheduleColumns withTimeZoneIfMissing(String? appZoneName) =>
      appZoneName == null ||
          date.start == null ||
          (timeZone?.isNotEmpty ?? false)
      ? this
      : ScheduleColumns(
          date: date,
          timeZone: appZoneName,
          isFloating: isFloating,
          repeatRule: repeatRule,
          repeatBasis: repeatBasis,
          repeatFirstDate: repeatFirstDate,
          exDates: exDates,
          nextOccurrenceAt: nextOccurrenceAt,
          unreadable: unreadable,
        );
}

bool _hasUnreadableDate(JsonRow row) {
  bool bad(Object? value) => value != null && wallFromColumn(value) == null;
  final exDates = row['ex_dates'];
  return bad(row['start_local']) ||
      bad(row['due_local']) ||
      bad(row['repeat_first_date']) ||
      (exDates != null && (exDates is! List || exDates.any(bad)));
}

/// `checklist_items` 행 → 규칙 모듈의 항목.
/// 날짜가 있는데 읽지 못하면 [StateError]: 「날짜 없음」으로 계산한 결과가 서버의 날짜를 지우지 않게 한다.
ChecklistItem checklistItemFromRow(JsonRow row) {
  final date = wallFromColumn(row['start_local']);
  if (date == null && row['start_local'] != null) {
    throw StateError('읽지 못한 날짜가 있는 항목');
  }
  return ChecklistItem(
    id: row['id']! as String,
    date: date,
    checked: row['is_checked'] == true,
  );
}

/// 열의 `status` → 규칙 모듈의 수 (0 미완료, 2 완료, −1 포기, spec §4.5).
int statusNumberOf(Object? status) => switch (status) {
  'completed' => 2,
  'abandoned' => -1,
  _ => 0,
};

/// `tasks` 행(과 그 할 일의 살아 있는 체크리스트 항목 행)을 반복 규칙이 읽는 값으로.
/// 알림 시각류(`repeatReminderAt`·`remindAt`·`snoozedAt`)와 집중 수치는 `tasks` 열에 없어 비운다.
/// 읽지 못한 날짜가 있으면([ScheduleColumns.unreadable]) [StateError]. 부르는 쪽이 먼저 본다.
RepeatTask repeatTaskFromRow(JsonRow row, {List<JsonRow> items = const []}) {
  final schedule = ScheduleColumns.fromRow(row);
  if (schedule.unreadable) {
    throw StateError('읽지 못한 날짜가 있는 행');
  }
  final reminders = row['reminders'];
  return RepeatTask(
    id: row['id']! as String,
    parentId: row['parent_id'] as String?,
    start: schedule.date.start,
    due: schedule.date.due,
    isAllDay: schedule.date.isAllDay,
    rule: schedule.repeatRule,
    basis: schedule.storedBasis,
    exDates: schedule.exDates,
    reminders: [if (reminders is List) ...reminders.whereType<String>()],
    status: statusNumberOf(row['status']),
    progress: (row['progress'] as num?)?.toInt() ?? 0,
    repeatFirstDate: schedule.repeatFirstDate,
    repeatId: row['repeat_origin_id'] as String?,
    isChecklist: row['kind'] == 'checklist',
    items: [for (final item in items) checklistItemFromRow(item)],
  );
}
