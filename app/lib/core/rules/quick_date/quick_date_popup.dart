/// 빠른 지정 팝업(S9)의 칸: 보이는 칸, 흐려지는 때, 누른 결과 — spec.md §5.6.
library;

import '../../clock/time_zones.dart';
import '../policies/policies.dart';
import 'quick_date.dart';

/// 모드 (`user_settings.data.quickDate.mode` 의 글자 = [name], §7.4). 처음에는 기본이다 (§5.6 [확인]).
enum QuickDateMode {
  basic,
  advanced;

  static QuickDateMode fromSetting(Object? value) =>
      value == advanced.name ? advanced : basic;
}

/// 팝업에 보이는 칸: 빈 칸은 보이지 않는다 [확인: 원본 화면 `31`].
List<QuickCell> popupCells(QuickDateMode mode) => [
  for (final cell in mode == QuickDateMode.basic ? basicCells : advancedCells)
    if (cell.kind != QuickCellKind.none) cell,
];

/// 시각 칸(`morning`·`afternoon`·`evening`)의 시각(분). 설정이 없으면 기본값 (§5.6).
int timeCellMinute(String value, SmartTimeSettings settings) => switch (value) {
  'morning' =>
    (quickDateNineCellFollowsMorningSetting ? settings.morning : null) ??
        defaultMorningMinute,
  'afternoon' => settings.afternoon ?? defaultAfternoonMinute,
  'evening' => settings.evening ?? defaultEveningMinute,
  _ => throw ArgumentError.value(value, 'value'),
};

/// 분 단위 상대 시간 칸(`+10M`)의 분.
int relativeCellMinutes(String value) =>
    int.parse(value.substring(0, value.length - 1));

/// 누를 수 있는가. 「삭제」는 [quickDateClearNeedsDate], 「반복 건너뛰기」는 [canSkip], 상대 시간은 시간 지정 일정이어야 한다 (Q47).
bool quickCellEnabled(
  QuickCell cell, {
  required DateSpec current,
  required bool canSkip,
  bool? canClear,
}) => switch ((cell.kind, cell.value)) {
  (QuickCellKind.date, 'clear') =>
    !quickDateClearNeedsDate || (canClear ?? current.start != null),
  (QuickCellKind.repeat, 'skip') => canSkip,
  (QuickCellKind.relative, _) => current.start != null && !current.isAllDay,
  _ => true,
};

/// 날짜·시각·상대 시간 칸을 눌렀을 때의 새 일정. 「날짜 선택」·「삭제」·「반복 건너뛰기」는 값을 여기서 만들지 않는다(null).
DateSpec? quickCellDate(
  QuickCell cell, {
  required DateSpec current,
  required DateTime now,
  required TimeZones zones,
  WeekStartDay weekStart = defaultWeekStartDay,
  SmartTimeSettings smartTimes = const SmartTimeSettings(),
}) {
  switch (cell.kind) {
    case QuickCellKind.date:
      final value = switch (cell.value) {
        'today' => QuickDateValue.today,
        'tomorrow' => QuickDateValue.tomorrow,
        'nextMonday' => QuickDateValue.nextMonday,
        _ => null,
      };
      return value == null
          ? null
          : applyDate(
              current,
              quickDate(value, now: now, zones: zones, weekStart: weekStart),
            );
    case QuickCellKind.time:
      return cell.value == 'none'
          ? applyNoTime(current, now: now, zones: zones)
          : applyTimeOfDay(
              current,
              timeCellMinute(cell.value, smartTimes),
              now: now,
              zones: zones,
            );
    case QuickCellKind.relative:
      return applyRelative(current, relativeCellMinutes(cell.value));
    case QuickCellKind.none:
    case QuickCellKind.repeat:
    case QuickCellKind.smartTime:
      return null;
  }
}
