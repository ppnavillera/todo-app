/// 벽시계 값과 시점 사이의 변환 — 이 모듈이 유일한 변환 자리다 (Q38, 스프린트 2 계약 「날짜·시각 값의 모양」).
///
/// - **벽시계 값**(시간대 없는 `start_local` 같은 값, 00 §2.3) = `DateTime.utc(년,월,일,시,분,초,밀리초)` 로 만든
///   UTC 플래그가 켜진 `DateTime`. 시간대·서머타임의 영향을 받지 않는 달력 값이다.
/// - **시점**(절대 시각) = `DateTime`(UTC 순간) 또는 `tz.TZDateTime`.
///
/// `DateTime(` 로컬 생성자·`toLocal(`·`timeZoneOffset`·`DateTime.parse(` 는 기기 시간대에 기대므로 이 폴더에서 쓰지 않는다
/// (`test/architecture/rules_purity_test.dart`).
library;

import 'package:timezone/timezone.dart' as tz;

const int minutesPerDay = 24 * 60;

/// 시점 [instant] 를 [zone] 의 벽시계 값으로.
DateTime wallOf(DateTime instant, tz.Location zone) {
  final t = tz.TZDateTime.from(instant, zone);
  return DateTime.utc(t.year, t.month, t.day, t.hour, t.minute, t.second, t.millisecond);
}

/// 벽시계 값 [wall] 을 [zone] 의 시점으로. 없는 시각(봄)·두 번 있는 시각(가을)은 timezone 패키지 동작 그대로 (Q38).
DateTime instantOf(DateTime wall, tz.Location zone) {
  return tz.TZDateTime(zone, wall.year, wall.month, wall.day, wall.hour, wall.minute, wall.second, wall.millisecond);
}

/// 그 날 0시(벽시계).
DateTime startOfDay(DateTime wall) => DateTime.utc(wall.year, wall.month, wall.day);

/// 날짜만 달력으로 [days] 일 더한다 (시각 유지, 서머타임과 무관).
DateTime addDays(DateTime wall, int days) =>
    DateTime.utc(wall.year, wall.month, wall.day + days, wall.hour, wall.minute, wall.second, wall.millisecond);

/// 달력으로 [months] 개월 더한다. 일이 그 달에 없으면 그 달 마지막 날로 (3월 31일 + (−1개월) = 2월 28일, spec §5.10.3).
DateTime addMonths(DateTime wall, int months) {
  final index = wall.year * 12 + (wall.month - 1) + months;
  final year = index ~/ 12;
  final month = index % 12 + 1;
  final last = daysInMonth(year, month);
  final day = wall.day > last ? last : wall.day;
  return DateTime.utc(year, month, day, wall.hour, wall.minute, wall.second, wall.millisecond);
}

/// 달력으로 [years] 년 더한다 (2월 29일은 평년이면 28일).
DateTime addYears(DateTime wall, int years) => addMonths(wall, years * 12);

int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

/// 두 벽시계 값의 차이(분). 서머타임과 무관한 달력 차이.
int minutesBetween(DateTime from, DateTime to) => to.difference(from).inMinutes;

/// 날짜(자정 기준) 차이 일수.
int daysBetween(DateTime from, DateTime to) => startOfDay(to).difference(startOfDay(from)).inDays;

/// `2026-10-21T09:00` · `2026-10-21T09:00:30` · `2026-10-21` 을 벽시계 값으로 읽는다 (오프셋 없는 문자열, 손으로 읽음).
DateTime parseWall(String text) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.(\d{1,3}))?)?)?$').firstMatch(text);
  if (m == null) {
    throw FormatException('벽시계 문자열이 아닙니다', text);
  }
  int g(int i) => m.group(i) == null ? 0 : int.parse(m.group(i)!);
  final ms = m.group(7) == null ? 0 : int.parse(m.group(7)!.padRight(3, '0'));
  return DateTime.utc(g(1), g(2), g(3), g(4), g(5), g(6), ms);
}

/// [parseWall] 의 반대. 초가 0이고 밀리초가 0이면 `yyyy-mm-ddThh:mm`.
String formatWall(DateTime wall) {
  String p(int v, [int w = 2]) => v.toString().padLeft(w, '0');
  final date = '${p(wall.year, 4)}-${p(wall.month)}-${p(wall.day)}';
  final time = '${p(wall.hour)}:${p(wall.minute)}';
  if (wall.second == 0 && wall.millisecond == 0) {
    return '${date}T$time';
  }
  return '${date}T$time:${p(wall.second)}${wall.millisecond == 0 ? '' : '.${p(wall.millisecond, 3)}'}';
}

/// `yyyymmdd` 정수(공휴일 표 형식)로.
int ymdOf(DateTime wall) => wall.year * 10000 + wall.month * 100 + wall.day;

/// 요일: 월요일 1 … 일요일 7 (`DateTime.weekday` 와 같음).
int weekdayOf(DateTime wall) => wall.weekday;
