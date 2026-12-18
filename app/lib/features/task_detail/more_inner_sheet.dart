import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import 'anchored_menu.dart';
import 'more_sheet.dart';

/// 「더 보기」 안쪽 시트 (캡처 `19b`, 4B-2 계약 단계 2·A24, 평가 V16): 왼쪽 ✕·머리 글 「더 보기」·흰 카드 안의 줄들.
///
/// ⋮ 시트의 별도 카드 「더 보기」를 고르면 **⋮ 시트가 닫히고 이 시트가 갈아 끼워진다** (겹치지 않는다). ✕·Esc·가림막은 이 시트만 닫고 상세로 돌아온다
/// `[임시, Q84]` (⋮ 시트를 다시 여는지는 캡처로 알 수 없다, Q123 (2)). 줄을 고르면 시트가 닫힌 뒤 [DetailMenuEntry.onSelected] 를 부른다.
/// 모달 경로(`showModalBottomSheet`)이고 `OverlayPortal` 이 아니다 (4A-2: 안드로이드 접근성 노드가 사라졌다). [entries] 는 지금 동작하는 줄만 넣는다.
Future<void> showDetailMoreInnerSheet(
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
    builder: (_) => _MoreInnerSheet(entries: entries),
  );
  for (final entry in entries) {
    if (entry.id == picked) {
      entry.onSelected();
    }
  }
}

class _MoreInnerSheet extends StatelessWidget {
  const _MoreInnerSheet({required this.entries});

  final List<DetailMenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('detail-more-inner-sheet'),
      decoration: const BoxDecoration(
        color: popupSheetBackground,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(popupSheetTopRadius),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 12, 16, 24),
          child: Semantics(
            role: SemanticsRole.menu,
            label: str.a11yMoreMenu,
            container: true,
            explicitChildNodes: true,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Semantics(
                        label: str.a11yMoreClose,
                        button: true,
                        onTap: () => Navigator.of(context).pop(),
                        excludeSemantics: true,
                        child: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Text(
                          str.menuMore,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: popupTextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: detailMenuCard(
                      context,
                      entries,
                      key: const Key('detail-more-inner-card'),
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
