import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

void main() {
  group('00 §10 정책 상수 값', () {
    test('§5.2 기존 상수의 이름·값은 그대로다 (동기화 엔진·1T 검사가 읽는다)', () {
      expect(validateTitleBeforeSave, false);
      expect(autosaveSavesValueAtRunTime, true);
      expect(quickInputBlockBlankTitle, true);
      expect(occurrenceExpandDaysBefore, 30);
      expect(occurrenceExpandDaysAfter, 60);
      expect(monthGridTrialDays, 7);
      expect(focusDurationMaxMinutes, isNull);
      expect(focusRecordAddWithinDays, 30);
      expect(pullOverlapMs, 5000);
      expect(signalCollectMs, 300);
      expect(pullPageSize, 500);
      expect(syncRetryIntervalMs, 3000);
    });

    test('§5.6 Q39 주 시작 요일은 일·월·토 세 가지(설정 값 0·1·2)이고 기본값은 일요일', () {
      expect(WeekStartDay.values.length, 3);
      expect(WeekStartDay.fromSetting(0), WeekStartDay.sunday);
      expect(WeekStartDay.fromSetting(1), WeekStartDay.monday);
      expect(WeekStartDay.fromSetting(2), WeekStartDay.saturday);
      expect(WeekStartDay.fromSetting(3), isNull);
      expect(WeekStartDay.fromSetting(-1), isNull);
      expect(defaultWeekStartDay, WeekStartDay.sunday);
      expect(WeekStartDay.sunday.weekday, DateTime.sunday);
    });

    test('§5.13.1 Q12 회차 펼치기: 양 끝 포함은 정책 상수(기본 true)', () {
      expect(occurrenceExpandIncludesBothEnds, true);
    });

    test('§5.11.9 §11.8 00 §10 값이 정해진 행: 되돌리기 3000ms(Q10), 칩 24시간 이상 1470, 완료 불러오기 50, 15분 단위', () {
      expect(undoNoticeDuration, const Duration(milliseconds: 3000));
      expect(chipOver24hBottomMinute, 1470);
      expect(completedLoadMoreCount, 50);
      expect(dragSnapMinutes, const Duration(minutes: 15));
      expect(dateTimeUntilMargin, const Duration(seconds: 1));
      expect(editScopeChoiceLabels, ['현재 반복', '지금부터 모든 반복', '모든 반복']);
    });

    test('§5.14.4 §11.8 바뀐 줄: 무료 배경음은 none·v4_bg_sound_clock 만, 집중 기록 수정·추가 30일', () {
      expect(freeBackgroundSounds, ['none', 'v4_bg_sound_clock']);
      expect(focusRecordEditWithinDays, 30);
      expect(focusRecordAddWithinDays, 30);
      expect(quickAddNaturalLanguageMode, 'spec-ext-13.2-first-patterns');
    });

    test('§5.11.9 Q41 Q45 Q44 새로 정한 갈래의 기본값', () {
      expect(sortDescendingKeys, {'priority'});
      expect(sortMissingValuesLast, true);
      expect(creationModifiedTimeChoicesEnabled, false);
      expect(chipBottomTrimAppliedOnce, true);
      expect(smartListUnknownModeShown, false);
      expect(smartListMode3HiddenForSoloUse, true);
    });
  });
}
