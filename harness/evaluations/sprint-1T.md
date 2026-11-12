# 스프린트 1T 검수 (2회차, evaluator, 2026-11-12)

## 판정: 통과

- 평가자 모델: Fable 5.2 (`claude-fable-5-2`). 대상 HEAD `4eb70c6` (1회차 뒤 커밋 3개: `1ad8252` fix, `edd7367` test, `4eb70c6` docs). 1회차 기록은 이 파일 아래쪽에 그대로 둔다.
- 1회차 필수 수정 2건이 고쳐졌고, 계약 기준 A1~A42·D1·D2 통과, D3 확인 불가(선택, 판정에 쓰지 않음). 합격 조건 S1~S5(A36~A40)·U5~U7(A12~A14) 통과. 품질 기준 전부 합격선 이상. `run-all.sh` exit 0.
- 1회차 뒤 바뀐 것(`git diff dfd3fc0..HEAD`): `app/lib` 3개(`app/auth_gate.dart`, `data/local/drift_local_store.dart`, `data/sync/sync_engine.dart`), 테스트 4개(새 2, 이름 고침 1, 가짜 인증 1), `harness/progress.md`. `supabase/`·`app/pubspec.*`·`app/android`·`app/web`·`lib/features`·`lib/dev` 변경 0. 그래서 `db-push-test.sh`(A1)는 다시 부르지 않았고, SQL 테스트·apk 빌드·E2E·회귀는 전부 다시 돌렸다.
- `guard.sh` 통과(검수 시작, `init.sh --test`, `db-test-remote.sh`, `run-all.sh`, 보조 스크립트마다). 검사용 프로젝트만 썼고 service role 키를 쓰지 않았으며 `.env*` 값을 출력하지 않았다. 가입·재설정 메일 없음. 검사 데이터는 사용자 토큰 R6 로 지웠고 `tasks` 행 수가 검사 전과 같다(1).
- 평가자 스크립트 변경(기록만, 판정 조건 그대로): `sprint-0-web.mjs`·`sprint-1T.mjs`·`sync-acceptance.mjs` 가 검사 전체의 페이지 예외 수를 `INFO PE …` 한 줄로 찍고 스택을 `artifacts/*-pageerrors.log` 에 남긴다(`sync-acceptance.mjs` 는 A·D 화면도 듣게 함). `INFO` 줄은 `run-all.sh` 의 PASS/FAIL 집계에 들지 않는다.

## 필수 수정 재확인

### 필수 수정 1 — 인증 스트림 오류 (`app/lib/app/auth_gate.dart:29~39`): 고쳐짐
- 바뀐 것: `userIdChanges.listen(…, onError: (Object _) {})`. 오류는 화면 상태를 바꾸지 않는다.
- 세션·보안 판단: 문제 없음. 쓰는 SDK(`pubspec.lock` gotrue 2.27.3)의 `_doRefresh` 를 읽어 확인했다. 갱신 토큰이 무효면(다시 시도할 수 없는 `AuthException`) `_removeSession()` 뒤 `signedOut` 이벤트를 보내고(→ `session == null` → `AuthGate` 가 로그인 화면으로), 스트림 오류(`notifyException`)는 다시 시도할 수 있는 실패(`AuthRetryableFetchException`)·예상 못 한 실패에만 넣는다. 그러니 「오류만으로는 로그아웃하지 않는다」가 SDK 동작과 맞고, 끊긴 세션이 화면에 남는 경로가 없다. 오류가 난 상태로 받은편지함이 남아 있어도 보이는 것은 그 사용자의 로컬 DB(Q32, 사용자별) 뿐이고 서버 쓰기·읽기는 401 로 막혀 엔진의 갱신·재시도 경로를 탄다. 오류 기록은 SDK 가 `_log.warning` 으로 남긴다.
- 삼키는 범위: 이 구독 하나의 스트림 오류뿐이다. 재설정 화면(`lib/dev/supabase_probe_auth.dart`, 변경 0)은 자기 구독으로 오류를 그대로 표시한다(`sprint-0-web.mjs` A9: 「잡히지 않음」 + 오류 문구 표시 PASS).
- 실행 확인: `sprint-0-web.mjs` A9 PASS 6/6(단독 5번 + `run-all.sh`), 페이지 예외 0. 위젯 테스트 `test/app/auth_gate_test.dart` 2개 통과(로그아웃 상태·로그인 상태에서 `addError`, 그 뒤 로그인·원격 로그아웃이 계속 듣는지까지).

### 필수 수정 2 — 세션 닫기 중 drift 오류 (`drift_local_store.dart:248~258`, `sync_engine.dart:236~252`): 고쳐짐
- 바뀐 것: (a) `DriftLocalStore.close()` 가 `doWhenOpened` 로 열기가 끝나기를 기다린 뒤 닫는다(열기 실패는 넘기고 닫기는 계속). (b) `SyncEngine._runFlush` 가 `_disposed` 일 때의 오류만 삼키고 아니면 `rethrow`.
- 삼키는 범위 판단: 좁다. `SyncSession.dispose()` 는 `engine.dispose()`(`_disposed = true`, 동기) 다음에 `store.close()` 를 부르므로 닫기 때문에 난 오류는 늘 `_disposed` 뒤에 온다. `_disposed` 가 아닐 때의 오류는 전과 같이 올라간다(단위 테스트 「닫는 중이 아닐 때의 전송 오류는 숨기지 않는다」). 서버 오류(`RemoteException`)의 일시/영구 분류·`failed` 표시·재시도 경로는 `_flushOnce` 안에서 그대로 처리되고 이 `try` 에 닿지 않는다. 닫는 중에 보내다 만 항목은 대기열(로컬 DB)에 남고 넣기는 같은 ID 로 한 번만 반영된다(00 §8.1, A17). 당겨오기 쪽(`_runPull`)은 원래 모든 오류를 받아 재시도를 예약하고, `_scheduleRetry` 는 `_disposed` 면 아무것도 하지 않는다. 화면의 읽기는 `StreamBuilder` 가 받는다.
- 실행 확인(강화): 흐름 「`/dev` 인증 확인 화면에서 로그인 → `/reset-password` 새로 열기 → 로그아웃」
  - `sprint-0-web.mjs` 단독 5번: 5번 모두 5 pass, 검사 전체 페이지 예외 0 (`artifacts/ev1T2-web-run{1..5}.log`, `ev1T2-web-pageerrors-run{1..5}.log` 모두 빈 파일).
  - 로그아웃 시점을 바꾼 보조 스크립트 7번(버튼이 보이자마자 0ms ×2, 50, 150, 400, 1000, 3000ms): 7번 모두 페이지 예외·콘솔 오류 0, 로그아웃 뒤 `/` 는 로그인 화면 (`artifacts/ev1T2-logout-stress.log`, 스크립트 `artifacts/ev1T2-logout-stress.mjs`).
  - `run-all.sh` 안의 실행 1번: 0건. 합계 13번 중 0번(1회차는 고치기 전 코드에서 3번 중 2번).
- 단위 테스트 `test/data/local/local_store_close_test.dart` 4개 통과.

### 「고치기 전 코드에서 새 테스트가 실패한다」는 generator 주장
- 실행으로는 **확인 불가**: 고치기 전 `lib` 3개를 임시 사본에 놓고 새 테스트를 돌리려 했으나 그 명령이 권한에서 거부됐다(앱 코드를 되돌리는 방법은 평가자가 쓰지 않는다). generator 가 남긴 `artifacts/fix1T-web-prefix2-run{1..4}.log` 는 PASS 줄뿐이고 `Channel was closed` 문자열이 없어 주장의 근거가 되지 못한다(예외 스택 파일은 뒤 실행이 덮어썼다).
- 코드 읽기 판단: 새 테스트 6개 중 4개는 고치기 전 코드에서 실패하게 짜여 있다. `auth_gate_test` 2개는 가짜 인증의 broadcast 스트림에 `addError` 하므로 `onError` 가 없으면 잡히지 않는 오류가 되어 `tester.takeException()` 이 null 이 아니다. `local_store_close_test` 첫째는 `close()` 가 곧바로 연결을 닫으면 `executor.closed` 가 true 가 되어 「열기가 끝나기 전에는 닫지 않는다」 단정이 깨진다. 셋째는 `_runFlush` 에 `try` 가 없으면 `unawaited(flush())` 의 오류가 zone 으로 나가 `errors` 가 비지 않는다. 둘째·넷째는 고치기 전에도 통과하는 테스트다(열기 실패 뒤 닫기, 숨기지 않음 확인).

## 정적 검사와 단위 테스트
- `flutter analyze`: 경고 0 (`artifacts/ev1T2-analyze.log`)
- `flutter test` (VM): PASS 177 / FAIL 0 (`artifacts/ev1T2-test-vm.log`; 1회차 171 + 새 6)
- `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart`: PASS 31 / FAIL 0 (`artifacts/ev1T2-test-chrome.log`)
- `flutter build apk --debug --dart-define-from-file=.env.test`: 성공 (`artifacts/ev1T2-apk.log`)
- 정책 값 검사 (`policy-literals.sh`): 후보 1 → 위반 0. 후보는 1회차와 같은 `pullPageSize=500` ↔ `autosave_delay.dart:12` `burstGap`(spec §5.2 [확인] 값, 우연히 같은 숫자). `lib/data`·`features`·`platform`·`app` 의 300·500·3000·5000 리터럴 0. 바뀐 3개 파일에 새 숫자·문자열 정책 값 없음.
- 순수성: `lib/core/rules` 에 Flutter·Supabase·drift·Riverpod·`dart:ui`·`DateTime.now` 0, `lib/data/sync` 에 `DateTime.now`·`Timer` 직접 호출 0 (`sprint-1T.sh` A10·A24, `rules_purity_test` 통과).
- SQL 테스트 (`db-test-remote.sh`, 사람 승인): 파일 13개, ok 651, not ok 0, 실패 파일 0 (`artifacts/ev1T2-dbtest.log`). 1회차와 같다.

## 명세 추적 대조
1회차 표의 줄은 그대로 유효하다(해당 테스트 파일은 이름 2개 말고 바뀌지 않았고 전부 다시 통과). 이번에 더해진 줄:

| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| 00 §6 세션 처리 (계약 A29, 1회차 필수 수정 1) | 로그아웃 상태에서 스트림 오류 → 로그인 화면 유지·예외 없음·그 뒤 로그인 됨 / 로그인 상태에서 오류 → 받은편지함 유지, 세션이 실제로 끊기면(null) 로그인 화면 | `test/app/auth_gate_test.dart` (2개, 이름에 `00 §6`) | 있음 |
| 00 §6·§8.1 (계약 A29, 필수 수정 2) | 열리는 중 닫기 → 읽기 오류 없이 끝나고 열린 뒤에 닫힘 / 열기 실패 뒤 닫기 / dispose 뒤 오류 삼킴 / dispose 전 오류는 올림 | `test/data/local/local_store_close_test.dart` (4개, 이름에 `00 §6`) | 있음 |
| 00 §3, §11.6, Q32 (1회차 권장 수정 1) | 사용자별 DB 이름·행 분리 | `test/data/local/local_store_test.dart` 125·130행 이름이 `00 §3 · §11.6 · Q32 …` 로 바뀜 | 있음 |

빠진 줄: 없음. 테스트 이름에 § 없는 것: 없음.

## 검증 스크립트 결과
- 이번 스프린트: `sprint-1T.mjs` → PASS 5 / FAIL 0 (A33·A34·A35·A41·A42), `sprint-1T.sh` → PASS 11 / FAIL 0 (A2·A8·A10·A11·A24·A29·A31·A32·A30a·A30b·A9), `sync-acceptance.mjs` → PASS 6 / FAIL 0 (S1~S5 + S9). 로그 `artifacts/run-all-sprint-1T.mjs.log`, `run-all-sprint-1T.sh.log`, `run-all-sync-acceptance.mjs.log`.
- 회귀 검사: `run-all.sh` → **exit 0** (`artifacts/ev1T2-runall.log`). GUARD 통과, SWEEP 0건, `sprint-0-android.sh` OK(0 pass), `sprint-0-web.mjs` OK(5 pass, 1회차에 실패하던 A9 포함), `sprint-0.sh` OK(13), `sprint-1.mjs` OK(30), `sprint-1.sh` OK(4), `sprint-1T.mjs` OK(5), `sprint-1T.sh` OK(11), `sync-acceptance.mjs` OK(6).
- 페이지 예외(검사 전체, 기록): `sprint-0-web.mjs` 0건, `sprint-1T.mjs` 0건, `sync-acceptance.mjs`(A·B·C·D 화면) 0건. 직접 확인 보조 스크립트(D1·D2) 0건.
- `guard.sh`: 통과

## 동기화 (`harness/sync-contract.md`, 이번 스프린트까지 해당하는 줄만)
| 수단 | 시나리오 | 결과 | 걸린 시간 / 근거 |
|---|---|---|---|
| E2E | S1 A 추가 → B 나타남 | PASS | B 반영 842ms |
| E2E | S2 B 삭제 → A 사라짐 | PASS | B 로컬 130ms, A 반영 1439ms, 서버 `deleted_at` 켜짐(REST) |
| E2E | S3 B 끊고 A 추가 → 복구 뒤 나타남 | PASS | 끊긴 동안 안 보임(WebSocket close 는 관찰되지 않음, 당겨오기 실패로 안 보이는 경로 — 1회차와 같음), 복구 뒤 269ms |
| E2E | S4 다른 계정 C | PASS | C 화면에 없음, C 토큰 REST 0행·A 토큰 1행, C 의 WebSocket 프레임 3개에 A 의 제목 없음 |
| E2E | S5 새로고침 + 새 컨텍스트 | PASS | 새로고침 뒤 14ms, 새 컨텍스트 로그인 뒤 2ms |
| 에뮬레이터 | A1 / A2 / A3 | 해당 없음 (스프린트 3 부터) | `adb devices` 에 기기 없음 |
| 단위 테스트 | U5 / U6 / U7 | PASS | `pull_version_test`·`pull_overlap_test`·`pull_cursor_test`(Chrome 포함)·`pull_deletions_test`, VM 177 통과. E2E 짝 A41 PASS(R6 뒤 186ms) |
| SQL | D1~D4 | PASS | ok 651 |

- 명세 일치: 로컬 테이블 정의·마이그레이션·RLS 는 1회차 뒤 바뀌지 않았다(`git diff dfd3fc0..HEAD -- supabase app/lib/data/local/tables.dart` 0). 1회차 대조 결과 그대로.

## 원본 화면 비교 (`imgdiff.py`)
| 화면 | 화면 크기 | 원본 파일 | layout | pixel | 크게 다른 영역 |
|---|---|---|---|---|---|
| 로그인 | 390·800·1280 | 확인 불가 — `harness/reference/` 에 README 뿐 | — | — | — |
| 받은편지함 | 390·800·1280 | 확인 불가 (위와 같음) | — | — | — |

우리 화면(이번 회차): `artifacts/ev1T2-d1-login-{390,800,1280}.png`, `ev1T2-d1-inbox-{390,800,1280}.png`.

## 계약 기준
| # | 기준 | 방식 | 결과 | 근거 |
|---|-----|------|------|------|
| A1 | 새 마이그레이션 반영 | 자동 | 통과 | `supabase/` 변경 0 이라 push 는 다시 부르지 않음(1회차 「up to date」). 원격에 새 동작이 있음은 이번 `13_…sql` ok 26 으로 확인 |
| A2 | 마이그레이션 추가 파일만·순서·리터럴 | 자동 | 통과 | `sprint-1T.sh` A2 PASS |
| A3~A7 | R10·T6 경계(무료 19/20, Pro 200·250, 표지 안 샘, 무료는 건너뛰지 않음, 충돌·멱등·한 트랜잭션) | 자동 | 통과 | `db-test-remote.sh`: `10_` ok 48, `13_` ok 26, not ok 0 |
| A8 | SQL 전부 ok, 이름·형태·머리 주석 | 자동 | 통과 | ok 651 / not ok 0, `sprint-1T.sh` A8 PASS |
| A9 | list_rules VM·Chrome | 자동 | 통과 | VM 177, Chrome 31, `sprint-1T.sh` A9 PASS |
| A10 | 순수성·list_rules 범위 | 자동 | 통과 | `sprint-1T.sh` A10 PASS |
| A11 | policies 상수·주석·리터럴 없음 | 자동 | 통과 | `sprint-1T.sh` A11 PASS, `policy-literals.sh` 위반 0 |
| A12~A14 | U5·U6·U7 | 단위 | 통과 | VM 177 통과(테스트 파일 변경 0), Chrome 31 |
| A15~A23 | 서버 값이 진실, 로컬 먼저·UUID, 멱등, 순서·오류 분류, 삭제 버튼(임시), 신호 300ms, 당겨오는 때, 로컬 DB | 단위 | 통과 | VM 177 통과. 바뀐 `_runFlush` 가 A18·A19 의 분류·재시도를 건드리지 않음을 코드로 확인(`RemoteException` 은 `_flushOnce` 안에서 처리) |
| A24 | 시계·구조 | 자동 | 통과 | `sprint-1T.sh` A24 PASS |
| A25~A28 | 로그인·받은편지함 위젯, 접근성 이름 | 단위 | 통과 | VM 177 통과, E2E 가 같은 이름으로 조작 |
| A29 | 연결 값 없으면 확인 화면 모음, `/dev`·`/reset-password`, `lib/dev` 유지 (스프린트 0 회귀) | 단위 | **통과** | 위젯 테스트 통과 + 새 `auth_gate_test` 2개, `lib/dev` 9개 변경 0(`sprint-1T.sh` A29), `sprint-0-web.mjs` A8·A9·A14 PASS 6/6, `/reset-password?code=틀림` 에서 페이지 예외 0 |
| A30 | analyze 0·test·chrome·apk | 자동 | 통과 | 위 「정적 검사」 |
| A31 | 추가 패키지·플랫폼 분기 | 자동 | 통과 | `sprint-1T.sh` A31 PASS (`pubspec` 변경 0) |
| A32 | 비밀값 | 자동 | 통과 | `sprint-1T.sh` A32, `sprint-1.sh` A47 PASS |
| A33 | 로그인 → 받은편지함, 틀린 비밀번호 | 자동 | 통과 | 「이메일 또는 비밀번호가 올바르지 않습니다.」·화면 안 열림, 맞으면 받은편지함 + 서버 제목 (1570ms) |
| A34 | 서버 행·POST 본문 | 자동 | 통과 | 행 1개, `user_id`=A, 받은편지함, `open`, POST `id`(UUID v4)=서버 id, `user_id` 없음, `on_conflict=id`·`ignore-duplicates` |
| A35 | 로컬 먼저(웹) | 자동 | 통과 | POST 보류 중 64ms 에 보임(서버 0행), 풀면 1행 |
| A36~A40 | S1~S5 | 자동 | 통과 | 위 동기화 표 |
| A41 | 묘비 E2E | 자동 | 통과 | R6 뒤 186ms 에 사라짐, 새로고침 뒤 없음, `tasks` 0행, `deletions` 1행 |
| A42 | 정리 | 자동 | 통과 | 검사 데이터 R6 로 지움, `tasks` 행 수 1(검사 전과 같음), 동기화 오류 줄 0 |
| D1 | 폭 390·800·1280 스크린샷 | 직접 | 통과 | 이번에 다시 찍은 6장 중 로그인 390, 받은편지함 800·1280 과 두 화면 640 을 봄: 오버플로 띠·잘린 글자·가려진 입력 칸 없음, 입력 칸과 「추가」 한 줄, teal 계열로 일관. 화면 코드(`lib/features`)는 1회차 뒤 변경 0 이라 1회차의 9장 판정도 유효. 첫 프레임의 한글 네모는 「확인 필요」 2 |
| D2 | 두 화면 나란히 흐름 | 직접 | 통과 | 640px 두 창(`artifacts/ev1T2-d2-*.png` 5장, `ev1T2-direct.log`): A 추가 235ms 에 표시 → B 1535ms 뒤 표시 → B 삭제 37ms 에 사라짐 → A 830ms 뒤 사라짐 → 5초 뒤 되살아남 A=0·B=0, 동기화 오류 줄 A=0·B=0 → A 새로고침 뒤 0. 서버 행 `deleted_at` 켜짐. 페이지 예외 0 |
| D3 | 안드로이드 에뮬레이터 | 직접(선택) | 확인 불가 | `adb devices` 에 기기 없음. 컴파일은 A30 apk. 판정에 쓰지 않음 |

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 8 | 8 | 1회차와 같다(화면·문구·동작 코드 변경 0). 세션이 끊기면 로그인 화면으로 가는 동작(00 §6)이 오류 처리 뒤에도 유지됨을 위젯 테스트와 로그아웃 뒤 `/` = 로그인 화면(7/7)으로 확인 |
| 명세 추적 | 9 | 8 | 빠진 줄 없음, § 없는 테스트 이름 0(1회차 권장 수정 1 반영) |
| 동기화 | 9 | 8 | S1~S5·U5~U7·D1~D4 전부 PASS |
| 기능성 | 8 | 7 | 로그인 → 추가 → 상대 반영 → 삭제 반영 → 새로고침까지 막힘 없음(A33~A41, D2) |
| 제품 완성도 | 7 | 6 | 스텁·가짜 데이터 없음. 1회차와 같다 |
| 디자인 품질 | 7 | 6 | 두 화면이 같은 색·글자·간격. 원본 이름·로고·아이콘 없음(SWEEP 0) |
| 완성도(craft) | 7 | 6 | 세 폭에서 정렬·줄바꿈·대비 양호. 새 브라우저의 첫 프레임에 한글이 네모로 보였다가 약 0.1초 뒤 글꼴이 받아지며 그려진다(확인 필요 2) |
| 코드 상태 | 7 | 6 | analyze 0. 1회차의 잡히지 않는 예외 2종이 사라짐: 검사 전체(스프린트 0 웹 6번, 로그아웃 13번, 1T E2E, S1~S5, 직접 확인)에서 페이지 예외 0. 오류를 삼키는 곳은 2군데로 한정되고 조건과 이유가 주석에 있다. 중복·죽은 코드 없음. 남은 것은 권장 수정 1·2 |

## 필수 수정 (실패 사유)
없음.

## 권장 수정
1. `inbox_screen.dart` 가 `engine.createTask`·`deleteTask` 를 오류 처리 없이 부른다(삭제는 `unawaited`). 로컬 DB 쓰기가 실패하면(저장 공간 등) 잡히지 않는 예외가 된다. 이번 수정 범위 밖이고 1T 흐름에서 재현되지 않았다. 3단계(웹 로컬 저장이 막혔을 때 처리, B §4.3)에서 함께 정리.
2. `DriftLocalStore.close()` 는 열기가 끝나기를 제한 없이 기다린다. 열기가 영영 끝나지 않으면(웹 작업자 무응답) 닫기도 끝나지 않고 연결이 남는다. 호출 쪽이 `unawaited` 라 화면은 막히지 않는다. 3단계에서 로컬 DB 열기 실패 처리를 정할 때 같이 본다.
3. 1회차 권장 수정 2~4(`/dev` 밑에 `/` 가 깔리는 라우팅, 로그인 이메일 `trim()` 명시, S3 판정 근거 적기)는 그대로 남아 있다(4단계·평가자 몫).

## 확인 필요 (기준 자체가 잘못됐다고 판단되는 경우)
1. 「검사 전체에서 페이지 예외 0」을 회귀 기준으로 둘지 사람이 정한다(1회차 확인 필요 7). 이번에 세 E2E 스크립트가 건수를 `INFO PE` 줄로 찍게 했고 판정에는 쓰지 않는다. 기준으로 삼는다면 이 줄을 FAIL 조건으로 바꾸면 된다.
2. 웹에서 한글 글꼴을 실행 중에 `fonts.gstatic.com` 에서 받는다(Flutter 웹 기본 동작, 앱에 글꼴 자산 없음). 새 브라우저에서는 첫 프레임에 한글이 네모로 보이고(`artifacts/ev1T2-font-r1-0.png`) 약 0.1초 뒤 정상이 된다(`ev1T2-font-r1-300.png`). 그 주소가 막히거나 캐시 없이 오프라인이면 한글이 계속 네모로 남을 수 있다. 명세(`B-flutter.md`)에 글꼴 항목이 없다. 글꼴을 앱에 넣을지(무료 라이선스 자산·출처 기록, CLAUDE.md §6)는 4단계 전에 사람이 정한다. 1T 계약 기준에는 걸리지 않는다.
3. generator 의 「고치기 전 코드에서 새 테스트가 실패함을 확인」「필수 수정 2 만 되돌리면 4번 모두 재현」 기록은 남은 산출물로 뒷받침되지 않는다(`fix1T-web-prefix2-run*.log` 에 예외 문자열 없음). 평가자도 실행으로 확인하지 못했다(위 「필수 수정 재확인」). 판정에는 코드 읽기와 고친 뒤 13번 무재현을 썼다. 다음부터 generator 가 재현 기록을 덮어써지지 않는 파일로 남기게 할지 사람이 정한다.
4. 1회차 확인 필요 1(원본 스크린샷 없음), 2(대기 시간 조정: 이번 신호 경로 최댓값 1535ms, 당겨오기 경로 269ms), 3, 5, 6(`repro` 할 일 1개가 그대로 있음)은 그대로다.
5. `.claude/agents/evaluator.md` 는 작업 트리에서 바뀐 채이고 평가자는 커밋하지 않았다(사람이 바꾼 파일).

## features.json 변경
- ITEM-041, 042, 043, 044, 045, 046, 047, 048, 049, 050 → true
- ITEM-031 은 true 그대로(서버 작은 수정은 새 ITEM 없음)

---

# 스프린트 1T 검수 (1회차, evaluator, 2026-11-12)

## 판정: 실패

- 평가자 모델: 앞부분(정적 검사·단위 테스트 대조·검증 스크립트 작성과 첫 실행·직접 확인)은 Fable 5.1 (`claude-fable-5-1`), 5시간 한도로 멈춘 뒤 이어받아 마무리(회귀 실패 원인 판정, `run-all.sh` 재실행, 초안 근거 재확인, 판정)는 Fable 5.2 (`claude-fable-5-2`). 대상 HEAD `2a29798` (계약 제안 때 HEAD `8bdef9f`, 커밋 13개 `8f3add7`~`2a29798`).
- **실패 사유**: 회귀 검사 `run-all.sh` 가 exit 1 이다. 스프린트 0 에서 통과하던 `sprint-0-web.mjs` A9(`/reset-password?code=틀림` 에서 앱이 죽지 않는다)가 「페이지 예외 1건」으로 실패하고, 원인은 1T 에서 넣은 앱 코드다(아래 「필수 수정」 1). 그래서 계약 A29(스프린트 0 회귀)도 실패다. 같은 회귀 실행에서 1T 코드의 잡히지 않는 예외가 하나 더 나왔다(필수 수정 2). 품질 기준 「코드 상태」가 합격선 미만이다.
- 계약 기준 A1~A28·A30~A42 통과, **A29 실패**, D1·D2 통과, D3 확인 불가(선택, 판정에 쓰지 않음). 합격 조건 S1~S5(A36~A40)·U5~U7(A12~A14) 통과.
- `guard.sh` 통과(검수 시작, `init.sh --test`, `db-test-remote.sh`, `db-push-test.sh`, `run-all.sh`, E2E 스크립트마다). 검사용 프로젝트만 썼고 service role 키를 쓰지 않았으며 `.env*` 값을 출력하지 않았다. 가입·재설정 메일 없음. 검사 데이터는 사용자 토큰 R6 로 지웠고 `tasks` 행 수가 검사 전과 같다(아래 A42·S9).
- 계약 승인 때의 읽는 법 2가지를 적용했다: 명세 추적의 「실패한 넣기의 로컬 행 삭제」는 A19(지우지 않음) 기준으로 대조했고(테스트·코드 모두 로컬 행을 지우지 않음), 커밋 11 의 Q 범위는 Q28~Q34 로 읽었다.
- 회귀 스크립트 갱신(평가자 몫): `sprint-0-web.mjs` 의 첫 화면을 `/dev` 로(`DEV_HOME`), `sprint-1.sh` A47 의 `app/` 비교 범위를 `7623361..8bdef9f` 로 고정. 기준은 그대로이고 대상만 옮겼다. 이어받은 뒤 `sprint-0-web.mjs` 에 페이지 예외의 전체 스택을 `artifacts/sprint-0-web-pageerrors.log` 에 남기고 A9 실패 문구에 예외 첫 줄을 넣는 기록만 더했다(판정 조건은 그대로).

## 정적 검사와 단위 테스트
- `flutter analyze`: 경고 0 (`artifacts/ev1T-analyze.log`)
- `flutter test` (VM): PASS 171 / FAIL 0 (`artifacts/ev1T-test-vm.log`)
- `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart`: PASS 31 / FAIL 0 (`artifacts/ev1T-test-chrome.log`)
- `flutter build apk --debug --dart-define-from-file=.env.test`: 성공, `build/app/outputs/flutter-apk/app-debug.apk` (`artifacts/ev1T-apk.log`)
- 정책 값 검사 (`policy-literals.sh`): 후보 1 → 위반 0. 후보 `pullPageSize=500` ↔ `core/rules/autosave/autosave_delay.dart:12` `burstGap = Duration(milliseconds: 500)` 는 spec §5.2 자동 저장 묶음 간격(1T 이전부터 있던 [확인] 규칙 값)으로 우연히 같은 숫자다. `lib/data`·`lib/features`·`lib/platform`·`lib/app` 의 `300`·`500`·`3000`·`5000`·`Duration(seconds: 3|5)` 리터럴 0 (`sprint-1T.sh` A11). [추정]·[미확인] 값이 `policies.dart` 밖에 없다(이번 § 기준: `quickInputBlockBlankTitle` 은 `policies.dart` 에 있고 화면이 읽는다).
- SQL 테스트 (`db-test-remote.sh`, 사람 승인): 파일 13개, ok 651, not ok 0, 실패 파일 0 (`artifacts/ev1T-dbtest.log`). 스프린트 1 의 625 + 새 파일 26 = 651 (옛 두 단정문은 대체, 줄지 않음).

## 명세 추적 대조
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| spec §5.11.2 공통 조건 「삭제 표시가 없고」, 00 §8.4 | `deleted_at` 없음 → 남음 / 있음 → 빠짐 / 순서 유지 / 빈 목록 / 전부 삭제됨 / 전부 정상 | `test/core/rules/list_rules/list_rules_deleted_test.dart` (7개, 이름에 §5.11.2; VM·Chrome) | 있음 |
| 00 §8.2-1 커서·겹침 「예: 5초」, 엄격 `>` | 하한 = 커서 − 5초(`pullOverlapMs`), T−4.999초 안·T−5초 밖·T−6초 밖, 커서 없으면 전부, 줄어들지 않음, 마이크로초 보존(`…123401`/`…123402`) | `test/data/sync/pull_cursor_test.dart` (10개, U6; Chrome 통과) | 있음 |
| 00 §8.2-2 (U5) | version 3→4 는 4, 4→3 도 4, 한 번의 당겨오기 안 두 번(3→4, 4→3), 같은 version·보류 없음 → 서버 행 | `test/data/sync/pull_version_test.dart` (U5 5개) | 있음 |
| 00 §8.2-2 (U6) | T−3초·T−4.999초 받음, T−5초·T−6초 범위 밖, 같은 `changed_at` 여러 행 + 쪽 크기 500, 실패 시 로컬·커서 불변, 로컬 생성 행 시각 무영향, 마이크로초 쪽 경계, `lists` 별도 커서 | `test/data/sync/pull_overlap_test.dart` (U6 7개) | 있음 (값 `2026-11-10T09:00:05.001000` = T−4.999초 등 명세 경계 그대로) |
| 00 §8.2-3·4, §2.2 `deletions` (U7) | `tasks`·`lists` 묘비 → 로컬 삭제, 로컬에 없음·`checklist_items` 넘김 + 커서 전진, 묘비 읽기도 −5초, 삭제 표시 행은 정상 행 | `test/data/sync/pull_deletions_test.dart` (U7 7개) | 있음 |
| 00 §8.1 실시간 신호 「예: 300ms」 | 0·100·250ms → 300ms 에 1회, 299ms 에 0회; 고정 창(Q31 (2)); 당겨오는 중 신호 → 끝난 뒤 1회; 신호 데이터는 로컬에 안 씀 | `test/data/sync/signal_collect_test.dart` (6개) | 있음 |
| 00 §8.1 당겨오는 때, B §4.3 | 앱 시작·탭 보임·화면 진입·내 쓰기 뒤·신호·구독 (재)연결·네트워크 복구, hidden/paused/detached 해제·inactive 유지·resumed 재구독, 실패 시 재시도 3000ms, 401 갱신 | `test/data/sync/pull_triggers_test.dart` (11개) | 있음 |
| 00 §8.1 쓰기, §5.3, §2.1 `id`, spec §7.1 ID·§7.6 | 로컬 먼저 + 대기열 1건, UUID v4 모양(정규식 `4…[89ab]`), 두 번 다름, `user_id` 안 보냄, 같은 ID 재전송 → 서버 1행(응답 끊김·무시 가짜 둘 다), 받은편지함 없으면 안 만듦, 앞뒤 공백·한글 그대로 | `test/data/sync/write_queue_insert_test.dart` (9개) | 있음 |
| 00 §8.1 쓰기 순서, Q28 (A18·A19 기준) | FIFO(insert→trash), 일시 오류(네트워크·503·429·408·타임아웃) 멈춤·재시도·재시작 뒤 유지·시도 횟수, 401 → 갱신 뒤 재전송(갱신 실패·반복 401 보류), 영구 400 `VALIDATION`·403 `IN_TRASH`·404·409·422 → `failed`·호출 1번·로컬 행 유지, 같은 행 뒤 항목 `failed`·다른 행 계속, 실패한 `trash_tasks` 는 당겨오기가 되돌림, 표 밖(코드 없는 403·413·400 비코드·422 다른 코드·500 `VALIDATION`) → 일시 | `test/data/sync/write_queue_errors_test.dart` (매개변수화 포함) | 있음. 로컬 행을 지우는 테스트·코드 없음(A19) |
| 00 §5.2 R4, spec §5.11.7 확정 표 (1T 예외), Q29 | `deleted_at` 켬·`status` 그대로·`trash_tasks`(ID, 로컬 version)·대기 없이 바로 전송·보류 중 당겨오기가 되살리지 않음·없는 행은 대기열 없음 | `test/data/sync/trash_now_test.dart` (5개) | 있음 |
| 00 §3, §11.6, Q32, §2.1~§2.3 열 이름 | 사용자별 DB 이름·행 분리, 재시작 뒤 데이터·대기열·커서 유지, 열 이름 = 서버(`PRAGMA table_info` 로 공통 6 + lists 11 + tasks 26), `sort_order`·`created_at` 순서 | `test/data/local/local_store_test.dart` (10개) | 있음. 두 테스트 이름이 `Q32 …` 로 § 가 없다(권장 수정 1) |
| 00 §6, spec §6, §7.3 `INVALID_CREDENTIALS`, Q7·Q30 | 값 전달, 빈 칸(둘 중 하나라도) 호출 안 함, 「이메일 또는 비밀번호가 올바르지 않습니다.」, 비밀번호 가림, 다른 실패는 SDK 문구, 세션 없으면 로그인 화면 | `test/features/auth/login_screen_test.dart` (8개) | 있음 |
| 00 §8.1 쓰기(로컬 먼저), spec §5.11.2, Q30·Q34, 1T 예외 | 삭제 표시 행 제외·순서, 즉시 표시·입력 비움·엔터, 공백만이면 안 만듦(입력 유지), 한글 그대로·앞뒤 공백 유지, 받은편지함 없으면 버튼 비활성·입력 유지, 삭제 즉시 사라짐·대화상자 없음·`trash_tasks` 1건, 동기화 오류 줄, 접근성 이름 10종, `/dev`·`/reset-password` | `test/features/task_list/inbox_screen_test.dart` (10개) | 있음 |
| spec §5.4, §4.1, 00 §5.2 R10, §4 T6, Q21 (9) | 무료 19 통과·20 `LIMIT_EXCEEDED`(limit 19, attempted 20)·거절 시 모드·항목 그대로, 무료 일반 넣기 20번째 거절, 표지만 켠 무료도 거절, Pro 200·250 통과(kind·살아 있는 항목 수·응답 `items` 길이), R10 뒤 표지 꺼짐, Pro R10 직후 일반 넣기 거절(limit 199), Pro 일반 넣기 198+1 통과·199+1 거절, free 로 되돌리면 20개 거절, `VERSION_CONFLICT`, 멱등, Pro 잘못된 항목 → 모드·항목 그대로·표지 꺼짐 | `supabase/tests/13_r10_pro_skips_t6.sql` (26, 단정문 이름 모두 §/Q21), `10_rpc_bulk_checklist.sql` (Q21 (9) 두 단정문 새 동작) | 있음 (원격 실행 ok) |
| criteria.md 웹 테스트 준비 | 라벨 10종 | 위 두 위젯 테스트 + E2E 가 같은 이름으로 조작 | 있음 |

빠진 줄: 없음. 테스트 이름에 § 없는 것: `local_store_test.dart` 의 `Q32 …` 2개(스프린트 1 에서 `Q27` 이름을 받아들인 선례와 같은 열린 질문 이름이라 실패로 치지 않고 권장 수정에 둠).

## 검증 스크립트 결과
- 이번 스프린트: `harness/checks/sprint-1T.mjs` → PASS 5 / FAIL 0 (A33·A34·A35·A41·A42, `artifacts/ev1T-sprint-1T-mjs.log`), `harness/checks/sprint-1T.sh` → PASS 11 / FAIL 0 (A2·A8·A10·A11·A24·A29·A31·A32·A30a·A30b·A9, `artifacts/run-all-sprint-1T.sh.log`. 단독 실행 로그 `artifacts/ev1T-sprint-1T-sh.log` 는 스크립트를 고치기 전(00:39) 것이라 A8·A31 이 FAIL 로 남아 있다. 둘 다 스크립트 쪽 집계 오류였다: A8 은 여러 줄 단정문을 줄 단위로 세어 이름 누락 9 로, A31 은 추가 패키지 3개를 9 로 셌다. 고친 스크립트의 조건은 계약 A8·A31 문장 그대로(단정문 24개 모두 §/Q21, 추가 패키지는 `flutter_riverpod`·`drift_dev`·`build_runner` 뿐)임을 이어받은 평가자가 스크립트를 읽어 확인했다. `sprint-1T.sh` 의 A29 줄은 `lib/dev` 파일이 바뀌지 않았는지만 본다), `harness/checks/sync-acceptance.mjs` → PASS 6 / FAIL 0 (S1~S5 + 정리 S9, `artifacts/ev1T-sync-acceptance.log`)
- 회귀 검사: `run-all.sh` → **exit 1** (두 번 실행, 둘 다 같은 결과. `artifacts/ev1T-runall-1.log`, `artifacts/ev1T-runall-2.log`). GUARD 통과, SWEEP 0건, `sprint-0-android.sh` OK(0 pass), **`sprint-0-web.mjs` FAIL (PASS 4 / FAIL 1: A9)**, `sprint-0.sh` OK(13), `sprint-1.mjs` OK(30), `sprint-1.sh` OK(4), `sprint-1T.mjs` OK(5), `sprint-1T.sh` OK(11), `sync-acceptance.mjs` OK(6). 단독 재실행(`artifacts/ev1T-sprint-0-web-rerun.log`)까지 3번 모두 A9 가 같은 예외로 실패했다.
  - A9 실패 내용: `/reset-password?code=invalid-code-for-test` 를 연 뒤 잡히지 않는 예외 `AuthException(message: Code verifier could not be found in local storage., statusCode: null, code: null)` 1건(스택 `artifacts/ev1T-sprint-0-web-pageerrors-runall2.log`). 화면은 「재설정용 세션이 잡히지 않음」 + 오류 표시까지 정상이고 입력에도 반응한다(`artifacts/sprint-0-a9.png`). A9 의 나머지 조건은 모두 맞고 「페이지 예외 0」만 어긴다.
  - 판정: **(가) 1T 의 앱 회귀**. 검사 스크립트를 `/dev` 로 옮긴 것과 무관하다(A9 구간은 `DEV_HOME` 을 쓰지 않고 `/reset-password` 를 바로 연다. 이 구간은 스프린트 0·1 때와 한 글자도 다르지 않고, 스프린트 1 회귀 `artifacts/sprint-1-run-all-r2.log` 에서는 5 pass 였다). 원인은 「필수 수정」 1.
- `guard.sh`: 통과

## 동기화 (`harness/sync-contract.md`, 이번 스프린트까지 해당하는 줄만)
| 수단 | 시나리오 | 결과 | 걸린 시간 / 근거 |
|---|---|---|---|
| E2E | S1 A 추가 → B 나타남 | PASS | B 반영 1351ms (단독), 신호 경로 제한 10000ms |
| E2E | S2 B 삭제 → A 사라짐 | PASS | B 로컬 101ms, A 반영 1395ms, 서버 `deleted_at` 켜짐(REST) |
| E2E | S3 B 끊고 A 추가 → 끊긴 동안 안 보임 → 복구 뒤 나타남 | PASS | 끊긴 동안 10000ms 안 보임(WebSocket close 는 관찰되지 않아 「신호가 와도 당겨오기 실패로 안 보임」 경로), 복구(`online`) 뒤 293ms |
| E2E | S4 다른 계정 C | PASS | C 화면에 A 의 t2·t3 없음(10000ms), C 토큰 REST 0행·A 토큰 1행, C 의 WebSocket 프레임 3개(로그인 뒤 0개)에 A 의 제목 없음 (`artifacts/sync-S4-frames-C.txt`) |
| E2E | S5 새로고침 + 새 컨텍스트 로그인 | PASS | 새로고침 뒤 27ms, 저장소 빈 새 컨텍스트 로그인 뒤 1ms |
| 에뮬레이터 | A1 / A2 / A3 | 해당 없음 (스프린트 3 부터) | `adb devices` 에 기기 없음 |
| 단위 테스트 | U5 version 큰 쪽 | PASS | `pull_version_test.dart` 5개 |
| 단위 테스트 | U6 커밋 순서·겹침 | PASS | `pull_overlap_test.dart` 7개 + `pull_cursor_test.dart` 10개(Chrome 포함) |
| 단위 테스트 | U7 묘비 | PASS | `pull_deletions_test.dart` 7개; E2E 짝 A41 PASS(R6 뒤 180ms 에 사라짐, 새로고침 뒤 없음, `deletions` 1행) |
| SQL | D1~D4 | PASS | 스프린트 1 파일 그대로 통과(ok 651) |

- 명세 일치: 로컬 `lists`(공통 6 + §2.2 열 11)·`tasks`(공통 6 + §2.3 열 26)의 열 이름이 00 §2 와 같다(`PRAGMA table_info` 테스트 + `tables.dart` 대조). 타입은 서버 JSON 값을 그대로 보관하는 대응(`timestamptz`/`timestamp` → 서버 문자열 TEXT(마이크로초 보존, 계약 9·16번), `text[]`/`date[]` → JSON 문자열, `double precision` → REAL, `integer`/`boolean` 그대로)이고 이름·뜻이 다른 열은 없다. 서버 스키마 변경 없음(R10·T6 함수 정의만 `create or replace`). RLS 변경 없음. S4 가 RLS 를 다른 사용자 토큰 REST(0행)와 WebSocket 프레임으로 확인했다.
- 쓰기 경로: `POST /rest/v1/tasks?on_conflict=id` + `Prefer: resolution=ignore-duplicates`, 본문 `id`(UUID v4)·`list_id`·`title`·`status` 만(`user_id` 없음) — `artifacts/sprint-1T-a34-post.json`. R4 는 `rpc/trash_tasks(p_task_ids, p_expected_versions)`.

## 원본 화면 비교 (`imgdiff.py`, 화면이 있는 스프린트부터)
| 화면 | 화면 크기 | 원본 파일 | layout | pixel | 크게 다른 영역 |
|---|---|---|---|---|---|
| 로그인 | 390·800·1280 | 확인 불가 — `harness/reference/` 에 README 뿐, 원본 스크린샷 없음 | — | — | — |
| 받은편지함 | 390·800·1280 | 확인 불가 (위와 같음) | — | — | — |

우리 화면: `artifacts/sprint-1T-d1-login-{390,800,1280}.png`, `sprint-1T-d1-login-error-{…}.png`, `sprint-1T-d1-inbox-{…}.png` (높이 844, 디버그 띠 포함).

## 계약 기준
| # | 기준 | 방식 | 결과 | 근거 (스크립트 출력 또는 직접 수행한 조작과 관찰) |
|---|-----|------|------|-----------------------------------------|
| A1 | 새 마이그레이션 반영, 다시 부르면 up to date | 자동 | 통과 | 평가자가 `db-push-test.sh`(사람 승인) 호출 → GUARD 통과, 대상 검사용 프로젝트, 「Remote database is up to date.」(`artifacts/ev1T-dbpush.log`). 새 동작이 원격에 있음은 `13_…sql` ok 26 으로 확인 |
| A2 | 마이그레이션 추가 파일만, 시각 순서, 한도 리터럴 없음 | 자동 | 통과 | `sprint-1T.sh` A2: 추가 1개 `20261111100001_r10_pro_skips_t6.sql`, 수정·삭제 0, 19·199·99·999 리터럴 0, `plan_limits` 참조 4. `sprint-1.sh` A28 PASS |
| A3 | 무료 R10 19 통과·20 거절(19, 20)·모드 그대로 | 자동 | 통과 | SQL `13_` 45~50행, `10_` 174~181행 ok |
| A4 | Pro R10 200·250 통과, kind·항목 수·items 길이 | 자동 | 통과 | SQL `13_` 66~72행 ok; `10_` 옛 거절 단정문은 「200개도 통과」로 바뀜 |
| A5 | 표지가 새지 않음(R10 직후 일반 넣기 199 한도), 198+1 통과·199+1 거절 | 자동 | 통과 | SQL `13_` 74~87행 ok |
| A6 | 무료는 건너뛰지 않음, free 되돌리면 20개 거절 | 자동 | 통과 | SQL `13_` 51~56행(표지만 켠 무료도 거절), 94~97행 ok |
| A7 | VERSION_CONFLICT·멱등·Pro 잘못된 항목 한 트랜잭션 | 자동 | 통과 | SQL `13_` 103~116행 ok |
| A8 | SQL 전부 ok, 단정문 이름 §/Q21, 파일 형태, 머리 주석 | 자동 | 통과 | `db-test-remote.sh` 13개 ok 651 not ok 0; `sprint-1T.sh` A8: 형태 불량 0·commit 0, `13_` 단정문 24개(문장 단위) 모두 §/Q21, 머리 주석 §5.4·[확인]·Q21 (9) |
| A9 | list_rules 테스트 VM·Chrome, 경계 5가지, 이름 §5.11.2 | 자동 | 통과 | VM 171 통과, Chrome 31 통과(`sprint-1T.sh` A9); 테스트 7개 이름에 §5.11.2 |
| A10 | core/rules 순수성, list_rules 범위 | 자동 | 통과 | `rules_purity_test` 통과; grep 불순 참조 0; `list_rules.dart` 는 `isNotDeleted`·`withoutDeleted` 뿐(파일 직접 읽음) |
| A11 | policies 상수 5개·주석·머리 주석·화면이 읽음·리터럴 없음 | 자동 | 통과 | `sprint-1T.sh` A11; `policies.dart` 직접 읽음(§·「예」·새로 정함·〔바뀔 수 있음〕·[미확인] 표시), `inbox_screen.dart` 가 `quickInputBlockBlankTitle` 읽음 |
| A12 | U5 | 단위 | 통과 | `pull_version_test.dart` (위 표) |
| A13 | U6 + 마이크로초 + Chrome | 단위 | 통과 | `pull_overlap_test.dart`·`pull_cursor_test.dart`, Chrome 31 통과 |
| A14 | U7 | 단위 | 통과 | `pull_deletions_test.dart` |
| A15 | 서버 값이 진실, 보류·failed 구분 | 단위 | 통과 | `pull_version_test.dart` 「서버 값이 진실」 묶음 6개 (created_at·title·is_inbox 덮음, 보류 같은 version 안 덮임·큰 version 덮임, failed 는 덮임, 서버가 모르는 로컬 행 유지) |
| A16 | 로컬 먼저, UUID v4, user_id 없음, 받은편지함 없으면 안 만듦 | 단위 | 통과 | `write_queue_insert_test.dart` |
| A17 | 멱등 재시도 | 단위 | 통과 | `write_queue_insert_test.dart` §2.1 2개 |
| A18 | 순서·일시 오류·재시작·401 갱신·408 | 단위 | 통과 | `write_queue_errors_test.dart` 묶음 1·2 (가짜 시계·가짜 인증, 실제 대기 없음) |
| A19 | 영구 오류 5종 failed·호출 1번·로컬 행 유지, 표 밖은 일시 | 단위 | 통과 | `write_queue_errors_test.dart` 묶음 3·4. 임시 처리(Q28) 받아들임: 지워질 수 있는 쪽으로 잘못 분류하지 않는 원칙이 사용자의 글을 지키고, 1T 쓰기에서 대기열 머리 막힘은 생기기 어렵다 |
| A20 | 삭제 버튼(임시) | 단위 | 통과 | `trash_now_test.dart`. 1T 예외: 명세 충실도 제외 |
| A21 | 신호 모으기 300ms | 단위 | 통과 | `signal_collect_test.dart` |
| A22 | 당겨오는 때 7가지, 생명주기, 재시도 | 단위 | 통과 | `pull_triggers_test.dart` 11개 (`inactive` 유지 포함) |
| A23 | 로컬 DB 구조·사용자 분리·재시작 | 단위 | 통과 | `local_store_test.dart` 10개; `tables.dart` 를 00 §2.1~§2.3 과 열 단위로 대조 |
| A24 | 시계·구조 | 자동 | 통과 | `sprint-1T.sh` A24: `lib/data/sync` 직접 호출 0, 생성자가 원격·로컬·Clock·Scheduler 받음, 동기화 테스트 실제 대기 0 |
| A25 | 로그인 화면 위젯 | 단위 | 통과 | `login_screen_test.dart` 8개 |
| A26 | 받은편지함 위젯 | 단위 | 통과 | `inbox_screen_test.dart` |
| A27 | 삭제 즉시 사라짐·대기열·오류 줄 | 단위 | 통과 | `inbox_screen_test.dart`. 1T 예외 |
| A28 | 접근성 이름 10종 | 단위 | 통과 | 위젯 테스트 2개 + E2E 가 모든 이름으로 조작(DOM 확인: 입력은 `aria-label`, 버튼·제목은 텍스트 노드, 제목 노드와 삭제 버튼은 별도 노드) |
| A29 | 연결 값 없으면 확인 화면 모음, `/dev`·`/reset-password`, `lib/dev` 유지 | 단위 | **실패** | 위젯 테스트(`app_test.dart`·`inbox_screen_test.dart`)는 통과하고 `sprint-0-web.mjs` A14(`/dev` 칸 5개)는 PASS, `lib/dev` 9개는 `8bdef9f` 이후 변경 0 이다. 그러나 이 기준이 지키려는 스프린트 0 회귀(계약 「회귀 확인」: A29 가 스프린트 0 A8·A9·A14 를 깨지 않게 한다)가 깨졌다: 실제 앱에서 `/reset-password?code=틀림` 에 잡히지 않는 예외 1건, `sprint-0-web.mjs` A9 FAIL 3/3. 초안의 「A9 PASS」는 근거 로그가 없었다 |
| A30 | analyze 0·test·chrome·apk | 자동 | 통과 | 위 「정적 검사」 |
| A31 | 추가 패키지·플랫폼 분기 | 자동 | 통과 | `sprint-1T.sh` A31: 추가 `flutter_riverpod`·`drift_dev`·`build_runner`(H3 사용자 허락, progress.md 기록), 금지 0, `lib/features` 분기 0, `lib/platform`·`lib/dev` 밖 분기 0 |
| A32 | 비밀값 | 자동 | 통과 | `sprint-1T.sh` A32 + `sprint-1.sh` A47 |
| A33 | 로그인 → 받은편지함, 틀린 비밀번호 | 자동 | 통과 | `sprint-1T.mjs` A33: 로그인 전 목록 0, 틀린 비밀번호 → 「이메일 또는 비밀번호가 올바르지 않습니다.」·화면 안 열림, 맞으면 받은편지함 화면 + 서버 제목 전부 보임 (2213ms) |
| A34 | 서버 행 1개·user_id·list_id·status·한글, POST id=서버 id·user_id 없음·중복 무시 | 자동 | 통과 | `sprint-1T.mjs` A34 (`artifacts/sprint-1T-a34-post.json`: `on_conflict=id`, `Prefer: resolution=ignore-duplicates`, 본문 키 id·list_id·title·status) |
| A35 | 로컬 먼저(웹) | 자동 | 통과 | POST 보류 중 113ms 에 목록에 보임(서버 0행), 풀면 서버 1행 |
| A36 | S1 | 자동 | 통과 | 1351ms |
| A37 | S2 | 자동 | 통과 | 1395ms, `deleted_at` 켜짐. 1T 예외 |
| A38 | S3 | 자동 | 통과 | 끊긴 동안 10000ms 안 보임, 복구 뒤 293ms |
| A39 | S4 | 자동 | 통과 | C 화면 없음·C 토큰 0행·A 토큰 1행·프레임에 제목 없음 |
| A40 | S5 | 자동 | 통과 | 27ms / 1ms |
| A41 | 묘비 E2E | 자동 | 통과 | R6 `p_skip_trash` 뒤 180ms 에 사라짐, 새로고침 뒤(5초 대기) 없음, `tasks` 0행, `deletions(table_name=tasks, row_id)` 1행 |
| A42 | 정리 | 자동 | 통과 | `sprint-1T.mjs` A42·`sync-acceptance.mjs` S9: R6 로 지움, `tasks` 행 수 검사 전과 같음(1), 동기화 오류 줄 0, 가입·메일 없음 |
| D1 | 폭 390·800·1280 스크린샷 | 직접 | 통과 | `artifacts/sprint-1T-d1-*.png` 9장: 오버플로 띠·잘린 글자 없음, 긴 제목은 줄바꿈, 입력 칸·버튼 겹치지 않음(390 에서 입력 칸 + 「추가」 한 줄), 로그인·받은편지함 모두 teal 계열 Material 3 로 일관. 원본 이름·로고·아이콘 없음(`sweep_check.sh` 0, 앱 이름 「할일앱」, Material 기본 아이콘) |
| D2 | 두 화면 나란히 흐름 | 직접 | 통과 | `artifacts/sprint-1T-d2-*.png` 7장(640px 두 창): 로그인 → A 추가 즉시 표시 → B 1790ms 뒤 표시 → B 삭제 즉시 사라짐 → A 872ms 뒤 사라짐 → 5초 뒤에도 되살아남 A=0·B=0, 동기화 오류 줄 A=0·B=0 → A 새로고침 뒤 0. 깜박임·막힘 없음 |
| D3 | 안드로이드 에뮬레이터 | 직접(선택) | 확인 불가 | `adb devices` 에 기기 없음. 컴파일은 A30 apk 로 확인. 판정에 쓰지 않음 |

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 8 | 8 | 1T 경로의 화면·문구·동작만 채점. 로그인 실패 문구 = Q7 결정 문구, 앱 이름 「할일앱」(CLAUDE.md §1), 받은편지함 제목 = 서버 T8 이름, 삭제 표시 행 제외(§5.11.2), 로컬 먼저·대기열·당겨오기·묘비·신호가 00 §8.1·§8.2 와 같음, ID 는 클라이언트 생성·멱등(§7.1·00 §2.1), R10 Pro 건너뜀(§5.4). 1T 예외(즉시 R4)는 제외. 남은 문구는 Q30 임시(정식은 4단계) |
| 명세 추적 | 9 | 8 | 위 대조 표, 빠진 줄 없음. 값은 명세 경계값 그대로(T−4.999초, 299/300ms, 19/20, 198+1/199+1) |
| 동기화 | 9 | 8 | S1~S5·U5~U7·D1~D4 전부 PASS. S3 의 WebSocket 미종료 경로도 당겨오기 실패로 안 보임을 확인 |
| 기능성 | 8 | 7 | 로그인 → 추가 → 상대 반영 → 삭제 반영 → 새로고침·새 컨텍스트까지 막히는 곳 없음(A33~A41, D2) |
| 제품 완성도 | 7 | 6 | 스텁·가짜 데이터 없음. 첫 로그인 직후 받은편지함이 오기 전 「불러오는 중…」 + 추가 버튼 비활성은 Q30 임시 처리(스텁 아님). 로그아웃·반응형 틀은 계약대로 4단계 |
| 디자인 품질 | 7 | 6 | 두 화면이 같은 색·글자·간격(Material 3, teal seed). 원본 이름·로고·아이콘 없음(sweep 0) |
| 완성도(craft) | 7 | 6 | 세 폭에서 가운데 정렬(최대 400/720), 긴 제목 줄바꿈, 대비 양호. 디버그 띠는 디버그 빌드 표시 |
| 코드 상태 | **5** | 6 | analyze 0, 엔진이 시계·예약 실행기를 주입받음, 중복·죽은 코드 눈에 띄지 않음. 그러나 실행 중 잡히지 않는 예외가 2종 나온다: (1) 인증 스트림 오류(`AuthException`) 3/3 재현, (2) 로그아웃으로 세션을 닫을 때 drift `Channel was closed before receiving a response` 2/3 재현(`artifacts/sprint-0-web-console.log` 의 `# pageerror`, 스택 `artifacts/ev1T-sprint-0-web-pageerrors-runall2.log`). 초안의 「pageerror 0」은 `web-server.log` 만 본 것이고 브라우저 쪽 기록과 맞지 않았다. 「실행 경고/에러 없음」을 어기므로 합격선 미만 |

## 필수 수정 (실패 사유)
1. **인증 상태 스트림의 오류를 받지 않아 잡히지 않는 예외가 난다 (스프린트 0 A9 회귀, 계약 A29).**
   - 재현: `./init.sh --test` → 로그아웃 상태의 새 브라우저에서 `http://localhost:8080/reset-password?code=invalid-code-for-test` 를 연다 → 브라우저 `pageerror` 로 `AuthException(message: Code verifier could not be found in local storage., …)` 1건. `node harness/checks/sprint-0-web.mjs` 의 A9 가 FAIL(3/3).
   - 원인: `app/lib/app/auth_gate.dart:29` `auth.userIdChanges.listen((id) {…})` 에 `onError` 가 없다. `userIdChanges`(`app/lib/data/remote/supabase_auth_service.dart:20`)는 `onAuthStateChange.map(…).distinct()` 라 SDK 가 스트림에 넣는 오류(`GoTrueClient.notifyException` → `addError`)가 그대로 흘러온다. `MaterialApp(home: AuthGate)` 라서 `/reset-password`·`/dev` 로 바로 들어와도 밑에 `/` 의 `AuthGate` 가 만들어져 듣고 있다. 1T 이전에는 이 스트림을 듣는 곳이 `lib/dev/supabase_probe_auth.dart:59`(`onError: _onError` 있음) 하나뿐이어서 예외가 새지 않았다.
   - 범위: 재설정 링크의 코드 교환 실패뿐 아니라 SDK 가 같은 경로로 알리는 다른 오류(자동 토큰 갱신 실패 등)도 같은 식으로 잡히지 않는 예외가 된다. 00 §6 의 세션 처리에 해당한다.
   - 고친 뒤 확인: `harness/checks/run-all.sh` exit 0 (`sprint-0-web.mjs` 5 pass). 인증 스트림이 오류를 낼 때 `AuthGate` 가 죽지 않고 현재 화면을 유지하는 위젯 테스트(가짜 `AuthService` 의 스트림에 `addError`)를 더한다. `lib/dev/` 파일은 바꾸지 않는다(A29).
2. **로그인된 세션을 닫을 때(로그아웃) drift 연결 오류가 잡히지 않는 예외로 샌다.**
   - 재현: `sprint-0-web.mjs` 의 A8 흐름 — `/dev` → 「Supabase 로그인·재설정」에서 검사용 계정으로 로그인 → `/reset-password` 를 새로 연다(저장된 세션으로 `/` 밑의 `_SessionHost` 가 로컬 DB·동기화를 연다) → 곧바로 「로그아웃」. 브라우저 `pageerror`: `Channel was closed before receiving a response` (`package:drift/src/remote/communication.dart 118` ← `client_impl.dart ensureOpen` ← `lazy_database.dart 78`). 3번 중 2번 났다(타이밍에 따라 다름. 스택 `artifacts/ev1T-sprint-0-web-pageerrors-runall2.log`).
   - 짐작되는 자리: `app/lib/app/sync_session.dart:38` `dispose()` 가 `engine.dispose()` 뒤 `store.close()` 를 부르는데, DB 가 아직 열리는 중이거나 엔진의 읽기·쓰기가 걸려 있을 때 닫으면 그 Future 의 오류를 아무도 받지 않는다(`auth_gate.dart` `_SessionHostState.dispose` 는 `unawaited`). 원인은 generator 가 확인할 것.
   - 1T 화면에는 로그아웃 버튼이 없지만 `AuthGate` 는 「로그아웃되거나 세션이 끊기면 로그인 화면으로」를 직접 처리하므로(세션 만료·갱신 실패) 1T 경로 안이다.
   - 고친 뒤 확인: 위 흐름을 5번 되풀이해 `artifacts/sprint-0-web-pageerrors.log` 가 비어 있다. 세션을 여는 중에 닫아도 오류가 새지 않는 단위 테스트를 더한다.

## 권장 수정
1. `app/test/data/local/local_store_test.dart` 125·130행 테스트 이름 `Q32 …` 에 근거 §(`00 §3`·`§11.6`)를 넣는다 (CLAUDE.md §4 「테스트 이름에 spec § 번호」. 스프린트 1 의 `Q27` 이름 선례로 이번에는 실패로 치지 않음).
2. `/dev` 로 직접 들어가면 그 밑에 `/`(로그인/받은편지함)가 깔려 뒤로 가기 화살표가 보이고, 로그인돼 있으면 밑에서 세션(동기화 엔진)도 열려 있다(generator 기록 (7)). 4단계 라우팅(go_router)에서 정리.
3. `login_screen.dart` `_submit` 이 이메일을 `trim()` 해서 보낸다. 계약·Q30 에 적힌 동작은 아니고 해가 없지만, 4단계 정식 로그인 문구·검증을 정할 때 명시할 것.
4. S3 에서 Chromium `setOffline` 이 열린 WebSocket 을 끊지 않았다(계약 참고 그대로). 앱 변경은 필요 없고, 다음 평가도 같은 방식으로 판정 근거를 적는다.

## 확인 필요 (기준 자체가 잘못됐다고 판단되는 경우)
1. `harness/reference/` 에 원본 스크린샷이 없어 imgdiff 비교가 「확인 불가」다. 4단계(정식 화면) 전에 사람이 로그인·받은편지함 원본 스크린샷을 README 표에 맞춰 넣을 것.
2. sync-contract §2 「조정」: 이번에 찍힌 신호 경로 최댓값은 D2 의 1790ms(단독 E2E 1351ms), 당겨오기 경로 최댓값 293ms(복구), 새 컨텍스트 로그인 뒤 1ms. 제한을 2배 정도로 줄인다면 `SYNC_SIGNAL_LIMIT_MS` 4000, `SYNC_PULL_LIMIT_MS` 4000 을 제안한다(단, 무료 요금제·네트워크 편차가 있어 사용자가 정한다). 표의 시작값은 바꾸지 않았다.
3. `run-all.sh` 의 원격 플래그 검사는 문자열·주석 속 `db-test-remote.sh` 글자까지 잡는다(`sprint-1T.sh` 의 PASS 문구에서 한 번 걸려 문구를 바꿨다). 의도된 엄격함이면 README 에 「문자열·주석에도 쓰지 말 것」을 한 줄 적어 두면 좋다(사람 파일).
4. `.claude/agents/evaluator.md` 의 `model` 값이 작업 트리에서 바뀌어 있다. 사람이 바꾼 것으로 확인됐고(오케스트레이터 전달) 평가자는 커밋하지 않았다. 1T 가 끝나면 사람이 되돌린다. 실제로 돈 모델은 앞부분 `claude-fable-5-1`, 이어받은 부분 `claude-fable-5-2` 다.
5. `drift_dev`·`build_runner` 를 dev_dependencies 로 넣은 허락(H3, 2026-11-11)은 `progress.md` 에만 있고 CLAUDE.md §8 목록에는 없다. 사람 문서라 generator 가 고치지 않았다. §8 에 한 줄 더할지 사람이 정한다.
6. 검사용 계정(`TEST_EMAIL`) 받은편지함에 검사와 무관한 `repro` 할 일 1개가 남아 있다(이전부터). 평가는 건드리지 않았다. 지워도 된다.
7. `sprint-0-web.mjs` 는 페이지 예외를 A9 구간(틀린 code 를 연 뒤)에서만 센다. 필수 수정 2 의 예외는 A8 구간에서 나서 어느 기준도 FAIL 로 만들지 않았다. 「검사 전체에서 페이지 예외 0」을 회귀 기준으로 둘지 사람이 정한다(지금은 기준을 바꾸지 않고 기록만 남긴다).
8. 초안에서 근거가 맞지 않던 판정 3곳을 이어받은 평가자가 고쳤다: A29 의 「A9 PASS」(실제 FAIL), 코드 상태의 「pageerror 0」(실제 2종), `sprint-1T.sh` 근거 로그(옛 로그는 FAIL 2줄). 그 밖의 판정은 `artifacts/ev1T-*` 로그·스크린샷 파일과 숫자가 맞는 것을 확인했고 다시 돌리지 않았다(analyze 0, VM 171, Chrome 31, apk, db push up to date, SQL ok 651, `sprint-1T.mjs` 5, `sync-acceptance.mjs` 6, D1·D2 스크린샷 16장).

## features.json 변경
- 없음. 판정이 실패라 ITEM-041~050 의 `passes` 는 `false` 그대로 둔다(ITEM-041 은 A29 가 걸려 있고, 나머지도 스프린트 통과 뒤에 한꺼번에 반영한다).
- ITEM-031 은 true 그대로(서버 작은 수정은 새 ITEM 없음)
