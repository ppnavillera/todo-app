// VM 과 Chrome 둘 다에서 돈다 (순수 파일 `periodic_registration.dart` 만 가져온다).
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/background_sync/periodic_registration.dart';

class _CancelPlugin implements PeriodicWorkPlugin {
  _CancelPlugin({this.failOnCancel = false});

  final bool failOnCancel;
  final List<String> cancelled = [];
  int initializeCalls = 0;
  int registerCalls = 0;
  String? lastName;
  bool? lastRequiresNetwork;
  Duration? lastInitialDelay;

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
  }) async {
    registerCalls++;
    lastName = uniqueName;
    lastRequiresNetwork = requiresNetwork;
    lastInitialDelay = initialDelay;
  }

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

  test('00 §8.1 5C D-나 로그아웃은 둘째 주기 작업도 취소하고, 실패해도 예외를 내지 않는다', () async {
    final plugin = _CancelPlugin(failOnCancel: true);
    await cancelPeriodicRemind(plugin);
    expect(plugin.cancelled, [periodicRemindUniqueName]);
  });

  test('00 §8.1 5C D-나 둘째 주기 작업: 세션이 있을 때만, 네트워크 조건 없이, 첫 실행은 한 주기 뒤', () async {
    final none = _CancelPlugin();
    await registerPeriodicRemind(none, hasSession: false);
    expect(none.registerCalls, 0);

    final plugin = _CancelPlugin();
    await registerPeriodicRemind(plugin, hasSession: true);
    expect(plugin.registerCalls, 1);
    expect(plugin.lastName, periodicRemindUniqueName);
    expect(periodicRemindUniqueName, isNot(periodicPullUniqueName));
    expect(plugin.lastRequiresNetwork, isFalse);
    expect(plugin.lastInitialDelay, const Duration(minutes: 15));
  });
}
