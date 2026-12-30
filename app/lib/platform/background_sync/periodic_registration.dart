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

/// 둘째 주기 작업(네트워크 조건 없음, 알림만 맞춤 — 5C 계약 D-나)의 고유 이름이자 작업 이름.
const String periodicRemindUniqueName = 'sync-periodic-remind';
const String periodicRemindTaskName = 'sync-periodic-remind';

/// 같은 이름의 작업이 이미 있을 때의 정책. 앱을 열 때마다 등록 코드가 다시 불리므로 **유지**한다.
enum PeriodicExistingPolicy { keep, update }

abstract interface class PeriodicWorkPlugin {
  /// 플러그인 초기화 (백그라운드 진입점을 알려 준다).
  Future<void> initialize();

  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Duration initialDelay,
    required PeriodicExistingPolicy existing,
    required bool requiresNetwork,
  });

  /// 고유 이름의 작업 등록을 취소한다. 없으면 아무 일도 없다.
  Future<void> cancelByUniqueName(String uniqueName);
}

/// 세션이 있을 때만 초기화하고 주기 작업을 등록한다. 없으면 플러그인을 건드리지 않는다.
/// 두 번 불러도 같은 인자(고유 이름·간격·첫 지연·유지)라 작업은 하나이고 첫 지연은 처음 한 번만 걸린다.
Future<void> registerPeriodicPull(
  PeriodicWorkPlugin plugin, {
  required bool hasSession,
}) async {
  if (!hasSession) {
    return;
  }
  await plugin.initialize();
  await plugin.registerPeriodic(
    uniqueName: periodicPullUniqueName,
    taskName: periodicPullTaskName,
    frequency: const Duration(milliseconds: periodicPullIntervalMs),
    // 첫 실행을 한 주기 뒤로 미룬다(사람 결정 2026-12-06, R0): 등록 직후 즉시 도는 첫 실행이 본체의 첫 전체 당겨오기와 같은 쓰기
    // 잠금을 다투다 `SQLITE_BUSY` 로 졌다(3C 기기 확인). 값은 새 상수 없이 주기 [periodicPullIntervalMs] 를 쓴다.
    // 기존 작업을 유지([PeriodicExistingPolicy.keep])하므로 이 지연은 **로그인(처음 등록) 때 한 번만** 걸린다 — 앱을 열 때마다 다시
    // 불러도 이미 있는 예약은 그대로라 첫 지연이 되풀이되어 주기 작업이 밀리지 않는다.
    initialDelay: const Duration(milliseconds: periodicPullIntervalMs),
    existing: PeriodicExistingPolicy.keep,
    // 네트워크 제약을 선언해야 시스템이 백그라운드 실행에 네트워크를 열어 준다. 선언하지 않으면 앱이 뒤에 있을 때
    // 이름 해석이 「network access blocked」 로 막혀 당겨오기가 항상 실패한다 (3C 기기 확인에서 확인, Q65 구현 메모).
    requiresNetwork: true,
  );
}

/// 로그아웃: 주기 당겨오기 작업 등록을 취소한다 (Q76 임시(새로 정함), 00 §8.1 「주기 작업」, 4A-1 계약 단계 2).
/// 다음에 로그인하면 앱 시작 때 [registerPeriodicPull] 이 다시 등록한다. 실패해도 예외를 내지 않는다.
Future<void> cancelPeriodicPull(PeriodicWorkPlugin plugin) async {
  try {
    await plugin.cancelByUniqueName(periodicPullUniqueName);
  } on Object {
    // 취소가 안 돼도 로그아웃은 끝났다. 작업은 세션이 없으면 아무것도 하지 않고 성공으로 끝난다 (Q76).
  }
}

/// 둘째 주기 작업을 등록한다. [registerPeriodicPull] 뒤에 부른다(플러그인 초기화는 거기서 한다).
/// 네트워크 조건이 없어 비행기 모드에서도 돈다. 첫 실행은 첫째와 같이 한 주기 뒤다(3C 의 R0 를 되풀이하지 않게).
Future<void> registerPeriodicRemind(
  PeriodicWorkPlugin plugin, {
  required bool hasSession,
}) async {
  if (!hasSession) {
    return;
  }
  await plugin.registerPeriodic(
    uniqueName: periodicRemindUniqueName,
    taskName: periodicRemindTaskName,
    frequency: const Duration(milliseconds: periodicPullIntervalMs),
    initialDelay: const Duration(milliseconds: periodicPullIntervalMs),
    existing: PeriodicExistingPolicy.keep,
    requiresNetwork: false,
  );
}

/// 로그아웃: 둘째 작업도 취소한다. 실패해도 예외를 내지 않는다.
Future<void> cancelPeriodicRemind(PeriodicWorkPlugin plugin) async {
  try {
    await plugin.cancelByUniqueName(periodicRemindUniqueName);
  } on Object {
    // 작업은 세션이 없으면 아무것도 하지 않는다.
  }
}
