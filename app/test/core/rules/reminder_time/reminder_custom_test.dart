import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/reminder_time.dart';

String timed(int d, int h, int m, {bool end = false}) =>
    timedCustomTrigger(days: d, hours: h, minutes: m, relatedEnd: end).format();

String allDay(int days, int h, [int m = 0]) =>
    allDayCustomTrigger(daysBefore: days, minuteOfDay: h * 60 + m).format();

void main() {
  group('§5.10.1·§5.10.2 사용자 정의 알림의 값', () {
    test('§5.10.2 시간 지정: 15분 · 1시간 30분 · 14일 (0인 단위는 쓰지 않는다)', () {
      expect(timed(0, 0, 15), 'TRIGGER:-PT15M');
      expect(timed(0, 1, 30), 'TRIGGER:-PT1H30M');
      expect(timed(14, 0, 0), 'TRIGGER:-P14D');
      expect(timed(1, 0, 5), 'TRIGGER:-P1DT5M');
      expect(timed(0, 0, 0), 'TRIGGER:PT0S');
    });

    test('§5.10.1 끝 기준: 30분 전 · 정시', () {
      expect(timed(0, 0, 30, end: true), 'TRIGGER;RELATED=END:-PT30M');
      expect(timed(0, 0, 0, end: true), 'TRIGGER;RELATED=END:PT0S');
    });

    test('§5.10.2 종일 「n일 전 시각」 산술: 당일·1일 전·2주 전·자정', () {
      expect(allDay(0, 9), 'TRIGGER:PT9H');
      expect(allDay(1, 9), 'TRIGGER:-PT15H');
      expect(allDay(14, 9), 'TRIGGER:-P13DT15H');
      expect(allDay(1, 9, 30), 'TRIGGER:-PT14H30M');
      expect(allDay(0, 10, 30), 'TRIGGER:PT10H30M');
      expect(allDay(1, 0), 'TRIGGER:-P1D');
      expect(allDay(0, 0), 'TRIGGER:PT0S');
    });

    test('§5.10.2 종일 표현을 「n일 전 + 시각」으로 되읽으면 처음 값', () {
      for (final days in [0, 1, 2, 7, 14, 60]) {
        for (final minute in [0, 1, 540, 570, 1439]) {
          final trigger = allDayCustomTrigger(
            daysBefore: days,
            minuteOfDay: minute,
          );
          expect(allDayParts(trigger), (daysBefore: days, minuteOfDay: minute));
        }
      }
      expect(allDayParts(ReminderTrigger.parse('TRIGGER:-P1W')), (
        daysBefore: 7,
        minuteOfDay: 0,
      ));
    });

    test('§5.10.1 「n일 전 + 시각」이 아닌 표현은 null: 개월·초·끝 기준·시작 다음 날', () {
      for (final text in [
        'TRIGGER:-P1M',
        'TRIGGER:-PT10S',
        'TRIGGER;RELATED=END:PT0S',
        'TRIGGER:P1D',
      ]) {
        expect(allDayParts(ReminderTrigger.parse(text)), isNull, reason: text);
      }
    });
  });
}
