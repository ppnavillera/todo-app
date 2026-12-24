@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_codes.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 4A-2 단계 4: 체크 상자 완료·되돌리기의 데이터 쪽 (ITEM-185·188, A44~A47·A51·A52).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  const t = '2026-11-10T09:00:0';

  setUp(() async {
    h = SyncHarness.create();
    notices = [];
    h.engine.notices.listen(notices.add);
    await h.seedInbox();
    h.remote.installSetTaskStatus();
    h.remote.addTask(
      serverTask(id: 'parent', changedAt: '${t}1.000000+00:00', title: '부모'),
    );
    h.remote.addTask(
      serverTask(id: 'child', changedAt: '${t}2.000000+00:00', title: '자식')
        ..['parent_id'] = 'parent',
    );
    h.remote.addTask(
      serverTask(id: 'grand', changedAt: '${t}3.000000+00:00', title: '손자')
        ..['parent_id'] = 'child',
    );
    h.remote.addTask(
      serverTask(
          id: 'done-child',
          changedAt: '${t}4.000000+00:00',
          title: '이미 끝남',
        )
        ..['parent_id'] = 'parent'
        ..['status'] = 'completed'
        ..['completed_at'] = '2026-11-09T09:00:00.000000+00:00',
    );
    h.remote.addTask(
      serverTask(id: 'plain', changedAt: '${t}5.000000+00:00', title: '보통'),
    );
    await h.engine.pull();
    await h.engine.idle();
  });

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();

  group('§5.11.6 §5.5 완료 (R1, 로컬 먼저, complete_children)', () {
    test(
      '§5.5 부모를 완료하면 미완료 자손 전부(손자까지)를 함께 완료로 보내고 로컬에도 먼저 반영한다, 이미 끝난 하위는 건드리지 않는다',
      () async {
        h.remote.rpcErrors.add(const RemoteException.network());
        final closed = await h.engine.completeTask('parent');
        expect(closed, ['parent', 'child', 'grand']);
        expect((await h.localTask('parent'))!['status'], 'completed');
        expect((await h.localTask('parent'))!['completed_at'], isNotNull);
        expect((await h.localTask('grand'))!['status'], 'completed');
        expect(
          (await h.localTask('done-child'))!['completed_at'],
          '2026-11-09T09:00:00.000000+00:00',
        );
        final entry = (await entries()).single;
        expect((entry.payload['args']! as Map)['p_completed_child_ids'], [
          'child',
          'grand',
        ]);
        expect((entry.payload['args']! as Map)['p_new_status'], 'completed');
      },
    );

    test(
      '§5.5 온라인이면 서버도 부모·자식·손자가 완료이고 안내(changedElsewhere) 없이 대기열이 빈다',
      () async {
        await h.engine.completeTask('parent');
        await h.engine.idle();
        for (final id in ['parent', 'child', 'grand']) {
          expect(
            h.remote.serverTaskById(id)!['status'],
            'completed',
            reason: id,
          );
        }
        expect(await entries(), isEmpty);
        expect(notices, isEmpty);
      },
    );

    test('§5.5 열려 있지 않은 것·노트·반복 할 일·없는 행은 아무것도 하지 않는다', () async {
      expect(await h.engine.completeTask('done-child'), isEmpty);
      expect(await h.engine.completeTask('nope'), isEmpty);
      final plain = (await h.localTask('plain'))!;
      await h.store.putRow('tasks', {...plain, 'kind': 'note'});
      expect(await h.engine.completeTask('plain'), isEmpty);
      await h.store.putRow('tasks', {...plain, 'repeat_rule': 'FREQ=DAILY'});
      expect(await h.engine.completeTask('plain'), isEmpty);
      expect(h.remote.rpcCalls, isEmpty);
      expect(await entries(), isEmpty);
    });
  });

  group('§5.5 Q85 되돌리기는 부모만', () {
    test('§5.5 Q85 완료한 부모를 되돌리면 부모만 미완료이고 같이 닫힌 하위는 완료로 남는다 (서버도)', () async {
      await h.engine.completeTask('parent');
      await h.engine.idle();
      expect(await h.engine.reopenTask('parent'), isTrue);
      expect((await h.localTask('parent'))!['status'], 'open');
      expect((await h.localTask('parent'))!['completed_at'], isNull);
      await h.engine.idle();
      expect(h.remote.serverTaskById('parent')!['status'], 'open');
      expect(h.remote.serverTaskById('child')!['status'], 'completed');
      expect(h.remote.serverTaskById('grand')!['status'], 'completed');
    });
  });

  group('A46 오프라인에서 쌓은 쓰기가 복구 뒤 충돌 없이 반영된다', () {
    test(
      '§5.11.6 오프라인 완료 → 되돌리기: 복구하면 「다른 기기에서 바뀜」 없이 서버도 미완료로 로컬과 같다',
      () async {
        h.remote.rpcErrors.addAll([
          const RemoteException.network(),
          const RemoteException.network(),
        ]);
        await h.engine.completeTask('plain');
        await h.engine.idle();
        expect(await h.engine.reopenTask('plain'), isTrue);
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        expect(notices, isEmpty);
        expect(await entries(), isEmpty);
        expect(h.remote.serverTaskById('plain')!['status'], 'open');
        expect((await h.localTask('plain'))!['status'], 'open');
      },
    );

    test(
      '§5.11.6 오프라인에서 새 할 일을 넣고 바로 완료: 복구하면 서버에 완료로 들어간다 (넣기 version 1 → 완료)',
      () async {
        h.remote.insertErrors.add(const RemoteException.network());
        final id = (await h.engine.createTask('새 일'))!;
        await h.engine.completeTask(id);
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        expect(notices, isEmpty);
        expect(await entries(), isEmpty);
        expect(h.remote.serverTaskById(id)!['status'], 'completed');
      },
    );

    test(
      '§5.11.6 오프라인에서 제목을 고치고 완료: 수정이 올린 version 으로 완료도 충돌 없이 반영된다',
      () async {
        h.remote.updateErrors.add(const RemoteException.network());
        await h.engine.updateRow('tasks', 'plain', {'title': '고친 제목'});
        await h.engine.completeTask('plain');
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        expect(notices, isEmpty);
        expect(await entries(), isEmpty);
        final server = h.remote.serverTaskById('plain')!;
        expect([server['title'], server['status']], ['고친 제목', 'completed']);
      },
    );
  });

  group('A46 같이 닫힌 하위 할 일의 version', () {
    test(
      '§5.11.6 오프라인에서 부모를 완료하고 하위를 되돌린 뒤 복구하면 하위의 되돌리기도 충돌 없이 반영된다',
      () async {
        h.remote.rpcErrors.add(const RemoteException.network());
        await h.engine.completeTask('parent');
        await h.engine.idle();
        expect(await h.engine.reopenTask('child'), isTrue);
        h.remote.rpcErrors.add(
          const RemoteException.network(),
        ); // 두 번째 항목 전송은 아직 못 간다
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        h.scheduler.advance(const Duration(seconds: 30));
        await h.engine.idle();
        expect(notices, isEmpty);
        expect(await entries(), isEmpty);
        expect(h.remote.serverTaskById('parent')!['status'], 'completed');
        expect(h.remote.serverTaskById('child')!['status'], 'open');
        expect(h.remote.serverTaskById('grand')!['status'], 'completed');
      },
    );
  });

  group('A47 다른 기기가 먼저 바꿨다 (VERSION_CONFLICT)', () {
    test(
      '§8.3 서버 행이 이미 완료가 아니고 version 이 달라졌으면 서버 값으로 맞추고 「다른 기기에서 바뀜」 1번',
      () async {
        h.remote.serverTaskById('plain')!
          ..['title'] = '다른 기기에서 고침'
          ..['version'] = 5
          ..['changed_at'] = '2026-11-10T09:05:00.000000+00:00';
        await h.engine.completeTask('plain');
        await h.engine.idle();
        await pumpEventQueue();
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
        final local = (await h.localTask('plain'))!;
        expect(
          [local['status'], local['title'], local['version']],
          ['open', '다른 기기에서 고침', 5],
        );
        expect(await entries(), isEmpty);
      },
    );

    test('§8.3 다른 기기가 이미 완료했으면 성공으로 보고 안내하지 않는다', () async {
      h.remote.serverTaskById('plain')!
        ..['status'] = 'completed'
        ..['completed_at'] = '2026-11-10T09:05:00.000000+00:00'
        ..['version'] = 3
        ..['changed_at'] = '2026-11-10T09:05:00.000000+00:00';
      await h.engine.completeTask('plain');
      await h.engine.idle();
      await pumpEventQueue();
      expect(notices, isEmpty);
      expect((await h.localTask('plain'))!['status'], 'completed');
    });
  });

  group('A51·A52 되돌릴 때 목록 한도 (§5.11.5)', () {
    Future<void> seedLimits({String plan = 'free'}) async {
      h.remote.tables['plan_limits']!
        ..add(
          tableRow(
            'plan_limits',
            'free',
            changedAt: '2026-11-10T08:00:05.000000+00:00',
            extra: {'max_tasks_per_list': 3},
          ),
        )
        ..add(
          tableRow(
            'plan_limits',
            'pro',
            changedAt: '2026-11-10T08:00:06.000000+00:00',
            extra: {'max_tasks_per_list': 9},
          ),
        );
      h.remote.tables['entitlements']!.add(
        tableRow(
          'entitlements',
          'ent-1',
          changedAt: '2026-11-10T08:00:07.000000+00:00',
          extra: {'plan': plan},
        ),
      );
      h.remote.addList(
        serverList(
          id: 'list-a',
          changedAt: '2026-11-10T08:00:08.000000+00:00',
          name: '일반',
          isInbox: false,
        ),
      );
      for (final (id, status) in [
        ('a1', 'open'),
        ('a2', 'open'),
        ('a3', 'completed'),
      ]) {
        h.remote.addTask(
          serverTask(id: id, changedAt: '${t}6.000000+00:00', listId: 'list-a')
            ..['status'] = status,
        );
      }
      await h.engine.pull();
      await h.engine.idle();
    }

    test(
      '§5.11.5 A51 한도에 닿으면 되돌리지 않고 조용히 끝난다 (false, 로컬·원격 변화 없음, 안내 없음)',
      () async {
        await seedLimits();
        expect(await h.engine.reopenTask('a3'), isFalse);
        expect((await h.localTask('a3'))!['status'], 'completed');
        expect(await entries(), isEmpty);
        expect(h.remote.rpcCalls, isEmpty);
        expect(notices, isEmpty);
      },
    );

    test('§5.11.5 한도 아래면 되돌린다 (Pro 는 더 큰 한도로 본다)', () async {
      await seedLimits(plan: 'pro');
      expect(await h.engine.reopenTask('a3'), isTrue);
      expect((await h.localTask('a3'))!['status'], 'open');
    });

    test(
      '§5.11.5 A52 로컬 검사는 통과했는데 서버가 LIMIT_EXCEEDED 로 거절하면 서버 값으로 되돌리고 거절 코드가 안내에 실린다',
      () async {
        await seedLimits();
        // 로컬은 모르는 다른 기기의 미완료 할 일이 서버에 더 있다.
        h.remote.installSetTaskStatus(limitPerList: 3);
        h.remote.addTask(
          serverTask(
            id: 'far',
            changedAt: '${t}7.000000+00:00',
            listId: 'list-a',
          ),
        );
        await h.store.putRow('tasks', {
          ...(await h.localTask('a2'))!,
          'status': 'completed',
        }); // 로컬은 미완료 1개뿐으로 보인다
        expect(await h.engine.reopenTask('a3'), isTrue);
        await h.engine.idle();
        await pumpEventQueue();
        expect(h.remote.serverTaskById('a3')!['status'], 'completed');
        expect(
          (await h.localTask('a3'))!['status'],
          'completed',
          reason: '거절된 쓰기는 서버 값으로 되돌린다',
        );
        expect(await entries(), isEmpty, reason: '실패 항목을 남기지 않는다');
        expect(await h.store.watchSyncError().first, isNull);
        expect(notices.map((n) => (n.kind, n.code, n.rowId)), [
          (SyncNoticeKind.saveFailed, ErrorCode.limitExceeded.code, 'a3'),
        ]);
      },
    );
  });
}
