# 스프린트 3C 계약

- 상태: **제안** (generator, 2026-12-04, 1회차)
- 제안 때 HEAD: `21a9790` (변경 범위 검사의 비교 기준 BASE)
- 기준선(시작 루틴 3번, 코드 변경 전): `./init.sh --test` → `env -u SPRINT3B_ANDROID bash harness/checks/run-all.sh` 종료 코드 **0**(전부 OK, `sprint-3B.sh` 20·`sprint-3.sh` 40·`sync-acceptance` 7 등, SWEEP 0) (`harness/checks/artifacts/sprint-3C-contract-baseline-runall.log`). 안드로이드 스크립트는 `SKIP`(SKIP 은 통과 근거가 아니다).
- 대상 항목: **ITEM-109** (안드로이드) 주기 동기화 작업(workmanager)이 앱이 뒤에 있을 때도 당겨온다. 새 ITEM 없음.
  steps: 앱을 뒤로 보낸다 → 웹에서 할 일을 추가한다 → 주기 작업을 `adb` 로 강제 실행한 뒤 앱을 열면 **실시간 신호 없이도** 그 할 일이 로컬 DB 에 있다.
- 작성: generator / 검토: evaluator
- 합격 조건: ITEM-109 의 steps(아래 B15·B16). `harness/sync-contract.md` 에는 ITEM-109 줄이 **없다**(사람 파일, 고치지 않는다) — 3C 에 새로 시작하는 시나리오 번호는 없고, 이미 통과한 S1~S5·A1~A3·U1~U7 은 회귀다. 시나리오 줄을 더할지는 사람이 정한다(「열린 질문」 O5).
- 이 계약은 3B 계약 「3C 계약으로 넘길 것」(1~12번)과 그 원문(`git show deec2de:harness/contracts/sprint-3B.md` 의 단계 6~8·B10~B13·B19~B24·G2·G3a)을 이어받는다. 다르면 이 계약이 먼저다(아래 「이어받음 표」). 3B 가 정한 공통 규칙(기기 시계·logcat 연속 수집·호스트 이름 T0·시간 넘으면 FAIL·표지는 `debugPrint`·계정 값 다루기)은 그대로 쓴다.

## 사람 결정 승계와 열린 질문

| # | 내용 | 상태 | 이 계약에서 |
|---|---|---|---|
| H2 | 주기 작업은 **당겨오기만** 한다(Q69) | 결정됨(2026-11-29) | 「만드는 것」 단계 4, B10 |
| H3 | 검사용 JWT 만료 300초: 필요한 스프린트의 검수 직전에 **사람이** 바꾸고 끝나면 3600초로 되돌린다 | 결정됨 | 「사람이 할 일」 H3-1~H3-6 (단계로 명시) |
| H5 | 환경 탓 「확인 불가」는 실패 횟수에 세지 않고 통과로도 치지 않는다. 같은 환경 문제가 2회 연속이면 멈춘다 | 결정됨 | 「환경 확인과 중단 조건」 |
| H7 | 주기 작업 간격 15분 | 기본안(사람 답 없음) | `policies.dart` 상수 (B5) |
| H8 | 디버그 전용 일회성 작업 시작 수단 | **G2 결과가 (B)일 때만 다시 묻는다** | O4 |
| H9 | 계정 값은 `harness/checks/android-login.sh` 로만 앱에 넣는다. 이번 스프린트에서는 **계정 값이 든 apk·테스트 정의 파일을 만들지 않는다**. apk·로그·커밋에 값이 없다 | 사람 지시(2026-12-04) | 「만들지 않는 것」, B2, O1 |
| — | 새 AVD `Pixel_6a`(RAM 4GB, API 35) | 환경 | 「환경 확인과 중단 조건」 |

**열린 질문 (사람이 정한다. 계약은 기본안으로 진행하고 막지 않는다. 막히는 것은 O1 뿐이며 O1 의 기본안은 「뺀다」다)**

| # | 질문 | 기본안 / 대안 |
|---|---|---|
| O1 | 3B 계약 「3C 계약으로 넘길 것」 10번(백그라운드 쪽 `integration_test`)은 **계정 값이 든 테스트 apk**(3B 의 H9 허락 절차)를 전제로 하고, 끝나면 앱이 지워져(G3b) 평가자의 로그인이 사라진다. 이번 H9(계정 값은 `android-login.sh` 로만)와 부딪친다 | **기본안(나)**: 3C 에서 뺀다(3B 에서도 통과 근거가 아니었다). 대안(가): 계정 값·네트워크 없이, 기기의 실제 SQLite 파일 위에서 **가짜 원격**으로 백그라운드 순수 진입점과 본체 쪽 연결이 WAL 로 동시에 열려도 `SQLITE_BUSY` 가 없는지만 보는 `integration_test`(값 없음, 끝나면 앱이 지워지므로 평가자가 맨 처음에 한 번만 돌리고 다시 로그인). 사람이 (가)를 고르면 계약에 단계 8 을 더한다 |
| O2 | 생성자가 **접근 토큰 만료 상태의 기기 자체 확인**(B17·B18 과 같은 시나리오)을 하려면 사람이 JWT 300초 창을 평가 전에 한 번 더 열어 줘야 한다 | 기본안: 정하지 않음. 정할 때까지 구현자는 단위 테스트(B12)와 G7 의 「만료 상태에서 별도 엔진이 세션을 복원·갱신하는지」 확인(JWT 가 3600 이어도 `exp` 가 지난 세션 파일을 `run-as` 로 만들어 보는 방법은 쓰지 않는다 — 계정 값·토큰을 다루게 됨)만 한다. 이 경우 B17·B18 은 평가자가 처음 기기에서 보므로 1회차 실패 가능성이 높다는 것을 알린다 |
| O3 | `sqliteBusyTimeoutMs` 의 값(명세에 없음, Q71) | 제안 5000ms, (새로 정함)·〔바뀔 수 있음〕. 사람 검토 요청 |
| O4 | G2 가 (B)(강제 실행이 직전 실행에서 15분 안이면 건너뛰어짐)일 때: (가) 실행마다 15분 이상 띄워 평가(시간표 (B), 약 75분) (나) 디버그 빌드에만 있는 일회성 작업 시작 수단(H8)을 허락 | 기본안 (가). **(B) 일 가능성이 높다**: WorkManager 는 주기 작업이 예정보다 일찍 실행되면 「before schedule」 로 미룬다고 알려져 있다. 확인은 G2 |
| O5 | `harness/sync-contract.md` 1.2 에 ITEM-109 줄(예: A4)을 더할지 | 사람 파일이라 이 계약은 고치지 않는다. 더하면 평가자가 그 줄을 기준으로 삼는다 |

## 이어받음 표 (3B 계약 「3C 계약으로 넘길 것」 → 이 계약)

| 3B 넘길 것 | 이 계약 |
|---|---|
| 1 사람 결정(당겨오기만·15분·JWT·H8·`workmanager`) | 위 표, 단계 2·4·6, B2·B5 |
| 2 SQLite WAL·busy timeout, G3a | 단계 3, B8 |
| 3 앞으로 올 때 로컬 관찰 다시 읽기 | 단계 5, B9 |
| 4 백그라운드 진입점·등록·B24 | 단계 4·6, B10·B11·B14 |
| 5 갱신 토큰 경합(Q70) | 단계 5·G7, B12·B17 |
| 6 만료 토큰의 끊긴 채 콜드 스타트(Q72) | B18 |
| 7 G2 강제 실행 | 단계 6, G2, 평가 시간표 |
| 8 ITEM-109 판정(무효 검사·프로세스 죽음) | B15·B16 |
| 9 logcat 청결 | B19 |
| 10 백그라운드 쪽 `integration_test` | **O1(기본안: 뺀다)** |
| 11 알려진 위험 | 「알려진 위험」 |
| 12 관련 질문 | 「동기화 영향」 |
| 3B 결과: G3b(통합 테스트는 끝나면 앱을 지움), 저널 모드 `delete`, P4 | O1, 단계 3, 「알려진 위험」 |
| 3B 한계 2개(Q74 걸림 기기 미재현, Q75 `changed` 경로는 단위로만) | 「알려진 위험」 |
| 3B 권장 2개(`deleteAccount` 15초는 스프린트 9, 시간 제한이 다른 요청을 끊음) | 「만들지 않는 것」·「알려진 위험」 |

## 제안 때 읽어서 확인한 사실 (설치 없이, 평가자가 같은 곳을 읽어 대조할 수 있다)

| 항목 | 확인 | 계약에 미치는 영향 |
|---|---|---|
| `workmanager` 최신 0.10.10 (Flutter ≥ 3.38 필요, 지금 3.47.9). 안드로이드 구현 `workmanager_android` 0.10.9, minSdk 23, `androidx.work:work-runtime` 2.11.2. 등록 API `Workmanager().initialize(callbackDispatcher)` 뒤 `registerPeriodicTask(uniqueName, taskName, {frequency, initialDelay, constraints, existingWorkPolicy, …})`, 진입점 안에서 `Workmanager().executeTask((taskName, inputData) {…})` | pub.dev 보관 파일을 읽음 | 버전은 설치할 때 잠금 파일에 적힌 값을 쓰고 progress 에 적는다. `existingWorkPolicy` 의 「유지」 값 이름은 구현자가 소스에서 확인한다 |
| `workmanager_android` 의 라이브러리 매니페스트가 `POST_NOTIFICATIONS`·`FOREGROUND_SERVICE`·`FOREGROUND_SERVICE_SHORT_SERVICE` 권한과 `SystemForegroundService`(shortService)를 **병합한다**. 앱의 **소스 매니페스트**에는 앞 두 권한이 이미 있다 | 같은 곳 | **소스 매니페스트는 바꾸지 않는다**(`sprint-0.sh` A10). 병합 결과에 새로 붙는 것(`FOREGROUND_SERVICE_SHORT_SERVICE`·서비스 항목)은 변경이 아니라 **기록**한다. 소스 매니페스트를 바꿔야만 동작하면 멈추고 알린다 |
| 별도 엔진: `BackgroundWorker` 는 작업마다 `FlutterEngine(applicationContext)` 를 만들어 `callbackDispatcher` 를 실행한다(앱 프로세스 안의 **둘째 엔진**, 앱이 죽어 있으면 프로세스를 새로 띄움). 일회성 작업은 실행 중인 주 엔진에서 돌 수도 있다는 코드도 있다 | 같은 곳 | 「`shareAcrossIsolates` 로는 못 푼다」는 3B 판단이 맞다. 주기 작업이 어느 엔진에서 도는지는 G2 에서 한 번 더 본다 |
| `drift_flutter 0.3.1`: `DriftNativeOptions(setup: void Function(CommonDatabase), databasePath, tempDirectoryPath, shareAcrossIsolates)` 가 있고 `setup` 은 **연결을 여는 쪽(백그라운드 isolate)** 에서 돈다. `shareAcrossIsolates` 문서: 「독립한 Flutter 엔진 사이에서는 동작하지 않는다」 | pub 캐시 `drift_flutter-0.3.1/lib/src/{connect,native}.dart` | `package:sqlite3` 를 가져오지 않고 인라인 람다(타입은 추론)로 쓴다. 테스트에서 플러그인 없이 열려면 `databasePath`·`tempDirectoryPath` 를 넘긴다(그 값만 다르고 `setup` 은 프로덕션과 같은 코드) |
| `supabase_flutter 2.18.3`: 세션은 `SharedPreferences` 의 키 `sb-<프로젝트 앞부분>-auth-token`(JSON)에 저장된다. `paused`·`detached` 에서 자동 갱신을 멈추고 `resumed` 에서 `startAutoRefresh()` 를 부른다 — **메모리 세션을 쓸 뿐 저장소를 다시 읽지 않는다.** `Supabase.initialize` 는 저장된 세션을 복원(`recoverSession`)하고 `detectSessionInUri` 기본 true | pub 캐시 `supabase_flutter-2.18.3/lib/src/{supabase_auth,local_storage,supabase}.dart` | 별도 엔진의 `SharedPreferences` 는 Dart 쪽 캐시가 따로라 **본체의 메모리 세션과 저장소가 어긋날 수 있다**(Q70). 본체가 `resumed` 에서 저장소를 다시 읽어 세션을 맞추는 코드가 필요하다. 백그라운드 초기화는 `autoRefreshToken: false`·`detectSessionInUri: false` 로 한다(구현자가 게이트 G7 에서 확인) |
| 기존 `SyncEngine.pull()`: 실패하면 `_scheduleRetry()` 가 `syncRetryIntervalMs` 뒤 **`flush(force: true)` 와 `pull()`** 을 부르는 타이머를 건다. `start()` 는 구독·`flush` 도 한다 | `app/lib/data/sync/sync_engine.dart` 751~759·1007~1038행 | 그대로 백그라운드에서 `pull()` 을 부르면 실패 때 **대기열 보내기**가 일어나 H2 를 깬다. **엔진에 「당겨오기만」 경로가 필요하다**(단계 4). `lib/data/sync` 는 허용 경로다 |
| `SyncLifecycleObserver`: `paused`·`hidden`·`detached` 에서 `setForeground(false)` 로 실시간 구독을 내린다 | `app/lib/data/sync/sync_lifecycle.dart` | 앱을 홈으로 보내면 구독이 내려가므로 「실시간 신호 없이」 조건이 선다. 단 내려가는 데 시간이 든다 → B15 의 대기 |
| 3B 평가자 스크립트는 DB 를 복사할 때 `-wal`·`-shm` 을 함께 복사한다 | `harness/checks/sprint-3B-android.sh` 9·150행 | WAL 전환 뒤에도 같은 방식으로 판정할 수 있다 |

## 이번 스프린트에서 만드는 것

구현은 **번호 순서대로** 한다. 각 단계 끝에 `flutter analyze`(경고 0)와 `flutter test`(VM)를 통과시키고 커밋한다(CLAUDE.md §5). `lib/core/` 는 `policies.dart` 만 바꾼다. 파일은 하나씩 지정해 add 한다(`git add -A` 금지). 커밋 제목에 숫자를 넣지 않고 꼬리말에 시스템이 정한 공동 작성자 줄을 붙인다. `git push` 는 하지 않는다.

**공통 약속**
- `lib/data/sync/` 는 시계·타이머를 직접 읽지 않는다. `Clock`·`Scheduler` 를 주입받는다. 새 테스트는 가짜 원격·가짜 시계로 **실제로 기다리지 않고** 돈다(예외: SQLite 의 busy 대기는 실제 시간이라 단계 3 의 테스트만 1초 안쪽으로 기다린다).
- 정책 값은 `lib/data`·`lib/platform`·`lib/app`·`lib/features`·`main.dart` 에 숫자로 적지 않는다. 새 값은 `policies.dart` 에 (새로 정함)·질문 번호·spec § 주석과 함께 상수로 둔다. **새 상수는 정확히 둘**이다:
  - `/// 00 §8.1 당겨오는 때 「주기 작업(백그라운드)」 (새로 정함) 〔바뀔 수 있음〕 — 명세에 간격이 없다. 안드로이드 WorkManager 의 최소 주기 15분. Q65 (1), H7.` → `const int periodicPullIntervalMs = 900000;`
  - `/// B-flutter §4.3 로컬 DB, 00 §8.1 (새로 정함) 〔바뀔 수 있음〕 — 본체와 백그라운드가 같은 SQLite 파일을 열 때 잠금을 기다리는 시간. 사람 검토 요청(O3). Q71.` → `const int sqliteBusyTimeoutMs = 5000;`
- **플랫폼 분리**: `package:workmanager`·`dart:io` 는 `lib/platform/background_sync/android/` 안에서만 가져온다. 웹·VM 테스트는 조건부 내보내기의 스텁을 쓴다(조건 키는 3B 의 `connectivity` 와 같은 방식, VM 테스트가 안드로이드 구현을 고르지 않도록 플러그인 쪽은 인터페이스로 주입).
- **소스 매니페스트는 건드리지 않는다.** `lib/features/**`·`lib/dev/**`·`lib/core/rules/**`(policies 제외)·`supabase/`·`app/web/` 도 변경 0.
- 로그에 제목·이메일·토큰을 쓰지 않는다. 새로 남기는 로그는 아래 표지 세 가지뿐이다: `[sync-periodic-pull] start`, `[sync-periodic-pull] end pulled|noSession|error`, 그리고 복구 표지(3B 것, 그대로).

### 단계 1 — 읽기 확인 (코드 없음)
1. 위 「제안 때 읽어서 확인한 사실」 중 설치 뒤에야 확인되는 것(`existingWorkPolicy` 값 이름, 매니페스트 병합 결과)을 `progress.md` 에 적는다.

### 단계 2 — 패키지 (`build(3C)`)
2. `pubspec.yaml` 의 `dependencies` 에 `workmanager` 하나만 더한다(dev 의존성 추가 0, 다른 패키지 추가 0). 사용자 허락은 CLAUDE.md §8 의 「B-flutter.md 에 적힌 것은 바로 써도 된다」다. `app/android/` 에서 gradle 설정만 필요하면 바꾼다(소스 매니페스트 제외).
3. **게이트 G1**: `flutter analyze` 0, `flutter build apk --debug --dart-define-from-file=.env.test` 성공, `flutter build web --dart-define-from-file=.env.test` 성공, `pubspec.lock` 에서 **`drift`·`drift_flutter`·`sqlite3`·`sqlite3_flutter_libs` 버전이 그대로**(바뀌면 `app/tool/build_web_db_assets.sh` 를 다시 돌려야 하므로 멈추고 알린다). 새로 잠금에 들어온 패키지 이름·버전, 병합 매니페스트에 새로 붙은 권한·서비스를 progress 에 적는다. 실패하면 중단한다.
4. 커밋: `build(3C): 주기 동기화용 workmanager 패키지 추가`. 관련: ITEM-109.

### 단계 3 — 안드로이드 SQLite 동시 접근 (Q71 (1), `feat(3C)` + `test(3C)`)
5. `lib/data/local/open_database.dart` 의 `driftDatabase` 에 `native: DriftNativeOptions(setup: …)` 로 `PRAGMA journal_mode=WAL`, `PRAGMA busy_timeout=<sqliteBusyTimeoutMs>`. `setup` 은 isolate 로 보내지므로 **닫힌 변수를 쓰지 않는 람다**(타입 추론)이고 상수는 최상위 값을 읽는다. `package:sqlite3` 를 가져오지 않는다. `shareAcrossIsolates` 는 켜지 않는다. 웹 옵션은 바꾸지 않는다. 프로덕션과 테스트가 **같은 옵션을 만드는 코드 한 곳**을 쓴다(복사 금지, D2).
6. **게이트 G3a**: 임시 폴더의 파일 DB 를 같은 옵션으로 두 연결로 열어(B8) 확인한다. 지금 안드로이드 DB 는 저널 모드 `delete`(3B 기록)이므로 **이미 있는 DB 파일이 처음 열릴 때 WAL 로 바뀌는지**도 본다(기존 설치 → 갱신 시나리오: `delete` 모드 파일을 만들어 두고 새 옵션으로 열면 `wal`). DB 경로(`/data/data/io.github.ppnavillera.halilapp/app_flutter/todo_<사용자 ID>.sqlite`)와 이제 `-wal`·`-shm` 이 생긴다는 것을 progress 에 적는다.
7. 커밋: `feat(3C): 안드로이드 로컬 DB 를 WAL 과 busy timeout 으로 연다`, `test(3C): …`. 관련: ITEM-109, Q65, Q71.

### 단계 4 — 백그라운드 순수 부분 (Q65 (2), Q69, `feat(3C)` + `test(3C)`)
8. **엔진에 「당겨오기만」 경로**: 위 사실표대로 `pull()` 은 실패 때 보내기를 부르는 재시도 타이머를 건다. 백그라운드용으로 **재시도 타이머를 걸지 않고 보내기도 하지 않는 한 번짜리 당겨오기**(예: 엔진 생성 옵션 또는 별도 진입점)를 `lib/data/sync/` 에 만든다. 기존 앞쪽 경로(`start`·`pull`·`flush`)의 동작은 바뀌지 않는다(스프린트 3·3B 단위 테스트가 그대로 통과).
9. **순수 진입 함수** `lib/data/sync/background_pull.dart`(순수 Dart, `dart:io`·플러그인 없음): `Future<BackgroundPullResult> runPeriodicPull({…주입…})`. 주입: 저장된 세션 확인·복원 함수, 사용자 DB 열기 함수, 원격, `Clock`, `Scheduler`, 로그 함수. 동작은 3B 계약 단계 7 의 21번(원문 `deec2de`)을 따른다: (가) 복원된 세션이 없으면 DB 를 열지 않고 원격을 부르지 않으며 결과 `noSession`; (나) 있으면 사용자 DB 를 열고 위 8번 경로로 **한 번 당겨오고** DB 를 닫으며 결과 `pulled`(구독 0·쓰기 보내기 0·알림 재예약 0); (다) 어디서든 오류(네트워크·원격·DB·세션 갱신)가 나면 예외를 밖으로 내지 않고 결과 `error`, DB 는 닫힘; (라) 시작·끝 표지를 `debugPrint` 로 남긴다. 어떤 결과에서도 이 함수의 호출자는 WorkManager 에 「성공」을 돌려준다(Q76, 다음 주기가 재시도, 당겨오기는 같은 행을 두 번 받아도 `version` 큰 쪽만 남아 멱등이다).
10. 커밋: `feat(3C): 주기 당겨오기 순수 부분`, `test(3C): …`. 관련: ITEM-109, Q65, Q69, Q76.

### 단계 5 — 앞으로 올 때 다시 읽기와 세션 경합 완화 (Q71 (2), Q70, `feat(3C)` + `test(3C)`)
11. **앞으로 올 때 로컬 관찰 다시 읽기**: 다른 엔진(백그라운드)이 쓴 행은 본체의 `watch` 에 알림이 가지 않으므로, 앱이 `resumed` 가 될 때 drift `markTablesUpdated` 로 관찰 스트림을 다시 읽게 한다. 위치는 `lib/app` 또는 `lib/data/local`(`lib/features` 는 바꾸지 않는다).
12. **갱신 토큰 경합 완화(Q70, 방식은 구현자가 정해 Q65 메모·progress 에 적는다)**: 위 사실표대로 SDK 는 `resumed` 때 저장소를 다시 읽지 않는다. 결과 조건은 B12·B17 이다. 가능한 방식(구속 아님): 백그라운드는 자동 갱신 타이머 없이(`autoRefreshToken: false`) 접근 토큰이 만료일 때만 한 번 갱신해 **같은 저장소에 쓰고**, 본체는 `resumed` 에서 저장된 세션을 다시 읽어(`SharedPreferences.reload()` 뒤 `recoverSession`) SDK 의 `startAutoRefresh()` **보다 먼저** 메모리 세션을 맞춘다. 저장소에 세션이 없으면(로그아웃) 본체는 건드리지 않는다.
13. **게이트 G7 (별도 엔진 초기화, 에뮬레이터)**: 단계 6 의 apk 로 `Supabase.initialize`·세션 복원·DB 열기가 헤드리스 엔진(`DartPluginRegistrant.ensureInitialized()` 뒤)에서 되는지, `app_links` 같은 플러그인이 예외를 내지 않는지 logcat 의 `[sync-periodic-pull] start`→`end pulled` 로 본다. 안 되면 원인을 progress 에 적고 초기화 옵션(`detectSessionInUri: false` 등)으로 고친다. 고칠 수 없으면 멈추고 알린다.
14. 커밋: `feat(3C): 앞으로 올 때 로컬 관찰을 다시 읽는다`, `feat(3C): 백그라운드와 본체 사이 세션 경합 완화`, 각 `test(3C)`. 관련: ITEM-109, Q70, Q71.

### 단계 6 — 플랫폼 부분: 진입점·등록 (`feat(3C)` + `test(3C)`)
15. `lib/platform/background_sync/{background_sync.dart(조건부 내보내기: 웹·테스트 = 아무것도 안 하는 스텁), android/…}`: (가) **세션이 있는 앱이 열린 뒤**(로그인된 사용자 ID 가 정해진 때, `SyncSession` 시작 부근에서 주입된 인터페이스로) 한 번 `Workmanager().initialize(callbackDispatcher)` 와 `registerPeriodicTask`(고유 이름 `sync-periodic-pull`, 간격 = `periodicPullIntervalMs` 를 `Duration` 으로, 기존 것이 있으면 **유지**)를 부른다. 세션이 없으면 부르지 않는다. 앱을 몇 번 열어도 작업이 하나다. 로그아웃 때의 취소는 4단계(Q17)라 이번에 만들지 않는다. (나) 백그라운드 진입점은 `@pragma('vm:entry-point')` 최상위 함수: `DartPluginRegistrant.ensureInitialized()` 뒤 **같은 환경 값**(`String.fromEnvironment`)으로 Supabase 를 `autoRefreshToken: false` 로 초기화하고 저장된 세션을 복원해 단계 4 의 `runPeriodicPull` 을 부른 뒤 항상 성공을 돌려준다. 위젯·단위 테스트는 실제 플러그인을 부르지 않고 인터페이스 가짜를 쓴다.
16. **게이트 G2 (강제 실행이 어떻게 동작하는지 — 평가 시간표를 정하는 확인, 에뮬레이터)**: 디버그 apk 를 올리고 사람이 `android-login.sh` 로 로그인한 뒤 logcat 표지와 기기 시각으로 본다. (가) 등록 직후 **자동 첫 실행**이 있는지(`start` 표지의 시각). (나) `dumpsys jobscheduler` 에서 이 앱의 WorkManager 작업 번호를 **매번 다시 읽어** `adb shell cmd jobscheduler run -f io.github.ppnavillera.halilapp <번호>` 를 ① 마지막 실행(자동 포함)으로부터 15분 이상 지난 뒤 ② 15분 안에서 돌린다. ①은 표지 쌍이 나와야 한다. ②는 (A) 표지가 나온다 → 연달아 돌 수 있다, (B) 표지가 없고 logcat 의 `WM-…` 로그에 「일정보다 일찍 실행」(before schedule) 건너뜀이 남는다 → 평가자가 실행마다 직전 실행으로부터 15분 이상 띄워야 한다. 결과 (A)/(B), 건너뜀 로그 줄, 작업 번호를 찾는 명령, 실행이 **어느 엔진·프로세스**(앱이 앞/뒤/죽음 각각)에서 돌았는지를 progress 에 적는다. 어느 때도 표지가 안 나오면(①도 실패) 그때만 중단하고 보고한다. **기준은 「디스패치됐는가」가 아니라 「표지가 나왔는가」다.**
17. 커밋: `feat(3C): 주기 당겨오기 작업 등록과 백그라운드 진입점`, `test(3C): …`. 관련: ITEM-109, Q65, Q69, Q76.

### 단계 7 — 마무리 (평가 가능 상태)
18. **자체 점검(통과 선언 아님)**: `flutter analyze` 0, `flutter test`(VM), `flutter test --platform chrome test/core` 와 drift 를 가져오지 않는 새 순수 Dart 테스트(`background_pull` 등, 파일 머리에 `@TestOn('vm')` 없음), `TZ=America/New_York flutter test test/core`, apk·web 빌드, `bash harness/checks/policy-literals.sh`, `./init.sh --test` 후 `env -u SPRINT3B_ANDROID bash harness/checks/run-all.sh`(**`SPRINT3B_ANDROID=1` 로 돌리지 않는다**, P6). 에뮬레이터: G2·G7 결과 정리.
19. `docs/open-questions.md` 의 Q65·Q69~Q72 에 구현 메모, Q76 갱신은 계약과 별도의 `docs(spec)` 커밋. `harness/progress.md` 에 기록: 스프린트 id, 한 일, G1·G2·G3a·G7 결과, DB 경로와 저널 모드(`wal`), 갱신 토큰 경합 완화 방식, 새 정책 상수 둘, 임시 처리 목록, 남은 문제, 사람이 할 일.

## 만들지 않는 것

- **백그라운드에서 대기열 보내기**(Q69), 백그라운드 알림 재예약(00 §8.1 표의 「알림 재예약」은 5단계), 백그라운드 실시간 구독.
- **서버 변경**: `supabase/` 전부. `db-push-test.sh`·`db-test-remote.sh` 를 쓰지 않는다.
- **정식 화면·설정·로그아웃**(Q17): 로그아웃 때 주기 작업 취소, 설정에서 동기화 끄기·간격 바꾸기는 4단계 이후다. 화면 변경 0.
- **계정 값이 든 apk·테스트 정의 파일·`integration_test` 계정 로그인**(H9, O1). 3B 의 `app/tool/run_integration_test.sh`·`integration_test/edit_title_test.dart` 는 그대로 둔다.
- **그 밖의 새 패키지**, `app/web/` 의 drift 자산 재생성, 소스 매니페스트 변경, 새 `.env.*`, service role 키를 클라이언트·`app/.env*` 에 넣는 것, `docs/` 명세 파일 수정(`open-questions.md` 추가는 한다), `features.json` 의 `passes`·`steps`·`sprint` 수정, `lib/dev`·`lib/features/**` 변경.
- **`GuardedRemote` 의 `deleteAccount` 15초 제한**(3B 평가자 권장 1): 스프린트 9 계약에서 정한다. 건드리지 않는다.
- 배터리 최적화·제조사 정책에 맞춘 지연 대응(검사는 `adb` 강제 실행).
- 시연용 프로젝트 반영.

## 알려진 위험 (평가자가 알아 둘 것)

- **갱신 토큰 경합**(Q70): 본체(메모리 세션)와 별도 엔진(저장소 세션)이 같은 갱신 토큰을 따로 쓰면 서버가 앞 것을 폐기해 세션이 깨진다. 접근 토큰이 실제로 만료돼야 재현되므로 JWT 300초가 필요하다(H3).
- **SQLite 동시 접근**: WAL·busy timeout 은 파일 잠금만 막는다. 다른 엔진의 쓰기는 본체 `watch` 에 안 닿는다 → 앞으로 올 때 다시 읽기. **앱이 이미 앞에 있을 때 주기 작업이 돌면 화면이 낡아 보일 수 있다**(알려진 한계, 주기 작업은 앱이 뒤에 있을 때를 가정). 기존 설치의 DB 파일은 처음 열릴 때 `delete` → `wal` 로 바뀐다(되돌릴 수 없는 파일 형식 변경이 아니라 같은 SQLite 가 읽는 모드 변경).
- **강제 실행이 간격 안에서 건너뛰어질 수 있다**(G2 (B)): 그러면 실행마다 15분 이상 띄워야 한다(평가 시간표). 등록 직후 자동 첫 실행이 한 칸을 쓴다.
- **`am force-stop` 은 예약된 작업도 지운다**: ITEM-109 의 「프로세스가 죽은 상태」는 `am kill` 로 한다. 3B 의 ITEM-108(`force-stop`)과 섞지 않는다.
- **같은 패키지 이름·한 계정**: 안드로이드 검사와 웹 E2E 를 같은 시각에 돌리면 서로 영향을 준다(`run-all.sh` 는 안드로이드를 `SKIP`). 3B 의 `sprint-3B-android.sh` 와 3C 스크립트도 따로 돈다.
- **3B 한계 2개 승계**: (1) 원래의 「끊기기 전 연결에 걸림」(Q74)은 기기에서 재현되지 않았고 단위 테스트가 근거다. (2) 연결 종류 바뀜(`changed`, Q75)은 단위 테스트로만 덮인다. 3C 의 회귀(B20)에서 이 둘이 다시 흔들리면 3C 의 책임이 아니라 3B 한계로 분류한다.
- **3B 권장 2개 승계**: `GuardedRemote` 가 `deleteAccount` 도 15초로 감싼다(스프린트 9 계약에서 결정). 시간 제한이 `resetConnections` 로 다른 진행 중 요청(당겨오기 등)도 끊는다(일시 오류로 다시 하므로 손실 없음).
- **P4 승계**: 3B B14 의 Y 삭제 문장(「`trash_tasks` 1건…」)은 1T 임시 동작(삭제 버튼이 바로 R4)에 기댄다. 6단계가 되돌리기 대기로 바꾸면 그 문장과 3B 회귀(B20)의 해당 줄이 바뀐다 — 3C 에서는 현재 동작 그대로 회귀로 본다.
- **G3b**: `flutter test` 통합 테스트는 끝나면 앱을 지운다. 이번 계약은 통합 테스트를 만들지 않는다(O1 기본안).
- **에뮬레이터 부하**(`Pixel_6a`, RAM 4GB): 3B 검수에서 호스트 load 와 입력 누락으로 환경 중단이 두 번 있었다. 아래 H5 규칙.
- 작업 한 번의 총 시간 상한 상수는 만들지 않는다. 요청 하나는 `remoteRequestTimeoutMs`(15초)로 끊기므로 당겨오기 한 번은 유한하다. 상한이 필요해지면 새 질문으로 올린다.

## 환경 확인과 중단 조건

「확인 불가」는 통과가 아니다. **H5**: 환경 탓 「확인 불가」(입력 누락·덤프 지연·호스트 과부하 등, 앱 코드와 무관하다고 근거를 댈 수 있는 것)는 3회 실패 한도에 세지 않고 통과로도 치지 않는다. **같은 환경 문제가 2회 연속이면 멈추고 사람에게 알린다.** 3B 의 E0~E8(접속·디스크·에뮬레이터 부팅·`/data` 여유·영어 자판·덤프 시간·비행기 모드·기록)을 그대로 쓴다. 새로 더하는 것:

| # | 확인 | 중단 조건 |
|---|---|---|
| E9 | 호스트 1분 load 가 판정 구간의 시작·끝 모두 10 이하(3B 3회차 규칙). 넘으면 그 구간은 H5 환경 불확인 | 같은 문제 2회 연속 |
| E10 | `dumpsys jobscheduler` 로 이 앱의 WorkManager 작업 번호를 읽을 수 있다(로그인 뒤) | 읽을 수 없으면 B14 이후 판정 불가 → H5 가 아니라 앱 쪽 원인부터 본다(등록 안 됨이면 B14 FAIL) |

## 시각과 로그 수집 규칙 (3B 와 같음, 3C 몫만 적는다)

- **시계는 기기 하나**: 모든 시각을 `adb shell date +%s%3N` 와 `logcat -v epoch`(기기 시계)로 적는다. 호스트 시계와 섞지 않는다.
- **logcat 은 처음부터 끝까지 백그라운드로 계속 받는다**(`-c`·`-G` 뒤). 끝에 `-d` 덤프로 판정하지 않는다.
- **로컬 DB 복사**: `run-as` 로 본 파일과 `-wal`·`-shm` 을 **함께** 복사해 호스트에서 읽는다(WAL 전환 뒤에는 새 행이 `-wal` 에만 있을 수 있다). 「처음 보인 시각」은 새 값이 처음 보인 폴링의 시작 시각이다.
- **표지**: 주기 작업은 앱 프로세스 안의 둘째 엔진(또는 새 프로세스)에서 돌아도 같은 logcat 태그 `flutter` 로 나온다(디버그 apk). 표지 시각은 기록하고, 「표지가 나왔는가」가 기준이다.
- 서버 확인은 사용자 토큰 REST(service role 키 없음). 웹 쪽 변경(두 번째 클라이언트)은 평가자 스크립트가 사용자 토큰 REST 로 넣는다. 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6 `purge_tasks(p_skip_trash)` 로 지운다.

## 사람이 할 일 (번호로 명시)

생성자는 계정 값을 읽거나 입력하지 않는다. 평가자 스크립트는 3B 처럼 `env.sh` 로 읽되 출력하지 않는다. **JWT 설정은 검사용 프로젝트에서만, 사람이 대시보드에서 직접** 바꾼다(시연용 프로젝트는 건드리지 않는다. 에이전트는 서버 설정을 바꿀 수 없다).

| # | 시점 | 누가 | 할 일 |
|---|---|---|---|
| H3-0 | 계약 승인 뒤, 구현 전 | 사람 | O1(백그라운드 `integration_test`), O2(생성자 만료 토큰 확인 창), O3(busy timeout 5000ms), O4(G2 가 (B)일 때)를 정한다. 정하지 않으면 기본안으로 진행 |
| H3-1 | 구현이 끝나고 평가자를 부르기 전 | 오케스트레이터 | 사람에게 「3C 검수 2단계에서 JWT 만료를 300초로 바꿔야 한다. 평가 시간표의 2단계 길이(아래)만큼 켜 둔다」고 알린다 |
| H3-2 | **1단계(JWT 3600) 검수가 끝난 뒤** | 평가자 → 오케스트레이터 → 사람 | 평가자는 1단계 결과를 평가 파일에 쓰고 「대기: 사람 작업 H3-2」 로 멈춘다. 사람이 **검사용 프로젝트**의 JWT expiry 를 **300초**로 바꾼다 |
| H3-3 | 사람이 바꾼 뒤 | 평가자 | 이미 받은 토큰은 3600초가 남아 있으므로 **`pm clear` → `android-login.sh` 로 다시 로그인**한다. 새 세션의 `expires_in` 이 300 인지 **값 출력 없이** 확인하고 아니면 2단계를 시작하지 않는다(환경 불확인, H5) |
| H3-4 | 2단계 동안 | 평가자 | **웹 `run-all.sh`·REST 를 직접 쓰는 긴 E2E 는 2단계 안에서 돌리지 않는다**(사용자 토큰이 5분에 만료된다). 정적·단위·웹 회귀·3B 안드로이드 회귀는 모두 1단계에 한다 |
| H3-5 | 2단계가 끝난 직후(통과·실패·H5 중단 모두) | 오케스트레이터 → 사람 | 사람이 JWT expiry 를 **3600초**로 되돌린다 |
| H3-6 | 되돌린 뒤 | 평가자 또는 사람 | 새 로그인의 `expires_in` 이 3600 인지 확인한다(못 하면 평가 결과 「확인 필요」에 적고 사람이 되돌렸다고 알린 것을 기록) |

검수가 여러 회차이면(수정 후 재검수) H3-1~H3-6 을 회차마다 다시 한다. 3600 으로 되돌리기 전에 다음 회차를 시작하지 않는다.

## 평가 시간표 (G2 결과별, 평가자 계획용)

단위: 분. 15분 간격 건너뜀 때문에 (B) 에서는 기다림이 길다. 기다리는 동안 다른 3C 정적 검사는 돌려도 되지만 **같은 계정의 웹 E2E 와 안드로이드 검사는 겹치지 않게** 한다.

| 단계 | 내용 | (A) 연달아 가능 | (B) 15분 띄움 |
|---|---|---|---|
| 1단계 (JWT 3600) | 정적·단위(VM·Chrome·뉴욕)·웹 `run-all` → 3B 안드로이드 회귀(B20, 따로) → `pm clear`·로그인·B14 등록 확인 → 자동 첫 실행 R0 시각 기록 → B15(무효 검사 + 실행 R1, 한 번 더 R2) → B16(프로세스 죽음 R3) → B19 | 약 40 | 약 70 (R1 ≥ R0+15, R2 ≥ R1+15, R3 ≥ R2+15) |
| H3-2~3 | 사람 작업(JWT 300초), 다시 로그인 | 5~10 | 5~10 |
| 2단계 (JWT 300) | 로그인 5분 이상 뒤 접근 토큰 만료 확인(`exp`) → B17 (가)(나), B18 | 약 20 | 약 45 (R4·R5 도 15분 띄움, 앞의 대기와 겹쳐 쓴다) |

JWT 300초를 켜 둘 시간은 (A) 약 25분, (B) 약 50분이다. 사람이 이 시간만큼 기다려 줘야 한다.

## 검증 기준 (평가자가 실제로 확인할 항목)

> 확인 방식: **자동** = 평가자가 검증 스크립트로 판정 / **직접** = 눈으로 보거나 읽어야 하는 것 / **단위** = `flutter test`. 스크립트: `sprint-3C.sh`(정적·단위·범위), `sprint-3C-android.sh`(에뮬레이터 `adb`, `SPRINT3C_ANDROID=1` 일 때만, 아니면 `SKIP` 한 줄 + exit 0). 안드로이드 판정은 **평가자가 `adb`(uiautomator, `input`, `cmd jobscheduler`)로 직접 조작**한다. 시간 제한은 `sync-contract.md` §2(`SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 5000, `STEP_LIMIT` 20000). **넘으면 FAIL**이고 다시 돌려 통과시키지 않는다(환경 불확인 규칙 H5 의 예외만 3B 3회차 규칙을 따른다).

| # | 기준 (확인 가능한 문장) | 근거 § | 확인 방식 | 유형 | 비고 |
|---|---|---|---|---|---|
| **범위·정적** | | | | | |
| B1 | `21a9790..<마지막 구현 커밋>` 의 바뀐 파일이 모두 허용 경로이다: `app/lib/{app,data,platform}/**`, `app/lib/main.dart`, `app/lib/core/rules/policies/policies.dart`, `app/android/**`(소스 매니페스트 제외), `app/test/**`, `app/tool/**`, `app/integration_test/**`, `app/pubspec.yaml`, `app/pubspec.lock`, `docs/open-questions.md`, `harness/progress.md`, 이 계약 파일. `supabase/`·`app/web/`·`app/lib/dev/`·`app/lib/features/**`·`app/lib/core/rules/`(policies 제외)·소스 AndroidManifest·`harness/features.json`·`harness/criteria.md`·`harness/sync-contract.md`·`CLAUDE.md` 변경 0 | 계약 | 자동 | 정상 | 평가자 커밋(`harness/checks/sprint-3C*`, `harness/evaluations/sprint-3C.md`, 갱신한 기존 스크립트)은 평가자가 제외 범위를 고정해 적는다. 비교 범위의 끝은 구현 마지막 커밋으로 고정 |
| B2 | `pubspec.yaml` 에 새로 생긴 의존성 이름이 `workmanager`(dependencies)뿐이고 dev 추가 0, 금지 목록(`go_router`·`uuid`·`web`·`freezed`·`json_serializable`·`riverpod_generator`·`intl` 직접)은 그대로 없다. `pubspec.lock` 에서 `drift`·`drift_flutter`·`sqlite3`·`sqlite3_flutter_libs` 버전이 BASE 와 같다. 새 `.env.*` 0, service role 키 모양 0, **커밋된 파일·커밋 메시지·패치에 검사용 계정 이메일·비밀번호 값 0**(일치 수만 센다), `app/build`·`app/.dart_tool` 이 git 에 하나도 없다 | CLAUDE.md §7·§8, H9 | 자동 | 정상 | 계정 값 apk 를 만들지 않았으므로 `app/build` 의 apk 에도 값이 없어야 한다(평가자가 만든 apk 항목 대조) |
| B3 | 서버 불변: `supabase/` 변경 0, `db-push-test.sh`·`db-test-remote.sh` 를 구현자가 부르지 않았다 | 계약 | 자동 | 정상 | |
| B4 | 플랫폼 분리: `package:workmanager` 를 가져오는 파일이 `lib/platform/background_sync/android/` 안에만 있다. `lib/data`·`lib/features`·`lib/app` 에 `dart:io`·`kIsWeb`·`defaultTargetPlatform`·`workmanager` 0. `lib/platform/background_sync/background_sync.dart` 는 조건부 내보내기이고 스텁이 있다. `flutter build web` 이 성공한다. `lib/core/rules/` 는 여전히 순수(`rules_purity_test`) | B-flutter §2·§3 | 자동 | 정상 | `workmanager_web` 이 웹 플러그인 등록 코드에 들어갈 수 있어 웹 번들 문자열 0 은 요구하지 않는다 |
| B5 | 정책 값: `policies.dart` 의 추가 줄 중 주석이 아닌 줄이 **정확히** `const int periodicPullIntervalMs = 900000;` 와 `const int sqliteBusyTimeoutMs = 5000;` 두 줄이고 지운 줄 0, 각 상수 바로 위 주석에 (새로 정함)·Q65 (1)/Q71·§ 가 있다. `lib/data`·`lib/platform`·`lib/app`·`lib/features`·`main.dart` 에 900000·5000·`minutes: 15` 리터럴 0, 간격은 상수를 가져다 쓴다. `lib/data/sync` 에 `DateTime.now`·`Timer`·`Future.delayed`·`sleep`·`.timeout(` 직접 호출 0 | CLAUDE.md §2 | 자동 | 정상 | 후보 판단은 평가자(`policy-literals.sh`) |
| B6 | `flutter analyze` 이슈 0, `flutter test` 전부 통과·건너뜀 0·이름에 § 없는 테스트 0, `flutter test --platform chrome test/core`(+ 새 순수 Dart 테스트) 통과, `TZ=America/New_York flutter test test/core` 통과 수가 서울과 같다, `flutter build apk --debug`·`flutter build web`(`--dart-define-from-file=.env.test`) 성공 | CLAUDE.md §5 | 자동 | 정상 | |
| B7 | 소스 매니페스트의 권한·receiver·service·activity 속성이 BASE 와 같다(`sprint-0.sh` A10 통과). 병합 결과에 새로 붙은 항목은 progress 에 기록돼 있다 | 스프린트 0 | 자동 | 정상 | 소스를 바꿔야 했다면 멈추고 알린 기록이 있어야 한다 |
| **단위** | | | | | |
| B8 | **WAL·busy timeout(G3a)**: 임시 폴더의 파일 DB 를 프로덕션과 같은 옵션으로 열면 `journal_mode=wal`, `busy_timeout`==`sqliteBusyTimeoutMs`. 같은 파일을 연 두 연결에서 한쪽이 쓰기 트랜잭션을 쥔 동안 다른 쪽 쓰기가 busy timeout 안에서 기다렸다 성공하고 `SQLITE_BUSY`·`database is locked` 예외가 없다(경계: 쥔 시간이 timeout 보다 짧으면 성공, 길면 실패 — 값은 시험용으로 짧게 넘길 수 있다). 한 연결이 쓴 행을 다른 연결이 읽는다. `delete` 모드로 만들어 둔 기존 파일이 새 옵션으로 열리면 `wal` 이 된다. 웹 쪽 옵션은 바뀌지 않았다 | Q65·Q71 | 단위 | 정상·경계 | VM 전용(파일 DB). 값은 정책 상수로 읽는다 |
| B9 | **앞으로 올 때 다시 읽기**: 같은 파일을 연 다른 연결이 쓴 행은 이 연결의 `watch` 에 자동으로 오지 않고(기록용 단정), `resumed` 처리 뒤에는 그 행이 `watch` 에 나온다. `inactive`·`paused` 에서는 다시 읽지 않는다 | Q71 (2) | 단위 | 정상 | |
| B10 | **백그라운드 순수 진입**(가짜 원격·가짜 시계·가짜 세션): (가) 세션 없음 → DB 열기 0·원격 호출 0·결과 `noSession`. (나) 세션 있음 → 당겨오기(읽기) 호출이 있고 **구독(채널 join) 0·쓰기 원격 호출(`updateRow`·`insertRow`·`rpc` 등) 0·알림 재예약 0**, 끝에 DB 닫힘, 결과 `pulled`. 대기열에 보류 쓰기가 있어도 보내지 않는다. (다) 원격 오류·세션 갱신 실패·DB 열기 오류 각각 → 예외가 밖으로 나오지 않고 `error`, DB 닫힘, **가짜 시계를 `syncRetryIntervalMs` 이상 앞으로 돌려도 추가 원격 호출 0·재시도 타이머 0**(`flush`·`pull` 재시도 없음). (라) 표지가 정확히 `[sync-periodic-pull] start` / `[sync-periodic-pull] end <결과>`, 로그에 제목·토큰 없음. (마) 기존 앞쪽 경로(`start`·`pull`·`flush`)는 실패 때 여전히 재시도 타이머를 건다(회귀 대조) | 00 §8.1 주기 작업, Q65·Q69·Q76 | 단위 | 정상·예외 | 순수 Dart(Chrome 에서도). 호출자는 어떤 결과든 WorkManager 에 성공을 돌려주는지도 가짜로 본다 |
| B11 | **등록 규칙**(플러그인 자리에 가짜): 세션이 있을 때만 `initialize`·`registerPeriodicTask` 를 부른다(세션 없음 → 0회). 고유 이름 `sync-periodic-pull`, 간격 = `periodicPullIntervalMs`, 기존 작업 유지 정책, 두 번 불러도 같은 인자(작업 하나). 웹·테스트 스텁은 아무것도 하지 않는다 | Q65 (1), H7 | 단위 | 정상 | 로그아웃 때 취소는 4단계(Q17)라 보지 않는다 |
| B12 | **세션 경합 완화**(가짜 세션 저장소·가짜 시계): (가) 백그라운드는 접근 토큰이 만료일 때만 한 번 갱신하고 같은 저장소에 쓰며 자동 갱신 타이머를 만들지 않는다, 만료가 아니면 갱신하지 않는다. (나) `resumed` 에서 저장소의 세션이 메모리 세션보다 새로우면(갱신 토큰이 다르면) 메모리를 저장소 값으로 맞춘 **뒤에** 자동 갱신을 시작한다. 저장소에 세션이 없으면 건드리지 않는다. (다) 갱신이 네트워크 오류로 실패하면 세션을 지우지 않는다 | 00 §6, Q70 | 단위 | 정상·예외 | 방식은 구현자가 정한다(progress·Q65 메모). 결과 조건만 판정 |
| **안드로이드 직접 (`sprint-3C-android.sh`, `SPRINT3C_ANDROID=1`)** | | | | | |
| B13 | **별도 엔진 초기화(G7)**: 강제 실행한 작업이 `[sync-periodic-pull] start` → `end pulled` 로 끝나고 그 사이 logcat 에 `FATAL EXCEPTION`·`MissingPluginException`·`Unhandled Exception` 이 없다 | Q65 (2) | 자동 | 정상 | B15 의 부분 결과이기도 하다 |
| B14 | **등록**: `pm clear` 직후 로그인 화면에서 `dumpsys jobscheduler` 에 이 앱의 WorkManager 작업이 **0개**, `android-login.sh` 로 로그인한 뒤 **1개**, 앱을 두 번 껐다 켜도(`am force-stop` 아님: 홈으로 보냈다 다시 열기) **1개**. 읽을 수 있으면 주기가 `periodicPullIntervalMs` 와 같다(못 읽으면 기록만) | Q65 (1), H7 | 자동 | 정상 | 같은 로그인 직후 자동 첫 실행 R0 의 시각을 기록(G2) |
| B15 | **[ITEM-109 steps · 프로세스가 살아 있는 경로]** (1) 앱을 홈으로(`KEYCODE_HOME`), 앞 창이 런처인지 확인, 구독이 내려갈 시간을 두고 그 시각을 기록. (2) **무효 검사**: 평가자가 사용자 토큰 REST 로 할 일 X 를 넣고 서버에 있는 것을 확인한 뒤, **작업을 돌리지 않은 채** `SYNC_SIGNAL_LIMIT_MS` 끝까지 기다려 로컬 DB 복사본(본 파일+`-wal`+`-shm`)에 X 가 **없다**. X 넣기부터 이 확인까지 사이에 `[sync-periodic-pull] start` 가 하나라도 있으면 **그 회차는 무효**(FAIL 아님, 다시 한다. 단 같은 이유로 2회 연속이면 환경 불확인). 이 확인에서 X 가 보이면 FAIL(신호 없이 아니다). (3) **본 검사**: 웹 쪽(REST)에서 할 일 Y 를 넣고 서버 확인 → 작업 번호를 다시 읽어 `cmd jobscheduler run -f` → 강제 실행 시각 이후에 `start`·`end pulled` 표지 확인 → **앱을 앞으로 가져오기 전에** 로컬 DB 복사본에서 Y 를 찾는다(**있다**). (4) 비행기 모드를 켜고 기기 안에서 서버에 못 닿는 것을 확인한 뒤 앱을 앞으로 가져온다 → 화면에 Y 가 **있다**(존재만, 앞으로 올 때 다시 읽기 B9 가 필요하다. 오프라인이므로 앞으로 올 때 당겨오기로는 올 수 없다). (5) G2 가 정한 간격을 띄워 작업을 한 번 더 돌려 표지 쌍이 한 번 더 나온다(기록, 통과 근거는 (3)(4)) | 00 §8.1 주기 작업, B-flutter §1 workmanager, ITEM-109 | 자동 | 정상 | 시간 제한: (3) 표지부터 DB 에 Y 가 보이기까지 `SYNC_PULL_LIMIT_MS`. 화면은 시간으로 재지 않는다 |
| B16 | **[ITEM-109 · 프로세스가 죽은 경로]** 앱을 홈으로 보낸 뒤 `am kill` 로 죽이고 `pidof` 가 비었음을 확인(`force-stop` 은 쓰지 않는다) → 웹 쪽에서 할 일 Z 를 넣고 서버 확인 → 강제 실행 → `start`·`end pulled` 표지(본체 엔진 없이 세션 복원과 DB 열기가 됐다는 뜻) → **앱을 시작하기 전에** 로컬 DB 복사본에 Z 가 있다 → 비행기 모드 → `am start` → 화면에 Z 가 있다 | 00 §8.1 주기 작업, Q65 (2) | 자동 | 정상 | 본체가 없으므로 가장 강한 「신호 없이」 증거이며 통과 기준이다 |
| B17 | **[갱신 토큰 경합 · 세션 유지, JWT 300초]** 접근 토큰이 **만료된** 상태(같은 `shared_prefs/FlutterSharedPreferences.xml` 의 세션 `exp` 가 기기 시각보다 과거인 것을 값 출력 없이 비교)에서: (가) **프로세스가 죽은 채** 작업이 갱신 → 앱을 열면 로그인 화면이 **아니고** 받은편지함이며, 제목을 고치면 서버에 올라간다. (나) **프로세스가 살아 있는 채**(앱 뒤, `pidof` 같음) 작업이 갱신 → **서버의 갱신 토큰 재사용 허용 시간(기본 10초)보다 길게 60초 이상 기다린 뒤** 앱을 앞으로 → 로그인 화면이 **아니고**, 제목을 고치면 서버에 올라간다. 두 경우 모두 이후 앞으로 올 때 당겨오기가 인증 오류 없이 돈다. **작업 전후로 저장된 갱신 토큰의 sha256 만 비교**해 바뀌지 않았으면 그 실행은 **무효**(값은 출력·저장하지 않음). 60초를 기다리지 않은 (나)는 무효 | 00 §6, Q70 | 자동 | 경계 | JWT 300초 창(H3). 무효는 다시 한다(접근 토큰이 다시 만료될 때까지의 기다림은 환경 준비) |
| B18 | **[만료 토큰의 끊긴 채 콜드 스타트, JWT 300초]** 로그인 → 비행기 모드 → 접근 토큰 만료까지 기다림(만료 시각은 세션 `exp`, 값 출력 없음) → 제목 수정 → `am force-stop` → `am start` → 끊긴 채로 받은편지함이 열리고(로그인 화면 아님) 고친 제목이 보인다 → 비행기 모드를 끄면 T0(호스트 이름 `nc -z` 첫 성공)부터 `SYNC_PULL_LIMIT_MS` 안에 세션이 갱신되어 서버에 올라가고 여전히 받은편지함이다 | B-flutter §4.3, Q72 | 자동 | 경계 | B17 의 기다림과 같이 만든다. 3B 가 위젯 테스트로만 둔 갈래를 기기에서 처음 본다 |
| B19 | **logcat 청결**: B13~B18 전 구간의 logcat(앱 패키지·`flutter` 태그·`AndroidRuntime`)에 `FATAL EXCEPTION`, `Unhandled Exception`, `SQLITE_BUSY`, `database is locked`, `SQLiteDatabaseLockedException`, `ANR in io.github.ppnavillera.halilapp`, `refresh_token_already_used`, `Invalid Refresh Token` 이 **0건**이다. 잡혀서 재시도·`error` 결과로 이어진 네트워크 오류(`ClientException`·`AuthRetryableFetchException`)는 세지 않는다 | 계약 | 자동+직접 | 예외 | 처음부터 백그라운드로 계속 받은 파일로 판정. 걸린 줄의 앞뒤를 읽어 판단 |
| **웹·회귀** | | | | | |
| B20 | **3B 안드로이드 회귀**: `SPRINT3B_ANDROID=1 bash harness/checks/sprint-3B-android.sh` 를 **따로**(웹 E2E 와 겹치지 않게, P6) 돌려 E0~E8·B12~B15 가 모두 PASS 이다(WAL 전환·로그인 직후 자동 첫 실행이 같은 DB 와 시간에 닿으므로). 시간 한계(B12 3000·B13/B14 5000ms)는 3B 와 같다 | 3B B12~B15 | 자동 | 정상 | JWT 3600 인 1단계에서 돌린다. 환경 탓 한계 초과는 3B 3회차 규칙(load·logcat 확인)으로 H5 를 가린다 |
| B21 | **회귀**: `bash harness/checks/run-all.sh` 종료 코드 0(안드로이드 스크립트는 환경 변수가 없으면 `SKIP` 이고 **SKIP 은 통과 근거가 아니다**), 모든 브라우저 검사에서 **페이지 예외 0**, 대기 제한 유지. 아래 「회귀 확인」의 갱신 대상은 평가자가 갱신한다 | criteria.md §1 | 자동 | 정상 | 기준선 종료 코드: 위 머리말 |
| **기록·추적** | | | | | |
| B22 | 명세 추적: 아래 「명세 추적」 표의 모든 줄에 단위 테스트가 있고 새 테스트 이름에 §(임시면 질문 번호)가 있다 | CLAUDE.md §4 | 자동+직접 | 정상 | |
| B23 | 기록: 커밋 제목이 Conventional Commits(`타입(3C): …`, 숫자 없음), `progress.md` 에 G1·G2·G3a·G7 결과, DB 경로와 저널 모드 `wal`, 갱신 토큰 경합 완화 방식, 새 정책 상수 둘, 임시 처리 목록, 사람이 할 일이 있다. Q65·Q69~Q72·Q76 이 `open-questions.md` 에 있고 구현 메모가 붙었다 | CLAUDE.md §5·§9 | 자동+직접 | 정상 | 「고치기 전 실패를 확인했다」 주장은 실제로 한 것만 |
| B24 | 임시 처리 구현 확인: 「임시 처리 표시」 표의 임시 갈래마다 코드와 테스트가 있고 질문 번호 주석이 달려 있다 | CLAUDE.md §2 | 자동+직접 | 정상 | |
| D1 | 코드를 읽어 판정이 한 곳이다: 세션 만료 판정·당겨오기 한 번 호출·등록 인자가 복사돼 있지 않다. `lib/platform/background_sync/android/` 가 순수 부분을 부를 뿐 규칙을 다시 쓰지 않는다 | 00 §8.1 | 직접 | 코드 | 화면 변경이 없어 디자인 기준은 해당 없음 |

## 임시 처리 표시

아래 기준은 임시 처리(Q65·Q69·Q70·Q71·Q72·Q76)에 기대는 부분이 있다. **임시인 부분은 계약대로 구현됐는지만 판정하고, ITEM 통과의 명세 근거로 세지 않으며 평가 결과 「확인 필요」에 적는다.** 명세 근거가 있는 부분은 정상 판정한다.

| 기준 | 질문 | 명세 근거가 있는 부분 | 임시인 부분 |
|---|---|---|---|
| B10·B15·B16 | Q65·Q69·Q76 | 00 §8.1 표는 주기 작업을 안드로이드 **당겨오는 때**로 넣었고 ITEM-109 는 「앱이 뒤에 있을 때도 당겨온다」 | 주기 작업이 보내기를 하지 않는다, 오류도 성공으로 돌려준다, 고유 이름·표지 문구 |
| B11 | Q65 (1) | B-flutter §1 workmanager | 간격 15분 상수(`periodicPullIntervalMs`) |
| B8 | Q71 (1) | (명세 없음) | WAL·busy timeout 값 5000ms(O3) |
| B9 | Q71 (2) | B-flutter §4.3 「로컬 DB 우선」 | 앞으로 올 때 다시 읽기 방식 |
| B12·B17 | Q70 | 00 §6 세션·갱신 토큰 | 완화 방식 전부(구현자가 정함), 재사용 허용 시간 10초 가정 |
| B18 | Q72 | B-flutter §4.3 | 갱신이 네트워크 때문에 실패하면 받은편지함 |

## 명세 추적

> 이번 스프린트 § 의 예시·표·경계값과 그것을 덮을 단위 테스트(예정, 구현자가 정한 이름으로 progress 에 적는다). 값은 명세에서 그대로 가져온다.

| § | 예시·표·경계값 | 테스트 파일(예정) | 정책 값이면 `policies.dart` 상수 |
|---|---|---|---|
| 00 §8.1 표 「당겨오는 때」(안드로이드 열) 중 「주기 작업(백그라운드)」 | 세션 있음 → 한 번 당겨오기, 세션 없음 → 아무것도 안 함. 쓰기·구독·알림 재예약은 안 함. 표의 나머지 4개(앱 시작·앞으로 올 때·구독 신호·네트워크 복구)는 3B 까지 | `test/data/sync/background_pull_test.dart`, `test/data/sync/pull_only_test.dart` | `periodicPullIntervalMs` |
| 00 §8.1 「쓰기」(안드로이드) | 주기 작업은 대기열을 보내지 않는다(보류 쓰기가 있어도 쓰기 원격 호출 0) | `test/data/sync/background_pull_test.dart` | — |
| 00 §8.2 변경분 당겨오기 | 백그라운드 당겨오기도 같은 커서·겹침 읽기, 같은 행을 두 번 받으면 `version` 큰 쪽(U5·U6 회귀) | 기존 `test/data/sync/*` 그대로 통과 + `background_pull_test.dart` 의 두 번 연속 실행 | `pullOverlapMs`(기존) |
| B-flutter §1 workmanager | 등록 한 번·세션 있을 때만·유지 정책 | `test/platform/background_sync/background_sync_test.dart` | `periodicPullIntervalMs` |
| B-flutter §4.3 로컬 DB | 같은 파일 두 연결의 동시 쓰기, `wal`, 앞으로 올 때 다시 읽기 | `test/data/local/wal_concurrency_test.dart`(VM), `test/app/resume_refresh_test.dart` | `sqliteBusyTimeoutMs` |
| 00 §6 세션 | 만료일 때만 갱신, 저장소에 쓰기, 앞으로 올 때 저장소와 메모리 맞추기, 네트워크 오류로 세션을 지우지 않음 | `test/app/session_sync_test.dart` | — |

## 동기화 영향

- 이번 스프린트에서 쓰는 테이블/열(00 §2 와 같은가): **같다.** 로컬 DB 구조(테이블·열)는 바뀌지 않고 저널 모드만 `wal` 로 바뀐다. 서버 스키마는 바뀌지 않는다. 명세에 없는 필드·테이블을 더하지 않는다. 서버(`supabase/`)는 바꾸지 않는다 — 구현 중 필요해지면 멈추고 알린다(새 파일로만, `db-push-test.sh` 로만).
- 이번 스프린트에 시작하는 `harness/sync-contract.md` 시나리오: **없다**(O5). 이미 통과한 S1~S5·A1~A3·U1~U7 은 회귀(B20·B21).
- 명세에 없거나 모순인 것(`docs/open-questions.md`): **Q65**(주기 작업 간격·세션·DB 동시 접근, 3B 메모와 이번 구현 메모), **Q69**(보내기 없음), **Q70**(갱신 토큰 경합), **Q71**(WAL·busy timeout·앞으로 올 때 다시 읽기), **Q72**(만료 토큰 갈래의 기기 확인), **Q76**(새로 적음: 주기 작업 결과 반환·로그아웃 정리 범위). Q17(로그아웃 때 작업 취소)은 4단계 몫.

## 회귀 확인

- `harness/checks/run-all.sh` 로 이전 스프린트 전체를 다시 실행한다(`SPRINT3B_ANDROID`·`SPRINT3C_ANDROID` 없이). 3B 안드로이드(B20)는 따로 돈다.
- **평가자가 갱신할 기존 스크립트(검수 때, 느슨하게 고치지 않는다)** — 제안 때 각 스크립트의 비교 기준을 읽어 확인했다. 허용은 `workmanager` 하나뿐이다.

| 스크립트·검사 | 지금 비교 방식 | 3C 에서 | 평가자 조치 |
|---|---|---|---|
| `sprint-1T.sh` A31 | `BASE(8bdef9f)..HEAD` 의 `pubspec.yaml` 추가 줄 | **걸린다**(HEAD 기준, 허용 목록에 없음) | 허용 목록에 `workmanager` 를 더한다. 금지 목록·`feat_plat`·`outside_plat` 그대로 |
| `sprint-2.sh` A42 | 작업 폴더 `pubspec.yaml` 대 `a9689c6` | **걸린다**(`dep_added ⊆ {connectivity_plus}`) | 허용에 `workmanager` 를 더한다. 나머지 그대로 |
| `sprint-3B.sh` B2 | 작업 폴더 `pubspec.yaml` 대 BASE(`5d1629d`), `da == {'connectivity_plus'}` 이고 금지 집합에 `workmanager` | **걸린다**(HEAD 의 작업 폴더를 읽음) | 이 검사는 3B 범위(`5d1629d..END`)를 보게 고정하거나 3C 의 허용(`workmanager`)을 따로 더한다. 평가자가 정해 평가 결과에 적는다 |
| `sprint-3B.sh` B1·B5·FIX*·Q75 | 고정 END(`3817a7e`) 범위 | 안 걸린다(범위가 고정) | 그대로 |
| `sprint-3B.sh` B4(작업 폴더 grep) | `lib/data·features·app` 에 `connectivity_plus`·`dart:io` 등, `lib/platform·dev` 밖 플랫폼 낱말 | 걸리지 않을 것으로 본다(`workmanager`·`dart:io` 는 `lib/platform/background_sync/android/` 안만) | 실행으로 확인 |
| `sprint-3B.sh` B6·B19 | 전체 테스트 수·이름 § | 새 테스트가 늘어도 통과해야 한다 | 그대로 |
| `sprint-0.sh` A10 | 소스 매니페스트 대 `031a3b7` | 소스를 바꾸지 않으면 안 걸린다 | 병합 매니페스트 변화는 기록만 |
| `sprint-3.sh` A1·A4·A10w·A21·A33 | 고정 범위(`BASE..END`) 또는 테스트 이름 | 안 걸린다 | 그대로 |
| `sprint-1T.sh` A29 | `lib/dev` 변경 0 | 안 걸린다(`lib/dev` 변경 0) | 그대로 |
| `sprint-1T.sh` A11·A24 | 정책 리터럴·`lib/data/sync` 시계 | 새 파일이 대상. 상수만 쓰면 안 걸린다 | 그대로 |
| `sprint-1T.mjs`·`sync-acceptance.mjs`·`sprint-3.mjs`·`sprint-3B.mjs` | 웹 E2E | 웹은 바뀌지 않는다(WAL 은 안드로이드 옵션만) | 그대로 |

- 이번 변경으로 특히 영향받을 수 있는 기존 기능: (1) 3B 의 안드로이드 B12~B15 — WAL 전환·로그인 직후 자동 첫 실행(B20). (2) 앞쪽 `SyncEngine` 경로 — 단계 4 가 엔진을 만지므로 스프린트 3·3B 의 모든 단위 테스트. (3) 앱 시작·`resumed` 처리 — 세션·`watch` 다시 읽기.

## 서버 변경 필요 여부

**필요 없다.** 주기 작업이 하는 일은 기존 REST 읽기와 인증 갱신뿐이다. 새 RPC·테이블·열·마이그레이션이 없다. JWT 만료 변경(H3)은 검사용 프로젝트의 **대시보드 설정**이며 마이그레이션이 아니다(`supabase/` 파일을 만들지 않는다). 구현 중 서버 변경이 꼭 필요해지면 멈추고 사람에게 알린다.

## 평가자 확인 절차 (스크립트 이름)

- `harness/checks/sprint-3C.sh`(정적·단위·범위): B1~B12·B20 의 집계·B22~B24. 허용 경로·패키지·락 파일 비교, 정책 상수 두 줄 검사, 계정 값·`app/build` 커밋 여부.
- `harness/checks/sprint-3C-android.sh`(에뮬레이터 `adb`, `SPRINT3C_ANDROID=1` 일 때만, 아니면 `SKIP` 한 줄 + exit 0): 맨 앞에서 3B 의 E0~E8 과 E9·E10, 값 없는 일반 디버그 apk 를 `adb install -r`, `pm clear`, `android-login.sh`(사람이 만든 스크립트, 값 출력 없음) → B14 → B13·B15·B16 → (H3-3 뒤) B17·B18 → B19. 서버는 사용자 토큰 REST 로 확인하고 검사 데이터는 끝에 R6 으로 지운다. 판정은 평가자의 `adb`·`run-as`(`-wal`·`-shm` 포함)·`logcat`(`-v epoch`, 백그라운드 연속 수집)·`cmd jobscheduler run -f`·`dumpsys jobscheduler`·`pidof`·`am kill`·`cmd connectivity airplane-mode` 다. 작업 번호는 실행마다 다시 읽는다.
- 3B 회귀(B20)는 기존 `sprint-3B-android.sh` 를 따로 돌린다.
- 직접: D1(코드 읽기), B19 걸린 줄의 앞뒤 판단. 화면 변경이 없어 웹 폭·스크린샷 기준은 없다.

## 평가자 수정 요청
- (evaluator가 작성)

## 협상 기록 (최대 2회)
| 회차 | 요청 | 반영 |
|------|-----|-----|
| 1 | (generator 2026-12-04) 제안. 3B 계약 「3C 계약으로 넘길 것」과 `deec2de` 원문, 3B 구현 기록·평가(3회차 통과)를 이어받음. 설치 없이 pub 보관 파일·pub 캐시를 읽어 사실표를 만들었다(workmanager 0.10.10, `drift_flutter 0.3.1`, `supabase_flutter 2.18.3`). 열린 질문 O1~O5 | 평가자 검토 전 |
