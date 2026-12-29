/// 흰 둥근 팝업 메뉴를 여는 ⋮ 단추 (`6-09a`·`6-12d`·`6-13`). 줄은 아이콘과 글자이고, 흐린 줄은 눌러도 아무 일 없다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';

class OverflowEntry {
  const OverflowEntry({
    required this.text,
    required this.icon,
    this.onTap,
    this.enabled = true,
    this.dividerBefore = false,
  });

  final String text;
  final IconData icon;
  final VoidCallback? onTap;
  final bool enabled;

  /// 이 줄 위에 구분선을 긋는다 (`09-sort-menu`).
  final bool dividerBefore;
}

class OverflowMenuButton extends StatelessWidget {
  const OverflowMenuButton({
    super.key,
    required this.label,
    required this.entries,
  });

  /// 단추의 접근성 이름.
  final String label;
  final List<OverflowEntry> entries;

  Future<void> _open(BuildContext context) async {
    final button = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final rect = Rect.fromPoints(
      button.localToGlobal(Offset.zero, ancestor: overlay),
      button.localToGlobal(
        button.size.bottomRight(Offset.zero),
        ancestor: overlay,
      ),
    );
    final picked = await showMenu<OverflowEntry>(
      context: context,
      position: RelativeRect.fromRect(rect, Offset.zero & overlay.size),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      constraints: const BoxConstraints(minWidth: 220),
      items: [
        for (final entry in entries) ...[
          if (entry.dividerBefore) const PopupMenuDivider(),
          PopupMenuItem<OverflowEntry>(
            value: entry,
            enabled: entry.enabled,
            child: Row(
              children: [
                Icon(
                  entry.icon,
                  size: 20,
                  color: entry.enabled
                      ? popupTextColor
                      : popupTextColor.withValues(alpha: 0.38),
                ),
                const SizedBox(width: 14),
                Text(entry.text, style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
        ],
      ],
    );
    picked?.onTap?.call();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    onTap: () => _open(context),
    excludeSemantics: true,
    child: IconButton(
      icon: const Icon(Icons.more_vert, color: popupTextColor),
      onPressed: () => _open(context),
    ),
  );
}
