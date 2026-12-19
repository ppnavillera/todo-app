/// 「본체 없음」 경로의 저장소 세션 SDK 연결 (Q70, 3C 계약 단계 12·15). `workmanager`·`dart:isolate` 를 가져오지 않아
/// VM 단위 테스트가 플러그인 없이 실제 `GoTrueClient` 로 돌 수 있다.
///
/// 하는 일은 둘뿐이다: (1) 저장소의 세션 JSON 을 읽는다 (2) 갱신 요청을 **한 번** 보내고 성공하면 같은 저장소에 쓴다.
/// **만료는 여기서 판정하지 않는다** — 판정은 순수 부분의 `SessionExpiry` 한 곳이다 (3C 계약 D1·W1).
/// `getSession`·`recoverSession`·`setSession`·`Supabase.initialize` 를 부르지 않는다(자동 복원은 만료 세션을 지우거나 타이머를 남긴다).
/// 갱신 클라이언트는 `autoRefreshToken: false` 라 타이머가 없고, 쓰고 나면 `dispose` 한다.
///
/// 서버가 갱신 토큰을 거절한 경우(P4: 폐기·이미 사용·없음): 이 어댑터는 **저장소 세션을 지우지 않고** 예외만 올린다.
/// 지우지 않는 이유: 같은 순간 본체가 갱신해 방금 새 세션을 저장했다면(「이미 사용됨」으로 보이는 경합) 거절 응답을 근거로
/// 저장소를 지우면 유효한 새 세션을 지운다. 정말 죽은 세션이면 앱을 열 때 SDK 가 복원을 시도하다 스스로 로그아웃하고 지운다.
library;

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/sync/session_link.dart';

/// SDK 의 접근 토큰 만료 여유(초). `gotrue` 2.27.3 `Constants.expiryMargin` (`constants.dart` 의 `Duration(seconds: 30)`)과 같다.
/// `gotrue.dart` 가 `Constants` 를 숨겨 가져올 수 없어 여기에 한 번 적는다. 일치는 `session_storage_sdk_test.dart` 가
/// 실제 `Session.isExpired` 로 확인한다(값이 바뀌면 그 테스트가 깨진다).
const int sdkSessionExpiryMarginSeconds = 30;

/// `Supabase.initialize` 가 세션을 저장하는 키 (`supabase_flutter` 2.18.3 `supabase.dart` 142행): `sb-<프로젝트 앞부분>-auth-token`.
String sdkSessionStorageKey(String supabaseUrl) =>
    'sb-${Uri.parse(supabaseUrl).host.split('.').first}-auth-token';

class SdkSessionStorage implements SessionStorage {
  SdkSessionStorage({
    required LocalStorage storage,
    required GoTrueClient Function() newAuth,
  }) : _storage = storage,
       _newAuth = newAuth;

  final LocalStorage _storage;
  final GoTrueClient Function() _newAuth;

  @override
  Future<StoredSession?> read() async {
    await _storage.initialize();
    if (!await _storage.hasAccessToken()) {
      return null;
    }
    final raw = await _storage.accessToken();
    if (raw == null) {
      return null;
    }
    final json = jsonDecode(raw);
    final session = json is Map<String, dynamic>
        ? Session.fromJson(json)
        : null;
    if (session == null) {
      return null;
    }
    return StoredSession(
      tokens: SessionTokens(
        userId: session.user.id,
        accessToken: session.accessToken,
        // 만료 시각을 알 수 없으면 0(= 이미 만료)으로 두어 갱신을 한 번 시도하게 한다.
        expiresAtSeconds: session.expiresAt ?? 0,
      ),
      refreshToken: session.refreshToken ?? '',
    );
  }

  @override
  Future<SessionTokens> refreshAndSave(StoredSession session) async {
    final auth = _newAuth();
    try {
      final response = await auth.refreshSession(session.refreshToken);
      final fresh = response.session;
      if (fresh == null) {
        throw StateError('갱신 응답에 세션이 없다');
      }
      await _storage.persistSession(jsonEncode(fresh.toJson()));
      return SessionTokens(
        userId: fresh.user.id,
        accessToken: fresh.accessToken,
        expiresAtSeconds: fresh.expiresAt ?? 0,
      );
    } finally {
      auth.dispose();
    }
  }
}

/// 갱신 요청용 클라이언트: 자동 갱신 타이머 없음, 링크 감지 없음. `SupabaseClient` 가 gotrue 를 만드는 방식과 같은 머리글을 쓴다.
GoTrueClient newRefreshOnlyAuth({
  required String supabaseUrl,
  required String anonKey,
}) => GoTrueClient(
  url: '$supabaseUrl/auth/v1',
  headers: {'apikey': anonKey, 'Authorization': 'Bearer $anonKey'},
  autoRefreshToken: false,
);
