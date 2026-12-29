import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../support/fake_journal_storage.dart';
import '../support/memory_local_store.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

/// 웹의 삭제 확정 기록을 앱 시작에서 다시 넣는다 (6A D21, A16, 00 §8.5).
class _DyingStore extends MemoryLocalStore {
  bool dead = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => dead
      ? Future<T>.error(StateError('page gone'))
      : super.transaction(action);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('§5.11.7 A16 대기열에 넣기 전에 닫힌 삭제는 다음 시작의 첫 당겨오기보다 먼저 다시 넣는다', () async {
    final disk = JournalDisk();
    final store = _DyingStore();
    final first = disk.open();
    final before = SyncHarness.create(store: store, deleteStorage: first);
    before.remote.addTask(
      serverTask(id: 'x', changedAt: before.remote.nowText, title: '지울 것'),
    );
    await before.engine.pull();
    await before.engine.idle();
    final plan = (await before.engine.planDelete(['x']))!;
    store.dead = true;
    await expectLater(before.engine.confirmDelete(plan), throwsStateError);
    store.dead = false;
    before.engine.dispose();
    disk.kill(first);

    final page = disk.open();
    final next = SyncHarness.create(
      store: store,
      remote: before.remote,
      clock: before.clock,
      deleteStorage: page,
    );
    bool? recordLeftAtFirstPull;
    next.remote.onFetch = (_) {
      recordLeftAtFirstPull ??= disk.data.keys.any(
        (k) => k.startsWith('todo.delete'),
      );
    };
    final session = SyncSession(
      userId: 'user-a',
      store: store,
      engine: next.engine,
      clock: next.clock,
      scheduler: next.scheduler,
      journalStorage: page,
    )..start();
    next.engine.screenEntered(); // 시작보다 먼저 오는 화면 진입
    await pumpEventQueue(times: 100);
    await next.engine.idle();
    expect(recordLeftAtFirstPull, isFalse);
    expect(before.remote.serverTaskById('x')!['deleted_at'], isNotNull);
    expect(disk.data.keys.where((k) => k.startsWith('todo.delete')), isEmpty);
    session.end();
    await session.dispose();
  });
}
