import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';

/// 시각이 생기거나 없어지는 순간의 알림 (§5.10, spec-ext §13.4, 5B 계약 A47).
void main() {
  DateTime day(int d, [int h = 0]) => DateTime.utc(2027, 3, d, h);
  final allDay = DateSpec(start: day(8), isAllDay: true);
  final timed = DateSpec(start: day(8, 9), isAllDay: false);
  const chosen = ['TRIGGER:-PT5M', 'TRIGGER:-PT1H'];

  ScheduleDraft draft(DateSpec date) =>
      ScheduleDraft(date: date, reminders: chosen);

  group('§5.10 A47 알림', () {
    test('§13.4 날짜 없음·종일 → 시각: 「정각에」 하나', () {
      expect(draft(const DateSpec()).withDate(timed).reminders, [
        'TRIGGER:PT0S',
      ]);
      expect(draft(allDay).withDate(timed).reminders, ['TRIGGER:PT0S']);
    });

    test('§13.4 시각 → 종일: 없음', () {
      expect(draft(timed).withDate(allDay).reminders, isEmpty);
    });

    test('§5.10.3 날짜를 지우면 없음', () {
      expect(draft(timed).withDate(const DateSpec()).reminders, isEmpty);
      expect(draft(allDay).withDate(const DateSpec()).reminders, isEmpty);
    });

    test('§5.10 시각이 있고 없음이 그대로면 그대로', () {
      expect(draft(timed).pickDay(day(12)).reminders, chosen);
      expect(draft(allDay).pickDay(day(12)).reminders, chosen);
      expect(draft(const DateSpec()).withDate(allDay).reminders, chosen);
    });

    test('§5.6 반복·종료를 바꿔도 알림은 그대로', () {
      final next = draft(timed).withRepeat(
        'RRULE:FREQ=DAILY;INTERVAL=1',
        '2',
        today: day(1),
      );
      expect(next.reminders, chosen);
      expect(next.withRepeat(null, null, today: day(1)).reminders, chosen);
      expect(next.withEnd(null).reminders, chosen);
    });
  });
}
