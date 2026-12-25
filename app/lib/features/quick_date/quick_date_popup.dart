/// 빠른 지정 팝업(S9)과 기본·고급 모드 전환(S9-2) — spec.md §5.6, 원본 캡처 `31`.
///
/// 누른 것을 돌려주기만 한다. 저장·「날짜 선택」 시트·건너뛰기·삭제는 부르는 쪽이 한다. 길게 눌러 여는 화면은 없다(사람 결정: 전환 단추).
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../core/clock/clock.dart';
import '../../core/clock/time_zones.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_date/quick_date.dart';
import '../../core/rules/quick_date/quick_date_popup.dart';
import 'date_layout.dart';
import 'date_strings.dart' as ds;

/// 팝업의 결과. 바깥 누르기·뒤로, 그리고 값이 지금과 같으면 null.
sealed class QuickDateChoice {
  const QuickDateChoice();
}

/// 날짜·시각을 바꾼다.
class QuickDateApply extends QuickDateChoice {
  const QuickDateApply(this.date);

  final DateSpec date;
}

/// 「날짜 선택」: 달력 시트를 연다.
class QuickDateOpenCalendar extends QuickDateChoice {
  const QuickDateOpenCalendar();
}

/// 「반복 건너뛰기」.
class QuickDateSkipRepeat extends QuickDateChoice {
  const QuickDateSkipRepeat();
}

/// 「삭제」: 날짜를 지운다.
class QuickDateClear extends QuickDateChoice {
  const QuickDateClear();
}

/// [onModeChanged] 는 모드 전환 단추를 누를 때마다 부른다(설정 저장은 부르는 쪽). 팝업은 닫히지 않는다.
Future<QuickDateChoice?> showQuickDatePopup(
  BuildContext context, {
  required DateSpec current,
  required QuickDateMode mode,
  required bool canSkip,
  required Clock clock,
  required TimeZones zones,
  required ValueChanged<QuickDateMode> onModeChanged,
  WeekStartDay weekStart = defaultWeekStartDay,
  SmartTimeSettings smartTimes = const SmartTimeSettings(),
}) => showDialog<QuickDateChoice>(
  context: context,
  builder: (_) => _QuickDatePopup(
    current: current,
    mode: mode,
    canSkip: canSkip,
    clock: clock,
    zones: zones,
    onModeChanged: onModeChanged,
    weekStart: weekStart,
    smartTimes: smartTimes,
  ),
);

class _QuickDatePopup extends StatefulWidget {
  const _QuickDatePopup({
    required this.current,
    required this.mode,
    required this.canSkip,
    required this.clock,
    required this.zones,
    required this.onModeChanged,
    required this.weekStart,
    required this.smartTimes,
  });

  final DateSpec current;
  final QuickDateMode mode;
  final bool canSkip;
  final Clock clock;
  final TimeZones zones;
  final ValueChanged<QuickDateMode> onModeChanged;
  final WeekStartDay weekStart;
  final SmartTimeSettings smartTimes;

  @override
  State<_QuickDatePopup> createState() => _QuickDatePopupState();
}

class _QuickDatePopupState extends State<_QuickDatePopup> {
  late QuickDateMode _mode = widget.mode;

  String _text(QuickCell cell) => switch (cell.kind) {
    QuickCellKind.date => switch (cell.value) {
      'today' => ds.quickToday,
      'tomorrow' => ds.quickTomorrow,
      'nextMonday' => ds.quickNextMonday,
      'pick' => ds.pickDate,
      _ => ds.deleteButton,
    },
    QuickCellKind.repeat => ds.skipRepeat,
    QuickCellKind.time =>
      cell.value == 'none'
          ? ds.noTime
          : ds.clockText(timeCellMinute(cell.value, widget.smartTimes)),
    QuickCellKind.relative => ds.relativeText(relativeCellMinutes(cell.value)),
    QuickCellKind.none || QuickCellKind.smartTime => '',
  };

  IconData _icon(QuickCell cell) => switch (cell.kind) {
    QuickCellKind.date => switch (cell.value) {
      'today' => Icons.today,
      'tomorrow' => Icons.wb_twilight,
      'nextMonday' => Icons.next_week_outlined,
      'pick' => Icons.calendar_month_outlined,
      _ => Icons.event_busy_outlined,
    },
    QuickCellKind.repeat => Icons.redo,
    QuickCellKind.time =>
      cell.value == 'none' ? Icons.timer_off_outlined : Icons.schedule,
    QuickCellKind.relative =>
      relativeCellMinutes(cell.value) > 0
          ? Icons.add_circle_outline
          : Icons.remove_circle_outline,
    QuickCellKind.none || QuickCellKind.smartTime => Icons.circle_outlined,
  };

  void _press(QuickCell cell) {
    final choice = switch (cell.value) {
      'pick' => const QuickDateOpenCalendar(),
      'skip' => const QuickDateSkipRepeat(),
      'clear' => const QuickDateClear(),
      _ => _apply(cell),
    };
    Navigator.of(context).pop<QuickDateChoice>(choice);
  }

  /// 새 값이 지금과 같으면 null (§5.6 같으면 아무것도 하지 않는다).
  QuickDateApply? _apply(QuickCell cell) {
    final next = quickCellDate(
      cell,
      current: widget.current,
      now: widget.clock.now(),
      zones: widget.zones,
      weekStart: widget.weekStart,
      smartTimes: widget.smartTimes,
    );
    return next == null || next == widget.current ? null : QuickDateApply(next);
  }

  void _switchMode() {
    final next = _mode == QuickDateMode.basic
        ? QuickDateMode.advanced
        : QuickDateMode.basic;
    setState(() => _mode = next);
    widget.onModeChanged(next);
  }

  Widget _cell(QuickCell cell) {
    final enabled = quickCellEnabled(
      cell,
      current: widget.current,
      canSkip: widget.canSkip,
    );
    final text = _text(cell);
    final tap = enabled ? () => _press(cell) : null;
    return Semantics(
      label: text,
      button: true,
      enabled: enabled,
      onTap: tap,
      excludeSemantics: true,
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(dateCardRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _icon(cell),
                size: 30,
                color: enabled ? appPrimaryColor : dateFaintColor,
              ),
              const SizedBox(height: 6),
              Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: popupIconColor),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cells = popupCells(_mode);
    final columns = _mode == QuickDateMode.basic ? 3 : 4;
    final switchName = _mode == QuickDateMode.basic
        ? ds.toAdvancedMode
        : ds.toBasicMode;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(datePadding),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: dateDialogWidth),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var row = 0; row < cells.length; row += columns)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = row; i < row + columns; i++)
                      Expanded(
                        child: i < cells.length
                            ? _cell(cells[i])
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              Semantics(
                label: switchName,
                button: true,
                onTap: _switchMode,
                excludeSemantics: true,
                child: TextButton(
                  onPressed: _switchMode,
                  child: Text(switchName),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
