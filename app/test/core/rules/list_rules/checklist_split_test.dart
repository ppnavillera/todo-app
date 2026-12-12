import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

String lines(int n) => [for (var i = 1; i <= n; i++) '항목 $i'].join('\n');

void main() {
  group('§5.4 Q106 본문 → 항목 나누기 (줄마다 한 항목)', () {
    test('§5.4 5줄 → 항목 5개 (ITEM-144 step 1)', () {
      expect(splitContentToItems(lines(5)), hasLength(5));
      expect(splitContentToItems(lines(5)).first, '항목 1');
    });
    test('§5.4 빈 줄·공백뿐인 줄은 건너뛴다', () {
      expect(splitContentToItems('a\n\n  \nb'), ['a', 'b']);
    });
    test('§5.4 앞뒤 공백을 지운다', () {
      expect(splitContentToItems('  a  \n\tb\t'), ['a', 'b']);
    });
    test('§5.4 한 줄이면 항목 하나', () {
      expect(splitContentToItems('우유'), ['우유']);
    });
    test('§5.4 빈 본문은 항목 0개', () {
      expect(splitContentToItems(''), isEmpty);
    });
    test('§5.4 \\r\\n·\\r 줄바꿈도 줄로 나눈다', () {
      expect(splitContentToItems('a\r\nb\rc'), ['a', 'b', 'c']);
    });
  });

  group('§5.4 Q7 무료 한도 「항목 수 − 1 < 한도」 경계 1·5·19·20 (한도 19)', () {
    const limit = 19; // plan_limits 에서 받는 값을 흉내 낸 테스트 입력 (규칙은 숫자를 적지 않는다)
    for (final entry in {1: true, 5: true, 19: true, 20: false}.entries) {
      test('§5.4 무료 항목 ${entry.key}개 → ${entry.value ? '바뀐다' : '막힌다'}', () {
        expect(
          checklistConversionAllowed(
            itemCount: entry.key,
            isPro: false,
            subtaskLimit: limit,
          ),
          entry.value,
        );
      });
    }
    test('§5.4 Pro 는 검사하지 않는다 (20줄도 통과)', () {
      expect(
        checklistConversionAllowed(
          itemCount: 20,
          isPro: true,
          subtaskLimit: limit,
        ),
        isTrue,
      );
    });
    test('§5.4 20줄 본문을 나누면 항목 20개 (한도 판정 입력)', () {
      expect(splitContentToItems(lines(20)), hasLength(20));
    });
  });

  group('§5.4 Q106 항목 → 본문 (checklistToTextAppendsItemsToBody)', () {
    test('§5.4 본문이 비어 있으면 항목 제목을 줄바꿈으로 이은 것이 본문이 된다', () {
      expect(joinItemsToContent('', ['a', 'b']), 'a\nb');
    });
    test('§5.4 본문 뒤에 줄바꿈을 하나 더하고 붙인다', () {
      expect(joinItemsToContent('앞', ['a', 'b']), '앞\na\nb');
    });
    test('§5.4 본문이 줄바꿈으로 끝나면 줄바꿈을 더하지 않는다', () {
      expect(joinItemsToContent('앞\n', ['a']), '앞\na');
    });
    test('§5.4 항목이 없으면 본문 그대로', () {
      expect(joinItemsToContent('앞', const []), '앞');
    });
    test('§5.4 [추정] 반대 갈래(append=false): 본문 그대로', () {
      expect(joinItemsToContent('앞', ['a'], append: false), '앞');
    });
    test('§5.4 왕복: 본문 → 항목 → 본문이 이어진다', () {
      expect(joinItemsToContent('', splitContentToItems('a\nb\nc')), 'a\nb\nc');
    });
  });
}
