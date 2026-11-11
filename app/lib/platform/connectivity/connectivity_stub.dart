/// 웹이 아닌 플랫폼: 복구 알림이 없다 (재시도 타이머가 대신한다).
Stream<void> networkRecoveryEvents() => const Stream<void>.empty();
