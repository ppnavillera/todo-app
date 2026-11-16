import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/past_cycles.dart';
import 'package:todo_app/core/rules/recurrence/repeat_rule.dart';
import 'package:todo_app/core/rules/recurrence/repeat_task.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';
import '../../../support/zones.dart';

int _n = 0;
String newId() => 'c${++_n}';

RepeatTask daily({String rule = 'FREQ=DAILY'}) => RepeatTask(
      id: 'orig',
      start: parseWall('2026-10-21T09:00'),
      due: parseWall('2026-10-21T10:00'),
      rule: rule,
      basis: '0',
    );

void main() {
  forEachZone('§5.1 지난 회차 정리', (zone, zoneName) {
  final now = parseWall('2026-10-24T12:00');
  final opened = parseWall('2026-10-24T09:00'); // 시작 3일 뒤 회차

  group('§5.1 지난 회차 정리', () {
    test('§5.1 매일 반복의 시작 3일 뒤 회차를 열면 N = 3', () {
      expect(pastCycleCount(task: daily(), openedStart: opened, today: now), 3);
    });

    test('§5.1 N 은 최대 1000', () {
      final far = RepeatTask(id: 'o', start: parseWall('2020-01-01T09:00'), rule: 'FREQ=DAILY', basis: '0');
      expect(pastCycleCount(task: far, openedStart: parseWall('2026-10-24T09:00'), today: now), 1000);
    });

    test('§5.1 모두 완료 = 반복 완료 (N+1)번: 매일 3일 뒤 회차 → 완료 사본 4개, 원본은 연 회차 다음(10-25)', () {
      final r = completeAllPast(task: daily(), openedStart: opened, now: now, today: now, newId: newId);
      expect(r.n, 3);
      expect(r.completedCopies.length, 4);
      expect([for (final c in r.completedCopies) formatWall(c.start!)],
          ['2026-10-21T09:00', '2026-10-22T09:00', '2026-10-23T09:00', '2026-10-24T09:00']);
      expect(formatWall(r.original.start!), '2026-10-25T09:00');
      expect(r.seriesEnded, isFalse);
    });

    test('§5.1 [추정] N+1 갈래: 정책 반대 갈래(N번)면 연 회차 앞까지만 정리', () {
      final r = completeAllPast(
          task: daily(), openedStart: opened, now: now, today: now, newId: newId, throughOpenedCycle: false);
      expect(r.completedCopies.length, 3);
      expect(formatWall(r.original.start!), '2026-10-24T09:00');
    });

    test('§5.1 COUNT 가 있는 시리즈는 도중에 끝나면 멈춘다 (COUNT=2, N+1=4번 요청해도 2번)', () {
      final r = completeAllPast(task: daily(rule: 'FREQ=DAILY;COUNT=2'), openedStart: opened, now: now, today: now, newId: newId);
      expect(r.seriesEnded, isTrue);
      expect(r.completedCopies.length, 1);
    });

    test('§5.1 모두 건너뛰기 = 「이 회차만」 건너뛰기 (N+1)번, COUNT 는 유지한다 (기본)', () {
      final r = skipAllPast(task: daily(rule: 'RRULE:FREQ=DAILY;COUNT=9'), openedStart: opened, today: now);
      expect(formatWall(r.task.start!), '2026-10-25T09:00');
      expect(RepeatRule.tryParse(r.task.rule)!.count, 9);
    });

    test('§5.1 [추정] 반대 갈래: 모두 건너뛰기가 COUNT 를 줄이는 설정이면 (N+1)번 줄어든다', () {
      final r = skipAllPast(task: daily(rule: 'RRULE:FREQ=DAILY;COUNT=9'), openedStart: opened, today: now, reducesCount: true);
      expect(RepeatRule.tryParse(r.task.rule)!.count, 5);
    });
  });
  });
}
