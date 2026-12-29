# 넘겨받기 (2026-12-26, 다른 창의 일을 마치며)

이 창이 한 일을 모르는 사람(원래 창)이 이어받기 위한 문서다. **어느 것도 통과 판정이 아니다.** evaluator 의 정식 판정, 실제 서버, 실제 브라우저, 기기 확인은 하지 않았다. push 와 main 합치기(main 쪽으로)는 하지 않았다.

## 0. 먼저 볼 것

1. **main 이 그 뒤로 나아갔다.** `sprint-5b-wire` 가 가진 main 은 `85827c5` 까지다. main 은 이 문서를 쓰는 동안에도 `bc657e9` → `0f097af` 로 나아갔다. 합치면 충돌이 난다(3장, 합치기 전에 다시 확인).
2. **main 의 합2·합3 고침(`ac94053`·`9a9585c`)에 합9 가 따라갔을 수 있다.** 합9: 뒤에 한 내 완료·삭제가 「다른 기기에서 바뀜」과 함께 취소된다(다른 기기가 없어도 남). 할 일과 글은 남는다. 5A 쪽에서는 재현했고 **main 에서는 확인하지 않았다.** 근거 `review-merge-main.md`(`sprint-5a-wire`).
3. **main 의 합2 고침에는 5A 에 없는 것이 하나 더 있다**(응답 유실 뒤 휴지통 길, main `sprint-3C-fix-sync.md` 의 표 4번). 다시 합칠 때 함께 가져간다.
4. **서버에 반영한 것은 없다.** 승인 상태는 5장.
5. **정해야 구현할 수 있는 것**(모음 표에 넣지 않고 직접 물을 것): 8 초안 0.2 의 3·5·7·13, 9 초안 0.2 의 9·14~20. 9 의 16 은 정하기 전에는 ITEM-279·280 을 통과로 바꿀 수 없다.
6. **옛 평가 검사 일부가 깨진다.** `sprint-5A-wire.md` 「다음에 깨질 옛 평가 검사」와 `sprint-5B-wire.md` 2장.

## 1. 브랜치

| 브랜치 (폴더) | 마지막 커밋 | 들어 있는 것 | 올라탄 곳 |
|---|---|---|---|
| `sprint-5b-wire` (`../todo-app-5a`) | `0bf2ba2` | 5B(알림 저장·표시) 앱 연결 + 아래 `sprint-5a-wire` 전부 | `sprint-5a-wire` |
| `sprint-5a-wire` (checkout 안 됨) | `fda74da` | 5A(날짜·반복) 앱 연결, 검토 반영, main(`85827c5`) 합침, 두 기기 무작위 시험 확장 | `sprint-5a`(`50e533f`) + main |
| `sprint-5a` (checkout 안 됨) | `50e533f` | 5A 의 겹치지 않는 화면(이전 창 작업) | main 의 옛 지점. `sprint-5a-wire` 에 포함 |
| `sprint-7a-pre` (`../todo-app-6`) | `ed17fa7` | 7A 중 데이터 연결이 필요 없는 규칙·화면(앱에 미연결) + 아래 `sprint-6-pre` | `sprint-6-pre` |
| `sprint-6-pre` (checkout 안 됨) | `90673bc` | 6A·6B 중 데이터 연결이 필요 없는 규칙·화면(앱에 미연결) | `sprint-5a` |
| `docs-7` (`../todo-app-docs7`) | 이 문서의 커밋 | 7 계약(A·B·C·전/후), 6B 계약의 바뀐 결정, 8·9 초안 수정, 결정 모음, 이 문서. **문서만** | main(`3696260` 까지 합침) |

`docs-extra`(`../todo-app-docs`)는 이 창의 것이 아니고 이미 main 에 들어 있다.

### 검토 결과와 남은 것

| 브랜치 | 검토 | 남은 지적 | 시험 (마지막) |
|---|---|---|---|
| `sprint-5b-wire` | `harness/reviews/review-5a-wire.md`, `review-merge-main.md`, `review-5b-wire.md`. 높음·중간은 모두 닫힘 | 5A: 합5~합11, 합9(위), 재17, 낮5·낮9 (`sprint-5A-wire.md`). 5B: 낮2~낮7, 재낮1~3 (`sprint-5B-wire.md`). 낮1 은 고침 | `0bf2ba2`: analyze 0 · VM 4170(건너뜀 1) · Chrome `test/core` 1650 · 뉴욕 `test/core`+`test/data` 2952 |
| `sprint-7a-pre` | `review-6-pre.md`, `review-7a-pre.md`. 높음·중간 닫힘 | 7A 낮음 재1~재4 와 1차 낮음 11건 (`sprint-7A-part.md` 6장, `review-7a-pre.md`) | `5381fe3`(뒤의 `ed17fa7` 은 문서): analyze 0 · VM 3778(건너뜀 1) · Chrome·뉴욕 `test/core` 1771 |
| `docs-7` | `review-7-reflection.md`, `review-9-8-reflection.md`. evaluator 정식 회차는 7 의 1회차만 | 7 의 정식 2회차(캡처 뒤), 8·9 의 1회차 | 해당 없음 |

`review-7-contracts.md` 는 `sprint-6-pre`·`sprint-7a-pre` 에만 있다.

### 확인하지 않은 것

- **검사용 서버:** 날짜·반복 저장, R3 건너뛰기, `set_plan`, 알림 3개 거절(T3), `recentReminders` 가 다른 설정 키를 지우지 않는지. 동기화 고침은 **모두 가짜 서버**로만 봤다.
- **브라우저 두 개:** 5A A20b(일정이 서버 값으로 돌아갈 때 안내), 실제 두 기기 겹침.
- **브라우저·기기:** 폭 세 가지 눈 확인, 캡처 대조, `run-all.sh`, apk, 안드로이드 회전·시간대·밀기.
- 8 의 `am kill` 이 포그라운드 서비스가 도는 앱을 끝내는지(8A 검수 전에 에뮬레이터에서).
- 상세 목록: `sprint-5A-wire.md` 「서버·기기에서 확인할 것」, `sprint-5B-wire.md` 3장, `sprint-6-part.md`·`sprint-7A-part.md` 「연결할 때 할 일」.

## 2. 무엇이 바뀌는가 (합치기 전에 알 것)

- `docs/spec.md`: `sprint-5a-wire` 에서 §5.6 문장 하나(「시간 지우기」 안 A, 사람 승인).
- `app/pubspec.yaml`: `flutter_localizations` (2026-12-24 허락). 새 마이그레이션 없음.
- 7 의 `docs/`·`features.json` 적용은 7 정식 2회차 승인 뒤 한 번에. 6A A25·ITEM-203 줄은 캡처를 보고 6A-2 시작 전에.

## 3. main 에 합치는 순서와 충돌

순서(권장). 각 단계 뒤에 전체 시험.

1. **`docs-7`** — 문서만. 지금 main 과 충돌 없음.
2. **main 을 `sprint-5b-wire` 에 다시 합친 뒤**, 검토하고, main 으로. 지금 충돌:
   `sync_engine.dart`, `sync_engine_detail.dart`, `sync_engine_store.dart`, `features/quick_add/quick_add.dart`, `test/data/sync/late_rpc_response_test.dart`(양쪽이 같은 이름으로 새로 만듦 — **두 시험을 모두 남긴다**), `two_device_fuzz_test.dart`.
   - 양쪽의 보호를 모두 남긴다. 견준 표: `sprint-5A-wire.md` 「main 을 합치기 전에 견준 것」·「모든 RPC·응답 처리」, main 의 `sprint-3C-fix-sync.md` 끝.
   - 합9 를 이때 푼다. 합친 뒤 `plan` 무작위 시험을 큰 씨앗 수로도 돌린다(기본 40 은 일부 보호를 못 잡는다).
3. **`sprint-7a-pre`**(`sprint-6-pre` 포함) — 지금 main 과는 충돌 없음. 2번 뒤에는 `core/rules/policies/policies.dart` 가 충돌한다(양쪽이 더하기만 했으니 모두 남긴다). `sprint-5a` 위에서 만든 것이라 2번 뒤에 합친다.

main 의 `sprint-3C-fix-sync.md` 「남은 것」에는 「남이 바꾼 **상태**가 안내 없이 내 완료로 덮인다(흔히 생길 수 있다)」가 있다. 원래 창의 항목이고 5A 를 합쳐도 그대로다.

## 4. worktree

지금 **지울 필요가 있는 것은 없고, 아무것도 지우지 않았다.** 브랜치는 어느 것도 지우지 않는다(main 에 없는 커밋이 있다).

| worktree | 상태 |
|---|---|
| `../todo-app-5a`, `../todo-app-6` | main 에 합치고 판정이 끝날 때까지 두는 것을 권장. 폴더만 지워도 커밋은 브랜치에 남는다. 지우기 전에 git 밖의 파일(`.env*`, `harness/checks/artifacts/`)을 확인한다 |
| `../todo-app-docs7` | `docs-7` 을 합칠 때까지 둔다 |
| `../todo-app-docs` | main 에 들어 있다. 이 창의 것이 아니라 지워도 되는지는 만든 쪽이 정한다 |
| `…/scratchpad/wt-meas` (detached) | 원래 창의 B17 재기용. `progress.md` 대로 **B17 뒤에** |

`../todo-app`(main)에는 커밋 안 된 것이 있다: `.gitignore`, `app/test/features/task_detail/zz_re2_natural_test.dart`, `harness/reviews/plan-6-wiring.md`(이 문서를 쓸 때). 원래 창이 쓰는 중이라 **커밋하지 않았다.**

## 5. 서버 변경의 승인 상태

| 변경 | 상태 |
|---|---|
| 7C 0.7 의 SQL 과 되돌리는 방법 | **내용 승인.** 마이그레이션 파일은 7C 를 시작할 때, DB 반영 전에 다시 확인 |
| 반복 할 일 닫기의 서버 거절 (6) | **동작만 정함**(`VERSION_CONFLICT`, 마지막 항목 체크는 남기고 닫기만 막음, 닫힌 할 일의 「이 회차 빼기」도 거절). SQL 은 없다. 「체크는 남기고 닫기만」은 오류 반환으로는 안 되어 응답 모양을 먼저 정한다. 앱 안내 문구도 없다 |
| 8 의 R11 (`source`·저장 누른 시각, 5분 여유) | **승인 전.** 8 을 시작할 때 SQL 을 보고. 서버의 5분은 앱과 같은 값 |
| 9 의 가입 기본값 마이그레이션, `delete-account` 배포, 시연용 반영 | **승인 전** |

## 6. 다음에 할 일 (순서)

전체 스프린트 순서는 main 의 `harness/progress.md` 를 따른다. 이 창의 브랜치에 관한 것만:

1. 원래 창의 지금 일(B17·재검수)을 끝낸다.
2. 3장의 1→2→3 순서로 합친다. 5A·5B 는 그 뒤 evaluator 판정.
3. 6: 서버 거절의 응답 모양과 밀린 횟수 반복의 완료(Q171)를 정하고, `sprint-6-part.md` 「연결할 때 할 일」대로 연결. main 의 `0f097af` 가 만든 연결 계획(`harness/reviews/plan-6-wiring.md`)과 함께 본다(이 창은 그 내용을 읽지 않았다).
4. 원본 캡처를 찍고 → 7 정식 2회차 → `docs/`·`features.json` 적용 → 7A 연결(`sprint-7A-part.md` 3장).
5. 9·8 은 각 차례에 정식 1회차. 그 전에 0장 5번의 물음.

### 원본에서 찍을 캡처 목록

- 7: `harness/contracts/sprint-7C.md` 끝(33장, 7A 의 좌우 넘기기·날짜 없는 완료 포함) — `docs-7`.
- 9·8·확장: `harness/reviews/capture-plan.md`.
- 5A·5B 의 원본 확인 거리: 각 wire 문서의 「original-diffs.md 에 옮길 줄」, 「사람이 정할 것」.

## 7. 결정

모은 결정은 같은 폴더의 `decisions-pending.md`. 규칙: 일을 막지 않으면 추천대로 하고 거기에 모은다. 글·할 일이 사라질 수 있음, 서버·DB 변경, 원본 확인과 다름, 새 패키지, 되돌리기 어려움이면 바로 묻는다. 사람이 먼저 볼 것은 0장이다.
