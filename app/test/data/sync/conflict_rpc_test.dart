@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/remote/rpc_calls.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.3 「RPC 충돌: 다시 보내지 않고 서버 상태를 보여 주고 안내만 한다」 (ITEM-106, A23 (나)·A29, 스프린트 3 P1).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote
      ..addTask(
        serverTask(
          id: 'rep',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          title: '반복',
          version: 2,
        ),
      )
      ..addTask(
        serverTask(
          id: 'child',
          changedAt: '2026-11-10T09:00:02.000000+00:00',
          title: '하위 할 일',
          version: 1,
        ),
      )
      ..addTask(
        serverTask(
          id: 'plain',
          changedAt: '2026-11-10T09:00:03.000000+00:00',
          title: '일반',
          version: 1,
        ),
      );
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();

  /// 반복 할 일 `rep` 을 완료하는 R1 + 로컬 효과(완료 사본 `copy-1` 넣기, 원본 옮기기, 하위 할 일 `child` 닫기).
  Future<void> completeRepeat({bool closeChild = false}) async {
    final origin = (await h.localTask('rep'))!;
    final copy = {
      ...origin,
      'id': 'copy-1',
      'status': 'completed',
      'repeat_origin_id': 'rep',
      'version': 1,
    };
    final updates = <({String table, JsonRow row})>[
      (table: 'tasks', row: {...origin, 'start_local': '2026-11-11T09:00:00'}),
      if (closeChild)
        (
          table: 'tasks',
          row: {
            ...(await h.localTask('child'))!,
            'status': 'completed',
            'completed_at': '2026-11-10T09:30:00.000000+00:00',
          },
        ),
    ];
    await h.engine.applyRpc(
      Rpc.setTaskStatus(
        taskId: 'rep',
        expectedVersion: 2,
        newStatus: 'completed',
        completedChildIds: closeChild ? ['child'] : null,
        repeatResult: {
          'completedInstance': {'id': 'copy-1'},
        },
      ),
      targetTable: 'tasks',
      targetId: 'rep',
      effect: LocalEffect(
        inserts: [(table: 'tasks', row: copy)],
        updates: updates,
      ),
    );
  }

  /// 다른 기기가 이미 완료했다: 서버 `rep` 이 version 4 로 올랐고, RPC 는 VERSION_CONFLICT(현재 행 포함)로 거절한다.
  void serverAlreadyCompleted() {
    final row = h.remote.serverTaskById('rep')!
      ..['version'] = 4
      ..['start_local'] = '2026-11-12T09:00:00'
      ..['changed_at'] = '2026-11-10T09:10:00.000000+00:00';
    h.remote.rpcHandlers['set_task_status'] = (_) => throw RemoteException(
      status: 409,
      message: 'VERSION_CONFLICT',
      code: 'PT409',
      details: jsonEncode(row),
    );
  }

  group('00 §8.3 U4 RPC 충돌 (A29)', () {
    test(
      '§8.3 U4 기대 version 이 낡은 R1 은 다시 보내지 않고(원격 호출 1회) 로컬을 서버 행으로 바꾸고 안내 1번, 항목은 지워지며 failed 가 없다',
      () async {
        serverAlreadyCompleted();
        await completeRepeat();
        await h.engine.idle();
        await pumpEventQueue();

        expect(h.remote.rpcCalls, hasLength(1), reason: '다시 계산해 보내지 않는다');
        expect(await entries(), isEmpty, reason: 'failed 가 아니라 끝난 것으로 지운다');
        expect(await h.store.watchSyncError().first, isNull);
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
        expect(
          await h.localTask('copy-1'),
          isNull,
          reason: '로컬에 먼저 넣은 완료 사본은 서버에 없으니 지운다',
        );
        final origin = (await h.localTask('rep'))!;
        final server = h.remote.serverTaskById('rep')!;
        expect(
          [origin['version'], origin['start_local']],
          [server['version'], server['start_local']],
          reason: '원본은 서버 행과 같다',
        );
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        expect(h.remote.rpcCalls, hasLength(1), reason: '재시도 없음');
      },
    );

    test(
      '§8.3 P1 로컬 효과로 바꾼 다른 기존 행(함께 닫은 하위 할 일)도 fetchRow 로 서버 값으로 되돌린다',
      () async {
        serverAlreadyCompleted();
        await completeRepeat(closeChild: true);
        expect(
          (await h.localTask('child'))!['status'],
          'completed',
          reason: '로컬 효과로 먼저 닫았다',
        );
        await h.engine.idle();
        await pumpEventQueue();

        expect(
          h.remote.rowFetches.map((f) => f.id),
          contains('child'),
          reason: '서버 오류 details 에는 대상 행뿐이라 다시 읽는다',
        );
        expect(
          (await h.localTask('child'))!['status'],
          'open',
          reason: '서버에서 바뀌지 않은 행은 당겨오기에 다시 오지 않으므로 직접 되돌린다',
        );
        expect(await h.localTask('copy-1'), isNull);
        expect(await entries(), isEmpty);
      },
    );

    test(
      '§8.3 P1 되돌리려고 다시 읽다가 네트워크가 끊기면 항목을 지우지 않고 보류로 남겼다가 다음에 마저 처리한다',
      () async {
        serverAlreadyCompleted();
        h.remote.fetchRowErrors.add(const RemoteException.network());
        await completeRepeat(closeChild: true);
        await h.engine.idle();
        expect(
          (await entries()).single.isPending,
          isTrue,
          reason: '다시 읽기가 끊겨 처리를 끝내지 못했다',
        );
        expect(notices, isEmpty);

        h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs));
        await h.engine.idle();
        expect(await entries(), isEmpty);
        expect((await h.localTask('child'))!['status'], 'open');
        expect(await h.localTask('copy-1'), isNull);
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
      },
    );
  });

  group('00 §5.1 Q60 (4) 클라이언트가 만든 ID 가 없는 호출의 재전송 (A23 (나))', () {
    test(
      '§5.1 R4 trash_tasks 재전송이 VERSION_CONFLICT 로 와도 서버 행이 이미 삭제 표시면 성공이고 안내 없이 로컬 행이 서버 행과 같아진다',
      () async {
        // 다른 탭이 이미 휴지통으로 보냈다 (로컬은 아직 모른다).
        h.remote.serverTaskById('plain')!
          ..['deleted_at'] = '2026-11-10T09:20:00.000000+00:00'
          ..['version'] = 2
          ..['changed_at'] = '2026-11-10T09:20:00.000000+00:00';
        await h.engine.deleteTask('plain');
        await h.engine.idle();
        await pumpEventQueue();

        expect(h.remote.trashCalls, 1);
        expect(await entries(), isEmpty);
        expect(notices, isEmpty);
        final local = (await h.localTask('plain'))!;
        expect(
          [local['version'], local['deleted_at']],
          [2, '2026-11-10T09:20:00.000000+00:00'],
        );
      },
    );

    test(
      '§5.1 R4 서버 행이 삭제 표시가 아니면(다른 기기가 고쳤다) 충돌이다: 다시 보내지 않고 서버 행으로 되돌리고 안내 1번',
      () async {
        h.remote.serverTaskById('plain')!
          ..['title'] = '서버가 고침'
          ..['version'] = 2
          ..['changed_at'] = '2026-11-10T09:20:00.000000+00:00';
        await h.engine.deleteTask('plain');
        await h.engine.idle();
        expect(h.remote.trashCalls, 1);
        final local = (await h.localTask('plain'))!;
        expect(
          [local['title'], local['deleted_at'], local['version']],
          ['서버가 고침', null, 2],
        );
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
        expect(await entries(), isEmpty);
      },
    );

    test(
      '§5.1 반복이 아닌 R1: 서버 행 status 가 요청한 값이면 성공(안내 없음)이고 로컬 행이 서버 행(completed_at·version 포함)과 같아진다',
      () async {
        h.remote.serverTaskById('plain')!
          ..['status'] = 'completed'
          ..['completed_at'] = '2026-11-10T09:25:00.000000+00:00'
          ..['version'] = 3
          ..['changed_at'] = '2026-11-10T09:25:00.000000+00:00';
        h.remote.rpcHandlers['set_task_status'] = (_) => throw RemoteException(
          status: 409,
          message: 'VERSION_CONFLICT',
          details: jsonEncode(h.remote.serverTaskById('plain')),
        );
        final local = (await h.localTask('plain'))!;
        await h.engine.applyRpc(
          Rpc.setTaskStatus(
            taskId: 'plain',
            expectedVersion: 1,
            newStatus: 'completed',
            completedAt: '2026-11-10T09:24:00.000000+00:00',
          ),
          targetTable: 'tasks',
          targetId: 'plain',
          goal: const RpcGoal.statusEquals('completed'),
          effect: LocalEffect(
            updates: [
              (
                table: 'tasks',
                row: {
                  ...local,
                  'status': 'completed',
                  'completed_at': '2026-11-10T09:24:00.000000+00:00',
                },
              ),
            ],
          ),
        );
        await h.engine.idle();
        expect(notices, isEmpty);
        expect(await entries(), isEmpty);
        final after = (await h.localTask('plain'))!;
        expect(
          [after['completed_at'], after['version']],
          ['2026-11-10T09:25:00.000000+00:00', 3],
          reason: '다른 기기의 값으로 맞춘다',
        );
      },
    );

    test(
      '§5.1 반복 할 일의 R1 은 status 로 판단하지 않는다: 원본 status 가 open 그대로여도 완료 사본이 있으므로 충돌 처리(안내 1번, 사본 지움)',
      () async {
        serverAlreadyCompleted();
        final origin = (await h.localTask('rep'))!;
        // goal 이 있어도 클라이언트가 만든 ID(완료 사본)가 있는 호출에는 쓰지 않는다.
        await h.engine.applyRpc(
          Rpc.setTaskStatus(
            taskId: 'rep',
            expectedVersion: 2,
            newStatus: 'completed',
            repeatResult: {
              'completedInstance': {'id': 'copy-9'},
            },
          ),
          targetTable: 'tasks',
          targetId: 'rep',
          goal: const RpcGoal.statusEquals('open'),
          effect: LocalEffect(
            inserts: [
              (
                table: 'tasks',
                row: {
                  ...origin,
                  'id': 'copy-9',
                  'status': 'completed',
                  'version': 1,
                },
              ),
            ],
          ),
        );
        await h.engine.idle();
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
        expect(await h.localTask('copy-9'), isNull);
      },
    );
  });

  group(
    '00 §8.3 영구 오류 분류: VERSION_CONFLICT 가로채기는 update_row·rpc·trash_tasks 에서만 (해석 1)',
    () {
      test(
        '§8.3 insert_task 의 409 VERSION_CONFLICT 는 거절이다: 화면에 남긴다(kept)',
        () async {
          h.remote.insertErrors.add(
            const RemoteException(status: 409, message: 'VERSION_CONFLICT'),
          );
          await h.engine.createTask('넣기');
          await h.engine.idle();
          expect((await entries()).single.status, queueKept);
          expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
        },
      );
    },
  );
}
