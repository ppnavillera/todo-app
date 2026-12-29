/// 휴지통·완료·계획 취소 화면과 선택 모드의 문구 (6B 계약 6장).
/// [확인: 원본 화면] = 캡처 그대로, [확인: 원본 문구] = spec 원본 문구, (새로 정함) = 캡처·명세에 글이 없어 정한 것.
library;

// ── 화면 제목·⋮ (`6-08`·`6-09a`·`6-11`·`6-13`) [확인: 원본 화면] ──
const String completedTitle = '완료';

/// 결B3. 화면 제목은 캡처가 없어 [추정].
const String abandonedTitle = '계획 취소';
const String trashTitle = '휴지통';
const String menuSelect = '선택';
const String menuFilter = '필터';
const String menuEmptyTrash = '휴지통 비우기';

// ── 빈 휴지통 (`6-18`) [확인: 원본 화면] ──
const String trashEmptyHeadline = '휴지통이 정돈되어 있어요';
const String trashEmptyBody = '아직 삭제된 작업이 없습니다';

// ── 선택 모드 (`6-10`·`6-12c`·`6-12d`, 6A 계약 6장 접근성 이름) ──
const String a11ySelectionArea = '선택 모드';
String selectedCountTitle(int count) => '$count 선택됨';
const String a11yEndSelection = '선택 끝내기';
const String selectAll = '모두 선택';
const String deselectAll = '모두 선택 취소';
const String a11ySelectionDate = '선택 날짜';
const String a11ySelectionMove = '선택 이동';
const String a11ySelectionDelete = '선택 삭제';
const String a11ySelectionMore = '선택 더보기';
String a11ySelectRow(String title) => '$title 선택';
String a11ySelectGroup(String group) => '$group 모두 선택';

/// 더보기 줄 (결B4, `6-12d`).
const String moreComplete = '완료';
const String moreReopen = '취소 완료';
const String moreCompletedAt = '완료 시각 수정';
const String morePriority = '중요도 설정';
const String moreTags = '태그';
const String moreRestore = '복원';
const String morePurge = '영원히 삭제';

// ── 휴지통 행 (6B 계약 6장) ──
String a11yRestoreRow(String title) => '$title 복원';
String a11yPurgeRow(String title) => '$title 영구 삭제';

/// 휴지통 노트의 아이콘 (6A 계약 6장에 이름이 없어 새로 정함). 누르면 노트 안내.
String a11yTrashNote(String title) => '$title 노트';
String a11ySectionHeader(String header, int count) => '$header $count개';

/// 계획 취소한 줄의 상자 (새로 정함).
String a11yUnabandon(String title) => '$title 계획 취소 해제';

// ── 편집 불가 안내 (spec §5.1) [확인: 원본 문구] ──
const String blockTrashTask = '휴지통의 작업은 편집할 수 없습니다.';
const String blockTrashNote = '휴지통의 노트는 편집할 수 없습니다.';
const String blockArchivedTask = '보관된 목록의 작업은 편집할 수 없습니다.';
const String blockArchivedNote = '보관된 목록의 메모는 편집할 수 없습니다.';

/// 결B13·W3: 보관 목록이라 복원하지 않고 휴지통에 남는 때 (새로 정함).
const String keptInTrashSuffix = ' 휴지통에 그대로 있습니다.';
String restoreBlockedNotice({required bool isNote}) =>
    '${isNote ? blockArchivedNote : blockArchivedTask}$keptInTrashSuffix';

// ── 복원 안내 (§5.11.8 4, `6-18`) ──
String restoredToList(String name) => '$name으로 복원되었습니다.';
const String restoredToOriginalLists = '원래 목록으로 복원되었습니다.';

// ── 확인 창 (`6-14`·`6-14a`·`26`) [확인: 원본 화면] ──
const String emptyTrashTitle = '휴지통 비우기';
const String emptyTrashBody = '그 내용은 영구히 삭제될 것이다. 휴지통을 비우시겠습니까?';
const String purgeTitle = '영구 삭제';

/// 결B2: 1개 할 일. 옛 `permanentDeleteTaskBody`(Q7)를 대신한다.
const String purgeTaskBody = '해당 할 일은 영원히 삭제됩니다. 정말 이 할 일을 삭제하시겠습니까?';

/// §5.11.8 [확인: 원본 문구, Q7]
const String purgeNoteBody = '이 노트는 영구히 지워질 것이다. 삭제하시겠습니까?';
String purgeManyBody(int count) => '$count개의 작업을 삭제하시겠습니까?';

/// §5.11.7 선택 삭제 50개 이상. 제목은 (새로 정함), 본문은 §5.11.7 의 개수 문구.
const String bulkDeleteTitle = '삭제 확인';
String bulkDeleteBody(int count) => '$count개의 작업을 삭제하시겠습니까?';

/// `26`
const String attachmentDeleteTitle = '삭제 확인';
const String attachmentDeleteBody = '정말 해당 파일을 삭제하시겠습니까?';
const String deleteButton = '삭제';
const String cancelButton = '취소';
const String okButton = '확인';

// ── 필터 창 (`6-09`) [확인: 원본 화면] ──
const String filterTitle = '선택 기준/조건';
const String a11yFilterClose = '필터 닫기';
const String a11yFilterApply = '필터 적용';
const String filterDateTab = '날짜';
const String filterListTab = '목록';
const String a11yDateTab = '기간 필터';
const String a11yListTab = '목록 필터';
const String filterAll = '전체';
const String filterThisMonth = '이번 달';
const String filterCustom = '사용자 설정';
String filterRangeText(DateTime from, DateTime to) =>
    '${from.month}월 ${from.day}일 - ${to.month}월 ${to.day}일';
String filterThisWeek(DateTime from, DateTime to) =>
    '이번 주 (${filterRangeText(from, to)})';
String filterLastWeek(DateTime from, DateTime to) =>
    '지난주 (${filterRangeText(from, to)})';

/// 「사용자 설정」에 기간을 고른 뒤 (새로 정함).
String filterCustomRange(DateTime from, DateTime to) =>
    '$filterCustom (${filterRangeText(from, to)})';
