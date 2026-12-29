import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/complete.dart';
import 'package:todo_app/core/rules/recurrence/repeat_task.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/zones.dart';

void main() {
  initZones();
  var n = 0;
  String newId() => 'copy${n++}';
  final now = parseWall('2026-10-21T09:00');

  RepeatCompleteResult completeAt(
    String rule,
    String start, {
    String? basis = '2',
    List<RepeatTask> children = const [],
  }) => completeRepeating(
    task: RepeatTask(
      id: 'orig',
      start: parseWall(start),
      isAllDay: true,
      rule: rule,
      basis: basis,
    ),
    status: 2,
    now: now,
    today: now,
    newId: newId,
    children: children,
  );

  RepeatCompleteResult last(List<RepeatTask> children) => completeAt(
    'RRULE:FREQ=DAILY;COUNT=1',
    '2026-10-21T00:00',
    children: children,
  );

  group('§5.9.4 밀린 COUNT 반복의 완료 (6A 결A5)', () {
    for (final basis in ['2', null]) {
      test('§5.9.4 매일 COUNT=3 이 열흘 밀렸을 때 완료하면 오늘로 옮기고 COUNT=2 (기준 $basis)', () {
        final r = completeAt(
          'RRULE:FREQ=DAILY;COUNT=3',
          '2026-10-11T00:00',
          basis: basis,
        );
        expect(r.seriesEnded, isFalse);
        expect(r.original.start, parseWall('2026-10-21T00:00'));
        expect(r.original.rule, contains('COUNT=2'));
      });
    }

    test('§5.9.4 COUNT=2 가 밀려도 한 번은 남는다', () {
      final r = completeAt('RRULE:FREQ=DAILY;COUNT=2', '2026-10-20T00:00');
      expect(r.seriesEnded, isFalse);
      expect(r.original.start, parseWall('2026-10-21T00:00'));
      expect(r.original.rule, contains('COUNT=1'));
    });

    test('§5.9.4 COUNT=1 은 밀려 있어도 완료하면 바로 닫힌다', () {
      final r = completeAt('RRULE:FREQ=DAILY;COUNT=1', '2026-10-11T00:00');
      expect(r.seriesEnded, isTrue);
    });

    test('§5.9.4 종료일이 이미 지났으면 COUNT 가 남아도 닫힌다', () {
      final r = completeAt(
        'RRULE:FREQ=DAILY;COUNT=5;UNTIL=20261015',
        '2026-10-11T00:00',
      );
      expect(r.seriesEnded, isTrue);
    });

    test('§5.9.4 기준 "0"(마감 기준)은 하한이 없어 지금처럼 다음 회차로 간다', () {
      final r = completeAt(
        'RRULE:FREQ=DAILY;COUNT=3',
        '2026-10-11T00:00',
        basis: '0',
      );
      expect(r.original.start, parseWall('2026-10-12T00:00'));
    });
  });

  test('§5.9.4 기준 "1"(완료일)의 밀린 COUNT 는 완료한 다음 날로 가고 한 번 줄어든다', () {
    final r = completeAt(
      'RRULE:FREQ=DAILY;COUNT=3',
      '2026-10-11T00:00',
      basis: '1',
    );
    expect(r.seriesEnded, isFalse);
    expect(r.original.start, parseWall('2026-10-22T00:00'));
    expect(r.original.rule, contains('COUNT=2'));
  });

  group('§5.9.7 마지막 회차의 하위 (6A 결A6·A13)', () {
    test('§5.9.7 마지막 회차를 완료해도 반복 하위와 그 아래는 열려 있다', () {
      final r = last([
        RepeatTask(
          id: 'c',
          parentId: 'orig',
          rule: 'RRULE:FREQ=DAILY',
          basis: '0',
        ),
        RepeatTask(id: 'g', parentId: 'c'),
        RepeatTask(id: 'p', parentId: 'orig'),
      ]);
      expect([for (final c in r.childrenReset) c.id], ['p']);
    });

    test('§5.9.7 마지막 회차를 완료해도 이미 끝난 하위의 완료 시각은 그대로다', () {
      final done = parseWall('2026-10-01T09:00');
      final r = last([
        RepeatTask(id: 'd', parentId: 'orig', status: 2, completedAt: done),
        RepeatTask(id: 'a', parentId: 'orig', status: -1, completedAt: done),
      ]);
      expect([
        for (final c in r.childrenReset)
          if (c.completedAt != done) c.id,
      ], isEmpty);
    });

    test('§5.9.7 다음 회차가 있을 때 반복 하위의 사본은 규칙이 없고 원본 하위는 규칙 그대로다', () {
      final r = completeAt(
        'RRULE:FREQ=DAILY',
        '2026-10-21T00:00',
        children: [
          RepeatTask(
            id: 'c',
            parentId: 'orig',
            rule: 'RRULE:FREQ=DAILY',
            basis: '0',
          ),
        ],
      );
      expect(r.childCopies.single.rule, isNull);
      expect(r.childrenReset.single.rule, 'RRULE:FREQ=DAILY');
      expect(r.childrenReset.single.status, 0);
    });
  });
}
