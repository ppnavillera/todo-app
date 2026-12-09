import '../../platform/background_sync/background_sync_api.dart';
import '../auth/auth_service.dart';

/// 로그아웃 (ITEM-116, Q17): 이 기기의 세션만 끊고(`signOut(local)`, 확인 창 없음) 로컬 DB·대기열은 남긴다 (Q32).
/// 안드로이드는 이어서 주기 동기화 작업 등록을 취소한다 (Q76 임시, 4A-1 계약 단계 2) — 정확히 한 번 부른다.
/// 앱 화면은 인증 상태 변화(AuthGate)로 첫 화면에 돌아간다. 로그아웃이 실패하면 [AuthFailure] 를 던지고 취소는 하지 않는다.
Future<void> logOut({required AuthService auth, BackgroundSync? backgroundSync}) async {
  await auth.signOut();
  await backgroundSync?.cancelPeriodic();
}
