/// 날짜 빠른 지정 — spec.md §5.6 [확인]. B-flutter.md §2.
///
/// 날짜·시각은 벽시계 값(UTC 플래그 `DateTime`, `time/wall_clock.dart`)이다. 「지금」은 시점으로 받아 주입한 시간대로 벽시계로 바꾼다.
/// - 오늘·내일: **앱 시간대**의 오늘 00:00 기준.
/// - 토요일·일요일·다음 월요일: **기기 시간대**의 오늘 00:00, 주의 첫 요일을 「주 시작 요일」 설정으로 둔 달력 (Q39).
library;

import '../../clock/time_zones.dart';
import '../policies/policies.dart';
import '../time/wall_clock.dart';

export 'postpone_label.dart';
export 'smart_time.dart';

enum QuickDateValue { today, tomorrow, saturday, sunday, nextMonday }

/// 할 일의 날짜 상태 (00 §2.3 `start_local`·`due_local`·`is_all_day` 의 뜻).
class DateSpec {
  const DateSpec({this.start, this.due, this.isAllDay = false});

  final DateTime? start;
  final DateTime? due;
  final bool isAllDay;

  @override
  bool operator ==(Object other) =>
      other is DateSpec && other.start == start && other.due == due && other.isAllDay == isAllDay;

  @override
  int get hashCode => Object.hash(start, due, isAllDay);

  @override
  String toString() => 'DateSpec(${start == null ? null : formatWall(start!)}, '
      '${due == null ? null : formatWall(due!)}, allDay: $isAllDay)';
}

/// [date] 가 속한 주의 [target] 요일 (`DateTime.weekday` 값). 주의 첫 요일은 [weekStart].
DateTime weekdayOfWeek(DateTime date, WeekStartDay weekStart, int target) {
  final sinceStart = (date.weekday - weekStart.weekday + 7) % 7;
  final firstDay = addDays(startOfDay(date), -sinceStart);
  return addDays(firstDay, (target - weekStart.weekday + 7) % 7);
}

/// 빠른 지정 값의 날짜(그 날 0시). 인자를 안 주면 주 시작 요일·지난 요일 보정은 policies 의 기본값을 쓴다.
DateTime quickDate(
  QuickDateValue value, {
  required DateTime now,
  required TimeZones zones,
  WeekStartDay weekStart = defaultWeekStartDay,
  bool adjustPastWeekday = pastWeekdayAdjust,
}) {
  final appToday = startOfDay(wallOf(now, zones.appZone));
  final deviceToday = startOfDay(wallOf(now, zones.deviceZone));
  switch (value) {
    case QuickDateValue.today:
      return appToday;
    case QuickDateValue.tomorrow:
      return addDays(appToday, 1);
    case QuickDateValue.saturday:
    case QuickDateValue.sunday:
      final target = value == QuickDateValue.saturday ? DateTime.saturday : DateTime.sunday;
      var result = weekdayOfWeek(deviceToday, weekStart, target);
      if (adjustPastWeekday && result.isBefore(deviceToday)) {
        result = addDays(result, 7);
      }
      return result;
    case QuickDateValue.nextMonday:
      // 오늘 + 7일이 속한 주의 월요일.
      return weekdayOfWeek(addDays(deviceToday, 7), weekStart, DateTime.monday);
  }
}

/// 새 날짜 [date](그 날 0시)를 적용한다 — 시각 유지 규칙 (모든 날짜 값 공통).
///
/// 지금 값이 종일이 아니고 시작 시각이 있으면 새 날짜에 기존 시·분을 붙여 시간 지정으로 둔다. 그 밖에는 새 날짜 0시 종일.
/// 시작과 마감이 둘 다 있으면 길이를 유지하고(종일 → 시간 지정은 1일 뺌), 없으면 마감은 비운다.
DateSpec applyDate(DateSpec current, DateTime date) {
  final start = current.start;
  final timed = !current.isAllDay && start != null;
  final newStart = timed ? DateTime.utc(date.year, date.month, date.day, start.hour, start.minute) : startOfDay(date);
  return _withStart(current, newStart, newAllDay: !timed);
}

/// 시작을 [newStart] 로 바꾸고 길이를 유지한다. 종일 → 시간 지정이면 길이에서 1일을 뺀다.
/// (시간 지정 → 종일은 길이를 쓰지 않는다: [applyNoTime].)
DateSpec _withStart(DateSpec current, DateTime newStart, {required bool newAllDay}) {
  final start = current.start;
  final due = current.due;
  if (start == null || due == null) {
    return DateSpec(start: newStart, isAllDay: newAllDay);
  }
  var length = due.difference(start);
  if (current.isAllDay && !newAllDay) {
    length -= const Duration(days: 1);
  }
  return DateSpec(start: newStart, due: newStart.add(length), isAllDay: newAllDay);
}

/// 날짜 지우기: 날짜를 지운다.
DateSpec clearDate(DateSpec current) => const DateSpec();

/// 시각 값(시각 칸 `HH:MM`, 분 단위): 시작 날짜(없으면 앱 시간대 오늘)에 시·분을 붙인 시간 지정 일정. 길이는 유지.
DateSpec applyTimeOfDay(DateSpec current, int minuteOfDay, {required DateTime now, required TimeZones zones}) {
  final base = current.start ?? startOfDay(wallOf(now, zones.appZone));
  final newStart = DateTime.utc(base.year, base.month, base.day, minuteOfDay ~/ 60, minuteOfDay % 60);
  return _withStart(current, newStart, newAllDay: false);
}

/// 「시각 없음」·「시간 지우기」: 같은 날 0시의 종일 일정 (시작이 없으면 앱 시간대 오늘).
///
/// 시간 지정에 마감이 있었으면 **걸친 날**이 남는다 (§5.6, 2026-12-26 사람 승인): 마지막 날은 (마감 − 1ms)의 날짜이고,
/// 시작 날과 같거나 앞서면 마감이 없고(하루짜리, §4.5), 아니면 마감은 마지막 날 다음 날 00:00 이다.
DateSpec applyNoTime(DateSpec current, {required DateTime now, required TimeZones zones}) {
  final first = startOfDay(current.start ?? wallOf(now, zones.appZone));
  if (current.isAllDay) {
    return _withStart(current, first, newAllDay: true);
  }
  final due = current.due;
  if (current.start == null || due == null) {
    return DateSpec(start: first, isAllDay: true);
  }
  final last = startOfDay(due.subtract(const Duration(milliseconds: 1)));
  return DateSpec(start: first, due: last.isAfter(first) ? addDays(last, 1) : null, isAllDay: true);
}

/// 스마트 시간 결과: [day](그 날 0시)에 [minuteOfDay] 를 더한 시간 지정 일정. 길이를 유지한다 (종일 → 시간 지정은 1일 뺌).
DateSpec applyDayAt(DateSpec current, DateTime day, int minuteOfDay) {
  final newStart = DateTime.utc(day.year, day.month, day.day, minuteOfDay ~/ 60, minuteOfDay % 60);
  return _withStart(current, newStart, newAllDay: false);
}

/// 상대 시간 `+10M` 같은 값: 시간 지정 시작이 있을 때 시작을 분만큼 옮기고 길이를 유지한다.
/// 날짜가 없거나 종일이면 규칙이 정하지 않은 입력이라 바꾸지 않는다 (Q47).
DateSpec applyRelative(DateSpec current, int minutes) {
  final start = current.start;
  if (start == null || current.isAllDay) {
    return current;
  }
  final newStart = start.add(Duration(minutes: minutes));
  return _withStart(current, newStart, newAllDay: false);
}

// ── 대화상자 칸 구성 ───────────────────────────────────────────────────

/// 칸의 종류 6가지 (spec §5.6 구성).
enum QuickCellKind { none, date, time, relative, smartTime, repeat }

class QuickCell {
  const QuickCell(this.kind, this.value, {this.disabled = false});

  final QuickCellKind kind;
  final String value;
  final bool disabled;

  @override
  bool operator ==(Object other) =>
      other is QuickCell && other.kind == kind && other.value == value && other.disabled == disabled;

  @override
  int get hashCode => Object.hash(kind, value, disabled);
}

/// 기본 9칸: 오늘, 내일, 다음 월요일, 다른 날짜 고르기, 반복 건너뛰기, 날짜 지우기, 빈 칸 3개.
const List<QuickCell> basicCells = [
  QuickCell(QuickCellKind.date, 'today'),
  QuickCell(QuickCellKind.date, 'tomorrow'),
  QuickCell(QuickCellKind.date, 'nextMonday'),
  QuickCell(QuickCellKind.date, 'pick'),
  QuickCell(QuickCellKind.repeat, 'skip'),
  QuickCell(QuickCellKind.date, 'clear'),
  QuickCell(QuickCellKind.none, ''),
  QuickCell(QuickCellKind.none, ''),
  QuickCell(QuickCellKind.none, ''),
];

/// 고급 12칸: 시각(없음·09:00·오후 기본·저녁 기본) 4 + 뒤로 미루기(+10·+60·+180·+1440분) 4 + 앞당기기(−10·−60·−180·−1440분) 4.
const List<QuickCell> advancedCells = [
  QuickCell(QuickCellKind.time, 'none'),
  QuickCell(QuickCellKind.time, 'morning'),
  QuickCell(QuickCellKind.time, 'afternoon'),
  QuickCell(QuickCellKind.time, 'evening'),
  QuickCell(QuickCellKind.relative, '+10M'),
  QuickCell(QuickCellKind.relative, '+60M'),
  QuickCell(QuickCellKind.relative, '+180M'),
  QuickCell(QuickCellKind.relative, '+1440M'),
  QuickCell(QuickCellKind.relative, '-10M'),
  QuickCell(QuickCellKind.relative, '-60M'),
  QuickCell(QuickCellKind.relative, '-180M'),
  QuickCell(QuickCellKind.relative, '-1440M'),
];

/// 고급 칸을 눌렀을 때의 계산: 정책 [quickDateAdvancedSameAsBasic](기본 true) 이면 기본 모드 규칙과 같다
/// (시각·상대 시간 모두 위 시각 유지 규칙을 거친다). false 일 때의 계산은 명세에 없다 (정책 갈래).
bool get advancedCellsFollowBasicRules => quickDateAdvancedSameAsBasic;
