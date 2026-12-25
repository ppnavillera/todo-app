import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/reminder_time/reminder_time.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_plan.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/zones.dart';

DateTime w(String text) => parseWall(text);

ReminderSource source(
  String id, {
  String start = '2027-06-10T09:00',
  String? due,
  bool allDay = false,
  List<String> reminders = const ['TRIGGER:PT0S'],
  String? rule,
  String? basis,
  String? timeZone,
  bool floating = false,
  int status = 0,
  bool deleted = false,
  bool note = false,
  List<DateTime> exDates = const [],
}) => ReminderSource(
  taskId: id,
  title: id,
  reminders: reminders,
  date: DateSpec(
    start: w(start),
    due: due == null ? null : w(due),
    isAllDay: allDay,
  ),
  rule: rule,
  basis: basis,
  timeZone: timeZone,
  isFloating: floating,
  status: status,
  deleted: deleted,
  isNote: note,
  exDates: exDates,
);

void main() {
  forEachZone('§5.10.5·B §4.1 알림 예약 계획', (zone, zoneName) {
    List<PlannedReminder> plan(
      List<ReminderSource> sources, {
      String now = '2027-06-10T07:00',
      Duration window = reminderScheduleWindow,
      int maxCount = reminderScheduleMaxCount,
    }) => planReminders(
      sources: sources,
      now: instantOf(w(now), zone).toUtc(),
      deviceZone: zone,
      window: window,
      maxCount: maxCount,
    );

    List<String> walls(List<PlannedReminder> list) => [
      for (final p in list) formatWall(p.wall),
    ];

    group('§5.10.3 구간과 개수', () {
      test('§5.10.3 지난 시각과 지금 시각은 빼고 1분 뒤는 넣는다', () {
        final list = plan([
          source('past', start: '2027-06-10T06:59'),
          source('now', start: '2027-06-10T07:00'),
          source('next', start: '2027-06-10T07:01'),
        ]);
        expect([for (final p in list) p.taskId], ['next']);
      });

      test('§5.10.3 14일: 정확히 14일 뒤는 넣고 1분 더 지나면 뺀다', () {
        final list = plan([
          source('edge', start: '2027-06-24T07:00'),
          source('over', start: '2027-06-24T07:01'),
        ]);
        expect([for (final p in list) p.taskId], ['edge']);
      });

      test('§5.10.3 401건이면 가까운 400건 (가장 먼 것이 빠진다)', () {
        final list = plan([
          for (var i = 400; i >= 0; i--)
            source(
              'n$i',
              start: formatWall(
                w('2027-06-10T08:00').add(Duration(minutes: i)),
              ),
            ),
        ]);
        expect(list.length, 400);
        expect(list.first.taskId, 'n0');
        expect(list.last.taskId, 'n399');
      });

      test('§5.10.3 웹 24시간 구간', () {
        final list = plan([
          source('in', start: '2027-06-11T07:00'),
          source('out', start: '2027-06-11T07:01'),
        ], window: reminderWebWindow);
        expect([for (final p in list) p.taskId], ['in']);
      });

      test('§5.10.3 완료·포기·삭제·알림 없음은 0건, 미완료 노트는 넣는다', () {
        final list = plan([
          source('done', status: 2),
          source('abandoned', status: -1),
          source('trashed', deleted: true),
          source('silent', reminders: const []),
          source('note', note: true),
        ]);
        expect([for (final p in list) p.taskId], ['note']);
        expect(list.single.isNote, isTrue);
      });

      test('§5.10.3 시작이 없거나 끝 기준인데 마감이 없으면 없다', () {
        expect(
          plan([
            const ReminderSource(
              taskId: 'x',
              title: 'x',
              reminders: ['TRIGGER:PT0S'],
            ),
            source('y', reminders: ['TRIGGER;RELATED=END:PT0S']),
          ]),
          isEmpty,
        );
      });
    });

    group('§5.10.5 반복', () {
      const daily = 'RRULE:FREQ=DAILY;INTERVAL=1';

      test('§5.10.5 매일 09:00 -PT5M → 오늘부터 3일의 08:55, 지난 날은 빠진다', () {
        final s = source('r', rule: daily, reminders: ['TRIGGER:-PT5M']);
        expect(walls(plan([s])), [
          '2027-06-10T08:55',
          '2027-06-11T08:55',
          '2027-06-12T08:55',
        ]);
        expect(walls(plan([s], now: '2027-06-10T12:00')), [
          '2027-06-11T08:55',
          '2027-06-12T08:55',
        ]);
        expect(plan([s]).every((p) => p.repeating), isTrue);
      });

      test('§5.10.5 완료일 기준은 지금 회차(시작일)에만, 지났으면 없다', () {
        final s = source(
          'c',
          start: '2027-06-12T09:00',
          rule: daily,
          basis: '1',
        );
        expect(walls(plan([s])), ['2027-06-12T09:00']);
        expect(plan([s], now: '2027-06-13T07:00'), isEmpty);
      });

      test('§5.10.5 시작이 10년 전인 매일 반복도 3건 (Q51, 반복 상한 3000 보다 멀다)', () {
        final s = source('old', start: '2017-06-01T09:00', rule: daily);
        expect(walls(plan([s])), [
          '2027-06-10T09:00',
          '2027-06-11T09:00',
          '2027-06-12T09:00',
        ]);
      });

      test('§5.10.5 당겨도 발생일이 같다: 3일마다·격주 월금·주말 건너뛰기·6시간마다', () {
        // 당기지 않고도 상한 안에 드는 시작으로, 당기는 계획과 §5.10.5 직접 계산을 견준다.
        for (final (rule, start) in [
          ('RRULE:FREQ=DAILY;INTERVAL=3', '2022-01-03T09:00'),
          ('RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,FR', '2022-01-05T09:00'),
          ('RRULE:FREQ=WEEKLY;INTERVAL=1', '2022-01-05T09:00'),
          ('RRULE:FREQ=DAILY;INTERVAL=1;TT_SKIP=WEEKEND', '2022-01-03T09:00'),
          ('RRULE:FREQ=HOURLY;INTERVAL=6', '2027-03-01T05:00'),
        ]) {
          final expected = [
            for (final r in recurringReminders(
              reminders: ['TRIGGER:PT0S'],
              ruleText: rule,
              start: w(start),
              today: w('2027-06-10'),
            ))
              if (r.at.isAfter(w('2027-06-10T07:00')) &&
                  !r.at.isAfter(w('2027-06-24T07:00')))
                formatWall(r.at),
          ];
          expect(expected, isNotEmpty, reason: rule);
          expect(
            walls(plan([source('p', start: start, rule: rule)])),
            expected,
            reason: rule,
          );
        }
      });

      test('§5.10.5 여러 날 일정의 끝 기준: 오래된 시작이어도 오늘 끝나는 회차부터', () {
        final s = source(
          'e',
          start: '2017-06-01T09:00',
          due: '2017-06-03T10:00',
          rule: daily,
          reminders: ['TRIGGER;RELATED=END:PT0S'],
        );
        expect(walls(plan([s])), [
          '2027-06-10T10:00',
          '2027-06-11T10:00',
          '2027-06-12T10:00',
        ]);
      });

      test('§5.10.5 횟수가 끝난 반복은 당기지 않고 0건', () {
        final s = source(
          'k',
          start: '2017-06-01T09:00',
          rule: 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=3',
        );
        expect(plan([s]), isEmpty);
      });

      test('§5.10.5 제외 날짜와 날짜 목록(ERULE)', () {
        expect(
          walls(
            plan([
              source('x', rule: daily, exDates: [w('2027-06-11')]),
            ]),
          ),
          ['2027-06-10T09:00', '2027-06-12T09:00', '2027-06-13T09:00'],
        );
        expect(
          walls(
            plan([
              source(
                'l',
                rule: 'ERULE:NAME=CUSTOM;BYDATE=20270610,20270615,20270801',
              ),
            ]),
          ),
          ['2027-06-10T09:00', '2027-06-15T09:00'],
        );
      });

      test('§5.10.5 발생일 3개 × 알림 2개 = 6건', () {
        final s = source(
          'six',
          rule: daily,
          reminders: ['TRIGGER:PT0S', 'TRIGGER:-PT5M'],
        );
        expect(plan([s]).length, 6);
      });
    });

    group('§5.10.3 알림 ID', () {
      test('§5.10.3 같은 입력이면 같은 ID (순서를 바꿔도)', () {
        final sources = [
          source('a', rule: 'RRULE:FREQ=DAILY'),
          source('b', start: '2027-06-11T10:00'),
        ];
        Map<String, int> ids(List<ReminderSource> list) => {
          for (final p in plan(list)) '${p.taskId}@${formatWall(p.wall)}': p.id,
        };
        expect(ids(sources), ids(sources.reversed.toList()));
        expect(ids(sources).values.toSet().length, ids(sources).length);
      });

      test('§5.10.3 ID 는 실행·플랫폼과 무관한 값 (FNV-1a 32비트의 아래 31비트)', () {
        int id(String trigger) => reminderNotificationId(
          taskId: 't1',
          occurrenceStart: w('2027-06-10T09:00'),
          trigger: ReminderTrigger.parse(trigger),
        );
        expect(id('TRIGGER:-PT5M'), 490275431);
        expect(id('TRIGGER;RELATED=END:PT0S'), 1149685773);
        expect(id('TRIGGER:-PT60M'), id('TRIGGER:-PT1H'));
      });

      test('§5.10.3 같은 할 일의 같은 시각 알림은 한 건 (-PT1H·-PT60M)', () {
        expect(
          plan([
            source('d', reminders: ['TRIGGER:-PT1H', 'TRIGGER:-PT60M']),
          ]).length,
          1,
        );
      });
    });

    group('00 §8.4 시간대', () {
      final other = zoneName == seoul ? newYork : seoul;

      DateTime only(ReminderSource s) =>
          plan([s], now: '2027-06-09T00:00').single.at;

      test('00 §8.4 시간대가 있는 할 일은 그 시간대의 벽시계', () {
        expect(
          only(source('z', timeZone: other)),
          instantOf(w('2027-06-10T09:00'), zoneOf(other)).toUtc(),
        );
      });

      test('00 §8.4 floating·시간대 없음·모르는 이름은 기기 시간대', () {
        final expected = instantOf(w('2027-06-10T09:00'), zone).toUtc();
        expect(only(source('f', timeZone: other, floating: true)), expected);
        expect(only(source('g')), expected);
        expect(only(source('h', timeZone: 'Nowhere/None')), expected);
      });

      test('§5.10.3 종일 「당일 09:00」은 그 시간대의 09:00', () {
        final s = source(
          'ad',
          start: '2027-06-10T00:00',
          allDay: true,
          reminders: ['TRIGGER:PT9H'],
          timeZone: zoneName,
        );
        final p = plan([s]).single;
        expect(formatWall(p.wall), '2027-06-10T09:00');
        expect(p.at, instantOf(w('2027-06-10T09:00'), zone).toUtc());
        expect(p.at.isUtc, isTrue);
      });
    });
  });

  test('B-flutter §4.1 14일·400건·웹 24시간', () {
    expect(reminderScheduleWindow, const Duration(days: 14));
    expect(reminderScheduleMaxCount, 400);
    expect(reminderWebWindow, const Duration(hours: 24));
  });
}
