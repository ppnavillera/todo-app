import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';

/// 6B D18·결B14·Q211 (6A-1 ⚠19): 글이 아닌 필드도 쌓인 수정 전체로 판정한다.
void main() {
  for (final (field, first, second, theirs) in [
    ('tags', ['a'], ['a', 'b'], ['z']),
    ('priority', 1, 3, 5),
    ('list_id', 'l1', 'l2', 'l3'),
  ]) {
    test('§8.3 $field 를 두 번 고친 사이 남이 바꾼 값이 남는다', () async {
      final bed = await ConflictBed.start(kind: 'text');
      bed.h.remote.updateErrors.add(const RemoteException.network());
      await bed.h.engine.updateTask('x', {field: first});
      await bed.h.engine.updateTask('x', {field: second});
      await bed.h.engine.idle();
      bed.other('tasks', 'x', {field: theirs});
      await bed.online();
      expect(bed.serverValue('tasks', 'x', field), theirs);
      expect((await bed.h.localTask('x'))![field], theirs);
      expect(bed.kinds, contains(SyncNoticeKind.changedElsewhere));
      await bed.dispose();
    });

    test('§8.3 $field 를 앞에서 안 고치고 뒤 수정에서만 고쳐도 남의 값이 남는다', () async {
      final bed = await ConflictBed.start(kind: 'text');
      bed.h.remote.updateErrors.add(const RemoteException.network());
      await bed.h.engine.updateTask('x', {'title': '새 제목'});
      await bed.h.engine.updateTask('x', {field: second});
      await bed.h.engine.idle();
      bed.other('tasks', 'x', {field: theirs});
      await bed.online();
      expect(bed.serverValue('tasks', 'x', field), theirs);
      expect(bed.serverValue('tasks', 'x', 'title'), '새 제목');
      expect(bed.kinds, contains(SyncNoticeKind.changedElsewhere));
      await bed.dispose();
    });

    test('§8.3 $field 를 두 번 고치고 남이 다른 것만 바꿨으면 내 값이 안내 없이 들어간다', () async {
      final bed = await ConflictBed.start(kind: 'text');
      bed.h.remote.updateErrors.add(const RemoteException.network());
      await bed.h.engine.updateTask('x', {field: first});
      await bed.h.engine.updateTask('x', {field: second});
      await bed.h.engine.idle();
      bed.other('tasks', 'x', {'title': '남의 제목'});
      await bed.online();
      expect(bed.serverValue('tasks', 'x', field), second);
      expect(bed.serverValue('tasks', 'x', 'title'), '남의 제목');
      expect(bed.kinds, isEmpty);
      await bed.dispose();
    });
  }
}
