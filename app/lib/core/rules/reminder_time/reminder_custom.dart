/// 사용자 정의 알림 바퀴의 값 ↔ 알림 표현 — spec.md §5.10.1·§5.10.2 [확인: 원본 화면].
///
/// 시간 지정은 일·시·분 앞, 종일은 「n일(주) 전 + 시각」이다. 0인 단위는 넣지 않는다.
library;

import 'trigger.dart';

const int _minutesPerDay = 24 * 60;

/// 시간 지정 일정: [days]·[hours]·[minutes] 앞. 셋 다 0이면 정시.
ReminderTrigger timedCustomTrigger({
  int days = 0,
  int hours = 0,
  int minutes = 0,
  bool relatedEnd = false,
}) {
  if (days == 0 && hours == 0 && minutes == 0) {
    return ReminderTrigger(seconds: 0, relatedEnd: relatedEnd);
  }
  return ReminderTrigger(
    before: true,
    days: days == 0 ? null : days,
    hours: hours == 0 ? null : hours,
    minutes: minutes == 0 ? null : minutes,
    relatedEnd: relatedEnd,
  );
}

/// 종일 일정: 시작 날 00:00 에서 [daysBefore] 일 전의 [minuteOfDay] 시각 (§5.10.2 「n일 전 오전 9시」 산술).
/// 예: 1일 전 09:30 → `-PT14H30M`, 당일 10:30 → `PT10H30M`.
ReminderTrigger allDayCustomTrigger({
  required int daysBefore,
  required int minuteOfDay,
}) {
  final offset = minuteOfDay - daysBefore * _minutesPerDay;
  if (offset == 0) {
    return ReminderTrigger.onTime;
  }
  final total = offset.abs();
  final days = total ~/ _minutesPerDay;
  final hours = total % _minutesPerDay ~/ 60;
  final minutes = total % 60;
  return ReminderTrigger(
    before: offset < 0,
    days: days == 0 ? null : days,
    hours: hours == 0 ? null : hours,
    minutes: minutes == 0 ? null : minutes,
  );
}

/// [allDayCustomTrigger] 의 반대. 년·월·초가 있거나 끝 기준이거나, 시작 날보다 뒤의 날이면 「n일 전 + 시각」이 아니라 null.
({int daysBefore, int minuteOfDay})? allDayParts(ReminderTrigger trigger) {
  if (trigger.relatedEnd ||
      (trigger.years ?? 0) != 0 ||
      (trigger.months ?? 0) != 0 ||
      (trigger.seconds ?? 0) != 0) {
    return null;
  }
  final sign = trigger.before ? -1 : 1;
  final offset =
      sign *
      (((trigger.weeks ?? 0) * 7 + (trigger.days ?? 0)) * _minutesPerDay +
          (trigger.hours ?? 0) * 60 +
          (trigger.minutes ?? 0));
  final minuteOfDay = offset % _minutesPerDay;
  final daysBefore = (minuteOfDay - offset) ~/ _minutesPerDay;
  return daysBefore < 0
      ? null
      : (daysBefore: daysBefore, minuteOfDay: minuteOfDay);
}
