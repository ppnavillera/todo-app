// VM 과 Chrome 둘 다에서 돈다 (순수 파일 `periodic_registration.dart` 만 가져온다).
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/background_sync/periodic_registration.dart';

class _CancelPlugin implements PeriodicWorkPlugin {
  _CancelPlugin({this.failOnCancel = false});

  final bool failOnCancel;
  final List<String> cancelled = [];
  int initializeCalls = 0;
  int registerCalls = 0;

  @override
  Future<void> initialize() async => initializeCalls++;

  @override
  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Duration initialDelay,
    required PeriodicExistingPolicy existing,
    required bool requiresNetwork,
  }) async =>
      registerCalls++;

  @override
  Future<void> cancelByUniqueName(String uniqueName) async {
    cancelled.add(uniqueName);
    if (failOnCancel) {
      throw StateError('취소 실패');
    }
  }
}

void main() {
  test('00 §8.1 Q76 임시: 로그아웃 취소는 주기 작업의 고유 이름으로 정확히 한 번 부른다', () async {
    final plugin = _CancelPlugin();
    await cancelPeriodicPull(plugin);
    expect(plugin.cancelled, [periodicPullUniqueName]);
    expect(plugin.registerCalls, 0);
    expect(plugin.initializeCalls, 0);
  });

  test('00 §8.1 Q76 임시: 취소가 실패해도 예외를 내지 않는다 (로그아웃은 끝났다)', () async {
    final plugin = _CancelPlugin(failOnCancel: true);
    await cancelPeriodicPull(plugin);
    expect(plugin.cancelled, [periodicPullUniqueName]);
  });
}
