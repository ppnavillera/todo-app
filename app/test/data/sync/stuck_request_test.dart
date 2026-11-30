@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

const _retry = Duration(milliseconds: syncRetryIntervalMs);
const _timeout = Duration(milliseconds: remoteRequestTimeoutMs);

/// 끊기기 전 연결에 걸린 보내기 (3B 검수 2회차 이어서 (2) 필수 수정 1, Q74): 가짜 원격의 요청이 끝나지 않을 때
/// 복구 신호·시간 제한으로 다시 보내고, 대기열 순서와 「닿았지만 응답 없음」 뒤의 충돌 판정을 본다. 가짜 시계로 기다리지 않는다.
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '처음', version: 1));
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() async {
    // 버린 요청을 늦게 끝내도 잡히지 않는 예외가 없어야 한다 (끝난 요청의 늦은 결과·오류는 버린다).
    for (final gate in h.remote.hung) {
      if (!gate.isCompleted) {
        gate.complete();
      }
    }
    await pumpEventQueue();
    await h.dispose();
  });

  Future<List<QueueEntry>> entries() => h.store.queueEntries();

  /// 끊긴 동안 X 를 두 번 고친다(값1 → 값2). 첫 보내기는 끊기기 전 연결에 걸려 끝나지 않는다.
  Future<void> editTwiceWhileStuck() async {
    h.remote.hangUpdates = 1;
    await h.engine.updateTask('x', {'title': '값1'});
    await h.engine.updateTask('x', {'title': '값2'});
    await pumpEventQueue();
  }

  group('00 §8.1 쓰기 대기열 — 걸린 요청과 네트워크 복구 (Q74 (2), SC-A2)', () {
    test('§8.1 (대조) 첫 요청이 걸려 끝나지 않으면 복구 신호 없이는 시간 제한 전까지 대기열이 그대로다', () async {
      await editTwiceWhileStuck();
      h.scheduler.advance(_timeout - const Duration(milliseconds: 1));
      await pumpEventQueue();

      expect(h.remote.updateCalls, hasLength(1), reason: '걸린 첫 요청만 나갔다');
      expect((await entries()).map((e) => e.status), [queuePending, queuePending]);
      expect(h.remote.serverTaskById('x')!['title'], '처음');
    });

    test('§8.1 복구 신호가 오면 걸린 요청을 끊고 연결 묶음을 새로 만든 뒤 대기열을 순서대로 다시 보낸다 — 서버 X = 값2·version +2', () async {
      await editTwiceWhileStuck();
      expect(h.remote.updateCalls, hasLength(1));

      h.engine.networkRecovered();
      await h.engine.idle();

      expect(h.remote.resetCount, 1, reason: '연결 묶음을 새로 만들었다(옛 연결을 다시 쓰지 않는다)');
      expect(
        [for (final c in h.remote.updateCalls) (c.changes['title'], c.expectedVersion)],
        [('값1', 1), ('값1', 1), ('값2', 2)],
        reason: '걸린 값1 은 버리고 값1 → 값2 순서로 다시 보낸다',
      );
      expect(await entries(), isEmpty);
      final server = h.remote.serverTaskById('x')!;
      expect([server['title'], server['version']], ['값2', 3]);
      final local = (await h.localTask('x'))!;
      expect([local['title'], local['version']], ['값2', 3]);
      expect(notices, isEmpty);
      expect(await h.store.watchSyncError().first, isNull);

      // 버린 첫 요청이 늦게 끝나도(서버에 늦게 닿음) version 조건 때문에 서버 값을 바꾸지 못하고, 로컬도 바뀌지 않는다.
      h.remote.hung.single.complete();
      await pumpEventQueue();
      await h.engine.idle();
      expect([h.remote.serverTaskById('x')!['title'], h.remote.serverTaskById('x')!['version']], ['값2', 3]);
      expect((await h.localTask('x'))!['title'], '값2');
      expect(notices, isEmpty);
    });

    test('§8.1 다른 행의 항목이 사이에 있어도 복구 뒤 넣은 순서(X 값1 → Y 넣기 → X 값2)대로 나간다', () async {
      h.remote.hangUpdates = 1;
      await h.engine.updateTask('x', {'title': '값1'});
      await h.engine.createTask('Y');
      await h.engine.updateTask('x', {'title': '값2'});
      await pumpEventQueue();
      h.remote.callLog.clear();

      h.engine.networkRecovered();
      await h.engine.idle();

      expect(h.remote.callLog.where((c) => !c.startsWith('fetch')).toList(), ['update:tasks:x', 'insert:task-1', 'update:tasks:x']);
      expect(await entries(), isEmpty);
      expect(h.remote.serverTaskById('x')!['title'], '값2');
      expect(h.remote.serverTaskById('task-1')!['title'], 'Y');
    });

    test('§8.1 걸린 당겨오기도 복구 신호에 끊고 재시도 시간을 기다리지 않고 바로 다시 당겨온다', () async {
      h.remote.hangFetches = 1;
      final pulling = h.engine.pull();
      await pumpEventQueue();
      h.remote.addTask(serverTask(id: 'w', changedAt: '2026-11-10T09:00:05.000000+00:00', title: '웹에서 고침', version: 2));

      h.engine.networkRecovered();
      await pulling;
      await h.engine.idle();

      expect(h.scheduler.clock.now(), DateTime.utc(2026, 11, 10, 9), reason: '시계를 돌리지 않았다(재시도 대기 없음)');
      expect((await h.localTask('w'))?['title'], '웹에서 고침');
    });
  });

  group('00 §8.1 원격 요청 시간 제한 — 일시 오류로 재시도 (Q74 (1), remoteRequestTimeoutMs)', () {
    test('§8.1 걸린 요청은 remoteRequestTimeoutMs 에 끊겨 일시 오류가 되고 syncRetryIntervalMs 뒤 순서대로 다시 보낸다', () async {
      await editTwiceWhileStuck();

      h.scheduler.advance(_timeout - const Duration(milliseconds: 1));
      await pumpEventQueue();
      expect(h.remote.updateCalls, hasLength(1), reason: '시간 제한 1ms 전: 아직 기다린다');
      expect(h.remote.resetCount, 0);

      h.scheduler.advance(const Duration(milliseconds: 1));
      await pumpEventQueue();
      expect(h.remote.resetCount, 1, reason: '시간 제한에서 걸린 요청을 끊고 연결 묶음을 새로 만든다');
      expect(h.remote.updateCalls, hasLength(1), reason: '일시 오류: 재시도 간격 전에는 다시 보내지 않는다');
      final waiting = await entries();
      expect(waiting.map((e) => e.status), [queuePending, queuePending], reason: 'failed 가 아니라 보류로 남는다');
      expect(waiting.first.attempts, 1);

      h.scheduler.advance(_retry);
      await h.engine.idle();
      expect(
        [for (final c in h.remote.updateCalls) (c.changes['title'], c.expectedVersion)],
        [('값1', 1), ('값1', 1), ('값2', 2)],
      );
      expect(await entries(), isEmpty);
      expect([h.remote.serverTaskById('x')!['title'], h.remote.serverTaskById('x')!['version']], ['값2', 3]);
      expect(notices, isEmpty);
    });

    test('§8.1 (대조) 제때 끝난 요청은 시간 제한 타이머를 남기지 않는다', () async {
      await h.engine.updateTask('x', {'title': '값1'});
      await h.engine.idle();
      expect(h.scheduler.pendingCount, 0);
      h.scheduler.advance(_timeout * 2);
      await h.engine.idle();
      expect(h.remote.resetCount, 0);
      expect(h.remote.updateCalls, hasLength(1));
    });
  });

  group('00 §8.3 끊은 요청이 서버에 닿았을 때 — 다시 보낸 요청의 충돌 (Q74 (3), Q60 (2))', () {
    test('§8.3 수정이 서버에 닿았지만 응답이 없다 → 복구 뒤 다시 보낸 수정이 VERSION_CONFLICT 여도 서버 값 = 보낸 값이면 성공, 안내 없음', () async {
      h.remote.applyThenHangUpdates = 1;
      await h.engine.updateTask('x', {'title': '값1'});
      await h.engine.updateTask('x', {'title': '값2'});
      await pumpEventQueue();
      expect([h.remote.serverTaskById('x')!['title'], h.remote.serverTaskById('x')!['version']], ['값1', 2], reason: '서버에는 닿았다');

      h.engine.networkRecovered();
      await h.engine.idle();

      expect(notices, isEmpty, reason: '「다른 기기에서 바뀜」 안내 없음');
      expect(await entries(), isEmpty, reason: 'failed 없이 둘 다 끝났다');
      expect([h.remote.serverTaskById('x')!['title'], h.remote.serverTaskById('x')!['version']], ['값2', 3]);
      final local = (await h.localTask('x'))!;
      expect([local['title'], local['version']], ['값2', 3]);
      expect(
        [for (final c in h.remote.updateCalls) (c.changes['title'], c.expectedVersion)],
        [('값1', 1), ('값1', 1), ('값2', 2)],
        reason: '다시 보낸 값1 은 충돌(서버 v2 = 값1)로 끝나고 값2 는 서버 version 으로 올려 보낸다',
      );
    });

    test('§8.3 시간 제한으로 끊은 수정이 서버에 닿아 있었다 → 재시도의 충돌도 성공으로 보고 안내 없음', () async {
      h.remote.applyThenHangUpdates = 1;
      await h.engine.updateTask('x', {'title': '값1'});
      await pumpEventQueue();

      h.scheduler.advance(_timeout);
      await pumpEventQueue();
      h.scheduler.advance(_retry);
      await h.engine.idle();

      expect(notices, isEmpty);
      expect(await entries(), isEmpty);
      expect([h.remote.serverTaskById('x')!['title'], h.remote.serverTaskById('x')!['version']], ['값1', 2]);
    });

    test('§8.3 (대조) 끊은 수정이 닿지 않았고 그 사이 다른 기기가 같은 필드를 다른 값으로 고쳤으면 서버 값을 두고 안내한다', () async {
      h.remote.hangUpdates = 1;
      await h.engine.updateTask('x', {'title': '값1'});
      await pumpEventQueue();
      final server = h.remote.serverTaskById('x')!;
      server
        ..['title'] = '다른 기기'
        ..['version'] = 2
        ..['changed_at'] = '2026-11-10T09:00:03.000000+00:00';

      h.engine.networkRecovered();
      await h.engine.idle();

      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere], reason: '서버 값 ≠ 보낸 값이면 성공으로 보지 않는다');
      expect(h.remote.serverTaskById('x')!['title'], '다른 기기');
      expect((await h.localTask('x'))!['title'], '다른 기기');
    });

    test('§5.3 넣기가 서버에 닿았지만 응답이 없다 → 복구 뒤 같은 ID 로 다시 넣어도 무시되어 한 행만 있고 안내·failed 없음', () async {
      h.remote.applyThenHangInserts = 1;
      await h.engine.createTask('넣기');
      await pumpEventQueue();
      expect(h.remote.serverTaskById('task-1'), isNotNull, reason: '서버에는 닿았다');

      h.engine.networkRecovered();
      await h.engine.idle();

      expect(h.remote.insertCalls, 2, reason: '같은 ID 로 다시 보냈다');
      expect(h.remote.serverTasks.where((t) => t['id'] == 'task-1'), hasLength(1));
      expect(await entries(), isEmpty);
      expect(notices, isEmpty);
    });
  });
}
