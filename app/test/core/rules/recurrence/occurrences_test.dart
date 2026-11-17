import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/expand.dart';
import 'package:todo_app/core/rules/recurrence/holidays.dart';
import 'package:todo_app/core/rules/recurrence/holidays_kr.g.dart';
import 'package:todo_app/core/rules/recurrence/occurrences.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

DateTime? wall(Object? v) => v == null ? null : parseWall(v as String);

List<DateTime> run(
  String? rule, {
  String start = '2026-10-21T09:00',
  String? basis = '0',
  String today = '2026-10-21T08:00',
  bool completion = false,
  int limit = 3,
  List<DateTime> ex = const [],
  bool? exConsume,
}) =>
    occurrences(
      ruleText: rule,
      start: parseWall(start),
      basis: basis,
      today: parseWall(today),
      forCompletion: completion,
      limit: limit,
      exDates: ex,
      exDatesConsumeCountOverride: exConsume,
    );

List<String> text(List<DateTime> l) => [for (final d in l) formatWall(d)];

void main() {
  initZones();

  runCases('s5_9_6_b_occurrences.json', '§5.9.6 B §5.9.4 발생일 계산 (shared-testdata)', (c, zone) {
    final list = occurrences(
      ruleText: c.input['rule'] as String?,
      start: wall(c.input['start']),
      basis: c.input['basis'] as String?,
      today: wall(c.input['today'])!,
      completedAt: wall(c.input['completedAt']),
      forCompletion: c.input['forCompletion'] as bool,
      callerLowerBound: wall(c.input['lowerBound']),
      exDates: [for (final e in (c.input['exDates'] as List)) parseWall(e as String)],
      limit: c.input['limit'] as int,
    );
    expect(text(list), (c.expect['dates'] as List).cast<String>());
  });

  forEachZone('§5.9.4 반복 돌리기 제한', (_, _) {
    test('§5.9.4 최대 3000번까지만 돈다 (매일 반복, 한도 5000 요청 → 3000개)', () {
      final list = run('FREQ=DAILY', limit: 5000, start: '2026-01-01T09:00');
      expect(list.length, 3000);
      expect(formatWall(list.last), formatWall(addDays(parseWall('2026-01-01T09:00'), 2999)));
    });

    test('§5.9.4 반복 안 하는 할 일(규칙 없음)은 다음 발생일이 없다', () {
      expect(
        nextOccurrence(ruleText: null, start: parseWall('2026-10-21T09:00'), basis: '0', today: parseWall('2026-10-21T08:00')),
        isNull,
      );
      expect(run('', limit: 3), isEmpty);
      expect(run('FREQ=NONE'), isEmpty);
      expect(occurrences(ruleText: 'FREQ=DAILY', start: null, basis: '0', today: parseWall('2026-10-21T08:00')), isEmpty);
    });

    test('§5.9.4 제외 날짜가 횟수를 쓰는지는 정책 갈래(기본 쓰지 않음, 반대 갈래는 씀)', () {
      final ex = [parseWall('2026-10-22T09:00')];
      expect(text(run('FREQ=DAILY;COUNT=3', limit: 10, ex: ex)), ['2026-10-21T09:00', '2026-10-23T09:00', '2026-10-24T09:00']);
      expect(text(run('FREQ=DAILY;COUNT=3', limit: 10, ex: ex, exConsume: true)), ['2026-10-21T09:00', '2026-10-23T09:00']);
    });

    test('§5.9.4 다음 발생일: 완료 처리용 (시작점보다 늦은 첫 발생일)', () {
      final next = nextOccurrence(
          ruleText: 'FREQ=WEEKLY;BYDAY=WE;COUNT=3',
          start: parseWall('2026-10-21T09:00'),
          basis: '0',
          today: parseWall('2026-10-21T10:00'));
      expect(formatWall(next!), '2026-10-28T09:00');
    });

    test('§5.9.3 COUNT=n 시리즈는 정확히 n번 완료하면 다음 발생일이 없다 (COUNT=1 이면 없음)', () {
      DateTime? next(String rule) => nextOccurrence(
          ruleText: rule, start: parseWall('2026-10-21T09:00'), basis: '0', today: parseWall('2026-10-21T10:00'));
      expect(next('FREQ=DAILY;COUNT=2'), isNotNull);
      expect(next('FREQ=DAILY;COUNT=1'), isNull);
    });
  });

  group('§5.9.1 공휴일·공식 근무일 판정 (Q37 표)', () {
    test('§5.9.1 표에 든 날은 공휴일이고 공식 근무일은 공휴일이 아닌 평일이다 [추정]', () {
      expect(isHoliday(parseWall('2026-02-17')), isTrue); // 설날
      expect(isHoliday(parseWall('2026-02-20')), isFalse);
      expect(isOfficialWorkday(parseWall('2026-02-17')), isFalse);
      expect(isOfficialWorkday(parseWall('2026-02-20')), isTrue);
      expect(isOfficialWorkday(parseWall('2026-02-21')), isFalse); // 토요일
    });

    test('§5.9.1 Q37 표에 없는 해의 날은 공휴일 없음 (평일은 공식 근무일)', () {
      expect(holidaysKrYears, [2026, 2027]);
      expect(isHoliday(parseWall('2030-01-01')), isFalse);
      expect(isOfficialWorkday(parseWall('2030-01-01')), isTrue); // 2030-01-01 은 화요일
    });

    test('§5.9.1 [추정] 반대 갈래: 공휴일 표를 보지 않으면 평일은 모두 근무일', () {
      expect(isOfficialWorkday(parseWall('2026-02-17'), excludeHolidays: false), isTrue);
    });

    test('§5.9.1 그달 첫·마지막 근무일', () {
      expect(formatWall(firstWorkdayOfMonth(2027, 1)), '2027-01-04T00:00');
      expect(formatWall(lastWorkdayOfMonth(2026, 10)), '2026-10-30T00:00');
    });
  });

  forEachZone('§5.13.1 Q12 회차 펼치기', (_, _) {
    List<DateTime> expand({bool both = true}) => expandOccurrences(
          ruleText: 'FREQ=DAILY',
          start: parseWall('2026-06-01T09:00'),
          basis: '0',
          baseDate: parseWall('2026-10-21T00:00'),
          includeBothEnds: both,
        );

    test('§5.13.1 Q12 양 끝 포함: 기준일 −30일과 +60일이 모두 나와 91개, −31일·+61일은 없다', () {
      final list = expand();
      expect(list.length, 91);
      expect(formatWall(list.first), '2026-09-21T09:00');
      expect(formatWall(list.last), '2026-12-20T09:00');
    });

    test('§5.13.1 Q12 반대 갈래(양 끝 제외): 89개', () {
      final list = expand(both: false);
      expect(list.length, 89);
      expect(formatWall(list.first), '2026-09-22T09:00');
      expect(formatWall(list.last), '2026-12-19T09:00');
    });

    test('§5.13.1 제외 날짜와 UNTIL 이후는 펼친 결과에서 빠진다', () {
      final list = expandOccurrences(
        ruleText: 'FREQ=DAILY;UNTIL=20261001',
        start: parseWall('2026-06-01T09:00'),
        basis: '0',
        baseDate: parseWall('2026-10-21T00:00'),
        exDates: [parseWall('2026-09-25T09:00')],
      );
      expect(list.first, parseWall('2026-09-21T09:00'));
      expect(list.last, parseWall('2026-10-01T09:00'));
      expect(list.contains(parseWall('2026-09-25T09:00')), isFalse);
      expect(list.length, 10);
    });

    test('§5.13.1 구간 값은 policies 의 상수를 따른다 (인자로 바꿔 시험)', () {
      final list = expandOccurrences(
        ruleText: 'FREQ=DAILY',
        start: parseWall('2026-06-01T09:00'),
        basis: '0',
        baseDate: parseWall('2026-10-21T00:00'),
        daysBefore: 1,
        daysAfter: 1,
      );
      expect(list.length, 3);
    });
  });
}
