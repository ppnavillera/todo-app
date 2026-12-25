/// 12시간제 한국어 시각 창 (§4.5, 원본 캡처 `33`·`68`). 처음은 시계판이고 왼쪽 아래 단추로 휠 입력과 오간다.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../repeat/wheel.dart';
import 'date_layout.dart';
import 'date_strings.dart' as ds;
import 'date_widgets.dart';
import 'line_icons.dart';

/// 고른 시각(0시부터의 분). 취소면 null.
Future<int?> pickTimeOfDay(
  BuildContext context, {
  required int initialMinute,
}) => showDialog<int>(
  context: context,
  barrierColor: popupScrimColor,
  builder: (_) => _TimeDialog(initialMinute: initialMinute),
);

/// 시계판의 지름, 숫자가 놓이는 반지름, 고른 숫자 원의 지름 (캡처 `33`).
const double _dialSize = 256;
const double _numberRadius = 104;
const double _knobSize = 40;

String _two(int value) => value.toString().padLeft(2, '0');

class _TimeDialog extends StatefulWidget {
  const _TimeDialog({required this.initialMinute});

  final int initialMinute;

  @override
  State<_TimeDialog> createState() => _TimeDialogState();
}

class _TimeDialogState extends State<_TimeDialog> {
  late int _hour24 = widget.initialMinute ~/ 60;
  late int _minute = widget.initialMinute % 60;

  /// 휠 입력인가.
  bool _wheels = false;

  /// 시계판이 지금 고르는 것: 분이면 true.
  bool _pickingMinute = false;

  int get _hour12 => _hour24 % 12 == 0 ? 12 : _hour24 % 12;
  bool get _pm => _hour24 >= 12;

  void _setHour12(int hour) => _hour24 = hour % 12 + (_pm ? 12 : 0);
  void _setPm(bool pm) =>
      setState(() => _hour24 = _hour24 % 12 + (pm ? 12 : 0));

  /// 시계판의 [position] 을 누르거나 끈 것. 12시 방향에서 시계 방향의 각이 값이다.
  void _pointAt(Offset position) {
    final from = position - const Offset(_dialSize / 2, _dialSize / 2);
    final turn = (math.atan2(from.dx, -from.dy) / (2 * math.pi)) % 1;
    setState(() {
      if (_pickingMinute) {
        _minute = (turn * 60).round() % 60;
      } else {
        _setHour12((turn * 12).round() % 12);
      }
    });
  }

  /// 시를 고르고 손을 떼면 분으로 넘어간다.
  void _release() => setState(() => _pickingMinute = true);

  void _step(int delta) => setState(() {
    if (_pickingMinute) {
      _minute = (_minute + delta) % 60;
    } else {
      _setHour12((_hour12 + delta) % 12);
    }
  });

  Widget _digits(String name, String text, bool minute) {
    final selected = _pickingMinute == minute;
    void select() => setState(() => _pickingMinute = minute);
    return Semantics(
      label: '$name $text',
      button: true,
      selected: selected,
      onTap: select,
      excludeSemantics: true,
      child: InkWell(
        onTap: select,
        child: SizedBox(
          width: 72,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 40,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: appPrimaryColor.withValues(alpha: selected ? 1 : 0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _half(String name, bool pm) {
    final selected = _pm == pm;
    return Semantics(
      label: name,
      button: true,
      selected: selected,
      onTap: () => _setPm(pm),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => _setPm(pm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          child: Text(
            name,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: appPrimaryColor.withValues(alpha: selected ? 1 : 0.6),
            ),
          ),
        ),
      ),
    );
  }

  /// 「04 : 00」과 오른쪽의 오전·오후.
  Widget _header() => SizedBox(
    height: 50,
    child: Row(
      children: [
        const Spacer(flex: 100),
        _digits(ds.hourName, _two(_hour12), false),
        ExcludeSemantics(
          child: Text(
            ':',
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w700,
              color: appPrimaryColor.withValues(alpha: 0.6),
            ),
          ),
        ),
        _digits(ds.minuteName, _two(_minute), true),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [_half(ds.am, false), _half(ds.pm, true)],
        ),
        const Spacer(flex: 90),
      ],
    ),
  );

  /// 시계판의 값을 [delta] 만큼 옮긴 글.
  String _dialValue(int delta) {
    if (_pickingMinute) {
      return '${_two((_minute + delta) % 60)}${ds.minuteName}';
    }
    final hour = (_hour12 + delta) % 12;
    return '${hour == 0 ? 12 : hour}${ds.hourName}';
  }

  Widget _dial() => Semantics(
    label: ds.dialName,
    value: _dialValue(0),
    increasedValue: _dialValue(1),
    decreasedValue: _dialValue(-1),
    onIncrease: () => _step(1),
    onDecrease: () => _step(-1),
    excludeSemantics: true,
    child: Center(
      child: GestureDetector(
        key: const ValueKey('time-dial'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          _pointAt(details.localPosition);
          _release();
        },
        onPanStart: (details) => _pointAt(details.localPosition),
        onPanUpdate: (details) => _pointAt(details.localPosition),
        onPanEnd: (_) => _release(),
        child: CustomPaint(
          size: const Size.square(_dialSize),
          painter: _DialPainter(
            minute: _pickingMinute,
            value: _pickingMinute ? _minute : _hour12,
          ),
        ),
      ),
    ),
  );

  Widget _wheelColumn(Widget child) => SizedBox(width: 64, child: child);

  Widget _wheelRow() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _wheelColumn(
        Wheel(
          name: ds.hourName,
          looping: true,
          items: [for (var h = 1; h <= 12; h++) _two(h)],
          index: _hour12 - 1,
          onChanged: (i) => setState(() => _setHour12(i + 1)),
        ),
      ),
      const SizedBox(
        width: 14,
        child: ExcludeSemantics(
          child: Text(
            ':',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, color: wheelCenterColor),
          ),
        ),
      ),
      _wheelColumn(
        Wheel(
          name: ds.minuteName,
          looping: true,
          items: [for (var m = 0; m < 60; m++) _two(m)],
          index: _minute,
          onChanged: (i) => setState(() => _minute = i),
        ),
      ),
      const SizedBox(width: 10),
      _wheelColumn(
        Wheel(
          name: ds.amPmName,
          items: const [ds.am, ds.pm],
          index: _pm ? 1 : 0,
          onChanged: (i) => _setPm(i == 1),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final width = math.min(
      dateDialogWidth,
      MediaQuery.sizeOf(context).width - 2 * dialogSideMargin,
    );
    return DateDialog(
      // 낮은 화면에서는 줄여서 보인다 (끌어서 넘기면 시계판의 끌기와 겹친다).
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 22, 24, 0),
                child: Text(
                  ds.timeRow,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_wheels) ...[
                const SizedBox(height: 13),
                _wheelRow(),
              ] else ...[
                const SizedBox(height: 15),
                _header(),
                const SizedBox(height: 24),
                _dial(),
                const SizedBox(height: 18),
              ],
              DialogActions(
                leading: LineIconButton(
                  _wheels ? LineGlyph.clock : LineGlyph.keyboard,
                  name: _wheels ? ds.useDial : ds.useWheels,
                  color: dateFaintColor,
                  size: 24,
                  onTap: () => setState(() => _wheels = !_wheels),
                ),
                actions: [
                  (str.dialogCancel, () => Navigator.of(context).pop()),
                  (
                    str.confirmButton,
                    () => Navigator.of(context).pop(_hour24 * 60 + _minute),
                  ),
                ],
              ),
              const SizedBox(height: 3),
            ],
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({required this.minute, required this.value});

  final bool minute;

  /// 분이면 0~59, 시면 1~12.
  final int value;

  static Offset _at(double turn) {
    final angle = turn * 2 * math.pi;
    return Offset(
      _dialSize / 2 + _numberRadius * math.sin(angle),
      _dialSize / 2 - _numberRadius * math.cos(angle),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    const center = Offset(_dialSize / 2, _dialSize / 2);
    canvas.drawCircle(center, _dialSize / 2, Paint()..color = dialBackground);
    final turn = minute ? value / 60 : (value % 12) / 12;
    final knob = _at(turn);
    final blue = Paint()
      ..color = appPrimaryColor
      ..strokeWidth = 1.5;
    canvas
      ..drawLine(center, knob, blue)
      ..drawCircle(center, 3, blue)
      ..drawCircle(knob, _knobSize / 2, blue);
    for (var i = 0; i < 12; i++) {
      final number = minute ? i * 5 : (i == 0 ? 12 : i);
      final selected = number == value;
      final label = TextPainter(
        text: TextSpan(
          text: minute ? _two(number) : '$number',
          style: TextStyle(
            fontFamily: appFontFamily,
            fontSize: 14,
            color: selected ? Colors.white : popupTextColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, _at(i / 12) - label.size.center(Offset.zero));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.minute != minute || old.value != value;
}
