import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/repeat_end.dart';

void main() {
  group('§5.9.3 반복 종료 조건', () {
    test('§5.9.3 없음·횟수·종료일 읽기, COUNT=0 은 횟수 없음 (Q50)', () {
      expect(repeatEndOf(null), isNull);
      expect(repeatEndOf('RRULE:FREQ=DAILY'), isNull);
      expect(repeatEndOf('RRULE:FREQ=DAILY;COUNT=0'), isNull);
      expect(repeatEndOf('RRULE:FREQ=DAILY;COUNT=5'), const RepeatEndCount(5));
      expect(
        repeatEndOf('RRULE:FREQ=DAILY;UNTIL=20261231T235959Z'),
        RepeatEndDate(DateTime.utc(2026, 12, 31)),
      );
    });

    test('§5.9.3 횟수와 종료일은 서로 바꿔 끼우고, null 이면 둘 다 지운다', () {
      const base = 'RRULE:FREQ=DAILY;COUNT=5';
      final dated = withRepeatEnd(
        base,
        RepeatEndDate(DateTime.utc(2027, 1, 3)),
      );
      expect(dated, 'RRULE:FREQ=DAILY;UNTIL=20270103');
      expect(
        withRepeatEnd(dated, const RepeatEndCount(2)),
        'RRULE:FREQ=DAILY;COUNT=2',
      );
      expect(withRepeatEnd(dated, null), 'RRULE:FREQ=DAILY');
    });

    test('§5.9.3 날짜 목록 반복에도 종료 조건을 붙인다', () {
      expect(
        withRepeatEnd(
          'ERULE:NAME=CUSTOM;BYDATE=20261224,20261226',
          const RepeatEndCount(2),
        ),
        'ERULE:NAME=CUSTOM;BYDATE=20261224,20261226;COUNT=2',
      );
    });

    test('§5.9.3 횟수 범위는 원본 화면의 2~200', () {
      expect(repeatCountMin, 2);
      expect(repeatCountMax, 200);
    });
  });
}
