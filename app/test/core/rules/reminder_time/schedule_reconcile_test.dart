// 예약 맞추기 규칙 (plan-5c 4.1, plan-5c-check 3.2 의 S1~S8). Chrome 에서도 돈다.
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_plan.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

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
}
