import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

/// 00 §8.3, 6A D3·D8: R4 하나에 여럿을 실었을 때의 충돌.
Future<ConflictBed> threeTasks({Map<String, String> parents = const {}}) async {
  final bed = await ConflictBed.start(kind: 'text');
  for (final id in ['a', 'b', 'c']) {
    bed.h.remote.addTask({
      ...serverTask(id: id, changedAt: ConflictBed.at, title: id),
      'parent_id': parents[id],
    });
  }
  await bed.h.engine.pull();
  await bed.h.engine.idle();
  return bed;
}

Future<void> delete(ConflictBed bed, List<String> ids) async {
  final plan = (await bed.h.engine.planDelete(ids))!;
  await bed.h.engine.confirmDelete(plan);
  await bed.h.engine.idle();
}

/// 서버에서 영구 삭제하고 삭제 기록을 남긴다 (T9).
void purge(ConflictBed bed, String id) {
  bed.h.remote.tables['tasks']!.removeWhere((t) => t['id'] == id);
  bed.h.remote.addDeletion({
    ...serverDeletion(
      id: 'del-$id',
      changedAt: bed.h.remote.nowText,
      tableName: 'tasks',
      rowId: id,
    ),
  });
}

Future<bool> localTrashed(ConflictBed bed, String id) async =>
    (await bed.h.localTask(id))!['deleted_at'] != null;

bool serverTrashed(ConflictBed bed, String id) =>
    bed.serverValue('tasks', id, 'deleted_at') != null;

void main() {
  test('§8.3 셋을 지웠는데 하나를 남이 고쳤으면 그것만 남는다 (A22)', () async {
    final bed = await threeTasks();
    bed.other('tasks', 'b', {'title': '남의 제목'});
    await delete(bed, ['a', 'b', 'c']);
    expect(
      [
        for (final id in ['a', 'b', 'c']) serverTrashed(bed, id),
      ],
      [true, false, true],
    );
    expect(await localTrashed(bed, 'b'), isFalse);
    expect((await bed.h.localTask('b'))!['title'], '남의 제목');
    expect(await localTrashed(bed, 'a'), isTrue);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    expect(await bed.h.store.queueEntries(), isEmpty);
    await bed.dispose();
  });

  test('§8.3 자손만 남이 고쳤으면 그 트리는 남고 다른 것은 지운다 (A99)', () async {
    final bed = await threeTasks(parents: {'b': 'a'});
    bed.other('tasks', 'b', {'title': '남의 하위 제목'});
    await delete(bed, ['a', 'c']);
    expect(
      [
        for (final id in ['a', 'b', 'c']) serverTrashed(bed, id),
      ],
      [false, false, true],
    );
    expect(await localTrashed(bed, 'a'), isFalse);
    expect(await localTrashed(bed, 'b'), isFalse);
    expect((await bed.h.localTask('b'))!['title'], '남의 하위 제목');
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§8.3 다시 보낸 것이 또 충돌하면 남은 모두를 되돌린다 (A100)', () async {
    final bed = await threeTasks();
    bed.other('tasks', 'a', {'title': '남1'});
    var calls = 0;
    bed.h.remote.onTrash = () {
      if (++calls == 2) {
        bed.other('tasks', 'b', {'title': '남2'});
      }
    };
    await delete(bed, ['a', 'b', 'c']);
    for (final id in ['a', 'b', 'c']) {
      expect(serverTrashed(bed, id), isFalse, reason: id);
      expect(await localTrashed(bed, id), isFalse, reason: id);
    }
    expect((await bed.h.localTask('b'))!['title'], '남2');
    expect(bed.kinds, contains(SyncNoticeKind.changedElsewhere));
    expect(await bed.h.store.queueEntries(), isEmpty);
    await bed.dispose();
  });

  test('§8.3 하나가 영구 삭제됐으면 그것만 사라지고 나머지는 휴지통에 간다 (A101)', () async {
    final bed = await threeTasks();
    purge(bed, 'b');
    await delete(bed, ['a', 'b', 'c']);
    expect(serverTrashed(bed, 'a'), isTrue);
    expect(serverTrashed(bed, 'c'), isTrue);
    expect(await bed.h.localTask('b'), isNull);
    expect(bed.kinds, isEmpty);
    expect(await bed.h.store.queueEntries(), isEmpty);
    await bed.dispose();
  });

  test('§8.3 R4 의 응답을 잃으면 다시 보내 한 번만 반영되고 안내가 없다 (A23)', () async {
    final bed = await threeTasks(parents: {'b': 'a'});
    bed.h.remote.loseTrashResponse = true;
    await delete(bed, ['a', 'c']);
    await bed.online();
    for (final id in ['a', 'b', 'c']) {
      expect(serverTrashed(bed, id), isTrue, reason: id);
      expect(await localTrashed(bed, id), isTrue, reason: id);
    }
    expect(bed.kinds, isEmpty);
    expect(await bed.h.store.queueEntries(), isEmpty);
    await bed.dispose();
  });

  test('§8.3 R4 가 거절되면 행이 돌아오고 안내가 뜨며 대기열이 막히지 않는다 (A23)', () async {
    final bed = await threeTasks();
    bed.h.remote.trashErrors.addAll(
      List.filled(2, const RemoteException(status: 400, message: 'VALIDATION')),
    );
    await delete(bed, ['a', 'b']);
    await bed.h.engine.updateTask('c', {'title': '뒤의 쓰기'});
    await bed.h.engine.idle();
    expect(await localTrashed(bed, 'a'), isFalse);
    expect(await localTrashed(bed, 'b'), isFalse);
    expect(bed.kinds, contains(SyncNoticeKind.saveFailed));
    expect(bed.serverValue('tasks', 'c', 'title'), '뒤의 쓰기');
    await bed.dispose();
  });

  for (final restart in [false, true]) {
    test('§8.3 오프라인에서 제목을 고치고 지운 것을 남도 제목을 고쳤으면 남고 진 제목은 한 번 보관한다 '
        '(A98, 다시 ${restart ? '켬' : '안 켬'})', () async {
      final bed = await threeTasks();
      bed.h.remote.updateErrors.add(const RemoteException.network());
      await bed.h.engine.updateTask('a', {'title': '내 제목'});
      await delete(bed, ['a']);
      bed.other('tasks', 'a', {'title': '남의 제목'});
      if (restart) {
        bed.restart();
      }
      await bed.online();
      expect(serverTrashed(bed, 'a'), isFalse);
      expect(await localTrashed(bed, 'a'), isFalse);
      expect(bed.serverValue('tasks', 'a', 'title'), '남의 제목');
      expect(await bed.held('title'), ['내 제목']);
      expect(bed.kinds, contains(SyncNoticeKind.changedElsewhere));
      expect(
        (await bed.h.store.queueEntries()).where((e) => e.status != queueHeld),
        isEmpty,
      );
      await bed.dispose();
    });
  }
}
