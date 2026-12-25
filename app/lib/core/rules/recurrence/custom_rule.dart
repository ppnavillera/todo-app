/// 사용자 지정 반복 결과 — spec.md §5.9.2 [확인].
library;

import '../policies/policies.dart';
import 'repeat_rule.dart';

enum CustomBasisTab { due, completion, dates }

/// §5.9.2 [확인] 완료일 기준 화면의 간격 범위.
const int completionIntervalMin = 1;
const int completionIntervalMax = 365;

/// 일자 목록의 쓰는 순서: 겹치는 값은 한 번만, 1~31 오름차순 뒤에 「마지막 날」(−1).
List<int> orderedMonthDays(Iterable<int> days) {
  final unique = days.toSet();
  return [
    ...unique.where((d) => d > 0).toList()..sort(),
    ...unique.where((d) => d < 0).toList()..sort(),
  ];
}

/// 사용자 지정 화면에서 사용자가 정한 것.
class CustomRuleInput {
  const CustomRuleInput({
    required this.tab,
    this.freq = 'DAILY',
    this.interval = 1,
    this.weekdays = const [],
    this.nthWeek,
    this.monthDay,
    this.monthDays = const [],
    this.month,
    this.workdayFlag,
    this.skipHoliday = false,
    this.skipWeekend = false,
    this.skipOfficialWorkday = false,
    this.dates = const [],
    this.count,
    this.until,
  });

  final CustomBasisTab tab;

  /// SECONDLY·MINUTELY·HOURLY·DAILY·WEEKLY·MONTHLY·YEARLY.
  final String freq;
  final int interval;

  /// 요일 코드 `MO`…`SU`.
  final List<String> weekdays;

  /// 매월 「n번째 요일」의 주차 (1~5, 5 는 −1 로 쓴다).
  final int? nthWeek;
  final int? monthDay;

  /// 매월 Each 의 여러 일자 (−1 = 「마지막 날」, 새로 정함 [추정]). 비어 있으면 [monthDay] 를 쓴다.
  final List<int> monthDays;
  final int? month;

  /// 매월 근무일 플래그: 1(첫 근무일)·−1(마지막 근무일) [추정].
  final int? workdayFlag;
  final bool skipHoliday;
  final bool skipWeekend;
  final bool skipOfficialWorkday;

  /// 날짜 직접 선택: `yyyymmdd` 문자열 목록.
  final List<String> dates;
  final int? count;
  final String? until;
}

/// 결과: 규칙 문자열과 저장할 반복 기준 값.
class CustomRuleResult {
  const CustomRuleResult(this.rule, this.basis);

  final String rule;
  final String basis;

  @override
  bool operator ==(Object other) =>
      other is CustomRuleResult && other.rule == rule && other.basis == basis;

  @override
  int get hashCode => Object.hash(rule, basis);

  @override
  String toString() => '$rule / $basis';
}

/// `BYDAY` 토큰: n번째 요일은 `2TU`, 5번째 주는 −1(마지막) 이라 `-1FR`.
String byDayToken(int? nthWeek, String weekday) {
  if (nthWeek == null) {
    return weekday;
  }
  return '${nthWeek == 5 ? -1 : nthWeek}$weekday';
}

/// 사용자 지정 화면의 결과. 규칙이 비면(날짜 직접 선택에서 날짜를 다 지움) null — 받는 쪽은 반복 없음으로 저장한다
/// (`noRuleReturnedMeansNoRepeat`, [추정]).
CustomRuleResult? buildCustomRule(CustomRuleInput input) {
  final skip = [
    if (input.skipHoliday) 'HOLIDAY',
    if (input.skipWeekend) 'WEEKEND',
    if (input.skipOfficialWorkday) 'OFFICIAL_WORKDAY',
  ];
  final interval = input.interval < 1
      ? 1
      : input.interval; // 간격 0 은 1 로 바꾼다 [확인].
  switch (input.tab) {
    case CustomBasisTab.dates:
      if (input.dates.isEmpty) {
        return null;
      }
      final parts = <MapEntry<String, String?>>[
        const MapEntry('NAME', 'CUSTOM'),
        MapEntry('BYDATE', input.dates.join(',')),
        if (input.count != null) MapEntry('COUNT', '${input.count}'),
        if (input.until != null) MapEntry('UNTIL', input.until),
      ];
      // 날짜 직접 선택의 건너뛰기는 공휴일뿐이다.
      final rule = RepeatRule(
        isErule: true,
        parts: parts,
        skip: input.skipHoliday ? const ['HOLIDAY'] : const [],
      );
      return CustomRuleResult(rule.format(), '0');
    case CustomBasisTab.completion:
      // 주기와 간격(0 이하면 1) + 건너뛰기 플래그. 요일·일자는 넣지 않는다. 매주 주기면 주말 건너뛰기는 끈다.
      final skipForCompletion = [
        for (final k in skip)
          if (!(input.freq == 'WEEKLY' && k == 'WEEKEND')) k,
      ];
      final rule = RepeatRule(
        isErule: false,
        parts: [
          MapEntry('FREQ', input.freq),
          if (interval != 1) MapEntry('INTERVAL', '$interval'),
        ],
        skip: skipForCompletion,
      );
      return CustomRuleResult(rule.format(), '1');
    case CustomBasisTab.due:
      final parts = <MapEntry<String, String?>>[
        MapEntry('FREQ', input.freq),
        if (interval != 1) MapEntry('INTERVAL', '$interval'),
      ];
      int? workday;
      switch (input.freq) {
        case 'WEEKLY':
          if (input.weekdays.isNotEmpty) {
            parts.add(MapEntry('BYDAY', input.weekdays.join(',')));
          }
        case 'MONTHLY':
          if (input.workdayFlag != null) {
            // 근무일 플래그가 켜져 있으면 그것만 넣는다.
            workday = input.workdayFlag;
          } else if (input.weekdays.isEmpty) {
            final days = input.monthDays.isNotEmpty
                ? orderedMonthDays(input.monthDays)
                : [?input.monthDay];
            if (days.isNotEmpty) {
              parts.add(MapEntry('BYMONTHDAY', days.join(',')));
            }
          } else {
            parts.add(
              MapEntry(
                'BYDAY',
                [
                  for (final d in input.weekdays) byDayToken(input.nthWeek, d),
                ].join(','),
              ),
            );
          }
        case 'YEARLY':
          if (input.month != null) {
            parts.add(MapEntry('BYMONTH', '${input.month}'));
          }
          if (input.weekdays.isNotEmpty) {
            parts.add(MapEntry('BYDAY', input.weekdays.join(',')));
          }
          if (input.monthDay != null) {
            parts.add(MapEntry('BYMONTHDAY', '${input.monthDay}'));
          }
        default:
          break;
      }
      if (input.count != null) parts.add(MapEntry('COUNT', '${input.count}'));
      if (input.until != null) parts.add(MapEntry('UNTIL', input.until));
      // 마감일 기준도 주말·공휴일 건너뛰기 플래그를 규칙에 그대로 옮긴다.
      final rule = RepeatRule(
        isErule: false,
        parts: parts,
        skip: skip,
        workday: workday,
      );
      return CustomRuleResult(rule.format(), '0');
  }
}

/// 사용자 지정 화면이 규칙 없이 돌아왔을 때 받는 쪽의 처리 (정책 [noRuleReturnedMeansNoRepeat]): 반복 없음이면 null.
String? ruleOrNoRepeat(CustomRuleResult? result) =>
    result == null && noRuleReturnedMeansNoRepeat ? null : result?.rule;
