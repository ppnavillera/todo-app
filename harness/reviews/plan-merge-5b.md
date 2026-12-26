# main 과 `sprint-5b-wire` 를 합치는 계획 (2026-12-26)

**계획이다. 합치지 않았고, 시험도 돌리지 않았다.** 읽는 사람은 이대로 합칠 개발자와, 7장의 표를 고를 사람이다.

- 기준: main `3c3a127`, `sprint-5b-wire` `0bf2ba2`, 갈라진 곳 `85827c5`. main 에만 36커밋, 5b 에만 169커밋이 있다. 시작할 때 둘 중 하나라도 달라졌으면 1장부터 다시 확인한다.
- 충돌은 `git merge-tree --write-tree main sprint-5b-wire` 로 봤다(결과 트리 `33a1191c`). 아래의 「합친 트리」는 이것이다.
- 표시: **[확인]** 은 코드·커밋·로그에서 읽은 것, **[짐작]** 은 돌려 보지 않은 판단이다. 2~4장의 「고칠 방법」은 모두 [짐작]이고, 실패 시험이 먼저 증명해야 한다.
- 줄 번호는 따로 적지 않으면 합친 트리의 것이다. 엔진 파일은 `app/lib/data/sync/`, 시험은 `app/test/` 아래다.

## 0. 먼저 알 것

1. **충돌은 6파일이지만, 충돌 표시 없이 깨지는 곳이 하나 있다.** 상수 `_closedVersionsKey`·`_tagVersionsKey` 가 두 파일에 생겨 컴파일되지 않는다(1.2).
2. **한쪽을 통째로 고르면 보호가 사라지는 충돌이 있다.** 컴파일은 되므로 시험만이 알려 준다(1.1 의 「고르면 안 되는 쪽」).
3. **합치기와 고치기를 섞지 않는다.** 먼저 있던 시험이 모두 통과하는 합침만 만들고, 합9·Q225·Q227·빠른 추가를 그 뒤에 하나씩 커밋한다.
4. **B17 이 끝나기 전에는 시작하지 않는다**(`harness/progress.md` 2026-12-26 사람 결정).

## 1. 파일별로 합칠 모양

### 1.1 충돌하는 6파일 [확인]

**`sync_engine.dart` (4곳)**

| 곳 | main 이 막으려던 것 | 5b 가 막으려던 것 | 합친 모양 | 고르면 안 되는 쪽 | 지키는 시험 |
|---|---|---|---|---|---|
| 793 `completeTask` 의 `closed_versions` | 합2: 부모 완료의 늦은 응답이 하위의 남의 글을 덮음 | 같은 것. 그리고 반복 하위를 닫기에서 뺄 때 다시 열 기준 | 5b 의 `if (childIds.isNotEmpty)` 안에 main 의 `if (byId[child] != null)` 를 둔다 | 없음(뜻이 같다) | `late_rpc_response_test` 합2 묶음, `closed_record_bump_test` |
| 2539·2587 하위 다시 읽기 | 합2: 기록 + 1 일 때만 올림 | 같은 조건에 더해, 뒤에 선 쓰기가 없으면 서버 행을 받음(`waiting`, `41bdbdd`), 남의 일정이면 올리지 않음(`_scheduleMoved`), 반복이면 닫기를 올리지 않음(`server: row`) | **두 곳 모두 5b.** main 의 조건이 이미 안에 있다 | main: 하위 되돌리기가 거짓 충돌로 버려지고 일정 확인이 빠진다 | `closed_child_version_test`, `complete_test` 「A46 같이 닫힌 하위」, 합2 묶음 |
| 2669 `_applyUpdateResult` | 합2·합3: 내 수정이 올린 version 을 기록에도 남김(`_raiseRecords`) | 같은 것 + 일정이 남의 것이면 올리지 않음(`!moved`), 건너뛰기 항목(`_bumpReverts`) | **5b.** `_raiseRecords` 도 안에 있다 | main: 일정 확인을 건너뛰고 올린다 | `merged_guard_test`, `schedule_conflict_test`, `late_response_test` |

**`sync_engine_detail.dart` (2곳)**

| 곳 | main | 5b | 합친 모양 | 고르면 안 되는 쪽 | 지키는 시험 |
|---|---|---|---|---|---|
| 768 R9 의 할 일 | `server: task` 만 더함 | 뒤 RPC 올리기에 서버 행을 넘김 | **5b** | **main(빈 쪽).** `_bumpLaterRpcs` 호출이 통째로 없어지는데 컴파일은 된다. 오프라인의 「항목 체크 → 완료」가 거짓 충돌이 된다 | `closed_record_bump_test` P4, `complete_test` A46 |
| 853 `keepTheirs` 의 `behind` | E2: 당겨온 뒤 모드를 바꾸면 남의 본문이 보관 없이 덮임 | 바꾸지 않음(빈 쪽) | **main 의 네 줄을 남긴다.** 바로 아래의 `_bumpLaterRpcs(server: …)` 는 5b 것을 남긴다 | 5b(빈 쪽): 아래에서 `behind` 를 써서 컴파일이 안 된다. `mine` 으로 바꿔 넘기면 E2 가 되살아난다 | `reopen_switch_test` 첫 순서 |

**`sync_engine_store.dart` (2곳)**

| 곳 | main | 5b | 합친 모양 | 지키는 시험 |
|---|---|---|---|---|
| 412 `_bumpExpected` 의 `server` | 반드시 넘김 | 안 넘겨도 됨 | 합칠 때는 **5b(선택)**. `sync_engine.dart:2815` 의 건너뛰기 길이 넘기지 않아 main 쪽이면 컴파일이 안 된다. 뒤에 반드시 넘기게 바꾸려면 그 길에서 `targetRow` 를 넘긴다 | `late_rpc_response_test`(5A) 「끊긴 채 건너뛴 뒤…」 |
| 457 `_raiseLocalVersion` | 없음 | 로컬 version 을 올리는 곳을 하나로 모음 | **5b** | `closed_record_bump_test` |

**`features/quick_add/quick_add.dart` (577 `_submit`)**

- main: 저장하는 사이 친 다음 글을 지우지 않음(`dc2749a`). 5b: 저장하면 고른 날짜도 비우고 날짜 단추를 다시 그림.
- 합칠 때의 모양: `sent` 를 먼저 잡고, main 의 조건 안에서 보관함을 비우고, 그다음 5b 의 날짜 비우기와 `setState` 를 한다.

  ```dart
  final sent = _controller.text;
  final sentDate = widget.date?.chosen;
  final id = await widget.onSubmit(sent);
  if (id != null) {
    if (mounted || widget.drafts.restore(widget.draftKey) == sent) {
      widget.drafts.clear(widget.draftKey);
    }
    if (identical(widget.date?.chosen, sentDate)) widget.date?.chosen = null;
    if (mounted) setState(() {});
  }
  ```

- **어느 브랜치에도 시험이 없는 겹침** [짐작, 코드로 따라감]: 저장하는 사이 다음 글을 치고 창을 닫으면 `dispose` 가 새 글을 **보낸 할 일의 날짜와 함께** 보관한다. main 의 조건은 그 보관을 지우지 않는다. 그러면 다음 할 일에 앞 할 일의 날짜가 붙는다. 4장(빠른 추가)에서 시험과 함께 막는다. 위 모양만으로는 막히지 않는다.
- 지키는 시험: main `quick_add_typed_more_test`, 5b `quick_add_date_test`·`quick_add_time_zone_test`.

**`test/data/sync/late_rpc_response_test.dart` (양쪽이 새로 만듦)**

- 손으로 섞지 않는다. **두 파일로 남긴다**: 이 이름에는 main 의 내용 그대로, 5b 의 내용은 `late_rpc_response_5a_test.dart` 로 그대로.
- 같은 장면이라도 다르다. main 은 「지우지 않는다」까지 보고 (`deleted_at` 이 비고 안내가 있음) 5b 는 남의 제목만 본다. main 에만 있는 것: 「완료의 응답을 잃은 사이 하위를 지우고…」, 「태그 … 할 일을 지우고…」. 5b 에만 있는 것: 합1·합4 건너뛰기.
- 가짜 서버의 `applyThenHangRpcs`·`rpcLoseResponses`·`installRepeatScope` 는 합친 트리에 모두 있다.

**`test/data/sync/two_device_fuzz_test.dart` (45)**

- main 은 `reopen`(E2 의 순서)을, 5b 는 `plan-one`·`plan`(일정·반복·늦은 RPC)을 더했다.
- 합친 모양: 모드는 `one, text, items, switch, reopen, plan-one, plan` **일곱 개**. 5b 의 `setUpAll(ensureTimeZoneDatabase)` 과 시험 이름을 쓴다. 파일 머리의 설명은 양쪽을 다 둔다.

### 1.2 충돌 표시는 없지만 어긋나는 곳

| 파일 | 무엇 | 할 일 | 지키는 시험 |
|---|---|---|---|
| `sync_engine_reject.dart:45·48` 과 `sync_engine_schedule.dart:20·23` | **[확인]** `_closedVersionsKey`·`_tagVersionsKey` 가 둘 다에 있다. 둘 다 `sync_engine.dart` 의 `part` 라 이름이 겹친다. **컴파일되지 않는다** | `sync_engine_schedule.dart` 의 것을 남기고 `reject` 의 두 상수를 지운다. 설명은 합친다. `_reportedKey` 는 main 에만 있으니 남긴다 | `flutter analyze` |
| `sync_engine.dart` `_bumpTrashAfterLostRpc` (2440 근처) | **[확인]** main 에만 있던 고침(응답을 잃은 완료 뒤, 함께 닫은 하위의 휴지통). 자동으로 들어온다 | 그대로 남았는지 눈으로 본다 | main 쪽 `late_rpc_response_test` 「완료의 응답을 잃은 사이 하위를 지우고…」. **이 시험이 빠지면 지킬 것이 없다** |
| `sync_engine.dart` `_sendUpdate`·`_compareEditsAfterSwitch` | **[확인]** E2 의 `_reportedKey`·`keptMine` 과 5b 의 `_settleSchedule`·`strippedReminders` 가 한 함수에 섞인다 | 둘 다 있는지 본다. 일정이 져서 난 안내는 `_reportedKey` 로 생략되면 안 된다(`resolution.serverWins` 에 일정 열이 있으면 글 필드만이 아니므로 안내가 난다) | `reopen_switch_test`, `schedule_conflict_test`. **둘이 겹친 시험은 없다**: 「E2 순서 + 남이 날짜도 바꿈 → 안내가 있다」를 하나 더한다 |
| `features/task_detail/task_detail_view.dart` | main 은 E1(Enter 직후 떠남)과 항목 제목 저장 실패, 5b 는 날짜 줄·안내 줄·없어진 할 일의 창 닫기. **[확인]** 합친 트리에 E1 의 `_sendAdd`(630)·`_returnTyped`(707)·`_returnTitle`(603)·`_itemWrites` 잇기(2190~2225)와 `Future.wait([_lastSave, _itemWrites])`(242)가 모두 있다 | 5b 가 더한 「없어진 할 일이면 위의 창까지 닫는다」(`popUntil`)가 E1 의 저장 중과 겹칠 수 있다 [짐작]. 「Enter 로 더하는 중 할 일이 영구 삭제됨, 날짜 창이 열려 있음 → 글이 보관됨」을 하나 더한다 | `add_enter_leave_test`(138), `rename_fail_test`(8), `date_sheet_wiring_test`, `subtask_add_test` |
| `features/task_detail/checklist_section.dart` | main 만 바꿈 | 없음 | 위와 같음 |
| `features/quick_add/quick_add_create.dart` | 5b 만 바꿈. 고른 날짜를 `onSubmit` 을 부르는 순간 읽는다(`inbox_screen.dart` `_add`, 상세의 `onSubmit`) | 4장에서 이 순서(기다리기 전에 읽음)를 깨지 않는다 | `quick_add_date_test` |
| `docs/spec.md` §5.6 | 5b 에만. 2026-12-26 사람 승인 | 그대로 | 해당 없음 |
| `app/pubspec.yaml` | 5b 의 `flutter_localizations`(허락됨) | 그대로 | 옛 검사가 깨진다(6장) |

- 새 마이그레이션은 없고 `app/lib/data/local/` 도 바뀌지 않는다 [확인]. 로컬 DB 모양은 같다.
- 두 브랜치가 함께 고친 앱·시험 파일은 위의 6개와 `task_detail_view.dart` 뿐이다 [확인].

## 2. 합9 (Q224): 내 완료·삭제가 거짓으로 취소됨

사람 결정: 글 손실 보호를 약하게 하지 않는 방법으로 푼다.

### 까닭 [확인]

RPC(부모 완료, 태그 이름 바꾸기·지우기)를 **넣을 때** 할 일마다 version 을 적어 두고, 응답 뒤 다시 읽은 값이 「기록 + 1」일 때만 뒤에 선 완료·삭제를 올린다. 넣은 뒤 보내기 전에 version 이 오르면 기록이 뒤처진다. 재현 로그는 `harness/checks/artifacts/sprint-3C-fix6-hap9-after.log`.

| 예 | 왜 뒤처지나 |
|---|---|
| ㄱ 끊긴 채 하위 완료 → 되돌리기 → 부모 완료 → 하위 삭제 | 첫 완료의 응답이 「완료된 행」이라 `_raiseRecords` 가 `closed_versions` 를 올리지 않는다. 그 조건은 `_reopenLocally`(남이 완료한 것을 다시 열지 않기)를 위한 것이다 |
| ㄴ 제목 수정의 응답 유실 → 태그 이름 바꾸기 → 완료·삭제 | `_sendUpdate` 의 `myOwn` 길이 기록을 올리지 않는다 |
| ㄷ 끊긴 채 태그 작업·부모 완료 → 남의 변경을 당겨옴 → 완료·삭제 | 당겨온 version 을 기록이 따라가지 않는다 |

### 고칠 방법

**기록을 넣을 때가 아니라 「보내기 시작할 때」의 로컬 version 으로 쓴다.** 한 규칙으로 셋을 함께 다룬다.

1. 새 열쇠 `sent_versions` 를 둔다. `_flushOnce` 가 항목을 골라 `bumpQueueAttempts` 하는 **같은 트랜잭션**에서, 그 RPC 가 건드리는 할 일의 지금 로컬 version 을 적는다. 앞의 쓰기는 이때 이미 끝났으므로 ㄱ·ㄴ 의 오른 값과 ㄷ 의 당겨온 값이 들어 있다.
2. 보낸 뒤에는 고치지 않는다. 응답을 기다리는 사이 당겨온 것은 기록에 들어가지 않는다. **합2·합3 이 막은 것이 바로 이때**이므로 그 보호는 그대로다.
3. **가려진 글이 있으면 새 값을 쓰지 않고 옛 기록을 쓴다.** 그 할 일의 보류 중인 `update_row` 가운데 로컬보다 낮은 version 을 기대하는 것이 있으면, 화면이 남의 글을 내 글로 덮어 보이고 있다. 이때 삭제를 올려 주면 보지 못한 남의 제목까지 휴지통으로 간다. 지금처럼 취소하고 안내한다.
4. 새 값은 **이번 시도가 실제로 반영했다고 서버가 답했을 때만** 쓴다.
   - `set_task_status` 의 성공: 부모의 기대 version 이 맞았으므로 앞선 시도는 반영되지 않았다.
   - 태그 RPC 의 성공: 앞선 시도가 반영됐다면 태그가 없어 `NOT_FOUND` 가 난다(`20261109120012` 165줄).
   - 응답 유실로 끝난 길(`_bumpTrashAfterLostRpc`, `_rpcAlreadyDone`)은 어느 시도가 반영됐는지 모른다. **지금의 `closed_versions`·`tag_versions` 를 그대로 쓴다.**
5. `closed_versions` 는 `_reopenLocally` 와 4 의 유실 길에 남긴다. 완료된 행에서 올리지 않는 조건도 그대로 둔다.
6. `update_row` 를 올리는 조건은 넓히지 않는다. 기대값이 새 기록과 같은 것만 올린다.

**검토의 권장과 다른 점.** `review-merge-main.md` 는 「당겨온 행이 아직 RPC 의 결과를 담지 않았으면 기록도 올린다」를 권했다. 그대로 하면 다음 순서에서 합2 가 되살아난다 [짐작, 코드로 따라감]: 내 부모 완료가 반영되고 응답이 늦음 → 남이 하위를 다시 엶 → 당겨옴(열려 있으니 기록을 올림) → 내가 제목을 고침 → 남이 제목을 고치며 다시 완료 → 응답이 옴. 「기록 + 1」이 맞아 남의 제목을 덮는다. 그래서 행의 모양이 아니라 보내기 시작한 때를 기준으로 삼는다. `attempts == 0` 만 보는 방법도 안 된다: 끊긴 동안에도 시도를 하므로 ㄷ 은 늘 1 이상이다.

### 먼저 만들 실패 시험 (`test/data/sync/record_at_send_test.dart`)

| 시험 | 지금 | 고친 뒤 |
|---|---|---|
| ㄱ, ㄴ(완료·삭제), ㄷ 태그(완료·삭제), ㄷ 부모(삭제) | 실패 | 그대로 들어가고 안내 0 |
| ㄷ + 끊긴 동안 보내기를 두 번 시도 | 실패 | 위와 같음 |
| 위의 반례(남이 다시 연 하위) | 통과 | **계속 통과**: 남의 제목이 남고 안내 |
| 태그 RPC 가 반영됐고 응답을 잃음 → 남이 제목을 고침 → 당겨옴 → 다시 보냄(`NOT_FOUND`) → 내 삭제 | 통과 | 계속 통과: 지워지지 않고 안내 |
| 규칙 3: 태그 작업 → 내 제목 수정 → 남의 제목을 당겨옴(가려짐) → 삭제 → 연결 | 통과 | 계속 통과: 남의 제목이 있는 채 휴지통으로 가지 않음 |
| 보내기를 시작하고 앱이 꺼졌다 다시 켜짐 | 확인할 것 | 기록이 DB 에 남아 있고, 다음 시도에서 다시 적힘 |

그리고 두 `late_rpc_response` 파일, `closed_record_bump_test`, `closed_child_version_test`, `reopen_switch_test` 의 기대값을 **하나도 바꾸지 않는다.** `plan` 무작위에 태그 작업과 삭제를 넣는다(지금 `plan` 에는 태그 조작이 없어 합3 을 잡지 못한다, `sprint-5A-wire.md`).

### 새로 생길 수 있는 문제

- 로컬 version 이 「받았지만 보이지 않은」 값일 수 있다. 규칙 3 은 글 수정만 본다. 건너뛰기가 가리는 날짜(합1)는 `_scheduleMoved`·`_settleSkipMask` 가 맡는데, 새 기록과 겹친 경우의 시험을 하나 더한다.
- 기록이 없는 옛 대기열 항목은 지금처럼 「내 것이 아님」으로 본다. 배포한 앱이 없다.
- **남는 취소**: 가려진 글이 있을 때, 그리고 부모 완료·태그 작업의 응답까지 잃었을 때는 여전히 취소되고 안내가 난다. 할 일과 글은 남는다. 이것을 받아들일지는 7장.

## 3. Q225: 남이 바꾼 상태를 내 완료가 덮음

사람 결정: 덮기 전에 견줘, 서버 값을 두고 안내한다.

### 까닭 [확인]

「끊긴 채 제목 수정 → 완료, 그 사이 남이 포기」에서 제목 수정이 충돌한다. `_sendUpdate` 가 합친 뒤 `_bumpLaterRpcs` 로 완료의 기대 version 을 **견주지 않고** 서버 version 으로 올린다.

**그 자리만 고치면 고쳐지지 않는다.** 합쳐진 제목이 다시 가서 성공하면 `_applyUpdateResult` 가 같은 함수를 또 불러 완료를 올린다. 그래서 `_bumpLaterRpcs` **안에서** 견줘야 한다. 5b 가 이미 서버 행(`server`)을 모든 호출에 넘긴다.

### 고칠 방법

1. 완료·되돌리기·포기(`set_task_status`)를 넣을 때, 바꾸기 **전에 화면에 보이던** 상태를 `seen_status` 로 적는다.
2. `_bumpLaterRpcs` 가 그 할 일의 뒤에 선 **첫** 상태 RPC 를 만나면 서버 행의 `status` 와 `seen_status` 를 견준다. 다르면 그것과 그 뒤의 상태 RPC 를 올리지 않는다.
3. 올리지 않은 완료는 서버에서 `VERSION_CONFLICT` 로 돌아온다. `_handleRpcConflict` 가 서버 행과 함께 닫은 하위를 되돌리고 안내한다. 새 길을 만들지 않는다. 서버가 이미 같은 상태면 `reachedGoal` 이라 안내도 없다.
4. 첫 것만 견주는 까닭: 「완료 → 되돌리기」의 두 번째가 본 상태는 「완료」인데, 첫 번째가 가기 전의 서버는 「열림」이다. 모두 견주면 A46(`complete_test.dart:125`)이 깨진다.
5. 상태가 같고 우선순위만 바뀐 경우는 지금처럼 올린다. 체크리스트 전환과 건너뛰기는 `status` 를 쓰지 않으므로 견주지 않는다(건너뛰기의 닫힘 확인은 5b 에 있다).
6. `seen_status` 가 없는 옛 항목은 지금처럼 올린다.

### 먼저 만들 실패 시험 (`test/data/sync/status_compare_test.dart`)

| 시험 | 지금 | 고친 뒤 |
|---|---|---|
| 끊긴 채 제목 수정 → 완료, 남이 포기 | 실패 | 서버 포기, 내 제목은 들어감, 안내 있음, 로컬도 포기 |
| 같은 것 + 함께 닫은 하위 | 실패 | 하위도 서버 값으로 열림 |
| 제목 수정이 두 번, 또는 다시 보낸 제목이 성공한 **뒤** | 실패 | 위와 같음 (위 「그 자리만 고치면」을 잡는다) |
| 끊긴 채 제목 수정 → 완료 → 되돌리기, 남이 포기 | 실패 | 서버 포기, 안내 1번 이상 |
| 당겨와서 포기가 **보인** 뒤에 완료를 누름 | 통과 | 계속 들어감 |
| 남이 우선순위만 바꿈 | 통과 | 계속 들어가고 안내 없음 |
| 남이 먼저 완료 | 확인할 것 | 안내 없음, 완료 시각은 서버 값 |
| A46 두 묶음 | 통과 | 계속 통과 |

### 새로 생길 수 있는 문제

- **version 으로 막히지 않는 두 곳은 이 방법으로 풀리지 않는다** [확인]. 마지막 항목 체크가 할 일을 닫는 `set_checklist_item_checked` 는 서버가 항목의 version 만 본다. 반면 부모 완료의 하위는 서버가 `status = 'open'` 인 것만 닫으므로(`20261109120010` 218줄) 포기한 하위를 덮지 않는다. 앞의 것은 `_applyRow` 가 남의 상태를 알았을 때 `p_task_status` 를 빼는 방법(5b 의 `_withoutClosing`)이 있으나, 서버의 닫기 거절(스프린트 6)과 겹치므로 여기서는 시험으로 지금 결과를 적어 두고 6 으로 넘긴다.
- 취소되는 완료가 는다. 완료 직후의 「되돌리기」 줄이 이미 사라진 뒤 뒤늦게 다시 열릴 수 있다. 안내는 난다.
- 앱에는 아직 「포기」를 누르는 화면이 없다(스프린트 6). 두 브라우저로 볼 때는 한쪽을 사용자 토큰의 `set_task_status('abandoned')` 로 만든다.

## 4. 빠른 추가: G1(Q228)·G3(Q230)

### 까닭 [확인]

- **G3**: `TextField` 에 `onEditingComplete` 가 없어 Enter 가 칸의 포커스를 뺀다(Flutter `editable_text.dart` `_finalizeEditing`). 저장이 끝나야 `_focus.requestFocus()` 로 돌아온다. 그 사이 친 글자는 갈 곳이 없다.
- **G1**: 하위 할 일 창(`resultMode`)은 저장이 끝나면 `_done = true` 로 닫힌다. `dispose` 가 `_done` 이면 보관하지 않으므로 칸에 있던 글이 버려진다.
- 보내기 단추는 `TextFieldTapRegion` 밖이다(날짜·「#」 단추는 안). 단추로 보낼 때도 포커스가 빠지는지 시험으로 본다 [짐작].

**포커스만 지키면 새 문제가 생긴다** [짐작, 코드로 따라감]: 칸에 보낸 글이 남아 있어 이어 친 글이 「장보기세탁소」가 되고, 저장 중에 Enter 를 또 치면 같은 할 일이 둘 생긴다. main 의 시험은 글을 통째로 바꿔 넣어 이것을 보지 못한다. 그래서 셋을 함께 고친다.

### 고칠 방법

1. **포커스**: `onEditingComplete` 를 주어 기본 동작을 막고, 거기서 `_controller.clearComposing()` 만 한다(기본 동작이 하던 것 가운데 포커스 빼기만 없앤다). 보내기 단추도 `TextFieldTapRegion` 에 넣는다.
2. **보내는 순간 칸을 비운다.** 보낸 글과 그때의 날짜를 함께 떼어 잡는다. 공백뿐이면 지금처럼 아무것도 하지 않는다. 한글 조합은 Enter 때 끝나므로, 저장이 끝난 뒤 칸을 고치는 것보다 조합을 깨뜨릴 위험이 작다 [짐작].
3. **실패하면 돌려놓는다.** 저장이 null 이거나 던지면:
   - 칸이 비어 있으면 보낸 글과 날짜를 그대로 되돌린다.
   - 그 사이 친 글이 있으면 「보낸 글 + 공백 + 새 글」로 둔다. 어느 쪽도 버리지 않는다.
   - 창이 이미 닫혔으면 같은 규칙으로 보관함에 넣는다. 그 사이 다시 열려 있으면 그 칸에 넣는다. 상세의 `_returnTyped` 와 같은 생각이다.
4. **저장 중의 두 번째 Enter** 는 앞의 저장 뒤에 잇는다. 칸이 비었으면 아무 일도 없다. `resultMode` 에서는 두 번째를 만들지 않고 남은 글로 다룬다.
5. **`resultMode` 가 닫힐 때** 칸에 글이 있으면 보관함(`QuickAddDraftKey.subtask`)에 두고 닫는다. 없으면 비운다. 어디에 둘지는 사람이 정한다(7장).
6. **날짜**: 성공한 뒤 비우는 것은 보낼 때의 날짜와 같을 때만이다. 2 에서 날짜도 함께 떼면 1.1 의 「다음 할 일에 앞 날짜가 붙는」 겹침도 막힌다.

### 먼저 만들 실패 시험

`tester.enterText` 와 `quickAddText` 는 칸을 다시 누르고 글을 통째로 바꾸므로 **쓰지 않는다.** Enter 뒤에는 `testTextInput` 의 연결이 살아 있는지와 `FocusNode.hasFocus` 를 먼저 보고, `updateEditingValue` 로 글자를 덧붙인다.

| 시험 (`features/quick_add/quick_add_keep_typing_test.dart`) | 지금 | 고친 뒤 |
|---|---|---|
| 저장을 붙잡은 채 Enter 뒤 포커스와 입력 연결이 그대로다 (Enter, 보내기 단추 각각) | 실패 | 통과 |
| Enter → 다음 글을 덧붙임 → 저장 끝 → 칸은 「세탁소」만 | 실패 | 통과 |
| 저장 중 Enter 를 또 침(빈 칸) → 할 일 하나 | 확인할 것 | 하나 |
| 저장 중 다음 글 + Enter → 둘이 차례로, 글이 섞이지 않음 | 실패 | 통과 |
| 저장 실패: 이어 친 글 없음 / 있음 / 창을 닫은 뒤 / 닫고 다시 연 뒤 | 확인할 것 | 두 글이 모두 남음 |
| 하위 창: 저장 중 친 글이 닫힌 뒤 보관함에 있다 (폭 500·1400) | 실패 | 통과 |
| 날짜를 고름 → Enter → 다음 글 → 저장 전에 닫음 → 다시 열면 글만 있고 날짜는 없다 | 실패 | 통과 |
| 저장 중에 다음 할 일의 날짜를 고름 → 저장 끝 → 그 날짜가 남는다 | 확인할 것 | 통과 |

있던 `quick_add_typed_more_test` 4개, `quick_add_date_test`, `quick_add_input_test`, `focus_return_test`, `hash_overlay_test`, `subtask_add_test` 의 기대값은 바꾸지 않는다.

### 새로 생길 수 있는 문제

- **G2(Q229)와 겹친다.** 하위 창이 닫힌 뒤에도 계속 치면 새 하위 할 일의 제목에 붙는다. 포커스를 지키면 한 낱말의 앞은 보관함에, 뒤는 새 제목에 갈릴 수 있다. G2 는 이번에 고치지 않기로 했으므로 결과만 적는다.
- 안드로이드에서 완료 키를 눌러도 저장하는 동안 키보드가 내려가지 않는다. 지금도 저장 뒤 다시 올라오므로 깜박임이 줄 것으로 본다 [짐작]. 기기에서 확인한다. 하위 창은 닫히면서 내려가야 한다.
- 웹에서 접근성 트리를 켠 때의 입력 칸은 포커스 처리가 다르다(`platform/input_focus`). `sprint-4B-2-nosem.mjs`·`sprint-4B-3-nosem.mjs` 와 함께 켠 것·끈 것 둘 다 본다.
- 실패를 기다리는 동안 앱이 꺼지면 보낸 글이 보관함에 없다. 지금도 보관함은 메모리라 앱이 꺼지면 없어진다.
- 틈의 크기는 원래 창이 기기에서 재고 있다. 그 값은 이 계획에 없다.

## 5. Q227: E2 의 안내가 세 번

사람 결정: 5A 를 합칠 때 함께 본다.

**사용자에게 보이는 것** [확인]: 목록과 상세는 안내를 하나만 들고 있고(`_notice.value = …`, `_syncNotice`) 문구도 「다른 기기에서 바뀜」으로 같다. 그래서 세 줄이 쌓이지 않고 같은 줄이 세 번 바뀐다. 화면 낭독기가 세 번 읽는지는 모른다.

순서: 끊긴 채 본문 수정 → 체크리스트로 → 남이 본문을 고침 → 당겨옴 → 또 본문 수정 → 다시 켬 → 연결. 세 번의 까닭은 코드로 따라간 것이고 돌려서 가르지 않았다 [짐작].

| 번째 | 곳 | 까닭 | 고칠지 |
|---|---|---|---|
| 1 | `_sendUpdate` | 첫 본문이 남의 본문에 졌고 보관했다 | 남긴다 |
| 2 | `_handleRpcConflict` | 전환이 충돌해 취소됐다. 1 이 이미 `_staleSwitchKey` 를 적어 둔 전환이다 | **뺀다**: 이름이 전환이고 `_staleSwitchKey` 가 참이면 안내하지 않는다. `keepTheirs` 가 이미 쓰는 방법과 같다 |
| 3 | `_sendUpdate` (`keptMine`) | 뒤에 친 본문이 새로 보관됐다 | 남긴다. 새로 진 글의 안내를 없애면 「어떤 글이 졌는지 한 번은 알린다」가 약해진다 |

- 결과는 세 번 → 두 번이다. 「한 번」으로 만들려면 할 일마다 안내를 묶어야 하는데, 다른 글이 새로 졌을 때의 안내까지 없앤다. 권하지 않는다.
- 먼저 만들 시험(`reopen_switch_test` 에 더함): 위 순서에서 안내 수가 2, 남의 본문이 서버에 있음, 내 글 둘이 보관됨. 지금은 3 이라 실패한다.
- 함께 볼 것: 앞의 본문 수정 없이 전환만 충돌하면 안내가 **한 번 있다**(`_staleSwitchKey` 가 없다). 1 의 안내가 나기 전에 앱이 꺼졌다 켜지면 2 까지 빠져 안내가 하나도 없을 수 있다. 이 순서를 시험으로 만들고, 빠지면 고치지 않고 셋을 그대로 둔다.
- Q232(G5, 네 번)는 고치지 않는다. 줄어드는지만 적는다.
