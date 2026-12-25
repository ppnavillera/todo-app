import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/custom_draft.dart';
import 'package:todo_app/core/rules/recurrence/custom_rule.dart';
import 'package:todo_app/core/rules/recurrence/preset.dart';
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
        final opened = draft(rule: rule, basis: basis);
        final again = opened.toResult()!;
        expect(again.rule, rule, reason: rule);
        expect(again.basis, basis, reason: rule);
        // 안 바꾼 화면은 저장된 글을 그대로 돌려주므로, 읽기는 화면 값으로 만든 규칙으로 본다.
        final built = buildCustomRule(opened.toInput())!;
        // 간격 1 은 쓰지 않는다.
        expect(
          built.rule,
          rule.replaceFirst(';INTERVAL=1;', ';'),
          reason: rule,
        );
        expect(built.basis, basis, reason: rule);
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

  group('§5.9.2 화면에 없는 건너뛰기 플래그와 매년의 일자', () {
    test('§5.9.3 공식 근무일·공식 휴일 규칙을 다시 저장해도 플래그가 남는다', () {
      for (final preset in const [
        Preset.officialWorkday,
        Preset.officialHoliday,
      ]) {
        final rule = presetRule(preset, start: d(2026, 12, 24))!;
        expect(
          draft(rule: rule, basis: '2').toResult()!.rule,
          rule,
          reason: rule,
        );
      }
      expect(
        draft(
          rule: 'ERULE:NAME=CUSTOM;BYDATE=20261224;TT_SKIP=HOLIDAY',
          basis: '0',
        ).toResult()!.rule,
        'ERULE:NAME=CUSTOM;BYDATE=20261224;TT_SKIP=HOLIDAY',
      );
    });

    test('§5.9.2 주기를 바꾸면 숨은 플래그는 옮기지 않고, 돌아오면 되살아난다', () {
      final rule = presetRule(Preset.officialHoliday, start: d(2026, 12, 24))!;
      final v = draft(rule: rule, basis: '2');
      expect(
        v.copyWith(unit: CustomUnit.week).toResult()!.rule,
        'RRULE:FREQ=WEEKLY;BYDAY=TH',
      );
      expect(
        v
            .copyWith(unit: CustomUnit.week)
            .copyWith(unit: CustomUnit.day)
            .toResult()!
            .rule,
        rule,
      );
    });

    test('§5.9.2 아무것도 안 바꾸면 화면에 없는 부분까지 원래 규칙 그대로', () {
      for (final rule in const [
        'RRULE:FREQ=DAILY;INTERVAL=2;TK_COMPLETEDCOUNT=3',
        'RRULE:FREQ=HOURLY;INTERVAL=6',
        'RRULE:FREQ=MONTHLY;BYDAY=2TU,4TU',
      ]) {
        final v = draft(rule: rule, basis: '0');
        expect(v.toResult()!.rule, rule, reason: rule);
        // 바꿨다가 되돌려도 그대로, 바꾼 채면 화면 값으로 만든 규칙이다.
        final changed = v.copyWith(interval: v.interval + 1);
        expect(changed.toResult()!.rule, isNot(rule), reason: rule);
        expect(
          changed.copyWith(interval: v.interval).toResult()!.rule,
          rule,
          reason: rule,
        );
      }
    });

    test('§5.9.2 특정 날짜: 시작일이 오늘보다 뒤여도 시작 전의 고른 날이 규칙에 남는다', () {
      final today = d(2026, 12, 24);
      final v = draft(
        start: d(2027, 1, 30),
      ).withTab(CustomBasisTab.dates).toggleDate(d(2027, 1, 5), today: today);
      expect(v.toResult()!.rule, 'ERULE:NAME=CUSTOM;BYDATE=20270105,20270130');
    });

    test('§5.9.2 매년의 일자는 고른 달에 없을 때만 마지막 날로 쓴다', () {
      final v = draft(start: d(2026, 12, 31)).copyWith(unit: CustomUnit.year);
      final february = v.copyWith(month: 2);
      expect(february.effectiveYearDay, 29);
      expect(february.copyWith(month: 10).effectiveYearDay, 31);
      expect(
        february.toResult()!.rule,
        'RRULE:FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=29',
      );
    });
  });
}
