import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  group('§5.5 Q83 (8) 체크한 항목은 아래로 (보이는 순서만, 저장 순서는 그대로)', () {
    test('§5.5 Q83 (8) 캡처 13: Charger·Cash 미완료, Passport 완료 → 그대로', () {
      expect(checklistDisplayOrder([false, false, true]), [0, 1, 2]);
    });
    test('§5.5 Q83 (8) 가운데를 체크하면 맨 아래로 내려간다', () {
      expect(checklistDisplayOrder([false, true, false]), [0, 2, 1]);
    });
    test('§5.5 Q83 (8) 체크한 것이 여럿이면 저장 순서를 지킨 채 미완료 뒤에', () {
      expect(checklistDisplayOrder([true, false, true, false]), [1, 3, 0, 2]);
    });
    test('§5.5 Q83 (8) 체크를 풀면 원래 자리로 돌아온다 (같은 입력의 다른 체크 상태)', () {
      expect(checklistDisplayOrder([false, true, false]), [0, 2, 1]);
      expect(checklistDisplayOrder([false, false, false]), [0, 1, 2]);
    });
    test('§5.5 Q83 (8) 빈 목록·모두 체크', () {
      expect(checklistDisplayOrder(const []), isEmpty);
      expect(checklistDisplayOrder([true, true]), [0, 1]);
    });
  });
}
