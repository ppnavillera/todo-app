# 스프린트 3C 검수 (1회차, 1단계)

## 상태: **H5 중단 — 대기: 사람의 환경 복구** (2단계·JWT 300초 창은 시작하지 않음)

## 판정(1단계까지): **실패 — 생성자 쪽 사유 있음(3회 한도 중 1회째로 센다)**

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 대상: ITEM-109. 계약 `harness/contracts/sprint-3C.md`(승인 `949f613`). 구현 커밋 `4fa6b3b`~`9814207`, `654da79`(창 사용 기록).
- 비교 범위: BASE `21a9790` ~ END `654da79`(생성자의 마지막 3C 커밋). 평가자 커밋은 범위 밖이다.
- 생성자의 자체 점검 로그는 증거로 쓰지 않았다. 아래 수치는 모두 평가자가 2026-12-05 13:12~14:10 에 직접 돌린 결과다.
- 저장소의 사람 변경(`.gitignore`, `harness/reference/README.md`, 미추적 `harness/tools/capture-reference.sh`)은 건드리지 않았다(add 하지 않음).
- `features.json` 의 `passes` 는 바꾸지 않았다. ITEM-109 는 `false` 그대로다.

### 판정 근거 요약
- **생성자 쪽 FAIL(환경과 무관)**: B2(기록), B7(기록), B11(스텁 단위 테스트), B23(기록), LOG(계약 「공통 약속」). B21 은 이 FAIL 들 때문에 `run-all.sh` 종료 코드가 1 이라 FAIL 이다.
- **H5 확인 불가(실패 횟수에 세지 않음)**: B13·B15·B16·B19, B14 의 로그인 뒤 부분. 원인은 에뮬레이터 로그인 입력 누락이다. 기기·호스트 load 가 10 을 넘었고, **같은 문제(E7)가 2회 연속** 났다. 그래서 H5 대로 멈췄다.
- **B20(3B 안드로이드 회귀)**: 1회째 FAIL 2건(3B B13 (나), B14 (라)). 원인 분류는 못 했다. 2회째는 E7 로 확인 불가.
- **O7**: B13 이 PASS 가 아니다(확인 불가). 그래서 **2단계(사람의 JWT 300초 창)는 이번 회차에 열지 않는다.**

## 시작 기록 (환경)
- 13:12 KST 호스트 1분 load 10.12(시작 조건 10 초과) → 13:18 에 4.82 로 내려간 뒤 시작했다. 디스크 여유 15Gi → 19Gi(13:18). 에뮬레이터 `emulator-5554` device.
- `guard.sh` 통과.
- 남아 있던 생성자의 `adb logcat -v epoch` 프로세스(pid 27411, 17시간째)가 `artifacts/sprint-3C-impl-g8-stream.log` 에 계속 쓰고 있다. 평가자가 끄려 했으나 권한 거부로 끄지 못했다. 판정에는 쓰지 않았다. 사람이 끄면 된다.
- **W5**: 13:18 KST 에 사용자 토큰 REST 로그인을 했다. `expires_in == 3600`, 접근 토큰 JWT `exp-iat == 3600` 이다(값 출력 없음). 계약 「창 사용 기록」의 「3600 복구 확인」 칸을 채웠다.
- **W6**: `git diff 949f613 654da79 -- harness/contracts/sprint-3C.md` 의 변경은 「창 사용 기록」 표의 1행 한 줄뿐이다. 표 밖 변경 0.

## 정적 검사와 단위 테스트 (`artifacts/sprint-3C-eval-*.log|json`, 같은 결과를 `sprint-3C.sh` 가 다시 냄: `artifacts/sprint-3C-eval-final.log`)
- `flutter analyze`: 이슈 0
- `flutter test`(VM): 1535/1535 통과, 건너뜀 0, 이름에 § 없는 테스트 0
- `flutter test --platform chrome test/core` + 3C 순수 4파일(`background_pull_test`·`pull_only_test`·`session_link_test`·`background_sync_test`): 974/974 통과
- `test/core`: 서울 936 = `TZ=America/New_York` 936
- `flutter build apk --debug`·`flutter build web`(`--dart-define-from-file=.env.test`): 둘 다 성공. 웹 `main.dart.js` 의 `sync-periodic-pull` 0건, `sync-main-session` 0건.
- 정책 값 검사(`policy-literals.sh`): 후보 83건이 모두 `lib/core/rules/` 의 기존 파일에 있다. 3C 가 바꾼 파일에는 후보 0건, 위반 0이다.
  - `lib/data`·`platform`·`app`·`features`·`main.dart` 에 `900000`·`5000`·`minutes: 15` 리터럴 0(B5).
  - `sdkSessionExpiryMarginSeconds = 30`(`android/session_storage_sdk.dart`)은 명세의 [추정]·[미확인] 값이 아니다. gotrue `Constants.expiryMargin` 을 옮긴 값이다. 실제 `Session.isExpired` 와 맞는지는 테스트(`session_storage_sdk_test` 「SDK 상수·키의 출처와 일치」)가 확인한다. `policies.dart` 의 `occurrenceExpandDaysBefore=30` 과는 우연히 같은 숫자다. 위반이 아니다.

## 명세 추적 대조 (계약 「명세 추적」 표)
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| 00 §8.1 「주기 작업」 | 세션 있음 → 한 번 당겨오기 / 세션 없음 → 아무것도 안 함, 쓰기·구독·알림 재예약 0 | `test/data/sync/background_pull_test.dart` (가)(나)(다), `pull_only_test.dart` | 있음 |
| 00 §8.1 「쓰기」 | 보류 쓰기가 있어도 쓰기 원격 호출 0 | `background_pull_test` 「Q69 B10 대기열에 보류 쓰기」, `pull_only_test` 「Q69」 | 있음 |
| 00 §8.2 | 두 번 받아도 `version` 큰 쪽 | `background_pull_test` 「§8.2 같은 서버 행을 두 번」, `pull_only_test` 「§8.2 …U5·U6 회귀」 | 있음 |
| B-flutter §1 workmanager | 세션 있을 때만·고유 이름·간격 상수·유지·두 번 불러도 하나 | `test/platform/background_sync/background_sync_test.dart` 3개 | 있음. **단 B11 의 「스텁은 아무것도 안 한다」는 없음**(아래 B11) |
| B-flutter §4.3 | wal·busy_timeout==상수, 두 연결 동시 쓰기(짧으면 성공/길면 실패), delete→wal, 웹 옵션 불변, 앞으로 올 때 다시 읽기 | `test/data/local/wal_concurrency_test.dart` 6개, `test/app/resume_refresh_test.dart` | 있음 |
| 00 §6 | 본체: 30초 남음 → 갱신 0 / 29초 → 1, 세션 없음, 네트워크 오류 시 세션 유지, N1 상한. 본체 있음 → 백그라운드 저장소 0. 응답 없음 → error, 같은 포트만 지움(R1). 본체 없음 → 만료일 때만 1회 갱신·쓰기 1. 등록 멱등·`detached` 에서 지움. (바) 실제 `GoTrueClient` + 가짜 HTTP·저장소 | `session_link_test.dart` 23개, `session_storage_sdk_test.dart` 9개(VM 만), `name_server_channel_test.dart` 5개(VM, 실제 `SendPort`) | 있음 |

- 테스트 이름에 § 가 없는 3C 테스트 0. 값(30초·29초·`remoteRequestTimeoutMs`·`periodicPullIntervalMs`)은 계약·명세 값 그대로다. 구현 결과를 옮겨 적은 모양은 아니다.

## 검증 스크립트 결과
- 이번 스프린트: `harness/checks/sprint-3C.sh`(새로 작성) → PASS 13 / FAIL 5(B2·B7·B11(스텁)·LOG·B23). 출력: `artifacts/sprint-3C-eval-final.log`.
- `harness/checks/sprint-3C-android.sh`(새로 작성, `SPRINT3C_ANDROID=1`, `SPRINT3C_PHASE=1`) → E0~E4 PASS, **E7 FAIL(확인 불가)**. 출력: `artifacts/sprint-3C-eval-android-phase1.log`, `sprint-3C-android-steps.log`. 2단계(B17·B18) 부분은 아직 없다(SKIP 한 줄). 강제 실행 타이밍 코드는 로그인 단계에서 멈춰 **아직 실행해 보지 못했다**.
- 회귀 `run-all.sh`(`SPRINT3B_ANDROID`·`SPRINT3C_ANDROID` 없음, 13:23~13:40) → **종료 코드 1**. 이전 스프린트는 모두 OK 다: sprint-0-web 6, sprint-0 13, sprint-1.mjs 30, sprint-1.sh 4, sprint-1T.mjs 6, sprint-1T.sh 11, sprint-2.sh 21, sprint-3.mjs 10, sprint-3.sh 40, sprint-3B.mjs 6, sprint-3B.sh 20, sync-acceptance 7, SWEEP 0. 안드로이드 스크립트는 SKIP(통과 근거 아님). FAIL 은 `sprint-3C.sh` 하나다. 브라우저 검사의 `FAIL PE` 0. 로그: `artifacts/sprint-3C-eval-runall.log`.
- `guard.sh`: 통과.

### 평가자가 갱신한 기존 스크립트 (느슨하게 하지 않음)
- `sprint-1T.sh` A31: 허용 목록에 `workmanager` 하나만 더했다. 금지 목록·`feat_plat`·`outside_plat` 는 그대로다. → PASS.
- `sprint-2.sh` A42: `dependencies` 허용에 `workmanager` 하나만 더했다. dev 허용은 그대로다. → PASS.
- `sprint-3B.sh` B2: 패키지·락 비교를 작업 폴더 대신 **3B 범위 END(`3817a7e`)** 로 고정했다. 3B 범위 안에서는 `workmanager` 가 여전히 금지다. 계정 값·키 모양 부분은 그대로다. → PASS.
- `sprint-3B-android.sh`: 비행기 모드를 켜고 끌 때와 B13·B14 요약 줄에 호스트·기기 load 를 **기록만** 하는 `loads()` 를 더했다. 판정 기준과 한계값은 바꾸지 않았다.
- 3C 의 새 lock 이름 `workmanager_*` 허용과 기존 lock 버전 불변 검사는 `sprint-3C.sh` B2 가 한다.
- **A11f-src(`8a500be`) 판단**: 유지한다.
  - 표지 문구는 고정 문자열이고, `log(marker)` 로 바꿔도 출력은 같다. 토큰·세션 값은 찍지 않는다.
  - 되돌리면 생성자가 앱 코드를 고치고 평가자가 정규식을 느슨하게 해야 해서 더 나쁘다.
  - 정규식이 지키려던 뜻은 `sprint-3C.sh` 의 **LOG**(3C 에서 더한 로그 호출이 모두 허용된 고정 표지인지 양성으로 확인)로 대신 지킨다. 이 검사가 아래 다섯 번째 로그 줄을 잡았다.
- `sprint-3C.sh` B23 의 숫자 정규식은 **첫 실행 결과를 본 뒤 고쳤다**. 첫 실행은 요약 속 스프린트 id `3C` 와 계약 검토 순번 `3회차` 를 「바뀌기 쉬운 숫자」로 잡았다. 둘 다 CLAUDE.md §5 의 「바뀌기 쉬운 숫자(항목 수, 테스트 수 등)」가 아니다. 그래서 `\b3C\b`·`\d+회차`·`JWT 300초`(창 이름)를 뺐다. 고친 뒤 숫자 걸림 0 이다.

## 동기화 (`harness/sync-contract.md`)
| 수단 | 시나리오 | 결과 | 근거 |
|---|---|---|---|
| E2E | S1~S5 (회귀) | PASS | `sync-acceptance.mjs` 7 pass (run-all) |
| 에뮬레이터 | A1~A3 (회귀, B20) | **FAIL 1회 + 확인 불가 1회** | 아래 B20 |
| 단위 | U1~U7 (회귀) | PASS | VM 1535 통과 |

- 3C 에 새 시나리오 줄은 없다(O5). 로컬 DB 구조는 바뀌지 않았고 저널 모드만 `wal` 이다. 기기 복사본에서 `-wal`·`-shm` 함께 복사를 확인했다(B20 1회째 E8).

## 원본 화면 비교
- 해당 없음. 화면 변경 0(B1 에서 `lib/features` 변경 0 확인).

## 계약 기준
| # | 결과 | 근거 |
|---|---|---|
| B1 | **통과** | 바뀐 파일 32개 모두 허용 경로. 금지 경로·Kotlin·Java·소스 매니페스트·`app/tool`·`app/integration_test` 변경 0 |
| B2 | **실패(기록)** | 코드 쪽은 모두 맞다: `dependencies` +`workmanager` 만, dev 0, `shared_preferences` 직접 의존·가져오기 0, BASE 락 155개 버전 변경 0, 새 락 이름 6개 모두 `workmanager`·`workmanager_*`, 계정 값 일치 0(커밋 파일·메시지·패치·평가자 apk), 키 모양 0, 새 `.env` 0, git 의 `app/build` 0. **실패 사유: progress 에 새 락 항목의 이름·버전 기록이 6개 중 2개뿐이다**(`workmanager` 0.10.10, `workmanager_android` 0.10.9 는 계약 제안 때 읽은 값). `workmanager_apple`·`_linux`·`_platform_interface`·`_web` 의 버전이 없어 계약의 「progress 기록과 대조」를 할 수 없다(단계 3 G1 「이름·버전 … progress 에 적는다」) |
| B3 | **통과** | `supabase/` 변경 0. BASE 이후 db-push/db-test 로그 0 |
| B4 | **통과** | 플랫폼 낱말은 `android/` 안에만 있다. 조건부 내보내기가 있고 스텁은 `background_sync_api.dart` 만 가져온다. 등록 규칙 파일은 순수하다. 웹 빌드가 성공하고 웹 번들의 `sync-periodic-pull` 은 0 이다 |
| B5 | **통과** | `policies.dart` 추가 코드 줄은 계약의 두 줄뿐이다. 주석에 (새로 정함)·§·Q 번호가 있다. 리터럴 0. `lib/data/sync` 의 시계·타이머 직접 호출 0 |
| B6 | **통과** | 위 「정적 검사」 |
| B7 | **실패(기록)** | 소스 매니페스트 변경 0(PASS 부분). **병합 결과에 새로 붙은 항목의 설치 뒤 기록이 progress 에 없다.** 계약 제안 때(설치 전) 「권한 3개·`SystemForegroundService`」라고 읽은 문장만 있다. 평가자 빌드의 병합 매니페스트(`app/build/app/intermediates/merged_manifest/debug/…`)에는 `FOREGROUND_SERVICE_SHORT_SERVICE`, `androidx.work.impl.foreground.SystemForegroundService`, `systemjob.SystemJobService`, `RescheduleReceiver`, `DiagnosticsReceiver`, `ForceStopRunnable$BroadcastReceiver`, `androidx.room.MultiInstanceInvalidationService` 등이 있다(계약 단계 1·3) |
| B8 | **통과** | 단위 6개(VM) |
| B9 | **통과** | 단위(VM) |
| B10 | **통과(단위)**, 비고 부분 **확인 불가** | 본문 (가)~(마)는 VM·Chrome 단위로 통과했다. 비고 「호출자는 어떤 결과든 WorkManager 에 성공을 돌려준다」는 가짜로 본 테스트가 없다(`backgroundCallbackDispatcher` 는 플러그인 코드). 기기의 `WM-WorkerWrapper` 결과 줄로 보려 했으나 기기 실행이 로그인에서 멈췄다 |
| B11 | **실패** | 등록 규칙 3개는 VM·Chrome 에서 통과한다. **「웹·테스트 스텁은 아무것도 하지 않는다」를 보는 단위 테스트가 없다.** `createBackgroundSync`·`background_sync_stub.dart` 를 부르는 테스트 0 (`sprint-3C.sh` B11(스텁)) |
| B12 | **통과** | 순수 14묶음(VM·Chrome) + SDK 연결 (바) 6개·`SendPort` 비교(VM 만). W1(경계 테스트는 주입 시계, 어댑터는 만료를 판정하지 않음), W2(가짜 저장소의 `persistCalls`·`removeCalls` 로 판정, P4 는 어댑터가 지우지 않음), W4(같음 1·다름 0 순수 + 실제 `SendPort`), N1(본체 응답 `boundedWait`·`remoteRequestTimeoutMs`, 테스트 「N1 …」) 모두 확인 |
| B13 | **확인 불가(H5)** | 로그인(E7)에서 멈춰 작업을 돌리지 못했다 |
| B14 | **확인 불가(H5)**, 관찰된 부분만 기록 | `pm clear` 직후 로그인 화면에서 이 앱의 WorkManager 작업 **0개**(관찰). 로그인 화면이 뜨는 데 `pm clear` 뒤 약 80초가 걸렸다. 로그인 뒤 1개·콜드 스타트 두 번은 못 했다 |
| B15 | **확인 불가(H5)** | 같음 |
| B16 | **확인 불가(H5)** | 같음 |
| B17·B18 | **시작하지 않음** | O7: B13 이 PASS 가 아니다 |
| B19 | **확인 불가(H5)** | 1단계 logcat 파일이 판정 구간(B13~B16)을 담지 못했다 |
| B20 | **실패(원인 미분류)** + 2회째 확인 불가 | 아래 「B20」 |
| B21 | **실패** | `run-all.sh` 종료 코드 1. 원인은 `sprint-3C.sh` 의 FAIL(B2·B7·B11·LOG·B23)뿐이다. 이전 스프린트는 모두 OK, 페이지 예외 0 |
| B22 | **통과** | 명세 추적 표의 테스트 파일 8개 모두 VM 통과, 이름에 §. 3C 에서 더한 test·group 67줄 중 § 없음 0 |
| B23 | **실패(기록)** | 커밋 형식 OK, 바뀌기 쉬운 숫자 0. G1·G2·G3a·G7·G8, 창 사용 기록(계약 표와 같음), 경합 완화 방식, 상수 둘, 임시 처리 목록, 사람이 할 일, 만료 여유 출처가 있다. Q65·Q69~Q72·Q76·Q77 에 3C 메모가 있다. **실패 사유: progress 3C 절의 DB 경로가 틀렸다.** 「G3a: DB 파일 `files/db.sqlite`(+`-wal`·`-shm`)」라고 적혀 있다. 실제 기기는 `/data/data/io.github.ppnavillera.halilapp/app_flutter/todo_<사용자 ID>.sqlite`(+`-wal`·`-shm`)이다(평가자 `run-as … ls app_flutter files`, B20 E8 복사 파일). `files/` 에는 DB 가 없다. 계약 단계 6 이 적으라고 한 경로와 다르다 |
| B24 | **통과** | 임시 갈래(Q65·Q69·Q70·Q71·Q76) 코드 주석과 질문 번호가 든 테스트가 있다. Q72 는 `auth_gate.dart` |
| D1 | **통과(직접 읽음)** | 만료 판정은 `SessionExpiry` 한 곳이다. 본체 응답과 백그라운드 저장소 경로가 같은 것을 쓰고, SDK 어댑터는 판정하지 않는다. 당겨오기는 `pullOnce` → `_pullOnce` 로 `pull` 과 같은 함수다. 등록 인자는 `periodic_registration.dart` 한 곳이다. `android/` 는 이어 붙이기만 한다 |
| LOG(계약 「공통 약속」) | **실패** | 「새로 남기는 로그는 표지 네 가지뿐이다」와 다르다. `background_sync_android.dart` 가 `debugPrint('주기 동기화 등록 실패: ${e.runtimeType}')` 를 더했다. 값은 없지만(타입 이름만) 계약 밖의 다섯 번째 로그다 |

### B20 (3B 안드로이드 회귀, 따로 실행)
- **1회째**(13:40:49~13:45:01, 호스트 load 시작 8.44·끝 8.28, 기기 loadavg 13:45:51 에 1분 7.62·5분 7.31, ANR·watchdog 0): E0~E7·E5·E6 PASS, 3B B12 PASS, B13(보류 없음) PASS, B15(logcat) PASS.
  - **3B B13 FAIL**: (나) T0 부터 5000ms 안에 W 의 웹 수정이 로컬 DB 에 없음. 서버 X 값2 는 T0+2028ms. T0 는 비행기 모드를 끈 뒤 4328ms. 3B 통과 회차는 X T0+283·W T0+670ms 였다.
  - **3B B14 FAIL**: (라) T0 부터 5000ms 안에 서버 X 값2·Y 삭제가 아님. 대기열 순서는 맞았다. 복구 표지는 T0+2400ms.
  - 판정 구간 자체의 load 는 재지 않았다(3B 스크립트에 기록 기능이 없었다 → 이번에 `loads()` 를 더함). 앞뒤 값은 모두 10 이하라 3B 3회차 규칙상 환경 탓 근거가 없다. 계약은 Q74·Q75 의 증거가 있을 때만 「3B 한계」로 돌린다. 여기에는 그런 증거가 없다. 그래서 **FAIL, 원인 미분류**로 둔다.
  - 같은 실행에서 로그인 직후 자동 첫 실행(R0)이 `[sync-periodic-pull] end error` 로 끝났다(로그인 +약 6초). 3B 스크립트의 logcat 은 로그인 뒤에 시작해 `start`·`session` 줄은 없다. 원인 줄도 없다.
  - 증거: `artifacts/sprint-3C-eval-b20.log`, `sprint-3C-eval-b20-run1-steps.log`, `sprint-3C-eval-b20-run1-logcat.log`.
- **2회째**(진단, 13:46~13:50, load 를 5초마다 기록: `artifacts/sprint-3C-eval-b20-run2-load.log`): **E7 FAIL(확인 불가)**.
  - 로그인 화면에서 기기 load 가 10~14.6, 호스트가 13~14 였다.
  - 화면의 이메일 칸에 앞 몇 글자만 들어가 「이메일 또는 비밀번호가 올바르지 않습니다.」가 떴다(입력 누락). 화면 캡처는 계정 일부가 보여 지웠다.
- 1회째 FAIL 은 다시 돌려 통과시키지 않는다. 다음 회차에 구간 load 기록(`loads()`)을 켠 채 다시 돌린다. 낮은 load 에서 재현되면 3C 회귀(앱)로 본다.

### H5 중단 기록
- 같은 환경 문제(E7: 로그인 입력 누락, 기기·호스트 load > 10)가 **2회 연속**: B20 2회째(13:48) → 3C 1단계(13:55 시작, 시작 load 호스트 6.51·기기 7.69 를 기다려 맞춘 뒤).
  - 3C 1단계에서는 `pm clear` 뒤 로그인 화면이 뜨는 데 약 80초가 걸렸다.
  - 로그인 화면에서 기기 load 가 9→14.85 로 올랐다. 화면이 앞에 있는 동안 앱 프로세스가 CPU 30% 안팎, surfaceflinger 가 34% 였다.
  - 기록: `artifacts/sprint-3C-android-phase1-load.log`.
- 3B 3회차 규칙(「E7 로그인 실패: 낮은 load 에서 한 번만 다시 한다. 두 번째도 실패하면 … 멈춘다」)과 H5 대로 멈췄다. 세 번째 로그인과 에뮬레이터 재시작은 하지 않았다.

## 품질 점수 (1단계까지)
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 확인 불가 | 8 | ITEM-109 기기 동작(B15·B16)을 보지 못했다. 화면 변경 없음 |
| 명세 추적 | 7 | 8 | 표의 줄은 모두 단위 테스트가 있다. B-flutter §1 줄의 스텁 갈래(B11)가 빠졌다 |
| 동기화 | 확인 불가 | 8 | A1~A3 회귀(B20) 1회째 FAIL·2회째 확인 불가. E2E·단위 회귀는 PASS |
| 기능성 | 확인 불가 | 7 | 기기 흐름 미실행 |
| 제품 완성도 | 7 | 6 | 스텁·가짜 데이터 없음. 웹 스텁은 명세상 안드로이드 전용이라 맞다 |
| 디자인 품질 | 해당 없음 | 6 | 화면 변경 0 |
| 완성도(craft) | 해당 없음 | 6 | 화면 변경 0 |
| 코드 상태 | 7 | 6 | analyze 0, 판정 한 곳(D1). 계약 밖 로그 한 줄 |

## 필수 수정 (생성자)
1. **[B2·B7·G1 기록]** `harness/progress.md` 3C 절에 다음을 적는다.
   - 새 락 항목 6개(`workmanager`·`workmanager_android`·`_apple`·`_linux`·`_platform_interface`·`_web`)의 이름·버전(`pubspec.lock` 값).
   - **설치 뒤** 병합 매니페스트에 새로 붙은 권한·서비스·리시버. 빌드의 `merged_manifest` 를 읽어 적는다.
   - 근거: 계약 단계 1·3, B2·B7.
2. **[B23 기록]** progress 3C 절 G3a 의 DB 경로를 실제 값으로 고친다: `/data/data/io.github.ppnavillera.halilapp/app_flutter/todo_<사용자 ID>.sqlite`(+`-wal`·`-shm`). 확인: `adb shell run-as io.github.ppnavillera.halilapp ls app_flutter files`. 근거: 계약 단계 6.
3. **[B11]** 웹·테스트 스텁(`createBackgroundSync()` 의 `background_sync_stub.dart`)이 `start`·`stop` 에서 아무것도 하지 않는다는 단위 테스트를 더한다. 이름에 § 를 넣고 VM·Chrome 둘 다에서 돌게 한다(`android/` 를 가져오지 않게). 근거: 계약 B11.
4. **[LOG]** `lib/platform/background_sync/android/background_sync_android.dart` 의 `debugPrint('주기 동기화 등록 실패: ${e.runtimeType}')` 를 지운다. 계약 「공통 약속」: 새 로그는 표지 넷뿐이다. 남기려면 사람이 계약 예외를 허락해야 한다(오케스트레이터를 거쳐 묻는다).
5. **[B20]** 이번 회차 3B 안드로이드 회귀 1회째의 3B B13 (나)·B14 (라) 시간 초과는 원인을 가리지 못했다. 다음 회차에 평가자가 구간 load 기록을 켜고 다시 돌린다. 생성자는 3C 변경(WAL·busy timeout, 로그인 직후 자동 첫 실행 R0 과 본체 첫 당겨오기의 같은 파일 동시 접근, `resumed` 다시 읽기)이 복구 뒤 보내기·당겨오기를 늦출 수 있는지 스스로 점검하고 결과를 progress 에 적는다.

## 권장 수정
- R0 이 이번 B20 1회째에도 `end error` 로 끝났다(생성자 기록의 첫 R0 과 같다). 원인을 가리는 값 없는 원인 표지(예: 오류 종류 이름만)를 둘지 사람에게 묻는다. 지금은 계약상 표지가 넷뿐이라 백그라운드 경로의 `database is locked` 등이 `end error` 로만 보인다.

## 확인 필요
1. **B19 의 한계**: 백그라운드 경로는 모든 예외를 삼키고 `end error` 만 남긴다. 그래서 B19 의 logcat 검사는 백그라운드 쪽 `SQLITE_BUSY`·`database is locked` 가 **없다는 것을 증명하지 못한다**. 값 없는 원인 표지를 허락할지 사람이 정한다(계약 「공통 약속」 변경).
2. **환경 복구(사람)**: 호스트를 조용하게 한 뒤(같은 시간 다른 무거운 작업 없음) AVD `Pixel_6a` 를 콜드 부팅한다(3B 2회차 때처럼). 에뮬레이터가 약 24시간째 켜져 있다. 그 뒤 평가자가 1단계를 처음부터 다시 돈다.
3. 생성자가 남긴 `adb logcat` 프로세스(pid 27411)를 사람이 끈다(평가자는 권한 거부).
4. B10 비고(호출자가 WorkManager 에 성공을 돌려줌)는 단위 테스트가 없다. 다음 회차에 기기의 `WM-WorkerWrapper` 「Worker result」 줄로 본다(`sprint-3C-android.sh` 의 `B10-기기` INFO).

## 생성자가 넘긴 판단 항목 (①~⑥)
- ① A31·A42·3B B2: 위 「평가자가 갱신한 기존 스크립트」. 셋 다 PASS.
- ② A11f-src(`8a500be`): 유지. LOG 검사로 뜻을 대신 지킨다.
- ③ B14 의 `pm clear` 직후 0개: 관찰했다(0개). B15·B16 의 서버 REST 부분은 로그인에서 멈춰 못 했다(확인 불가).
- ④ R0: 3C 1단계에서는 로그인 실패로 못 봤다. B20 1회째(같은 apk, `pm clear`·로그인 직후)에서 `end error` 를 관찰했다(로그인 +약 6초, 원인 줄 없음).
- ⑤ W1~W4·W6: 통과(위 B12·W6). W5: 통과(위 시작 기록).
- ⑥ N1: `MainSessionResponder` 가 본체 갱신을 `boundedWait(remoteRequestTimeoutMs)` 로 묶는다. 테스트 「§6 N1 …」가 통과한다. SDK 요청은 취소되지 않는다는 것이 progress·Q70 에 적혀 있다.

## features.json 변경
- 없음(`passes` 는 2단계까지 끝나 최종 판정이 나온 뒤에만 바꾼다).

## 다음 순서 (오케스트레이터용)
1. 생성자가 필수 수정 1~4 를 한다(5 는 점검·기록).
2. 사람이 환경을 복구한다(확인 필요 2·3).
3. 평가자가 1단계를 처음부터 다시 돈다: 정적·`run-all`·B20(구간 load 기록)·`sprint-3C-android.sh` 1단계.
4. B13 이 PASS 면 JWT 300초 창을 요청한다(H3-2, G2 = (B) 이므로 약 50분).
