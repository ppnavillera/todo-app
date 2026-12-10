# 스프린트 4A-1 검수

# 3회차 (2026-12-10, generator 수정 2회차 반영) — (가) 웹·정적 단계

## 판정: **진행 중, 사람 대기** — 웹·정적 검수는 모두 통과(2회차 필수 수정 A55 해결). 남은 것: 에뮬레이터 cold boot(사람) → H5(A15, 사람) → 안드로이드 A57·A58·A16b(기기)·A60·입력 구분

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 대상: HEAD `9580067`. 수정 커밋 `75868f5`(fix: 로그인 칸 `hintText`)·`cf52f0a`(style: 메뉴 줄 간격)·`895c1e3`(test)·`9580067`(docs). 앱 코드는 고치지 않았다.
- 앱 실행: `./init.sh --test`(GUARD 통과, 10:40). 검사용 프로젝트만. service role 키·link 변경·원격 명령 없음. 계정 값은 읽거나 출력하지 않았다.
- 호스트 load: 10:40 14.9 → 10:52 11.7 → 10:58 1.9(웹 FULL 끝난 뒤). 시각별 기록은 `artifacts/sprint-4A-1-android-load.log`(준비 스크립트 시험 1줄).
- 새 계정: 웹 3개(FULL 한 번: A8·A10·A24, 계약 5장 상한 4 안). 429 없음. 가입 화면·A55h 화면 찍기는 없는 이메일로 「다음」만 눌렀다(계정 안 만듦).

### 2회차 필수 수정 재확인
| # | 내용 | 확인 방법 | 결과 |
|---|---|---|---|
| 1 | [A55] 로그인 칸 안내 글이 포커스 때 사라짐 | 새 자동 기준 **A55h**(`sprint-4A-1.mjs` 기본 실행, 411×840 ×2.625): 칸 상자의 안내 글 회색 픽셀을 포커스·빈 칸 / 포커스 없음·빈 칸 / 한 글자 넣음(대조)으로 센다 + INPUT `aria-label` + 감싼 노드 이름. 화면을 직접 봄 | **해결.** 이메일: 포커스(자동) 1345 / 포커스 없음 1367 / 한 글자 75, INPUT 「이메일」, 감싼 노드 「로그인 이메일」. 가입: 포커스 4128 / 4077, INPUT 「비밀번호 설정: 8~64자」, 「가입 비밀번호」. 비밀번호: 포커스(자동) 1795 / 1821, INPUT 「비밀번호」, 「로그인 비밀번호」. 화면 `artifacts/sprint-4A-1-a55h-{email,signup,password}-{focused,blurred}.png`(포커스 상태에서 커서와 안내 글이 함께 보임) |
| 1′ | 웹 INPUT 자신의 이름 | 같은 A55h + 평가자 스크립트의 칸 선택(감싼 노드 + INPUT 포커스) | **해결.** `getByRole('textbox', {name})` 이 세 칸 모두 1개. 감싼 노드 선택을 쓰는 스크립트(`sprint-1T/3/3B/4A-1.mjs`·`sync-acceptance.mjs`)도 그대로 통과(아래 회귀) |
| 2 | [안드로이드 입력, 생성자 자체 확인] | 생성자 보고(코드 조사, 기기 확인은 부하로 못 함) | **평가자 확인 대기**(아래 「입력 누락 조사 평가」, (다)~(라) 단계) |

### 새 테스트가 문제를 가려내는지 (명세 추적)
`login_layout_test.dart` 의 새 테스트 2개(「§6 S1 이메일 칸은 자동 포커스 상태에서도 빈 칸에 안내 글 「이메일」이 보이고…」, 「§6 S1 가입·비밀번호 화면도 포커스 상태에서 안내 글…」)를 **수정 전 커밋 `37c7f01` 의 앱 코드**(임시 worktree, 저장소 코드는 건드리지 않음)에 넣어 돌렸다 → 두 테스트 모두 `Expected <1.0> Actual <0.0>` 로 **실패**(`AnimatedOpacity` 의 안내 글 불투명도). 수정 뒤 코드에서는 통과. 구현 결과를 옮겨 적은 테스트가 아니라 결함을 잡는 테스트다. 이름에 § 있음.

### 정적 검사와 단위 테스트 (3회차, 하나씩 차례로)
- `flutter analyze`: 이슈 0 (`artifacts/sprint-4A-1-r3-analyze.log`)
- `flutter test` (VM): **1678 / 0** (`artifacts/sprint-4A-1-r3-vm.log`)
- `flutter test --platform chrome test/core`: **966 / 0**, `TZ=America/New_York` 966 / 0
- 정책 값(`policy-literals.sh`, 후보 83줄 `artifacts/sprint-4A-1-r3-policy.log`): 이번 수정 파일(`login_screen.dart`·`menu_panel.dart`)에 걸린 후보 0. 새 숫자(제목 22, 칸 여백 12, 아이콘 간격 8·14, 「추가」 줄 여백 4, 아이콘 22)는 배치 값이고 `policies.dart` 의 정책 값이 아니다 → **위반 0**. [추정]·[미확인] 새 값 0.
- `flutter build apk --debug --dart-define-from-file=.env.test` HEAD `9580067` 성공(`artifacts/sprint-4A-1-r3-apk.log`, 앱 코드가 `895c1e3` 뒤 그대로라 캐시 빌드 5초). 에뮬레이터 설치는 cold boot 뒤.

### 검증 스크립트 (3회차)
- `sprint-4A-1.mjs` 기본 실행 → **17 PASS / 0 FAIL**(A55h 포함, `artifacts/sprint-4A-1-r3-web-base.log`). `SPRINT4A1_FULL=1` → **26 PASS / 0 FAIL**(A6·A7·A8·A10·A13b·A23-new·A24·A26 서버 거절 두 줄 포함, 페이지 예외 0, `artifacts/sprint-4A-1-r3-web-full.log`).
  - A26 서버 거절: 「저장하지 못했습니다」 줄(접근성 이름 「동기화 안내」), 유령 줄 없음, 서버 행 0, 「동기화 오류」·`LIMIT_EXCEEDED` 글자 0, 새로고침 뒤에도 같음 — 계약에 적은 사람 결정 해석(아래)의 세 조건을 채운다.
  - A24: 폴더 없는 4개 0px, 3 + 폴더 안 1 → 0px, 5개 9px.
- 회귀(`run-all.sh`): 아래 「회귀」.

### 평가자 스크립트 변경 (3회차)
- `sprint-4A-1.mjs`: **A55h** 추가(위). 웹에서 가입 화면은 자동 포커스가 DOM INPUT 으로 가지 않아(아래 권장 1) 그때는 칸을 눌러 포커스를 준 뒤 잰다(자동 여부는 출력). 화면 찍기의 가입 이메일을 원본 캡처와 같은 19자 없는 이메일로(안내가 한 줄이 되게).
- `sprint-4A-1.sh`: 비교 범위 END `37c7f01` → `9580067`.
- 안드로이드(사람 결정 ③·④, 아직 돌리지 않음 — 문법만 `bash -n`·`py_compile` 확인):
  - 새 `sprint-4A-1-android-prep.sh`: `brand.json` 단어로 고른 다른 앱을 `am force-stop`(이름은 적지 않고 개수만, 시스템·자판 패키지 제외), 호스트·에뮬레이터 load 를 `artifacts/sprint-4A-1-android-load.log` 에 덧붙인다. 시험 1번: 다른 앱 1개 멈춤.
  - `sprint-4A-1-android.sh`: 시작 때 준비 스크립트를 부르고, 일회용 이메일·없는 이메일·빠른 추가 제목 입력을 `type_checked`(4글자씩, **칸 값이 친 글과 정확히 같은지** 확인, 최대 3번)로 바꿈. 글자 수가 아니라 값으로 비교한다(`hintText` 뒤 빈 칸의 text 에 안내 글이 섞일 수 있음, 빈 칸 text 도 기록).
  - `sprint-3B-android.sh`(A60): 제목 수정 입력을 같은 방식(4글자씩, 값 확인, 최대 3번)으로. 3번 모두 다르면 기준 실패가 아니라 `EnvStop`(확인 불가)로 멈추도록 B12~B14 의 예외 처리에서 `EnvStop` 을 다시 던진다.
  - 새 `sprint-4A-1-android-input.sh`(앱/환경 구분): **한 번에 보내는** `adb shell input text` 20자(`@` 포함, 계정 아님)를 빠른 추가 칸 ×2 → 로그아웃 → 로그인 이메일 칸 ×2 순서로 치고 매번 시각·load 를 적는다. 판정: 둘 다 그대로 PASS / 이메일 칸만 빠짐 FAIL(앱) / 둘 다 빠짐 확인 불가(환경) / 섞임 확인 불가(다시). 엄격한 번갈아 치기는 빠른 추가(로그인 필요)와 이메일 칸(로그아웃 필요) 사이에 다시 로그인이 끼어 1분 안에 안 되므로 이 순서로 정했다(로그아웃은 몇 초).

## 원본 화면 비교 (3회차, 411×840 ×2.625, 1·2회차와 같은 가림 사각형 `artifacts/mask-rects-r1.txt`)
우리 화면은 이번 FULL 실행의 `captureShots`(10:54~10:55 에 새로 찍음, 파일 시각 확인). 비교 `artifacts/r3-imgdiff.sh` → `r3-imgdiff.txt`, 나란히 본 그림 `artifacts/r3-sbs-{email,signup,menu,menu-bottom,login}.png`(`r3-sbs.py`).

| 화면 | layout 가림 없음 | pixel 가림 없음 | layout (가림) 2회차 → 3회차 | pixel (가림) 2회차 → 3회차 | 남은 차이 (그림을 나란히 보고) |
|---|---|---|---|---|---|
| 첫 화면 `01-login` | 24.7 | 90.8 | 82.3 → **81.9** | 99.5 → **99.5** | 단추 자리·폭 같음, **편지 아이콘 생김**(Material). 단추 글자가 원본보다 조금 큼 |
| 이메일 `s1-01-email` | 9.0 | 93.5 | 82.7 → **78.9** | 99.3 → **98.7** | **칸 안 「이메일」 안내가 원본처럼 보인다**(포커스 상태). 안내 시작 x 같음, 제목 크기 같아짐. 칸이 원본보다 약 4dp 위, 우리만 커서가 그려져 있다(원본 캡처는 커서가 꺼진 순간). 점수가 조금 내려간 것은 안내 글·커서 가장자리가 새로 생긴 몫으로 본다 |
| 회원가입 `s1-02-signup-password` | 14.0 | 88.4 | 63.4 → **65.3** | 91.7 → **94.0** | 이번에는 원본과 같은 길이(19자) 이메일이라 안내가 한 줄 → 칸·단추가 원본 자리. 남은 것: 단추 색(빈 칸이라 옅은 파랑, Q81 — 감점 안 함), 눈 아이콘이 원본보다 진함, 「8~64자」(예외), 웹에서 칸 포커스 없음(권장 1). 생성자 자체 측정 52.7 과 2회차 63.4 의 차이는 이메일 길이(두 줄 안내)였다 |
| 메뉴 `02-menu` | 36.0 | 84.2 | 88.1 → **90.7** | 98.7 → **98.8** | **줄 글자 시작 x 가 원본과 같아짐**(2회차 약 8dp 오른쪽), **「추가」 줄 높이 같아짐**(2회차 약 8dp 위). 남은 것: ① 줄 글자가 원본보다 큼(같은 줄 글자 폭이 원본의 약 1.15~1.25배 — 「기본함」 58 vs 49, 「Personal」 90 vs 71, 반 크기 그림 기준) ② 아이콘 모양·굵기(Material, 예외) ③ 오른쪽 위 톱니 모양 ④ 오늘 개수 0 vs 2(데이터) ⑤ 머리(가림) |

## 계약 A26 해석 (사람 결정 2026-12-10)
계약 `harness/contracts/sprint-4A-1.md` 「평가자 검토」에 「A26 서버 거절 안내의 해석」 단락을 더했다: 「저장 오류」 줄 = 화면 글자 「저장하지 못했습니다」가 보이는 안내 줄, 접근성 이름은 「저장 오류」·「동기화 안내」 어느 쪽이든, 판정 핵심 셋(글자·서버 행 0·유령 줄 없음), 「동기화 오류」·코드 글자가 보이면 실패. 2회차 「확인 필요 1」은 해소로 바꿨다. → **A26 통과(해석 전제 없음)**, ITEM-123 의 막힘이 풀렸다.

## 입력 누락 조사(생성자) 평가
- 생성자 결론 「앱 코드에 글자를 버리는 경로 없음」은 코드로 맞다: 로그인 칸에 `inputFormatters`·`autofillHints`·`maxLength` 없음, 리스너 `_refresh` 는 `setState(() {})` 만 하고 `controller.text`·`selection` 을 다시 쓰지 않는다.
- 다만 「앱이 원인일 수 없다」까지는 아니다. 같은 조건에서 글이 끝까지 들어간 빠른 추가 칸과 다른 점이 셋 있다(입력 시점·부하에 영향을 주는 앱 쪽 후보): ① 이메일 칸은 `keyboardType: emailAddress`(빠른 추가는 기본 글자 자판), ② 글자마다 `setState` 로 로그인 화면 전체를 다시 그린다(빠른 추가는 리스너 없음), ③ `Semantics(container, explicitChildNodes)` 로 감싸 접근성 트리가 글자마다 바뀐다(uiautomator 가 켜 둔 접근성 서비스가 그 변화를 받는다). `autocorrect: false`·`enableSuggestions: true` 도 다르다.
- 기기 확인을 못 한 것은 환경(부하 load 13→31, dump 60초 초과)이라 감점하지 않는다. 앱/환경 판정은 cold boot 뒤 `sprint-4A-1-android-input.sh` 로 한다.

## 직접 조작에서 본 것 (웹)
- 로그인 세 화면: 포커스 상태에서 안내 글·커서가 함께 보인다(위 A55h 그림). 제목 22·안내 시작 x 가 원본과 같다.
- 첫 화면 단추의 편지 아이콘(원본과 같은 자리, 모양은 Material).
- 메뉴: 줄 글자 시작·「추가」 줄 높이 원본과 같음. 글자 크기만 큼.

## 권장 수정 (3회차, 실패 사유 아님)
1. **웹에서 가입 화면에 들어오면 칸에 포커스가 없다.** 이메일 칸에서 Enter 를 눌러도, 「다음」을 눌러도 가입 화면의 DOM 포커스가 `FLUTTER-VIEW` 에 남아(`artifacts/r3-probe-focus.mjs`·`r3-probe-focus2.mjs`, 그림 `r3-probe-signup-enter.png`) 키보드로 바로 비밀번호를 칠 수 없다(칸을 한 번 눌러야 한다). 비밀번호 화면은 A55h 실행에서 자동 포커스됐다(이유는 확인하지 않았다 — 이메일 칸과 같은 자리의 칸이 다시 쓰여 포커스가 남는 것으로 추정). 원본 가입 화면은 자판이 올라온 포커스 상태다. 막히는 곳은 아니므로(칸을 누르면 됨) 완성도에서만 본다. 「뒤로」로 이메일 화면에 돌아와도 같다.
2. 메뉴 줄 글자 크기가 원본보다 약 15~25% 크다(위 표 ①).
3. (이전과 같음) 새로 만들기 이름 칸 INPUT 접근성 이름, 서버 거절 문구 코드 그대로는 4A-2 에서.

## 확인 필요 (3회차)
- 2회차 「확인 필요 1」: 해소(사람 결정).
- 3회차는 A55h 를 기본 실행에 넣어 `run-all.sh` 가 매번 로그인 칸 안내 글을 본다(새 계정 없음).

## 회귀 (`run-all.sh`, 3회차, `SPRINT3B_ANDROID` 등 안드로이드 변수 없이)
- **1번째(11:00~11:21, `artifacts/sprint-4A-1-r3-runall.log`): 종료 1.** GUARD 통과, SWEEP 0, `sprint-3B.sh` B6 하나만 FAIL — VM 1677/1678, 실패 테스트는 「§4.3 Q71 B8 처음 열 때의 경합: … WAL 전환이 busy timeout 안에서 기다렸다 성공한다」(`SqliteException(5) database is locked`, `artifacts/sprint-4A-1-r3-runall1-3B{,-vm.json}.log`). 이 테스트 파일(`test/data/local/wal_concurrency_test.dart`)과 DB 열기 코드(`lib/data/local/`)는 3C 커밋 뒤 바뀌지 않았다(마지막 `0805595`·`acdfdbc`). 같은 파일을 단독으로 5번 → 5번 모두 7/7 통과, 이 회차 처음의 VM 전체 실행도 1678/0. 시간에 기대는 테스트가 부하에서 흔들린 것으로 보고(생성자도 1회차 수정 보고에 같은 현상을 적음) 회귀로 세지 않았다. 다만 회귀 기준은 `run-all.sh` 종료 0 이므로 전체를 다시 돌렸다.
- **2번째(11:24~11:47, `artifacts/sprint-4A-1-r3-runall2.log`): 종료 0.** GUARD 통과, **SWEEP 0건**, FAIL 0. PASS 수: `sprint-0-web.mjs` 6, `sprint-0.sh` 13, `sprint-1.mjs` 30, `sprint-1.sh` 4, `sprint-1T.mjs` 6, `sprint-1T.sh` 11, `sprint-2.sh` 21, `sprint-3.mjs` 10, `sprint-3.sh` 40, `sprint-3B.mjs` 6, `sprint-3B.sh` 20, `sprint-3C.sh` 18, `sprint-4A-1.mjs` 17(2회차 16 + A55h), `sprint-4A-1.sh` 13, `sync-acceptance.mjs` 7 — 2회차와 같다(+A55h). 안드로이드 스크립트 5개(`sprint-0/3B/3C/4A-1-android*`)·`sprint-3B-b18.sh` 는 SKIP(통과 근거 아님). 페이지 예외: 모든 브라우저 검사 0.
- 1회차 필수 수정 1~7 회귀 없음: `/dev`(`sprint-0-web.mjs` 6/0), A20·A3·A2(`sprint-4A-1.sh` 13/0), A24·A26(FULL), 명세 추적(VM 1678/0).
- **확인 필요**: `wal_concurrency_test` 「처음 열 때의 경합」은 부하에서 가끔 실패한다(이번 1/2). 3C 의 테스트라 이번 스프린트 실패로 세지 않지만, 고칠지(기다림 상한·재시도)는 사람·생성자가 정한다.

### 동기화 (3회차, 웹·단위)
| 수단 | 시나리오 | 결과 | 근거 |
|---|---|---|---|
| E2E | S1~S5 | PASS | S1 B 반영 1576ms, S2 B 로컬 157ms·A 반영 1957ms, S3 복구 뒤 반영, S4 C 토큰 0행·프레임 누출 0, S5 새 컨텍스트 2ms (`run-all-sync-acceptance.mjs.log`, 2번째 run-all) |
| 단위 | U1~U7 | PASS | `sprint-3.sh`·`sprint-3B.sh`·`sprint-3C.sh`(2번째 run-all) |
| 에뮬레이터 | A1~A3 (A60) | **대기** (cold boot 뒤) | |
| SQL | — | 수정 2회차에 `supabase/` 변경 0 | `git diff 37c7f01..9580067 --stat` (app/lib 두 파일, 테스트 한 파일뿐) |
- 명세 일치: 수정 커밋에 마이그레이션·drift 열·RLS 변경 0 → 불일치 0. 보안(S4) 다른 사용자 토큰 REST 0행.

### 품질 점수 (3회차 중간, 안드로이드·H5 전 — 최종 아님)
| 기준 | 지금 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 8 | 8 | 로그인 세 화면이 원본과 같은 구성·문구(포커스 상태 안내 글 포함), 메뉴 글자 시작·「추가」 줄 위치 맞음. 메뉴 글자 크기만 큼 |
| 명세 추적 | 8 | 8 | 새 테스트가 수정 전 코드에서 실패함을 확인, § 누락 0, 빠진 줄 0 |
| 동기화 | 7 | 8 | 웹 S1~S5·U1~U7 통과, A60 아직(확인 불가면 8 미만) |
| 기능성 | 7 | 7 | 웹 흐름 모두 끝까지. 안드로이드 입력은 미확인 |
| 제품 완성도 | 7 | 6 | 변화 없음 |
| 디자인 품질 | 7 | 6 | 변화 없음, 편지 아이콘 |
| 완성도(craft) | 7 | 6 | 메뉴 간격·「추가」 줄 맞음. 웹 가입 화면 자동 포커스 없음(권장 1), 메뉴 글자 큼 |
| 코드 상태 | 7 | 6 | analyze 0, 테스트 통과, 웹 INPUT 이름 돌아옴 |

## (다) cold boot 뒤 (18:01~, 사람이 cold boot 를 끝냈다고 알림)
- 첫 adb 확인(18:01:28): 에뮬레이터 부팅 완료·기기 uptime 14분, 포커스 창은 홈 화면(런처). **원본 앱의 「응답하지 않음」 창 없음**(창 제목으로 확인, `artifacts/r3-coldboot-first.png`). 호스트 load 12.45, 에뮬레이터 load 0.36.
- HEAD 빌드 APK(`9580067` 코드, 그 뒤 앱 변경 0) `adb install -r` Success. 준비 스크립트: 다른 앱 1개 force-stop, 호스트 load 10.77, 에뮬레이터 0.67(`artifacts/sprint-4A-1-android-load.log`).
- **앱/환경 구분(`sprint-4A-1-android-input.sh`, 18:01~18:04)**: `android-login.sh` → `PASS LOGIN 검사용 계정으로 로그인됨`. 한 번에 보내는 20자 `qzprobe1@example.com`: 빠른 추가 칸 1(+0.0s)·2(+16.2s), 로그인 이메일 칸 1(+39.5s)·2(+48.5s) **네 번 모두 20/20 같은 값**, 처음~끝 53초(1분 안). 호스트 load 10.5→7.5, 에뮬레이터 load 3.4→2.6. → `PASS INPUT … 입력 누락 없음`(`artifacts/sprint-4A-1-android-input.log`). cold boot 뒤 낮은 에뮬레이터 부하에서 로그인 칸도 글자를 잃지 않으므로, 2회차의 입력 누락은 **앱 실패가 아니라 환경(에뮬레이터 고부하)** 쪽으로 판정한다. 생성자 조사 결론과 맞다.
- H5 전 점검: (1) 웹 `http://localhost:8080` HTTP 200, 새 브라우저 탭에서 「이메일로 로그인」 첫 화면이 그려짐·페이지 예외 0(`artifacts/r3-h5pre-web-landing.png`). (2) 안드로이드 `pm clear` 뒤 앱 실행 → 첫 화면 「이메일로 로그인」(`artifacts/r3-h5pre-android-landing.png`). (3) 재설정 앱 링크: `dumpsys package` 에 scheme `io.github.ppnavillera.halilapp`·authority `reset-password` 등록, `resolve-activity`(VIEW·BROWSABLE, `…://reset-password?code=x`) → 우리 앱 `.MainActivity`. **세 가지 모두 통과 → H5 를 사람에게 요청했다(18:07 무렵).**

## 남은 단계 (사람 결정 ④ 순서)
- **(나) 지금 멈춤**: 사람이 에뮬레이터 `Pixel_6a` 를 **cold boot** 한다(원본 앱의 「응답하지 않음」 창이 뜨면 닫는다). 끝났다고 알려 주면 이어 간다.
- (다) cold boot 뒤: 평가자가 HEAD APK 설치 → 준비 스크립트(force-stop·load) → **바로 `sprint-4A-1-android-input.sh`(앱/환경 구분, cold boot 직후라야 근거가 된다. 메일을 쓰지 않고 로그아웃 상태로 끝나 H5 시작 상태와 맞다)** → H5 전 점검(웹 200·첫 화면, 안드로이드 `pm clear` 뒤 첫 화면, 재설정 앱 링크 등록) → H5 를 **웹 → 안드로이드 순서로 한 번에, 한 시간 안에**(2회차 「H5 이어가기」 순서). 그때 사람 일을 한 번에 알리고 멈춘다.
- (라) H5 완료 뒤: A15 반영 → `sprint-4A-1-android-input.sh`(앱/환경 구분) → `sprint-4A-1-android.sh`(A58·A57·A16b) → `SPRINT3B_ANDROID=1 SPRINT3B_RUN=4A1-r3-a60 bash sprint-3B-android.sh`(A60). 로그인은 `android-login.sh` 로만. 같은 환경 문제 2회 연속이면 멈춘다.
- (마) sweep 0건(특히 `sprint-3B-android.sh` 끝정리 가림), 판정, `features.json`.

## features.json (3회차, 지금)
- passes 변경: **없음**(판정 전). 웹·정적 기준으로 모두 확인된 것: ITEM-112·113·114·116·117·119·120·121·122·123. 남은 것: ITEM-115(A15, H5), ITEM-118(안드로이드 가로 A57), 그리고 안드로이드 기준(A57·A58·A60)이 걸린 항목 전체(ITEM-112·114·116 의 안드로이드 step 포함)와 동기화 점수(A60).

---

# 2회차 (2026-12-10, generator 수정 1회차 반영)

## 판정: 실패 (수정 필요) — 1회차 필수 수정 1~7 은 모두 해결. 새 필수 수정 1건(로그인 칸 안내 글이 포커스 때 사라짐, A55). 안드로이드 A57·A58·A16b(기기)·A60 은 확인 불가(환경), A15 는 H5 대기

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 대상: HEAD `37c7f01`. 수정 커밋 `0ee21e0`·`8b24930`·`e47e02c`·`e825787`·`f1793ca`·`ed97664`·`1e9bc0d`·`c0b56b3` (그 뒤 `37c7f01` 진행 기록). 앱 코드는 고치지 않았다.
- 앱 실행: `./init.sh --test`(GUARD 통과). 검사용 프로젝트만 썼다. service role 키·link 변경·원격 명령 없음. 계정 값은 읽거나 출력하지 않았다.
- 새 계정: 웹 4개(첫 FULL 실행 A8·A10·A24 3개 + A24 묶음 다시 1개, 각 실행 3개·1개로 계약 5장 상한 4 안), 안드로이드 일회용 2개(A58). 429 없음.

### 2회차 실패 사유
1. **[A55, 새로]** 로그인 칸의 안내 글(「이메일」, 「비밀번호」, 「비밀번호 설정: 8~64자」)이 칸에 포커스가 있으면 보이지 않는다. 원본은 자판이 올라온(포커스된) 상태에서도 빈 칸에 안내 글이 보인다(`harness/reference/s1-01-email.png`·`s1-02-signup-password.png`). 우리 앱은 화면이 열리면 칸이 자동 포커스되므로 이메일 화면·비밀번호 화면에 들어서는 순간 빈 회색 칸만 보인다. 웹 411×840: `artifacts/probe-hint-focused.png`(포커스: 안내 없음) ↔ `probe-hint-blurred.png`(다른 곳을 누르면 「이메일」 나타남). 안드로이드: `artifacts/r2-android-try1/sprint-4A-1-android-password.png`(비밀번호 화면, 자판 위, 칸 비었는데 안내 없음). 원인: `app/lib/features/auth/login_screen.dart` `_field` 가 `labelText` + `FloatingLabelBehavior.never` 를 쓴다(이름표는 포커스되면 숨는다). 같은 원인으로 웹 INPUT 자신의 접근성 이름이 없어졌다(1회차에는 INPUT 이름 「이메일」·「비밀번호」가 있었다. 지금은 감싼 노드 「로그인 이메일」만, `artifacts/probe-email.mjs` 출력의 ariaSnapshot `group "로그인 이메일": - textbox`).
   - 원본 화면과 같은 상태에서 구성 요소의 **문구**가 다르므로 A55 「예외를 뺀 구성 요소(제목·줄 순서·문구·단추 위치)가 원본과 같다」를 채우지 못한다.
   - 고칠 곳(제안): 안내를 `hintText` 로(빈 칸이면 포커스와 관계없이 보인다). 확인: 411×840 에서 「이메일로 로그인」 직후(포커스 상태) 칸 안에 「이메일」이 보이는지, 비밀번호·가입 화면도 같은지.

### 1회차 필수 수정 1~7 재확인
| # | 내용 | 재현 방법 | 결과 |
|---|---|---|---|
| 1 | `/dev` 회귀 | `PLAYWRIGHT_BROWSERS_PATH=0 node harness/checks/sprint-0-web.mjs` | **해결.** A14·A8·A16·A9·PE·A11f **6 PASS / 0 FAIL** (`artifacts/sprint-4A-1-r2-s0web.log`). 첫 실행은 A8 FAIL 이었는데 원인은 평가자 스크립트다: 1회차 개편 때 A9 (d) 를 정식 재설정 화면으로 바꾸면서 그 화면(「로그아웃」 없음)에서 「로그아웃」을 누르게 남겨 두었다(1회차에는 앱 회귀로 그 앞에서 멈춰 드러나지 않음). `/dev` 로 돌아가 같은 세션이 보이는지 확인한 뒤 거기서 로그아웃하도록 고쳤다(판정 조건은 그대로) |
| 2 | A20 runApp 앞 await | `sprint-4A-1.sh` A20 | **해결.** await 1개 = BASE 1개. `unawaited(disableBrowserContextMenu())`, 안드로이드 쪽은 빈 `async {}` 스텁이라 잡히지 않은 오류 없음 |
| 3 | A24 구분선 | FULL A24 (새 계정, REST 준비) | **해결.** 일반 목록 4개(폴더 없음) 0px, **3개 + 폴더 안 1개 0px(없음)**, 폴더 안 하나 더(5개) 9px(있음) (`artifacts/sprint-4A-1-a24-{plain4,4,5}.png`). spec §5.11.12 「일반 목록이 5개 이상 … 그룹 안의 목록까지 세되」와 같다 |
| 4 | A26 서버 거절 | FULL A26 두 줄(평가자가 2회차에 늘림) | **해결.** (목록) 무료 한도 9개에서 이름 창으로 하나 더 → 「저장하지 못했습니다」 줄, 메뉴 유령 줄 없음, 서버 행 0, 「동기화 오류」·`LIMIT_EXCEEDED` 글자 0, **새로고침 뒤에도** 유령 줄·코드 글자 0, 411 서랍을 연 채 거절 → 서랍 안 토스트 「저장하지 못했습니다」·유령 줄 없음 (`artifacts/sprint-4A-1-a26-reject{,-reload,-narrow}.png`). (태그) 서버에 태그 수 한도가 없어(마이그레이션에 `max_lists` 만) 「태그 한도 초과」는 재현할 수 없다. 대신 실제로 나는 거절인 대소문자만 다른 같은 이름(서버 「S4A1Dup」, 화면 「s4a1dup」, 유일 인덱스)을 시험: 저장 직후·새로고침 뒤 태그 줄 하나(서버 이름), 서버 1행, 오류 글자 0. N3: 「  s4a1sp  」 → 서버 `s4a1sp`, 공백만 → 창이 닫히지 않고 서버 태그 수 그대로 (`artifacts/sprint-4A-1-a26-tag-{dup,trim}.png`, `sprint-4A-1-r2-web-a24.log`) |
| 5 | A55 로그인 배치 | 411×840 ×2.625 화면, 1회차와 같은 가림 사각형(`artifacts/mask-rects-r1.txt`) | **배치는 해결, 새 문제 남음(위 실패 사유 1).** 아래 「원본 화면 비교」 |
| 6 | A3 표시 | `sprint-4A-1.sh` A3 | **해결.** `[확인: 원본 화면]` 꼴만, spec §7.3 문구는 `[새로 정함: spec §7.3]` |
| 7 | 명세 추적 | 테스트 diff 읽기 + VM 실행 | **해결.** `pin_test.dart` 「고정 취소로 풀면 메뉴가 닫힌 뒤 「고정 취소」 안내가 뜨고 잠시 뒤 사라진다」, `menu_test.dart` 기대값을 spec 대로(그룹 안 4개 → 없음, 5개 → 있음, 3 + 그룹 안 1 → 없음), `menu_counts_test`·`menu_lines_test` 에 「3개 + 폴더 안 1 → 없음」. 약점(차단 아님): 새 `pin_test` 는 누른 뒤 「고정 취소」를 `findsOneWidget` 로만 세어 팝업 항목인지 안내인지 글자로는 가르지 않는다. 팝업이 닫히는 시간(600ms)을 지난 뒤 세고 3초 뒤 `findsNothing` 이라 안내로 볼 수 있다 |

### 이견·판단 평가
- **가입 화면 빈 칸의 단추(Q81 따름)**: Q81 은 결정됨(2026-12-09)이고 계약 A9 가 「8~64자일 때만 활성」이다. 원본의 빈 칸 활성 단추와 다른 것은 감점하지 않는다.
- **A26 되돌림은 `lists`·`tags` 에만**: 계약 단계 3·Q-a 범위(메뉴의 새로 만들기)와 맞다. 그 밖의 `insert_row`(`list_groups` 등)는 Q28 대로 failed — `rpc_queue_test` 「§8.1 Q28 insert_row: 400 VALIDATION 은 failed …」 통과로 확인.
- **Q28 영구 오류 분류(코드 문자열이 아닌 23514 등은 일시 오류)**: 태그 이름을 다듬고 빈 이름을 막아 지금 경로에서는 그 거절에 닿지 않는 것을 화면으로 확인했다(N3 위). 동의한다. 다만 서버가 코드 없이 거절하는 새 경로가 생기면 유령 줄이 다시 남을 수 있으니 4A-2 한도·중복 처리 때 다시 본다.
- **되돌림 안내의 접근성 이름**: 화면 글자는 「저장 오류」 줄과 같은 「저장하지 못했습니다」이지만, 나오는 줄은 기존 되돌림 안내(Q61·Q62, 접근성 이름 「동기화 안내」)다. 1회차 평가자 스크립트는 이름 「저장 오류」만 찾아 첫 실행에서 FAIL 했고, 2회차에 어느 이름이든 글자 「저장하지 못했습니다」가 보이면 되게 바꿨다(아래 「확인 필요」 1).

## 정적 검사와 단위 테스트 (2회차)
- `flutter analyze`: 이슈 0 (`artifacts/sprint-4A-1-r2-analyze.log`)
- `flutter test` (VM): **PASS 1676 / FAIL 0**, 전체 이름(그룹 포함)에 § 없는 것 0 (`artifacts/sprint-4A-1-r2-vm.log`, `vm-names-r2.txt`)
- `flutter test --platform chrome test/core`: **966 / 0**, `TZ=America/New_York` 같은 명령 966 / 0
- 정책 값 검사(`policy-literals.sh`, 후보 82): 이번 수정 커밋이 바꾼 `app/lib` 파일에 걸린 후보는 `menu.dart:8 dividerListCount = 5` 하나(1회차와 같은 판단: spec §5.11.12 [확인] 값, `conflictRetryMax=5` 와 우연히 같음) → **위반 0**. 수정 diff 에 [추정]·[미확인] 새 값 0. 새 숫자(머리 여백 25, 글자 16·15)는 정책 값이 아니다.
- 코드 교환이 두 번 일어나지 않는지(`/dev` 컨트롤러를 정식 앱에서도 만들게 된 뒤, H5 전 위험 확인): 저장소에 가짜 코드 확인값을 넣고 `/reset-password?code=<가짜>` 를 열어 `/auth/v1/token` 요청을 셌다 → `grant_type=pkce` **1번**, 화면은 정식 재설정 화면의 실패 안내와 「로그인으로」, 페이지 예외 0 (`artifacts/pkce-count.mjs`·`pkce-count.png`). 메일은 보내지 않았다.

## 명세 추적 대조 (2회차, 1회차 표에서 바뀐 줄만)
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| §5.11.12 구분선 | 「일반 목록이 5개 이상」, 그룹 안 목록까지 셈(그룹 자신은 안 셈) | `core/rules/list_rules/menu_test.dart`(3 + 그룹 안 1 → 없음, 3 + 그룹 안 2 → 있음, 그룹 안 4 → 없음, 그룹 안 5 → 있음), `menu_counts_test.dart`, `features/menu/menu_lines_test.dart` | 있음 (1회차 「값 다름」 해소) |
| §5.11.12 고정 | 풀면 「고정 취소」 메시지 | `features/menu/pin_test.dart` 새 테스트 | 있음 |
| Q-a·00 §8.1 | 새로 만들기 거절 → 로컬 행·대기열 정리, 안내 한 번, 뒤 쓰기 계속, 네트워크 오류는 보류 | `data/sync/insert_row_rejected_test.dart`, `features/menu/create_menu_test.dart`(넓은 화면 목록·태그, 서랍) | 있음 |
| 빠진 줄 | — | — | 0 |

## 검증 스크립트 (2회차)
- `sprint-4A-1.sh` → **13 PASS / 0 FAIL** (`artifacts/sprint-4A-1-r2-sh.log`). 비교 범위 END 를 `5341745` → `37c7f01` 로 바꿨다(수정 커밋의 새 패키지·.env·비밀 꼴도 보게).
- `sprint-4A-1.mjs` `SPRINT4A1_FULL=1` → 24 PASS / 1 FAIL(A26 서버 거절: 위 「접근성 이름」 판단으로 스크립트가 찾는 이름을 넓힌 뒤 다시) (`artifacts/sprint-4A-1-r2-web-full-try1.log`), `SPRINT4A1_FULL=1 SPRINT4A1_FULL_ONLY=A24` → **19 PASS / 0 FAIL** (기본 기준 전부 + A24 + A26 세 줄, `artifacts/sprint-4A-1-r2-web-a24.log`). 두 실행 합쳐 A4·A6~A8·A10~A14·A13b·A16~A19·A21~A26·A23b·A23-new 모두 PASS, 페이지 예외 0.
- `sprint-0-web.mjs` → 6 PASS / 0 FAIL (위 1번).

### 평가자 스크립트 변경 (2회차)
- 로그인 칸 선택: 2회차 앱에서 웹 INPUT 자신의 이름(「이메일」·「비밀번호」·「비밀번호 설정: 8~64자」)이 없어져 이름으로 찾던 회귀 스크립트가 모두 「입력칸 "이메일" 에 포커스가 가지 않음」으로 멈췄다(`sprint-4A-1-r2-web-full.log` 첫 실행 A11·A0). 계약 3장의 칸 이름(감싼 노드 「로그인 이메일」·「로그인 비밀번호」·「가입 비밀번호」)으로 찾고, 포커스 확인은 「aria-label 이 같거나 **포커스가 그 INPUT 자체**」로 바꿨다: `sprint-4A-1.mjs`·`sprint-1T.mjs`·`sprint-3.mjs`·`sprint-3B.mjs`·`sync-acceptance.mjs`. 판정 조건은 그대로다(친 글이 칸 값과 같아야 하는 확인도 그대로). INPUT 이름이 없어진 것 자체는 위 실패 사유 1 에 넣었다.
- `sprint-0-web.mjs`: 위 1번(로그아웃을 `/dev` 화면에서).
- `sprint-4A-1.sh`: END = `37c7f01`.
- `sprint-4A-1.mjs` A26: 새로고침 뒤 확인, 「동기화 오류」·코드 글자 0, 411 서랍 거절, 태그 대소문자 중복·앞뒤 공백·공백만을 더함. 오류 줄은 글자 「저장하지 못했습니다」를 이름 「저장 오류」 또는 「동기화 안내」 줄에서 찾는다(어느 쪽인지 출력).
- `sprint-3B-android.sh`: 끝정리에서 이 실행이 만든 글 산출물의 다른 앱 이름을 가린다(아래 sweep).

### 회귀 (`run-all.sh`, 2회차, `artifacts/sprint-4A-1-r2-runall.log`, 스크립트별 `artifacts/run-all-*.log`)
- GUARD 통과, **SWEEP 0건, 종료 0**. 페이지 예외: 모든 브라우저 검사에서 0.
- N4(개편 전후 PASS 수): `sprint-0-web.mjs` 6(1회차 3 PASS/3 FAIL → 6/0), `sprint-0.sh` 13, `sprint-1.mjs` 30, `sprint-1.sh` 4, `sprint-1T.mjs` 6, `sprint-1T.sh` 11, `sprint-2.sh` 21, `sprint-3.mjs` 10, `sprint-3.sh` 40, `sprint-3B.mjs` 6, `sprint-3B.sh` 20, `sprint-3C.sh` 18, `sprint-4A-1.mjs` 16(기본 실행), `sprint-4A-1.sh` 13(1회차 11 PASS/2 FAIL), `sync-acceptance.mjs` 7. 선택자를 바꾼 네 스크립트(`sprint-1T.mjs`·`sprint-3.mjs`·`sprint-3B.mjs`·`sync-acceptance.mjs`)와 `sprint-0-web.mjs` 모두 계약 기준선(`4A-contract-runall.log`)·1회차 개편 뒤 개수와 같다. 안드로이드 3개·`sprint-3B-b18.sh` 는 SKIP(통과 근거 아님).

### 동기화 (2회차)
| 수단 | 시나리오 | 결과 | 근거 |
|---|---|---|---|
| E2E | S1~S5 | PASS | S1 B 반영 1579ms, S2 B 로컬 208ms·A 반영 1497ms, S3 복구 뒤 844ms, S4 C 토큰 0행·프레임 누출 0, S5 새 컨텍스트 2ms (`run-all-sync-acceptance.mjs.log`) |
| 에뮬레이터 | A1~A3 (A60) | **확인 불가** (환경) | 아래 「안드로이드」 |
| 단위 | U1~U7 | PASS | `sprint-3.sh`·`sprint-3B.sh`·`sprint-3C.sh` 가 부르는 테스트 통과, VM 1676/0 |
| SQL | — | 이번 수정에 `supabase/` 변경 0 | 1회차 H3 결과 그대로 |
- 명세 일치: 수정 커밋에 마이그레이션·drift 열·RLS 변경 0(`git diff cc51bba..37c7f01 --stat -- supabase app/lib/data/local` 확인) → 불일치 0. 보안(S4) 다른 사용자 토큰 REST 0행.

## 원본 화면 비교 (2회차, 411×840 ×2.625, 1회차와 같은 가림 사각형)
가림 사각형은 1회차 가린 사본에서 다시 읽었다(`artifacts/mask-rects.mjs` → `mask-rects-r1.txt`; 1회차 02-menu 가림 점수 73.2 를 같은 방법으로 다시 내 같은 값 확인). 우리 화면은 첫 FULL 실행의 `captureShots`(새 계정, 1회차와 같은 데이터 모양). 비교 스크립트 `artifacts/r2-imgdiff.sh`, 결과 `r2-imgdiff.txt`, 가린 사본 `r2-m-*`.

| 화면 | layout (가림 없음) | pixel (가림 없음) | layout (가림) 1회차 → 2회차 | pixel (가림) 1회차 → 2회차 | 남은 차이 (그림 둘을 나란히 보고) |
|---|---|---|---|---|---|
| 첫 화면 `01-login` | 24.2 | 90.9 | 58.5 → **82.3** | 95.7 → **99.5** | 「이메일로 로그인」 단추가 원본과 같은 자리(y≈1795~1920)·같은 폭. 단추의 편지 아이콘 없음(권장), 원본 그림·Google 줄은 가림/범위 밖 |
| 이메일 `s1-01-email` | 8.0 | 94.3 | 20.4 → **82.7** | 90.3 → **99.3** | 「←」·위쪽 왼쪽 제목(y≈300)·회색 채운 칸·넓은 「다음」(y≈625~750) 모두 원본 자리. **칸 안 「이메일」 안내가 없다**(포커스 상태, 실패 사유 1). 제목 글자가 원본보다 조금 큼(폭 470 vs 420px) |
| 회원가입 `s1-02-signup-password` | 12.9 | 86.1 | 46.0 → **63.4** | 90.5 → **91.7** | 제목·안내·칸·단추가 위쪽 왼쪽부터 쌓이는 구조는 같다. 점수를 낮춘 것은 데이터: 검사 이메일(43자)이 길어 안내가 두 줄이 되어 칸·단추가 약 55px 아래(원본 이메일 19자는 한 줄). 단추는 빈 칸이라 옅은 파랑(Q81, 감점 안 함). 원본은 칸 포커스 + 자판, 우리는 포커스 없음이라 안내 글이 보인다 |
| 메뉴 `02-menu` | 33.4 | 84.1 | 73.2 → **88.1** | 98.1 → **98.7** | 아래 |

**02-menu (generator 가 다시 재지 못한 권고 확인)**: 머리 아래 여백 8→25dp 로 첫 줄 위치가 맞았다 — 「오늘」 글자 줄 중심 y 약 295 vs 원본 297(1회차 약 46px 위 → 2px), 기본함 강조 칸 355~475 vs 357~477, Work 900 vs 903. 줄 글자 16·w500 로 굵기는 원본에 가까워졌다. 남은 차이: ① 줄 글자 시작 x 약 180 vs 원본 158(약 8dp 오른쪽), 글자가 원본보다 조금 크게 보임 ② 아이콘 모양(Material, 예외) ③ 「추가」 줄이 약 20px(8dp) 위 ④ 머리: 원본은 사진 오른쪽에 이메일 + 「Verify the email」 두 줄과 검색·알림·설정, 우리는 이메일 한 줄과 톱니(가림 영역) ⑤ 오늘 개수 0 vs 2(데이터). 가림 뒤 큰 다른 영역은 왼쪽 위 아이콘·글자 시작 열(x 90~360)뿐이다.

## 안드로이드 (2회차) — 확인 불가 (환경)
- `flutter build apk --debug --dart-define-from-file=.env.test` HEAD `37c7f01` 로 성공(`artifacts/sprint-4A-1-r2-apk.log`), 에뮬레이터 `Pixel_6a` 에 설치(스크립트가 설치).
- `SPRINT4A1_ANDROID=1 bash sprint-4A-1-android.sh` 2번:
  - 1번째(`artifacts/r2-android-try1/`): A16b PASS(WorkManager 작업 1 → 0). A58 FAIL — 가입 화면으로 가려고 친 이메일이 「harnes」 까지만 들어감(`sprint-4A-1-android-signup.png`). A57 FAIL — 로그인 뒤 60초 동안 「불러오는 중…」(Q79 알려진 한계와 같은 모습, `sprint-4A-1-android-inbox.png`), 3~7 단계는 OK. 이때 호스트 load 10, 에뮬레이터 load 5 이상.
  - 2번째(`artifacts/r2-android-try2/`): 첫 이메일이 「@」 앞에서 끊김 → A58 FAIL, 실행 중 **원본 앱의 「응답하지 않음」 창이 다시 포커스를 잡아**(1회차와 같은 환경 사례) 로그아웃 단계 실패 → A57·A16b FAIL. 그 창만 「앱 닫기」로 닫았다(창 글자는 산출물에 남기지 않음).
  - 이어서 입력만 따로 확인(`artifacts/probe-android-input.py`, 데이터 지운 뒤 이메일 칸에 20자 `adb input text` 3번): 9·10·7자만 들어감. 그때 에뮬레이터 load 11.6.
- 판단: 같은 환경 문제(입력 누락 + 고부하·다른 앱 ANR)가 2번 이어져 **멈췄다**(3C 환경 규칙). A57·A58·A16b(기기)·**A60 은 돌리지 않아 확인 불가**다. 통과로 치지 않는다.
- **앱 원인을 배제하지 못한 것**: 같은 실행에서 빠른 추가 칸(18자)은 끝까지 들어갔고(4단계 REST OK) 1회차 빌드의 로그인 칸은 같은 스크립트로 들어갔다. 이번에 칸 장식이 바뀌었으므로(실패 사유 1 의 `_field`) 로그인 칸에서만 글자가 빠지는지는 에뮬레이터를 다시 켠 뒤(cold boot) 다시 봐야 한다. 3회차에 A58·A57·A60 을 다시 돈다.

## sweep 5건 조치 (A2)
- 원인: 1회차 `run-all.sh`(01:09:11) 뒤에 A60 logcat(01:17:55)과 평가 파일 145행(커밋 `cc51bba`, 01:20:39)이 생겨 1회차 SWEEP 0 에는 잡히지 않았다. 5건 = 평가 파일 145행(원본 앱의 패키지 이름을 그대로 적음) 1 + `artifacts/sprint-3B-android-4A1-a60-logcat.log` 689~692행 4(에뮬레이터에 깔린 원본 앱의 ANR 로그). 앱 소스·문서에는 0건.
- `harness/checks/artifacts/` 는 `.gitignore` 13행으로 git 밖(추적 파일 0)이지만 `sweep_check.sh` 는 디스크 전체를 보고 artifacts 를 빼지 않는다(그 도구는 고치지 않았다).
- 한 일: 평가 파일 145행을 「원본 앱의 「Application Not Responding」 창」으로 고쳤다. a60 logcat 4곳을 `brand.json` 기준으로 「<다른 앱>」으로 바꿨다(이름은 출력하지 않음). `sprint-3B-android.sh` 끝정리에 같은 가림을 넣어 앞으로의 A60 산출물에도 남지 않게 했다(찾는 이름은 스크립트에 적지 않고 실행 때 `brand.json` 에서 읽는다). 그 뒤 `sweep_check.sh` → **SWEEP 0건**.
- 남은 사실: 이전 내용은 커밋 `cc51bba` 의 평가 파일에 남아 있다(git 기록은 고치지 않았다). 1회차 화면 `artifacts/sprint-4A-1-android-loginfail.png` 에는 ANR 창이 찍혀 있다(그림이라 sweep 대상이 아니고 git 밖).

## 계약 기준 (2회차, 1회차에서 바뀐 것만)
| # | 결과 | 근거 |
|---|---|---|
| A2 | 통과 | `sprint-4A-1.sh` A2(범위 `7416302..37c7f01`, sweep 0) |
| A3 | 통과 | `sprint-4A-1.sh` A3 |
| A20 | 통과 | `sprint-4A-1.sh` A20 |
| A24 | 통과 | FULL A24 |
| A26 | 통과 — **「확인 필요 1」의 해석 전제**(평가자가 2회차에 스크립트가 찾는 이름을 「저장 오류」에서 「저장 오류 또는 동기화 안내」로 넓혔다. 계약 문장의 이름 「저장 오류」를 엄격히 따르면 실패) | FULL A26 세 줄 + `sprint-4A-1.sh` A26(숨김) |
| A55 | **실패** | 배치는 원본과 같아짐. 칸 안내 글이 포커스 상태에서 없음(실패 사유 1) |
| A57·A58 | **확인 불가** (환경) | 위 「안드로이드」 |
| A16b | 단위 통과, 기기 확인 불가 | try1 기기 PASS, try2 ANR 로 FAIL(환경) |
| A60 | **확인 불가** (환경, 돌리지 않음) | 위 |
| A15 | 확인 불가 (H5 대기) | 아래 |
| 그 밖의 A1·A4~A14·A13b·A16~A19·A21~A23c·A25·A56·A59 | 통과 | 2회차 스크립트·웹 실행 |

## 품질 점수 (2회차)
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 7 | 8 | 구분선(§5.11.12)·거절 되돌림·문구는 맞고 로그인 세 화면 배치도 원본과 같아졌다. 원본 화면과 같은 상태에서 칸 안내 글(「이메일」·「비밀번호」)이 보이지 않는다(A55) |
| 명세 추적 | 8 | 8 | 1회차 빠진·다른 줄 2개 해소, 거절 경로 단위·위젯 테스트 추가, 이름의 § 누락 0 |
| 동기화 | 7 | 8 | 웹 S1~S5·U1~U7 통과(run-all 아래). 안드로이드 A1~A3(A60) 확인 불가 — criteria 「확인 불가면 8점 미만」. 환경 탓이라 실패 횟수에는 세지 않는다 |
| 기능성 | 7 | 7 | 웹에서 로그인·가입·재설정 요청·로그아웃·첫 당겨오기 실패/복구·메뉴·고정·새로 만들기(거절 포함)·폭 전환이 끝까지 된다. 1회차의 유령 줄·`/dev` 막힘 해소. 안드로이드 입력은 미확인 |
| 제품 완성도 | 7 | 6 | 「준비 중」·막다른 단추 없음 |
| 디자인 품질 | 7 | 6 | 로그인 세 화면이 원본 배치와 같아져 메뉴·기본함과 한 분위기. 원본 이름·로고·그림 없음(sweep 0) |
| 완성도(craft) | 6 | 6 | 메뉴 첫 줄 위치 맞음. 칸 안내가 포커스 때 사라짐, 메뉴 글자 시작이 8dp 오른쪽 |
| 코드 상태 | 6 | 6 | analyze 0·테스트 전부 통과. 웹 로그인 INPUT 의 접근성 이름이 없어짐 |

합격선 미만: 명세 충실도(7)·동기화(7, 환경 확인 불가) → 실패.

## 필수 수정 (2회차)
1. **[A55, 로그인 칸 안내]** 위 「2회차 실패 사유 1」. `login_screen.dart` `_field` 의 안내를 포커스와 관계없이 빈 칸에 보이게(예: `hintText`). 이메일·비밀번호·가입 세 칸 모두. 같이 웹 INPUT 에도 이름이 나오는지 확인(1회차처럼 「이메일」·「비밀번호」, 또는 계약 3장 이름). 확인: 411×840 에서 「이메일로 로그인」 직후 칸에 「이메일」, 비밀번호 화면 진입 직후 「비밀번호」. 안드로이드도 같은 화면에서.
2. **[안드로이드 입력, 자체 확인 요청]** 1번을 고친 뒤 에뮬레이터에서 로그인 이메일 칸에 `adb shell input text '<20자 이상, @ 포함>'` 을 여러 번 쳐서 끝까지 들어가는지 생성자가 확인하고 결과를 보고한다(앱 원인이면 고친다). 평가자는 3회차에 에뮬레이터 cold boot 뒤 A57·A58·A60 을 다시 돈다. **앱/환경 가르는 기준**: cold boot 뒤 같은 1분 안에 같은 20자(@ 포함) `adb input text` 를 로그인 이메일 칸과 빠른 추가 칸에 번갈아 친다(`artifacts/probe-android-input.py` 를 늘려서). 둘 다 빠지면 환경, **이메일 칸만 빠지면 앱 실패**(criteria §1 「동작이 틀린 경우」).

## 권장 수정 (2회차)
- 메뉴 줄 글자 시작이 원본보다 약 8dp 오른쪽, 「추가」 줄이 약 8dp 위.
- 첫 화면 「이메일로 로그인」 단추의 편지 아이콘(1회차와 같음).
- 새로 만들기 이름 칸 INPUT 접근성 이름(1회차와 같음).

## 확인 필요 (2회차)
1. **[해소 — 사람 결정 2026-12-10]** 계약 단계 3 의 「지금의 「저장 오류」 줄」: 수정본은 기존 되돌림 안내(이름 「동기화 안내」, 글자 「저장하지 못했습니다」)를 쓴다. 평가자는 화면 글자가 같고 기존 되돌림 경로(Q61·Q62)라서 통과로 봤다. 접근성 이름까지 「저장 오류」여야 한다고 보면 사람이 정해 준다. → 사람이 「동기화 안내」 이름을 인정했다(판정 핵심: 화면 글자 「저장하지 못했습니다」, 서버 행 0, 유령 줄 없음). 계약 「평가자 검토」의 「A26 서버 거절 안내의 해석」 단락에 적었다(3회차).
2. 「태그 한도 초과」는 서버에 태그 수 한도가 없어 시험할 수 없다(대소문자 중복으로 대신 확인).
3. `sprint-4A-1.mjs` A12 의 PASS 줄에 검사용 프로젝트 주소 일부가 찍힌다(앱 오류 줄의 SDK 문구 그대로). 비밀값은 아니다.

## H5 이어가기 (사람 일, ITEM-115 A15)
**2회차는 H5 없이도 실패(필수 수정 1)다.** 재설정 흐름(요청·링크·새 비밀번호 화면)은 필수 수정 1 과 다른 곳이라 지금 H5 를 해도 결과는 ITEM-115 판정에 쓸 수 있다. 다만 3회차 수정이 `login_screen.dart` 를 바꾸므로, 사람이 원하면 3회차 뒤에 해도 된다. 평가자는 여기서 멈췄다.
- 지금 상태: HEAD `37c7f01`(+ 이 평가 커밋), 웹은 `./init.sh --test` 로 떠 있음(`http://localhost:8080`). 에뮬레이터 앱은 HEAD 빌드 APK(`app/build/app/outputs/flutter-apk/app-debug.apk`), 데이터를 지운 상태(첫 화면). **에뮬레이터가 고부하·원본 앱 ANR 상태라 cold boot 를 권한다.**
- 남은 기준: A15 하나(+ 3회차의 A55·안드로이드).
- 순서(메일 한도 시간당 2통, **한 시간 안에 이어서**):
  1. 웹(1통째): `http://localhost:8080` → 「이메일로 로그인」 → 메일 계정(`TEST_EMAIL_MAIL`) → 「다음」 → 「비밀번호 찾기」 → 안내 확인 → 받은 메일의 링크를 **요청한 그 브라우저(같은 프로필)에서** 연다 → 「새 비밀번호 설정」에서 새 비밀번호(8~64자) → 「저장」 → 기본함 → 메뉴 톱니 「설정」 → 「로그아웃」 → 새 비밀번호로 로그인 → 기본함.
  2. 안드로이드(2통째): 에뮬레이터 앱에서 같은 순서 → 메일 링크를 **에뮬레이터 안에서** 연다(앱 링크로 앱이 열려야 한다) → **웹 때와 다른** 새 비밀번호 → 「저장」 → 로그아웃 → 새 비밀번호로 로그인.
  3. 끝나면 `.env.test`(저장소 맨 위)의 메일 계정 비밀번호를 **마지막(안드로이드) 비밀번호로** 고친다.
  4. 결과(단계별 됨/안 됨, 막힌 화면 문구)를 알려 주면 평가자가 A15 를 이 파일에 반영한다.

## features.json (2회차)
- passes 변경: **없음**(스프린트 실패). 기능 기준으로 웹에서 모두 확인된 것: ITEM-113·116·117·118·119·120·121·122. 남은 것: ITEM-112·114(A55 칸 안내), ITEM-115(H5), **ITEM-123(「확인 필요 1」 사람 결정 대기 — 결정 전에는 올리지 않는다)**, 안드로이드 기준(A57·A58·A60)은 3회차.

---

# 1회차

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
- **`android-login.sh` 첫 실행 출력(그대로)**: `FAIL LOGIN 90초 안에 첫 화면이 뜨지 않음 (확인 불가로 볼 수 있음)` — 원인: 에뮬레이터에 깔린 **다른 앱(원본 앱)의 「응답하지 않음」(ANR) 대화상자**가 포커스를 잡고 있었다(`mCurrentFocus` 가 원본 앱의 「Application Not Responding」 창, 화면 `artifacts/sprint-4A-1-android-loginfail.png`, 우리 앱은 뒤에서 기본함을 보이고 있었다). 환경 문제다. 「앱 닫기」로 그 대화상자만 닫고 한 번 더 돌림 → `SKIP LOGIN 이미 로그인됨`(종료 0). 스크립트는 고치지 않았다. 그 뒤 원본 앱은 실행 전마다 `am force-stop` 만 했다(그 앱을 열거나 읽지 않음).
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
