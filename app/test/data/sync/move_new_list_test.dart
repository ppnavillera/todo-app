@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

/// 6A 계약 A96: 이동 창의 「+ 목록 추가」(새 목록을 만들고 바로 옮김)와, 창을 연 사이 대상 목록이 없어진 것.
void main() {
  const rls = RemoteException(status: 403, code: '42501', message: 'rls');

  Future<ConflictBed> start() async {
    final bed = await ConflictBed.start(kind: 'text');
    bed.h.remote.addTask({
      ...serverTask(id: 'child', changedAt: ConflictBed.at, title: '하위'),
      'parent_id': 'x',
    });
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    return bed;
  }

  Object? listOfServer(ConflictBed bed, String id) =>
      bed.serverValue('tasks', id, 'list_id');

  test('§5.11.11 A96 끊긴 채 새 목록을 만들어 옮기면 목록 넣기가 이동보다 먼저 나간다', () async {
    final bed = await start();
    bed.h.remote.insertRowErrors.add(const RemoteException.network());
    final list = await bed.h.engine.createList('새 목록');
    await bed.h.engine.idle();
    expect(bed.h.remote.serverRow('lists', list), isNull, reason: '아직 끊겨 있다');
    expect(await bed.h.engine.moveTaskToList('x', list), MoveResult.moved);
    await bed.h.engine.idle();
    final queue = await bed.h.store.queueEntries();
    expect(queue.first.payload['table'], 'lists');
    await bed.online();
    expect(bed.h.remote.serverRow('lists', list), isNotNull);
    expect(listOfServer(bed, 'x'), list);
    expect(listOfServer(bed, 'child'), list);
    await bed.dispose();
  });

  test('§5.11.11 A96 새 목록이 한도로 거절되면 옮긴 할 일(과 하위)이 원래 목록에 남는다', () async {
    final bed = await start();
    final origin = listOfServer(bed, 'x')! as String;
    bed.h.remote.insertRowErrors.add(const RemoteException.network());
    final list = await bed.h.engine.createList('새 목록');
    await bed.h.engine.idle();
    bed.h.remote.insertRowErrors.add(const RemoteException.network());
    await bed.h.engine.moveTaskToList('x', list);
    await bed.h.engine.idle();
    expect(bed.h.remote.serverRow('lists', list), isNull, reason: '아직 끊겨 있다');
    bed.h.remote.insertRowErrors.add(
      const RemoteException(
        status: 400,
        code: 'P0001',
        message: 'LIMIT_EXCEEDED',
      ),
    );
    // 서버는 없는 목록으로의 이동을 RLS 로 거절한다.
    bed.h.remote.rejectUpdateFor['x'] = rls;
    bed.h.remote.rejectUpdateFor['child'] = rls;
    await bed.online();
    await bed.online();
    expect(bed.h.remote.serverRow('lists', list), isNull);
    expect(await bed.h.store.getRow('lists', list), isNull);
    for (final id in ['x', 'child']) {
      expect(listOfServer(bed, id), origin);
      expect((await bed.h.store.getRow('tasks', id))!['list_id'], origin);
    }
    expect([
      for (final e in await bed.h.store.queueEntries())
        if (e.isPending) e,
    ], isEmpty);
    expect(bed.notices, isNotEmpty);
    await bed.dispose();
  });

  for (final (name, change) in [
    ('지워졌다', null),
    ('보관됐다', {'is_closed': true}),
  ]) {
    test('§5.11.11 A96 대상 목록이 그사이 $name: targetGone 이고 옮기지 않는다', () async {
      final bed = await start();
      final list = await bed.h.engine.createList('대상');
      await bed.h.engine.idle();
      if (change == null) {
        await bed.h.store.deleteRow('lists', list);
      } else {
        await bed.h.engine.updateRow('lists', list, change);
      }
      expect(
        await bed.h.engine.moveTaskToList('x', list),
        MoveResult.targetGone,
      );
      expect((await bed.h.store.getRow('tasks', 'x'))!['list_id'], isNot(list));
      await bed.dispose();
    });
  }
}
