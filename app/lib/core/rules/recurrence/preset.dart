/// 반복 프리셋 — spec.md §5.9.3 [확인].
library;

import '../policies/policies.dart';
import 'repeat_rule.dart';

enum Preset {
  none,
  daily,
  weekly,
  monthly,
  yearly,
  weekdays,
  officialWorkday,
  weekend,
  officialHoliday,
  custom,
}

/// 프리셋에서 고른 반복의 저장 기준 (§5.9.5).
const String presetBasis = '2';

const List<String> _weekdayCodes = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

/// 요일 코드 (`DateTime.weekday` 1~7 → MO..SU).
String weekdayCode(int weekday) => _weekdayCodes[weekday - 1];

/// 프리셋 목록 순서 [확인]: 반복 안 함 → 매일 → 매주 → 매월 → 매년 → [주중 묶음: 매주 평일, 공식 근무일] →
/// [휴일 묶음: 매주 주말, 공식 휴일] → 사용자 설정. 다른 달력·망각 곡선은 범위 밖이라 넣지 않는다.
///
/// - [simpleList] (「단순 목록」 설정): 주중·휴일 묶음이 숨는다.
/// - [web]: 웹 버전은 매일 / 매주 / 매월 / 매년 / 매일 평일(월~금) / 사용자 설정 [확인: 웹 기준].
/// - 묶음 노출은 정책 [presetBundlesVisible] (기본 둘 다 보임).
List<Preset> presetList({bool simpleList = false, bool web = false, bool bundlesVisible = presetBundlesVisible}) {
  if (web) {
    return const [Preset.daily, Preset.weekly, Preset.monthly, Preset.yearly, Preset.weekdays, Preset.custom];
  }
  return [
    Preset.none,
    Preset.daily,
    Preset.weekly,
    Preset.monthly,
    Preset.yearly,
    if (!simpleList && bundlesVisible) ...[Preset.weekdays, Preset.officialWorkday],
    if (!simpleList && bundlesVisible) ...[Preset.weekend, Preset.officialHoliday],
    Preset.custom,
  ];
}

/// 프리셋의 규칙 문자열 (매일·매주·매월·매년의 모양과 간격 1 이면 `INTERVAL` 을 쓰지 않는 것은 Q57 임시 처리). 매주·매월·매년은 할 일의 시작일 [start](벽시계)의 요일·일자·월을 쓴다. 반복 기준은 늘 `"2"`.
/// [none]·[custom] 은 규칙이 없다 (null).
String? presetRule(Preset preset, {required DateTime start}) {
  switch (preset) {
    case Preset.none:
    case Preset.custom:
      return null;
    case Preset.daily:
      return 'RRULE:FREQ=DAILY';
    case Preset.weekly:
      return 'RRULE:FREQ=WEEKLY;BYDAY=${weekdayCode(start.weekday)}';
    case Preset.monthly:
      return 'RRULE:FREQ=MONTHLY;BYMONTHDAY=${start.day}';
    case Preset.yearly:
      return 'RRULE:FREQ=YEARLY;BYMONTH=${start.month};BYMONTHDAY=${start.day}';
    case Preset.weekdays:
      return 'RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR';
    case Preset.officialWorkday:
      // 매일 + 공휴일·주말 건너뛰기 플래그, 기준 "2".
      return 'RRULE:FREQ=DAILY;TT_SKIP=HOLIDAY,WEEKEND';
    case Preset.weekend:
      return 'RRULE:FREQ=WEEKLY;BYDAY=SA,SU';
    case Preset.officialHoliday:
      // [미확인] 가장 그럴듯한 값: 매일 + 공식 근무일 건너뛰기 [추정] (`officialHolidayRuleDailySkipOfficialWorkday`).
      return officialHolidayRuleText;
  }
}

/// 프리셋 목록을 다시 열 때 체크할 항목. 저장된 기준이 `"2"`(없으면 `"2"` 로 본다)이고 간격이 1 이하일 때만 그 프리셋에
/// 체크한다. 아니면 「사용자 지정」 [확인].
Preset checkedPreset(String? ruleText, String? storedBasis) {
  final rule = RepeatRule.tryParse(ruleText);
  if (rule == null || rule.isNone) {
    return Preset.none;
  }
  final basis = (storedBasis == null || storedBasis.isEmpty) ? presetBasis : storedBasis;
  if (basis != presetBasis || rule.interval > 1 || rule.isErule) {
    return Preset.custom;
  }
  final freq = rule.freq;
  final byDay = rule.byDay;
  final hasCount = rule.count != null || rule.until != null;
  if (hasCount || rule.workday != null) {
    return Preset.custom;
  }
  if (freq == 'DAILY') {
    final skip = rule.skip;
    if (skip.isEmpty) return Preset.daily;
    if (skip.length == 2 && skip.contains('HOLIDAY') && skip.contains('WEEKEND')) return Preset.officialWorkday;
    if (_sameSet(skip, RepeatRule.tryParse(officialHolidayRuleText)!.skip)) return Preset.officialHoliday;
    return Preset.custom;
  }
  if (rule.skip.isNotEmpty) {
    return Preset.custom;
  }
  if (freq == 'WEEKLY') {
    if (_sameSet(byDay, const ['MO', 'TU', 'WE', 'TH', 'FR'])) return Preset.weekdays;
    if (_sameSet(byDay, const ['SA', 'SU'])) return Preset.weekend;
    if (byDay.length <= 1 && !byDay.any((d) => d.length > 2)) return Preset.weekly;
    return Preset.custom;
  }
  if (freq == 'MONTHLY') {
    return rule.byMonthDay.length == 1 && byDay.isEmpty ? Preset.monthly : Preset.custom;
  }
  if (freq == 'YEARLY') {
    return Preset.yearly;
  }
  return Preset.custom;
}

bool _sameSet(List<String> a, List<String> b) => a.length == b.length && a.every(b.contains);
