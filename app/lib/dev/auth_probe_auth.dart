/// 0단계 확인용 인증 호출의 얇은 인터페이스 (스프린트 0 계약 2절).
///
/// 화면과 컨트롤러는 이 인터페이스만 안다. 실제 구현은 `supabase_probe_auth.dart`,
/// 테스트는 가짜를 쓴다. Supabase 타입을 이 파일 밖으로 내보내지 않는다.
/// 확인이 끝나면 `lib/dev/` 째로 지운다.
library;

/// 인증 호출이 실패했다. [message] 는 SDK 오류 문구 그대로다 (앱 공통 오류 코드 변환은 만들지 않는다).
class ProbeAuthFailure implements Exception {
  const ProbeAuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 인증 상태 변화. 로그인·로그아웃·재설정 신호를 구분해 내보낸다.
sealed class ProbeAuthEvent {
  const ProbeAuthEvent();
}

/// 이메일·비밀번호 로그인 같은 일반 로그인이 됐다.
class ProbeSignedIn extends ProbeAuthEvent {
  const ProbeSignedIn(this.email);
  final String? email;
}

/// 로그아웃됐다.
class ProbeSignedOut extends ProbeAuthEvent {
  const ProbeSignedOut();
}

/// 이번 실행에서 `AuthChangeEvent.passwordRecovery` 를 받았다 (재설정용 세션).
class ProbePasswordRecovery extends ProbeAuthEvent {
  const ProbePasswordRecovery(this.email);
  final String? email;
}

/// 이번 실행에서 `/reset-password` 링크의 `code` 를 교환해 세션이 생겼다.
class ProbeCodeExchangeSucceeded extends ProbeAuthEvent {
  const ProbeCodeExchangeSucceeded(this.email);
  final String? email;
}

/// 이번 실행에서 링크를 처리하지 못했다. [message] 에 토큰·코드 값과 링크에 실려 온 글은 없다 (보안 검토 L8).
class ProbeCodeExchangeFailed extends ProbeAuthEvent {
  const ProbeCodeExchangeFailed(this.message, {this.expired = false});
  final String message;

  /// 오류 코드가 「만료·이미 씀」이다.
  final bool expired;
}

abstract class ProbeAuth {
  /// 지금 로그인된 사용자의 이메일. 앱을 열 때 저장소에서 복원된 세션도 포함한다.
  String? get currentUserEmail;

  /// 상태 변화. 처음 듣는 쪽에게는 이번 실행에서 이미 일어난 링크 결과(재설정 신호·코드 교환 결과)를
  /// 먼저 다시 보내 준다 (웹에서 앱이 뜨기 전에 교환이 끝날 수 있어서).
  /// 저장소에서 복원된 세션만으로는 이벤트가 나오지 않는다.
  Stream<ProbeAuthEvent> get events;

  Future<void> signIn({required String email, required String password});

  /// SDK 로그아웃(갱신 토큰 폐기, 00 §6). 범위 인자를 두지 않는다.
  Future<void> signOut();

  Future<void> requestPasswordReset({required String email, required String redirectTo});
}
