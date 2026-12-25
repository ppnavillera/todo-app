import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/recurrence/repeat_end.dart';

/// 행의 시각, 상세의 「다음 {요일}」, 줄의 반복 그림 (spec §5.11.2·§5.9.3, 차2·차15).
void main() {
  // 2026-11-10 화요일.
  final today = DateTime.utc(2026, 11, 10);

  test('§5.11.2 차2 rowTimeOf: 행 날짜를 정한 값의 시각, 종일이면 없다', () {
    final start = DateTime.utc(2026, 11, 10, 9);
    final due = DateTime.utc(2026, 11, 10, 11, 30);
    expect(rowTimeOf(start: start, isAllDay: false), start);
    expect(rowTimeOf(start: start, due: due, isAllDay: false), due);
    expect(rowTimeOf(start: today, isAllDay: true), isNull);
    expect(rowTimeOf(isAllDay: false), isNull);
  });

  test('§5.11.2 차15 isNextWeek: 일요일 시작이면 11-15~11-21', () {
    bool next(int day) => isNextWeek(DateTime.utc(2026, 11, day), today: today);
    expect(next(14), isFalse);
    expect(next(15), isTrue);
    expect(next(21), isTrue);
    expect(next(22), isFalse);
  });

  test(
    '§5.11.2 차15 isNextWeek: 주 시작이 월요일이면 11-16~11-22, 달력 주가 아니면 7~13일 뒤',
    () {
      bool monday(int day) => isNextWeek(
        DateTime.utc(2026, 11, day),
        today: today,
        weekStart: WeekStartDay.monday,
      );
      expect(monday(15), isFalse);
      expect(monday(16), isTrue);
      expect(monday(22), isTrue);
      bool rolling(int day) => isNextWeek(
        DateTime.utc(2026, 11, day),
        today: today,
        calendarWeek: false,
      );
      expect(rolling(16), isFalse);
      expect(rolling(17), isTrue);
      expect(rolling(23), isTrue);
      expect(rolling(24), isFalse);
    },
  );

  test('§5.9.3 showsRepeatMark: 반복이 없거나 남은 횟수가 1이면 그림이 없다', () {
    expect(showsRepeatMark(null), isFalse);
    expect(showsRepeatMark(''), isFalse);
    expect(showsRepeatMark('FREQ=DAILY'), isTrue);
    expect(showsRepeatMark('FREQ=DAILY;COUNT=2'), isTrue);
    expect(showsRepeatMark('RRULE:FREQ=DAILY;COUNT=1'), isFalse);
  });
}
