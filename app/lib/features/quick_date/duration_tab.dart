/// 「지속 시간」 탭 — spec.md §4.5, 원본 캡처 `34`. 값은 [DurationFields] 로 받고 바뀐 값을 돌려준다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../core/rules/schedule/duration_fields.dart';
import '../../core/rules/time/wall_clock.dart';
import 'date_layout.dart';
import 'date_strings.dart' as ds;
import 'date_widgets.dart';
import 'korean_time_picker.dart';
import 'month_calendar.dart';

class DurationTab extends StatefulWidget {
  const DurationTab({
    super.key,
    required this.fields,
    required this.today,
    required this.locked,
    required this.onChanged,
    required this.onOpenSettings,
  });

  final DurationFields fields;
  final DateTime today;

  /// Pro 가 아니면 잠긴다 (§4.1).
  final bool locked;
  final ValueChanged<DurationFields> onChanged;
  final VoidCallback onOpenSettings;

  @override
  State<DurationTab> createState() => _DurationTabState();
}

class _DurationTabState extends State<DurationTab> {
  /// 달력을 연 쪽: 시작이면 false, 끝이면 true. 닫혀 있으면 null.
  bool? _picking;
  late DateTime _month;

  void _openCalendar(bool end) {
    final day = end ? widget.fields.end : widget.fields.start;
    setState(() {
      _picking = _picking == end ? null : end;
      _month = DateTime.utc(day.year, day.month);
    });
  }

  Future<void> _pickTime(bool end) async {
    final fields = widget.fields;
    final minute = await pickTimeOfDay(
      context,
      initialMinute: end ? fields.endMinute : fields.startMinute,
    );
    if (minute == null || !mounted) {
      return;
    }
    widget.onChanged(
      end
          ? widget.fields.withEndMinute(minute)
          : widget.fields.withStartMinute(minute),
    );
  }

  Widget _valueText(String text) => Text(
    text,
    style: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      color: appPrimaryColor.withValues(
        alpha: widget.locked ? lockedOpacity : 1,
      ),
    ),
  );

  /// 누를 수 있는 값 하나. 잠겼으면 흐리고 누를 수 없다.
  Widget _value(String name, String text, VoidCallback onTap) {
    final tap = widget.locked ? null : onTap;
    return Semantics(
      label: '$name $text',
      button: true,
      enabled: !widget.locked,
      onTap: tap,
      excludeSemantics: true,
      child: InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: _valueText(text),
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) => Container(
    padding: const EdgeInsets.all(datePadding),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(dateCardRadius),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );

  Widget _faint(String text) =>
      Text(text, style: const TextStyle(fontSize: 12, color: dateFaintColor));

  String _relative(DateTime day) {
    final today = startOfDay(widget.today);
    if (startOfDay(day) == today) return ds.quickToday;
    if (startOfDay(day) == addDays(today, 1)) return ds.quickTomorrow;
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final fields = widget.fields;
    final year = widget.today.year;
    final length = fields.allDay
        ? addDays(fields.end, 1).difference(fields.start)
        : fields.end.difference(fields.start);
    final subtitle = fields.isValid
        ? ds.durationLength(length, allDay: fields.allDay)
        : ds.endBeforeStart;
    final sameDay = startOfDay(fields.start) == startOfDay(fields.end);

    final dateCard = _card([
      const ExcludeSemantics(child: Text(ds.dateCard)),
      _value(
        ds.startDateName,
        ds.durationDayText(fields.start, year),
        () => _openCalendar(false),
      ),
      _value(
        ds.endDateName,
        ds.durationDayText(fields.end, year),
        () => _openCalendar(true),
      ),
      _faint(sameDay || !fields.isValid ? _relative(fields.start) : subtitle),
    ]);
    // 시작과 끝은 한 줄이고 따로 누른다 (캡처 `34`). 칸이 좁으면 줄여서 보인다.
    final timeCard = fields.allDay
        ? null
        : _card([
            const ExcludeSemantics(child: Text(ds.timeCard)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  _value(
                    ds.startTimeName,
                    ds.timeText(fields.start),
                    () => _pickTime(false),
                  ),
                  ExcludeSemantics(child: _valueText(' - ')),
                  _value(
                    ds.endTimeName,
                    ds.timeText(fields.end),
                    () => _pickTime(true),
                  ),
                ],
              ),
            ),
            if (fields.isValid) _faint(subtitle),
          ]);

    void toggle(bool value) => widget.onChanged(fields.withAllDay(value));
    final picking = _picking;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: dateCard),
              if (timeCard != null) ...[
                const SizedBox(width: 8),
                Expanded(child: timeCard),
              ],
            ],
          ),
        ),
        if (!fields.isValid)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              ds.endBeforeStart,
              style: TextStyle(color: dateDeleteColor),
            ),
          ),
        if (picking != null && !widget.locked) ...[
          const SizedBox(height: 8),
          MonthCalendar(
            month: _month,
            currentYear: year,
            today: widget.today,
            selected: {startOfDay(picking ? fields.end : fields.start)},
            onDay: (day) {
              setState(() => _picking = null);
              widget.onChanged(
                picking ? fields.withEndDay(day) : fields.withStartDay(day),
              );
            },
            onMonth: (month) => setState(() => _month = month),
          ),
        ],
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(dateCardRadius),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SwitchRow(
              title: ds.allDaySwitch,
              value: fields.allDay,
              onChanged: widget.locked ? null : toggle,
            ),
          ),
        ),
        if (widget.locked) ...[
          const Padding(
            padding: EdgeInsets.all(datePadding),
            child: Text(ds.proRequired, textAlign: TextAlign.center),
          ),
          Semantics(
            label: ds.openSettings,
            button: true,
            onTap: widget.onOpenSettings,
            excludeSemantics: true,
            child: FilledButton(
              onPressed: widget.onOpenSettings,
              child: const Text(ds.openSettings),
            ),
          ),
        ],
      ],
    );
  }
}
