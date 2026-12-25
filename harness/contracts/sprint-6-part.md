# 스프린트 6 선행 작업: 데이터 연결이 필요 없는 부분 (6A·6B)

**통과 판정이 아니다.** 평가자 검수를 받지 않았고 `features.json` 의 `passes` 는 바꾸지 않았다. 앱(라우터·메뉴·기존 화면·저장소·동기화·서버)에는 **하나도 연결하지 않았다.**

- 작성: 2026-12-25, 브랜치 `sprint-6-pre`
- 근거: `sprint-6A.md`·`sprint-6B.md`(승인 조건과 15장 결정이 본문보다 우선, A14·A15·B14·`purge_tasks` 는 추천안)
- 원본 비교: `harness/reference/` 캡처

## 1. 만든 것

| 묶음 | 내용 |
|---|---|
| 순수 규칙 (`app/lib/core/rules/`) | `undo/undo_queue.dart`·`delete_tree.dart`(삭제 대기·되돌리기·확정), `swipe/swipe_judge.dart`(밀기 거리), `selection/selection.dart`(선택 모드), `list_rules/completed_filter.dart`·`completed_groups.dart`(필터 기간·날짜 묶음), `list_rules/move_order.dart`(이동 창 순서), `trash/trash_list.dart`·`restore_plan.dart`(휴지통 정렬·복원 계획) |
| 6B 화면 | `features/trash/trash_screen.dart`·`trash_row.dart`(휴지통, 빈 상태, 복원 안내), `features/closed_lists/closed_list_screen.dart`(완료·계획 취소), `filter_sheet.dart`(필터 창), `bulk_edit_dialogs.dart`(태그 추가·중요도), `closed_strings.dart`, `features/common/confirm_dialogs.dart`(확인 창) |
| 6A 화면 | `features/common/undo_button.dart`(↶), `swipe_row.dart`(행 밀기·마우스 올림·길게 누르기), `move_sheet.dart`(이동 창), `task_action_strings.dart`, `features/task_list/task_selection_screen.dart`(선택 모드), `list_option_entries.dart`(화면 ⋮ 의 「선택」), `features/task_detail/detail_status_entries.dart`(상세 ⋮ 의 「계획 취소」·「삭제」) |
| 공통 위젯 | `features/common/selection_widgets.dart`, `overflow_menu.dart`, `screen_notices.dart`, `load_more_sentinel.dart` |
| 시험 | `app/test/core/rules/`, `app/test/features/` 의 같은 경로. 시험 이름에 명세 § |
| 정책 값 | `policies.dart` 끝에 더하기만: `listLeftSurfaces`, `deleteConfirmCountsSelectedOnly`, `swipeFullRatio`·`swipeFullBeyondPanel`·`swipeFullMaxRatio`·`swipeOpenPanelFraction`·`swipeFlingVelocity`, `fullRightSwipeCompletes`, `trashSwipeMinDistance`, `swipeDrawerEdgeWidth`, `longPressDragSlop`, `completedEmptyListFilterMeansAll`, `trashSortedByModifiedAt`, `restoreNoticeOpensList`, `restoreNoticeDuration`, `swipeHoverRepressGuard`·`swipeHoverRepressSlop` |

- 커밋: `ff6eba8..474cc1c` (24개)와 이 문서의 커밋. push·합치기는 하지 않았다.
- 그 뒤의 수정 커밋: 완료 목록 「이동」의 선택 유지, 필터 빈 결과 확정 주석(4장).
- 검토(`harness/reviews/review-6-pre.md`)의 중1~중7·낮1~낮11 과 「사람이 정할 것」 1~5 를 반영한 수정 커밋: `22e0193..` (6장).
- 재확인(`review-6-pre.md` 9장)의 재1~재3 을 고친 수정 커밋은 6.1, 재4~재8 은 6.2.
- 기준 커밋 `50e533f` 대비 **기존 파일 변경은 `policies.dart`(더하기만) 뿐**이다. 1·2단계에서 새로 만든 파일(`swipe_judge.dart`, `selection_widgets.dart`, `overflow_menu.dart`, `trash_row.dart` 와 그 시험)은 3단계에서 고쳤다.
- 새 패키지 없음. `docs/`·`features.json`·`progress.md` 는 바꾸지 않았다.

### 확인 결과 (`474cc1c`, 오케스트레이터가 직접 확인. 그 뒤 수정의 결과는 이 표 아래)

| 확인 | 결과 |
|---|---|
| `flutter analyze` | 0건 |
| `flutter test` (VM) | 3584 통과, 1 건너뜀 |
| `flutter test --platform chrome test/core` | 1682 통과 |
| `TZ=America/New_York flutter test test/core` | 1682 통과 |

- 위 수정 뒤 (generator 확인): `flutter analyze` 0건, `flutter test` 3586 통과·1 건너뜀, `flutter test --platform chrome test/core` 1682 통과, `TZ=America/New_York flutter test test/core` 1682 통과.
- 커밋 `dc6172f` 하나만 시험 1개가 실패하는 상태였고 `0f01feb` 에서 고쳐졌다. 이력은 다시 쓰지 않았다.
- 3단계에서 2단계 코드의 버그 2개를 고쳤다: 화면 왼쪽 가장자리에서 시작한 끌기를 거르지 못하던 것, 줄의 좌우 여백에서 시작한 밀기에 반응이 없던 것.
- **에뮬레이터·실기기 확인은 하지 않았다.** 화면 비교는 위젯 시험에서 뽑은 그림으로 했고 **한글 글꼴 없이** 견줬다(글자 모양·글자 폭은 비교하지 못했다).
- 「완료 시각 수정」의 날짜·시각 창과 「사용자 설정」의 기간 창은 주입한 가짜로 시험했고 기본 창은 시험하지 않았다.

## 2. 남은 차이

| 캡처 | 원본 | 우리 | 까닭 |
|---|---|---|---|
| `6-08`·`6-11`·`6-18` | 아래 탭바, 안내 카드가 탭바 위 | 탭바 없음, 카드는 화면 아래 24dp | 스프린트 7 |
| `6-18` | 휴지통 그림 | Material 휴지통 아이콘 | 원본 그림을 쓰지 않음 |
| `6-01b`·`6-02b`·`6-09`·`6-09a`·`6-12d`·`6-13`·`6-17`·`18` | 전용 아이콘 | Material 기본 아이콘 | 원본 아이콘을 쓰지 않음 |
| `6-03`·`6-04` | 전용 되돌리기 화살표 | 직접 그린 비슷한 화살표 | 같음 |
| `6-01` | 끝까지 미는 중 「완료」가 넓어지는 움직임 | 문턱을 넘는 순간 알약 하나로 바뀜 | 중간 애니메이션 없음 |
| `61` | 빠른 지정이 뜬 동안 날짜 알약이 줄을 덮음 | 끝까지 민 때만 덮음(단추를 눌러 연 때는 안 덮음) | 눌러 연 경우는 캡처 없음 |
| (캡처로 잴 수 없음) | 밀기 거리·속도 | 끝까지 = 행 폭 0.75(묶음 + 40 이상, 0.95 이하), 열림 = 묶음 폭 절반, 튕김 700px/s, 휴지통 최소 56, 왼쪽 가장자리 24 | [추정] |
| `6-12`·`6-12b` | 알약과 카드가 따로 밀림 | 카드 배경은 남고 그 위에서 내용과 알약이 움직임 | 구현 단순화 |
| `6-20` | 창 여백, 태그 창 아래 빈 공간 | 태그 창은 내용만큼만 높음, 여백 몇 dp 차이 | |
| `6-05` | 지난 날짜(「12월 9일」·「12월 10일」)가 빨강 | 회색 | 기존 목록 줄의 색을 물려받음. 선택 모드만의 문제가 아니라 기존 줄과 함께 고쳐야 함 |
| `6-09` | 필터 창 둥근 모서리·높이 | 화면 높이의 96% | |
| `6-08` | 「목, 오늘」만 보임 | 지난 날은 「수, 12월 23일」. 어제 표시·다른 해의 연도 없음 | 기존 머리글 함수를 씀 |
| `6-05` | 줄에 알림 시계 그림 | 없음 | `MenuTaskRow` 에 알림 값이 없음 |
| `6-06` | 선택 더보기 9줄 | 「완료」/「취소 완료」만 | 나머지는 E3·E4 |
| `6-17` | ⋮ 타일 4개(「공유」 포함) | 3개 | E4 |
| `18` | 목록 이모지, 접힌 폴더형 줄 「환영합니다 >」 | 이모지는 이름에 있을 때만, 기본 목록 그림 | |
| `09` | ⋮ 의 「뷰」·「배경」·「자세히 보기」·「옵션 보기」·「열 관리」·「공유」 | 없음 | 뒤 단계 |
| `25` | 첨부 메뉴 「작은 이미지」·「복사」·「다운로드」·「삭제」 | 확인 창(`26`)만 만듦. 메뉴는 없음 | 메뉴는 연결할 때, 「삭제」 말고는 맡은 항목 없음 |

## 3. 연결할 때 할 일

### 화면 잇기
1. `TrashScreen`, `ClosedListScreen(screen: completed|abandoned)` 를 라우터·메뉴에 잇는다. 메뉴의 「완료」·「휴지통」 줄과 비어 있지 않을 때만의 「계획 취소」 줄은 아직 없다.
2. 저장소 행을 `MenuTaskRow`·`MenuListRow`·`MenuGroupRow` 로 넘긴다. 휴지통은 `deletedAt`·`modifiedAt`·`parentId`, 완료는 `completedAtWall` 이 필요하다. `now`·`today` 는 앱 시간대의 벽시계 값이다.
3. `ClosedListController` 를 화면마다 하나씩 세션 수준에 둔다(필터·선택 유지). `onOpen`·`onOpenList`·`onOpenMenu` 를 잇는다.
4. `list_body.dart` 의 줄을 `SwipeRow` 로 감싼다. 같은 목록에 `SwipeRowGroup` 하나, 체크리스트 항목 줄은 `enabled: false`. `taskId` 에는 그 줄의 할 일 ID 를 넣고, 가장 바깥 위젯에 할 일 ID 로 key 를 준다(ID 가 바뀌면 상태를 닫고 누르고 있던 몸짓을 버리지만, key 가 있어야 열린 단추가 그 할 일을 따라간다).
5. `TaskSelectionScreen` 에는 `ListViewModel.sections` 와 「완료」 칸 줄(`ViewRow`, 날짜 글자 포함)을 넘긴다. 접힘 상태는 `list_body` 와 따로라 들어오면 모두 펼쳐진다. 넓은 화면의 배치는 연결하는 쪽이 정한다.
6. 화면 ⋮: `inbox_screen.dart` 의 `_ListOptionsButton` 을 `OverflowMenuButton(entries: listOptionEntries(...))` 로 바꾼다.
7. 상세 ⋮: 「상단 고정」 뒤에 `detailStatusEntries` 를 넣고 임시 삭제 단추(행·상세)를 없앤다. 저장 → 닫기 → 삭제 대기의 순서(D20)와 빈 새 할 일 처리(A105)는 연결할 때 만든다.
8. 이동 창: `move_dialog.dart` 를 부르는 곳을 `showMoveSheet` 로 바꾸고 `onAddList` 에 목록 만들기를 넣는다. 순서를 보는 옛 시험은 메뉴 순서에 맞춘다.
9. `ClosedListScreen.onMove` 는 일반 목록 선택 화면처럼 `Future<bool>` 다. `showMoveSheet` 를 열어 **옮겼으면 true, 닫기만 했으면 false** 를 돌려준다(true 일 때만 선택 모드가 끝난다). `onMove` 를 넘기지 않으면 아무 일도 없고 선택이 남는다.
    - 이동 창(일반·완료)과 빠른 지정은 ID 를 **창을 열 때** 받는다. 받는 쪽은 저장 직전에 지금 행으로 다시 거른다(그사이 지워지거나 다시 열린 것 제외, 6A D9·D10).

### ↶ 와 삭제 대기
10. `UndoQueue` 를 화면 State 밖(세션)에 하나 두고 `SystemClock`·`SystemScheduler` 를 넣는다. `inbox_screen.dart` 의 완료 안내 `Timer` 를 `applied` 로 바꾼다.
11. `UndoButtonLayer` 를 화면 전체 크기의 `Stack` 에 두고(내용만큼 작은 `Stack` 이면 위로 올라간다) 좁은 화면은 `bottomLift` 를 준다. `complete_notice.dart` 를 대신한다. 휴지통·완료 화면에도 ↶ 가 없으므로 얹는다.
12. `confirm` 에서: 확정 순간의 `kept` 재판정(D7), 로컬 휴지통 반영 + R4 대기열, `detach` 행의 `parent_id` 비우기, 웹 동기 기록(D21). `batch.expectedVersions` 는 **보내기 직전에** 읽는다(확정 중에도 `bumpExpectedVersion` 이 올린다).
    - 삭제를 넣을 때: `deleteTreeOf` 에 `kept` 와 `trashed`(이미 휴지통인 행 ID)를 넘기고, `PendingDelete` 의 `rootIds` 에 고른 행을 넣는다. `UndoQueue.delete` 가 false 면 이미 대기 중이거나 대기열을 치운 뒤라 받지 않은 것이다.
    - **삭제할 것을 고를 때 `UndoQueue.hiddenIds` 를 늘 뺀다**(`rootIds`·`rowIds` 를 만들기 전). 대기 중인 것과 아닌 것이 섞인 묶음은 대기열이 받고, ↶ 는 그 묶음만 되돌려 앞에 대기하던 것은 지워진다(결A2). 화면은 대기 중인 줄을 숨기지만, 남아 있는 선택 ID 로 부르면 이 경우가 생긴다.
    - **서버에 없는 `kept` 할 일의 삭제는 대기열에 넣기 전에 영구 삭제 확인 창**을 띄운다(6A A21). 빠뜨리면 서버에 없는 글이 ↶ 만 남기고 없어진다.
13. `hiddenIds` 를 목록·메뉴 개수·완료 칸·부모 후보에서 뺀다(일반·전체 목록은 `hidePendingDeleteInLists`).
14. 화면이 안 보이게 되면 `listLeft()`, **목록이 다시 보일 때만** `listShown()`. 잇달아 온 `listLeft()` 는 대기열이 무시하지만, `listShown()` 을 빠뜨리면 다음 이탈에서 확정하지 않는다(묶음은 자기 시간에 확정된다).
15. 로그아웃·계정 전환: `signOut` 전에 `await confirmAll()`(실패하면 오류로 끝남), 이어서 보내기 1회. 보내기 시간 상한 상수(D5)는 아직 없다. `confirmAll()` 은 기다리는 사이의 새 삭제까지 확정하지만 끝난 뒤의 것은 모르므로, 그 뒤에는 삭제를 받지 않는다. `ClosedListController`(필터·선택)는 로그아웃·계정 전환 때 버려 다음 계정으로 넘어가지 않게 한다.
    - 완료 화면이 떠 있지 않을 때의 변화는, 다시 열었다가 완료해 완료 시각이 달라진 것만 화면이 알아챈다. 같은 시각으로 돌아온 것(되돌리기)까지 빼려면 데이터가 바뀔 때 `ClosedListController.reconcile(지금 줄)` 을 부른다.
    - `ClosedListScreen.completedAtUtc`(할 일 ID → 저장된 `completed_at`)를 넘긴다. 넘기지 않으면 벽시계로 견주므로, 설정에서 앱 시간대를 바꾸고 완료 화면을 다시 열면 고른 것이 모두 빠진다. `reconcile` 을 밖에서 부를 때도 같은 `completedAtUtc` 를 넣는다(다르면 다시 열 때 빠진다).
16. 강제 종료·탭 닫기에서는 대기열에 아무것도 부르지 않는다. 내 쓰기가 성공하면 `bumpExpectedVersion` 도 부른다(지금 `_bumpLaterTrash` 는 대기열만 고친다).

### 동작과 저장 경로
17. `SwipeRow.onAction`: `complete` 는 바로 저장하되 목록은 `swipeRedrawDelay`(420ms) 동안 다시 그리지 않는다(`holdCompleting` 방식). `date` 는 빠른 지정 팝업이 닫힐 때 끝나는 Future. `move` 는 `showMoveSheet`, `pin` 은 고정과 토스트, `delete` 는 대기열. `onVibrate` 에 진동을 넣는다.
18. 선택 화면: `onToggleStatus` 는 실제 `completed_at` 을 읽어 `planStatusToggle` 에 넣는다.
19. `TrashScreen.tasks` 에는 **휴지통이 아닌 할 일도** 넘긴다(복원 계획이 살아 있는 중간 할 일을 거쳐 내려간다). `onRestore(RestorePlan)`: R5 와 D14~D16. `onPurge(ids)`: 그 순간의 version 을 담고 D1~D4·서버2. `onReopen`: R1(`open`)과 §5.11.5 한도. `onSetCompletedAt`: 앱 시간대 벽시계 → UTC, 할 일마다. `onSetPriority`·`onAddTags`(더할 이름만): 할 일마다 계산(D17·D18). `onDelete`: 삭제 대기열.
20. 3C 확인 창(`permanent_delete_dialog.dart`, `permanentDeleteTaskBody`)을 결B2 글과 「삭제」 단추로 바꾸거나 `confirmPurge` 로 바꾼다(회귀 F17·K16·K17 갱신).
21. 첨부: 길게 누르기·오른쪽 클릭 메뉴 → `confirmAttachmentDelete` → `deleted_at`(D11).

### 연결한 뒤 기기에서 볼 것
22. 길게 누르기와 기존 끌어 순서 바꾸기의 제스처가 겹친다. `judgeLongPress` 로 나누는 연결이 필요하다(A29). `SwipeRow` 만 따로 시험했다.
23. 화면 왼쪽 가장자리 끌기가 실제 서랍·뒤로가기로 가는지(A4), 밀기 감각, 진동.

## 4. 새로 정한 것 (사람 확인 필요)

### 먼저 볼 것
1. (**확정** 2026-12-25) 필터에서 목록·폴더를 골랐는데 남는 목록이 없으면(빈 폴더, 지워진 목록) 결과가 비어 있다. 아무것도 안 고르면 모든 목록이다. 지키는 시험: `completed_filter_test.dart` 의 「찾을 수 없는 목록은 건너뛴다. 고른 것이 하나도 안 남으면 비어 있다」.
2. 밀기를 튕기면 단추를 열거나 닫기만 하고 「완료」·「날짜」를 바로 실행하지 않는다. 바로 실행은 거리로만. 반대로 튕기면 닫는다.
3. 삭제 확정(저장)이 끝날 때까지 행은 숨긴 채이고, 저장이 실패하면 다시 보인다.
4. 「모두 선택」은 지금 읽어 온 줄만 고른다(접은 묶음 제외). 「휴지통 비우기」는 안 읽은 것까지 전부다.

### 선택 모드
- 일반 목록 더보기: 고른 것이 모두 닫힌 것이면 「취소 완료」, 섞였으면 「완료」(실행은 각각 뒤집기).
- 0개면 「날짜」·「이동」·「삭제」도 흐리다. 더보기 단추는 열리고, 일반·완료 목록은 안의 줄이 흐리다.
- **결B7 이 바뀌었다 (사람 결정 2026-12-25).** 휴지통은 0개를 골라도 「복원」·「영원히 삭제」가 진한 글자이고(`6-12d`), 눌러도 아무 일이 없다[추정] (메뉴도 그대로 있다). 정책 값 `trashEmptySelectionMoreLooksEnabled`. 6B 계약의 A65 「흐리고」는 이 결정으로 읽는다.
- 일반 목록: 빠른 지정·이동 창을 닫기만 하면 선택이 남고, 실행하면 끝난다. 완료 목록의 「이동」도 같다.
- 「계획 취소」 화면에는 선택 모드가 없다.
- 50개 판정은 고른 할 일 수(자손 제외)다. 확인 창의 제목은 「삭제 확인」, 단추는 「취소」·「확인」.
- 선택 모드의 완료 칸 머리는 「완료」다. 기존 칸은 「완료됨」이다(명세 전/후 승인 전이라 그대로).

### 밀기·이동 창
- 열린 줄은 한 번에 하나이고, 열린 줄을 누르면 닫기만 한다.
- 마우스 올림 단추는 줄 오른쪽의 아이콘 5개다.
- 「상단 고정 해제」 알약은 폭 112dp(캡처 없음).
- 「+ 목록 추가」의 접근성 이름은 계약 6장대로 「+ 목록 추가」. 만든 목록으로 바로 옮긴다 [추정].
- 검색 중에는 접은 폴더도 펼치고, 옮길 목록이 없는 폴더는 이동 창에 없다.

- **마우스 올림 단추의 두 번 누르기** [추정]: 누른 뒤 500ms(`swipeHoverRepressGuard`) 동안, 앞에 누른 자리에서 8(`swipeHoverRepressSlop`) 안에서는 **다른 할 일**의 마우스 올림 단추를 받지 않는다. 「삭제」만이 아니라 다섯 단추 모두다. 받지 않은 누름도 시간을 다시 잰다. 마우스를 옮겨 누르거나, 같은 할 일을 누르거나, 키보드·보조 기술로 누르면 막지 않는다. 안내 문구는 없다.
- 앞 동작이 끝나기 전에 끝까지 민 줄은 아무것도 실행하지 않고 닫는다.
- 완료 목록의 선택은 화면이 떠 있는 동안에는 줄이 있으면 완료 시각이 바뀌어도 남는다. 화면을 다시 열 때만 시각이 달라진 것을 뺀다.

### 휴지통·완료·계획 취소
- 복원 안내는 목록이 하나일 때만 `>` 가 있고 누를 수 있으며 3000ms 뒤 사라진다. 「회사으로 복원되었습니다.」는 계약 A58 문장 그대로다.
- 휴지통의 노트는 노트 아이콘을 누르면 노트 안내가 뜬다. 아이콘의 접근성 이름은 `{제목} 노트` (계약 6장에 없어 새로 정함).
- 휴지통이 비면 ⋮ 「선택」·「휴지통 비우기」가, 완료가 비면 「선택」이 흐리다.
- 「계획 취소」 화면: 제목은 [추정], 완료와 같은 날짜 묶음, 줄은 ✕ 상자이고 접근성 이름은 `{제목} 계획 취소 해제`.
- 「사용자 설정」은 Material 기간 창을 쓰고 `사용자 설정 (m월 d일 - m월 d일)` 로 보인다. 시작과 끝이 거꾸로면 바꿔 읽는다.
- 폴더 안 목록 하나를 빼면 나머지를 하나씩 고른 것으로 바뀐다. 필터의 목록 순서는 기본함, 그다음 정렬 값 순이다.
- 완료 시각이 없는 줄은 「날짜 없음」으로 맨 뒤이고, 기간 필터가 있으면 뺀다. 날짜 머리 개수는 한도에 잘려도 그 날 전체다.
- 「완료 시각 수정」은 날짜 창 뒤 시각 창이다. 미래 날짜는 못 고르지만 오늘의 뒤 시각은 막지 않는다.

### 검토 뒤에 정한 것 (2026-12-25)
- 3초가 지났는데 아직 보이는 ↶ 를 누르면 되돌린다 (사람 결정, §5.11.7). 다시 보일 때(`listShown`)는 지난 것을 확정하고 ↶ 를 없앤다.
- 50개 넘는 날의 머리 원은 읽은 것만 고르고 다 고른 모양이 되지 않는다. 다시 누르면 읽은 것을 뺀다 (사람 결정).
- 필터 창은 지워졌거나 보관한 목록, 없어진 폴더를 초안에서 뺀다. ✓ 를 누르면 풀린다. 새 문구는 없다 (사람 결정).
- 고른 행이 모두 이미 삭제 대기·확정 중이면 다시 넣지 않는다. 밀기·마우스 올림 단추는 앞의 동작이 끝날 때까지 다시 부르지 않는다.
- 삭제 묶음에서 이미 휴지통인 행은 빼고 그 아래 살아 있는 것은 담는다.
- 복원 계획은 살아 있는 중간 할 일 아래의 휴지통 손자까지 본다 (서버 R5 와 같게). 서버 함수는 바꾸지 않았다.
- 확인 창: 높이를 캡처(약 173dp)에 맞추고 영구 삭제의 「삭제」는 `#F2262E`. 휴지통 선택의 ⋮ 는 `#838383`.

## 5. 만들지 않은 것

### 6A
- 줄 모양: A93(완료한 줄)·A94(하위 개수 숫자 없애기)는 선택 모드의 줄에만 반영했다. 일반 줄과 완료 칸, A95(체크리스트 줄과 진행률 원)는 `task_row.dart`·`completed_card.dart` 를 고쳐야 한다.
- 삭제 대기의 저장 경로(D3·D6~D8·D21), 로그아웃 확정의 연결, 일괄 저장과 실패 개수 안내(결A14), `AppliedChange` 되돌리기(D11·D12), 상세에서 지우기의 순서(D20).
- 반복 완료·되돌리기, 반복 체크리스트, 반복 삭제의 저장 경로, 오늘 완료 칸(ITEM-218)·Q87, 알림의 「완료」.
- Q212 ①②, 서버1·서버2 마이그레이션과 SQL 시험.

### 6B
- 저장·동기화 전부: D1~D5, D9~D11, D14~D18, 결B14, 보내기 직전의 보관 목록 재판정(D6 뒷부분).
- 메뉴의 「완료」·「계획 취소」·「휴지통」 줄, 빈 목록 숫자 없애기, 폴더 뒤 간격.
- 첨부 삭제 동작과 길게 누르기 메뉴(확인 창만 있다).
- 일반·보관 목록 화면의 체크 차단 안내(A56·A57), 완료 취소의 한도 안내(A75).
- 서버2 SQL 시험(A142).

## 6. 검토 반영 (2026-12-25)

통과 판정이 아니다. `review-6-pre.md` 는 고치지 않았다.

| 지적 | 처리 | 커밋 |
|---|---|---|
| 중1 | 이미 대기·확정 중인 것은 대기열이 받지 않음, 밀기 단추는 동작이 끝날 때까지 다시 부르지 않음 | `22e0193` |
| 중2 | 거른 선택을 컨트롤러에 되씀 | `87b3c2a` |
| 중3 | 창·메뉴가 닫힌 뒤 다시 거름 | `19f965e` |
| 중4 | 필터 창 초안에서 없는 ID 를 뺌 | `f5996c7` |
| 중5 | `SwipeRow.taskId` 필수, 바뀌면 닫음 | `426dde9` |
| 중6 | 시험 추가. 살아남았던 틀린 코드 14개가 모두 잡힘 | `a139722`, `88b7ffd` |
| 중7 | 복원 계획이 살아 있는 중간을 거쳐 내려감 (서버 변경 없음) | `25f322e` |
| 낮1~낮6 | 삭제 대기열 | `000a1df` |
| 낮7 | 머리 원 | `2df1bcc` |
| 낮8 | 노트 아이콘의 접근성 이름 | `ba4d5eb` |
| 낮9 | 휴지통인 행을 삭제 묶음에서 뺌 | `014bfb9` |
| 낮10 | 「+ 목록 추가」 | `299392e` |
| 낮11 | 3장에 더함 | 이 문서 |
| 사람 결정 1, ⋮ 색, 창 높이, 「삭제」 빨강 | 4장 | `c93a1a3`, `088b0a8` |

사람 결정 때문에 기대값을 바꾼 있던 시험:
- `undo_queue_test.dart` 「시간이 지났으면 ↶ 를 눌러도 되돌리지 않고 확정한다」 → 보이는 ↶ 는 되돌린다.
- `trash_screen_test.dart` A65 이름의 「흐리고」를 뺌.
- `confirm_dialogs_test.dart` 「삭제」의 색: 테마 오류색 → `#F2262E`.
- `move_sheet_test.dart` 접근성 이름 「목록 추가」 → 「+ 목록 추가」.

마지막 확인 (`88b7ffd`, generator): `flutter analyze` 0건, `flutter test` 3637 통과·1 건너뜀, `flutter test --platform chrome test/core` 1700 통과, `TZ=America/New_York flutter test test/core` 1700 통과.

연결해야만 끝나는 것 (앱에 연결하지 않아 지금 못 고침): 이동 창·빠른 지정이 저장 직전에 다시 거르기(창은 받는 쪽이 연다), `kept` 삭제 전의 확인 창, 로그아웃 때 컨트롤러 버리기 — 모두 3장.


### 6.1 재확인의 새 지적 (2026-12-25)

통과 판정이 아니다. `review-6-pre.md` 9장의 재1~재3 만 고쳤다. 재4~재8 은 6.2. 고친 곳은 다시 검토받지 않았다.

| 지적 | 처리 | 커밋 |
|---|---|---|
| 재1 | 마우스 올림 단추를 누른 직후, 같은 자리에서 다른 할 일의 단추를 받지 않음 | `6baab5d` |
| 재2 | 동작을 받지 않는 끝까지 밀기는 줄을 닫음 | `a9a4f62` |
| 재3 | 화면이 떠 있는 동안은 줄이 있는지만 봄. 다시 열 때만 완료 시각을 견줌 (`completedAtUtc`, 3장 15번) | `ee3ceb0` |

있던 시험의 기대값은 바꾸지 않았다.

확인 (`ee3ceb0`): `flutter analyze` 0건, `flutter test` 3645 통과·1 건너뜀, `flutter test --platform chrome test/core` 1700 통과, `TZ=America/New_York flutter test test/core` 1700 통과.

### 6.2 재확인의 남은 지적 (2026-12-26)

통과 판정이 아니다. 고친 곳은 다시 검토받지 않았다.

| 지적 | 처리 | 커밋 |
|---|---|---|
| 재4 | `SwipeRow` 안을 할 일 ID 로 key 를 준 `KeyedSubtree` 로 감싸, 누른 채 할 일이 바뀌면 그 몸짓을 버림 | `d90c483` |
| 재5 | 치운 대기열의 `delete` 는 false | `6f50961` |
| 재6 | 대기열에 없는 묶음은 다시 확정하지 않음 | `7256d2e` |
| 재7 | **코드는 그대로.** ↶ 가 앞 묶음까지 되살리게 하려면 결A2(↶ 는 가장 최근 동작만)를 바꿔야 한다. 섞인 묶음을 통째로 거절해도 앞 묶음은 지워지고 새로 고른 것의 삭제만 말없이 빠진다. 부르는 쪽이 `hiddenIds` 를 빼는 것을 3장 12번에 적음 | 이 문서 |
| 재8 | 시험 추가. 검토의 틀린 코드 6개를 복사본에 넣어 모두 잡힘 (누른 채 바뀐 줄의 것은 `KeyedSubtree` 의 key 를 고정한 모양으로) | `43188f5` |

있던 시험의 기대값은 바꾸지 않았다.

