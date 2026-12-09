@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/supabase_auth_service.dart';
import 'package:todo_app/features/auth/auth_service.dart';

import '../../support/fake_http.dart';

/// 4A-1 계약 단계 2: `email_exists`·가입·재설정 요청의 Supabase 구현 (Q81·Q89, 00 §6). 가짜 HTTP 가 서버 응답을 흉내 낸다.
void main() {
  const redirect = 'https://example.com/reset-password';

  SupabaseAuthService serviceOn(FakeBackend backend) => SupabaseAuthService(backend.client, redirectTo: redirect);

  Future<AuthFailure?> failureOf(Future<Object?> Function() call) =>
      call().then<AuthFailure?>((_) => null, onError: (Object e) => e as AuthFailure);

  test('§7.2 Q89 email_exists 는 rpc 로 정리된 이메일 한 값만 보내고 불리언을 그대로 돌려준다', () async {
    final backend = FakeBackend((_) => FakeResponse.json(200, true));
    addTearDown(backend.dispose);
    expect(await serviceOn(backend).emailExists('a@b.com'), isTrue);
    expect(backend.last.method, 'POST');
    expect(backend.last.path, '/rest/v1/rpc/email_exists');
    expect(backend.last.json, {'p_email': 'a@b.com'});

    final none = FakeBackend((_) => FakeResponse.json(200, false));
    addTearDown(none.dispose);
    expect(await serviceOn(none).emailExists('x@y.com'), isFalse);
  });

  test('§6 Q81 email_exists 호출이 끊기면 「없다」가 아니라 AuthFailure(SDK 문구)다', () async {
    final backend = FakeBackend((_) => throw StateError('socket closed'));
    addTearDown(backend.dispose);
    final failure = await failureOf(() => serviceOn(backend).emailExists('a@b.com'));
    expect(failure, isNotNull);
    expect(failure!.message, isNotEmpty);
    expect(failure.invalidCredentials, isFalse);
    expect(failure.emailTaken, isFalse);
  });

  test('§6 Q81 email_exists 가 429 로 거절돼도 AuthFailure 다 (가입 화면으로 가지 않는다)', () async {
    final backend = FakeBackend((_) => FakeResponse.json(429, {'code': 'over_request_rate_limit', 'message': 'Request rate limit reached'}));
    addTearDown(backend.dispose);
    final failure = await failureOf(() => serviceOn(backend).emailExists('a@b.com'));
    expect(failure, isNotNull);
    expect(failure!.message, 'Request rate limit reached');
  });

  test('§6 Q81 가입 422 user_already_exists → emailTaken (「이미 가입된 이메일입니다.」)', () async {
    final backend = FakeBackend((_) => FakeResponse.json(422, {'code': 422, 'error_code': 'user_already_exists', 'msg': 'User already registered'}));
    addTearDown(backend.dispose);
    final failure = await failureOf(() => serviceOn(backend).signUp(email: 'a@b.com', password: 'pass-1234'));
    expect(failure!.emailTaken, isTrue);
    expect(failure.invalidCredentials, isFalse);
  });

  test('§6 Q81 가입을 서버가 거절하면(예: 72바이트 초과) emailTaken 이 아니고 서버 안내 문구가 그대로다', () async {
    final backend = FakeBackend((_) => FakeResponse.json(422, {'code': 422, 'error_code': 'weak_password', 'msg': 'Password cannot be longer than 72 bytes'}));
    addTearDown(backend.dispose);
    final failure = await failureOf(() => serviceOn(backend).signUp(email: 'a@b.com', password: '가' * 25));
    expect(failure!.emailTaken, isFalse);
    expect(failure.message, 'Password cannot be longer than 72 bytes');
  });

  test('§6 Q81 가입 응답에 세션이 없으면(이메일 확인을 켠 서버) 들어간 것으로 치지 않고 AuthFailure 다', () async {
    final backend = FakeBackend((_) => FakeResponse.json(200, {'id': 'u1', 'email': 'a@b.com', 'aud': 'authenticated', 'created_at': '2026-12-09T00:00:00Z'}));
    addTearDown(backend.dispose);
    final failure = await failureOf(() => serviceOn(backend).signUp(email: 'a@b.com', password: 'pass-1234'));
    expect(failure, isNotNull);
  });

  test('00 §6 재설정 요청은 이메일과 돌아올 주소를 보낸다 (요청이 성공하면 이메일과 관계없이 같다)', () async {
    final backend = FakeBackend((_) => FakeResponse.json(200, <String, Object?>{}));
    addTearDown(backend.dispose);
    await serviceOn(backend).requestPasswordReset('a@b.com');
    expect(backend.last.method, 'POST');
    expect(backend.last.path, '/auth/v1/recover');
    expect(backend.last.query['redirect_to'], redirect);
    expect((backend.last.json! as Map)['email'], 'a@b.com');
  });

  test('00 §6 재설정 요청이 429 로 거절되면 AuthFailure(SDK 문구)다', () async {
    final backend = FakeBackend((_) => FakeResponse.json(429, {'code': 429, 'error_code': 'over_email_send_rate_limit', 'msg': 'email rate limit exceeded'}));
    addTearDown(backend.dispose);
    final failure = await failureOf(() => serviceOn(backend).requestPasswordReset('a@b.com'));
    expect(failure!.message, 'email rate limit exceeded');
  });

  test('00 §6 Q17 세션이 없을 때 signOut(local)은 오류 없이 끝난다 (서버를 부르지 않는다)', () async {
    final backend = FakeBackend();
    addTearDown(backend.dispose);
    await serviceOn(backend).signOut();
    expect(backend.requests.where((r) => r.path.contains('/logout')), isEmpty);
  });
}
