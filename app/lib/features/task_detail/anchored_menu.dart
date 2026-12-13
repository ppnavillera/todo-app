import 'package:flutter/material.dart';

/// 메뉴 줄 하나 (데이터): 4B-2 가 줄을 더하기 쉽게 메뉴를 목록으로 그린다.
class DetailMenuEntry {
  const DetailMenuEntry({
    required this.id,
    required this.label,
    required this.onSelected,
    this.selected = false,
    this.semanticLabel,
  });

  final String id;

  /// 눈에 보이는 글자.
  final String label;

  /// 접근성 이름 (없으면 [label]).
  final String? semanticLabel;

  /// 고른 줄이면 ✓ 를 보인다 (우선순위).
  final bool selected;
  final VoidCallback onSelected;
}

/// 단추 [anchor] 아래에 메뉴를 연다 (`showMenu`). 고른 줄의 [DetailMenuEntry.onSelected] 를 부른다.
Future<void> showAnchoredMenu(
  BuildContext anchor,
  List<DetailMenuEntry> entries,
) async {
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
  final position = RelativeRect.fromRect(
    Rect.fromPoints(
      box.localToGlobal(Offset(0, box.size.height), ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    ),
    Offset.zero & overlay.size,
  );
  final picked = await showMenu<String>(
    context: anchor,
    position: position,
    items: [
      for (final entry in entries)
        PopupMenuItem<String>(
          value: entry.id,
          child: Semantics(
            label: entry.semanticLabel ?? entry.label,
            selected: entry.selected,
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(entry.label),
                if (entry.selected) ...[
                  const SizedBox(width: 12),
                  const Icon(Icons.check, size: 18),
                ],
              ],
            ),
          ),
        ),
    ],
  );
  for (final entry in entries) {
    if (entry.id == picked) {
      entry.onSelected();
    }
  }
}
