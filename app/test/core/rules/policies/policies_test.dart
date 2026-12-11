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

    test(
      '§5.11.9 §11.8 00 §10 값이 정해진 행: 되돌리기 3000ms(Q10), 칩 24시간 이상 1470, 완료 불러오기 50, 15분 단위',
      () {
        expect(undoNoticeDuration, const Duration(milliseconds: 3000));
        expect(chipOver24hBottomMinute, 1470);
        expect(completedLoadMoreCount, 50);
        expect(dragSnapMinutes, const Duration(minutes: 15));
        expect(dateTimeUntilMargin, const Duration(seconds: 1));
        expect(editScopeChoiceLabels, ['현재 반복', '지금부터 모든 반복', '모든 반복']);
      },
    );

    test(
      '§5.14.4 §11.8 바뀐 줄: 무료 배경음은 none·v4_bg_sound_clock 만, 집중 기록 직접 추가 30일(수정 30일은 [확인]이라 정책이 아님)',
      () {
        expect(freeBackgroundSounds, ['none', 'v4_bg_sound_clock']);
        expect(focusRecordAddWithinDays, 30);
        expect(quickAddNaturalLanguageMode, 'spec-ext-13.2-first-patterns');
      },
    );

    test('§5.11.9 Q41 Q45 Q44 새로 정한 갈래의 기본값', () {
      expect(sortDescendingKeys, {'priority'});
      expect(sortMissingValuesLast, true);
      expect(creationModifiedTimeChoicesEnabled, false);
      expect(chipBottomTrimAppliedOnce, true);
      expect(smartListUnknownModeShown, false);
      expect(smartListMode3HiddenForSoloUse, true);
    });

    test('§5.11.12 4A-1 메뉴 순서: 대분류는 원본 화면, 특수 목록끼리는 전체·오늘·내일·다음 7일 [추정]', () {
      expect(menuItemOrder, ['pinned', 'smart', 'inbox', 'tags', 'lists']);
      expect(smartListMenuOrder, ['all', 'today', 'tomorrow', 'week']);
    });

    test('§5.7 Q87 4A 임시: 빠른 추가는 저장 뒤 창을 열어 두고, 새 할 일 단축키는 N', () {
      expect(quickAddKeepsOpenAfterSave, true);
      expect(newTaskShortcutKey, 'n');
    });
  });

  group('4A-2 정책 상수 바탕 (계약 8장 새 값 표)', () {
    test(
      '§5.5 Q85 새로 정함: 부모 완료는 미완료 자손 전부를 닫는다 (closeAllDescendants 는 completeChildrenWithParent 와 함께)',
      () {
        expect(completeChildrenWithParent, true);
        expect(closeAllDescendants, true);
      },
    );

    test(
      '§5.11.9 Q95 (1)(2)(3) K2: 행 날짜·날짜 정렬 갈래, 그룹 「사용자 설정」은 「없음」처럼, 특수 보기 기본값',
      () {
        expect(rowDateUsesDueElseStart, true);
        expect(sortDateFollowsRowDate, true);
        expect(groupCustomBehavesAsNone, true);
        expect(specialViewDefaults.keys, [
          'today',
          'all',
          'tomorrow',
          'week',
          'tag',
          'group',
        ]);
        for (final k in ['today', 'all', 'tomorrow']) {
          expect(specialViewDefaults[k], {
            'groupBy': 'none',
            'sortBy': 'priority',
          }, reason: '§5.11.9 K2 (c) 오늘·전체·내일');
        }
        expect(specialViewDefaults['week'], {
          'groupBy': 'dueDate',
          'sortBy': 'priority',
        }, reason: '§5.11.2 다음 7일은 날짜 그룹');
        for (final k in ['tag', 'group']) {
          expect(specialViewDefaults[k], {
            'groupBy': 'list',
            'sortBy': 'priority',
          }, reason: '§5.11.9 K2 (c) 태그·폴더 보기');
        }
      },
    );

    test(
      '§5.11.9 Q95 (6) 저장 문자열: 칩 ↔ 문자열이 00 §2.2 의 custom·none·asc 와 맞고, 특수 보기 기본값은 모두 이 문자열이다',
      () {
        expect(sortGroupStoredValues['customOrder'], 'custom');
        expect(sortGroupStoredValues['none'], 'none');
        expect(sortGroupStoredValues['ascending'], 'asc');
        expect(sortGroupStoredValues['descending'], 'desc');
        expect(sortGroupStoredValues.keys.toSet(), {
          'customOrder',
          'dueDate',
          'createdAt',
          'modifiedAt',
          'title',
          'tag',
          'priority',
          'list',
          'none',
          'ascending',
          'descending',
        });
        expect(
          sortGroupStoredValues.values.toSet().length,
          sortGroupStoredValues.length,
          reason: '저장 문자열은 서로 달라야 되읽을 수 있다',
        );
        final stored = sortGroupStoredValues.values.toSet();
        for (final defaults in specialViewDefaults.values) {
          expect(stored, containsAll(defaults.values));
        }
      },
    );

    test('§5.11.2 Q95 (5) H-d: 다음 7일 묶음 갈래 둘', () {
      expect(weekOverdueGroupedTogether, true);
      expect(weekSpanningGroupDay, true);
    });

    test('§5.11.2 Q95 (7) ② N2: 다음 7일의 행 글자가 날짜 머리글을 따르는 갈래 [추정]', () {
      expect(weekRowDateFollowsHeader, true);
    });

    test(
      '§5.11.10 §5.11.2 Q87 V3·V4: 완료 항목 보이기와 오늘 목록 「하위 할 일 보이기」 기본은 보이기',
      () {
        expect(defaultShowCompleted, true);
        expect(showChecklistItemsInSmartLists, true);
      },
    );

    test('§4.5 Q96: 우선순위 5·3·1·0 색은 정수 ARGB(불투명)이고 서로 다르다', () {
      expect(priorityColors.keys, [5, 3, 1, 0]);
      for (final argb in priorityColors.values) {
        expect(argb >> 24, 0xFF, reason: '불투명');
      }
      expect(priorityColors.values.toSet().length, 4);
    });

    test(
      '§4.2 Q96: 목록 색 칩 여섯 개(없음은 색을 비우는 칩이라 표에 없음)의 저장 값은 #RRGGBB 이고 순서가 칩 순서다',
      () {
        expect(listColorChoices.keys, ['빨강', '주황', '노랑', '연두', '초록', '파랑']);
        for (final hex in listColorChoices.values) {
          expect(RegExp(r'^#[0-9A-F]{6}$').hasMatch(hex), isTrue, reason: hex);
        }
        expect(listColorChoices.values.toSet().length, 6);
      },
    );

    test(
      '§5.11.9 Q95 (4) [추정] 문구: 완료 안내 본문·「기한 초과」·「날짜 없음」·「태그 없음」과 머리글 꼴',
      () {
        expect(taskCompletedNoticeText, '작업이 완료되었습니다.');
        expect(groupHeaderOverdueText, '기한 초과');
        expect(groupHeaderNoDateText, '날짜 없음');
        expect(groupHeaderNoTagText, '태그 없음');
        expect(groupHeaderDatePattern, '{요일}, {M}월 {d}일');
        expect(groupHeaderCreatedPattern, '{M}월 {d}일');
      },
    );
  });
}
