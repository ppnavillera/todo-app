import '../../core/errors/error_codes.dart';
import '../../data/sync/sync_engine.dart';

/// 로그인 실패. [invalidCredentials] 가 true 면 이메일·비밀번호가 틀린 것이고(spec §7.3 `INVALID_CREDENTIALS`),
/// 아니면(네트워크 끊김·429 등) [message] 는 SDK 오류 문구 그대로다 (Q30 임시).
class AuthFailure implements Exception {
  const AuthFailure({required this.invalidCredentials, required this.message, this.errorCode});

  final bool invalidCredentials;
  final String message;

  /// spec §7.3 코드 (`INVALID_CREDENTIALS`·`EMAIL_TAKEN`·`RATE_LIMITED`, 00 §6). 네트워크 끊김 등 코드가 없으면 null.
  final ErrorCode? errorCode;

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

  /// 사용자 ID 변화. 로그인하면 ID, 로그아웃되거나 세션이 끊기면 null.
  Stream<String?> get userIdChanges;

  /// 이메일·비밀번호 로그인. 실패하면 [AuthFailure].
  Future<void> signIn({required String email, required String password});
}
