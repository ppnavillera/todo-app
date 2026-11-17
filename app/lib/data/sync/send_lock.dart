/// 쓰기 대기열 **보내기 권한** (Q33 결정, Q63). 순수 Dart 인터페이스 — 웹 구현은 `lib/platform/send_lock/web/` 에 둔다.
///
/// 같은 브라우저의 탭 두 개가 같은 사용자의 로컬 DB 와 쓰기 대기열을 함께 쓸 때, 보내기는 한 탭만 한다.
/// 권한이 없는 엔진은 로컬 쓰기·화면·당겨오기·구독은 그대로 하고 대기열을 서버로 보내지만 않는다.
library;

abstract interface class SendLock {
  /// 이 잠금이 여러 엔진(탭) 사이를 조율하는가. false 면 늘 권한이 있다 (안드로이드·테스트·메모리 DB 모드).
  bool get isCoordinated;

  /// 권한을 요청한다. 얻으면 [onGranted], 잃으면 [onRevoked] 를 부른다. 이미 요청했다면 아무것도 하지 않는다.
  void acquire({required void Function() onGranted, required void Function() onRevoked});

  /// 권한을 놓는다 (로그아웃·사용자 바뀜·`dispose`). 기다리던 다른 엔진이 이어받는다.
  Future<void> release();
}

/// 기본 구현: 늘 권한 있음 (안드로이드, 테스트, `navigator.locks` 가 없는 환경).
class AlwaysSendLock implements SendLock {
  const AlwaysSendLock();

  @override
  bool get isCoordinated => false;

  @override
  void acquire({required void Function() onGranted, required void Function() onRevoked}) => onGranted();

  @override
  Future<void> release() async {}
}

/// 보내기 잠금 이름 (Q63 (1)): 사용자마다 따로라서 사용자가 다르면 이름이 다르다.
String sendLockName(String userId) => 'todo-send-queue:$userId';
