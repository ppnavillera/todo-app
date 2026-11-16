/// 공휴일·공식 근무일 판정 — spec.md §5.9.1 (한국 공휴일 표를 앱에 내장, 새로 정함, Q37).
///
/// 표에 든 날은 공휴일, 공식 근무일은 공휴일이 아닌 평일 [추정] (`officialWorkdayIsWeekdayOutsideHolidayTable`).
/// 표에 없는 해의 날은 공휴일 없음(평일은 공식 근무일)으로 본다 (Q37).
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'holidays_kr.g.dart';

final Set<int> _holidaySet = holidaysKrYmd.toSet();

bool isHoliday(DateTime wall) => _holidaySet.contains(ymdOf(wall));

bool isWeekend(DateTime wall) => wall.weekday == DateTime.saturday || wall.weekday == DateTime.sunday;

/// 공식 근무일: 공휴일 표에 없는 평일 (정책이 꺼져 있으면 공휴일 표를 보지 않고 평일이면 근무일).
bool isOfficialWorkday(DateTime wall, {bool excludeHolidays = officialWorkdayIsWeekdayOutsideHolidayTable}) {
  if (isWeekend(wall)) {
    return false;
  }
  return !(excludeHolidays && isHoliday(wall));
}

/// 그달의 첫 근무일 (`TT_WORKDAY=1`) [추정].
DateTime firstWorkdayOfMonth(int year, int month) {
  var d = DateTime.utc(year, month, 1);
  while (!isOfficialWorkday(d)) {
    d = addDays(d, 1);
  }
  return d;
}

/// 그달의 마지막 근무일 (`TT_WORKDAY=-1`) [추정].
DateTime lastWorkdayOfMonth(int year, int month) {
  var d = DateTime.utc(year, month, daysInMonth(year, month));
  while (!isOfficialWorkday(d)) {
    d = addDays(d, -1);
  }
  return d;
}
