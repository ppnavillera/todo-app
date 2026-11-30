# 스프린트 3B 검수 (1회차)

## 판정: 실패

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 대상: ITEM-107, ITEM-108. 계약 `harness/contracts/sprint-3B.md`(승인 `718d5cf`), 사람 결정(2026-11-30) 1~6 을 계약보다 먼저 적용했다.
- 비교 범위: BASE `5d1629d`(계약 제안 때 HEAD) ~ END `c5c09a4`(생성자의 마지막 3B 커밋). 범위 안에서 제외한 커밋은 평가자 `b0e2483`·`718d5cf`, 사람 `a5f8608`(`android-login.sh`·settings), `0baa0f8` 의 `features.json` ITEM-109 한 줄이다.
- 생성자의 자체 점검 로그는 증거로 쓰지 않았다. 아래 수치는 모두 평가자가 직접 돌린 결과다.

이 회차는 **3회 실패 한도 중 1회차 실패**다(앱 실패 DEL·SAVE-A11Y 때문). 한도에서 빠지는 것은 안드로이드 확인 불가 부분뿐이다(H5).

실패 사유는 셋이다.
1. **B17 회귀 실패.** `run-all.sh` 종료 코드가 1 이다. `sprint-3B.mjs` 의 SAVE-A11Y 가 실패했다: 웹 접근성 트리에 수정 대화상자의 「저장」 버튼이 없다.
2. **`sprint-3.mjs` DEL 흔들림은 앱 실패다.** 화면 밖 가설은 틀렸다. 탭이 재구독하는 사이에 들어온 변경을 놓친다(아래 「DEL 가설 확인」). 사람 결정 4 에 따라 앱 실패로 친다.
3. **안드로이드 B12~B15(SC-A1~A3, ITEM-107·108)는 확인 불가.** 원인은 환경이다(H5). 같은 환경 문제가 두 번 이어져 다시 돌리지 않았다. 통과로 치지 않았다.

## 정적 검사와 단위 테스트
- `flutter analyze`: 이슈 0 (`artifacts/sprint-3B-analyze.log`)
- `flutter test` (VM): PASS 1426 / FAIL 0. 건너뜀 0, 이름에 § 가 없는 테스트 0 (`artifacts/sprint-3B-vm.json`)
- `flutter test --platform chrome`: PASS 1008 / FAIL 0 (`artifacts/sprint-3B-chrome.json`)
  - 대상: `test/core`, 복구 변환(`recovery_events_test.dart`, `@TestOn` 없음), 스프린트 3 의 순수 데이터 층 4개
- `test/core` 를 시간대별로 돌림: `TZ=Asia/Seoul` 936 = `TZ=America/New_York` 936
- `flutter build apk --debug`·`flutter build web`(`--dart-define-from-file=.env.test`): 성공
- 정책 값 검사(`policy-literals.sh`): 후보 82 → 위반 0
  - 후보는 모두 `lib/core/rules/` 안에 있다. 이번 범위에서 `lib/core` 는 바뀌지 않았다(B1). 그래서 스프린트 3 의 판단을 그대로 쓴다.
  - `policies.dart` 에 추가된 줄 0.
  - `lib/data`·`lib/platform`·`lib/app`·`lib/features` 에 300·500·3000·5000 리터럴 0.
  - `lib/data/sync` 에 시계·타이머를 직접 부른 곳 0.
  - [추정]·[미확인] 새 값 없음.

## 명세 추적 대조
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| 00 §8.1 「네트워크 복구」 (Q68 임시) | 계약 B8 상태열 7개(`[wifi]`→0, `[none,wifi]`→1, `[wifi,none,mobile]`→1, `[none,none,wifi]`→1, `[wifi,mobile]`→0, `[none]`→0, `[wifi,none]`→0), 첫 값이 조회로 들어오는 갈래와 첫 이벤트로 들어오는 갈래 각각 | `test/platform/connectivity/recovery_events_test.dart` (VM·Chrome) | 있음, 값이 계약 표와 같다 |
| 〃 | 조회 none 뒤 [wifi]→1, 조회 wifi 뒤 [wifi]→0, 늦은 조회 none 은 버림→0, 조회 실패 → [none,wifi]→1, 스트림 오류를 삼킴 | 같은 파일 | 있음 |
| 00 §8.1 당겨오는 때 (안드로이드, 3B 몫) | 복구 → 보류 쓰기 없이 당겨오기 1번 / 보류 쓰기 보냄 | `test/app/sync_session_recovery_test.dart` | 있음 |
| 00 §8.1 쓰기 | `updateTask` 가 `{title}` 로 1번 불림, 로컬 먼저, 같은 값·공백 → 호출 없음(Q73), 던지면 `저장 오류` 줄 | `test/features/task_list/edit_dialog_test.dart` | 있음 |
| 00 §8.1 쓰기 「대기열이 순서대로」 | 파일 DB 를 닫았다 다시 열어도 `update_row`·`update_row`·`rpc`·`trash_tasks` 가 그 순서로 남고 그 순서로 보낸다 | `test/data/local/queue_reopen_test.dart` | 있음 |
| B-flutter §4.3 (Q72 임시) | 끊긴 채 콜드 스타트 → 받은편지함, 로그아웃(null) → 로그인 화면 | `test/app/offline_cold_start_test.dart` | 있음 |
| 00 §8.3 U1 | 서버 값 + 「다른 기기에서 바뀜」 / 같은 값이면 안내 없음(Q60) | 스프린트 3 단위 테스트 + `sprint-3B.mjs` B16 (평가자) | 있음 |

빠진 줄 없음. 새 테스트 파일 6개, 35개 이름에 모두 § 가 있다. 임시 처리 테스트 이름에는 질문 번호가 있다.

## 검증 스크립트 결과
- 이번 스프린트
  - `sprint-3B.sh`: PASS 14 / FAIL 0 (B1~B11, B19~B21)
  - `sprint-3B.mjs`: PASS 4 / FAIL 1
    - PASS: EDIT, B16(같은 값), B16, PE
    - FAIL: SAVE-A11Y
  - `sprint-3B-b18.sh` (`SPRINT3B_B18=1`): PASS 1 (B18)
  - `sprint-3B-android.sh` (`SPRINT3B_ANDROID=1`, 따로 실행): E0~E4 는 PASS. E7(로그인)에서 환경 때문에 멈췄고, B12~B15 는 **확인 불가**.
- 회귀 검사: `run-all.sh` 종료 코드 **1** (`artifacts/sprint-3B-eval-runall-1.log`)
  - OK: `sprint-0-android`(SKIP), `0-web`, `0`, `1.mjs`, `1.sh`, `1T.mjs`, `1T.sh`(A31 갱신분 포함 11), `2.sh`(A42 갱신분 포함 21), `3.mjs` 10(이번 회차에는 DEL 통과), `3.sh` 40, `3B-android`(SKIP), `3B.sh` 14, `sync-acceptance` 7
  - FAIL: `sprint-3B.mjs` SAVE-A11Y
  - 페이지 예외 0
- `guard.sh`: 통과

### 평가자가 갱신한 기존 스크립트 (계약 「회귀 확인」 1·2)
- `sprint-1T.sh` A31
  - 허용 목록에 `connectivity_plus`·`integration_test` 를 더했다.
  - 추출에서 `sdk:` 줄을 뺐다.
  - 금지 목록에서는 `connectivity_plus` 만 뺐다.
  - `outside_plat`·`feat_plat` 검사는 그대로 두었다.
- `sprint-2.sh` A42
  - `dependencies` 에는 `connectivity_plus` 만 더 허용한다.
  - `dev_dependencies` 에는 `rrule`·`integration_test` 만 허용한다.
  - 나머지 검사는 그대로 두었다.

### DEL 가설 확인 (사람 결정 4)
가설은 이것이었다: A31·A36 이 할 일을 더해 목록이 길어지면, 지울 할 일이 화면 밖으로 밀려 접근성 트리에 없다. **이 가설은 틀렸다. 앱 실패로 판정한다.**

- **실패 때 화면**: 생성자의 `artifacts/sprint-3-del.png` 에는 행이 5개뿐이고 1280×900 화면의 아래쪽이 비어 있다. 화면 밖으로 밀릴 길이가 아니다.
- **진단을 넣은 사본으로 재현** (`artifacts/sprint-3-diag.mjs`, 커밋하지 않음)
  - `A31,A36,DEL` 을 6번 돌려 1번 실패했다. 원본 `sprint-3.mjs` 는 3번 중 1번 실패했다. 이번 `run-all` 에서는 통과했다.
  - 합치면 10번 중 2번 실패다.
  - 실패한 회차의 기록(`artifacts/sprint-3B-eval-del-diag-6.log`)
    - 서버에는 행이 있다.
    - 목록을 끝까지 굴려도 안 보인다. 화면을 1280×3000 으로 늘려도 안 보인다. 30초를 더 기다려도 안 보인다.
    - 넣은 뒤 WebSocket 으로 `postgres_changes` 프레임이 한 번도 오지 않았다.
    - 넣은 뒤 384ms 에 `system`(sync-signals) 메시지가 왔다.
    - 넣은 뒤 `tasks` GET 은 없었다. 앞선 당겨오기의 뒷부분만 있었다.
- **원인 재현** (`artifacts/sprint-3B-race-diag.mjs`, 로그 `artifacts/sprint-3B-eval-race-diag2.log`)
  - 순서: 탭을 숨겼다가 다시 보이게 한다 → 재가입 응답(`phx_reply`)이 오고, 그 뒤 당겨오기의 `tasks` GET 이 끝난다 → 그 직후 REST 로 할 일을 넣는다.
  - 3번 중 1번은 서버의 `{"message":"Subscribed to PostgreSQL",…}` 가 **넣은 뒤 496ms** 에 왔다. 그 회차에는 신호가 오지 않았고, 20초 동안 화면에 나타나지 않았다.
- **판정**
  - `lib/data/remote/supabase_remote.dart` 의 `subscribeSignals` 는 `RealtimeSubscribeStatus.subscribed`(가입 응답) 때 `onConnected` → 당겨오기를 한다.
  - 서버 쪽 postgres 변경 구독은 그보다 늦게 준비된다(`system` "Subscribed to PostgreSQL").
  - 그 사이에 커밋된 변경은 신호도 당겨오기도 받지 못한다. 다음 계기(다른 변경 신호, 숨김→보임, 복구)가 올 때까지 화면에 없다.
  - 검사 스크립트의 문제가 아니다. 그래서 `sprint-3.mjs` 는 고치지 않았다.
  - 3B 가 만든 결함은 아니다. 생성자는 스프린트 전 코드에서도 2번 중 1번 재현했고, 같은 구조가 1T 의 처음 구독에도 있다. 그래도 사람 결정 4 에 따라 앱 실패로 친다.

## 동기화 (`harness/sync-contract.md`, 3B 까지 해당하는 줄)
| 수단 | 시나리오 | 결과 | 걸린 시간 / 근거 |
|---|---|---|---|
| E2E | S1~S5 | PASS | `sync-acceptance.mjs` 7 pass (`run-all`) |
| E2E | (S1 계열) 재구독 직후의 변경 | **FAIL (간헐)** | 위 DEL 가설 확인 |
| 에뮬레이터 | A1 / A2 / A3 | **확인 불가** | 환경(아래 「확인 필요」 1). 통과로 치지 않음 |
| 단위 테스트 | U1~U7 | PASS | VM 1426 통과(스프린트 3 테스트 그대로) |
| 웹 E2E | U1 (B16) | PASS | 막은 채 REST 가 version 1→2 → 탭에서 다른 값 저장 → 풀면 서버 값이 남고 「다른 기기에서 바뀜」, 동기화 오류 0 (2884ms). 같은 값이면 안내 없음 |
| SQL | D1~D4 | 이번에 서버 변경 없음 | `supabase/` 변경 0 (B3) |

- 명세 일치: `lib/data`·`supabase/` 는 이번 범위에서 바뀌지 않았다(`git diff --stat 5d1629d..c5c09a4 -- app/lib/data` 0). 그래서 스프린트 3 의 대조가 그대로 유효하다.

## 원본 화면 비교
| 화면 | 화면 크기 | 원본 파일 | layout | pixel | 크게 다른 영역 |
|---|---|---|---|---|---|
| 임시 수정 대화상자 (Q61) | 390·800·1280 | 확인 불가: `harness/reference/` 에 README 만 있음 | — | — | — |

## 계약 기준
| # | 기준 | 방식 | 결과 | 근거 |
|---|---|---|---|---|
| B1 | 바뀐 경로 | 자동 | 통과 | `sprint-3B.sh` B1 |
| B2 | 패키지·락·비밀값·계정 값·app/build | 자동 | 통과 | 새 의존성은 `connectivity_plus` 와 dev `integration_test` 뿐이다. drift·sqlite3 계열 6개의 버전이 같다. 계정 값 일치는 커밋 파일 0, 메시지·패치 0. `app/build`·`.dart_tool` 추적 0 |
| B3 | 서버 불변 | 자동 | 통과 | `supabase/` 0 |
| B4 | 플랫폼 분리 | 자동 | 통과 | `connectivity_plus` 를 가져오는 파일은 `lib/platform/connectivity/android/connectivity_android.dart` 하나뿐이다. web build 성공 |
| B5 | 정책 값 | 자동 | 통과 | 위 정적 검사 |
| B6 | analyze·test·Chrome·NY·빌드 | 자동 | 통과 | 위 정적 검사 |
| B7 | 소스 매니페스트 | 자동 | 통과 | 변경 0. `sprint-0.sh` A10 OK |
| B8 | 복구 변환 | 단위 | 통과 | 계약 경우 7×2 + 5, VM·Chrome |
| B9 | 복구 → 엔진 | 단위 | 통과 | |
| B10 | 수정 대화상자 (위젯) | 단위 | 통과 | 5개 |
| B11 | 끊긴 채 콜드 스타트 (위젯) | 단위 | 통과 | 2개 |
| B12 | SC-A1 비행기 모드 편집 | 자동 | **확인 불가** | E7 에서 멈춤(환경). 「확인 필요」 1 |
| B13 | SC-A2 복구 (+ 보류 쓰기 없는 복구) | 자동 | **확인 불가** | 〃 |
| B14 | SC-A3 끊긴 채 껐다 켜기 | 자동 | **확인 불가** | 〃 |
| B15 | logcat 청결 | 자동+직접 | **확인 불가** | 〃. 멈춘 뒤 기기에 「할일앱 isn't responding」(ANR) 대화상자가 떠 있었다 |
| B16 | 웹 U1 E2E | 자동 | 통과 (조작 일부 대체) | 동기화 결과는 통과했다. 「저장」 이 웹 접근성 트리에 없어 Enter(칸의 onSubmitted)로 저장했다 → SAVE-A11Y |
| B17 | 회귀 `run-all.sh` 종료 코드 0, 페이지 예외 0 | 자동 | **실패** | 종료 코드 1. 이번 회차의 유일한 원인은 평가자가 이번에 새로 넣은 검사 SAVE-A11Y 다(근거: 계약 단계 3 의 8번, criteria §4). DEL 간헐 실패도 앱 실패로 판정(이번 run-all 회차에서는 통과) |
| B18 | integration_test 절차 | 자동+직접 | 통과 | 아래 참고 |
| B19 | 명세 추적 | 자동+직접 | 통과 | 위 대조 표 |
| B20 | 기록 | 자동+직접 | 통과 | 커밋 제목 형식, progress 항목, Q68·Q72·Q73. 권장 1 참고 |
| B21 | 임시 처리 구현 | 자동+직접 | 통과 | 주석 5/5, 테스트 Q68 23·Q72 2·Q73 3·Q61 2 |
| D1 | 임시 화면 겹침·잘림 | 직접 | 웹 통과 / 에뮬레이터·`저장 오류` 줄 확인 불가 | 아래 참고 |
| D2 | 복구 판정·`updateTask` 호출이 한 곳 | 직접 | 통과 | 복구 판정은 `recovery_events.dart` 한 곳, 어댑터는 플러그인 원천과 표지만 넣는다. 웹 `online` 구현은 별도 경로다. `lib/features` 의 `updateTask` 호출은 `inbox_screen.dart` 336행 한 곳 |
| SAVE-A11Y | 대화상자 버튼 「저장」 이 웹 접근성 트리에 있음 (계약 단계 3 의 8번, criteria 「Flutter 웹 테스트 준비」) | 자동 | **실패** | 아래 참고 |

**B18 근거** (`artifacts/sprint-3B-eval-b18.log`, 통합 테스트 로그 `artifacts/sprint-3B-integration-20261130-102738.log`)
- 줄 순서(사람 결정 2 의 기준)
  - 38행 `✓ Built`
  - 39행 `[G6] 임시 정의 파일 삭제`
  - 40행 `Installing …`
  - 41행 첫 테스트 이름 줄
  - 이어서 `All tests passed!`
- 앱 데이터
  - 앱 패키지: 실행 전 1 → 실행 뒤 0. 로컬 DB: 1 → 0. 생성자의 G3b 기록과 같다.
- 임시 파일과 계정 값
  - 시스템 임시 폴더에 남은 `defines.json` 0.
  - 계정 값 일치: 로그 줄 0, 다시 만든 일반 apk 의 570개 항목 중 0.
  - apk 검색 방법의 양성 대조: 같은 방법으로 `SUPABASE_URL` 을 찾으면 1개 항목에서 나온다.
- git: `check-ignore` 됨, 추적 0, status 0. 일반 apk 를 다시 만들었다.
- 시험 파일 본문을 읽었다. 조작은 `bySemanticsLabel` 로 하고, 끝에 R6 `purge_tasks(p_skip_trash)` 를 부른다.

**SAVE-A11Y 근거** (`artifacts/sprint-3B-eval-mjs-3.log`, 탐색 `artifacts/sprint-3B-probe-save.mjs`)
- 대화상자를 연 채 3초를 기다린 뒤 `flt-semantics` 노드를 덤프했다.
  - 있는 노드: `alertdialog`, `role=group aria-label=제목 수정`, 입력칸 노드, 바깥 「Dismiss」 버튼.
  - 「저장」 노드가 없다. `getByRole('button',{name:'저장'})` 와 `getByLabel('저장')` 둘 다 0개다.
- `{제목} 수정` 버튼은 `container: true` 로 감싸 웹 트리에 나온다. 「저장」 의 `Semantics` 에는 `container: true` 가 없다(`inbox_screen.dart` `_EditTitleDialogState.build` 의 actions). **원인으로 보이지만 증명하지는 않았다.**
- 위젯 테스트(B10)는 이것을 못 잡는다. 테스트의 의미 트리가 웹 엔진의 트리와 다르기 때문이다.

**D1 근거**
- 웹 폭 390·800·1280 에서 찍은 화면: `artifacts/sprint-3B-d1-dialog-{390,800,1280}.png`, `artifacts/sprint-3B-d1-notice-{390,800,1280}.png`
- 대화상자·칸·「저장」·「다른 기기에서 바뀜」 줄에 겹침, 잘림, 넘침이 없다. 390 폭에서 긴 제목은 칸 안에서 가로로 밀린다. 보통의 입력칸 동작이다.
- 에뮬레이터 화면: 안드로이드 검사가 멈춰서 확인 불가.
- `저장 오류` 줄: 실제 앱에서 `updateTask` 를 던지게 할 방법이 없어 확인 불가. 위젯 테스트로 통과 처리하지 않았다.

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 8 | 8 | 임시 화면(Q61)이라 문구·위치는 채점에서 뺐다. `updateTask` 로 로컬 먼저 고치고 대기열에 넣는 것은 00 §8.1 과 같다(EDIT: 화면 202ms, 서버 version +1) |
| 명세 추적 | 9 | 8 | 빠진 줄 없음 |
| 동기화 | **4** | 8 | A1~A3 확인 불가, 재구독 사이 변경을 놓침(간헐 FAIL) |
| 기능성 | 7 | 7 | 웹에서 고치기는 끝까지 된다. 안드로이드 흐름은 확인 불가 |
| 제품 완성도 | 7 | 6 | 스텁 없음 |
| 디자인 품질 | 7 | 6 | 기존 화면과 같은 테마. 원본 자산 없음(SWEEP 0) |
| 완성도(craft) | 7 | 6 | D1 웹 세 폭 문제 없음 |
| 코드 상태 | 7 | 6 | analyze 0, 중복 없음(D2) |

## 필수 수정 (실패 사유)
1. **[재구독 사이 변경 누락]** `lib/data/remote/supabase_remote.dart` `subscribeSignals` / `lib/data/sync/sync_engine.dart` `_onConnected`
   - 증상: 탭이 다시 보이거나 처음 구독할 때 문제가 생긴다. 가입 응답(`subscribed`) 때의 당겨오기가 끝난 뒤, 서버의 postgres 변경 구독 확인(`system` "Subscribed to PostgreSQL")이 오기 전에 다른 기기가 바꾼 행은 신호가 오지 않는다. 다음 계기까지 화면에 나오지 않는다.
   - 재현
     - `SPRINT3_ONLY=A31,A36,DEL node harness/checks/sprint-3.mjs` 를 돌리면 10번 중 2번 「삭제할 할 일이 화면에 안 보임」.
     - 결정적 재현은 `node harness/checks/artifacts/sprint-3B-race-diag.mjs`: 재가입 응답 뒤 `tasks` GET 이 끝나자마자 넣는다.
   - 기대: 구독 중인 화면은 다른 기기의 변경을 신호 경로 안에 당겨 온다(00 §8.1 「구독 신호」, sync-contract S1).
   - 고치는 방법 예: postgres 변경 구독이 확인된 시점(`system` 메시지, 또는 그에 맞는 SDK 콜백)에 한 번 더 당겨온다.
   - 확인한 것은 탭이 숨김 → 보임으로 재구독하는 경로뿐이다. 1T 의 처음 구독에도 같은 틈이 있을 것으로 보지만 **미확인**이다.
   - 아티팩트: `artifacts/sprint-3B-eval-del-diag-6.log`, `artifacts/sprint-3B-eval-race-diag2.log`, `artifacts/sprint-3B-diag-diag-del.png`
2. **[웹 접근성 이름 「저장」]** (평가자가 이번 회차에 새로 넣은 검사 SAVE-A11Y. 근거는 계약 단계 3 의 8번 「버튼 `저장`」, criteria §4 「테스트할 위젯에 Semantics(label)」) `app/lib/features/task_list/inbox_screen.dart` `_EditTitleDialogState.build` actions 의 `Semantics(label: '저장', …)`
   - 증상: 웹의 `flt-semantics` 트리에 노드가 생기지 않는다. 그래서 `run-all.sh` 가 종료 코드 1 이 된다(SAVE-A11Y).
   - 재현: `node harness/checks/sprint-3B.mjs` → `FAIL SAVE-A11Y`.
   - 기대: 계약 단계 3 의 8번 「버튼 `저장`」, criteria §4 「테스트할 위젯에 Semantics(label)」, B16 을 접근성 이름으로 조작할 수 있어야 한다.
   - 고친 뒤 확인할 것: 같은 이름이 안드로이드 uiautomator 에도 계속 보이는지.
3. **[재검수 조건] 안드로이드 B12~B15 를 다시 돌려야 한다.** 환경을 복구한 뒤에 한다(「확인 필요」 1). 이것은 코드 수정이 아니다. 다만 확인 불가는 통과가 아니라서 ITEM-107·108 을 통과로 둘 수 없다.

## 권장 수정
- `docs/open-questions.md` Q72 의 「에뮬레이터 확인은 사람 확인을 기다린다」 문장이 낡았다. G5 는 `c5c09a4` 에서 끝났다. `progress.md` 에는 결과가 있다.

## 확인 필요
1. **H5 — 안드로이드 검사가 두 번 이어서 멈췄다(다시 돌리지 않음).** 이 부분만 3회 실패 한도에 세지 않는다. 두 번의 증상이 달라 「같은 환경 문제가 두 번」인지는 사람이 정해 주세요.
   - 1번째: `sprint-3B-android.sh` 의 E7 에서 `android-login.sh` 가 종료 1 로 끝났다(`line 53: $1: unbound variable`, 빈 좌표로 `tap`). 그 뒤 기기는 런처의 앱 목록 화면에 있었다. **평가자 스크립트 탓일 수 있다**: E4 에서 로그인 칸에 글을 친 뒤 `force-stop` 하고 바로 `android-login.sh` 를 불렀다. 그때 자판 표시(`mInputShown`)가 남아 있으면 그 스크립트의 `hide_keyboard` 가 뒤로 가기를 보낸다. 스크립트를 고쳤다(E4 뒤 `mInputShown=false` 를 기다림). 고친 스크립트는 아직 돌려 보지 않았다.
   - 2번째: 바로 `android-login.sh` 를 손으로 다시 돌렸다. 「FAIL LOGIN 60초 안에 로그인 화면이 닫히지 않음」. 화면에는 시스템 대화상자 「할일앱 isn't responding」(Close app / Wait)이 떠 있었다.
     - logcat(`artifacts/sprint-3B-eval-anr.log`): `ANR in io.github.ppnavillera.halilapp`, `Reason: Input dispatching timed out`, Load 11.16/14.43/13.44, 앱 CPU 46%, major fault 4021, 전체 76%(irq 33%).
   - 기기 상태
     - 켜진 지 6시간 31분, load average 22.
     - 메모리 2.5GB 중 여유 약 210MB, 스왑 867MB 사용, iowait 48%.
     - 그때 앱의 CPU 는 3.8%, RES 649MB.
   - 판단: 2번째는 자원이 고갈된 상태(메모리 부족과 major fault 로 페이징)에서 난 ANR 로 본다. 계약 「알려진 위험」(여유 메모리 약 215MB)과 맞는다. 다만 앱의 메인 스레드가 막혔을 가능성은 배제하지 못했다.
   - 사람에게 요청: 에뮬레이터 콜드 부팅(`-no-snapshot-load`)과 메모리 늘리기 등을 검토해 주세요.
   - 지금 기기 상태
     - 일반 디버그 apk(계정 값 없음)가 설치돼 있다.
     - 앱 데이터는 지워졌다. B18 이 앱을 지웠고, 평가자 스크립트가 `pm clear` 했다.
     - 로그인되지 않은 채 ANR 대화상자가 떠 있다.
     - 비행기 모드는 꺼져 있다.
2. `android-login.sh`(사람 파일)의 `hide_keyboard` 문제
   - `mInputShown=true` 만 보고 `keyevent 4`(뒤로)를 보낸다. 자판이 이미 닫히는 중이면 앱을 뒤로 내보낼 수 있다. 생성자도 「뒤로 가기로 앱이 홈으로 나감」을 기록했다.
   - 화면에 없는 좌표로 `tap` 을 부르면 `set -u` 오류로 끝난다.
   - 사람이 고칠지 정해 주세요.
3. 아직 기기에서 확인하지 못한 것
   - `sprint-3B-android.sh` 의 E5~E8 과 B12~B15 는 이번에 기기에서 한 번도 끝까지 돌지 못했다.
   - 기기 안 `nc -z -w 2 <호스트 이름> 443` 은 따로 시험했다: 연결된 상태 0, 없는 호스트 1. 비행기 모드에서의 음성 대조는 스크립트의 E6 이 하는데, 돌지 못했다.
4. SAVE-A11Y 는 평가자가 이번에 새로 넣은 검사라 `run-all` 을 막는다. 고친 뒤에도 Flutter 웹이 그 노드를 내보내지 못하면, 이 검사가 계속 `run-all` 을 막아야 하는지는 사람이 정해 주세요.
5. 필수 수정 1 은 스프린트 1T·3 의 동기화 코드(`supabase_remote.dart`, `_onConnected`)를 고쳐야 한다. 경로는 B1 허용 범위 안이다. 다만 계약 「만들지 않는 것」에 「충돌 처리·대기열·로컬 DB 구조(스프린트 3)도 바꾸지 않는다」는 문장이 있다. 이 수정이 3B 범위인지 오케스트레이터나 사람이 확인해 주세요(생성자가 계약 문장 때문에 막히지 않게).
6. 임시 처리(Q61·Q68·Q72·Q73) 부분은 통과 근거로 세지 않았다. 계약 「임시 처리 표시」대로 계약 구현만 판정했다.

## features.json 변경
- passes → true: 없음. ITEM-107·108 은 `false` 그대로다(B12~B15 확인 불가, B17 실패).
