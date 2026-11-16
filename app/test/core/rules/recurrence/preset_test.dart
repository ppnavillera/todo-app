import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/preset.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

void main() {
  final start = parseWall('2026-10-21T09:00'); // 수요일

  group('§5.9.3 프리셋 [확인]', () {
    test('§5.9.3 프리셋 규칙 문자열: 매주 평일·매주 주말·공식 근무일·공식 휴일', () {
      expect(presetRule(Preset.weekdays, start: start), 'RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR');
      expect(presetRule(Preset.weekend, start: start), 'RRULE:FREQ=WEEKLY;BYDAY=SA,SU');
      expect(presetRule(Preset.officialWorkday, start: start), 'RRULE:FREQ=DAILY;TT_SKIP=HOLIDAY,WEEKEND');
      expect(presetRule(Preset.officialHoliday, start: start), 'RRULE:FREQ=DAILY;TT_SKIP=OFFICIAL_WORKDAY');
      expect(presetBasis, '2');
    });

    test('§5.9.3 매일·매주(요일)·매월(일자)·매년(날짜) 프리셋은 시작일을 따른다', () {
      expect(presetRule(Preset.daily, start: start), 'RRULE:FREQ=DAILY');
      expect(presetRule(Preset.weekly, start: start), 'RRULE:FREQ=WEEKLY;BYDAY=WE');
      expect(presetRule(Preset.monthly, start: start), 'RRULE:FREQ=MONTHLY;BYMONTHDAY=21');
      expect(presetRule(Preset.yearly, start: start), 'RRULE:FREQ=YEARLY;BYMONTH=10;BYMONTHDAY=21');
      expect(presetRule(Preset.none, start: start), isNull);
    });

    test('§5.9.3 프리셋 목록 순서: 반복 안 함 → 매일 → 매주 → 매월 → 매년 → 주중 묶음 → 휴일 묶음 → 사용자 설정', () {
      expect(presetList(), [
        Preset.none, Preset.daily, Preset.weekly, Preset.monthly, Preset.yearly,
        Preset.weekdays, Preset.officialWorkday, Preset.weekend, Preset.officialHoliday, Preset.custom,
      ]);
    });

    test('§5.9.3 「단순 목록」 설정이면 주중·휴일 묶음이 숨는다', () {
      expect(presetList(simpleList: true), [
        Preset.none, Preset.daily, Preset.weekly, Preset.monthly, Preset.yearly, Preset.custom,
      ]);
    });

    test('§5.9.3 [미확인] 묶음 노출 정책의 반대 갈래(숨김)', () {
      expect(presetList(bundlesVisible: false).contains(Preset.weekdays), isFalse);
    });

    test('§5.9.3 [확인: 웹 기준] 웹 프리셋은 매일 / 매주 / 매월 / 매년 / 매일 평일(월~금) / 사용자 설정', () {
      expect(presetList(web: true), [
        Preset.daily, Preset.weekly, Preset.monthly, Preset.yearly, Preset.weekdays, Preset.custom,
      ]);
    });

    test('§5.9.3 다시 열 때: 기준 "2"(없으면 "2")이고 간격이 1 이하일 때만 그 프리셋에 체크', () {
      expect(checkedPreset('RRULE:FREQ=DAILY', '2'), Preset.daily);
      expect(checkedPreset('RRULE:FREQ=DAILY', null), Preset.daily);
      expect(checkedPreset('RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR', '2'), Preset.weekdays);
      expect(checkedPreset('RRULE:FREQ=WEEKLY;BYDAY=SA,SU', '2'), Preset.weekend);
      expect(checkedPreset('RRULE:FREQ=DAILY;TT_SKIP=HOLIDAY,WEEKEND', '2'), Preset.officialWorkday);
      expect(checkedPreset('RRULE:FREQ=DAILY;TT_SKIP=OFFICIAL_WORKDAY', '2'), Preset.officialHoliday);
      expect(checkedPreset('RRULE:FREQ=WEEKLY;BYDAY=WE', '2'), Preset.weekly);
      expect(checkedPreset('RRULE:FREQ=MONTHLY;BYMONTHDAY=21', '2'), Preset.monthly);
      expect(checkedPreset('RRULE:FREQ=YEARLY;BYMONTH=10;BYMONTHDAY=21', '2'), Preset.yearly);
      expect(checkedPreset(null, '2'), Preset.none);
    });

    test('§5.9.3 간격이 2 이상이거나 기준이 "0"/"1" 이면 「사용자 지정」에 체크한다', () {
      expect(checkedPreset('RRULE:FREQ=DAILY;INTERVAL=2', '2'), Preset.custom);
      expect(checkedPreset('RRULE:FREQ=DAILY', '0'), Preset.custom);
      expect(checkedPreset('RRULE:FREQ=DAILY', '1'), Preset.custom);
      expect(checkedPreset('ERULE:NAME=CUSTOM;BYDATE=20261021', '0'), Preset.custom);
    });
  });
}
