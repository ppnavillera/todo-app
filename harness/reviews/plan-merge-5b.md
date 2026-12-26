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
