@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/data/sync/session_link.dart';
import 'package:todo_app/platform/background_sync/android/session_storage_sdk.dart';

import '../../support/fake_http.dart';

/// 00 §6 세션, Q70, 3C 계약 B12 (바): 「본체 없음」 경로의 SDK 연결 — **실제 `GoTrueClient`** 에 가짜 HTTP·가짜 저장소를 붙인다.
/// 만료 판정은 순수 부분(`SessionExpiry`, 가짜 시계) 한 곳이고 이 어댑터는 판정하지 않는다 (W1): 경계 테스트는 SDK 의 벽시계에 기대지 않는다.
/// VM 전용 (Chrome 목록에 넣지 않는다).
final DateTime _t0 = DateTime.utc(2026, 12, 4, 10);
int get _t0Seconds => _t0.millisecondsSinceEpoch ~/ 1000;

/// SDK 는 만료 시각(`Session.expiresAt`)을 접근 토큰(JWT)의 `exp` 에서 읽는다(저장 JSON 의 `expires_at` 은 무시). 시험용 JWT 를 만든다.
String _jwt(int exp, String tag) {
  String part(Map<String, Object?> value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'exp': exp, 'tag': tag})}.signature';
}

Map<String, Object?> _sessionJson({
  required String access,
  required String refresh,
  required int expiresAt,
}) => {
  'access_token': _jwt(expiresAt, access),
  'token_type': 'bearer',
  'expires_in': 3600,
  'expires_at': expiresAt,
  'refresh_token': refresh,
  'user': {
    'id': 'user-a',
    'aud': 'authenticated',
    'app_metadata': <String, Object?>{},
    'user_metadata': <String, Object?>{},
    'created_at': '2026-11-01T00:00:00Z',
  },
};

/// 가짜 저장소: 호출 기록으로 판정한다 (W2).
class _FakeLocalStorage extends LocalStorage {
  _FakeLocalStorage(this.value);

  String? value;
  int persistCalls = 0;
  int removeCalls = 0;
  int initializeCalls = 0;

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<bool> hasAccessToken() async => value != null;

  @override
  Future<String?> accessToken() async => value;

  @override
  Future<void> persistSession(String persistSessionString) async {
    persistCalls++;
    value = persistSessionString;
  }

  @override
  Future<void> removePersistedSession() async {
    removeCalls++;
    value = null;
  }
}

class _NetworkDownClient extends http.BaseClient {
  int sends = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    sends++;
    throw http.ClientException('network down');
  }
}

class _Rig {
  _Rig({
    required int secondsLeft,
    http.Client? httpClient,
    FakeResponse Function(RecordedRequest)? handler,
  }) : clock = FakeClock(_t0),
       fakeHttp = httpClient == null ? FakeHttpClient(handler) : null,
       client = httpClient {
    storage = _FakeLocalStorage(
      jsonEncode(
        _sessionJson(
          access: 'access-old',
          refresh: 'refresh-old',
          expiresAt: _t0Seconds + secondsLeft,
        ),
      ),
    );
  }

  final FakeClock clock;
  final FakeHttpClient? fakeHttp;
  final http.Client? client;
  late final _FakeLocalStorage storage;
  final List<GoTrueClient> created = [];
  final List<AuthChangeEvent> events = [];

  SdkSessionStorage get sdk => SdkSessionStorage(
    storage: storage,
    newAuth: () {
      final auth = GoTrueClient(
        url: 'http://localhost:54321/auth/v1',
        headers: {'apikey': 'anon-key'},
        autoRefreshToken: false,
        httpClient: fakeHttp ?? client,
      );
      auth.onAuthStateChange.listen(
        (state) => events.add(state.event),
        onError: (Object _) {},
      );
      created.add(auth);
      return auth;
    },
  );

  BackgroundSessionSource source() => BackgroundSessionSource(
    channel: _NoMainChannel(),
    storage: sdk,
    expiry: SessionExpiry(
      clock: clock,
      marginSeconds: sdkSessionExpiryMarginSeconds,
    ),
    scheduler: FakeScheduler(clock),
    log: (_) {},
  );

  int get refreshRequests =>
      fakeHttp?.requests.where((r) => r.path.endsWith('/token')).length ?? 0;
}

class _NoMainChannel implements MainSessionChannel {
  @override
  Object? lookup() => null;

  @override
  Future<Map<String, String>> request(
    Object port, {
    required Future<void> abandoned,
  }) => throw UnimplementedError();

  @override
  void remove() {}
}

FakeResponse _refreshOk(RecordedRequest request) => FakeResponse.json(
  200,
  _sessionJson(
    access: 'access-new',
    refresh: 'refresh-new',
    expiresAt: _t0Seconds + 3600,
  ),
);

void main() {
  group('§6 Q70 B12 (바) 「본체 없음」 SDK 연결: 실제 GoTrueClient + 가짜 HTTP·가짜 저장소', () {
    test(
      '§6 만료 세션(29초 남음) → 갱신 요청 1, 저장소에 새 세션 쓰기 1, 저장소 삭제 0, signedOut 0',
      () async {
        final rig = _Rig(secondsLeft: 29, handler: _refreshOk);
        final outcome = await rig.source().obtain();
        await pumpEventQueue();
        expect(outcome.kind, SessionOutcomeKind.granted);
        expect(
          outcome.tokens!.accessToken,
          _jwt(_t0Seconds + 3600, 'access-new'),
        );
        expect(rig.refreshRequests, 1);
        final refreshRequest = rig.fakeHttp!.requests.single;
        expect(
          refreshRequest.uri.queryParameters['grant_type'],
          'refresh_token',
        );
        expect(jsonDecode(refreshRequest.body)['refresh_token'], 'refresh-old');
        expect(rig.storage.persistCalls, 1);
        expect(rig.storage.removeCalls, 0);
        final saved = jsonDecode(rig.storage.value!) as Map<String, dynamic>;
        expect(saved['access_token'], _jwt(_t0Seconds + 3600, 'access-new'));
        expect(saved['refresh_token'], 'refresh-new');
        expect(rig.events, isNot(contains(AuthChangeEvent.signedOut)));
      },
    );

    test('§6 경계(주입한 시계): 30초 남음 → 갱신 요청 0·저장소 쓰기 0, 저장된 접근 토큰으로 진행', () async {
      final rig = _Rig(secondsLeft: 30, handler: _refreshOk);
      final outcome = await rig.source().obtain();
      expect(outcome.kind, SessionOutcomeKind.granted);
      expect(outcome.tokens!.accessToken, _jwt(_t0Seconds + 30, 'access-old'));
      expect(rig.refreshRequests, 0);
      expect(rig.fakeHttp!.requests, isEmpty);
      expect(rig.storage.persistCalls, 0);
      expect(rig.created, isEmpty, reason: '만료가 아니면 SDK 클라이언트를 만들지도 않는다');
    });

    test(
      '§6 갱신이 네트워크 오류 → error, 저장소 세션 그대로(쓰기 0·삭제 0), signedOut 0, 어댑터의 갱신 호출은 한 번',
      () async {
        final down = _NetworkDownClient();
        final rig = _Rig(secondsLeft: -100, httpClient: down);
        final before = rig.storage.value;
        final outcome = await rig.source().obtain();
        await pumpEventQueue();
        expect(outcome.kind, SessionOutcomeKind.error);
        // SDK 는 네트워크 오류를 안에서 몇 번(실측 6번, 약 12초) 다시 보낸다 — 우리 쪽 「한 번」은 어댑터가 SDK 갱신을 한 번 부른다는 뜻이다.
        // 응답을 못 받은 요청이라 갱신 토큰이 쓰이지 않았고, 서버가 받았어도 재사용 허용 시간 안의 되풀이는 같은 새 세션을 돌려준다.
        expect(down.sends, greaterThanOrEqualTo(1));
        expect(rig.created, hasLength(1));
        expect(rig.storage.value, before);
        expect(rig.storage.persistCalls, 0);
        expect(rig.storage.removeCalls, 0);
        expect(rig.events, isNot(contains(AuthChangeEvent.signedOut)));
      },
    );

    test(
      '§6 P4 서버가 갱신 토큰을 거절(400 refresh_token_not_found) → error, 이 어댑터는 저장소를 지우지 않는다 (기록만)',
      () async {
        final rig = _Rig(
          secondsLeft: -100,
          handler: (_) => FakeResponse.json(400, {
            'code': 400,
            'error_code': 'refresh_token_not_found',
            'msg': 'Invalid Refresh Token: Refresh Token Not Found',
          }),
        );
        final outcome = await rig.source().obtain();
        await pumpEventQueue();
        expect(outcome.kind, SessionOutcomeKind.error);
        expect(rig.refreshRequests, 1);
        expect(rig.storage.persistCalls, 0);
        expect(
          rig.storage.removeCalls,
          0,
          reason:
              'P4: 거절 응답으로 저장소를 지우면 본체가 방금 저장한 새 세션을 지울 수 있다. 정리는 본체의 SDK 가 한다',
        );
        expect(rig.storage.value, isNotNull);
        // 쓰고 버린 갱신용 클라이언트 안에서만 SDK 가 로그아웃 처리를 한다 (저장소와 무관, 기록용).
        expect(rig.events, contains(AuthChangeEvent.signedOut));
      },
    );

    test(
      '§6 W1 이 어댑터는 만료를 판정하지 않는다: 저장 세션을 읽을 때 SDK 의 벽시계로 거르지 않는다 (지난 세션도 그대로 돌려줌)',
      () async {
        final rig = _Rig(secondsLeft: -100000, handler: _refreshOk);
        final stored = await rig.sdk.read();
        expect(stored, isNotNull);
        expect(
          stored!.tokens.accessToken,
          _jwt(_t0Seconds - 100000, 'access-old'),
        );
        expect(stored.tokens.expiresAtSeconds, _t0Seconds - 100000);
        expect(stored.refreshToken, 'refresh-old');
        expect(rig.storage.initializeCalls, 1);
      },
    );

    test('§6 저장소에 세션이 없으면 null', () async {
      final rig = _Rig(secondsLeft: 100, handler: _refreshOk);
      rig.storage.value = null;
      expect(await rig.sdk.read(), isNull);
    });
  });

  group('§6 Q70 SDK 상수·키의 출처와 일치', () {
    test(
      '§6 만료 여유 sdkSessionExpiryMarginSeconds(30)가 SDK 실제 Session.isExpired 와 맞는다 (25초 남음 → 만료, 35초 남음 → 아님)',
      () {
        Session sessionLeft(int seconds) {
          final expiresAt =
              DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds;
          return Session.fromJson(
            _sessionJson(access: 'a', refresh: 'r', expiresAt: expiresAt),
          )!;
        }

        expect(sdkSessionExpiryMarginSeconds, 30);
        expect(
          sessionLeft(sdkSessionExpiryMarginSeconds - 5).isExpired,
          isTrue,
        );
        expect(
          sessionLeft(sdkSessionExpiryMarginSeconds + 5).isExpired,
          isFalse,
        );
      },
    );

    test('§6 저장소 키는 Supabase.initialize 와 같은 sb-<프로젝트 앞부분>-auth-token', () {
      expect(
        sdkSessionStorageKey('https://abcdefgh.supabase.co'),
        'sb-abcdefgh-auth-token',
      );
      expect(
        sdkSessionStorageKey('http://localhost:54321'),
        'sb-localhost-auth-token',
      );
    });

    test('§6 갱신용 클라이언트: apikey 머리글, 링크 감지·자동 갱신 타이머 없음 (만들어도 세션이 없다)', () {
      final auth = newRefreshOnlyAuth(
        supabaseUrl: 'https://abcdefgh.supabase.co',
        anonKey: 'anon-key',
      );
      expect(auth.headers['apikey'], 'anon-key');
      expect(auth.currentSession, isNull);
      auth.dispose();
    });
  });
}
