/// 사용자 정의 알림의 바퀴 화면 — spec.md §5.10.2, 원본 캡처 `43`·`43b`·`43c`. 만든 값만 돌려주고 저장하지 않는다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/policies/policies.dart';
import '../../core/rules/reminder_time/reminder_time.dart';
import '../quick_date/date_layout.dart';
import '../quick_date/date_widgets.dart';
import '../repeat/wheel.dart';
import 'reminder_strings.dart' as rm;

/// 시간 지정 바퀴의 일 상한 (원본 바퀴가 60 다음에 0 [확인: 원본 화면 `43`]).
const int _timedMaxDays = 60;

/// 처음 값 [확인: 원본 화면 `43`·`43b`]: 시간 지정 15분, 종일 1일(주) 전 09:00.
const int _timedDefaultMinutes = 15;
const int _allDayDefaultBefore = 1;
const int _allDayDefaultHour = 9;

/// 「완료」면 만든 알림, 「취소」·바깥 누르기면 null. [start]·[due] 는 할 일의 벽시계 값이고 [now] 도 같은 시간대의
/// 벽시계 값이다 (미리보기와 「만료」 판정).
Future<ReminderTrigger?> showReminderCustomDialog(
  BuildContext context, {
  required bool isAllDay,
  required DateTime start,
  required DateTime? due,
  required DateTime now,
}) => showDialog<ReminderTrigger>(
  context: context,
  barrierColor: popupScrimColor,
  builder: (_) => ReminderCustomDialog(
    isAllDay: isAllDay,
    start: start,
    due: due,
    now: now,
  ),
);

class ReminderCustomDialog extends StatefulWidget {
  const ReminderCustomDialog({
    super.key,
    required this.isAllDay,
    required this.start,
    required this.due,
    required this.now,
  });

  final bool isAllDay;
  final DateTime start;
  final DateTime? due;
  final DateTime now;

  @override
  State<ReminderCustomDialog> createState() => _ReminderCustomDialogState();
}

class _ReminderCustomDialogState extends State<ReminderCustomDialog> {
  // 시간 지정.
  int _days = 0;
  int _hours = 0;
  int _minutes = _timedDefaultMinutes;
  bool _relatedEnd = false;

  // 종일.
  bool _byWeek = false;
  int _daysBefore = _allDayDefaultBefore;
  int _weeksBefore = _allDayDefaultBefore;
  int _hour24 = _allDayDefaultHour;
  int _minute = 0;

  ReminderTrigger get _trigger => widget.isAllDay
      ? allDayCustomTrigger(
          daysBefore: _byWeek ? _weeksBefore * 7 : _daysBefore,
          minuteOfDay: _hour24 * 60 + _minute,
        )
      : timedCustomTrigger(
          days: _days,
          hours: _hours,
          minutes: _minutes,
          relatedEnd: _relatedEnd,
        );

  static List<String> _numbers(int count, {int from = 0, int width = 1}) => [
    for (var i = 0; i < count; i++) '${from + i}'.padLeft(width, '0'),
  ];

  /// 바퀴 하나와 그 오른쪽의 단위 글. 숫자가 칸 가운데에 오고 단위는 그 옆이다 (캡처 `43`).
  Widget _unitWheel(
    String name,
    int count,
    int value,
    ValueChanged<int> onChanged,
  ) => Flexible(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 92),
      child: SizedBox(
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 54,
              child: Wheel(
                name: name,
                looping: true,
                items: _numbers(count),
                index: value,
                onChanged: (i) => setState(() => onChanged(i)),
              ),
            ),
            IgnorePointer(
              child: ExcludeSemantics(
                child: Transform.translate(
                  offset: const Offset(27, 0),
                  child: Text(
                    name,
                    style: const TextStyle(fontSize: 14, color: dateFaintColor),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  // 세 칸은 창 가운데보다 왼쪽이다 (캡처 `43`: 숫자 가운데가 창 왼쪽에서 72·163·255).
  Widget _timedWheels() => Padding(
    padding: const EdgeInsets.only(right: 40),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _unitWheel(rm.dayUnit, _timedMaxDays + 1, _days, (v) => _days = v),
        _unitWheel(rm.hourUnit, 24, _hours, (v) => _hours = v),
        _unitWheel(rm.minuteUnit, 60, _minutes, (v) => _minutes = v),
      ],
    ),
  );

  // 칸 너비 104·54·48·58 (캡처 `43b`).
  Widget _allDayWheels() => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 264),
        child: Row(
          children: [
            Expanded(
              flex: 104,
              child: Wheel(
                // 탭에 따라 항목이 달라 새로 만든다.
                key: ValueKey(_byWeek),
                name: rm.daysBeforeWheelName,
                items: [
                  if (_byWeek)
                    for (var n = 0; n <= reminderAllDayCustomMaxWeeks; n++)
                      rm.weeksBeforeText(n)
                  else
                    for (var n = 0; n <= reminderAllDayCustomMaxDays; n++)
                      rm.daysBeforeText(n),
                ],
                index: _byWeek ? _weeksBefore : _daysBefore,
                onChanged: (i) => setState(
                  () => _byWeek ? _weeksBefore = i : _daysBefore = i,
                ),
              ),
            ),
            Expanded(
              flex: 54,
              child: Wheel(
                name: rm.hourUnit,
                looping: true,
                // 12시간제 01~12. 0번이 01 이다.
                items: _numbers(12, from: 1, width: 2),
                index: (_hour24 + 11) % 12,
                onChanged: (i) => setState(
                  () => _hour24 = (i + 1) % 12 + (_hour24 >= 12 ? 12 : 0),
                ),
              ),
            ),
            Expanded(
              flex: 48,
              child: Wheel(
                name: rm.minuteUnit,
                looping: true,
                items: _numbers(60, width: 2),
                index: _minute,
                onChanged: (i) => setState(() => _minute = i),
              ),
            ),
            Expanded(
              flex: 58,
              child: Wheel(
                name: rm.amPmWheelName,
                items: const [rm.am, rm.pm],
                index: _hour24 >= 12 ? 1 : 0,
                onChanged: (i) =>
                    setState(() => _hour24 = _hour24 % 12 + i * 12),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final trigger = _trigger;
    final at = reminderAt(
      trigger,
      start: widget.start,
      due: widget.due,
      isAllDay: widget.isAllDay,
    );
    final expired = at != null && !at.isAfter(widget.now);
    final endAllowed = endAnchorAllowed(
      start: widget.start,
      due: widget.due,
      isAllDay: widget.isAllDay,
    );
    Widget tabs(List<(String, bool, VoidCallback)> items) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Wrap(
        children: [
          for (final (name, selected, onTap) in items)
            UnderlineTab(
              name: name,
              selected: selected,
              onTap: onTap,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
        ],
      ),
    );
    return DateDialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.isAllDay) ...[
              const SizedBox(height: 12),
              tabs([
                (
                  rm.daysTab,
                  !_byWeek,
                  () => setState(() => _byWeek = false),
                ),
                (rm.weeksTab, _byWeek, () => setState(() => _byWeek = true)),
              ]),
            ] else
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 12, 24, 8),
                child: Text(
                  rm.customTitle,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
            if (endAllowed)
              tabs([
                (
                  rm.startBasis,
                  !_relatedEnd,
                  () => setState(() => _relatedEnd = false),
                ),
                (
                  rm.endBasis,
                  _relatedEnd,
                  () => setState(() => _relatedEnd = true),
                ),
              ]),
            Padding(
              padding: widget.isAllDay
                  ? const EdgeInsets.only(bottom: 5)
                  : const EdgeInsets.only(top: 4),
              child: widget.isAllDay ? _allDayWheels() : _timedWheels(),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 34, right: 24),
              child: Text(
                expired ? rm.expired : (at == null ? '' : rm.previewText(at)),
                style: TextStyle(
                  fontSize: 14,
                  color: expired ? dateDeleteColor : popupIconColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            DialogActions(
              actions: [
                (str.dialogCancel, () => Navigator.of(context).pop()),
                (rm.done, () => Navigator.of(context).pop(trigger)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
