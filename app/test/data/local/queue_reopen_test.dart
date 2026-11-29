@TestOn('vm')
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/remote/rpc_calls.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/fake_remote.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.1 쓰기 「대기열이 순서대로」, B-flutter §4.3 로컬 DB 우선 (ITEM-108, 3B 계약 단계 4 의 12-1번).
/// 임시 폴더의 **파일** DB 에 끊긴 동안 쓴 항목을 넣고, DB 를 닫았다가 같은 파일로 다시 열어(앱을 껐다 켠 것) 확인한다.
void main() {
  late Directory dir;
  late File file;
  late FakeClock clock;
  late FakeRemote remote;

  DriftLocalStore openFileStore() =>
      DriftLocalStore(AppDatabase(NativeDatabase(file)));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('queue_reopen_');
    file = File('${dir.path}/todo_user-a.sqlite');
    clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    remote = FakeRemote(clock);
  });

  tearDown(() {
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  });

  test(
    '§8.1 B-flutter §4.3 파일 DB 를 닫았다 다시 열어도 update_row·update_row·rpc·trash_tasks 가 넣은 순서대로 남고 그 순서로 보낸다',
    () async {
      // ── 첫 실행: 받아 온 할 일 X·Y·Z, 끊긴 동안 X 를 두 번 고치고 Z 를 완료(RPC)하고 Y 를 지운다 ──
      final first = SyncHarness.create(
        store: openFileStore(),
        remote: remote,
        clock: clock,
      );
      await first.seedInbox();
      remote.addTask(
        serverTask(
          id: 'x',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          title: '처음',
          version: 3,
        ),
      );
      remote.addTask(
        serverTask(
          id: 'y',
          changedAt: '2026-11-10T09:00:02.000000+00:00',
          title: '지울 글',
          version: 1,
        ),
      );
      remote.addTask(
        serverTask(
          id: 'z',
          changedAt: '2026-11-10T09:00:03.000000+00:00',
          title: '끝낼 글',
          version: 2,
        ),
      );
      await first.engine.pull();
      await first.engine.idle();

      remote.updateErrors.add(
        const RemoteException.network(),
      ); // 끊김: 첫 보내기가 실패하고 재시도는 예약만 된다
      await first.engine.updateTask('x', {'title': '값1'});
      await first.engine.idle();
      await first.engine.updateTask('x', {'title': '값2'});
      await first.engine.applyRpc(
        Rpc.setTaskStatus(
          taskId: 'z',
          expectedVersion: 2,
          newStatus: 'completed',
        ),
        targetTable: 'tasks',
        targetId: 'z',
        goal: const RpcGoal.statusEquals('completed'),
        effect: LocalEffect(
          updates: [
            (
              table: 'tasks',
              row: {...(await first.localTask('z'))!, 'status': 'completed'},
            ),
          ],
        ),
      );
      await first.engine.deleteTask('y');
      await first.engine.idle();

      List<String> kinds(List<QueueEntry> entries) => [
        for (final e in entries) e.kind,
      ];
      expect(kinds(await first.store.queueEntries()), [
        queueUpdateRow,
        queueUpdateRow,
        queueRpc,
        queueTrashTasks,
      ]);
      expect(
        remote.serverTaskById('x')!['title'],
        '처음',
        reason: '끊긴 동안 서버 값은 그대로',
      );

      // ── 앱 종료: 엔진을 멈추고 DB 를 닫는다 ──
      await first.dispose();

      // ── 다시 켬: 같은 파일로 새 DB·새 엔진 ──
      final second = SyncHarness.create(
        store: openFileStore(),
        remote: remote,
        clock: clock,
      );
      final reopened = await second.store.queueEntries();
      expect(kinds(reopened), [
        queueUpdateRow,
        queueUpdateRow,
        queueRpc,
        queueTrashTasks,
      ]);
      expect(reopened.every((e) => e.isPending), isTrue);
      expect([for (final e in reopened) e.rowIds.single], ['x', 'x', 'z', 'y']);
      expect([
        for (final e in reopened) e.seq,
      ], orderedEquals([...reopened.map((e) => e.seq)]..sort()));
      expect(
        (await second.localTask('x'))!['title'],
        '값2',
        reason: '다시 켠 앱의 로컬 DB 에 고친 값이 남아 있다',
      );
      expect((await second.localTask('y'))!['deleted_at'], isNotNull);

      // ── 복구: 다시 켠 앱이 남은 대기열을 그 순서로 보낸다 ──
      remote.callLog.clear();
      second.engine.start();
      await second.engine.idle();

      final sends = [
        for (final c in remote.callLog)
          if (!c.startsWith('fetchRow:')) c,
      ];
      expect(sends, [
        'update:tasks:x',
        'update:tasks:x',
        'rpc:set_task_status',
        'trash:y',
      ]);
      expect(remote.serverTaskById('x')!['title'], '값2');
      expect(
        remote.serverTaskById('x')!['version'],
        5,
        reason: '두 항목이 순서대로 모두 나가 version +2',
      );
      expect(remote.serverTaskById('y')!['deleted_at'], isNotNull);
      expect(await second.store.queueEntries(), isEmpty);
      await second.dispose();
    },
  );
}
