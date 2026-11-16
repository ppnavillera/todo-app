import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  group('§5.11.1 §5.11.2 목록 판정 [확인]', () {
    test('§5.11.1 −10003 → 완료됨 화면, −10006 → 휴지통 화면, −100031 → 포기함 화면, 일반 목록 → 일반 화면', () {
      expect(screenFor(SpecialList.fromNumeric(-10003)), ListScreen.completed);
      expect(screenFor(SpecialList.fromNumeric(-10006)), ListScreen.trash);
      expect(screenFor(SpecialList.fromNumeric(-100031)), ListScreen.abandoned);
      expect(screenFor(SpecialList.fromNumeric(-1)), ListScreen.general);
      expect(screenFor(null), ListScreen.general);
    });

    test('§5.11.2 숫자 ID: 전체 −1, 오늘 −10001, 최근 7일 −10002, 완료됨 −10003, 태그 −10004, 예정 −10005, 휴지통 −10006, 목록 그룹 전체 −10009, 내일 −100016, 포기함 −100031', () {
      expect({for (final l in SpecialList.values) l.name: l.numericId}, {
        'all': -1, 'today': -10001, 'week': -10002, 'completed': -10003, 'tags': -10004, 'upcoming': -10005,
        'trash': -10006, 'allGroups': -10009, 'tomorrow': -100016, 'abandoned': -100031,
      });
    });

    test('§5.11.2 숫자 ID ↔ 문자열 ID (all·today·tomorrow·week·upcoming·completed·abandoned·trash)', () {
      for (final s in ['all', 'today', 'tomorrow', 'week', 'upcoming', 'completed', 'abandoned', 'trash']) {
        final l = SpecialList.fromString(s)!;
        expect(l.stringId, s);
        expect(SpecialList.fromNumeric(l.numericId), l);
      }
      expect(SpecialList.fromString('nope'), isNull);
      expect(SpecialList.fromNumeric(7), isNull);
    });

    test('§5.11.2 날짜·우선순위 정렬 미지원: 휴지통·완료됨 (포기함은 아님)', () {
      expect(supportsDateAndPrioritySort(SpecialList.trash), isFalse);
      expect(supportsDateAndPrioritySort(SpecialList.completed), isFalse);
      expect(supportsDateAndPrioritySort(SpecialList.abandoned), isTrue);
      expect(supportsDateAndPrioritySort(SpecialList.today), isTrue);
    });

    test('§5.11.2 [추정] 고정할 수 있는 목록: 휴지통·포기함·완료됨 (정책) / 반대 갈래', () {
      expect(isPinnable(SpecialList.trash), isTrue);
      expect(isPinnable(SpecialList.abandoned), isTrue);
      expect(isPinnable(SpecialList.completed), isTrue);
      expect(isPinnable(SpecialList.today), isFalse);
      expect(isPinnable(SpecialList.trash, enabled: false), isFalse);
    });

    test('§5.11.2 하위 할 일 메뉴를 보여 주는 목록: 오늘·내일·최근 7일·예정', () {
      for (final l in [SpecialList.today, SpecialList.tomorrow, SpecialList.week, SpecialList.upcoming]) {
        expect(showsSubtaskMenu(l), isTrue, reason: l.name);
      }
      expect(showsSubtaskMenu(SpecialList.all), isFalse);
    });

    test('§5.11.2 숨김 설정 대상: 전체·오늘·내일·최근 7일·완료됨·태그·휴지통 (포기함·예정 제외)', () {
      for (final l in [SpecialList.all, SpecialList.today, SpecialList.tomorrow, SpecialList.week, SpecialList.completed, SpecialList.tags, SpecialList.trash]) {
        expect(honorsHideSetting(l), isTrue, reason: l.name);
      }
      expect(honorsHideSetting(SpecialList.abandoned), isFalse);
      expect(honorsHideSetting(SpecialList.upcoming), isFalse);
    });

    test('§5.11.11 다른 목록으로 옮기기는 대상이 지금 목록과 다를 때만, 지금 목록 정보가 없으면 늘 가능', () {
      expect(canMoveToList(currentListId: 'a', targetListId: 'a'), isFalse);
      expect(canMoveToList(currentListId: 'a', targetListId: 'b'), isTrue);
      expect(canMoveToList(targetListId: 'a'), isTrue);
    });
  });
}
