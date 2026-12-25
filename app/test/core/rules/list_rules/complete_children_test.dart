import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/complete_children.dart';

void main() {
  const tree = [
    ChildNode(id: 'p'),
    ChildNode(id: 'c1', parentId: 'p'),
    ChildNode(id: 'c2', parentId: 'p', status: 2),
    ChildNode(id: 'g1', parentId: 'c1'),
    ChildNode(id: 'g2', parentId: 'c2'),
    ChildNode(id: 'c3', parentId: 'p', status: -1),
    ChildNode(id: 'x'),
    ChildNode(id: 'xc', parentId: 'x'),
  ];

  group('§5.5 [추정]·Q85 부모 완료 → 미완료 자손 전부', () {
    test('Q85 부모를 완료하면 미완료 자손 전부(손자 포함)를 함께 닫는다, 이미 끝난 것은 뺀다', () {
      expect(descendantsToClose('p', tree), ['c1', 'g1', 'g2']);
    });

    test('Q85 이미 완료한 중간 할 일(c2) 아래의 미완료 손자(g2)도 닫는다', () {
      expect(descendantsToClose('c2', tree), ['g2']);
    });

    test('§5.5 다른 가지(x)는 건드리지 않는다, 자손이 없으면 빈 목록', () {
      expect(descendantsToClose('p', tree), isNot(contains('xc')));
      expect(descendantsToClose('g1', tree), isEmpty);
    });

    test('§5.5 [추정] 범위 상수가 false 면 바로 아래 자식만 (c1; g1·g2 는 안 닫음)', () {
      expect(descendantsToClose('p', tree, all: false), ['c1']);
    });

    test('00 §10 행 2 [completeChildrenWithParent] 가 false 면 아무것도 같이 닫지 않는다', () {
      expect(descendantsToClose('p', tree, withParent: false), isEmpty);
    });

    test('§5.11.7 휴지통의 하위 할 일과 그 아래 가지는 닫지 않는다', () {
      final withTrash = [
        const ChildNode(id: 'p'),
        const ChildNode(id: 'c1', parentId: 'p', isDeleted: true),
        const ChildNode(id: 'g1', parentId: 'c1'),
        const ChildNode(id: 'c2', parentId: 'p'),
      ];
      expect(descendantsToClose('p', withTrash), ['c2']);
    });

    test('§5.5 부모 연결이 순환해도 끝난다', () {
      final loop = [
        const ChildNode(id: 'a', parentId: 'b'),
        const ChildNode(id: 'b', parentId: 'a'),
      ];
      expect(descendantsToClose('a', loop), ['b']);
    });

    test('Q85 (1) 「되돌리기」는 부모만 미완료로 돌린다', () {
      expect(undoCompleteTargets('p'), ['p']);
    });
  });

  test('§5.5 A40 반복 규칙이 있는 자손과 그 아래는 닫지 않는다', () {
    const repeating = [
      ChildNode(id: 'p'),
      ChildNode(id: 'r', parentId: 'p', hasRepeat: true),
      ChildNode(id: 'g', parentId: 'r'),
      ChildNode(id: 'n', parentId: 'p'),
      ChildNode(id: 'm', parentId: 'n', hasRepeat: true),
    ];
    expect(descendantsToClose('p', repeating), ['n']);
    expect(descendantsToClose('p', repeating, all: false), ['n']);
  });
}
