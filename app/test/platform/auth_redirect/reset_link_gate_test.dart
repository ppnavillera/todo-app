import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/auth_redirect/auth_redirect.dart';

/// 링크 가운데 SDK 에 넘기는 것 (00 §6 비밀번호 재설정, 보안 검토 S1, 사람 결정 2026-12-26): 링크에서 `code` 와 오류만 받고
/// 재설정 주소만 받는다. 토큰이 든 링크를 받으면 남이 만든 링크 하나로 앱이 그 사람의 계정으로 바뀐다.
void main() {
  const app = 'io.github.ppnavillera.halilapp://reset-password';
  const web = 'https://example.test/reset-password';
  const tokens =
      'access_token=a&refresh_token=r&expires_in=3600&token_type=bearer';

  for (final (name, base, isWeb) in [('안드로이드', app, false), ('웹', web, true)]) {
    bool accepts(String link) =>
        isResetPasswordLink(Uri.parse(link), isWeb: isWeb);

    group('§6 S1 $name', () {
      test('§6 재설정 주소의 code 와 오류는 받는다', () {
        for (final rest in [
          '?code=abc',
          '#code=abc',
          '?error=access_denied&error_code=otp_expired&error_description=x',
          '#error_description=x',
          '?error_code=otp_expired',
          '?error=access_denied#error=access_denied',
        ]) {
          expect(accepts('$base$rest'), isTrue, reason: rest);
        }
      });

      test('§6 토큰이 든 링크는 code 나 오류가 함께 있어도 받지 않는다', () {
        for (final rest in [
          '?$tokens',
          '#$tokens',
          '#$tokens&type=recovery',
          '?code=abc&$tokens',
          '?code=abc#$tokens',
          '?error=x#$tokens',
          '?access%5Ftoken=a',
          '?refresh_token=r&code=abc',
        ]) {
          expect(accepts('$base$rest'), isFalse, reason: rest);
        }
      });

      test('§6 code 도 오류도 없으면 받지 않는다', () {
        for (final rest in ['', '?type=recovery', '#x', '?next=code']) {
          expect(accepts('$base$rest'), isFalse, reason: rest);
        }
      });
    });
  }

  test('§6 S1 재설정 주소가 아니면 받지 않는다', () {
    for (final link in [
      'io.github.ppnavillera.halilapp://login?code=abc',
      'io.github.ppnavillera.halilapp://reset-password.evil?code=abc',
      'io.github.ppnavillera.halilapp:///reset-password?code=abc',
      'io.github.ppnavillera.halilapp://reset-password/other?code=abc',
      'other.scheme://reset-password?code=abc',
      // 안드로이드에는 웹 주소 필터가 없다: 다른 앱이 직접 보낸 것이다.
      'https://example.test/reset-password?code=abc',
    ]) {
      expect(
        isResetPasswordLink(Uri.parse(link), isWeb: false),
        isFalse,
        reason: link,
      );
    }
    for (final link in [
      'https://example.test/?code=abc',
      'https://example.test/login?code=abc',
      'https://example.test/reset-password/x?code=abc',
      'https://example.test/x/reset-password?code=abc',
      'io.github.ppnavillera.halilapp://reset-password?code=abc',
    ]) {
      expect(
        isResetPasswordLink(Uri.parse(link), isWeb: true),
        isFalse,
        reason: link,
      );
    }
    expect(
      isResetPasswordLink(
        Uri.parse('io.github.ppnavillera.halilapp://reset-password/?code=abc'),
        isWeb: false,
      ),
      isTrue,
    );
    // 메일의 돌아올 주소는 늘 받는 모양이다.
    for (final isWeb in [true, false]) {
      final back = resetPasswordRedirectUrl(
        isWeb: isWeb,
        webBase: Uri.parse('http://localhost:8080/login'),
      );
      expect(
        isResetPasswordLink(Uri.parse('$back?code=abc'), isWeb: isWeb),
        isTrue,
        reason: back,
      );
    }
  });
}
