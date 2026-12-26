# 스프린트 6 연결 계획: 미리 만든 화면과 규칙을 앱에 잇기

2026-12-26. 코드·계약·SQL 을 **읽기만** 하고 썼다. 빌드, 시험, 서버 접속은 하지 않았다. 이 문서는 계약을 바꾸지 않는다. 계약과 다르면 계약이 먼저다.

- 계약: `harness/contracts/sprint-6A.md`(이하 6A), `sprint-6B.md`(6B). 화면을 이을 때 할 일 1~23번은 `sprint-6-pre` 의 `harness/contracts/sprint-6-part.md` 3장(이하 「잇기 n번」). 이 파일은 main 에 없다: `git show sprint-6-pre:harness/contracts/sprint-6-part.md`.
- 가장 조심할 것은 2장의 ⚠ 표다. 3~5장은 그 번호를 가리킨다.

## 0. 기준과 시작 전 상태

| 브랜치 | 본 커밋 | 내용 |
|---|---|---|
| `main` | `b4ae311` (코드는 `795fedb` 도 같음) | 3C 수정, 합2·합3 고침(`ac94053`·`9a9585c`) |
| `sprint-5b-wire` | `0bf2ba2` | 5A·5B 연결(`sprint-5a-wire` 포함). **아직 통과·합침 전** |
| `sprint-6-pre` | `90673bc` | 6 의 화면과 순수 규칙. 저장·동기화는 없음 |

줄 번호는 따로 적지 않으면 **main** 것이고, `[5b]` 는 `sprint-5b-wire` 것이다. 합치면 밀리므로 함수 이름으로 찾는다. 경로 앞의 `app/lib/` 는 줄였다.

**합치는 순서**: 5B 통과 → main 에 합침 → `sprint-6-pre` 합침 → 6A-1 시작 (6A P1·P2).

| 합치기 | 부딪히는 파일 (`git merge-tree` 로 확인) | 볼 것 |
|---|---|---|
| main ↔ 5b-wire | `data/sync/sync_engine.dart`, `sync_engine_detail.dart`, `sync_engine_store.dart`, `features/quick_add/quick_add.dart`, 시험 `late_rpc_response_test.dart`·`two_device_fuzz_test.dart` | 합2·합3 고침이 두 쪽에 조금 다르게 있다. main 의 E1·E2 고침과 5b 의 반복·일정 보호가 **둘 다** 남아야 한다 |
| 5b-wire ↔ 6-pre | `core/rules/policies/policies.dart` 하나 | 6-pre 가 고친 기존 파일은 이것뿐이고 나머지는 새 파일이다 |

- `features/task_detail/task_detail_view.dart` 는 **충돌 표시 없이 저절로 합쳐진다.** 5b 는 옛 모양이고(`_sendAdd` 가 없음) main 에만 E1 고침이 있다. 합친 뒤 `_sendAdd`(599)·`_returnTyped`(676)·`_returnTitle`·`ChecklistDrafts.flushes` 와 `checklist_section.dart` `_submitAdd`(247)의 `try` 가 남았는지 확인한다.
- 합친 뒤 main 과 5b 의 늦은 응답 시험을 모두 돌리고, 5b 에만 있는 `closed_record_bump_test`, `complete_repeat_conflict_test`, `schedule_conflict_test` 도 함께 통과해야 6A 를 시작한다.

## 1. 지나야 하는 보호 장치 (코드의 실제 이름)

| 장치 | 하는 일 | 위치 | 있는 곳 |
|---|---|---|---|
| 쓰기 대기열 `QueueEntry` | 로컬 먼저, 서버는 차례로. `pending`/`queueKept`/`queueHeld`. `_flushOnce` 가 **보내기 전에** `attempts` 를 올리므로 0 이면 나간 적 없음 | `sync_engine.dart` 1610 | main |
| `_applyRpcInTransaction(extra:)` | 로컬 효과와 대기열 넣기를 한 트랜잭션으로. `extra` 에 그때의 version 을 적는다 | 1498 | main |
| 적어 둔 version: `_closedVersionsKey`·`_tagVersionsKey`, `_recordedVersion`, `_raiseRecords` | 응답 뒤 「적어 둔 값 + 1」일 때만 내 것. 합2·합3 의 답 | `sync_engine_store.dart` 447·475 | main |
| `_revertItemsKey` + `_bumpSkipItems`·`_bumpReverts` | 체크 항목의 고치기 전 값과 version | `sync_engine_schedule.dart` [5b] 497·562 | 5b |
| `_isOwnRpcVersion` | 응답 version 이 내 것인가: 첫 전송이면 참, 다시 보낸 것은 `from + 1` 만 | `sync_engine_store.dart` 254 | main |
| `_bumpOwnVersion`·`_bumpLaterEdits`·`_bumpLaterTrash` | 뒤에 선 내 쓰기의 기대 version 을 `from` 인 것만 올림 | 294·271·174 | main |
| `_overlayPending`, `_applyRow` | 당겨온 행 위에 대기 중인 내 변경을 다시 입힘 | `sync_engine.dart` 3056·3015 | main (건너뛰기는 5b) |
| `_appliedKey`, `_settleSkipMask` | 응답 뒤, 대기열에서 빠지기 전의 당겨오기가 내 값을 다시 입히지 않게 | `sync_engine_schedule.dart` [5b] 26·520 | 5b |
| `_rewindCursor` | 덮어 버린 새 행을 다시 받게 커서를 되감음 | `sync_engine.dart` 2524 에서 씀 | main |
| `_storeServerRows`·`_putServerRow` | 서버 행을 로컬에 넣는 한 길. 삭제 기록과 견주고 내 대기 쓰기를 입힘 | `sync_engine_store.dart` 119·90 | main |
| `_handleRpcConflict`, `RpcGoal` | RPC 충돌. 목표는 `deletedAtSet`·`statusEquals` 둘뿐 | `sync_engine.dart` 2551·3162 | main |
| `_closesWholeTask`·`_wouldCloseSeries`·`_keepReceivedRepeatingOpen`·`_withoutClosing` | 반복 할 일이 다음 회차 없이 닫히지 않게 | [5b] `sync_engine.dart` 2378, `sync_engine_schedule.dart` 685·644·707 | 5b |
| `sameSchedule`·`_settleSchedule`·`_scheduleMoved` | 날짜·반복 묶음 견주기 | [5b] 317·412 | 5b |
| 보관·안내: `keepTypedItem`, `_holdTyped`, `SyncNoticeKind` | 진 글을 남기고 알림 | `sync_engine_detail.dart` 344, `sync_engine.dart` 934 | main |
| `_deletedHere` | 내가 지운 행의 친 글은 조용히 버림. **⚠7** | `sync_engine.dart` 582·923·1209 | main |
| 친 글 기록 `TypedJournal`·`JournalStorage` | 웹에서 닫혀도 남는 동기 기록 | `typed_journal.dart` | main |
| `SyncSession.end()`·`addEndHook`·`trackClosing` | 세션이 끝날 때 화면의 글을 내리고, 끝난 뒤 DB 를 닫음 | `app/sync_session.dart` | main |
| 삭제 대기 `UndoQueue` | ↶, 대기, 확정, `hiddenIds`, `bumpExpectedVersion` | `core/rules/undo/undo_queue.dart` | 6-pre |

## 2. ⚠ 어제오늘의 손실과 같은 모양이 생길 자리

「글·날짜가 안내 없이 덮이거나 사라짐」을 먼저, 「내 동작이 까닭 없이 취소됨」을 뒤에 두었다. 연결할 때 이 표를 한 줄씩 지운다.

### 2.1 응답의 version 을 「내 것」으로 잘못 봄

| # | 자리 | 어떻게 잃는가 | 지나야 할 보호 |
|---|---|---|---|
| **⚠1** | `_bumpLaterRpcs` (2247, [5b] 2332) | 뒤에 선 RPC 의 `p_expected_version` 을 **견주지 않고** 응답 값으로 바꾼다. 지금은 글을 쓰는 RPC 가 없어 괜찮다고 정했다(`sprint-3C-fix-sync.md` 14번 줄). 6A-2 의 완료·↶ R1 은 `p_repeat_result` 로 **날짜·규칙·체크를 쓴다.** 5b 의 막음은 `p_repeat_result` 가 **없는** 닫기와 닫힌 할 일의 건너뛰기만 거르므로 새 R1 은 그대로 지나간다. 앞 쓰기의 응답에 남의 날짜가 섞이면 낡은 계산이 그 날짜를 덮는다 | `p_repeat_result` 가 있는 R1 은 계산한 바탕 version 을 `extra` 에 적고 `_recordedVersion` 과 같은 식으로 「적은 값 + 내가 올린 수」일 때만 올린다. 아니면 두어 충돌로 보낸다. `_applyRpcResult` 와 `_applyChecklistCheckedResult` 양쪽 |
| **⚠2** | `_applyChecklistCheckedResult` (712, 뒤 RPC 올리기는 750 근처) | 반복 체크리스트의 R9 → R1. R9 는 할 일 version 을 보지 않는다. 응답의 version 을 R1 에 넣으면 6A V2 가 금지한 L11 이 그대로 난다 | 기대값 = 바탕 version + (`parentTask` 가 왔으면 1, 아니면 0). 응답이 이와 다르거나 `status`·`progress` 밖의 값이 다르면 R1 을 버리고 서버 상태 + 안내 |
| **⚠3** | 완료 R1 의 `childUpdates`·`checklistItems` | 서버가 version 없이 쓰고(`20261109120010` 186-194) **결과에 그 version 을 싣지 않는다.** 응답의 `completedChildIds` 는 닫은 하위가 아니라 **사본 ID** 다. 「다시 읽은 값 − 1」을 내 것으로 보면 합2·합3 이 다시 난다 | 보낼 때 하위·항목마다 version 을 적고 +1 일 때만 올린다. 본보기: `_closedVersionsKey`, [5b] `_revertItemsKey`·`_bumpSkipItems`. 첫 전송 직전 다시 읽기(6A D12-8)도 이 기록과 견준다 |
| **⚠4** | 6B D15(R5 뒤), D2(부모 R6 뒤 하위) | 둘 다 결과에 version 이 없어 「다시 읽어 올린다」. 계약이 가리키는 판정(6A D18 의 `_sameUserFields`)은 **내가 뒤에 고친 칸을 비교에서 빼므로** 합3 에서 남의 글을 놓친 방법이다 | 보낼 때 version 을 적고 +1 일 때만. SQL 로는 복원도, 부모 삭제로 끊기는 연결도 행마다 한 번 고친다. 트리거까지 +1 인지는 SQL 시험으로 확인한다 |
| **⚠5** | ↶ 의 R1, 마지막 회차 완료 | 사본이 없는 길은 서버가 `run_repeat_result` 뒤 원본을 **한 번 더** 고친다(`20261109120013` 77-86). ↶ 는 D12-2 대로 `status` 를 빼면 **+2**, 마지막 회차는 `task` 에 `status` 만 있으면 +2. 다시 보내면 저장된 결과가 아니라 `VERSION_CONFLICT` 가 온다. `_bumpTrashAfterLostRpc` 와 `_isOwnRpcVersion` 은 +1 만 안다 → 뒤의 삭제·수정이 거짓 충돌로 취소된다 | 올린 횟수를 적는다(`task_bump` 와 같은 식). 횟수는 SQL 시험으로 못 박는다. 마지막 회차는 `task` 에 `completed_at` 도 넣으면 한 번으로 줄어 보인다(확인 안 함) |
| **⚠6** | 메모리의 삭제 묶음 | 대기열의 R4 는 `_bumpLaterTrash` 가 올리지만 `UndoQueue` 의 묶음은 모른다. 안 올리면 내 삭제가 취소되고, 무조건 올리면 남의 글이 안내 없이 휴지통으로 간다 | `_bumpLaterTrash` 를 부르는 **모든** 곳(1969, 2311, 2335, 2362, 2449, 2505, `_store` 327·437, `_detail` 832·889)에서 같은 `from`→`to` 로 `UndoQueue.bumpExpectedVersion`. **DB 트랜잭션이 끝난 뒤** 부른다: 안에서 부르면 되돌려진 트랜잭션의 값이 남는다 |

### 2.2 지운 표시 때문에 글이 버려짐

| # | 자리 | 어떻게 잃는가 | 지나야 할 보호 |
|---|---|---|---|
| **⚠7** | `_deletedHere` (582 에서 켬, `_putServerRow` 108 에서만 풀림) | ① 대기에 넣을 때 켜면 ↶ 한 뒤 친 글이 「내가 지운 것」으로 버려진다. ② 복원(R5)이나 다른 기기의 복원을 `_applyRow` 로 받으면 풀리지 않는다(Q221, 재현됨) | **확정하는 트랜잭션에서만** 켠다. 푸는 조건은 `_putServerRow` 와 같게 한다: 서버 행의 `deleted_at` 이 비었고 **보낼 내 삭제가 없을 때만**(`_pendingDelete` 가 `none`). 이 조건으로 `_applyRow` 와 R4 를 되돌리는 길에서 풀고, 내 복원(R5)은 로컬에 반영할 때 푼다 |
| **⚠8** | 확정이 로컬 version 을 새로 읽음 | 대기 3초 사이 당겨온 남의 글을 모른 채 휴지통으로 보낸다. 지금 `deleteTask` 는 부른 순간의 version 을 읽는다 | 묶음의 `expectedVersions` 만 쓴다(D6). `deleteTask` 를 확정 함수로 그대로 부르지 않는다 |
| **⚠9** | 지우기 **전에** 이미 당겨온 남의 글 | 늦은 응답 사이 화면이 보여 주지 않은 남의 본문도 로컬 version 에 들어 있다. 충돌이 안 나고 글은 휴지통에 남지만 안내가 없다(E3, Q222) | 정해지지 않음(6장 12번) |

### 2.3 저장이 끝나기 전에 떠남

| # | 자리 | 어떻게 잃는가 | 지나야 할 보호 |
|---|---|---|---|
| **⚠10** | 상세 ⋮ 「삭제」(D20) | `_save` (1016)는 **저장 오류를 삼킨다**: `await _lastSave` 가 끝나도 저장됐다는 뜻이 아니다. `_flushItems` 는 고친 제목의 실패를 `_returnTitle` 로 넘기고 결과에 싣지 않는다. 이 둘만 기다리고 닫아 지우면 친 글이 어디에도 없다 | 저장이 됐는지를 알 수 있어야 한다. 그 저장을 6A 에서 바꿔도 되는지와 **실패했을 때 어떻게 할지는 6장 20번 답에 따른다.** 「항목 추가」는 `_sendAdd` 를 지난다(칸을 비우고 실패하면 `_returnTyped`). 한도에 걸린 false 도 실패로 센다 |
| **⚠11** | `_unbind` (374) | 닫기의 끝에서 `resendKept` 와 빈 할 일 정리를 부른다. 삭제하려는 `kept` 를 서버에 먼저 넣거나, 비어 보이는 할 일을 휴지통 없이 영구 삭제한다 | 삭제로 닫을 때는 둘 다 건너뛰는 갈래. 빈 **새** 할 일만 지금의 정리를 탄다(A105) |
| **⚠12** | 로그아웃·세션 만료·계정 전환 | 누른 로그아웃은 `logOut()` 을 지나지만 만료·전환은 `AuthGate._onUser` → `_endSession` → `SyncSession.end()` 로 바로 온다. `end()` 는 `stopSync()` 뒤 훅을 부른다. `signOut` 앞에만 확정을 두면 만료 때 삭제가 사라진다 | 두 길 모두: ① `logOut` 앞에서 `confirmAll()` + 보내기 1회 ② `addEndHook` 에 확정을 걸어 `trackClosing` 이 DB 닫기를 미룬다. 두 번 불려도 한 번만 넣는다 |
| **⚠13** | 로그아웃 뒤의 기록 지우기 | `eraseForLogout` 이 지움 세대를 올린다. 웹 탭 닫기의 확정 기록(D21)을 같은 줄에 두면 로그아웃할 때 함께 없어진다 | 확정 기록은 열쇠 앞머리를 따로 쓴다. 다시 넣을 때 사용자 ID 를 견준다 |

### 2.4 묶음과 충돌 처리

| # | 자리 | 어떻게 잃는가 | 지나야 할 보호 |
|---|---|---|---|
| **⚠14** | ↶ 의 목표 판정 | 반복 원본은 완료한 뒤에도 `open` 이다. `statusEquals('open')` 을 쓰면 **남이 고쳐서 난 충돌이 성공으로 읽히고**, 이어서 R6 이 완료 사본을 영구 삭제한다(L3·L5) | 되돌린 값을 모두 견주는 `RpcGoal` 을 새로 만든다. R6 은 그 확인 뒤에만 |
| **⚠15** | `_handleRpcConflict` 의 `effect` | 되돌릴 행을 `target`·`changed`·`deleted` 에서만 찾는다. 완료 R1 의 `changed` 에 하위·체크 항목이 빠지면 충돌 뒤 그 행이 틀린 채 남고, `inserted` 에 하위 사본이 빠지면 서버에 없는 사본이 화면에 남는다 | `inserted` = 원본 사본 + 하위 사본, `changed` = 원본·하위·옮긴 예전 사본·체크 항목 |
| **⚠16** | R4 묶음의 충돌 | 지금은 **항목 전체**를 서버 값으로 되돌린다. `_dropWritesFor` 는 `rowIds`·`task_ids` 만 고치고 `expected_versions`·`effect` 는 두므로 목표 판정이 틀린다 | D8 의 뿌리 트리 단위 빼기를 새로 만들고, 뺄 때 네 곳(`rowIds`, `task_ids`, `expected_versions`, `effect`·`target`)을 함께 고치는 함수 하나로 모은다 |
| **⚠17** | 영구 삭제 앞의 확인(6B D2) | 대기 중에 버린 당겨온 행은 커서가 이미 지나갔다. 항목에서 빼기만 하면 화면에서 영영 안 보인다 | 읽은 서버 행을 `_storeServerRows` 로 다시 넣는다. 하위·항목도 필요하면 `_rewindCursor` |
| **⚠18** | 대기 중인 완료 R1·R5 | `_overlayPending` 이 수정과 휴지통만 입혀, 남의 새 행을 당기면 옛 날짜로 돌아가거나 복원한 것이 다시 휴지통으로 간다. 그 상태의 로컬을 바탕으로 또 완료하면 낡은 값이 굳는다 | 5b 의 건너뛰기처럼 두 RPC 의 효과를 입히고, 응답 뒤에는 `_appliedKey` 로 멈춘다 |
| **⚠19** | 일괄 태그·중요도·목록 | `base` 가 이미 내 값이 덮인 로컬 값이라, 두 번째 수정이 남의 태그를 덮는다(Q211). 안내는 뜬다 | `_settleTextChain` 의 견줌을 세 필드에도(6B D18). 태그는 보낼 때가 아니라 누른 때 로컬 태그에 더한 배열이므로 남의 태그가 있으면 서버 값 + 안내 |

## 3. 6A-1 — 삭제 대기, ↶, 밀기, 선택 (6A 11장 1~5)

반복 할 일의 완료·포기는 이 단계에서 5A 의 막음을 그대로 둔다(V5).

### 3.1 고칠 파일과 함수

| 파일 | 함수·위젯 | 할 일 |
|---|---|---|
| `app/sync_session.dart` | `SyncSession`, `end`, `dispose` | `UndoQueue` 를 세션에 하나(잇기 10). `clock`·`scheduler` 를 넘긴다. 끝 훅에서 확정(⚠12) |
| `features/settings/logout.dart`, `app/auth_gate.dart` | `logOut`, `_endSession` | `signOut` 앞에 `confirmAll()` 과 보내기 1회. 실패·시간 초과는 로그아웃을 막지 않는다 |
| `data/sync/sync_engine.dart` | `deleteTask` 555 | 두 부분으로 나눈다: 묶음 만들기(쓰지 않음)와 확정. 확정은 ID 여럿과 version 을 받는다. 빈 할 일 정리는 지금 길 그대로 |
| 〃 | `_handleRpcConflict` 2551, `queueTrashTasks` 의 보내기 갈래 | D8: 뿌리 트리 빼기, 한 번 다시 보내기, `NOT_FOUND` 빼기 (⚠16) |
| 〃 | `completeTask` 711, `reopenTask` 782 | 포기(`abandoned`)와 여러 개를 더한다. **「취소 완료」의 ↶ 는 이 둘로 할 수 없다**: `reopenTask` 는 `open` 이라 서버가 완료 시각을 비우고, `completeTask` 는 열린 자손까지 닫고 완료 시각을 지금으로 한다. 원래 상태와 원래 `p_completed_at` 을 싣고 `p_completed_child_ids` 를 **넣지 않는** R1 을 따로 만든다(D11). 5b 의 `_closesWholeTask` 는 이런 R1 도 반복이면 막는다: 닫힌 반복 원본을 섞었을 때를 시험한다 |
| `data/sync/sync_engine_reject.dart` | `_dropWritesFor` 127, `_deleteKept` 303 | 부분 빼기 고침, 확정 때 `kept` 다시 판정(D7) |
| `data/sync/sync_engine_store.dart` | `_bumpLaterTrash` 174, `_putServerRow` 90 | 묶음에 알리는 콜백(⚠6), `_deletedHere` 풀기(⚠7) |
| `features/menu/menu_data.dart`, `core/rules/list_rules/menu_model.dart`, `list_view.dart` | `MenuModel`, `tasksOfTarget` 410, `buildMenu` 532, `buildListView` 236 | `hiddenIds` 를 뺀다. 규칙은 `smartCommon(pendingDeleteIds:)` 만 받게 돼 있고 부르는 쪽이 **아무도 넘기지 않는다.** `MenuInputs` 에 한 번 넣어 목록·개수·완료 칸이 같이 빠지게 한다 |
| `core/rules/list_rules/parent_candidates.dart` | `parentCandidates` 64 | 대기 ID 를 뺀다 |
| `features/task_list/inbox_screen.dart` | `_complete` 120, `_reopen` 160 ([5b]), `_completeNoticeTimer`, `_TaskRowActions` | 타이머를 `UndoQueue.applied` 로. 행의 임시 삭제 단추를 없앤다 |
| 〃 | `_ListOptionsButton` ([5b] 476) | `OverflowMenuButton(listOptionEntries)` (잇기 6) |
| `features/task_list/list_body.dart` | 할 일 줄 | `SwipeRow` 로 감싸고 **가장 바깥에** 할 일 ID key. 끌기와 길게 누르기는 `judgeLongPress` 로 나눔 |
| `features/task_detail/task_detail_view.dart` | `_openMoreInner`, `_unbind`, `_leaveAll`, 이동 창 | ⋮ 「계획 취소」·「삭제」(⚠10·⚠11), `showMoveSheet` |
| `app/home_shell.dart` | 화면 틀 | `UndoButtonLayer`, `listLeft()`/`listShown()` |

### 3.2 `sprint-6-pre` 에서 다시 쓸 것

`UndoQueue`·`PendingDelete`·`AppliedChange`·`leavesList`·`needsDeleteConfirm`, `deleteTreeOf`·`deleteConfirmCount`, `SwipeRow`·`SwipeRowGroup`·`swipe_judge.dart`, `TaskSelectionScreen`·`selection.dart`(`planStatusToggle`), `UndoButtonLayer`, `showMoveSheet`·`move_order.dart`, `listOptionEntries`, `detailStatusEntries`, `confirmBulkDelete`, `policies.dart` 추가분. 시험은 `test/core/rules/undo/`·`swipe/`·`selection/` 와 `test/features/common/` 에 있다.

지킬 약속: `onAction(delete)` 이 두 번 와도 묶음은 하나(`UndoQueue.delete` 가 false), 창을 닫은 뒤 **지금 행으로 다시** 거르기, `listShown()` 을 빠뜨리면 다음 `listLeft()` 가 무시됨. 전체 화면 상세에서 지울 때는 **닫힘 → `listShown()` → `delete()`** 순서.

### 3.3 새로 만들 것

- 저장 경로: 묶음 → 로컬 휴지통 + R4 하나(자손까지 `task_ids`·`expected_versions`·`rowIds`), `detach` 행의 연결 끊기, D8 의 부분 재전송.
- 웹 확정 기록(D21): `JournalStorage` 위의 새 열쇠(⚠13), 다음 실행에서 `whenGone` 으로 다시 넣기. 이미 대기열에 있으면 건너뛴다.
- 「안내 끔」 삭제(A26): 대기열을 거치지 않고 R6 `p_skip_trash` 를 부르는 함수. 지금 그 인자를 쓰는 곳은 `_deleteKept` 뿐이다. 부르는 화면은 두지 않는다.
- `policies.dart` 의 로그아웃 보내기 상한.
- 일괄 완료·이동·삭제: 할 일마다 항목 하나(D9·D10).
- 일반 목록의 옅은 완료 줄, 하위 그림, 체크리스트 줄(A93~A95): `sprint-6-part.md` 5장에 「만들지 않음」으로 적혀 있다.
- 외래 키 인덱스 3개의 마이그레이션과 `supabase/tests/15_…`. 서버2 는 SQL 과 되돌리는 방법을 사람이 승인하기 전에는 `supabase/migrations/` 에 넣지 않는다(6B 15장).

### 3.4 먼저 만들 실패 시험

「지금」 = 합친 뒤의 코드에서 실패해야 한다. 「뺌」 = 막는 코드를 넣기 전이나 그 부분만 뺀 실행에서 실패해야 한다(V1). 로그는 `harness/checks/artifacts/`.

| 시험 파일 (`app/test/`) | 시험 이름 | 무엇이 실패해야 하는가 | 종류 |
|---|---|---|---|
| `data/sync/delete_queue_test.dart` | §5.11.7 지우고 대기하는 동안 로컬 행과 대기열이 그대로다 | 지금은 `deleteTask` 가 바로 `deleted_at` 과 R4 를 쓴다 | 지금 |
| 〃 | §5.11.7 하위가 있는 부모를 지우면 자손도 감춰지고 R4 에 함께 간다 | 지금은 `task_ids` 가 자기 하나 | 지금 |
| 〃 | 00 §8.5 ↶ 한 뒤 친 글은 남이 영구 삭제해도 보관된다 | 묶음을 만들 때 `_deletedHere` 를 켜면 버려진다 (⚠7) | 뺌 |
| 〃 | 00 §8.3 대기 중 내 저장이 성공해도 삭제가 취소되지 않는다 | `bumpExpectedVersion` 을 안 부르면 충돌 (⚠6) | 뺌 |
| 〃 | 00 §8.3 대기 중 당겨온 남의 본문이 있으면 삭제하지 않고 안내한다 | 확정이 version 을 새로 읽으면 남의 글이 휴지통 (⚠8) | 뺌 |
| 〃 | 00 §8.5 로그아웃·세션 만료 어느 쪽이든 모든 묶음이 대기열에 들어간다 | 만료 길에서 삭제가 사라짐 (⚠12) | 뺌 |
| 〃 | 00 §8.5 웹 탭이 대기열 쓰기 전에 닫혀도 다음 실행이 같은 version 으로 넣는다 | 기록이 없으면 삭제가 사라짐. 로그아웃 뒤에도 본다 (⚠13) | 뺌 |
| `data/sync/delete_conflict_test.dart` | 00 §8.3 셋을 지웠는데 하나를 남이 고쳤으면 그 트리만 남는다 | 항목 전체가 취소된다 (⚠16) | 뺌 |
| 〃 | 00 §8.3 묶음 하나가 영구 삭제됐으면 나머지는 휴지통에 간다 | `NOT_FOUND` 로 전부 되돌아감 | 뺌 |
| 〃 | 00 §8.3 서버에 없는 하위는 부모를 지워도 남는다 (손자 포함) | 지금은 바로 아래만 본다 | 지금 |
| `features/task_detail/delete_from_detail_test.dart` | §5.11.7 상세에서 지울 때 저장이 실패해도 친 글을 잃지 않는다 (어떻게 남길지는 6장 20번) | `_lastSave` 만 기다리면 닫히고 글이 없음 (⚠10) | 뺌 |
| 〃 | §5.11.7 「항목 추가」에 친 글이 있는 채 삭제하고 ↶ 하면 항목이 있다 | 칸을 먼저 비우고 지우면 없음 (⚠10) | 뺌 |
| 〃 | 00 §8.3 서버에 없는 할 일을 상세에서 지우면 넣기 요청이 0 이다 | `_unbind` 의 `resendKept` 가 넣음 (⚠11) | 뺌 |
| `data/sync/status_change_test.dart` | §5.11.6 일괄로 뒤집고 ↶ 하면 완료였던 것은 원래 완료 시각으로 돌아간다 | 그런 길이 없다 | 지금 |
| 〃 | §5.11.6 「취소 완료」를 ↶ 해도 그 할 일의 열린 하위는 열려 있다 | `completeTask` 로 되돌리면 하위가 닫힌다 | 뺌 |
| 〃 | 00 §8.3 일괄 작업에서 하나가 충돌하면 그 할 일만 서버 값이고 나머지는 남는다 (A37) | 묶음을 항목 하나로 보내면 모두 되돌아감 | 뺌 |
| 〃 | §5.11.7 「안내 끔」 삭제는 대기 없이 R6 를 부른다 (A26) | 저장 경로가 없다 | 지금 |
| `data/sync/content_clear_test.dart` | §5.4 체크리스트로 바꾼 뒤 본문 비우기가 늦어도 남의 본문이 남는다 (A120) | main 에서 이미 고쳤다: 회귀. 실패 로그는 6장 2번 | 회귀 |
| `data/sync/lost_response_test.dart` | 00 §8.3 하위를 함께 닫은 완료의 답을 잃어도 남의 제목이 남는다 (A121 의 반복 아닌 부분) | 위와 같음 | 회귀 |
| `supabase/tests/15_…` | 00 §5.2 R1 `open`·마지막 회차가 version 을 몇 번 올리고 완료 시각이 비는가 | 실패 시험이 아니라 확인. **6A 11장 1단계의 일**이고 6A-2 가 이 횟수를 쓴다 (⚠5) | 확인 |
| `features/task_list/swipe_test.dart` | §5.11.6 단추를 연 줄이 빠져도 다음 할 일의 단추가 열려 있지 않다 | key 가 안쪽에 있으면 옮겨 감 | 뺌 |
| `features/task_list/selection_test.dart` | §5.11.7 확인 창이 떠 있는 사이 빠진 할 일은 지우지 않는다 | 창 앞의 ID 를 보냄 | 뺌 |

### 3.5 네 상황에서 지나는 길

| 상황 | 지나는 보호 |
|---|---|
| 늦은 응답 | `_bumpLaterTrash` + `UndoQueue.bumpExpectedVersion`, `from` 이 같은 것만 (⚠6). 일괄 완료는 할 일마다 `_closedVersionsKey` |
| 오프라인 | 확정 = 로컬 반영 + `queueTrashTasks`. 복구 뒤 지울 때의 version 으로 견줌 (⚠8). 완료는 누른 때의 `p_completed_at` |
| 다시 켬 | 묶음은 메모리라 사라지고 할 일은 남는다(A15). 웹은 D21 기록만 다시 넣는다. 확정된 것은 대기열에 있다. `_deletedHere` 도 메모리라 다시 켠 뒤에는 비어 있다 |
| 두 기기 | 충돌한 트리만 서버 값 + `changedElsewhere`. 확정 뒤 다른 기기가 복원하면 `_deletedHere` 를 푼다 (⚠7) |

## 4. 6A-2 — 반복 완료·되돌리기, 반복 체크리스트, 오늘 완료 칸 (6A 11장 7~10)

시작 전에 필요한 것: 사람의 「go」, 원본 캡처와 A25·ITEM-203 의 전/후 확인(6A 592줄), 10단계는 5C 통과(P4).

### 4.1 고칠 파일과 함수

| 파일 | 함수 | 할 일 |
|---|---|---|
| `core/rules/recurrence/complete.dart` | `completeRepeating` 56 | ① 결A5: 밀린 `COUNT`≥2 는 오늘 이후 첫 발생일 ② 마지막 회차 갈래가 완료 사본이 아닌 하위를 **모두** 닫는다: 반복 하위(와 그 아래)를 남기지 않고(§5.9.7 3), 이미 완료·포기한 하위의 완료 시각도 지금으로 덮는다 ③ 하위 사본의 부모가 모두 원본 사본이라 손자를 넘기면 한 층으로 펴진다(6장 11번). `past_cycles.dart` 81(지난 회차 모두 완료)도 이 함수를 부른다: `past_cycles_test.dart` 가 함께 통과해야 한다 |
| `data/sync/sync_engine.dart` | `completeTask` 711 의 반복 갈래(지금 빈 목록 반환) | `completeRepeating` 결과 → `repeat_result`. 로컬 효과와 대기열을 한 트랜잭션으로 (⚠3·⚠15) |
| 〃 [5b] | `_closesWholeTask` 2378, `_wouldCloseSeries`, `_keepReceivedRepeatingOpen` | 그대로 둔다. 마지막 회차도 `p_repeat_result` 를 실어야 막히지 않는다 |
| 〃 | `_bumpLaterRpcs`, `_applyRpcResult`, `_bumpTrashAfterLostRpc`, `_handleRpcConflict`, `RpcGoal`, `_overlayPending` | ⚠1·⚠5·⚠14·⚠15·⚠18 |
| `data/sync/sync_engine_detail.dart` | `setChecklistItemChecked` 393(반복이면 자동 완료 안 함), `_applyChecklistCheckedResult` 712 | R9 는 체크만, 이어서 R1 (⚠2) |
| `data/sync/sync_engine_schedule.dart` [5b] | `_settleSchedule`, `_scheduleMoved`, `_isScheduleEdit` | 새 R1 도 날짜 묶음을 쓰는 쓰기로 센다. 안 세면 앞뒤의 날짜 수정과 섞인다 |
| `features/task_list/inbox_screen.dart` [5b] | `_showRepeatBlocked`, `_RepeatBlockedLine` | 5A 의 막음 문구와 흐린 체크 상자를 없앤다 (A38) |
| `core/rules/list_rules/completed_section.dart`, `list_view.dart` | 오늘 완료 칸 | 규칙은 이미 포기를 넣는다(33행). 화면까지 오는지와 오늘 목록 체크 항목 줄의 체크(6A 4장 7) |

### 4.2 다시 쓸 것 / 새로 만들 것

- 다시 쓸 것: `completeRepeating`(고친 뒤), `removeOccurrence`, `edit_scope.dart` 의 삭제 갈래(`alsoPendingDelete`), 원격 `Rpc.setTaskStatus(repeatResult:)`·`applyRepeatScope`(이미 있음), 5b 의 `saveSchedule`·`skipRepeat` 와 견주기 함수, `UndoQueue.applied(AppliedKind.complete/occurrenceDelete)`.
- 새로 만들 것:
  - **되돌리기 저장 경로**(D12). `attempts` 가 0 이면 같은 트랜잭션에서 완료를 빼고 완료가 바꾼 칸만 되돌린다. 아니면 R1(`open`) → R6(`p_skip_trash`) 을 짝으로 적어 둔다.
  - 짝의 관계: 완료가 실패하면 되돌리기도 버리고(D12-4), R1 이 확인되지 않으면 R6 을 버린다(D12-3).
  - 첫 전송 직전의 하위·체크 항목 다시 읽기(D12-8), 모든 칸을 견주는 목표.
  - 반복 「이 회차만」·「이 회차와 이후」 삭제의 저장 경로(화면은 7).
- 완료 사본의 정렬 값은 `completedInstance` 에 넣어 보낸다: `make_instance` 는 원본 행을 그대로 복제한다(§5.9.7 은 「새 정렬 값」).

### 4.3 먼저 만들 실패 시험

| 시험 파일 | 시험 이름 | 무엇이 실패해야 하는가 | 종류 |
|---|---|---|---|
| `core/rules/recurrence/complete_overdue_test.dart` | §5.9.4 매일 COUNT=3 이 열흘 밀렸을 때 완료하면 오늘로 옮기고 COUNT=2 | 지금은 바로 닫힌다 | 지금 |
| `core/rules/recurrence/complete_test.dart` | §5.9.7 마지막 회차를 완료해도 반복 하위와 그 아래는 열려 있다 | 지금 규칙은 모두 닫는다 | 지금 |
| 〃 | §5.9.7 마지막 회차를 완료해도 이미 끝난 하위의 완료 시각은 그대로다 | 지금 규칙은 완료 시각을 덮는다 | 지금 |
| `data/sync/repeat_complete_test.dart` | §5.9.7 10-21 회차를 완료하면 원본 10-28 과 사본 하나 | 지금은 아무 일도 없다 | 지금 |
| 〃 | 00 §8.3 앞 저장의 응답에 남의 날짜가 섞이면 완료를 보내지 않는다 | 남의 날짜가 덮인다 (⚠1) | 뺌 |
| 〃 | 00 §8.3 완료의 응답이 늦는 사이 남이 하위 제목을 고치면 내 뒤 수정이 그 글을 덮지 않는다 | 다시 읽은 값 − 1 로 보면 덮는다 (⚠3) | 뺌 |
| 〃 | 00 §8.3 보내기 전에 남이 하위 날짜나 체크를 바꿨으면 그 값이 남는다 (완료·↶) | 서버가 version 없이 쓴다 (L14) | 지금(서버), 뺌(앱) |
| 〃 | 00 §8.2 완료가 대기 중일 때 당겨와도 원본이 옛 날짜로 돌아가지 않는다 | `_overlayPending` 이 입히지 않음 (⚠18) | 뺌 |
| 〃 | 00 §8.3 완료가 충돌하면 하위와 체크가 서버 값이고 사본이 없다 | `effect` 에 빠지면 남는다 (⚠15) | 뺌 |
| `data/sync/checklist_check_test.dart` | §5.5 마지막 항목을 체크하는 사이 남이 시작 날짜를 바꾸면 그 날짜가 남는다 (진행률이 바뀔 때·안 바뀔 때) | 응답 version 을 쓰면 덮는다 (⚠2) | 뺌 |
| `data/sync/repeat_undo_test.dart` | §5.9.7 ↶ 의 R1 이 충돌하면 사본을 지우지 않는다 | `open` 만 보면 R6 이 나가 완료 기록이 영구 삭제 (⚠14) | 뺌 |
| 〃 | §5.9.7 답을 잃은 완료를 ↶ 하면 서버도 완료 전 값이다 (마지막 회차 포함) | 대기열에서 빼면 서버만 완료 | 뺌 |
| 〃 | 00 §8.3 ↶ 의 답을 잃은 뒤 이어서 지워도 삭제가 취소되지 않는다 | +1 로 보면 거짓 충돌 (⚠5) | 뺌 |
| 〃 | §5.9.7 옮겨 온 앞 회차의 하위 사본은 ↶ 뒤 원래 부모에 있다 | 연결이 끊김 (L6) | 뺌 |
| 〃 | 00 §8.3 남이 고친 완료 사본은 ↶ 가 지우지 않는다 | 영구 삭제 (L7) | 뺌 |
| `data/sync/lost_response_test.dart` | 00 §8.3 반복 완료의 답을 잃은 뒤 남이 고친 제목이 내 뒤 수정에 덮이지 않는다 | L2 의 반복 부분 | 뺌 |
| `data/sync/repeat_delete_test.dart` | §5.9.8 「이 회차만」 삭제 뒤 ↶ 하면 원래 제외 날짜로 돌아온다 | 저장 경로가 없다 | 지금 |

### 4.4 네 상황에서 지나는 길

| 상황 | 지나는 보호 |
|---|---|
| 늦은 응답 | 원본: 바탕 version 과 올린 횟수(⚠1·⚠5). 하위·항목: 보낼 때 적은 version(⚠3). 응답 뒤 `_appliedKey`(⚠18). 응답을 기다리는 중의 ↶ 는 `attempts` 가 1 이상이라 뒤에 선다 |
| 오프라인 | 누른 때의 계산을 그대로 보내고 다시 계산하지 않는다. 완료 → ↶ 는 `attempts` 0 이면 흔적 없이 지워진다 |
| 다시 켬 | 짝 관계, 적은 version, 되돌릴 값은 **모두 `payload` 에** 둔다. `UndoQueue` 는 비어 ↶ 단추는 없다. 같은 사본 ID 로 다시 보내 한 번만 반영된다 |
| 두 기기 | 둘이 같은 회차를 완료하면 늦은 쪽은 충돌 → 서버 상태 + 안내, 로컬 사본 삭제. 날짜 묶음은 `sameSchedule` |

## 5. 6B — 휴지통, 완료·계획 취소 목록, 영구 삭제, 첨부 삭제

### 5.1 고칠 파일과 함수

| 파일 | 함수 | 할 일 |
|---|---|---|
| `features/menu/menu_data.dart`, `menu_panel.dart`, `core/rules/list_rules/menu_model.dart` | `buildMenu` 532, `MenuTarget` | 「완료」·「휴지통」 줄은 늘, 「계획 취소」 줄은 있을 때만 (결B10) |
| `app/home_shell.dart` | 화면 고르기 | `TrashScreen`, `ClosedListScreen` 둘. `ClosedListController` 는 세션에 두고 로그아웃 때 버린다. 두 화면에도 `UndoButtonLayer` |
| `data/sync/sync_engine.dart` | 새 `restoreTasks`·`purgeTasks`; `_handleRpcConflict`, `RpcGoal`, `_overlayPending`, `_applyRow` | D1~D5·D14~D16 (⚠4·⚠7·⚠17·⚠18) |
| 〃 | `_settleTextChain` 2080 | D18 (⚠19) |
| `data/sync/sync_engine_reject.dart` | `_rejectedRpc` 770, `_handleRejected` 385 | R5·R6 의 거절 갈래 |
| `data/sync/sync_engine_store.dart` 와 넣기 갈래 | 넣기 보내기 전 | D9: `attempts`≥1 인 넣기는 삭제 기록을 먼저 본다. 이 확인이 지금 있는지는 확인 안 함 |
| `data/sync/sync_engine_attachment.dart` | `_compensateAttachment` 442, `_removeObjectQuietly` 460 | 첨부 `deleted_at`, 올리는 중 취소 (D11) |
| `features/common/permanent_delete_dialog.dart` | `confirmPermanentDelete` | `confirmPurge` 로 바꾼다. 부르는 곳과 3C 시험(F17·K16·K17)도 |
| `features/task_detail/attachment_section.dart` | 첨부 줄 | 길게 누르기·오른쪽 클릭 → `confirmAttachmentDelete` |

### 5.2 다시 쓸 것 / 새로 만들 것

- 다시 쓸 것: `TrashScreen`, `ClosedListScreen`·`ClosedListController`, `planRestore`·`RestorePlan`, `trash_list.dart`, `completed_filter.dart`·`completed_groups.dart`, `bulk_edit_dialogs.dart`, `confirmEmptyTrash`·`confirmPurge`·`confirmAttachmentDelete`. 원격 `restoreTasks`·`purgeTasks` 와 `removeAttachmentObjects`(`supabase_remote.dart` 58)는 이미 있다.
- `TrashScreen.tasks` 에는 휴지통이 **아닌** 할 일도 넘긴다(서버가 살아 있는 중간 할 일을 거쳐 내려간다). `completedAtUtc` 를 넘기고, 읽는 중에는 `tasks: null`.
- 새로 만들 것: R5·R6 의 대기열 항목, 확인 순간의 ID+version 과 첨부 경로 담기, 깊은 하위부터 나눠 보내기, 보내기 직전 확인(뺀 행 다시 넣기), 「`deleted_at` 이 빔」 목표, 할 일마다 만드는 일괄 태그·중요도·이동·완료 시각.
- 서버2: `p_expected_versions`·`skippedIds`. 사람이 SQL 과 되돌리는 방법을 승인한 뒤에만 `supabase/migrations/` 에 넣는다.

### 5.3 먼저 만들 실패 시험

| 시험 파일 (`data/sync/` 등) | 시험 이름 | 무엇이 실패해야 하는가 | 종류 |
|---|---|---|---|
| `purge_test.dart` | §5.11.8 오프라인에서 비운 뒤 남이 복원·수정·다시 지운 것은 지우지 않는다 | 못 본 글이 **영구 삭제** (손4) | 지금(서버), 뺌(앱) |
| 〃 | §5.11.8 앞의 삭제가 취소된 할 일은 비우기에서 빠지고 바로 보인다 | 묶음 전체 `VALIDATION`, 또는 숨은 채 (손5·손6, ⚠17) | 뺌 |
| 〃 | §5.11.8 부모와 하위를 나눠 비워도 하위가 남지 않는다 | 부모 먼저면 하위 version 이 올라 남음 (손11) | 뺌 |
| 〃 | 00 §8.3 부모를 영구 삭제한 응답이 늦는 사이 남이 고친 하위는 뒤의 영구 삭제에서 빠진다 | 다시 읽은 값을 그대로 쓰면 지움 (⚠4) | 뺌 |
| 〃 | §5.11.8 응답을 잃어도 첨부 파일이 지워진다. 뺀 할 일의 파일은 남는다 | 경로를 모름 (D4) | 뺌 |
| `restore_test.dart` | 00 §8.2 복원이 대기 중일 때 당겨와도 휴지통으로 돌아가지 않는다 | 다시 입히지 않음 (손8, ⚠18) | 뺌 |
| 〃 | 00 §8.3 복원 → 완료·삭제를 오프라인에서 해도 취소되지 않는다. 그 사이 남의 글이 있으면 안내한다 | 앞: 낡은 version (손9). 뒤: 남의 글을 품고 올림 (⚠4) | 뺌 |
| 〃 | 00 §8.3 복원한 할 일에 친 글은 남이 영구 삭제해도 보관된다 (내 복원·남의 복원) | `_deletedHere` 가 남아 버려짐 (Q221·A145, ⚠7). 남의 복원 쪽은 지금 코드에서 실패 | 지금 / 뺌 |
| 〃 | §5.11.8 원래 목록이 보관 목록이면 복원하지 않는다 (보내기 직전에 보관된 것도) | 서버는 보관 목록으로 돌려놓음 (손10) | 지금(서버), 뺌(앱) |
| 〃 | §5.11.8 복원의 답을 잃고 다시 보내면 안내 없이 끝난다 | 목표 판정에 「빔」이 없음 (D14) | 뺌 |
| `bulk_edit_test.dart` | 00 §8.3 태그를 두 번 더한 사이 남이 바꾼 태그가 남는다 (중요도·목록도) | 둘째 값이 덮음 (Q211, ⚠19) | 지금 |
| 〃 | 00 §8.3 서버에 없는 할 일이 섞인 일괄 작업 뒤에도 그 글이 남는다 | `NOT_FOUND` 로 되돌리면 사라짐 (손3) | 뺌 |
| `attachment_delete_test.dart` | §5.8 올리는 중인 첨부를 지우면 올라가지 않는다 | 저장 경로가 없음 | 지금 |
| `features/trash/trash_screen_test.dart` | §5.11.8 확인 창이 떠 있는 사이 복원된 할 일은 영구 삭제 요청에 없다 | 창 앞의 ID 를 보냄 | 뺌 |
| `supabase/tests/09_rpc_trash.sql` | 00 §5.2 R6 version 이 다르거나 키가 없는 ID 는 지우지 않고 `skippedIds` (V3 ①~④) | 지금 서버는 그런 인자가 없다 | 지금 |

### 5.4 네 상황에서 지나는 길

| 상황 | 지나는 보호 |
|---|---|
| 늦은 응답 | 적어 둔 version +1 (⚠4). R5 뒤의 수정은 version 충돌로 가서 필드로 견줌 |
| 오프라인 | 비우기·영구 삭제는 **되돌릴 수 없으므로** 보내기 직전에 「아직 휴지통 + 적은 version」을 다시 본다. 읽지 못하면 보내지 않고 대기열에 둔다 |
| 다시 켬 | 확인한 순간의 ID·version·첨부 경로가 `payload` 에 있어야 한다. 완료 목록의 필터·선택은 메모리라 비워진다 |
| 두 기기 | `skippedIds` 와 앱에서 뺀 행은 서버 값으로 다시 보이고 안내. 남의 복원을 받으면 `_deletedHere` 를 푼다 (⚠7) |

## 6. 어긋나는 것 (여기서 정하지 않는다)

| # | 무엇이 어긋나는가 | 근거 | 누가 무엇을 정하나 | 막는 범위 |
|---|---|---|---|---|
| 1 | 6A D18 과 6B D15 는 남의 변경을 `_sameUserFields` 로 가리라 한다. 합3 에서 이 판정만으로는 남의 글을 놓쳤고, main 은 적어 둔 version 방식으로 바뀌었다 | 6A 150, 6B 116, `9a9585c`, `sync_engine_store.dart` 202·333 | 평가자: 적어 둔 version 방식이 D18·D15 를 만족하는지 | 6A-2, 6B 1단계 |
| 2 | V1 은 L1·L2 를 「지금」 줄로 보고 고치기 전 실패 로그를 요구한다. L1(본문 비우기)과 L2 의 하위 부분은 main 에서 이미 고쳐졌고, L2 의 반복 부분은 아직 길이 없다 | 6A 353·354·532, `3bc16a4`, `ac94053` | 평가자: 회귀 시험 통과로 볼지, 고침을 뺀 실행 로그를 받을지 | A120·A121 |
| 3 | 6A P5 와 126·368·553 줄은 Q210 을 「열림」으로 적는다. main 에서는 고쳐졌다 | `task_detail_view.dart` `_save` 1016 | 평가자: 낡은 줄 표시 | 없음 |
| 4 | `sprint-6-before-after.md` 머리글은 「아직 적용하지 않았다」인데, 본 줄들은 `c4cde0d` 로 적용돼 있다(V4 ①~⑤, W4 포함). ITEM-185·193 의 설명 글에는 옛 안내 줄 문장이 남아 있다 | `docs/B-flutter.md` 191, 00 156·158·159·229, spec 719 | 오케스트레이터: 머리글. 사람: 두 설명 | 없음. V4·W4 는 풀린 것으로 보인다 |
| 5 | 서버2: 6A 2.3 은 「승인 필요」, 6B 15장은 조건부 승인 | 6A 62-66, 6B 468 | 사람: SQL 과 되돌리는 방법 승인. 어느 단계에서 반영할지(6A 1단계 또는 6B) | A117 의 SQL, A142 |
| 6 | W2 는 「앱은 늘 모든 ID 의 version 을 보낸다」. 빈 할 일 정리(`purgeEmptyTask`)와 서버에 간 적 있는 `kept` 지우기(`_deleteKept`)는 지금 version 을 보내지 않고, `kept` 는 서버 version 을 모를 수 있다. V3 ② 는 두 모드에도 같은 규칙이다 | 6B 423, `sync_engine.dart` 614, `sync_engine_reject.dart` 303 | 평가자: 두 길은 인자를 안 보내도 되는지 | 6B 의 서버2 |
| 7 | 결A14 「실패한 개수를 안내한다」의 문구·모양이 없고, D9·A37 은 할 일마다 안내한다. 할 일마다 대기열 항목이라 결과가 한 번에 모이지도 않는다 | 6A 587·141·259, `sync_notice.dart` | 사람: 문구, 언제 세는지(오프라인이면 복구 뒤) | 6A-1 일괄 |
| 8 | 결A14 「↶ 는 묶음 전체」인데 일부가 이미 충돌로 서버 값이 됐을 때가 없다. 그대로 되돌리면 남의 상태를 바꾼다 | 6A 587, D11 | 평가자: 실패한 것을 빼는지 | 6A-1 일괄 |
| 9 | 6A-1 에서 반복이 섞인 일괄 완료: V5 는 반복의 막음을 유지하라 하지만 보통 할 일은 완료하고 반복만 안내하는지가 없다 | 6A 536, A109 | 평가자 | 6A-1 일괄 |
| 10 | A25 「확정 때 R4」·ITEM-203·`deleteFromThisAndFutureAlsoTrashesTask` 는 「앞의 미완료 회차는 남긴다」와 반대다 | 6A 237·590·592, `policies.dart` 302, 00 §8.5 | 사람: 캡처 뒤 전/후 확인 | 6A-2 전체(시작 조건) |
| 11 | 반복 완료 때 **손자**의 자리. §5.9.7 은 「하위 할 일마다 … 부모를 원본의 완료 사본으로」라고만 하고, `completeRepeating` 은 넘긴 하위를 모두 한 층에 붙인다. 마지막 회차는 자손 전체를 말한다 | spec §5.9.7, `complete.dart` 56-190 | 사람 또는 평가자: 바로 아래만인지, 층을 지키는지 | 6A-2 A41 |
| 12 | Q222: 못 본 남의 글이 있는 할 일을 지울 때 안내할지. 6A·6B 어디에도 기준이 없다 | `open-questions.md` 230 | 사람 | 6A-1 의 확정 또는 6B |
| 13 | Q215(체크 항목은 내 글이 이김), Q220(글 모드에 남은 항목 안내·보관), Q223 ①(완료 취소)을 어느 단계에서 할지 없다. 6A 598 은 Q220 을 한계로 적는다 | 6A 589·591, `open-questions.md` 223·228·231 | 사람: 6A-1 시작 때 | 그 단계의 범위 |
| 14 | 결A9·A25 의 되돌리기: ↶ 를 누르기 전에 다른 기기가 제외 날짜·끝 날짜를 바꿨을 때가 없다(원래 값을 다시 쓰면 덮는다). 00 §8.3 으로는 묶음 전체가 서버 값이다 | 6A 237, 00 §8.5·§8.3 | 평가자: 충돌로 판정한다고 적을지 | 6A-2 8단계 |
| 15 | R4 는 반복 할 일의 제외 날짜를 비운다. 6B 의 복원은 되돌려 주지 않아 **건너뛴 날이 다시 나타난다.** 6B 에 적혀 있지 않다 | `20261109120011` 40-46·61-118, A24 | 사람: 한계로 둘지, 서버를 바꿀지 | 6B 복원 |
| 16 | A65 「더보기 줄은 흐리고」와 사람이 바꾼 결B7(진한 글자) | 6B 167, `trashEmptySelectionMoreLooksEnabled`(6-pre) | 평가자: A65 고침 | 6B 화면 판정 |
| 17 | 6B 선행 「6A 통과」가 6A-1 만인지 6A-2 까지인지. 6B 의 취소 완료·계획 취소 목록은 반복 사본이 있어야 다 볼 수 있다. A50 은 5C 를 기다린다 | 6B 8, 6A P4·나눔 | 사람 | 6B 시작 |
| 18 | 5b 의 `_closesWholeTask` 는 `p_repeat_result` 가 없는 닫기를 막는다. D10 의 「반복은 `repeat_result` 를 실은 R1」과 맞지만, 서버에서 반복이 **아닌** 할 일에 실으면 `VALIDATION` 이다. 남이 반복을 지운 경우는 version 충돌이 먼저라 괜찮고, 내 대기 중인 반복 지우기 뒤의 완료는 어느 모양인지 없다 | [5b] `sync_engine.dart` 2378, `20261109120013` 70 부근 | 개발자가 시험으로, 어긋나면 평가자 | 6A-2 |
| 19 | 5b 에 남은 것: 지운 하위가 응답 뒤 되살아남(합5), 뒤처진 기록 때문에 거짓 충돌(합9). 6A 는 하위 삭제와 완료를 더 자주 겹치게 한다 | `git show sprint-5a-wire:harness/reviews/review-merge-main.md` | 평가자: 6A-1 앞에 고칠지 | 6A-1 시작 |
| 20 | 6A 는 상세의 저장 방식(`_save`)을 바꾸지 않는다고 하지만, `_save` 는 실패를 삼켜 D20 의 「로컬 저장 완료를 기다림」으로는 저장됐는지 알 수 없다. D20 에는 저장이 **실패했을 때**도 없다 | 6A 17·126·152, `task_detail_view.dart` 1016-1068 | 평가자: 성공을 돌려주는 저장을 6A 에 넣어도 되는지, 실패하면 삭제를 멈추는지 글을 보관하고 지우는지 | 6A-1 의 상세 삭제(11장 4) |

## 7. 확인 안 함

- 이 문서의 「실패해야 한다」는 모두 코드·SQL 을 읽은 판단이다. 돌려 본 시험은 없다.
- ↶ 와 마지막 회차의 version 이 실제로 몇 번 오르는지, 트리거가 다른 행을 더 고치는지 (⚠4·⚠5).
- 보내기(`_send`) 도중에 `pull()` 을 불러도 되는지(6B D2 「당겨온 뒤」). 지금은 항목이 성공한 뒤에만 부른다.
- 일괄 100개의 속도. 항목마다 대기열 전체를 훑고 `pull()` 을 부른다.
- 실제 기기의 밀기·서랍·끌기 겹침, 웹 탭을 닫을 때 `localStorage` 쓰기가 끝나는지.
- 합친 뒤의 코드. 충돌은 `git merge-tree` 로 파일 이름만 봤다.
- 알림 「완료」(10단계): 5C 코드가 없어 연결할 함수를 적지 못했다.
- P3(실시간 삭제 신호의 두 계정 확인)이 끝났는지.
