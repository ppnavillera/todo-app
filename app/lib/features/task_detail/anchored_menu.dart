import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';

/// 메뉴 줄 하나 (데이터): 4B-2 가 줄을 더하기 쉽게 메뉴를 목록으로 그린다.
class DetailMenuEntry {
  const DetailMenuEntry({
    required this.id,
    required this.label,
    required this.onSelected,
    required this.icon,
    this.iconColor = popupTextColor,
    this.tile = false,
    this.separateCard = false,
    this.selected = false,
    this.semanticLabel,
  });

  final String id;

  /// 눈에 보이는 글자.
  final String label;

  /// 접근성 이름 (없으면 [label]).
  final String? semanticLabel;

  final IconData icon;
  final Color iconColor;

  /// ⋮ 시트에서 위 타일 줄에 놓는가 (아니면 아래 카드 목록의 줄, 캡처 `19`).
  final bool tile;

  /// ⋮ 시트에서 위 카드와 떨어진 **별도 카드**에 놓는가 (맨 아래 「더 보기」, 캡처 `19`).
  final bool separateCard;

  /// 고른 줄이면 ✓ 를 보인다 (우선순위).
  final bool selected;
  final VoidCallback onSelected;
}

/// 단추 [anchor] 를 덮으며 흰 팝업을 연다 (우선순위, 캡처 `16`: 왼쪽 색 아이콘·글자, 고른 줄의 오른쪽 끝 파란 ✓).
/// 고른 줄의 [DetailMenuEntry.onSelected] 를 부른다.
Future<void> showAnchoredMenu(
  BuildContext anchor,
  List<DetailMenuEntry> entries,
) async {
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
  final position = RelativeRect.fromRect(
    Rect.fromPoints(
      box.localToGlobal(Offset.zero, ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    ),
    Offset.zero & overlay.size,
  );
  final picked = await showMenu<String>(
    context: anchor,
    position: position,
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(popupCardRadius),
    ),
    constraints: const BoxConstraints(
      minWidth: priorityMenuWidth,
      maxWidth: priorityMenuWidth,
    ),
    items: [
      for (final entry in entries)
        PopupMenuItem<String>(
          value: entry.id,
          child: Semantics(
            label: entry.semanticLabel ?? entry.label,
            selected: entry.selected,
            excludeSemantics: true,
            child: Row(
              children: [
                Icon(entry.icon, color: entry.iconColor),
                const SizedBox(width: 16),
                Text(
                  entry.label,
                  style: const TextStyle(fontSize: 16, color: popupTextColor),
                ),
                const Spacer(),
                if (entry.selected)
                  const Icon(Icons.check, size: 20, color: appPrimaryColor),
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
