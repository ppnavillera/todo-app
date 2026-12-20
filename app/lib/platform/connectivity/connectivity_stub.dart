/// 웹이 아닌 플랫폼: 복구 알림이 없다 (재시도 타이머가 대신한다).
Stream<void> networkRecoveryEvents() => const Stream<void>.empty();

/// 지금 인터넷에 연결돼 있는가. 알 수 없는 플랫폼은 연결된 것으로 본다 (서버 요청이 실패로 알린다).
Future<bool> networkIsOnline() async => true;
