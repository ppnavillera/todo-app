@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/remote/rpc_calls.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

const _retry = Duration(milliseconds: syncRetryIntervalMs);

/// 반복 할 일 `rep` 을 완료하는 R1: 완료 사본 `copy-1` 을 새로 넣고 원본을 다음 회차로 옮기는 로컬 효과 (규칙 결과 변환 어댑터는 6단계,
/// 이번 테스트의 로컬 효과는 테스트가 직접 만든 행이다 — 계약 단계 4 14번).
(RpcCall, LocalEffect) repeatCompletion(
  JsonRow origin, {
  String copyId = 'copy-1',
  String? completedChild,
}) {
  final copy = {
    ...origin,
    'id': copyId,
    'status': 'completed',
    'completed_at': '2026-11-10T09:30:00.000000+00:00',
    'repeat_origin_id': origin['id'],
    'version': 1,
  };
  final moved = {...origin, 'start_local': '2026-11-11T09:00:00'};
  final call = Rpc.setTaskStatus(
    taskId: origin['id']! as String,
    expectedVersion: (origin['version']! as num).toInt(),
    newStatus: 'completed',
    repeatResult: {
      'completedInstance': {'id': copyId},
    },
  );
  return (
    call,
    LocalEffect(
      inserts: [(table: 'tasks', row: copy)],
      updates: [(table: 'tasks', row: moved)],
    ),
  );
}

void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.addTask(
      serverTask(
        id: 'rep',
        changedAt: '2026-11-10T09:00:01.000000+00:00',
        title: '반복',
        version: 2,
      ),
    );
    h.remote.addTask(
      serverTask(
        id: 'other',
        changedAt: '2026-11-10T09:00:02.000000+00:00',
        title: '다른 글',
        version: 1,
      ),
    );
    await h.engine.pull();
    await h.engine.idle();
  });

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();

  group('00 §5.1 B-flutter §4.3 RPC 도 로컬 먼저 (ITEM-102, A22)', () {
    test(
      '§5.1 오프라인에서 RPC 로컬 효과를 쓰면 원격 호출 전에 로컬에 완료 사본이 있고 대기열에 RPC 항목 1건(이름·인자·행 ID·기대 version)이 있다',
      () async {
        h.remote.rpcErrors.add(const RemoteException.network());
        final (call, effect) = repeatCompletion((await h.localTask('rep'))!);
        await h.engine.applyRpc(
          call,
          targetTable: 'tasks',
          targetId: 'rep',
          effect: effect,
        );

        expect(
          await h.localTask('copy-1'),
          isNotNull,
          reason: '서버를 기다리지 않고 로컬에 먼저 쓴다',
        );
        expect(
          (await h.localTask('rep'))!['start_local'],
          '2026-11-11T09:00:00',
        );
        await h.engine.idle();
        final entry = (await entries()).single;
        expect(entry.kind, queueRpc);
        expect(entry.payload['name'], 'set_task_status');
        expect((entry.payload['args']! as Map)['p_task_id'], 'rep');
        expect((entry.payload['args']! as Map)['p_expected_version'], 2);
        expect(entry.rowIds, containsAll(['rep', 'copy-1']));
        expect(entry.isPending, isTrue);
        expect(h.remote.rpcCalls, hasLength(1));
      },
    );

    test('§5.1 연결이 되면 대기열이 순서대로 보내고, 앞 항목이 막히면 뒤 항목도 나가지 않는다', () async {
      h.remote.rpcErrors.add(const RemoteException.network());
      final (call, effect) = repeatCompletion((await h.localTask('rep'))!);
      await h.engine.applyRpc(
        call,
        targetTable: 'tasks',
        targetId: 'rep',
        effect: effect,
      );
      await h.engine.applyRpc(
        Rpc.setPlan(newPlan: 'pro'),
        targetTable: 'tasks',
        targetId: 'other',
      );
      await h.engine.idle();
      expect(h.remote.rpcCalls.map((c) => c.name), [
        'set_task_status',
      ], reason: '앞 항목이 막혀 뒤 항목은 나가지 않았다');
      expect(await entries(), hasLength(2));

      h.scheduler.advance(_retry);
      await h.engine.idle();
      expect(h.remote.rpcCalls.map((c) => c.name), [
        'set_task_status',
        'set_task_status',
        'set_plan',
      ]);
      expect(await entries(), isEmpty);
    });

    test('§5.1 대기열은 앱을 껐다 켜도 남는다 (같은 DB 로 새 엔진을 만들면 이어서 보낸다)', () async {
      h.remote.rpcErrors.add(const RemoteException.network());
      final (call, effect) = repeatCompletion((await h.localTask('rep'))!);
      await h.engine.applyRpc(
        call,
        targetTable: 'tasks',
        targetId: 'rep',
        effect: effect,
      );
      await h.engine.idle();
      h.engine.dispose();

      final second = SyncHarness.create(
        store: h.store,
        remote: h.remote,
        clock: h.clock,
      );
      second.engine.start();
      await second.engine.idle();
      expect(await entries(), isEmpty);
      expect(h.remote.rpcCalls, hasLength(2));
    });
  });

  group('00 §5.1 §7.1 재전송이 안전하다 (ITEM-102, A23 (가))', () {
    test(
      '§5.1 서버가 첫 호출을 처리하고 응답이 유실돼도 같은 항목을 다시 보내 완료 사본은 1행이고 대기열은 비며 failed 가 없다',
      () async {
        // 가짜 서버의 R1: 완료 사본 ID 가 이미 있으면 version 검사보다 먼저 저장된 결과를 돌려준다 (마이그레이션 …0013 의 멱등).
        h.remote.rpcHandlers['set_task_status'] = (args) {
          final instance =
              (args['p_repeat_result'] as Map?)?['completedInstance'] as Map?;
          final copyId = instance?['id'] as String?;
          if (copyId != null && h.remote.serverTaskById(copyId) != null) {
            return {'replayed': true};
          }
          h.remote.addTask(
            serverTask(id: copyId!, changedAt: h.remote.nowText, title: '반복'),
          );
          h.remote.serverTaskById('rep')!
            ..['version'] = 3
            ..['changed_at'] = h.remote.nowText;
          return {'ok': true};
        };
        h.remote.rpcLoseResponses = 1;
        final (call, effect) = repeatCompletion((await h.localTask('rep'))!);
        await h.engine.applyRpc(
          call,
          targetTable: 'tasks',
          targetId: 'rep',
          effect: effect,
        );
        await h.engine.idle();
        expect(await entries(), hasLength(1), reason: '응답이 없었으니 보류로 남아 있다');

        h.scheduler.advance(_retry);
        await h.engine.idle();

        expect(h.remote.rpcCalls, hasLength(2));
        expect(
          h.remote.serverTasks.where((r) => r['id'] == 'copy-1').length,
          1,
          reason: '완료 사본은 1행',
        );
        expect(await entries(), isEmpty);
        expect(
          await h.store.watchSyncError().first,
          isNull,
          reason: 'failed 없음',
        );
        // 서버 멱등은 p_repeat_result.completedInstance.id 키 경로에만 걸린다: 보낸 본문의 ID 가 로컬 사본 행의 id 와 같다.
        final sent = h.remote.rpcCalls.last.args['p_repeat_result']! as Map;
        expect(
          (sent['completedInstance']! as Map)['id'],
          (await h.localTask('copy-1'))!['id'],
        );
        expect(
          h.remote.rpcCalls.first.args,
          h.remote.rpcCalls.last.args,
          reason: '같은 항목을 그대로 다시 보냈다',
        );
      },
    );
  });

  group('00 §8.1 같은 행 연속 수정 순서 (A24)', () {
    test(
      '§8.1 같은 행을 보류 중에 두 번 고치면 앞 항목 성공 후 뒤 항목이 서버 version 으로 올려져 둘 다 반영되고 충돌·failed 가 없다',
      () async {
        h.remote.updateErrors.add(const RemoteException.network()); // 첫 전송은 막는다
        await h.engine.updateTask('other', {'title': '첫 번째'});
        await h.engine.updateTask('other', {'priority': 3});
        await h.engine.idle();
        expect(await entries(), hasLength(2));
        expect(h.remote.updateCalls, hasLength(1));

        h.scheduler.advance(_retry);
        await h.engine.idle();

        expect(await entries(), isEmpty);
        expect(h.remote.updateCalls.map((c) => c.expectedVersion).toList(), [
          1,
          1,
          2,
        ], reason: '두 번째 수정은 앞 항목이 올린 서버 version 으로 보낸다');
        final server = h.remote.serverTaskById('other')!;
        expect(
          [server['title'], server['priority'], server['version']],
          ['첫 번째', 3, 3],
        );
        final local = (await h.localTask('other'))!;
        expect(
          [local['title'], local['priority'], local['version']],
          ['첫 번째', 3, 3],
        );
        expect(await h.store.watchSyncError().first, isNull);
      },
    );
  });

  group('00 §8.1 영구 오류 분류 유지 (A25, 새 항목 종류)', () {
    for (final (kind, make) in <(String, Future<void> Function(SyncHarness))>[
      ('update_row', (h) => h.engine.updateTask('other', {'title': '고침'})),
      (
        'insert_row',
        (h) async => h.engine.createRow('list_groups', {'name': '그룹'}),
      ),
      (
        'rpc',
        (h) => h.engine.applyRpc(
          Rpc.setPlan(newPlan: 'pro'),
          targetTable: 'tasks',
          targetId: 'other',
        ),
      ),
    ]) {
      test(
        '§8.3 $kind: 400 VALIDATION 은 확인 뒤 되돌리고 failed 를 남기지 않으며, 다른 행은 계속 보낸다',
        () async {
          h.remote
            ..updateErrors.add(
              const RemoteException(status: 400, message: 'VALIDATION'),
            )
            ..insertRowErrors.add(
              const RemoteException(status: 400, message: 'VALIDATION'),
            )
            ..rpcErrors.add(
              const RemoteException(status: 400, message: 'VALIDATION'),
            );
          await make(h);
          await h.engine.createTask('다른 행'); // 다른 행은 계속 보낸다
          await h.engine.idle();
          final list = await entries();
          expect(
            list.map((e) => (e.kind, e.status)),
            kind == queueUpdateRow ? [(kind, queueHeld)] : isEmpty,
          );
          expect(await h.store.watchSyncError().first, isNull);
          expect(
            list.any((e) => e.kind == queueInsertTask),
            isFalse,
            reason: '다른 행의 넣기는 보내져 대기열에서 빠졌다',
          );
          h.scheduler.advance(const Duration(seconds: 30));
          await h.engine.idle();
          expect(
            h.remote.rpcCalls.length +
                h.remote.updateCalls.length +
                h.remote.insertedRows.length,
            2,
            reason: '확인하려고 한 번 더 보내고 끝낸다',
          );
        },
      );

      test('§8.1 Q28 $kind: 네트워크 오류는 보류로 남아 재시도된다', () async {
        h.remote
          ..updateErrors.add(const RemoteException.network())
          ..insertRowErrors.add(const RemoteException.network())
          ..rpcErrors.add(const RemoteException.network());
        await make(h);
        await h.engine.idle();
        expect((await entries()).single.isPending, isTrue);
        h.scheduler.advance(_retry);
        await h.engine.idle();
        expect(await entries(), isEmpty);
      });
    }
  });
}
