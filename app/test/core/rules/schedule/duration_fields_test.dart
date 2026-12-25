import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/duration_fields.dart';

DateTime d(int m, int day, [int h = 0, int min = 0]) =>
    DateTime.utc(2026, m, day, h, min);

DurationFields from(DateSpec date) => DurationFields.from(
  date,
  defaultDay: d(12, 24),
  defaultStartMinute: 16 * 60,
);

void main() {
  group('§4.5 지속 시간', () {
    test('§4.5 여러 날 종일의 끝은 마지막 날 다음 날 00:00 (배타적)', () {
      final v = from(
        DateSpec(start: d(12, 24), isAllDay: true),
      ).withEndDay(d(12, 26));
      expect(
        v.toDateSpec(),
        DateSpec(start: d(12, 24), due: d(12, 27), isAllDay: true),
      );
    });

    test('§4.5 저장된 배타적 끝은 마지막 날로 보인다', () {
      final v = from(
        DateSpec(start: d(12, 24), due: d(12, 27), isAllDay: true),
      );
      expect(v.end, d(12, 26));
    });

    test('§4.5 하루짜리 종일은 끝을 저장하지 않는다', () {
      expect(
        from(DateSpec(start: d(12, 24), isAllDay: true)).toDateSpec(),
        DateSpec(start: d(12, 24), isAllDay: true),
      );
    });

    test('§4.5 시간 지정의 끝은 그대로, 없으면 1시간', () {
      final v = from(DateSpec(start: d(12, 24, 16)));
      expect(v.end, d(12, 24, 17));
      expect(
        v.toDateSpec(),
        DateSpec(start: d(12, 24, 16), due: d(12, 24, 17)),
      );
    });

    test('§4.5 날짜 없는 할 일은 오늘 종일로 시작', () {
      final v = from(const DateSpec());
      expect(v.allDay, isTrue);
      expect(v.start, d(12, 24));
      expect(v.end, d(12, 24));
    });

    test('§4.5 끝이 시작보다 이르면 저장할 수 없고 시작을 바꿔도 끝은 그대로', () {
      final v = from(DateSpec(start: d(12, 24, 16)));
      expect(v.isValid, isTrue);
      final moved = v.withStartDay(d(12, 25));
      expect(moved.end, d(12, 24, 17));
      expect(moved.isValid, isFalse);
      expect(v.withEndMinute(15 * 60).isValid, isFalse);
    });

    test('§4.5 종일 ↔ 시간 지정', () {
      final allDay = from(
        DateSpec(start: d(12, 24), due: d(12, 27), isAllDay: true),
      );
      final timed = allDay.withAllDay(false);
      expect(timed.start, d(12, 24, 16));
      expect(timed.end, d(12, 26, 17));
      expect(timed.withAllDay(true).toDateSpec(), allDay.toDateSpec());
    });

    test('§4.5 0시에 끝나는 일정을 종일로 바꾸면 그 전 날이 마지막 날', () {
      final v = from(
        DateSpec(start: d(12, 24, 22), due: d(12, 25)),
      ).withAllDay(true);
      expect(v.end, d(12, 24));
    });
  });
}
