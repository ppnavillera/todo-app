import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

/// 「내가 지운 할 일의 치던 글은 보관·안내하지 않는다」는 그 삭제가 살아 있는 동안만이다. 삭제가 취소됐으면 그 뒤에
/// 사라진 글은 다른 기기 때문이다 (00 §8.3).
void main() {
  const changed = SyncNoticeKind.changedElsewhere;

  /// 끊긴 채 지웠는데 그사이 남이 고쳐, 다시 연결되면 삭제가 취소된다.
  Future<ConflictBed> deleteCancelled() async {
    final bed = await ConflictBed.start();
    bed.h.remote.trashErrors.add(const RemoteException.network());
    await bed.h.engine.deleteTask('x');
    await bed.h.engine.idle();
    bed.other('tasks', 'x', {'title': '남의 제목'});
    await bed.online();
    expect((await bed.h.localTask('x'))!['deleted_at'], isNull);
    bed.notices.clear();
    return bed;
  }

  test('§8.3 삭제가 취소된 뒤 남이 항목을 지움: 치던 글을 보관·안내', () async {
    final bed = await deleteCancelled();
    bed.other('checklist_items', 'i0', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    await bed.h.engine.keepTypedItem('x', '두유 세 팩', itemId: 'i0');
    expect(await bed.held('title'), ['두유 세 팩']);
    expect(bed.kinds, [changed]);
    await bed.dispose();
  });

  test('§8.3 삭제가 취소된 뒤 남이 휴지통으로 보냄: 치던 글을 보관·안내', () async {
    final bed = await deleteCancelled();
    bed.other('tasks', 'x', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    bed.notices.clear();
    await bed.h.engine.keepTypedItem('x', '두유 세 팩', itemId: 'i0');
    expect(await bed.held('title'), ['두유 세 팩']);
    expect(bed.kinds, [changed]);
    await bed.dispose();
  });

  Future<ConflictBed> withChild() async {
    final bed = await ConflictBed.start(kind: 'text');
    bed.h.remote.addTask({
      ...serverTask(id: 'c', changedAt: ConflictBed.at, title: '하위'),
      'kind': 'checklist',
      'parent_id': 'x',
    });
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    return bed;
  }

  test('§5.11 §8.3 내가 지운 부모와 함께 휴지통이 된 하위의 글은 안내 없이 보관한다', () async {
    final bed = await withChild();
    await bed.h.engine.deleteTask('x');
    await bed.h.engine.idle();
    bed.other('tasks', 'c', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    bed.notices.clear();
    await bed.h.engine.keepTypedItem('c', '두유 세 팩');
    expect(await bed.held('title'), ['두유 세 팩']);
    expect(bed.notices, isEmpty);
    await bed.dispose();
  });

  test('§8.3 부모 삭제가 취소된 뒤 남이 하위를 휴지통으로 보냄: 보관·안내', () async {
    final bed = await withChild();
    bed.h.remote.trashErrors.add(const RemoteException.network());
    await bed.h.engine.deleteTask('x');
    await bed.h.engine.idle();
    bed.other('tasks', 'x', {'title': '남의 제목'});
    await bed.online();
    bed.other('tasks', 'c', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    bed.notices.clear();
    await bed.h.engine.keepTypedItem('c', '두유 세 팩');
    expect(await bed.held('title'), ['두유 세 팩']);
    expect(bed.kinds, [changed]);
    await bed.dispose();
  });
}
