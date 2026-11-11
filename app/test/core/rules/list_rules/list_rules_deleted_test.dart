import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

class _Item {
  const _Item(this.name, this.deletedAt);

  final String name;
  final DateTime? deletedAt;
}

void main() {
  final marked = DateTime.utc(2026, 11, 10, 9);

  group('§5.11.2 공통 조건 「삭제 표시가 없고」', () {
    test('§5.11.2 삭제 표시(deleted_at)가 없으면 남는다', () {
      expect(isNotDeleted(null), isTrue);
    });

    test('§5.11.2 삭제 표시가 있으면 빠진다 (완료 상태와 무관하게 시각만 본다)', () {
      expect(isNotDeleted(marked), isFalse);
    });

    test('§5.11.2 거르면 남는 것의 원래 순서를 유지한다', () {
      final items = [
        _Item('가', null),
        _Item('나', marked),
        _Item('다', null),
        _Item('라', marked),
        _Item('마', null),
      ];
      final result = withoutDeleted(items, (i) => i.deletedAt);
      expect(result.map((i) => i.name), ['가', '다', '마']);
    });

    test('§5.11.2 빈 목록은 빈 목록이다', () {
      expect(withoutDeleted(<_Item>[], (i) => i.deletedAt), isEmpty);
    });

    test('§5.11.2 전부 삭제 표시가 있으면 아무것도 남지 않는다', () {
      final items = [_Item('가', marked), _Item('나', marked)];
      expect(withoutDeleted(items, (i) => i.deletedAt), isEmpty);
    });

    test('§5.11.2 전부 정상이면 전부 남는다', () {
      final items = [_Item('가', null), _Item('나', null)];
      expect(withoutDeleted(items, (i) => i.deletedAt).map((i) => i.name), ['가', '나']);
    });

    test('00 §8.2-4 삭제 표시가 켜진 행도 다른 값은 그대로 두고 판정만 한다 (입력을 바꾸지 않는다)', () {
      final items = [_Item('가', marked)];
      withoutDeleted(items, (i) => i.deletedAt);
      expect(items.single.deletedAt, marked);
    });
  });
}
