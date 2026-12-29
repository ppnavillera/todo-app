import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/app/unsaved_texts.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../support/memory_local_store.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

/// 로그아웃·세션 끝의 삭제 확정 (6A D5, 결A12).
class _FlakyStore extends MemoryLocalStore {
  bool broken = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      broken ? Future<T>.error(StateError('disk')) : super.transaction(action);
}

/// 세션이 닫아도 다음 로그인이 이어 쓰는 DB 파일.
class _KeptStore extends MemoryLocalStore {
  @override
  Future<void> close() async {}
}

/// 웹 메모리 DB 모드.
class _VolatileStore extends MemoryLocalStore {
  @override
  bool get isPersistent => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(SyncHarness, SyncSession)> open({MemoryLocalStore? store}) async {
    final h = SyncHarness.create(store: store);
    await h.seedInbox();
    for (final id in ['x', 'y']) {
      h.remote.addTask(
        serverTask(id: id, changedAt: h.remote.nowText, title: id),
      );
    }
    final s = SyncSession(
      userId: 'user-a',
      store: h.store,
      engine: h.engine,
      clock: h.clock,
      scheduler: h.scheduler,
    )..start();
    await pumpEventQueue(times: 100);
    await h.engine.idle();
    return (h, s);
  }

  Object? deletedAt(SyncHarness h, String id) =>
      h.remote.serverTaskById(id)!['deleted_at'];

  test('§5.11.7 D5 로그아웃 앞에서 모든 묶음을 확정해 보낸다', () async {
    final (h, s) = await open();
    await s.actions.delete(['x']);
    await s.actions.delete(['y']);
    await s.confirmDeletesForLogout();
    expect(deletedAt(h, 'x'), isNotNull);
    expect(deletedAt(h, 'y'), isNotNull);
    s.end();
    await s.dispose();
  });

  test('§5.11.7 D5 로그아웃 때 확정하지 못하면 버리고 로그아웃은 막지 않는다', () async {
    final store = _FlakyStore();
    final (h, s) = await open(store: store);
    await s.actions.delete(['x']);
    store.broken = true;
    await s.confirmDeletesForLogout(); // 던지지 않는다
    store.broken = false;
    await h.engine.confirmHeldDeletes();
    await h.engine.idle();
    expect(deletedAt(h, 'x'), isNull, reason: '뒤에 몰래 지우지 않는다');
    expect(s.actions.hiddenIds, isEmpty);
    s.end();
    await s.dispose();
  });

  test('§5.11.7 D5 세션이 끊기면 대기 묶음은 닫기 전에 대기열에 들고 보내지는 않는다', () async {
    final (h, s) = await open();
    await s.actions.delete(['x']);
    await s.actions.delete(['y']);
    final sent = h.remote.callLog.length;
    final closing = <Object?>[];
    s.addEndHook(() async => closing.add(null));
    s.end();
    await pumpEventQueue(times: 100);
    final queued = [
      for (final e in await h.store.queueEntries())
        if (e.payload['task_ids'] != null) ...(e.payload['task_ids']! as List),
    ];
    expect(queued, unorderedEquals(['x', 'y']));
    expect(h.remote.callLog.length, sent);
    await s.dispose();
  });

  test('§1 D5 삭제는 「항목 추가」 글을 지우지 않고, 로그아웃 확인은 지우려는 할 일의 글도 센다', () async {
    final (h, s) = await open();
    s.checklistAddDrafts['x'] = '치던 항목';
    await h.store.applyDrafts(
      put: {
        'add:y': {'text': '적어 둔 글'},
      },
    );
    await s.actions.delete(['x', 'y']);
    // 삭제는 로그아웃 때 충돌·실패로 취소될 수 있다: 그러면 살아 있는 할 일의 글이 지워지므로 미리 묻는다.
    expect(await s.saveTypedText(), {TypedPlace.add});
    await s.confirmDeletesForLogout();
    expect(await s.saveTypedText(), {TypedPlace.add});
    expect(s.checklistAddDrafts['x'], '치던 항목');
    expect((await h.store.drafts()).keys, contains('add:y'));
    s.end();
    await s.dispose();
  });

  test('§5.11.7 D5 끊긴 채 로그아웃하면 다시 로그인했을 때 삭제가 나간다', () async {
    final store = _KeptStore();
    final (h, s) = await open(store: store);
    h.remote.trashErrors.addAll(
      List.filled(3, const RemoteException.network()),
    );
    await s.actions.delete(['x']);
    await s.confirmDeletesForLogout();
    s.end();
    await s.dispose();
    expect(deletedAt(h, 'x'), isNull);
    h.remote.trashErrors.clear();

    final again = SyncHarness.create(
      store: store,
      remote: h.remote,
      clock: h.clock,
    );
    final next = SyncSession(
      userId: 'user-a',
      store: store,
      engine: again.engine,
      clock: again.clock,
      scheduler: again.scheduler,
    )..start();
    await pumpEventQueue(times: 100);
    await again.engine.idle();
    expect(deletedAt(h, 'x'), isNotNull);
    next.end();
    await next.dispose();
  });

  test('§5.11.7 D5 메모리 DB 모드의 로그아웃: 보낼 수 있으면 지우고, 못 보내면 할 일이 서버에 남는다', () async {
    for (final offline in [false, true]) {
      final (h, s) = await open(store: _VolatileStore());
      if (offline) {
        h.remote.trashErrors.addAll(
          List.filled(3, const RemoteException.network()),
        );
      }
      await s.actions.delete(['x']);
      await s.confirmDeletesForLogout();
      s.end();
      await s.dispose();
      expect(deletedAt(h, 'x'), offline ? isNull : isNotNull);
    }
  });

  test('§5.11.7 삭제 대기 중인 할 일의 하위는 완료하지 않는다', () async {
    final (h, s) = await open();
    h.remote.installSetTaskStatus();
    h.remote.addTask({
      ...serverTask(id: 'c', changedAt: h.remote.nowText, title: 'c'),
      'parent_id': 'x',
    });
    await h.engine.pull();
    await h.engine.idle();
    await s.actions.delete(['x']);
    expect(await s.actions.complete('c'), isEmpty);
    await h.engine.idle();
    expect(h.remote.serverTaskById('c')!['status'], 'open');
    s.end();
    await s.dispose();
  });

  test('§5.11.7 삭제 대기 중인 할 일(그 하위)은 완료하지 않는다', () async {
    final (h, s) = await open();
    h.remote.installSetTaskStatus();
    await s.actions.delete(['x']);
    expect(await s.actions.complete('x'), isEmpty);
    await h.engine.idle();
    expect(h.remote.serverTaskById('x')!['status'], 'open');
    s.end();
    await s.dispose();
  });
}
