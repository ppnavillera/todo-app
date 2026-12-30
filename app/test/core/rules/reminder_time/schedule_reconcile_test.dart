// 예약 맞추기 규칙 (plan-5c 4.1, plan-5c-check 3.2 의 S1~S8). Chrome 에서도 돈다.
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_plan.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/fake_notifier.dart';
import '../../../support/zones.dart';

ReminderSource task(
  String id, {
  String start = '2027-06-10T09:00',
  String? due,
  String? title,
  List<String> reminders = const ['TRIGGER:PT0S'],
  String? rule,
  int status = 0,
  bool deleted = false,
  bool note = false,
  bool floating = false,
  String? zone,
}) => ReminderSource(
  taskId: id,
  title: title ?? id,
  reminders: reminders,
  date: DateSpec(
    start: parseWall(start),
    due: due == null ? null : parseWall(due),
  ),
  rule: rule,
  status: status,
  deleted: deleted,
  isNote: note,
  isFloating: floating,
  timeZone: zone,
);

/// 계산이 실패하는 할 일.
final ReminderSource broken = ReminderSource(
  taskId: 'broken',
  title: 'broken',
  reminders: const ['TRIGGER:P1D'],
  date: DateSpec(start: DateTime.utc(275760, 9, 13)),
);

/// [zone] 의 벽시계 [wall] 에 맞춘다.
ReminderReconciliation run(
  tz.Location zone,
  String wall, {
  required List<ReminderSource> sources,
  List<PendingReminder> pending = const [],
  bool exact = true,
  bool freshStart = false,
  String userId = 'user-a',
}) => reconcileReminders(
  sources: sources,
  pending: pending,
  now: instantOf(parseWall(wall), zone).toUtc(),
  deviceZone: zone,
  userId: userId,
  exact: exact,
  freshStart: freshStart,
);

/// 맞춘 결과의 예약이 그대로 걸린 대기 목록.
List<PendingReminder> pendingOf(ReminderReconciliation result) => [
  for (final r in result.schedule)
    PendingReminder(id: r.id, title: r.title, payload: r.payload.encode()),
];

/// 당일 07:00 에 [sources] 를 처음 건 대기 목록.
List<PendingReminder> booked(
  tz.Location zone,
  List<ReminderSource> sources, {
  bool exact = true,
  String at = '2027-06-10T07:00',
}) => pendingOf(run(zone, at, sources: sources, exact: exact));

void expectNothing(ReminderReconciliation r, {String? reason}) {
  expect(r.cancel, isEmpty, reason: reason);
  expect(r.schedule, isEmpty, reason: reason);
  expect(r.show, isEmpty, reason: reason);
}

void main() {
  forEachZone('§5.10.3·B §4.1 예약 맞추기', (zone, zoneName) {
    test('§5.10.3·B §4.1 빈 대기 목록이면 계획을 모두 건다 (가까운 것부터)', () {
      final r = run(
        zone,
        '2027-06-10T07:00',
        sources: [
          task('b', start: '2027-06-10T10:00'),
          task('a'),
        ],
      );
      expect([for (final s in r.schedule) s.payload.taskId], ['a', 'b']);
      expect(r.cancel, isEmpty);
      expect(r.show, isEmpty);
      final p = r.schedule.first.payload;
      expect(p.userId, 'user-a');
      expect(p.occurrenceStart, parseWall('2027-06-10T09:00'));
      expect(p.at, instantOf(parseWall('2027-06-10T09:00'), zone).toUtc());
      expect(p.at.isUtc, isTrue);
      expect(p.exact, isTrue);
    });

    test('§5.11.6 「완료」 단추는 반복이 아닌 할 일에만 (노트·반복에는 없다)', () {
      final r = run(
        zone,
        '2027-06-10T07:00',
        sources: [
          task('plain'),
          task('note', note: true),
          task('repeat', rule: 'RRULE:FREQ=DAILY;COUNT=1'),
        ],
      );
      expect(
        {for (final s in r.schedule) s.payload.taskId: s.payload.actions},
        {'plain': true, 'note': false, 'repeat': false},
      );
    });

    test('§5.10.3 S1 부정확 알람이 늦는 동안 맞춰도 지우지 않는다', () {
      final pending = booked(zone, [task('t1')], exact: false);
      expectNothing(
        run(
          zone,
          '2027-06-10T09:20',
          sources: [task('t1')],
          pending: pending,
          exact: false,
        ),
      );
    });

    test('§5.10.3 S2 허용 시간의 경계: 정확 15분, 부정확 60분', () {
      for (final (exact, keep, missed) in [
        (true, '2027-06-10T09:15', '2027-06-10T09:16'),
        (false, '2027-06-10T10:00', '2027-06-10T10:01'),
      ]) {
        final pending = booked(zone, [task('t1')], exact: exact);
        expectNothing(
          run(
            zone,
            keep,
            sources: [task('t1')],
            pending: pending,
            exact: exact,
          ),
          reason: keep,
        );
        final r = run(
          zone,
          missed,
          sources: [task('t1')],
          pending: pending,
          exact: exact,
        );
        expect(r.cancel, [pending.single.id], reason: missed);
        expect(r.show.single.id, pending.single.id);
        expect(r.show.single.kind, ImmediateReminderKind.missed);
        expect(r.schedule, isEmpty);
      }
    });

    test('§5.10.3 허용 시간은 걸 때의 방식을 따른다 (지금 권한이 아니다)', () {
      final pending = booked(zone, [task('t1')], exact: false);
      expectNothing(
        run(
          zone,
          '2027-06-10T09:40',
          sources: [task('t1')],
          pending: pending,
          exact: true,
        ),
      );
    });

    test('B §4.1 S3 새 시작이면 대기 목록에 있어도 모두 다시 건다', () {
      final sources = [task('t1'), task('t2', start: '2027-06-11T09:00')];
      final pending = booked(zone, sources);
      expectNothing(
        run(zone, '2027-06-10T07:30', sources: sources, pending: pending),
      );
      final r = run(
        zone,
        '2027-06-10T07:30',
        sources: sources,
        pending: pending,
        freshStart: true,
      );
      expect(r.schedule.length, 2);
      expect(r.cancel, isEmpty);
      expect(r.show, isEmpty);
    });

    test('§5.10.3 S4 새 시작인데 막 지난 것은 보통 알림으로 한 번', () {
      final pending = booked(zone, [task('t1')], exact: false);
      final first = run(
        zone,
        '2027-06-10T09:20',
        sources: [task('t1')],
        pending: pending,
        exact: false,
        freshStart: true,
      );
      expect(first.cancel, [pending.single.id]);
      expect(first.show.single.id, pending.single.id);
      expect(first.show.single.kind, ImmediateReminderKind.normal);
      expect(first.schedule, isEmpty);
      // 띄우면 대기 목록에서 빠진다.
      expectNothing(
        run(
          zone,
          '2027-06-10T09:21',
          sources: [task('t1')],
          exact: false,
          freshStart: true,
        ),
      );
    });

    test('§5.10.3 S5 시점·제목·방식·단추 가운데 하나만 달라도 다시 건다', () {
      final pending = booked(zone, [task('t1')]).single;
      final payload = ReminderPayload.tryParse(pending.payload)!;
      PendingReminder changed({String? title, ReminderPayload? p}) =>
          PendingReminder(
            id: pending.id,
            title: title ?? pending.title,
            payload: (p ?? payload).encode(),
          );
      for (final (name, entry) in [
        (
          'at',
          changed(
            p: payload.copyWith(
              at: payload.at.add(const Duration(minutes: 30)),
            ),
          ),
        ),
        ('title', changed(title: 'old')),
        ('exact', changed(p: payload.copyWith(exact: false))),
        ('actions', changed(p: payload.copyWith(actions: false))),
      ]) {
        final r = run(
          zone,
          '2027-06-10T07:30',
          sources: [task('t1')],
          pending: [entry],
        );
        expect(r.schedule.map((s) => s.id), [pending.id], reason: name);
        expect(r.cancel, isEmpty, reason: name);
      }
      expectNothing(
        run(
          zone,
          '2027-06-10T07:30',
          sources: [task('t1')],
          pending: [pending],
        ),
      );
    });

    test('§5.10.3 시각을 바꾸면 옛 ID 는 취소하고 새 것을 건다', () {
      final pending = booked(zone, [task('t1')]);
      final r = run(
        zone,
        '2027-06-10T07:30',
        sources: [task('t1', start: '2027-06-10T10:00')],
        pending: pending,
      );
      expect(r.cancel, [pending.single.id]);
      expect(r.schedule.single.id, isNot(pending.single.id));
    });

    test('§5.10.3 S7 완료·삭제·날짜 변경·알림 삭제는 취소, 계산에 실패한 할 일은 그대로', () {
      final before = [
        task('done'),
        task('gone'),
        task('moved'),
        task('silent'),
      ];
      final after = [
        task('done', status: 2),
        task('gone', deleted: true),
        task('moved', start: '2027-06-12T09:00'),
        task('silent', reminders: const []),
        broken,
      ];
      final four = booked(zone, before);
      final failedEntry = PendingReminder(
        id: 7,
        title: 'broken',
        payload: ReminderPayload(
          userId: 'user-a',
          taskId: 'broken',
          occurrenceStart: parseWall('2027-06-10T09:00'),
          at: instantOf(parseWall('2027-06-10T09:00'), zone).toUtc(),
          exact: true,
          actions: true,
        ).encode(),
      );
      for (final now in ['2027-06-10T07:30', '2027-06-10T11:00']) {
        for (final fresh in [false, true]) {
          final r = run(
            zone,
            now,
            sources: after,
            pending: [...four, failedEntry],
            freshStart: fresh,
          );
          expect(r.cancel.toSet(), {
            for (final p in four) p.id,
          }, reason: '$now $fresh');
          expect(r.show, isEmpty, reason: '$now $fresh');
        }
      }
    });

    test('§5.10.3 소스에서 없어진 할 일(영구 삭제)의 예약은 취소한다', () {
      final pending = booked(zone, [task('t1')]);
      for (final now in ['2027-06-10T07:30', '2027-06-10T11:00']) {
        final r = run(zone, now, sources: const [], pending: pending);
        expect(r.cancel, [pending.single.id]);
        expect(r.show, isEmpty);
      }
    });

    test('§5.10.5 반복의 지난 회차도 유효하면 놓친 것이다 (다음 회차는 그대로 건다)', () {
      final daily = task('r', rule: 'RRULE:FREQ=DAILY');
      final pending = booked(zone, [daily]);
      final r = run(
        zone,
        '2027-06-10T11:00',
        sources: [daily],
        pending: pending,
      );
      expect(
        r.show.single.payload.occurrenceStart,
        parseWall('2027-06-10T09:00'),
      );
      expect(r.show.single.kind, ImmediateReminderKind.missed);
      expect(r.cancel, [r.show.single.id]);
      // 대기 3건 가운데 11·12일은 그대로이고 13일이 새로 들어온다.
      expect(
        [for (final s in r.schedule) formatWall(s.payload.occurrenceStart)],
        ['2027-06-13T09:00'],
      );
    });

    test('B §4.1 ID 를 다시 만든 알림도 지난 뒤에 유효로 본다 (겹치던 상대가 없어져도)', () {
      // c59574·c98450 은 이 시각에서 아래 28비트가 같다 (schedule_plan_test).
      final pair = [task('c59574'), task('c98450')];
      final pending = booked(zone, pair);
      final second = pending.last;
      final only = pair.firstWhere(
        (s) => s.taskId == ReminderPayload.tryParse(second.payload)!.taskId,
      );
      final r = run(
        zone,
        '2027-06-10T11:00',
        sources: [only],
        pending: [second],
      );
      expect(r.show.single.id, second.id);
    });

    test('B §4.1 S8 사용자 ID 가 다르거나 읽지 못하는 payload 는 취소, 옛 판은 읽는다', () {
      final at = instantOf(parseWall('2027-06-10T09:00'), zone).toUtc();
      final other = PendingReminder(
        id: 1,
        title: 't1',
        payload: ReminderPayload(
          userId: 'user-b',
          taskId: 't1',
          occurrenceStart: parseWall('2027-06-10T09:00'),
          at: at,
          exact: true,
          actions: true,
        ).encode(),
      );
      const junk = PendingReminder(id: 2, title: 'x', payload: '{oops');
      const empty = PendingReminder(id: 3, title: 'x');
      final old = PendingReminder(
        id: 4,
        title: 't1',
        payload:
            '{"u":"user-a","t":"t1","o":"2027-06-10T09:00",'
            '"at":${at.millisecondsSinceEpoch}}',
      );
      final r = run(
        zone,
        '2027-06-10T11:00',
        sources: [task('t1')],
        pending: [other, junk, empty, old],
      );
      expect(r.cancel.toSet(), {1, 2, 3, 4});
      expect(r.show.single.id, 4);
      expect(r.show.single.kind, ImmediateReminderKind.missed);
    });

    test('§5.10.3 놓친 알림의 제목은 지금 제목이고, 여러 건이면 시각 순서다', () {
      final sources = [task('late', start: '2027-06-10T09:30'), task('early')];
      final pending = booked(zone, sources);
      final r = run(
        zone,
        '2027-06-10T12:00',
        sources: [
          task('late', start: '2027-06-10T09:30', title: 'new'),
          task('early'),
        ],
        pending: pending,
      );
      expect([for (final s in r.show) s.title], ['early', 'new']);
    });
  });

  group('00 §8.4 시간대', () {
    setUpAll(initZones);

    test('00 §8.4 S6 시간대가 바뀌어 같은 ID 가 앞에 있으면 놓친 것이 아니라 다시 건다', () {
      final floating = [task('t1', floating: true)];
      final pending = booked(zoneOf(seoul), floating);
      final r = reconcileReminders(
        sources: floating,
        pending: pending,
        now: DateTime.utc(2027, 6, 10, 1, 30),
        deviceZone: zoneOf(newYork),
        userId: 'user-a',
        exact: true,
        freshStart: false,
      );
      expect(r.schedule.single.id, pending.single.id);
      expect(r.schedule.single.payload.at, DateTime.utc(2027, 6, 10, 13));
      expect(r.show, isEmpty);
      expect(r.cancel, isEmpty);
    });
  });

  group('검토(2026-12-29)에서 나온 길', () {
    setUpAll(initZones);

    ReminderReconciliation at(
      DateTime now,
      List<ReminderSource> sources,
      List<PendingReminder> pending, {
      String device = seoul,
      bool exact = false,
      bool freshStart = false,
    }) => reconcileReminders(
      sources: sources,
      pending: pending,
      now: now,
      deviceZone: zoneOf(device),
      userId: 'user-a',
      exact: exact,
      freshStart: freshStart,
    );

    test('00 §8.4 기기 시간대가 바뀌어도 아직 안 울린 지난 알림은 취소하지 않는다', () {
      final floating = [task('t1', floating: true)];
      // 뉴욕의 09:00 = 13:00Z.
      final pending = booked(zoneOf(newYork), floating, exact: false);
      final late20 = DateTime.utc(2027, 6, 10, 13, 20);
      final late120 = DateTime.utc(2027, 6, 10, 15);
      expectNothing(at(late20, floating, pending));
      expect(
        at(late20, floating, pending, freshStart: true).show.single.kind,
        ImmediateReminderKind.normal,
      );
      for (final fresh in [false, true]) {
        final r = at(late120, floating, pending, freshStart: fresh);
        expect(r.show.single.kind, ImmediateReminderKind.missed);
      }
    });

    test('§5.10.3 새 시작이어도 허용 시간을 넘기면 놓친 것이다', () {
      final pending = booked(zoneOf(seoul), [task('t1')], exact: false);
      final r = at(
        DateTime.utc(2027, 6, 10, 2),
        [task('t1')],
        pending,
        freshStart: true,
      );
      expect(r.show.single.kind, ImmediateReminderKind.missed);
    });

    test('§5.10.3 정확으로 건 것은 지금 권한이 없어도 15분이다', () {
      final pending = booked(zoneOf(seoul), [task('t1')]);
      final r = at(DateTime.utc(2027, 6, 10, 0, 30), [task('t1')], pending);
      expect(r.show.single.kind, ImmediateReminderKind.missed);
    });

    test('§5.10.3 놓친 것은 대기 목록의 순서와 상관없이 시각 순서다', () {
      final sources = [task('late', start: '2027-06-10T09:30'), task('early')];
      final pending = booked(zoneOf(seoul), sources);
      final r = at(
        DateTime.utc(2027, 6, 10, 3),
        sources,
        pending.reversed.toList(),
      );
      expect([for (final s in r.show) s.title], ['early', 'late']);
    });

    test('§5.10.5 같은 시점의 다른 회차가 남아 있어도 없앤 회차의 예약은 취소한다', () {
      ReminderSource daily({List<DateTime> exDates = const []}) =>
          ReminderSource(
            taskId: 'r',
            title: 'r',
            reminders: const ['TRIGGER:PT0S', 'TRIGGER:-P1D'],
            date: DateSpec(start: parseWall('2027-06-10T09:00')),
            rule: 'RRULE:FREQ=DAILY',
            exDates: exDates,
          );
      final pending = booked(zoneOf(seoul), [daily()]);
      final removed = pending.singleWhere((p) {
        final x = ReminderPayload.tryParse(p.payload)!;
        return x.occurrenceStart == parseWall('2027-06-11T09:00') &&
            x.at == DateTime.utc(2027, 6, 11);
      });
      final r = at(DateTime.utc(2027, 6, 11, 3), [
        daily(exDates: [parseWall('2027-06-11')]),
      ], pending);
      expect(r.cancel, contains(removed.id));
      expect([for (final s in r.show) s.id], isNot(contains(removed.id)));
    });

    test('§5.11.6 바로 띄우는 알림의 「완료」 단추는 지금의 할 일을 따른다', () {
      final pending = booked(zoneOf(seoul), [task('t1')]);
      for (final changed in [
        task('t1', note: true),
        task('t1', rule: 'RRULE:FREQ=DAILY'),
      ]) {
        final r = at(DateTime.utc(2027, 6, 10, 2), [changed], pending);
        expect(r.show.single.payload.actions, isFalse);
      }
    });

    test('B §4.1 겹치던 앞의 것이 울린 뒤에도 뒤의 것은 다시 만든 ID 를 지킨다', () {
      final pair = [task('a134355'), task('b1896', start: '2027-06-10T10:00')];
      final pending = booked(zoneOf(seoul), pair);
      final second = pending.last;
      // a 는 울려서 대기 목록에 없다.
      final r = at(DateTime.utc(2027, 6, 10, 0, 5), pair, [
        second,
      ], exact: true);
      expectNothing(r);
    });

    test('B §4.1 늦게 대기 중인 알림의 ID 를 다른 알림이 덮지 않는다', () {
      // a104036 09:00 과 b5268 10:00 은 ID 31비트가 같다.
      final pair = [task('a104036'), task('b5268', start: '2027-06-10T10:00')];
      final first = booked(zoneOf(seoul), [pair.first]).single;
      final r = at(DateTime.utc(2027, 6, 10, 0, 5), pair, [first], exact: true);
      expect(r.schedule.single.payload.taskId, 'b5268');
      expect(r.schedule.single.id, isNot(first.id));
      expect(r.cancel, isEmpty);
    });
  });

  group('§5.10.3 · 00 §8.4 5C-1 결정(2026-12-29): 시간대를 옮겨 이미 지난 벽시계', () {
    setUpAll(initZones);

    final floating = [task('t1', floating: true)];
    // 뉴욕에서 건 09:00 = 13:00Z. 서울의 09:00 = 00:00Z.
    List<PendingReminder> inNewYork() => booked(zoneOf(newYork), floating);

    ReminderReconciliation inSeoul(
      DateTime now,
      List<PendingReminder> pending, {
      List<ReminderSource>? sources,
      bool freshStart = false,
    }) => reconcileReminders(
      sources: sources ?? floating,
      pending: pending,
      now: now,
      deviceZone: zoneOf(seoul),
      userId: 'user-a',
      exact: true,
      freshStart: freshStart,
    );

    test('5C-1 옛 알람이 아직 앞이어도 새 시간대로 지났으면 놓친 할일로 한 번 띄운다', () {
      final pending = inNewYork();
      for (final fresh in [false, true]) {
        // 서울 09:01 과 14:00. 허용 시간 안이어도 놓친 것이다.
        for (final now in [
          DateTime.utc(2027, 6, 10, 0, 1),
          DateTime.utc(2027, 6, 10, 5),
        ]) {
          final r = inSeoul(now, pending, freshStart: fresh);
          expect(r.show.single.kind, ImmediateReminderKind.missed);
          expect(r.show.single.id, pending.single.id);
          expect(r.cancel, [pending.single.id]);
          expect(r.schedule, isEmpty);
        }
      }
    });

    test('5C-1 띄운 뒤에는 옛 알람도 다음 맞추기도 다시 울리지 않는다', () async {
      var now = DateTime.utc(2027, 6, 10, 5);
      final device = FakeNotifier(now: () => DateTime.utc(2027, 6, 9, 22));
      final old = inNewYork().single;
      await device.schedule(
        id: old.id,
        title: old.title,
        at: ReminderPayload.tryParse(old.payload)!.at,
        payload: old.payload,
      );
      device.now = () => now;

      Future<ReminderReconciliation> reconcile() async {
        final r = inSeoul(now, [
          for (final e in await device.pending())
            PendingReminder(id: e.id, title: e.title, payload: e.payload),
        ]);
        for (final id in r.cancel) {
          await device.cancel(id);
        }
        for (final s in r.schedule) {
          await device.schedule(
            id: s.id,
            title: s.title,
            at: s.payload.at,
            payload: s.payload.encode(),
          );
        }
        for (final s in r.show) {
          await device.show(id: s.id, title: s.title);
        }
        return r;
      }

      await reconcile();
      expectNothing(await reconcile());
      now = DateTime.utc(2027, 6, 10, 13); // 옛 알람의 시각.
      device.fire(old.id);
      expectNothing(await reconcile());
      expect(device.alerts, [old.id]);
    });

    test('5C-1 완료한 할 일은 띄우지 않고 지우기만 한다', () {
      final pending = inNewYork();
      final r = inSeoul(
        DateTime.utc(2027, 6, 10, 5),
        pending,
        sources: [task('t1', floating: true, status: 2)],
      );
      expect(r.cancel, [pending.single.id]);
      expect(r.show, isEmpty);
    });

    test('5C-1 새 시간대로도 아직 앞이면 띄우지 않고 새 시점에 다시 건다', () {
      final pending = inNewYork();
      final r = inSeoul(DateTime.utc(2027, 6, 9, 23), pending);
      expect(r.show, isEmpty);
      expect(r.schedule.single.payload.at, DateTime.utc(2027, 6, 10));
    });

    test('5C-1 놓친 것은 지금 시간대의 지난 시각 순서이고 그 시점을 싣는다', () {
      final sources = [
        task('a', floating: true),
        task('b', start: '2027-06-10T12:00', zone: seoul),
      ];
      final pending = booked(zoneOf(newYork), sources, at: '2027-06-09T07:00');
      final r = inSeoul(
        DateTime.utc(2027, 6, 10, 5),
        pending,
        sources: sources,
      );
      expect([for (final s in r.show) s.payload.taskId], ['a', 'b']);
      expect(r.show.first.payload.at, DateTime.utc(2027, 6, 10));
    });

    test('5C-1 시간대를 고정한 할 일의 시간대를 고친 것은 놓친 것이 아니다', () {
      final pending = booked(zoneOf(seoul), [
        task('t1', zone: newYork),
      ], at: '2027-06-10T07:00');
      final r = inSeoul(
        DateTime.utc(2027, 6, 10, 5),
        pending,
        sources: [task('t1', zone: seoul)],
      );
      expect(r.cancel, [pending.single.id]);
      expect(r.show, isEmpty);
    });

    test('5C-1 새 시간대의 울릴 시각 정각이면 놓친 것이다', () {
      final r = inSeoul(DateTime.utc(2027, 6, 10), inNewYork());
      expect(r.show.single.kind, ImmediateReminderKind.missed);
    });

    test('5C-1 띄우는 알림의 ID 는 새 알림이 덮지 않는다', () {
      // a104036 과 b5268 은 ID 31비트가 같다.
      final first = task('a104036', floating: true);
      final pending = booked(zoneOf(newYork), [first]);
      final r = inSeoul(
        DateTime.utc(2027, 6, 10, 0, 5),
        pending,
        sources: [
          first,
          task('b5268', start: '2027-06-10T10:00', floating: true),
        ],
      );
      expect(r.show.single.payload.taskId, 'a104036');
      expect(r.schedule.single.payload.taskId, 'b5268');
      expect(r.schedule.single.id, isNot(pending.single.id));
    });

    test('5C-1 고정 시간대를 「기기 시간대 따름」으로 고친 것은 놓친 것이 아니다', () {
      final pending = booked(zoneOf(seoul), [
        task('t1', zone: newYork),
      ], at: '2027-06-10T07:00');
      final r = inSeoul(
        DateTime.utc(2027, 6, 10, 5),
        pending,
        sources: [task('t1', floating: true)],
      );
      expect(r.cancel, [pending.single.id]);
      expect(r.show, isEmpty);
    });

    test('5C-1 모르는 시간대 이름은 기기를 따르는 것이라 놓친 것이다', () {
      final sources = [task('t1', zone: 'Nowhere/City')];
      final r = inSeoul(
        DateTime.utc(2027, 6, 10, 5),
        booked(zoneOf(newYork), sources),
        sources: sources,
      );
      expect(r.show.single.kind, ImmediateReminderKind.missed);
    });
  });
}
