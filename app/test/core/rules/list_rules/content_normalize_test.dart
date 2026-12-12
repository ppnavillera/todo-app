import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  group('§5.2 본문 정규화 [확인]: \\r\\n·\\r → \\n', () {
    test('§5.2 \\r\\n 은 \\n 하나가 된다 (둘이 되지 않는다)', () {
      expect(normalizeContent('a\r\nb'), 'a\nb');
    });
    test('§5.2 \\r 하나도 \\n 이 된다', () {
      expect(normalizeContent('a\rb'), 'a\nb');
    });
    test('§5.2 섞여 있어도 모두 \\n: a\\r\\nb\\rc\\nd', () {
      expect(normalizeContent('a\r\nb\rc\nd'), 'a\nb\nc\nd');
    });
    test('§5.2 \\r\\r\\n 은 줄 둘 (\\r → \\n, \\r\\n → \\n)', () {
      expect(normalizeContent('a\r\r\nb'), 'a\n\nb');
    });
    test('§5.2 다른 글자·앞뒤 공백·빈 값은 그대로', () {
      expect(normalizeContent('  hi  '), '  hi  ');
      expect(normalizeContent(''), '');
    });
  });
}
