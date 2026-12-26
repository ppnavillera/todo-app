# main 을 `sprint-5b-wire` 에 합치고 글 손실을 고치는 진행 (generator, 판정 아님)

계획은 `plan-merge-5b.md`. 사람 지시로 계획과 다른 점: 새 브랜치·새 worktree 를 만들지 않고 `../todo-app-5a` 의 `sprint-5b-wire` 에서 바로 합쳤고, B17 전에 시작했다. 고치기 순서는 글 손실이 먼저다: G1·G3 → E5 → Q235 → 합9 → Q225 → E2 안내 횟수.

## 묶음 1: 합치기 (2026-12-26)

### 한 것

- 시작점 `0bf2ba2` 에 main `5afed5b` 를 합쳤다. 고치기는 넣지 않았다. 충돌 6파일은 계획 1.1 의 모양으로 풀었다.
- 겹친 상수 `_closedVersionsKey`·`_tagVersionsKey` 는 `sync_engine_schedule.dart` 의 것만 남겼다(계획 1.2).
- `late_rpc_response_test.dart` 는 main 의 것, 5B 의 것은 `late_rpc_response_5a_test.dart`.
- 계획 1c 의 겹침 시험 둘을 더했다. 두 보호(안내 생략의 일정 조건, 영구 삭제 때의 보관)를 각각 꺼 시험이 실패하는 것을 확인했다.
- 자동 포맷 훅이 `sync_engine.dart` 의 5B 줄 하나(`_movesReminders` 조건의 줄바꿈)를 합쳐 적었다. 합침 커밋에 들어 있다.

### 커밋

| 커밋 | 내용 |
|---|---|
| `53e4b16` | `chore(5B): main 을 합침` |
| `1dc05b1` | `test(5B): 합친 뒤 겹치는 두 순서` |

### 시험

| 시험 | 결과 |
|---|---|
| `flutter analyze` | 0 (합친 뒤, 겹침 시험을 더한 뒤) |
| VM `test/data` · `test/features` · `test/architecture` (합침 커밋 앞) | 2557개 모두 통과 |
| `reopen_switch_test` · `add_enter_leave_test` (겹침 시험을 더한 뒤) | 통과 |
| 두 기기 무작위 `one,text,items,switch,reopen` 1500 | 다섯 모드 통과 (6분 13초) |
| 두 기기 무작위 `plan-one,plan` 2000 | 두 모드 통과 (3분 52초) |

돌리지 않은 것: 뉴욕, Chrome `test/core`, 전체 VM(`test/core`·`test/app` 등), 웹 검사, apk, 에뮬레이터, 서버. main 쪽 변경에는 `core/` 가 없다. 전체 시험은 맨 끝에 한 번 돌린다.

### 확인하다 찾은 것 (합침 때문이 아님, 고치지 않음)

**E2 순서에서 「바꿨다 되돌린」 뒤 남이 그 할 일의 아무 칸(날짜·우선순위·제목)이나 바꾸면 안내가 4번이고 그 가운데 하나가 「저장 못 함」이다.** `changedElsewhere` 3번 + `saveFailed checklist_items NOT_FOUND` 1번.

- 재현(`test/data/sync/reopen_switch_test.dart` 의 도구): `pulled(late: false, restart: true)` → `switchToChecklist('x')` → `switchToText('x')` → `pumpEventQueue` → `other('tasks', 'x', {'priority': 2})` → `reconnect`. 그 뒤 `b.notices` 를 본다.
- **main `5afed5b` 만 떼어 같은 시험을 돌려도 같다.** 합치기 전부터 있던 것이다.
- 남이 아무것도 안 바꾸면 안내는 1번이다(기존 시험이 보는 경우).
- **되돌리지 않은** 경우(`switchToText` 없음)도 남이 다른 칸을 바꾸면 안내가 2번이고, 내 뒤 수정이 그 칸에서 지면 3번이다. 「저장 못 함」은 없다.
- 돌려 본 순서에서는 남의 글이 남고 내 글이 보관돼 글 손실이 없었다. 전환한 뒤 항목을 고치거나 더한 순서는 이 탐침에 없었다.
- ⑥ (안내 두 번)에서 함께 볼 것. `open-questions.md` 에는 아직 적지 않았다(main 이 번호를 늘리는 중이라 겹칠 수 있음). 번호를 주는 것은 사람·오케스트레이터에게 맡긴다.

### 다음

묶음 2: ①~③ (G1·G3 → E5 → Q235), 다른 입력 칸의 표, 큰 당겨오기 중 저장 지연 조사.

### 남은 것 (계획에 적힌 것 가운데 아직)

- `quick_add.dart`: 저장하는 사이 다음 글을 치고 닫으면 그 글이 **앞 할 일의 날짜와 함께** 보관된다(계획 1.1). ①에서 시험과 함께 막는다.
