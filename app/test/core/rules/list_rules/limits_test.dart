import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

// 한도 값은 plan_limits 에 해당하는 인자로 받는다 (spec §4.1 기본값: 무료 일반 목록 99, 무료 받은편지함·전체 보기는 Pro 한도 999, 하위 항목 한도 19).
const freeLimit = 99;
const proLimit = 999;
const subtaskLimit = 19;

ListLimitCheck check(int open, {bool pro = false, bool inbox = false, bool all = false}) => checkListLimit(
      openCount: open,
      isPro: pro,
      isInbox: inbox,
      isAllView: all,
      freeLimit: freeLimit,
      proLimit: proLimit,
    );

void main() {
  group('§5.3 한도 비교 [확인]', () {
    test('§5.3 무료 일반 목록 (한도 99): 97 + 1 통과, 98 + 1 막힘', () {
      expect(check(97).allowed, isTrue);
      expect(check(98).allowed, isFalse);
    });

    test('§5.3 무료 받은편지함·전체 보기는 Pro 한도(999): 997 + 1 통과, 998 + 1 막힘', () {
      expect(check(997, inbox: true).allowed, isTrue);
      expect(check(998, inbox: true).allowed, isFalse);
      expect(check(997, all: true).allowed, isTrue);
      expect(check(998, all: true).allowed, isFalse);
    });

    test('§5.3 Pro 사용자의 받은편지함은 검사하지 않는다', () {
      final r = check(5000, pro: true, inbox: true);
      expect(r.checked, isFalse);
      expect(r.allowed, isTrue);
    });

    test('§5.3 Pro 사용자의 일반 목록은 Pro 한도로 검사한다', () {
      expect(check(997, pro: true).allowed, isTrue);
      expect(check(998, pro: true).allowed, isFalse);
    });

    test('§5.3 이번에 더할 수가 여러 개면 그만큼 더해 비교 (96 + 2 통과, 97 + 2 막힘)', () {
      expect(underListLimit(openCount: 96, adding: 2, limit: freeLimit), isTrue);
      expect(underListLimit(openCount: 97, adding: 2, limit: freeLimit), isFalse);
    });
  });

  group('§5.4 체크리스트 전환 한도 [확인]', () {
    test('§5.4 무료는 「항목 수 − 1 < 한도」: 19개 통과, 20개 막힘', () {
      expect(checklistConversionAllowed(itemCount: 19, isPro: false, subtaskLimit: subtaskLimit), isTrue);
      expect(checklistConversionAllowed(itemCount: 20, isPro: false, subtaskLimit: subtaskLimit), isFalse);
    });

    test('§5.4 Pro 는 검사하지 않는다 (항목 수가 많아도)', () {
      expect(checklistConversionAllowed(itemCount: 500, isPro: true, subtaskLimit: subtaskLimit), isTrue);
    });
  });

  group('§5.11.5 미완료로 되돌릴 때도 목록 한도를 검사한다', () {
    test('§5.11.5 되돌리면 목록 수가 한도를 넘는 경우 되돌리지 않는다', () {
      bool u(int open) => uncompleteAllowed(
          openCount: open, isPro: false, isInbox: false, isAllView: false, freeLimit: freeLimit, proLimit: proLimit);
      expect(u(97), isTrue);
      expect(u(98), isFalse);
    });
  });

  group('§4.1 항목 하나 더하기 한도 (4B-1 ITEM-149)', () {
    bool ok(int n, {required bool pro}) =>
        checklistItemAddAllowed(itemCount: n, isPro: pro, freeLimit: 19, proLimit: 199);

    test('§4.1 무료는 지금 항목 수가 19 보다 작을 때만 더할 수 있다 (18 → 가능, 19 → 불가)', () {
      expect([ok(0, pro: false), ok(18, pro: false), ok(19, pro: false), ok(20, pro: false)], [true, true, false, false]);
    });

    test('§4.1 Pro 는 199 보다 작을 때만 (198 → 가능, 199 → 불가), 무료 한도 19 는 넘겨도 된다', () {
      expect([ok(198, pro: true), ok(199, pro: true), ok(19, pro: true)], [true, false, true]);
    });
  });
}
