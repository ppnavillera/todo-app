import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/undo/delete_tree.dart';
import 'package:todo_app/core/rules/undo/undo_queue.dart';

const _rows = [
  (id: 'p', parentId: null),
  (id: 'c1', parentId: 'p'),
  (id: 'c2', parentId: 'p'),
  (id: 'g1', parentId: 'c1'),
  (id: 'k', parentId: 'c2'),
  (id: 'kk', parentId: 'k'),
  (id: 'x', parentId: null),
];

void main() {
  group('00 §5.2 R4 6A D3 지울 행 고르기', () {
    test('00 §5.2 R4 하위·손자까지 담고 다른 뿌리는 담지 않는다', () {
      final tree = deleteTreeOf(['p'], _rows);
      expect(tree.rowIds.toSet(), {'p', 'c1', 'c2', 'g1', 'k', 'kk'});
      expect(tree.detach, isEmpty);
    });

    test('6A A97 3C X9 서버에 없는 kept 자손(과 그 아래)은 지우지 않고 경계에서 연결만 비운다', () {
      final tree = deleteTreeOf(['p'], _rows, kept: {'k', 'kk'});
      expect(tree.rowIds.toSet(), {'p', 'c1', 'c2', 'g1'});
      expect(tree.detach, ['k']);
    });

    test('6A D3 직접 고른 kept 는 지운다. 부모와 자식을 함께 골라도 한 번만', () {
      final tree = deleteTreeOf(['p', 'c1', 'k'], _rows, kept: {'k'});
      expect(tree.rowIds.where((id) => id == 'c1'), hasLength(1));
      expect(tree.rowIds, containsAll(['k', 'kk']));
      expect(tree.detach, isEmpty);
    });

    test('§5.11.7 6A D3 50개 판정은 고른 수(자손 제외)', () {
      final tree = deleteTreeOf(['p'], _rows);
      expect(deleteConfirmCount(['p'], tree), 1);
      final many = [for (var i = 0; i < 50; i++) 't$i'];
      expect(
        needsDeleteConfirm(deleteConfirmCount(many, deleteTreeOf(many, _rows))),
        isTrue,
      );
    });

    test('00 §5.2 R4 6A D3·D8 이미 휴지통인 행은 담지 않되 그 아래 살아 있는 것은 담는다 (서버 R4)', () {
      final tree = deleteTreeOf(['p'], _rows, trashed: {'c1'});
      expect(tree.rowIds.toSet(), {'p', 'c2', 'g1', 'k', 'kk'});
      expect(tree.detach, isEmpty);
    });

    test('6A A97 3C X9 휴지통인 행 아래의 kept 는 지우지도, 연결을 비우지도 않는다', () {
      final tree = deleteTreeOf(
        ['p'],
        _rows,
        kept: {'k', 'kk'},
        trashed: {'c2'},
      );
      expect(tree.rowIds.toSet(), {'p', 'c1', 'g1'});
      expect(tree.detach, isEmpty);
    });

    test('00 §5.2 R4 부모 연결이 순환해도 끝난다', () {
      final tree = deleteTreeOf(
        ['a'],
        const [(id: 'a', parentId: 'b'), (id: 'b', parentId: 'a')],
      );
      expect(tree.rowIds, ['a', 'b']);
    });
  });
}
