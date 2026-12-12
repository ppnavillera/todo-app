import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  const free = 99; // plan_limits 값을 흉내 낸 테스트 입력
  const pro = 999;

  group('§5.11.11 [확인] 지금 목록과 다른 목록만 고를 수 있다', () {
    test('§5.11.11 지금 목록은 고를 수 없다', () {
      expect(canMoveTo(currentListId: 'L1', targetId: 'L1'), isFalse);
    });
    test('§5.11.11 다른 목록은 고를 수 있다', () {
      expect(canMoveTo(currentListId: 'L1', targetId: 'L2'), isTrue);
    });
    test('§5.11.11 지금 목록 정보가 없으면 늘 가능하다', () {
      expect(canMoveTo(currentListId: null, targetId: 'L1'), isTrue);
    });
    test('§5.11.11 보관(닫힌) 목록은 이동 창에 나오지 않는다 (순서는 그대로)', () {
      final out = visibleMoveChoices(const [
        MoveChoice(id: 'a', name: '기본함'),
        MoveChoice(id: 'c', name: '보관', isClosed: true),
        MoveChoice(id: 'b', name: 'Work'),
      ]);
      expect([for (final c in out) c.id], ['a', 'b']);
    });
  });

  group('§5.11.11 Q105 [추정] 자손도 함께 옮긴다 (movedTaskTakesDescendants)', () {
    const tasks = [
      ChildNode(id: 'Z'),
      ChildNode(id: 'Y', parentId: 'Z'),
      ChildNode(id: 'done', parentId: 'Z', status: 2),
    ];
    test('§5.11.11 Q105 자기 + 자손', () {
      expect(moveTargets('Z', tasks), ['Z', 'Y', 'done']);
    });
    test('§5.11.11 Q105 반대 갈래(false)는 자기뿐', () {
      expect(moveTargets('Z', tasks, withDescendants: false), ['Z']);
    });
    test('§5.11.11 Q105 한도에 넣는 수는 미완료만 센다 (완료한 자손 제외)', () {
      expect(openCountToMove(moveTargets('Z', tasks), tasks), 2);
    });
  });

  group('§5.11.11 §4.1 한도: 대상 미완료 수 + 옮기는 수 < 한도 (무료 일반 목록 99)', () {
    bool allowed(
      int open,
      int moving, {
      bool isPro = false,
      bool inbox = false,
    }) => moveWithinLimit(
      targetOpenCount: open,
      moving: moving,
      isPro: isPro,
      targetIsInbox: inbox,
      freeLimit: free,
      proLimit: pro,
    );
    test(
      '§5.11.11 98 + 1 은 막힌다 (ITEM-152 step 3)',
      () => expect(allowed(98, 1), isFalse),
    );
    test('§5.11.11 97 + 1 은 통과한다 (경계)', () => expect(allowed(97, 1), isTrue));
    test(
      '§5.11.11 97 + 2(Z+하위 Y) 는 막힌다 (R6)',
      () => expect(allowed(97, 2), isFalse),
    );
    test(
      '§5.11.11 받은편지함은 무료여도 Pro 한도로 본다 (98 + 1 통과)',
      () => expect(allowed(98, 1, inbox: true), isTrue),
    );
    test(
      '§5.11.11 Pro 일반 목록은 Pro 한도',
      () => expect(allowed(98, 1, isPro: true), isTrue),
    );
    test('§5.11.11 옮길 미완료가 없으면 항상 통과', () => expect(allowed(99, 0), isTrue));
  });
}
