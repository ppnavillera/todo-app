import 'package:flutter_test/flutter_test.dart';
import 'package:rrule/rrule.dart';
import 'package:todo_app/core/rules/recurrence/occurrences.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

/// §5.9.6 B 「표준 RRULE 의미」 차등 테스트: 보정을 거치지 않는 고정 규칙 목록 × 고정 시작일에서 발생일이 표준 RRULE 패키지
/// (rrule 0.2.18, dev 의존성) 결과와 같다. 난수를 쓰지 않는다.
void main() {
  const rules = <String>[
    'FREQ=DAILY',
    'FREQ=DAILY;INTERVAL=3',
    'FREQ=DAILY;COUNT=10',
    'FREQ=DAILY;INTERVAL=2;UNTIL=20261231T235959Z',
    'FREQ=WEEKLY',
    'FREQ=WEEKLY;BYDAY=MO,WE',
    'FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE,FR',
    'FREQ=WEEKLY;BYDAY=SA,SU;COUNT=7',
    'FREQ=MONTHLY;BYMONTHDAY=15',
    'FREQ=MONTHLY;BYMONTHDAY=1,15',
    'FREQ=MONTHLY;BYMONTHDAY=-1',
    'FREQ=MONTHLY;INTERVAL=2;BYMONTHDAY=10',
    'FREQ=MONTHLY;BYDAY=2TU',
    'FREQ=MONTHLY;BYDAY=-1FR',
    'FREQ=MONTHLY;BYMONTHDAY=20;COUNT=6',
    'FREQ=YEARLY;BYMONTH=3;BYMONTHDAY=14',
    'FREQ=YEARLY;INTERVAL=2;BYMONTH=10;BYMONTHDAY=21',
    'FREQ=YEARLY;BYMONTH=11;BYDAY=4TH',
    'FREQ=HOURLY;INTERVAL=5;COUNT=12',
    'FREQ=MINUTELY;INTERVAL=45;COUNT=20',
  ];
  const starts = ['2026-10-21T09:00', '2026-01-05T23:30', '2028-02-29T08:15'];

  group('§5.9.6 B 표준 RRULE 패키지와 같은 발생일 (차등)', () {
    var compared = 0;
    for (final rule in rules) {
      for (final startText in starts) {
        test('§5.9.6 B $rule / $startText', () {
          final start = parseWall(startText);
          final mine = occurrences(
            ruleText: rule,
            start: start,
            basis: '0',
            today: start,
            limit: 25,
          );
          final reference = RecurrenceRule.fromString('RRULE:$rule').getInstances(start: start).take(25).toList();
          expect([for (final d in mine) d.millisecondsSinceEpoch], [for (final d in reference) d.millisecondsSinceEpoch]);
          compared++;
        });
      }
    }
    tearDownAll(() {
      expect(compared, rules.length * starts.length);
    });
  });
}
