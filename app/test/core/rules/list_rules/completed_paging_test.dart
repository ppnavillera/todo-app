import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  List<int> items(int n) => List.generate(n, (i) => i);

  group('§5.11.10 완료 항목 따로 불러오기 [확인]', () {
    test('§5.11.10 한도 5, 읽은 6개 → 5개 + 「더 불러오기」 (마지막 1개를 버린다)', () {
      final p = completedPage(items(6), 5);
      expect(p.items.length, 5);
      expect(p.items.last, 4);
      expect(p.hasMore, isTrue);
      expect(p.done, isFalse);
    });

    test('§5.11.10 한도 5, 읽은 4개 → 4개 + 「다 읽음」', () {
      final p = completedPage(items(4), 5);
      expect(p.items.length, 4);
      expect(p.hasMore, isFalse);
      expect(p.done, isTrue);
    });

    test('§5.11.10 한도와 같은 5개를 읽었으면 다 읽음 (더 불러오기 없음)', () {
      final p = completedPage(items(5), 5);
      expect(p.hasMore, isFalse);
      expect(p.done, isTrue);
    });

    test('§5.11.10 한도가 0보다 클 때만 조회: 조회 개수는 한도 + 1, 한도 0 이면 읽지 않는다', () {
      expect(completedQueryCount(5), 6);
      expect(completedQueryCount(0), isNull);
      final p = completedPage(items(3), 0);
      expect(p.queried, isFalse);
      expect(p.items, isEmpty);
    });
  });
}
