@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide ErrorCode;
import 'package:todo_app/core/errors/error_codes.dart';
import 'package:todo_app/data/remote/error_mapping.dart';
import 'package:todo_app/data/remote/supabase_auth_service.dart';
import 'package:todo_app/features/auth/auth_service.dart';

import '../../support/fake_http.dart';

/// 00 §6 인증 SDK 오류 → spec §7.3 코드 (A21 (라)). 가짜 HTTP 가 인증 서버 응답을 흉내 낸다.
void main() {
  Future<AuthFailure?> signIn(FakeResponse Function(RecordedRequest r) handler) async {
    final backend = FakeBackend(handler);
    addTearDown(backend.dispose);
    final service = SupabaseAuthService(backend.client, redirectTo: 'https://example.com/reset-password');
    return service.signIn(email: 'a@example.com', password: 'secret123').then<AuthFailure?>((_) => null, onError: (Object e) => e as AuthFailure);
  }

  /// SDK 가 던진 로그인 오류에서 코드를 읽는다 (`authErrorCodeOf` 단위 동작 확인).
  Future<ErrorCode?> sdkErrorCode(int status, String code) async {
    final backend = FakeBackend((_) => FakeResponse.json(status, {'code': status, 'error_code': code, 'msg': 'x'}));
    addTearDown(backend.dispose);
    final error = await backend.client.auth
        .signInWithPassword(email: 'a@example.com', password: 'secret123')
        .then<AuthException?>((_) => null, onError: (Object e) => e as AuthException);
    return authErrorCodeOf(code: error!.code, status: int.tryParse(error.statusCode ?? ''));
  }

  test('00 §6 spec §7.3 로그인 400 invalid_credentials → INVALID_CREDENTIALS', () async {
    final failure = await signIn((_) => FakeResponse.json(400, {'code': 400, 'error_code': 'invalid_credentials', 'msg': 'Invalid login credentials'}));
    expect(failure!.invalidCredentials, isTrue);
    expect(await sdkErrorCode(400, 'invalid_credentials'), ErrorCode.invalidCredentials);
  });

  test('00 §6 로그인 429 over_request_rate_limit → RATE_LIMITED (자격 증명 실패가 아니다)', () async {
    final failure = await signIn((_) => FakeResponse.json(429, {'code': 429, 'error_code': 'over_request_rate_limit', 'msg': 'Request rate limit reached'}));
    expect(failure!.invalidCredentials, isFalse);
    expect(await sdkErrorCode(429, 'over_request_rate_limit'), ErrorCode.rateLimited);
  });

  test('00 §6 네트워크가 끊기면 코드가 없고 자격 증명 실패도 아니다', () async {
    final failure = await signIn((_) => throw StateError('socket closed'));
    expect(failure, isNotNull);
    expect(failure!.invalidCredentials, isFalse);
    expect(failure.message, isNotEmpty, reason: 'SupabaseAuthService 가 던진 AuthFailure 에 SDK 오류 문구가 그대로 있다');
    // SupabaseAuthService 가 받는 것과 같은 SDK 오류(같은 끊긴 응답)에서 코드를 읽으면 없다.
    final backend = FakeBackend((_) => throw StateError('socket closed'));
    addTearDown(backend.dispose);
    final error = await backend.client.auth
        .signInWithPassword(email: 'a@example.com', password: 'secret123')
        .then<Object?>((_) => null, onError: (Object e) => e);
    expect(error, isA<AuthException>(), reason: 'SDK 는 끊김도 AuthException 으로 던진다');
    final sdkError = error! as AuthException;
    expect(authErrorCodeOf(code: sdkError.code, status: int.tryParse(sdkError.statusCode ?? '')), isNull, reason: '네트워크 끊김은 코드가 아니다');
  });

  test('00 §6 가입 422 user_already_exists·email_exists 를 SDK 가 던진 오류에서 EMAIL_TAKEN 으로 바꾼다 (가입 호출은 4단계)', () async {
    for (final code in ['user_already_exists', 'email_exists']) {
      final backend = FakeBackend((_) => FakeResponse.json(422, {'code': 422, 'error_code': code, 'msg': 'User already registered'}));
      addTearDown(backend.dispose);
      final error = await backend.client.auth.signUp(email: 'a@example.com', password: 'secret123').then<AuthException?>((_) => null, onError: (Object e) => e as AuthException);
      expect(authErrorCodeOf(code: error!.code, status: int.tryParse(error.statusCode ?? '')), ErrorCode.emailTaken, reason: code);
    }
  });
}
