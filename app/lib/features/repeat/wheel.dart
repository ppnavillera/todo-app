/// 숫자·단위를 고르는 휠 (원본 캡처 `36`·`40b`). 끌기(마우스 포함)와 누르기로 고르고, 화면 읽기에는 값 올리기·내리기로 보인다.
library;

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../quick_date/date_layout.dart';

/// 값은 [index] 로 받고 바뀌면 [onChanged] 로 알린다. [looping] 이면 끝에서 처음으로 이어진다.
class Wheel extends StatefulWidget {
  const Wheel({
    super.key,
    required this.name,
    required this.items,
    required this.index,
    required this.onChanged,
    this.looping = false,
  });

  /// 접근성 이름.
  final String name;
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  final bool looping;

  @override
  State<Wheel> createState() => _WheelState();
}

class _WheelState extends State<Wheel> {
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: widget.index);

  @override
  void didUpdateWidget(Wheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 바깥에서 값이 바뀐 때만 옮긴다. 옮기면 [Wheel.onChanged] 가 불리므로 그리기가 끝난 뒤에 한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _controller.hasClients &&
          _controller.selectedItem % widget.items.length != widget.index) {
        _controller.jumpToItem(widget.index);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 화면 읽기의 올리기·내리기. 휠을 옮기면 [Wheel.onChanged] 가 따라 불린다.
  void _step(int delta) {
    final target = _controller.selectedItem + delta;
    if (!widget.looping && (target < 0 || target >= widget.items.length)) {
      return;
    }
    _controller.jumpToItem(target);
  }

  /// 누른 자리의 칸으로 옮긴다.
  void _tap(TapUpDetails details) {
    final offset =
        ((details.localPosition.dy - wheelHeight / 2) / wheelItemExtent)
            .round();
    if (offset == 0) {
      return;
    }
    final target = _controller.selectedItem + offset;
    if (!widget.looping && (target < 0 || target >= widget.items.length)) {
      return;
    }
    _controller.animateToItem(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    String at(int i) => items[i % items.length];
    final canUp = widget.looping || widget.index < items.length - 1;
    final canDown = widget.looping || widget.index > 0;
    final children = [
      for (var i = 0; i < items.length; i++)
        Center(
          child: Text(
            items[i],
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              color: i == widget.index ? wheelCenterColor : wheelSideColor,
            ),
          ),
        ),
    ];
    return Semantics(
      container: true,
      label: widget.name,
      value: at(widget.index),
      increasedValue: canUp ? at(widget.index + 1) : null,
      decreasedValue: canDown ? at(widget.index - 1 + items.length) : null,
      onIncrease: canUp ? () => _step(1) : null,
      onDecrease: canDown ? () => _step(-1) : null,
      excludeSemantics: true,
      child: SizedBox(
        height: wheelHeight,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _tap,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: false,
              dragDevices: PointerDeviceKind.values.toSet(),
            ),
            // 위아래 끝으로 갈수록 흐려진다.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black,
                  Colors.black,
                  Colors.transparent,
                  Colors.transparent,
                ],
                stops: [0, 0.105, 0.21, 0.79, 0.895, 1],
              ).createShader(rect),
              child: ListWheelScrollView.useDelegate(
                controller: _controller,
                itemExtent: wheelItemExtent,
                diameterRatio: wheelDiameterRatio,
                squeeze: wheelSqueeze,
                perspective: 0.001,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (i) =>
                    widget.onChanged(i % items.length),
                childDelegate: widget.looping
                    ? ListWheelChildLoopingListDelegate(children: children)
                    : ListWheelChildListDelegate(children: children),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
