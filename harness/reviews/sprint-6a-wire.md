# 6A-1 앱 연결 (브랜치 `sprint-6a-wire`)

계약 `harness/contracts/sprint-6A.md`. 판정이 아니라 만든 사람의 기록이다.

## 요약 (2026-12-30)

- 6A-1 의 1~7단계를 만들었다. 단계마다 Opus 가 검토했고 필수 지적은 고친 뒤 다시 확인했다. 정식 판정은 아니다(`passes` 를 바꾸지 않았다).
- 전체 시험: `3a56e12`, `nice -n 19 flutter test -j 1`, 5130 통과·1 건너뜀. 그 뒤의 커밋은 이 문서뿐이다. Chrome·`America/New_York`·빌드·기기·웹·실제 서버는 돌리지 않았다.
- 이 브랜치에는 `sprint-5b-fix`, `sprint-6-pre`, 별도 고침 `fix(4A-1)`(재설정 링크 글, L8)이 함께 있다.
- 서버는 바꾸지 않았다. `sprint-6a-sql-draft.md` 는 승인 대기다. ⚠1 은 6A-2 의 조건이다.
- 단계별 「바꾼 파일과 함수」「가정」「한계」「기기와 웹에서 볼 것」은 아래 각 단계에 있다.

### 사람이 정할 것 (추천)

| 무엇 | 추천 | 자세한 곳 |
|---|---|---|
| 반복 기준 `"0"` 의 밀린 `COUNT` 완료 | 계약대로 다음 회차 | 1단계 |
| Q222 안내를 좁힌 것 | 그대로 | 1단계 |
| ↶ 가 되돌리지 못한 때의 안내 | 알리지 않음(원본 문구 없음) | 2단계 |
| 「계획 취소」의 하위·완료된 할 일 | 지금대로 | 2단계 |
| 로그인한 채 연 만료 재설정 링크의 문구 | 만료 문구를 보임 | 4단계 |
| 링크 교환의 네트워크·5xx 실패 문구 | 따로 나눔(SDK 동작 확인 뒤) | 4단계 |
| 삭제 대기 중인 하위를 부모 완료에서 빼는 것(§5.5·Q85 예외) | 예외 유지, 명세에 한 줄 | 4단계 검토 뒤 |
| 키보드·화면 읽기로 목록의 줄에 닿는 길 | 줄 포커스+Enter, 접근성 동작 | 5단계 검토 뒤 |
| 끊긴 채 더한 항목을 남의 글 모드 전환이 가릴 때 | 한계로 두고 스프린트 9 | 7단계 검토 뒤 |

2026-12-30 결정: 모두 추천대로. 덧붙인 것: ① 끊긴 채 더한 항목이 남의 글 모드 전환에 가려지면 더한 기기에도 「다른 기기에서 바뀜」을 한 번 띄운다(보관 글 화면은 스프린트 9, 같은 항목에 두 번 뜨지 않게, 저장 구조를 크게 바꿔야 하면 하지 않는다). ② 로그인한 채 연 만료 링크에 「로그아웃한 뒤 비밀번호 찾기를 다시 해 주세요」를 함께 보인다. ③ 줄 포커스+Enter, 접근성 동작 「완료」·「삭제」·「이동」, 스크롤로 완료되던 문제를 막는 시험. ④ 부모 완료의 예외는 spec §5.5 에 한 줄(커밋됨).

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

## 4단계: 삭제 대기 중인 할 일 숨기기

밀기, 선택 모드, 6A-2, 6B 는 하지 않았다. 태그 칸과 하위 할 일 창의 동작, 반복 완료·포기의 막음은 그대로다. 위 2단계의 「대기 중인 줄이 목록·메뉴 개수에 그대로 보인다」는 이 단계로 바뀌었다.

### 보이거나 세어지는 자리

| 자리 | 지금 | 어디서 |
|---|---|---|
| 기본함·일반 목록·폴더·태그·전체·오늘·내일·다음 7일의 줄, 구간 개수 | 뺀다 | `MenuModel.inputs` |
| 메뉴의 개수(특수 목록, 기본함, 태그, 폴더, 목록, 고정), 「자동」 스마트 목록의 빔 판정 | 뺀다 | 〃 |
| 줄의 하위 개수, 접힌 구간 개수 | 뺀다 | 〃 |
| 오늘 목록의 체크리스트 항목 줄(부모가 대기 중) | 뺀다 (코드상 할 일 입력에서 나옴, 화면 시험 없음) | 〃 |
| 목록 아래 완료 칸 | 뺀다 | 〃 |
| 상세의 하위 할 일 칸 | 뺀다. 새 하위의 순서값은 숨긴 것까지 보고 정한다 | `_shownChildren` |
| 부모 연결 후보(검색 포함) | 뺀다 | `ParentLinkScreen` |
| 상세 열기 | 대기·준비 중이면 열지 않는다 (전과 같음) | `HomeShell._openDetail` |
| 상세의 진행률 | 체크 항목의 것이라 해당 없음 | |
| 이동 창, 태그 후보, 빠른 추가 | 할 일을 나열하거나 세지 않음 | |
| 선택 모드, 휴지통, 닫은 목록 화면 | **부르는 곳이 없다.** 이을 때 `hiddenIds` 를 넘기거나 거른 입력을 준다 | 생성자에 `hiddenIds` 있음 |
| 일정 목록 화면 | 이 브랜치에 없다. 만들거나 합칠 때 `hiddenAmong` 을 넘긴다 (`plan-6-check.md` 1장 6) | |
| 할 일 개수 한도 | **바꾸지 않음.** 확정 전에는 서버에도 살아 있다 | 엔진 |
| 기기 알림 | **바꾸지 않음.** 대기 중(몇 초)에 시각이 되면 울린다 | |

### 만든 것

- 숨길 행은 저장해 두지 않고 그릴 때마다 센다: 대기·확정 중인 ID(`TaskActions.hiddenIds`)와 그 자손. 대기가 없어지면(↶, 확정, 확정 실패) 따로 풀 것이 없다.
- 대기 중에 당겨온 새 하위도 화면에서만 숨긴다. 지우는 대상은 그대로다. 확정 때 엔진이 새 자손을 보고 그 뿌리를 지우지 않으면 모두 다시 보인다.
- 확정한 뒤 할 일을 한 번 읽고 나서 대기를 푼다. 바로 풀면 화면의 읽기 스트림이 지운 표시를 받기 전에 줄이 다시 보일 수 있었다(시험에서 실패를 봤다).
- 준비 중(누른 뒤 대기에 들기 전, 영구 삭제 확인 창 포함)에는 숨기지 않는다.

### 바꾼 파일과 함수 (`app/lib/`)

- `app/task_actions.dart`: `hiddenAmong`(새), `_under`(새), `_rereadTasks`(새), 생성자의 `confirm`, `isPendingDelete`.
- `features/menu/menu_data.dart`: `MenuModel.deletes`, `parentIds`, `inputs`, `start`, `dispose`.
- `app/home_shell.dart`: `initState`, `_openDetail`.
- `features/task_detail/task_detail_view.dart`: `_allTasks`, `_onPendingDeletes`, `_shownChildren`, `_onTasks`, `_childrenCard`.
- `features/task_detail/parent_link_screen.dart`: `build`, `_content`.

### 함께 고친 것

- 제목 저장에 실패한 뒤 원래 글로 되돌리면 실패 표시가 남아, 「삭제」를 누르고 저장이 끝나기 전에 뒤로가면 남은 글이 없는데 거절됐다. `_save` 가 지금 글이 저장된 값과 같고 저장 중이 아닌 칸의 `failed` 를 지운다.
- `test/dev/probe_auth_link_test.dart` 의 시험 이름에 L8 을 더했다.

### 시험

- 새 `test/features/task_list/delete_hidden_test.dart`. 구현 전 8개 중 5개 실패(`6a4-before.log`). 나머지 셋(확정하는 동안 안 보임, 새 하위 뒤 ↶, R4 충돌 뒤 다시 보임)은 숨기기 전에도 통과한다: 숨긴 것이 남는 것을 막는 시험이다. 첫째는 숨기기만 넣고 다시 읽기를 넣기 전에 실패했다.
- `delete_while_closing_test` 에 되돌린 제목 1개(구현 전 실패 `6a4-title-before.log`).
- `delete_undo_test` 의 「대기 중인 줄을 다시 누름」은 줄이 없어졌음을 보게 바꿨다.
- `flutter analyze` 문제 없음. 4단계 커밋 전 `test/features test/app test/data/sync test/core/rules/undo test/core/rules/list_rules test/architecture` 통과, 제목 고침 뒤 `test/features/task_detail`·`test/dev/probe_auth_link_test.dart` 통과. 전체 시험·Chrome 시험은 돌리지 않았다.

### 가정과 한계

- 끌어 순서를 바꿀 때 숨긴 형제는 셈에서 빠진다. ↶ 뒤 순서값이 겹치거나 자리가 조금 다를 수 있다(시험 없음).
- 상세를 연 할 일이 다른 기기에서 대기 중인 할 일 밑으로 옮겨지면 상세는 그대로 열려 있다.

### 시험하지 못한 것, 기기와 웹에서 볼 것

- 기기·웹, 실제 서버, 웹 drift(작업자)에서 확정 때 지운 줄이 깜빡이지 않는가.
- 삭제를 누른 순간 줄이 빠지고 ↶ 로 같은 자리에 돌아오는가(스크롤 위치, 접힌 상태, 오늘 목록의 체크리스트 줄).
- 넓은 화면에서 상세 패널을 연 채 목록에서 하위를 지우기·↶.
- TalkBack·화면 읽기에서 줄이 빠진 뒤의 초점.
- (낮음) 특수 목록을 「자동」으로 두고 마지막 할 일을 지우면, 확정(3초) 전에 바로 그 화면이 기본함 내용으로 바뀐다. ↶ 하면 돌아온다. 어색한지 본다.

### 사람이 정할 것

1. 로그인한 채 만료된 재설정 링크를 열면 만료 문구가 아니라 `resetNeedMailGuide`(「메일의 링크로만 바꿀 수 있습니다…」)가 나온다(전부터). 추천: 링크 실패가 있으면 로그인 중에도 만료·잘못 문구를 보인다. 비밀번호 칸은 그대로 숨기고 단추는 「목록으로」. 다만 「비밀번호 찾기」는 로그아웃해야 열리므로 로그인 중의 문구에는 「로그아웃한 뒤」를 더할지 함께 정한다.
2. 정상 링크인데 네트워크·5xx 로 교환에 실패하면 「없거나 올바르지 않습니다」가 나와 연결 문제인지 알 수 없다. 추천: 다시 할 수 있는 실패를 갈래 하나로 나눠 「연결하지 못했습니다. 네트워크를 확인하고 메일의 링크를 다시 열어 주세요.」를 보인다. SDK 가 그 실패를 어떤 오류로 알리는지와 같은 링크를 다시 쓸 수 있는지는 확인하지 않았다(고치기 전에 확인).
3. 아래 「4단계 검토 뒤 고침」의 새 질문.

## 4단계 검토 뒤 고침

### 고친 것

- 대기 중인 하위의 부모를 완료하면 숨긴 하위·손자도 완료로 저장되던 것. §5.11.7 「되돌리면 흔적이 없다」와 「확정은 완료 상태를 바꾸지 않는다」에 어긋났다. 대기·확정·준비 중인 삭제와 그 자손은 함께 닫지 않는다. 서버는 바꾸지 않았다(앱이 보내는 `p_completed_child_ids` 에서 빠진다).
- `SyncEngine.completeTask` 에 `skip` 을 더했다. 저장하는 트랜잭션 안의 행으로 고른다.
- `TaskActions.keptFromClosing`(새)을 두 곳이 넘긴다: `TaskActions.complete`(목록), 상세의 `_toggleDone`. 상세 완료는 전처럼 ↶ 대상이 아니다.
- 다른 호출 자리: 이 브랜치에서 `completeTask` 를 부르는 곳은 이 둘뿐이다. 마지막 체크 항목의 자동 완료(`setChecklistItemChecked`)는 하위를 닫지 않는다. 「계획 취소」·완료 취소는 그 할 일만 바꾼다. 알림의 「완료」(5C)를 이을 때는 `session.actions.complete` 를 거쳐야 이 거름을 지난다.
- 마지막 체크 항목의 자동 완료는 숨긴 미완료 하위가 있으면 부모를 완료하지 않는다(전과 같음, 바꾸지 않음).

### 시험

새 `test/features/task_list/delete_complete_test.dart`: 상세 완료 → ↶, 목록 완료 → 3초, 목록 완료 → ↶ → 3초, 목록 완료 → 삭제 충돌, 두 대기 겹침, 대기 중 다른 트리로 옮겨진 하위, 휴지통 부모 밑의 새 하위, 준비 중(목록·상세). 고치기 전 8개 중 7개 실패(`6a4-complete-before.log`). 휴지통 부모의 것은 전에도 통과했다(이미 있던 동작).

### 새 질문

1. §5.5·Q85 「부모를 완료하면 미완료 자손을 모두 완료한다」의 예외로, 삭제 대기 중인 하위와 그 아래는 닫지 않게 했다. ↶ 하면 완료된 부모 밑에 미완료 하위가 남고, 삭제가 충돌로 취소돼도 같다. 추천: 지금처럼 예외로 둔다. 지우려던 것을 말없이 완료로 바꾸지 않는 쪽이고, 남은 하위는 화면에서 바로 완료할 수 있다. 명세에 한 줄 더할지 정한다.

고친 뒤 `flutter analyze` 문제 없음, `test/data/sync test/features/task_list test/app test/features/task_detail test/features/settings test/core/rules/list_rules test/architecture` 통과. 전체 시험·Chrome·기기·웹은 돌리지 않았다.

## 5단계: 밀기

선택 모드, 6A-2, 6B 는 하지 않았다. 태그 칸, 하위 할 일 창, 상세 ⋮, 엔진·동기화 코드는 바꾸지 않았다. 서버 변경 없음.

### 만든 것

- 목록의 할 일 줄(체크리스트 항목 줄과 완료 칸 제외)을 `SwipeRow` 로 감쌌다. 짧게 밀면 단추가 남고(오른쪽 「완료」·「상단 고정」, 왼쪽 「이동」·「삭제」·「날짜」), 오른쪽 끝 = 「완료」, 왼쪽 끝 = 「날짜」. 어떤 거리·속도에서도 삭제는 바로 실행하지 않는다.
- 마우스를 올리면 같은 단추 다섯 개가 제목·날짜 글자 위에 겹친다(줄의 자리와 접기 표시는 그대로, 단추 32dp).
- 「삭제」는 진동 뒤 `TaskActions.delete`(삭제 대기, 영구 삭제 확인, ↶). 「완료」는 `TaskActions.complete`(준비·대기 중 거름, `skip`, ↶)이고 줄을 420ms 숨긴다. 「상단 고정」은 `pinTask`·`unpinTask` 와 「상단 고정됨」 알림. 「이동」은 상세의 이동 창(`showMoveDialog`). 「날짜」는 5A 의 빠른 지정.
- 반복 할 일의 「완료」(단추·끝까지)는 5A 의 안내만 하고 줄을 숨기지 않는다.
- 노트와 열려 있지 않은 줄에는 「완료」가 없고 끝까지 밀어도 완료하지 않는다. 방금 완료해 150/420ms 남은 줄은 밀리지 않는다.
- 삭제를 준비·대기 중인 할 일에는 어떤 밀기 동작도 하지 않는다.
- 열어 둔 줄은 그 줄 밖을 누르면 닫힌다(5A 와 같게). 한 번에 한 줄만 열린다.
- **1T 임시 삭제 단추(`{제목} 삭제`)와 5A 의 「날짜」 하나짜리 밀기(`row_date_action.dart`)를 없앴다** (6A 4장 3, A9).

### 바꾼 파일과 함수 (`app/lib/`)

- `features/common/swipe_row.dart`: `builder`(마우스 단추를 줄 안에 겹침), `canComplete`, `hidesOnComplete`, 밖 누름 닫기.
- `features/task_list/list_body.dart`: `onSwipe`(`onDate`·`trailingOf` 를 대신함), `_rowWidget`, `SwipeRowGroup`.
- `features/task_list/inbox_screen.dart`: `_onSwipe`, `_deleting`, `_togglePin`, `_move`, `_delete`, `_guarded`, `_complete(hold:)`, 알림 층. `_TaskRowActions` 삭제.
- `features/task_list/task_row.dart`: `hover`(`trailing`·`onDate` 를 대신함).
- `features/menu/menu_data.dart` `holdCompleting(ids, [hold])`, `core/rules/list_rules/menu_model.dart` `MenuTaskRow.pinned`.
- 지움: `row_date_action.dart`, 정책 `rowSwipeOpenFraction`, 문구 `rowDateActionText`. 새 값은 없다(밀기 거리·속도는 6-pre 의 `policies.dart` 그대로).

### 시험

- 새 `test/features/task_list/swipe_test.dart`, `test/support/swipe_steps.dart`. 구현 전 17개 중 13개 실패(`harness/checks/artifacts/6a5-before.log`). 나머지 4개(튕김에 삭제 없음, 세로·가장자리 끌기, 길게 눌러 끌기, 빠진 줄의 다음 줄)는 밀기가 없어도 통과한다: 막는 시험이다. 「끝까지 미는 중에 줄이 빠짐」과 「한 번에 한 줄」은 구현 뒤에 더해 실패를 보지 못했다.
- 삭제 단추를 누르던 시험들은 밀어서 「바로 삭제」로 바꿨고, `row_date_test` 는 새 밀기에 맞췄다.
- `flutter analyze` 문제 없음. `test/features test/app test/core/rules/{list_rules,policies,swipe,undo} test/architecture` 를 돌려 7개 실패(옛 삭제 단추를 누르던 `delete_from_detail_test`·`delete_while_closing_test`), 두 파일을 고쳐 다시 돌려 통과. 그 뒤 전체 묶음은 다시 돌리지 않았다. 전체 시험·Chrome·빌드·기기·웹·실제 서버는 돌리지 않았다.

### 가정

- 진동은 `HapticFeedback.vibrate`(밀어 나온 「삭제」에만, 마우스 단추는 없음).
- 이동 창은 상세와 같은 지금의 창이다. A96(폴더 접기, 「+ 목록 추가」)은 하지 않았다.
- 노트에는 「완료」를 두지 않는다(노트에는 체크 상자도 없다).

### 한계

- **밀어서 부모를 완료하면 하위도 완료되고, ↶ 는 부모만 되돌린다** (체크 상자와 같음, Q85·D11). 실수로 끝까지 밀었을 때 하위는 완료 칸에서 하나씩 풀어야 한다. 삭제 대기 중인 하위는 닫지 않는다(4단계).
- 부모를 「상단 고정」·「이동」하면 그 아래의 삭제 대기 중인 하위도 함께 바뀐다(자손까지 바꾸는 기존 동작). ↶ 로 살아난 하위는 부모와 같은 목록·고정 상태다.
- 손가락으로 밀지 않는 사용(화면 읽기, 키보드)은 목록에서 이 단추들에 닿지 못한다. 삭제 단추가 없어져, 그 경우 삭제는 상세 ⋮ 뿐이다.
- 좁은 2단(폭 600 근처)에서는 마우스 단추 다섯 개가 제목 대부분을 덮어 제목을 눌러 열 자리가 좁다.
- 끌어 순서를 바꾸는 보기에서는 위 줄이 빠지면 열어 둔 단추가 닫히고, 420ms 숨김 중인 둘째 줄이 남은 시간 동안 완료 모양으로 다시 보일 수 있다(시험 없음).

### 기기와 웹에서 볼 것

- 안드로이드: 왼쪽 가장자리 끌기에서 메뉴가 열리는가(A4), 뒤로가기 제스처와의 겹침, 세로 스크롤 중에 줄이 밀리지 않는가, 끝까지 거리의 느낌, 진동, TalkBack.
- 웹: 마우스 올림 단추의 모양·위치와 잘못 누르기, 「상단 고정」 알림이 「+」·↶ 를 가리는가, 터치 화면 노트북·모바일 브라우저에서 손가락 밀기가 되는가.
- 평가자 검사 스크립트 중 `{제목} 삭제` 를 누르는 것(`sprint-3.mjs`, `3C-fix`, `4B-1`, `5A-*`, `5B`, `sync-acceptance.mjs`, `3B`·`3C`·`4A-2`·`4B-1` 안드로이드 등)은 `{제목} 바로 삭제`(먼저 밀거나 마우스를 올림)로 바꿔야 한다. 생성자는 고치지 않았다. 파일 목록은 낱말 검색의 것이라 확인이 필요하다.

### 물을 것

1. 화면 읽기·키보드에서 줄의 동작에 닿는 길을 둘 것인가. 추천: 선택 모드 다음에, 줄에 접근성 동작(완료·삭제·이동)을 더한다.

## 5단계 검토 뒤 고침

### 고친 것

1. 줄의 가로 끌기가 접근성 동작 `scrollLeft`·`scrollRight` 를 만들었다. 화면 읽기에서 한 번 보내면 끝까지 민 것과 같아 바로 완료나 날짜 창이 됐다. `SwipeRow` 의 가로 `GestureDetector` 에 `excludeFromSemantics: true`.
2. 마우스·트랙패드로 끌어도 밀렸다. `supportedDevices` 를 터치·펜으로 좁혔다(spec-ext §15.5, 계약 A1 「모바일 폭」). PC 의 올림 단추는 그대로다. 위 「물을 것」 2 는 이것으로 없어졌다.

선택 모드에서 켤 길게 누르기 인식기(`_selectable`)는 좌우 스크롤 동작을 만들지 않는다. 화면 읽기의 「길게 누르기」 동작은 만든다(선택으로 들어갈 뿐 값을 바꾸지 않아 두었다). 지금 목록은 `onEnterSelection` 을 넘기지 않아 인식기가 없다.

### 시험

`swipe_test`(폭 360·1300 의 접근성 동작, 마우스·트랙패드 끌기), `swipe_row_test`(선택이 켜진 줄). 고치기 전 `swipe_test` 의 4개 실패(`6a5-fix-before.log`). `swipe_row_test` 의 것은 고친 뒤에 더해 실패를 보지 못했다. 마우스로 끌던 기존 밀기 시험은 없었다. `flutter analyze` 문제 없음, `test/features/task_list test/features/common` 과 삭제 시험 세 파일 통과.

### 남은 일

- **PC 웹의 오른쪽 클릭 메뉴가 이 브랜치의 목록 줄에 없다** (spec-ext §15.5, B-flutter §4.4). `SwipeRow.onEnterSelection`(길게 누르기·오른쪽 클릭 → 선택)은 있지만 목록이 잇지 않았다. 선택 모드의 몫이며 만들지 않았다. 「행 위 버튼」만 있다.

### 사람이 정할 것

- (검토 권장 1) 키보드만으로는 줄에 닿지 못해 목록에서 지울 길이 없고, 상세도 열지 못하면 삭제할 길이 없다. 추천: 줄에 포커스를 주고 Enter 로 연다(상세 ⋮ 「삭제」). 시점은 사람이 정한다.
- (검토 권장 2) 화면 읽기용으로 줄에 접근성 동작 「완료」·「삭제」·「이동」을 더할 것인가. 추천: 더한다. 위 「물을 것」 1 과 같다.

### 기기에서 볼 것

- (검토 권장 3) 단추를 열어 둔 줄을 같은 방향으로 다시 끌면 조금만 더 가도 끝까지 민 것이 된다(폭 360 에서 오른쪽은 약 70dp 를 더 끌면 완료, 왼쪽은 약 40dp 를 더 끌면 날짜 창). 실수가 잦으면 다시 끌 때의 거리를 처음부터 다시 재는 쪽을 본다.

## 6단계: 선택 모드

6A-1 의 마지막 단계다. 통과 판정은 평가자의 몫이다.

### 만든 것

- 들어가기: 할 일 줄과 완료 칸 줄을 길게 눌렀다 떼기, 오른쪽 클릭, ⋮ 「선택」(「0 선택됨」). ⋮ 순서는 「완료된 할일 숨기기」·구분선·「그룹 및 정렬」·「선택」(A92).
- 끌어 순서를 바꾸는 보기에서는 길게 누르기 인식기를 두지 않고, 끌기 목록이 「움직이지 않고 뗐다」를 판정한다(결A10, `judgeLongPress`).
- 일괄 「완료」·「취소 완료」, 「이동」, 「날짜」, 「삭제」, ↶. 나가기는 ←, 뒤로가기, 메뉴에서 다른 보기 고르기, 동작 뒤. 좁은 화면에서는 선택 중 서랍 끌기를 끈다.
- 실패 개수 안내 「N개의 작업을 바꾸지 못했습니다.」(결A14, decisions-6 다): 다 보낸 뒤 한 번.

### 바꾼 파일과 함수 (`app/lib/`)

- `app/task_actions.dart`: `toggleStatus`, `move`, `_targets`, `_preparing` 을 횟수로, `_Change` 를 목록으로(`_undo`).
- `data/sync/sync_engine.dart`: `beginBulk`·`endBulk`·`noticeBulkFailed`·`_missBulk`·`_settleBulks`, `completeTask`·`reopenTask` 의 `bulk`, 수정 항목의 `_bulk` 표시.
- `data/sync/sync_engine_detail.dart`: `moveTasksToList`(한 트랜잭션, 한도는 합쳐서 한 번). `moveTaskToList` 는 이것을 부른다.
- `data/sync/sync_engine_schedule.dart` `saveSchedule(bulk:)`, `sync_notice.dart` `bulkFailed`·`count`, `sync_notice_line.dart`, `screen_strings.dart` `bulkFailedNotice`.
- `features/quick_date/`: `showQuickDatePopup(many:, canClear:)`, `QuickDateCellPicked`, `openBulkQuickDate`. `core/rules/quick_date` `quickCellEnabled(canClear:)`.
- `features/task_list/inbox_screen.dart`: `_enterSelection`, `_selectionView`, `_stillShown`, `_dateSelected`, `_moveSelected`, `_toggleSelected`, `_deleteTasks`, ⋮ 를 `OverflowMenuButton` + `listOptionEntries` 로.
- `features/task_list/list_body.dart` `onEnterSelection`, `completed_card.dart` `onEnterSelection`, `task_selection_screen.dart` `_drop`(접은 묶음은 선택에서 뺀다).
- `features/common/swipe_row.dart` `longPressEnters`, 오른쪽 클릭 인식기는 접근성에서 뺌. `selection_widgets.dart` `selectionBarHeight`. `app/home_shell.dart`.
- 정책: `bulkDatePickerFirstYear`·`bulkDatePickerLastYear` (새로 정함).

### 시험

- 새 `test/data/sync/bulk_status_test.dart`(100개 일괄 완료의 일부 실패 포함), `test/features/task_list/selection_test.dart`.
- 화면 시험은 화면을 잇기 전 18개 중 16개 실패(`harness/checks/artifacts/6a6-ui-before.log`). 통과한 2개는 A29(끌기, 막는 시험)와 안내 줄 시험(그때 엔진·안내 줄은 이미 만든 뒤)이다. 자료 시험(`bulk_status_test`)은 구현 뒤에 처음 돌려 실패를 보지 못했다. 「겹친 삭제 준비」 하나는 `_preparing` 을 집합으로 되돌려 실패를 확인했다.
- `two_device_delete_fuzz_test`: 「선택」 편(여러 개 삭제, 일괄 완료·취소 완료·↶, 대기는 하나)을 더했고 상태 비교를 넣었다. 1000 씨앗으로 네 편 통과.
- 바뀐 옛 시험: `sort_sheet_test` 의 ⋮ 항목(「선택」이 더해짐).

### 가정

- 일괄 「날짜」의 「날짜 선택」은 날짜만 고르는 달력이다. 시각·반복·알림은 할 일마다의 것을 둔다. 「반복 건너뛰기」는 누를 수 없다. 「날짜」에는 ↶ 가 없다(계약에 없다). 이동에도 없다.
- 접은 묶음의 줄은 선택에서 뺀다(개수·동작 대상을 보이는 것과 같게). 접힌 머리의 원을 누르면 다시 고른다.
- ↶ 에서 남이 상태를 바꾼 것은 말없이 둔다. 상태가 그대로인데 되돌리지 못한 것(목록 한도 등)은 개수를 알린다.
- 노트는 일괄 완료에서 말없이 건너뛴다. 반복 할 일은 두고 5A 문구를 한 번 보이며 실패 수에 넣지 않는다(decisions-6 9).

### 한계

- 실패 개수는 메모리에 둔다. 다 보내기 전에 앱을 다시 켜면 개수 안내는 없고 할 일마다의 안내만 남는다. 일괄 이동이 앞의 보류 수정과 합쳐진 경우 덜 셀 수 있다(시험 없음).
- 씨앗 406 에서 남이 제목을 고친 하위가 부모 삭제에 딸려 안내 없이 휴지통에 갔다. 처음에 「화면은 대기를 하나만 쥐어 닿지 않는 순서」라고 적었으나 **틀렸다**: `UndoQueue` 는 대기를 여럿 쥔다(묶음마다 3초, 결A2·A13·A14). 아래 「6단계 검토 뒤 고침」에서 고쳤다.

### 시험하지 못한 것

- 전체 시험·Chrome·빌드·기기·웹·실제 서버는 돌리지 않았다.
- 일괄 「날짜」의 「날짜 선택」·「삭제」 갈래, 일괄 날짜의 실패 개수, 이동의 한도 안내 화면, 완료 칸 「더보기」 뒤의 줄에서 들어가기, 하위 단계 끌기 목록에서 길게 눌러 떼기.

### 남은 일

- **⚠1 은 6A-2 의 조건이다**: `_bumpLaterRpcs` 가 날짜 비교 없이 뒤 RPC 의 기대 version 을 올린다.
- A96 이동 창의 폴더 접기·「+ 목록 추가」, A93~A95 줄 모양.
- 오른쪽 클릭의 「밀기 단추 메뉴」(spec-ext §15.5)는 E6 몫이다. 지금 오른쪽 클릭은 선택으로 들어간다(ITEM-193).
- Q215·Q220(decisions-6 바)은 6A-1 로 정했지만 이 단계에서 하지 않았다.
- 서버 변경(`sprint-6a-sql-draft.md`)은 승인 대기.
- 위 「사람이 정할 것」(키보드·화면 읽기에서 줄의 동작)은 그대로다.

### 기기와 웹에서 볼 것

- 안드로이드: 길게 눌러 떼면 선택, 누른 채 움직이면 순서 바꾸기(손 떨림이 `longPressDragSlop` 안에 드는가), 선택 중 뒤로가기 제스처, TalkBack 의 「길게 누르기」.
- 웹: 오른쪽 클릭(브라우저 메뉴가 뜨지 않는가), 넓은 화면의 ↶ 위치, 달력 창.
- 평가자 검사 스크립트 가운데 ⋮ 「목록 옵션」의 항목을 누르는 것은 메뉴 모양이 바뀌어 확인이 필요하다.

## 6단계 검토 뒤 고침

### 고친 것

1. (필수 1, 씨앗 406) 원인: `_localNewDescendants` 가 로컬 `deleted_at` 이 있는 행을 건너뛰었다. 그 값은 서버의 삭제가 아니라 뒤에 선 다른 휴지통 항목이 로컬에 입힌 것일 수 있다. 이제 보류 중인 다른 휴지통 항목에 든 행은 서버를 읽어, 살아 있고 version 이 그 항목의 기대값과 다르면 그 뿌리를 빼고 알린다. 같으면 그대로 보낸다. 판정은 저장소의 대기열을 보내는 때에 보므로 다른 탭이 넣은 항목과 다시 켠 뒤에도 같다. `replayDeletes` 는 같은 대기열에 넣고 같은 길로 보낸다(기록을 다시 넣는 것까지 겪는 시험은 없다).
2. (권장 1) 실패 개수는 고른 할 일만 센다(`beginBulk(targets)`).
3. (권장 2) 이동·날짜 창을 연 사이 보기에서 사라진 것을 실패 개수에 넣는다(`TaskActions.move(gone:)`, `openBulkQuickDate`).

### 시험

- 새 `test/data/sync/trash_queued_descendant_test.dart`: 뒤 항목의 하위(남이 고침·그대로), 다른 탭, 다시 켬, 화면의 연달은 삭제와 끊김 두 가지. 고치기 전 버그 시험이 실패했다(`6a6fix-before.log`, 「다시 켬」은 고친 뒤에 더해 실패를 보지 못했다). 정상 순서 시험은 전에도 통과한다(막는 시험).
- 개수 시험 5개는 고치기 전 실패(`6a6fix2-before.log`).
- 무작위 시험 「선택」 편: 대기를 여럿 쥐고 오래된 것부터 확정, 행 읽기 끊김, 안내 판정을 잃은 할 일 자신과 그 삭제의 뿌리로 좁힘. 선택 편 3000 씨앗 통과. **이 무작위 시험은 필수 1 의 고침을 되돌려도 통과한다**: 그 순서는 위의 정한 시험만 잡는다.
- `flutter analyze` 문제 없음, `test/data test/app`, `test/features/task_list`, `test/architecture` 통과. 전체 시험·Chrome 은 돌리지 않았다.

### 새로 본 것 (고치지 않음, 검토 필요)

- 부모 완료가 대기 중일 때 그 하위를 지우면, 완료 응답 뒤 하위의 새 version 읽기(`_applyRpcResult`)가 한 번 끊기는 것만으로 삭제가 「다른 기기에서 바뀜」과 함께 취소된다(기기 하나, 남의 수정 없음). 하위는 남고 안내가 있어 잃는 것은 없다. 이번 고침 전에도 같다. 코드 주석은 「충돌 처리가 맡는다」로 의도한 것이다. 무작위 시험은 행 읽기가 끊긴 판에서 이것을 허용한다.
- 무작위 「선택」 편은 삭제를 엔진에 바로 만들어 화면의 `keptFromClosing` 이 없다. 그래서 대기 중인 하위가 있는 부모는 일괄 완료 대상에서 뺀다.


## 7단계: Q215·Q220, 줄 모양(A93~A95), 이동 창(A96) (2026-12-30)

판정이 아니라 만든 사람의 기록이다. 에뮬레이터·브라우저·빌드·실제 서버는 쓰지 않았고 DB 는 바꾸지 않았다.

### 만든 것

- **Q215**: 상세에서 친 체크 항목 글(Enter·칸 벗어남·닫기)은 앱을 켠 동안 version 충돌에서도 이긴다. 서버 글은 보관·안내한다. 체크 상태·순서·항목 삭제는 전과 같다.
- **Q220**: 당겨와 처음 본 살아 있는 항목이 체크리스트가 아닌 할 일에 있으면 글을 보관하고 「다른 기기에서 바뀜」을 알린다. 본문에 붙이지 않고 항목을 지우지 않는다.
- **A93~A95**: 완료한 줄은 취소선 없이 옅은 글자·날짜·시각. 완료 칸과 선택 화면의 완료 줄에 날짜를 새로 보인다. 하위 개수 숫자를 없앴다. 체크리스트 할 일은 줄 그어진 상자이고 진행률이 0 보다 크면 원(선택 화면 포함).
- **A96**: 밀기·선택·상세가 `move_sheet.dart` 창 하나를 쓴다. 메뉴 순서, 폴더 접기, 「+ 목록 추가」(메뉴의 「목록 추가」 화면). 창을 연 사이 대상 목록이 지워지거나 보관되면 「저장 못 함」을 알린다.
- **다시 넣기 시험**: 부모 삭제는 대기열, 하위 삭제는 기록으로만 남은 채 페이지가 죽은 두 갈래. 앱 코드는 바꾸지 않았고 첫 실행에서 동작이 기대와 같았다(남이 고친 갈래의 안내는 `c`·`g` 두 행에 하나씩 2개).

### 바꾼 파일과 함수

| 항목 | 파일 · 함수 |
|---|---|
| Q215 | `sync_engine_detail.dart` `renameChecklistItem(autosave:)`, `task_detail_view.dart` `_flushItems`·`_renameItem` |
| Q220 | `sync_engine.dart` `_pullOnce`·`_newItems`, `sync_engine_detail.dart` `_holdHiddenItems` |
| A93~A95 | `task_row.dart` `TaskRowTile`·`TaskCheckBox(lined:)`·`ChecklistProgressRing`·`doneRowColor`, `completed_card.dart` `dateLabelOf`, `inbox_screen.dart` `_doneDateLabel`, `task_selection_screen.dart`, `menu_model.dart` `MenuTaskRow.isChecklist`·`progress`, `menu_data.dart`, `policies.dart` `checklistRowHidesZeroProgressRing` |
| A96 | `move_dialog.dart` `showMoveDialog`(창의 몸을 `move_sheet.dart` `MoveSheet` 로), `list_edit_screen.dart` `showListEditor(onCreated:)`, `sync_engine_detail.dart` `MoveResult.targetGone`, `inbox_screen.dart` `_move`·`_moveSelected`, `task_detail_view.dart` `_openMove` |

### 시험

- 먼저 실패를 본 것: `queued_conflict_test.dart` 의 항목 두 칸(「다시 안 켬 · 같은 필드 예」, Q215 로 기대값을 고침. 다른 칸은 그대로), `typing_remote_change_items_test.dart` Q215 화면 시험, `hidden_item_test.dart` 5개, `row_shape_test.dart` 5개(`lined` 단언만 뺀 임시 사본), `move_window_test.dart` 9개.
- `move_new_list_test.dart` 는 고치기 전 동작을 따로 보지 않았다(`targetGone` 값이 없었다). 새 목록이 한도로 거절되면 옮긴 할 일과 하위가 원래 목록에 남는 것은 지금 코드로 통과한다(엔진은 바꾸지 않았다).
- 기대값을 바꾼 기존 시험: `complete_test.dart` A43(취소선 → 취소선 없음·옅은 색 단언 추가), `move_task_test.dart`(없는·보관한 목록은 `targetGone`), `popup_shape_test.dart`(이동 창 순서: 「목록 먼저」→ 메뉴 순서).
- 마지막 확인: `flutter analyze` 0. 관련 54파일 521개 통과(`-j 2`). 그 앞의 더 넓은 실행은 전체 시험에 가까워 중간에 멈췄고 그때까지 1995개에 실패가 없었다(마지막 두 줄의 load 오류는 멈추면서 난 것).

### 가정

- Q220: 첫 당겨오기의 항목은 「남이 더함」을 가릴 수 없어 세지 않는다(새로 설치한 기기·메모리 DB 모드). 이 기기가 이미 알던 항목도 세지 않는다. 글이 본문의 한 줄에 있으면 안 보이는 것이 아니다.
- Q220: 내가 끊긴 채 더한 항목이 남의 글 모드 전환에 가려지는 반대 방향은, 더한 기기에는 「이미 알던 항목」이라 알리지 않고 그 항목을 처음 받는 다른 기기가 알린다.
- A93: 완료 줄의 날짜 글자는 목록 줄과 같은 규칙(오늘이면 시각)이다. 완료 칸의 상자는 체크리스트도 채운 체크 상자다.
- A95: 「0 이면 원 없음」은 `policies.dart` 상수다 [추정].
- A96: 계약에 없는 둘. 창 안의 접기는 창에만 있고 메뉴의 접힘 저장 값을 바꾸지 않으며 열 때는 모두 펼친다. 접힌 폴더 안 목록도 검색에 나온다.
- A96: 근거 ITEM-162 는 ITEM-152 로 읽었다(V6).
- A96: 대상 목록이 없어진 안내는 기존 문구 「저장 못 함」을 쓴다. 선택 모드는 한도 거절 때와 같이 끝낸다.

### 시험하지 못한 것 · 알려진 한계

- `flutter test --platform chrome test/core`(브라우저 검사 금지), `America/New_York` 재실행, 전체 시험.
- **Q220 에서 보관한 글을 볼 화면은 없다.** 상세에도 보관 자리가 없다(Q188, 스프린트 9). 사용자가 보는 것은 안내 한 줄이고 항목은 체크리스트로 되돌리면 다시 보인다.
- Q220: 안드로이드 백그라운드 당겨오기가 먼저 받으면 글은 보관하지만 안내는 뜨지 않는다. 확인 읽기가 끊긴 채 앱이 꺼지면 그 항목은 다시 보지 않는다(메모리에만 둔다).
- 질문(새): Q220 의 위 두 한계를 「아직 알리지 않음」을 로컬에 남겨 없앨지. 추천: 스프린트 9 에서 보관 글 화면과 함께 본다.
- **A17 의 예외**: 부모 완료가 대기 중일 때 하위를 지우고 완료 뒤 version 읽기가 끊기면, 남이 고치지 않았는데 「다른 기기에서 바뀜」과 함께 삭제가 취소된다(잃는 것은 없다). 6A-2 에서 ⚠1 과 함께 고친다. 이번에는 코드를 바꾸지 않았고 이 갈래를 새로 재현해 보지 않았다.

### 기기와 웹에서 볼 것

- 줄 그어진 상자와 진행률 원의 모양·크기(`13`·`15`), 완료 칸의 옅은 글자와 날짜(`6-03`·`62`).
- 이동 창의 순서·접기 표시·「+ 목록 추가」(`18`). 좁은 화면에서는 「목록 추가」가 전체 화면, 넓은 화면에서는 창으로 이동 창 위에 뜨는지, 자판이 뜬 채 저장한 뒤 바로 옮겨지는지.
- 두 기기: 한쪽이 글 모드로 바꾸는 사이 다른 쪽에서 항목을 더하기, 같은 항목 글을 끊긴 채 고치기.

## 7단계 검토 뒤

검토: 필수 지적 없음. 아래는 기록만 한다.

- 시험: `autosave` 없는 항목 저장이 켜 둔 채 충돌하는 칸을 `queued_conflict_test.dart` 에 더했다.
- **사람에게 물을 것**: 내가 끊긴 채 더한 체크 항목을 다른 기기의 글 모드 전환이 가리면, 더한 기기에는 안내도 보관도 없다(글은 서버에 남고 체크리스트로 되돌리면 보인다). Q220 결정 문장은 「다른 기기가 더한 항목」이라 범위 밖이다. 추천: 6A-1 에서는 한계로 두고 스프린트 9 의 보관 글 화면과 함께 본다.
- Q215 에서 덮인 남의 글은 보관본이 유일하다. 웹 메모리 DB 새로 고침·저장소 지우기·앱 삭제에 사라지고, 보는 화면은 스프린트 9 다(제목·본문 Q210 과 같은 한계). `sprint-9-draft.md` 의 보관 글 화면에는 아직 담당 ITEM 이 없다.
- 중간 검수에서 볼 것: 「+ 목록 추가」+이동의 목록 한도 거절은 서버 RLS(`tasks_update`)가 할 일을 지킨다. 검사용 서버로 한 번 확인한다. A93~A96 은 원본 화면과 비교한다. A17 예외, 인덱스·서버2 마이그레이션 승인 대기, 기기·웹 확인.

## 결정 뒤 고침 (2026-12-30)

판정이 아니라 만든 사람의 기록이다. 에뮬레이터·웹 서버·브라우저·빌드·실제 서버는 쓰지 않았고 DB 스키마와 서버는 바꾸지 않았다.

### 1. 끊긴 채 더한 항목의 안내 (Q220 의 반대 방향)

- 만든 것: 당겨오기·충돌 처리에서 이 기기가 체크리스트로 보던 할 일이 남 때문에 글 모드·노트가 되면, 그 살아 있는 항목 가운데 **이 기기가 더한 것**(이번 실행에서 더하거나 넣기를 보낸 것, 아직 안 보낸 넣기)이 본문의 줄에 없을 때 글을 보관하고 「다른 기기에서 바뀜」을 띄운다. 7단계의 남의 항목 안내와 같은 길(`_holdHiddenItems`)이다.
- 두 번 뜨지 않게: 보관한 줄에 `hidden_item` 표시를 둔다. 같은 항목은 글이 달라져도, 다시 켜도 다시 알리지 않는다. drift 표·스키마는 바꾸지 않았다(대기열 줄의 `payload` 키 하나).
- 바꾼 파일: `sync_engine.dart`(`_switchedAway`, `_addedItems`, `_send`, `_applyRow`), `sync_engine_store.dart`(`_putServerRow`, `_noteSwitchedAway`, `_changesModeOf`), `sync_engine_detail.dart`(`_collectSwitchedAway`, `_holdHiddenItems`, `addChecklistItem`), `sync_engine_reject.dart`(`_holdText`).
- 시험: `hidden_item_test.dart` 「끊긴 채 더한 항목」 9개. 고치기 전 5개 실패(안내 없음). 나머지는 안내하지 않는 경우를 막는 시험이다. 항목 표시를 빼면 「남이 모드를 여러 번 바꿔도 한 번」이 실패하는 것을 봤다.
- 후보는 당겨오기의 트랜잭션 안에서 모은다. 처음에는 밖에서 읽어 `typing_vanished_test.dart` 의 「글 모드로 바꿈」 위젯 시험이 멈췄다(가짜 비동기에서의 DB 잠금).
- 가정: 온라인에서 더했어도 모드를 바꾼 기기가 보기 전이면 같이 알린다. 다른 기기에서 받아 알던 항목은 알리지 않는다. 내가 모드를 바꿨거나 그 항목을 지웠으면 알리지 않는다.
- 한계: 넣기를 보낸 뒤 앱이 꺼졌다 다시 켜지면(언제든) 그 항목은 알리지 않는다(더한 항목의 ID 는 메모리에 둔다). 서버 행을 받은 뒤 확인 읽기가 끊긴 채 꺼져도 같다. 안드로이드 백그라운드 당겨오기가 모드 전환을 먼저 받는 경우, 넣기가 아직 대기열에 있으면 글은 보관되고 안내는 뜨지 않는다. 앞 실행에서 이미 보낸 항목이면 백그라운드 엔진은 내가 더한 것인지 몰라 보관도 안내도 없다(글은 서버의 항목에 남는다). 고치려면 「내가 더한 항목」을 저장해야 하고 그 줄을 언제 지울지까지 새로 정해야 해서 하지 않았다. 보관 글을 볼 화면은 없다.

### 2. 로그인한 채 연 만료 재설정 링크 (4A-1)

- 만료 문구 아래에 「로그아웃한 뒤 비밀번호 찾기를 다시 해 주세요.」를 더했다. 만료가 아닌 잘못된 링크는 로그인 중이면 전처럼 `resetNeedMailGuide` 다. 로그아웃 상태, 링크 글을 보이지 않는 것, S1 거름은 그대로다.
- 바꾼 파일: `reset_password_screen.dart` `_content`, `screen_strings.dart` `resetLinkLogoutGuide`.
- 시험: `reset_password_test.dart` 2개. 고치기 전 1개 실패(나머지는 막는 시험).

### 3. 키보드·화면 읽기

- 만든 것: 목록의 할 일 줄이 Tab 포커스를 받고(파란 테두리) Enter·숫자판 Enter 로 상세가 열린다. 선택 화면의 줄은 Enter 가 누름과 같다. 줄 안의 단추에 포커스가 있으면 Enter 는 그 단추의 것이다. 밀 수 있는 줄의 `{제목} 열기` 노드에 접근성 동작 「완료」·「삭제」·「이동」이 있다. 밀기 단추와 같은 `SwipeRow._run` 을 지나므로 반복 할 일의 완료 막음, 삭제 대기와 ↶, 영구 삭제 확인, 이동 창이 같다. 노트·닫힌 할 일에는 「완료」가 없다.
- 바꾼 파일: `features/common/row_focus.dart`(새, `RowFocus`), `swipe_row.dart`(`builder` 의 셋째 인자, `_semanticsActions`), `task_row.dart`(`TaskRowTile.semanticsActions`), `list_body.dart`, `task_selection_screen.dart` `_row`.
- 마우스·터치 동작, 태그 칸, 하위 할 일 창은 바꾸지 않았다.
- 시험: 새 `row_keyboard_test.dart`. 구현 전에는 모두 실패했다. 스크롤 시험은 포커스를 옮기는 단계에서 실패한 것이라 따로, `SwipeRow` 의 `excludeFromSemantics` 를 끄면 실패하는 것을 봤다.
- 한계: 목록 아래 「완료됨」 칸의 줄은 포커스를 받지 않는다(전부터 눌러 열지 않는다). 체크 상자와 선택 원은 키보드 포커스가 없어 키보드만으로 목록에서 완료·삭제·이동하는 길은 없다(Enter 로 상세를 열어 ⋮ 를 쓴다). Flutter 웹이 사용자 정의 접근성 동작을 브라우저 화면 읽기에 내보내는지는 확인하지 않았다.

### 기기와 웹에서 볼 것 (더함)

- 두 기기: 한쪽을 끊고 항목을 더한 뒤 다른 쪽에서 글 모드로 바꾸고 다시 잇기. 앱을 껐다 켠 뒤 잇기. 안내가 한 번인지.
- 웹: 로그인한 채 만료 링크 열기의 두 줄.
- 웹: Tab 순서(줄 → 접기 단추 → 다음 줄), 테두리 모양, Enter, 상세를 닫은 뒤 포커스가 줄로 돌아오는지, 선택 화면의 Enter.
- TalkBack: 줄의 동작 목록에 「완료」·「삭제」·「이동」, 각 동작, 두 손가락 스크롤에 완료되지 않는지.
- 웹 화면 읽기(NVDA·VoiceOver): 줄의 동작이 보이는지.

### 마지막 확인

`flutter analyze` 0. `test/data test/features/task_list test/features/common test/features/task_detail test/app test/architecture` 2735개 통과(`-j 2`). `test/features/auth`·`screen_strings`·링크 시험은 2번 커밋 때 53개 통과. 전체 시험·`America/New_York`·Chrome 은 돌리지 않았다.

## 결정 뒤 고침의 검토 뒤 (2026-12-30)

- M1: 거절돼 남은(kept) 항목이 남의 전환 뒤 다시 보내져 성공하면 그때 후보에 넣어 다음 당겨오기에서 보관·안내한다 (`_noteSentItem`).
- R1: 이미 알린 가려진 항목의 글을 그 뒤에 고치거나 화면이 맡기면, 안내 없이 보관 글을 마지막 글로 바꾼다 (`_refreshHiddenText`; `renameChecklistItem`·`keepTypedItem`·`holdTypedText`).
- R2: 내 체크리스트 전환이 거절·충돌로 버려지면 그 뒤에 더한 항목은 글만 보관하고 「다른 기기에서 바뀜」을 띄우지 않는다. 전환 자체의 안내는 전과 같다 (`_holdUnderFailedSwitch`; `_revert`·`_handleRpcConflict`).
- R3: 위 1번의 한계 문장을 고쳤다.
- 로그아웃은 저장 전 글 표(`drafts()`)를 세고, 삭제 준비·확정은 대기 중(`pending`)·남은(`kept`) 줄만 본다. `held` 인 `hidden_item` 줄은 어느 쪽에도 들지 않아 코드는 바꾸지 않았다. 그 줄이 있는 채 삭제가 확정되는 시험을 더했다.
- 시험: `hidden_item_test.dart` 에 6개. 고치기 전 5개 실패(삭제 시험은 막는 시험).

## 재검토 뒤: 가려진 항목의 표시 (2026-12-30)

`hidden_item` 하나에 여러 뜻을 실어 두 길이 생겼다(N1 치던 글이 안내 없이 앞 보관 글을 덮음, N2 조용히 보관한 것이 「알림」으로 쳐짐). 뜻을 나눴다. 모두 대기열 `held` 줄의 `payload` 키이고 drift 스키마는 그대로다.

| 표시 | 붙는 때 | 뜻 | 「알림」으로 치는가 | 할 일이 체크리스트가 되면 (다시 보임) | 항목이 지워지면 |
|---|---|---|---|---|---|
| `hidden_item` | 가려진 글을 보관할 때 | 이번 가려짐의 보관 글. 그 뒤에 친 글로 바꿀 수 있다 | 아니다 | 뗀다 | 바꾸지 않는다. 친 글은 S18 길로 따로 보관·안내 |
| `hidden_told` | 「다른 기기에서 바뀜」을 띄울 때 | 이 항목은 알렸다 | 그렇다. 다시 알리지 않는다 | 남는다 | 남는다 |
| `hidden_quiet` | 내 전환이 거절·충돌로 버려져 가려질 때 | 내 탓이라 알리지 않는다 | 이번 가려짐 동안만 | 뗀다 | 남는다 (지운 항목은 후보가 아니다) |
| `held_quietly` | 위의 줄을 새로 만들 때 | 안내 없이 만든 줄 | 아니다. 같은 글이라 줄을 더하지 않아도 안내할 수 있다 | 남는다 | 남는다 |

- 안내하는 때: 가려졌고, `hidden_told`·`hidden_quiet` 가 없을 때. 되돌려 보인 뒤 남이 다시 바꾸는 것은 `hidden_told` 가 있으면 알리지 않는다(사람 결정 「같은 항목에 두 번 뜨지 않게」).
- 치던 저장 전 글은 이 표의 「알림」과 따로다. 같은 가려짐 안에서 친 글은 안내 없이 보관 글을 바꾸고(R1), 다시 보인 뒤 다시 가려졌거나 항목이 지워졌으면 앞 글을 두고 새로 보관·안내한다(S18).
- 바꾼 곳: `_keepHidden`·`_refreshHiddenText`·`_endHiddenEpisode`(`sync_engine_reject.dart`), `_holdUnderFailedSwitch`(살아 있는 항목을 모두 본다)·`switchToChecklist`, `_noteSwitchedAway`(체크리스트가 되면 가려짐을 끝냄).
- 시험: `hidden_item_test.dart` 에 7개. 고치기 전 5개 실패(되풀이 전환과 거듭 거절 시험은 전에도 통과한다). `_refreshHiddenText` 의 지워진 항목 확인을 빼면 「가려진 채 지워진 항목」 시험이 실패한다. 마지막 확인: `flutter analyze` 0, 관련 시험 2734개 통과.
