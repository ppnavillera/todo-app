import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/conflict_steps.dart';

/// 6A D17 (Q212 ①)의 남은 경우. 남의 본문을 지우지 않는 시험은 `untouched_field_test.dart` 에 있다.
void main() {
  test('§5.4 본문 비우기가 반영되고 응답만 잃으면 안내 없이 끝나고 뒤의 삭제도 들어간다 (A120)', () async {
    final bed = await ConflictBed.start(kind: 'text');
    var lost = true;
    bed.h.remote.afterUpdate = (table, row) {
      if (lost && table == 'tasks' && row['content'] == '') {
        lost = false;
        throw const RemoteException.network('response lost');
      }
    };
    await bed.h.engine.switchToChecklist('x');
    await bed.h.engine.idle();
    await bed.h.engine.deleteTask('x');
    await bed.online();
    expect(lost, isFalse, reason: '전제: 비우기의 답을 잃었다');
    expect(bed.serverValue('tasks', 'x', 'content'), '');
    expect(bed.serverValue('tasks', 'x', 'deleted_at'), isNotNull);
    expect(bed.kinds, isEmpty);
    await bed.dispose();
  });

  test('§5.4 남의 본문을 남긴 뒤 일반 모드로 되돌려도 그 본문이 남는다 (D17)', () async {
    final bed = await ConflictBed.start(kind: 'text');
    bed.h.remote.updateErrors.add(const RemoteException.network());
    await bed.h.engine.switchToChecklist('x');
    await bed.h.engine.idle();
    bed.other('tasks', 'x', {'content': '남의 본문'});
    await bed.online();
    expect(bed.serverValue('tasks', 'x', 'content'), '남의 본문');
    await bed.h.engine.switchToText('x');
    await bed.online();
    expect(bed.serverValue('tasks', 'x', 'content'), contains('남의 본문'));
    await bed.dispose();
  });
}
