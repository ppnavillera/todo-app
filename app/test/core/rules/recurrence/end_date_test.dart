import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/end_date.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

void main() {
  initZones();
  runCases('s5_9_3_end_count.json', '§5.9.3 기본 종료일 제안·횟수 줄이기 (shared-testdata)', (c, zone) {
    switch (c.input['op']) {
      case 'endDate':
        final existing = c.input['existing'] as String?;
        final d = suggestEndDate(c.input['rule'] as String?, parseWall(c.input['taskDate'] as String),
            existing: existing == null ? null : parseWall(existing));
        expect(formatWall(d), '${c.expect['date']}T00:00');
      case 'reduce':
        expect(reduceCount(c.input['rule'] as String), c.expect['rule']);
      default:
        fail('모르는 op');
    }
  });

  group('§5.9.3 건너뛰기와 COUNT [추정], COUNT=n 시리즈', () {
    test('§5.9.3 한 회차 건너뛰기는 횟수를 줄이고, 지난 회차 「모두 건너뛰기」는 유지한다', () {
      expect(ruleAfterSkip('FREQ=DAILY;COUNT=3', all: false), 'FREQ=DAILY;COUNT=2');
      expect(ruleAfterSkip('FREQ=DAILY;COUNT=3', all: true), 'FREQ=DAILY;COUNT=3');
    });

    test('§5.9.3 [추정] 반대 갈래: 한 회차 건너뛰기가 유지하고 모두 건너뛰기가 줄이는 설정', () {
      expect(ruleAfterSkip('FREQ=DAILY;COUNT=3', all: false, reducesOne: false), 'FREQ=DAILY;COUNT=3');
      expect(ruleAfterSkip('FREQ=DAILY;COUNT=3', all: true, reducesAll: true), 'FREQ=DAILY;COUNT=2');
    });

    test('§5.9.3 COUNT=n 시리즈는 정확히 n번 완료하면 끝난다 (줄이기는 2 이상에서만)', () {
      var rule = 'FREQ=DAILY;COUNT=3';
      var completions = 0;
      while (!rule.contains('COUNT=1')) {
        rule = reduceCount(rule); // 다음 회차가 있을 때 완료마다 한 번 줄임
        completions++;
      }
      // COUNT=1 에서 마지막 완료: 다음 발생일이 없어 시리즈 끝 → 총 3번.
      expect(completions + 1, 3);
      expect(remainingCountAfter(3, 3), 0);
      expect(remainingCountAfter(3, 2), 1);
      expect(remainingCountAfter(null, 2), isNull);
    });
  });
}
