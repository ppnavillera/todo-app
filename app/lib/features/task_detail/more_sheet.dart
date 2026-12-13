import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import 'anchored_menu.dart';

/// ⋮ 메뉴 (캡처 `19`): 화면 아래에서 올라오는 둥근 시트. 위에 아이콘 타일 줄, 아래에 흰 카드 목록(글자 왼쪽·아이콘 오른쪽).
/// 줄은 [entries] 에 있는 것만 그린다 — 지금 동작하는 것만 넣는다 (2026-12-13 사람 결정). 고른 줄의 [DetailMenuEntry.onSelected] 를
/// 시트가 닫힌 뒤에 부른다.
Future<void> showDetailMoreSheet(
  BuildContext context,
  List<DetailMenuEntry> entries,
) async {
  if (entries.isEmpty) {
    return;
  }
  final picked = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: popupScrimColor,
    constraints: const BoxConstraints(maxWidth: popupSheetMaxWidth),
    builder: (_) => _MoreSheet(entries: entries),
  );
  for (final entry in entries) {
    if (entry.id == picked) {
      entry.onSelected();
    }
  }
}

class _MoreSheet extends StatelessWidget {
  const _MoreSheet({required this.entries});

  final List<DetailMenuEntry> entries;

  /// 메뉴 항목 노드 (웹 `role="menuitem"`, 안드로이드 `content-desc`).
  Widget _item(BuildContext context, DetailMenuEntry entry, Widget child) {
    void pick() => Navigator.of(context).pop(entry.id);
    return Semantics(
      role: SemanticsRole.menuItem,
      label: entry.semanticLabel ?? entry.label,
      button: true,
      onTap: pick,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(popupCardRadius),
        onTap: pick,
        child: child,
      ),
    );
  }

  Widget _tile(BuildContext context, DetailMenuEntry entry) => _item(
    context,
    entry,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: popupTileSize,
          height: popupTileSize,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(popupCardRadius),
          ),
          child: Icon(entry.icon, color: entry.iconColor, size: 28),
        ),
        const SizedBox(height: 8),
        Text(
          entry.label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: popupTextColor),
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, DetailMenuEntry entry) => _item(
    context,
    entry,
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              entry.label,
              style: const TextStyle(fontSize: 16, color: popupTextColor),
            ),
          ),
          Icon(entry.icon, color: entry.iconColor),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final tiles = [
      for (final entry in entries)
        if (entry.tile) entry,
    ];
    final rows = [
      for (final entry in entries)
        if (!entry.tile) entry,
    ];
    return Container(
      key: const Key('detail-more-sheet'),
      decoration: const BoxDecoration(
        color: popupSheetBackground,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(popupSheetTopRadius),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 24),
          child: Semantics(
            role: SemanticsRole.menu,
            container: true,
            explicitChildNodes: true,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (tiles.isNotEmpty) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < popupTilesPerRow; i++)
                          Expanded(
                            child: i < tiles.length
                                ? Center(child: _tile(context, tiles[i]))
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (rows.isNotEmpty)
                    Container(
                      key: const Key('detail-more-card'),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(popupCardRadius),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(
                          children: [
                            for (final entry in rows) _row(context, entry),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
