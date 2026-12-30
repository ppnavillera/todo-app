/// 맞추기를 부르는 객체 — 5C 계약 4·5장, plan-5c-check 3.4. 가짜 알림(`fake_notifier.dart`)으로 본다.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../support/reminder_bed.dart';

void main() {
  late ReminderBed bed;
  setUp(() => bed = ReminderBed());
  tearDown(() => bed.dispose());

  test('§5.10.3·B §4.1 세션이 시작하면 앞으로의 알림을 걸고, 저장·완료에 따라 다시 맞춘다', () async {
    await bed.put(reminderRow('t1'));
    bed.scheduler().start();
    await bed.drain();
    expect(bed.alarms, [('할 일 t1', seoul(10))]);

    await bed.put(reminderRow('t1', hour: 11, title: '새 제목'));
    await bed.drain();
    expect(bed.alarms, [('새 제목', seoul(11))]);

    await bed.put(reminderRow('t1', hour: 11, status: 'completed'));
    await bed.drain();
    expect(bed.alarms, isEmpty);
    expect(bed.notifier.listed, isEmpty);
  });

  test('B §4.1 K1 새 시작이면 목록에 있고 알람만 없는 것을 다시 건다', () async {
    await bed.put(reminderRow('t1'));
    final first = bed.scheduler()..start();
    await bed.drain();
    await first.stop();
    bed.notifier.dropAlarms();

    bed.scheduler().start();
    await bed.drain();
    expect(bed.alarms, [('할 일 t1', seoul(10))]);
  });

  test('B §4.1 K4 S10 한 건이 실패해도 나머지를 건다', () async {
    for (final id in ['t1', 't2', 't3']) {
      await bed.put(reminderRow(id, hour: 9 + int.parse(id.substring(1))));
    }
    bed.notifier.failTitle('할 일 t2');
    bed.scheduler().start();
    await bed.drain();
    expect(bed.alarms.map((a) => a.$1), ['할 일 t1', '할 일 t3']);
  });

  test('B §4.1 P3 S10 정확 권한 오류면 부정확으로 한 번 더 건다', () async {
    await bed.put(reminderRow('t1'));
    bed.notifier
      ..exactAllowed = false
      ..reportExact = true;
    bed.scheduler().start();
    await pumpEventQueue(); // 첫 맞추기만 본다
    expect(bed.notifier.listed.values.single.exact, isFalse);
    expect(
      bed.notifier.calls.where((c) => c.startsWith('schedule')),
      hasLength(2),
    );
  });

  test('B §4.1 P1 S27 알림 권한이 없어도 예약은 한다', () async {
    await bed.put(reminderRow('t1'));
    bed.notifier.notificationsAllowed = false;
    bed.scheduler().start();
    await bed.drain();
    expect(bed.alarms, hasLength(1));
  });

  test('B §4.1 S19 도는 중 두 번 요청해도 한 번만 더 돌고 마지막 상태가 남는다', () async {
    await bed.put(reminderRow('t1'));
    final gate = bed.notifier.gate = Completer<void>();
    final scheduler = bed.scheduler()..start();
    await pumpEventQueue();
    await bed.put(reminderRow('t1', hour: 9, minute: 30));
    unawaited(scheduler.request());
    await bed.put(reminderRow('t1', hour: 10, minute: 30));
    unawaited(scheduler.request());
    await pumpEventQueue();
    bed.notifier.gate = null;
    gate.complete();
    await pumpEventQueue(); // 시계를 넘기지 않는다: 부탁한 것만 돈다
    expect(bed.notifier.calls.where((c) => c == 'pending'), hasLength(2));
    expect(bed.alarms, [('할 일 t1', seoul(10, 30))]);
  });

  test('§5.10.3 S9 바로 띄우기 전에 다시 보아 이미 울렸으면 띄우지 않는다', () async {
    await bed.put(reminderRow('t1'));
    final first = bed.scheduler()..start();
    await bed.drain();
    await first.stop();
    final id = bed.notifier.listed.keys.single;
    bed.clock.setTo(seoul(10, 5));

    bed.notifier.calls.clear();
    final gate = bed.notifier.gate = Completer<void>();
    bed.scheduler().start(); // 첫 대기 목록 읽기에서 선다
    await pumpEventQueue();
    bed.notifier.fire(id);
    bed.notifier.gate = null;
    gate.complete();
    await bed.drain();

    expect(bed.notifier.alerts, [id]);
    expect(bed.notifier.shown, hasLength(1));
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3 S9 M12 둘이 함께 막 지난 것을 띄워도 소리는 한 번이고 하나만 남는다', () async {
    await bed.put(reminderRow('t1'));
    final first = bed.scheduler()..start();
    await bed.drain();
    await first.stop();
    final id = bed.notifier.listed.keys.single;
    bed.clock.setTo(seoul(10, 5));
    bed.notifier.dropAlarms();

    final gate = bed.notifier.gate = Completer<void>();
    bed.scheduler().start();
    bed.scheduler().start();
    await pumpEventQueue();
    bed.notifier.gate = null;
    gate.complete();
    await bed.drain();

    expect(bed.notifier.alerts, [id]);
    expect(bed.notifier.shown, hasLength(1));
    expect(bed.notifier.shown.values.single.body, isNull);
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3·Q172 허용 시간을 넘긴 것은 「놓친 할일」 하나로 띄우고 다시 띄우지 않는다', () async {
    await bed.put(reminderRow('t1'));
    final first = bed.scheduler()..start();
    await bed.drain();
    await first.stop();
    bed.notifier.dropAlarms();
    bed.clock.setTo(seoul(12));

    final second = bed.scheduler()..start();
    await bed.drain();
    await second.request();
    expect(bed.notifier.shown.values.single.body, '놓친 할일');
    expect(bed.notifier.alerts, hasLength(1));
    expect(bed.notifier.listed, isEmpty);
  });

  test('§5.10.3 M9 S11 앱을 내린 뒤 저장한 시각도 지연 없이 다시 건다', () async {
    await bed.put(reminderRow('t1'));
    final scheduler = bed.scheduler()..start();
    await bed.drain();
    scheduler.setBackground(true);
    await bed.put(reminderRow('t1', hour: 11));
    await pumpEventQueue(); // 시계는 넘기지 않는다
    expect(bed.alarms, [('할 일 t1', seoul(11))]);
  });

  test('§5.10.3 M9 앱을 내리면 모으느라 기다리던 것을 바로 한다', () async {
    await bed.put(reminderRow('t1'));
    final scheduler = bed.scheduler()..start();
    await bed.drain();
    await bed.put(reminderRow('t1', hour: 11));
    await pumpEventQueue();
    scheduler.setBackground(true);
    await pumpEventQueue();
    expect(bed.alarms, [('할 일 t1', seoul(11))]);
  });

  test('B §4.1 M6 S18 다른 사용자의 예약이 있으면 떠 있는 알림까지 지운다', () async {
    await bed.put(reminderRow('t1'));
    await bed.put(reminderRow('t2', hour: 11));
    final first = bed.scheduler()..start();
    await bed.drain();
    await first.stop();
    bed.notifier.fire(bed.notifier.listed.keys.first);
    await bed.harness.store.deleteRow('tasks', 't1');
    await bed.harness.store.deleteRow('tasks', 't2');

    bed.scheduler(userId: 'user-b').start();
    await bed.drain();
    expect(bed.notifier.listed, isEmpty);
    expect(bed.notifier.alarms, isEmpty);
    expect(bed.notifier.shown, isEmpty);
  });

  test('§1 A36 clear 는 도는 일이 걸기 전이어도 뒤에 남기지 않고 모두 지운다', () async {
    await bed.put(reminderRow('t1'));
    final gate = bed.notifier.gate = Completer<void>();
    final scheduler = bed.scheduler()..start();
    await pumpEventQueue();
    final cleared = scheduler.clear();
    bed.notifier.gate = null;
    gate.complete();
    await cleared;
    await bed.drain();
    expect(bed.notifier.listed, isEmpty);
    expect(bed.notifier.calls.where((c) => c.startsWith('schedule')), isEmpty);
    expect(bed.notifier.calls, contains('cancelAll'));
  });

  test('§1 M2 알림 쪽이 답하지 않아도 clear 는 상한 뒤에 끝난다', () async {
    final scheduler = bed.scheduler()..start();
    await bed.drain();
    bed.notifier.gate = Completer<void>();
    var done = false;
    unawaited(scheduler.clear().then((_) => done = true));
    await pumpEventQueue();
    expect(done, isFalse);
    bed.harness.scheduler.advance(const Duration(seconds: 30));
    await pumpEventQueue();
    expect(done, isTrue);
    bed.notifier.gate = null;
  });

  test('00 §8.4 X10 기기 시간대 이름 읽기가 답하지 않아도 끝없이 기다리지 않는다', () async {
    await bed.put(reminderRow('t1'));
    bed.scheduler().start(zoneReady: Completer<void>().future);
    await pumpEventQueue();
    expect(bed.alarms, isEmpty);
    await bed.drain(); // 상한을 넘긴다
    expect(bed.alarms, hasLength(1));
  });

  test('§5.10.3 E2 읽지 못한 일정의 예약은 지우지 않는다', () async {
    await bed.put(reminderRow('t1'));
    bed.scheduler().start();
    await bed.drain();
    await bed.put({...reminderRow('t1'), 'start_local': '읽을 수 없음'});
    await bed.drain();
    expect(bed.alarms, [('할 일 t1', seoul(10))]);
  });

  test('B §4.1 구간이 24시간인 곳(웹)은 그 안의 것만 걸고, 다시 맞추라는 알림에 뒤의 것이 들어온다', () async {
    bed.notifier.window = const Duration(hours: 24);
    await bed.put(reminderRow('t1'));
    await bed.put(reminderRow('t2', day: 12));
    bed.scheduler().start();
    await bed.drain();
    expect(bed.alarms.map((a) => a.$1), ['할 일 t1']);

    bed.clock.advance(const Duration(hours: 30));
    bed.notifier.tick();
    await bed.drain();
    expect(bed.alarms.map((a) => a.$1), contains('할 일 t2'));
  });
}
