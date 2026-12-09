import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/auth/credentials.dart';

void main() {
  group('§6 Q81 비밀번호 길이 8~64자 (가입·재설정)', () {
    test('§6 경계: 7자는 안 되고 8자는 된다', () {
      expect(isPasswordLengthValid('1234567'), isFalse);
      expect(isPasswordLengthValid('12345678'), isTrue);
    });

    test('§6 경계: 64자는 되고 65자는 안 된다', () {
      expect(isPasswordLengthValid('a' * 64), isTrue);
      expect(isPasswordLengthValid('a' * 65), isFalse);
    });

    test('§6 빈 값은 안 된다', () {
      expect(isPasswordLengthValid(''), isFalse);
    });

    test('§6 한글은 글자 수로 센다 (8자·65자)', () {
      expect(isPasswordLengthValid('가나다라마바사아'), isTrue);
      expect(isPasswordLengthValid('가' * 65), isFalse);
    });

    test('§6 한도 상수는 8과 64다', () {
      expect(passwordMinLength, 8);
      expect(passwordMaxLength, 64);
    });
  });

  group('§6 Q81 이메일 정리와 「다음」 활성 조건', () {
    test('Q81 예: " A@B.com " → a@b.com 으로 정리해 보낸다', () {
      expect(normalizeEmail('  A@B.com '), 'a@b.com');
    });

    test('Q81 `a@` 와 `@b` 는 이메일 꼴이 아니고 `a@b` 는 이메일 꼴이다', () {
      expect(isEmailShape('a@'), isFalse);
      expect(isEmailShape('@b'), isFalse);
      expect(isEmailShape('a@b'), isTrue);
    });

    test('Q81 앞뒤 공백이 있어도 꼴만 보면 된다, 안의 공백·둘째 @ 는 안 된다', () {
      expect(isEmailShape('  A@B.com '), isTrue);
      expect(isEmailShape('a b@c'), isFalse);
      expect(isEmailShape('a@b@c'), isFalse);
    });

    test('Q81 빈 값·공백만은 이메일 꼴이 아니다', () {
      expect(isEmailShape(''), isFalse);
      expect(isEmailShape('   '), isFalse);
    });
  });
}
