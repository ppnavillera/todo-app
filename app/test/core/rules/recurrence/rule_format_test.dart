import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/repeat_basis.dart';
import 'package:todo_app/core/rules/recurrence/repeat_rule.dart';

void main() {
  group('§5.9.1 저장 형식 [확인]', () {
    test('§5.9.1 앞에 RRULE: 이 없으면 붙여서 읽고 쓸 때는 붙인다', () {
      final rule = RepeatRule.tryParse('FREQ=DAILY;INTERVAL=2')!;
      expect(rule.format(), 'RRULE:FREQ=DAILY;INTERVAL=2');
      expect(RepeatRule.tryParse('RRULE:FREQ=DAILY;INTERVAL=2')!.format(), 'RRULE:FREQ=DAILY;INTERVAL=2');
      expect(RepeatRule.tryParse('rrule:freq=daily')!.freq, 'DAILY');
      expect(RepeatRule.tryParse(''), isNull);
      expect(RepeatRule.tryParse(null), isNull);
    });

    test('§5.9.1 FREQ 7가지(초·분·시·일·주·월·년)를 모두 받는다', () {
      for (final f in ['SECONDLY', 'MINUTELY', 'HOURLY', 'DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY']) {
        expect(RepeatRule.tryParse('FREQ=$f')!.freq, f);
        expect(RepeatRule.tryParse('RRULE:FREQ=$f')!.format(), 'RRULE:FREQ=$f');
      }
    });

    test('§5.9.1 확장 키는 TK_COMPLETEDCOUNT → TT_SKIP → TT_WORKDAY 순으로 쓴다 (섞여 들어와도)', () {
      final rule = RepeatRule.tryParse('RRULE:FREQ=MONTHLY;TT_WORKDAY=-1;TT_SKIP=WEEKEND,HOLIDAY;COUNT=5;TK_COMPLETEDCOUNT=2')!;
      expect(rule.format(), 'RRULE:FREQ=MONTHLY;COUNT=5;TK_COMPLETEDCOUNT=2;TT_SKIP=HOLIDAY,WEEKEND;TT_WORKDAY=-1');
      expect(rule.completedCount, 2);
      expect(rule.workday, -1);
      expect(rule.skip, ['HOLIDAY', 'WEEKEND']);
    });

    test('§5.9.1 TT_SKIP 은 켜진 것만 적는다 (없으면 키도 없다)', () {
      expect(RepeatRule.tryParse('RRULE:FREQ=DAILY;TK_COMPLETEDCOUNT=1')!.format(), 'RRULE:FREQ=DAILY;TK_COMPLETEDCOUNT=1');
    });

    test('§5.9.1 [미확인] 표준 부분 키 순서는 FREQ 를 맨 앞에 쓴다', () {
      expect(RepeatRule.tryParse('INTERVAL=2;FREQ=WEEKLY;BYDAY=MO')!.format(), 'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO');
    });

    test('§5.9.1 날짜 직접 선택 ERULE:NAME=CUSTOM;BYDATE=… 은 그대로 읽고 쓴다 (+COUNT·UNTIL·TT_SKIP=HOLIDAY)', () {
      const text = 'ERULE:NAME=CUSTOM;BYDATE=20261021,20261023;COUNT=2';
      final rule = RepeatRule.tryParse(text)!;
      expect(rule.format(), text);
      expect(rule.isDatesMode, isTrue);
      expect(rule.byDate, ['20261021', '20261023']);
      const full = 'ERULE:NAME=CUSTOM;BYDATE=20261021;UNTIL=20261231;TT_SKIP=HOLIDAY';
      expect(RepeatRule.tryParse(full)!.format(), full);
    });

    test('§5.9.1 음력 등 다른 달력 표지는 읽을 때 보존한다', () {
      const text = 'RRULE:FREQ=YEARLY;LUNAR=1;BYMONTH=3;BYMONTHDAY=14';
      expect(RepeatRule.tryParse(text)!.format(), text);
      expect(RepeatRule.tryParse('RRULE:FREQ=YEARLY;KOREAN;BYMONTH=3')!.format(), 'RRULE:FREQ=YEARLY;KOREAN;BYMONTH=3');
    });

    test('§5.9.1 망각 곡선 ERULE 은 읽고 그대로 쓴다 (MVP 밖)', () {
      const text = 'ERULE:NAME=FORGETTINGCURVE;CYCLE=3;COUNT=5';
      expect(RepeatRule.tryParse(text)!.format(), text);
      expect(RepeatRule.tryParse(text)!.isDatesMode, isFalse);
    });
  });

  group('§5.9.5 반복 기준 값과 화면 기준의 대응 [확인]', () {
    test('§5.9.5 due↔"0", completion↔"1", dates↔"0"+날짜 목록 모드, preset↔"2"', () {
      expect(RepeatBasis.due.stored, '0');
      expect(RepeatBasis.completion.stored, '1');
      expect(RepeatBasis.dates.stored, '0');
      expect(RepeatBasis.preset.stored, '2');
      expect(basisFromStored('0', null), RepeatBasis.due);
      expect(basisFromStored('1', null), RepeatBasis.completion);
      expect(basisFromStored('2', null), RepeatBasis.preset);
      expect(basisFromStored('0', RepeatRule.tryParse('ERULE:NAME=CUSTOM;BYDATE=20261021')), RepeatBasis.dates);
    });

    test('§5.9.5 뒷 회차 하나만 완료한 사본 = 기준 "2"', () {
      expect(completedCopyBasis, '2');
    });

    test('§5.9.5 사용자 지정 화면 탭 판정: 저장 값 없음 → 마감일, "1" → 완료일, 날짜 목록 모드 → 날짜 직접 선택, 마감일만 보이기 → 마감일 고정', () {
      expect(customTabFor(null, null), CustomTab.due);
      expect(customTabFor('0', RepeatRule.tryParse('FREQ=DAILY')), CustomTab.due);
      expect(customTabFor('1', RepeatRule.tryParse('FREQ=DAILY')), CustomTab.completion);
      expect(customTabFor('0', RepeatRule.tryParse('ERULE:NAME=CUSTOM;BYDATE=20261021')), CustomTab.dates);
      expect(customTabFor('1', null, dueOnly: true), CustomTab.due);
      expect(customTabFor('0', RepeatRule.tryParse('ERULE:NAME=CUSTOM;BYDATE=20261021'), dueOnly: true), CustomTab.due);
    });
  });
}
