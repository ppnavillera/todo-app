import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/rules/recurrence/preset.dart';
import 'package:todo_app/core/rules/recurrence/repeat_preview.dart';
import 'package:todo_app/core/rules/recurrence/repeat_task.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

void main() {
  setUpAll(ensureTimeZoneDatabase);

  group('§5.9.6 옅은 표시의 월말·여러 일자', () {
    Set<DateTime> preview(String rule, DateTime start, int month) =>
        upcomingRepeatDays(
          rule: rule,
          basis: '0',
          start: start,
          today: start,
          from: d(2027, month, 1),
          to: d(2027, month + 1, 0),
        );

    test('§5.9.6 B 31일 매월: 2월은 말일, 3월은 31일', () {
      expect(preview('RRULE:FREQ=MONTHLY', d(2027, 1, 31), 2), {
        d(2027, 2, 28),
      });
      expect(preview('RRULE:FREQ=MONTHLY', d(2027, 1, 31), 3), {
        d(2027, 3, 31),
      });
    });

    test('§5.9.6 1·15·마지막 날 묶음의 2월', () {
      expect(
        preview('RRULE:FREQ=MONTHLY;BYMONTHDAY=1,15,-1', d(2027, 1, 1), 2),
        {d(2027, 2, 1), d(2027, 2, 15), d(2027, 2, 28)},
      );
    });
  });

  group('§5.9.3 달력의 옅은 회차 표시', () {
    Set<DateTime> preview({
      required String rule,
      required DateTime start,
      required DateTime today,
      required int year,
      required int month,
      String? basis = '2',
    }) => upcomingRepeatDays(
      rule: rule,
      basis: basis,
      start: start,
      today: today,
      from: d(year, month, 1),
      to: d(year, month + 1, 0),
    );

    test('§5.9.3 캡처 30c: 24일부터 매일 5회 → 25~28일', () {
      expect(
        preview(
          rule: 'RRULE:FREQ=DAILY;COUNT=5',
          start: d(2026, 12, 24),
          today: d(2026, 12, 24),
          year: 2026,
          month: 12,
        ),
        {for (var day = 25; day <= 28; day++) d(2026, 12, day)},
      );
    });

    test('§5.9.3 캡처 A14b: 공식 휴일은 설 연휴와 주말 (평일 10~12일 제외)', () {
      final days = preview(
        rule: presetRule(Preset.officialHoliday, start: d(2027, 2, 5))!,
        start: d(2027, 2, 5),
        today: d(2026, 12, 25),
        year: 2027,
        month: 2,
      );
      expect(
        days,
        containsAll([
          for (final n in const [6, 7, 8, 9, 13, 14]) d(2027, 2, n),
        ]),
      );
      for (final n in const [10, 11, 12]) {
        expect(days, isNot(contains(d(2027, 2, n))));
      }
    });

    test('§5.9.3 오늘보다 이른 날은 표시하지 않고, 횟수는 시작부터 센다', () {
      expect(
        preview(
          rule: 'RRULE:FREQ=DAILY;COUNT=5',
          start: d(2026, 12, 1),
          today: d(2026, 12, 4),
          year: 2026,
          month: 12,
        ),
        {d(2026, 12, 4), d(2026, 12, 5)},
      );
    });

    test('§5.9.3 빈 기준도 시작부터 센다', () {
      expect(
        preview(
          rule: 'RRULE:FREQ=DAILY;COUNT=3',
          start: d(2026, 12, 1),
          today: d(2026, 12, 3),
          year: 2026,
          month: 12,
          basis: null,
        ),
        {d(2026, 12, 3)},
      );
    });

    // 2026-12-26 은 토요일: 「매주 평일」에 없는 시작일.
    Set<DateTime> offRule(int count, {DateTime? today}) => preview(
      rule: 'RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;COUNT=$count',
      start: d(2026, 12, 26),
      today: today ?? d(2026, 12, 25),
      year: 2026,
      month: 12,
    );

    test('§5.9.3 Q214 규칙에 없는 시작일도 1회로 센다: 3회 = 시작일 + 월·화', () {
      expect(offRule(3), {d(2026, 12, 28), d(2026, 12, 29)});
      expect(offRule(2), {d(2026, 12, 28)});
    });

    test('§5.9.3 Q214 규칙에 없는 시작일의 1회는 남은 표시가 없다', () {
      expect(offRule(1), isEmpty);
    });

    test('§5.9.3 Q214 시작일이 지난 뒤에도 시작일을 센 채다', () {
      expect(offRule(3, today: d(2026, 12, 29)), {d(2026, 12, 29)});
    });

    test('§5.9.1 완료일 기준은 다음 날짜를 모르므로 비어 있다', () {
      expect(
        preview(
          rule: 'RRULE:FREQ=DAILY',
          start: d(2026, 12, 24),
          today: d(2026, 12, 24),
          year: 2026,
          month: 12,
          basis: '1',
        ),
        isEmpty,
      );
    });
  });

  group('§5.9.3 반복 건너뛰기를 누를 수 있는가', () {
    bool can(
      String? rule, {
      required DateTime start,
      required DateTime now,
      String basis = '2',
    }) {
      final seoul = tz.getLocation('Asia/Seoul');
      return canSkipOccurrence(
        task: RepeatTask(
          id: 't',
          start: start,
          isAllDay: true,
          rule: rule,
          basis: basis,
        ),
        now: now,
        taskZone: seoul,
        deviceZone: seoul,
      );
    }

    // 2027-03-10 정오(서울).
    final later = DateTime.utc(2027, 3, 10, 3);

    test('§5.9.3 다음 회차가 있으면 누를 수 있다', () {
      expect(can('RRULE:FREQ=DAILY', start: d(2027, 3, 1), now: later), isTrue);
    });

    test('§5.9.3 반복이 없거나 날짜가 없으면 누를 수 없다', () {
      expect(can(null, start: d(2027, 3, 1), now: later), isFalse);
    });

    test('§5.9.3 Q171 밀린 횟수 반복에 남은 회차가 없으면 흐림', () {
      expect(
        can('RRULE:FREQ=DAILY;COUNT=3', start: d(2027, 3, 1), now: later),
        isFalse,
      );
    });

    test('§5.9.3 A18·Q214 시작일이 규칙에 없어도 COUNT=1 이면 흐리고, 2 면 누를 수 있다', () {
      // 2027-03-13 은 토요일.
      final now = DateTime.utc(2027, 3, 1, 3);
      const weekdays = 'RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR';
      expect(
        can('$weekdays;COUNT=1', start: d(2027, 3, 13), now: now),
        isFalse,
      );
      expect(can('$weekdays;COUNT=2', start: d(2027, 3, 13), now: now), isTrue);
    });

    test('§5.9.3 Q171 마지막 회차(COUNT=1)·종료일에 닿으면 흐림', () {
      final now = DateTime.utc(2027, 3, 1, 3);
      expect(
        can('RRULE:FREQ=DAILY;COUNT=1', start: d(2027, 3, 1), now: now),
        isFalse,
      );
      expect(
        can('RRULE:FREQ=DAILY;UNTIL=20270301', start: d(2027, 3, 1), now: now),
        isFalse,
      );
    });

    test('§5.9.3 완료일 기준은 흐리지 않다', () {
      expect(
        can('RRULE:FREQ=DAILY', start: d(2027, 3, 1), now: later, basis: '1'),
        isTrue,
      );
    });
  });
}
