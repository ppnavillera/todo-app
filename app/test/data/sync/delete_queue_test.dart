import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';
import 'package:todo_app/data/sync/typed_journal.dart';

import '../../support/conflict_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/memory_local_store.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// `x` 밑에 하위 `c`, 그 밑에 손자 `g` 를 서버에 두고 당겨온다.
Future<ConflictBed> withChildren() async {
  final bed = await ConflictBed.start(kind: 'text');
  for (final (id, parent) in [('c', 'x'), ('g', 'c')]) {
    bed.h.remote.addTask({
      ...serverTask(id: id, changedAt: ConflictBed.at, title: id),
      'parent_id': parent,
    });
  }
  await bed.h.engine.pull();
  await bed.h.engine.idle();
  return bed;
}

/// 대기열의 휴지통 보내기에 든 할 일 ID.
Future<Set<Object?>> sentIds(ConflictBed bed) async => {
  for (final e in await bed.h.store.queueEntries())
    if (e.kind == queueTrashTasks) ...(e.payload['task_ids']! as List),
};

/// 페이지가 죽어 로컬 쓰기가 끝나지 않는 것을 흉내 낸다.
class _DyingStore extends MemoryLocalStore {
  bool dead = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => dead
      ? Future<T>.error(StateError('page gone'))
      : super.transaction(action);
}

void main() {
  test('§5.11.7 하위가 있는 부모를 지우면 자손도 R4 에 함께 간다', () async {
    final bed = await withChildren();
    bed.h.remote.trashErrors.add(const RemoteException.network());
    await bed.h.engine.deleteTask('x');
    await bed.h.engine.idle();
    expect((await bed.h.localTask('g'))!['deleted_at'], isNotNull);
    expect(await sentIds(bed), {'x', 'c', 'g'});
    await bed.dispose();
  });

  test('§8.3 Q221 남이 복원한 뒤 남이 영구 삭제하면 친 글이 보관·안내된다', () async {
    final bed = await ConflictBed.start(kind: 'text');
    await bed.h.engine.deleteTask('x');
    await bed.h.engine.idle();
    bed.other('tasks', 'x', {'deleted_at': null});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    expect((await bed.h.localTask('x'))!['deleted_at'], isNull);
    bed.other('tasks', 'x', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    bed.notices.clear();
    await bed.h.engine.keepTypedItem('x', '복원 뒤에 친 글');
    await Future<void>.delayed(Duration.zero);
    expect(await bed.held('title'), ['복원 뒤에 친 글']);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§8.3 서버에 없는 손자는 조부모를 지워도 남는다 (3C X9)', () async {
    final bed = await withChildren();
    bed.h.remote.insertErrors.add(
      const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
    );
    final kept = (await bed.h.engine.createTask('남은 손자', parentId: 'c'))!;
    await bed.h.engine.idle();
    await bed.h.engine.deleteTask('x');
    await bed.h.engine.idle();
    final row = (await bed.h.localTask(kept))!;
    expect(
      [row['deleted_at'], row['parent_id'], row['title']],
      [null, null, '남은 손자'],
    );
    await bed.dispose();
  });

  test('§5.11.7 준비만 하면 로컬 행과 대기열이 그대로고 ↶ 로 버리면 서버 불변 (A10·A11)', () async {
    final bed = await withChildren();
    final before = await bed.h.localTask('x');
    final plan = (await bed.h.engine.planDelete(['x']))!;
    expect(plan.rowIds, {'x', 'c', 'g'});
    expect(await bed.h.localTask('x'), before);
    expect(await bed.h.store.queueEntries(), isEmpty);
    bed.h.engine.discardDelete(plan);
    await bed.h.engine.confirmDelete(plan);
    await bed.h.engine.confirmHeldDeletes();
    expect(await bed.h.store.queueEntries(), isEmpty);
    expect(bed.h.remote.trashCalls, 0);
    await bed.dispose();
  });

  test('00 §8.5 ↶ 한 뒤 친 글은 남이 영구 삭제해도 보관된다 (⚠7)', () async {
    final bed = await ConflictBed.start(kind: 'text');
    final plan = (await bed.h.engine.planDelete(['x']))!;
    bed.h.engine.discardDelete(plan);
    bed.other('tasks', 'x', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    bed.notices.clear();
    await bed.h.engine.keepTypedItem('x', '되돌린 뒤에 친 글');
    await Future<void>.delayed(Duration.zero);
    expect(await bed.held('title'), ['되돌린 뒤에 친 글']);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  for (final sentBeforePlan in [true, false]) {
    test('§8.3 대기 중 내 저장이 성공해도 삭제가 취소되지 않는다 '
        '(저장이 ${sentBeforePlan ? '준비 전에 대기' : '준비 뒤'}, ⚠6)', () async {
      final bed = await ConflictBed.start(kind: 'text');
      if (sentBeforePlan) {
        bed.h.remote.updateErrors.add(const RemoteException.network());
        await bed.h.engine.updateTask('x', {'title': '내 제목'});
        await bed.h.engine.idle();
      }
      final plan = (await bed.h.engine.planDelete(['x']))!;
      if (!sentBeforePlan) {
        await bed.h.engine.updateTask('x', {'title': '내 제목'});
        await bed.h.engine.idle();
      } else {
        await bed.online();
      }
      expect(bed.serverValue('tasks', 'x', 'title'), '내 제목');
      await bed.h.engine.confirmDelete(plan);
      await bed.h.engine.idle();
      expect(bed.serverValue('tasks', 'x', 'deleted_at'), isNotNull);
      expect(bed.kinds, isEmpty);
      await bed.dispose();
    });
  }

  test('§8.3 대기 중 당겨온 남의 본문이 있으면 삭제하지 않고 안내한다 (⚠8)', () async {
    final bed = await ConflictBed.start(kind: 'text');
    final plan = (await bed.h.engine.planDelete(['x']))!;
    bed.other('tasks', 'x', {'content': '남의 본문'});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    await bed.h.engine.confirmDelete(plan);
    await bed.h.engine.idle();
    expect(bed.serverValue('tasks', 'x', 'deleted_at'), isNull);
    expect((await bed.h.localTask('x'))!['deleted_at'], isNull);
    expect((await bed.h.localTask('x'))!['content'], '남의 본문');
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('00 §8.5 세션이 끝날 때 모든 묶음이 대기열에 들어가고 두 번 불러도 한 번이다 (⚠12)', () async {
    final bed = await withChildren();
    bed.h.remote.addTask(
      serverTask(id: 'y', changedAt: ConflictBed.at, title: 'y'),
    );
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    bed.h.remote.trashErrors.add(const RemoteException.network());
    final first = (await bed.h.engine.planDelete(['x']))!;
    await bed.h.engine.planDelete(['y']);
    await Future.wait([
      bed.h.engine.confirmDelete(first),
      bed.h.engine.confirmHeldDeletes(),
      bed.h.engine.confirmHeldDeletes(),
    ]);
    await bed.h.engine.idle();
    final entries = [
      for (final e in await bed.h.store.queueEntries())
        if (e.kind == queueTrashTasks) e.payload['task_ids'],
    ];
    expect(entries, [
      ['x', 'c', 'g'],
      ['y'],
    ]);
    await bed.dispose();
  });

  test('§5.2 저장 전 글(draft 줄)은 삭제를 확정해도 남는다', () async {
    final bed = await ConflictBed.start(kind: 'checklist');
    await bed.h.store.applyDrafts(
      put: {
        'add:x': {'text': '치던 항목'},
      },
    );
    await bed.h.engine.deleteTask('x');
    await bed.h.engine.idle();
    expect((await bed.h.store.drafts())['add:x'], {'text': '치던 항목'});
    bed.other('tasks', 'x', {'deleted_at': null});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    expect((await bed.h.store.drafts())['add:x'], {'text': '치던 항목'});
    await bed.dispose();
  });

  test('§8.3 Q222 늦은 응답 사이 못 본 남의 글이 있는 할 일을 지우면 지우고 한 번 알린다', () async {
    final bed = await ConflictBed.start(kind: 'text');
    bed.h.remote.applyThenHangUpdates = 1;
    await bed.h.engine.updateTask('x', {'title': '내 제목'});
    await pumpEventQueue(times: 50);
    bed.other('tasks', 'x', {'content': '남의 본문'});
    await bed.h.engine.pull();
    final plan = (await bed.h.engine.planDelete(['x']))!;
    await bed.h.engine.confirmDelete(plan);
    for (final hung in bed.h.remote.hung) {
      hung.complete();
    }
    await bed.online();
    expect(bed.serverValue('tasks', 'x', 'deleted_at'), isNotNull);
    expect(bed.serverValue('tasks', 'x', 'content'), '남의 본문');
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test(
    '§5.11.7 웹 탭이 대기열 쓰기 전에 닫혀도 다음 실행이 같은 version 으로 넣는다 (A16, ⚠13)',
    () async {
      final disk = JournalDisk();
      final page = disk.open();
      final store = _DyingStore();
      final bed = SyncHarness.create(store: store, deleteStorage: page);
      await bed.seedInbox();
      bed.remote.addTask(
        serverTask(id: 'x', changedAt: ConflictBed.at, title: '장보기'),
      );
      await bed.engine.pull();
      await bed.engine.idle();
      final plan = (await bed.engine.planDelete(['x']))!;
      // 동기 기록만 남고 페이지가 죽었다: 확정의 로컬 쓰기는 끝나지 않는다.
      store.dead = true;
      await expectLater(bed.engine.confirmDelete(plan), throwsStateError);
      store.dead = false;
      disk.kill(page);
      expect(disk.data.keys, hasLength(1));
      // 로그아웃의 치던 글 지우기는 이 줄을 건드리지 않는다.
      TypedJournal(
        storage: disk.open(),
        userId: 'user-a',
        enabled: () => true,
      ).eraseForLogout();
      expect(
        disk.data.keys.where((k) => k.startsWith('todo.delete')),
        hasLength(1),
      );
      bed.engine.dispose();
      final row = bed.remote.serverRow('tasks', 'x')!;
      row
        ..['title'] = '그 뒤 남이 고침'
        ..['version'] = 2;
      final next = SyncHarness.create(
        store: store,
        remote: bed.remote,
        clock: bed.clock,
        deleteStorage: disk.open(),
      );
      await next.engine.replayDeletes();
      await next.engine.idle();
      expect(next.remote.trashedVersions, [
        {'x': 1},
      ]);
      expect(next.remote.serverRow('tasks', 'x')!['deleted_at'], isNull);
      expect(disk.data.keys.where((k) => k.startsWith('todo.delete')), isEmpty);
      await next.dispose();
    },
  );

  test('§5.11.7 확정이 끝나면 동기 기록을 지우고, 산 페이지의 기록은 건드리지 않는다', () async {
    final disk = JournalDisk();
    final mine = disk.open();
    final other = disk.open();
    other.write('todo.delete.v1|user-a|${other.pageId}|0', '{}');
    final bed = await ConflictBed.start(kind: 'text');
    bed.h.engine.dispose();
    bed.h = SyncHarness.create(
      store: bed.h.store,
      remote: bed.h.remote,
      clock: bed.h.clock,
      deleteStorage: mine,
    );
    await bed.h.engine.deleteTask('x');
    await bed.h.engine.replayDeletes();
    await bed.h.engine.idle();
    expect(disk.data.keys, ['todo.delete.v1|user-a|${other.pageId}|0']);
    await bed.dispose();
  });

  test('§8.3 서버에 없는 할 일은 대기 중에 다시 보내기가 성공하면 휴지통으로 간다 (A102)', () async {
    final bed = await ConflictBed.start(kind: 'text');
    bed.h.remote.insertErrors.add(
      const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
    );
    final id = (await bed.h.engine.createTask('남은 것'))!;
    await bed.h.engine.idle();
    await bed.h.engine.updateTask(id, {'title': '고친 남은 것'});
    final plan = (await bed.h.engine.planDelete([id]))!;
    await bed.h.engine.resendKept([id]);
    await bed.online();
    expect(bed.h.remote.serverTaskById(id), isNotNull);
    await bed.h.engine.confirmDelete(plan);
    await bed.h.engine.idle();
    expect(bed.serverValue('tasks', id, 'deleted_at'), isNotNull);
    await bed.dispose();
  });

  test('§5.11.7 「안내 끔」 삭제는 대기 없이 자손까지 R6(휴지통 건너뛰기)를 부른다 (A26)', () async {
    final bed = await withChildren();
    bed.h.remote.installPurgeTasks();
    final calls = <Map<String, Object?>>[];
    final handler = bed.h.remote.rpcHandlers['purge_tasks']!;
    bed.h.remote.rpcHandlers['purge_tasks'] = (args) {
      calls.add(Map<String, Object?>.from(args));
      return handler(args);
    };
    await bed.h.engine.deleteWithoutUndo(['x']);
    await bed.h.engine.idle();
    expect(calls.single['p_skip_trash'], true);
    expect(calls.single['p_task_ids'], ['x', 'c', 'g']);
    expect(await bed.h.localTask('g'), isNull);
    expect(bed.h.remote.serverTaskById('x'), isNull);
    await bed.dispose();
  });

  test('00 §8.3 대기 중에 내가 완료해도 삭제가 반영된다 (A51)', () async {
    final bed = await ConflictBed.start(kind: 'text');
    final plan = (await bed.h.engine.planDelete(['x']))!;
    await bed.h.engine.completeTask('x');
    await bed.h.engine.idle();
    await bed.h.engine.confirmDelete(plan);
    await bed.h.engine.idle();
    expect(bed.serverValue('tasks', 'x', 'deleted_at'), isNotNull);
    expect(bed.kinds, isEmpty);
    await bed.dispose();
  });

  test('§8.3 대기 중인 부모의 하위를 함께 닫은 완료 뒤에도 삭제가 반영된다 (A51)', () async {
    final bed = await withChildren();
    final plan = (await bed.h.engine.planDelete(['c']))!;
    await bed.h.engine.completeTask('x');
    await bed.h.engine.idle();
    await bed.h.engine.confirmDelete(plan);
    await bed.h.engine.idle();
    expect(bed.serverValue('tasks', 'c', 'deleted_at'), isNotNull);
    expect(bed.serverValue('tasks', 'g', 'deleted_at'), isNotNull);
    expect(bed.kinds, isEmpty);
    await bed.dispose();
  });
}
