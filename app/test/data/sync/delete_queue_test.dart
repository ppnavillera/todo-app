import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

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
    expect([row['deleted_at'], row['parent_id'], row['title']], [
      null,
      null,
      '남은 손자',
    ]);
    await bed.dispose();
  });
}
