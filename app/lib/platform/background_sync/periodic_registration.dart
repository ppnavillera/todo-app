/// 주기 당겨오기 작업 등록 규칙 (B-flutter §1 workmanager, 00 §8.1 「주기 작업」, Q65 (1)) — 순수 Dart.
///
/// 플러그인(`package:workmanager`)은 인터페이스 [PeriodicWorkPlugin] 뒤에 둔다. 진짜 플러그인 어댑터는
/// `android/` 안에만 있고 이 파일을 부른다. 웹·테스트 스텁은 이 파일을 가져오지 않는다.
library;

import '../../core/rules/policies/policies.dart';

/// 주기 작업의 고유 이름. 같은 이름의 작업은 하나뿐이다.
const String periodicPullUniqueName = 'sync-periodic-pull';

/// 작업 이름 (핸들러가 받는 값).
const String periodicPullTaskName = 'sync-periodic-pull';

/// 같은 이름의 작업이 이미 있을 때의 정책. 앱을 열 때마다 등록 코드가 다시 불리므로 **유지**한다.
enum PeriodicExistingPolicy { keep, update }

abstract interface class PeriodicWorkPlugin {
  /// 플러그인 초기화 (백그라운드 진입점을 알려 준다).
  Future<void> initialize();

  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required PeriodicExistingPolicy existing,
    required bool requiresNetwork,
  });
}

/// 세션이 있을 때만 초기화하고 주기 작업을 등록한다. 없으면 플러그인을 건드리지 않는다.
/// 두 번 불러도 같은 인자(고유 이름·간격·유지)라 작업은 하나다.
Future<void> registerPeriodicPull(PeriodicWorkPlugin plugin, {required bool hasSession}) async {
  if (!hasSession) {
    return;
  }
  await plugin.initialize();
  await plugin.registerPeriodic(
    uniqueName: periodicPullUniqueName,
    taskName: periodicPullTaskName,
    frequency: const Duration(milliseconds: periodicPullIntervalMs),
    existing: PeriodicExistingPolicy.keep,
    // 네트워크 제약을 선언해야 시스템이 백그라운드 실행에 네트워크를 열어 준다. 선언하지 않으면 앱이 뒤에 있을 때
    // 이름 해석이 「network access blocked」 로 막혀 당겨오기가 항상 실패한다 (3C 기기 확인에서 확인, Q65 구현 메모).
    requiresNetwork: true,
  );
}
