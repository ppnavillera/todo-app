/// 주기 작업(백그라운드)의 순수 진입 함수 (00 §8.1 당겨오는 때 「주기 작업」, Q65 (2)·Q69·Q76) — 순수 Dart.
///
/// 한 번 실행하면: 세션을 얻고(없으면 아무것도 안 함) → 그 사용자의 로컬 DB 를 열고 → **한 번만 당겨오고**(구독·보내기·재시도
/// 타이머 없음) → 알림을 다시 맞추고(`replan`, 당겨오기·토큰 갱신이 실패해도) → DB 를 닫는다. 어떤 오류도 밖으로 내지 않고 결과로 돌려준다. 호출한 쪽(WorkManager 어댑터)은 어느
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
/// - [replan]: 알림 맞추기(5C). 당겨오기가 실패해도, 세션을 얻지 못했어도 사용자 ID 를 알면 부른다. 오류는 삼킨다.
Future<BackgroundPullResult> runPeriodicPull({
  required Future<SessionOutcome> Function() obtainSession,
  required Future<LocalStore> Function(String userId) openStore,
  required Remote Function(SessionTokens tokens) createRemote,
  required Clock clock,
  required Scheduler scheduler,
  required void Function(String line) log,
  Future<void> Function(LocalStore store, String userId)? replan,
}) async {
  log('$periodicPullTag start');
  final run = await _run(
    obtainSession,
    openStore,
    createRemote,
    clock,
    scheduler,
    replan,
  );
  final detail = run.errorDetail;
  log(
    detail == null
        ? '$periodicPullTag end ${run.result.name}'
        : '$periodicPullTag end ${run.result.name} $detail',
  );
  return run.result;
}

/// 오류 표지에 붙일 값 없는 원인 (3C 계약 「공통 약속」 예외, 사람 허락 2026-12-05): **예외 클래스 이름**과, SQLite 예외면
/// **결과 코드 숫자**(확장 코드 그대로: 5 = `SQLITE_BUSY`, 261·517·773 = 그 갈래, 6 = `SQLITE_LOCKED`)만 쓴다. 예외 메시지·SQL·값·스택은 쓰지 않는다. 모양: `<클래스>` 또는 `<클래스> <코드>`.
///
/// SQLite 예외는 `toString()` 이 `SqliteException(<확장 결과 코드>): …` 로 시작한다(다른 isolate 에서 온 예외는 문자열로만 전해져
/// 클래스 이름이 아니라 이 문자열에서 읽는다). 코드는 숫자 하나만 꺼내고 나머지 문자열은 버린다. 확장 코드를 그대로 쓰는 이유: 5 와 517(`SQLITE_BUSY_SNAPSHOT`,
/// 읽던 스냅샷이 낡아 쓰기로 올리지 못함, busy timeout 이 기다려 주지 않는다)을 가려야 원인을 알 수 있다.
String describePullError(Object error) {
  final name = error.runtimeType.toString().replaceAll(
    RegExp(r'[^A-Za-z0-9_]'),
    '',
  );
  final match = RegExp(
    r'SqliteException\((\d{1,9})\)',
  ).firstMatch(error.toString());
  final cleanName = name.isEmpty
      ? 'Unknown'
      : (name.length > 64 ? name.substring(0, 64) : name);
  if (match == null) {
    return cleanName;
  }
  return '$cleanName ${int.parse(match.group(1)!)}';
}

class _Run {
  const _Run(this.result, [this.errorDetail]);

  final BackgroundPullResult result;
  final String? errorDetail;
}

Future<_Run> _run(
  Future<SessionOutcome> Function() obtainSession,
  Future<LocalStore> Function(String userId) openStore,
  Remote Function(SessionTokens tokens) createRemote,
  Clock clock,
  Scheduler scheduler,
  Future<void> Function(LocalStore store, String userId)? replan,
) async {
  LocalStore? store;
  SyncEngine? engine;
  try {
    final session = await obtainSession();
    switch (session.kind) {
      case SessionOutcomeKind.noSession:
        return const _Run(BackgroundPullResult.noSession);
      case SessionOutcomeKind.error:
        final userId = session.userId;
        if (userId != null && replan != null) {
          store = await openStore(userId);
          await _quietly(replan, store, userId);
        }
        return const _Run(BackgroundPullResult.error);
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
    try {
      await engine.pullOnce();
    } finally {
      if (replan != null) {
        await _quietly(replan, store, tokens.userId);
      }
    }
    return const _Run(BackgroundPullResult.pulled);
  } on Object catch (e) {
    return _Run(BackgroundPullResult.error, describePullError(e));
  } finally {
    engine?.dispose();
    try {
      await store?.close();
    } on Object {
      // 닫다 난 오류는 결과를 바꾸지 않는다.
    }
  }
}

/// 맞추기의 실패는 당겨오기의 결과를 바꾸지 않는다. 다음 주기에 다시 한다.
Future<void> _quietly(
  Future<void> Function(LocalStore store, String userId) replan,
  LocalStore store,
  String userId,
) async {
  try {
    await replan(store, userId);
  } on Object {
    // 다음 실행이 다시 한다.
  }
}

/// 네트워크 조건이 없는 둘째 주기 작업 (5C 계약 D-나): 저장된 사용자 ID 로 로컬 DB 만 읽어 알림을 맞춘다.
/// 원격 호출·토큰 갱신이 없다. 세션이 없으면 DB 를 열지 않는다. 어떤 오류도 밖으로 내지 않고 로그도 남기지 않는다.
Future<void> runPeriodicReplan({
  required Future<String?> Function() readUserId,
  required Future<LocalStore> Function(String userId) openStore,
  required Future<void> Function(LocalStore store, String userId) replan,
}) async {
  LocalStore? store;
  try {
    final userId = await readUserId();
    if (userId == null) {
      return;
    }
    store = await openStore(userId);
    await replan(store, userId);
  } on Object {
    // 다음 주기가 다시 한다.
  } finally {
    try {
      await store?.close();
    } on Object {
      // 닫다 난 오류는 할 일이 없다.
    }
  }
}
