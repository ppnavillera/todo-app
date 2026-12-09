import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' hide ErrorCode;

import '../../core/errors/error_codes.dart';
import '../../features/auth/auth_service.dart';
import 'error_mapping.dart';

/// [AuthService] 의 Supabase 구현. 세션 저장·자동 갱신은 SDK 가 한다 (00 §6).
/// `Supabase.initialize` 는 `SupabaseProbeAuth.initialize` 가 이미 불렀다 (스프린트 0 의 재설정 링크 처리와 같은 초기화).
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client, {required this.redirectTo});

  final SupabaseClient _client;

  /// 재설정 메일의 돌아올 주소 (`resetPasswordRedirectUrl()`).
  final String redirectTo;

  GoTrueClient get _auth => _client.auth;

  @override
  String? get currentUserId => _auth.currentUser?.id;

  @override
  String? get currentUserEmail => _auth.currentUser?.email;

  @override
  Stream<String?> get userIdChanges => _auth.onAuthStateChange.map((state) => state.session?.user.id).distinct();

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (e) {
      final code = _errorCodeOf(e);
      throw AuthFailure(invalidCredentials: code == ErrorCode.invalidCredentials, message: e.message);
    } on Object catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.toString());
    }
  }

  @override
  Future<bool> emailExists(String email) async {
    try {
      final result = await _client.rpc<dynamic>('email_exists', params: {'p_email': email});
      if (result is bool) {
        return result;
      }
      throw const AuthFailure(invalidCredentials: false, message: '가입 여부를 확인하지 못했습니다.');
    } on AuthFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.message);
    } on Object catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.toString());
    }
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    try {
      final response = await _auth.signUp(email: email, password: password);
      if (response.session == null) {
        // 이메일 확인을 켠 서버. 이번 계약은 확인 없이 바로 들어가는 것이 기준이다 (Q81).
        throw const AuthFailure(invalidCredentials: false, message: '가입은 됐지만 로그인되지 않았습니다.');
      }
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      final code = _errorCodeOf(e);
      throw AuthFailure(invalidCredentials: false, emailTaken: code == ErrorCode.emailTaken, message: e.message);
    } on Object catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.toString());
    }
  }

  @override
  Future<void> signOut() async {
    try {
      // 범위 인자 없이 부른다: 이 SDK 의 기본 범위가 「이 기기만 끊기」(local)다 — Q17. 0단계 검사(A15)도 범위 글자를 소스에 두지 않는다.
      await _auth.signOut();
    } on AuthException catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.message);
    } on Object catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.toString());
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    try {
      await _auth.resetPasswordForEmail(email, redirectTo: redirectTo);
    } on AuthException catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.message);
    } on Object catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.toString());
    }
  }

  @override
  Future<void> updatePassword(String password) async {
    try {
      await _auth.updateUser(UserAttributes(password: password));
    } on AuthException catch (e) {
      throw AuthFailure(invalidCredentials: false, message: e.message);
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
