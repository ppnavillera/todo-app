import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  // 부모 P + 하위 A·B + 손자 G(A 의 자식), 삭제된 하위 D, 남 X
  const tasks = [
    ChildNode(id: 'P'),
    ChildNode(id: 'A', parentId: 'P'),
    ChildNode(id: 'B', parentId: 'P'),
    ChildNode(id: 'G', parentId: 'A'),
    ChildNode(id: 'D', parentId: 'P', isDeleted: true),
    ChildNode(id: 'X'),
  ];

  group('§4.5 pinnedAt 고정·해제 대상 (Q112 [미확인])', () {
    test('§4.5 고정은 자기 + 모든 자손(손자까지), 삭제된 하위와 남은 뺀다', () {
      expect(pinTargets('P', tasks), ['P', 'A', 'G', 'B']);
    });
    test('§4.5 자손이 없으면 자기뿐', () {
      expect(pinTargets('X', tasks), ['X']);
    });
    test('§4.5 Q112 해제는 정책(unpinAlsoUnpinsDescendants = true)대로 자손도 푼다', () {
      expect(unpinTargets('P', tasks), ['P', 'A', 'G', 'B']);
    });
    test('§4.5 Q112 [미확인] 반대 갈래(false)는 자기만 푼다', () {
      expect(unpinTargets('P', tasks, alsoDescendants: false), ['P']);
    });
    test('§4.5 하위 할 일 쪽에서 고정하면 그 아래만', () {
      expect(pinTargets('A', tasks), ['A', 'G']);
    });
    test('§4.5 부모 순환이 있어도 끝난다', () {
      const loop = [
        ChildNode(id: 'a', parentId: 'b'),
        ChildNode(id: 'b', parentId: 'a'),
      ];
      expect(pinTargets('a', loop), ['a', 'b']);
    });
  });
}
