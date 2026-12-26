import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';

/// 끊긴 동안 고친 항목 이름을 보내기 전에 다른 기기가 그 항목을 지운 경우: 내 글은 지워진 행에 붙이지 않고
/// 보관·안내한다 (00 §8.3, 사전 검토 A2).
void main() {
  const changed = SyncNoticeKind.changedElsewhere;

  /// 항목 `i0` 의 수정이 서버에 닿지 않는 동안 [edit] 를 한다.
  Future<void> offlineItem(
    ConflictBed bed,
    Future<void> Function() edit,
  ) async {
    bed.h.remote.rejectUpdateFor['i0'] = const RemoteException.network();
    await edit();
    await bed.h.engine.idle();
  }

  Future<void> reconnect(ConflictBed bed) async {
    bed.h.remote.rejectUpdateFor.clear();
    await bed.online();
  }

  void otherDeletes(ConflictBed bed, String id) =>
      bed.other('checklist_items', id, {'deleted_at': bed.h.remote.nowText});

  Future<void> rename(ConflictBed bed, String title, {String seen = '항목 i0'}) =>
      bed.h.engine.renameChecklistItem('i0', title, seen: seen);

  Future<void> expectKept(ConflictBed bed, String title) async {
    expect(bed.serverValue('checklist_items', 'i0', 'title'), '항목 i0');
    expect(bed.serverValue('checklist_items', 'i0', 'deleted_at'), isNotNull);
    expect(await bed.held('title'), [title]);
    expect(bed.kinds, [changed]);
    expect(
      (await bed.h.store.queueEntries()).where((e) => e.isPending),
      isEmpty,
    );
  }

  test('§8.3 남이 그 항목을 지웠으면 내 이름은 보관·안내', () async {
    final bed = await ConflictBed.start();
    await offlineItem(bed, () => rename(bed, '두유 세 팩'));
    otherDeletes(bed, 'i0');
    await reconnect(bed);
    await expectKept(bed, '두유 세 팩');
    await bed.dispose();
  });

  test('§5.4 §8.3 남이 글 모드로 바꿨으면 내 이름은 보관·안내', () async {
    final bed = await ConflictBed.start();
    await offlineItem(bed, () => rename(bed, '두유 세 팩'));
    bed.other('tasks', 'x', {'kind': 'text', 'content': '우유\n항목 i0\n항목 i1'});
    otherDeletes(bed, 'i0');
    otherDeletes(bed, 'i1');
    await reconnect(bed);
    await expectKept(bed, '두유 세 팩');
    await bed.dispose();
  });

  test('§8.3 지운 것을 먼저 당겨온 뒤 보내도 보관·안내', () async {
    final bed = await ConflictBed.start();
    await offlineItem(bed, () => rename(bed, '두유 세 팩'));
    otherDeletes(bed, 'i0');
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    await reconnect(bed);
    await expectKept(bed, '두유 세 팩');
    await bed.dispose();
  });

  test('§8.3 두 번 고쳤으면 마지막 이름만 한 번 보관', () async {
    final bed = await ConflictBed.start();
    await offlineItem(bed, () async {
      await rename(bed, '두유');
      await rename(bed, '두유 세 팩', seen: '두유');
    });
    otherDeletes(bed, 'i0');
    await reconnect(bed);
    await expectKept(bed, '두유 세 팩');
    await bed.dispose();
  });

  test('§8.3 다시 켠 뒤 보내도 보관·안내', () async {
    final bed = await ConflictBed.start();
    await offlineItem(bed, () => rename(bed, '두유 세 팩'));
    otherDeletes(bed, 'i0');
    bed.restart();
    await reconnect(bed);
    await expectKept(bed, '두유 세 팩');
    await bed.dispose();
  });

  test('§8.3 내가 이름을 고치고 지운 항목은 남도 지웠어도 보관하지 않는다', () async {
    final bed = await ConflictBed.start();
    await offlineItem(bed, () async {
      await rename(bed, '두유 세 팩');
      await bed.h.engine.deleteChecklistItem('i0');
    });
    otherDeletes(bed, 'i0');
    await reconnect(bed);
    expect(await bed.held('title'), isEmpty);
    await bed.dispose();
  });

  test('§8.3 남이 같은 이름으로 고치고 지웠으면 보관할 글이 없다', () async {
    final bed = await ConflictBed.start();
    await offlineItem(bed, () => rename(bed, '두유 세 팩'));
    bed.other('checklist_items', 'i0', {
      'title': '두유 세 팩',
      'deleted_at': bed.h.remote.nowText,
    });
    await reconnect(bed);
    expect(await bed.held('title'), isEmpty);
    expect(bed.notices, isEmpty);
    await bed.dispose();
  });
}
