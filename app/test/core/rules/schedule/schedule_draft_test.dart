import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/clock/time_zones.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/recurrence/repeat_end.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';

DateTime d(int y, int m, int day, [int h = 0, int min = 0]) =>
    DateTime.utc(y, m, day, h, min);

void main() {
  late TimeZones zones;
  // 2026-12-24 정오(서울).
  final now = DateTime.utc(2026, 12, 24, 3);

  setUpAll(() {
    ensureTimeZoneDatabase();
    final seoul = tz.getLocation('Asia/Seoul');
    zones = FakeTimeZones(appZone: seoul, deviceZone: seoul);
  });

  group('§5.6 날짜 화면에서 고르는 중인 일정', () {
    test('§5.6 날을 고르면 시각을 유지한다', () {
      final v = ScheduleDraft(date: DateSpec(start: d(2026, 12, 24, 16)));
      expect(v.pickDay(d(2026, 12, 30)).date.start, d(2026, 12, 30, 16));
    });

    test('§5.6 날짜 없이 시각을 정하면 오늘', () {
      final v = ScheduleDraft().withTime(9 * 60, now: now, zones: zones);
      expect(v.date, DateSpec(start: d(2026, 12, 24, 9)));
    });

    test('§5.6 「시간 지우기」는 같은 날 종일', () {
      final v = ScheduleDraft(
        date: DateSpec(start: d(2026, 12, 30, 16)),
      ).withoutTime(now: now, zones: zones);
      expect(v.date, DateSpec(start: d(2026, 12, 30), isAllDay: true));
    });

    test('§5.6 날짜 없이 반복을 정하면 오늘 종일', () {
      final v = ScheduleDraft().withRepeat(
        'RRULE:FREQ=DAILY',
        '2',
        today: d(2026, 12, 24),
      );
      expect(v.date, DateSpec(start: d(2026, 12, 24), isAllDay: true));
      expect(v.rule, 'RRULE:FREQ=DAILY');
      expect(v.basis, '2');
    });

    test('§5.9.3 「반복 지우기」는 날짜를 남긴다', () {
      final v = ScheduleDraft(
        date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        rule: 'RRULE:FREQ=DAILY',
        basis: '2',
      ).withRepeat(null, null, today: d(2026, 12, 24));
      expect(v.rule, isNull);
      expect(v.basis, isNull);
      expect(v.date.start, d(2026, 12, 24));
    });

    test('§5.9.4 날을 옮기면 규칙을 새 날에 맞추고, 돌아오면 원래 규칙', () {
      final v = ScheduleDraft(
        date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        rule: 'RRULE:FREQ=WEEKLY;BYDAY=TH',
        basis: '2',
      );
      final moved = v.pickDay(d(2026, 12, 25));
      expect(moved.rule, 'RRULE:FREQ=WEEKLY;BYDAY=FR');
      expect(moved.pickDay(d(2026, 12, 24)).rule, v.rule);
    });

    test('§5.9.2·Q182 특정 날짜: 시작보다 이른 날을 고르면 시작일을 옮긴다', () {
      final v = ScheduleDraft(date: DateSpec(start: d(2027, 1, 30, 9)))
          .withRepeat(
            'ERULE:NAME=CUSTOM;BYDATE=20270105,20270130',
            '0',
            today: d(2026, 12, 24),
          );
      expect(v.date.start, d(2027, 1, 5, 9));
    });

    test('§5.9.2·Q182 특정 날짜: 시작일을 빼고 늦은 날만 고르면 그 날로, 지난 회차로는 돌아가지 않는다', () {
      final v = ScheduleDraft(date: DateSpec(start: d(2026, 12, 24, 9)));
      expect(
        v
            .withRepeat(
              'ERULE:NAME=CUSTOM;BYDATE=20261230,20270102',
              '0',
              today: d(2026, 12, 24),
            )
            .date
            .start,
        d(2026, 12, 30, 9),
      );
      // 12-10 은 이미 지난 회차다. 날 하나를 더해도 시작은 12-24 그대로.
      expect(
        v
            .withRepeat(
              'ERULE:NAME=CUSTOM;BYDATE=20261210,20261224,20261231',
              '0',
              today: d(2026, 12, 24),
            )
            .date
            .start,
        d(2026, 12, 24, 9),
      );
    });

    test('§5.9.3 종료일 뒤로 날짜를 옮기면 종료일이 새 날짜를 따라간다', () {
      final v = ScheduleDraft(
        date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        rule: 'RRULE:FREQ=DAILY;UNTIL=20261231',
        basis: '2',
      );
      final moved = v.pickDay(d(2027, 1, 5));
      expect(repeatEndOf(moved.rule), RepeatEndDate(d(2027, 1, 5)));
      expect(moved.pickDay(d(2026, 12, 24)).rule, v.rule);
    });

    test('§5.9.4 날을 옮겨도 종료 조건은 남는다', () {
      final v = ScheduleDraft(
        date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        rule: 'RRULE:FREQ=WEEKLY;BYDAY=TH',
        basis: '2',
      ).withEnd(const RepeatEndCount(5));
      expect(v.rule, 'RRULE:FREQ=WEEKLY;BYDAY=TH;COUNT=5');
      expect(
        v.pickDay(d(2026, 12, 25)).rule,
        'RRULE:FREQ=WEEKLY;BYDAY=FR;COUNT=5',
      );
    });

    test('§5.9.3 반복이 없으면 종료 조건을 붙이지 않는다', () {
      final v = ScheduleDraft(date: DateSpec(start: d(2026, 12, 24)));
      expect(v.withEnd(const RepeatEndCount(2)), v);
    });

    test('§5.6 날짜가 있으면 dated 는 그대로, 없으면 오늘 종일', () {
      expect(
        ScheduleDraft().dated(d(2026, 12, 24)).date,
        DateSpec(start: d(2026, 12, 24), isAllDay: true),
      );
      final v = ScheduleDraft(date: DateSpec(start: d(2026, 12, 30, 9)));
      expect(v.dated(d(2026, 12, 24)), v);
    });
  });

  group('§5.9.2·Q182 특정 날짜: 이미 있던 규칙의 지난 회차로 돌아가지 않는다', () {
    // 12-24 회차를 완료해 시작이 12-30 이 된 할 일. 완료한 날은 목록에 남아 있다.
    final today = d(2026, 12, 24);
    ScheduleDraft done(String dates) => ScheduleDraft(
      date: DateSpec(start: d(2026, 12, 30, 9)),
      rule: 'ERULE:NAME=CUSTOM;BYDATE=$dates',
      basis: '0',
    );
    DateTime? startAfter(ScheduleDraft v, String dates) => v
        .withRepeat('ERULE:NAME=CUSTOM;BYDATE=$dates', '0', today: today)
        .date
        .start;

    test('§5.9.2 완료한 오늘: 날을 하나 더해도 시작은 그대로', () {
      expect(
        startAfter(done('20261224,20261230'), '20261224,20261230,20261231'),
        d(2026, 12, 30, 9),
      );
    });

    test('§5.9.2 미리 건너뛴 앞날: 날을 하나 더해도 시작은 그대로', () {
      expect(
        startAfter(
          done('20261224,20261226,20261230'),
          '20261224,20261226,20261230,20270110',
        ),
        d(2026, 12, 30, 9),
      );
    });

    test('§5.9.2 같은 창에서 껐다가 다시 켠 지난 회차도 새로 고른 날이 아니다', () {
      final removed = done(
        '20261224,20261230',
      ).withRepeat('ERULE:NAME=CUSTOM;BYDATE=20261230', '0', today: today);
      expect(startAfter(removed, '20261224,20261230'), d(2026, 12, 30, 9));
    });

    test('§5.9.2 이번에 새로 고른 이른 날로는 옮기고, 끄면 돌아온다', () {
      final added = done('20261224,20261230').withRepeat(
        'ERULE:NAME=CUSTOM;BYDATE=20261224,20261228,20261230',
        '0',
        today: today,
      );
      expect(added.date.start, d(2026, 12, 28, 9));
      expect(startAfter(added, '20261224,20261230'), d(2026, 12, 30, 9));
    });
  });

  group('§5.9.3 「특정 날짜」를 종료일 뒤의 날로만 바꾼 때', () {
    test('§5.9.3 종료일이 가장 늦은 고른 날이 된다 (회차가 남는다)', () {
      const next = 'ERULE:NAME=CUSTOM;BYDATE=20270105,20270109;UNTIL=20261231';
      // 시트가 부르는 순서: withRepeat 다음에 withEnd.
      final v = ScheduleDraft(
        date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        rule: 'ERULE:NAME=CUSTOM;BYDATE=20261224,20261226;UNTIL=20261231',
        basis: '0',
      ).withRepeat(next, '0', today: d(2026, 12, 24));
      for (final draft in [v, v.withEnd(repeatEndOf(next))]) {
        expect(draft.date.start, d(2027, 1, 5));
        expect(repeatEndOf(draft.rule), RepeatEndDate(d(2027, 1, 9)));
      }
    });
  });
}
