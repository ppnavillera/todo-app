import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

/// 하위 할 일 추가 판정 (spec §5.5 표, F5, Q120, 4B-2 A26·A28).
void main() {
  // 체인: n0 ← n1 ← n2 ← n3 ← n4 ← n5 (n_k 의 조상 수 = k, 부모 = n_{k-1}).
  String? parentOf(String id) {
    final k = int.parse(id.substring(1));
    return k == 0 ? null : 'n${k - 1}';
  }

  group('§5.5 표: 지금 할 일의 조상 수 → 하위 할 일 추가', () {
    for (final (ancestors, allowed) in const [
      (0, true),
      (3, true),
      (4, false),
    ]) {
      test('§5.5 표 조상 수 $ancestors → ${allowed ? '가능' : '불가'}', () {
        expect(canAddSubtask('n$ancestors', parentOf), allowed);
        expect(
          subtaskAddRoute(
            ancestors: ancestorCount('n$ancestors', parentOf),
            barEnabled: true,
          ),
          allowed ? SubtaskAddRoute.quickAdd : SubtaskAddRoute.blocked,
        );
      });
    }
  });

  group('§5.5 F5 5 「빠른 추가 바」 설정에 따른 갈래', () {
    test('§5.5 F5 5 켜짐(기본) → 빠른 추가 팝업, 꺼짐 → 새 상세 화면', () {
      expect(
        subtaskAddRoute(ancestors: 0, barEnabled: true),
        SubtaskAddRoute.quickAdd,
      );
      expect(
        subtaskAddRoute(ancestors: 0, barEnabled: false),
        SubtaskAddRoute.newDetail,
      );
    });
    test('§5.5 Q120 (1) 조상 4개면 설정과 무관하게 막힌다 (안내만)', () {
      expect(
        subtaskAddRoute(ancestors: 4, barEnabled: true),
        SubtaskAddRoute.blocked,
      );
      expect(
        subtaskAddRoute(ancestors: 4, barEnabled: false),
        SubtaskAddRoute.blocked,
      );
    });
    test('§5.5 경계: 조상 3개(4단계)는 열린다', () {
      expect(
        subtaskAddRoute(ancestors: 3, barEnabled: false),
        SubtaskAddRoute.newDetail,
      );
    });
  });

  test('§5.5 Q120 (2) 노트에는 하위 할일 줄을 두지 않는다 (할 일·체크리스트에는 둔다)', () {
    expect(showsSubtaskRows(kind: 'note'), isFalse);
    expect(showsSubtaskRows(kind: 'text'), isTrue);
    expect(showsSubtaskRows(kind: 'checklist'), isTrue);
  });

  group('§5.5 하위 트리 높이 (부모 연결 깊이 검사용)', () {
    Iterable<String> childrenOf(Map<String, List<String>> tree, String id) =>
        tree[id] ?? const [];

    test(
      '§5.5 자기만 있으면 1',
      () => expect(subtreeHeight('a', (id) => childrenOf({}, id)), 1),
    );
    test('§5.5 자식이 있으면 2, 손자까지 있으면 3', () {
      final tree = {
        'a': ['b'],
        'b': ['c'],
      };
      expect(subtreeHeight('b', (id) => childrenOf(tree, id)), 2);
      expect(subtreeHeight('a', (id) => childrenOf(tree, id)), 3);
    });
    test('§5.5 갈래가 여럿이면 가장 깊은 쪽', () {
      final tree = {
        'a': ['b', 'c'],
        'c': ['d'],
      };
      expect(subtreeHeight('a', (id) => childrenOf(tree, id)), 3);
    });
    test('§5.5 되돌이(순환)가 있어도 끝난다', () {
      final tree = {
        'a': ['b'],
        'b': ['a'],
      };
      expect(subtreeHeight('a', (id) => childrenOf(tree, id)), 2);
    });
  });
}
