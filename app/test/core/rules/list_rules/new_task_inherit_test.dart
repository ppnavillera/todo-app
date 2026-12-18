import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

/// 「저장 후 새로 만들기」: 이전 할 일에서 물려받는 것과 한도 검사 (spec §5.3 1·4, Q118·Q125).
void main() {
  test('§5.3 4 Q125 정책 값: 새 행의 목록은 이전 할 일의 목록 [추정] (spec 은 [미확인])', () {
    expect(saveAndNewTakesPreviousTaskList, isTrue);
  });

  group('§5.3 4 같은 목록·모드·노트 여부를 물려받는다', () {
    for (final kind in ['text', 'checklist', 'note']) {
      test('§5.3 4 이전 할 일이 $kind 이면 새 행도 $kind, 목록은 이전 할 일의 목록', () {
        expect(
          newTaskInheritFrom(previousListId: 'l-work', previousKind: kind),
          NewTaskInherit(listId: 'l-work', kind: kind),
        );
      });
    }

    test('§5.3 4 Q125 (보기별) 오늘·전체 보기에서 연 상세여도 새 행의 목록은 이전 할 일의 목록이다', () {
      // 보기의 목록(viewListId)은 일반 목록이 아닌 보기에서는 없거나 다른 값이다.
      expect(
        newTaskInheritFrom(
          previousListId: 'l-inbox',
          previousKind: 'checklist',
          viewListId: null,
        ),
        const NewTaskInherit(listId: 'l-inbox', kind: 'checklist'),
      );
      expect(
        newTaskInheritFrom(
          previousListId: 'l-inbox',
          previousKind: 'text',
          viewListId: 'l-other',
        ),
        const NewTaskInherit(listId: 'l-inbox', kind: 'text'),
      );
    });

    test('§5.3 4 Q125 정책을 뒤집으면 상세를 연 보기의 목록을 쓴다 (없으면 이전 할 일의 목록)', () {
      expect(
        newTaskInheritFrom(
          previousListId: 'l-a',
          previousKind: 'text',
          viewListId: 'l-b',
          takesPreviousList: false,
        ).listId,
        'l-b',
      );
      expect(
        newTaskInheritFrom(
          previousListId: 'l-a',
          previousKind: 'text',
          takesPreviousList: false,
        ).listId,
        'l-a',
      );
    });

    test('§5.3 4 모르는 종류는 텍스트로 둔다', () {
      expect(
        newTaskInheritFrom(previousListId: 'l', previousKind: '이상한값').kind,
        'text',
      );
    });
  });

  group('§5.3 1 Q7 한도 검사 (무료 99·Pro 999: 97+1 통과, 98+1 거절)', () {
    const free = 99;
    const pro = 999;
    ListLimitCheck check({
      required int open,
      bool isPro = false,
      bool inbox = false,
      bool all = false,
    }) => saveAndNewLimitCheck(
      openCount: open,
      isPro: isPro,
      targetIsInbox: inbox,
      openedFromAllView: all,
      freeLimit: free,
      proLimit: pro,
    );

    test('§5.3 1 ITEM-159 step 4 무료 일반 목록 97 → 만들어진다 (97 + 1 < 99)', () {
      expect(check(open: 97).allowed, isTrue);
    });
    test(
      '§5.3 1 ITEM-159 step 4 무료 일반 목록 98 → 거절 (98 + 1 = 99 는 한도보다 작지 않다)',
      () {
        final result = check(open: 98);
        expect(result.allowed, isFalse);
        expect(result.limit, free);
      },
    );
    test('§5.3 1 Pro 사용자의 받은편지함은 검사하지 않는다', () {
      final result = check(open: 5000, isPro: true, inbox: true);
      expect(result.checked, isFalse);
      expect(result.allowed, isTrue);
    });
    test('§5.3 1 무료 사용자의 받은편지함은 Pro 한도로 검사한다 (98 이어도 통과, 998 은 거절)', () {
      expect(check(open: 98, inbox: true).allowed, isTrue);
      expect(check(open: 998, inbox: true).allowed, isFalse);
    });
    test(
      '§5.3 1 Q125 A10 (3) 전체 보기에서 연 상세는 무료도 Pro 한도로 본다 (실제 목록이 무료 98 이어도 로컬은 통과)',
      () {
        expect(check(open: 98, all: true).allowed, isTrue);
        expect(check(open: 98, all: true).limit, pro);
      },
    );
    test('§5.3 1 Pro 일반 목록은 Pro 한도로 검사한다', () {
      expect(check(open: 998, isPro: true).allowed, isFalse);
      expect(check(open: 997, isPro: true).allowed, isTrue);
    });
  });
}
