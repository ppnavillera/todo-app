# 6A-1 앱 연결 (브랜치 `sprint-6a-wire`)

계약 `harness/contracts/sprint-6A.md`. 판정이 아니라 만든 사람의 기록이다.

## 1단계: 반복 규칙과 저장 경로 (2026-12-29)

화면은 바꾸지 않았다. `↶` 단추, 로그아웃·세션 끝 연결, 숨기기, 밀기, 선택 모드는 다음 단계다. 반복 할 일의 완료·포기 막음은 그대로다. 서버는 바꾸지 않았다(초안 `sprint-6a-sql-draft.md`).

### 만든 것

- 반복 완료 규칙: 밀린 `COUNT` 2 이상은 오늘 이후 첫 발생일, 마지막 회차는 반복 하위와 그 아래를 남기고 끝난 하위를 덮지 않음, 하위 사본에 규칙 없음.
- 삭제를 준비(`planDelete`, 쓰지 않음)와 확정(`confirmDelete`)으로 나눔. `discardDelete`(↶), `confirmHeldDeletes`(세션 끝), `replayDeletes`(웹 다음 실행), `deleteWithoutUndo`(안내 끔).
- 1T 임시 삭제 단추가 부르는 `deleteTask` 는 「준비 + 확정」이다. **지금 화면의 삭제도 바뀐다**: 자손이 함께 감춰지고 R4 에 실린다.
- 대기 중인 삭제는 엔진이 쥐고 내 쓰기가 올린 version 만 이어 받는다. `UndoQueue.bumpExpectedVersion` 은 쓰지 않는다(화면은 `DeletePlan` 을 `PendingDelete.payload` 에 담으면 된다).
- R4 충돌: 충돌한 고른 뿌리의 트리만 빼고 한 번 다시 보냄. 영구 삭제된 것은 빼고 보냄. 두 번째 충돌은 남은 것 모두 되돌림.
- 태그·중요도·목록도 쌓인 수정 전체로 판정(Q211, ⚠19).
- 웹의 삭제 확정 동기 기록 `todo.delete.v1|사용자|페이지|번호`. **앱 시작에는 아직 잇지 않았다**(`deleteStorage` 를 넘기는 곳이 없다).

### 고친 파일과 함수 (`app/lib/`)

다른 작업(5C)과 겹칠 수 있는 것은 `data/sync/sync_engine*.dart` 뿐이다. `sync_session.dart` 와 앱 시작은 건드리지 않았다.

| 파일 | 함수 |
|---|---|
| `data/sync/sync_engine.dart` | 생성자(`deleteStorage`), 필드 `_heldDeletes`·`_deleteJournal`, `deleteTask`, `_send`(휴지통 갈래), `_settleTextChain`, `_applyRow`(복원을 받으면 지운 표시 풂), `_applyRpcResult`(함께 닫은 하위) |
| `data/sync/sync_engine_delete.dart` (새) | `DeletePlan`, `planDelete`·`discardDelete`·`confirmDelete`·`confirmHeldDeletes`·`replayDeletes`·`deleteWithoutUndo`·`_sendTrash`·`_dropPurged`·`_handleTrashConflict`·`_withoutTrashIds` |
| `data/sync/sync_engine_detail.dart` | `_sendContentClear` |
| `data/sync/sync_engine_store.dart` | `_bumpLaterTrash`, `_bumpAfterTagRpc` |
| `data/sync/sync_engine_reject.dart` | `_dropWritesFor`(휴지통 갈래) |
| `data/sync/conflict.dart` | `chainValueFields`, `judgeTextChain` |
| `data/sync/delete_journal.dart` (새) | `DeleteJournal` |
| `core/rules/recurrence/complete.dart` | `completeRepeating`, `_nextForCompletion`, `_repeatingSubtrees` |

시험 도구: `test/support/fake_remote.dart`(휴지통 보내기가 자손까지, `onTrash`, `loseTrashResponse`), `sync_harness.dart`(`deleteStorage`).

### 시험

고치기 전 실패 (로그는 `harness/checks/artifacts/`, git 에 없음)

| 로그 | 실패한 것 |
|---|---|
| `6a-repeat-before.log` | 밀린 `COUNT` 3건, 마지막 회차 하위 2건, 하위 사본의 규칙 1건 |
| `6a-delete-before.log` | 태그·중요도·목록 6건 |
| `6a-delete-before2.log` | 자손 R4, Q221, 서버에 없는 손자 |
| `content_clear_test.dart` (로그 없음) | A120 의 답 잃은 비우기 뒤 삭제가 취소됨. main 에서도 그런지는 확인하지 않음 |

새 저장 경로의 「뺀 실행」(V1): 그 부분만 뺀 뒤 해당 시험이 실패하는 것을 봤다. `6a-mut-<이름>.log`.

| 이름 | 뺀 것 | 실패 |
|---|---|---|
| `m6-version` | 대기 중 삭제의 version 올리기 (⚠6) | ⚠6 2건, A51 2건 |
| `m7-set-on-plan` | 지운 표시를 준비 때 켬 (⚠7) | ↶ 뒤 친 글 보관 |
| `m7-no-release` | 복원을 받고 표시 풀기 | Q221 |
| `m8-reread` | 확정 때 version 새로 읽기 (⚠8) | 남의 본문 |
| `m13-prefix` | 기록의 열쇠 앞머리 (⚠13) | A16 |
| `m16-whole` | 트리만 빼기 (⚠16) | A22·A99·A100 |

마지막 결과: `flutter analyze lib test` 0, `test/data` 통과, `test/core`·`test/architecture` 통과, `test/features/task_list`·`task_detail`·`test/app` 통과. 두 기기 삭제·↶ 무작위(`two_device_delete_fuzz_test.dart`) 2000 씨앗 통과. 전체 시험은 돌리지 않았다. 남은 실패 없음.

48칸 표(`queued_conflict_test.dart`)의 6칸 기대값을 「둘째 값이 덮음」에서 「서버 값」으로 바꿨다(결B14).

### 가정

- 고른 것 가운데 부모·자식이 함께 있으면 맨 위의 것이 뿌리다.
- 이 기기가 아직 당겨오지 않은 자손은 서버가 함께 휴지통에 넣는다(D3 의 한계).
- Q222 「지우고 한 번 알림」은 지울 때 내 **제목·본문** 수정이 더 새 서버 행을 가리고 있던 경우로 좁혔다. 그때 남이 바꾼 칸이 화면에 보이던 다른 칸이어도 알린다.
- 목록 이동이 충돌에서 지면 함께 바꾼 `parent_id` 도 뺀다.
- 저장 전 글의 'draft' 줄은 삭제를 확정해도 지우지 않는다(복원하면 칸에 돌아온다). 스스로 로그아웃하면 지금처럼 지워진다.
- `deleteWithoutUndo` 는 version 없이 영구 삭제한다. 부르는 화면이 없다.

### 시험하지 않은 것

- Chrome(`--platform chrome`). `test/core/rules/recurrence` 의 새 시험과 `queued_conflict_web_test.dart` 포함.
- 실제 서버, 웹·기기, 실제 `localStorage` 의 탭 닫기.
- 메모리 DB 모드의 새 삭제 경로.
- 동기 기록의 다시 넣기를 앱 시작에서 부르는 것(연결 전).
- A23 의 「거절」은 `VALIDATION` 하나만.

### 다음 단계에 남긴 것

- 화면: `UndoQueue` 를 세션에 두고 `planDelete` → `PendingDelete(rowIds: plan.rowIds, rootIds: plan.selectedIds, payload: plan)`, 확정에 `confirmDelete`, ↶ 에 `discardDelete`. 목록·개수·완료 칸·부모 후보·일정 목록에서 `hiddenIds` 빼기.
- `SyncSession`/로그아웃/세션 만료: 치던 글 저장 뒤 `confirmHeldDeletes` 와 보내기 1회(⚠12). 앱 시작: `deleteStorage` 와 `replayDeletes`, 탭 숨김에서 최근 묶음 확정(D4).
- 상세 ⋮ 「삭제」(D20, ⚠10·⚠11): `_save`·`_flushItems`·`_sendAdd` 가 성공 여부를 돌려주고, 실패하면 닫지도 지우지도 않는다(`decisions-6.md` 20). **저장 실패한 글을 막는 시험은 화면이 있어야 해서 아직 없다.**
- 상태 바꾸기(포기, 일괄, D11), 일괄 작업의 실패 개수 안내, 반복이 섞인 일괄 완료.
- Q215(체크 항목은 치던 글이 이김)·Q220(글 모드에 남은 항목 안내·보관): `decisions-6.md` 바 에서 6A-1 로 정해졌고 이 단계에서 하지 않았다.
- 서버1 인덱스·서버2 마이그레이션 (승인 뒤).
- **6A-2 의 조건 (⚠1)**: `_bumpLaterRpcs` 는 뒤에 선 RPC 의 `p_expected_version` 을 날짜를 견주지 않고 올린다. `p_repeat_result` 를 싣는 R1 을 만들기 전에, 계산한 바탕 version 을 `extra` 에 적고 「적은 값 + 내가 올린 수」일 때만 올리게 해야 한다. 새 상태 RPC 는 `_seenStatusKey` 도 싣는다.

### 물을 것

1. `plan-6-check.md` 의 실패 시험 4 는 반복 기준 `"0"`(마감 기준)으로 「열흘 밀린 `COUNT=3` 을 완료하면 오늘」을 기대한다. 계약 3장의 §5.9.4 문장은 「횟수가 하나 줄어 셈해져 다음 발생일이 없어질 때」만이고 기준 `"0"` 은 줄지 않는다(Q48). **추천: 계약대로.** 기준 `"0"` 은 지금처럼 다음 회차(지난 날짜)로 간다. 프리셋(`"2"`)과 빈 기준은 오늘로 간다. 다르게 원하면 `_nextForCompletion` 한 곳이다.
2. Q222 안내를 위 가정처럼 좁힌 것. **추천: 그대로.**

## 1단계 검토 뒤 고침 (2026-12-29)

Opus 검토의 지적을 고쳤다. 위 절과 다르면 이 절이 맞다.

### 고친 것

1. 서버 행이 안 보이는 세션에서 `NOT_FOUND`·빈 읽기를 영구 삭제로 보던 것. 세션 확인과 삭제 기록이 모두 있을 때만 빼고, 아니면 항목을 두고 다시 보낸다.
2. 확정 때 준비에 없던 자손(남이 만들거나 옮겨 온 것)이 있으면 그 뿌리는 지우지 않고 「다른 기기에서 바뀜」. 충돌한 것을 남이 다른 것 밑으로 옮겼으면 그 위의 뿌리도 뺀다.
3. R4 의 답을 잃었거나 이미 휴지통인 것을 뺄 때도 못 본 글 안내(Q222).
4. 늦게 온 내 답이 지울 때의 version 과 같으면 가림 표시를 지운다(기기 하나에서 뜨던 안내).
5. `discardDelete` 가 동기 기록도 지우고, 확정이 시작됐거나 끝났으면 false.
6. 대기 중인 삭제의 version 을 저장 전 글 표의 `delete-plan:` 줄에도 둔다(다른 엔진의 저장이 올려 줌). 새 엔진의 동기 기록이 앞 줄을 덮지 않는다. `replayDeletes` 는 `start()` 보다 먼저 불러야 한다(함수 주석).
7. 안내는 한 번, 취소되면 떼어 낸 남은 하위의 부모 연결을 되돌림, 함께 지우던 새 하위의 넣기가 거절되면 안내.

검토에 없던 것 하나: 전환의 답을 잃은 사이 남이 본문을 비우고 제목을 바꾸면, 다시 받은 행을 내 것으로 보아 남의 제목째 지웠다. 전환을 누를 때의 값(`from_task`)과 견주게 했다(`_isOwnRpcVersion`, `_sendContentClear`).

### 더 고친 파일

`data/sync/sync_engine_delete.dart`(`_planDelete`, `_confirmPlan`, `_handleTrashConflict`, `_dropPurged`, `_confirmPurged`, `_reattach`, `_raisePlan`, `discardDelete`), `sync_engine_store.dart`(`_bumpLaterTrash`, `_bumpAfterTagRpc`, `_isOwnRpcVersion`), `sync_engine_detail.dart`(전환의 `from_task`, `_unchangedSince`, `_sendContentClear`), `sync_engine_reject.dart`(`_rejectedNewTask`), `sync_engine.dart`(`deleteTask`, `_handleRpcConflict`), `delete_journal.dart`(`write`), **`app/draft_rows.dart`(`load` 가 `add:`·`quick:` 줄만 다룸. 앱 시작과 겹칠 수 있다)**.

### 시험

- 새 `delete_guard_test.dart`. 고치기 전 코드(`fefaea8` 의 `app/lib`)에서 16개 실패를 봤다(`6a-guard-before.log`, `discardDelete` 의 반환값 줄은 빼고 돌림).
- A101 시험은 삭제 기록을 남기게 고쳤다. 기준 `"1"` 의 밀린 `COUNT` 시험을 더했다.
- 지적된 갈래는 그 부분만 빼면 실패하는 것을 봤다(`6a-mut2-<이름>.log`). 예외 하나: `_sendContentClear` 의 `attempts > 0` 은 첫 보내기의 응답으로는 뒤 삭제에 닿는 차이를 만들 수 없어 빼도 통과한다. 방어로 남겼다.
- 두 기기·한 기기 무작위에 늦은 응답·완료·남의 삭제를 더함. 2000 씨앗 통과.
- 마지막 코드에서 `flutter analyze lib test` 0, `test/data`·`test/core`·`test/architecture`, `test/features/task_list`·`task_detail`, `test/app` 통과. 전체 시험·Chrome 은 돌리지 않았다.

### 남는 한계 (고치지 않음)

- 중요도처럼 가짓수가 적은 값은 남의 값이 우연히 내 중간 값과 같으면 덮는다.
- 이 기기가 당겨오지 않은 자손(보내기 직전까지)은 서버가 함께 휴지통에 넣는다.
- 대기 중에 내가 만들어 이미 보낸 하위는 남의 것으로 보여 그 뿌리를 지우지 않는다(고치지 않음). 화면 단계에서 삭제를 준비할 때 그 할 일의 상세·하위 추가 창을 닫는다.
- 주인 없는 `delete-plan:` 줄은 다음 시작의 `replayDeletes` 가 치운다(웹 로그아웃은 저장 전 글을 지우지 않는다). 앱 시작에 잇기 전에는 남는다.
- 다른 엔진이 저장을 보내는 동안의 가림 표시까지 모두 맞추지는 않는다: version 을 올리는 길(`_bumpLaterTrash`)만 저장소를 본다.

### 다음 단계에 남긴 것 (더함)

- 화면: 삭제를 준비할 때 그 할 일의 상세·하위 추가 창을 닫는다.

- `confirmHeldDeletes` 는 하나라도 실패하면 던진다. 로그아웃이 막히지 않게 받는다.
- 서버에 없는 할 일(kept)의 삭제는 확정 때 영구 삭제다: 확인 창(A21).
- `plan.rowIds` 는 준비 때로 고정이다. 대기 중에 생긴 새 하위를 화면에서 숨기지 않는다.
- `↶` 는 확정이 시작되면 없앤다(`discardDelete` 가 false).
- `planDelete` 는 저장소에 쓴다. 화면 시험에서 `tester.runAsync` 로 감싼 삭제는 대기열 감시와 맞물려 끝나지 않을 수 있다(`deleteTask` 는 줄을 두지 않아 해당 없음).

## 1단계 재검토 뒤 고침 (2026-12-29)

- A: 못 본 글 안내 표시는 실제로 알렸을 때만 지운다.
- B: 세션이 확인되고, 다시 읽어도 없고, 삭제 기록도 없는 ID 는 빼고 「저장 못 함」을 한 번 알린다. 세션을 확인하지 못하면 전처럼 다시 보낸다. 계약 D8 에 적었다.
- C: 보내기 직전에 항목에 없는 살아 있는 자손이 있으면 그 뿌리를 뺀다(`_rootsWithNewDescendants`, `_excludeStrays`, `_excludeFromTrash`). 고치면서 무작위 시험(한 기기)이 찾은 것: 낡은 당겨오기가 방금 지운 하위를 살려 보이면 잘못 뺐다. 서버에서도 살아 있을 때만 센다. 이때 당겨오기 자체가 낡은 행을 살려 두는 것은 고치지 않았다(다음 당겨오기가 맞춘다).
- D: R4 가 거절돼도 떼어 낸 남은 하위의 부모 연결을 돌려놓는다(`_revert`).
- E: `replayDeletes` 가 주인 없는 대기 줄을 치운다(줄 열쇠에 페이지를 적음, 살아 있는 탭의 것은 둔다). DB 가 닫힌 뒤의 `discardDelete` 오류를 받아 넘긴다.
- `sprint-5b-fix.md` 의 「끝날 때」 마감 줄을 `ecf7155` 에 맞게 고쳤다.

고치기 전 실패는 `6a-ae-before.log` 8개와 낡은 당겨오기 시험 1개.

## 2단계: 삭제 대기와 ↶ 배선

### 만든 것

- 세션마다 `UndoQueue` 하나(`app/task_actions.dart`, `TaskActions`). 삭제·완료·「계획 취소」와 ↶ 가 여기를 지난다.
- 앱 시작: `replayDeletes()` 를 마친 뒤에 `engine.start()`. 다시 넣는 동안 `flush`·`pull` 은 아무것도 하지 않는다. 안드로이드 백그라운드 엔진은 `SyncSession` 을 만들지 않아 부르지 않는다. 웹의 `DeleteJournal` 저장소는 엔진과 세션이 같은 것 하나를 쓴다.
- 완료 안내 줄 대신 왼쪽 아래 글 없는 ↶ (접근성 이름 「되돌리기」).
- 목록 줄의 삭제 단추는 삭제 대기. 상세 ⋮ 에 「계획 취소」(열린 할 일, 노트 제외)·「삭제」.
- 상세에서 지우거나 포기할 때: 제목·본문·항목 저장, 안 더한 「항목 추가」 글 더하기, 태그 칸 글 맡기기, 닫기, 그 뒤 처리. 저장하지 못하면 `saveFailedNotice` 를 보이고 아무것도 하지 않는다.
- 서버에 없는 할 일은 치던 글을 저장한 **뒤에** 영구 삭제를 묻는다 (목록 줄, 상세 ⋮ 모두). 지우려고 닫을 때는 kept 넣기를 다시 보내지 않는다.
- 확정: 유지 시간이 지남, 앱 숨김(hidden·paused), 설정 화면, 상세 전체 화면.

### 고친 파일과 함수 (`app/lib/`)

5C 와 겹칠 수 있는 곳:

- `app/sync_session.dart`: `actions` 필드, `start()`, `_startEngine()`(새), `end()`, `dispose()`.
- `app/production_services.dart`: `journalStorage` 하나를 엔진(`deleteStorage`)과 세션이 같이 씀.
- `data/sync/sync_engine.dart`: `changeStatus()`(새), `_replaying`, `flush()`, `pull()`.
- `data/sync/sync_engine_delete.dart`: `replayDeletes()` (첫 await 전에 문을 닫고 `ensureOpen` 을 안에서 기다림).

그 밖:

- `app/task_actions.dart`(새), `app/home_shell.dart`(↶ 층, 생명주기, 설정, 대기 중인 할 일 안 열기), `app/detail_host.dart`(`_DetailSheetFrame._setExpanded`·`dispose`), `app/layout.dart`(`undoButtonNarrowLift` 로 이름 바꿈).
- `features/task_list/inbox_screen.dart`: 완료·삭제를 `actions` 로, `noticeHost` 대신 `undoOutside`, `SessionUndoLayer`(새).
- `features/task_detail/task_detail_view.dart`: `_saveForLeaving`, `_closeForDelete`, `_deleteFromMenu`, `_abandon`(새), `_unbind`·`_leaveAll`·`_openChild`, `_menuEntries`.
- 지움: `features/task_list/complete_notice.dart`, `a11yCompleteNotice`·`taskCompletedNotice`·`undoButton` 문구, 정책 `taskCompletedNoticeText`.

### 시험

- 새 시험: `test/data/sync/status_change_test.dart`, `test/app/delete_replay_test.dart`, `test/features/task_list/delete_undo_test.dart`, `test/features/task_detail/delete_from_detail_test.dart`.
- 구현 전 실패(`harness/checks/artifacts/`, git 제외): `6a2-status-before.log`·`6a2-list-before.log`·`6a2-ui-before.log`·`6a2-replay-before.log`. 목록 시험 7개 중 2개는 구현 전에도 통과했다(실패를 보지 못한 시험이다). A21(저장한 뒤 영구 삭제 묻기)은 배선 중에 따로 써서 실패를 본 뒤 고쳤다.
- 옛 모양을 보던 시험을 바꿨다: `complete_test`(안내 줄 → ↶, 접근성·서랍 시험도 ↶ 기준), `permanent_delete_test`·`inbox_screen_test`(유지 시간을 흘림), `priority_pin_test`·`popup_shape_test`(⋮ 에 두 줄), `screen_strings_test`·`policies_test`, `sync_session_recovery_test`(엔진 시작이 한 박자 늦음).
- `flutter analyze` 문제 없음. `test/app test/features test/data/sync test/core/rules/undo test/core/rules/policies test/architecture` 통과. 전체 시험·Chrome 시험은 돌리지 않았다.

### 가정과 지금의 동작 (다음 단계 전까지)

- **대기 중인 줄이 목록·메뉴 개수에 그대로 보인다**(숨기기는 다음 단계). 그 줄의 체크·열기는 무시하고 삭제를 다시 눌러도 아무 일이 없다.
- **유지 시간 안에 로그아웃·세션 끝이 오면 삭제가 버려지고 할 일이 남는다.** 다음 단계에서 `confirmHeldDeletes` 를 잇는다(D5). 그 전의 1T 단추는 바로 지웠다.
- ↶ 가 되돌리지 못하면(확정이 시작됨, 상태가 달라짐) 말 없이 단추만 사라진다. spec 에 문구가 없다. 확정이 실패하면 대기를 버리고 저장소 오류 줄을 보인다.
- 상세의 체크 상자로 완료한 것은 전처럼 ↶ 가 없다.
- 반복 할 일의 「계획 취소」는 완료와 같은 막음 안내를 보인다. ⚠1(반복 끝내기와 ↶)은 6A-2 의 조건으로 남는다.
- `harness/reviews/plan-6-check.md` 는 이 작업 폴더에 없다(`git show sprint-e2-pre:harness/reviews/plan-6-check.md`). 아래 「2단계 검토 뒤 고침」에 3단계 몫을 옮겨 적었다.

### 시험하지 못한 것, 기기와 웹에서 볼 것

- 실제 탭 숨김·닫기·새로고침에서 삭제 기록이 남고 다음 시작에 한 번만 지워지는가. 탭 두 개.
- 안드로이드: 최근 앱에서 밀어 끄기, 백그라운드 전환 때의 확정, TalkBack 에서 ↶.
- ↶ 의 위치: 서랍의 「추가」 줄, 키보드, 상세 패널·시트와의 겹침. 하단 시트 상세(전체 화면 아님)를 연 동안 ↶ 는 시트 뒤에 있다.
- 평가자 검사 스크립트 중 안내 줄 글자를 찾는 것(`sprint-4A-2-q100.mjs` 등)과 삭제 뒤 바로 사라짐을 보는 것은 새 동작과 맞지 않는다. 생성자는 고치지 않았다.

### 물을 것

1. ↶ 가 되돌리지 못했을 때 알릴 것인가. 추천: 지금은 알리지 않는다(원본 문구 없음).
2. 「계획 취소」가 하위 할 일도 닫아야 하는가. spec 에 없어 그 할 일만 바꾼다. 추천: 그대로 두고 원본을 확인한다.
3. 「계획 취소」를 완료된 할 일에도 보일 것인가. 추천: 지금처럼 열린 할 일에만.

## 2단계 검토 뒤 고침

### 고친 것

1. 닫히는 중인 상세에서 지우거나 포기해도 홈이 닫히지 않는다. 닫기를 `_closeSelf()` 하나로 모았다: 경로가 이미 닫히는 중이면 닫지 않고 빠지기만 기다린다.
2. 삭제를 누른 순간의 ID 를 「준비 중」(`TaskActions._preparing`)으로 두어 `isPendingDelete` 가 함께 본다. 그동안 상세가 다시 열리지 않는다. 취소·실패면 풀린다.
3. `replayDeletes` 가 문을 닫은 뒤 `ensureOpen` 을 기다리고 `isPersistent` 를 본다. **2단계 기록에 그렇게 적었지만 `c9cc618` 에는 이 고침이 빠져 있었다**(서식 잡음을 되돌리며 이 파일까지 되돌렸다). 그 커밋의 본문도 같은 점이 틀렸다.
4. `start()` 가 그 전에 받은 `setForeground(false)` 를 덮지 않는다. 뒤에 있으면 구독·당겨오기는 앞으로 올 때 한다.
5. 남은 삭제 하나를 다시 넣지 못해도 나머지는 넣는다. 못 넣은 것의 기록은 남는다.

시험: `test/features/task_detail/delete_while_closing_test.dart`(시트 500·팝업 900, 닫히기 시작한 지 60ms), `test/app/delete_replay_test.dart` 에 3개. 고치기 전 실패 10개는 `harness/checks/artifacts/6a2-review-before.log`. `flutter analyze` 문제 없음, 2단계와 같은 묶음 통과.

바꾼 함수(5C 와 겹칠 수 있음): `sync_engine.dart` `start()`·`setForeground()`·`_reportedForeground`, `sync_engine_delete.dart` `replayDeletes()`.

### 고치지 않은 것 (한계·다음 단계)

- (6) 태그 칸에 치던 글은 지우거나 포기할 때 붙이지 않고 그 할 일의 보관 글로만 맡긴다.
- (7) 서버에 없는 할 일의 영구 삭제 확인에서 「취소」할 때: 목록 줄에서 누른 경우 열려 있던 상세는 이미 닫혔고, 그때 넣기 다시 보내기를 건너뛰었다. 다음에 그 상세를 닫거나 다시 보낼 때까지 남는다.
- (8) `abandon` 이 false 면(상태가 그사이 달라짐 등) 아무 표시가 없다.
- (9) 답을 잃은 포기의 ↶ 는 6A-2 에서 다룬다.

### 3단계에 옮겨 적는 것 (`plan-6-check.md` 1장 4·5·6)

4. 로그아웃에는 「치던 글 저장」 단계가 있다(`SyncSession.saveTypedText()`·`addSaveHook`, 설정 화면의 확인 창). 대기 중 삭제의 확정(⚠12 `confirmAll()`)은 **그 저장 뒤, `logOut` 앞**에 둔다. 순서를 바꾸면 지운 할 일의 저장이 뒤에 나가 내 삭제와 부딪히거나 `_deletedHere` 로 버려진다. 「취소」를 고르면 확정하지 않는다. `_flushForSessionEnd` 도 확정보다 앞이어야 한다.
5. 저장 전 글의 'draft' 줄(`app/draft_rows.dart`)은 `queueEntries()` 에 안 보인다. 「항목 추가」 글은 `add:<할 일 ID>` 로 남는다. 삭제를 확정한 할 일의 줄을 언제 지우거나 살릴지 정해야 한다. 특히 상세를 열지 않고 지운 것, 하위를 연 채 지운 부모.
6. 캘린더 규칙이 `hiddenIds` 를 받는다(7A·7B `calendar/upcoming_list.dart`·`day_buckets.dart`). 숨김을 배선할 때 목록·개수·완료 칸에 일정 목록(`features/calendar/upcoming_screen.dart`)을 더한다.

### 다른 창(5C)이 알아야 할 것

- 엔진 시작이 비동기다: `SyncSession.start()` 는 `replayDeletes()` 를 마친 뒤 `engine.start()` 를 부른다. `start()` 직후에 엔진이 돌고 있다고 가정하면 안 되고, 시험은 한 박자 기다려야 한다.
- 알림의 「완료」를 화면이 있는 세션에서 처리할 때는 `engine.completeTask` 를 바로 부르지 말고 `session.actions`(`TaskActions.complete`)를 거친다: ↶ 대상이 맞아야 한다.

## 3단계: 로그아웃·세션 끝의 삭제 확정 (D5)

### 만든 것

- 로그아웃 순서: `saveTypedText()` → (남는 글이 있으면 확인, 「취소」면 여기서 끝) → `confirmDeletesForLogout()`(대기 묶음 모두 대기열에 넣고 한 번 보내기) → `signOut`. 확정·보내기의 실패와 시간 초과(`logoutSendTimeoutMs` 5초, 새로 정함)는 로그아웃을 막지 않는다.
- 세션 끝(만료·계정 바뀜): `end()` 가 동기화를 멈추고 화면의 저장을 부른 뒤 대기 묶음을 대기열에 넣는다. 보내지 않는다. DB 는 그것이 끝난 뒤에 닫는다.
- **확정하지 못한 삭제는 버린다** (`replayDeletes`, `confirmHeldDeletes`): 기록과 대기 줄도 지운다. 할 일은 남는다. 뒤에 몰래 지우지 않는 것이 규칙이다. 2단계 뒤 고침의 「못 넣은 것의 기록은 남는다」는 이것으로 바뀌었다.
- ⋮ 「삭제」·「계획 취소」의 저장 중에 상세가 다 닫히면, 마지막 저장을 기다린 뒤 이어서 한다. 저장이 실패했으면 하지 않고 목록의 오류 줄로 알린다.
- 「완료」의 대기 확인을 `TaskActions.complete` 안으로 옮겼다.

### 지운 할 일의 「항목 추가」 글

- **삭제는 그 글(`add:` 줄, 메모리의 글, 웹 기록)을 지우지 않는다.** 로그아웃 확인 창에서 셀 때만 뺀다: 대기 중이거나, 로컬 행에 `deleted_at` 이 있거나, 이 세션에서 지워 행이 없는 할 일. ↶ 나 삭제 취소로 살아나면 다시 세고 글은 그대로다.
- 지워지는 때는 전과 같이 스스로 로그아웃할 때다(`eraseTypedText`). 따라서 휴지통에 간 할 일의 안 더한 글은 로그아웃하면 안내 없이 없어지고, 뒤에 복원해도 돌아오지 않는다.
- 상세를 열지 않고 지운 것도 같은 규칙이다. 하위를 연 채 부모를 지우면 상세를 닫으며 저장하므로 글은 항목이 된다.
- 빼지 않는 것: 지운 할 일을 부모로 친 빠른 추가의 하위 글, 다른 탭·닫힌 페이지의 웹 기록, 앱을 다시 켠 뒤 남은 「서버에 없던 할 일」의 줄(행이 없어 지웠는지 알 수 없다).

### 고친 파일과 함수 (`app/lib/`)

5C 와 겹칠 수 있는 곳: `app/sync_session.dart`(`actions`, `saveTypedText`, `_goneTasks`, `_saveInto`, `confirmDeletesForLogout`, `end`), `data/sync/sync_engine_delete.dart`(`replayDeletes`, `confirmHeldDeletes`).

그 밖: `app/task_actions.dart`(`confirmAll`, `isGone`, `complete`, `reportFailure`), `app/settings_route.dart`, `features/settings/settings_screen.dart`(`onBeforeSignOut`), `features/task_detail/task_detail_view.dart`(`_saveForLeaving`, `_closeForDelete`, `_deleteFromMenu`, `_save`, `_flushItems`, `_leaveAll`), `features/task_list/inbox_screen.dart`(`_complete`), `data/sync/typed_journal.dart`(`hasEntriesBesidesAddsOf`), 정책 `logoutSendTimeoutMs`.

### 시험

- 새 시험: `test/app/delete_session_end_test.dart`, `test/features/settings/logout_delete_test.dart`. `delete_while_closing_test`(다 닫힌 뒤 저장 4개), `delete_replay_test`(기대값을 「버린다」로).
- 고치기 전 실패는 `harness/checks/artifacts/6a3-before.log`.
- `delete_from_detail_test` 에 본문·항목 제목·한도의 저장 실패, 하위를 연 채 지우기, 전체 화면에서 지우기, 화면의 확정 실패를 더했다. 이 6개는 **구현 전에도 통과했다**(이미 있던 동작을 막는 시험).

### 한계

- 설정 화면을 여는 순간 가장 최근 묶음은 이미 확정된다(D4). 로그아웃 확인의 「취소」가 남기는 것은 그 앞의 묶음이다.
- 백그라운드 격리(`SyncSession` 이 없는 곳)에서의 완료는 대기 중인 삭제를 모른다.
- 기기·웹에서는 확인하지 않았다. 볼 것: 로그아웃 직전 삭제가 서버 휴지통에 있는가(온라인·오프라인), 세션 만료, 웹에서 탭 두 개.

### 다음 단계(선택 모드)에 남기는 것

- 「준비 중」 ID(`TaskActions._preparing`)는 지금 집합이다. 선택 모드에서 겹치는 삭제가 생기면 **횟수로** 세어야 한다: 하나가 끝나며 다른 것의 표시까지 푼다.

### 5C 가 알아야 할 것 (더함)

- 알림의 「완료」가 화면이 있는 세션을 지나면 `session.actions.complete(id)` 를 부른다. 삭제 대기 중인 할 일(과 그 하위)은 빈 목록이 돌아오고 아무것도 하지 않는다. ↶ 대상도 여기서 정해진다.
- `TaskActions` 생성자에 `store` 가 더해졌다. `SyncSession.end()` 는 대기 중인 삭제를 대기열에 넣는다.

## 3단계 검토 뒤 고침

1. **지운 할 일의 「항목 추가」 글을 로그아웃 확인에서 빼던 것을 걷어 냈다** (`_goneTasks`, `TaskActions.isGone`·`_deleted`, `TypedJournal.hasEntriesBesidesAddsOf`). 로그아웃 때 삭제가 충돌·확정 실패로 취소되면 살아 있는 할 일의 글이 말없이 지워졌다. 이제 지우려는·지운 할 일의 글도 센다. 삭제가 그 글을 지우지 않는 것은 그대로다. 위 「3단계」의 「지운 할 일의 「항목 추가」 글」 절은 이것으로 바뀌었다: 확인 창에 지운 할 일의 글이 뜰 수 있다.
2. 제목·본문 저장의 실패는 칸마다 남는다(`_TextSlot.failed`): 그 칸을 다시 저장해 성공해야 지워진다. 제목 실패 뒤 본문 성공이면 놓치고 지웠다.
3. `logoutSendTimeoutMs` 의 근거를 6A D5·D16 으로. `confirmHeldDeletes` 는 앱이 부르지 않는다고 주석에 적었다(세션은 `TaskActions.confirmAll`, 엔진만 쓰는 시험이 쓴다).
4. 시험: 끊긴 채 로그아웃 뒤 다시 로그인, 메모리 DB 모드의 로그아웃(온라인·오프라인), 다른 계정으로 바로 바뀜, 대기 중 할 일의 하위 완료 막음.

고치기 전 실패는 `harness/checks/artifacts/6a3-review-before.log`·`6a3-review-before2.log`. 4번의 시험은 구현 전에도 통과했다.

고치지 않은 한계:

- 로그아웃이 확정·보내기를 기다리는 동안(길면 5초) 뒤로가기로 설정 화면을 벗어날 수 있다 (Q245 에 해당).
- 그 사이에 삭제가 충돌로 취소되면 안내를 볼 화면이 곧 사라져 보지 못한다. 할 일은 남는다.

## 별도 고침: 재설정 링크의 `error_description` 을 보이지 않기 (보안 검토 L8, 범위 4A-1, 사람 지시)

- 전: 링크의 `error_description` 이 SDK 오류 문구가 되어 `/reset-password` 화면의 오류 줄에 그대로 나왔다. 남이 만든 링크로 앱 안에 임의의 글을 띄울 수 있었다.
- 뒤: 링크의 글은 SDK 어댑터(`lib/dev/supabase_probe_auth.dart` `_onError`) 밖으로 나가지 않는다. 안내 한 줄만 바뀐다: 만료·이미 씀이면 「링크가 만료되었거나 이미 사용되었습니다. 비밀번호 찾기를 다시 해 주세요.」, 그 밖이면 지금의 「재설정 링크가 없거나 올바르지 않습니다…」. 오류 줄은 없앴다. `/dev` 확인 화면에는 고정 문구만 간다.
- 링크를 받는 거름(S1, `isResetPasswordLink`)은 바꾸지 않았다.

근거 (의존 패키지 원본, 설치된 판):

- `gotrue-2.27.3` `gotrue_client.dart` `getSessionFromUrl`: 주소에 `error`·`error_code`·`error_description` 가 있으면 `AuthException(error_description, statusCode: error_code, code: error)`. 그래서 링크의 오류 코드는 `statusCode` 에 있다. `#` 뒤도 질의로 읽는다.
- 같은 패키지 `types/error_code.dart`: `otp_expired`, `flow_state_expired`, `flow_state_not_found`. `code` 교환 실패는 서버 답의 `code` 로 온다.
- `supabase_flutter-2.18.3` `supabase_auth.dart` `_handleDeeplink`: 웹의 처음 주소와 안드로이드 앱 링크가 같은 `getSessionFromUrl` 을 지나 `notifyException` 으로 온다. 두 길이 같은 고침을 지난다.
- 어느 코드가 「만료·이미 씀」인지는 **[추정]**: `policies.dart` `resetLinkExpiredErrorCodes`. 서버의 실제 답은 확인하지 않았다.
- `code` 검증 값이 없는 경우(다른 브라우저에서 엶, 이미 교환함)는 오류 코드가 없어 「그 밖」 문구가 나온다.

바꾼 것: `features/auth/reset_link.dart`(`ResetLinkFailure`), `auth_link_events.dart`, `reset_password_screen.dart`, `app/auth_link_state.dart`, `app/app.dart` 어댑터, `app/screen_strings.dart`(`resetLinkExpiredGuide`), `lib/dev/auth_probe_auth.dart`·`supabase_probe_auth.dart`.

시험: 실제 SDK 를 지나는 `test/dev/probe_auth_link_test.dart` 와 화면 `test/features/auth/reset_password_test.dart`. 고치기 전 실패는 `harness/checks/artifacts/l8-before.log`. 웹 브라우저와 기기에서는 확인하지 않았다.
