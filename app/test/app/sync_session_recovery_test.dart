@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../support/sync_harness.dart';

/// 00 §8.1 당겨오는 때 「네트워크 복구」(안드로이드): `SyncSession` 에 넣은 복구 스트림 → `engine.networkRecovered()` (계약 B9).
/// 가짜 원격·가짜 시계, 실제로 기다리지 않는다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // SyncSession.start 가 앱 생명주기 관찰자를 붙인다
  late SyncHarness h;
  late StreamController<void> recovery;
  late SyncSession session;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    recovery = StreamController<void>();
    session = SyncSession(
      userId: 'user-a',
      store: h.store,
      engine: h.engine,
      networkRecovery: recovery.stream,
    );
  });

  tearDown(() async {
    await session.dispose();
    await recovery.close();
  });

  int pulls() => h.remote.fetchCount('tasks');

  test('§8.1 Q68 복구 이벤트 1번 → 보류 쓰기가 없어도 당겨오기 호출이 1번 나간다', () async {
    session.start();
    await pumpEventQueue(); // 엔진은 남은 삭제를 다시 넣은 뒤에 시작한다
    await h.engine.idle();
    h.remote.fetches.clear();
    expect(await h.store.queueEntries(), isEmpty);

    recovery.add(null);
    await pumpEventQueue();
    await h.engine.idle();

    expect(pulls(), 1);
    expect(h.remote.insertCalls, 0);
  });

  test('§8.1 Q68 복구 이벤트 → 끊긴 동안 쌓인 보류 쓰기도 보낸다', () async {
    session.start();
    await pumpEventQueue(); // 엔진은 남은 삭제를 다시 넣은 뒤에 시작한다
    await h.engine.idle();
    h.remote.insertErrors.add(const RemoteException.network());
    final id = await h.engine.createTask('끊긴 동안 쓴 글');
    await h.engine.idle();
    expect(
      (await h.store.queueEntries()).where((e) => e.isPending),
      hasLength(1),
      reason: '끊긴 동안 보내지 못하고 남는다',
    );
    h.remote.fetches.clear();

    recovery.add(null);
    await pumpEventQueue();
    await h.engine.idle();

    expect(h.remote.serverTaskById(id!), isNotNull, reason: '복구 신호로 대기열이 올라간다');
    expect(await h.store.queueEntries(), isEmpty);
    expect(pulls(), greaterThanOrEqualTo(1));
  });
}
