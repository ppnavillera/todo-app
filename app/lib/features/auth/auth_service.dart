import '../../data/sync/sync_engine.dart';

/// 인증 호출 실패. [invalidCredentials] 가 true 면 이메일·비밀번호가 틀린 것이고(spec §7.3 `INVALID_CREDENTIALS`),
/// [emailTaken] 이 true 면 이미 가입된 이메일이다(spec §7.3 `EMAIL_TAKEN`).
/// 둘 다 아니면(네트워크 끊김·429·서버 거절 등) [message] 는 SDK 오류 문구 그대로다 (Q30 방식, 계약 단계 2).
class AuthFailure implements Exception {
  const AuthFailure({required this.invalidCredentials, required this.message, this.emailTaken = false});

  final bool invalidCredentials;
  final bool emailTaken;
  final String message;

  @override
  String toString() => message;
}

/// 인증 호출의 얇은 인터페이스. 화면은 이것만 안다 (Supabase 타입을 이 밖으로 내보내지 않는다).
/// 실제 구현은 `data/remote/supabase_auth_service.dart`, 테스트는 가짜를 쓴다.
///
/// [SessionRefresher] 는 만료된 접근 토큰(401)을 받았을 때 동기화 엔진이 부른다.
abstract interface class AuthService implements SessionRefresher {
  /// 지금 로그인된 사용자 ID. 앱을 열 때 저장소에서 복원된 세션도 포함한다. 없으면 null.
  String? get currentUserId;

  /// 지금 로그인된 사용자의 이메일 (메뉴 머리에 보인다). 모르면 null.
  String? get currentUserEmail;

  /// 사용자 ID 변화. 로그인하면 ID, 로그아웃되거나 세션이 끊기면 null.
  Stream<String?> get userIdChanges;

  /// 이메일·비밀번호 로그인. 실패하면 [AuthFailure].
  Future<void> signIn({required String email, required String password});

  /// 그 이메일로 가입된 계정이 있는가 (서버 `email_exists`, Q81·Q89). [email] 은 이미 정리된 값이다.
  /// 호출 실패(끊김·429)는 [AuthFailure] 로 던진다 — 「없다」로 보지 않는다.
  Future<bool> emailExists(String email);

  /// 이메일 확인 없이 가입하고 바로 로그인된다 (Q81). 이미 가입된 이메일이면 [AuthFailure.emailTaken].
  /// 서버가 거절하면(예: 72바이트를 넘는 비밀번호) [AuthFailure] 의 [AuthFailure.message] 가 서버 안내다.
  Future<void> signUp({required String email, required String password});

  /// 이 기기의 세션만 끊는다 (`signOut(local)`, Q17). 로컬 DB·대기열은 건드리지 않는다 (Q32).
  Future<void> signOut();

  /// 재설정 메일 요청 (00 §6). 요청이 성공하면 그 이메일이 있든 없든 같은 결과다. 실패하면 [AuthFailure].
  Future<void> requestPasswordReset(String email);

  /// 재설정 세션에서 새 비밀번호를 저장한다. 실패하면 [AuthFailure].
  Future<void> updatePassword(String password);
}
