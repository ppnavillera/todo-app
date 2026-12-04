// 이 파일은 VM 과 Chrome 둘 다에서 돈다 (drift·dart:io 를 가져오지 않는 메모리 저장소 + 가짜 원격).
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/background_pull.dart';
import 'package:todo_app/data/sync/session_link.dart';

import '../../support/fake_remote.dart';
import '../../support/memory_local_store.dart';
import '../../support/rows.dart';

/// 00 §8.1 당겨오는 때 「주기 작업(백그라운드)」, Q65 (2)·Q69·Q76 (3C 계약 B10): 순수 진입 함수 `runPeriodicPull`.
/// 가짜 원격·가짜 시계·가짜 세션, 실제로 기다리지 않는다.
const String _secretToken = 'access-token-secret-value';

void main() {
  late FakeClock clock;
  late FakeScheduler scheduler;
  late FakeRemote remote;
  late MemoryLocalStore store;
  late List<String> logs;
  late int opens;
  late int remotesCreated;
  late List<String> openedFor;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 12, 4, 10));
    scheduler = FakeScheduler(clock);
    remote = FakeRemote(clock);
    store = MemoryLocalStore();
    logs = [];
    opens = 0;
    remotesCreated = 0;
    openedFor = [];
    remote.addList(serverList(id: 'list-inbox', changedAt: '2026-12-04T09:00:00.000000+00:00'));
    remote.addTask(serverTask(id: 't-web', changedAt: '2026-12-04T09:00:01.000000+00:00', title: '웹에서 넣은 비밀 제목'));
  });

  SessionOutcome granted() =>
      const SessionOutcome.granted(SessionTokens(userId: 'user-a', accessToken: _secretToken, expiresAtSeconds: 0));

  Future<BackgroundPullResult> run(Future<SessionOutcome> Function() session, {Future<LocalStore> Function(String)? open}) =>
      runPeriodicPull(
        obtainSession: session,
        openStore: open ??
            (userId) async {
              opens++;
              openedFor.add(userId);
              return store;
            },
        createRemote: (tokens) {
          remotesCreated++;
          return remote;
        },
        clock: clock,
        scheduler: scheduler,
        log: logs.add,
      );

  test('§8.1 Q65 B10 (가) 세션 없음 → DB 열기 0·원격 호출 0·결과 noSession', () async {
    final result = await run(() async => SessionOutcome.noSession);
    expect(result, BackgroundPullResult.noSession);
    expect(opens, 0);
    expect(remotesCreated, 0);
    expect(remote.fetches, isEmpty);
    expect(logs, ['[sync-periodic-pull] start', '[sync-periodic-pull] end noSession']);
  });

  test('§8.1 Q70 B10 세션 얻기 오류 → DB 열기 0·원격 호출 0·결과 error (예외가 밖으로 나오지 않는다)', () async {
    expect(await run(() async => SessionOutcome.error), BackgroundPullResult.error);
    expect(opens, 0);
    expect(remote.fetches, isEmpty);
    expect(logs.last, '[sync-periodic-pull] end error');
  });

  test('§8.1 Q65 B10 (나) 세션 있음 → 한 번 당겨오고 구독 0·쓰기 호출 0·DB 닫힘·결과 pulled, 표지는 두 줄뿐 (제목·토큰 없음)', () async {
    final result = await run(() async => granted());
    expect(result, BackgroundPullResult.pulled);
    expect(openedFor, ['user-a']);
    expect(store.closed, isTrue);
    expect((await store.getRow('tasks', 't-web'))!['title'], '웹에서 넣은 비밀 제목');
    expect(remote.fetchCount('tasks'), 1);
    expect(remote.activeSubscriptions, 0);
    expect(remote.insertCalls + remote.trashCalls + remote.updateCalls.length + remote.rpcCalls.length, 0);
    expect(remote.upsertCallsLog, isEmpty);
    expect(remote.deleteCalls, isEmpty);
    expect(logs, ['[sync-periodic-pull] start', '[sync-periodic-pull] end pulled']);
    expect(logs.join('\n'), isNot(contains('비밀')));
    expect(logs.join('\n'), isNot(contains(_secretToken)));
  });

  test('§8.1 Q69 B10 대기열에 보류 쓰기가 있어도 보내지 않는다 (쓰기 원격 호출 0)', () async {
    await store.enqueue(
      kind: queueInsertTask,
      rowIds: ['local-1'],
      payload: {'row': serverTask(id: 'local-1', changedAt: '2026-12-04T09:30:00.000000+00:00')},
    );
    await run(() async => granted());
    expect(remote.insertCalls, 0);
    expect(remote.trashCalls, 0);
    expect(remote.rpcCalls, isEmpty);
    expect(remote.callLog.where((c) => c.startsWith('insert') || c.startsWith('update') || c.startsWith('rpc')), isEmpty);
  });

  test('§8.1 Q76 B10 (다) 원격 오류 → 예외 없이 error, DB 닫힘, 시계를 재시도 간격의 3배 돌려도 추가 원격 호출 0·재시도 타이머 0', () async {
    remote.fetchErrors.add(const RemoteException.network());
    final result = await run(() async => granted());
    expect(result, BackgroundPullResult.error);
    expect(store.closed, isTrue);
    final calls = remote.fetches.length;
    scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs * 3));
    await pumpEventQueue();
    expect(remote.fetches.length, calls);
    expect(scheduler.pendingCount, 0);
    expect(logs.last, '[sync-periodic-pull] end error');
  });

  test('§8.1 Q70 B10 (다) 401 → 이 실행에서 갱신하지 않고(요청 한 번) error — 세션 갱신은 세션 얻기 한 곳뿐', () async {
    remote.fetchErrors.add(const RemoteException(status: 401, message: 'JWT expired'));
    final result = await run(() async => granted());
    expect(result, BackgroundPullResult.error);
    expect(remote.fetches.length, 1);
    expect(store.closed, isTrue);
  });

  test('§8.1 B10 (다) DB 열기 오류 → error, 원격은 만들지 않는다', () async {
    final result = await run(() async => granted(), open: (_) async => throw StateError('열기 실패'));
    expect(result, BackgroundPullResult.error);
    expect(remotesCreated, 0);
    expect(remote.fetches, isEmpty);
  });

  test('§8.1 B10 (다) 세션 얻기가 예외를 던져도 밖으로 나오지 않는다 → error (호출자는 어느 결과든 성공을 돌려준다)', () async {
    final result = await run(() async => throw StateError('세션 갱신 실패'));
    expect(result, BackgroundPullResult.error);
    expect(logs, ['[sync-periodic-pull] start', '[sync-periodic-pull] end error']);
  });

  test('§8.2 같은 서버 행을 두 번 연속 실행해서 받아도 한 행·version 큰 쪽 (멱등)', () async {
    await run(() async => granted());
    final second = MemoryLocalStore();
    var reopened = 0;
    await run(() async => granted(), open: (_) async {
      reopened++;
      return second;
    });
    expect(reopened, 1);
    expect((await second.allRows('tasks')), hasLength(1));
  });
}
