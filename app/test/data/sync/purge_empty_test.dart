@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// §5.2 빈 할 일 정리의 엔진 쪽 (ITEM-142 는 4B-2 에서 판정, A14 는 단위만): R6 `purge_tasks` 를 `p_empty_task_only: true` 로 부른다.
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.addTask(
      serverTask(
        id: 'x',
        changedAt: '2026-11-10T09:00:01.000000+00:00',
        title: '',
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

  test(
    '§5.2 R6 호출 인자: p_task_ids = [그 할 일], p_empty_task_only = true, 나머지는 끔',
    () async {
      await h.engine.purgeEmptyTask('x');
      await h.engine.idle();
      final call = h.remote.rpcCalls.single;
      expect(call.name, 'purge_tasks');
      expect(call.args['p_task_ids'], ['x']);
      expect(call.args['p_empty_task_only'], true);
      expect(call.args['p_empty_trash'], false);
      expect(call.args['p_skip_trash'], false);
    },
  );

  test(
    '§5.2 로컬 행은 서버 응답을 기다리지 않고 바로 지워지고, 휴지통(trash_tasks)을 거치지 않는다',
    () async {
      h.remote.rpcGate = null;
      await h.engine.purgeEmptyTask('x');
      expect(await h.localTask('x'), isNull, reason: '로컬 먼저');
      await h.engine.idle();
      expect(h.remote.callLog.where((c) => c.startsWith('trash')), isEmpty);
      expect(await entries(), isEmpty);
      expect(notices, isEmpty);
    },
  );

  test('§5.2 서버가 거절하면(영구 오류) 로컬 행을 서버 행으로 되살리고 대기열을 비우며 안내를 낸다', () async {
    h.remote.rpcErrors.add(
      const RemoteException(status: 400, message: 'VALIDATION'),
    );
    await h.engine.purgeEmptyTask('x');
    await h.engine.idle();
    await pumpEventQueue();
    expect(await h.localTask('x'), isNotNull);
    expect(await entries(), isEmpty);
    expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
  });

  test('§5.2 서버에 이미 없으면(NOT_FOUND) 끝난 것으로 보고 안내 없이 항목을 지운다', () async {
    h.remote.rpcErrors.add(
      const RemoteException(status: 404, message: 'NOT_FOUND'),
    );
    await h.engine.purgeEmptyTask('x');
    await h.engine.idle();
    await pumpEventQueue();
    expect(await h.localTask('x'), isNull);
    expect(await entries(), isEmpty);
    expect(notices, isEmpty);
  });

  test('§5.2 일시 오류(네트워크)면 항목이 남아 재시도로 나가고 그동안 로컬 행은 없다', () async {
    h.remote.rpcErrors.add(const RemoteException.network());
    await h.engine.purgeEmptyTask('x');
    await h.engine.idle();
    expect(await h.localTask('x'), isNull);
    expect((await entries()).single.isPending, isTrue);
  });

  test(
    '§5.2 앞에 보류 중인 같은 행의 수정이 있으면 수정이 먼저 나가고, 그 결과가 지운 로컬 행을 되살리지 않는다',
    () async {
      h.remote.rpcHandlers['purge_tasks'] = (args) {
      h.remote.tables['tasks']!.removeWhere((row) => (args['p_task_ids']! as List).contains(row['id']));
      // 서버는 영구 삭제 때 묘비(deletions)를 남긴다 (00 §2): 다음 당겨오기가 로컬 행을 지운다.
      h.remote.addDeletion(
        serverDeletion(id: 'del-x', changedAt: h.remote.nowText, tableName: 'tasks', rowId: 'x'),
      );
      return null;
    };
    await h.engine.updateTask('x', {'title': '쳤다'}, autosave: true);
      await h.engine.updateTask('x', {'title': ''}, autosave: true);
      await h.engine.purgeEmptyTask('x');
      await h.engine.idle();
      await pumpEventQueue();
      expect(
        h.remote.callLog
            .where((c) => c.startsWith('update') || c.startsWith('rpc'))
            .last,
        'rpc:purge_tasks',
      );
      expect(await h.localTask('x'), isNull);
    },
  );

  test('§5.2 없는 행은 아무것도 보내지 않는다', () async {
    await h.engine.purgeEmptyTask('없음');
    await h.engine.idle();
    expect(h.remote.rpcCalls, isEmpty);
  });
}
