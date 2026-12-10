import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/custom_order.dart';
import 'package:todo_app/core/rules/list_rules/sort_group.dart';

void main() {
  group('§4.10·§7.6 사용자 지정 순서 값 합치기', () {
    test('§7.6 보기 키는 list:{listId}', () {
      expect(listViewKey('abc'), 'list:abc');
    });

    test('§4.10 sort_orders 에 그 보기의 값이 있으면 tasks.sort_order 보다 이긴다', () {
      expect(effectiveOrder('t1', 5, {'t1': 2}), 2);
      expect(effectiveOrder('t2', 5, {'t1': 2}), 5);
      expect(effectiveOrder('t1', 5, const {}), 5);
    });
  });

  group('수정안 D-20 새 할 일은 목록 맨 위 (spec-ext L720 [확인: 원본 화면])', () {
    test('§4.10 빈 목록의 첫 할 일은 0', () {
      expect(newTaskOrderAtTop(const []), 0);
    });

    test('§4.10 가장 앞 줄보다 작은 값을 받는다 (가장 작은 값 − 1)', () {
      expect(newTaskOrderAtTop([3, 1, 2]), 0);
      expect(newTaskOrderAtTop([0, 0]), -1);
      expect(newTaskOrderAtTop([-5.5, 2]), -6.5);
    });

    test('§4.10 새 할 일이 사용자 지정 정렬에서 첫 줄이 된다 (sortTasks 와 함께)', () {
      final existing = [
        const SortableTask(id: 'a', sortOrder: 1),
        const SortableTask(id: 'b', sortOrder: 2),
      ];
      final fresh = SortableTask(id: 'new', sortOrder: newTaskOrderAtTop([1, 2]));
      final ordered = sortTasks([...existing, fresh], SortKey.customOrder);
      expect([for (final t in ordered) t.id], ['new', 'a', 'b']);
    });
  });

  group('§4.10 끌어 놓은 뒤 값 다시 매김 (이웃 사이)', () {
    test('§4.10 이웃 사이로 끌어 놓으면 끌린 줄 하나만 중간값을 받는다', () {
      // 원래 a=1 b=2 c=3 d=4, d 를 a 와 b 사이로.
      final result = orderAfterDrop(
        idsInNewOrder: ['a', 'd', 'b', 'c'],
        current: {'a': 1, 'b': 2, 'c': 3, 'd': 4},
        movedId: 'd',
      );
      expect(result, {'d': 1.5});
    });

    test('§4.10 맨 위로 끌면 첫 줄 값 − 1, 맨 아래로 끌면 마지막 줄 값 + 1', () {
      final top = orderAfterDrop(
        idsInNewOrder: ['c', 'a', 'b'],
        current: {'a': 1, 'b': 2, 'c': 3},
        movedId: 'c',
      );
      expect(top, {'c': 0});
      final bottom = orderAfterDrop(
        idsInNewOrder: ['b', 'c', 'a'],
        current: {'a': 1, 'b': 2, 'c': 3},
        movedId: 'a',
      );
      expect(bottom, {'a': 4});
    });

    test('A41 세 번째 줄을 맨 위로 끌면 그 줄만 앞 값을 받아 새로고침해도 같은 순서', () {
      final result = orderAfterDrop(
        idsInNewOrder: ['t3', 't1', 't2'],
        current: {'t1': 10, 't2': 20, 't3': 30},
        movedId: 't3',
      );
      expect(result, {'t3': 9});
    });

    test('§4.10 이웃 값이 같으면(기본값 0 이 여럿) 모든 줄을 1·2·3 으로 다시 매긴다', () {
      final result = orderAfterDrop(
        idsInNewOrder: ['b', 'a', 'c'],
        current: {'a': 0, 'b': 0, 'c': 0},
        movedId: 'b',
      );
      expect(result, {'b': 1, 'a': 2, 'c': 3});
    });

    test('§4.10 틈이 부동소수점으로 더 쪼갤 수 없게 좁으면 다시 매긴다', () {
      final result = orderAfterDrop(
        idsInNewOrder: ['a', 'x', 'b'],
        current: {'a': 1.0, 'b': 1.0000000000000002, 'x': 9},
        movedId: 'x',
      );
      expect(result, {'a': 1, 'x': 2, 'b': 3});
    });

    test('§4.10 값을 모르는 줄이 끼어 있으면 다시 매긴다', () {
      final result = orderAfterDrop(
        idsInNewOrder: ['a', 'x'],
        current: {'a': 1},
        movedId: 'x',
      );
      expect(result, {'a': 1, 'x': 2});
    });

    test('§4.10 줄이 하나뿐이면 값을 그대로 둔다, 모르는 줄이면 빈 결과', () {
      expect(orderAfterDrop(idsInNewOrder: ['a'], current: {'a': 7}, movedId: 'a'), {'a': 7});
      expect(orderAfterDrop(idsInNewOrder: ['a'], current: {'a': 7}, movedId: 'zz'), isEmpty);
    });
  });

  group('A41 끌 수 있는 보기: 사용자 설정 정렬·그룹 없음인 일반 목록만', () {
    test('§5.11.9 일반 목록 + 사용자 설정 정렬 + 그룹 없음 → 끌 수 있다 (그룹 「사용자 설정」도 없음과 같다)', () {
      expect(dragReorderAllowed(isListView: true, sort: SortKey.customOrder, group: SortKey.none), isTrue);
      expect(dragReorderAllowed(isListView: true, sort: SortKey.customOrder, group: SortKey.customOrder), isTrue);
    });

    test('§5.11.9 그룹이 있거나 다른 정렬이거나 특수 목록이면 끌어도 순서가 바뀌지 않는다', () {
      expect(dragReorderAllowed(isListView: true, sort: SortKey.customOrder, group: SortKey.priority), isFalse);
      expect(dragReorderAllowed(isListView: true, sort: SortKey.priority, group: SortKey.none), isFalse);
      expect(dragReorderAllowed(isListView: false, sort: SortKey.customOrder, group: SortKey.none), isFalse);
    });
  });
}
