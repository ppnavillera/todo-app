import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/custom_draft.dart';
import 'package:todo_app/core/rules/recurrence/custom_rule.dart';
import 'package:todo_app/core/rules/recurrence/repeat_end.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

/// 2026-12-24 는 목요일이고 그 달의 네번째 목요일이다.
CustomDraft draft({String? rule, String? basis, DateTime? start}) =>
    CustomDraft.from(
      rule: rule,
      basis: basis,
      start: start ?? d(2026, 12, 24),
      today: d(2026, 12, 24),
    );

void main() {
  group('§5.9.2 사용자 지정 화면의 처음 값', () {
    test('§5.9.2 캡처 36: 규칙이 없으면 만기일 기준, 1주, 시작일 요일', () {
      final v = draft();
      expect(v.tab, CustomBasisTab.due);
      expect(v.unit, CustomUnit.week);
      expect(v.interval, 1);
      expect(v.weekdays, {'TH'});
      expect(v.monthDays, {24});
      expect(v.nthWeek, 4);
      expect(v.nthWeekday, 'TH');
      expect(v.toResult()!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=TH');
      expect(v.toResult()!.basis, '0');
    });

    test('§5.9.2 다섯째 주의 시작일은 「마지막」', () {
      expect(draft(start: d(2026, 12, 31)).nthWeek, lastWeek);
    });

    test('§5.9.2 저장된 규칙을 다시 열면 같은 규칙이 나온다', () {
      for (final (rule, basis) in const [
        ('RRULE:FREQ=DAILY;INTERVAL=2', '0'),
        ('RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE', '0'),
        ('RRULE:FREQ=MONTHLY;BYMONTHDAY=1,15,-1', '0'),
        ('RRULE:FREQ=MONTHLY;BYDAY=2TU', '0'),
        ('RRULE:FREQ=MONTHLY;BYDAY=-1FR', '0'),
        ('RRULE:FREQ=MONTHLY;TT_WORKDAY=-1', '0'),
        ('RRULE:FREQ=YEARLY;BYMONTH=3;BYMONTHDAY=5', '0'),
        ('RRULE:FREQ=YEARLY;BYMONTH=3;BYDAY=2TU', '0'),
        ('RRULE:FREQ=MONTHLY;BYMONTHDAY=24;COUNT=3', '0'),
        ('RRULE:FREQ=MONTHLY;BYMONTHDAY=24;UNTIL=20270301', '0'),
        ('RRULE:FREQ=MONTHLY;INTERVAL=1;TT_SKIP=WEEKEND', '1'),
        ('ERULE:NAME=CUSTOM;BYDATE=20261224,20261226;COUNT=2', '0'),
      ]) {
        final again = draft(rule: rule, basis: basis).toResult()!;
        expect(
          again.rule,
          rule == 'RRULE:FREQ=MONTHLY;INTERVAL=1;TT_SKIP=WEEKEND'
              ? 'RRULE:FREQ=MONTHLY;TT_SKIP=WEEKEND'
              : rule,
          reason: rule,
        );
        expect(again.basis, basis, reason: rule);
      }
    });

    test('§5.9.2 마지막 주 토큰은 「마지막」, 종료 조건은 그대로 든다', () {
      final v = draft(
        rule: 'RRULE:FREQ=MONTHLY;BYDAY=-1FR;COUNT=4',
        basis: '0',
      );
      expect(v.monthlyMode, MonthlyMode.nth);
      expect(v.nthWeek, lastWeek);
      expect(v.end, const RepeatEndCount(4));
    });
  });

  group('§5.9.2 화면의 조작', () {
    test('§5.9.2 완료일 기준은 일·주·개월, Year 였으면 개월', () {
      final v = draft().copyWith(unit: CustomUnit.year);
      final moved = v.withTab(CustomBasisTab.completion);
      expect(moved.unit, CustomUnit.month);
      expect(moved.units, isNot(contains(CustomUnit.year)));
    });

    test('§5.9.2 요일·일자는 마지막 하나를 끄지 못한다', () {
      expect(draft().toggleWeekday('TH').weekdays, {'TH'});
      expect(draft().toggleWeekday('MO').toggleWeekday('TH').weekdays, {'MO'});
      expect(draft().toggleMonthDay(24).monthDays, {24});
      expect(draft().toggleMonthDay(-1).monthDays, {24, -1});
    });

    test('§5.9.2 요일은 월요일부터의 순서로 쓴다', () {
      expect(
        draft().toggleWeekday('MO').toResult()!.rule,
        'RRULE:FREQ=WEEKLY;BYDAY=MO,TH',
      );
    });

    test('§5.9.2 특정 날짜: 지난 날은 새로 못 고르고, 다 지우면 반복 없음', () {
      var v = draft().withTab(CustomBasisTab.dates);
      expect(v.dates, {d(2026, 12, 24)});
      v = v.toggleDate(d(2026, 12, 23), today: d(2026, 12, 24));
      expect(v.dates, {d(2026, 12, 24)});
      v = v.toggleDate(d(2026, 12, 24), today: d(2026, 12, 24));
      expect(v.dates, isEmpty);
      expect(v.toResult(), isNull);
    });

    test('§5.9.2 [확인] 완료일 기준의 매주는 주말 건너뛰기가 없다', () {
      final v = draft()
          .withTab(CustomBasisTab.completion)
          .copyWith(skipWeekend: true);
      expect(v.showsSkipWeekend, isFalse);
      expect(v.toResult()!.rule, 'RRULE:FREQ=WEEKLY');
      final daily = v.copyWith(unit: CustomUnit.day);
      expect(daily.showsSkipWeekend, isTrue);
      expect(daily.toResult()!.rule, 'RRULE:FREQ=DAILY;TT_SKIP=WEEKEND');
    });

    test('§5.9.2 보이지 않는 「주말 건너뛰기」는 규칙에 넣지 않는다', () {
      final v = draft().copyWith(skipWeekend: true);
      expect(v.showsSkipWeekend, isFalse);
      expect(v.toResult()!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=TH');
    });

    test('§5.9.2 [확인] 완료일 기준 간격 1~365', () {
      final v = draft().withTab(CustomBasisTab.completion);
      expect(v.intervalMin, 1);
      expect(v.intervalMax, 365);
    });
  });
}
