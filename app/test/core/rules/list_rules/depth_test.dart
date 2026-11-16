import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  /// t0 ← t1 ← t2 ← t3 ← t4 (t4 의 조상 4개).
  String? parentOf(String id) => const {'t1': 't0', 't2': 't1', 't3': 't2', 't4': 't3'}[id];

  group('§5.5 하위 할 일 깊이 [확인]', () {
    test('§5.5 표: 조상 수 0(최상위) → 가능', () {
      expect(ancestorCount('t0', parentOf), 0);
      expect(canAddSubtask('t0', parentOf), isTrue);
    });

    test('§5.5 표: 조상 수 3 → 가능 (새 할 일은 조상 4개)', () {
      expect(ancestorCount('t3', parentOf), 3);
      expect(canAddSubtask('t3', parentOf), isTrue);
    });

    test('§5.5 표: 조상 수 4 → 불가', () {
      expect(ancestorCount('t4', parentOf), 4);
      expect(canAddSubtask('t4', parentOf), isFalse);
    });

    test('§5.5 부모를 찾지 못하면 거기서 세기를 멈춘다', () {
      String? broken(String id) => const {'a': 'missing'}[id];
      expect(ancestorCount('a', broken), 1);
      expect(canAddSubtask('a', broken), isTrue);
    });

    test('§5.5 순환 부모가 있어도 끝난다', () {
      String? loop(String id) => const {'a': 'b', 'b': 'a'}[id];
      expect(ancestorCount('a', loop), lessThanOrEqualTo(4));
    });
  });
}
