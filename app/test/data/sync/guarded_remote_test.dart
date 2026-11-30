import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/guarded_remote.dart';

import '../../support/fake_remote.dart';
import '../../support/rows.dart';

const _timeout = Duration(milliseconds: remoteRequestTimeoutMs);

/// 원격 요청 하나의 시간 제한과 복구 때 끊기 (00 §8.1, Q74). 가짜 시계로 기다리지 않는다.
void main() {
  late FakeClock clock;
  late FakeScheduler scheduler;
  late FakeRemote inner;
  late GuardedRemote remote;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    scheduler = FakeScheduler(clock);
    inner = FakeRemote(clock);
    inner.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '처음'));
    remote = GuardedRemote(inner, scheduler: scheduler, timeout: _timeout);
  });

  tearDown(() async {
    for (final gate in inner.hung) {
      if (!gate.isCompleted) {
        gate.complete();
      }
    }
    await pumpEventQueue();
  });

  Matcher isNetworkError(String message) =>
      isA<RemoteException>().having((e) => e.isNetwork, 'isNetwork', isTrue).having((e) => e.message, 'message', message);

  group('00 §8.1 원격 요청 시간 제한 (Q74 (1))', () {
    test('§8.1 제때 끝난 요청은 결과를 그대로 돌려주고 시간 제한 타이머를 남기지 않는다', () async {
      final row = await remote.updateRow('tasks', 'x', expectedVersion: 1, changes: {'title': '값1'});
      expect(row['title'], '값1');
      expect(scheduler.pendingCount, 0);
    });

    test('§8.1 서버 오류는 그대로 나간다(시간 제한·끊기와 섞이지 않는다)', () async {
      await expectLater(
        remote.updateRow('tasks', 'x', expectedVersion: 9, changes: {'title': '값1'}),
        throwsA(isA<RemoteException>().having((e) => e.message, 'message', 'VERSION_CONFLICT')),
      );
      expect(scheduler.pendingCount, 0);
    });

    test('§8.1 끝나지 않는 요청은 remoteRequestTimeoutMs 에 일시 오류(network)로 끝나고 연결 묶음을 새로 만든다 — 1ms 전에는 기다린다', () async {
      inner.hangUpdates = 1;
      Object? error;
      var done = false;
      unawaited(remote.updateRow('tasks', 'x', expectedVersion: 1, changes: {'title': '값1'}).then((_) => done = true, onError: (Object e) {
        error = e;
        done = true;
      }));
      scheduler.advance(_timeout - const Duration(milliseconds: 1));
      await pumpEventQueue();
      expect(done, isFalse);
      expect(inner.resetCount, 0);

      scheduler.advance(const Duration(milliseconds: 1));
      await pumpEventQueue();
      expect(error, isNetworkError('timeout'));
      expect(inner.resetCount, 1);
    });
  });

  group('00 §8.1 복구 때 끊기 (Q74 (2))', () {
    test('§8.1 resetConnections 는 진행 중인 요청을 바로 일시 오류로 끝내고 안쪽 연결 묶음을 새로 만든다. 그 뒤 요청은 정상으로 나간다', () async {
      inner.hangUpdates = 1;
      final stuck = remote.updateRow('tasks', 'x', expectedVersion: 1, changes: {'title': '값1'});
      await pumpEventQueue();

      remote.resetConnections();
      await expectLater(stuck, throwsA(isNetworkError('aborted')));
      expect(inner.resetCount, 1);
      expect(scheduler.pendingCount, 0, reason: '끊긴 요청의 시간 제한 타이머는 취소된다');

      final row = await remote.updateRow('tasks', 'x', expectedVersion: 1, changes: {'title': '값1'});
      expect(row['version'], 2);
    });

    test('§8.1 끊긴 요청이 늦게 끝나도 그 결과·오류는 버린다(잡히지 않는 예외 없음)', () async {
      inner.hangUpdates = 2;
      final first = remote.updateRow('tasks', 'x', expectedVersion: 1, changes: {'title': '값1'});
      final second = remote.updateRow('tasks', 'x', expectedVersion: 7, changes: {'title': '값2'});
      await pumpEventQueue();
      remote.resetConnections();
      await expectLater(first, throwsA(isNetworkError('aborted')));
      await expectLater(second, throwsA(isNetworkError('aborted')));

      // 늦게 끝남: 첫 요청은 서버에 반영되고(성공 응답), 두 번째는 version 이 달라 오류가 난다 — 둘 다 버려진다.
      for (final gate in inner.hung) {
        gate.complete();
      }
      await pumpEventQueue();
      expect(inner.serverTaskById('x')!['title'], '값1');
    });

    test('§8.1 close 는 진행 중인 요청을 끊고 안쪽 원격을 닫는다', () async {
      inner.hangFetches = 1;
      final fetching = remote.fetchChanges('tasks', limit: 10);
      await pumpEventQueue();
      remote.close();
      await expectLater(fetching, throwsA(isNetworkError('aborted')));
      expect(inner.closeCount, 1);
    });
  });
}
