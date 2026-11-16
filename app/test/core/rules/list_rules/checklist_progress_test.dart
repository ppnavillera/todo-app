import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  group('§4.5 §5.5 체크리스트 진행률·자동 완료 [확인]', () {
    test('§4.5 진행률: 3개 중 1개 → 33, 2개 → 67 (체크 수 ÷ 전체 × 100 반올림)', () {
      expect(checklistProgress(checked: 1, total: 3, alreadyCompleted: false, current: 0), 33);
      expect(checklistProgress(checked: 2, total: 3, alreadyCompleted: false, current: 0), 67);
      expect(checklistProgress(checked: 3, total: 3, alreadyCompleted: false, current: 0), 100);
    });

    test('§4.5 이미 완료면 다시 계산하지 않고, 항목이 0개여도 그대로', () {
      expect(checklistProgress(checked: 1, total: 3, alreadyCompleted: true, current: 100), 100);
      expect(checklistProgress(checked: 0, total: 0, alreadyCompleted: false, current: 40), 40);
    });

    test('§5.5 마지막 항목 완료 + 미완료 + 저장된 ID + 하위 할 일 모두 완료 → 할 일도 완료', () {
      bool ok({bool all = true, bool open = true, bool id = true, bool kids = true}) =>
          shouldAutoComplete(allItemsChecked: all, taskOpen: open, hasSavedId: id, allChildrenDone: kids);
      expect(ok(), isTrue);
      expect(ok(kids: false), isFalse); // 하위 할 일이 남으면 완료 안 됨
      expect(ok(all: false), isFalse);
      expect(ok(open: false), isFalse);
      expect(ok(id: false), isFalse);
    });

    test('§5.5 [추정] 부모를 완료하면 미완료 하위 할 일도 함께 완료 (정책 기본값) / 반대 갈래는 아무것도 안 함', () {
      const kids = [(id: 'a', status: 0), (id: 'b', status: 2), (id: 'c', status: 0)];
      expect(childrenToCompleteWithParent(kids), ['a', 'c']);
      expect(childrenToCompleteWithParent(kids, completeChildren: false), isEmpty);
    });
  });
}
