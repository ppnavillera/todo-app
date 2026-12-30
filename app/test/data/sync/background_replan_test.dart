// VM 에서 돈다 (`reminder_bed.dart` 가 drift 네이티브를 가져온다). 메모리 저장소 + 가짜 원격 + 가짜 알림.
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/background_pull.dart';
import 'package:todo_app/data/sync/background_replan.dart';
import 'package:todo_app/data/sync/session_link.dart';

import '../../support/fake_notifier.dart';
import '../../support/fake_remote.dart';
import '../../support/memory_local_store.dart';
import '../../support/reminder_bed.dart';

/// 00 §8.1 「주기 작업」·§8.4, 5C 계약 A58·A59 (plan-5c-check 3.6 S25·S26·S29·S30).
void main() {
  setUpAll(ensureTimeZoneDatabase);

  late FakeClock clock;
  late FakeScheduler scheduler;
  late FakeRemote remote;
  late MemoryLocalStore store;
  late FakeNotifier notifier;
  late String? storedUser;
  late int opens;

  setUp(() {
    clock = FakeClock(seoul(9));
    scheduler = FakeScheduler(clock);
    remote = FakeRemote(clock);
    store = MemoryLocalStore();
    notifier = FakeNotifier(now: clock.now);
    storedUser = 'user-a';
    opens = 0;
  });

  /// 매일 09:00 (서울) 알림.
  Future<void> putDaily({String id = 't1'}) => store.putRow('tasks', {
    ...reminderRow(id, day: 9, hour: 9),
    'repeat_rule': 'FREQ=DAILY',
    'repeat_basis': 'due_date',
  });

  Future<void> replan(
    LocalStore opened,
    String userId, {
    Duration offsetNow = const Duration(hours: 9),
  }) => replanReminders(
    store: opened,
    userId: userId,
    notifier: notifier,
    clock: clock,
    currentUserId: () async => storedUser,
    offsetNow: offsetNow,
    missedBody: '놓친 할일',
  );

  Future<BackgroundPullResult> pull(SessionOutcome outcome) => runPeriodicPull(
    obtainSession: () async => outcome,
    openStore: (_) async {
      opens++;
      return store;
    },
    createRemote: (_) => remote,
    clock: clock,
    scheduler: scheduler,
    log: (_) {},
    replan: replan,
  );

  int writes() =>
      remote.insertCalls +
      remote.trashCalls +
      remote.updateCalls.length +
      remote.rpcCalls.length +
      remote.upsertCallsLog.length +
      remote.deleteCalls.length;

  test('00 §8.1 S25 당겨오기가 실패해도 로컬 DB 로 맞춘다 (쓰기 호출 0, 결과는 error)', () async {
    await putDaily();
    remote.fetchErrors.add(const RemoteException.network());
    final result = await pull(
      const SessionOutcome.granted(
        SessionTokens(
          userId: 'user-a',
          accessToken: 'x',
          expiresAtSeconds: 0,
        ),
      ),
    );
    expect(result, BackgroundPullResult.error);
    expect(notifier.alarms, hasLength(3));
    expect(writes(), 0);
  });

  test('00 §8.1 S25 토큰 갱신에 실패해도 저장된 사용자의 DB 로 맞춘다 (원격 호출 0)', () async {
    await putDaily();
    final result = await pull(const SessionOutcome.failed('user-a'));
    expect(result, BackgroundPullResult.error);
    expect(notifier.alarms, hasLength(3));
    expect(remote.fetches, isEmpty);
    expect(writes(), 0);
    expect(store.closed, isTrue);
  });

  test('00 §8.1 S26 세션이 없으면 DB 를 열지 않고 있던 예약도 지우지 않는다', () async {
    notifier.listed[1] = const FakeNotification(id: 1, title: 'a');
    notifier.listed[2] = const FakeNotification(id: 2, title: 'b');
    expect(await pull(SessionOutcome.noSession), BackgroundPullResult.noSession);
    await runPeriodicReplan(
      readUserId: () async => null,
      openStore: (_) async {
        opens++;
        return store;
      },
      replan: replan,
    );
    expect(opens, 0);
    expect(notifier.listed, hasLength(2));
  });

  test('00 §8.1 A58 둘째 작업은 저장된 사용자의 DB 만 읽어 3개로 채우고 닫는다', () async {
    await putDaily();
    await runPeriodicReplan(
      readUserId: () async => 'user-a',
      openStore: (_) async => store,
      replan: replan,
    );
    expect(notifier.alarms, hasLength(3));
    expect(remote.fetches, isEmpty);
    expect(writes(), 0);
    expect(store.closed, isTrue);
  });

  test('00 §8.1 로그아웃한 사용자의 DB 로는 걸지 않는다', () async {
    await putDaily();
    await store.setDeviceValue(deviceValueLoggedOut, '1');
    await replan(store, 'user-a');
    expect(notifier.listed, isEmpty);
  });

  test('00 §8.1 S29 거는 동안 완료된 할 일은 다시 취소한다', () async {
    await putDaily();
    await store.putRow('tasks', reminderRow('t2', hour: 11));
    var done = false;
    notifier.onSchedule = () async {
      if (done) return;
      done = true;
      await store.putRow(
        'tasks',
        reminderRow('t2', hour: 11, status: 'completed'),
      );
    };
    await replan(store, 'user-a');
    expect(notifier.listed.values.map((n) => n.title).toSet(), {'할 일 t1'});
    expect(notifier.alarms, hasLength(3));
  });

  test('00 §8.1 S29 거는 동안 사용자가 바뀌면 자기가 건 것을 취소한다', () async {
    await putDaily();
    notifier.onSchedule = () async => storedUser = 'user-b';
    await replan(store, 'user-a');
    expect(notifier.listed, isEmpty);
    expect(notifier.alarms, isEmpty);
    expect(notifier.calls, isNot(contains('cancelAll')));
  });

  test('00 §8.1 S29 거는 동안 로그아웃하면 자기가 건 것을 취소한다', () async {
    await putDaily();
    notifier.onSchedule = () async =>
        store.setDeviceValue(deviceValueLoggedOut, '1');
    await replan(store, 'user-a');
    expect(notifier.listed, isEmpty);
  });

  for (final saved in ['America/New_York', 'Asia/Seoul', null]) {
    test('00 §8.4 S30 저장한 시간대 이름($saved)은 지금 시차가 맞을 때만 쓴다', () async {
      clock.setTo(DateTime.utc(2027, 6, 10, 12)); // 뉴욕 08:00
      await store.putRow('tasks', {
        ...reminderRow('t1', hour: 9),
        'time_zone': null,
        'is_floating': true,
      });
      if (saved != null) {
        await store.setDeviceValue(deviceValueTimeZone, saved);
      }
      await replan(store, 'user-a', offsetNow: const Duration(hours: -4));
      expect(notifier.listed.values.single.at, DateTime.utc(2027, 6, 10, 13));
    });
  }

  test('§5.10.3 [추정] 주기 작업도 놓친 것이 많으면 같은 규칙으로 묶고, 다시 돌아도 n 이 그대로다', () async {
    for (var i = 0; i < 60; i++) {
      await store.putRow(
        'tasks',
        reminderRow('t${'$i'.padLeft(2, '0')}', minute: i),
      );
    }
    await replan(store, 'user-a');
    notifier.dropAlarms();
    clock.setTo(seoul(13));

    for (var i = 0; i < 3; i++) {
      await replan(store, 'user-a');
    }
    expect(
      notifier.shown[(reminderMissedBundleId, null)]!.title,
      '놓친 할일 20개 더 있음',
    );
    expect(notifier.shown, hasLength(41));
    expect(notifier.dropped, isEmpty);
    expect(notifier.listed, isEmpty);
  });
}
