@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/memory_local_store.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 확정의 로컬 쓰기가 [failures] 번 실패하는 저장소.
class _FailingStore extends MemoryLocalStore {
  int failures = 0;

  @override
  Future<T> transaction<T>(Future<T> Function() action) {
    if (failures > 0) {
      failures--;
      return Future<T>.error(StateError('disk'));
    }
    return super.transaction(action);
  }
}

/// 00 §8.5 「다시 넣기」(6A): 부모 `c` 의 삭제는 대기열에, 그 뒤에 생긴 하위 `g` 의 삭제는 삭제 기록으로만 남은 채
/// 페이지가 죽었다. 다음 실행의 `replayDeletes` 가 둘을 함께 판정한다.
void main() {
  for (final theirs in [true, false]) {
    test(
      '§8.5 다시 넣기: 남이 하위를 ${theirs ? '고쳤으면 둘 다 남고 알린다' : '안 고쳤으면 둘 다 안내 없이 휴지통으로 간다'}',
      () async {
        final disk = JournalDisk();
        final page = disk.open();
        final store = _FailingStore();
        final h = SyncHarness.create(store: store, deleteStorage: page);
        await h.seedInbox();
        for (final (id, parent) in [('p', null), ('c', 'p')]) {
          h.remote.addTask({
            ...serverTask(id: id, changedAt: ConflictBed.at, title: id),
            'parent_id': parent,
          });
        }
        await h.engine.pull();
        await h.engine.idle();
        h.remote.trashErrors.add(const RemoteException.network());
        await h.engine.confirmDelete((await h.engine.planDelete(['c']))!);
        await h.engine.idle();
        h.remote.addTask({
          ...serverTask(id: 'g', changedAt: ConflictBed.at, title: 'g'),
          'parent_id': 'c',
        });
        h.remote.trashErrors.add(const RemoteException.network());
        await h.engine.pull();
        await h.engine.idle();
        final plan = (await h.engine.planDelete(['g']))!;
        store.failures = 1;
        await expectLater(h.engine.confirmDelete(plan), throwsStateError);
        h.engine.dispose();
        disk.kill(page);
        if (theirs) {
          h.remote.serverRow('tasks', 'g')!
            ..['title'] = '남g'
            ..['version'] = 2;
        }
        h.remote.trashErrors.clear();

        final next = SyncHarness.create(
          store: store,
          remote: h.remote,
          clock: h.clock,
          deleteStorage: disk.open(),
        );
        final notices = <SyncNotice>[];
        next.engine.notices.listen(notices.add);
        await next.engine.replayDeletes();
        await next.engine.idle();
        for (var i = 0; i < 3; i++) {
          next.clock.advance(const Duration(minutes: 5));
          await next.engine.flush(force: true);
          await next.engine.idle();
          await next.engine.pull();
          await next.engine.idle();
        }
        await pumpEventQueue();

        for (final id in ['c', 'g']) {
          final server = next.remote.serverTaskById(id)!;
          expect(server['deleted_at'], theirs ? isNull : isNotNull, reason: id);
          final local = (await store.getRow('tasks', id))!;
          expect(local['deleted_at'], theirs ? isNull : isNotNull, reason: id);
        }
        expect(next.remote.serverTaskById('p')!['deleted_at'], isNull);
        expect(next.remote.serverTaskById('g')!['title'], theirs ? '남g' : 'g');
        // 남의 수정이 있으면 지우지 못한 행마다 알린다.
        expect(
          {for (final n in notices) '${n.kind.name}:${n.rowId}'},
          theirs
              ? {'changedElsewhere:c', 'changedElsewhere:g'}
              : isEmpty,
        );
        expect([
          for (final e in await store.queueEntries())
            if (e.isPending) e,
        ], isEmpty);
        await next.dispose();
      },
    );
  }
}
