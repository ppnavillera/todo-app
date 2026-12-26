/// 행 날짜 — 목록 행 오른쪽에 보이는 날짜와 그것을 따르는 정렬·그룹 값 (spec §5.11.2 내일 [확인], §5.11.9, Q95 (1), 4A-2 계약 K2 (a)·H-a).
///
/// 정렬 「날짜」·그룹 「날짜」·행 글자가 모두 이 파일의 같은 함수를 쓴다 (다음 7일의 날짜 묶음만 `group_sections.dart` 의 H-d 규칙이 따로 정한다).
/// 날짜·시각은 벽시계 값(UTC 플래그 `DateTime`, `core/rules/time/wall_clock.dart`)이다. 「오늘」은 호출하는 쪽이 앱 시간대로 구해 넘긴다.
library;

import '../policies/policies.dart';
import '../quick_date/quick_date.dart' show weekdayOfWeek;
import '../time/wall_clock.dart';

/// §5.11.2 내일 목록의 행 날짜 규칙에 쓰는 보기 종류.
enum RowDateView {
  /// 오늘·전체·일반 목록·태그·폴더·다음 7일 보기: 할 일 자신의 날짜.
  general,

  /// 내일 목록: 모든 행이 목록의 날, 곧 내일이다.
  tomorrow,

  /// 다음 7일 목록: 행 날짜는 그 행이 놓이는 날짜 머리글의 날이다 (「기한 초과」 줄만 자기 날짜, N2, [weekRowDateFollowsHeader]).
  week,
}

/// 행 오른쪽 글자에 쓰는, 화면 쪽(`screen_strings.dart`)에 있는 캡처 근거 문구 [확인: 원본 화면] (`04-today`·`05-next7`).
class RowDateTexts {
  const RowDateTexts({
    required this.today,
    required this.tomorrow,
    required this.other,
    this.time,
  });

  /// 「오늘」·「내일」.
  final String today;
  final String tomorrow;

  /// 그 밖의 날: 「12월 12일」 꼴. 연도는 붙이지 않는다.
  final String Function(int month, int day) other;

  /// 오늘의 시각 있는 할 일이 「오늘」 대신 보이는 시각(「오후 4:00」, §5.11.2). null 이면 시각을 보이지 않는다.
  final String Function(DateTime wall)? time;
}

/// 할 일의 행 날짜(그 날 0시). 날짜가 없으면 null.
///
/// 마감이 있으면 마감, 없으면 시작 [추정, [rowDateUsesDueElseStart]]. 종일 기간 할 일은 마감이 마지막 날 다음 날 0시(배타적)이므로
/// **마감 − 1ms 의 날짜**(마지막 날)다 (spec §5.12 「끝 = 마감 − 1ms」). 시간 있는 할 일은 마감의 날짜다.
/// 마감이 시작보다 앞서는 입력(하루 종일인데 마감 = 시작 0시)은 시작 날짜로 본다.
DateTime? rowDateOf({
  DateTime? start,
  DateTime? due,
  required bool isAllDay,
  bool usesDueElseStart = rowDateUsesDueElseStart,
}) {
  final startDay = start == null ? null : startOfDay(start);
  if (!usesDueElseStart || due == null) {
    return startDay;
  }
  final last = isAllDay ? due.subtract(const Duration(milliseconds: 1)) : due;
  final lastDay = startOfDay(last);
  if (startDay != null && lastDay.isBefore(startDay)) {
    return startDay;
  }
  return lastDay;
}

/// [rowDateOf] 가 고른 날의 시각: 그 날을 정한 값(마감, 없으면 시작)의 시각이다. 하루 종일이거나 날짜가 없으면 null.
/// 시작·마감이 모두 있는 할 일에서 어느 시각을 보일지는 명세에 없다 — 행 날짜를 정한 값을 따른다.
DateTime? rowTimeOf({DateTime? start, DateTime? due, required bool isAllDay}) {
  final day = rowDateOf(start: start, due: due, isAllDay: isAllDay);
  if (day == null || isAllDay) {
    return null;
  }
  return due != null && startOfDay(due) == day ? due : start;
}

/// 상세 날짜 줄이 시작과 끝을 함께 보일 범위 (§5.11.2 [추정]). 끝이 시작과 같게 보이면 null.
/// 종일은 날(마지막 날은 [rowDateOf]), 시각이 있으면 시각까지 견준다.
({DateTime start, DateTime end})? rowRangeOf({
  DateTime? start,
  DateTime? due,
  required bool isAllDay,
}) {
  if (start == null || due == null) {
    return null;
  }
  final from = isAllDay ? startOfDay(start) : start;
  final to = isAllDay
      ? rowDateOf(start: start, due: due, isAllDay: true)!
      : due;
  return to.isAfter(from) ? (start: from, end: to) : null;
}

/// [day] 가 [today] 의 다음 주인가 (상세 날짜 줄의 「다음 {요일}」, §5.11.2).
bool isNextWeek(
  DateTime day, {
  required DateTime today,
  WeekStartDay weekStart = defaultWeekStartDay,
  bool calendarWeek = detailNextWeekIsCalendarWeek,
}) {
  final base = startOfDay(today);
  final first = calendarWeek
      ? weekdayOfWeek(addDays(base, 7), weekStart, weekStart.weekday)
      : addDays(base, 7);
  final target = startOfDay(day);
  return !target.isBefore(first) && target.isBefore(addDays(first, 7));
}

/// 정렬·그룹 「날짜」가 쓰는 날(day) 단위 값. 내일 목록은 모든 행이 같은 값(내일)이다 (H-a). 날짜가 없으면 null (맨 뒤, 방향 무관).
///
/// 같은 날 두 할 일은 값이 같아 사용자 지정 순서로 갈린다 (§5.11.9 [확인] 「같으면 사용자 지정 순서」).
/// [sortDateFollowsRowDate] 가 false 면 마감 시각을 그대로 쓴다 (4A-1 이전 동작).
DateTime? dateSortValue({
  DateTime? start,
  DateTime? due,
  required bool isAllDay,
  required DateTime today,
  RowDateView view = RowDateView.general,
  bool followsRowDate = sortDateFollowsRowDate,
}) {
  if (!followsRowDate) {
    return due;
  }
  final own = rowDateOf(start: start, due: due, isAllDay: isAllDay);
  if (own == null) {
    return null;
  }
  if (view == RowDateView.week && weekRowDateFollowsHeader) {
    return weekRowDayOf(start: start, own: own, today: today);
  }
  return view == RowDateView.tomorrow ? addDays(startOfDay(today), 1) : own;
}

/// 다음 7일에서 날짜 머리글이 묶는 날 (H-d): 이미 시작했고 아직 안 끝난 할 일은 오늘, 시작이 오늘 이후면 시작 날짜. 시작이 없으면 [rowDate].
/// 지난 미완료를 한데 모으지 않는 갈래([spanningAtToday] 와 별개로 `weekOverdueGroupedTogether` false)면 행 날짜가 오늘보다 앞이어도 그 날짜 그대로다.
/// `group_sections.dart` 의 머리글과 이 파일의 행 날짜가 같은 함수를 쓴다.
DateTime weekGroupDay({
  DateTime? start,
  required DateTime rowDate,
  required DateTime today,
  bool spanningAtToday = weekSpanningGroupDay,
}) {
  final startDay = start == null ? null : startOfDay(start);
  if (!spanningAtToday || startDay == null) {
    return rowDate;
  }
  return startDay.isBefore(today) && !rowDate.isBefore(today)
      ? today
      : startDay;
}

/// 다음 7일의 행 날짜 (N2): 지난 미완료(「기한 초과」, [own] 이 오늘보다 앞)는 자기 날짜, 그 밖은 놓이는 날짜 머리글의 날.
DateTime weekRowDayOf({
  DateTime? start,
  required DateTime own,
  required DateTime today,
  bool overdueTogether = weekOverdueGroupedTogether,
  bool spanningAtToday = weekSpanningGroupDay,
}) {
  final base = startOfDay(today);
  if (overdueTogether && own.isBefore(base)) {
    return own;
  }
  return weekGroupDay(
    start: start,
    rowDate: own,
    today: base,
    spanningAtToday: spanningAtToday,
  );
}

/// 행 오른쪽 글자: 오늘 「오늘」, 내일 「내일」, 그 밖 `M월 d일`. 내일 목록은 모든 행이 「내일」. 날짜가 없으면 null (글자 없음).
/// 글자 자체는 [texts] 로 받는다 (화면 글자는 `screen_strings.dart` 한 곳).
String? taskDateLabel({
  DateTime? start,
  DateTime? due,
  required bool isAllDay,
  required DateTime today,
  required RowDateTexts texts,
  RowDateView view = RowDateView.general,
}) {
  final day = dateSortValue(
    start: start,
    due: due,
    isAllDay: isAllDay,
    today: today,
    view: view,
    followsRowDate: true,
  );
  if (day == null) {
    return null;
  }
  final time = texts.time;
  if (time != null && day == startOfDay(today)) {
    final own = rowDateOf(start: start, due: due, isAllDay: isAllDay);
    final wall = own == day
        ? rowTimeOf(start: start, due: due, isAllDay: isAllDay)
        : null;
    if (wall != null) {
      return time(wall);
    }
  }
  return dayLabelOf(day, today: today, texts: texts);
}

/// 그 날이 오늘 또는 내일인가.
bool isTodayOrTomorrow(DateTime day, {required DateTime today}) {
  final base = startOfDay(today);
  return day == base || day == addDays(base, 1);
}

/// 날(day) 하나의 글자: 오늘 「오늘」, 내일 「내일」, 그 밖 `M월 d일`. 행 글자와 「다음 7일」에서 머리글을 따라가는 행 글자가 같이 쓴다.
String dayLabelOf(
  DateTime day, {
  required DateTime today,
  required RowDateTexts texts,
}) {
  final base = startOfDay(today);
  if (day == base) {
    return texts.today;
  }
  if (day == addDays(base, 1)) {
    return texts.tomorrow;
  }
  return texts.other(day.month, day.day);
}
