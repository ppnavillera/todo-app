/// 반복 종료 창 — spec.md §5.9.3, 원본 캡처 `40`·`40b`. 고른 값만 돌려준다 (끝 없음은 줄의 ✕).
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/recurrence/end_date.dart';
import '../../core/rules/recurrence/repeat_end.dart';
import '../../core/rules/time/wall_clock.dart';
import '../quick_date/date_layout.dart';
import '../quick_date/date_widgets.dart';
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
  barrierColor: popupScrimColor,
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
    RepeatEndCount(:final count) => count,
    _ => repeatCountMin,
  };

  /// 바퀴의 횟수. 고를 수 있는 것은 2~200 이고, 처음 값이 그 밖(남은 1회 등)이면 그 값도 넣어 보인다.
  late final List<int> _counts = [
    if (_count < repeatCountMin) _count,
    for (var n = repeatCountMin; n <= repeatCountMax; n++) n,
    if (_count > repeatCountMax) _count,
  ];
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

  RepeatEnd get _result =>
      _byCount ? RepeatEndCount(_count) : RepeatEndDate(_date);

  Widget _tab(String name, bool byCount) => UnderlineTab(
    name: name,
    selected: _byCount == byCount,
    onTap: () => setState(() => _byCount = byCount),
  );

  @override
  Widget build(BuildContext context) => DateDialog(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 16, 11, 0),
            child: Wrap(
              children: [
                _tab(rs.endByDateTab, false),
                _tab(rs.endByCountTab, true),
              ],
            ),
          ),
          if (_byCount)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 85,
                  child: Wheel(
                    name: rs.countWheelName,
                    looping: true,
                    items: [for (final n in _counts) '$n'],
                    index: _counts.indexOf(_count),
                    onChanged: (i) => setState(() => _count = _counts[i]),
                  ),
                ),
                const SizedBox(
                  width: 85,
                  child: Center(
                    child: Text(
                      rs.countLabel,
                      style: TextStyle(fontSize: 18, color: wheelCenterColor),
                    ),
                  ),
                ),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: MonthCalendar(
                month: _month,
                currentYear: widget.currentYear,
                titleInset: 6,
                selected: {_date},
                accent: widget.taskDate,
                isDisabled: (day) => day.isBefore(widget.taskDate),
                onDay: (day) => setState(() => _date = day),
                onMonth: (month) => setState(() => _month = month),
              ),
            ),
          DialogActions(
            actions: [
              (str.dialogCancel, () => Navigator.of(context).pop()),
              (
                str.confirmButton,
                () => Navigator.of(context).pop<RepeatEnd>(_result),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
