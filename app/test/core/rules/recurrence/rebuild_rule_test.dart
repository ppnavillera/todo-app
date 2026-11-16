import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/rebuild_rule.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';
import '../../../support/zones.dart';

String? r(String? rule, String? basis, String newStart) =>
    rebuildRuleForNewDate(rule, basis: basis, newStart: parseWall(newStart));

void main() {
  forEachZone('§5.9.4 날짜를 바꿀 때 규칙 다시 만들기', (zone, zoneName) {
  group('§5.9.4 날짜를 바꿀 때 규칙 다시 만들기 [확인]', () {
    test('§5.9.4 프리셋 매주 수요일 할 일을 금요일(2026-10-23)로 옮기면 BYDAY=FR', () {
      expect(r('RRULE:FREQ=WEEKLY;BYDAY=WE', '2', '2026-10-23T09:00'), 'RRULE:FREQ=WEEKLY;BYDAY=FR');
    });

    test('§5.9.4 요일이 둘인 매주 규칙과 기준 "0"(due) 규칙은 그대로 둔다', () {
      expect(r('RRULE:FREQ=WEEKLY;BYDAY=MO,WE', '2', '2026-10-23T09:00'), 'RRULE:FREQ=WEEKLY;BYDAY=MO,WE');
      expect(r('RRULE:FREQ=WEEKLY;BYDAY=WE', '0', '2026-10-23T09:00'), 'RRULE:FREQ=WEEKLY;BYDAY=WE');
    });

    test('§5.9.4 완료일 기준 "1"·빈 값도 다시 만든다', () {
      expect(r('FREQ=WEEKLY;BYDAY=WE', '1', '2026-10-23T09:00'), 'FREQ=WEEKLY;BYDAY=FR');
      expect(r('FREQ=WEEKLY;BYDAY=WE', null, '2026-10-23T09:00'), 'FREQ=WEEKLY;BYDAY=FR');
    });

    test('§5.9.4 매월 일자 모드: BYMONTHDAY = 새 날짜의 일', () {
      expect(r('FREQ=MONTHLY;BYMONTHDAY=21', '2', '2026-11-03T09:00'), 'FREQ=MONTHLY;BYMONTHDAY=3');
    });

    test('§5.9.4 매월 n번째 요일 모드: BYDAY = 새 날짜의 주차 + 요일 (5주차는 −1)', () {
      expect(r('FREQ=MONTHLY;BYDAY=2TU', '2', '2026-10-21T09:00'), 'FREQ=MONTHLY;BYDAY=3WE'); // 10-21 은 셋째 수요일
      expect(r('FREQ=MONTHLY;BYDAY=2TU', '2', '2026-10-30T09:00'), 'FREQ=MONTHLY;BYDAY=-1FR'); // 다섯째 금요일
    });

    test('§5.9.4 매년: BYMONTH·BYMONTHDAY = 새 날짜의 월·일', () {
      expect(r('FREQ=YEARLY;BYMONTH=10;BYMONTHDAY=21', '2', '2027-03-14T09:00'), 'FREQ=YEARLY;BYMONTH=3;BYMONTHDAY=14');
    });

    test('§5.9.4 매일은 바꾸지 않는다. 규칙을 읽지 못하면 원래 규칙', () {
      expect(r('RRULE:FREQ=DAILY', '2', '2026-10-23T09:00'), 'RRULE:FREQ=DAILY');
      expect(r(null, '2', '2026-10-23T09:00'), isNull);
      expect(r('ERULE:NAME=CUSTOM;BYDATE=20261021', '2', '2026-10-23T09:00'), 'ERULE:NAME=CUSTOM;BYDATE=20261021');
    });
  });
  });
}
