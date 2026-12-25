import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/data/schedule/schedule_columns.dart';

DateTime d(int y, int m, int day, [int h = 0, int min = 0]) =>
    DateTime.utc(y, m, day, h, min);

void main() {
  test('§5.9.5 repeat_basis 4값 ↔ 저장 값 0/1/2', () {
    expect(storedBasisOf('due'), '0');
    expect(storedBasisOf('completion'), '1');
    expect(storedBasisOf('dates'), '0');
    expect(storedBasisOf('preset'), '2');
    expect(storedBasisOf(null), isNull);
    expect(storedBasisOf('other'), isNull);

    expect(apiBasisOf('0', 'RRULE:FREQ=DAILY'), 'due');
    expect(apiBasisOf('1', 'RRULE:FREQ=DAILY'), 'completion');
    expect(apiBasisOf('0', 'ERULE:NAME=CUSTOM;BYDATE=20270310'), 'dates');
    expect(apiBasisOf('2', 'RRULE:FREQ=DAILY'), 'preset');
  });

  test('§5.9.3 저장 값이 없으면 due 로 바꾸지 않고 null 그대로다', () {
    expect(apiBasisOf(null, 'RRULE:FREQ=DAILY'), isNull);
    expect(apiBasisOf(null, null), isNull);
  });

  test('§4.5 서버 행(초까지 있는 문자열)과 여러 날 종일 마감을 읽고 같은 값으로 쓴다', () {
    final columns = ScheduleColumns.fromRow({
      'start_local': '2027-03-08T00:00:00',
      'due_local': '2027-03-11T00:00:00',
      'is_all_day': true,
      'time_zone': 'America/New_York',
      'is_floating': false,
      'repeat_rule': 'RRULE:FREQ=WEEKLY;BYDAY=MO',
      'repeat_basis': 'preset',
      'repeat_first_date': '2027-03-08T00:00:00',
      'ex_dates': ['2027-03-15'],
      'next_occurrence_at': '2027-03-22T04:00:00+00:00',
    });
    expect(
      columns.date,
      DateSpec(start: d(2027, 3, 8), due: d(2027, 3, 11), isAllDay: true),
    );
    expect(columns.storedBasis, '2');
    expect(columns.exDates, [d(2027, 3, 15)]);
    expect(columns.toRow(), {
      'start_local': '2027-03-08T00:00',
      'due_local': '2027-03-11T00:00',
      'is_all_day': true,
      'time_zone': 'America/New_York',
      'is_floating': false,
      'repeat_rule': 'RRULE:FREQ=WEEKLY;BYDAY=MO',
      'repeat_basis': 'preset',
      'repeat_first_date': '2027-03-08T00:00',
      'ex_dates': ['2027-03-15'],
      'next_occurrence_at': '2027-03-22T04:00:00+00:00',
    });
  });

  test('§4.5 날짜·반복이 없는 행은 모두 빈 값이다', () {
    final columns = ScheduleColumns.fromRow(const {});
    expect(columns.date, const DateSpec());
    final row = columns.toRow();
    expect(row['start_local'], isNull);
    expect(row['ex_dates'], isEmpty);
    expect(row['is_all_day'], false);
  });

  test('§4.5 읽지 못한 날짜가 있는 행은 다시 쓰지 않는다 (빈 값과 구별)', () {
    for (final row in [
      {'start_local': '2027-03-08T09:00:00.123456'},
      {'start_local': '2027-03-08T09:00', 'due_local': 'tomorrow'},
      {
        'start_local': '2027-03-08T09:00',
        'ex_dates': ['2027-03-15', 'x'],
      },
    ]) {
      final columns = ScheduleColumns.fromRow(row);
      expect(columns.toRow, throwsStateError, reason: '$row');
      expect(
        columns.withTimeZoneIfMissing('Asia/Seoul').toRow,
        throwsStateError,
        reason: '$row',
      );
    }
  });

  test('00 §8.4 time_zone 은 없을 때만 앱 시간대를 채우고, 있으면 그대로 둔다', () {
    final dated = ScheduleColumns(date: DateSpec(start: d(2027, 3, 8, 9)));
    expect(
      dated.withTimeZoneIfMissing('America/New_York').timeZone,
      'America/New_York',
    );
    final seoul = ScheduleColumns(
      date: DateSpec(start: d(2027, 3, 8, 9)),
      timeZone: 'Asia/Seoul',
    );
    expect(
      seoul.withTimeZoneIfMissing('America/New_York').timeZone,
      'Asia/Seoul',
    );
    expect(
      const ScheduleColumns().withTimeZoneIfMissing('Asia/Seoul').timeZone,
      isNull,
    );
    // 기기 시간대의 이름을 모르면 적지 않는다.
    expect(dated.withTimeZoneIfMissing(null).timeZone, isNull);
  });

  test('§5.9.8 할 일 행과 체크리스트 행을 반복 규칙의 값으로 바꾼다', () {
    final task = repeatTaskFromRow(
      {
        'id': 't1',
        'kind': 'checklist',
        'status': 'open',
        'progress': 50,
        'start_local': '2027-03-08T09:00:00',
        'due_local': null,
        'is_all_day': false,
        'repeat_rule': 'RRULE:FREQ=DAILY;COUNT=3',
        'repeat_basis': 'preset',
        'ex_dates': <Object?>[],
        'reminders': ['TRIGGER:-PT0S'],
      },
      items: [
        {'id': 'i1', 'is_checked': true, 'start_local': '2027-03-08T00:00:00'},
      ],
    );
    expect(task.start, d(2027, 3, 8, 9));
    expect(task.basis, '2');
    expect(task.status, 0);
    expect(task.progress, 50);
    expect(task.isChecklist, isTrue);
    expect(task.reminders, ['TRIGGER:-PT0S']);
    expect(task.items.single.checked, isTrue);
    expect(task.items.single.date, d(2027, 3, 8));
  });

  test('§5.9.8 읽지 못한 날짜가 있는 행·항목은 반복 계산에 넘기지 않는다 (빈 값과 구별)', () {
    const task = {'id': 't1', 'start_local': '2027-03-08T09:00'};
    expect(
      () => repeatTaskFromRow({
        ...task,
        'start_local': '2027-03-08T09:00:00.123456',
      }),
      throwsStateError,
    );
    expect(
      () => repeatTaskFromRow(
        task,
        items: [
          {'id': 'i1', 'start_local': 'tomorrow'},
        ],
      ),
      throwsStateError,
    );
  });
}
