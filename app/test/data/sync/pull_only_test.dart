// 이 파일은 VM 과 Chrome 둘 다에서 돈다 (drift·dart:io 를 가져오지 않는 메모리 저장소 + 가짜 원격).
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/fake_remote.dart';
import '../../support/memory_local_store.dart';
import '../../support/rows.dart';

/// 00 §8.1 당겨오는 때 「주기 작업(백그라운드)」, Q65 (2)·Q69: 엔진의 「당겨오기만」 경로 `pullOnce` — 한 번만 당겨오고
/// 구독·대기열 보내기·재시도 타이머가 없다. 가짜 원격·가짜 시계, 실제로 기다리지 않는다.
void main() {
  late FakeClock clock;
  late FakeScheduler scheduler;
  late FakeRemote remote;
  late MemoryLocalStore store;
  late FakeSessionRefresher refresher;
  late SyncEngine engine;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 12, 4, 10));
    scheduler = FakeScheduler(clock);
    remote = FakeRemote(clock);
    store = MemoryLocalStore();
    refresher = FakeSessionRefresher();
    var counter = 0;
    engine = SyncEngine(
      userId: 'user-a',
      remote: remote,
      store: store,
      clock: clock,
      scheduler: scheduler,
      sessions: refresher,
      newId: () => 'id-${++counter}',
    );
    remote.addList(serverList(id: 'list-inbox', changedAt: '2026-12-04T09:00:00.000000+00:00'));
    remote.addTask(serverTask(id: 't1', changedAt: '2026-12-04T09:00:01.000000+00:00', title: '웹에서 넣은 할 일'));
  });

  tearDown(() async {
    engine.dispose();
    await store.close();
  });

  test('§8.1 주기 작업: pullOnce 는 서버 변경분을 한 번 당겨와 로컬에 넣는다 (구독 0)', () async {
    await engine.pullOnce();
    expect((await store.getRow('tasks', 't1'))!['title'], '웹에서 넣은 할 일');
    expect(await store.cursor('tasks'), isNotNull);
    expect(remote.activeSubscriptions, 0);
    expect(remote.fetchCount('tasks'), 1);
  });

  test('§8.1 Q69 보류 쓰기가 있어도 보내지 않는다 (쓰기 원격 호출 0, 항목 그대로 보류)', () async {
    await store.enqueue(
      kind: queueInsertTask,
      rowIds: ['local-1'],
      payload: {'row': serverTask(id: 'local-1', changedAt: '2026-12-04T09:30:00.000000+00:00')},
    );
    await engine.pullOnce();
    expect(remote.insertCalls, 0);
    expect(remote.trashCalls, 0);
    expect(remote.updateCalls, isEmpty);
    expect(remote.rpcCalls, isEmpty);
    expect(remote.upsertCallsLog, isEmpty);
    expect(remote.deleteCalls, isEmpty);
    final entries = await store.queueEntries();
    expect(entries, hasLength(1));
    expect(entries.single.isPending, isTrue);
  });

  test('§8.1 Q65 읽다가 실패하면 예외가 나가고 로컬도 커서도 그대로, 재시도 타이머가 없다 (시계를 돌려도 호출 늘지 않음)', () async {
    remote.fetchErrors.add(const RemoteException.network());
    await expectLater(engine.pullOnce(), throwsA(isA<RemoteException>()));
    expect(await store.getRow('tasks', 't1'), isNull);
    expect(await store.cursor('lists'), isNull);
    final callsAfterFailure = remote.fetches.length;
    scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs * 3));
    await pumpEventQueue();
    expect(remote.fetches.length, callsAfterFailure);
    expect(scheduler.pendingCount, 0);
    expect(remote.insertCalls, 0);
  });

  test('§8.1 401 을 받아도 엔진은 갱신 호출을 거친다 — 백그라운드는 갱신하지 않는 갱신자를 주입한다 (갱신 시도는 갱신자 한 곳)', () async {
    remote.fetchErrors.add(const RemoteException(status: 401, message: 'JWT expired'));
    refresher.result = false;
    await expectLater(engine.pullOnce(), throwsA(isA<RemoteException>()));
    expect(refresher.refreshCount, 1);
    expect(remote.fetches.length, 1);
  });

  test('§8.2 같은 행을 두 번 받아도 version 큰 쪽이 남는다 (두 번 연속 당겨오기, U5·U6 회귀)', () async {
    await engine.pullOnce();
    remote.tables['tasks']!
      ..clear()
      ..add(serverTask(id: 't1', changedAt: '2026-12-04T09:00:02.000000+00:00', title: '고친 제목', version: 2));
    await engine.pullOnce();
    await engine.pullOnce();
    final row = (await store.getRow('tasks', 't1'))!;
    expect(row['title'], '고친 제목');
    expect(row['version'], 2);
  });

  test('§8.1 대조: 앞쪽 경로 pull() 은 실패하면 여전히 재시도 타이머를 건다 (회귀)', () async {
    remote.fetchErrors.add(const RemoteException.network());
    await engine.pull();
    expect(scheduler.pendingCount, 1);
  });
}
