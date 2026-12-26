/// 날짜·반복·알림 화면의 가는 선 그림. 직접 그린 것이고 원본의 그림 파일을 쓰지 않는다 (CLAUDE.md §6).
///
/// 24×24 칸에 그려 [LineIcon.size] 로 늘인다. 장식이라 접근성 이름은 부르는 쪽 단추가 단다.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';

enum LineGlyph {
  close,
  check,
  chevronLeft,
  chevronRight,
  chevronDown,
  clock,
  keyboard,
  repeat,
  repeatEnd,

  /// 알림 시계 (캡처 `30c`·`46`).
  alarm,

  /// 달력 칸 모양. 안의 글은 [LineIcon.text] (날짜 숫자·「Mo」).
  calendarText,
  calendarPick,
  calendarSkip,
  calendarClear,
  sunrise,
  moon,
  noTime,
  plusTime,
  minusTime,
  blank,
}

class LineIcon extends StatelessWidget {
  const LineIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    required this.color,
    this.stroke = 1.8,
    this.text,
  });

  final LineGlyph glyph;
  final double size;
  final Color color;

  /// 24×24 칸에서의 선 굵기.
  final double stroke;

  /// [LineGlyph.calendarText] 안의 글.
  final String? text;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _LinePainter(glyph, color, stroke, text)),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.glyph, this.color, this.stroke, this.text);

  final LineGlyph glyph;
  final Color color;
  final double stroke;
  final String? text;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), pen);
    void poly(List<Offset> points) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, pen);
    }

    void box() {
      canvas.drawRRect(
        RRect.fromLTRBR(3, 3.5, 21, 21, const Radius.circular(4.5)),
        pen,
      );
      line(3, 8.5, 21, 8.5);
    }

    // 위·아래 두 화살표가 도는 모양. [open] 이면 오른쪽 아래를 비운다 (배지 자리).
    void loop({bool open = false}) {
      canvas.drawPath(
        Path()
          ..moveTo(4, 12.5)
          ..lineTo(4, 11)
          ..arcToPoint(const Offset(9, 6), radius: const Radius.circular(5))
          ..lineTo(19, 6),
        pen,
      );
      poly(const [Offset(16.5, 3.2), Offset(19.4, 6), Offset(16.5, 8.8)]);
      final back = Path();
      if (open) {
        back.moveTo(12, 18);
      } else {
        back
          ..moveTo(20, 11.5)
          ..lineTo(20, 13)
          ..arcToPoint(const Offset(15, 18), radius: const Radius.circular(5));
      }
      back.lineTo(5, 18);
      canvas.drawPath(back, pen);
      poly(const [Offset(7.5, 15.2), Offset(4.6, 18), Offset(7.5, 20.8)]);
    }

    switch (glyph) {
      case LineGlyph.close:
        line(5, 5, 19, 19);
        line(19, 5, 5, 19);
      case LineGlyph.check:
        poly(const [Offset(4.5, 13), Offset(9.5, 19), Offset(19.5, 4.5)]);
      case LineGlyph.chevronLeft:
        poly(const [Offset(15, 5.5), Offset(8.5, 12), Offset(15, 18.5)]);
      case LineGlyph.chevronRight:
        poly(const [Offset(9, 5.5), Offset(15.5, 12), Offset(9, 18.5)]);
      case LineGlyph.chevronDown:
        poly(const [Offset(5.5, 9), Offset(12, 15.5), Offset(18.5, 9)]);
      case LineGlyph.clock:
        canvas.drawCircle(const Offset(12, 12), 9, pen);
        poly(const [Offset(12, 7), Offset(12, 12), Offset(16, 12)]);
      case LineGlyph.keyboard:
        canvas.drawRRect(
          RRect.fromLTRBR(2.5, 5.5, 21.5, 18.5, const Radius.circular(2.5)),
          pen,
        );
        for (final x in const [6.5, 10.2, 13.8, 17.5]) {
          canvas.drawCircle(Offset(x, 9.5), 0.9, fill);
          canvas.drawCircle(Offset(x, 12.3), 0.9, fill);
        }
        line(8, 15.5, 16, 15.5);
      case LineGlyph.alarm:
        canvas.drawCircle(const Offset(12, 13), 7.5, pen);
        poly(const [Offset(12, 9), Offset(12, 13), Offset(15, 13)]);
        line(3, 6.5, 6.5, 3.5);
        line(17.5, 3.5, 21, 6.5);
        line(6.8, 18.7, 5, 21);
        line(17.2, 18.7, 19, 21);
      case LineGlyph.repeat:
        loop();
      case LineGlyph.repeatEnd:
        loop(open: true);
        line(16, 15, 21, 20);
        line(21, 15, 16, 20);
      case LineGlyph.calendarText:
        box();
        final label = TextPainter(
          text: TextSpan(
            text: text ?? '',
            style: TextStyle(
              fontFamily: appFontFamily,
              fontSize: 9.5,
              height: 1,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(
          canvas,
          Offset(12 - label.width / 2, 14.8 - label.height / 2),
        );
        label.dispose();
      case LineGlyph.calendarPick:
        box();
        // 윗줄 셋, 아랫줄 둘 (캡처 `31`).
        for (final (x, y) in const [
          (7.5, 12.8),
          (12.0, 12.8),
          (16.5, 12.8),
          (7.5, 17.0),
          (12.0, 17.0),
        ]) {
          canvas.drawCircle(Offset(x, y), 1.2, fill);
        }
      case LineGlyph.calendarSkip:
        box();
        line(8, 14.8, 16, 14.8);
        poly(const [Offset(13, 11.8), Offset(16, 14.8), Offset(13, 17.8)]);
      case LineGlyph.calendarClear:
        box();
        line(9, 12, 15, 18);
        line(15, 12, 9, 18);
      case LineGlyph.sunrise:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 17.5), radius: 6),
          math.pi * 0.83,
          math.pi * 1.34,
          false,
          pen,
        );
        line(4.5, 21.5, 19.5, 21.5);
        line(12, 8.5, 12, 2);
        poly(const [Offset(9, 5), Offset(12, 2), Offset(15, 5)]);
        line(2, 16.5, 3.2, 16.5);
        line(20.8, 16.5, 22, 16.5);
        line(5, 10.5, 5.8, 11.3);
        line(19, 10.5, 18.2, 11.3);
      case LineGlyph.moon:
        canvas.drawPath(
          Path()
            ..moveTo(12, 3)
            ..arcToPoint(
              const Offset(21, 15),
              radius: const Radius.circular(9.4),
              clockwise: false,
              largeArc: true,
            )
            ..arcToPoint(const Offset(12, 3), radius: const Radius.circular(8)),
          pen,
        );
      case LineGlyph.noTime:
        canvas.drawCircle(const Offset(12, 12), 9, pen);
        line(5.8, 5.8, 18.2, 18.2);
      case LineGlyph.plusTime:
      case LineGlyph.minusTime:
        canvas.drawCircle(const Offset(12, 12), 9, pen);
        line(8, 12, 16, 12);
        if (glyph == LineGlyph.plusTime) {
          line(12, 8, 12, 16);
        }
      case LineGlyph.blank:
        canvas.drawCircle(const Offset(12, 12), 9, pen);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.stroke != stroke ||
      old.text != text;
}
