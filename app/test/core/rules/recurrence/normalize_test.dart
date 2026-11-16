import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/normalize.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

void main() {
  initZones();

  runCases('s5_9_6_a_normalize.json', '§5.9.6 A 계산 전 규칙 보정 (shared-testdata)', (c, zone) {
    final startText = c.input['start'] as String?;
    final n = normalizeRule(c.input['rule'] as String?,
        start: startText == null ? null : parseWall(startText), storedBasis: c.input['basis'] as String?);
    expect(n?.text, c.expect['rule']);
  });

  group('§5.9.4 보정 2번: 기준 「지금」', () {
    final now = DateTime.utc(2026, 10, 24, 16); // 서울 10-25 01:00, 뉴욕 10-24 12:00
    final seoulZone = zoneOf(seoul);
    final nyZone = zoneOf(newYork);

    test('§5.9.4 보정 2: 기준 "2" 이고 시간대가 있으면 그 시간대의 현재 시각', () {
      expect(formatWall(recurrenceNow(now, basis: '2', taskZone: seoulZone, deviceZone: nyZone)), '2026-10-25T01:00');
    });

    test('§5.9.4 보정 2: 시간대가 없으면 기기 시간대의 현재 시각', () {
      expect(formatWall(recurrenceNow(now, basis: '2', taskZone: null, deviceZone: nyZone)), '2026-10-24T12:00');
    });

    test('§5.9.4 보정 2: 기준이 "2" 가 아니면 시간대가 있어도 기기 시간대', () {
      expect(formatWall(recurrenceNow(now, basis: '0', taskZone: seoulZone, deviceZone: nyZone)), '2026-10-24T12:00');
      expect(formatWall(recurrenceNow(now, basis: '1', taskZone: seoulZone, deviceZone: nyZone)), '2026-10-24T12:00');
    });
  });

  test('§5.9.4 보정 7: 31,-1 이면 원래 최대 일자(31)를 한도로 기억한다', () {
    final n = normalizeRule('FREQ=MONTHLY;BYMONTHDAY=30', start: parseWall('2026-10-21T09:00'), storedBasis: null)!;
    expect(n.monthDayLimit, 30);
    expect(normalizeRule('FREQ=MONTHLY;BYMONTHDAY=15', start: parseWall('2026-10-21T09:00'), storedBasis: null)!.monthDayLimit, isNull);
  });
}
