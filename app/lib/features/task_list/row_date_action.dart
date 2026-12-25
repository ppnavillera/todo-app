/// 목록 행의 「날짜」 단추 — spec.md §2 S9, 5A 계약(왼쪽 밀기로 「날짜」 하나, 마우스를 올리면 같은 단추). 원본 캡처 `6-02b`.
///
/// 완료·삭제·이동 단추와 끝까지 밀기는 스프린트 6 이 늘린다.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/policies/policies.dart';
import '../quick_date/line_icons.dart';

/// 단추의 폭·높이와 오른쪽 여백. 밀린 줄이 이 폭(+여백)만큼 물러난다.
const double rowDateActionWidth = 88;
const double rowDateActionHeight = 36;
const double _gap = 4;

/// 「날짜」 단추의 주황 (캡처 `6-02b`).
const Color rowDateActionColor = Color(0xFFFF9214);

class RowDateAction extends StatefulWidget {
  const RowDateAction({
    super.key,
    required this.label,
    required this.onDate,
    required this.builder,
  });

  /// 단추의 접근성 이름 (`{제목} 날짜`).
  final String label;
  final VoidCallback onDate;

  /// 줄의 내용. 마우스를 올린 동안에는 겹쳐 놓을 단추를 받는다.
  final Widget Function(BuildContext context, Widget? hover) builder;

  @override
  State<RowDateAction> createState() => _RowDateActionState();
}

class _RowDateActionState extends State<RowDateAction> {
  static const double _extent = rowDateActionWidth + _gap * 2;

  bool _hovered = false;

  /// 줄이 왼쪽으로 물러난 거리 (0 ~ [_extent]).
  double _offset = 0;

  void _close() {
    if (_offset != 0) {
      setState(() => _offset = 0);
    }
  }

  void _press() {
    _close();
    widget.onDate();
  }

  void _drag(DragUpdateDetails details) => setState(() {
    _offset = (_offset - details.delta.dx).clamp(0, _extent);
  });

  void _end(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final open = velocity.abs() >= kMinFlingVelocity
        ? velocity < 0
        : _offset >= _extent * rowSwipeOpenFraction;
    setState(() => _offset = open ? _extent : 0);
  }

  Widget _button() => Semantics(
    container: true,
    button: true,
    label: widget.label,
    onTap: _press,
    excludeSemantics: true,
    child: SizedBox(
      width: rowDateActionWidth,
      height: rowDateActionHeight,
      child: Material(
        color: rowDateActionColor,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _press,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LineIcon(
                LineGlyph.calendarPick,
                size: 18,
                stroke: 1.7,
                color: Colors.white,
              ),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  str.rowDateActionText,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(fontSize: 14, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final open = _offset > 0;
    return TapRegion(
      // 줄 밖을 누르거나 다른 줄을 밀기 시작하면 닫는다.
      onTapOutside: (_) => _close(),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          // 접근성 동작(좌우 스크롤)은 만들지 않는다.
          excludeFromSemantics: true,
          onHorizontalDragUpdate: _drag,
          onHorizontalDragEnd: _end,
          child: ClipRect(
            // 밀기 전과 후에 같은 자리에 있어야 줄 안의 상태가 유지된다.
            child: Stack(
              children: [
                if (open)
                  Positioned(
                    key: const ValueKey('row-date-behind'),
                    top: 0,
                    bottom: 0,
                    right: _gap,
                    child: Center(child: _button()),
                  ),
                Transform.translate(
                  key: const ValueKey('row-content'),
                  offset: Offset(-_offset, 0),
                  child: widget.builder(
                    context,
                    _hovered && !open ? _button() : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
