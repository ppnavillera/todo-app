import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/auth_redirect/auth_redirect.dart';

void main() {
  group('00 §6 재설정 돌아올 주소', () {
    test(
      '00 §6 재설정 돌아올 주소: 웹(origin http://localhost:8080)이면 http://localhost:8080/reset-password',
      () {
        final url = resetPasswordRedirectUrl(
          isWeb: true,
          webBase: Uri.parse('http://localhost:8080/'),
        );
        expect(url, 'http://localhost:8080/reset-password');
      },
    );

    test('00 §6 재설정 돌아올 주소: 웹에서 지금 주소의 경로·질의는 빼고 origin 만 쓴다', () {
      final url = resetPasswordRedirectUrl(
        isWeb: true,
        webBase: Uri.parse('http://localhost:8080/reset-password?code=x'),
      );
      expect(url, 'http://localhost:8080/reset-password');
    });

    test('00 §6 재설정 돌아올 주소: 다른 origin 이면 그 origin 으로 만든다', () {
      final url = resetPasswordRedirectUrl(
        isWeb: true,
        webBase: Uri.parse('https://app.example.com/some/path'),
      );
      expect(url, 'https://app.example.com/reset-password');
    });

    test(
      '00 §6 재설정 돌아올 주소: 안드로이드면 io.github.ppnavillera.halilapp://reset-password',
      () {
        final url = resetPasswordRedirectUrl(
          isWeb: false,
          webBase: Uri.parse('http://localhost:8080/'),
        );
        expect(url, 'io.github.ppnavillera.halilapp://reset-password');
      },
    );
  });
}
