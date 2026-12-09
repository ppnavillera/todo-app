import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  List<MenuList> lists(int n) => List.generate(n, (_) => const MenuList());

  group('§5.11.12 슬라이드 메뉴 [확인]', () {
    test('§5.11.12 일반 목록 4개 → 구분선 없음, 5개 → 구분선', () {
      expect(showListDivider(lists(4)), isFalse);
      expect(showListDivider(lists(5)), isTrue);
    });

    test('§5.11.12 그룹 안의 목록까지 세되 그룹 자신은 일반 목록이 아니라 세지 않는다 (일반 목록 3개 + 그룹 안 1개 = 4개 → 구분선 없음, 하나 더 = 5개 → 있음)', () {
      expect(showListDivider([const MenuList(), const MenuList(), const MenuList(), const MenuList.group(1)]), isFalse);
      expect(showListDivider([const MenuList(), const MenuList(), const MenuList(), const MenuList.group(2)]), isTrue);
      expect(showListDivider([const MenuList.group(4)]), isFalse);
      expect(showListDivider([const MenuList.group(5)]), isTrue);
      expect(showListDivider([const MenuList.group(0), const MenuList.group(0)]), isFalse);
    });

    test('§5.11.12 5개를 넘으면 세기를 멈춘다', () {
      expect(showListDivider([const MenuList.group(100000)]), isTrue);
      expect(showListDivider([const MenuList.group(2), const MenuList()]), isFalse);
    });

    test('§5.11.12 특수 목록 보이기 값: 보이기·숨기기·자동, 없거나 모르면 보이기', () {
      expect(parseSmartVisibility('hide'), SmartVisibility.hide);
      expect(parseSmartVisibility('auto'), SmartVisibility.auto);
      expect(parseSmartVisibility('show'), SmartVisibility.show);
      expect(parseSmartVisibility(null), SmartVisibility.show);
      expect(parseSmartVisibility('???'), SmartVisibility.show);
    });

    test('§5.11.12 오늘이 자동이고 비었으면 기본 목록 내용, 숨기기면 비어 있지 않아도 기본 목록 내용', () {
      expect(showDefaultListContent(SpecialList.today, SmartVisibility.auto, isEmpty: true), isTrue);
      expect(showDefaultListContent(SpecialList.today, SmartVisibility.auto, isEmpty: false), isFalse);
      expect(showDefaultListContent(SpecialList.all, SmartVisibility.hide, isEmpty: false), isTrue);
      expect(showDefaultListContent(SpecialList.tomorrow, SmartVisibility.show, isEmpty: true), isFalse);
      expect(showDefaultListContent(SpecialList.week, SmartVisibility.hide, isEmpty: false), isTrue);
    });

    test('§5.11.12 예정·태그 목록은 이 처리를 하지 않는다', () {
      expect(showDefaultListContent(SpecialList.upcoming, SmartVisibility.hide, isEmpty: true), isFalse);
      expect(showDefaultListContent(SpecialList.tags, SmartVisibility.hide, isEmpty: true), isFalse);
    });

    test('§5.11.12 메뉴 항목 순서는 정책(고정 → 특수 목록 → 기본함 → 태그 → 목록·그룹) [확인: 원본 화면], 태그는 숨김 상태가 아닐 때만', () {
      expect(menuSections(tagsHidden: false), ['pinned', 'smart', 'inbox', 'tags', 'lists']);
      expect(menuSections(tagsHidden: true), ['pinned', 'smart', 'inbox', 'lists']);
    });
  });
}
