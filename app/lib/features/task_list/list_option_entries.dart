/// 일반 목록 화면 ⋮ 의 줄 (`09-sort-menu`, 6A 계약 A92·N8): 「완료된 할일 숨기기」, 구분선, 「그룹 및 정렬」, 「선택」.
///
/// `common/overflow_menu.dart` 의 단추에 넘긴다. 원본의 「뷰」·「배경」·「자세히 보기」·「옵션 보기」·「열 관리」·「공유」는 뒤 단계라 없다.
library;

import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../closed_lists/closed_strings.dart' as cs;
import '../common/overflow_menu.dart';

List<OverflowEntry> listOptionEntries({
  required bool showCompleted,
  required VoidCallback onToggleCompleted,
  required VoidCallback onGroupAndSort,
  required VoidCallback onSelect,
}) => [
  OverflowEntry(
    text: showCompleted ? str.menuHideCompleted : str.menuShowCompleted,
    icon: Icons.check_box_outlined,
    onTap: onToggleCompleted,
  ),
  OverflowEntry(
    text: str.a11yGroupAndSort,
    icon: Icons.swap_vert,
    onTap: onGroupAndSort,
    dividerBefore: true,
  ),
  OverflowEntry(text: cs.menuSelect, icon: Icons.checklist, onTap: onSelect),
];
