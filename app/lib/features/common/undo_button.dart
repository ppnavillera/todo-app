/// ↶ 단추 (§5.11.6·§5.11.7, `6-03`·`6-04`, 6A 결A1): 왼쪽 아래의 글 없는 둥근 단추. 완료·포기·삭제가 같이 쓴다.
///
/// 언제 보이는지와 누르면 무엇을 되돌리는지는 `core/rules/undo` 의 `UndoQueue` 를 가진 쪽이 정한다. 여기는 그리기만 한다.
library;

import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;

/// `6-03` 에서 읽은 색과 지름.
const Color undoButtonColor = Color(0xFFFFB400);
const double undoButtonSize = 48;

class UndoButton extends StatelessWidget {
  const UndoButton({super.key, required this.onUndo});

  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: str.a11yUndo,
    onTap: onUndo,
    excludeSemantics: true,
    child: Material(
      color: undoButtonColor,
      shape: const CircleBorder(),
      elevation: 1,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onUndo,
        child: const SizedBox.square(
          dimension: undoButtonSize,
          child: CustomPaint(painter: _UndoArrowPainter()),
        ),
      ),
    ),
  );
}

/// 왼쪽 촉 → 오른쪽으로 가서 아래로 돌아오는 화살표 (`6-03`).
class _UndoArrowPainter extends CustomPainter {
  const _UndoArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final body = Path()
      ..moveTo(c.dx - 7.5, c.dy - 5)
      ..lineTo(c.dx + 2.5, c.dy - 5)
      ..arcToPoint(
        Offset(c.dx + 2.5, c.dy + 6),
        radius: const Radius.circular(5.5),
      )
      ..lineTo(c.dx - 2, c.dy + 6);
    final head = Path()
      ..moveTo(c.dx - 4, c.dy - 9.5)
      ..lineTo(c.dx - 8.5, c.dy - 5)
      ..lineTo(c.dx - 4, c.dy - 0.5);
    canvas
      ..drawPath(body, paint)
      ..drawPath(head, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 목록 화면 `Stack` 위에 두는 겹침. 「+」 단추와 같은 높이의 왼쪽 아래이고, 단추 밖은 눌림을 막지 않는다.
class UndoButtonLayer extends StatelessWidget {
  const UndoButtonLayer({super.key, required this.onUndo, this.bottomLift = 0});

  /// null 이면 ↶ 를 보이지 않는다.
  final VoidCallback? onUndo;

  /// 아래 여백에 더하는 높이 (좁은 화면의 서랍 맨 아래 줄을 덮지 않게, Q100).
  final double bottomLift;

  @override
  Widget build(BuildContext context) {
    final undo = onUndo;
    return Positioned.fill(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            bottom: 20 + MediaQuery.paddingOf(context).bottom + bottomLift,
          ),
          child: undo == null
              ? const SizedBox.shrink()
              : UndoButton(onUndo: undo),
        ),
      ),
    );
  }
}
