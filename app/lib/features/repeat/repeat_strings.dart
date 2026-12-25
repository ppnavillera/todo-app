/// 반복 화면의 글 (spec §5.9.2·§5.9.3, 원본 캡처 `30c`·`35`~`40b`)과 규칙을 글로 옮기는 함수.
library;

import '../../core/rules/recurrence/custom_draft.dart';
import '../../core/rules/recurrence/custom_rule.dart';
import '../../core/rules/recurrence/preset.dart';
import '../../core/rules/recurrence/repeat_end.dart';
import '../../core/rules/time/wall_clock.dart';
import '../quick_date/date_strings.dart' show dayName;

const String presetTitle = '반복';

/// 프리셋 이름과 괄호 안 설명 (설명은 흐린 글자). [start] 는 할 일의 시작일.
(String, String?) presetParts(Preset preset, DateTime start) =>
    switch (preset) {
      Preset.none => ('없음', null),
      Preset.daily => ('매일', null),
      Preset.weekly => ('매주', '(${_weekday(start.weekday)})'),
      Preset.monthly => ('매월', '(${start.day}일)'),
      Preset.yearly => ('매년', '(${dayName(start)})'),
      Preset.weekdays => ('매주 평일', '(월요일 - 금요일)'),
      Preset.officialWorkday => ('공식 근무일', null),
      Preset.weekend => ('매주 주말', null),
      Preset.officialHoliday => ('공식 휴일', null),
      Preset.custom => (customTitle, null),
    };

/// 「월」…「일」 (`DateTime.weekday`).
String _weekday(int weekday) =>
    const ['월', '화', '수', '목', '금', '토', '일'][weekday - 1];

String weekdayName(String code) => _weekday(weekdayCodes.indexOf(code) + 1);

// 사용자 지정 화면.
const String customTitle = '사용자 설정';
const String repeatTypeLabel = '반복 유형';
const Map<CustomBasisTab, String> repeatTypeNames = {
  CustomBasisTab.due: '만기일별로 정렬하기',
  CustomBasisTab.completion: '완료 날짜별로 정렬하기',
  CustomBasisTab.dates: '특정 날짜별로 선택하여 검색하기',
};
const String frequencyLabel = '빈도';
const String everyLabel = '매';
const String intervalWheelName = '간격';
const String unitWheelName = '단위';
const Map<CustomUnit, String> unitNames = {
  CustomUnit.day: '일',
  CustomUnit.week: '주',
  CustomUnit.month: '개월',
  CustomUnit.year: 'Year',
};
const String weekCardTitle = '주';
const Map<MonthlyMode, String> monthlyModeNames = {
  MonthlyMode.each: 'Each',
  MonthlyMode.nth: 'On the ...',
  MonthlyMode.workday: 'Workday',
};
const Map<YearlyMode, String> yearlyModeNames = {
  YearlyMode.each: 'Each',
  YearlyMode.nth: 'On the ...',
};
const String lastDay = '마지막 날';
const String skipWeekendLabel = '주말 건너뛰기';
const String monthWheelName = '월';
const String weekOrderWheelName = '순서';
const String weekdayWheelName = '요일';

String monthName(int month) => '$month월';

/// 「On the ...」 휠의 순서 (캡처 `37b`).
const List<(int, String)> nthChoices = [
  (1, '첫번째'),
  (2, '두번째'),
  (3, '세번째'),
  (4, '네번째'),
  (5, '다섯번째'),
  (lastWeek, '마지막'),
];

/// 요일 휠 (일요일부터).
const List<(String, String)> weekdayChoices = [
  ('SU', '일요일'),
  ('MO', '월요일'),
  ('TU', '화요일'),
  ('WE', '수요일'),
  ('TH', '목요일'),
  ('FR', '금요일'),
  ('SA', '토요일'),
];

const List<(int, String)> workdayChoices = [(1, '첫번째 평일'), (-1, '마지막 평일')];

String selectedDays(int count) => '$count일이 선택되었습니다.';

// 종료 창.
const String endByDateTab = '날짜별로 종료';
const String endByCountTab = '카운트로 종료';
const String countLabel = '카운트';
const String countWheelName = '횟수';

/// 「5회 후 종료」·「12월 31일 종료」(올해가 아니면 해를 붙인다). 날짜 쪽 글은 새로 정함.
String endText(RepeatEnd end, int currentYear) => switch (end) {
  RepeatEndCount(:final count) => '$count회 후 종료',
  RepeatEndDate(:final date) =>
    '${date.year == currentYear ? '' : '${date.year}년 '}${dayName(date)} 종료',
};

String _ordinal(int nth) =>
    const {1: '첫째', 2: '둘째', 3: '셋째', 4: '넷째', 5: '다섯째'}[nth] ?? '마지막';

/// 사용자 지정 값의 설명 (휠 아래 글, 캡처 `36`·`37`~`38`). 캡처에 없는 조합의 글은 [추정].
String describeDraft(CustomDraft draft) {
  final n = draft.interval;
  switch (draft.tab) {
    case CustomBasisTab.dates:
      return selectedDays(draft.dates.length);
    case CustomBasisTab.completion:
      return switch (draft.unit) {
        CustomUnit.day => '완료 후 $n일 지남',
        CustomUnit.week => '완료 후 $n주 지남',
        _ => '완료 후 $n달 지남',
      };
    case CustomBasisTab.due:
      switch (draft.unit) {
        case CustomUnit.day:
          return n == 1 ? '매일' : '$n일마다';
        case CustomUnit.week:
          final days = [
            for (final (code, _) in weekdayChoices)
              if (draft.weekdays.contains(code)) weekdayName(code),
          ].join(', ');
          return '${n == 1 ? '매주' : '$n주마다'} $days에';
        case CustomUnit.month:
          final every = n == 1 ? '매월' : '$n개월마다';
          return switch (draft.monthlyMode) {
            MonthlyMode.each =>
              '$every ${[for (final d in orderedMonthDays(draft.monthDays)) d < 0 ? lastDay : '$d일'].join(', ')}일에',
            MonthlyMode.nth =>
              '$every ${_ordinal(draft.nthWeek)}${weekdayName(draft.nthWeekday)}에',
            MonthlyMode.workday =>
              '$every ${draft.workdayFlag < 0 ? '마지막' : '첫번째'} 평일일에',
          };
        case CustomUnit.year:
          final every = n == 1 ? '매년' : '$n년마다';
          final part = draft.yearlyMode == YearlyMode.each
              ? '${draft.effectiveYearDay}일'
              : '${_ordinal(draft.nthWeek)}${weekdayName(draft.nthWeekday)}';
          return '$every ${draft.month}월 $part에';
      }
  }
}

/// 「반복」 줄의 값. 종료 조건은 빼고 본다 (종료는 따로 줄이 있다, 캡처 `30c`: 「매일」 + 「5회 후 종료」).
/// [basis] 는 저장 값이다.
Preset presetOf(String rule, String? basis) =>
    checkedPreset(withRepeatEnd(rule, null), basis);

String repeatText(
  String rule,
  String? basis, {
  required DateTime start,
  required DateTime today,
}) {
  final preset = presetOf(rule, basis);
  if (preset != Preset.custom) {
    final (name, detail) = presetParts(preset, start);
    return detail == null ? name : '$name $detail';
  }
  return describeDraft(
    CustomDraft.from(
      rule: rule,
      basis: basis,
      start: startOfDay(start),
      today: today,
    ),
  );
}

/// 상세 날짜 줄의 반복 글: 「매일,5회 후」(횟수), 그 밖은 반복 글만 (§5.9.3, 캡처 `45`·`62b`).
String detailRepeatText(
  String rule,
  String? basis, {
  required DateTime start,
  required DateTime today,
}) {
  final text = repeatText(rule, basis, start: start, today: today);
  final end = repeatEndOf(rule);
  return end is RepeatEndCount ? '$text,${end.count}회 후' : text;
}
