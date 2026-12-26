@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/send_lock.dart';

import '../../support/fake_send_lock.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// Q33 웹 탭 두 개 보내기 잠금: 같은 `LocalStore` 를 공유하는 두 엔진(= 탭 둘)과 가짜 잠금 중재자 (A32, Q63).
/// 한 탭만 보내고, 권한 없는 탭도 로컬 쓰기·화면·당겨오기는 한다. 권한을 놓으면 기다리던 탭이 이어받는다.
void main() {
  const lockName = 'todo-send-queue:user-a';
  late FakeLockArbiter arbiter;
  late SyncHarness first;
  late SyncHarness second;

  /// 같은 DB·같은 서버·같은 시계를 쓰는 엔진 둘. 각자의 예약 실행기와 잠금을 가진다.
  SyncHarness makeTab(SyncHarness? shared, {SendLock? lock}) {
    final harness = shared == null
        ? SyncHarness.create(sendLock: lock)
        : SyncHarness.create(
            store: shared.store,
            remote: shared.remote,
            clock: shared.clock,
            sendLock: lock,
          );
    return harness;
  }

  setUp(() async {
    arbiter = FakeLockArbiter();
    first = makeTab(null, lock: arbiter.lockFor(lockName));
    await first.seedInbox();
    second = makeTab(first, lock: arbiter.lockFor(lockName));
    first.engine.start();
    await pumpEventQueue();
    second.engine.start();
    await pumpEventQueue();
    await first.engine.idle();
    await second.engine.idle();
  });

  tearDown(() async {
    second.engine.dispose();
    await first.dispose();
  });

  group('00 §8.1 Q33 · Q63 보내기 권한 (A32)', () {
    test(
      'Q33 먼저 요청한 탭만 권한을 얻고, 잠금 이름은 todo-send-queue:<사용자 ID> 이다 (사용자가 다르면 이름이 다르다)',
      () {
        expect(first.engine.hasSendPermission, isTrue);
        expect(second.engine.hasSendPermission, isFalse);
        expect(arbiter.requestedNames, [lockName, lockName]);
        expect(sendLockName('user-a'), 'todo-send-queue:user-a');
        expect(sendLockName('user-b'), isNot(sendLockName('user-a')));
      },
    );

    test(
      'Q33 권한 없는 엔진은 로컬 쓰기와 당겨오기는 하지만 가짜 원격의 쓰기 호출(넣기·수정·RPC·지우기)이 0번이다',
      () async {
        // 다른 탭(잠금만 쥔 가짜 보유자)이 권한을 쥐고 있다.
        final other = SyncHarness.create(
          sendLock: arbiter.lockFor('todo-send-queue:user-b'),
          userId: 'user-b',
        );
        final holder = arbiter.lockFor('todo-send-queue:user-b')
          ..acquire(onGranted: () {}, onRevoked: () {});
        expect(holder.isGranted, isTrue);
        await other.seedInbox();
        other.engine.start();
        await pumpEventQueue();
        expect(other.engine.hasSendPermission, isFalse);

        final id = (await other.engine.createTask('대기 탭에서 만든 글'))!;
        await other.engine.updateTask(id, {'priority': 3});
        await other.engine.deleteTask(id);
        await other.engine.flush(force: true);
        other.engine.networkRecovered();
        await other.engine.pull();
        await other.engine.idle();
        other.scheduler.advance(
          const Duration(milliseconds: syncRetryIntervalMs * 3),
        );
        await other.engine.idle();

        expect(await other.localTask(id), isNotNull, reason: '로컬 쓰기는 한다');
        expect(
          await other.store.queueEntries(),
          hasLength(3),
          reason: '대기열에는 쌓인다',
        );
        expect(other.remote.fetches, isNotEmpty, reason: '당겨오기는 한다');
        final writes = other.remote.callLog.where(
          (c) => !c.startsWith('fetch'),
        );
        expect(writes, isEmpty, reason: '쓰기 호출 0번');
        other.engine.dispose();
        await other.dispose();
      },
    );

    test('Q33 권한을 쥔 다른 탭이 끝나면 대기 중이던 엔진이 이어받아 쌓인 항목을 보낸다', () async {
      final other = SyncHarness.create(
        sendLock: arbiter.lockFor('todo-send-queue:user-c'),
        userId: 'user-c',
      );
      final holder = arbiter.lockFor('todo-send-queue:user-c')
        ..acquire(onGranted: () {}, onRevoked: () {});
      await other.seedInbox();
      other.engine.start();
      await pumpEventQueue();
      await other.engine.createTask('기다린 글');
      await other.engine.idle();
      expect(other.remote.insertCalls, 0);

      await holder.release();
      await pumpEventQueue();
      await other.engine.idle();
      expect(other.engine.hasSendPermission, isTrue);
      expect(other.remote.insertCalls, 1);
      expect(await other.store.queueEntries(), isEmpty);
      other.engine.dispose();
      await other.dispose();
    });

    test('Q33 권한 있는 탭이 상대 탭이 넣은 대기열 항목도 보낸다 (대기열 변화 알림)', () async {
      await second.engine.createTask('대기 탭이 넣은 글');
      await pumpEventQueue();
      await first.engine.idle();
      expect(first.remote.insertCalls, 1);
      expect(
        first.remote.serverTasks.map((t) => t['title']),
        contains('대기 탭이 넣은 글'),
      );
      expect(await first.store.queueEntries(), isEmpty);
    });

    test('Q63 (5) 변화 알림이 닿지 않아도 권한 탭은 재시도 간격마다 한 번 확인해 보낸다', () async {
      // 대기 탭이 직접 항목을 넣는다 (알림 없이): 스트림을 거치지 않고 저장소에 바로 쓴다.
      await first.store.enqueue(
        kind: queueInsertTask,
        rowIds: ['quiet'],
        payload: {
          'id': 'quiet',
          'list_id': SyncHarness.inboxId,
          'title': '조용히 넣음',
          'status': 'open',
        },
      );
      await first.store.putRow(
        'tasks',
        serverTask(
          id: 'quiet',
          changedAt: '2026-11-10T09:00:00.000000+00:00',
          title: '조용히 넣음',
        ),
      );
      first.scheduler.advance(
        const Duration(milliseconds: syncRetryIntervalMs),
      );
      await first.engine.idle();
      await pumpEventQueue();
      expect(first.remote.serverTasks.map((t) => t['id']), contains('quiet'));
    });

    test('Q33 권한 탭을 닫으면(권한 놓기) 기다리던 탭이 이어받아 남은 항목을 보낸다', () async {
      first.remote.insertErrors.add(
        const RemoteException.network(),
      ); // 권한 탭이 보내다 막힌다
      await first.engine.createTask('보내던 글');
      await first.engine.idle();
      expect(await first.store.queueEntries(), hasLength(1));
      expect(first.remote.insertCalls, 1);

      first.engine.dispose(); // 탭을 닫는다 → 잠금이 풀린다
      await pumpEventQueue();
      await second.engine.idle();

      expect(second.engine.hasSendPermission, isTrue);
      expect(
        first.remote.serverTasks.map((t) => t['title']),
        contains('보내던 글'),
      );
      expect(await first.store.queueEntries(), isEmpty);
      expect(await first.store.watchSyncError().first, isNull);
    });

    test('Q33 세션을 닫으면(dispose) 잠금을 놓는다', () async {
      final lock = arbiter.holder(lockName)!;
      first.engine.dispose();
      expect(lock.releaseCount, 1);
      expect(lock.isGranted, isFalse);
    });

    test('Q33 기본 구현은 늘 권한 있음이다 (조율하지 않는다)', () async {
      const lock = AlwaysSendLock();
      expect(lock.isCoordinated, isFalse);
      var granted = 0;
      lock.acquire(onGranted: () => granted++, onRevoked: () {});
      expect(granted, 1);
      final plain = SyncHarness.create();
      await plain.seedInbox();
      expect(plain.engine.hasSendPermission, isTrue);
      expect(plain.engine.sendLockIsCoordinated, isFalse);
      await plain.engine.createTask('잠금 없음');
      await plain.engine.idle();
      expect(plain.remote.insertCalls, 1);
      await plain.dispose();
    });
  });

  // 숨은 웹 탭은 다시 그려지지 않아 세션이 끝나도 dispose 가 늦는다: 멈춘 엔진이 잠금을 쥐고 있으면 다른 탭이 보내지 못한다.
  group('§1 · 00 §8.1 Q33 세션이 끝난 엔진(stopSync)은 dispose 전에도 잠금을 놓는다', () {
    test('Q33 멈춘 탭이 쥐던 잠금을 기다리던 탭이 이어받아 보낸다', () async {
      first.engine.stopSync();
      await pumpEventQueue();

      expect(second.engine.hasSendPermission, isTrue);
      await second.engine.createTask('다른 탭의 글');
      await pumpEventQueue();
      await second.engine.idle();
      expect(first.remote.insertCalls, 1);
      expect(await first.store.queueEntries(), isEmpty);
    });

    test('Q33 잠금을 기다리던 중에 멈춘 엔진은 뒤에 잠금이 비어도 가져가지 않는다', () async {
      second.engine.stopSync();
      await pumpEventQueue();
      first.engine.dispose();
      await pumpEventQueue();

      expect(arbiter.holder(lockName), isNull);
    });

    test('Q33 시작하자마자 멈춘 엔진은 잠금을 요청하지 않는다', () async {
      final third = makeTab(
        first,
        lock: arbiter.lockFor('todo-send-queue:user-z'),
      );
      third.engine.start();
      third.engine.stopSync();
      await pumpEventQueue();

      expect(arbiter.requestedNames, isNot(contains('todo-send-queue:user-z')));
      third.engine.dispose();
    });

    test('Q33 보내던 중에 멈추면 요청을 끊고 놓는다: 이어받은 탭이 그 항목을 보낸다', () async {
      final gate = first.remote.insertGate = Completer<void>();
      await first.engine.createTask('보내던 글');
      await pumpEventQueue();
      expect(first.remote.insertCalls, 1);
      expect(second.engine.hasSendPermission, isFalse);
      first.remote.insertGate = null;

      first.engine.stopSync();
      await pumpEventQueue();
      await second.engine.idle();
      expect(second.engine.hasSendPermission, isTrue);

      // 끊은 요청은 서버에 닿지 않았다.
      first.remote.insertErrors.add(const RemoteException.network('closed'));
      gate.complete();
      await pumpEventQueue();

      expect(first.remote.insertCalls, 2);
      expect(
        first.remote.serverTasks.where((t) => t['title'] == '보내던 글'),
        hasLength(1),
      );
      expect(await first.store.queueEntries(), isEmpty);
    });
  });
}
