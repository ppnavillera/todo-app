import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/fake_remote.dart';
import '../../support/memory_local_store.dart';
import '../../support/rows.dart';

/// 삭제 준비를 VM 과 Chrome 둘 다에서 지난다 (00 §8.5).
///
/// 웹(JS)의 시프트는 32비트라 `1 << 32` 가 0 이 된다: 삭제 열쇠를 만들 때 `Random.nextInt` 가 던졌다.
/// VM 에서는 드러나지 않으므로 `flutter test --platform chrome` 으로도 돌린다. drift(`dart:ffi`)는 쓰지 않는다.
const _at = '2026-11-10T08:00:00.000000+00:00';

void main() {
  late FakeRemote remote;
  late MemoryLocalStore store;
  late SyncEngine engine;

  setUp(() async {
    final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    remote = FakeRemote(clock, userId: 'user-a')
      ..addList(serverList(id: 'list-inbox', changedAt: _at))
      ..addTask(serverTask(id: 'x', changedAt: _at, title: '지울 것'));
    store = MemoryLocalStore();
    engine = SyncEngine(
      userId: 'user-a',
      remote: remote,
      store: store,
      clock: clock,
      scheduler: FakeScheduler(clock),
      sessions: FakeSessionRefresher(),
      newId: () => 'new-id',
    );
    await engine.pull();
    await engine.idle();
  });
  tearDown(() async {
    engine.dispose();
    await store.close();
  });

  Future<Object?> deletedAt() async {
    await engine.idle();
    await pumpEventQueue(times: 100);
    await engine.idle();
    return (await store.allRows(
      'tasks',
    )).singleWhere((row) => row['id'] == 'x')['deleted_at'];
  }

  test('§5.11.7 삭제를 준비하고 확정하면 휴지통으로 간다', () async {
    final plan = await engine.planDelete(['x']);
    expect(plan!.rowIds, {'x'});
    expect(await deletedAt(), isNull);
    await engine.confirmDelete(plan);
    expect(await deletedAt(), isNotNull);
  });

  test('§5.11.7 바로 삭제도 휴지통으로 간다', () async {
    await engine.deleteTask('x');
    expect(await deletedAt(), isNotNull);
  });
}
