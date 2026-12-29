@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 목록 이동 (spec §5.11.11 [확인], T5, Q7, Q105 [추정], 4B-1 A25): 한도 미리 막기 · 자손 함께 · 일부만 성공.
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  /// 목록당 할 일 한도는 무료 [free]·Pro [pro] 로 작게 둔다 (98+1 경계는 `move_target_test` 가 표로 덮는다).
  Future<void> start({int free = 5, int pro = 9, bool isPro = false}) async {
    h = await detailEngineHarness(pro: isPro, freeTasks: free, proTasks: pro);
    h.remote.addList(
      serverList(
        id: 'work',
        changedAt: '2026-11-10T08:00:08.000000+00:00',
        name: '업무',
        isInbox: false,
      ),
    );
    h.remote.addList(
      serverList(
        id: 'old',
        changedAt: '2026-11-10T08:00:09.000000+00:00',
        name: '보관',
        isInbox: false,
      )..['is_closed'] = true,
    );
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(notices.add);
  }

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();
  Future<void> settleAll() async {
    await h.engine.idle();
    await pumpEventQueue();
    await h.engine.idle();
  }

  Future<void> fill(String listId, int open) async {
    for (var i = 0; i < open; i++) {
      await addServerTask(h, 'f-$listId-$i', listId: listId);
    }
  }

  String? listOf(String id) =>
      h.remote.serverTaskById(id)!['list_id'] as String?;

  group('§5.11.11 이동 선택지와 한도', () {
    test('§5.11.11 A25 다른 목록으로 옮기면 로컬 list_id 가 바로 바뀌고 서버에도 간다', () async {
      await start();
      await addServerTask(h, 'x');
      expect(await h.engine.moveTaskToList('x', 'work'), MoveResult.moved);
      expect((await h.localTask('x'))!['list_id'], 'work');
      await settleAll();
      expect(listOf('x'), 'work');
      expect(await entries(), isEmpty);
    });

    test('§5.11.11 지금 목록과 같은 목록·보관 목록·없는 목록으로는 옮길 수 없다 (아무것도 쓰지 않음)', () async {
      await start();
      await addServerTask(h, 'x');
      // 없어졌거나 보관한 목록은 화면이 알릴 수 있게 따로 돌려준다 (A96).
      for (final (target, result) in [
        (SyncHarness.inboxId, MoveResult.notAllowed),
        ('old', MoveResult.targetGone),
        ('nowhere', MoveResult.targetGone),
      ]) {
        expect(
          await h.engine.moveTaskToList('x', target),
          result,
          reason: target,
        );
      }
      expect(await entries(), isEmpty);
    });

    test(
      '§5.11.11 §5.3 경계: 대상 미완료 수 + 1 ≥ 한도이면 막힌다 (한도 5: 대상 3개면 옮겨지고 4개면 막힘), 막히면 옮겨지지 않는다',
      () async {
        await start();
        await fill('work', 3);
        await addServerTask(h, 'x');
        expect(await h.engine.moveTaskToList('x', 'work'), MoveResult.moved);
        await addServerTask(h, 'y');
        expect(
          await h.engine.moveTaskToList('y', 'work'),
          MoveResult.limitReached,
        );
        expect((await h.localTask('y'))!['list_id'], SyncHarness.inboxId);
        await settleAll();
        expect(listOf('y'), SyncHarness.inboxId, reason: '서버 list_id 그대로');
      },
    );

    test('§5.11.11 완료한 할 일은 대상 목록의 미완료 수에 들어가지 않는다', () async {
      await start();
      await fill('work', 3);
      await addServerTask(h, 'done', listId: 'work', status: 'completed');
      await addServerTask(h, 'x');
      expect(await h.engine.moveTaskToList('x', 'work'), MoveResult.moved);
    });

    test('§5.3 받은편지함으로 옮길 때는 무료여도 Pro 한도(9)로 본다', () async {
      await start();
      await fill(SyncHarness.inboxId, 6);
      await addServerTask(h, 'x', listId: 'work');
      expect(
        await h.engine.moveTaskToList('x', SyncHarness.inboxId),
        MoveResult.moved,
        reason: '6+1 < 9 (무료 한도 5 였다면 막힘)',
      );
    });

    test('§5.3 한도 값을 아직 못 읽었으면 막지 않고 서버가 판정한다', () async {
      h = SyncHarness.create();
      await h.seedInbox();
      h.remote.addList(
        serverList(
          id: 'work',
          changedAt: '2026-11-10T08:00:08.000000+00:00',
          name: '업무',
          isInbox: false,
        ),
      );
      await h.engine.pull();
      await addServerTask(h, 'x');
      expect(await h.engine.moveTaskToList('x', 'work'), MoveResult.moved);
    });
  });

  group('§5.11.11 Q105 [추정] 자손도 함께 옮긴다', () {
    test('§5.11.11 A25 부모·하위·손자가 모두 함께 옮겨진다 (서버 list_id 모두 바뀜)', () async {
      await start();
      await addServerTask(h, 'z');
      await addServerTask(h, 'y', parentId: 'z');
      await addServerTask(h, 'w', parentId: 'y');
      await addServerTask(h, 'other');
      expect(await h.engine.moveTaskToList('z', 'work'), MoveResult.moved);
      await settleAll();
      expect(
        [listOf('z'), listOf('y'), listOf('w'), listOf('other')],
        ['work', 'work', 'work', SyncHarness.inboxId],
      );
    });

    test(
      '§5.11.11 A25 한도 검사는 옮기는 미완료 수(Z+Y = 2)로 한다: 대상 미완료 3개 + 2 ≥ 5 이면 막혀 둘 다 옮겨지지 않는다 (완료한 자손은 세지 않음)',
      () async {
        await start();
        await fill('work', 3);
        await addServerTask(h, 'z');
        await addServerTask(h, 'y', parentId: 'z');
        await addServerTask(h, 'd', parentId: 'z', status: 'completed');
        expect(
          await h.engine.moveTaskToList('z', 'work'),
          MoveResult.limitReached,
        );
        expect(
          [listOf('z'), listOf('y')],
          [SyncHarness.inboxId, SyncHarness.inboxId],
        );
        expect(await entries(), isEmpty);
      },
    );

    test('§5.11.11 삭제 표시된 자손은 옮기지 않는다', () async {
      await start();
      await addServerTask(h, 'z');
      await addServerTask(
        h,
        'gone',
        parentId: 'z',
        extra: {'deleted_at': '2026-11-10T09:00:01.000000+00:00'},
      );
      await h.engine.moveTaskToList('z', 'work');
      await settleAll();
      expect([listOf('z'), listOf('gone')], ['work', SyncHarness.inboxId]);
    });
  });

  group('§7.1 일부만 성공할 때 (N 건 중 일부 거절, 계약 위험 5)', () {
    test(
      '§7.1 둘째 수정만 거절되면: 부모 z 는 서버·로컬 모두 work, 하위 y 는 로컬이 서버 값(받은편지함)으로 돌아오고 saveFailed(LIMIT_EXCEEDED, tasks, y) 안내',
      () async {
        await start();
        await addServerTask(h, 'z');
        await addServerTask(h, 'y', parentId: 'z');
        // 첫 update 호출은 성공해야 하므로, 거절을 y 의 호출에만 건다.
        h.remote.rejectUpdateFor['y'] = const RemoteException(
          status: 400,
          message: 'LIMIT_EXCEEDED',
        );
        await h.engine.moveTaskToList('z', 'work');
        expect(
          (await h.localTask('y'))!['list_id'],
          'work',
          reason: '거절 전에는 로컬 먼저',
        );
        await settleAll();
        expect([listOf('z'), listOf('y')], ['work', SyncHarness.inboxId]);
        expect((await h.localTask('z'))!['list_id'], 'work');
        expect(
          (await h.localTask('y'))!['list_id'],
          SyncHarness.inboxId,
          reason: '로컬이 서버 상태로 돌아온다',
        );
        expect(await entries(), isEmpty);
        expect(
          notices.map((n) => (n.kind, n.code, n.table, n.rowId)).toList(),
          [(SyncNoticeKind.saveFailed, 'LIMIT_EXCEEDED', 'tasks', 'y')],
        );
      },
    );

    test(
      '§8.3 U1 하위 y 의 list_id 를 다른 기기가 먼저 바꿨으면(version 충돌) y 는 서버 값을 따르고 「다른 기기에서 바뀜」 안내, 부모는 옮겨진다',
      () async {
        await start();
        await addServerTask(h, 'z');
        await addServerTask(h, 'y', parentId: 'z');
        h.remote.addList(
          serverList(
            id: 'third',
            changedAt: '2026-11-10T08:00:10.000000+00:00',
            name: '셋째',
            isInbox: false,
          ),
        );
        serverEdit(h, 'tasks', 'y', {'list_id': 'third'});
        await h.engine.moveTaskToList('z', 'work');
        await settleAll();
        expect([listOf('z'), listOf('y')], ['work', 'third']);
        expect((await h.localTask('y'))!['list_id'], 'third');
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
      },
    );

    test('§7.1 A11 당겨오기 전에 보관된 목록이면(LIST_CLOSED) 이동을 되돌린다', () async {
      await start();
      await addServerTask(h, 'x');
      h.remote.updateErrors.add(
        const RemoteException(status: 403, message: 'LIST_CLOSED'),
      );
      await h.engine.moveTaskToList('x', 'work');
      await settleAll();
      expect((await h.localTask('x'))!['list_id'], SyncHarness.inboxId);
      expect(notices.single.code, 'LIST_CLOSED');
    });
  });
}
