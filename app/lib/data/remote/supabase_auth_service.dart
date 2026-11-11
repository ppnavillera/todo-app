import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/auth_service.dart';

/// [AuthService] 의 Supabase 구현. 세션 저장·자동 갱신은 SDK 가 한다 (00 §6).
/// `Supabase.initialize` 는 `SupabaseProbeAuth.initialize` 가 이미 불렀다 (스프린트 0 의 재설정 링크 처리와 같은 초기화).
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client);

  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  @override
  String? get currentUserId => _auth.currentUser?.id;

  @override
  Stream<String?> get userIdChanges => _auth.onAuthStateChange.map((state) => state.session?.user.id).distinct();

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (e) {
      throw AuthFailure(invalidCredentials: _isInvalidCredentials(e), message: e.message);
    } on Object catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.toString());
    }
  }

  static bool _isInvalidCredentials(AuthException e) =>
      e.code == 'invalid_credentials' || e.message.toLowerCase().contains('invalid login credentials');

  @override
  Future<bool> refreshSession() async {
    try {
      final response = await _auth.refreshSession();
      return response.session != null;
    } on Object {
      return false;
    }
  }
}
