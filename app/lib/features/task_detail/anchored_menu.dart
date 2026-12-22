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
///
/// [placement] 가 있으면(첨부 카드, 캡처 `23`) 단추를 덮지 않고 **위**에 [AnchoredMenuPlacement.width] 폭으로 띄운다. 이때 [anchor] 는
/// 아이콘 상자이고, 그 안의 **보이는 그림** 네모([AnchoredMenuPlacement.glyph], 상자에 대한 비율)에서 잰다: 카드 아래 끝이 그림 위 끝보다
/// [AnchoredMenuPlacement.gap] 위, 왼쪽은 그림 가운데보다 [AnchoredMenuPlacement.leftFromGlyphCenter] 왼쪽이다.
Future<void> showAnchoredMenu(
  BuildContext anchor,
  List<DetailMenuEntry> entries, {
  AnchoredMenuPlacement? placement,
}) async {
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
  final anchorTopLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
  final anchorBottomRight = box.localToGlobal(
    box.size.bottomRight(Offset.zero),
    ancestor: overlay,
  );
  final RelativeRect position;
  if (placement == null) {
    position = RelativeRect.fromRect(
      Rect.fromPoints(anchorTopLeft, anchorBottomRight),
      Offset.zero & overlay.size,
    );
  } else {
    final height =
        entries.length * placement.rowHeight + 2 * placement.verticalPadding;
    final size = anchorBottomRight - anchorTopLeft;
    final glyph = Rect.fromLTRB(
      anchorTopLeft.dx + placement.glyph.left * size.dx,
      anchorTopLeft.dy + placement.glyph.top * size.dy,
      anchorTopLeft.dx + placement.glyph.right * size.dx,
      anchorTopLeft.dy + placement.glyph.bottom * size.dy,
    );
    final left = glyph.center.dx - placement.leftFromGlyphCenter;
    final top = glyph.top - placement.gap - height;
    position = RelativeRect.fromRect(
      Rect.fromLTWH(left, top, placement.width, height),
      Offset.zero & overlay.size,
    );
  }
  final picked = await showMenu<String>(
    context: anchor,
    position: position,
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(popupCardRadius),
    ),
    constraints: BoxConstraints(
      minWidth: placement?.width ?? priorityMenuWidth,
      maxWidth: placement?.width ?? priorityMenuWidth,
    ),
    items: [
      for (final entry in entries)
        PopupMenuItem<String>(
          value: entry.id,
          height: placement?.rowHeight ?? kMinInteractiveDimension,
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

/// 단추 위에 카드로 띄울 때의 크기 (첨부 카드, `layout.dart` 의 `attachCard*`).
class AnchoredMenuPlacement {
  const AnchoredMenuPlacement({
    required this.width,
    required this.rowHeight,
    required this.gap,
    required this.glyph,
    required this.leftFromGlyphCenter,
    required this.verticalPadding,
  });

  final double width;
  final double rowHeight;

  /// 카드 아래 끝과 보이는 그림 위 끝 사이.
  final double gap;

  /// 아이콘 상자 안에서 보이는 그림이 차지하는 네모 (상자 크기에 대한 비율 0~1).
  final Rect glyph;

  /// 카드 왼쪽이 그림 가운데보다 왼쪽에 있는 거리.
  final double leftFromGlyphCenter;

  /// 줄 목록 위아래 여백 (`showMenu` 의 팝업 안쪽 여백).
  final double verticalPadding;
}
