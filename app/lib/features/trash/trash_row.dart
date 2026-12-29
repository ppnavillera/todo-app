/// 휴지통 한 줄: 체크 상자·제목 (`6-11`), 밀기 (`6-12`·`6-12b`·`6-14a`), 마우스 올림 단추, 선택 모드 (`6-12c`).
library;

import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/swipe/swipe_judge.dart';
import '../closed_lists/closed_strings.dart' as cs;
import '../common/selection_widgets.dart';
import '../task_list/task_row.dart';

/// 캡처에서 읽은 밀기 알약의 색.
const Color trashRestoreColor = Color(0xFF0BCD9A);
const Color trashPurgeColor = Color(0xFFE03E3A);

class TrashRow extends StatefulWidget {
  const TrashRow({
    super.key,
    required this.title,
    required this.isNote,
    required this.selecting,
    required this.selected,
    required this.onToggleSelect,
    required this.onCheck,
    required this.onRestore,
    required this.onPurge,
  });

  final String title;
  final bool isNote;
  final bool selecting;
  final bool selected;
  final VoidCallback onToggleSelect;

  /// 체크 상자(노트는 아이콘)를 눌렀다. 휴지통에서는 막고 안내한다.
  final VoidCallback onCheck;
  final VoidCallback onRestore;

  /// 확인 창을 띄운다. 끝날 때까지 빨간 알약이 줄 전체를 덮는다.
  final Future<void> Function() onPurge;

  @override
  State<TrashRow> createState() => _TrashRowState();
}

class _TrashRowState extends State<TrashRow> {
  double _offset = 0;
  bool _dragging = false;
  bool _hovered = false;
  bool _asking = false;

  /// 손가락이 닿은 화면 가로 위치. 끌기 시작 위치는 이미 여유만큼 움직인 뒤라 쓰지 않는다.
  double _downX = 0;

  void _reset() => setState(() {
    _offset = 0;
    _dragging = false;
  });

  Future<void> _askPurge() async {
    if (_asking) {
      return;
    }
    setState(() => _asking = true);
    await widget.onPurge();
    if (mounted) {
      setState(() => _asking = false);
      _reset();
    }
  }

  void _end(DragEndDetails details) {
    if (!_dragging) {
      return;
    }
    final outcome = judgeTrashSwipe(
      offset: _offset,
      velocity: details.velocity.pixelsPerSecond.dx,
    );
    _reset();
    switch (outcome) {
      case TrashSwipe.none:
        break;
      case TrashSwipe.restore:
        widget.onRestore();
      case TrashSwipe.askPurge:
        _askPurge();
    }
  }

  Widget _leading() {
    if (widget.selecting) {
      return SelectionCircle(
        label: cs.a11ySelectRow(widget.title),
        selected: widget.selected,
        onTap: widget.onToggleSelect,
      );
    }
    if (widget.isNote) {
      return Semantics(
        container: true,
        button: true,
        label: cs.a11yTrashNote(
          widget.title.isEmpty ? str.emptyTitleText : widget.title,
        ),
        onTap: widget.onCheck,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onCheck,
          child: const SizedBox(
            width: 30,
            height: 44,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Icon(
                Icons.sticky_note_2_outlined,
                size: 20,
                color: Color(0xFF9A9CA6),
              ),
            ),
          ),
        ),
      );
    }
    return TaskCheckBox(
      title: widget.title,
      color: const Color(0xFFABADAD),
      checked: false,
      onTap: widget.onCheck,
    );
  }

  Widget _content() {
    final shown = widget.title.isEmpty ? str.emptyTitleText : widget.title;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            _leading(),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // 결B1: 줄을 눌러도 상세를 열지 않는다. 선택 모드에서만 고른다.
                onTap: widget.selecting ? widget.onToggleSelect : null,
                child: Semantics(
                  container: true,
                  label: shown,
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      shown,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF222222),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_hovered && !widget.selecting) ...[
              _HoverButton(
                label: cs.a11yRestoreRow(shown),
                icon: Icons.undo,
                color: trashRestoreColor,
                onTap: widget.onRestore,
              ),
              _HoverButton(
                label: cs.a11yPurgeRow(shown),
                icon: Icons.delete_forever_outlined,
                color: trashPurgeColor,
                onTap: _askPurge,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.selecting) {
      return _content();
    }
    final shown = widget.title.isEmpty ? str.emptyTitleText : widget.title;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        // 줄의 여백에서 시작한 끌기도 받는다.
        behavior: HitTestBehavior.opaque,
        onHorizontalDragDown: (details) => _downX = details.globalPosition.dx,
        onHorizontalDragStart: (_) {
          // 화면 왼쪽 가장자리의 끌기는 서랍·뒤로가기의 것 (6A D15).
          _dragging = rowSwipeMayStart(_downX);
        },
        onHorizontalDragUpdate: (details) {
          if (_dragging) {
            setState(() => _offset += details.delta.dx);
          }
        },
        onHorizontalDragEnd: _end,
        onHorizontalDragCancel: _reset,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Stack(
              children: [
                if (_asking || _offset != 0)
                  Positioned.fill(
                    child: _Pill(
                      label: _offset > 0 && !_asking
                          ? cs.a11yRestoreRow(shown)
                          : cs.a11yPurgeRow(shown),
                      restore: _offset > 0 && !_asking,
                      width: _asking
                          ? width - 16
                          : (_offset.abs() - 16).clamp(44, width - 16),
                    ),
                  ),
                if (!_asking)
                  Transform.translate(
                    offset: Offset(_offset, 0),
                    child: _content(),
                  )
                else
                  const SizedBox(height: 44),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.restore,
    required this.width,
  });

  final String label;
  final bool restore;
  final double width;

  @override
  Widget build(BuildContext context) => Align(
    alignment: restore ? Alignment.centerLeft : Alignment.centerRight,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: Container(
          width: width,
          height: 38,
          decoration: BoxDecoration(
            color: restore ? trashRestoreColor : trashPurgeColor,
            borderRadius: BorderRadius.circular(19),
          ),
          child: Icon(
            restore ? Icons.undo : Icons.delete_forever_outlined,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}

class _HoverButton extends StatelessWidget {
  const _HoverButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: IconButton(
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 20, color: color),
      onPressed: onTap,
    ),
  );
}
