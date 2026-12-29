/// 재설정 메일 링크가 이번 실행에 남긴 결과 이벤트와, 그것을 내보내는 쪽의 얇은 인터페이스 (4A-2 권장 수정 5, K7 (가)).
///
/// 정식 화면(`app/auth_link_state.dart`)은 이 파일의 타입만 안다. 0단계 확인용 인증 호출을 이 이벤트로 바꾸는 얇은 어댑터는
/// `app/app.dart` 안에 있다. 그래서 0단계 확인 화면(`lib/dev`)을 지울 때 정식 쪽 파일은 고칠 곳이 없다.
library;

/// 링크·인증 상태 변화 중 재설정 화면이 쓰는 것만 담는다.
sealed class AuthLinkEvent {
  const AuthLinkEvent();
}

/// 로그아웃됐다 (이전 링크 결과를 지운다).
class AuthLinkSignedOut extends AuthLinkEvent {
  const AuthLinkSignedOut();
}

/// 링크로 온 재설정용 세션이 생겼다 (재설정 신호 또는 코드 교환 성공).
class AuthLinkRecoveryCaught extends AuthLinkEvent {
  const AuthLinkRecoveryCaught();
}

/// 링크를 처리하지 못했다 (오류가 실린 링크·`code` 교환 실패). [expired] 는 오류 코드가 「만료·이미 씀」인가. 링크의 글은
/// 넘기지 않는다 (보안 검토 L8).
class AuthLinkCodeFailed extends AuthLinkEvent {
  const AuthLinkCodeFailed({this.expired = false});

  final bool expired;
}

/// 링크 결과 이벤트를 내보낸다. 처음 듣는 쪽에게는 이번 실행에서 이미 일어난 링크 결과를 먼저 다시 보내 준다
/// (웹에서 앱이 뜨기 전에 교환이 끝날 수 있어서) — 구현이 이 성질을 그대로 이어야 한다.
abstract interface class AuthLinkEvents {
  Stream<AuthLinkEvent> get events;
}
