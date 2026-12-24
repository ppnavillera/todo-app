import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/fake_remote.dart';
import '../../support/memory_local_store.dart';
import '../../support/rows.dart';

/// 남은 할 일 다시 보내기의 「바뀌었는지」 판정을 VM 과 Chrome 둘 다에서 본다 (00 §8.3 C2).
///
/// 디버그 웹 컴파일러(DDC)는 컬렉션 리터럴 안의 겹친 `for` + `await` 를 잘못 컴파일해 견줄 내용이 늘 빈 목록이 됐다.
/// VM 에서는 드러나지 않으므로 `flutter test --platform chrome` 으로도 돌린다. drift(`dart:ffi`)는 쓰지 않는다.
const _old = '2026-11-10T08:00:00.000000+00:00';

/// 거절을 확인할 때 받은편지함을 읽으므로, 메모리 저장소가 그것만은 찾아 주게 한다.
class _Store extends MemoryLocalStore {
  @override
  Future<LocalList?> inboxList() async =>
      const LocalList(id: 'list-inbox', name: '받은편지함', isInbox: true);
}

void main() {
  late FakeRemote remote;
  late LocalStore store;
  late SyncEngine engine;

  Future<void> settle() async {
    await engine.idle();
    await pumpEventQueue(times: 100);
    await engine.idle();
  }

  Future<void> send() async {
    for (var i = 0; i < 3; i++) {
      await engine.flush(force: true);
      await settle();
      await engine.pull();
      await settle();
    }
  }

  setUp(() async {
    final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    remote = FakeRemote(clock, userId: 'user-a')
      ..addList(serverList(id: 'list-inbox', changedAt: _old));
    store = _Store();
    var counter = 0;
    engine = SyncEngine(
      userId: 'user-a',
      remote: remote,
      store: store,
      clock: clock,
      scheduler: FakeScheduler(clock),
      sessions: FakeSessionRefresher(),
      newId: () => 'task-${++counter}',
    );
    await engine.pull();
    await engine.idle();
  });
  tearDown(() async {
    engine.dispose();
    await store.close();
  });

  /// 서버가 한도로 거절해 화면에 남은 새 할 일.
  Future<String> kept() async {
    remote.insertErrors.add(
      const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
    );
    final id = (await engine.createTask('글'))!;
    await send();
    expect((await store.queueEntries()).single.status, queueKept);
    return id;
  }

  test('§8.3 C2 고치지 않고 상세를 닫으면 0회, 고치고 닫으면 지금 내용으로 1회', () async {
    final id = await kept();
    final inserts = remote.insertCalls;

    await engine.resendKept([id]);
    await send();
    expect(remote.insertCalls, inserts);

    await engine.updateTask(id, {'title': '고친 글'}, autosave: true);
    await settle();
    await engine.resendKept([id]);
    await send();
    expect(remote.insertCalls, inserts + 1);
    expect(remote.serverTaskById(id)!['title'], '고친 글');
    expect(await store.queueEntries(), isEmpty);
  });

  test('§8.3 C2 남은 항목에 적는 견줄 내용에는 할 일과 체크 항목이 들어 있다', () async {
    final id = await kept();
    await engine.updateTask(id, {'title': '고친 글'}, autosave: true);
    await settle();
    remote.insertErrors.add(
      const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
    );
    await engine.resendKept([id]);
    await send();

    final entry = (await store.queueEntries()).single;
    final snapshot = jsonDecode(entry.payload['_snapshot']! as String) as List;
    expect(snapshot, hasLength(2));
    expect((snapshot.first as Map)['title'], '고친 글');
    expect(snapshot.last, '[]');
  });
}
