# 스프린트 4A-1 검수 (1회차)

## 판정: 실패 (수정 필요) — A15 는 확인 불가(H5 사람 메일 대기). 안드로이드 A57·A58·A60·A16b 는 통과

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 대상: ITEM-112~123. 앱 코드 = 생성자 마지막 구현 커밋 `5341745`(그 뒤 `4e335f2` 문서, `d13f37c` 사람의 `android-login.sh`). 변경 범위 비교 기준 BASE = `7416302`(계약 2회차 승인 커밋).
- 앱 실행: `./init.sh --test`(guard 통과). 검사용 프로젝트만 썼다. service role 키·서버를 바꾸는 명령·link 변경 없음. 계정 값은 읽거나 출력하지 않았다(스크립트가 `.env.test` 에서 읽어 바로 씀).
- 앱 코드는 고치지 않았다. 바꾼 것: `harness/checks/sprint-*`·`sync-acceptance.mjs`(10.1 개편과 새 스크립트), 이 파일.
- 실패 사유 요약(자세한 것은 「필수 수정」):
  1. **회귀**: `/dev` 의 「Supabase 로그인·재설정」 확인 화면이 「연결 값이 없다」로 나온다 → `sprint-0-web.mjs` A8·A9(일반 세션 갈래)·A11f FAIL. `run-all.sh` 종료 1.
  2. **A20**: `main()` 의 `runApp` 앞 `await` 가 1개 → 2개(`await disableBrowserContextMenu()`).
  3. **A24**: 일반 목록 4개(3개 + 폴더 안 1)인데 구분선이 보인다. 폴더 자체를 목록 하나로 센다.
  4. **A26(서버 거절)**: 목록 한도에서 이름 창으로 만든 목록이 서버에서 거절돼도 메뉴에 유령 줄이 남고(새로고침 뒤에도), 「저장 오류」가 아니라 「동기화 오류 LIMIT_EXCEEDED」 가 보인다(계약 2회차 Q-a 판정: 기능성 실패).
  5. **A55**: 로그인 세 화면(첫 화면·이메일·회원가입)의 제목·단추 위치가 원본과 다르다(가운데 정렬 vs 원본의 위쪽 왼쪽 정렬·아래쪽 단추).
  6. **A3**: 원본 화면 근거 표시가 `[확인: 원본 화면]` 이 아닌 `[원본]`·`[원본 캡처 …]` 꼴로 12곳(`screen_strings.dart`).
  7. **명세 추적**: 「풀면 "고정 취소" 메시지」를 확인하는 단위·위젯 단정이 없다. 구분선 규칙의 기존 단위 테스트가 spec 과 다른 값을 기대한다(3번과 같은 원인).

## 정적 검사와 단위 테스트
- `flutter analyze`: 이슈 0 (`artifacts/sprint-4A-1-analyze.log`)
- `flutter test` (VM): PASS 1662 / FAIL 0, 건너뜀 0, § 없는 이름 0
- `flutter test --platform chrome test/core`: PASS 965 / FAIL 0 (+ `TZ=America/New_York` test/core 965 / 0)
- 정책 값 검사 (`policy-literals.sh`): 후보 83(전체) → 이번 변경 파일(`7416302..5341745` 의 `app/lib`)에 걸린 후보 1: `menu.dart:8 dividerListCount = 5` — 스프린트 2 의 spec §5.11.12 [확인] 값이고 `policies.dart` 의 값(`conflictRetryMax=5`)과 우연히 같은 숫자 → **위반 0**. 새 정책 상수 4개(`menuItemOrder`·`smartListMenuOrder`[추정]·`quickAddKeepsOpenAfterSave`·`newTaskShortcutKey`)는 `policies.dart` 에만 있고 값(순서 목록·단축키 글자)을 다른 곳에 다시 쓴 곳 0. [추정]·[미확인] 값이 `policies.dart` 밖에 있는 곳: 이번 § 기준 0.

## 명세 추적 대조 (계약 8장)
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| §6, Q81 | 비밀번호 7/8/64/65, 한글 8·65자 | `core/rules/auth/credentials_test.dart` | 있음 |
| Q81 | `"  A@B.com "` → `a@b.com`, `a@`·`@b` 비활성·`a@b` 활성 | 같은 파일 + `features/auth/login_screen_test.dart` | 있음 |
| §7.3 | `EMAIL_TAKEN`「이미 가입된 이메일입니다.」, `INVALID_CREDENTIALS`「이메일 또는 비밀번호가 올바르지 않습니다.」, 그 밖 실패는 SDK 오류 | `features/auth/auth_flow_test.dart`, `data/remote/auth_flow_service_test.dart` | 있음 |
| §6 재설정 | 이벤트 없는 일반 세션 → 칸 없음 / 이벤트 → 칸·「저장」(7·65 비활성, 8·64 활성) / 요청 성공 안내 | `features/auth/reset_password_test.dart`, `auth_flow_test.dart` | 있음 |
| 00 §8.1, Q79 | 첫 당겨오기 전·실패·「다시 시도」·자동 재시도·로컬 우선 | `app/first_pull_test.dart`, `app/offline_cold_start_test.dart` | 있음 (단, `main()` await 는 grep 실패 → A20) |
| Q17·Q76 | 로그아웃이 작업 취소를 정확히 한 번 | `platform/background_sync/logout_cancel_test.dart`, `features/settings/logout_test.dart` | 있음 |
| B §4.4 | 599·600(+500·900·1400) | `app/responsive_test.dart` | 있음 |
| §5.11.12 메뉴 순서 | 고정 → 특수 → 기본함 → 태그 → 목록, 특수끼리 전체·오늘·내일·다음 7일 | `core/rules/list_rules/menu_test.dart`, `features/menu/menu_lines_test.dart` | 있음 |
| §5.11.12 구분선 | 「일반 목록이 5개 이상」, 4 → 없음 / 5 → 있음, 그룹 안 목록까지 셈 | `menu_test.dart`, `menu_counts_test.dart`, `menu_lines_test.dart` | **값 다름**: `menu_test.dart` 「그룹 1개 안에 목록 4개 → 구분선」은 일반 목록 4개에 구분선을 기대한다(폴더를 목록으로 셈). 위젯 테스트는 「목록 4개 → 없음, 4개 + 폴더 안 1개 → 있음」이라 폴더를 세는지 가르지 못한다 |
| §5.11.12 보이기 | 저장값 없음·알 수 없음 → 보이기, 숨기기·자동+빈 → 기본함 내용, 예정·태그 제외, 화면에 이어짐 | `menu_test.dart`, `menu_counts_test.dart`, `features/menu/hidden_default_test.dart` | 있음 |
| §5.11.12 고정 | 저장된 순서, 없는 항목 뺌, 「고정됨」 | `features/menu/pin_test.dart`, `data/sync/pins_test.dart`, `menu_counts_test.dart` | 있음 |
| §5.11.12 고정 | **풀면 「고정 취소」 메시지** | `pin_test.dart` 42행 테스트는 메뉴 항목 글자 「고정 취소」만 확인하고 누른 뒤의 안내를 단정하지 않는다 | **없음** (웹 E2E A25 는 안내를 확인했다) |
| §5.11.12 새로 만들기 | 태그 줄은 숨김 아닐 때만, 키 없음 → 있음 | `features/menu/create_menu_test.dart` | 있음 |
| §5.11.12 줄 개수 | 미완료만, 하위 할 일·노트 포함, 완료·삭제 제외 (예: Personal 2·Work 2) | `core/rules/list_rules/menu_counts_test.dart`, `menu_lines_test.dart` | 있음 |
| §5.7 [미확인] | 저장 뒤 창 유지(`quickAddKeepsOpenAfterSave`), 빈 제목 거절(`quickInputBlockBlankTitle`) | `features/quick_add/quick_add_test.dart` | 있음 |
| §6 T8 | 표시 이름 = `@` 앞, 가입 기본 설정에 세 목록 숨김 | `supabase/tests/05_trigger_account.sql` | 있음 (원격 통과는 H3 사람 실행) |
| 3-ㄱ | 14_ 의 단정(1-ㄱ) | `supabase/tests/14_email_exists.sql` | 있음 (H3 전 평가자 diff 확인 + 원격 통과) |

- 테스트 이름의 §: VM 전체에서 § 없는 이름 0.

## 검증 스크립트 결과

### 10.1 평가자 개편 (N4) — 검수 전에 함, 커밋 `9491314`
| 스크립트 | 계약 기준선(`4A-contract-runall.log`) | 개편 전(이 앱, `artifacts/runall-before/`) | 개편 뒤(단독 실행) | 비고 |
|---|---|---|---|---|
| `sprint-0-web.mjs` | 6 | 2 PASS / 2 FAIL | 3 PASS / 3 FAIL | A9 를 정식 재설정 화면 기준으로 바꿈. 남은 FAIL(A8·A9 (d)·A11f)은 **앱 회귀**(필수 수정 1). (가)(나) 갈래는 통과. 「돌아올 주소」 표시 확인은 정식 화면에 그 줄이 없어 `sprint-4A-1.mjs` A13(요청의 `redirect_to`)으로 옮김 |
| `sprint-1T.mjs` | 6 | 2 / 4 | **6 / 0** | 같음 |
| `sprint-1T.sh` | 11 | 8 / 3 | **11 / 0** | A2: 「추가 1개」 → 「1T 새 파일이 추가 목록에 있고 추가 외 변경 0」(HEAD 까지 유지). A8: 파일 13 → 13 이상. A31: dependencies 블록만 셈(새 패키지 검사는 유지) |
| `sprint-3.mjs` | 10 | 1 / 1 | **10 / 0** | 같음 |
| `sprint-3B.mjs` | 6 | 1 / 2 | **6 / 0** | 같음 |
| `sync-acceptance.mjs` | 7 | 1 / 1 | **7 / 0** | 같음. S1 시간은 로컬 저장 시점부터 잼(개편 전과 같은 기준점) |
| `sprint-0.sh`·`sprint-1.mjs`·`sprint-1.sh`·`sprint-2.sh`·`sprint-3.sh`·`sprint-3B.sh`·`sprint-3C.sh` | 13·30·4·21·40·20·18 | 같음 | 개편 안 함 | `sprint-1.mjs` A22 는 `SPRINT1_SIGNUP=1` 일 때만 돈다(이번 실행 안 함) |
| `sprint-0-android.sh`·`sprint-3B-android.sh`·`sprint-3C-android.sh` | SKIP | SKIP | 표지만 개편 | 「이메일로 로그인」 첫 화면 표지, 0 의 D3a 는 정식 재설정 화면. 3B 는 A60 에서 직접 돌림 |

- 기준을 줄이거나 합친 곳: `sprint-0-web.mjs` A9 의 「돌아올 주소」 화면 표시 확인을 빼고 요청 본문 확인(A13)으로 옮겼다. 그 밖에 판정 조건을 느슨하게 한 곳 없음. 시간 측정의 시작점은 개편 전과 같게 「추가」를 누른 때(1T·3)·로컬 저장(S1)으로 두었다(빠른 추가를 닫는 시간이 섞이지 않게).

### 이번 스프린트
- `harness/checks/sprint-4A-1.sh` → PASS 11 / FAIL 2 (A3·A20) (`artifacts/runall-after/run-all-sprint-4A-1.sh.log`)
- `harness/checks/sprint-4A-1.mjs` 기본 실행(TEST_EMAIL) → PASS 16 / FAIL 0 (`artifacts/sprint-4A-1-web-try5.log`, run-all 에서도 16)
- `harness/checks/sprint-4A-1-android.sh`(`SPRINT4A1_ANDROID=1`) → PASS 3 (A58·A57·A16b) / FAIL 0 (`artifacts/sprint-4A-1-android.log`)
- `SPRINT4A1_FULL=1` (새 계정) → A6·A7·A8·A10·A13b·A23(새 계정) PASS, **A24 FAIL, A26(서버 거절) FAIL** (`artifacts/sprint-4A-1-web-full1.log`·`full3.log`). 새 계정은 웹에서 6개(첫 FULL 3, A24·A26 다시 재기 1, A8 화면 다시 찍기 + A24 2), 안드로이드 1개. 429 없음
- `guard.sh`: 통과

### 회귀 (`run-all.sh`, 개편 뒤, `artifacts/sprint-4A-1-runall-after.log`, 스크립트별 로그 `artifacts/runall-after/`)
- GUARD 통과, SWEEP 0건, **종료 1**.
- OK: `sprint-0.sh` 13, `sprint-1.mjs` 30, `sprint-1.sh` 4, `sprint-1T.mjs` 6, `sprint-1T.sh` 11, `sprint-2.sh` 21, `sprint-3.mjs` 10, `sprint-3.sh` 40, `sprint-3B.mjs` 6, `sprint-3B.sh` 20, `sprint-3C.sh` 18, `sprint-4A-1.mjs` 16, `sync-acceptance.mjs` 7, 안드로이드 3개·`sprint-3B-b18.sh` SKIP — **계약 기준선과 개수가 모두 같다.**
- FAIL: `sprint-0-web.mjs`(A8·A9 일반 세션 갈래·A11f — 필수 수정 1의 앱 회귀), `sprint-4A-1.sh`(A3·A20).
- 페이지 예외: 모든 브라우저 검사에서 0.

## 동기화 (`harness/sync-contract.md`, 이번 스프린트까지 해당하는 줄)
| 수단 | 시나리오 | 결과 | 걸린 시간 / 근거 |
|---|---|---|---|
| E2E | S1 / S2 / S3 / S4 / S5 | PASS (개편 뒤 단독) | S1 B 반영 1544ms, S2 A 반영 1446ms, S3 복구 뒤 835ms, S4 프레임·REST 누출 0, S5 새 컨텍스트 4ms (`artifacts/sprint-4A-1-try-sync.log`) |
| 에뮬레이터 | A1 / A2 / A3 (A60) | PASS | B12 로컬 174ms, B13 서버 T0+363ms·W 로컬 T0+792ms, B14 콜드 스타트·대기열 순서, B15 금지 로그 0 (`artifacts/sprint-4A-1-a60.log`) |
| 단위 테스트 | U1~U7 | PASS | `sprint-3.sh`·`sprint-3B.sh`·`sprint-3C.sh` 가 이름으로 부르는 테스트 모두 통과(VM 1662/0) |
| SQL | 14_·05·07 (+09 수정) | PASS | H3 사람 실행 `db-test-remote.sh` 14개 파일 ok 686 / not ok 0 (`347a430` 포함). 평가자는 돌리지 않았다 |
| REST | `email_exists` 권한·값 | PASS | A6(anon 키, 대문자·공백·`%`·`''`·부분 일치) |

- 명세 일치: 새 마이그레이션 2개(`20261209100001_email_exists.sql`·`20261209100002_signup_defaults.sql`)를 `docs/00-shared-backend.md` 와 대조 — R29(불리언 하나, anon·authenticated 만, definer + 고정 search_path, null·빈 값·지운 계정·SSO false, 확인 전·정지 true), T8(표시 이름 = `@` 앞, 전체·내일·다음 7일 hide), RPC 표의 「anon 이 부를 수 있는 것은 R29 하나」 모두 같다. 새 테이블·열 0. 클라이언트 모델(drift) 열 변경 0. **불일치 0**.
- 보안(S4): 다른 사용자 토큰 REST 조회 0행(sync-acceptance S4). `email_exists` 는 불리언 외 정보를 주지 않음(A6 응답 본문 `true`/`false`).

## 원본 화면 비교 (`imgdiff.py`, 411×840 · 배율 2.625, 폭 600 미만)
우리 화면: `sprint-4A-1.mjs` FULL 의 `captureShots`(새 계정, 원본과 같은 데이터 모양: 기본함 Workout·Return book·Groceries, Personal 2, Project 안 Work 2). 가린 영역은 두 그림에 같은 사각형을 칠한 사본(`artifacts/m-*-{orig,ours}.png`, `artifacts/mask.mjs`, 좌표는 1080×2205 기준).

| 화면 | 원본 파일 | layout (가림 없음) | pixel (가림 없음) | layout (가림) | pixel (가림) | 가린 영역 | 크게 다른 영역(가림 뒤) |
|---|---|---|---|---|---|---|---|
| 첫 화면 | `harness/reference/01-login.png` | 6.9 | 84.7 | 58.5 | 95.7 | 그림·소개·쪽 점(y350~1550), Google·다른 방법(y1930~) | 아래 가운데 y1710~1980: 원본은 「이메일로 로그인」 단추가 화면 아래(약 84% 높이)에 있고 우리는 화면 가운데(앱 이름 바로 아래). 단추에 편지 아이콘 없음 |
| 이메일 | `s1-01-email.png` | 0.7 | 87.5 | 20.4 | 90.3 | 자판(y1380~) | 원본은 왼쪽 위 「←」 아래 **왼쪽 정렬 제목**(y≈300)·회색으로 채운 칸·높은 「다음」(y630~750). 우리는 **가운데 정렬 제목이 화면 세로 가운데**(y≈950)·테두리 칸·떠 있는 이름표 「이메일」·낮은 「다음」(y1210~1300) |
| 회원가입 | `s1-02-signup-password.png` | 1.6 | 87.0 | 46.0 | 90.5 | 자판, 안내 줄(이메일 글자) | 같은 차이: 원본은 제목·안내·칸·단추가 위쪽 왼쪽 정렬, 우리는 세로 가운데·가운데 정렬. 원본 「회원가입」은 빈 칸에서도 파란(활성) 모양, 우리는 비활성 회색(Q81 규칙대로) |
| 메뉴 | `02-menu.png` | 22.1 | 83.5 | **73.2** | 98.1 | 머리(사진·이메일·Verify·검색·알림), 오른쪽 어둡게 가린 목록, 작업·환영합니다 줄, 스마트 목록 설정 아이콘 | 줄 순서·개수·강조·「추가」 같음, 줄 높이 같음(121px). 점수를 낮춘 것: ① 머리 줄이 낮아 첫 줄(오늘)부터 모든 줄이 **약 46px(17.5dp) 위로** 올라감(y180~990) ② 글자가 원본보다 굵고 큼(Noto Sans KR 700) ③ 아이콘 모양(Material, 예외 「다른 값」) ④ 오늘 개수 0 vs 2(데이터: 원본은 오늘 날짜 할 일이 있음, 이번 범위 밖) |
| 기본함 | `03-inbox.png` | 24.7 | 97.1 | 64.6 | 98.6 | 체크 상자·날짜 글자·노트 아이콘·⋮·아래 탭 막대, 우리 임시 수정·삭제 단추 | ☰·제목·파란 「+」 같음. 다른 것: 카드 모양 묶음 없음(4A-2 예외), 행 세로 위치가 약 30px 위, 「+」 위치(원본은 탭 막대 위) |
| 빠른 추가 | `10-quickadd-empty.png` | 15.0 | 12.0 | 15.9 | 42.5 | 아이콘 줄·자판(y1270~) | 웹에는 자판이 없어 시트가 화면 맨 아래에 붙고(원본은 자판 위), 그래서 가린 영역 밖에 시트가 거의 없다 — 이 화면의 점수는 판정에 쓰지 않는다. 힌트 「무엇을 하고 싶으신가요?」·시트 모서리·흐린 바탕은 같다. 우리만 빈 칸에서 보내기 단추가 보임 |

- 생성자 자체 측정(02-menu 배치 27.5 / 픽셀 83.6, 마스크 없음, 위젯 렌더)과 비교: 실제 웹 앱·가림 없음은 22.1 / 83.5 로 비슷하고, 예외 영역을 가리면 73.2 / 98.1 이다. 75 미만의 남은 원인은 위 ①(머리 높이로 줄 전체가 위로 밀림)과 ②(글자 굵기·크기)다.

## 계약 기준
| # | 기준 | 방식 | 결과 | 근거 |
|---|---|---|---|---|
| A1 | analyze 0, VM·Chrome 통과, 새 이름 § | 자동 | 통과 | `sprint-4A-1.sh` A1 |
| A2 | 새 패키지 0(글꼴 절만), .env 0, 비밀 키 0, sweep 0 | 자동 | 통과 | `sprint-4A-1.sh` A2 |
| A3 | 정책 상수 § ·표시, 값 재기입 0, 원본 화면 근거 표시 꼴 | 자동 | **실패** | 상수 4개·재기입 0 은 맞음. `screen_strings.dart` 의 `[원본]`·`[원본 캡처 …]`·`[원본 용어 …]` 12곳이 계약 A3 의 `[확인: 원본 화면]` 꼴이 아님 |
| A4 | 모든 브라우저 검사 pageerror 0 | 자동 | 통과 | `sprint-4A-1.mjs` A4, 개편한 4개 스크립트 PE 0 |
| A5 | db-test-remote 전부 통과 | 자동 | 통과 | H3 사람 실행 686/0 (평가자는 H3 전 diff 확인, 계약 맨 아래) |
| A6 | anon `email_exists` 값·본문 | 자동 | 통과 | FULL A6 |
| A7 | 새 계정 display_name·smartListVisibility·기본함 1 | 자동 | 통과 | FULL A7 |
| A8 | 가입 흐름, 「←」 이메일 유지 | 자동 | 통과 | FULL A8 |
| A9 | 길이·「다음」 경계, 이메일 정리 | 자동(위젯) | 통과 | `sprint-4A-1.sh` A9 |
| A10 | 그 사이 가입 → 「이미 가입된 이메일입니다.」, 로그인 안 됨 | 자동 | 통과 | FULL A10 |
| A11 | 틀린 비밀번호 문구, REST 응답 같음 | 자동 | 통과 | 기본 A11 (없는 이메일·틀린 비밀번호 모두 400 `invalid_credentials`) |
| A11b | 끊김·429 SDK 오류, 가입 거절 안내 | 자동(위젯) | 통과 | `sprint-4A-1.sh` A11b |
| A12 | email_exists 막음 → 이메일 화면 + 오류 | 자동 | 통과 | 기본 A12 |
| A13 | 비밀번호 찾기 → 요청·안내 | 자동 | 통과 | 기본 A13 (요청 1번 가로채 200, `redirect_to=…/reset-password`) |
| A13b | 없는 이메일 recover 200, 같은 안내(위젯) | 자동 | 통과 | FULL A13b + `sprint-4A-1.sh` A13b |
| A14 | /reset-password 네 갈래 | 자동 | 통과 | 기본 A14 (가)(나)(다), `sprint-4A-1.sh` A14 (라). N2(「목록으로」↔「로그인으로」 뒤바뀜 없음) 확인 |
| A15 | 실제 메일 링크 → 새 비밀번호 → 로그인(웹·안드로이드) | 직접 | **확인 불가 (H5 대기)** | 사람 일, 아래 「사람이 할 일」 |
| A16 | 로그아웃 → 첫 화면, 새로고침, 갱신 토큰 거절, 다른 브라우저 유지 | 자동 | 통과 | 기본 A16 (400 `refresh_token_not_found`) |
| A16b | 작업 취소 한 번(단위), 안드로이드 jobscheduler | 자동 | 통과 | 단위 2개 + 기기: 로그아웃 전 이 앱 WorkManager 작업 1개 → 뒤 0개 |
| A17 | 만료 토큰 새로고침 → 목록, 추가 저장 | 자동 | 통과 | 기본 A17 (갱신 요청 1번) |
| A18 | rest 막고 로그인 → 실패 안내·다시 시도·「+」 꺼짐·설정/로그아웃 됨 → 복구 | 자동 | 통과 | 기본 A18 |
| A19 | 모두 막음(만료 토큰 포함) 새로고침 → 제목 보임 | 자동 | 통과 | 기본 A19 |
| A20 | 끝나지 않는 당겨오기 + 로컬 → 그려짐, `main()` await 수 = BASE | 자동 | **실패** | 위젯 테스트는 통과, await 수 2 ≠ BASE 1 (`app/lib/main.dart` 23행 `await disableBrowserContextMenu();`) |
| A21 | 500·599 서랍+아래 시트, 600·900·1400 고정 메뉴+가운데, 겹침·잘림 없음 | 자동 | 통과 | 기본 A21 + 위젯 5개, 화면 `artifacts/sprint-4A-1-a21-*.png` |
| A22 | 메뉴 줄 오른쪽 클릭 메뉴, N, 칸 안의 n | 자동 | 통과 | 기본 A22 |
| A23 | 메뉴 순서, 세 줄 없음, 새 계정 숨김, 누르면 그 목록·강조 | 자동 | 통과 | 기본 A23 + FULL A23-new |
| A23b | 줄 개수 | 자동 | 통과 | 기본 A23b (Personal 3·Work 1·폴더 1·태그 1) |
| A23c | 숨김·자동+빈 특수 목록 고정 열기 → 기본함 내용 | 자동(위젯) | 통과 | `sprint-4A-1.sh` A23c |
| A24 | 일반 목록 4개 구분선 없음, 폴더 안 하나 더(5개) 있음 | 자동 | **실패** | 폴더 없는 4개 → 0px(없음), **3개 + 폴더 안 1개(4개) → 9px(있음)**, 5개 → 9px. 화면 `artifacts/sprint-4A-1-a24-{plain4,4,5}.png` |
| A25 | 고정·고정 취소·두 번째 브라우저·목록·폴더·태그·지운 대상 | 자동 | 통과 | 기본 A25 |
| A26 | 새로 만들기 목록·태그, 이름 창, 숨김(위젯), (N3·Q-a) 서버 거절 | 자동 | **실패** | 만들기·숨김·앞뒤 공백 정리는 통과. **서버 거절(목록 한도 9) 때 유령 줄이 남고 「저장 오류」가 아님** (`artifacts/sprint-4A-1-a26.png`, 아래 필수 수정 4) |
| A55 | 원본 조건 화면 비교, 구성 요소(제목·줄 순서·문구·단추 위치) | 직접 | **실패** | 위 표. 메뉴·기본함·빠른 추가의 구성은 맞지만 첫 화면·이메일·회원가입의 제목·단추 위치가 다르다 |
| A56 | 세 폭 겹침·잘림, 빈 목록·긴 제목·100개 스크롤, 막다른 단추 없음 | 직접 | 통과 | 500·900·1400 화면(`sprint-4A-1-a21-*.png`)에서 긴 제목은 줄바꿈되고 잘림·겹침 없음. 빈 목록은 제목과 「+」만(`artifacts/a56-empty-{1280,411}.png`). 「전체」에 100개(목록 둘에 50개씩): 1280·411 모두 휠로 1.4초 안에 마지막 줄까지(`a56-all-{top,bottom}-*.png`), 예외 0. 「준비 중」 글자 0(`app/lib`, `lib/dev` 제외), 메뉴 머리 톱니·태그 펼침·「추가」 모두 반응 |
| A57 | 안드로이드 빌드·스모크 | 자동+직접 | 통과 | `flutter build apk --debug --dart-define-from-file=.env.test` 성공(`artifacts/sprint-4A-1-apk.log`), `sprint-4A-1-android.sh` 7장 2~7 모두 OK, 가로 화면 고정 메뉴는 화면으로도 확인(`artifacts/sprint-4A-1-android-landscape.png`) |
| A58 | 안드로이드 입력 칸 content-desc | 자동 | 통과 | 이메일 「로그인 이메일」, 비밀번호 「로그인 비밀번호」, 가입 「가입 비밀번호」 |
| A59 | 10.4 파일·마커·테스트 이름 | 자동 | 통과 | `sprint-4A-1.sh` A59 |
| A60 | 안드로이드 오프라인 동기화 회귀 B12~B14 | 자동 | 통과 | `SPRINT3B_ANDROID=1 SPRINT3B_RUN=4A1-a60 bash sprint-3B-android.sh` 종료 0: E0~E7 환경 PASS, B12(로컬 174ms)·B13(서버 T0+363ms, W 로컬 T0+792ms)·B13(보류 없음)·B14·B15 PASS (`artifacts/sprint-4A-1-a60.log`, `sprint-3B-android-4A1-a60-*`). B13 구간에 네트워크 전환 기록이 있었지만 한계 안이라 E11 해당 없음 |

## 안드로이드 (사람 결정 4)
- 에뮬레이터 `Pixel_6a`(emulator-5554). `flutter build apk --debug --dart-define-from-file=.env.test` 성공.
- **`android-login.sh` 첫 실행 출력(그대로)**: `FAIL LOGIN 90초 안에 첫 화면이 뜨지 않음 (확인 불가로 볼 수 있음)` — 원인: 에뮬레이터에 깔린 **다른 앱(원본 앱)의 「응답하지 않음」(ANR) 대화상자**가 포커스를 잡고 있었다(`mCurrentFocus=… Application Not Responding: com.ticktick.task`, 화면 `artifacts/sprint-4A-1-android-loginfail.png`, 우리 앱은 뒤에서 기본함을 보이고 있었다). 환경 문제다. 「앱 닫기」로 그 대화상자만 닫고 한 번 더 돌림 → `SKIP LOGIN 이미 로그인됨`(종료 0). 스크립트는 고치지 않았다. 그 뒤 원본 앱은 실행 전마다 `am force-stop` 만 했다(그 앱을 열거나 읽지 않음).
- 이어서 데이터를 지운 상태에서의 실제 로그인 경로: `sprint-4A-1-android.sh` 안의 `android-login.sh` → `PASS LOGIN 검사용 계정으로 로그인됨`, `sprint-3B-android.sh` E7 도 같은 PASS.
- A58 의 비밀번호 화면 확인에는 이 실행에서 REST 로 가입한 일회용 계정 `harness-s4a1-and-<시각>@example.com` 의 이메일만 쳤다(TEST_EMAIL 값은 치지 않음, H9). 새 계정 합계는 이번 검수 7개.
- 관찰(권장): 가로 화면에서 상태 표시줄 글자가 메뉴 패널 위에 겹쳐 그려진다(`sprint-4A-1-android-landscape.png`, 메뉴 머리는 그 아래라 가리지는 않음).

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 6 | 8 | 문구는 spec·원본과 같다(「로그인 / 회원 가입」, 「{이메일}을(를) 사용하여 가입하세요.」, 「비밀번호 설정: 8~64자」, §7.3 두 문구, 「무엇을 하고 싶으신가요?」, 메뉴 줄 이름·순서). 그러나 로그인 세 화면의 제목·단추 배치가 원본과 다르고(A55), 서버 거절 때 「저장 오류」 대신 「동기화 오류 LIMIT_EXCEEDED」(A26), 구분선 수 규칙이 spec 과 다르다(A24) |
| 명세 추적 | 7 | 8 | 계약 8장 줄 대부분 있음. 「고정 취소」 안내 단정 없음, 구분선 기대값이 spec 과 다름(빠진·다른 줄 2) |
| 동기화 | 8 | 8 | S1~S5, A1~A3(A60), U1~U7, SQL(H3) 모두 통과. 서버 거절 뒤 로컬 유령 줄(A26)은 sync-contract 표 밖이라 기능성에서 감점 |
| 기능성 | 6 | 7 | 로그인·가입·재설정 요청·로그아웃·첫 당겨오기 실패/복구·메뉴·고정·빠른 추가·폭 전환은 끝까지 된다(웹·안드로이드). 막히는 곳: 한도에서 만든 목록이 서버에서 거절돼도 메뉴에 계속 남음(새로고침 뒤에도), `/dev` 확인 화면 인증이 동작하지 않음 |
| 제품 완성도 | 7 | 6 | 「준비 중」·막다른 단추 없음. 새로 만들기는 이름 한 칸(Q-a, 계약 예외). 빈 목록에 안내 없음 |
| 디자인 품질 | 6 | 6 | 메뉴(남색)·기본함·빠른 추가는 원본 분위기와 맞고 하나의 테마로 일관(가림 뒤 메뉴 pixel 98.1, 기본함 98.6). 로그인 세 화면만 가운데 정렬로 원본과 다른 모습. 원본 이름·로고·그림 없음(sweep 0, 앱 이름 「할일앱」) |
| 완성도(craft) | 6 | 6 | 세 폭에서 겹침·잘림 없음, 100개 스크롤 매끄러움. 메뉴 첫 줄이 원본보다 약 17dp 위, 안드로이드 가로에서 상태 표시줄 겹침 |
| 코드 상태 | 6 | 6 | analyze 0·테스트 전부 통과. `/dev` 회귀, `main()` await 하나 늘어남, 웹 이름 칸 접근성 이름 없음 |

합격선 미만: 명세 충실도·명세 추적·기능성 → 실패.

## 필수 수정 (실패 사유)
1. **[`/dev` 확인 화면 회귀]** `app/lib/app/app.dart` `initState` — `services` 가 있으면 `AuthProbeController` 를 만들지 않고 return 해서, `/dev` → 「Supabase 로그인·재설정」 화면이 「연결 값이 없다」를 보인다(`artifacts/probe-dev.png`). 재현: `./init.sh --test` → `http://localhost:8080/dev` → 「Supabase 로그인·재설정」. 기대: 1T 이후처럼 로그인·로그아웃이 되는 확인 화면(계약 10.4 「`/dev` 는 그대로 연다」, `sprint-0-web.mjs` A8·A11f). 고칠 곳: `services` 가 있어도 `/dev` 용 컨트롤러를 만들어 `ProbeHomePage` 에 넘긴다(재설정 링크 결과는 지금처럼 정식 화면으로). 확인: `sprint-0-web.mjs` 6 PASS.
2. **[A20]** `app/lib/main.dart:23` `await disableBrowserContextMenu();` 가 `runApp` 앞 await 를 1 → 2 로 늘렸다(계약 단계 2 「`main()` 의 `runApp` 앞 `await` 는 늘리지 않는다」). `unawaited(...)` 로 부르거나 `runApp` 뒤로 옮긴다. 확인: `sprint-4A-1.sh` A20.
3. **[A24, ITEM-121]** `app/lib/core/rules/list_rules/menu_model.dart:465` → `showListDivider` 가 폴더를 `1 + 안 목록 수` 로 센다(`menu.dart:22`). spec §5.11.12 「**일반 목록**이 5개 이상이면 구분선. 그룹 안의 목록까지 세되」 — 폴더는 일반 목록이 아니다. 재현: 일반 목록 3개 + 폴더(안에 목록 1개)인 계정 → 메뉴에 구분선(`artifacts/sprint-4A-1-a24-4.png`). 기대: 구분선 없음, 폴더 안에 하나 더(5개) → 있음. 스프린트 2 의 단위 테스트 `menu_test.dart` 「그룹 1개 안에 목록 4개 → 구분선」도 spec 과 다른 기대값이라 같이 고친다. 원본이 폴더를 세는 근거가 따로 있다고 보면 고치지 말고 `open-questions.md` 에 적어 사람에게 묻는다(그때 ITEM-121 은 올라가지 못한다). 위젯 테스트에 「3개 + 폴더 안 1개 → 없음」 줄을 더한다.
4. **[A26 서버 거절, ITEM-123, 계약 2회차 Q-a 판정]** 무료 목록 한도(받은편지함 빼고 9개)인 계정에서 「추가」 → 「새로 만들기」 → 「목록」 → 이름 → 「저장」: 서버는 `LIMIT_EXCEEDED` 로 거절(서버 행 0)하는데 메뉴에 「S4A1 넘침」 줄이 남고 **새로고침 뒤에도 남는다**. 화면에는 「동기화 오류 LIMIT_EXCEEDED」(코드 그대로)가 보이고 「저장 오류」 줄이 아니다(`artifacts/sprint-4A-1-a26.png`, `probe7` 재현). 뒤따른 다른 쓰기는 서버에 간다(대기열이 막히지는 않음). 기대(계약 단계 3): 거절되면 지금의 「저장 오류」 줄과 로컬 되돌림 — 만든 목록·태그 줄이 사라진다. 태그 넣기 거절도 같은 경로인지 함께 본다.
5. **[A55, 명세 충실도]** `features/auth/login_screen.dart` 의 첫 화면·이메일·회원가입 화면이 세로 가운데·가운데 정렬이다. 원본(`01-login`·`s1-01-email`·`s1-02-signup-password`, 계약 6장 「만든다」): 이메일·회원가입은 「←」 아래 **위쪽 왼쪽 정렬 제목**, 그 아래 안내·칸·넓은 단추가 위쪽부터 쌓인다. 첫 화면은 「이메일로 로그인」 단추가 화면 아래쪽(약 84% 높이)이고 그 아래에 Google 버튼 자리. 제목·단추 위치를 원본대로 옮긴다(칸의 채운 모양·단추 높이는 권장).
6. **[A3]** `app/lib/app/screen_strings.dart` 의 표시 `[원본]`·`[원본 캡처 …]`·`[원본 용어 …]`(12곳, 3·50·53·56·59·62·65·68·76·103·106·111행)를 계약 A3 의 `[확인: 원본 화면]` 꼴로 바꾼다. spec 문구에서 온 것(예: 76행 `INVALID_CREDENTIALS` 문구는 spec §7.3 「새로 정함」)은 원본 화면 표시가 아니라 § 를 적는다.
7. **[명세 추적]** `test/features/menu/pin_test.dart` 에 「고정 취소」를 누른 뒤 안내 「고정 취소」가 뜨는지(메뉴가 닫힌 뒤의 글자) 단정을 더한다(spec §5.11.12 「풀면 "고정 취소" 메시지」). 3번의 구분선 기대값도 이 항목에 든다.

## 권장 수정
- 새로 만들기 이름 칸의 웹 INPUT 에 접근성 이름이 없다(감싼 노드만 「이름」, INPUT aria-label 없음, 역할 alertdialog). 로그인 칸처럼 INPUT 자체에도 이름을 준다.
- 서버 거절 문구가 코드 그대로(`LIMIT_EXCEEDED`) 보인다. 4A-2 의 한도 문구 때 정리.
- `app/lib/app/auth_link_state.dart` 가 `lib/dev`(`ProbeAuth`)에 기댄다(생성자 메모). 0단계 화면을 지울 때 함께 정리.
- 첫 화면 「이메일로 로그인」 단추에 원본의 편지 아이콘이 없다.

## 확인 필요 (기준·스크립트 쪽)
- `sprint-4A-1.mjs` 는 새 계정이 필요한 기준을 `SPRINT4A1_FULL=1` 로만 돈다(`sprint-1.mjs` 의 `SPRINT1_SIGNUP` 과 같은 방식). `run-all.sh` 에서는 A6·A7·A8·A10·A13b·A23(새 계정)·A24·A26(서버 거절)이 돌지 않는다. 계약 5장은 한 번 실행에 새 계정 4개까지를 허용하지만 run-all 이 스프린트마다 계정을 쌓지 않게 했다. 평가 때는 평가자가 FULL 로 돌린다.
- A11 은 계약 5장의 「A11 용 새 계정」 대신 TEST_EMAIL 로 했다(틀린 비밀번호 화면·REST 비교에 새 계정이 필요 없어 가입 수를 줄였다).
- `sprint-0-android.sh` D1 은 앱 첫 화면이 0단계 확인 화면 모음이라고 가정한다(1T 부터 첫 화면은 로그인). D3a 만 정식 재설정 화면으로 고쳤고 D1 은 손대지 않았다. 이 스크립트는 `SPRINT0_ANDROID=1` 일 때만 돈다.
- 계약 A24 문장(「일반 목록 4개면 구분선 없음, 폴더 안에 하나 더 만들어 5개면 있음」)은 4개 상태에 폴더가 있는지 적지 않았다. 평가자는 ITEM-121 step 2(「그룹 안에 목록을 하나 더」)를 따라 폴더가 이미 있는 4개 상태로 봤다.

## 사람이 할 일 — H5 (ITEM-115 A15, 재설정 메일 2통)
평가자는 여기서 멈췄다. 메일 한도가 시간당 2통이라 **웹 1통과 안드로이드 1통을 한 시간 안에 이어서** 한다. 안드로이드 기기 실행은 이번에 문제없었으므로(A57·A60 통과) 웹 → 안드로이드 순서를 권한다.
1. 준비: `./init.sh --test` 로 앱이 떠 있는지 확인. 에뮬레이터에 이번 빌드(`app/build/app/outputs/flutter-apk/app-debug.apk`)가 깔려 있다. 원본 앱의 ANR 대화상자가 뜨면 닫는다.
2. 웹(1통째): 브라우저에서 `http://localhost:8080` → 「이메일로 로그인」 → 메일 계정(`TEST_EMAIL_MAIL`) → 「다음」 → 「비밀번호 찾기」 → 안내 확인 → 받은 메일의 링크를 **요청한 그 브라우저(같은 프로필)에서** 연다(PKCE 코드 확인값이 그 브라우저의 저장소에 있어서, 다른 브라우저에서 열면 「Code verifier could not be found」 로 끝난다 — A14 (나)에서 본 문구) → 「새 비밀번호 설정」 화면에서 새 비밀번호(8~64자) → 「저장」 → 기본함 → 메뉴 톱니 「설정」 → 「로그아웃」 → 새 비밀번호로 다시 로그인 → 기본함.
3. 안드로이드(2통째, 같은 한 시간 안): 에뮬레이터 앱에서 같은 순서로 「비밀번호 찾기」 → 메일 링크를 **에뮬레이터 안에서** 연다(앱 링크 `io.github.ppnavillera.halilapp://reset-password` 로 앱이 열려야 한다. 호스트 브라우저에서 열면 웹 화면으로 간다) → 새 비밀번호(웹 때와 다른 값 — 같은 비밀번호로는 바꿀 수 없다) → 「저장」 → 로그아웃 → 새 비밀번호로 로그인.
4. 끝나면 `.env.test`(저장소 맨 위)의 메일 계정 비밀번호 값을 **마지막(안드로이드에서 정한) 비밀번호로** 고친다.
5. 결과(각 단계 화면 또는 「됨/안 됨」과 막힌 화면의 문구)를 알려 주면 평가자가 A15 를 판정한다. 그 전까지 ITEM-115 는 올라가지 않는다.

## features.json 변경
- passes → true: **없음.** 스프린트가 실패해서 이번 회차에는 올리지 않는다. 기능 기준으로는 ITEM-113·116·118·119·120 이 웹·안드로이드에서 모두 통과했다(다음 회차에 필수 수정 뒤 회귀만 확인하면 올릴 후보). ITEM-112·114 는 A55(로그인 화면 배치) 수정 대상, ITEM-115 는 H5 대기, ITEM-117 은 A20, ITEM-121 은 A24, ITEM-122 는 명세 추적(고정 취소 안내), ITEM-123 은 A26 서버 거절에 묶여 있다.
