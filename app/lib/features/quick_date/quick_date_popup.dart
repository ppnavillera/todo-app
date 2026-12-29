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
import '../../core/rules/time/wall_clock.dart';
import 'date_layout.dart';
import 'date_strings.dart' as ds;
import 'date_widgets.dart';
import 'line_icons.dart';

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

/// 여러 할 일을 고른 팝업([showQuickDatePopup] 의 `many`)에서 누른 날짜·시각 칸. 값은 할 일마다 따로 계산한다.
class QuickDateCellPicked extends QuickDateChoice {
  const QuickDateCellPicked(this.cell);

  final QuickCell cell;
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
  Widget? banner,
  bool many = false,
  bool? canClear,
}) => showDialog<QuickDateChoice>(
  context: context,
  barrierColor: popupScrimColor,
  builder: (_) => _QuickDatePopup(
    current: current,
    mode: mode,
    canSkip: canSkip,
    clock: clock,
    zones: zones,
    onModeChanged: onModeChanged,
    weekStart: weekStart,
    smartTimes: smartTimes,
    banner: banner,
    many: many,
    canClear: canClear,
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
    this.banner,
    this.many = false,
    this.canClear,
  });

  final bool many;
  final bool? canClear;
  final DateSpec current;
  final QuickDateMode mode;
  final bool canSkip;
  final Clock clock;
  final TimeZones zones;
  final ValueChanged<QuickDateMode> onModeChanged;
  final WeekStartDay weekStart;
  final SmartTimeSettings smartTimes;

  /// 팝업 맨 위에 보이는 것 (부르는 쪽의 동기화 안내: 팝업이 목록의 안내 줄을 가린다).
  final Widget? banner;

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

  LineGlyph _glyph(QuickCell cell) => switch (cell.kind) {
    QuickCellKind.date => switch (cell.value) {
      'today' || 'nextMonday' => LineGlyph.calendarText,
      'tomorrow' => LineGlyph.sunrise,
      'pick' => LineGlyph.calendarPick,
      _ => LineGlyph.calendarClear,
    },
    QuickCellKind.repeat => LineGlyph.calendarSkip,
    QuickCellKind.time =>
      cell.value == 'none' ? LineGlyph.noTime : LineGlyph.clock,
    QuickCellKind.relative =>
      relativeCellMinutes(cell.value) > 0
          ? LineGlyph.plusTime
          : LineGlyph.minusTime,
    QuickCellKind.none || QuickCellKind.smartTime => LineGlyph.blank,
  };

  /// 달력 칸 그림 안의 글: 「오늘」은 오늘의 날짜, 「다음 월요일」은 「Mo」 (캡처 `31`).
  String? _glyphText(QuickCell cell) => switch (cell.value) {
    'today' => '${wallOf(widget.clock.now(), widget.zones.appZone).day}',
    'nextMonday' => 'Mo',
    _ => null,
  };

  void _press(QuickCell cell) {
    final choice = switch (cell.value) {
      'pick' => const QuickDateOpenCalendar(),
      'skip' => const QuickDateSkipRepeat(),
      'clear' => const QuickDateClear(),
      _ when widget.many => QuickDateCellPicked(cell),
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
      canClear: widget.canClear,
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
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LineIcon(
                _glyph(cell),
                size: 34,
                stroke: 1.7,
                color: enabled ? appPrimaryColor : quickDisabledColor,
                text: _glyphText(cell),
              ),
              const SizedBox(height: 10),
              Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: dateFaintColor),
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
    // 두 모드 모두 3열이다 (기본 3×2, 고급 3×4, 5A 계약 0.5).
    const columns = 3;
    final switchName = _mode == QuickDateMode.basic
        ? ds.toAdvancedMode
        : ds.toBasicMode;
    return DateDialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 17, 8, 4),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?widget.banner,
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
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(switchName, style: const TextStyle(fontSize: 13)),
                ),
              ),
            ],
          ),
      ),
    );
  }
}
