/// 슬라이드 메뉴 — spec.md §5.11.12 [확인].
library;

import '../policies/policies.dart';
import 'list_kind.dart';

/// §5.11.12 [확인] 일반 목록이 이 수 이상이면 구분선을 보여 준다.
const int dividerListCount = 5;

/// 메뉴에 그릴 줄 하나. 일반 목록이거나 목록 그룹(폴더)이다. 그룹은 일반 목록이 아니라서 자신은 세지 않고 안의 목록만 센다.
class MenuList {
  /// 일반 목록 하나.
  const MenuList() : children = 0, isGroup = false;

  /// 목록 그룹 하나. [children] 은 그 안의 일반 목록 수다.
  const MenuList.group(this.children) : isGroup = true;

  /// 그룹 안의 목록 수 (그룹이 아니면 0).
  final int children;

  final bool isGroup;
}

/// 일반 목록이 5개 이상이면 구분선 (그룹 안 목록까지 세되, 그룹 자신은 세지 않고, 5개를 넘으면 세기를 멈춘다).
bool showListDivider(Iterable<MenuList> lists) {
  var count = 0;
  for (final l in lists) {
    count += l.isGroup ? l.children : 1;
    if (count > dividerListCount) {
      break;
    }
  }
  return count >= dividerListCount;
}

/// 특수 목록 보이기 설정: 보이기·숨기기·자동. 저장값이 없거나 알 수 없는 값이면 보이기다.
enum SmartVisibility { show, hide, auto }

SmartVisibility parseSmartVisibility(String? value) => switch (value) {
  'hide' => SmartVisibility.hide,
  'auto' => SmartVisibility.auto,
  _ => SmartVisibility.show,
};

/// 전체·오늘·내일·최근 7일 목록을 열 때 설정이 숨기기이거나 「자동이고 내용이 비었으면」 그 목록 대신 기본 목록 내용을 보여 준다.
/// 예정·태그 목록은 이 처리를 하지 않는다.
bool showDefaultListContent(
  SpecialList list,
  SmartVisibility visibility, {
  required bool isEmpty,
}) {
  const handled = {
    SpecialList.all,
    SpecialList.today,
    SpecialList.tomorrow,
    SpecialList.week,
  };
  if (!handled.contains(list)) {
    return false;
  }
  return visibility == SmartVisibility.hide ||
      (visibility == SmartVisibility.auto && isEmpty);
}

/// 메뉴 항목 순서 — 정책 [menuItemOrder] (고정 → 특수 목록 → 기본함 → 태그 → 목록·그룹). 태그 항목은 태그 목록이 숨김 상태가 아닐 때만.
List<String> menuSections({required bool tagsHidden, List<String>? order}) => [
  for (final s in (order ?? menuItemOrder))
    if (!(s == 'tags' && tagsHidden)) s,
];
