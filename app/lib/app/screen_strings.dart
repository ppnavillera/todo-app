/// 4A-1 로그인·설정·첫 화면의 화면 문구와 접근성 이름을 한 파일에 모은다 (계약 단계 0, Q84).
///
/// 표시: [확인: 원본 화면] = 원본 캡처·spec 문구 그대로. [임시] = 캡처도 명세 문구도 없어 보통 말로 지은 것 (Q84, 새로 정함) —
/// 사람이 캡처를 주면 이 파일만 바꾼다. `{앱 이름}` 은 임시로 「할일앱」 (CLAUDE.md §1).
library;

import '../core/errors/error_messages.dart';

/// 앱 이름 자리 [임시].
const String appName = '할일앱';

// ── 접근성 이름 (계약 3장). 화면 문구와 따로 둔다 ─────────────────────────────

const String a11yEmailStart = '이메일로 로그인';
const String a11yNext = '다음';
const String a11yBack = '뒤로';
const String a11yEmailField = '로그인 이메일';
const String a11yPasswordField = '로그인 비밀번호';
const String a11ySignUpPasswordField = '가입 비밀번호';
const String a11ySignInButton = '로그인 버튼';
const String a11ySignUpButton = '회원가입';
const String a11yShowPassword = '비밀번호 표시';
const String a11yForgotPassword = '비밀번호 찾기';
const String a11yNewPasswordField = '새 비밀번호';
const String a11yToLogin = '로그인으로';
const String a11yToList = '목록으로';
const String a11yAuthError = '로그인 오류';
const String a11ySave = '저장';
const String a11ySettings = '설정';
const String a11yLogout = '로그아웃';
const String a11yListLoaded = '목록 불러옴';
const String a11yRetry = '다시 시도';
const String a11yMenuOpen = '메뉴 열기';
const String a11yMenu = '메뉴';
const String a11yAdd = '추가';
const String a11yQuickAddOpen = '빠른 추가 열기';
const String a11yQuickAdd = '빠른 추가';
const String a11yNewTaskTitle = '새 할 일 제목';
const String a11yTaskAdd = '할 일 추가';

/// 메뉴 줄의 접근성 이름 (계약 3장 `메뉴 {이름}`).
String a11yMenuRow(String name) => '메뉴 $name';

/// 메뉴 줄 오른쪽의 개수를 읽는 이름. 줄 이름과 따로 둔 노드다 (줄 이름은 `메뉴 {이름}` 그대로).
String a11yMenuCount(int count) => '개수 $count';

/// 새로 만들기 이름 창의 이름 칸 (계약 3장에 없는 새 이름, 평가 때 알린다).
const String a11yNameField = '이름';

// ── 첫 화면·이메일·가입·비밀번호 ──────────────────────────────────────────

/// [확인: 원본 화면] 첫 화면의 단추.
const String landingEmailButton = '이메일로 로그인';

/// [확인: 원본 화면] 이메일 화면 제목 (spec S1).
const String emailTitle = '로그인 / 회원 가입';

/// [확인: 원본 화면] 이메일 칸 이름표.
const String emailLabel = '이메일';

/// [확인: 원본 화면] 이메일 화면의 단추 (spec S1).
const String nextButton = '다음';

/// [확인: 원본 화면] 가입 화면 제목·단추 (spec §6).
const String signUpTitle = '회원가입';

/// [확인: 원본 화면] 가입 화면 안내 (spec §6). `{이메일}` 자리에 정리한 이메일을 넣는다.
String signUpGuide(String email) => '$email을(를) 사용하여 가입하세요.';

/// [확인: 원본 화면] 가입 비밀번호 칸 힌트 — 숫자만 6~64 에서 8~64 로 바뀌었다 (Q81, 새로 정함).
const String signUpPasswordHint = '비밀번호 설정: 8~64자';

/// [임시, Q84] 비밀번호 화면의 칸 이름표·단추·링크.
const String passwordLabel = '비밀번호';
const String signInButton = '로그인';
const String forgotPasswordLink = '비밀번호 찾기';

/// [새로 정함: spec §7.3] 자격 증명 오류 (Q7). 가입 중 이미 가입된 이메일 (spec §7.3 `EMAIL_TAKEN`, Q81 계약).
const String invalidCredentialsMessage = '이메일 또는 비밀번호가 올바르지 않습니다.';
const String emailTakenMessage = '이미 가입된 이메일입니다.';

// ── 재설정 ─────────────────────────────────────────────────────────────

/// [임시, Q84] 재설정 요청 화면 (spec §6 「새로 정함」은 문구가 없다).
const String resetRequestTitle = '비밀번호 찾기';
String resetRequestSent(String email) =>
    '$email(으)로 비밀번호 재설정 메일을 보냈습니다. 메일함을 확인하세요.';

/// [임시, Q84] `/reset-password` 정식 화면.
const String resetTitle = '새 비밀번호 설정';
const String resetNewPasswordLabel = '새 비밀번호';
const String resetPasswordHint = '8~64자';
const String resetNoSessionGuide =
    '재설정 링크가 없거나 올바르지 않습니다. 로그인 화면에서 비밀번호 찾기를 다시 하세요.';
/// 사람 결정 2026-12-30 (보안 검토 L8): 링크의 `error_description` 대신 보인다.
const String resetLinkExpiredGuide =
    '링크가 만료되었거나 이미 사용되었습니다. 비밀번호 찾기를 다시 해 주세요.';
/// [새로 정함: 사람 결정 2026-12-30] 로그인한 채 연 만료 링크는 [resetLinkExpiredGuide] 에 이 줄을 더한다
/// (「비밀번호 찾기」는 로그아웃해야 열린다).
const String resetLinkLogoutGuide = '로그아웃한 뒤 비밀번호 찾기를 다시 해 주세요.';
const String resetNeedMailGuide =
    '비밀번호는 재설정 메일의 링크로만 바꿀 수 있습니다. 로그인 화면의 비밀번호 찾기에서 메일을 받으세요.';
const String resetToLoginButton = '로그인으로';
const String resetToListButton = '목록으로';
const String resetSaveButton = '저장';

// ── 설정·로그아웃 [임시, Q84] ───────────────────────────────────────────

const String settingsTitle = '설정';
const String logoutButton = '로그아웃';

/// 저장하지 못한 글이 있는데 로그아웃을 눌렀을 때의 창 (ITEM-116, 새로 정함, 사람 결정 2026-12-27).
const String logoutUnsavedTitle = '저장하지 않은 글이 있습니다';
String logoutUnsavedBody(Iterable<String> places) =>
    '${places.join(', ')}에 남은 글은 로그아웃하면 지워집니다.';
const String a11yLogoutUnsavedConfirm = '로그아웃하기';
const String a11yLogoutUnsavedCancel = '로그아웃 취소';

/// 위 창이 알리는 「글이 남은 곳」 (새로 정함).
const String unsavedText = '제목·본문';
const String unsavedItem = '체크 항목';
const String unsavedAdd = '항목 추가';
const String unsavedQuickAdd = '빠른 추가';
const String unsavedSubtask = '하위 할 일';
const String unsavedTag = '태그';
const String unsavedWindow = '저장하지 않고 닫힌 창';
const String unsavedOtherPage = '다른 탭에 치던 글';
const String unsavedPending = '저장이 끝나지 않은 글';

/// 「Pro 사용」 스위치 (5A 계약 4.6, 새로 정함).
const String proSwitchTitle = 'Pro 사용';
const String proSwitchDescription = '시험용 전환입니다. 실제 결제는 일어나지 않습니다.';
const String proSwitchOffline = '연결되어 있을 때 바꿀 수 있습니다.';

// ── 기본함 첫 화면 (Q79) ────────────────────────────────────────────────

/// [확인: 원본 화면, D-12] 받은편지함 화면의 제목. 서버 행 이름(「받은편지함」)과 상관없이 늘 이 글자다.
const String inboxTitle = '기본함';

/// [확인: 원본 화면 `10-quickadd-empty`] 빠른 추가 칸의 힌트.
const String quickAddHint = '무엇을 하고 싶으신가요?';

// ── 메뉴 (spec §5.11.12, 캡처 `02-menu`) ───────────────────────────────

/// [확인: 원본 화면] 전체·오늘·내일·다음 7일, 태그, 아래 단추.
const String smartAllName = '전체';
const String smartTodayName = '오늘';
const String smartTomorrowName = '내일';
const String smartWeekName = '다음 7일';
const String menuTagsRow = '태그';
const String menuAddButton = '추가';

/// [임시, Q84·계약 Q-a] 「추가」 → 「새로 만들기」 → 목록·태그, 이름 한 칸 창.
const String menuCreateNew = '새로 만들기';
const String menuCreateList = '목록';
const String menuCreateTag = '태그';
const String newListDialogTitle = '새 목록';
const String newTagDialogTitle = '새 태그';
const String nameFieldLabel = '이름';
const String dialogCancel = '취소';
const String dialogSave = '저장';

/// [spec §5.11.12] 길게 누르기(오른쪽 클릭) 메뉴와 고정 안내.
const String menuPin = '고정';
const String menuUnpin = '고정 취소';
const String pinnedNotice = '고정됨';
const String unpinnedNotice = '고정 취소';

/// [Q61 임시] 저장 실패 줄과 같은 문구. 값은 서버 거절 문구 표의 「그 밖의 코드」 한 곳(`core/errors/error_messages.dart`)이다.
const String saveFailedNotice = genericRejectionText;

/// 날짜를 고르는 사이 할 일이 영구 삭제됐다 (새로 정함, 2026-12-26 사람 결정).
const String taskDeletedSaveFailedNotice = '삭제된 할 일이라 저장하지 못했습니다.';

/// [확인: 원본 문구, Q7] 영구 삭제 확인 (§5.11.8).
const String permanentDeleteTitle = '영구 삭제';
const String permanentDeleteTaskBody = '이러한 내용을 영구적으로 삭제하시겠습니까?';
const String permanentDeleteNoteBody = '이 노트는 영구히 지워질 것이다. 삭제하시겠습니까?';
String permanentDeleteManyBody(int count) => '$count개의 작업을 삭제하시겠습니까?';

/// 담을 목록이 없어진 할 일을 받은편지함에 저장했을 때의 안내 (00 §8.3, 3C).
const String movedToInboxNotice = '목록이 없어져 받은편지함에 저장했습니다';

/// [임시, Q84·Q79] 이 기기에 기본함 행이 아직 없을 때의 줄, 첫 당겨오기 실패 안내와 단추.
const String inboxLoading = '불러오는 중…';
const String inboxLoadFailed = '목록을 불러오지 못했습니다.';
const String inboxRetryButton = '다시 시도';

// ════════════════════════════════════════════════════════════════════
// 스프린트 4A-2 (계약 2장 「단계 0」, 8장 새 값 표). 표시는 줄마다 하나다.
// [확인: 원본 화면] = 캡처·spec 문구 그대로, [임시, Q84] = 캡처도 명세 문구도 없어 지은 것, (새로 정함) = 문서에 적힌 대로.
// `[추정]` 표시인 문구(「기한 초과」·「날짜 없음」·「태그 없음」 등)는 `policies.dart` 에 있고 여기서 다시 적지 않는다.
// ════════════════════════════════════════════════════════════════════

// ── 접근성 이름 (계약 3장 「새로」) ──────────────────────────────────────

const String a11yClose = '닫기';
const String a11yListSave = '목록 저장';
const String a11yListOptions = '목록 옵션';
const String a11yFolderPick = '폴더 선택';
const String a11yFolderNone = '폴더 없음';
const String a11yFolderAdd = '폴더 추가';
const String a11ySmartListRow = '스마트 목록에 표시';
const String a11yAllTasks = '모든 작업';
const String a11yHideTasks = '표시하지 않음';
const String a11yArchive = '보관';
const String a11yDelete = '삭제';
const String a11yEdit = '편집';
const String a11yRename = '이름 바꾸기';
const String a11yGroupAndSort = '그룹 및 정렬';
const String a11yHideCompleted = '완료된 할일 숨기기';
const String a11yShowCompleted = '완료된 할일 보이기';
const String a11yCompletedSection = '완료 칸';
const String a11yLoadMore = '더 불러오기';
const String a11yUndo = '되돌리기';
const String a11yConfirm = '확인';
const String a11yCancel = '취소';
const String a11yAscending = '오름차순';
const String a11yDescending = '내림차순';

/// 색 칩의 접근성 이름 `색상 {이름}` (없음·빨강·주황·노랑·연두·초록·파랑).
String a11yColorChip(String name) => '색상 $name';
String a11yFolderRow(String name) => '폴더 $name';
String a11yGroupChip(String name) => '그룹 $name';
String a11ySortChip(String name) => '정렬 $name';

/// 행의 체크 상자 `{제목} 완료`, 완료 칸의 체크 상자 `{제목} 완료 해제`, 접기 표시 `{제목} 접기`·`{제목} 펼치기`.
String a11yTaskComplete(String title) => '$title 완료';

/// 행의 「날짜」 단추 (5A 계약 4장).
String a11yTaskDate(String title) => '$title 날짜';
String a11yTaskUncomplete(String title) => '$title 완료 해제';
String a11yTaskCollapse(String title) => '$title 접기';
String a11yTaskExpand(String title) => '$title 펼치기';

/// 묶음 머리글의 접기 `{머리글} 접기`·`{머리글} 펼치기`.
String a11yHeaderCollapse(String header) => '$header 접기';
String a11yHeaderExpand(String header) => '$header 펼치기';

// ── 목록 추가·편집 화면 (캡처 `20-list-new`·`21-list-edit`·`21b-list-smart-option`) ──

/// [확인: 원본 화면]
const String listAddTitle = '목록 추가';
const String listEditTitle = '목록 편집';
const String listColorTitle = '목록 색상';
const String listMoreToggle = '더 보기';
const String listFolderRow = '폴더';
const String listSmartRow = '스마트 목록에 표시';
const String listColorNone = '없음';
const String smartOptionTitle = '스마트 목록에 표시';
const String smartOptionAllTasks = '모든 작업';
const String smartOptionHidden = '표시하지 않음';

/// [확인: 원본 화면 `21b`] 큰따옴표(U+201C·U+201D)를 쓴 설명 (spec §5.11.12, 수정안 D-13).
const String smartOptionGuide =
    '“모두”, “오늘”, “내일”, “최근 7일”과 같은 스마트 목록에 표시할 작업을 선택하세요.';

/// [확인: spec §5.11.12 L1144 원본 문구] 보관 확인 창의 설명. 곧은 작은따옴표 `'모두'`, 끝 마침표 없음 — 글자 그대로.
const String archiveConfirmGuide =
    "보관된 경우 이 목록은 왼쪽 패널에 표시되지 않는다. 이 목록에 있는 작업과 노트는 '모두' 및 기타 스마트 목록에 표시되지 않는다";

/// [확인: spec §5.11.12 L1144 원본 문구] 기본 목록을 보관하려 할 때의 안내.
const String archiveInboxNotice = '기본 목록은 보관할 수 없습니다';

// ── 메뉴 줄 길게 누르기·편집 ⋮ 항목, 폴더·태그 [임시, Q84] ───────────────

const String menuItemEdit = '편집';
const String menuItemArchive = '보관';
const String menuItemDelete = '삭제';
const String menuItemRename = '이름 바꾸기';

/// [임시, Q84] 폴더·태그 이름 창의 제목과 안내 (캡처 없음). 목록 편집 「폴더」 고르는 창의 줄.
const String folderAddTitle = '새 폴더';
const String folderRenameTitle = '폴더 이름 바꾸기';
const String tagRenameTitle = '태그 이름 바꾸기';
const String folderPickTitle = '폴더';
const String folderNoneText = '폴더 없음';
const String folderAddText = '폴더 추가';

/// [임시, Q84] 태그 이름이 이미 있을 때(대소문자만 달라도) 이름 창에 보이는 안내.
const String tagDuplicateNotice = '이미 있는 태그 이름입니다.';

/// [임시, Q84] 보관·삭제 확인 창. 보관 설명은 위의 [archiveConfirmGuide](spec 원본 문구).
const String archiveConfirmTitle = '목록 보관';
const String confirmButton = '확인';
String deleteListConfirmTitle(String name) => '“$name” 목록을 삭제하시겠습니까?';
const String deleteListConfirmGuide = '목록 안의 할 일은 휴지통으로 이동합니다.';
String deleteFolderConfirmTitle(String name) => '“$name” 폴더를 삭제하시겠습니까?';
const String deleteFolderConfirmGuide = '폴더 안의 목록은 폴더 밖에 남습니다.';
String deleteTagConfirmTitle(String name) => '“$name” 태그를 삭제하시겠습니까?';
const String deleteTagConfirmGuide = '이 태그가 붙은 할 일에서 태그가 빠집니다.';

// ── 그룹 및 정렬 창 (캡처 `09b-sort-panel`) [확인: 원본 화면] ──────────────

const String sortPanelGroupTitle = '그룹화하기';
const String sortPanelSortTitle = '정렬';
const String chipCustom = '사용자 설정';
const String chipDate = '날짜';
const String chipCreated = '작성 날짜';
const String chipModified = '수정된 날짜';
const String chipTitle = '제목';
const String chipTag = '태그';
const String chipPriority = '우선 순위';
const String chipNone = '없음';

/// [확인] spec §5.11.9 — 오늘·전체·내일·다음 7일·태그·폴더 보기의 기본 묶음 낱말 (이 보기들에는 캡처가 없다): 우선순위(붙여 씀)·사전순.
/// 칩 「날짜」는 마감일 대신 이 이름으로 통일한다 (계약 K2·H-b).
const String chipSpecialPriority = '우선순위';
const String chipSpecialTitle = '사전순';

/// [임시, Q84] 특수·태그·폴더 보기의 그룹 칩 「목록」 (캡처 `07-tag`·`08-group` 의 머리글이 소속 목록 이름이라 그 뜻을 칩 이름으로 쓴다).
const String chipList = '목록';

/// [확인: 원본 화면 `16-priority`, 수정안 D-24] 우선순위 묶음 머리글 (값 5·3·1·0). `priorityColors` 의 키와 같은 순서.
const Map<int, String> priorityGroupNames = {
  5: '높음',
  3: '중간',
  1: '낮음',
  0: '없음',
};

// ── 묶음 머리글 [확인: 원본 화면 `05-next7`] ────────────────────────────

/// 요일 한 글자 이름, `DateTime.weekday`(월 1 … 일 7) 순서 — [확인: 원본 화면 `05-next7`] (「수, 오늘」). 날짜 글자는 `intl` 을 쓰지 않고 만든다 (`sprint-2.sh` A42).
const List<String> weekdayShortNames = ['월', '화', '수', '목', '금', '토', '일'];
String weekdayShortName(int weekday) => weekdayShortNames[weekday - 1];

/// 행 오른쪽 날짜 글자 — [확인: 원본 화면 `04-today`·`05-next7`] 「오늘」·「내일」·「12월 12일」 (연도 없음).
const String rowDateToday = '오늘';
const String rowDateTomorrow = '내일';
String rowDateOther(int month, int day) => '$month월 $day일';

/// 「{요일}, 오늘」·「{요일}, 내일」. 요일 글자는 호출하는 쪽이 정한다 (날짜 글자는 `intl` 을 직접 쓰지 않고 만든다).
String groupHeaderToday(String weekday) => '$weekday, 오늘';
String groupHeaderTomorrow(String weekday) => '$weekday, 내일';

// ── 완료 [임시, Q84]·(새로 정함) ─────────────────────────────────────────

/// [임시, Q84] 완료 칸의 머리글.
const String completedSectionTitle = '완료됨';

/// [임시, Q84] ⋮ 메뉴 「완료된 할일 숨기기」와 켜져 있을 때의 문구.
const String menuHideCompleted = '완료된 할일 숨기기';
const String menuShowCompleted = '완료된 할일 보이기';

/// [임시, Q84] 완료 칸의 「더 불러오기」.
const String completedLoadMore = '더 불러오기';

// ── 할 일 상세 (4B-1 계약 3장 이름, 문구 표시는 계약 8장 새 값 표) ─────────────────

/// 접근성 이름 (계약 3장). `{제목} 열기` 는 행의 제목 영역, 제목이 비면 「제목 없음 열기」.
const String a11yTaskDetail = '할 일 상세';
const String a11yDetailClose = '상세 닫기';
const String a11yDetailTitle = '상세 제목';
const String a11yDetailBody = '상세 본문';
const String a11yDetailNotice = '상세 안내';
String a11yTaskOpen(String title) =>
    '${title.isEmpty ? emptyTitleText : title} 열기';

/// 상세의 체크 상자(날짜 줄 왼쪽). 목록 행의 `{제목} 완료`·`{제목} 완료 해제` 와 겹치지 않게(폭 1200 이상에서는 목록과 같이 보인다) 접두를 달리했다.
const String a11yDetailComplete = '상세 완료';
const String a11yDetailUncomplete = '상세 완료 해제';

/// 진행률 줄의 이름 `진행률 {n}%`.
String a11yDetailProgress(int percent) => '진행률 $percent%';

/// [임시, Q84·Q109] 제목이 빈 할 일 행의 글자(저장되는 값이 아니라 보이는 글자).
const String emptyTitleText = '제목 없음';

/// (새로 정함, Q228, 사람 결정 2026-12-26) 하위 할 일 창에 다른 부모에게 치던 글이 되살아났을 때의 한 줄. 원본 문구가 없다.
String quickAddFromOtherParent(String title) =>
    '「${title.trim().isEmpty ? emptyTitleText : title}」에 추가하려던 글입니다.';

/// [확인: 원본 화면 `13-detail-checklist`] 날짜가 없을 때의 연한 안내와 본문 칸의 안내.
const String detailDatePlaceholder = '날짜 및 주의사항';
const String detailBodyHint = '설명';

/// 날짜가 있는 상세 날짜 줄의 접근성 이름 (5A 계약 4장).
String a11yDetailDate(String date) => '날짜 $date';

/// [임시, Q84] 상세 제목 칸의 안내 글 (캡처에 제목이 빈 상세가 없다).
const String detailTitleHint = '제목';

/// 상세의 날짜 줄에서 오늘·내일 뒤에 날짜를 붙이는 꼴: 「오늘, 12월 9일」 [확인: 원본 화면 `12-detail-text`].
String detailDateWithDay(String relative, int month, int day) =>
    '$relative, $month월 $day일';

/// 상세 날짜 줄의 다음 주 날: 「다음 일, 12월 27일」 (캡처 `62b`). [weekday] 는 `DateTime.weekday`.
String detailDateNextWeek(int weekday, int month, int day) =>
    '다음 ${weekdayShortName(weekday)}, $month월 $day일';

// ── 할 일 상세: 모드·체크리스트·변환 (4B-1 단계 4, 계약 3장·8장) ─────────────────

/// 입력 막대 모드 전환 아이콘의 이름 (계약 3장 「모드 전환」).
const String a11yToChecklist = '체크리스트로 변환';
const String a11yToText = '텍스트로 변환';

/// [확인: 보조 도구(apktool), spec §5.4] 마크다운 확인 대화상자의 제목 (글자 그대로).
const String markdownConfirmTitle = '검사 대상/항목';

/// [확인: 보조 도구(apktool), spec §5.4] 마크다운 확인 대화상자의 본문 (글자 그대로).
const String markdownConfirmBody =
    '모드를 전환하면, 현재의 인쇄 형식은 더 이상 사용할 수 없습니다. 계속 진행하시겠습니까?';

/// [확인: 보조 도구(apktool), spec §5.4] 마크다운 확인 대화상자의 「계속」 단추.
const String markdownConfirmContinue = '계속';

/// [확인: 보조 도구(apktool), spec §5.4] 마크다운 확인 대화상자의 「취소」 단추.
const String markdownConfirmCancel = '취소';

/// 체크리스트 항목의 접근성 이름 (계약 3장 「체크리스트」): 체크 상자 `{항목 제목} 체크`·`{항목 제목} 체크 해제`, 제목 칸 `항목 제목`, 추가 입력 `항목 추가`.
String a11yItemCheck(String title) => '$title 체크';
String a11yItemUncheck(String title) => '$title 체크 해제';
const String a11yItemTitle = '항목 제목';
const String a11yItemAdd = '항목 추가';

/// [임시, Q84] 항목 추가 줄의 안내 글 (캡처 `13`·`13b` 에 항목 추가 줄이 없다).
const String itemAddHint = '항목 추가';

/// ⋮ 단추의 접근성 이름 (계약 3장 「더보기」).
const String a11yDetailMore = '상세 더보기';

/// [확인: 원본 화면 `19`] ⋮ 맨 아래 별도 카드 「더 보기」 줄 (할 일·체크리스트·노트 모두). 누르면 ⋮ 시트가 안쪽 시트로 바뀐다 (4B-2 V16).
const String menuMore = '더 보기';

/// 「더 보기」 안쪽 시트의 접근성 이름 (계약 3장): 루트 `더 보기 메뉴`, 왼쪽 ✕ `더 보기 닫기`. 머리 글자는 [menuMore].
const String a11yMoreMenu = '더 보기 메뉴';
const String a11yMoreClose = '더 보기 닫기';

/// [확인: 원본 화면 `19b`] 「더 보기」 안쪽 시트의 한 줄 「저장 후 추가」 (D-69, Q123: spec §5.3 에 적용됨). 접근성 이름도 같은 상수다.
/// 「저장 후 새로 만들기」는 이 흐름의 이름일 뿐 화면 글자가 아니다.
const String menuSaveAndAdd = '저장 후 추가';

/// [확인: 원본 화면 `19`] ⋮ 의 「노트로 변환」 줄.
const String menuConvertToNote = '노트로 변환';

/// (새로 정함, Q8) ⋮ 의 「작업으로 변환」 줄 (원본 캡처에 노트 상세가 없다).
const String menuConvertToTask = '작업으로 변환';

/// (새로 정함, Q8) 변환이 끝났을 때의 토스트.
const String convertedToNote = '노트로 변환되었습니다.';

/// (새로 정함, Q8) 변환이 끝났을 때의 토스트.
const String convertedToTask = '작업으로 변환되었습니다.';

/// (새로 정함, Q8) 하위 할 일이 있어 노트로 못 바꿀 때의 토스트.
const String convertBlockedByChildren = '하위 작업이 있는 작업은 노트로 변환할 수 없습니다.';

// ── 할 일 상세: 속성 (4B-1 단계 5) ─────────────────────────────────────────

/// 우선순위 단추 `우선순위`(값 = 높음·중간·낮음·없음)와 팝업 항목 `우선순위 높음` … 의 접근성 이름 (계약 3장 「우선순위」). 눈에 보이는 이름은 `priorityGroupNames`.
const String a11yPriority = '우선순위';
String a11yPriorityChoice(int step) => '우선순위 ${priorityGroupNames[step]}';

/// [확인: 원본 화면 `19`] ⋮ 의 「상단 고정」 줄.
const String detailMenuPin = '상단 고정';

/// [확인: 원본 화면 `19`] 고정된 뒤 ⋮ 의 「상단 고정 해제」 줄 (고정 줄의 짝).
const String detailMenuUnpin = '상단 고정 해제';

/// [확인: 보조 도구(apktool)] 고정했을 때의 토스트.
const String pinnedToast = '상단 고정됨';

/// [확인: 보조 도구(apktool)] 고정을 풀었을 때의 토스트.
const String unpinnedToast = '상단 고정 해제';

/// [확인: 원본 화면 `19`] ⋮ 의 「태그」 줄.
const String menuTag = '태그';

/// 태그 입력 줄·창의 접근성 이름 (계약 3장 「태그 입력」): 입력 막대 아이콘 `태그 입력`, 입력 칸 `태그`, 후보 `태그 후보 {이름}`, 칩 `태그 {이름}`, 창 항목 `태그 선택 {이름}`.
const String a11yTagInput = '태그 입력';
const String a11yTagField = '태그';
String a11yTagCandidate(String name) => '태그 후보 $name';
String a11yTagChip(String name) => '태그 $name';
String a11yTagChoice(String name) => '태그 선택 $name';

/// 「태그 추가」 창의 입력 칸 이름 `새 태그 이름` (계약 3장).
const String a11yNewTagName = '새 태그 이름';

/// [확인: 원본 화면 `17`] 태그 입력 칸의 안내 글.
const String tagFieldHint = '태그를 입력하세요';

/// [임시, Q84] 「태그 추가」 창의 새 이름 칸 안내 글 (캡처 `17b` 에 안내 글이 보이지 않는다).
const String newTagFieldHint = '태그를 입력하세요';

/// [확인: 원본 화면 `17b`] 「태그 추가」 창의 제목.
const String tagAddTitle = '태그 추가';

/// [확인: 원본 화면 `17b`] 「태그 추가」 창의 「확인」 단추 (「취소」는 `dialogCancel`).
const String dialogOk = '확인';

/// 이동 창의 접근성 이름 (계약 3장 「이동 창」): 도구 막대 `목록 이동`, 닫기 `이동 닫기`, 검색 `목록 검색`, 항목 `목록 {이름}`.
const String a11yMoveButton = '목록 이동';
const String a11yMoveClose = '이동 닫기';
const String a11yMoveSearch = '목록 검색';
String a11yMoveChoice(String name) => '목록 $name';

/// [확인: 원본 화면 `18`] 이동 창의 제목.
const String moveTitle = '이동';

/// [확인: 원본 화면 `18`] 이동 창 검색 칸의 안내 글.
const String moveSearchHint = '검색';

// ── 빠른 추가 도구 줄·하위 할 일·부모 연결 (4B-2 계약 3장 이름) ───────────────────

/// 빠른 추가 도구 줄 「#」 단추와 그 후보의 접근성 이름 (계약 3장). 상세의 `태그 후보 {이름}` 과 접두를 달리했다.
const String a11yQuickAddTag = '빠른 추가 태그';
String a11yQuickAddTagCandidate(String name) => '빠른 추가 태그 후보 $name';

/// [확인: 원본 화면 `19`·`14`] ⋮ 의 「하위 할일 추가」 줄과 하위 할 일 칸의 「+ 하위 할일 추가」 줄 (같은 글자, ⋮ 줄은 menuitem·칸의 줄은 button).
const String menuSubtaskAdd = '하위 할일 추가';

/// [확인: 원본 화면 `19`] ⋮ 의 「부모 작업 연결」 줄 (노트에는 없다).
const String menuParentLink = '부모 작업 연결';

/// [임시, Q84·Q120 (1)] 조상이 이미 4개라 하위 할 일을 더할 수 없을 때의 토스트 (캡처 없음).
const String subtaskBlockedNotice = depthRejectionText;

/// 하위로 들어간 상세의 ← (바닥에서는 `상세 닫기`, 계약 3장).
const String a11yDetailBack = '상세 뒤로';

/// 하위 줄(체크 모양 포함) 전체가 하나의 열기 단추다 (계약 3장). 제목이 비면 `하위 제목 없음 열기`.
String a11ySubtaskOpen(String title) =>
    '하위 ${title.isEmpty ? emptyTitleText : title} 열기';

/// 부모 연결 화면의 접근성 이름 (계약 3장): 루트 `부모 연결 화면`, 닫기 `부모 연결 닫기`, 확정 `부모 연결 확인`(고르기 전 비활성), 칸 `부모 검색`, 후보 `부모 후보 {제목}`.
const String a11yParentLinkScreen = '부모 연결 화면';
const String a11yParentLinkClose = '부모 연결 닫기';
const String a11yParentLinkConfirm = '부모 연결 확인';
const String a11yParentSearch = '부모 검색';
String a11yParentCandidate(String title) =>
    '부모 후보 ${title.isEmpty ? emptyTitleText : title}';

/// [확인: 원본 화면 `22`] 부모 연결 화면의 머리 글·검색 안내 글·후보 묶음 머리 글.
const String parentLinkTitle = '부모 작업 연결';
const String parentSearchHint = '검색';
const String parentCandidatesHeader = '다른 상위 작업 연결';

// ── 첨부 (spec §5.8, 4B-3) ──

/// [확인: 원본 화면 `19`] ⋮ 의 「첨부」 줄 (「노트로 변환」과 「태그」 사이).
const String menuAttach = '첨부';

/// 첨부 접근성 이름 (계약 3장): 입력 막대 📎 `첨부 추가`, 칸 묶음 `첨부 목록`, 열 수 있는 줄 `첨부 {파일 이름}`, 올리는 중 줄 `첨부 {파일 이름} 올리는 중`.
const String a11yAttachAdd = '첨부 추가';

/// 노트 상세의 ⏰ 단추.
const String a11yNoteReminder = '알림';
const String a11yAttachList = '첨부 목록';
String a11yAttachItem(String fileName) => '첨부 $fileName';
String a11yAttachUploading(String fileName) => '첨부 $fileName 올리는 중';

/// [확인: 원본 화면 `23`] 첨부 카드의 두 줄 (원본 순서·글자). 사진 찍기·녹음·문서 스캔은 만들지 않는다 (ITEM-399·400·401, Q134).
/// 접근성 이름도 같은 글자다.
const String attachCardPhoto = '사진 선택';
const String attachCardFile = '파일';

/// [확인: 원본 화면 `28`] ⋮ 「첨부」 창의 제목. 두 줄은 위 카드와 같은 글자이고 「취소」는 [dialogCancel] 이다.
const String attachDialogTitle = '첨부';

/// [임시, Q129] 올리는 중 줄의 글자와 첨부 안내 (캡처 없음).
const String attachUploadingText = '올리는 중…';
const String attachOfflineNotice = '연결이 없어 첨부할 수 없습니다.';
const String attachFailedNotice = '첨부하지 못했습니다.';
const String attachReadFailedNotice = '파일을 읽지 못했습니다.';
const String attachOpenFailedNotice = '파일을 열 수 없습니다.';

/// [임시, Q130] 파일 크기 한도를 넘었을 때 (한도는 요금제의 크기 한도를 MB 로 바꾼 값이다).
String attachTooLargeNotice(int megabytes) =>
    '파일이 너무 큽니다. 최대 ${megabytes}MB 까지 첨부할 수 있습니다.';

/// 선택 모드의 일괄 동작에서 일부를 바꾸지 못했을 때 (6A 결A14, 2026-12-26 사람 결정의 문구).
String bulkFailedNotice(int count) => '$count개의 작업을 바꾸지 못했습니다.';

/// 반복 할 일의 체크 상자를 눌렀을 때 (5A 계약 3.2, 새로 정함). 반복 완료가 생기면(스프린트 6) 없어진다.
const String repeatCompleteBlockedNotice = '반복 할 일은 아직 완료할 수 없습니다.';

/// 빠른 추가의 날짜 단추 (5A 계약 4장).
const String a11yQuickAddDate = '날짜';
