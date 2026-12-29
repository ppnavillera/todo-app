/// 상세 ⋮ 윗줄의 「계획 취소」·「삭제」 (§5.11.6, `6-17`, 6A 계약 A8·A9·D20). `more_sheet.dart` 의 타일 줄에 「상단 고정」 뒤로 붙인다.
///
/// 원본의 「공유」(E4)는 두지 않는다. 치던 글 저장 → 상세 닫기 → 삭제 대기의 순서는 동작을 받는 쪽의 일이다 (D20).
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../common/swipe_row.dart' show swipeDeleteColor;
import '../common/task_action_strings.dart' as ts;
import 'anchored_menu.dart';

/// null 인 동작의 타일은 없다 (체크리스트 항목에는 포기가 없다 등).
List<DetailMenuEntry> detailStatusEntries({
  VoidCallback? onAbandon,
  VoidCallback? onDelete,
}) => [
  if (onAbandon != null)
    DetailMenuEntry(
      id: 'abandon',
      label: ts.detailMenuAbandon,
      icon: Icons.disabled_by_default_outlined,
      iconColor: appPrimaryColor,
      tile: true,
      onSelected: onAbandon,
    ),
  if (onDelete != null)
    DetailMenuEntry(
      id: 'delete',
      label: ts.detailMenuDelete,
      icon: Icons.delete_outline,
      iconColor: swipeDeleteColor,
      tile: true,
      onSelected: onDelete,
    ),
];
