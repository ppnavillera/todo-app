import 'background_sync_api.dart';

/// 웹·테스트: 주기 작업이 없다 (안드로이드 전용, 00 §8.1). 아무것도 하지 않는다.
BackgroundSync createBackgroundSync() => const _NoBackgroundSync();

class _NoBackgroundSync implements BackgroundSync {
  const _NoBackgroundSync();

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancelPeriodic() async {}
}
