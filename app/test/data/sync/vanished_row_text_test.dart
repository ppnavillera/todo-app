import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

/// 화면에서 친 글을 저장할 행이 이미 없으면 버리지 않고 보관·안내한다. 영구 삭제된 것은 되살리지 않는다
/// (00 §8.3, 사전 검토 A7).
void main() {
  const changed = SyncNoticeKind.changedElsewhere;

  /// 다른 곳에서 할 일 `x` 를 영구 삭제했고 그것을 당겨왔다.
  Future<ConflictBed> purged() async {
    final bed = await ConflictBed.start(kind: 'text');
    bed.h.remote.tables['tasks']!.removeWhere((r) => r['id'] == 'x');
    bed.h.clock.advance(const Duration(seconds: 1));
    bed.h.remote.addDeletion(
      serverDeletion(
        id: 'd1',
        changedAt: bed.h.remote.nowText,
        tableName: 'tasks',
        rowId: 'x',
      ),
    );
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    expect(await bed.h.localTask('x'), isNull);
    return bed;
  }

  Future<void> save(ConflictBed bed, Map<String, Object?> changes) =>
      bed.h.engine.updateTask(
        'x',
        changes,
        autosave: true,
        seen: {'title': '장보기', 'content': '우유'},
      );

  test('§8.3 영구 삭제된 할 일에 치던 본문: 보관·안내, 되살리지 않는다', () async {
    final bed = await purged();
    await save(bed, {'content': '내가 치던 긴 글'});
    await bed.online();
    expect(await bed.held('content'), ['내가 치던 긴 글']);
    expect(bed.kinds, [changed]);
    expect(bed.h.remote.serverTaskById('x'), isNull);
    expect(await bed.h.localTask('x'), isNull);
    expect(
      (await bed.h.store.queueEntries()).where((e) => e.isPending),
      isEmpty,
    );
    await bed.dispose();
  });

  test('§8.3 제목도 같고, 같은 글을 다시 저장해도 안내는 한 번', () async {
    final bed = await purged();
    await save(bed, {'title': '내 제목'});
    await save(bed, {'title': '내 제목'});
    expect(await bed.held('title'), ['내 제목']);
    expect(bed.kinds, [changed]);
    await bed.dispose();
  });

  test('§8.3 지워진 체크 항목의 이름 저장: 지워진 행에 쓰지 않고 보관·안내', () async {
    final bed = await ConflictBed.start();
    bed.other('checklist_items', 'i0', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    await bed.h.engine.renameChecklistItem('i0', '두유 세 팩', seen: '항목 i0');
    await bed.online();
    expect(bed.serverValue('checklist_items', 'i0', 'title'), '항목 i0');
    expect(await bed.held('title'), ['두유 세 팩']);
    expect(bed.kinds, [changed]);
    await bed.dispose();
  });

  test('§5.11.8 §8.3 내가 영구 삭제한 저장 전 할 일의 글은 보관·안내하지 않는다', () async {
    final bed = await ConflictBed.start(kind: 'text');
    // 한도로 거절된 새 할 일은 화면에만 남는다(저장된 적 없음). 지우면 휴지통 없이 바로 없어진다.
    const limit = RemoteException(status: 422, message: 'LIMIT_EXCEEDED');
    bed.h.remote.insertErrors.addAll([limit, limit]);
    final id = (await bed.h.engine.createTask('새 일'))!;
    await bed.h.engine.flush(force: true);
    await bed.h.engine.idle();
    expect(await bed.h.engine.permanentDeleteOf(id), isNotNull);
    bed.notices.clear();
    await bed.h.engine.deleteTask(id);
    expect(await bed.h.localTask(id), isNull);
    await bed.h.engine.updateTask(
      id,
      {'content': '지우기 직전의 글'},
      autosave: true,
      seen: {'content': ''},
    );
    expect(await bed.held('content'), isEmpty);
    expect(bed.notices, isEmpty);
    await bed.dispose();
  });
}
