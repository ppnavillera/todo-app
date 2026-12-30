import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';

/// 키보드로 목록의 줄에 닿는 길 (spec-ext §15.5, 사람 결정 2026-12-30). Tab 으로 포커스를 받고 Enter 는 [onActivate] 다.
/// 줄 안의 단추에 포커스가 있을 때의 Enter 는 그 단추의 것이라 받지 않는다. 접근성 노드는 더하지 않는다.
class RowFocus extends StatefulWidget {
  const RowFocus({super.key, required this.onActivate, required this.child});

  /// null 이면 포커스를 받지 않는다.
  final VoidCallback? onActivate;
  final Widget child;

  @override
  State<RowFocus> createState() => _RowFocusState();
}

class _RowFocusState extends State<RowFocus> {
  late final FocusNode _node = FocusNode(debugLabel: 'row')
    ..addListener(_onFocus);

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final activate = widget.onActivate;
    if (activate == null ||
        !node.hasPrimaryFocus ||
        event is! KeyDownEvent ||
        (event.logicalKey != LogicalKeyboardKey.enter &&
            event.logicalKey != LogicalKeyboardKey.numpadEnter)) {
      return KeyEventResult.ignored;
    }
    activate();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    canRequestFocus: widget.onActivate != null,
    skipTraversal: widget.onActivate == null,
    includeSemantics: false,
    onKeyEvent: _onKey,
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: _node.hasPrimaryFocus
            ? Border.all(color: appPrimaryColor, width: 2)
            : null,
      ),
      child: widget.child,
    ),
  );
}
