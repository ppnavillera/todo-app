@TestOn('vm')
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/storage_mode.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/remote/rpc_calls.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/fake_send_lock.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// B-flutter §4.3 웹 저장소가 막혀 메모리 DB 로 내려간 모드 (ITEM-110, A33, Q62 임시):
/// 온라인 우선처럼 — 쓰기 직후 곧바로 보내고, 실패하면 항목을 지우고 로컬을 되돌린 뒤 「저장 못 함」 안내. 잠금은 걸지 않는다.
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  Future<SyncHarness> memoryHarness({FakeLockArbiter? arbiter}) async {
    final store = DriftLocalStore(
      AppDatabase(NativeDatabase.memory()),
      mode: LocalStorageMode(inMemory: true),
    );
    final harness = SyncHarness.create(
      store: store,
      sendLock: arbiter?.lockFor('todo-send-queue:user-a'),
    );
    await harness.seedInbox();
    harness.remote
      ..addTask(
        serverTask(
          id: 'x',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          title: '가',
          version: 1,
        ),
      )
      ..addTask(
        serverTask(
          id: 'child',
          changedAt: '2026-11-10T09:00:02.000000+00:00',
          title: '하위',
          version: 1,
        ),
      );
    await harness.engine.pull();
    await harness.engine.idle();
    return harness;
  }

  setUp(() async {
    h = await memoryHarness();
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  test(
    'B-flutter §4.3 저장소가 비영속(isPersistent false)이고 영속 저장소는 true 다',
    () async {
      expect(h.store.isPersistent, isFalse);
      final persistent = SyncHarness.create();
      expect(persistent.store.isPersistent, isTrue);
      await persistent.dispose();
    },
  );

  test(
    'B-flutter §4.3 Q62 쓰기 직후 곧바로 보낸다: 재시도 대기 없이 가짜 시계를 돌리지 않고 원격 호출이 일어난다',
    () async {
      await h.engine.createTask('바로 보냄');
      await h.engine.idle();
      expect(h.remote.insertCalls, 1);
      expect(h.scheduler.pendingCount, 0, reason: '재시도 타이머를 쓰지 않았다');
      expect(await h.store.queueEntries(), isEmpty);
    },
  );

  test('B-flutter §4.3 Q62 앞선 실패가 재시도 시간을 걸어 둔 상태에서도 새 쓰기는 바로 보낸다', () async {
    h.remote.insertErrors.add(const RemoteException.network());
    await h.engine.createTask('실패할 글');
    await h.engine.idle();
    expect(h.scheduler.pendingCount, 0, reason: '메모리 모드는 실패를 재시도하지 않고 되돌린다');
    await h.engine.createTask('다음 글');
    await h.engine.idle();
    expect(h.remote.serverTasks.map((t) => t['title']), contains('다음 글'));
  });

  test(
    'B-flutter §4.3 Q62 넣기가 실패하면 항목이 대기열에서 사라지고 넣은 행은 로컬에서 지워지며 「저장 못 함」 안내가 난다',
    () async {
      h.remote.insertErrors.add(const RemoteException.network());
      final id = (await h.engine.createTask('저장 못 할 글'))!;
      await h.engine.idle();
      await pumpEventQueue();
      expect(await h.store.queueEntries(), isEmpty);
      expect(await h.localTask(id), isNull);
      expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
    },
  );

  test('B-flutter §4.3 Q62 수정이 실패하면 바꾼 행은 서버 행으로 복원된다', () async {
    h.remote.updateErrors.add(const RemoteException.network());
    await h.engine.updateTask('x', {'title': '나'});
    await h.engine.idle();
    await pumpEventQueue();
    expect((await h.localTask('x'))!['title'], '가');
    expect(await h.store.queueEntries(), isEmpty);
    expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
  });

  test(
    'B-flutter §4.3 Q62 서버에 닿지 못해 서버 행을 못 받아도 고치기 전 값(base)으로 되돌린다',
    () async {
      h.remote.updateErrors.add(const RemoteException.network());
      h.remote.fetchRowErrors.add(const RemoteException.network());
      await h.engine.updateTask('x', {'title': '나', 'priority': 3});
      await h.engine.idle();
      final local = (await h.localTask('x'))!;
      expect([local['title'], local['priority']], ['가', 0]);
      expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
    },
  );

  test('B-flutter §4.3 Q62 삭제가 실패하면 삭제 표시가 되돌아온다', () async {
    h.remote.trashErrors.add(const RemoteException.network());
    await h.engine.deleteTask('x');
    await h.engine.idle();
    expect((await h.localTask('x'))!['deleted_at'], isNull);
    expect(await h.store.queueEntries(), isEmpty);
    expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
  });

  test(
    'B-flutter §4.3 Q62 RPC 가 실패하면 넣은 사본은 지우고 바꾼 기존 행(하위 할 일 포함)은 서버 행으로 복원한다',
    () async {
      h.remote.rpcErrors.add(const RemoteException.network());
      final origin = (await h.localTask('x'))!;
      await h.engine.applyRpc(
        Rpc.setTaskStatus(
          taskId: 'x',
          expectedVersion: 1,
          newStatus: 'completed',
          repeatResult: {
            'completedInstance': {'id': 'copy-1'},
          },
        ),
        targetTable: 'tasks',
        targetId: 'x',
        effect: LocalEffect(
          inserts: [
            (
              table: 'tasks',
              row: {...origin, 'id': 'copy-1', 'status': 'completed'},
            ),
          ],
          updates: [
            (
              table: 'tasks',
              row: {...origin, 'start_local': '2026-11-11T09:00:00'},
            ),
            (
              table: 'tasks',
              row: {...(await h.localTask('child'))!, 'status': 'completed'},
            ),
          ],
        ),
      );
      await h.engine.idle();
      expect(await h.localTask('copy-1'), isNull);
      expect((await h.localTask('x'))!['start_local'], isNull);
      expect((await h.localTask('child'))!['status'], 'open');
      expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
    },
  );

  test(
    'B-flutter §4.3 Q62 서버가 영구 오류(400)로 거절해도 항목은 failed 로 남지 않고 되돌린다',
    () async {
      h.remote.insertErrors.add(
        const RemoteException(status: 400, message: 'VALIDATION'),
      );
      final id = (await h.engine.createTask('거절될 글'))!;
      await h.engine.idle();
      expect(await h.localTask(id), isNull);
      expect(await h.store.queueEntries(), isEmpty);
      expect(await h.store.watchSyncError().first, isNull);
    },
  );

  test(
    'B-flutter §4.3 Q62 수동 정렬 저장이 실패하면 새로 넣은 정렬 행은 지우고 바꾼 행은 이전 값으로 돌아간다',
    () async {
      await h.engine.saveSortOrders('inbox', {'x': 1.0});
      await h.engine.idle();
      h.remote.upsertErrors.add(const RemoteException.network());
      await h.engine.saveSortOrders('inbox', {'x': 2.0, 'child': 3.0});
      await h.engine.idle();
      final rows = await h.store.allRows('sort_orders');
      expect(rows.length, 1);
      expect(rows.single['task_id'], 'x');
      expect(rows.single['sort_order'], 1.0);
    },
  );

  test(
    'B-flutter §4.3 Q63 (4) 메모리 DB 모드에서는 잠금을 걸지 않고 늘 보낼 수 있다 (대기열이 탭마다 따로라서)',
    () async {
      final arbiter = FakeLockArbiter();
      final tab = await memoryHarness(arbiter: arbiter);
      tab.engine.start();
      await pumpEventQueue();
      expect(arbiter.requestedNames, isEmpty);
      expect(tab.engine.hasSendPermission, isTrue);
      await tab.engine.createTask('잠금 없이');
      await tab.engine.idle();
      expect(tab.remote.insertCalls, 1);
      await tab.dispose();
    },
  );

  test(
    'B-flutter §4.3 영속 저장소에서는 실패해도 되돌리지 않고 보류로 남아 재시도한다 (메모리 모드만 온라인 우선)',
    () async {
      final persistent = SyncHarness.create();
      await persistent.seedInbox();
      persistent.remote.insertErrors.add(const RemoteException.network());
      final id = (await persistent.engine.createTask('보류'))!;
      await persistent.engine.idle();
      expect(await persistent.localTask(id), isNotNull);
      expect(await persistent.store.queueEntries(), hasLength(1));
      await persistent.dispose();
    },
  );
}
