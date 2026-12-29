import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/app/unsaved_texts.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../support/fake_journal_storage.dart';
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

  test('§1 D5 지운 할 일의 「항목 추가」 글은 로그아웃 확인에 세지 않고, ↶ 하면 다시 센다', () async {
    final (_, s) = await open();
    s.checklistAddDrafts['x'] = '치던 항목';
    expect(await s.saveTypedText(), {TypedPlace.add});
    await s.actions.delete(['x']);
    expect(await s.saveTypedText(), isEmpty);
    await s.actions.undo();
    expect(await s.saveTypedText(), {TypedPlace.add});
    expect(s.checklistAddDrafts['x'], '치던 항목');
    await s.actions.delete(['x']);
    await s.confirmDeletesForLogout();
    expect(await s.saveTypedText(), isEmpty, reason: '확정한 뒤에도');
    s.end();
    await s.dispose();
  });

  test('§1 D5 적어 둔 줄(add:)도 지운 할 일의 것은 세지 않고 남긴다', () async {
    final (h, s) = await open();
    await h.store.applyDrafts(
      put: {
        'add:x': {'text': '적어 둔 글'},
      },
    );
    await s.actions.delete(['x']);
    expect(await s.saveTypedText(), isEmpty);
    expect((await h.store.drafts()).keys, contains('add:x'));
    await s.actions.undo();
    expect(await s.saveTypedText(), {TypedPlace.add});
    s.end();
    await s.dispose();
  });

  test('§1 D5 웹 기록에 남은 것이 지운 할 일의 「항목 추가」 글뿐이면 묻지 않는다', () async {
    final h = SyncHarness.create();
    await h.seedInbox();
    h.remote.addTask(serverTask(id: 'x', changedAt: h.remote.nowText, title: 'x'));
    final s = SyncSession(
      userId: 'user-a',
      store: h.store,
      engine: h.engine,
      clock: h.clock,
      scheduler: h.scheduler,
      journalStorage: JournalDisk().open(),
    )..start();
    await pumpEventQueue(times: 100);
    await h.engine.idle();
    s.journal!.forTask('x').typeAdd('치던 항목');
    expect(await s.saveTypedText(), {TypedPlace.pending});
    await s.actions.delete(['x']);
    expect(await s.saveTypedText(), isEmpty);
    await s.actions.undo();
    expect(await s.saveTypedText(), {TypedPlace.pending});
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
