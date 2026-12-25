/// 한 달 달력 (날짜 시트·지속 시간·특정 날짜·종료일에 함께 쓴다). 일요일 시작 [확인: 원본 화면 `29`].
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../core/rules/time/wall_clock.dart';
import 'date_layout.dart';
import 'date_strings.dart' as ds;
import 'date_widgets.dart';
import 'line_icons.dart';

/// 값은 모두 벽시계 날짜(그 날 0시)다. 고른 값은 가지지 않고 [onDay]·[onMonth] 로 알린다.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.currentYear,
    required this.selected,
    required this.onDay,
    required this.onMonth,
    this.shaded = const {},
    this.accent,
    this.today,
    this.isDisabled,
    this.titleInset = 13,
    this.titleColor,
    this.boldDays = false,
  });

  /// 달 이름의 왼쪽 여백.
  final double titleInset;

  final Color? titleColor;

  /// 고를 수 있는 날을 굵게 (캡처 `39`).
  final bool boldDays;

  /// 보이는 달의 1일.
  final DateTime month;
  final int currentYear;
  final Set<DateTime> selected;

  /// 옅은 회차 표시를 할 날.
  final Set<DateTime> shaded;

  /// 파란 글자로 보일 날 (종료일 창의 할 일 날짜, 캡처 `40`).
  final DateTime? accent;

  /// 날짜를 고르는 달력의 오늘. 고르지 않은 오늘은 흰 원에 파란 글자(캡처 `61d`), 지난 날을 고르면 빨간 원(캡처 `63`).
  final DateTime? today;
  final bool Function(DateTime day)? isDisabled;
  final ValueChanged<DateTime> onDay;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final days = DateTime.utc(month.year, month.month + 1, 0).day;
    final lead = DateTime.utc(month.year, month.month).weekday % 7;
    final weeks = (lead + days + 6) ~/ 7;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            SizedBox(width: titleInset),
            Expanded(
              child: Text(
                ds.monthTitle(month, currentYear),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
            ),
            _arrow(LineGlyph.chevronLeft, ds.previousMonth, -1),
            _arrow(LineGlyph.chevronRight, ds.nextMonth, 1),
          ],
        ),
        Row(
          children: [
            for (final name in ds.calendarWeekdays)
              Expanded(
                child: ExcludeSemantics(
                  child: Center(
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 12,
                        color: dateFaintColor,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (var week = 0; week < weeks; week++)
          SizedBox(
            height: calendarRowHeight,
            child: Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(child: _cell(week * 7 + column - lead + 1, days)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _arrow(LineGlyph glyph, String name, int delta) => LineIconButton(
    glyph,
    name: name,
    onTap: () => onMonth(addMonths(month, delta)),
    color: dateFaintColor,
    size: 24,
    width: 44,
  );

  Widget _cell(int number, int days) {
    if (number < 1 || number > days) {
      return const SizedBox.shrink();
    }
    final day = DateTime.utc(month.year, month.month, number);
    final isSelected = selected.contains(day);
    final isShaded = !isSelected && shaded.contains(day);
    final enabled = !(isDisabled?.call(day) ?? false);
    final isToday = day == today;
    final isPast = today != null && day.isBefore(today!);
    final color = isSelected
        ? Colors.white
        : isShaded || isToday || day == accent
        ? appPrimaryColor
        : enabled
        ? popupTextColor
        : dateFaintColor;
    final tap = enabled ? () => onDay(day) : null;
    return Semantics(
      label: isShaded ? ds.repeatDayName(day) : ds.dayName(day),
      button: true,
      selected: isSelected,
      enabled: enabled,
      onTap: tap,
      excludeSemantics: true,
      child: InkResponse(
        onTap: tap,
        child: Center(
          child: Container(
            width: calendarDaySize,
            height: calendarDaySize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected
                  ? (isPast ? calendarPastSelectedColor : appPrimaryColor)
                  : isShaded
                  ? repeatDayBackground
                  : isToday
                  ? Colors.white
                  : null,
            ),
            child: Text(
              '$number',
              style: TextStyle(
                fontSize: 14,
                color: color,
                fontWeight: boldDays && enabled ? FontWeight.w700 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
