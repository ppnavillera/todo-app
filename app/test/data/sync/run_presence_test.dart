@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/run_presence.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/fake_send_lock.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 웹 두 탭: 같은 DB 를 쓰고 한 탭(B)만 대기열을 보낸다. A 가 친 자동 저장의 예외는 A 가 켜져 있는 동안만이다 (00 §8.3, Q179).
class _Runs implements RunPresence {
  _Runs(this.runId, this.alive) {
    alive.add(runId);
  }

  @override
  final String runId;
  final Set<String> alive;

  @override
  Future<bool> isAlive(String runId) async => alive.contains(runId);
}

void main() {
  late Set<String> alive;
  late SyncHarness a;
  late SyncHarness b;
  final notices = <SyncNotice>[];

  setUp(() async {
    alive = {};
    notices.clear();
    final locks = FakeLockArbiter();
    b = SyncHarness.create(
      runs: _Runs('B', alive),
      sendLock: locks.lockFor('q'),
    );
    await b.seedInbox();
    b.remote.addTask(
      serverTask(
        id: 'x',
        changedAt: '2026-11-10T08:30:00.000000+00:00',
        title: '가',
      ),
    );
    await b.engine.pull();
    b.engine.start();
    await b.engine.idle();
    await pumpEventQueue();
    a = SyncHarness.create(
      store: b.store,
      remote: b.remote,
      clock: b.clock,
      scheduler: b.scheduler,
      runs: _Runs('A', alive),
      sendLock: locks.lockFor('q'),
    );
    a.engine.start();
    await a.engine.idle();
    await pumpEventQueue();
    expect(a.engine.hasSendPermission, isFalse);
    b.engine.notices.listen(notices.add);
  });

  tearDown(() async {
    a.engine.dispose();
    await b.dispose();
  });

  void serverTitle(String title) {
    final row = b.remote.serverTaskById('x')!;
    row
      ..['title'] = title
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = b.remote.nowText;
  }

  Future<void> settle() async {
    for (var i = 0; i < 4; i++) {
      await pumpEventQueue();
      await b.engine.idle();
    }
  }

  Future<List<Object?>> held() async => [
    for (final entry in await b.store.queueEntries())
      if (entry.status == queueHeld) (entry.payload['held']! as Map)['title'],
  ];

  test(
    '§8.3 U2 두 탭: 켜져 있는 A 탭에서 치는 글은 B 탭이 보내도 A 의 값이 남고, 덮인 글은 보관·안내',
    () async {
      serverTitle('T');
      await a.engine.updateTask('x', {'title': 'A 가 치는 글'}, autosave: true);
      await settle();
      expect(b.remote.serverTaskById('x')!['title'], 'A 가 치는 글');
      expect((await b.localTask('x'))!['title'], 'A 가 치는 글');
      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
      expect(await held(), ['T']);
    },
  );

  test('§8.3 Q179 두 탭: 닫힌 A 탭의 수정을 B 탭이 보낼 때는 견준다 — 서버 값 + 안내 + 보관', () async {
    b.remote.rejectUpdateFor['x'] = const RemoteException.network();
    await a.engine.updateTask('x', {'title': 'A 가 친 글'}, autosave: true);
    await settle();
    a.engine.dispose();
    alive.remove('A');
    serverTitle('T');
    b.remote.rejectUpdateFor.clear();
    await b.engine.flush(force: true);
    await settle();
    expect(b.remote.serverTaskById('x')!['title'], 'T');
    expect((await b.localTask('x'))!['title'], 'T');
    expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
    expect(await held(), ['A 가 친 글']);
  });
}
