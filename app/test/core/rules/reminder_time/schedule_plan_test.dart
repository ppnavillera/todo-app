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
  forEachZone('§5.10.3·§5.10.5 줄·상세의 ⏰: 앞으로 울릴 알림이 있는가', (zone, zoneName) {
    bool upcoming(ReminderSource s, {String now = '2027-06-10T07:00'}) =>
        hasUpcomingReminder(
          s,
          now: instantOf(w(now), zone),
          deviceZone: zone,
        );

    test('§5.10.3 울릴 시각이 지금 뒤일 때만 있다 (지금과 같으면 지난 것)', () {
      final s = source('a', timeZone: zoneName);
      expect(upcoming(s), isTrue);
      expect(upcoming(s, now: '2027-06-10T09:00'), isFalse);
      expect(upcoming(s, now: '2027-06-11T07:00'), isFalse);
    });

    test('§5.10.3 여러 알림 가운데 하나라도 남으면 있다. 아주 먼 알림도 센다', () {
      final s = source(
        'a',
        start: '2030-06-10T09:00',
        reminders: const ['TRIGGER:-P1D', 'TRIGGER:PT0S'],
        timeZone: zoneName,
      );
      expect(upcoming(s), isTrue);
      expect(upcoming(s, now: '2030-06-09T10:00'), isTrue);
      expect(upcoming(s, now: '2030-06-10T10:00'), isFalse);
    });

    test('§5.10.3 종일 「당일에 (09:00)」은 그날 9시가 지나면 없다', () {
      final s = source(
        'a',
        start: '2027-06-10T00:00',
        allDay: true,
        reminders: const ['TRIGGER:P0DT9H0M0S'],
        timeZone: zoneName,
      );
      expect(upcoming(s, now: '2027-06-10T08:59'), isTrue);
      expect(upcoming(s, now: '2027-06-10T09:00'), isFalse);
    });

    test('§5.10.4 끝 기준 알림은 끝 시각으로 판정한다', () {
      final s = source(
        'a',
        due: '2027-06-10T11:00',
        reminders: const ['TRIGGER;RELATED=END:PT0S'],
        timeZone: zoneName,
      );
      expect(upcoming(s, now: '2027-06-10T10:00'), isTrue);
      expect(upcoming(s, now: '2027-06-10T11:00'), isFalse);
      expect(
        upcoming(
          source(
            'b',
            reminders: const ['TRIGGER;RELATED=END:PT0S'],
            timeZone: zoneName,
          ),
        ),
        isFalse,
      );
    });

    test('§5.10.5 반복은 지난 시작이어도 다음 회차가 남아 있으면 있다', () {
      ReminderSource repeat(String rule) => source(
        'a',
        start: '2027-06-01T09:00',
        rule: rule,
        basis: '2',
        timeZone: zoneName,
      );
      expect(upcoming(repeat('RRULE:FREQ=DAILY;INTERVAL=1')), isTrue);
      expect(upcoming(repeat('RRULE:FREQ=YEARLY;INTERVAL=4')), isTrue);
      expect(upcoming(repeat('RRULE:FREQ=DAILY;INTERVAL=1;COUNT=3')), isFalse);
    });

    test('§5.10.3 완료·포기·삭제·알림 없음·날짜 없음은 없다', () {
      expect(upcoming(source('a', status: 2)), isFalse);
      expect(upcoming(source('a', status: -1)), isFalse);
      expect(upcoming(source('a', deleted: true)), isFalse);
      expect(upcoming(source('a', reminders: const [])), isFalse);
      expect(
        upcoming(
          const ReminderSource(
            taskId: 'a',
            title: 'a',
            reminders: ['TRIGGER:PT0S'],
          ),
        ),
        isFalse,
      );
    });
  });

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

      test('§5.10.5·Q180 매일 09:00 -PT5M → 아직 안 지난 08:55 세 개', () {
        final s = source('r', rule: daily, reminders: ['TRIGGER:-PT5M']);
        expect(walls(plan([s])), [
          '2027-06-10T08:55',
          '2027-06-11T08:55',
          '2027-06-12T08:55',
        ]);
        expect(walls(plan([s], now: '2027-06-10T12:00')), [
          '2027-06-11T08:55',
          '2027-06-12T08:55',
          '2027-06-13T08:55',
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

      test('§5.10.5 당겨도 발생일이 같다: 3일마다·격주 월금·매주·주말 건너뛰기·6시간마다', () {
        // 기대값은 앱 코드 없이 따로 계산했다 (2027-06-10 은 목).
        for (final (rule, start, expected) in [
          (
            'RRULE:FREQ=DAILY;INTERVAL=3',
            '2022-01-03T09:00',
            ['2027-06-12T09:00', '2027-06-15T09:00', '2027-06-18T09:00'],
          ),
          (
            'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,FR',
            '2022-01-05T09:00',
            ['2027-06-14T09:00', '2027-06-18T09:00'],
          ),
          (
            'RRULE:FREQ=WEEKLY;INTERVAL=1',
            '2022-01-05T09:00',
            ['2027-06-16T09:00', '2027-06-23T09:00'],
          ),
          (
            'RRULE:FREQ=DAILY;INTERVAL=1;TT_SKIP=WEEKEND',
            '2022-01-03T09:00',
            ['2027-06-10T09:00', '2027-06-11T09:00', '2027-06-14T09:00'],
          ),
          (
            'RRULE:FREQ=HOURLY;INTERVAL=6',
            '2027-03-01T05:00',
            ['2027-06-10T11:00', '2027-06-10T17:00', '2027-06-10T23:00'],
          ),
        ]) {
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
        int id(String trigger, String wall) => reminderNotificationId(
          taskId: 't1',
          occurrenceStart: w('2027-06-10T09:00'),
          trigger: ReminderTrigger.parse(trigger),
          wall: w(wall),
        );
        expect(id('TRIGGER:-PT5M', '2027-06-10T08:55'), 1110750969);
        expect(id('TRIGGER;RELATED=END:PT0S', '2027-06-10T10:00'), 1258954926);
        expect(
          id('TRIGGER:-PT60M', '2027-06-10T08:00'),
          id('TRIGGER:-PT1H', '2027-06-10T08:00'),
        );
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

  group('§5.10.5 Q180~Q183 (5A 브랜치 검토 2·3·4번)', () {
    setUpAll(initZones);

    List<String> walls(
      List<ReminderSource> sources, {
      required String now,
      String device = seoul,
    }) => [
      for (final p in planReminders(
        sources: sources,
        now: instantOf(w(now), zoneOf(seoul)).toUtc(),
        deviceZone: zoneOf(device),
      ))
        formatWall(p.wall),
    ];

    const daily = 'RRULE:FREQ=DAILY;INTERVAL=1';

    for (final basis in ['0', '2']) {
      test('00 §8.4·Q183 할 일 서울·기기 오클랜드, 기준 $basis: 한 시간 뒤 회차가 남는다', () {
        final list = walls(
          [
            source(
              's',
              start: '2027-06-01T23:00',
              rule: daily,
              basis: basis,
              timeZone: seoul,
            ),
          ],
          now: '2027-06-10T22:00',
          device: 'Pacific/Auckland',
        );
        expect(list.first, '2027-06-10T23:00');
      });
    }

    test('§5.10.5·Q180 매일 종일 「3일 전」: 아직 안 지난 알림 3개', () {
      final s = source(
        'a',
        start: '2027-06-01T00:00',
        allDay: true,
        rule: daily,
        reminders: ['TRIGGER:-P2DT15H'],
      );
      expect(walls([s], now: '2027-06-10T07:00'), [
        '2027-06-10T09:00',
        '2027-06-11T09:00',
        '2027-06-12T09:00',
      ]);
    });

    test('§5.10.5·Q180 「일주일 일찍」과 「당일」을 같이 쓰면 알림마다 3개', () {
      final s = source(
        'b',
        start: '2027-06-01T00:00',
        allDay: true,
        rule: daily,
        reminders: ['TRIGGER:PT9H', 'TRIGGER:-P6DT15H'],
      );
      expect(walls([s], now: '2027-06-10T10:00').length, 6);
    });

    test('§5.10.5·Q181 토요일 시작 「매주 평일」: 시작일에도 울린다', () {
      final s = source(
        'c',
        start: '2026-12-26T09:00',
        rule: 'RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR',
      );
      expect(walls([s], now: '2026-12-25T10:00'), [
        '2026-12-26T09:00',
        '2026-12-28T09:00',
        '2026-12-29T09:00',
      ]);
    });

    test('§5.9.3·§5.10.5 종료일 뒤의 회차에는 알림이 없다', () {
      final s = source(
        'u',
        start: '2027-06-08T09:00',
        rule: 'RRULE:FREQ=DAILY;INTERVAL=1;UNTIL=20270612',
        reminders: const ['TRIGGER:PT0S', 'TRIGGER:-P1D'],
      );
      expect(walls([s], now: '2027-06-10T10:00'), [
        '2027-06-11T09:00',
        '2027-06-11T09:00',
        '2027-06-12T09:00',
      ]);
    });

    test('§5.10.5 매년 간격 100 하나가 있어도 다른 할 일의 알림은 계획된다', () {
      final list = walls([
        source(
          'far',
          start: '2027-06-10T09:00',
          rule: 'RRULE:FREQ=YEARLY;INTERVAL=100',
        ),
        source('ok', start: '2027-06-11T09:00'),
      ], now: '2027-06-10T07:00');
      expect(list, ['2027-06-10T09:00', '2027-06-11T09:00']);
    });

    test('§5.10.5 할 일의 time_zone 이 옛 이름·합쳐진 이름이어도 그 시간대다', () {
      for (final name in ['Asia/Calcutta', 'Europe/Amsterdam']) {
        final p = planReminders(
          sources: [source('z', timeZone: name)],
          now: instantOf(w('2027-06-09T00:00'), zoneOf(seoul)).toUtc(),
          deviceZone: zoneOf(seoul),
        ).single;
        expect(
          p.at,
          instantOf(w('2027-06-10T09:00'), zoneOf(name)).toUtc(),
          reason: name,
        );
      }
    });

    test('§5.10.5·Q181 시작일이 제외 날짜면 울리지 않고, 횟수는 시작일까지 센다', () {
      const weekdays = 'RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR';
      expect(
        walls([
          source(
            'x',
            start: '2026-12-26T09:00',
            rule: weekdays,
            exDates: [w('2026-12-26')],
          ),
        ], now: '2026-12-25T10:00').first,
        '2026-12-28T09:00',
      );
      expect(
        walls([
          source('n', start: '2026-12-26T09:00', rule: '$weekdays;COUNT=2'),
        ], now: '2026-12-25T10:00'),
        ['2026-12-26T09:00', '2026-12-28T09:00'],
      );
    });

    test('§5.10.3 한 할 일의 계산이 실패해도 나머지는 계획된다', () {
      final broken = ReminderSource(
        taskId: 'broken',
        title: 'broken',
        reminders: const ['TRIGGER:P1D'],
        date: DateSpec(start: DateTime.utc(275760, 9, 13)),
      );
      final failed = <String>[];
      final list = planReminders(
        sources: [
          broken,
          source('ok', start: '2027-06-11T09:00'),
        ],
        now: instantOf(w('2027-06-10T07:00'), zoneOf(seoul)).toUtc(),
        deviceZone: zoneOf(seoul),
        onSourceError: (taskId, _) => failed.add(taskId),
      );
      expect([for (final p in list) p.taskId], ['ok']);
      expect(failed, ['broken']);
    });

    test('§5.10.3 「1개월 전」과 「30일 전」은 다른 알림이다', () {
      final s = source(
        'm',
        start: '2027-03-31T09:00',
        reminders: ['TRIGGER:-P1M', 'TRIGGER:-P30D'],
      );
      expect(walls([s], now: '2027-02-27T00:00'), [
        '2027-02-28T09:00',
        '2027-03-01T09:00',
      ]);
    });
  });

  group('§5.10.5 월말·윤년 반복', () {
    setUpAll(initZones);

    List<String> walls(ReminderSource s, String now, Duration window) => [
      for (final p in planReminders(
        sources: [s],
        now: instantOf(w(now), zoneOf(seoul)).toUtc(),
        deviceZone: zoneOf(seoul),
        window: window,
      ))
        formatWall(p.wall),
    ];

    test('§5.9.6 B 1월 31일 매월: 31일이 없는 달은 말일', () {
      expect(
        walls(
          source('m', start: '2027-01-31T09:00', rule: 'RRULE:FREQ=MONTHLY'),
          '2027-01-30T00:00',
          const Duration(days: 150),
        ),
        ['2027-01-31T09:00', '2027-02-28T09:00', '2027-03-31T09:00'],
      );
    });

    test('§5.9.6 B 2월 29일 매년: 평년은 2월 28일', () {
      expect(
        walls(
          source(
            'y',
            start: '2028-02-29T09:00',
            rule: 'RRULE:FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=29',
          ),
          '2028-02-28T00:00',
          const Duration(days: 800),
        ),
        ['2028-02-29T09:00', '2029-02-28T09:00', '2030-02-28T09:00'],
      );
    });
  });

  // Q38 이 열려 있다. 아래 값은 지금 동작을 고정한 것이고 정답으로 확정한 것이 아니다.
  group('§5.10.3 서머타임이 바뀌는 날 (Q38 현재 동작 고정)', () {
    setUpAll(initZones);

    DateTime only(String start, String trigger, String now) => planReminders(
      sources: [
        source('d', start: start, reminders: [trigger], timeZone: newYork),
      ],
      now: instantOf(w(now), zoneOf(newYork)).toUtc(),
      deviceZone: zoneOf(newYork),
    ).single.at;

    test('봄: 03:00 일정의 「30분 일찍」은 없는 시각 02:30 이라 03:30(일정 뒤)에 울린다', () {
      expect(
        only('2027-03-14T03:00', 'TRIGGER:-PT30M', '2027-03-13T00:00'),
        DateTime.utc(2027, 3, 14, 7, 30),
      );
    });

    test('가을: 02:00 일정의 「1시간 일찍」은 첫 번째 01:00 이라 2시간 전에 울린다', () {
      expect(
        only('2026-11-01T02:00', 'TRIGGER:-PT1H', '2026-10-31T00:00'),
        DateTime.utc(2026, 11, 1, 5),
      );
    });
  });

  group('§5.10.5·B §4.1 같은 시점 합치기와 ID 겹침', () {
    setUpAll(initZones);

    List<PlannedReminder> plan(
      List<ReminderSource> sources, {
      String now = '2027-06-10T07:00',
    }) => planReminders(
      sources: sources,
      now: instantOf(w(now), zoneOf(seoul)).toUtc(),
      deviceZone: zoneOf(seoul),
    );

    test('§5.10.5 같은 할 일·같은 회차의 같은 시점은 한 건 (시작 1시간 뒤와 끝날 때)', () {
      List<PlannedReminder> ordered(List<String> reminders) => plan([
        source(
          'e',
          start: '2027-06-10T10:00',
          due: '2027-06-10T11:00',
          reminders: reminders,
        ),
      ]);
      const after = 'TRIGGER:PT1H';
      const end = 'TRIGGER;RELATED=END:PT0S';
      final a = ordered([after, end]);
      final b = ordered([end, after]);
      expect(a.length, 1);
      expect(formatWall(a.single.wall), '2027-06-10T11:00');
      expect(b.single.id, a.single.id);
      expect(b.single.trigger, a.single.trigger);
    });

    test('§5.10.5 회차가 다르면 같은 시점이어도 둘', () {
      final list = plan([
        source(
          'r',
          rule: 'RRULE:FREQ=DAILY;INTERVAL=1',
          reminders: ['TRIGGER:PT0S', 'TRIGGER:-P1D'],
        ),
      ]);
      expect(
        list.where((p) => formatWall(p.wall) == '2027-06-11T09:00').length,
        2,
      );
    });

    test('B §4.1 아래 28비트가 같은 두 알림의 ID 가 갈리고, 넣는 순서와 무관하다', () {
      int raw(String id) => reminderNotificationId(
        taskId: id,
        occurrenceStart: w('2027-06-10T09:00'),
        trigger: ReminderTrigger.parse('TRIGGER:PT0S'),
        wall: w('2027-06-10T09:00'),
      );
      const low = 0x10000000;
      expect(raw('c59574') % low, raw('c98450') % low);
      Map<String, int> ids(List<String> order) => {
        for (final p in plan([for (final id in order) source(id)]))
          p.taskId: p.id,
      };
      final a = ids(['c59574', 'c98450']);
      expect(a['c59574']! % low, isNot(a['c98450']! % low));
      expect(ids(['c98450', 'c59574']), a);
      for (final id in a.values) {
        expect(id, inInclusiveRange(0, 0x7fffffff));
      }
    });

    test('§5.10.5 하루가 지나면 매일 알림이 다시 3개가 된다', () {
      for (var day = 10; day <= 13; day++) {
        final list = plan([
          source('r', rule: 'RRULE:FREQ=DAILY;INTERVAL=1'),
        ], now: '2027-06-${day}T07:00');
        expect(
          [for (final p in list) formatWall(p.wall)],
          [for (var i = 0; i < 3; i++) '2027-06-${day + i}T09:00'],
        );
      }
    });
  });

  test('B-flutter §4.1 14일·400건·웹 24시간', () {
    expect(reminderScheduleWindow, const Duration(days: 14));
    expect(reminderScheduleMaxCount, 400);
    expect(reminderWebWindow, const Duration(hours: 24));
  });
}
