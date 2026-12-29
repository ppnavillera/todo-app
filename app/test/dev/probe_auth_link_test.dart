@TestOn('vm')
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:todo_app/dev/auth_probe_auth.dart';
import 'package:todo_app/dev/supabase_probe_auth.dart';

/// 앱이 링크를 받는 길 전체: OS 가 준 링크 → SDK → 앱의 거름 (00 §6, 보안 검토 S1). `Supabase.initialize` 는 한 번만 되므로
/// 시험 하나에서 순서대로 본다. 서버에는 닿지 않는다 (시험의 HTTP 는 모두 400).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('§6 S1·L8 토큰이 든 링크와 다른 주소의 링크는 SDK 가 처리하지 않고, 링크의 글은 결과에 싣지 않는다', () async {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MockStreamHandlerEventSink? links;
    messenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, sink) => links = sink),
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/messages'),
      (_) async => null,
    );

    final auth = await SupabaseProbeAuth.initialize(
      url: 'http://localhost:54321',
      anonKey: 'anon-key',
    );
    final events = <ProbeAuthEvent>[];
    final sub = auth.events.listen(events.add);
    Future<void> open(String link) async {
      links!.success(link);
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    expect(links, isNotNull);
    const app = 'io.github.ppnavillera.halilapp://reset-password';
    for (final link in [
      '$app#access_token=a&refresh_token=r&expires_in=3600&token_type=bearer',
      '$app?error_description=x&access_token=a',
      'io.github.ppnavillera.halilapp://login?error_description=x',
    ]) {
      await open(link);
      expect(events, isEmpty, reason: link);
      expect(Supabase.instance.client.auth.currentSession, isNull);
    }

    // 재설정 주소의 오류는 SDK 까지 간다 (거름이 모두 막는 것이 아니다).
    await open('$app?error=access_denied&error_description=expired');
    expect(events.single, isA<ProbeCodeExchangeFailed>());

    // 링크에 넣은 글은 결과에 실리지 않는다 (보안 검토 L8). `#` 뒤에 실어도 같다.
    for (final link in [
      '$app?error=EVIL&error_code=EVIL&error_description=EVIL',
      '$app#error=access_denied&error_code=otp_expired&error_description=EVIL',
    ]) {
      events.clear();
      await open(link);
      final failed = events.whereType<ProbeCodeExchangeFailed>().last;
      expect(failed.message, isNot(contains('EVIL')), reason: link);
      expect(failed.expired, link.contains('otp_expired'), reason: link);
    }
    await sub.cancel();
  });
}
