/// 주기 작업(백그라운드)의 순수 진입 함수 (00 §8.1 당겨오는 때 「주기 작업」, Q65 (2)·Q69·Q76) — 순수 Dart.
///
/// 한 번 실행하면: 세션을 얻고(없으면 아무것도 안 함) → 그 사용자의 로컬 DB 를 열고 → **한 번만 당겨오고**(구독·보내기·재시도
/// 타이머·알림 재예약 없음) → DB 를 닫는다. 어떤 오류도 밖으로 내지 않고 결과로 돌려준다. 호출한 쪽(WorkManager 어댑터)은 어느
/// 결과든 「성공」을 돌려준다(Q76: 다음 주기가 재시도, 당겨오기는 같은 행을 두 번 받아도 `version` 큰 쪽만 남아 멱등이다).
library;

import '../../core/clock/clock.dart';
import '../../core/clock/scheduler.dart';
import '../local/local_store.dart';
import '../remote/remote.dart';
import 'periodic_markers.dart';
import 'session_link.dart';
import 'sync_engine.dart';

enum BackgroundPullResult { pulled, noSession, error }

/// 401 을 받아도 갱신하지 않는다 — 백그라운드는 세션 갱신을 [BackgroundSessionSource] 한 곳에서만 한다(Q70).
class _NoRefresh implements SessionRefresher {
  const _NoRefresh();

  @override
  Future<bool> refreshSession() async => false;
}

String _neverNewId() => throw StateError('주기 작업은 새 행을 만들지 않는다');

/// 주기 당겨오기 한 번. 호출 순서: 시작 표지 → 세션 → (있으면) DB 열기·한 번 당겨오기·닫기 → 끝 표지.
///
/// - [obtainSession]: 세션 얻기 (`BackgroundSessionSource.obtain`). 세션이 없으면 DB 도 원격도 건드리지 않는다.
/// - [openStore]: 그 사용자의 로컬 DB 열기. [createRemote]: 접근 토큰으로 원격 만들기 (구독하지 않는다).
Future<BackgroundPullResult> runPeriodicPull({
  required Future<SessionOutcome> Function() obtainSession,
  required Future<LocalStore> Function(String userId) openStore,
  required Remote Function(SessionTokens tokens) createRemote,
  required Clock clock,
  required Scheduler scheduler,
  required void Function(String line) log,
}) async {
  log('$periodicPullTag start');
  final result = await _run(obtainSession, openStore, createRemote, clock, scheduler);
  log('$periodicPullTag end ${result.name}');
  return result;
}

Future<BackgroundPullResult> _run(
  Future<SessionOutcome> Function() obtainSession,
  Future<LocalStore> Function(String userId) openStore,
  Remote Function(SessionTokens tokens) createRemote,
  Clock clock,
  Scheduler scheduler,
) async {
  LocalStore? store;
  SyncEngine? engine;
  try {
    final session = await obtainSession();
    switch (session.kind) {
      case SessionOutcomeKind.noSession:
        return BackgroundPullResult.noSession;
      case SessionOutcomeKind.error:
        return BackgroundPullResult.error;
      case SessionOutcomeKind.granted:
        break;
    }
    final tokens = session.tokens!;
    store = await openStore(tokens.userId);
    engine = SyncEngine(
      userId: tokens.userId,
      remote: createRemote(tokens),
      store: store,
      clock: clock,
      scheduler: scheduler,
      sessions: const _NoRefresh(),
      newId: _neverNewId,
    );
    await engine.pullOnce();
    return BackgroundPullResult.pulled;
  } on Object {
    return BackgroundPullResult.error;
  } finally {
    engine?.dispose();
    try {
      await store?.close();
    } on Object {
      // 닫다 난 오류는 결과를 바꾸지 않는다.
    }
  }
}
