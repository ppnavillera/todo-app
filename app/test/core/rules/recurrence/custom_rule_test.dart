import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/custom_rule.dart';

void main() {
  group('§5.9.2 사용자 지정 반복 결과 [확인]', () {
    test('§5.9.2 예: 이틀마다 → FREQ=DAILY;INTERVAL=2, 기준 "0"', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'DAILY',
          interval: 2,
        ),
      )!;
      expect(r, const CustomRuleResult('RRULE:FREQ=DAILY;INTERVAL=2', '0'));
    });

    test('§5.9.2 예: 2주마다 월·수 → FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'WEEKLY',
          interval: 2,
          weekdays: ['MO', 'WE'],
        ),
      )!;
      expect(r.rule, 'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE');
    });

    test('§5.9.2 예: 매월 15일 → BYMONTHDAY=15 (요일 목록이 빌 때 일자)', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'MONTHLY',
          monthDay: 15,
        ),
      )!;
      expect(r.rule, 'RRULE:FREQ=MONTHLY;BYMONTHDAY=15');
    });

    test('§5.9.2 예: 매년 3월 14일 → FREQ=YEARLY;BYMONTH=3;BYMONTHDAY=14', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'YEARLY',
          month: 3,
          monthDay: 14,
        ),
      )!;
      expect(r.rule, 'RRULE:FREQ=YEARLY;BYMONTH=3;BYMONTHDAY=14');
    });

    test('§5.9.2 예: 매월 n번째 요일 BYDAY=2TU, 5번째 주는 −1 (BYDAY=-1FR)', () {
      final second = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'MONTHLY',
          weekdays: ['TU'],
          nthWeek: 2,
          monthDay: 9,
        ),
      )!;
      expect(second.rule, 'RRULE:FREQ=MONTHLY;BYDAY=2TU');
      final fifth = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'MONTHLY',
          weekdays: ['FR'],
          nthWeek: 5,
        ),
      )!;
      expect(fifth.rule, 'RRULE:FREQ=MONTHLY;BYDAY=-1FR');
      expect(byDayToken(5, 'FR'), '-1FR');
    });

    test('§5.9.2 매월: 근무일 플래그가 켜져 있으면 그것만 넣는다 (일자·요일 없음)', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'MONTHLY',
          workdayFlag: -1,
          monthDay: 15,
          weekdays: ['MO'],
        ),
      )!;
      expect(r.rule, 'RRULE:FREQ=MONTHLY;TT_WORKDAY=-1');
    });

    test('§5.9.2 간격 0 은 1 로 바꾼다 (INTERVAL 을 쓰지 않음)', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'DAILY',
          interval: 0,
        ),
      )!;
      expect(r.rule, 'RRULE:FREQ=DAILY');
    });

    test('§5.9.2 마감일 기준도 주말·공휴일 건너뛰기 플래그를 규칙에 그대로 옮긴다', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.due,
          freq: 'DAILY',
          skipHoliday: true,
          skipWeekend: true,
        ),
      )!;
      expect(r.rule, 'RRULE:FREQ=DAILY;TT_SKIP=HOLIDAY,WEEKEND');
    });

    test('§5.9.2 완료일 기준: 주기와 간격(0 이하면 1)만, 요일·일자는 넣지 않고 기준 "1"', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.completion,
          freq: 'MONTHLY',
          interval: -3,
          weekdays: ['MO'],
          monthDay: 15,
        ),
      )!;
      expect(r, const CustomRuleResult('RRULE:FREQ=MONTHLY', '1'));
      final w = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.completion,
          freq: 'WEEKLY',
          interval: 2,
        ),
      )!;
      expect(w.rule, 'RRULE:FREQ=WEEKLY;INTERVAL=2');
    });

    test('§5.9.2 완료일 기준 매주 주기면 주말 건너뛰기는 끈다 (공휴일 건너뛰기는 그대로)', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.completion,
          freq: 'WEEKLY',
          skipWeekend: true,
          skipHoliday: true,
        ),
      )!;
      expect(r.rule, 'RRULE:FREQ=WEEKLY;TT_SKIP=HOLIDAY');
    });

    test('§5.9.2 날짜 직접 선택: ERULE:NAME=CUSTOM;BYDATE=…, 기준 "0"', () {
      final r = buildCustomRule(
        const CustomRuleInput(
          tab: CustomBasisTab.dates,
          dates: ['20261021', '20261023'],
          count: 2,
        ),
      )!;
      expect(
        r,
        const CustomRuleResult(
          'ERULE:NAME=CUSTOM;BYDATE=20261021,20261023;COUNT=2',
          '0',
        ),
      );
    });

    test(
      '§5.9.2 날짜를 모두 지우면 결과 값 없음 → 반복 없음(정책 noRuleReturnedMeansNoRepeat)',
      () {
        final r = buildCustomRule(
          const CustomRuleInput(tab: CustomBasisTab.dates),
        );
        expect(r, isNull);
        expect(ruleOrNoRepeat(r), isNull);
      },
    );
  });

  group('§5.9.2 매월 여러 일자와 매년 n번째 요일', () {
    CustomRuleResult build({
      String freq = 'MONTHLY',
      List<int> monthDays = const [],
      int? monthDay,
      int? month,
      List<String> weekdays = const [],
    }) => buildCustomRule(
      CustomRuleInput(
        tab: CustomBasisTab.due,
        freq: freq,
        monthDays: monthDays,
        monthDay: monthDay,
        month: month,
        weekdays: weekdays,
      ),
    )!;

    test('§5.9.2 여러 일자는 오름차순, 마지막 날(-1)은 뒤, 겹침은 한 번', () {
      expect(
        build(monthDays: [-1, 15, 1, 15]).rule,
        'RRULE:FREQ=MONTHLY;BYMONTHDAY=1,15,-1',
      );
    });

    test('§5.9.2 여러 일자가 비어 있으면 monthDay 하나', () {
      expect(build(monthDay: 24).rule, 'RRULE:FREQ=MONTHLY;BYMONTHDAY=24');
    });

    test('§5.9.2 매년 n번째 요일은 주차를 붙인 토큰으로, 일자 없이', () {
      expect(
        build(freq: 'YEARLY', month: 3, weekdays: ['2TU']).rule,
        'RRULE:FREQ=YEARLY;BYMONTH=3;BYDAY=2TU',
      );
    });
  });
}
