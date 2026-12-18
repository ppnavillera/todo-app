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

/// 부모 연결 쓰기 (spec §5.5 F5 7, §7.6 `parentId`, H-k, Q121, 00 §8.1·§8.3, sync-contract U1·U3, 4B-2 A31·A33).
/// 가짜 원격·가짜 시계로 돈다 (sync-contract §1.3).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  /// 목록당 한도는 무료 5·Pro 9 (이동 테스트와 같다).
  Future<void> start({int free = 5, int pro = 9}) async {
    h = await detailEngineHarness(freeTasks: free, proTasks: pro);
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

  Object? serverOf(String id, String field) =>
      h.remote.serverTaskById(id)![field];

  group('§5.5 §7.6 연결 쓰기', () {
    test('§7.6 같은 목록의 부모면 로컬 parent_id 가 바로 바뀌고 서버로 간다 (목록은 그대로)', () async {
      await start();
      await addServerTask(h, 'x');
      await addServerTask(h, 'p');
      expect(await h.engine.linkParent('x', 'p'), ParentLinkResult.linked);
      final local = (await h.localTask('x'))!;
      expect(local['parent_id'], 'p');
      expect(local['list_id'], SyncHarness.inboxId);
      expect(await entries(), hasLength(1), reason: '수정 한 건');
      await settleAll();
      expect(serverOf('x', 'parent_id'), 'p');
      expect(await entries(), isEmpty);
    });

    test(
      '§5.5 H-k 다른 목록의 부모면 자기와 자손(하위·손자)이 부모의 목록으로 함께 옮겨지고 삭제 표시된 자손은 그대로다',
      () async {
        await start();
        await addServerTask(h, 'x');
        await addServerTask(h, 'y', parentId: 'x');
        await addServerTask(h, 'w', parentId: 'y');
        await addServerTask(
          h,
          'gone',
          parentId: 'x',
          extra: {'deleted_at': '2026-11-10T09:00:01.000000+00:00'},
        );
        await addServerTask(h, 'p', listId: 'work');
        expect(await h.engine.linkParent('x', 'p'), ParentLinkResult.linked);
        await settleAll();
        expect(
          [
            for (final id in ['x', 'y', 'w', 'gone']) serverOf(id, 'list_id'),
          ],
          ['work', 'work', 'work', SyncHarness.inboxId],
        );
        expect(serverOf('x', 'parent_id'), 'p');
      },
    );

    test('§5.5 이미 그 부모면 아무것도 쓰지 않고 연결된 것으로 본다', () async {
      await start();
      await addServerTask(h, 'p');
      await addServerTask(h, 'x', parentId: 'p');
      expect(await h.engine.linkParent('x', 'p'), ParentLinkResult.linked);
      expect(await entries(), isEmpty);
    });

    test('§7.6 연결할 수 없는 부모(자기·자손·노트·휴지통·보관 목록·없는 것)는 아무것도 쓰지 않는다', () async {
      await start();
      await addServerTask(h, 'x');
      await addServerTask(h, 'y', parentId: 'x');
      await addServerTask(h, 'n', kind: 'note');
      await addServerTask(
        h,
        'gone',
        extra: {'deleted_at': '2026-11-10T09:00:01.000000+00:00'},
      );
      await addServerTask(h, 'shelved', listId: 'old');
      for (final id in ['x', 'y', 'n', 'gone', 'shelved', 'nowhere']) {
        expect(
          await h.engine.linkParent('x', id),
          ParentLinkResult.notAllowed,
          reason: id,
        );
      }
      expect(await entries(), isEmpty);
      expect((await h.localTask('x'))!['parent_id'], isNull);
    });

    test(
      '§5.5 깊이 5 검사: 후보 조상 수 + 1 + 내 하위 트리 높이 − 1 > 4 이면 아무것도 쓰지 않는다 (경계는 4 로 허용)',
      () async {
        await start();
        await addServerTask(h, 'd0');
        await addServerTask(h, 'd1', parentId: 'd0');
        await addServerTask(h, 'd2', parentId: 'd1');
        await addServerTask(h, 'd3', parentId: 'd2');
        await addServerTask(h, 'x');
        await addServerTask(h, 'y', parentId: 'x');
        expect(
          await h.engine.linkParent('x', 'd3'),
          ParentLinkResult.depthExceeded,
        );
        expect(await entries(), isEmpty);
        expect((await h.localTask('x'))!['parent_id'], isNull);
        await addServerTask(h, 'leaf');
        expect(
          await h.engine.linkParent('leaf', 'd3'),
          ParentLinkResult.linked,
        );
      },
    );

    test(
      '§5.3 Q7 다른 목록으로 옮기는 연결은 목록 한도로 미리 막는다: 대상 미완료 3개 + 옮길 미완료 2개 ≥ 5 이면 아무것도 쓰지 않는다',
      () async {
        await start();
        for (var i = 0; i < 3; i++) {
          await addServerTask(h, 'f$i', listId: 'work');
        }
        await addServerTask(h, 'p', listId: 'work'); // 부모도 미완료: 대상 4개
        await addServerTask(h, 'x');
        await addServerTask(h, 'y', parentId: 'x');
        expect(
          await h.engine.linkParent('x', 'p'),
          ParentLinkResult.limitReached,
        );
        expect(await entries(), isEmpty);
        expect((await h.localTask('x'))!['list_id'], SyncHarness.inboxId);
        expect((await h.localTask('x'))!['parent_id'], isNull);
      },
    );
  });

  group('§8.1 §7.1 서버 거절과 일부 성공', () {
    test(
      '§8.1 서버 T4 가 parent_id 수정을 DEPTH_EXCEEDED 로 거절하면 로컬 parent_id 가 서버 값으로 돌아오고 안내가 한 번 나간다',
      () async {
        await start();
        await addServerTask(h, 'x');
        await addServerTask(h, 'p');
        h.remote.rejectUpdateFor['x'] = const RemoteException(
          status: 422,
          message: 'DEPTH_EXCEEDED',
        );
        expect(await h.engine.linkParent('x', 'p'), ParentLinkResult.linked);
        await settleAll();
        expect((await h.localTask('x'))!['parent_id'], isNull);
        expect(await entries(), isEmpty);
        expect(notices.map((n) => (n.kind, n.code, n.rowId)).toList(), [
          (SyncNoticeKind.saveFailed, 'DEPTH_EXCEEDED', 'x'),
        ]);
      },
    );

    test(
      '§7.1 N 건 중 하위만 목록 한도로 거절되면 그 행만 서버 상태로 돌아오고 나머지(자기 parent_id·목록)는 서버에 반영된다',
      () async {
        await start();
        await addServerTask(h, 'x');
        await addServerTask(h, 'y', parentId: 'x');
        await addServerTask(h, 'p', listId: 'work');
        h.remote.rejectUpdateFor['y'] = const RemoteException(
          status: 400,
          message: 'LIMIT_EXCEEDED',
        );
        await h.engine.linkParent('x', 'p');
        await settleAll();
        expect(serverOf('x', 'parent_id'), 'p');
        expect(serverOf('x', 'list_id'), 'work');
        expect(serverOf('y', 'list_id'), SyncHarness.inboxId);
        expect((await h.localTask('y'))!['list_id'], SyncHarness.inboxId);
        expect(notices.map((n) => (n.code, n.rowId)).toList(), [
          ('LIMIT_EXCEEDED', 'y'),
        ]);
      },
    );
  });

  group('§8.3 연결의 동시 수정 (sync-contract U1·U3)', () {
    test(
      '§8.3 U1 다른 기기가 같은 필드(parent_id)를 먼저 바꿨으면 서버 값이 남고 「다른 기기에서 바뀜」 안내가 난다',
      () async {
        await start();
        await addServerTask(h, 'x');
        await addServerTask(h, 'p');
        await addServerTask(h, 'q');
        serverEdit(h, 'tasks', 'x', {'parent_id': 'q'});
        await h.engine.linkParent('x', 'p');
        await settleAll();
        expect(serverOf('x', 'parent_id'), 'q');
        expect((await h.localTask('x'))!['parent_id'], 'q');
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
      },
    );

    test(
      '§8.3 U3 다른 기기가 다른 필드(title)를 먼저 바꿨으면 둘 다 남는다 (서버 제목 + 내 parent_id)',
      () async {
        await start();
        await addServerTask(h, 'x', title: '처음');
        await addServerTask(h, 'p');
        serverEdit(h, 'tasks', 'x', {'title': '다른 기기 제목'});
        await h.engine.linkParent('x', 'p');
        await settleAll();
        expect(serverOf('x', 'parent_id'), 'p');
        expect(serverOf('x', 'title'), '다른 기기 제목');
        expect((await h.localTask('x'))!['title'], '다른 기기 제목');
        expect(notices, isEmpty);
      },
    );
  });
}
