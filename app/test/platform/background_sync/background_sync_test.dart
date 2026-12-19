// 이 파일은 VM 과 Chrome 둘 다에서 돈다. 등록 규칙의 순수 파일(`periodic_registration.dart`)만 가져온다
// (`android/`·`dart:isolate`·`workmanager` 를 전이로도 가져오지 않는다).
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/platform/background_sync/periodic_registration.dart';

/// B-flutter §1 workmanager, 00 §8.1 「주기 작업」, Q65 (1) (3C 계약 B11): 플러그인 자리에 가짜.
class _FakePlugin implements PeriodicWorkPlugin {
  int initializeCalls = 0;
  final List<
    ({
      String uniqueName,
      String taskName,
      Duration frequency,
      Duration initialDelay,
      PeriodicExistingPolicy existing,
      bool requiresNetwork,
    })
  >
  registered = [];

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Duration initialDelay,
    required PeriodicExistingPolicy existing,
    required bool requiresNetwork,
  }) async {
    registered.add((
      uniqueName: uniqueName,
      taskName: taskName,
      frequency: frequency,
      initialDelay: initialDelay,
      existing: existing,
      requiresNetwork: requiresNetwork,
    ));
  }

  @override
  Future<void> cancelByUniqueName(String uniqueName) async {}
}

void main() {
  test(
    '§B-flutter §1 workmanager 세션이 없으면 플러그인을 부르지 않는다 (initialize 0·등록 0)',
    () async {
      final plugin = _FakePlugin();
      await registerPeriodicPull(plugin, hasSession: false);
      expect(plugin.initializeCalls, 0);
      expect(plugin.registered, isEmpty);
    },
  );

  test(
    '§B-flutter §1 workmanager Q65 (1) 세션이 있으면 고유 이름 sync-periodic-pull·간격 periodicPullIntervalMs·기존 작업 유지로 등록한다',
    () async {
      final plugin = _FakePlugin();
      await registerPeriodicPull(plugin, hasSession: true);
      expect(plugin.initializeCalls, 1);
      expect(plugin.registered, hasLength(1));
      final call = plugin.registered.single;
      expect(call.uniqueName, 'sync-periodic-pull');
      expect(
        call.frequency,
        const Duration(milliseconds: periodicPullIntervalMs),
      );
      expect(call.frequency, const Duration(minutes: 15));
      expect(call.existing, PeriodicExistingPolicy.keep);
      expect(
        call.requiresNetwork,
        isTrue,
        reason: '네트워크 제약이 없으면 앱이 뒤에 있을 때 시스템이 네트워크를 막는다',
      );
    },
  );

  test('§B-flutter §1 workmanager 두 번(앱을 열 때마다) 불러도 같은 인자라 작업은 하나다', () async {
    final plugin = _FakePlugin();
    await registerPeriodicPull(plugin, hasSession: true);
    await registerPeriodicPull(plugin, hasSession: true);
    expect(plugin.registered, hasLength(2));
    expect(
      plugin.registered.first,
      plugin.registered.last,
      reason: '같은 고유 이름·간격·유지 정책 → 플러그인은 기존 작업을 유지한다',
    );
    expect({for (final c in plugin.registered) c.uniqueName}, hasLength(1));
  });

  test(
    '§B-flutter §1 workmanager Q65 (1) R0 첫 실행은 한 주기(periodicPullIntervalMs) 뒤로 미룬다 — 즉시(0)가 아니다, 새 상수 없이 같은 값',
    () async {
      final plugin = _FakePlugin();
      await registerPeriodicPull(plugin, hasSession: true);
      final call = plugin.registered.single;
      expect(
        call.initialDelay,
        const Duration(milliseconds: periodicPullIntervalMs),
      );
      expect(call.initialDelay, call.frequency);
      expect(call.initialDelay, greaterThan(Duration.zero));
    },
  );

  test(
    '§B-flutter §1 workmanager Q65 (1) 첫 지연은 로그인(처음 등록) 때 한 번만: 앱을 열 때마다 다시 불러도 같은 이름·유지 정책이라 이미 있는 예약은 그대로다',
    () async {
      final plugin = _FakePlugin();
      for (var i = 0; i < 3; i++) {
        await registerPeriodicPull(plugin, hasSession: true);
      }
      expect(
        {for (final c in plugin.registered) c.uniqueName},
        {'sync-periodic-pull'},
      );
      expect(
        {for (final c in plugin.registered) c.existing},
        {PeriodicExistingPolicy.keep},
        reason: 'update 정책이면 호출마다 예약이 새로 걸려 첫 지연이 되풀이되고 주기 작업이 밀린다',
      );
      expect({for (final c in plugin.registered) c.initialDelay}, hasLength(1));
    },
  );
}
