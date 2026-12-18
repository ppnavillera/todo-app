import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

/// 새 할 일의 정렬 값: 이전 할 일 바로 뒤 (spec §5.3 6, F4 5, 4B-2 A9).
void main() {
  List<OrderedRow> rows(Map<String, double> values) => [
    for (final e in values.entries) OrderedRow(e.key, e.value),
  ];

  test('§5.3 6 이전 할 일이 마지막이면 그 값 + 1', () {
    expect(
      newTaskOrderAfter(
        previousId: 'c',
        visibleInOrder: rows({'a': 1, 'b': 2, 'c': 3}),
      ),
      4,
    );
  });

  test('§5.3 6 이웃 값 사이면 가운데 (이전 < 새 < 다음)', () {
    final v = newTaskOrderAfter(
      previousId: 'a',
      visibleInOrder: rows({'a': 1, 'b': 2, 'c': 3}),
    );
    expect(v, 1.5);
    expect(v, greaterThan(1));
    expect(v, lessThan(2));
  });

  test('§5.3 6 맨 앞 줄 뒤에도 그 둘 사이', () {
    expect(
      newTaskOrderAfter(
        previousId: 'a',
        visibleInOrder: rows({'a': -3, 'b': 10}),
      ),
      3.5,
    );
  });

  test('§5.3 6 Q97 보기에서 덮어쓴 값으로 정해진 순서(값이 거꾸로 쌓인 줄)도 보이는 순서의 이웃을 따른다', () {
    // 보이는 순서: b(덮어쓴 값 1) → a(덮어쓴 값 5). 이전 = b. 이웃 값은 (1, 5) 사이.
    expect(
      newTaskOrderAfter(
        previousId: 'b',
        visibleInOrder: rows({'b': 1, 'a': 5}),
      ),
      3,
    );
  });

  test('§5.3 6 같은 값이 이어지면(기본값 0 이 여럿) 가운데를 만들 수 없어 이전 값 + 1 이다 (알려진 한계)', () {
    expect(
      newTaskOrderAfter(
        previousId: 'a',
        visibleInOrder: rows({'a': 0, 'b': 0}),
      ),
      1,
    );
  });

  test('§5.3 6 이웃 값이 너무 가까워 가운데가 이웃과 같아지면 이전 값 + 1', () {
    expect(
      newTaskOrderAfter(
        previousId: 'a',
        visibleInOrder: rows({'a': 1.0, 'b': 1.0000000000000002}),
      ),
      2.0,
    );
  });

  test('§5.3 6 이전 할 일이 목록에 없으면 알려 준 값 + 1, 그것도 없으면 0', () {
    expect(
      newTaskOrderAfter(
        previousId: 'x',
        visibleInOrder: rows({'a': 1}),
        fallbackPreviousOrder: 7,
      ),
      8,
    );
    expect(newTaskOrderAfter(previousId: 'x', visibleInOrder: const []), 0);
  });

  test('§5.3 6 줄이 하나뿐이고 그것이 이전 할 일이면 그 값 + 1', () {
    expect(
      newTaskOrderAfter(previousId: 'a', visibleInOrder: rows({'a': 0})),
      1,
    );
  });
}
