import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' hide ErrorCode;

import '../../core/errors/error_codes.dart';
import '../../features/auth/auth_service.dart';
import 'error_mapping.dart';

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
      final code = _errorCodeOf(e);
      throw AuthFailure(invalidCredentials: code == ErrorCode.invalidCredentials, message: e.message, errorCode: code);
    } on Object catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.toString());
    }
  }

  /// SDK 오류 → spec §7.3 코드 (00 §6). 코드 문자열이 없는 옛 응답은 문구로 한 번 더 본다.
  static ErrorCode? _errorCodeOf(AuthException e) {
    final mapped = authErrorCodeOf(code: e.code, status: int.tryParse(e.statusCode ?? ''));
    if (mapped != null) {
      return mapped;
    }
    return e.message.toLowerCase().contains('invalid login credentials') ? ErrorCode.invalidCredentials : null;
  }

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
