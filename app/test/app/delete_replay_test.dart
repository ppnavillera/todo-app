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

/// 웹 메모리 모드: DB 가 열리기 전에는 영속으로 보이고, 열린 뒤에야 메모리임이 드러난다.
class _LateMemoryStore extends MemoryLocalStore {
  bool opened = false;

  @override
  bool get isPersistent => !opened;

  @override
  Future<void> ensureOpen() async {
    await null;
    opened = true;
  }
}

/// [failures] 번은 트랜잭션이 실패한다.
class _FlakyStore extends MemoryLocalStore {
  int failures = 0;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => failures > 0
      ? (failures--, Future<T>.error(StateError('disk'))).$2
      : super.transaction(action);
}

/// [ids] 를 하나씩 확정하려다 실패한 앞 실행을 만든다: 기록만 남는다.
Future<SyncHarness> _diedConfirming(
  JournalDisk disk,
  _FlakyStore store,
  List<String> ids,
) async {
  final page = disk.open();
  final before = SyncHarness.create(store: store, deleteStorage: page);
  for (final id in ids) {
    before.remote.addTask(
      serverTask(id: id, changedAt: before.remote.nowText, title: id),
    );
  }
  await before.engine.pull();
  await before.engine.idle();
  for (final id in ids) {
    final plan = (await before.engine.planDelete([id]))!;
    store.failures = 1;
    await expectLater(before.engine.confirmDelete(plan), throwsStateError);
  }
  before.engine.dispose();
  disk.kill(page);
  return before;
}

Iterable<String> _records(JournalDisk disk) =>
    disk.data.keys.where((k) => k.startsWith('todo.delete'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('00 §8.5 DB 가 열리며 메모리 모드로 드러나면 남은 삭제 기록을 건드리지 않는다', () async {
    final disk = JournalDisk();
    await _diedConfirming(disk, _FlakyStore(), ['x']);
    final next = SyncHarness.create(
      store: _LateMemoryStore(),
      deleteStorage: disk.open(),
    );
    await next.engine.replayDeletes();
    expect(_records(disk), hasLength(1));
    next.engine.dispose();
  });

  test('00 §8.5 다시 넣기 중에 앱이 뒤로 가면 시작이 그 상태를 덮지 않는다', () async {
    final h = SyncHarness.create();
    await h.seedInbox();
    h.engine.setForeground(false);
    h.remote.fetches.clear();
    h.engine.start();
    await h.engine.idle();
    expect(h.remote.fetchCount('tasks'), 0);
    h.engine.setForeground(true);
    await h.engine.idle();
    expect(h.remote.fetchCount('tasks'), 1);
    h.engine.dispose();
  });

  test('00 §8.5 남은 삭제 하나를 다시 넣지 못하면 그것은 버리고 나머지는 넣는다', () async {
    final disk = JournalDisk();
    final store = _FlakyStore();
    final before = await _diedConfirming(disk, store, ['x', 'y']);
    expect(_records(disk), hasLength(2));
    final next = SyncHarness.create(
      store: store,
      remote: before.remote,
      clock: before.clock,
      deleteStorage: disk.open(),
    );
    store.failures = 1;
    await next.engine.replayDeletes();
    await next.engine.idle();
    final trashed = [
      for (final id in ['x', 'y'])
        if (before.remote.serverTaskById(id)!['deleted_at'] != null) id,
    ];
    expect(trashed, hasLength(1));
    // 뒤에 몰래 지우지 않는다: 그 사이 계속 쓰던 할 일이 안내 없이 휴지통으로 가면 안 된다.
    expect(_records(disk), isEmpty);
    expect(
      (await store.drafts()).keys.where((k) => k.startsWith('delete-plan:')),
      isEmpty,
    );
    await next.engine.confirmHeldDeletes();
    await next.engine.idle();
    expect([
      for (final id in ['x', 'y'])
        if (before.remote.serverTaskById(id)!['deleted_at'] != null) id,
    ], trashed);
    next.engine.dispose();
  });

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
