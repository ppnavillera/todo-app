/// 스마트 시간 — spec.md §5.6 [확인].
///
/// 모두 앱 시간대의 오늘 0시에 설정 시각의 시·분을 더한 시간 지정 일정이다. 설정 시각 = 사용자가 바꾼 값, 없으면
/// 기본값 09:00 / 13:00 / 17:00 / 20:00 [확인: 보조 도구(dexdump)] — 「없으면 기본값」으로 동작하는 것은 [추정]
/// (`smartTimeUseDefaultWhenUnset`).
library;

import '../../clock/time_zones.dart';
import '../policies/policies.dart';
import '../time/wall_clock.dart';

enum SmartTime { todayMorning, todayAfternoon, todayEvening, todayNight, tomorrowMorning }

/// 스마트 시간 설정 시각(분 단위, 0시부터). null 이면 설정이 없는 것.
class SmartTimeSettings {
  const SmartTimeSettings({this.morning, this.afternoon, this.evening, this.night});

  final int? morning;
  final int? afternoon;
  final int? evening;
  final int? night;
}

// §5.6 [확인: 보조 도구(dexdump)] 기본 설정 시각 — 09:00 / 13:00 / 17:00 / 20:00 (분 단위).
const int defaultMorningMinute = 9 * 60;
const int defaultAfternoonMinute = 13 * 60;
const int defaultEveningMinute = 17 * 60;
const int defaultNightMinute = 20 * 60;

// §5.6 [확인] 「스마트 시간」을 고르는 경계: 9시 전 / 13시 전 / 17시 전 / 20시 전 (고정, 설정 시각을 바꿔도 움직이지 않는다).
const int _boundaryMorning = 9 * 60;
const int _boundaryAfternoon = 13 * 60;
const int _boundaryEvening = 17 * 60;
const int _boundaryNight = 20 * 60;

/// 스마트 시간 [value] 의 시작 시각. 설정 시각이 없고 「없으면 기본값」 정책이 꺼져 있으면 null.
DateTime? smartTimeStart(
  SmartTime value, {
  required DateTime now,
  required TimeZones zones,
  SmartTimeSettings settings = const SmartTimeSettings(),
  bool useDefaultWhenUnset = smartTimeUseDefaultWhenUnset,
}) {
  final today = startOfDay(wallOf(now, zones.appZone));
  int? minute;
  var day = today;
  switch (value) {
    case SmartTime.todayMorning:
      minute = settings.morning ?? (useDefaultWhenUnset ? defaultMorningMinute : null);
    case SmartTime.todayAfternoon:
      minute = settings.afternoon ?? (useDefaultWhenUnset ? defaultAfternoonMinute : null);
    case SmartTime.todayEvening:
      minute = settings.evening ?? (useDefaultWhenUnset ? defaultEveningMinute : null);
    case SmartTime.todayNight:
      minute = settings.night ?? (useDefaultWhenUnset ? defaultNightMinute : null);
    case SmartTime.tomorrowMorning:
      minute = settings.morning ?? (useDefaultWhenUnset ? defaultMorningMinute : null);
      day = addDays(today, 1);
  }
  if (minute == null) {
    return null;
  }
  return DateTime.utc(day.year, day.month, day.day, minute ~/ 60, minute % 60);
}

/// 「스마트 시간」 칸: 지금 시각(앱 시간대)으로 고른다 — 9시 전 → 오늘 아침, 13시 전 → 오늘 오후, 17시 전 → 오늘 저녁,
/// 20시 전 → 오늘 밤, 그 뒤 → 내일 아침.
SmartTime pickSmartTime({required DateTime now, required TimeZones zones}) {
  final wall = wallOf(now, zones.appZone);
  final minute = wall.hour * 60 + wall.minute;
  if (minute < _boundaryMorning) return SmartTime.todayMorning;
  if (minute < _boundaryAfternoon) return SmartTime.todayAfternoon;
  if (minute < _boundaryEvening) return SmartTime.todayEvening;
  if (minute < _boundaryNight) return SmartTime.todayNight;
  return SmartTime.tomorrowMorning;
}
