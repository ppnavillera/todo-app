@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_messages.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 하위 할 일 넣기 (spec §5.5, §8.1, 서버 T4 `DEPTH_EXCEEDED`, 4B-2 A25·A26).
/// 가짜 원격·가짜 시계로 돈다 (sync-contract §1.3).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = await detailEngineHarness();
    notices = [];
    h.engine.notices.listen(notices.add);
    h.remote.addTask(
      serverTask(
        id: 'p',
        changedAt: '2026-11-10T09:00:01.000000+00:00',
        listId: SyncHarness.inboxId,
        title: '부모',
        sortOrder: 1,
      ),
    );
    await h.engine.pull();
    await h.engine.idle();
    await pumpEventQueue();
  });

  tearDown(() => h.dispose());

  test('§5.5 하위 할 일은 로컬에 먼저 보이고 서버로 나간다 (parent_id 가 부모)', () async {
    final id = await h.engine.createTask(
      '하위',
      listId: SyncHarness.inboxId,
      parentId: 'p',
      sortOrder: 1,
      revertOnReject: true,
    );
    expect((await h.localTask(id!))!['parent_id'], 'p');
    await h.engine.flush(force: true);
    await h.engine.idle();
    await pumpEventQueue();
    expect(h.remote.serverTaskById(id)!['parent_id'], 'p');
    expect(notices, isEmpty);
  });

  test(
    '§8.1 §5.5 빈 하위 행을 서버가 DEPTH_EXCEEDED 로 거절하면 로컬 행이 지워지고 대기열이 비며 안내가 한 번 나간다',
    () async {
      h.remote.insertErrors.add(
        const RemoteException(status: 422, message: 'DEPTH_EXCEEDED'),
      );
      final id = await h.engine.createTask(
        '',
        listId: SyncHarness.inboxId,
        parentId: 'p',
        revertOnReject: true,
      );
      expect(await h.localTask(id!), isNotNull, reason: '로컬 먼저');
      await h.engine.flush(force: true);
      await h.engine.idle();
      await pumpEventQueue();
      expect(await h.localTask(id), isNull);
      expect(await h.store.queueEntries(), isEmpty);
      expect(notices.map((n) => (n.kind, n.code)), [
        (SyncNoticeKind.saveFailed, 'DEPTH_EXCEEDED'),
      ]);
      expect(
        serverRejectionText(notices.single.code!),
        depthRejectionText,
        reason: '안내 문구는 조상 4개일 때의 막힘 안내와 같은 글',
      );
      expect(h.remote.serverTaskById(id), isNull, reason: '서버에는 처음부터 없다');
    },
  );

  test(
    '§8.1 §5.5 글이 있는 하위 행을 서버가 DEPTH_EXCEEDED 로 거절하면 화면에 남기고(kept) 안내가 한 번 나간다',
    () async {
      h.remote.insertErrors.add(
        const RemoteException(status: 422, message: 'DEPTH_EXCEEDED'),
      );
      final id = await h.engine.createTask(
        '하위',
        listId: SyncHarness.inboxId,
        parentId: 'p',
        revertOnReject: true,
      );
      expect(await h.localTask(id!), isNotNull, reason: '로컬 먼저');
      await h.engine.flush(force: true);
      await h.engine.idle();
      await pumpEventQueue();
      expect((await h.localTask(id))?['title'], '하위');
      expect((await h.store.queueEntries()).single.status, queueKept);
      expect(notices.map((n) => (n.kind, n.code)), [
        (SyncNoticeKind.saveFailed, 'DEPTH_EXCEEDED'),
      ]);
      expect(
        serverRejectionText(notices.single.code!),
        depthRejectionText,
        reason: '안내 문구는 조상 4개일 때의 막힘 안내와 같은 글',
      );
      expect(h.remote.serverTaskById(id), isNull, reason: '서버에는 처음부터 없다');
    },
  );

  test('§8.1 일시 오류(네트워크)면 하위 행을 지우지 않고 보류로 남긴다', () async {
    h.remote.insertErrors.add(const RemoteException.network());
    final id = await h.engine.createTask(
      '하위',
      listId: SyncHarness.inboxId,
      parentId: 'p',
      revertOnReject: true,
    );
    await h.engine.flush(force: true);
    await h.engine.idle();
    await pumpEventQueue();
    expect(await h.localTask(id!), isNotNull);
    expect(notices, isEmpty);
  });
}
