# 스프린트 0 검수 (1회차, evaluator, 2026-11-09)

## 판정: 통과

- 계약 기준 A1~A16, D1, D2, D3a, D3b, D4 를 모두 통과했다. 필수 수정은 없다.
- D2·D3b 는 사람이 메일을 열어 확인했고, 평가자는 사람이 남긴 캡처 3개를 직접 보고 판정했다. 평가자는 재설정 메일을 한 통도 보내지 않았다.
- 처음 돌렸을 때(같은 날 0시대) D1·D3a 켜진 상태·A11f-android 는 확인 불가였다. 원인은 세 가지다. 호스트 디스크가 98% 차서 에뮬레이터가 거의 멈춰 있었다. Gboard 가 한국어 자판이었다. 평가자 스크립트에도 버그가 있었다(아래 「검사 스크립트 수정 기록」). 사람이 환경을 정리한 뒤(호스트 여유 21GB, 에뮬레이터 `/data` 32%, 자판 영어) 다시 돌려 모두 통과했다.

## 정적 검사와 단위 테스트
- `flutter analyze`: 경고 0 (`harness/checks/artifacts/sprint-0-analyze.log`)
- `flutter test` (VM): PASS 34 / FAIL 0 (`sprint-0-test-vm.log`)
- `flutter test --platform chrome test/core`: PASS 5 / FAIL 0 (`sprint-0-test-chrome.log`)
- `flutter build apk --debug --dart-define-from-file=.env.test`: 성공
- 정책 값 검사 (`policy-literals.sh`): 후보 0건 → 위반 0건. 이번 스프린트에 `[추정]`·`[미확인]` 값이 없고 `app/lib/core/` 변경도 없다 (`git diff 031a3b7 10ebd6c -- app/lib/core` 비어 있음)

## 명세 추적 대조
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| 00 §6 이메일 + 비밀번호 → 이메일 로그인 | 로그인하면 이메일·비밀번호가 인증 호출에 전달되고 이메일이 보인다 | `app/test/dev/auth_probe_test.dart` `00 §6 이메일 로그인: …` / 웹 A8 / 안드로이드 D1 | 있음 |
| 00 §6 로그아웃 → SDK 로그아웃 | 로그아웃하면 이메일이 사라진다 | 같은 파일 `00 §6 로그아웃: …` / A8 / D1 | 있음 |
| 00 §6 로그아웃 (갱신 토큰 폐기) | `signOut` 1회, 범위 인자 없음 / 로그아웃 뒤 이전 갱신 토큰이 거절된다 | `00 §6 로그아웃은 signOut 을 부른다(갱신 토큰 폐기): …` / `sprint-0-web.mjs` A16 (HTTP 400 `refresh_token_not_found`) | 있음 |
| 00 §6 `INVALID_CREDENTIALS` (이번에는 변환하지 않고 SDK 오류 노출) | 오류 문구가 보이고 이메일은 보이지 않는다, 빈 칸이면 호출하지 않는다 | `00 §6 로그인 실패: …` 2개 / A8·D1 (「Invalid login credentials」) | 있음 |
| 00 §6 재설정 돌아올 주소 | 웹 `http://localhost:8080/reset-password`, 다른 origin, 안드로이드 `io.github.ppnavillera.halilapp://reset-password` | `app/test/platform/auth_redirect/auth_redirect_test.dart` 4개 / 실제 화면의 「돌아올 주소」 (웹·에뮬레이터) | 있음 |
| 00 §6 재설정 요청 | 이메일과 `redirectTo` 전달·성공 표시, 오류(횟수 제한) 표시, 빈 칸이면 호출 없음 | `00 §6 재설정 메일 요청: …` 3개 / D2·D3b (실제 요청 성공) | 있음 |
| 00 §6 재설정 세션 (A6 a~e) | 이벤트 / 코드 교환 성공 / 교환 실패 / 기존 세션만 / 이벤트 없음 / 토큰·코드 비노출 | `00 §6 재설정용 세션 …` 9개 / A9·D3a / D2·D3b | 있음. 토큰 비노출 테스트는 교환 실패 한 경우만 본다 (권장 2) |
| B §6 0단계 연결 값 없음 (A7) | 「연결 값이 없다」 안내, 다른 칸은 열림 | `app/test/app/app_test.dart` `B-flutter §6 0단계: …` | 있음 |
| spec.md §6 1시간·8자·10분 5회 | 이번 범위 아님 (1단계 ITEM-039) | 없음 | 해당 없음 |
| B §2 `android/` 앱 링크 | 인텐트 필터, `INTERNET`, 기존 선언 유지 | `sprint-0.sh` A10abc / D3a·D3b | 있음 |

빠진 줄은 없다. § 번호가 없는 테스트는 `app_test.dart` 의 기존 0단계 테스트 2개뿐이다. 이번 스프린트 기준이 아니고, 0단계에서 사람이 확인한 테스트다.

## 검증 스크립트 결과
- 이번 스프린트:
  - `harness/checks/sprint-0.sh` → PASS 13 / FAIL 0 (A2-A7, A10abc, A10d, A11a~e, A11f-src, A12, A13, A15, A14-code)
  - `harness/checks/sprint-0-web.mjs` → PASS 5 / FAIL 0 (A14, A8, A16, A9, A11f)
  - `harness/checks/sprint-0-android.sh` (`SPRINT0_ANDROID=1`, emulator-5554) → PASS 4 / FAIL 0 (D1, D3a, A11f-android, D4-auto). `run-all.sh` 에서는 SKIP 한 줄만 찍는다
- 회귀 검사: `run-all.sh` → guard 통과, SWEEP 0건, `sprint-0-android.sh` OK(SKIP), `sprint-0-web.mjs` OK (5 pass), `sprint-0.sh` OK (13 pass), 종료 코드 0 (`artifacts/sprint-0-runall.out`)
- `guard.sh`: 통과 (검수 시작 때와 서버에 닿는 스크립트 시작 때마다)

### 검사 스크립트 수정 기록 (평가자 쪽 버그, 앱과 무관)
- `sprint-0-web.mjs`: 입력칸을 옮긴 직후 빨리 치면 Flutter 웹이 DOM 입력칸을 새로 만들면서 앞 글자를 잃었다. 그래서 포커스를 확인한 뒤 치고, 친 값이 칸 값과 같은지 확인하게 했다.
- `sprint-0-android.sh`:
  - `center "로그인"` 이 버튼이 아니라 제목 글자 「로그인」을 눌렀다. Button 노드만 찾게 고쳤다.
  - 자판이 화면 아래를 가리면 Flutter 가 아래쪽 칸(인증 오류)을 접근성 트리에서 뺀다. 그래서 자판을 닫은 뒤 읽게 했다.
  - Ctrl+A 가 듣지 않아, 끝으로 가서 글자를 지우는 방식으로 바꿨다.
  - 앱 데이터를 지우는 `pm clear` 를 빼고, 앱 안 「로그아웃」으로 로그아웃 상태를 맞춘다.
  - 머리말에 준비 조건(영어 자판)을 적었다.

## 동기화 (`harness/sync-contract.md`)
| 수단 | 시나리오 | 결과 | 근거 |
|---|---|---|---|
| E2E·에뮬레이터·단위·SQL | 전부 | 해당 없음 | 모든 줄이 1T 이후에 시작한다. 이번 스프린트는 앱 테이블을 쓰지 않는다 |

- 명세 일치: 클라이언트 모델·마이그레이션·RLS 변경 없음 (`git diff 031a3b7 10ebd6c -- supabase/` 비어 있음)

## 원본 화면 비교 (`imgdiff.py`)
| 화면 | 화면 크기 | 원본 파일 | layout | pixel | 크게 다른 영역 |
|---|---|---|---|---|---|
| 인증 확인 화면 (`lib/dev/`) | 360·800·1280 | 확인 불가: 원본 앱에 대응 화면이 없다(0단계 임시 화면). `harness/reference/` 에는 README 만 있다 | - | - | - |

## 계약 기준
| # | 기준 | 방식 | 결과 | 근거 |
|---|-----|------|------|------|
| A1 | analyze 0, test VM·Chrome 통과 | 자동 | 통과 | 위 정적 검사 |
| A2 | 가짜 인증 로그인·로그아웃 | 자동 | 통과 | `00 §6 이메일 로그인`, `00 §6 로그아웃` |
| A3 | 오류 노출, 빈 칸이면 호출 없음 | 자동 | 통과 | `00 §6 로그인 실패` 2개 |
| A4 | 돌아올 주소 | 자동 | 통과 | auth_redirect_test 4개. 실제 웹 화면에 `http://localhost:8080/reset-password`, 에뮬레이터에 `io.github.ppnavillera.halilapp://reset-password` 가 보인다 |
| A5 | 재설정 요청 위젯 테스트 | 자동 | 통과 | `00 §6 재설정 메일 요청` 3개 |
| A6 | 재설정 세션 (a)~(e) | 자동 | 통과 | 9개 테스트 |
| A7 | 연결 값 없음 안내 | 자동 | 통과 | app_test `B-flutter §6 0단계` |
| A8 | 웹 로그인·로그아웃·틀린 비밀번호 | 자동 | 통과 | 틀린 비밀번호 → 「Invalid login credentials」·(로그인 안 됨). 검사용 계정 → 이메일 표시(256ms). 로그아웃 → 사라짐 |
| A9 | 웹 `/reset-password` | 자동 | 통과 | HTTP 200, 주소 유지. 코드 없음 → 「잡히지 않음」·오류 없음. `?code=틀림` → 「잡히지 않음」 + 「Code verifier could not be found in local storage.」, 그 뒤에도 입력에 반응, pageerror 0. 일반 로그인 세션이 남은 상태 → 「잡히지 않음」, 현재 이메일 칸에만 이메일 |
| A10 | 매니페스트·빌드 | 자동 | 통과 | (a) VIEW·DEFAULT·BROWSABLE + scheme/host (b) `src/main` INTERNET (c) `031a3b7` 의 권한 6·receiver 2·ForegroundService·`flutterEmbedding=2`·MainActivity 속성 유지 (d) apk 빌드. `flutter_deeplinking_enabled=false` 추가는 계약 5절에 해당 |
| A11 | 비밀값 | 자동 | 통과 | (a) service role 글자 0 (b) `app/.env`=JWT role anon, `app/.env.test`=`sb_publishable_` (c) `.env.example` 키 2개, 값 비어 있음 (d) 추적 중인 .env 없음 (e) 소스에 URL·키 값 0, `String.fromEnvironment` 2개 (f) `app/lib` 로그 호출, 웹 콘솔 25줄, `flutter run` 로그, 안드로이드 logcat 전체(세션 토큰)·앱 로그 295줄(code 값)에 토큰·code 없음 |
| A12 | guard 후 서버 호출, supabase/ 무변경 | 자동 | 통과 | 서버에 닿는 스크립트 맨 앞에 guard. `031a3b7..10ebd6c` 에 supabase/ 변경 0 |
| A13 | 구조 | 자동 | 통과 | rules_purity_test 통과, features·data 새 파일 0, core/rules 변경 0 |
| A14 | 회귀 | 자동 | 통과 | run-all 종료 0, 웹 첫 화면 5칸, 기존 네 확인 화면 파일 변경 없음 |
| A15 | signOut 1회·SignOutScope 없음 | 자동 | 통과 | 위젯 테스트 `signOutCalls == 1`, `app/lib` 에 `SignOutScope` 0. SDK 기본 범위는 `local` 이다 (확인 필요 1) |
| A16 | 로그아웃 뒤 이전 갱신 토큰 거절 | 자동 | 통과 | 로그아웃 직전 저장소의 갱신 토큰 → `POST /auth/v1/token?grant_type=refresh_token` → HTTP 400 `refresh_token_not_found`. 브라우저 저장소의 세션도 지워졌다 |
| D1 | 에뮬레이터 로그인·로그아웃 | 직접 | 통과 | `sprint-0-android.sh` 로 조작하고 캡처를 직접 봤다. 비밀번호 칸이 가려진 점 17개(틀린 값) → 「Invalid login credentials」·(로그인 안 됨) (`sprint-0-d1-wrong-password.png`). 9개(맞는 값) → 현재 사용자 이메일에 검사용 계정 표시, 오류 없음 (`sprint-0-d1-signed-in.png`). 로그아웃 → (로그인 안 됨) (`sprint-0-d1-signed-out.png`) |
| D2 | 웹 재설정 메일 돌아오기 | 직접 (사람 협조) | 통과 | 사람이 메일 링크를 열었고 평가자가 `sprint-0-d2.png` 를 직접 봤다. 주소창 `localhost:8080/reset-password`(교환 뒤 SDK 가 code 를 지웠다). 「재설정용 세션이 잡혔다」 + 이메일, 이메일은 `TEST_EMAIL_MAIL` 과 일치(평가자가 값을 출력하지 않고 비교). 인증 오류 「(오류 없음)」. 재설정용 표시는 이번 실행의 이벤트·코드 교환에서만 나온다(복원 세션은 A6(d)·A9 에서 「잡히지 않음」 확인). 비밀번호를 바꾸는 호출(`updateUser`)은 `app/lib` 에 없다 |
| D3a | 사용자 지정 주소 직접 열기 | 직접 | 통과 | 꺼진 상태: `LaunchState: COLD`, `Activity: io.github.ppnavillera.halilapp/.MainActivity`. 켜진 상태: `LaunchState: HOT`, 「current task has been brought to the front」, pid 같음. 두 번 모두 브라우저 없이 포커스가 이 앱이고 「재설정용 세션이 잡히지 않음」 + 「Code verifier could not be found in local storage.」가 보였다. 켜진 상태는 링크 전 오류칸을 「이메일과 비밀번호를 입력하세요」로 바꿔 두었고, 링크 뒤에 새 오류로 바뀌었다. 「잡혔다」 없음, 화면에 code 값 없음, FATAL 없음 (`sprint-0-d3a-cold.png`, `sprint-0-d3a-warm.png`, `*-amstart.txt`) |
| D3b | 안드로이드 메일 링크 돌아오기 | 직접 (사람 협조) | 통과 | 사람이 메일 링크를 `am start` 로 열었고 평가자가 캡처를 직접 봤다. 꺼진 상태(`sprint-0-d3b-cold.png`): 앱 화면이 보이고(앱이 포그라운드), 「재설정용 세션이 잡혔다」 + 이메일(`TEST_EMAIL_MAIL` 과 일치), 오류 없음. 요청 결과 칸이 「(요청 안 함)」이라 앱을 끈 뒤 새 프로세스에서 잡은 세션이다. 켜진 상태(`sprint-0-d3b-warm.png`): 같은 실행의 「재설정 메일 요청 성공 (메일함을 확인하세요)」가 남은 채 「재설정용 세션이 잡혔다」 + 이메일(일치), 오류 없음. Q16-② 기준(최종적으로 앱이 포그라운드, 「잡혔다」 표시)을 충족한다. `mCurrentFocus` 출력은 남지 않았다. 캡처가 기기 화면(상태 표시줄·내비게이션 막대 포함) 전체의 앱 화면이라 포그라운드로 판정했다. 근거 캡처는 개인 메일 주소가 보여 2026-12-23 에 지움 |
| D4 | 폭 360 화면 | 직접 | 통과 | 에뮬레이터 density 480(=360dp): 화면 밖 노드 0. 위·아래 전체 캡처에서 겹침·잘림이 없고, 긴 돌아올 주소는 줄바꿈되며, 빨간 오류 문구가 읽힌다 (`sprint-0-d4-360-top.png`, `sprint-0-d4-360-bottom.png`). 웹 360·800·1280 도 깨지지 않는다 (`sprint-0-web-*.png`) |

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 8 | 8 | 00 §6 을 맞게 구현했다: 이메일 로그인, SDK 로그아웃(서버에서 갱신 토큰 거절 확인), 재설정 돌아올 주소(웹 경로·안드로이드 사용자 지정 주소), 메일 왕복으로 재설정 세션 잡힘. 화면은 `lib/dev/` 임시 화면이라 spec 원본 문구 대상이 아니다(계약 「만들지 않는 것」) |
| 명세 추적 | 8 | 8 | 계약 명세 추적 표의 줄이 모두 있고, 이름에 § 가 있다 |
| 동기화 | 해당 없음 | 8 | 이번 스프린트에 해당하는 줄이 없다 |
| 기능성 | 8 | 7 | 웹·안드로이드 모두 로그인, 로그아웃, 재설정 요청, 메일 링크 돌아오기, 틀린 코드까지 끝까지 동작하고 막히는 곳이 없다 |
| 제품 완성도 | 7 | 6 | 0단계 확인 화면으로서 스텁이 없다. 「연결 값이 없다」 안내는 계약에 있는 갈래다 |
| 디자인 품질 | 7 | 6 | 기존 확인 화면과 같은 Material 3 teal. 원본 이름·로고 없음, SWEEP 0건 |
| 완성도(craft) | 7 | 6 | 360dp·360/800/1280px 에서 겹침·잘림이 없다. 넓은 화면에서 입력칸이 폭 전체로 늘어난다(임시 화면이라 감점하지 않음) |
| 코드 상태 | 8 | 6 | analyze 0. 인증 호출이 얇은 인터페이스 뒤에 있고, 플랫폼 분기는 `lib/platform/` 에만 있다 |

## 필수 수정 (실패 사유)
- 없음

## 권장 수정
1. [`app/lib/dev/supabase_probe_auth.dart` `_isAuthLink`·`_onState`] 인증 링크를 받아 `_linkPending=true` 가 된 뒤 SDK 가 이벤트도 오류도 내지 않으면, 그 뒤의 일반 로그인(`signedIn`)이 「재설정용 세션」으로 표시된다. 확인한 경로(code 없음·틀린 code·실제 메일 링크)에서는 드러나지 않았다. 정식 재설정 화면(4단계 ITEM-115)을 만들 때 직접 로그인하거나 일정 시간이 지나면 pending 을 푸는 처리를 검토한다.
2. [`app/test/dev/auth_probe_test.dart`] 「토큰·코드 값은 화면에 그려지지 않는다」 테스트가 교환 실패 한 경우만 본다. 교환 성공·이벤트 경우에도 같은 확인을 두면 A6 문장과 맞는다.

## 확인 필요 (기준 자체)
1. 계약 2절은 로그아웃을 「기본 범위(global, 갱신 토큰 폐기)」라고 적었다. 그런데 gotrue 2.27.3 의 `signOut()` 기본은 `local` 이다(이 세션의 갱신 토큰만 폐기). 00 §6 은 「SDK 로그아웃(갱신 토큰 폐기)」만 적고 범위를 정하지 않는다. 그래서 A16 결과(이 세션의 갱신 토큰 거절)로 명세를 충족한다고 판정했다. 다른 기기 세션까지 끊어야 하는지는 명세에 없다. 필요하면 4단계 F1 계약 전에 `docs/open-questions.md` 에 적는다.
2. 안드로이드 직접 기준은 에뮬레이터 자판(영어)과 호스트 자원에 좌우된다(디버그 apk 가 약 190MB). 이후 안드로이드 스프린트 전에 호스트 디스크와 에뮬레이터 `/data` 여유를 확인할 것을 권한다.

## 만든 검사 스크립트
- `harness/checks/sprint-0.sh` — 정적·단위·매니페스트·비밀값·구조 (서버에 닿지 않음)
- `harness/checks/sprint-0-web.mjs` — Playwright 웹 A8·A9·A14·A16·A11(f). 재설정 메일을 보내지 않음
- `harness/checks/sprint-0-android.sh` — 에뮬레이터 D1·D3a·D4·A11(f). `SPRINT0_ANDROID=1` 일 때만 돈다. 재설정 메일을 보내지 않음

## features.json 변경
- passes → true: ITEM-001 (A2·A3·A8·A15·A16·D1), ITEM-002 (A4~A6·A9·D2), ITEM-003 (A4~A6·A10·D3a·D3b)
