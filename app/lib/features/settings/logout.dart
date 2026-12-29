import '../auth/auth_service.dart';

/// 로그아웃 (ITEM-116, Q17): 이 기기의 세션만 끊고(`signOut(local)`) 로컬 DB·대기열은 남긴다 (Q32). 저장하지 못하고 남는 글이
/// 없으면 확인 창 없이 나간다. 있으면 부르기 전에 설정 화면이 묻는다 (사람 결정 2026-12-27).
/// 주기 동기화 작업 취소(Q76)와 알림 지우기는 여기서 하지 않는다: 세션을 끝내는 곳(`SyncSession.end`)이 한다. 세션이 지워진 채
/// `signOut` 이 던져도 되게 (5C 계약 「세션 끝과 시작」).
/// 앱 화면은 인증 상태 변화(AuthGate)로 첫 화면에 돌아간다. 로그아웃이 실패하면 [AuthFailure] 를 던진다.
/// [onUserLogout] 은 사용자가 스스로 끊는다는 표시다 (치던 글 기록을 지운다). **끊기 전에** 부른다: SDK 는 서버 응답 전에
/// 세션을 지우고 알리며, 그 뒤 서버 요청이 실패해 여기서 던져도 로그아웃은 된 것이다 (그때는 [onLogoutFailed] 를 부르기 전에
/// 앱이 이미 묶음을 끝냈다). 세션이 남은 실패면 [onLogoutFailed] 가 표시를 되돌린다.
Future<void> logOut({
  required AuthService auth,
  void Function()? onUserLogout,
  void Function()? onLogoutFailed,
}) async {
  onUserLogout?.call();
  try {
    await auth.signOut();
  } on Object {
    onLogoutFailed?.call();
    rethrow;
  }
}
