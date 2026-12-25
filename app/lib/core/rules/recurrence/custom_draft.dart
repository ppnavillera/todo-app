/// 사용자 지정 반복 화면(S10-1)이 고르는 값 — spec.md §5.9.2. 화면 구성은 원본 캡처 `36`~`39` [확인: 원본 화면].
/// 저장된 규칙에서 화면 값을 만들고, 화면 값을 [CustomRuleInput] 으로 바꾼다.
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'custom_rule.dart';
import 'preset.dart';
import 'repeat_basis.dart';
import 'repeat_end.dart';
import 'repeat_rule.dart';

/// 「빈도」의 단위 (원본 글 일·주·개월·Year).
enum CustomUnit {
  day('DAILY'),
  week('WEEKLY'),
  month('MONTHLY'),
  year('YEARLY');

  const CustomUnit(this.freq);

  final String freq;

  /// 규칙의 주기. 화면에 없는 주기(초·분·시)는 일로 본다.
  static CustomUnit of(String? freq) =>
      values.firstWhere((u) => u.freq == freq, orElse: () => CustomUnit.day);
}

/// 매월의 세 갈래 (원본 탭 「Each」·「On the ...」·「Workday」).
enum MonthlyMode { each, nth, workday }

/// 매년의 두 갈래 [추정] (원본에서 못 봄).
enum YearlyMode { each, nth }

/// 매월·매년 「마지막」 주차.
const int lastWeek = -1;

/// 매월 Each 의 「마지막 날」.
const int lastMonthDay = -1;

/// 화면에 스위치가 없는 건너뛰기 플래그와, 그것을 읽어 온 탭·주기.
typedef HiddenSkip = ({
  CustomBasisTab tab,
  CustomUnit unit,
  bool holiday,
  bool officialWorkday,
});

/// 요일 코드 `MO`…`SU` (월요일부터).
final List<String> weekdayCodes = List.unmodifiable([
  for (var d = DateTime.monday; d <= DateTime.sunday; d++) weekdayCode(d),
]);

class CustomDraft {
  const CustomDraft({
    required this.tab,
    required this.unit,
    required this.interval,
    required this.weekdays,
    required this.monthlyMode,
    required this.monthDays,
    required this.nthWeek,
    required this.nthWeekday,
    required this.workdayFlag,
    required this.month,
    required this.yearlyMode,
    required this.yearDay,
    required this.skipWeekend,
    required this.dates,
    this.end,
    this.hidden,
    this.original,
  });

  /// 저장된 [rule]·[basis](저장 값)에서. 규칙이 없으면 할 일 시작일 [start] 로 채운 「매주」다 (원본 `36`).
  /// [today] 는 앱 시간대의 오늘(그 날 0시).
  factory CustomDraft.from({
    String? rule,
    String? basis,
    required DateTime start,
    required DateTime today,
  }) {
    final draft = CustomDraft._read(
      rule: rule,
      basis: basis,
      start: start,
      today: today,
    );
    final parsed = RepeatRule.tryParse(rule);
    if (parsed == null || parsed.isNone) {
      return draft;
    }
    final built = draft.toResult();
    return draft.copyWith(
      original: (
        stored: CustomRuleResult(rule!, basis ?? built?.basis ?? '0'),
        built: built,
      ),
    );
  }

  /// 규칙 가운데 화면이 보일 수 있는 것만 읽는다.
  factory CustomDraft._read({
    String? rule,
    String? basis,
    required DateTime start,
    required DateTime today,
  }) {
    final parsed = RepeatRule.tryParse(rule);
    final startDay = startOfDay(start);
    final week = (startDay.day - 1) ~/ 7 + 1;
    final base = CustomDraft(
      tab: CustomBasisTab.due,
      unit: CustomUnit.week,
      interval: 1,
      weekdays: {weekdayCode(startDay.weekday)},
      monthlyMode: MonthlyMode.each,
      monthDays: {startDay.day},
      nthWeek: week >= 5 ? lastWeek : week,
      nthWeekday: weekdayCode(startDay.weekday),
      workdayFlag: 1,
      month: startDay.month,
      yearlyMode: YearlyMode.each,
      yearDay: startDay.day,
      skipWeekend: false,
      dates: {startDay.isBefore(today) ? startOfDay(today) : startDay},
    );
    if (parsed == null || parsed.isNone) {
      return base;
    }
    final tab = switch (customTabFor(basis, parsed)) {
      CustomTab.due => CustomBasisTab.due,
      CustomTab.completion => CustomBasisTab.completion,
      CustomTab.dates => CustomBasisTab.dates,
    };
    final end = repeatEndOf(rule);
    final holiday = parsed.skip.contains('HOLIDAY');
    final officialWorkday = parsed.skip.contains('OFFICIAL_WORKDAY');
    HiddenSkip? hidden(CustomBasisTab tab, CustomUnit unit) =>
        holiday || officialWorkday
        ? (
            tab: tab,
            unit: unit,
            holiday: holiday,
            officialWorkday: officialWorkday,
          )
        : null;
    if (parsed.isErule) {
      return base.copyWith(
        tab: CustomBasisTab.dates,
        dates: {
          for (final t in parsed.byDate)
            if (RegExp(r'^\d{8}$').hasMatch(t))
              DateTime.utc(
                int.parse(t.substring(0, 4)),
                int.parse(t.substring(4, 6)),
                int.parse(t.substring(6, 8)),
              ),
        },
        end: end,
        hidden: hidden(CustomBasisTab.dates, base.unit),
      );
    }
    final unit = CustomUnit.of(parsed.freq);
    var next = base.copyWith(
      tab: tab,
      unit: unit,
      interval: parsed.interval,
      skipWeekend: parsed.skip.contains('WEEKEND'),
      end: end,
      hidden: hidden(tab, unit),
    );
    // 요일 토큰 `2TU`·`-1FR`·`MO`.
    final days = [
      for (final token in parsed.byDay)
        ?RegExp(r'^([+-]?\d+)?([A-Z]{2})$').firstMatch(token.toUpperCase()),
    ];
    final nthToken = days.where((m) => m.group(1) != null).firstOrNull;
    final plain = {for (final m in days) m.group(2)!};
    switch (unit) {
      case CustomUnit.week:
        if (plain.isNotEmpty) next = next.copyWith(weekdays: plain);
      case CustomUnit.month:
        if (parsed.workday != null) {
          next = next.copyWith(
            monthlyMode: MonthlyMode.workday,
            workdayFlag: parsed.workday! < 0 ? -1 : 1,
          );
        } else if (days.isNotEmpty) {
          next = next.copyWith(
            monthlyMode: MonthlyMode.nth,
            nthWeek: nthToken == null ? 1 : int.parse(nthToken.group(1)!),
            nthWeekday: days.first.group(2),
          );
        } else if (parsed.byMonthDay.isNotEmpty) {
          next = next.copyWith(monthDays: parsed.byMonthDay.toSet());
        }
      case CustomUnit.year:
        if (parsed.byMonth.isNotEmpty) {
          next = next.copyWith(month: parsed.byMonth.first);
        }
        if (nthToken != null) {
          next = next.copyWith(
            yearlyMode: YearlyMode.nth,
            nthWeek: int.parse(nthToken.group(1)!),
            nthWeekday: nthToken.group(2),
          );
        } else if (parsed.byMonthDay.isNotEmpty) {
          next = next.copyWith(yearDay: parsed.byMonthDay.first);
        }
      case CustomUnit.day:
        break;
    }
    return next;
  }

  final CustomBasisTab tab;
  final CustomUnit unit;
  final int interval;
  final Set<String> weekdays;
  final MonthlyMode monthlyMode;

  /// 1~31 과 「마지막 날」(−1).
  final Set<int> monthDays;

  /// 1~5 또는 [lastWeek].
  final int nthWeek;
  final String nthWeekday;

  /// 1: 첫번째 평일, −1: 마지막 평일.
  final int workdayFlag;
  final int month;
  final YearlyMode yearlyMode;
  final int yearDay;
  final bool skipWeekend;

  /// 「특정 날짜」의 고른 날 (그 날 0시).
  final Set<DateTime> dates;

  /// 규칙에 이미 있던 종료 조건 (화면에서 바꾸지 않는다).
  final RepeatEnd? end;

  /// 규칙에 있던 숨은 건너뛰기 플래그 ([customKeepsHiddenSkipFlags]).
  final HiddenSkip? hidden;

  /// 화면을 연 때의 저장 값과, 그때 화면 값으로 만든 결과. 화면에 없는 부분(완료 회차 수, 시 단위 주기, 둘 이상의
  /// n번째 요일 등)이 있는 규칙을 아무것도 안 바꾸고 ✓ 했을 때 그대로 두기 위해서다.
  final ({CustomRuleResult stored, CustomRuleResult? built})? original;

  /// 매년의 일자. 고른 달에 없으면 그 달의 마지막 날이다. 휠이 달을 지나가는 동안 고른 값을 잃지 않게 [yearDay] 는 바꾸지 않는다.
  int get effectiveYearDay {
    // 윤년으로 세어 2월 29일까지 둔다.
    final most = DateTime.utc(2024, month + 1, 0).day;
    return yearDay > most ? most : yearDay;
  }

  /// 간격의 범위 (§5.9.2, [dueIntervalRangeSameAsCompletion]).
  int get intervalMin => completionIntervalMin;
  int get intervalMax =>
      tab == CustomBasisTab.completion || dueIntervalRangeSameAsCompletion
      ? completionIntervalMax
      : interval;

  /// 지금 탭에서 고를 수 있는 단위. 완료일 기준은 일·주·개월 (§5.9.2).
  List<CustomUnit> get units => tab == CustomBasisTab.completion
      ? const [CustomUnit.day, CustomUnit.week, CustomUnit.month]
      : CustomUnit.values;

  /// 「주말 건너뛰기」 스위치가 보이는가. 보이지 않는 화면에서는 규칙에도 넣지 않는다.
  /// 마감일 기준은 일·매월 Each, 완료일 기준은 주가 아닐 때 (§5.9.2 [확인] 매주면 끈다, 원본 `36`·`37`~`37c`·`38`).
  bool get showsSkipWeekend => switch (tab) {
    CustomBasisTab.dates => false,
    CustomBasisTab.completion => unit != CustomUnit.week,
    CustomBasisTab.due =>
      unit == CustomUnit.day ||
          (unit == CustomUnit.month && monthlyMode == MonthlyMode.each),
  };

  /// 탭을 바꾼다. 새 탭에 없는 단위(Year)는 개월로 바꾼다.
  CustomDraft withTab(CustomBasisTab next) {
    final moved = copyWith(tab: next);
    return moved.units.contains(moved.unit) || next == CustomBasisTab.dates
        ? moved
        : moved.copyWith(unit: CustomUnit.month);
  }

  /// 요일 칩을 누른다. 마지막 하나는 끄지 못한다 (마감일 기준에서 규칙이 비는 일이 없다 §5.9.2).
  CustomDraft toggleWeekday(String code) {
    if (weekdays.contains(code)) {
      return weekdays.length == 1
          ? this
          : copyWith(weekdays: {...weekdays}..remove(code));
    }
    return copyWith(weekdays: {...weekdays, code});
  }

  /// 매월 Each 의 일자(−1 = 마지막 날)를 누른다. 마지막 하나는 끄지 못한다.
  CustomDraft toggleMonthDay(int day) {
    if (monthDays.contains(day)) {
      return monthDays.length == 1
          ? this
          : copyWith(monthDays: {...monthDays}..remove(day));
    }
    return copyWith(monthDays: {...monthDays, day});
  }

  /// 「특정 날짜」의 날을 누른다. 오늘보다 이른 날은 새로 고를 수 없다. 모두 지울 수 있다 (§5.9.2: 반복 없음).
  CustomDraft toggleDate(DateTime day, {required DateTime today}) {
    final value = startOfDay(day);
    if (dates.contains(value)) {
      return copyWith(dates: {...dates}..remove(value));
    }
    return value.isBefore(startOfDay(today))
        ? this
        : copyWith(dates: {...dates, value});
  }

  CustomRuleInput toInput() {
    final endCount = switch (end) {
      RepeatEndCount(:final count) => count,
      _ => null,
    };
    final endUntil = switch (end) {
      RepeatEndDate(:final date) => '${ymdOf(date)}'.padLeft(8, '0'),
      _ => null,
    };
    final skip = showsSkipWeekend && skipWeekend;
    final kept = hidden;
    // 탭이나 주기를 바꾸면 새 규칙이므로 숨은 플래그는 옮기지 않는다.
    final keep =
        customKeepsHiddenSkipFlags &&
        kept != null &&
        kept.tab == tab &&
        (tab == CustomBasisTab.dates || kept.unit == unit);
    final holiday = keep && kept.holiday;
    final officialWorkday = keep && kept.officialWorkday;
    switch (tab) {
      case CustomBasisTab.dates:
        final sorted = dates.toList()..sort();
        return CustomRuleInput(
          tab: tab,
          dates: [for (final d in sorted) '${ymdOf(d)}'.padLeft(8, '0')],
          count: endCount,
          until: endUntil,
          skipHoliday: holiday,
        );
      case CustomBasisTab.completion:
        return CustomRuleInput(
          tab: tab,
          freq: unit.freq,
          interval: interval,
          skipWeekend: skip,
          skipHoliday: holiday,
          skipOfficialWorkday: officialWorkday,
        );
      case CustomBasisTab.due:
        final monthNth =
            unit == CustomUnit.month && monthlyMode == MonthlyMode.nth;
        final yearNth = unit == CustomUnit.year && yearlyMode == YearlyMode.nth;
        return CustomRuleInput(
          tab: tab,
          freq: unit.freq,
          interval: interval,
          weekdays: switch (unit) {
            CustomUnit.week => [
              for (final code in weekdayCodes)
                if (weekdays.contains(code)) code,
            ],
            _ when monthNth => [nthWeekday],
            // 매년은 요일 토큰에 주차를 붙여 넘긴다 (`BYMONTH` 와 함께 그 달의 n번째 요일).
            _ when yearNth => [byDayToken(nthWeek, nthWeekday)],
            _ => const [],
          },
          nthWeek: monthNth ? nthWeek : null,
          monthDays: unit == CustomUnit.month && monthlyMode == MonthlyMode.each
              ? orderedMonthDays(monthDays)
              : const [],
          monthDay: unit == CustomUnit.year && yearlyMode == YearlyMode.each
              ? effectiveYearDay
              : null,
          month: unit == CustomUnit.year ? month : null,
          workdayFlag:
              unit == CustomUnit.month && monthlyMode == MonthlyMode.workday
              ? workdayFlag
              : null,
          skipWeekend: skip,
          skipHoliday: holiday,
          skipOfficialWorkday: officialWorkday,
          count: endCount,
          until: endUntil,
        );
    }
  }

  /// 규칙과 저장 기준. 「특정 날짜」를 모두 지웠으면 null (반복 없음). 화면 값을 바꾸지 않았으면 저장돼 있던 것 그대로다.
  CustomRuleResult? toResult() {
    final built = buildCustomRule(toInput());
    final from = original;
    return from != null && built == from.built ? from.stored : built;
  }

  CustomDraft copyWith({
    CustomBasisTab? tab,
    CustomUnit? unit,
    int? interval,
    Set<String>? weekdays,
    MonthlyMode? monthlyMode,
    Set<int>? monthDays,
    int? nthWeek,
    String? nthWeekday,
    int? workdayFlag,
    int? month,
    YearlyMode? yearlyMode,
    int? yearDay,
    bool? skipWeekend,
    Set<DateTime>? dates,
    RepeatEnd? end,
    HiddenSkip? hidden,
    ({CustomRuleResult stored, CustomRuleResult? built})? original,
  }) => CustomDraft(
    tab: tab ?? this.tab,
    unit: unit ?? this.unit,
    interval: interval ?? this.interval,
    weekdays: weekdays ?? this.weekdays,
    monthlyMode: monthlyMode ?? this.monthlyMode,
    monthDays: monthDays ?? this.monthDays,
    nthWeek: nthWeek ?? this.nthWeek,
    nthWeekday: nthWeekday ?? this.nthWeekday,
    workdayFlag: workdayFlag ?? this.workdayFlag,
    month: month ?? this.month,
    yearlyMode: yearlyMode ?? this.yearlyMode,
    yearDay: yearDay ?? this.yearDay,
    skipWeekend: skipWeekend ?? this.skipWeekend,
    dates: dates ?? this.dates,
    end: end ?? this.end,
    hidden: hidden ?? this.hidden,
    original: original ?? this.original,
  );
}
