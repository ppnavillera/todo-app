/// 바뀔 수 있는 값과 갈래 모음 — B-flutter.md §2, §8. 00-shared-backend.md §10, §11.8.
///
/// spec 의 [추정]·[미확인]·"앱에서 확인 필요" 값과, 00 §8 의 「예」 값·명세에 값이 없어 새로 정한 값
/// (동기화 정책, 〔바뀔 수 있음〕)만 여기에 둔다. [확인] 규칙은 그 규칙을 쓰는 모듈에 둔다.
/// 확인 결과가 나오면 이 파일과 해당 테스트만 고친다.
///
/// 각 상수 주석: spec 위치 · spec 표시 · 1차 구현 근거.
///
/// ## 00 §10 행 ↔ 상수 이름 (표의 줄 순서. §11.8 로 바뀐 줄은 바뀐 값)
///
/// 1. 저장 전 검증(빈 제목, 길이) → [validateTitleBeforeSave]
/// 2. 부모 완료 때 하위 할 일 → [completeChildrenWithParent], 4A-2 의 [closeAllDescendants]
/// 3. 빠른 지정 고급 모드 계산, S9-2 화면 → [quickDateAdvancedSameAsBasic], [quickDateS92Simple]
/// 4. 지난 요일 처리 → [pastWeekdayAdjust]
/// 5. 빠른 지정 선택 상태 되살리기 → [quickDateRestoreSelection]
/// 6. 스마트 시간 「없으면 기본값」 → [smartTimeUseDefaultWhenUnset]
/// 7. 빠른 추가 초기값, 자연어 파싱(§11.8: spec-ext 13.2 1차 패턴) → [quickAddFillsFromCaller], [quickAddNaturalLanguageMode]
/// 8. 반복 규칙 표준 부분 키 순서 → [freqKeyFirst]
/// 9. 근무일 플래그 뜻, 공식 근무일 판정 → [workdayFlagFirstLastOfMonth], [officialWorkdayIsWeekdayOutsideHolidayTable]
/// 10. 공식 휴일 규칙, 주중·휴일 묶음 노출 → [officialHolidayRuleText], [presetBundlesVisible]
/// 11. 사용자 지정 반복의 유료 여부 → [customRepeatIsPro]
/// 12. 규칙 없이 돌아왔을 때 → [noRuleReturnedMeansNoRepeat]
/// 13. 종료 조건 선택지 → [endConditionChoiceCount]
/// 14. 건너뛰기와 COUNT → [skipOneReducesCount], [skipAllReducesCount], [quickSkipReducesCount]
/// 15. 지난 회차 정리 N+1 → [pastCyclesCleanUpThroughOpenedCycle]
/// 16. 하한 0시, 완료일 기준 시작점 → [lowerBoundIsTodayMidnight], [completionBasisStartIsCompletedDayPlusOriginalTime]
/// 17. 제외 날짜가 횟수를 쓰는지 → [exDatesConsumeCount]
/// 18. 날짜·시각형 UNTIL 상한 → [dateTimeUntilMargin]
/// 19. 31,-1 중복, 양력 BYMONTHDAY=0 → [dedupeSameDayMonthDays], [solarMonthDayZeroMeansNoOccurrence]
/// 20. 표준 RRULE 발생일 → [occurrencesStandardPlusNormalize]
/// 21. 회차 펼치기 구간 → [occurrenceExpandDaysBefore], [occurrenceExpandDaysAfter], [occurrenceExpandIncludesBothEnds]
/// 22. 범위 선택지 문구, 날짜 변경 대화상자 제목 → [editScopeChoiceLabels], [editScopeTitleSameFrameAsDelete]
/// 23. 시리즈 나누기 UNTIL → [seriesSplitUntilIsDayBefore]
/// 24. 「이 회차와 이후」 삭제 확정 → [deleteFromThisAndFutureAlsoTrashesTask]
/// 25. 알림 선택 목록의 설정 두 개 → [reminderOptionsEndAnchorOnTimeSetting], [reminderOptionsForbidEndAnchorSetting] (종일 끝 기준 항목은 §5.10.4 조건이라 값이 아니다)
/// 26. 근사 밀리초 값으로 정렬하는지 → [approxMillisUsedForSorting]
/// 27. 되돌리기 안내 모양·시간 → [undoNoticeDuration]
/// 28. 일반·전체 목록의 삭제 대기 감추기 → [hidePendingDeleteInLists]
/// 29. 강제 종료·탭 닫기 때 삭제 대기 → [confirmPendingDeleteOnForceClose]
/// 30. 고정 관련 판정 → [pinnableTrashAbandonedCompleted]
/// 31. 오늘 목록 완료 칸 → [todayCompletedSectionIncludesAbandoned]
/// 32. 정렬·그룹 기본값, 방향, 비교 규칙 → [defaultSortIsCustomOrder], [defaultGroupIsNone], Q41 의 [sortDescendingKeys] 외, 4A-2 의 [rowDateUsesDueElseStart], [sortDateFollowsRowDate], [groupCustomBehavesAsNone], [specialViewDefaults], [sortGroupStoredValues]
/// 33. 메뉴 항목 순서 → [menuItemOrder]
/// 34. 완료됨 필터 유지, 더 불러오기 개수 → [completedFilterKeptWhileRunning], [completedLoadMoreCount]
/// 35. 예정 목록 정렬·묶기, 아젠다 표시 순서, 주/월 저장값 → [upcomingGroupedByDate], [agendaDisplayOrder], [agendaWeekMonthStoredValuesAsGuessed]
/// 36. 끌어 놓은 날짜의 시각 → [dropTimeOfDay]
/// 37. 처음 여는 캘린더 뷰 → [initialCalendarView]
/// 38. 캘린더 Pro 조건, 체험 기간 → [calendarProCoverAsGuessed], [monthGridTrialDays]
/// 39. 칩 정렬 (1)·(5), 24시간 이상 일정, 압축 범위·끌기 단위 → [chipSortOneFiveSame], [chipOver24hBottomMinute], [compressedTimeRange], [dragSnapMinutes]
/// 40. 휴식 끝 → 휴식 종료 → [breakEndToBreakFinishedAsGuessed]
/// 41. 종료 유형과 버튼의 연결 → [pomodoroEndTypeByButton], [stopwatchEndTypeByButton]
/// 42. 집중 시간 상한 → [focusDurationMaxMinutes]
/// 43. 무료 배경음 범위(§11.8: `none`·`v4_bg_sound_clock` 만) → [freeBackgroundSounds]
/// 44. 2분 상수, 1분 안내 문구 → [focusTwoMinuteConstantUsed]
/// 45. 집중 기록 직접 추가·수정(§11.8: 수정 30일 [확인: 보조 도구(dexdump)] / 추가 30일 〔바뀔 수 있음〕) → [focusRecordAddWithinDays] (수정 30일은 [확인]이라 정책이 아니며 8단계 집중 모듈 안에 둔다)
/// 46. 스톱워치 마지막 모드 기억 → [stopwatchRemembersLastMode]
///
/// 표에 없는 새 갈래(새로 정함): Q39 [defaultWeekStartDay], Q41 정렬 방향 상수들, Q44 [chipBottomTrimAppliedOnce],
/// Q45 [creationModifiedTimeChoicesEnabled], §5.11.2 [추정] 갈래 [smartListUnknownModeShown]·[smartListMode3HiddenForSoloUse].
/// 스프린트 4A-2: Q87 [defaultShowCompleted]·[showChecklistItemsInSmartLists], Q95 (5) [weekOverdueGroupedTogether]·[weekSpanningGroupDay]·[weekRowDateFollowsHeader]·[rowDateOverdueColor]·[detailNextWeekIsCalendarWeek],
/// Q96 [priorityColors]·[listColorChoices], Q95 (4)의 [추정] 문구 [groupHeaderOverdueText]·[groupHeaderNoDateText]·
/// [groupHeaderNoTagText]·[groupHeaderDatePattern]·[groupHeaderCreatedPattern].
/// 스프린트 4B-1: Q112 [unpinAlsoUnpinsDescendants], Q107 [markdownMarkersForConfirm]·[markdownConfirmDontAskAgain], Q106 [checklistToTextAppendsItemsToBody],
/// Q105 [movedTaskTakesDescendants], Q108 [closeFlushesPendingAutosave], Q110 [detailPanelOnlyWhenOpen]·[noticeToastDuration], 4A-2 권장 8 [inputHintColor].
/// 스프린트 4B-2: Q115 [quickAddHintColor], Q116 [newTaskInsertsRowOnOpen], Q117 [emptyPurgeKeepsTaskWithDependents], Q124 [emptyPurgeOnlyNewlyCreated], 5A [emptyPurgeKeepsTaskWithSchedule],
/// Q125 [saveAndNewTakesPreviousTaskList], Q119 [quickAddInitialByView]·[quickAddHashTagsMatchExistingOnly]·[quickAddDraftScope], Q121 [parentLinkMovesToParentList]·[parentCandidatesIncludeCompleted], Q126 [quickAddTimeZoneName].
/// 스프린트 4B-3: Q122·Q129~Q131·Q134 첨부 [attachmentSignedUrlSeconds]·[attachmentSignedUrlReuseMs]·[attachmentUploadTimeoutMs]·[attachmentDailyWindowHours]·[attachmentFreeRemainingCap]·
/// [attachmentOnlineOnly]·[attachmentFailureHardDeletes]·[attachmentMimeByExtension]·[attachmentClientSizeCheck]·[attachmentAllowedOnNotes]·[attachmentEntryShowsKindCard]·[attachmentPickSingleFile].
library;

// ── 저장 (spec.md §5.2) ──────────────────────────────────────────────

/// §5.2 저장 전 검증(빈 제목·제목 길이) — 원본 [미확인], 빈 제목 저장 [추정].
/// 앱에서 확인 필요. 00 §10: 하지 않음.
const bool validateTitleBeforeSave = false;

/// §5.2 예약된 자동 저장이 실행 시점의 최신 제목·본문을 저장하는지 — [추정].
/// 예약 작업이 값을 들고 있지 않다는 것은 [확인].
const bool autosaveSavesValueAtRunTime = true;

// ── 빠른 추가 입력 검증 (spec.md §5.7) ───────────────────────────────

/// §5.7 입력 검증 — [미확인], §5.2 「새 앱은 제목 필수 검사를 두지 않는다 — 앱에서 확인 필요」.
/// 스프린트 1T 최소 입력 칸에서 빈 입력·공백만 입력이면 할 일을 만들지 않는다 (새로 정함, 임시, 〔바뀔 수 있음〕). Q34.
/// 저장할 때 제목 앞뒤 공백은 자르지 않는다 (00 §10 「저장 전 검증 하지 않음」과 맞춤).
const bool quickInputBlockBlankTitle = true;

// ── 캘린더 (spec.md §5.13) ───────────────────────────────────────────

/// §5.13.1 반복 회차 펼치기 구간: 기준일 −30일 — [추정: smali 단서], 앱에서 확인 필요.
/// 00 §10.
const int occurrenceExpandDaysBefore = 30;

/// §5.13.1 반복 회차 펼치기 구간: 기준일 +60일 — [추정: smali 단서], 앱에서 확인 필요.
/// 00 §10.
const int occurrenceExpandDaysAfter = 60;

/// §5.13.4 월 격자 체험 기간(일) — [미확인], 앱에서 확인 필요. 00 §10: 7일.
const int monthGridTrialDays = 7;

// ── 집중 (spec.md §5.14) ─────────────────────────────────────────────

/// §5.14.4 집중 시간 상한(분). null = 상한 없음 — [미확인], 앱에서 확인 필요. 00 §10.
const int? focusDurationMaxMinutes = null;

/// §5.14.8 집중 기록을 직접 **추가**할 수 있는 최근 일수 — [추정].
/// spec-ext §19.2 C19, 00 §11.8. (수정 30일은 [확인: 보조 도구(dexdump)] 라 여기 두지 않는다.)
const int focusRecordAddWithinDays = 30;

// ── 동기화 (00-shared-backend.md §8) ─────────────────────────────────

/// 00 §8.2 변경분 당겨오기 겹침 시간(ms) — 명세 「예: 5초」, 새로 정함 〔바뀔 수 있음〕. 00 §10, Q31.
/// 읽는 범위를 `changed_at > 커서 − 이 값` 으로 넓히는 값이다 (기다림이 아니다).
const int pullOverlapMs = 5000;

/// 00 §8.1 실시간 신호를 모으는 시간(ms) — 명세 「예: 300ms」, 새로 정함 〔바뀔 수 있음〕. 00 §10, Q31.
/// 첫 신호부터 이 시간 동안 모아 당겨오기를 한 번 한다 (이후 신호로 다시 세지 않음).
const int signalCollectMs = 300;

/// 00 §8.2 한 번에 읽는 행 수(쪽 크기) — 명세에 값 없음, 새로 정함 〔바뀔 수 있음〕. Q31.
const int pullPageSize = 500;

/// 00 §8.2 읽는 동안 다른 당겨오기가 먼저 반영하면(커서가 읽을 때와 다름) 받은 것을 버리고 **다시 당겨오는 횟수**의 상한 — 명세에 값 없음,
/// (새로 정함, 2026-12-24 사람 결정, Q150) 〔바뀔 수 있음〕. 첫 회차를 합치면 당겨오기 한 번은 많아야 (이 값 + 1)번 읽는다.
const int pullStaleRetryMax = 3;

/// 00 §8.2-3 받은 영구 삭제 기록을 로컬에서 표마다 묶어 지울 때 DELETE 한 문장에 넣는 ID 수의 상한 — 명세에 값 없음, (새로 정함) 〔바뀔 수 있음〕.
/// SQLite 의 문장당 변수 수 제한 아래로 둔다.
const int deletionBatchSize = 500;

/// 00 §8.1 쓰기 대기열 전송·당겨오기가 실패한 뒤 다시 시도하는 간격(ms) — 명세에 값 없음, 새로 정함 〔바뀔 수 있음〕. Q28, Q31.
const int syncRetryIntervalMs = 3000;

/// 00 §8.3 서버의 일시 오류로 보아 멈췄다가 다시 보내는 HTTP 상태 — (새로 정함, 2026-12-24 사람 결정, 3C).
const Set<int> resendErrorStatuses = {401, 408, 429, 500, 502, 503, 504};

/// 00 §8.3 다시 보내는 PostgREST 코드 (데이터베이스에 연결하지 못함) — (새로 정함, 3C) 〔바뀔 수 있음〕.
const Set<String> resendErrorCodes = {
  'PGRST000',
  'PGRST001',
  'PGRST002',
  'PGRST003',
};

/// 00 §8.3 서버가 그 값을 받지 않는다는 SQLSTATE (널·외래 키·유일·검사 제약 위반). `22xxx`(값 형식)도 같이 본다 — (새로 정함, 3C) 〔바뀔 수 있음〕.
const Set<String> rejectingSqlStates = {'23502', '23503', '23505', '23514'};

/// 00 §8.1 원격 요청(대기열 보내기·당겨오기·충돌 때 다시 읽기) 하나를 기다리는 시간의 상한(ms) — 명세에 값 없음, (새로 정함) 〔바뀔 수 있음〕. Q74.
/// 넘으면 그 요청을 끊고 HTTP 연결 묶음을 새로 만든 뒤 일시 오류로 보아 [syncRetryIntervalMs] 뒤에 다시 보낸다.
const int remoteRequestTimeoutMs = 15000;

/// 00 §6 로그아웃 전에 치던 글의 저장을 기다리는 시간의 상한(ms) (ITEM-116, 새로 정함 〔바뀔 수 있음〕). 넘으면 저장하지 못한 것으로 보고
/// 사용자에게 묻는다.
const int logoutSaveTimeoutMs = 5000;

/// §5.11.7 (6A D5·D16) 로그아웃 앞에서 대기 중인 삭제를 확정하고 한 번 보내기를 기다리는 시간의 상한(ms) (새로 정함 〔바뀔 수 있음〕).
const int logoutSendTimeoutMs = 5000;

/// 00 §8.1 로컬 DB 를 닫을 때 「열기가 끝나기를 기다리는」 시간의 상한(ms) — (새로 정함) 스프린트 3 단계 1, 1T 권장 수정 2. Q67.
/// 열기가 영영 끝나지 않아도 닫기는 이 시간 뒤에 이어서 한다.
const int localStoreCloseWaitMs = 5000;

/// 00 §8.3 version 충돌 뒤 다시 보낸 수정이 또 충돌할 때 다시 시도하는 상한(횟수) — (새로 정함) 스프린트 3, Q60 (7).
/// 넘으면 그 항목은 `failed` `VERSION_CONFLICT` 로 끝난다 (무한 반복 방지).
const int conflictRetryMax = 5;

// ════════════════════════════════════════════════════════════════════
// 스프린트 2: 00 §10 표의 나머지 줄 (위 대응 표 순서). 모두 〔바뀔 수 있음〕. 확인 결과가 나오면 이 값과 해당 테스트만 고친다.
// ════════════════════════════════════════════════════════════════════

// ── 2. 부모 완료 (spec.md §5.5) ──────────────────────────────────────

/// §5.5 부모 완료 때 미완료 하위 할 일도 함께 완료 — [추정]. 00 §10. 사용처: 2단계 `list_rules`.
const bool completeChildrenWithParent = true;

// ── 3~6. 날짜 빠른 지정 (spec.md §5.6) ───────────────────────────────

/// §5.6 선택 「날짜」의 「날짜 선택」이 고를 수 있는 연도 범위 (새로 정함).
const int bulkDatePickerFirstYear = 1970;

/// §5.6 [bulkDatePickerFirstYear] 의 끝 해 (새로 정함).
const int bulkDatePickerLastYear = 2100;

/// §5.6 빠른 지정 고급 모드 칸의 계산이 기본 모드 규칙과 같은지 — [미확인]. 00 §10: 같게 계산. 사용처: 2단계 `quick_date`.
const bool quickDateAdvancedSameAsBasic = true;

/// §2 S9-2 날짜 빠른 지정 화면 — [미확인]. 00 §10: 단순한 선택 화면. 사용처: 4단계 화면.
const bool quickDateS92Simple = true;

/// §5.6 이미 지난 요일이 나올 때 다음 주로 넘기는 보정 — [추정] (spec 은 「보정 없음 [확인]」, 결과 해석이 [추정]).
/// 00 §10: 보정 없음(false). true 면 지난 토요일·일요일을 +7일로 넘긴다. 사용처: 2단계 `quick_date`.
const bool pastWeekdayAdjust = false;

/// §5.6 대화상자를 다시 열 때 고른 날짜·모드 같은 선택 상태를 되살리는지 — [미확인]. 00 §10: 대상만 되살리고 선택 상태는 안 되살림.
/// 사용처: 4단계 화면.
const bool quickDateRestoreSelection = false;

/// §5.6 스마트 시간의 설정 시각이 없으면 기본값을 쓰는지 — [추정]. 00 §10: 기본값 사용. 사용처: 2단계 `quick_date`.
const bool smartTimeUseDefaultWhenUnset = true;

/// 한 주의 시작 요일 (Q39). 규칙은 이 세 가지만 받는다 (설정 값 0·1·2 ↔ 일·월·토).
enum WeekStartDay {
  sunday(0, DateTime.sunday),
  monday(1, DateTime.monday),
  saturday(2, DateTime.saturday);

  const WeekStartDay(this.settingValue, this.weekday);

  /// 원본 설정 `prefkey_start_week` 의 값 (0·1·2).
  final int settingValue;

  /// `DateTime.weekday` (월 1 … 일 7).
  final int weekday;

  /// 설정 값 → 요일. 0·1·2 밖이면 null (규칙이 정하지 않은 입력).
  static WeekStartDay? fromSetting(int value) {
    for (final d in values) {
      if (d.settingValue == value) {
        return d;
      }
    }
    return null;
  }
}

/// §5.6 사용자 설정 「주 시작 요일」의 기본값 — Q39 결정(2026-11-16): 원본 리소스의 「한 주의 시작」 설정
/// (`prefkey_start_week`, 선택지 일요일·월요일·토요일 = 값 0·1·2, 기본값 0 = 일요일) [확인: apktool 리소스].
/// 기기 지역에 따라 기본값이 바뀌는지는 [미확인]이라 일요일로 고정한다 (그래서 정책 상수로 남긴다).
/// 사용처: 2단계 `quick_date` (인자를 안 주면 이 값).
const WeekStartDay defaultWeekStartDay = WeekStartDay.sunday;

// ── 7. 빠른 추가 (spec.md §5.7, §11.8) ────────────────────────────────

/// §5.7 빠른 추가 초기값: 호출한 화면의 목록·날짜·태그만 채움 — [미확인]. 00 §10. 사용처: 4단계 화면.
const bool quickAddFillsFromCaller = true;

/// §5.7 빠른 추가 자연어 파싱 — [미확인]. 00 §11.8 로 바뀐 줄: spec-ext 13.2 의 1차 패턴. 사용처: E 단계(확장).
const String quickAddNaturalLanguageMode = 'spec-ext-13.2-first-patterns';

// ── 8~20. 반복 (spec.md §5.9) ─────────────────────────────────────────

/// §5.9.1 반복 규칙의 표준 부분 키 순서 — [미확인]. 00 §10: `FREQ` 먼저. 사용처: 2단계 `recurrence` 쓰기.
const bool freqKeyFirst = true;

/// §5.9.1 근무일 플래그 `TT_WORKDAY=1/-1` 의 뜻 — [추정]. 00 §10: 그달 첫·마지막 근무일. 사용처: 2단계 `recurrence`.
const bool workdayFlagFirstLastOfMonth = true;

/// §5.9.1 공식 근무일 판정 — [추정]. 00 §10: 공휴일 표에 없는 평일. 사용처: 2단계 `recurrence`.
const bool officialWorkdayIsWeekdayOutsideHolidayTable = true;

/// §5.9.3 공식 휴일 프리셋의 규칙 문자열 — [미확인]. 00 §10: 매일 + `TT_SKIP=OFFICIAL_WORKDAY` [추정]. 사용처: 2단계 `recurrence` 프리셋.
const String officialHolidayRuleText =
    'RRULE:FREQ=DAILY;TT_SKIP=OFFICIAL_WORKDAY';

/// §5.9.3 주중·휴일 묶음 노출 조건 — [미확인]. 00 §10: 둘 다 보임. 사용처: 2단계 `recurrence` 프리셋 목록.
const bool presetBundlesVisible = true;

/// §5.9.2 사용자 지정 반복의 유료 여부 — [미확인]. 00 §10: 무료(false). 사용처: 4단계 화면.
const bool customRepeatIsPro = false;

/// §5.9.2 사용자 지정 화면이 규칙 없이 돌아왔을 때 — [추정]. 00 §10: 반복 없음. 사용처: 2단계 `recurrence`.
const bool noRuleReturnedMeansNoRepeat = true;

/// §5.9.3 종료 조건 창의 갈래 수 — 창은 「날짜별로 종료」·「카운트로 종료」 두 탭이고 끝 없음은 「반복 종료」 줄의 ✕ [확인: 원본 화면]. 00 §10 (2026-12-24 결6).
const int endConditionChoiceCount = 2;

/// §5.9.3 한 회차 건너뛰기가 `COUNT` 를 줄이는지 — [추정]. 00 §10: 줄임. 사용처: 2단계 `recurrence`.
const bool skipOneReducesCount = true;

/// §5.9.3 빠른 지정의 「반복 건너뛰기」가 `COUNT` 를 줄이는지 — [확인: 원본 화면] 줄이지 않는다 (2026-12-24 결25, 00 §10).
const bool quickSkipReducesCount = false;

/// §5.9.3 빠른 지정의 「반복 건너뛰기」가 완료 회차 수(`TK_COMPLETEDCOUNT`)를 올리는지 — (새로 정함) 올리지 않는다
/// (2026-12-24 사람 결정 ⑬).
const bool quickSkipRaisesCompletedCount = false;

/// §5.9.3 「모두 건너뛰기」가 `COUNT` 를 줄이는지 — [추정]. 00 §10: 유지(false). 사용처: 2단계 `recurrence`.
const bool skipAllReducesCount = false;

/// §5.1 지난 회차 정리에서 N+1 이 연 회차까지인지 — [추정]. 00 §10: 연 회차까지 정리. 사용처: 2단계 `recurrence`.
const bool pastCyclesCleanUpThroughOpenedCycle = true;

/// §5.9.4 발생일 계산의 하한을 오늘 0시로 보는지 — [추정]. 00 §10. 사용처: 2단계 `recurrence`.
const bool lowerBoundIsTodayMidnight = true;

/// §5.9.4 완료일 기준 계산 시작점 = 완료한 날 + 원래 시작 시각 — [추정]. 00 §10. 사용처: 2단계 `recurrence`.
const bool completionBasisStartIsCompletedDayPlusOriginalTime = true;

/// §5.9.4 제외 날짜가 횟수를 쓰는지(완료 처리 밖 경로) — [추정]. 00 §10: 쓰지 않음(false). 사용처: 2단계 `recurrence`.
const bool exDatesConsumeCount = false;

/// §5.9.4 날짜·시각형 `UNTIL` 의 상한 = 그 시각 − 이 값 — [추정]. 00 §10: 1초. 사용처: 2단계 `recurrence`.
const Duration dateTimeUntilMargin = Duration(seconds: 1);

/// §5.9.4·§5.9.6 `31,-1` 처럼 같은 날을 두 번 가리키면 한 번만 — [추정]. 00 §10. 사용처: 2단계 `recurrence`.
const bool dedupeSameDayMonthDays = true;

/// §5.9.4·§5.9.6 양력 `BYMONTHDAY=0` 은 발생일 없음 — [추정]. 00 §10. 사용처: 2단계 `recurrence`.
const bool solarMonthDayZeroMeansNoOccurrence = true;

/// §5.9.6 B 표준 RRULE 발생일 = 표준 의미 + §5.9.4 보정 — [미확인]. 00 §10. 사용처: 2단계 `recurrence`.
const bool occurrencesStandardPlusNormalize = true;

// ── 21. 회차 펼치기 (spec.md §5.13.1) ─────────────────────────────────

/// §5.13.1 회차 펼치기 구간의 양 끝 날짜를 모두 포함 — 새로 정함 (Q12 결정, 2026-11-08). 00 §10.
/// false 면 양 끝을 뺀다 (89개). 사용처: 2단계 `recurrence` 회차 펼치기.
const bool occurrenceExpandIncludesBothEnds = true;

// ── 22~24. 편집·삭제 범위 (spec.md §5.9.8) ───────────────────────────

/// §5.9.8 범위 선택지 문구(현재 반복 / 지금부터 모든 반복 / 모든 반복) — [미확인]. 00 §10. 사용처: 4단계 화면.
const List<String> editScopeChoiceLabels = ['현재 반복', '지금부터 모든 반복', '모든 반복'];

/// §5.9.8 날짜 변경 대화상자 제목은 삭제 제목과 같은 틀 — [미확인]. 00 §10. 사용처: 4단계 화면.
const bool editScopeTitleSameFrameAsDelete = true;

/// §5.9.8 시리즈 나누기 때 원래 시리즈 `UNTIL` = 그 회차 전날 — [추정]. 00 §10. 사용처: 2단계 `edit_scope`.
const bool seriesSplitUntilIsDayBefore = true;

/// §5.9.8·§5.11.7 「이 회차와 이후」 삭제를 확정할 때 그 할 일도 휴지통으로 — [추정]. 00 §10. 사용처: 2단계 `edit_scope`.
const bool deleteFromThisAndFutureAlsoTrashesTask = true;

// ── 25~26. 알림 (spec.md §5.10) ───────────────────────────────────────

/// §5.10.2 알림 선택 목록 2번(시간 지정이고 이 설정이 켜지면 끝 기준 정시 항목) — [미확인]. 00 §10: 켜짐.
/// 사용처: 2단계 `reminder_time`.
const bool reminderOptionsEndAnchorOnTimeSetting = true;

/// §5.10.2 알림 선택 목록 3번의 별도 금지 설정(켜지면 끝 기준 항목을 넣지 않음) — [미확인]. 00 §10: 꺼짐.
/// 사용처: 2단계 `reminder_time`.
const bool reminderOptionsForbidEndAnchorSetting = false;

/// §5.10.3 근사 밀리초 값으로 정렬하는지 — [추정]. 00 §10: 식별에만 씀(false). Q43: 선택 결과도 정렬하지 않는다.
/// 다만 알림 **선택 목록**에서 사용자 알림을 프리셋 사이의 자리에 놓을 때는 쓴다(결17).
const bool approxMillisUsedForSorting = false;

// ── 27~31. 삭제 대기·되돌리기·목록 (spec.md §5.11) ────────────────────

/// F8·§5.11.6 되돌리기 안내가 떠 있는 시간 — [미확인]. 00 §10: 3000ms (새로 정함, Q10 결정 2026-11-08).
/// 사용처: 6단계 삭제 대기열.
const Duration undoNoticeDuration = Duration(milliseconds: 3000);

/// §5.11.7 일반·전체 목록의 삭제 대기 항목을 목록 데이터를 만들 때 뺌 — [추정]. 00 §10. 사용처: 2단계 `list_rules`(스마트 목록 공통 조건).
const bool hidePendingDeleteInLists = true;

/// §5.11.7 강제 종료·탭 닫기 때 삭제 대기를 확정하는지 — [미확인]. 00 §10: 확정하지 않음(false). 사용처: 6단계.
const bool confirmPendingDeleteOnForceClose = false;

/// §5.11.2 휴지통·포기함·완료됨 목록을 고정할 수 있는지 — [추정]. 00 §10. 사용처: 2단계 `list_rules` 목록 판정.
const bool pinnableTrashAbandonedCompleted = true;

/// §5.11.10 오늘 목록 완료 칸 = 오늘 완료·포기 — [추정]. 00 §10. 사용처: 7단계.
const bool todayCompletedSectionIncludesAbandoned = true;

// ── 32. 정렬·그룹 (spec.md §5.11.9, Q41) ──────────────────────────────

/// §5.11.9 새 목록의 기본 정렬 = 사용자 지정 순서 — [미확인]. 00 §10. 사용처: 2단계 `list_rules` 정렬·그룹.
const bool defaultSortIsCustomOrder = true;

/// §5.11.9 새 목록의 기본 그룹 = 없음 — [미확인]. 00 §10. 사용처: 2단계 `list_rules` 정렬·그룹.
const bool defaultGroupIsNone = true;

/// §5.11.9 Q41 (새로 정함, 임시, 00 §10 정렬·그룹 행): 기본 방향이 내림(큰 값이 앞)인 정렬 기준. 우선순위는 spec §5.11.9 [확인] 「큰 값이 앞」, 나머지는 오름.
const Set<String> sortDescendingKeys = {'priority'};

/// §5.11.9 Q41 (새로 정함, 임시): 값이 없는 항목(날짜 없음·완료 시각 없음)은 방향과 관계없이 맨 뒤. 00 §10 정렬·그룹 행.
const bool sortMissingValuesLast = true;

/// §5.11.9 Q41 (새로 정함, 임시): 사전순은 소문자로 바꾼 뒤 UTF-16 코드 단위 순서. 00 §10 정렬·그룹 행.
const bool sortTitleCaseInsensitive = true;

/// Q45 (새로 정함, 임시): §5.11.9 「생성·수정 시각은 앱 설정에 따라 두 묶음에 더해진다 [확인], 설정 기본값 [미확인]」.
/// 기본값은 꺼짐(더하지 않음). 사용처: 2단계 `list_rules` 선택지.
const bool creationModifiedTimeChoicesEnabled = false;

/// §5.11.2 스마트 목록 `smartListMode` 가 1·2·3 이 아닌 값이면 스마트 목록에 나오는지 — [추정]. 기본: 안 나옴(false).
/// 사용처: 2단계 `list_rules`.
const bool smartListUnknownModeShown = false;

/// §5.11.2 담당자가 없는 1인 사용에서 `smartListMode` 3 은 아무것도 안 보임 — [추정]. 기본: 안 보임(true).
/// 사용처: 2단계 `list_rules`.
const bool smartListMode3HiddenForSoloUse = true;

// ── 33~35. 메뉴·완료 목록·예정/아젠다 (spec.md §5.11.3, §5.11.12, §5.12) ──

/// §5.11.12 슬라이드 메뉴 항목 순서 — [확인: 원본 화면] (`02-menu.png`, 2026-12-09 승인 D-21·D-22). 00 §10: 고정 → 특수 목록 → 기본함 → 태그 → 목록·그룹.
/// 사용처: 2단계 `list_rules` 메뉴, 4A-1 메뉴 화면.
const List<String> menuItemOrder = [
  'pinned',
  'smart',
  'inbox',
  'tags',
  'lists',
];

/// §5.11.12 메뉴의 특수 목록끼리의 순서 — [추정]. 원본 캡처에서 보인 순서는 오늘 → 다음 7일이고, 전체는 오늘 위, 내일은 오늘 아래에 둔다는 것은 추정이다 (D-21, 4A-1 계약 8장).
/// 보이기 설정이 숨기기인 목록은 이 순서에서 빠진다. 사용처: 4A-1 메뉴 화면.
const List<String> smartListMenuOrder = ['all', 'today', 'tomorrow', 'week'];

/// §5.7 빠른 추가로 저장한 뒤 창을 열어 둔 채 칸만 비운다 — 새로 정함 (Q87 (3), 4A 임시). 원본 캡처로는 알 수 없다. 사용처: 4A-1 빠른 추가.
const bool quickAddKeepsOpenAfterSave = true;

/// B-flutter §4.4 새 할 일 단축키 — 새로 정함 (Q87 (4), 4A 임시). 키 N 이며 대소문자를 가리지 않고 소문자로 저장한다. 글 칸에 포커스가 없고 「+」가 있는 화면에서만 듣는다. 사용처: 4A-1 PC 입력(ITEM-119).
const String newTaskShortcutKey = 'n';

/// §5.11.3 완료됨 필터를 앱 실행 중 유지 — [미확인]. 00 §10. 사용처: 4~6단계.
const bool completedFilterKeptWhileRunning = true;

/// §5.11.3 완료됨 목록 「더 불러오기」 한 번에 읽는 개수 — [미확인]. 00 §10: 50. 사용처: 6단계.
const int completedLoadMoreCount = 50;

/// §5.12 예정 목록 날짜순 묶기 — [미확인]. 00 §10. 사용처: 7단계.
const bool upcomingGroupedByDate = true;

/// §5.12 아젠다 표시 순서(종일 할 일 → 종일 노트 → 시간 지정) — [추정]. 00 §10: spec 짐작 순서. 사용처: 2단계 `agenda`.
const List<String> agendaDisplayOrder = ['allDayTask', 'allDayNote', 'timed'];

/// §5.12 주/월 저장값 — [추정]. 00 §10: spec 짐작값. 사용처: 7단계.
const bool agendaWeekMonthStoredValuesAsGuessed = true;

/// §5.12 끌어 놓은 날짜의 시각 — [추정]. 00 §10: 00:00. 사용처: 7단계.
const Duration dropTimeOfDay = Duration.zero;

// ── 37~39. 캘린더 (spec.md §5.13) ─────────────────────────────────────

/// §5.13.2 처음 여는 캘린더 뷰 — [미확인]. 00 §10: 일정 목록. 사용처: 7단계.
const String initialCalendarView = 'schedule-list';

/// §5.13.4 캘린더 Pro 조건 = spec 짐작대로 덮개 — [추정]. 00 §10. 사용처: 7단계.
const bool calendarProCoverAsGuessed = true;

/// §5.13.5 칩 정렬 (1)·(5) 를 같다고 봄 — [미확인]. 00 §10. 사용처: 2단계 `time_grid`.
const bool chipSortOneFiveSame = true;

/// §5.13.5 하루가 넘는 일정의 아래 끝(분) — [미확인]. 00 §10: 1470 (= 24시간 + 30분). 사용처: 2단계 `time_grid`.
const int chipOver24hBottomMinute = 1470;

/// §5.13.5 압축 시간 범위 모드 — [미확인]. 00 §10: 압축 없음(false). 사용처: 7단계.
const bool compressedTimeRange = false;

/// §5.13.5 끌기 단위 — [미확인]. 00 §10: 15분 단위. 사용처: 7단계.
const Duration dragSnapMinutes = Duration(minutes: 15);

/// Q44 (새로 정함, 임시): §5.13.5 칩 아래 끝 −2dp 보정을 한 번만 적용 (spec 「같은 처리로 보인다 [추정]」). false 면 두 번.
/// 00 §10 표에 이 줄이 없어 Q44 에 적었다. 사용처: 2단계 `time_grid`.
const bool chipBottomTrimAppliedOnce = true;

// ── 40~46. 집중 (spec.md §5.14) ───────────────────────────────────────

/// §5.14.2 휴식 끝 → 휴식 종료 — [추정]. 00 §10: spec 짐작대로. 사용처: 2단계 `focus`.
const bool breakEndToBreakFinishedAsGuessed = true;

/// §5.14.2·§5.14.7 뽀모도로 종료 유형과 버튼의 연결 — [추정]. 00 §10. 사용처: 8단계 화면.
const Map<String, int> pomodoroEndTypeByButton = {
  'pausedEnd': 0,
  'confirmEnd': 1,
  'confirmDiscard': 2,
  'focusingEnd': 8,
  'earlyComplete': 6,
  'notificationEnd': 5,
};

/// §5.14.7 스톱워치 종료 유형과 버튼의 연결 — [추정]. 00 §10. 사용처: 8단계 화면.
const Map<String, int> stopwatchEndTypeByButton = {
  'end': 0,
  'runningEnd': 4,
  'discard': 2,
  'notificationEnd': 5,
  'savedAfterConfirm': 1,
};

/// §5.14.4 무료 배경음 범위 — [미확인]. 00 §11.8 로 바뀐 줄: `none`·`v4_bg_sound_clock` 만 무료 (ext 14.4). 사용처: E 단계(확장).
const List<String> freeBackgroundSounds = ['none', 'v4_bg_sound_clock'];

/// §5.14.6·§5.14.7 2분 상수, 1분 안내 문구 — [미확인]. 00 §10: 쓰지 않음(false). 사용처: 8단계.
const bool focusTwoMinuteConstantUsed = false;

/// §5.14.7 스톱워치 마지막 모드 기억 — [미확인]. 00 §10: 기억함. 사용처: 8단계.
const bool stopwatchRemembersLastMode = true;

/// 00 §8.1 당겨오는 때 「주기 작업(백그라운드)」 (새로 정함) 〔바뀔 수 있음〕 — 명세에 간격이 없다. 안드로이드 WorkManager 의 최소 주기 15분. Q65 (1), H7.
const int periodicPullIntervalMs = 900000;

/// B-flutter §4.3 로컬 DB, 00 §8.1 (새로 정함) 〔바뀔 수 있음〕 — 본체와 백그라운드가 같은 SQLite 파일을 열 때 잠금을 기다리는 시간. 사람 결정(O3, 2026-12-04). Q71.
const int sqliteBusyTimeoutMs = 5000;

// ════════════════════════════════════════════════════════════════════
// 스프린트 4A-2: 목록 화면·정렬·그룹·완료 (계약 8장 새 값 표). 모두 〔바뀔 수 있음〕. 값마다 표시는 하나다.
// ════════════════════════════════════════════════════════════════════

// ── 2. 부모 완료 범위 (spec.md §5.5, Q85) ────────────────────────────

/// §5.5 부모 완료 때 함께 닫는 하위 할 일의 범위 = 미완료 자손 전부(손자까지) — (새로 정함, Q85). 00 §10 행 2.
/// 「되돌리기」는 부모만 미완료로 돌린다(Q85 (1)). [completeChildrenWithParent] 가 true 일 때만 이 값이 범위를 정한다. false 면 바로 아래 자식만.
const bool closeAllDescendants = true;

// ── 32. 행 날짜와 정렬·그룹 (spec.md §5.11.2, §5.11.9, Q95) ───────────

/// §5.11.2·§5.11.9 목록 행 오른쪽에 보이는 날짜(행 날짜)의 갈래: 마감이 있으면 마감, 없으면 시작, 종일 기간 할 일은 마감 − 1ms 의 날짜(마지막 날) — [추정].
/// spec 에 행 날짜를 정한 § 가 없어 가장 가까운 근거(spec-ext §12.4, spec §4.5·§5.12)에서 이었다. Q95 (1), 4A-2 계약 K2 (a). 00 §10 행 32.
/// 내일 목록은 이 상수와 무관하게 모든 행이 「내일」이다(§5.11.2 [확인] 「항목마다 내일 기준 상대 날짜로 표시」, 모듈 안 규칙).
const bool rowDateUsesDueElseStart = true;

/// §5.11.9 정렬 칩 「날짜」(원본 리소스 이름 `sort_due_date`)는 화면에 보이는 행 날짜의 날(day) 단위로 정렬·그룹한다 — [추정]. Q95 (1), K2 (a), H-a. 00 §10 행 32.
/// false 면 마감 시각(`dueAt`)만 본다(4A-1 이전 동작).
const bool sortDateFollowsRowDate = true;

/// §5.11.9 그룹 칩 「사용자 설정」은 머리글 없이 사용자 지정 순서로 그리고 「없음」과 같게 동작한다 — [추정] (spec 은 새 목록의 기본 그룹을 [미확인]으로 `none` 으로 둔다).
/// 두 칩은 저장값(`custom`·`none`)으로 구분하고 그리기만 같다. Q95 (2), K2 (b). 00 §10 행 32 의 [defaultGroupIsNone] 과 함께 쓴다.
const bool groupCustomBehavesAsNone = true;

/// §5.11.9 특수·태그·폴더 보기(`lists` 행이 없는 보기)의 정렬·그룹 기본값 — [추정] (spec 은 [미확인]). Q95 (3), K2 (c). 00 §10 행 32.
/// 오늘·전체·내일 = 그룹 없음·정렬 우선순위, 다음 7일 = 그룹 날짜·정렬 우선순위, 태그·폴더 보기 = 그룹 목록·정렬 우선순위.
/// 값은 [sortGroupStoredValues] 의 저장 문자열이다. 키는 보기 종류(`today`·`all`·`tomorrow`·`week`·`tag`·`group`).
const Map<String, Map<String, String>> specialViewDefaults = {
  'today': {'groupBy': 'none', 'sortBy': 'priority'},
  'all': {'groupBy': 'none', 'sortBy': 'priority'},
  'tomorrow': {'groupBy': 'none', 'sortBy': 'priority'},
  'week': {'groupBy': 'dueDate', 'sortBy': 'priority'},
  'tag': {'groupBy': 'list', 'sortBy': 'priority'},
  'group': {'groupBy': 'list', 'sortBy': 'priority'},
};

/// §5.11.9·00 §2.2 정렬·그룹 칩이 `lists.sort_by`·`group_by`·`sort_dir` 와 `user_settings.data.listView.views.*` 에 저장되는 문자열 — (새로 정함). 00 §2.2 는 `custom`·`none`·`asc` 만 정한다.
/// Q95 (6), 4A-2 계약 N4 (다른 클라이언트와 맞출 값이라 사람이 확정해야 한다). 키는 정렬·그룹 기준 이름(`SortKey` 의 `name`, 방향은 `ascending`·`descending`).
const Map<String, String> sortGroupStoredValues = {
  'customOrder': 'custom',
  'dueDate': 'dueDate',
  'createdAt': 'createdAt',
  'modifiedAt': 'modifiedAt',
  'title': 'title',
  'tag': 'tag',
  'priority': 'priority',
  'list': 'list',
  'none': 'none',
  'ascending': 'asc',
  'descending': 'desc',
};

// ── 다음 7일 날짜 묶음 (spec.md §5.11.2, Q95 (5)) ─────────────────────

/// §5.11.2 「다음 7일」에서 지난 미완료(마지막 날이 오늘보다 앞)는 머리글 「기한 초과」 하나로 모아 맨 앞에 둔다 — [추정] (원본 문자열 `overdue`). Q95 (5), H-d.
const bool weekOverdueGroupedTogether = true;

/// §5.11.2 「다음 7일」에서 여러 날에 걸친 할 일은 시작이 7일 창 안이면 시작 날짜 머리글, 이미 시작했고 아직 안 끝났으면 오늘 머리글에 둔다(창 밖 날짜 머리글은 없음) — [추정]. Q95 (5), H-d.
const bool weekSpanningGroupDay = true;

/// §5.11.2 「다음 7일」의 행 날짜(글자·날짜 정렬 값)는 그 행이 놓이는 날짜 머리글의 날과 같다: 「오늘」 머리글 아래 「오늘」, 「내일」 머리글 아래 「내일」,
/// 그 밖은 그 머리글의 날짜. 「기한 초과」 줄만 자기 날짜를 보인다 — [추정] (H-a 와 같은 원리, 정렬·글자·머리글이 한 값을 쓴다). Q95 (7) ②, 사람 결정 2026-12-11 (N2).
const bool weekRowDateFollowsHeader = true;

/// §5.11.2 행 오른쪽 날짜 글자 색 (ARGB 정수, 순수 규칙이라 `Color` 가 아니다): **지난 날짜**는 빨강 [확인: 원본 화면 `46`·`62`], 「오늘」·「내일」과
/// 앞으로의 날짜는 앱 파랑(`appPrimaryColor`) [확인: 원본 화면]. 값은 캡처 `46` 의 「12월 10일」 글자 픽셀 (225,62,57). 부모 연결 후보의 날짜도 같다
/// (`harness/original-diffs.md` N1, 2026-12-25 사람 결정 차1).
const int rowDateOverdueColor = 0xFFE13E39;

/// §5.11.2 진행률이 0 인 체크리스트 할 일의 줄에는 진행률 원을 그리지 않는다 — [추정] (상세 `64c` 에서만 봄). 6A 계약 A95.
const bool checklistRowHidesZeroProgressRing = true;

/// §5.11.2 상세의 날짜 줄에서 「다음 {요일}」을 붙이는 「다음 주」의 뜻: 참이면 [defaultWeekStartDay] 로 시작하는 달력의 다음 주 [추정].
/// 거짓이면 오늘에서 7~13일 뒤. 원본에서 본 것은 목요일에 연 그다음 일요일 한 경우(`62b`)뿐이다.
const bool detailNextWeekIsCalendarWeek = true;

/// §5.11.2 상세의 날짜 줄에서 시작과 끝 사이에 넣는 글자 [추정] (2026-12-26 사람 결정: 「오전 9:00 - 오전 11:00」, 「3월 8일 - 3월 10일」).
/// 원본의 기간 표시는 보지 못했다. 목록 행은 기간을 보이지 않는다.
const String detailDateRangeSeparator = ' - ';

// ── 34. 완료 칸·오늘 목록 기본값 (spec.md §5.11.10, §5.11.2, Q87) ────

/// §5.11.10 완료 항목 보이기의 기본값 = 보이기 — [미확인]. spec §7.4 의 `user_settings.data.showCompleted` 키는 있고 기본값이 없다 (원본 ⋮ 메뉴가 「완료된 할일 숨기기」). Q87 (1), 4A 임시.
/// 00 §10 행 34 는 「완료됨 필터 유지·더 불러오기 개수」라 다른 값이다.
const bool defaultShowCompleted = true;

/// §5.11.2 오늘 목록의 「하위 할 일 보이기」 기본값 = 보이기(오늘 날짜의 체크리스트 항목도 함께 넣음) — [미확인]. spec 에 기본값이 없다. Q87 (2), 4A 임시.
/// 규칙 함수(`smart_lists.dart` 의 `showSubtasks`)는 인자를 그대로 받고, 화면이 이 값으로 채운다. 체크리스트 항목의 체크는 4B 까지 비활성이다.
const bool showChecklistItemsInSmartLists = true;

// ── 색 (spec.md §4.2, §4.5, Q96) ──────────────────────────────────────

/// §4.5 우선순위 값(5·3·1·0) → 체크 상자 색(정수 ARGB, `Color` 가 아니다 — `core/rules` 순수성) — [추정]. spec 에 색 값이 없다.
/// 캡처 `16-priority`(깃발)·`03-inbox`(회색 체크 상자)에서 읽은 근사값이다: 5 높음 빨강, 3 중간 노랑, 1 낮음 파랑, 0 없음 회색. Q96, 4A 임시. 다른 클라이언트와 값을 맞추려면 사람이 확정해야 한다.
const Map<int, int> priorityColors = {
  5: 0xFFE23C36,
  3: 0xFFFFB200,
  1: 0xFF4573FA,
  0: 0xFFABADAD,
};

/// §4.2 목록 색 칩의 이름 → `lists.color` 에 저장하는 hex 문자열 — [추정]. spec 에 `lists.color` 값이 없다.
/// 캡처 `20-list-new` 의 칩에서 읽은 근사값이다. 「없음」 칩은 색을 비우는 것(`color` null)이라 이 표에 없다. 순서가 칩 순서다. Q96, 4A 임시.
const Map<String, String> listColorChoices = {
  '빨강': '#FF6161',
  '주황': '#FFAE35',
  '노랑': '#FFD41F',
  '연두': '#E7EB47',
  '초록': '#32D971',
  '파랑': '#4BA2FF',
};

// ── [추정] 화면 문구 (screen_strings.dart 가 가져다 쓴다, Q95 (4)) ────

/// §5.11.2 「다음 7일」 지난 미완료 묶음의 머리글 — [추정] (원본 문자열 `overdue` 「기한 초과」). Q95 (4)(5).
const String groupHeaderOverdueText = '기한 초과';

/// §5.11.9 날짜 그룹에서 날짜가 없는 할 일의 머리글(맨 뒤) — [추정]. Q95 (4).
const String groupHeaderNoDateText = '날짜 없음';

/// §5.11.9 태그 그룹에서 태그가 없는 할 일의 머리글(맨 뒤) — [추정]. Q95 (4).
const String groupHeaderNoTagText = '태그 없음';

/// §5.11.9 날짜 그룹의 머리글 꼴(오늘·내일은 `screen_strings.dart` 의 「{요일}, 오늘」·「{요일}, 내일」) — [추정]. `{요일}`·`{M}`·`{d}` 자리를 바꿔 쓴다. Q95 (4).
const String groupHeaderDatePattern = '{요일}, {M}월 {d}일';

/// §5.11.9 작성 날짜 그룹의 머리글 꼴 — [추정]. `{M}`·`{d}` 자리를 바꿔 쓴다. Q95 (4).
const String groupHeaderCreatedPattern = '{M}월 {d}일';

// ════════════════════════════════════════════════════════════════════
// 스프린트 4B-1: 상세 화면·편집·모드·체크리스트·속성 (계약 8장 새 값 표). 모두 〔바뀔 수 있음〕. 값마다 표시는 하나다.
// ════════════════════════════════════════════════════════════════════

// ── 상세·저장 (spec.md §5.2, §5.4, §5.11.11, Q105~Q110) ───────────────

/// §5.2 닫을 때(와 다른 할 일로 바뀔 때) 예약돼 있던 자동 저장을 기다리지 않고 바로 실행하는지 — [추정]. spec 이 닫을 때의 저장 시점을 정하지 않았다.
/// 닫기 직전 입력이 지연 때문에 사라지지 않게 한다. Q108, 수정안 D-60(기록용). 00 §10 에 줄 없음(표에 없는 새 갈래).
const bool closeFlushesPendingAutosave = true;

/// §5.4 체크리스트 → 텍스트로 바꿀 때 항목 제목을 줄바꿈으로 본문 뒤에 붙이고 항목은 삭제 표시하는지 — [추정]. spec 이 되돌리는 규칙을 정하지 않았다.
/// 텍스트 → 체크리스트 때 본문을 줄마다 항목으로 나누고 본문을 비우는 쪽과 짝이라 왕복이 이어진다. Q106, 수정안 D-59(기록용). 표에 없는 새 갈래.
const bool checklistToTextAppendsItemsToBody = true;

/// §5.4 마크다운 첨부 확인 대화상자를 띄울지 판정하는 표지 — [추정]. spec 에 판정 기준이 없다. 표지가 하나라도 있으면 띄운다.
/// `atLineStart` 가 true 인 표지(`# `·`> `)는 줄 첫머리에 있을 때만 센다. `- ` 목록 표지는 일부러 뺐다(평범한 글에서 대화상자가 뜨지 않게). Q107, 수정안 D-59(기록용). 표에 없는 새 갈래.
const List<({String marker, bool atLineStart})> markdownMarkersForConfirm = [
  (marker: '**', atLineStart: false),
  (marker: '__', atLineStart: false),
  (marker: '# ', atLineStart: true),
  (marker: '> ', atLineStart: true),
  (marker: '```', atLineStart: false),
  (marker: '![', atLineStart: false),
  (marker: '](', atLineStart: false),
];

/// §5.4 마크다운 확인 대화상자의 「다시 묻지 않기」를 만들지 — [추정]. 만들지 않는다. Q107, 수정안 D-59(기록용). 표에 없는 새 갈래.
const bool markdownConfirmDontAskAgain = false;

/// §5.11.11 할 일을 다른 목록으로 옮길 때 하위 할 일(자손)도 함께 옮기는지 — [추정]. 한도 검사는 옮기는 미완료 할 일 수 전체로 한다.
/// 부모만 옮기면 자식이 다른 목록에 남는다(§5.5 「하위 할 일은 부모와 같은 목록」). Q105, 수정안 D-61(기록용). 표에 없는 새 갈래.
const bool movedTaskTakesDescendants = true;

/// §4.5 pinnedAt 「해제할 때 자손도 푸는지는 [미확인]」 — [미확인]. 푼다(고정과 대칭, 부모만 풀면 자손만 고정으로 남는다). Q112. 앱에서 확인 필요.
/// 00 §10 행 30 「고정 관련 판정」과 다른 값이다(표에 없는 새 갈래).
const bool unpinAlsoUnpinsDescendants = true;

/// B-flutter §4.4 폭 1200 이상 오른쪽 상세 패널은 할 일을 열었을 때만 셋째 단으로 나타나는지 — [추정]. 원본 캡처는 폭 600 미만만 있다(빈 셋째 단은 막다른 화면처럼 보인다).
/// Q110, 수정안 D-62(적용됨). 표에 없는 새 갈래.
const bool detailPanelOnlyWhenOpen = true;

/// §5.1·§5.4 화면에 잠깐 떴다 사라지는 안내(토스트)가 머무는 시간 — [미확인]. spec 에 「잠깐 뜨는 토스트」만 있고 시간이 없다. 상세의 안내와 메뉴의 안내가 같은 값을 쓴다. Q110. 표에 없는 새 갈래.
const Duration noticeToastDuration = Duration(milliseconds: 1800);

/// §5.11.12 입력 칸의 빈 칸 안내 글 색 (ARGB 정수, 순수 규칙이라 `Color` 가 아니다) — [추정]. 원본 캡처 `20-list-new`·`21`·`13` 의 안내 글에서 읽은 가장 진한 픽셀 (193,195,199) = #C1C3C7 (글자 안티앨리어싱이라 근삿값).
/// 이름 칸·상세의 「설명」·「날짜 및 주의사항」·「항목 추가」·「태그를 입력하세요」 가 같이 쓴다. 4A-2 권장 8, 4B-1 A34. 표에 없는 새 갈래.
const int inputHintColor = 0xFFC1C3C7;

// ════════════════════════════════════════════════════════════════════
// 스프린트 4B-2: 새 할 일·정리·하위 할 일·부모 연결·빠른 추가 (계약 8장 새 값 표). 모두 〔바뀔 수 있음〕. 값마다 표시는 하나다.
// ════════════════════════════════════════════════════════════════════

/// §5.7 빠른 추가 칸의 안내 글 「무엇을 하고 싶으신가요?」 색 (ARGB 정수) — [추정]. 원본 캡처 `10-quickadd-empty` 의 안내 글에서 읽은 가장 진한 픽셀 (209,209,209) = #D1D1D1 (글자 안티앨리어싱이라 근삿값).
/// 이름 칸 등이 쓰는 [inputHintColor] (193,195,199)와 다른 값이라 합치지 않는다 (사람 결정 H-p). Q115, 4B-2 A21. 표에 없는 새 갈래.
const int quickAddHintColor = 0xFFD1D1D1;

// ── 새 할 일·빈 할 일 정리 (spec.md §5.2·§5.3, Q116·Q117·Q124·Q125) ───────────

/// §5.2 새 상세를 열 때 새 행을 바로 만들고(서버에는 대기열로 간다) 닫을 때 비어 있으면 지운다 — [추정]. 원문은 「새 할 일은 처음 저장할 때 만든다 [확인]」이다.
/// 행이 서버에 먼저 들어가야 `deletions` 묘비가 남는다. 상세를 연 채 새로고침하면 빈 행이 남는 것은 알려진 한계. Q116, 수정안 D-63. 00 §10 에 줄 없음(표에 없는 새 갈래).
const bool newTaskInsertsRowOnOpen = true;

/// §5.2 체크리스트 항목·하위 할 일·첨부(삭제 표시가 아닌 것, 올리는 중인 첨부 포함)가 하나라도 있으면 제목·본문이 비어도 정리하지 않는다 — [추정]. spec 은 딸린 행이 있는 경우를 정하지 않았다.
/// 하위 할 일 추가는 부모를 먼저 저장하는 흐름(F5 3)이라 이 보호가 필요하고, 첨부는 올리는 중에 상세가 닫혀도 올리기가 이어져 할 일이 사라지면 안 된다 (4B-3 A31). Q117, 사람 결정 H-c. 표에 없는 새 갈래.
const bool emptyPurgeKeepsTaskWithDependents = true;

/// §5.2 빈 할 일 정리 「바뀐 것이 없으면 닫을 때 지운다 [확인]」 의 대상을 **이 상세에서 새로 만든 행**으로 좁힌다 — [추정] (spec 원문은 기존 행도 같은 조건이면 지운다고 읽힌다).
/// 기존 할 일은 글을 모두 지워도, 비어 있던 기존 행을 열었다 닫아도 지우지 않는다(데이터를 잃지 않는 쪽). 비교 기준은 자동 저장 사본이 아니라 열 때 사본이다.
/// Q124, 사람 결정 H-r, 수정안 D-63. 표에 없는 새 갈래.
const bool emptyPurgeOnlyNewlyCreated = true;

/// §5.2 빈 할 일 정리: 제목·본문이 비어도 날짜나 반복이 있으면 지우지 않는다 — (새로 정함, 2026-12-26 사람 결정). §5.2 는 우선순위·태그만 바꾼 빈 새 할 일만 말하고 날짜·반복은 정하지 않았다.
/// 날짜를 정한 것은 쓰려는 뜻으로 보고 잃지 않는 쪽을 고른다 (5A 연결 검토 중2). 거짓이면 예전처럼 지운다. 표에 없는 새 갈래.
const bool emptyPurgeKeepsTaskWithSchedule = true;

/// §5.3 4 새 할 일의 목록은 이전 할 일의 목록이다 — [추정] (spec 은 「현재 목록과 이전 할 일의 목록이 늘 같은가」를 [미확인]으로 둔다). 값마다 표시는 하나이므로 spec 의 태그는 괄호로 남긴다.
/// 한도 검사는 §5.3 1 [확인] 그대로 새 행이 들어갈 목록으로 하고, 상세를 연 보기가 전체 보기이면 무료도 Pro 한도로 본다. Q125, 사람 결정 H-t (가). 00 §10 에 줄 없음(표에 없는 새 갈래).
const bool saveAndNewTakesPreviousTaskList = true;

// ── 빠른 추가 (spec.md §5.7, Q119) ───────────────────────────────────

/// §5.7 빠른 추가 초기값: 호출한 보기마다 목록·날짜·태그를 다르게 채운다 — [추정]. 00 §10 행 7 의 [quickAddFillsFromCaller] 가 참일 때만 쓰인다.
/// 키는 보기 종류(`list`(일반 목록·기본함)·`today`·`tomorrow`·`week`·`all`·`tag`·`group`). `list`: `current`(지금 보는 목록)/`inbox`(기본함), `date`: `none`/`today`/`tomorrow`
/// (시작 = 그 날 00:00 종일, 마감 없음 — F4 4 의 시작·마감·종일 규칙을 빌림), `tag`: `current`(지금 보는 태그)/`none`. Q119 (1), D-64.
const Map<String, Map<String, String>> quickAddInitialByView = {
  'list': {'list': 'current', 'date': 'none', 'tag': 'none'},
  'today': {'list': 'inbox', 'date': 'today', 'tag': 'none'},
  'tomorrow': {'list': 'inbox', 'date': 'tomorrow', 'tag': 'none'},
  'week': {'list': 'inbox', 'date': 'today', 'tag': 'none'},
  'all': {'list': 'inbox', 'date': 'none', 'tag': 'none'},
  'tag': {'list': 'inbox', 'date': 'none', 'tag': 'current'},
  'group': {'list': 'inbox', 'date': 'none', 'tag': 'none'},
};

/// §5.7 제목 속 `#이름` 낱말은 **기존 태그와 같을 때만** 저장 때 제목에서 떼어 태그로 붙이고, 아니면 글자 그대로 둔다 — [추정]. 새 태그를 만들지 않는다(날짜·태그 자연어 해석은 E 스프린트 [quickAddNaturalLanguageMode]).
/// Q119 (3), 사람 결정 H-h, 수정안 D-16↔D-41.
const bool quickAddHashTagsMatchExistingOnly = true;

/// §5.7 아무것도 만들지 않고 닫은 빠른 추가의 입력 보관 범위 — [추정]: `app-session`(앱이 켜져 있는 동안만, 한 개. 하위 할 일 전용 키는 따로 한 개). 앱을 다시 불러오면 사라진다.
/// Q119 (4), 사람 결정 H-i, 수정안 D-64. 안드로이드는 여기에 더해 칸의 글을 로컬 DB 에도 적어 앱이 꺼진 뒤에도 되살린다
/// (Q235, 사람 결정 2026-12-26, `app/draft_rows.dart`). 날짜·반복은 메모리에만 있다. 웹은 적지 않는다.
const String quickAddDraftScope = 'app-session';

/// §5.7 빠른 추가가 날짜(오늘·내일·다음 7일)를 채울 때 같이 넣는 `time_zone` 의 임시값 — [추정]. 스프린트 5A 부터 기기 시간대 이름을 적고, 이 값은 **이름을 읽지 못했을 때만** 쓴다 (5A 계약 1장, Q92·Q126).
/// 날짜는 종일(`is_all_day`)이라 시각은 쓰이지 않는다. 설정이 생기면 그 값을 읽는다. Q126, 4B-2 A17. 표에 없는 새 갈래.
/// 2026-12-19 사람 결정: 임시값으로 두고, 스프린트 5(날짜·시간대)에서 Q92(오늘 계산)와 함께 기기·앱 시간대로 바꾼다.
const String quickAddTimeZoneName = 'Asia/Seoul';

// ── 부모 연결 (spec.md §5.5·F5 7, Q121) ──────────────────────────────

/// §5.5 부모 연결: 고른 부모가 다른 목록이면 자기와 자손이 부모의 목록으로 함께 옮겨진다 — [추정] (§5.5 하위 할 일은 부모와 같은 목록). 한도 검사는 목록 이동([movedTaskTakesDescendants])과 같다.
/// Q121 (2), 사람 결정 H-k, 수정안 D-65.
const bool parentLinkMovesToParentList = true;

/// §5.5 부모 연결 후보에 완료된 할 일을 넣는지 — [추정]: 넣지 않는다(후보는 미완료 할 일). Q121 (1), 수정안 D-65.
const bool parentCandidatesIncludeCompleted = false;

// ════════════════════════════════════════════════════════════════════
// 스프린트 4B-3: 첨부 (spec.md §4.7·§5.8·§7.7, 00 §2.2·§5.3·§11.7, 계약 8장 새 값 표). 모두 〔바뀔 수 있음〕. 값마다 표시는 하나다.
// 파일 크기 한도 10 MiB·20 MiB 는 [확인: 보조 도구(dexdump)] 라 여기 두지 않는다 — 쓰는 모듈 `attachment_rules.dart` 의 이름 있는 상수다 (CLAUDE.md §2, C2).
// ════════════════════════════════════════════════════════════════════

// ── 첨부 열기·올리기 시간 (00 §2.2, Q122 (4), Q131) ─────────────────────

/// 00 §2.2 첨부를 열 때 받는 서명 주소가 유효한 초 — [추정] (00 §2.2 「짧은 서명 주소」, 값 없음). 서명 주소는 가진 사람이 쓰는 값이라 짧은 유효가 방어다.
/// 수정안 D-66, Q122 (4)·Q131. 표에 없는 새 갈래.
const int attachmentSignedUrlSeconds = 60;

/// 00 §2.2 웹이 포인터가 올라오거나 눌릴 때 미리 받아 둔 서명 주소를 클릭 때 다시 쓰는 시간(밀리초) — [추정]. 유효 시간([attachmentSignedUrlSeconds])보다 짧아야 한다.
/// 팝업 차단을 피하려면 클릭 때 주소가 이미 있어야 한다. Q131. 표에 없는 새 갈래.
const int attachmentSignedUrlReuseMs = 45000;

/// 00 §8.1 첨부 올리기 한 번의 시간 상한(밀리초) — [추정]. 표 호출의 15초 `remoteRequestTimeoutMs` 와 별개다(큰 파일이 15초에 끊기지 않게). Q131. 표에 없는 새 갈래.
const int attachmentUploadTimeoutMs = 120000;

// ── 첨부 한도 (spec.md §5.8, Q122 (3), Q21 (2)) ───────────────────────

/// §5.8 「하루 업로드」의 하루 길이(시간) — [미확인] (spec 은 하루 한도를 어디서 검사하는지 [미확인]). 서버 `policy_upload_window` 와 같은 값이어야 로컬 판정이 서버와 어긋나지 않는다 (Q21 (2) 임시).
/// 만든 지 정확히 이 시간이 된 첨부는 세지 않고, 그보다 짧으면 센다(서버 `created_at > now − 구간`). 삭제 표시 행도 센다. 〔바뀔 수 있음: T6〕.
const int attachmentDailyWindowHours = 24;

/// §5.8 무료 사용자의 남은 첨부 수 자르기 값 — [추정] (spec 은 [미확인]: 「할 일당 1개」인지 「한 번에 1개」인지). 「한 번에 1개」로 읽는다 (4B-2 H-t (나), 사람 결정).
/// 「할 일당 1개」로 읽으면 같은 할 일의 둘째 첨부가 막혀 단위 시험 A19 ③ 이 반대가 된다. 같은 날 하루 한도가 먼저 막아 웹 화면으로는 가를 수 없어 단위 시험으로만 본다.
const int attachmentFreeRemainingCap = 1;

/// 00 §5.3 첨부는 온라인에서만 올린다 — [추정]. 행을 먼저 서버에 넣는 흐름이라 「로컬 먼저」의 예외다. 오프라인이면 선택 창도 카드도 열지 않고 안내한다. Q122 (1). 표에 없는 새 갈래.
const bool attachmentOnlineOnly = true;

/// 00 §5.3·T6 올리기가 실패하면 첨부 행을 완전 삭제한다 — [추정]. 삭제 표시로 지우면 하루 업로드 수에 계속 세어지므로 하루 한도가 소진된다. Q122 (2), 원본과 다름은 Q136. 표에 없는 새 갈래.
const bool attachmentFailureHardDeletes = true;

/// §4.7 `mime_type` 을 파일 확장자(소문자)로 정하는 표 — [추정]. `file_picker` 는 확장자만 주고 `mime` 패키지는 허락 목록에 없다. 표에 없으면 `application/octet-stream`. Q130. 표에 없는 새 갈래.
const Map<String, String> attachmentMimeByExtension = {
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'pdf': 'application/pdf',
  'txt': 'text/plain',
};

/// 00 §11.7 클라이언트가 올리기 전에 파일 크기를 검사한다 — [추정] (한도 값 10/20 MiB 자체는 [확인: 보조 도구(dexdump)], 서버 검사 T19 는 E1). false 면 검사하지 않는다. Q130. 표에 없는 새 갈래.
const bool attachmentClientSizeCheck = true;

/// §5.8 노트(`kind == 'note'`)의 상세에도 ⋮ 「첨부」 줄과 입력 막대 첨부 단추가 있다 — [추정] (spec 은 노트의 첨부를 말하지 않는다). Q129 (4).
const bool attachmentAllowedOnNotes = true;

/// §5.8 첨부는 시스템 선택 창 전에 종류(사진 선택·파일)를 고르게 하고, 줄은 이 둘만 두며 ⋮ 의 창은 넓은 폭에서도 가운데다 — [추정].
/// 모양은 원본 화면으로 확인했다: 입력 막대 단추는 단추 위 카드(캡처 `23`), ⋮ 「첨부」는 가운데 창(캡처 `28`).
/// false 면 두 길 모두 바로 「파일」 선택 창이다. Q134, 사람 결정 H-f' (가'), 2026-12-22.
const bool attachmentEntryShowsKindCard = true;

/// §5.8 한 번에 한 파일만 고른다(`allowMultiple: false`) — [추정] (spec 은 무료 「한 번에 1개」만 [미확인] 으로 두고 Pro 는 말하지 않는다). Q129 (5).
const bool attachmentPickSingleFile = true;

/// §5.5 「항목 추가」 줄에 치고 Enter 없이 상세를 닫거나 벗어나면 그 글을 항목으로 더한다 (공백만 있으면 더하지 않는다) — 원본 동작 [미확인].
/// 앱에서 확인 필요. 사람 결정 2026-12-24 (P3). false 면 버린다.
const bool closingAddsTypedChecklistItem = true;

// ════════════════════════════════════════════════════════════════════
// 스프린트 5A: 날짜·반복 화면 (계약 sprint-5A). 모두 〔바뀔 수 있음〕. 값마다 표시는 하나다.
// ════════════════════════════════════════════════════════════════════

/// §4.5 「지속 시간」에서 마감이 없는 할 일의 끝 = 시작 + 이 길이 — [추정] (원본 캡처 `34`: 오후 4:00 시작이 「4:00 - 5:00」). 표에 없는 새 갈래.
const Duration durationDefaultLength = Duration(hours: 1);

/// §4.5 「지속 시간」을 날짜 없는 할 일에서 열면 「하루 종일」이 켜진 채 시작한다 — [추정] (원본에서 못 봄. §5.6 「날짜 없음 = 종일」과 맞춤). 표에 없는 새 갈래.
const bool durationTabAllDayWhenUndated = true;

/// §5.9.2 마감일 기준 화면의 간격 범위가 완료일 기준(1~365)과 같다 — [미확인] (spec 은 완료일 기준의 범위만 말한다). 표에 없는 새 갈래.
const bool dueIntervalRangeSameAsCompletion = true;

/// §5.6 고급 칸 「09:00」은 사용자의 오전 설정 시각을 따른다 — [추정] (spec 은 「09:00」이라고만 적음). false 면 늘 기본 오전 시각. 표에 없는 새 갈래.
const bool quickDateNineCellFollowsMorningSetting = true;

/// §5.6 팝업의 「삭제」는 날짜가 없으면 흐리다 — [추정] (원본 캡처 `31` 의 날짜 없는 할 일에서 흐린 것을 「날짜가 없어서」로 읽음). 표에 없는 새 갈래.
const bool quickDateClearNeedsDate = true;

/// §5.6 달력 시트에서 날짜 없이 ✓ 를 누르면 오늘 종일로 저장한다 — [추정] (원본에서 못 봄). 표에 없는 새 갈래.
const bool saveWithoutDateUsesToday = true;

/// §5.9.3 프리셋을 다른 것으로 바꾸면 종료 조건을 없앤다 (같은 것을 다시 고르면 그대로) — [추정] (원본에서 못 봄). 표에 없는 새 갈래.
const bool presetChangeDropsRepeatEnd = true;

/// §5.9.2 사용자 지정 화면에 보이지 않는 건너뛰기 플래그(공휴일·공식 근무일)는 탭과 주기를 바꾸지 않으면 다시 저장할 때 남긴다
/// — [추정] (spec 은 플래그를 규칙에 옮긴다고만 적음, 화면에 스위치는 없음: 결16). 표에 없는 새 갈래.
const bool customKeepsHiddenSkipFlags = true;

// ════════════════════════════════════════════════════════════════════
// 스프린트 5B: 알림 고르기 (계약 sprint-5B). 모두 〔바뀔 수 있음〕. 값마다 표시는 하나다.
// ════════════════════════════════════════════════════════════════════

/// §5.10.2 알림 선택 목록의 끝 기준 줄 글 — [추정] (원본은 영어 예시 그림 「At the end」만 봄, 캡처 `44`). 표에 없는 새 갈래.
const String reminderEndLineLabel = '끝날 때';

/// §5.10.2 「최근 사용」 칸의 머리글 — [추정] (원본에서 못 봄). 표에 없는 새 갈래.
const String reminderRecentHeading = '최근 사용';

/// §5.10.2 「최근 사용」 칸은 「사용자 설정」 줄 위에 둔다 — [추정] (원본에서 못 봄). false 면 그 아래. 표에 없는 새 갈래.
const bool reminderRecentAboveCustomRow = true;

/// §5.10.2 종일 사용자 정의의 「n일 전」 바퀴 상한 — [추정] (원본 캡처 `43b` 에는 상한이 안 보임). 표에 없는 새 갈래.
const int reminderAllDayCustomMaxDays = 60;

/// §5.10.2 종일 사용자 정의의 「n주 전」 바퀴 상한 — [추정] (원본 캡처 `43c` 에는 상한이 안 보임). 표에 없는 새 갈래.
const int reminderAllDayCustomMaxWeeks = 8;

// ════════════════════════════════════════════════════════════════════
// 스프린트 5C: 알림 예약 계획 (계약 sprint-5C). 〔바뀔 수 있음〕
// ════════════════════════════════════════════════════════════════════

/// §5.10.3 (B-flutter §4.1, 새로 정함 〔바뀔 수 있음〕) 안드로이드가 예약하는 구간: 앞으로 14일.
const Duration reminderScheduleWindow = Duration(days: 14);

/// §5.10.3 (B-flutter §4.1, 새로 정함 〔바뀔 수 있음〕) 한 번에 예약하는 알림의 최대 수 (기기 예약 상한 대비).
const int reminderScheduleMaxCount = 400;

/// §5.10.3 (plan-5c 4.1, 새로 정함 〔바뀔 수 있음〕) 시각이 지났는데 대기 목록에 남은 알림을 지우지 않고 기다리는 시간.
/// 정확한 알람은 절전 중 빈도 제한("such as 15 minutes"), 부정확 알람은 "within one hour" 에 맞췄다. 넘으면 「놓친 할일」.
const Duration reminderLateExact = Duration(minutes: 15);

/// §5.10.3 (plan-5c 4.1, 새로 정함 〔바뀔 수 있음〕) 위와 같고 부정확 알람일 때.
const Duration reminderLateInexact = Duration(minutes: 60);

/// §5.10.3 (B-flutter §4.1, 새로 정함 〔바뀔 수 있음〕) 잇달아 오는 저장·당겨오기를 모아 알림을 한 번만 맞추는 시간.
const Duration reminderReconcileDelay = Duration(milliseconds: 500);

/// §5.10.3 (00 §8.4, 새로 정함 〔바뀔 수 있음〕) 첫 맞추기 전에 기기 시간대 이름 읽기를 기다리는 상한.
const Duration reminderZoneWait = Duration(seconds: 2);

/// §5.10.3 (B-flutter §4.1, 새로 정함 〔바뀔 수 있음〕) 세션이 끝날 때 알림 쪽을 기다리는 상한. 넘으면 로그인 화면으로 넘어간다.
const Duration reminderCloseWait = Duration(seconds: 5);

/// §5.10.3 [추정] 한 번에 띄울 「놓친 할일」이 이보다 많으면 알림 시각이 늦은 이만큼만 따로 띄우고 나머지는 하나로 묶는다
/// (2026-12-30 사람).
const int reminderMissedSeparateMax = 40;

/// §5.10.3 [추정] 묶은 알림의 글. `{n}` 은 묶은 수 (2026-12-30 사람).
const String reminderMissedMoreText = '놓친 할일 {n}개 더 있음';

/// §5.10.3 (새로 정함) 안드로이드가 앱당 띄우는 알림의 상한. 넘는 것은 오류 없이 버려진다 (5C 기기 기록 A57). 자동 묶음
/// 머리도 여기에 든다.
const int reminderActiveMax = 50;

/// §5.10.3 (새로 정함) 묶기 트랜잭션 안의 알림 플러그인 호출 하나를 기다리는 상한. DB 쓰기 잠금을 쥔 채라, 셋을 합쳐도
/// [sqliteBusyTimeoutMs] 보다 짧아야 다른 연결의 저장이 실패하지 않는다. 넘으면 예약을 남긴다.
const Duration reminderBundleCallTimeout = Duration(seconds: 1);

/// §5.11.6 (B-flutter §4.1, 새로 정함 〔바뀔 수 있음〕) 알림을 눌렀을 때 처음 당겨오기를 기다리는 상한. 다른 기기에서 지운
/// 할 일을 지워진 것으로 알려 주려는 기다림이다. 넘으면 로컬 값대로 처리한다.
const Duration reminderTapPullWait = Duration(seconds: 3);

/// §5.11.6 (새로 정함 〔바뀔 수 있음〕) 같은 알림 누름을 다시 처리하지 않으려고 기기에 적어 두는 최대 수.
const int reminderTapMemory = 50;

/// §5.10.3 [추정] 알림이 화면 위에 뜨는 높은 중요도. 원본 알림의 우선순위 표시에서 짐작했다 (캡처 없음).
const bool reminderHighImportance = true;

/// §5.10.3 (새로 정함) 줄·상세의 ⏰ 를 정할 때 「앞으로 울릴 알림」을 찾는 구간. 가까운 구간에서 먼저 보고 없을 때만 넓힌다
/// (반복 계산이 길어지지 않게). 〔바뀔 수 있음〕
const List<Duration> reminderMarkSearchWindows = [
  Duration(days: 400),
  Duration(days: 36500),
];

/// §5.10 [추정] 상세 날짜 줄의 ⏰ 도 목록처럼 앞으로 울릴 알림이 있을 때만 보인다. 목록은 원본에서 확인(캡처 `46`·`34`: 울린 뒤
/// ⏰ 없음, 2026-12-26 사람 결정). 상세의 지난 알림 모습은 원본에서 못 봤다.
const bool detailReminderMarkNeedsUpcoming = true;

/// §5.10.3 (B-flutter §4.1, 새로 정함 〔바뀔 수 있음〕) 웹이 예약하는 구간: 다음 24시간.
const Duration reminderWebWindow = Duration(hours: 24);

/// §5.10.3 (B-flutter §4.1 「1분마다」, ITEM-183, 새로 정함) 웹이 지난 알림을 확인하는 간격.
const Duration reminderWebCheckInterval = Duration(minutes: 1);

/// §5.10.3 (새로 정함 〔바뀔 수 있음〕) 웹이 「띄운 기록」을 남겨 두는 기간. 오래 멈췄던 다른 탭이 같은 것을 다시 띄우지 않게 한다.
const Duration reminderWebShownMemory = Duration(days: 30);

/// spec-ext.md §13.4 (D-78) 화면에서 시각이 생길 때 붙는 알림 — [확인: 원본 화면] (날짜 화면의 시간 줄). 다른 길은 [추정].
/// 시각이 없어져 종일이 되면 [allDayDefaultReminders] 로 바뀐다(직접 고른 것 포함, 결12). 〔바뀔 수 있음: 설정(13.4)〕
const List<String> timedDefaultReminders = ['TRIGGER:PT0S'];

/// spec-ext.md §13.4 종일이 될 때의 알림 — [확인: 원본 화면]. 날짜만 정하면 넣지 않는다. 〔바뀔 수 있음〕
const List<String> allDayDefaultReminders = [];

/// spec.md §5.10.1 할 일당 알림 수 — [확인]. 평소 값은 서버 `plan_limits` 이고, 아직 당겨오지 못했을 때만 쓴다.
const ({int free, int pro}) reminderLimitFallback = (free: 2, pro: 5);

// ════════════════════════════════════════════════════════════════════
// 스프린트 6A·6B 선행: 삭제 대기·밀기·선택·완료 목록의 순수 규칙 (계약 sprint-6A·6B). 〔바뀔 수 있음〕
// ════════════════════════════════════════════════════════════════════

// ── 삭제 대기 (spec.md §5.11.7, 6A 결A15·D3) ──────────────────────────

/// §5.11.7 「목록 화면이 안 보이게 되면」의 범위 — 원본 [미확인]. 앱·탭이 안 보일 때와 목록을 다 덮는 화면(설정, 전체 화면 상세)만
/// (사람 결정 2026-12-25 결A15). 값은 `ListCover` 의 `name`.
const Set<String> listLeftSurfaces = {
  'appHidden',
  'settingsScreen',
  'fullScreenDetail',
};

/// §5.11.7 선택 삭제의 50개 판정은 자손을 뺀 **고른 수**로 한다 — [추정]. 6A D3.
const bool deleteConfirmCountsSelectedOnly = true;

// ── 행 밀기 (spec.md F8·§5.11.6·§5.11.8, 6A 결A4·D15, 6B D13·D19) ─────
// 거리·속도 값은 원본에서 잴 수 없었다. 단위는 논리 픽셀.

/// §5.11.6 F8 2 「끝까지」 민 것으로 보는 행 폭의 비율 — [추정]. 캡처 `61` 은 끝까지 민 뒤의 모양만 보인다.
const double swipeFullRatio = 0.75;

/// §5.11.6 F8 2 「끝까지」는 단추 묶음 폭보다 이만큼은 더 가야 한다 — [추정].
const double swipeFullBeyondPanel = 40;

/// §5.11.6 F8 2 「끝까지」 거리의 위쪽 한계(행 폭의 비율). 좁은 행에서도 닿을 수 있게 — [추정].
const double swipeFullMaxRatio = 0.95;

/// §5.11.6 짧게 밀었을 때 단추가 남는 거리(단추 묶음 폭의 비율) — [추정].
const double swipeOpenPanelFraction = 0.5;

/// §5.11.6 튕김으로 보는 가로 속도(px/s) — [추정].
const double swipeFlingVelocity = 700;

/// §5.11.6 오른쪽 끝까지 밀면 「완료」를 바로 실행한다 — [추정] (사람 결정 2026-12-25 결A4. 왼쪽 끝 = 「날짜」는 [확인]).
const bool fullRightSwipeCompletes = true;

/// §5.11.8 휴지통 밀기가 듣는 최소 거리 — [추정]. 6B D13·D19.
const double trashSwipeMinDistance = 56;

/// §5.11.6 화면 왼쪽 가장자리에서 시작한 끌기는 행 밀기가 아니다 — [추정]. 6A D15.
const double swipeDrawerEdgeWidth = 24;

// ── 선택 모드 (spec.md §4.10, 6A 결A10) ───────────────────────────────

/// §4.10 길게 누른 뒤 이 거리(논리 픽셀)보다 움직이면 선택이 아니라 끌어 순서 바꾸기 — [추정] (Flutter 의 터치 여유 18 과 같게). 결A10.
const double longPressDragSlop = 18;

// ── 완료 목록 필터 (spec.md §5.11.3, 6B D12·D13) ──────────────────────

/// §5.11.3 목록도 폴더도 고르지 않은 필터(빈 집합)는 「모든 목록」 — [추정]. 6B D12.
/// 고른 폴더·목록에 남는 목록이 없으면(빈 폴더·지워진 목록) 이 값과 상관없이 빈 결과다 — 사람 확정 (2026-12-25).
const bool completedEmptyListFilterMeansAll = true;

// ── 휴지통 (spec.md §5.11.8, 6B D13) ──────────────────────────────────

/// §5.11.8 휴지통 정렬은 수정 시각 내림차순 (false 면 휴지통에 들어간 시각) — [추정]. 6B D13.
const bool trashSortedByModifiedAt = true;

/// §5.11.8 4 복원 안내를 누르면 그 목록으로 간다 — [추정]. 6B D13.
const bool restoreNoticeOpensList = true;

/// §5.11.8 복원 안내와 휴지통의 편집 불가 안내가 떠 있는 시간 — [미확인]. 되돌리기 안내와 같은 3000ms.
const Duration restoreNoticeDuration = Duration(milliseconds: 3000);

/// §5.11.8 휴지통에서 0개를 골라도 더보기의 「복원」·「영원히 삭제」 글자는 진하다 [확인: 원본 화면 `6-12d`].
/// 눌러도 아무 일이 없다는 것은 [추정] — 앱에서 확인 필요. 사람 결정 (2026-12-25, 6B 결B7 을 바꿈).
const bool trashEmptySelectionMoreLooksEnabled = true;

/// §5.11.6 마우스 올림 단추를 누른 직후, 같은 자리로 올라온 **다른** 할 일의 단추를 받지 않는 시간 — [추정].
/// 두 번 누르기로 다음 할 일까지 지워지지 않게 한다 (§5.11.7). Windows·macOS 의 두 번 누르기 기본 간격과 같게.
const Duration swipeHoverRepressGuard = Duration(milliseconds: 500);

/// §5.11.6 [swipeHoverRepressGuard] 동안이라도 앞에 누른 자리에서 이 거리(논리 픽셀)보다 멀리 누르면 일부러 누른 것으로 본다 — [추정].
const double swipeHoverRepressSlop = 8;

/// §1 · 00 §6 재설정 링크의 오류 코드 가운데 「만료되었거나 이미 쓴 링크」로 안내하는 것 — [추정]. `otp_expired` 는 인증 서버의
/// `verify` 가 만료·사용한 메일 링크를 돌려보낼 때의 `error_code`, `flow_state_*` 는 `code` 교환 때의 것 (이름은 gotrue
/// `ErrorCode`). 서버의 실제 답은 확인하지 않았다.
const Set<String> resetLinkExpiredErrorCodes = {
  'otp_expired',
  'flow_state_expired',
  'flow_state_not_found',
};
