/// 반복 종료 창 — spec.md §5.9.3, 원본 캡처 `40`·`40b`. 고른 값만 돌려준다 (끝 없음은 줄의 ✕).
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/recurrence/end_date.dart';
import '../../core/rules/recurrence/repeat_end.dart';
import '../../core/rules/time/wall_clock.dart';
import '../quick_date/date_layout.dart';
import '../quick_date/month_calendar.dart';
import 'repeat_strings.dart' as rs;
import 'wheel.dart';

/// 「취소」·바깥 누르기면 null. [taskDate] 는 할 일 날짜(그보다 이른 날은 못 고른다 §5.9.3), [current] 는 지금 정한 값.
Future<RepeatEnd?> showRepeatEndDialog(
  BuildContext context, {
  required String rule,
  required DateTime taskDate,
  required int currentYear,
  RepeatEnd? current,
}) => showDialog<RepeatEnd>(
  context: context,
  builder: (_) => _RepeatEndDialog(
    rule: rule,
    taskDate: startOfDay(taskDate),
    currentYear: currentYear,
    current: current,
  ),
);

class _RepeatEndDialog extends StatefulWidget {
  const _RepeatEndDialog({
    required this.rule,
    required this.taskDate,
    required this.currentYear,
    required this.current,
  });

  final String rule;
  final DateTime taskDate;
  final int currentYear;
  final RepeatEnd? current;

  @override
  State<_RepeatEndDialog> createState() => _RepeatEndDialogState();
}

class _RepeatEndDialogState extends State<_RepeatEndDialog> {
  late bool _byCount = widget.current is RepeatEndCount;
  late int _count = switch (widget.current) {
    RepeatEndCount(:final count) => count.clamp(repeatCountMin, repeatCountMax),
    _ => repeatCountMin,
  };
  late DateTime _date = _initialDate();
  late DateTime _month = DateTime.utc(_date.year, _date.month);

  DateTime _initialDate() {
    final current = widget.current;
    final date = suggestEndDate(
      widget.rule,
      widget.taskDate,
      existing: current is RepeatEndDate ? current.date : null,
    );
    return date.isBefore(widget.taskDate) ? widget.taskDate : date;
  }

  Widget _tab(String name, bool byCount) {
    final selected = _byCount == byCount;
    void select() => setState(() => _byCount = byCount);
    return Semantics(
      label: name,
      button: true,
      selected: selected,
      onTap: select,
      excludeSemantics: true,
      child: InkWell(
        onTap: select,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
          child: Text(
            name,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: selected ? appPrimaryColor : dateFaintColor,
              decoration: selected ? TextDecoration.underline : null,
              decorationColor: appPrimaryColor,
              decorationThickness: 2,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    insetPadding: const EdgeInsets.all(datePadding),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: dateDialogWidth),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              children: [
                _tab(rs.endByDateTab, false),
                _tab(rs.endByCountTab, true),
              ],
            ),
            if (_byCount)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: datePadding),
                child: Row(
                  children: [
                    Expanded(
                      child: Wheel(
                        name: rs.countWheelName,
                        looping: true,
                        items: [
                          for (var n = repeatCountMin; n <= repeatCountMax; n++)
                            '$n',
                        ],
                        index: _count - repeatCountMin,
                        onChanged: (i) =>
                            setState(() => _count = repeatCountMin + i),
                      ),
                    ),
                    const Expanded(child: Center(child: Text(rs.countLabel))),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: MonthCalendar(
                  month: _month,
                  currentYear: widget.currentYear,
                  selected: {_date},
                  accent: widget.taskDate,
                  isDisabled: (day) => day.isBefore(widget.taskDate),
                  onDay: (day) => setState(() => _date = day),
                  onMonth: (month) => setState(() => _month = month),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(str.dialogCancel),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop<RepeatEnd>(
                    _byCount ? RepeatEndCount(_count) : RepeatEndDate(_date),
                  ),
                  child: const Text(str.confirmButton),
                ),
                const SizedBox(width: datePadding),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}
