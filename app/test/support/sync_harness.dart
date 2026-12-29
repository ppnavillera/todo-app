import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/id_generator.dart';
import 'package:todo_app/data/sync/run_presence.dart';
import 'package:todo_app/data/sync/send_lock.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/typed_journal.dart' show JournalStorage;

import 'fake_remote.dart';
import 'rows.dart';

/// 가짜 인터넷 연결 스위치 (4B-3 첨부는 온라인에서만 한다). 엔진의 `isOnline` 이 이것을 읽는다.
class NetSwitch {
  bool online = true;
}

/// 동기화 엔진 단위 테스트 묶음: 메모리 DB + 가짜 원격 + 가짜 시계 + 가짜 예약 실행기 (sync-contract §1.3).
class SyncHarness {
  SyncHarness._(
    this.clock,
    this.scheduler,
    this.remote,
    this.store,
    this.refresher,
    this.engine,
    this.net,
  );

  final FakeClock clock;
  final FakeScheduler scheduler;
  final FakeRemote remote;
  final LocalStore store;
  final FakeSessionRefresher refresher;
  final SyncEngine engine;

  /// 가짜 인터넷 연결 스위치 (첨부 올리기 전 판정, 4B-3).
  final NetSwitch net;

  static const String inboxId = 'list-inbox';

  /// [store] 를 주면 같은 DB 로 앱을 다시 띄운 것처럼 새 엔진만 만든다.
  static SyncHarness create({
    LocalStore? store,
    FakeRemote? remote,
    FakeClock? clock,
    FakeScheduler? scheduler,
    IdGenerator? newId,
    String userId = 'user-a',
    SendLock? sendLock,
    RunPresence? runs,
    NetSwitch? net,
    JournalStorage? deleteStorage,
  }) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final theClock = clock ?? FakeClock(DateTime.utc(2026, 11, 10, 9));
    final theScheduler = scheduler ?? FakeScheduler(theClock);
    final theRemote = remote ?? FakeRemote(theClock, userId: userId);
    final theStore =
        store ?? DriftLocalStore(AppDatabase(NativeDatabase.memory()));
    final refresher = FakeSessionRefresher();
    final theNet = net ?? NetSwitch();
    var counter = 0;
    final engine = SyncEngine(
      userId: userId,
      remote: theRemote,
      store: theStore,
      clock: theClock,
      scheduler: theScheduler,
      sessions: refresher,
      newId: newId ?? () => 'task-${++counter}',
      sendLock: sendLock,
      runs: runs,
      isOnline: () async => theNet.online,
      deleteStorage: deleteStorage,
    );
    return SyncHarness._(
      theClock,
      theScheduler,
      theRemote,
      theStore,
      refresher,
      engine,
      theNet,
    );
  }

  /// 서버에 받은편지함 목록 행을 하나 두고 한 번 당겨와 로컬에 받은편지함이 있게 한다.
  Future<void> seedInbox() async {
    remote.addList(
      serverList(id: inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'),
    );
    await engine.pull();
    await engine.idle();
    remote.fetches.clear();
  }

  Future<List<JsonRow>> localTasks() => store.allRows('tasks');

  Future<JsonRow?> localTask(String id) => store.getRow('tasks', id);

  Future<void> dispose() async {
    engine.dispose();
    await store.close();
  }
}
