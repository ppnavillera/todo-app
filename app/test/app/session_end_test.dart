import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/data/sync/typed_journal.dart';

import '../support/fake_journal_storage.dart';
import '../support/sync_harness.dart';

/// 세션 묶음을 끝내는 순서 (§1, 사람 결정 2026-12-26).
void main() {
  setUp(TestWidgetsFlutterBinding.ensureInitialized);

  SyncSession session(SyncHarness h, {JournalDisk? disk}) => SyncSession(
    userId: 'user-a',
    store: h.store,
    engine: h.engine,
    clock: h.clock,
    scheduler: h.scheduler,
    journalStorage: disk?.open(),
  );

  test('§1 세션 끝: 화면이 내리는 저장이 끝난 뒤에 로컬 DB 를 닫고, 그 사이 서버로 보내지 않는다', () async {
    final h = SyncHarness.create();
    await h.seedInbox();
    final s = session(h)..start();
    await pumpEventQueue(times: 100);
    await h.engine.idle();
    final sent = h.remote.callLog.length;
    final gate = Completer<void>();
    String? written;
    s.addEndHook(() async {
      await gate.future;
      written = await h.engine.createTask('늦게 내린 글');
      expect(await h.store.getRow('tasks', written!), isNotNull);
    });

    s.end();
    var closed = false;
    final disposing = s.dispose().then((_) => closed = true);
    await pumpEventQueue(times: 100);
    expect(closed, isFalse);

    gate.complete();
    await disposing;
    expect(written, isNotNull);
    expect(h.remote.callLog.length, sent);
  });

  test('§1 다음 사람에게 넘기는 글: 스스로 로그아웃하면(이 탭이든 다른 탭이든) 없다', () async {
    final h = SyncHarness.create();
    final dropped = session(h);
    dropped.draft('tag-add').keep('새 태그');
    expect(dropped.end()?.windows, {'tag-add': '새 태그'});

    final loggedOut = session(h);
    loggedOut.eraseTypedText();
    expect(loggedOut.end(), isNull);

    final disk = JournalDisk();
    final other = session(h, disk: disk);
    TypedJournal(
      storage: disk.open(),
      userId: 'user-a',
      enabled: () => true,
    ).eraseForLogout();
    expect(other.end(), isNull);
    await h.store.close();
  });
}
