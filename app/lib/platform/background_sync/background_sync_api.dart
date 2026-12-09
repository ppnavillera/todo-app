/// 안드로이드 주기 동기화(백그라운드)를 앱이 부르는 얇은 인터페이스. 플러그인·isolate 를 모른다 (순수 Dart).
///
/// 구현은 `android/background_sync_android.dart`, 웹·테스트는 `background_sync_stub.dart`(아무것도 안 한다).
library;

abstract interface class BackgroundSync {
  /// 세션이 있는 앱이 열린 뒤(로그인된 사용자 ID 가 정해진 때) 부른다: 주기 작업을 등록하고 본체의 세션 응답 포트를 올린다.
  /// 여러 번 불러도 같다. 실패해도 예외를 밖으로 내지 않는다.
  Future<void> start();

  /// 앱 세션이 끝난다(로그아웃·사용자 바뀜 등). 본체의 응답 포트를 내린다. 작업 취소는 하지 않는다 — 로그아웃 때만 [cancelPeriodic].
  Future<void> stop();

  /// 사용자가 로그아웃했다: 주기 작업 등록을 취소한다 (Q76 임시, 4A-1 계약 단계 2). 실패해도 예외를 밖으로 내지 않는다.
  /// 웹·테스트 스텁은 아무것도 안 한다.
  Future<void> cancelPeriodic();
}
