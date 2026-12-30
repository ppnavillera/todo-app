/// 놓친 알림 묶기 (2026-12-30 사람 결정, 5C 기기 기록 A57). 가짜 알림은 안드로이드처럼 상한을 넘는 것을 말없이 버린다.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/reminder_scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/data/sync/background_replan.dart';

import '../support/fake_notifier.dart';
import '../support/memory_local_store.dart';
import '../support/reminder_bed.dart';

void main() {
  late ReminderBed bed;
  setUp(() => bed = ReminderBed());
  tearDown(() => bed.dispose());

  FakeNotification? bundle() =>
      bed.notifier.shown[(reminderMissedBundleId, null)];

  List<String> separate() => [
    for (final n in bed.notifier.shown.values)
      if (n.id != reminderMissedBundleId && n.body == '놓친 할일') n.title,
  ];

  String two(int i) => '$i'.padLeft(3, '0');

  /// [from]..[to] 번의 할 일을 [hour] 시부터 1분 간격으로 걸어 두고, 앱이 죽은 채 지나게 한다.
  Future<ReminderScheduler> missed(
    int from,
    int to, {
    int hour = 10,
    int after = 13,
  }) async {
    for (var i = from; i < to; i++) {
      await bed.put(reminderRow('t${two(i)}', hour: hour, minute: i - from));
    }
    final first = bed.scheduler()..start();
    await bed.drain();
    await first.stop();
    bed.notifier.dropAlarms();
    bed.clock.setTo(seoul(after));
    final again = bed.scheduler()..start();
    await bed.drain();
    return again;
  }

  Set<String> titles(int from, int to) => {
    for (var i = from; i < to; i++) '할 일 t${two(i)}',
  };

  test('§5.10.3 [추정] 놓친 것이 40건이면 모두 따로 띄우고 묶지 않는다', () async {
    await missed(0, 40);
    expect(separate(), hasLength(40));
    expect(bundle(), isNull);
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3 [추정] 60건이면 늦은 40건은 따로, 20건은 묶음 하나로 띄우고 예약을 정리한다', () async {
    await missed(0, 60);
    expect(separate().toSet(), titles(20, 60));
    expect(bundle()!.title, '놓친 할일 20개 더 있음');
    expect(bundle()!.body, isNull);
    expect(bundle()!.actions, isFalse);
    expect(bed.notifier.shown, hasLength(41));
    expect(bed.notifier.dropped, isEmpty);
    expect(bed.notifier.listed, isEmpty);
    final payload = MissedBundlePayload.tryParse(bundle()!.payload);
    expect(payload!.userId, 'user-a');
  });

  test('§5.10.3 여러 번 맞춰도(앱 켬·생명주기) 묶음은 하나이고 n 이 그대로다', () async {
    final scheduler = await missed(0, 60);
    final alerts = bed.notifier.alerts.length;
    for (var i = 0; i < 3; i++) {
      await scheduler.request();
      await scheduler.stop();
      bed.scheduler().start();
      await bed.drain();
    }
    expect(bundle()!.title, '놓친 할일 20개 더 있음');
    expect(bed.notifier.shown, hasLength(41));
    expect(bed.notifier.alerts.length, alerts);
  });

  test('§5.10.3 이미 떠 있는 알림과 묶음 머리까지 50개를 넘지 않고, 못 띄운 것은 예약에 남는다', () async {
    for (var i = 0; i < 30; i++) {
      await bed.notifier.show(id: 9000 + i, title: '떠 있음 $i');
    }
    await missed(0, 60);
    // 50 - 머리 1 - 떠 있던 30 = 19: 묶음 1 + 따로 18.
    expect(bed.notifier.dropped, isEmpty);
    expect(bed.notifier.shown, hasLength(49));
    expect(bundle()!.title, '놓친 할일 20개 더 있음');
    expect(separate().toSet(), titles(42, 60));
    expect({
      for (final n in bed.notifier.listed.values) n.title,
    }, titles(20, 42));

    // 사람이 알림을 지우면 남은 것이 다음 맞추기에 뜬다. 묶음의 n 은 그대로다.
    bed.notifier.shown.clear();
    bed.scheduler().start();
    await bed.drain();
    expect(separate().toSet(), titles(20, 42));
    expect(bundle(), isNull);
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3 자리가 없으면 아무것도 띄우지 않고 예약을 모두 남긴다', () async {
    for (var i = 0; i < 49; i++) {
      await bed.notifier.show(id: 9000 + i, title: '떠 있음 $i');
    }
    await missed(0, 60);
    expect(bed.notifier.shown, hasLength(49));
    expect(bed.notifier.dropped, isEmpty);
    expect(bed.notifier.listed, hasLength(60));
  });

  test('§5.10.3 묶음이 떠 있는 동안 또 40건을 넘게 놓치면 같은 묶음의 n 이 더해진다', () async {
    final scheduler = await missed(0, 45);
    expect(bundle()!.title, '놓친 할일 5개 더 있음');
    await scheduler.stop();
    // 따로 뜬 것만 지우고 묶음은 남긴다.
    bed.notifier.shown.removeWhere(
      (key, _) => key.$1 != reminderMissedBundleId,
    );
    await missed(100, 143, hour: 14, after: 16);
    expect(bundle()!.title, '놓친 할일 8개 더 있음');
    expect(bed.notifier.shown, hasLength(41));
  });

  test('§5.10.3 지운 묶음의 수는 다음 묶음에 더하지 않는다', () async {
    final scheduler = await missed(0, 45);
    await scheduler.stop();
    bed.notifier.shown.clear();
    await missed(100, 143, hour: 14, after: 16);
    expect(bundle()!.title, '놓친 할일 3개 더 있음');
  });

  test('§5.10.3 묶음을 못 띄우면 따로 것도 띄우지 않고 예약을 모두 남겨 다음에 처음부터 나눈다', () async {
    bed.notifier.failOnShow.add(reminderMissedBundleId);
    final scheduler = await missed(0, 60);
    expect(bed.notifier.shown, isEmpty);
    expect(bed.notifier.listed, hasLength(60));

    bed.notifier.failOnShow.clear();
    await scheduler.request();
    expect(bundle()!.title, '놓친 할일 20개 더 있음');
    expect(separate().toSet(), titles(20, 60));
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3 묶음 띄우기가 상한 안에 끝나지 않으면 예약을 남긴다', () async {
    bed.notifier.hangOnShow.add(reminderMissedBundleId);
    final scheduler = await missed(0, 60);
    await Future<void>.delayed(
      reminderBundleCallTimeout + const Duration(milliseconds: 300),
    );
    await bed.drain();
    expect(bed.notifier.shown, isEmpty);
    expect(bed.notifier.listed, hasLength(60));

    bed.notifier.hangOnShow.clear();
    await scheduler.request();
    expect(bundle()!.title, '놓친 할일 20개 더 있음');
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3 예약 지우기가 실패해 남은, 묶음에 센 것은 따로 띄우지 않는다', () async {
    bed.notifier.failPendingCancel = true;
    final scheduler = await missed(0, 60);
    expect(bundle()!.title, '놓친 할일 20개 더 있음');
    bed.notifier.failPendingCancel = false;
    bed.notifier.shown.removeWhere(
      (key, _) => key.$1 != reminderMissedBundleId,
    );
    await scheduler.request();
    expect(bundle()!.title, '놓친 할일 20개 더 있음');
    expect(separate().toSet().intersection(titles(0, 20)), isEmpty);
    expect(
      {
        for (final n in bed.notifier.listed.values) n.title,
      }.intersection(titles(0, 20)),
      isEmpty,
    );
  });

  test('§5.11.7 지우는 중인 할 일은 묶음의 n 에 들지 않는다', () async {
    for (var i = 0; i < 60; i++) {
      await bed.put(reminderRow('t${two(i)}', minute: i));
    }
    final first = bed.scheduler()..start();
    await bed.drain();
    await first.stop();
    bed.notifier.dropAlarms();
    bed.clock.setTo(seoul(13));
    ReminderScheduler(
      notifier: bed.notifier,
      store: bed.harness.store,
      userId: 'user-a',
      clock: bed.clock,
      scheduler: bed.harness.scheduler,
      timeZones: bed.zones,
      hidden: (_) => {'t000', 't001', 't002'},
    ).start();
    await bed.drain();
    expect(bundle()!.title, '놓친 할일 17개 더 있음');
  });

  test('§5.10.3 상한이 없는 곳(웹)은 묶지 않는다', () async {
    bed.notifier.limited = false;
    await missed(0, 60);
    expect(bundle(), isNull);
    expect(separate(), hasLength(60));
  });

  test('§5.10.3 떠 있는 것을 읽지 못하면 그번에는 놓친 것을 띄우지 않고 예약에 남긴다', () async {
    bed.notifier.failActive = true;
    final scheduler = await missed(0, 60);
    expect(bed.notifier.shown, isEmpty);
    expect(bed.notifier.listed, hasLength(60));

    bed.notifier.failActive = false;
    await scheduler.request();
    expect(bundle()!.title, '놓친 할일 20개 더 있음');
    expect(separate(), hasLength(40));
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3 따로 띄우기가 실패한 것은 예약에 남아 다음에 뜬다', () async {
    await bed.put(reminderRow('t000', minute: 0));
    await bed.put(reminderRow('t001', minute: 1));
    final first = bed.scheduler()..start();
    await bed.drain();
    await first.stop();
    bed.notifier.dropAlarms();
    bed.notifier.failOnShow.add(
      bed.notifier.listed.values.firstWhere((n) => n.title == '할 일 t000').id,
    );
    bed.clock.setTo(seoul(13));
    final again = bed.scheduler()..start();
    await bed.drain();
    expect(separate(), ['할 일 t001']);
    expect([for (final n in bed.notifier.listed.values) n.title], ['할 일 t000']);

    bed.notifier.failOnShow.clear();
    await again.request();
    expect(separate().toSet(), titles(0, 2));
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3 따로 띄운 뒤 예약을 못 지우면 다음에 다시 띄운다 (떠 있으면 소리 없이 바뀜)', () async {
    bed.notifier.failPendingCancel = true;
    final scheduler = await missed(0, 1);
    expect(separate(), ['할 일 t000']);
    expect(bed.notifier.listed, hasLength(1));
    final alerts = bed.notifier.alerts.length;

    bed.notifier.failPendingCancel = false;
    await scheduler.request();
    expect(bed.notifier.shown, hasLength(1));
    expect(bed.notifier.alerts, hasLength(alerts));
    expect(bed.notifier.listed, isEmpty);
  });

  // 잠금이 있으면(실제 DB) 주기 작업의 묶기가 앱 것 뒤에 서고, 없어도 그 안에서 다시 읽어 합치므로 n 이 같다.
  for (final locked in [true, false]) {
    test(
      '§5.10.3 주기 작업이 떠 있는 것을 읽은 뒤 앱이 묶고 예약을 지우는 중에 이어가도 n 이 줄지 않는다 (트랜잭션 잠금 $locked)',
      () async {
        if (!locked) {
          await bed.dispose();
          bed = ReminderBed(store: MemoryLocalStore());
        }
        for (var i = 0; i < 60; i++) {
          await bed.put(reminderRow('t${two(i)}', minute: i));
        }
        Future<void> replan() => replanReminders(
          store: bed.harness.store,
          userId: 'user-a',
          notifier: bed.notifier,
          clock: bed.clock,
          currentUserId: () async => 'user-a',
          offsetNow: const Duration(hours: 9),
          missedBody: '놓친 할일',
        );
        await replan();
        bed.notifier.dropAlarms();
        bed.clock.setTo(seoul(13));

        final periodicRead = Completer<void>();
        final periodicGo = Completer<void>();
        final appHalfway = Completer<void>();
        final appGo = Completer<void>();
        var actives = 0;
        var cancels = 0;
        bed.notifier.after = (call) async {
          if (call == 'active' && ++actives == 1) {
            periodicRead.complete();
            await periodicGo.future;
          } else if (call == 'cancel' && ++cancels == 10) {
            appHalfway.complete();
            await appGo.future;
          }
        };
        final periodic = replan();
        await periodicRead.future;
        bed.scheduler().start();
        await appHalfway.future;
        // 앱은 예약 10건을 지운 채 서 있다.
        periodicGo.complete();
        await pumpEventQueue(times: 200);
        appGo.complete();
        await periodic;
        await bed.drain();

        expect(bundle()!.title, '놓친 할일 20개 더 있음');
        expect(bed.notifier.listed, isEmpty);
        expect(bed.notifier.dropped, isEmpty);
        // 메모리 저장소의 닫기는 끝나지 않는다: tearDown 이 닫을 것을 새것으로 바꾼다.
        if (!locked) {
          bed = ReminderBed();
        }
      },
    );
  }

  test('§5.10.3 policies 의 [추정] 값', () {
    expect(reminderMissedSeparateMax, 40);
    expect(reminderActiveMax, 50);
  });
}
