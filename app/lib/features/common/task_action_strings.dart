/// 행 밀기·마우스 올림 단추, 상세 ⋮, 이동 창의 문구 (6A 계약 6장).
/// [확인: 원본 화면] = 캡처 그대로, (새로 정함) = 캡처·명세에 글이 없어 정한 것.
library;

// ── 밀기 단추의 글 (`6-01b`·`6-02b`) [확인: 원본 화면] ──
const String swipeComplete = '완료';
const String swipePin = '상단 고정';
const String swipeUnpin = '상단 고정 해제';
const String swipeMove = '이동';
const String swipeDelete = '삭제';
const String swipeDate = '날짜';

// ── 밀기·마우스 올림 단추의 접근성 이름 (6A 계약 6장) ──
String a11ySwipeComplete(String title) => '$title 바로 완료';
String a11ySwipePin(String title) => '$title 상단 고정';
String a11ySwipeUnpin(String title) => '$title 상단 고정 해제';
String a11ySwipeMove(String title) => '$title 이동';
String a11ySwipeDelete(String title) => '$title 바로 삭제';
String a11ySwipeDate(String title) => '$title 날짜';

// ── 상세 ⋮ (`6-17`) [확인: 원본 화면] ──
const String detailMenuAbandon = '계획 취소';
const String detailMenuDelete = '삭제';

// ── 이동 창 (`18`) ──
/// [확인: 원본 화면] 맨 아래 「+ 목록 추가」. 화면의 「+」 는 그림이고, 접근성 이름은 6A 계약 6장대로 「+」 를 넣는다.
const String moveAddList = '목록 추가';
const String a11yMoveAddList = '+ $moveAddList';
String a11yFolderCollapse(String name) => '$name 접기';
String a11yFolderExpand(String name) => '$name 펼치기';
