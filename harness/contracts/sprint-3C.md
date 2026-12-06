# 스프린트 3C 계약

- 상태: **승인** (evaluator 3회차, 2026-12-04, HEAD `95e6a7a` — 고칠 문구 1~5 반영 확인, 새 차단 없음. 비차단 정정·구현 때 볼 것은 「평가자 검토 › 3회차」). 이전: **제안 (3회차, generator 2026-12-04, 사람이 허락한 협상 한도 예외)** — 사람 결정(2026-12-04): 평가자 2회차의 고칠 문구 1~5 를 모두 받아들인다(5번 Q77 본문 수정 포함), O2 연다, O3 5000ms, O1·O4·O5·O6·O7 기본안 그대로. 반영 위치와 반영하지 않은 것은 맨 아래 「협상 기록」 3회차 칸. 이전 상태: **수정 요청** (evaluator 2회차, 2026-12-04, HEAD `b0d31f5` — 협상 2회 한도 도달. 1회차 차단 9건은 해소됨. 새 차단 1건(A: 「본체 없음」 경로가 만료 세션을 SDK 가 지우게 둠). 고칠 문구를 사람이 받아들이면 승인 가능 — 「평가자 검토 › 2회차」). 이전: 제안(2회차, generator 2026-12-04 — evaluator 1회차 차단 9건 반영). 1회차 제안: generator, 2026-12-04. 1회차 검토 결과 「수정 요청」은 맨 아래 「평가자 수정 요청」·「평가자 검토 › 1회차」에 그대로 남겨 두었다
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
| H5 | 환경 탓 「확인 불가」는 실패 횟수에 세지 않고 통과로도 치지 않는다. 같은 환경 문제가 2회 연속이면 멈춘다. **안드로이드 시간 기준의 환경 탓 판정(사람 결정 2026-12-06, `harness/criteria.md` §1)**: 복구 뒤 시간은 기기 네트워크가 실제로 연결된 시각부터 재고, 측정 구간에 기기 네트워크 전환 기록이 있으면 그 회차의 시간 기준은 「확인 불가」(다시 잰다, 실패 횟수에 세지 않는다) | 결정됨 | 「환경 확인과 중단 조건」(E11), B15·B16·B17·B18·B20 비고 |
| H7 | 주기 작업 간격 15분 | 기본안(사람 답 없음) | `policies.dart` 상수 (B5) |
| H8 | 디버그 전용 일회성 작업 시작 수단 | **G2 결과가 (B)일 때만 다시 묻는다** | O4 |
| H9 | 계정 값은 `harness/checks/android-login.sh` 로만 앱에 넣는다. 이번 스프린트에서는 **계정 값이 든 apk·테스트 정의 파일을 만들지 않는다**. apk·로그·커밋에 값이 없다. **`shared_prefs/FlutterSharedPreferences.xml` 에는 접근·갱신 토큰과 이메일이 함께 있다. 구현자·평가자 모두 이 파일은 파이프로만 읽고(해시·`exp` 비교만) `harness/checks/artifacts/` 등에 복사·저장하지 않는다**(평가자 권장 P1) | 사람 지시(2026-12-04) | 「만들지 않는 것」, B2, O1 |
| D3 | 평가자 2회차 고칠 문구 1~5 반영(Q77 본문 수정 포함)·O2 연다·O3 5000ms·O1·O4·O5·O6·O7 기본안 | 사람 결정(2026-12-04, 협상 한도 예외 허락) | 아래 「열린 질문」 표, 「세션 경합 완화 방식」, B12 (바), 「생성자 기기 확인 창」 |
| — | 새 AVD `Pixel_6a`(RAM 4GB, API 35) | 환경 | 「환경 확인과 중단 조건」 |

**열린 질문 — 2026-12-04 사람이 모두 정했다(O2 연다, O3 5000ms, 나머지 기본안 그대로). 막히는 열린 질문은 없다. 단 O6 의 기본안(「`lib/` 에서 `shared_preferences` 를 쓰지 않는다」)은 아래 「세션 경합 완화 방식」과 **게이트 G8**(별도 엔진에서 같은 프로세스의 이름 표를 볼 수 있는가)에 기댄다. G8 이 실패하면 구현을 멈추고 `docs/open-questions.md` Q77 로 사람에게 **다시 묻는다** — Q77 은 **G8 이 실패할 때만 단계 6 을 막는다**(G8 이 통과하면 막지 않는다).**

| # | 질문 | 기본안 / 대안 |
|---|---|---|
| O1 | 3B 계약 「3C 계약으로 넘길 것」 10번(백그라운드 쪽 `integration_test`)은 **계정 값이 든 테스트 apk**(3B 의 H9 허락 절차)를 전제로 하고, 끝나면 앱이 지워져(G3b) 평가자의 로그인이 사라진다. 이번 H9(계정 값은 `android-login.sh` 로만)와 부딪친다 | **기본안(나)**: 3C 에서 뺀다(3B 에서도 통과 근거가 아니었다). 대안(가): 계정 값·네트워크 없이, 기기의 실제 SQLite 파일 위에서 **가짜 원격**으로 백그라운드 순수 진입점과 본체 쪽 연결이 WAL 로 동시에 열려도 `SQLITE_BUSY` 가 없는지만 보는 `integration_test`(값 없음, 끝나면 앱이 지워지므로 평가자가 맨 처음에 한 번만 돌리고 다시 로그인). 사람이 (가)를 고르면 계약에 단계 8 을 더한다 |
| O2 | 생성자가 **접근 토큰 만료 상태의 기기 자체 확인**(B17·B18 과 같은 시나리오)을 하려면 사람이 JWT 300초 창을 평가 전에 한 번 더 열어 줘야 한다 | **결정됨(2026-12-04): 연다.** 구현 중 B17·B18 을 확인할 준비가 되면 생성자가 오케스트레이터를 거쳐 사람에게 알린다. 사람이 검사용 프로젝트 JWT 를 300초로 바꾸고, 확인이 끝나면 3600초로 되돌린다. 창을 연 동안 무엇을 돌렸는지는 아래 「생성자 기기 확인 창」의 「창 사용 기록」 칸에 적는다. (JWT 가 3600 이어도 `exp` 가 지난 세션 파일을 `run-as` 로 만들어 보는 방법은 쓰지 않는다 — 계정 값·토큰을 다루게 됨) |
| O3 | `sqliteBusyTimeoutMs` 의 값(명세에 없음, Q71) | **결정됨(2026-12-04): 5000ms**, (새로 정함)·〔바뀔 수 있음〕. 사람이 정했으므로 「사람 검토 요청」은 없다 |
| O4 | G2 가 (B)(강제 실행이 직전 실행에서 15분 안이면 건너뛰어짐)일 때: (가) 실행마다 15분 이상 띄워 평가(시간표 (B), 약 75분) (나) 디버그 빌드에만 있는 일회성 작업 시작 수단(H8)을 허락 | 기본안 (가). **(B) 일 가능성이 높다**: WorkManager 는 주기 작업이 예정보다 일찍 실행되면 「before schedule」 로 미룬다고 알려져 있다. 확인은 G2 |
| O5 | `harness/sync-contract.md` 1.2 에 ITEM-109 줄(예: A4)을 더할지 | 사람 파일이라 이 계약은 고치지 않는다. 더하면 평가자가 그 줄을 기준으로 삼는다 |
| O6 | `lib/` 에서 `package:shared_preferences` 를 쓸지(직접 의존 허락 / `// ignore` / 쓰지 않음) | **기본안: 쓰지 않는다.** 세션을 다시 읽는 일 자체를 없앤다 — 아래 「세션 경합 완화 방식」(앱 본체가 살아 있으면 본체만 갱신하고 백그라운드는 본체에서 접근 토큰을 받는다. 본체가 없으면 백그라운드가 저장소에서 복원·1회 갱신). Kotlin 채널·`lib/dev` 변경도 쓰지 않는다(이유는 아래). 대안은 G8 이 실패할 때만 Q77 로 묻는다 |
| O7 | 3C 검수에서 앱 탓 FAIL 이 나온 회차에 2단계(사람의 JWT 300초 창)를 돌릴지(평가자 권장 P8) | 기본안: 1단계의 B13(작업이 표지 쌍으로 끝남)이 PASS 면 2단계도 같은 회차에 돈다(B17·B18 정보를 같은 회차에 얻어 회차를 줄인다), B13 이 FAIL 이면 2단계를 건너뛰고 사람 창을 쓰지 않는다 |

- O1·O4·O5·O6·O7 은 사람이 2026-12-04 에 **기본안 그대로** 결정했다. Q77 은 G8 이 실패할 때 다시 묻는다.

## 이어받음 표 (3B 계약 「3C 계약으로 넘길 것」 → 이 계약)

| 3B 넘길 것 | 이 계약 |
|---|---|
| 1 사람 결정(당겨오기만·15분·JWT·H8·`workmanager`) | 위 표, 단계 2·4·6, B2·B5 |
| 2 SQLite WAL·busy timeout, G3a | 단계 3, B8 |
| 3 앞으로 올 때 로컬 관찰 다시 읽기 | 단계 5, B9 |
| 4 백그라운드 진입점·등록·B24 | 단계 4·6, B10·B11·B14 |
| 5 갱신 토큰 경합(Q70) | 「세션 경합 완화 방식」, 단계 5·6, G7·G8, B12·B17 |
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
| `supabase_flutter 2.18.3`: 세션은 `SharedPreferences` 의 키 `sb-<프로젝트 앞부분>-auth-token`(JSON)에 저장된다. `paused`·`detached` 에서 자동 갱신을 멈추고 `resumed` 에서 `startAutoRefresh()` 를 부른다 — **메모리 세션을 쓸 뿐 저장소를 다시 읽지 않는다.** `Supabase.initialize` 는 저장된 세션을 복원(`recoverSession`)하고 `detectSessionInUri` 기본 true | pub 캐시 `supabase_flutter-2.18.3/lib/src/{supabase_auth,local_storage,supabase}.dart` | 별도 엔진의 `SharedPreferences` 는 Dart 쪽 캐시가 따로라 **본체의 메모리 세션과 저장소가 어긋날 수 있다**(Q70). 본체는 저장소를 다시 읽지 않는다(「세션 경합 완화 방식」). **`Supabase.initialize` 는 `accessToken` 옵션이 없으면 끝에서 저장 세션을 복원(`recoverSession`)하고, 그 세션이 만료(여유 30초)인데 `autoRefreshToken` 이 `false` 면 로컬 로그아웃으로 저장소 세션을 지운다**(`supabase.dart` 161~169, `gotrue_client.dart` 1279~1311·1088~1096, `supabase_auth.dart` 195~196). `true` 면 생성자가 자동 갱신 타이머를 건다(`gotrue_client.dart` 176~177). 그래서 백그라운드의 「본체 없음」 경로는 `autoRefreshToken: false` 로 `Supabase.initialize` 의 자동 복원을 타지 않는다 |
| 기존 `SyncEngine.pull()`: 실패하면 `_scheduleRetry()` 가 `syncRetryIntervalMs` 뒤 **`flush(force: true)` 와 `pull()`** 을 부르는 타이머를 건다. `start()` 는 구독·`flush` 도 한다 | `app/lib/data/sync/sync_engine.dart` 751~759·1007~1038행 | 그대로 백그라운드에서 `pull()` 을 부르면 실패 때 **대기열 보내기**가 일어나 H2 를 깬다. **엔진에 「당겨오기만」 경로가 필요하다**(단계 4). `lib/data/sync` 는 허용 경로다 |
| `SyncLifecycleObserver`: `paused`·`hidden`·`detached` 에서 `setForeground(false)` 로 실시간 구독을 내린다 | `app/lib/data/sync/sync_lifecycle.dart` | 앱을 홈으로 보내면 구독이 내려가므로 「실시간 신호 없이」 조건이 선다. 단 내려가는 데 시간이 든다 → B15 의 대기 |
| 3B 평가자 스크립트는 DB 를 복사할 때 `-wal`·`-shm` 을 함께 복사한다 | `harness/checks/sprint-3B-android.sh` 9·150행 | WAL 전환 뒤에도 같은 방식으로 판정할 수 있다 |
| (2회차에 확인) `shared_preferences` 는 `app/pubspec.yaml` 의 직접 의존성이 **아니다**(전이: `2.5.6`, `_android 2.5.4`). `lib/` 에서 가져오려면 직접 의존을 더하거나 `ignore` 가 필요하다 | `app/pubspec.yaml`, 평가자 1회차 검토 | O6 기본안은 「쓰지 않는다」 |
| (2회차에 확인) 앱 본체의 `Supabase.initialize` 는 `app/lib/dev/supabase_probe_auth.dart` 안에 있고(`main.dart` 가 부른다) `autoRefreshToken` 을 따로 두지 않아 기본값(켜짐)이다. 이 파일을 바꾸면 `sprint-1T.sh` A29(`lib/dev` 가 `8bdef9f` 이후 바뀌면 FAIL)가 깨지고 이 계약의 「`lib/dev` 변경 0」과 부딪친다 | `app/lib/dev/supabase_probe_auth.dart` 20~25행, `app/lib/main.dart` 30행, `harness/checks/sprint-1T.sh` 116~122행 | 평가자 1회차 차단 1 이 권한 「본체를 `autoRefreshToken: false` 로 둔다」는 이 계약에서 **쓸 수 없다**. 다른 방식 근거는 아래 「세션 경합 완화 방식」 |
| (2회차에 확인) `gotrue 2.27.3` 의 `startAutoRefresh()` 는 `Future.delayed(Duration.zero)` 뒤 곧바로 `_autoRefreshTokenTick()` 을 한 번 돌리고 `stopAutoRefresh()` 는 주기 타이머만 취소한다(이미 걸린 첫 한 번은 못 막는다). `Constants.expiryMargin` 은 30초, `autoRefreshTickThreshold` 는 3(×10초) | `gotrue-2.27.3/lib/src/gotrue_client.dart` 1332~1344·`constants.dart` 15~21행 | 본체의 `resumed` 에서 SDK 가 하는 첫 갱신을 앱 쪽이 비동기로 저장소를 다시 읽어 앞지를 수 없다. 그래서 **저장소를 다시 읽어 맞추는 방식이 아니라, 본체가 살아 있는 동안 갱신하는 쪽을 본체 하나로 두는 방식**을 쓴다. 「만료」의 정의는 SDK 의 만료 여유(`expiryMargin`, 30초)를 따른다(P3) |
| (2회차에 확인) `dart:ui` `IsolateNameServer` 문서: 「**All isolates share a global mapping of names to ports**」, `registerPortWithName` 은 이미 이름이 있으면 false, `removePortNameMapping` 으로 지운다 | Flutter SDK `bin/cache/pkg/sky_engine/lib/ui/isolate_name_server.dart` | 새 패키지 없이 별도 엔진(WorkManager)에서 본체 isolate 에 말을 걸 수 있을 가능성. **문서가 엔진 사이에서도 되는지는 이 계약 시점에 기기로 확인하지 못했다 → 게이트 G8** |
| (3회차에 확인, 평가자 R4) SDK `Session.isExpired` 는 `now + 30초` 가 `exp` 보다 **뒤일 때**(남은 시간 < 30초)만 만료다. `Constants` 는 `gotrue.dart` 에서 `hide` 되어 가져올 수 없다 | `gotrue-2.27.3/lib/src/types/session.dart` 90~96, `gotrue.dart` 4~5행 | B12 경계는 「30초 남음 → 갱신 0, 29초 남음 → 갱신 1」. 만료 여유 30초의 주입 값 출처는 구현자가 정해 progress 에 적는다 |

## 세션 경합 완화 방식 (Q70, 이 계약이 정한다. 평가자 1회차 차단 1·O6)

**왜 이 방식인가.** 1회차 검토가 고칠 문구로 준 「`SharedPreferences.reload()` 로 저장소를 다시 읽고 본체를 `autoRefreshToken: false` 로 둔다」는 (가) `shared_preferences` 직접 의존(O6 기본안은 쓰지 않음)과 (나) 본체 초기화 변경이 필요한데, 본체의 `Supabase.initialize` 는 `lib/dev` 안에 있어 바꿀 수 없다(위 사실표, A29). 또 앱 쪽이 비동기로 저장소를 읽어서는 SDK 의 `resumed` 첫 갱신을 앞지를 수 없다(위 사실표). 그래서 **다시 읽어 맞추지 않고, 같은 갱신 토큰을 갱신하는 쪽을 처음부터 하나로 둔다.**

**방식 (결과 조건은 B12·B17).**
- **본체가 살아 있을 때**(앱 프로세스가 있고 본체 엔진이 살아 있음 — 홈으로 보낸 상태 포함): 본체가 세션이 있을 때 `dart:ui` `IsolateNameServer` 에 받는 포트를 이름 `sync-main-session` 으로 등록한다(이미 있으면 먼저 지운 뒤 등록, `resumed` 마다 다시 등록해 멱등, `detached` 에서 지움). 백그라운드는 이름을 찾아 요청(`replyPort`)을 보내고 `remoteRequestTimeoutMs` 까지 기다린다(새 상수를 만들지 않는다. 본체의 응답에는 네트워크 갱신 한 번이 들어갈 수 있고 그 한 번이 이 상수로 끊기므로 같은 상한을 쓴다). 본체는 접근 토큰이 만료(SDK `isExpired` 와 같은 경계: 남은 시간이 만료 여유 30초보다 **짧음**, P3·R4)면 **본체 클라이언트로 한 번 갱신**(저장은 SDK 가 한다)하고 `{사용자 ID, 접근 토큰}` 을 돌려준다. 백그라운드는 **`Supabase.initialize`·저장소 읽기·갱신을 하지 않고** 받은 접근 토큰으로만 당겨온다 → 갱신 토큰을 쓰는 쪽은 본체 하나뿐이라 SDK 의 `resumed` 갱신과 겹쳐도 같은 클라이언트 안의 일이다.
- **본체가 없을 때**(이름 없음: 프로세스가 죽어 WorkManager 가 새로 띄움): 백그라운드가 저장소의 세션을 읽어, 접근 토큰이 만료(여유 포함)면 **갱신을 정확히 한 번** 시도하고 성공하면 같은 저장소에 쓴다. 갱신이 네트워크 오류로 실패하면 **저장소 세션을 남긴 채** 결과 `error`. **저장소 세션이 지워지는 것은 서버가 갱신 토큰을 거절한 경우(P4)뿐이다.** `autoRefreshToken: false` 인 클라이언트로 `Supabase.initialize` 의 자동 복원을 타는 조합은 만료 세션을 지우므로 쓰지 않는다(위 사실표). 자동 갱신 타이머를 남기지 않는다(쓴다면 작업 끝에 멈추고 그 근거를 progress 에 적는다). `detectSessionInUri` 는 끈다. 본체 메모리가 없으므로 어긋날 낡은 복사본이 없다. 이 갈래의 SDK 연결 부분은 B12 (바)의 VM 단위 테스트가 실제 `GoTrueClient` 로 판정한다.
- **응답이 안 올 때**(이름은 있는데 시간 초과: 활동이 사라져 죽은 포트가 남은 경우 등): 이 실행은 **갱신도 당겨오기도 하지 않고** 결과 `error`. 이름 표시는 **찾은 포트가 지금 표의 포트와 같을 때만** 지운다(그 사이 본체가 다시 등록했으면 새 것을 지우지 않는다, 평가자 R1). 본체가 살아 있는데 느린 것일 수 있으므로 이 실행에서 백그라운드가 직접 갱신하지 않는다. 이름이 지워진 뒤 **다음 주기는 「본체 없음」 경로로 가므로, 본체가 실제로는 살아 있었던 경우 저장소의 갱신 토큰을 쓰는 Q70 경합이 그때 생길 수 있다**(본체 갱신은 `remoteRequestTimeoutMs` 로 끊기므로 다음 주기 전에 끝나 저장소는 본체가 쓴 새 값이다. 다만 본체 메모리와 저장소가 어긋나는 경우는 알려진 위험 (1)). 본체는 `resumed` 마다 다시 등록하므로 앱을 다시 열면 복구된다.
- 로그에 어느 경로인지 남긴다: `[sync-periodic-pull] session main` / `[sync-periodic-pull] session storage`(값 없음).
- 알려진 남는 틈: 「본체 없음」으로 판단한 직후 사용자가 앱을 열면 두 쪽이 짧게 겹칠 수 있다(서버의 갱신 토큰 재사용 허용 시간이 덮는 범위, Q70 메모에 적는다).
- **게이트 G8 에 의존한다**(단계 6 `15a`). 이름 표가 별도 엔진 사이에서 공유되지 않으면 이 방식은 성립하지 않으므로 구현을 멈추고 Q77 로 사람에게 묻는다(대안: 본체 초기화를 바꾸는 `lib/dev` 변경(A29 갱신) + Kotlin 채널로 저장소 읽기 / O6(가) 직접 의존 허락. 본체 초기화를 바꾸는 대안은 **만료 저장 세션 콜드 스타트에서 SDK 가 세션을 지우지 않게 하는 처리가 함께 있어야** 한다 — B18·Q72, 위 사실표). 순수 부분(단계 5)은 포트를 **인터페이스**로만 알아 G8 이 실패해도 버려지는 것은 안드로이드 구현뿐이다.

## 이번 스프린트에서 만드는 것

구현은 **번호 순서대로** 한다. 각 단계 끝에 `flutter analyze`(경고 0)와 `flutter test`(VM)를 통과시키고 커밋한다(CLAUDE.md §5). `lib/core/` 는 `policies.dart` 만 바꾼다. 파일은 하나씩 지정해 add 한다(`git add -A` 금지). 커밋 제목에 숫자를 넣지 않고 꼬리말에 시스템이 정한 공동 작성자 줄을 붙인다. `git push` 는 하지 않는다.

**공통 약속**
- `lib/data/sync/` 는 시계·타이머를 직접 읽지 않는다. `Clock`·`Scheduler` 를 주입받는다. 새 테스트는 가짜 원격·가짜 시계로 **실제로 기다리지 않고** 돈다(예외: SQLite 의 busy 대기는 실제 시간이라 단계 3 의 테스트만 1초 안쪽으로 기다린다).
- 정책 값은 `lib/data`·`lib/platform`·`lib/app`·`lib/features`·`main.dart` 에 숫자로 적지 않는다. 새 값은 `policies.dart` 에 (새로 정함)·질문 번호·spec § 주석과 함께 상수로 둔다. **새 상수는 정확히 둘**이다:
  - `/// 00 §8.1 당겨오는 때 「주기 작업(백그라운드)」 (새로 정함) 〔바뀔 수 있음〕 — 명세에 간격이 없다. 안드로이드 WorkManager 의 최소 주기 15분. Q65 (1), H7.` → `const int periodicPullIntervalMs = 900000;`
  - `/// B-flutter §4.3 로컬 DB, 00 §8.1 (새로 정함) 〔바뀔 수 있음〕 — 본체와 백그라운드가 같은 SQLite 파일을 열 때 잠금을 기다리는 시간. 사람 결정(O3, 2026-12-04). Q71.` → `const int sqliteBusyTimeoutMs = 5000;`
- **플랫폼 분리**: `package:workmanager`·`dart:io`·`dart:ui` `IsolateNameServer`·`dart:isolate` 포트는 `lib/platform/background_sync/android/` 안에서만 가져온다. 웹·VM 테스트는 조건부 내보내기의 스텁을 쓴다(조건 키는 3B 의 `connectivity` 와 같은 방식, VM 테스트가 안드로이드 구현을 고르지 않도록 플러그인 쪽은 인터페이스로 주입).
- **소스 매니페스트는 건드리지 않는다.** `lib/features/**`·`lib/dev/**`·`lib/core/rules/**`(policies 제외)·`supabase/`·`app/web/` 도 변경 0. `app/android/**` 의 Kotlin·Java 소스도 변경 0(gradle 설정만 필요하면 바꾼다).
- 로그에 제목·이메일·토큰을 쓰지 않는다. 새로 남기는 로그는 아래 표지 네 가지뿐이다: `[sync-periodic-pull] start`, `[sync-periodic-pull] session main|storage`(어느 경로로 세션을 얻었는지), `[sync-periodic-pull] end pulled|noSession|error`, 그리고 복구 표지(3B 것, 그대로). **예외(사람 허락 2026-12-05, B19 원인 가리기용)**: `end error` 줄에만 **예외 클래스 이름**과, SQLite 예외면 **결과 코드 숫자**를 덧붙일 수 있다(`[sync-periodic-pull] end error <클래스>` 또는 `end error <클래스> <코드>`). 예외 메시지·SQL·값·스택은 넣지 않는다.

### 단계 1 — 읽기 확인 (코드 없음)
1. 위 「제안 때 읽어서 확인한 사실」 중 설치 뒤에야 확인되는 것(`existingWorkPolicy` 값 이름, 매니페스트 병합 결과)을 `progress.md` 에 적는다.

### 단계 2 — 패키지 (`build(3C)`)
2. `pubspec.yaml` 의 `dependencies` 에 `workmanager` 하나만 더한다(dev 의존성 추가 0, 다른 패키지 추가 0). 사용자 허락은 CLAUDE.md §8 의 「B-flutter.md 에 적힌 것은 바로 써도 된다」다. `app/android/` 에서 gradle 설정만 필요하면 바꾼다(소스 매니페스트 제외).
3. **게이트 G1**: `flutter analyze` 0, `flutter build apk --debug --dart-define-from-file=.env.test` 성공, `flutter build web --dart-define-from-file=.env.test` 성공, **BASE(`21a9790`) `pubspec.lock` 에 있던 모든 패키지의 버전이 그대로**이다(하나라도 바뀌면 `drift`·`sqlite3` 계열이면 `app/tool/build_web_db_assets.sh` 를 다시 돌려야 하므로 멈추고 알린다). 새로 들어온 이름은 `workmanager` 와 그 플랫폼 패키지(`workmanager_*`)뿐이고(그 밖의 새 이름이 있으면 멈추고 알린다) 이름·버전·병합 매니페스트에 새로 붙은 권한·서비스를 progress 에 적는다. `shared_preferences` 는 직접 의존성이 아닌 채로 둔다. 실패하면 중단한다.
4. 커밋: `build(3C): 주기 동기화용 workmanager 패키지 추가`. 관련: ITEM-109.

### 단계 3 — 안드로이드 SQLite 동시 접근 (Q71 (1), `feat(3C)` + `test(3C)`)
5. `lib/data/local/open_database.dart` 의 `driftDatabase` 에 `native: DriftNativeOptions(setup: …)` 로 `PRAGMA journal_mode=WAL`, `PRAGMA busy_timeout=<sqliteBusyTimeoutMs>`. `setup` 은 isolate 로 보내지므로 **닫힌 변수를 쓰지 않는 람다**(타입 추론)이고 상수는 최상위 값을 읽는다. `package:sqlite3` 를 가져오지 않는다. `shareAcrossIsolates` 는 켜지 않는다. 웹 옵션은 바꾸지 않는다. 프로덕션과 테스트가 **같은 옵션을 만드는 코드 한 곳**을 쓴다(복사 금지, D2).
6. **게이트 G3a**: 임시 폴더의 파일 DB 를 같은 옵션으로 두 연결로 열어(B8) 확인한다. 지금 안드로이드 DB 는 저널 모드 `delete`(3B 기록)이므로 **이미 있는 DB 파일이 처음 열릴 때 WAL 로 바뀌는지**도 본다(기존 설치 → 갱신 시나리오: `delete` 모드 파일을 만들어 두고 새 옵션으로 열면 `wal`). DB 경로(`/data/data/io.github.ppnavillera.halilapp/app_flutter/todo_<사용자 ID>.sqlite`)와 이제 `-wal`·`-shm` 이 생긴다는 것을 progress 에 적는다.
7. 커밋: `feat(3C): 안드로이드 로컬 DB 를 WAL 과 busy timeout 으로 연다`, `test(3C): …`. 관련: ITEM-109, Q65, Q71.

### 단계 4 — 백그라운드 순수 부분 (Q65 (2), Q69, `feat(3C)` + `test(3C)`)
8. **엔진에 「당겨오기만」 경로**: 위 사실표대로 `pull()` 은 실패 때 보내기를 부르는 재시도 타이머를 건다. 백그라운드용으로 **재시도 타이머를 걸지 않고 보내기도 하지 않는 한 번짜리 당겨오기**(예: 엔진 생성 옵션 또는 별도 진입점)를 `lib/data/sync/` 에 만든다. 기존 앞쪽 경로(`start`·`pull`·`flush`)의 동작은 바뀌지 않는다(스프린트 3·3B 단위 테스트가 그대로 통과).
9. **순수 진입 함수** `lib/data/sync/background_pull.dart`(순수 Dart, `dart:io`·플러그인 없음): `Future<BackgroundPullResult> runPeriodicPull({…주입…})`. 주입: 저장된 세션 확인·복원 함수, 사용자 DB 열기 함수, 원격, `Clock`, `Scheduler`, 로그 함수. 동작은 3B 계약 단계 7 의 21번(원문 `deec2de`)을 따른다: (가) 복원된 세션이 없으면 DB 를 열지 않고 원격을 부르지 않으며 결과 `noSession`; (나) 있으면 사용자 DB 를 열고 위 8번 경로로 **한 번 당겨오고** DB 를 닫으며 결과 `pulled`(구독 0·쓰기 보내기 0·알림 재예약 0); (다) 어디서든 오류(네트워크·원격·DB·세션 갱신)가 나면 예외를 밖으로 내지 않고 결과 `error`, DB 는 닫힘; (라) 시작·끝 표지를 `debugPrint` 로 남긴다. 어떤 결과에서도 이 함수의 호출자는 WorkManager 에 「성공」을 돌려준다(Q76, 다음 주기가 재시도, 당겨오기는 같은 행을 두 번 받아도 `version` 큰 쪽만 남아 멱등이다).
10. 커밋: `feat(3C): 주기 당겨오기 순수 부분`, `test(3C): …`. 관련: ITEM-109, Q65, Q69, Q76.

### 단계 5 — 앞으로 올 때 다시 읽기와 세션 경합 완화의 순수 부분 (Q71 (2), Q70, `feat(3C)` + `test(3C)`)
11. **앞으로 올 때 로컬 관찰 다시 읽기**: 다른 엔진(백그라운드)이 쓴 행은 본체의 `watch` 에 알림이 가지 않으므로, 앱이 `resumed` 가 될 때 drift `markTablesUpdated` 로 관찰 스트림을 다시 읽게 한다. 위치는 `lib/app` 또는 `lib/data/local`(`lib/features` 는 바꾸지 않는다).
12. **세션 경합 완화의 순수 부분(Q70, 위 「세션 경합 완화 방식」)**: 순수 Dart 로 `lib/data/sync/` 에 둔다(`dart:io`·`dart:ui`·플러그인·drift 를 가져오지 않는다. 시계는 `Clock` 주입). (가) **본체 쪽 응답**: 현재 세션을 받아 접근 토큰이 만료(SDK `Session.isExpired` 와 같은 경계: 지금+만료 여유가 `exp` 보다 **뒤일 때**, 곧 남은 시간이 여유 30초보다 **짧을 때**만. 여유 값은 상수로 다시 적지 않고 주입 값으로 받는다. `gotrue.dart` 가 `Constants` 를 `hide` 하므로 값의 출처는 구현자가 정해 progress 에 적는다, P3·R4)면 주입된 갱신 함수를 **한 번** 부르고 `{사용자 ID, 접근 토큰}` 을 돌려주며, 세션이 없으면 「세션 없음」, 갱신이 네트워크 오류로 실패하면 세션을 지우지 않고 「오류」를 돌려준다. (나) **백그라운드 쪽 세션 얻기**: 주입된 「본체 연결」(이름 찾기·요청·응답 기다림·이름 지우기를 인터페이스로)이 있으면 요청해 응답을 쓰고(저장소 읽기·갱신 호출 0), 응답이 시간 초과이면 갱신 0·당겨오기 0·「오류」와 (찾은 포트가 지금 표의 포트와 같을 때만) 이름 지우기, 연결이 없으면(이름 없음) 저장소의 세션을 읽어 만료일 때만 **정확히 한 번** 갱신 시도하고 성공하면 같은 저장소에 쓴다. 갱신이 네트워크 오류로 실패하면 저장소 세션을 남긴 채 「오류」이고, 저장소 세션이 지워지는 것은 서버가 갱신 토큰을 거절한 경우(P4)뿐이다. `autoRefreshToken: false` 인 클라이언트로 `Supabase.initialize` 의 자동 복원을 타는 조합은 만료 세션을 지우므로 쓰지 않는다. 자동 갱신 타이머를 남기지 않는다(쓴다면 작업 끝에 멈추고 근거를 progress 에 적는다). 「본체 연결」의 요청·응답은 **원시 값**(`String`·`int`·`Map<String,String>`·`SendPort`)만 주고받는다(별도 엔진의 isolate 는 다른 isolate 그룹이라 클래스 객체를 보낼 수 없다, R5). 이 갈래의 SDK 연결 구현(저장소 읽기·갱신·쓰기)은 `workmanager`·`dart:isolate` 를 가져오지 않는 별도 파일에 두어 VM 테스트가 플러그인 없이 실제 `GoTrueClient` 로 돌 수 있게 한다(B12 (바)). 방식의 세부는 구현자가 정해 Q65 메모·progress 에 적는다. 결과 조건만 B12·B17 로 판정한다. 갱신이 서버의 갱신 토큰 거절이라 SDK 가 로그아웃하며 저장소 세션을 지우는 갈래(P4)는 Q70·Q76 구현 메모에 적는다.
13. **게이트 G7 (별도 엔진 초기화, 에뮬레이터)**: 단계 6 의 apk 로 헤드리스 엔진(`DartPluginRegistrant.ensureInitialized()` 뒤)에서 **두 경로 모두**(본체 있음: 이름 찾기·요청·DB 열기, 본체 없음: 저장소 세션 읽기·만료일 때 1회 갱신·DB 열기 — JWT 3600 이라 이 실행에서는 만료가 아니므로 갱신 경로는 B12 (바)와 사람 창(O2)에서 본다)가 되는지, `app_links` 같은 플러그인이 예외를 내지 않는지 logcat 의 `[sync-periodic-pull] start`→`session main|storage`→`end pulled` 로 본다. 안 되면 원인을 progress 에 적고 초기화 옵션(`detectSessionInUri: false` 등)으로 고친다. 고칠 수 없으면 멈추고 알린다.
14. 커밋: `feat(3C): 앞으로 올 때 로컬 관찰을 다시 읽는다`, `feat(3C): 백그라운드와 본체 사이 세션 경합 완화의 순수 부분`, 각 `test(3C)`. 관련: ITEM-109, Q70, Q71.

### 단계 6 — 플랫폼 부분: 진입점·등록·본체 응답 (`feat(3C)` + `test(3C)`)
15. `lib/platform/background_sync/{background_sync.dart(조건부 내보내기: 웹·테스트 = 아무것도 안 하는 스텁), android/…}`: (가) **세션이 있는 앱이 열린 뒤**(로그인된 사용자 ID 가 정해진 때, `SyncSession` 시작 부근에서 주입된 인터페이스로) `Workmanager().initialize(callbackDispatcher)` 와 `registerPeriodicTask`(고유 이름 `sync-periodic-pull`, 간격 = `periodicPullIntervalMs` 를 `Duration` 으로, **첫 실행 지연(`initialDelay`) = 같은 `periodicPullIntervalMs`**(새 상수 없음, 로그인 직후 첫 실행이 본체의 첫 전체 당겨오기와 쓰기 잠금을 다투다 `SQLITE_BUSY` 로 지던 것을 피함, 사람 결정 2026-12-06), 기존 것이 있으면 **유지** — 그래서 첫 지연은 처음 등록할 때 한 번만 걸리고 앱을 열 때마다 다시 걸리지 않는다)를 부르고, **본체의 응답 포트를 `IsolateNameServer` 에 등록**한다(`resumed` 마다 다시 등록·`detached` 에서 지움, 응답은 단계 5 의 순수 부분이 하고 갱신 함수는 본체 SDK 클라이언트의 갱신). 세션이 없으면 부르지 않는다. 앱 프로세스가 새로 시작될 때마다(콜드 스타트) 이 등록 코드가 다시 불리지만 작업은 하나다(유지 정책). 로그아웃 때의 취소는 4단계(Q17)라 이번에 만들지 않는다. (나) 백그라운드 진입점은 `@pragma('vm:entry-point')` 최상위 함수: `DartPluginRegistrant.ensureInitialized()` 뒤 본체 응답 포트를 찾아 단계 5 의 규칙대로 세션을 얻고(본체 있음: 본체가 준 접근 토큰, 본체 없음: **같은 환경 값**(`String.fromEnvironment`)으로 저장소의 세션을 읽어, 만료(여유 포함)면 **갱신을 정확히 한 번** 시도하고 성공하면 같은 저장소에 쓴다. 갱신이 네트워크 오류로 실패하면 저장소 세션을 남긴 채 `error`, 저장소 세션이 지워지는 것은 서버가 갱신 토큰을 거절한 경우(P4)뿐이다. `autoRefreshToken: false` 인 클라이언트로 `Supabase.initialize` 의 자동 복원을 타는 조합은 만료 세션을 지우므로 쓰지 않는다. 자동 갱신 타이머를 남기지 않는다(쓴다면 작업 끝에 멈추고 근거를 progress 에 적는다). `detectSessionInUri` 는 끈다), 단계 4 의 `runPeriodicPull` 을 부른 뒤 항상 성공을 돌려준다. 위젯·단위 테스트는 실제 플러그인을 부르지 않고 인터페이스 가짜를 쓴다. **등록 규칙(B11)은 `lib/platform/background_sync/` 안에서 `android/` 밖의 순수 Dart 파일**(`workmanager`·`dart:isolate` 를 가져오지 않음, 웹 스텁은 그것을 가져오지 않는다)에 두고 `android/` 가 그것을 부른다(R2).
15a. **게이트 G8 (별도 엔진에서 이름 표가 보이는가 — 단계 6 의 첫 확인, 에뮬레이터)**: 위 15 의 등록·진입점의 골격(실제 당겨오기 없이 「이름 찾기 → 있으면 요청·응답 → 표지」까지)을 올린 디버그 apk 로, 사람이 `android-login.sh` 로 로그인한 뒤 **앱을 홈으로 보낸 상태에서** `cmd jobscheduler run -f` 로 작업을 돌려 logcat 에 `[sync-periodic-pull] session main` 이 나오는지 본다(이름이 보였고 본체가 응답했다는 뜻). 이어서 `am kill` 로 프로세스를 죽인 뒤 같은 방법으로 돌려 `session storage` 가 나오는지 본다. 통과 기준은 두 표지가 모두 나오는 것이다. **안 나오면 단계 6 을 멈추고** `docs/open-questions.md` Q77(제안 때 적어 둠)로 사람에게 보고한다. 요청·응답은 **원시 값**(`String`·`int`·`Map<String,String>`·`SendPort`)만 보낸다(별도 엔진의 isolate 는 다른 isolate 그룹이라 클래스 객체는 보낼 수 없다, 평가자 R5). 이 형식으로 확인한다. 이 확인의 결과(표지 줄·시각)를 progress 에 적는다.
16. **게이트 G2 (강제 실행이 어떻게 동작하는지 — 평가 시간표를 정하는 확인, 에뮬레이터)**: 디버그 apk 를 올리고 사람이 `android-login.sh` 로 로그인한 뒤 logcat 표지와 기기 시각으로 본다. (가) 등록 직후 **자동 첫 실행이 없는지**(첫 지연이 있으므로 로그인 뒤 15분 안에 `[sync-periodic-pull] start` 표지가 없다, `dumpsys jobscheduler` 의 이 작업 `Delay=` 가 로그인 직후 약 15분이고 시간이 가며 줄어든다 — 사람 결정 2026-12-06). 첫 실행은 등록 +15분 뒤다(자연 실행 또는 그 뒤의 강제 실행). (나) `dumpsys jobscheduler` 에서 이 앱의 WorkManager 작업 번호를 **매번 다시 읽어** `adb shell cmd jobscheduler run -f io.github.ppnavillera.halilapp <번호>` 를 ① 마지막 실행(첫 실행은 **등록 시각 +15분**, 자동 포함)으로부터 15분 이상 지난 뒤 ② 15분 안에서 돌린다. ①은 표지 쌍이 나와야 한다. ②는 (A) 표지가 나온다 → 연달아 돌 수 있다, (B) 표지가 없고 logcat 의 `WM-…` 로그에 「일정보다 일찍 실행」(before schedule) 건너뜀이 남는다 → 평가자가 실행마다 직전 실행으로부터 15분 이상 띄워야 한다. 결과 (A)/(B), 건너뜀 로그 줄, 작업 번호를 찾는 명령, 실행이 **어느 엔진·프로세스**(앱이 앞/뒤/죽음 각각)에서 돌았는지를 progress 에 적는다. 어느 때도 표지가 안 나오면(①도 실패) 그때만 중단하고 보고한다. **기준은 「디스패치됐는가」가 아니라 「표지가 나왔는가」다.**
17. 커밋: `feat(3C): 주기 당겨오기 작업 등록과 백그라운드 진입점`, `test(3C): …`. 관련: ITEM-109, Q65, Q69, Q76.

### 단계 7 — 마무리 (평가 가능 상태)
18. **자체 점검(통과 선언 아님)**: `flutter analyze` 0, `flutter test`(VM), `flutter test --platform chrome test/core test/data/sync/background_pull_test.dart test/data/sync/pull_only_test.dart test/data/sync/session_link_test.dart test/platform/background_sync/background_sync_test.dart`(drift·`dart:io`·플러그인을 가져오지 않는 파일이고 머리에 `@TestOn('vm')` 없음. 다른 파일을 더하면 progress 에 목록을 적는다), `TZ=America/New_York flutter test test/core`, apk·web 빌드, `bash harness/checks/policy-literals.sh`, `./init.sh --test` 후 `env -u SPRINT3B_ANDROID bash harness/checks/run-all.sh`(**`SPRINT3B_ANDROID=1` 로 돌리지 않는다**, P6). 에뮬레이터: G2·G7 결과 정리.
19. `docs/open-questions.md` 의 Q65·Q69~Q72 에 구현 메모, Q76 갱신(주기 작업이 서버의 갱신 토큰 거절을 만나 SDK 가 저장소 세션을 지우는 갈래 P4 포함), Q77 상태 정리는 계약과 별도의 `docs(spec)` 커밋. `harness/progress.md` 에 기록: 스프린트 id, 한 일, G1·G2·G3a·G7·G8 결과, 사람 창(O2) 사용 기록, 만료 여유 값의 주입 출처(R4), DB 경로와 저널 모드(`wal`), 갱신 토큰 경합 완화 방식(구현 세부), 새 정책 상수 둘, 임시 처리 목록, 남은 문제, 사람이 할 일.

## 만들지 않는 것

- **백그라운드에서 대기열 보내기**(Q69), 백그라운드 알림 재예약(00 §8.1 표의 「알림 재예약」은 5단계), 백그라운드 실시간 구독.
- **서버 변경**: `supabase/` 전부. `db-push-test.sh`·`db-test-remote.sh` 를 쓰지 않는다.
- **정식 화면·설정·로그아웃**(Q17): 로그아웃 때 주기 작업 취소, 설정에서 동기화 끄기·간격 바꾸기는 4단계 이후다. 화면 변경 0.
- **계정 값이 든 apk·테스트 정의 파일·`integration_test` 계정 로그인**(H9, O1). 3B 의 `app/tool/run_integration_test.sh`·`integration_test/edit_title_test.dart` 는 그대로 둔다.
- **`lib/dev/**` 변경**(앱 본체의 `Supabase.initialize` 가 거기 있다 — 본체를 `autoRefreshToken: false` 로 바꾸지 않는다, A29)와 **Kotlin·Java 소스 변경**(메서드 채널 없음), `lib/` 에서 `package:shared_preferences` 가져오기(O6 기본안). 이 둘은 G8 이 실패해 사람이 Q77 에서 고를 때만 연다. 본체 초기화를 바꾸는 대안(`lib/dev` 변경, A29 갱신)은 **만료 저장 세션 콜드 스타트에서 SDK 가 세션을 지우지 않게 하는 처리가 함께 있어야** 한다(B18·Q72).
- **그 밖의 새 패키지**, `app/web/` 의 drift 자산 재생성, 소스 매니페스트 변경, 새 `.env.*`, service role 키를 클라이언트·`app/.env*` 에 넣는 것, `docs/` 명세 파일 수정(`open-questions.md` 추가는 한다), `features.json` 의 `passes`·`steps`·`sprint` 수정, `lib/dev`·`lib/features/**` 변경.
- **`GuardedRemote` 의 `deleteAccount` 15초 제한**(3B 평가자 권장 1): 스프린트 9 계약에서 정한다. 건드리지 않는다.
- 배터리 최적화·제조사 정책에 맞춘 지연 대응(검사는 `adb` 강제 실행).
- 시연용 프로젝트 반영.

## 알려진 위험 (평가자가 알아 둘 것)

- **갱신 토큰 경합**(Q70): 본체(메모리 세션)와 별도 엔진(저장소 세션)이 같은 갱신 토큰을 따로 쓰면 서버가 앞 것을 폐기해 세션이 깨진다. 접근 토큰이 실제로 만료돼야 재현되므로 JWT 300초가 필요하다(H3). 이 계약은 「본체가 살아 있으면 본체만 갱신한다」로 푼다(위 「세션 경합 완화 방식」). 남는 갈래: (1) 이름은 있는데 응답이 없으면 그 실행을 `error` 로 버린다. 이름은 찾은 포트가 지금 표의 포트와 같을 때만 지우므로, 본체가 살아 있는데 느렸던 경우 **다음 주기가 「본체 없음」 경로로 가서 저장소의 갱신 토큰을 쓰는 Q70 경합이 생길 수 있다**(본체가 다시 등록하는 `resumed` 전까지, 드문 경우). (2) 「본체 없음」 판단 직후 사용자가 앱을 열면 짧게 겹칠 수 있다. (3) **백그라운드가 직접 갱신했는데 서버가 갱신 토큰을 거절하면(P4)** SDK 가 로그아웃하며 저장소 세션을 지운다 — 다음 시작은 로그인 화면이다(본체가 없었으므로 메모리와 어긋나지 않음, Q70·Q76 메모에 적는다). (4) 이름 표 공유가 안 되면 G8 에서 멈춘다.
- **SQLite 동시 접근**: WAL·busy timeout 은 파일 잠금만 막는다. 다른 엔진의 쓰기는 본체 `watch` 에 안 닿는다 → 앞으로 올 때 다시 읽기. **앱이 이미 앞에 있을 때 주기 작업이 돌면 화면이 낡아 보일 수 있다**(알려진 한계, 주기 작업은 앱이 뒤에 있을 때를 가정). 기존 설치의 DB 파일은 처음 열릴 때 `delete` → `wal` 로 바뀐다(되돌릴 수 없는 파일 형식 변경이 아니라 같은 SQLite 가 읽는 모드 변경).
- **강제 실행이 간격 안에서 건너뛰어질 수 있다**(G2 (B)): 그러면 실행마다 15분 이상 띄워야 한다(평가 시간표). 등록 직후에는 자동 첫 실행이 없다(첫 지연, 사람 결정 2026-12-06). 첫 실행은 등록 +15분이고 그 전의 강제 실행은 건너뛰어진다(기기 확인, 지연은 줄어들 뿐 새로 걸리지 않는다).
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
| E11 | **시간 기준의 시작점과 네트워크 전환 기록** (사람 결정 2026-12-06, `harness/criteria.md` §1 「안드로이드 시간 기준의 환경 탓 판정」). 계약의 모든 「복구 뒤」 시간(B18 의 T0 기준 `SYNC_PULL_LIMIT_MS`, B20 의 3B B13·B14 5000ms 등)은 비행기 모드 해제 시각이 아니라 **기기 네트워크가 실제로 연결된 시각**(기기 안 연결 확인이 처음 성공한 때, T0)부터 잰다. **해제 → T0 시간도 함께 기록한다**(길어도 앱 실패가 아니다). 측정 구간(시작 시각~판정 시각)의 logcat 에 **기기 네트워크 전환 기록**(`onNetworkChanged`, 연결 종류·주소 바뀜)이 있으면 그 회차의 **시간 기준만** 「확인 불가」로 보고 다시 잰다 | 환경 불확인은 실패 횟수에 세지 않는다. 같은 문제가 2회 연속이면 멈춘다(H5). **동작이 틀린 경우**(반영이 아예 안 됨, 순서가 틀림, 오류 표지, 데이터 손실)는 환경과 무관하게 앱 실패이고, 5000ms 같은 한계값과 동작 기준은 이 규칙으로 바뀌지 않는다. `criteria.md` 와 이 계약이 다르면 `criteria.md` 를 따른다 |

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
| H3-0 | 계약 승인 뒤, 구현 전 | 사람 | **2026-12-04 O1~O7 을 모두 정했다**(O2 연다, O3 5000ms, 나머지 기본안). **Q77 은 G8 이 실패했을 때만** 사람이 답한다 |
| H3-1 | 구현이 끝나고 평가자를 부르기 전 | 오케스트레이터 | 사람에게 「3C 검수 2단계에서 JWT 만료를 300초로 바꿔야 한다. 평가 시간표의 2단계 길이(아래)만큼 켜 둔다」고 알린다 |
| H3-2 | **1단계(JWT 3600) 검수가 끝난 뒤** | 평가자 → 오케스트레이터 → 사람 | 평가자는 1단계 결과를 평가 파일에 쓰고 「대기: 사람 작업 H3-2」 로 멈춘다. 사람이 **검사용 프로젝트**의 JWT expiry 를 **300초**로 바꾼다. **같은 화면에서 갱신 토큰 회전(재사용 감지)이 켜져 있는지와 재사용 허용 시간 값을 확인해 알린다.** 꺼져 있으면 B17 (나) 는 「확인 불가」(통과 아님)다 |
| H3-3 | 사람이 바꾼 뒤 | 평가자 | 이미 받은 토큰은 3600초가 남아 있으므로 **`pm clear` → `android-login.sh` 로 다시 로그인**한다. 새 세션의 `expires_in` 이 300 인지 **값 출력 없이** 확인하고 아니면 2단계를 시작하지 않는다(환경 불확인, H5) |
| H3-4 | 2단계 동안 | 평가자 | **웹 `run-all.sh`·REST 를 직접 쓰는 긴 E2E 는 2단계 안에서 돌리지 않는다**(사용자 토큰이 5분에 만료된다). 정적·단위·웹 회귀·3B 안드로이드 회귀는 모두 1단계에 한다 |
| H3-5 | 2단계가 끝난 직후(통과·실패·H5 중단 모두) | 오케스트레이터 → 사람 | 사람이 JWT expiry 를 **3600초**로 되돌린다 |
| H3-6 | 되돌린 뒤 | 평가자 또는 사람 | 새 로그인의 `expires_in` 이 3600 인지 확인한다(못 하면 평가 결과 「확인 필요」에 적고 사람이 되돌렸다고 알린 것을 기록) |

검수가 여러 회차이면(수정 후 재검수) H3-1~H3-6 을 회차마다 다시 한다. 3600 으로 되돌리기 전에 다음 회차를 시작하지 않는다. **1단계에서 B13(작업이 표지 쌍으로 끝남)이 FAIL 이면 2단계(사람의 300초 창)를 건너뛴다**(O7 기본안, 사람 창을 헛되이 쓰지 않는다). B13 이 PASS 이면 다른 1단계 항목에 FAIL 이 있어도 2단계는 돈다.

## 생성자 기기 확인 창 (O2, 사람 결정 2026-12-04) 과 창 사용 기록

- **연다.** 구현 중 B17·B18 과 같은 시나리오를 기기에서 확인할 준비가 되면(단계 6 의 apk 가 G7·G8 을 통과하고 B12 (바)가 통과한 뒤) 생성자가 오케스트레이터에게 알린다. 오케스트레이터가 사람에게 전한다. 사람이 **검사용 프로젝트** 의 JWT expiry 를 **300초**로 바꾸고, 같은 화면에서 갱신 토큰 회전(재사용 감지) 여부와 재사용 허용 시간 값을 알린다(H3-2 와 같다. 꺼져 있으면 (나) 는 확인 불가). 생성자는 사람이 `pm clear` 뒤 `android-login.sh` 로 로그인한 것으로 시작하고 계정 값을 읽거나 입력하지 않는다(H9). 새 세션 `expires_in` 이 300 인지 값 출력 없이 확인한다(아니면 시작하지 않는다).
- 이 창에서 하는 일은 B17 (가)(나)·B18 과 같은 시나리오의 **자체 점검**이다. 통과 선언이 아니며, 평가자는 검수 2단계에서 따로 돈다. 순서는 B18 이 맨 끝이다(P6). 창 안에서 웹 `run-all.sh`·긴 E2E 는 돌리지 않는다(H3-4).
- 창은 필요한 만큼만 연다((A) 약 25분 / (B) 약 50분을 가정, 실제 값은 아래 칸에 적는다). 끝나면(통과·실패·중단 모두) 생성자가 오케스트레이터에게 알리고 사람이 JWT 를 **3600초**로 되돌린다. 되돌린 뒤 새 로그인의 `expires_in` 이 3600 인지 확인한다(H3-6). 되돌렸다는 알림 없이 다음 작업을 하지 않는다.
- 같은 내용을 `harness/progress.md` 에도 옮긴다(B23). 값·토큰은 적지 않는다.

**창 사용 기록 (구현 때 생성자가 채운다. 평가자가 B23 에서 대조한다)**

| 창 | 연 시각(사람이 알려 준 값, 기기 시각이 있으면 함께) | 돌린 것(항목·횟수·실행 번호) | 결과(PASS/FAIL/무효/확인 불가 + 원인 한 줄) | 닫은 시각 | 3600 복구 확인(`expires_in`) |
|---|---|---|---|---|---|
| 1 | 2026-12-04 22:07 KST(사람이 알림, JWT 3600→300 저장 후 300 확인, 갱신 토큰 회전·재사용 감지 켜짐, 재사용 허용 10초). 기기 시각 1796389716(22:08 KST) 부터 | `pm clear` 1회 → `android-login.sh` 1회(기기 22:09, `expires_in` 300 확인: 세션 JWT `exp-iat`=300, 값 출력 없음) → 자동 첫 실행 R0(기기 1796389740, `session main → end pulled`) → 앱을 뒤로 둔 채 `exp` 지남 확인(백그라운드 자동 갱신 없음) → **B17(가)** 강제 실행 1회(R0+924초, 번호 0, `am kill` 뒤 pidof 빈 것, `start → session storage → end pulled`, 갱신 토큰 sha 변경, 새 `exp` +277초) → 앱 열기 → 받은편지함 → 제목 수정 → 대기열 0·`tasks` 커서 서버 값으로 전진 → **B17(나)** 자연 주기 실행 1회(기기 1796391570, 직전 실행+905초, 앱 뒤·pid 24394 그대로, `start → session main → end pulled`, 본체가 갱신해 갱신 토큰 sha 변경) + 강제 실행 1회(1796391602, 일정보다 이른 실행으로 건너뜀 → 무효, 판정에 쓰지 않음) → 60초 이상(약 130초) 뒤 앱 앞으로 → 받은편지함 → 제목 수정 → 대기열 0·커서 전진 → **B18** 1회(비행기 모드 → `exp` 지남 확인 → 오프라인 제목 수정(대기열 1) → `am force-stop`(pidof 빈 것) → `am start` → 끊긴 채 받은편지함에 고친 제목 → 비행기 모드 해제) | B17(가) **통과 근거 있음**(서버 제목 REST 확인은 하지 않음: 계정 값 없이는 못 함, 대기열 0·`tasks` 서버 시각 갱신으로 대신 — 평가자가 REST 로 확인) / B17(나) **통과 근거 있음**(자연 주기 실행으로 확인, 같은 한계: REST·할 일 W 넣기·「앞으로 온 뒤 W 가 DB 에 보임」은 하지 않음) / B18 **통과 근거 있음**(비행기 모드 해제 뒤 세션 갱신 +1.6초, 서버 반영 +2.6초, 모두 해제 시각 기준이라 `nc -z` 첫 성공 T0 는 측정 못 함(스크립트 오류), 한계 5000ms 안) / B19: 창 logcat 한 파일(`sprint-3C-impl-window-logcat.log`)에서 금지 패턴 0건. 세 경우 모두 `refresh_token_already_used`·`Invalid Refresh Token` 없음 | 2026-12-04 22:46 KST(기기 1796391992), 창 안 작업 모두 끝남. 사람이 3600 으로 되돌려도 됨 | **확인됨(평가자, W5)**: 2026-12-05 13:18 KST, 사용자 토큰 REST 로그인(password grant)의 `expires_in` == 3600, 접근 토큰 JWT `exp-iat` == 3600 (값 출력 없음). 사람이 2026-12-04 23:03 KST 경 3600 으로 되돌렸다고 알림(갱신 토큰 회전 켜짐·재사용 허용 10초) |
| 2 (필요하면) | | | | | |

창 안에서 돌린 명령(스크립트 이름·`adb` 하위 명령)을 줄 단위로 progress 에 적는다(토큰·이메일 값 없음). 같은 환경 문제가 2회 연속이면 멈춘다(H5).

## 평가 시간표 (G2 결과별, 평가자 계획용)

단위: 분. 15분 간격 건너뜀 때문에 (B) 에서는 기다림이 길다. 기다리는 동안 다른 3C 정적 검사는 돌려도 되지만 **같은 계정의 웹 E2E 와 안드로이드 검사는 겹치지 않게** 한다.

| 단계 | 내용 | (A) 연달아 가능 | (B) 15분 띄움 |
|---|---|---|---|
| 1단계 (JWT 3600) | 정적·단위(VM·Chrome·뉴욕)·웹 `run-all` → 3B 안드로이드 회귀(B20, 따로) → `pm clear`·로그인·B14 등록 확인 → **등록 시각 T_reg 기록(자동 첫 실행 없음, 첫 실행은 T_reg+15분 — 사람 결정 2026-12-06)** → B15(무효 검사 + 첫 실행 R1, 한 번 더 R2) → B16(프로세스 죽음 R3) → B19 | 약 40 | 약 70 (R1 ≥ T_reg+15, R2 ≥ R1+15, R3 ≥ R2+15) |
| H3-2~3 | 사람 작업(JWT 300초), 다시 로그인 | 5~10 | 5~10 |
| 2단계 (JWT 300) | 로그인 5분 이상 뒤 접근 토큰 만료 확인(`exp`) → B17 (가)(나) → **B18 은 맨 끝**(`am force-stop` 이 예약된 작업을 지우므로, P6) | 약 20 | 약 45 (R4·R5 도 15분 띄움. 앞의 대기와 겹쳐 쓰는 것은 B17 만이고 B18 에는 쓰지 않는다) |

JWT 300초를 켜 둘 시간은 (A) 약 25분, (B) 약 50분이다. 사람이 이 시간만큼 기다려 줘야 한다.

- (R6) 2단계 시작의 `pm clear`·재로그인으로 작업이 다시 등록되고 **첫 지연(+15분)이 한 칸을 쓴다**(사람 결정 2026-12-06: 자동 첫 실행은 없음). (B) 에서 2단계 첫 실행은 등록 시각 +15분 뒤다(자연 실행 또는 그 뒤의 강제 실행). 위 「(B) 약 45」 안에 든다 — 평가자 계획에 적는다.

## 검증 기준 (평가자가 실제로 확인할 항목)

> 확인 방식: **자동** = 평가자가 검증 스크립트로 판정 / **직접** = 눈으로 보거나 읽어야 하는 것 / **단위** = `flutter test`. 스크립트: `sprint-3C.sh`(정적·단위·범위), `sprint-3C-android.sh`(에뮬레이터 `adb`, `SPRINT3C_ANDROID=1` 일 때만, 아니면 `SKIP` 한 줄 + exit 0). 안드로이드 판정은 **평가자가 `adb`(uiautomator, `input`, `cmd jobscheduler`)로 직접 조작**한다. 시간 제한은 `sync-contract.md` §2(`SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 5000, `STEP_LIMIT` 20000). **넘으면 FAIL**이고 다시 돌려 통과시키지 않는다(환경 불확인 규칙 H5 의 예외만 3B 3회차 규칙을 따른다).

| # | 기준 (확인 가능한 문장) | 근거 § | 확인 방식 | 유형 | 비고 |
|---|---|---|---|---|---|
| **범위·정적** | | | | | |
| B1 | `21a9790..<마지막 구현 커밋>` 의 바뀐 파일이 모두 허용 경로이다: `app/lib/{app,data,platform}/**`, `app/lib/main.dart`, `app/lib/core/rules/policies/policies.dart`, `app/android/**`(소스 매니페스트·Kotlin·Java 소스 제외, gradle 설정만), `app/test/**`, `app/pubspec.yaml`, `app/pubspec.lock`, `docs/open-questions.md`, `harness/progress.md`, 이 계약 파일. **`app/tool/**`·`app/integration_test/**`·`app/android` 의 Kotlin·Java 소스는 변경 0**(통합 테스트를 만들지 않고 drift·sqlite3 버전이 그대로면 웹 drift 자산도 다시 만들지 않는다. 사람이 O1 (가)를 고르면 그때 `app/integration_test/` 를 다시 연다. 사람이 Q77 에서 Kotlin 채널을 고르면 그때 그 파일을 허용 목록에 적는다). `supabase/`·`app/web/`·`app/lib/dev/`·`app/lib/features/**`·`app/lib/core/rules/`(policies 제외)·소스 AndroidManifest·`harness/features.json`·`harness/criteria.md`·`harness/sync-contract.md`·`CLAUDE.md` 변경 0 | 계약 | 자동 | 정상 | 평가자 커밋(`harness/checks/sprint-3C*`, `harness/evaluations/sprint-3C.md`, 갱신한 기존 스크립트)은 평가자가 제외 범위를 고정해 적는다. 비교 범위의 끝은 구현 마지막 커밋으로 고정 |
| B2 | `pubspec.yaml` 에 새로 생긴 의존성 이름이 `workmanager`(dependencies)뿐이고 dev 추가 0, 금지 목록(`go_router`·`uuid`·`web`·`freezed`·`json_serializable`·`riverpod_generator`·`intl` 직접)은 그대로 없다. **`shared_preferences` 는 직접 의존성이 아니고 `app/lib/` 에서 `package:shared_preferences` 를 가져오는 줄이 0 이다**(O6 기본안). **BASE(`21a9790`) `pubspec.lock` 에 있던 모든 패키지의 버전이 그대로**이고(하나라도 바뀌면 FAIL), 새로 들어온 이름은 `workmanager` 와 `workmanager_*` 뿐이다(progress 에 이름·버전 기록과 대조). 새 `.env.*` 0, service role 키 모양 0, **커밋된 파일·커밋 메시지·패치에 검사용 계정 이메일·비밀번호 값 0**(일치 수만 센다), `app/build`·`app/.dart_tool` 이 git 에 하나도 없다 | CLAUDE.md §7·§8, H9 | 자동 | 정상 | 계정 값 apk 를 만들지 않았으므로 `app/build` 의 apk 에도 값이 없어야 한다(평가자가 만든 apk 항목 대조) |
| B3 | 서버 불변: `supabase/` 변경 0, `db-push-test.sh`·`db-test-remote.sh` 를 구현자가 부르지 않았다 | 계약 | 자동 | 정상 | |
| B4 | 플랫폼 분리: `package:workmanager`·`dart:ui` `IsolateNameServer`·`dart:isolate` 를 가져오는 파일이 `lib/platform/background_sync/android/` 안에만 있다. `lib/data`·`lib/features`·`lib/app` 에 `dart:io`·`kIsWeb`·`defaultTargetPlatform`·`workmanager`·`IsolateNameServer` 0. `lib/platform/background_sync/background_sync.dart` 는 조건부 내보내기이고 스텁이 있다. `flutter build web` 이 성공한다. `lib/core/rules/` 는 여전히 순수(`rules_purity_test`). **웹 릴리스 산출물(`flutter build web` 의 `main.dart.js`)에 `sync-periodic-pull` 문자열 0** — `background_pull.dart`·`session_link.dart` 가 안드로이드 구현에서만 가져와질 때 성립한다(웹 스텁이 가져오지 않는다) | B-flutter §2·§3 | 자동 | 정상 | `workmanager_web` 이 웹 플러그인 등록 코드에 들어갈 수 있어 `workmanager` 문자열 0 은 요구하지 않는다. 앞의 `sync-periodic-pull` 0 이 깨지면 웹 번들에 백그라운드 코드가 들어갔다는 뜻이다(P5) |
| B5 | 정책 값: `policies.dart` 의 추가 줄 중 주석이 아닌 줄이 **정확히** `const int periodicPullIntervalMs = 900000;` 와 `const int sqliteBusyTimeoutMs = 5000;` 두 줄이고 지운 줄 0, 각 상수 바로 위 주석에 (새로 정함)·Q65 (1)/Q71·§ 가 있다. `lib/data`·`lib/platform`·`lib/app`·`lib/features`·`main.dart` 에 900000·5000·`minutes: 15` 리터럴 0, 간격은 상수를 가져다 쓴다. `lib/data/sync` 에 `DateTime.now`·`Timer`·`Future.delayed`·`sleep`·`.timeout(` 직접 호출 0 | CLAUDE.md §2 | 자동 | 정상 | 후보 판단은 평가자(`policy-literals.sh`) |
| B6 | `flutter analyze` 이슈 0, `flutter test` 전부 통과·건너뜀 0·이름에 § 없는 테스트 0, **`flutter test --platform chrome test/core test/data/sync/background_pull_test.dart test/data/sync/pull_only_test.dart test/data/sync/session_link_test.dart test/platform/background_sync/background_sync_test.dart` 가 통과한다**(drift·`dart:io`·플러그인을 가져오지 않는 파일. `background_sync_test.dart` 는 `android/`(`dart:isolate`·`workmanager`)를 전이로도 가져오지 않는다 — 등록 규칙의 순수 파일만 가져온다. 다른 파일을 더하면 progress 에 목록을 적는다), `TZ=America/New_York flutter test test/core` 통과 수가 서울과 같다, `flutter build apk --debug`·`flutter build web`(`--dart-define-from-file=.env.test`) 성공 | CLAUDE.md §5 | 자동 | 정상 | drift 를 가져오는 `wal_concurrency_test.dart`·`resume_refresh_test.dart` 는 VM 만이다(B8·B9 비고) |
| B7 | 소스 매니페스트의 권한·receiver·service·activity 속성이 BASE 와 같다(`sprint-0.sh` A10 통과). 병합 결과에 새로 붙은 항목은 progress 에 기록돼 있다 | 스프린트 0 | 자동 | 정상 | 소스를 바꿔야 했다면 멈추고 알린 기록이 있어야 한다 |
| **단위** | | | | | |
| B8 | **WAL·busy timeout(G3a)**: 임시 폴더의 파일 DB 를 프로덕션과 같은 옵션으로 열면 `journal_mode=wal`, `busy_timeout`==`sqliteBusyTimeoutMs`. 같은 파일을 연 두 연결에서 한쪽이 쓰기 트랜잭션을 쥔 동안 다른 쪽 쓰기가 busy timeout 안에서 기다렸다 성공하고 `SQLITE_BUSY`·`database is locked` 예외가 없다(경계: 쥔 시간이 timeout 보다 짧으면 성공, 길면 실패 — 값은 시험용으로 짧게 넘길 수 있다). 한 연결이 쓴 행을 다른 연결이 읽는다. `delete` 모드로 만들어 둔 기존 파일이 새 옵션으로 열리면 `wal` 이 된다. 웹 쪽 옵션은 바뀌지 않았다 | Q65·Q71 | 단위 | 정상·경계 | VM 전용(파일 DB). 값은 정책 상수로 읽는다 |
| B9 | **앞으로 올 때 다시 읽기**: 같은 파일을 연 다른 연결이 쓴 행은 이 연결의 `watch` 에 자동으로 오지 않고(기록용 단정), `resumed` 처리 뒤에는 그 행이 `watch` 에 나온다. `inactive`·`paused` 에서는 다시 읽지 않는다 | Q71 (2) | 단위 | 정상 | |
| B10 | **백그라운드 순수 진입**(가짜 원격·가짜 시계·가짜 세션): (가) 세션 없음 → DB 열기 0·원격 호출 0·결과 `noSession`. (나) 세션 있음 → 당겨오기(읽기) 호출이 있고 **구독(채널 join) 0·쓰기 원격 호출(`updateRow`·`insertRow`·`rpc` 등) 0·알림 재예약 0**, 끝에 DB 닫힘, 결과 `pulled`. 대기열에 보류 쓰기가 있어도 보내지 않는다. (다) 원격 오류·세션 갱신 실패·DB 열기 오류 각각 → 예외가 밖으로 나오지 않고 `error`, DB 닫힘, **가짜 시계를 `syncRetryIntervalMs` 이상 앞으로 돌려도 추가 원격 호출 0·재시도 타이머 0**(`flush`·`pull` 재시도 없음). (라) 표지가 정확히 `[sync-periodic-pull] start` / `[sync-periodic-pull] end <결과>`, 로그에 제목·토큰 없음. **B10 은 `runPeriodicPull` 이 직접 남기는 줄만 본다.** `session main|storage` 표지는 주입된 세션 얻기 쪽이 남기며 B12 쪽에서 본다(R3). (마) 기존 앞쪽 경로(`start`·`pull`·`flush`)는 실패 때 여전히 재시도 타이머를 건다(회귀 대조) | 00 §8.1 주기 작업, Q65·Q69·Q76 | 단위 | 정상·예외 | 순수 Dart(Chrome 에서도). 호출자는 어떤 결과든 WorkManager 에 성공을 돌려주는지도 가짜로 본다 |
| B11 | **등록 규칙**(플러그인 자리에 가짜): 세션이 있을 때만 `initialize`·`registerPeriodicTask` 를 부른다(세션 없음 → 0회). 고유 이름 `sync-periodic-pull`, 간격 = `periodicPullIntervalMs`, 기존 작업 유지 정책, 두 번 불러도 같은 인자(작업 하나). 웹·테스트 스텁은 아무것도 하지 않는다 | Q65 (1), H7 | 단위 | 정상 | 로그아웃 때 취소는 4단계(Q17)라 보지 않는다. 등록 규칙은 `android/` 밖의 순수 Dart 파일에 있고 이 테스트(Chrome 목록)는 그 파일만 가져온다(R2) |
| B12 | **세션 경합 완화(가짜 포트·가짜 저장소·가짜 시계, 위 「세션 경합 완화 방식」)**: (가) **본체 있음**: 응답이 오면 백그라운드의 **갱신 호출 0·저장소 읽기 0·저장소 쓰기 0** 이고 응답의 접근 토큰·사용자 ID 로만 당겨온다. 본체 쪽 응답은 접근 토큰이 만료(남은 시간 < 30초, SDK `isExpired` 와 같은 경계. 경계: **30초 남음 → 갱신 0, 29초 남음 → 갱신 1**)일 때만 본체 갱신을 **한 번** 부르고, 세션이 없으면 「세션 없음」, 갱신이 네트워크 오류로 실패하면 세션을 지우지 않고 「오류」. (나) **본체 없음**(이름 없음): 저장소 세션을 읽어 만료일 때만 **정확히 한 번** 갱신하고 같은 저장소에 쓴다, 만료가 아니면 갱신 0, 갱신 네트워크 오류면 저장소 세션 그대로·결과 `error`, 자동 갱신 타이머 0. (다) **응답 없음**: `remoteRequestTimeoutMs` 가 지나면(가짜 시계) 갱신 0·당겨오기 0·결과 `error`, 이름 지우기는 찾은 포트가 지금 표의 포트와 같을 때만 1(그 사이 다시 등록돼 다르면 0). (라) **본체의 등록**: 세션이 생기면 등록, `resumed` 마다 다시 등록해도 이름이 하나(먼저 지우고 등록), `detached` 에서 지움, 세션이 없으면 등록 0. (마) 백그라운드 한 번 뒤 **본체 메모리의 갱신 토큰이 저장소의 것과 같다**(가짜 두 쪽으로 단정: 본체 있음 경로에서 백그라운드가 저장소를 건드리지 않았으므로 어긋날 수 없음). (바) **「본체 없음」 경로의 SDK 연결 부분**(순수 부분에 주입되는 저장소 읽기·갱신·쓰기 구현)은 **실제 `GoTrueClient`(또는 실제 `Supabase.initialize`)에 가짜 HTTP 클라이언트·가짜 저장소**를 붙인 VM 단위 테스트를 둔다: 만료 세션 → 갱신 요청 1·저장소에 새 세션·`signedOut` 0·저장소 삭제 0 / 갱신 네트워크 오류 → 저장소 세션 그대로·`signedOut` 0 / 서버 거절(400 `refresh_token_not_found` 등) → 기록만(P4) / 만료 아님(경계: 30초 남음) → 갱신 요청 0 | 00 §6, Q70 | 단위 | 정상·예외·경계 | (가)~(마)는 순수 Dart(Chrome 에서도), **(바)는 VM 만**(Chrome 목록에 넣지 않는다). 방식이 아니라 결과를 판정한다. 방식 근거는 `lib/dev` 변경 0·A29·`shared_preferences` 직접 의존 없음이다(위 사실표) |
| **안드로이드 직접 (`sprint-3C-android.sh`, `SPRINT3C_ANDROID=1`)** | | | | | |
| B13 | **별도 엔진 초기화(G7·G8)**: 강제 실행한 작업이 `[sync-periodic-pull] start` → `session main` 또는 `session storage` → `end pulled` 로 끝나고 그 사이 logcat 에 `FATAL EXCEPTION`·`MissingPluginException`·`Unhandled Exception` 이 없다. **앱을 홈으로 보낸 상태에서는 `session main`, `am kill` 뒤에는 `session storage` 가 나온다**(두 경로 모두) | Q65 (2), Q70 | 자동 | 정상 | B15·B16 의 부분 결과이기도 하다. 2단계를 돌릴지의 판정 기준(O7) |
| B14 | **등록**: `pm clear` 직후 로그인 화면에서 `dumpsys jobscheduler` 에 이 앱의 WorkManager 작업이 **0개**, `android-login.sh` 로 로그인한 뒤 **1개**. 그 뒤 **홈 → `am kill`(`pidof` 가 빈 것 확인, `force-stop` 아님) → `am start` 콜드 스타트 → 받은편지함 확인 → `dumpsys jobscheduler` 작업 1개**를 **두 번** 한다(콜드 스타트마다 등록 코드가 다시 불리므로 유지 정책·중복 등록이 여기서 가려진다). 매번 작업 번호를 기록한다(같으면 유지 정책의 기록, 판정은 개수). **첫 지연(사람 결정 2026-12-06)**: 로그인 직후 `dumpsys jobscheduler` 의 이 작업에 `Delay=` 가 약 15분(`periodicPullIntervalMs`)이고 로그인 뒤 15분 안에는 `[sync-periodic-pull] start` 표지가 **없다**(즉시 자동 첫 실행 없음). 콜드 스타트 두 번 동안 작업 번호가 그대로이고 `Delay=` 는 새로 15분으로 되돌아가지 않고 시간이 가는 만큼 줄어든다(유지 정책, 첫 지연은 로그인 때 한 번만). 읽을 수 있으면 주기가 `periodicPullIntervalMs` 와 같다(못 읽으면 기록만) | Q65 (1), H7 | 자동 | 정상 | 같은 로그인 때의 등록 시각 T_reg 를 기록(G2). 첫 실행은 T_reg+15분 |
| B15 | **[ITEM-109 steps · 프로세스가 살아 있는 경로]** (1) 앱을 홈으로(`KEYCODE_HOME`), 앞 창이 런처인지 확인하고 **그 시각부터 `STEP_LIMIT`(20000ms)을 기다린 뒤** X 를 넣는다(00 §8.1 「앱이 앞에 있는 동안만」 — 그 뒤에도 X 가 들어오면 FAIL). (2) **무효 검사**: 평가자가 사용자 토큰 REST 로 할 일 X 를 넣고 서버에 있는 것을 확인한 뒤, **작업을 돌리지 않은 채** `SYNC_SIGNAL_LIMIT_MS` 끝까지 기다려 로컬 DB 복사본(본 파일+`-wal`+`-shm`)에 X 가 **없다**. X 넣기부터 이 확인까지 사이에 `[sync-periodic-pull] start` 가 하나라도 있으면 **그 회차는 무효**(FAIL 아님, 다시 한다. 단 같은 이유로 2회 연속이면 환경 불확인). 이 확인에서 X 가 보이면 FAIL(신호 없이 아니다). (3) **본 검사**: 웹 쪽(REST)에서 할 일 Y 를 넣고 서버 확인 → 작업 번호를 다시 읽어 `cmd jobscheduler run -f` → **`run -f` 부터 `start` 표지까지 `STEP_LIMIT` 안**(안 나오면 FAIL. 단 같은 구간 logcat 에 WorkManager 의 일정보다 이른 실행(before schedule) 건너뜀 줄이 있으면 그 실행은 **무효**: 평가자 간격 실수이므로 직전 실행에서 15분 이상 띄워 다시 한다) → `session main` 표지 → **앱을 앞으로 가져오기 전에** 로컬 DB 복사본에서 Y 를 찾는다(**있다**). **`start` 표지의 기기 시각부터 Y 가 처음 보인 DB 복사 폴링의 시작 시각까지 `SYNC_PULL_LIMIT_MS`.** (4) 비행기 모드를 켜고 기기 안에서 서버에 못 닿는 것을 확인한 뒤 앱을 앞으로 가져온다 → 화면에 Y 가 **있다**(존재만, 앞으로 올 때 다시 읽기 B9 가 필요하다. 오프라인이므로 앞으로 올 때 당겨오기로는 올 수 없다). (5) G2 가 정한 간격을 띄워 작업을 한 번 더 돌려 표지 쌍이 한 번 더 나온다(기록, 통과 근거는 (3)(4)) | 00 §8.1 주기 작업, B-flutter §1 workmanager, ITEM-109 | 자동 | 정상 | 화면은 시간으로 재지 않는다. **시간 기준(3)의 환경 탓 판정(E11)**: `start`~Y 가 처음 보인 폴링 구간의 logcat 에 기기 네트워크 전환 기록(`onNetworkChanged` 등)이 있으면 그 회차의 `SYNC_PULL_LIMIT_MS` 판정만 「확인 불가」(다시 잰다, 실패 횟수에 세지 않는다). 전환 기록이 없는데 한계를 넘으면 앱 탓이다. Y 가 끝내 안 오거나 표지가 `end error` 인 경우는 시간이 아니라 동작이므로 환경과 무관하게 FAIL |
| B16 | **[ITEM-109 · 프로세스가 죽은 경로]** 앱을 홈으로 보낸 뒤 `am kill` 로 죽이고 `pidof` 가 비었음을 확인(`force-stop` 은 쓰지 않는다. `am kill` 이 프로세스를 지우지 못하면 3B 원문의 대안 `run-as <패키지> kill <pid>` 를 쓴다, P2) → 웹 쪽에서 할 일 Z 를 넣고 서버 확인 → 강제 실행 → **`run -f` 부터 `start` 표지까지 `STEP_LIMIT` 안**(프로세스를 새로 띄우는 시간이 여기 든다. 안 나오면 FAIL, before schedule 건너뜀 줄이 있으면 무효 — B15 (3)과 같다) → `session storage`·`end pulled` 표지(본체 엔진 없이 세션 복원과 DB 열기가 됐다는 뜻) → **앱을 시작하기 전에** 로컬 DB 복사본에 Z 가 있다(**`start` 표지의 기기 시각부터 Z 가 처음 보인 DB 복사 폴링의 시작 시각까지 `SYNC_PULL_LIMIT_MS`**) → 비행기 모드 → `am start` → 화면에 Z 가 있다 | 00 §8.1 주기 작업, Q65 (2) | 자동 | 정상 | 본체가 없으므로 가장 강한 「신호 없이」 증거이며 통과 기준이다. 1단계(JWT 3600)의 B16 은 만료되지 않은 토큰이라 갱신 경로를 보지 못한다. 만료 경로의 기기 확인은 B17 (가), 사람 창 전의 근거는 B12 (바)다. 시간 기준(`run -f`→`start`, `start`→Z 폴링)의 환경 탓 판정은 B15 비고와 같다(E11) |
| B17 | **[갱신 토큰 경합 · 세션 유지, JWT 300초]** 접근 토큰이 **만료된** 상태(같은 `shared_prefs/FlutterSharedPreferences.xml` 의 세션 `exp` 가 기기 시각보다 과거인 것을 값 출력 없이 비교, H9 P1)에서: (가) **프로세스가 죽은 채** 작업이 갱신(`session storage`) → 앱을 열면 로그인 화면이 **아니고** 받은편지함이며, 제목을 고치면 `저장` 을 누른 기기 시각부터 `STEP_LIMIT` 안에 사용자 토큰 REST 로 본 서버 제목이 새 값이다(REST 토큰은 확인 직전마다 새로 받는다, P7). (나) **프로세스가 살아 있는 채**(앱 뒤, `pidof` 같음) 작업이 돌고 **본체가 갱신**(`session main`) → **서버의 갱신 토큰 재사용 허용 시간(기본 10초)보다 길게 60초 이상 기다린 뒤** 앱을 앞으로 → 로그인 화면이 **아니고**, 제목을 고치면 위와 같이 서버 제목이 새 값이다. 두 경우 모두 이후 앞으로 올 때 당겨오기가 인증 오류 없이 돈다: **앱을 앞으로 가져오기 전에 REST 로 할 일 W 를 넣고, 앞으로 온 시각부터 `SYNC_PULL_LIMIT_MS` 안에 로컬 DB 복사본에 W 가 있다.** 작업 전후로 저장된 갱신 토큰의 sha256 만 비교해 바뀌지 않았으면 그 실행은 **무효**(값은 출력·저장하지 않음). 60초를 기다리지 않은 (나)는 무효 | 00 §6, Q70 | 자동 | 경계 | JWT 300초 창(H3). 무효는 다시 한다(접근 토큰이 다시 만료될 때까지의 기다림은 환경 준비). 갱신 토큰 회전·재사용 감지가 꺼져 있으면 (나)는 확인 불가(H3-2). **누가 갱신하는가**: (가) 백그라운드, (나) 본체(백그라운드는 갱신하지 않는다). 앞으로 온 시각부터 W 까지의 `SYNC_PULL_LIMIT_MS` 는 B15 비고와 같은 환경 탓 판정(E11)을 따른다 |
| B18 | **[만료 토큰의 끊긴 채 콜드 스타트, JWT 300초]** 로그인 → 비행기 모드 → 접근 토큰 만료까지 기다림(만료 시각은 세션 `exp`, 값 출력 없음) → 제목 수정 → `am force-stop` → `am start` → 끊긴 채로 받은편지함이 열리고(로그인 화면 아님) 고친 제목이 보인다 → 비행기 모드를 끄면 T0(**기기 네트워크가 실제로 연결된 시각** = 기기 안 연결 확인(`nc -z`)이 처음 성공한 때. 비행기 모드 해제 → T0 시간도 기록한다, E11)부터 `SYNC_PULL_LIMIT_MS` 안에 세션이 갱신되어 서버에 올라가고 여전히 받은편지함이다 | B-flutter §4.3, Q72 | 자동 | 경계 | **2단계의 맨 끝에 둔다**(`force-stop` 이 예약된 작업을 지우므로 B17 뒤, P6). 3B 가 위젯 테스트로만 둔 갈래를 기기에서 처음 본다. T0~판정 구간에 기기 네트워크 전환 기록이 있으면 시간 기준만 「확인 불가」(E11) |
| B19 | **logcat 청결**: logcat 은 **단계마다**(1단계 B13~B16, 2단계 B17·B18) 시작에 `-c` 뒤 끝까지 연속으로 받은 **파일 두 개**로 판정하고, 두 파일 모두에서 앱 패키지·`flutter` 태그·`AndroidRuntime` 의 `FATAL EXCEPTION`, `Unhandled Exception`, `SQLITE_BUSY`, `database is locked`, `SQLiteDatabaseLockedException`, `ANR in io.github.ppnavillera.halilapp`, `refresh_token_already_used`, `Invalid Refresh Token` 이 **0건**이다. 두 단계 사이(사람 작업 중)는 판정 구간이 아니다(B20 의 3B 회귀는 3B 스크립트가 따로 판정). 잡혀서 재시도·`error` 결과로 이어진 네트워크 오류(`ClientException`·`AuthRetryableFetchException`)는 세지 않는다 | 계약 | 자동+직접 | 예외 | 처음부터 백그라운드로 계속 받은 파일로 판정. 걸린 줄의 앞뒤를 읽어 판단 |
| **웹·회귀** | | | | | |
| B20 | **3B 안드로이드 회귀**: `SPRINT3B_ANDROID=1 bash harness/checks/sprint-3B-android.sh` 를 **따로**(웹 E2E 와 겹치지 않게, P6) 돌려 E0~E8·B12~B15 가 모두 PASS 이다(WAL 전환이 같은 DB 와 시간에 닿으므로. 로그인 직후 자동 첫 실행은 첫 지연으로 없다, 사람 결정 2026-12-06). 시간 한계(B12 3000·B13/B14 5000ms)는 3B 와 같다 | 3B B12~B15 | 자동 | 정상 | JWT 3600 인 1단계에서 돌린다. 환경 탓 한계 초과는 3B 3회차 규칙(load·logcat 확인)으로 H5 를 가리고, **시간 기준(B12 3000·B13/B14 5000ms)은 3B 스크립트의 T0 를 기기 네트워크가 실제로 연결된 시각(연결 확인 첫 성공)으로 보고 해제 → T0 시간도 기록한다. 측정 구간에 기기 네트워크 전환 기록이 있으면 그 회차의 시간 기준은 「확인 불가」(다시 잰다, 실패 횟수에 세지 않는다)**(E11, `criteria.md` §1). 한계값은 그대로이고, 반영 없음·순서 틀림·오류 표지 같은 동작 실패는 환경과 무관하게 앱 실패다 |
| B21 | **회귀**: `bash harness/checks/run-all.sh` 종료 코드 0(안드로이드 스크립트는 환경 변수가 없으면 `SKIP` 이고 **SKIP 은 통과 근거가 아니다**), 모든 브라우저 검사에서 **페이지 예외 0**, 대기 제한 유지. 아래 「회귀 확인」의 갱신 대상은 평가자가 갱신한다 | criteria.md §1 | 자동 | 정상 | 기준선 종료 코드: 위 머리말 |
| **기록·추적** | | | | | |
| B22 | 명세 추적: 아래 「명세 추적」 표의 모든 줄에 단위 테스트가 있고 새 테스트 이름에 §(임시면 질문 번호)가 있다 | CLAUDE.md §4 | 자동+직접 | 정상 | |
| B23 | 기록: 커밋 제목이 Conventional Commits(`타입(3C): …`, 숫자 없음), `progress.md` 에 G1·G2·G3a·G7·G8 결과, 사람 창(O2) 사용 기록(이 계약의 「창 사용 기록」 칸과 같은 내용), DB 경로와 저널 모드 `wal`, 갱신 토큰 경합 완화 방식, 새 정책 상수 둘, 임시 처리 목록, 사람이 할 일이 있다. Q65·Q69~Q72·Q76·Q77 이 `open-questions.md` 에 있고 구현 메모가 붙었다 | CLAUDE.md §5·§9 | 자동+직접 | 정상 | 「고치기 전 실패를 확인했다」 주장은 실제로 한 것만 |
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
| B12·B17 | Q70 | 00 §6 세션·갱신 토큰 | 완화 방식 전부(본체가 살아 있으면 본체만 갱신, 응답 대기는 `remoteRequestTimeoutMs`, 이름 `sync-main-session`), 재사용 허용 시간 10초 가정 |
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
| 00 §6 세션 | 본체 있음: 백그라운드 갱신 0·저장소 접근 0, 본체가 만료(남은 시간 < 여유 30초, 경계 30초 남음 → 갱신 0 / 29초 남음 → 갱신 1)일 때만 한 번 갱신. 본체 없음: 저장소 읽기·만료일 때만 정확히 한 번 갱신·저장소에 쓰기. 응답 없음: 갱신 0·`error`. 네트워크 오류로 세션을 지우지 않음. 등록은 `resumed` 마다 멱등·`detached` 에서 지움. 「본체 없음」의 SDK 연결: 실제 `GoTrueClient` + 가짜 HTTP·저장소로 만료 세션 갱신(요청 1·`signedOut` 0·삭제 0)·네트워크 오류(세션 그대로)·서버 거절(기록만)·만료 아님(요청 0) | `test/data/sync/session_link_test.dart`(순수 Dart, Chrome 에서도), `test/platform/background_sync/background_sync_test.dart`, `test/platform/background_sync/session_storage_sdk_test.dart`(VM 만, 예정 이름 — SDK 연결 파일의 위치에 따라 경로가 바뀌면 progress 에 적는다) | — (만료 여유는 SDK 값을 주입, 응답 대기는 기존 `remoteRequestTimeoutMs`) |

## 동기화 영향

- 이번 스프린트에서 쓰는 테이블/열(00 §2 와 같은가): **같다.** 로컬 DB 구조(테이블·열)는 바뀌지 않고 저널 모드만 `wal` 로 바뀐다. 서버 스키마는 바뀌지 않는다. 명세에 없는 필드·테이블을 더하지 않는다. 서버(`supabase/`)는 바꾸지 않는다 — 구현 중 필요해지면 멈추고 알린다(새 파일로만, `db-push-test.sh` 로만).
- 이번 스프린트에 시작하는 `harness/sync-contract.md` 시나리오: **없다**(O5). 이미 통과한 S1~S5·A1~A3·U1~U7 은 회귀(B20·B21).
- 명세에 없거나 모순인 것(`docs/open-questions.md`): **Q65**(주기 작업 간격·세션·DB 동시 접근, 3B 메모와 이번 구현 메모), **Q69**(보내기 없음), **Q70**(갱신 토큰 경합 — 이 계약의 방식), **Q71**(WAL·busy timeout·앞으로 올 때 다시 읽기), **Q72**(만료 토큰 갈래의 기기 확인), **Q76**(주기 작업 결과 반환·로그아웃 정리 범위), **Q77**(새로 적음: G8 이 실패할 때의 세션 공유 대안 — G8 이 실패할 때만 막힘). Q17(로그아웃 때 작업 취소)은 4단계 몫.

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
| `sprint-1T.sh` A29 | `lib/dev` 변경 0 | 안 걸린다(`lib/dev` 변경 0 — 그래서 본체 초기화를 바꾸지 않는 방식을 골랐다) | 그대로 |
| `sprint-1T.sh` A11·A24 | 정책 리터럴·`lib/data/sync` 시계 | 새 파일이 대상. 상수만 쓰면 안 걸린다 | 그대로 |
| `sprint-1T.mjs`·`sync-acceptance.mjs`·`sprint-3.mjs`·`sprint-3B.mjs` | 웹 E2E | 웹은 바뀌지 않는다(WAL 은 안드로이드 옵션만) | 그대로 |

- 이번 변경으로 특히 영향받을 수 있는 기존 기능: (1) 3B 의 안드로이드 B12~B15 — WAL 전환(B20). 로그인 직후 자동 첫 실행은 첫 지연으로 이제 없다. (2) 앞쪽 `SyncEngine` 경로 — 단계 4 가 엔진을 만지므로 스프린트 3·3B 의 모든 단위 테스트. (3) 앱 시작·`resumed` 처리 — 세션·`watch` 다시 읽기.

## 서버 변경 필요 여부

**필요 없다.** 주기 작업이 하는 일은 기존 REST 읽기와 인증 갱신뿐이다. 새 RPC·테이블·열·마이그레이션이 없다. JWT 만료 변경(H3)은 검사용 프로젝트의 **대시보드 설정**이며 마이그레이션이 아니다(`supabase/` 파일을 만들지 않는다). 구현 중 서버 변경이 꼭 필요해지면 멈추고 사람에게 알린다.

## 평가자 확인 절차 (스크립트 이름)

- `harness/checks/sprint-3C.sh`(정적·단위·범위): B1~B12·B20 의 집계·B22~B24. 허용 경로·패키지·락 파일 비교, 정책 상수 두 줄 검사, 계정 값·`app/build` 커밋 여부.
- `harness/checks/sprint-3C-android.sh`(에뮬레이터 `adb`, `SPRINT3C_ANDROID=1` 일 때만, 아니면 `SKIP` 한 줄 + exit 0): logcat 은 1단계·2단계 각각 시작에 `-c` 뒤 끝까지 받는다(B19). 맨 앞에서 3B 의 E0~E8 과 E9·E10, 값 없는 일반 디버그 apk 를 `adb install -r`, `pm clear`, `android-login.sh`(사람이 만든 스크립트, 값 출력 없음) → B14 → B13·B15·B16 → (H3-3 뒤) B17·B18 → B19. 서버는 사용자 토큰 REST 로 확인하고 검사 데이터는 끝에 R6 으로 지운다. 판정은 평가자의 `adb`·`run-as`(`-wal`·`-shm` 포함)·`logcat`(`-v epoch`, 백그라운드 연속 수집)·`cmd jobscheduler run -f`·`dumpsys jobscheduler`·`pidof`·`am kill`·`cmd connectivity airplane-mode` 다. 작업 번호는 실행마다 다시 읽는다.
- 3B 회귀(B20)는 기존 `sprint-3B-android.sh` 를 따로 돌린다.
- 직접: D1(코드 읽기), B19 걸린 줄의 앞뒤 판단. 화면 변경이 없어 웹 폭·스크린샷 기준은 없다.

## 평가자 수정 요청
- 1회차(2026-12-04): 차단 9건 + 권장 P1~P8. 내용은 맨 아래 「평가자 검토 › 1회차」.
- 2회차(2026-12-04, 마지막 회차): 1회차 차단 9건 해소 확인. **새 차단 1건(A-1·A-2, 같은 원인)** + 권장 R1~R6. 내용은 맨 아래 「평가자 검토 › 2회차」. A 는 문구 수정만으로 풀리며, 사람이 「2회차」의 고칠 문구를 계약에 넣는 것을 받아들이면 평가자 재검토 없이 승인으로 바꿔도 된다(판정은 사람).
- 3회차(2026-12-04, **사람이 허락한 협상 한도 예외**): 아래 「협상 기록」 3회차 칸. 평가자 검토 절(1회차·2회차)은 지우지 않았다. 사람이 고칠 문구 1~5 의 반영을 확인하면 승인으로 바꿀 수 있다고 2회차 검토가 적었다(판정은 사람·평가자).
- **승인 뒤 계약 문구 변경(generator 2026-12-06, 3C 검수 4회차, 사람 결정 2026-12-06)**: `criteria.md` §1 「안드로이드 시간 기준의 환경 탓 판정」(`d4f2ff4`)에 맞춰 H5 행, 「환경 확인과 중단 조건」의 E11 행, B15·B16·B17·B18·B20 비고를 고쳤다. 한계값(5000ms·`SYNC_PULL_LIMIT_MS` 등)과 동작 기준은 바꾸지 않았다. B13·B14 에는 복구 뒤 시간 기준이 없어(B14 의 15분은 첫 지연) 고치지 않았다.
- 3회차 검토(evaluator 2026-12-04, HEAD `95e6a7a`): **승인.** 고칠 문구 1~5 와 Q77 본문 반영을 위치마다 확인했다. 새 차단 없음. 비차단 정정 2건(N1 본체 갱신 시간 상한, N2 O6 행 문구)과 구현 때 볼 것 W1~W6 은 맨 아래 「평가자 검토 › 3회차」.

## 협상 기록 (최대 2회)
| 회차 | 요청 | 반영 |
|------|-----|-----|
| 1 | (generator 2026-12-04) 제안. 3B 계약 「3C 계약으로 넘길 것」과 `deec2de` 원문, 3B 구현 기록·평가(3회차 통과)를 이어받음. 설치 없이 pub 보관 파일·pub 캐시를 읽어 사실표를 만들었다(workmanager 0.10.10, `drift_flutter 0.3.1`, `supabase_flutter 2.18.3`). 열린 질문 O1~O5 | **수정 요청**(evaluator 1회차, 2026-12-04). 차단 9건 + 권장 P1~P8 (아래 「평가자 검토 › 1회차」) |
| 2 | (evaluator 1회차 차단 9건 + 권장 P1~P8) | **(generator 2026-12-04, 2회차 반영)** 차단 1: 단계 12 방식을 바꿨다(새 절 「세션 경합 완화 방식」, 단계 5·6·15a, B12·B13·B17, O6·Q77·G8). 평가자가 준 고칠 문구는 그대로 쓸 수 없었다: 본체의 `Supabase.initialize` 가 `lib/dev/supabase_probe_auth.dart` 에 있어 `autoRefreshToken: false` 로 바꾸면 lib/dev 변경 0 과 `sprint-1T.sh` A29 가 깨진다(사실표). 대신 평가자가 허용한 「다른 방식」: 본체가 살아 있으면 갱신을 본체 하나가 맡고(백그라운드는 `IsolateNameServer` 로 본체에 접근 토큰을 받아 쓰고 `Supabase.initialize`·저장소 읽기·갱신을 하지 않음), 본체가 없을 때만 백그라운드가 저장소에서 복원·1회 갱신. SDK 의 `resumed` 첫 갱신은 같은 본체 클라이언트의 일이고 저장소와 어긋난 낡은 메모리가 없어 앞지를 일이 없다(근거: `gotrue_client.dart` 의 `startAutoRefresh` 와 사실표). `shared_preferences` 를 쓰지 않고 Kotlin 채널도 쓰지 않는다(B1 에서 Kotlin·Java 변경 0). 그 방식이 별도 엔진 사이 이름 표 공유에 기대므로 게이트 G8 을 더하고, 실패하면 Q77 로 사람에게 묻는다(막힘 여부: G8 이 실패할 때만 단계 6 을 막음, 그 밖에는 안 막음). 차단 2: G1·B2 를 평가자 문구로. 차단 3: B1 에서 `app/tool/**`·`app/integration_test/**` 를 뺐다(Kotlin·Java 도 변경 0). 차단 4: B14 를 콜드 스타트 두 번으로. 차단 5: B15·B16 의 기다림(`STEP_LIMIT`)·상한·기준점·무효 규칙. 차단 6: B6 에 Chrome 테스트 파일 이름 4개(세션 쪽 파일은 `session_link_test.dart` 로 이름을 바꿨다). 차단 7: B19 를 단계별 두 파일로. 차단 8: B17 의 시간·W 확인, H3-2 에 회전·재사용 허용 시간 확인. 차단 9: 열린 질문 머리말. 권장 P1(H9 줄), P2(B16), P3(만료 여유 30초 = `expiryMargin`, B12 경계), P4(알려진 위험·단계 19 의 Q70·Q76 메모), P5(B4 에 `sync-periodic-pull` 웹 번들 0, 안드로이드 구현에서만 가져올 때 성립), P6(B18 맨 끝), P7(B17), P8(O7·H3 문장)을 모두 반영했다. 반영하지 않은 것 없음. 새 열린 질문 O7, 새 질문 Q77 → **수정 요청**(evaluator 2회차, 2026-12-04). 1회차 차단 9건 해소. 새 차단 A 1건(아래 「평가자 검토 › 2회차」). 한도 도달 — 사람 판단 |
| 3 | (evaluator 2회차 차단 A·고칠 문구 1~5 + 권장 R1~R6, 사람 결정 2026-12-04) | **(generator 2026-12-04, 3회차 반영 — 사람이 협상 한도 예외를 허락)** 고칠 문구 1: 사실표 64행 「계약에 미치는 영향」 칸(`Supabase.initialize` 의 `recoverSession`·만료 세션 로컬 로그아웃·`autoRefreshToken: true` 의 타이머, 줄 번호 포함). 2: 「세션 경합 완화 방식」 둘째 항목, 단계 12 (나), 단계 15 (나) — 저장소를 읽어 정확히 한 번 갱신, 네트워크 오류면 세션 유지, 지워지는 것은 서버 거절(P4)뿐, `autoRefreshToken: false` 자동 복원 조합 금지, 타이머를 남기지 않음, `detectSessionInUri` 끔. 3: B12 (바)(실제 `GoTrueClient` + 가짜 HTTP·저장소, VM 만), 「명세 추적」 00 §6 줄에 테스트 파일 `session_storage_sdk_test.dart`(예정), 단계 12 에 SDK 연결 파일을 플러그인 없이 분리. 4: B16 비고. 5: 「세션 경합 완화 방식」 끝 항목, 「만들지 않는 것」, Q77 본문(별도 `docs(spec)` 커밋). 권장 R1: 「세션 경합 완화 방식」 셋째 항목·단계 12 (나)·B12 (다)·알려진 위험 (1) — 찾은 포트가 지금 표의 포트와 같을 때만 이름을 지우고, 「다음 주기에 경합 가능」을 정확히 적었다(지우지 않는 쪽은 죽은 포트가 남으면 영영 갱신이 안 돼 택하지 않았다). R2: 단계 15 (가) 끝·B6·B11 비고(등록 규칙은 `android/` 밖 순수 파일). R3: B10 (라). R4: 사실표 새 행·「세션 경합 완화 방식」·단계 12 (가)·B12 (가) 경계를 「30초 남음 → 0, 29초 남음 → 1」로, 출처는 progress(단계 19). R5: 단계 12 (나)·G8(15a) 원시 값만. R6: 평가 시간표 아래 한 줄. 사람 결정: O2 연다(새 절 「생성자 기기 확인 창」과 「창 사용 기록」 칸, 승계 표 D3, B23), O3 5000ms(O3 행·정책 상수 주석에서 「사람 검토 요청」 삭제), O1·O4~O7 기본안(열린 질문 머리말·표 아래 한 줄). **반영하지 않은 것: 없음.** 단 R1 은 평가자가 준 두 길 중 「같은 포트일 때만 지움」을 골랐고, 남는 경합 가능성은 알려진 위험으로 적었다 → **승인**(evaluator 3회차, 2026-12-04, HEAD `95e6a7a`). 새 차단 없음. 비차단 N1·N2, 구현 때 볼 것 W1~W6(아래 「평가자 검토 › 3회차」) |

## 평가자 검토

### 1회차 (evaluator, 2026-12-04, HEAD `f7f4d40`) — 수정 요청

- **실제로 돈 모델: Opus 5.5 (`claude-opus-5-5`).** 계약 검토만 했다. `harness/checks/` 파일·앱 코드는 만들거나 고치지 않았고, 에뮬레이터·서버는 건드리지 않았다.
- 대조한 파일: `features.json` ITEM-109(refs `00 §8.1 당겨오는 때 주기 작업`, `B §1 workmanager`, steps 3개, sprint `3C`), `progress.md`(순서 표 5-2 `3C`), 3B 계약 「3C 계약으로 넘길 것」 1~12, 3B 평가 3회차, `criteria.md`, `sync-contract.md` §1.2·§2, `open-questions.md` Q65·Q69~Q72·Q76, 00 §8.1 표, B-flutter §1 표.
- steps 대응: ① 앱을 뒤로 → B15 (1)·B16 / ② 웹에서 추가 → B15 (3)·B16(사용자 토큰 REST, 3B 와 같은 해석) / ③ `adb` 강제 실행 뒤 로컬 DB 에 있음 → B15 (3)(앞으로 오기 **전** DB 복사본)·B16(앱 시작 **전**). steps 보다 강하게 본다 — 맞다. 무효 검사 B15 (2) 가 「실시간 신호 없이」를 가린다 — 맞다.
- 범위: 서버 변경 0, 화면(`lib/features`) 변경 0, 새 패키지는 문장상 `workmanager` 하나 — 맞다. **단 단계 12 가 제안한 방식은 패키지를 하나 더 요구한다(차단 1).**
- 정책 상수 두 개: `(새로 정함) 〔바뀔 수 있음〕`·§·질문 번호 주석으로 `policies.dart` 에 두는 것은 `remoteRequestTimeoutMs`·`localStoreCloseWaitMs` 선례와 같고 CLAUDE.md §2 에 맞다. 지금 `lib/` 에 `900000`·`5000`(policies 밖)·`minutes: 15` 은 0 이다. O3(5000ms)는 막지 않는 사람 검토로 두면 된다.
- Q76 처리(모든 결과에서 성공 반환, 세션 삭제 안 함, 로그아웃 취소는 Q17)는 임시 처리 표와 맞다. O1 기본안(통합 테스트 뺌)은 받아들인다 — 동시 접근은 B8(단위)·B15 프로세스 살아 있는 경로·B19 가 덮는다.

**확인한 사실 (이 검토에서 직접 읽음)**

| 사실 | 근거 | 영향 |
|---|---|---|
| `shared_preferences` 는 `app/pubspec.yaml` 직접 의존성이 **아니다**(전이: `shared_preferences 2.5.6`, `_android 2.5.4`). `// ignore: depend_on_referenced_packages` 는 `app/test` 에만 있고 `lib/` 에는 없다 | `app/pubspec.yaml`, `grep` | 차단 1 |
| `supabase_flutter 2.18.3` `SharedPreferencesLocalStorage` 는 옛 `SharedPreferences.getInstance()` 를 붙잡아 Dart 쪽 캐시를 쓴다 | `lib/src/local_storage.dart` 67~98 | 본체가 다른 엔진의 쓰기를 보려면 `reload()` 같은 수단이 필요 |
| SDK 는 `initialize` 때 자기 생명주기 관찰자를 먼저 붙이고(131행), `resumed` 에서 **`_autoRefreshToken` 이 참일 때만** `startAutoRefresh()`(174행)를 부른다. `gotrue 2.27.3` `startAutoRefresh` 는 `Future.delayed(Duration.zero)` 뒤 바로 한 번 갱신을 시도한다(1334~1344행) | `supabase_auth.dart`, `gotrue_client.dart` | 앱 관찰자가 비동기로 저장소를 다시 읽으면 SDK 의 첫 갱신보다 늦다 → B17 (나) 가 그 경합을 정확히 맞는다. 본체를 `autoRefreshToken: false` 로 두면 SDK 의 `resumed` 갱신이 꺼진다 |
| `workmanager 0.10.10` 의 플러그인 플랫폼에 `web: workmanager_web` 이 있고 의존성에 `workmanager_web ^0.2.0`·`workmanager_apple`·`workmanager_linux`·`workmanager_android`·`workmanager_platform_interface` 가 있다 | pub.dev API | B4 가 웹 번들의 `workmanager` 문자열 0 을 요구하지 않는 것은 타당. 잠금 파일에 새로 들어올 이름이 다섯 개 이상이다(차단 2) |
| BASE `21a9790` 잠금 파일: `drift 2.35.3`, `drift_flutter 0.3.1`, `sqlite3 3.8.0`, `sqlite3_flutter_libs 0.6.0+eol`, `supabase_flutter 2.18.3`, `gotrue 2.27.3`, `shared_preferences 2.5.6`, `shared_preferences_android 2.5.4`, `connectivity_plus 7.3.2`, 패키지 156개 | `git show 21a9790:app/pubspec.lock` | 차단 2 |
| `lib/data/sync/*.dart` 는 `package:drift` 를 가져오지 않는다(drift 는 `lib/data/local` 의 4개 파일) | `grep` | 차단 6 |
| `lib/data/sync` 에 `DateTime.now`·`Timer`·`Future.delayed`·`.timeout(` 호출 0(주석 1줄만) | `grep` | B5 는 지금 상태에서 성립 |

**차단 (고쳐야 승인)**

1. **단계 12·B12·B17 — 세션 다시 읽기 수단이 B2·B6 과 부딪치고, 제안한 순서는 기기에서 성립하지 않는다.**
   - (의존성) `SharedPreferences.reload()` 를 `lib/` 에서 부르려면 `package:shared_preferences` 를 가져와야 하는데, 직접 의존성이 아니라 `depend_on_referenced_packages` 로 `flutter analyze` 0(B6)이 깨지거나, 의존성에 더하면 B2(`workmanager` 뿐)가 깨지고 CLAUDE.md §8(그 밖의 패키지는 먼저 묻는다)에 걸린다. 계약이 경로를 하나로 정한다: (a) 사람이 `shared_preferences` 직접 의존을 허락(새 O6) → B2 허용 집합을 `{workmanager, shared_preferences}` 로, 버전은 BASE 잠금 값 `2.5.6` 그대로 / (b) 허락이 없으면 `package:shared_preferences` 를 `lib/` 에서 가져오지 않는 다른 수단(예: `app/android/**` 의 Kotlin 메서드 채널로 `FlutterSharedPreferences` 를 읽는 것)을 쓰고 그 파일을 B1·B4 에 적는다. `lib/` 에 `ignore` 를 두는 길은 선례가 없으므로 고르려면 사람 결정 O6 에 넣는다.
   - (순서) 단계 12 의 「`startAutoRefresh()` 보다 먼저」는 앱 관찰자를 더하는 것만으로는 안 된다(위 사실표). 고칠 문구(단계 12 끝에 더함): 「본체의 `Supabase.initialize` 는 `autoRefreshToken: false` 로 둔다(SDK 의 `resumed` 갱신이 꺼진다). 자동 갱신의 시작·멈춤(앱 시작·`resumed` 에서 시작, `paused`·`detached` 에서 멈춤)은 앱이 한 곳에서 하고, `resumed` 에서는 저장소 다시 읽기·메모리 맞추기가 끝난 **뒤에** `startAutoRefresh()` 를 부른다. 다른 방식을 쓰면 SDK 의 `resumed` 갱신이 맞추기보다 먼저 돌 수 없다는 근거를 progress 에 적는다.」
   - (B12 (나) 문구) 「…메모리를 저장소 값으로 맞춘 **뒤에** 자동 갱신을 시작한다. **SDK 쪽 `resumed` 경로가 맞추기 전에 갱신을 시도할 수 없음**을 단정한다(예: 본체 초기화 옵션이 `autoRefreshToken: false` 임을 검사하거나, 갱신 호출 기록에서 맞추기 완료 전 갱신 0).」 — 가짜끼리의 순서만 보면 B12 는 통과하고 B17 은 실패할 수 있다.
2. **B2·G1 — 잠금 파일 고정 범위가 좁다.** 사실표·단계 12·B17 이 `supabase_flutter 2.18.3`·`gotrue 2.27.3`·`shared_preferences*` 의 동작에 기댄다. 고칠 문구(G1·B2): 「BASE(`21a9790`) `pubspec.lock` 에 있던 **모든** 패키지의 버전이 그대로다(하나라도 바뀌면 멈추고 알린다). 새로 들어온 이름은 `workmanager` 와 그 플랫폼 패키지(`workmanager_*`)뿐이고 이름·버전을 progress 에 적는다.」 (차단 1 에서 (a) 면 `shared_preferences` 는 이미 잠금에 있으므로 버전 그대로가 조건이다.)
3. **B1 — 허용 경로가 계약보다 넓다.** O1 기본안이면 통합 테스트를 만들지 않고, drift·sqlite3 버전이 그대로면 `app/tool/build_web_db_assets.sh` 도 다시 돌릴 일이 없다. 고칠 문구: 허용 목록에서 `app/tool/**`·`app/integration_test/**` 를 빼고 금지 목록에 넣는다(「변경 0. 사람이 O1 (가)를 고르면 그때 `app/integration_test/` 를 다시 연다」).
4. **B14 — 「앱을 두 번 껐다 켜도」가 등록 코드를 다시 돌리지 않는다.** 홈으로 보냈다 다시 여는 것은 `resumed` 일 뿐이고 단계 15 (가) 의 등록(세션 시작 때 한 번)은 다시 불리지 않으므로 「유지」 정책·중복 등록을 보지 못한다. 고칠 문구: 「홈 → `am kill`(`pidof` 가 빈 것 확인, `force-stop` 아님) → `am start` 콜드 스타트 → 받은편지함 확인 → `dumpsys jobscheduler` 작업 **1개**. 이것을 두 번 한다. 매번 작업 번호를 기록한다(같으면 유지 정책의 기록, 판정은 개수).」
5. **B15·B16 — 기다림과 시간 제한의 기준점이 정해지지 않았다.**
   - B15 (1) 「구독이 내려갈 시간을 두고」의 값이 없다. 값이 없으면 (2) 무효 검사가 구독이 아직 살아 있을 때 FAIL 을 낼 수 있다. 고칠 문구: 「앞 창이 런처인 것을 확인한 시각부터 `STEP_LIMIT`(20000ms)을 기다린 뒤 X 를 넣는다(00 §8.1 「앱이 앞에 있는 동안만」 — 그 뒤에도 X 가 들어오면 FAIL).」
   - 강제 실행 뒤 `start` 가 안 나올 때의 상한이 없다. 고칠 문구(B15 (3)·B16): 「`cmd jobscheduler run -f` 부터 `start` 표지까지 `STEP_LIMIT` 안. 안 나오면 FAIL. 단 같은 구간 logcat 에 WorkManager 의 일정보다 이른 실행(before schedule) 건너뜀 줄이 있으면 그 실행은 **무효**(평가자 간격 실수, 직전 실행에서 15분 이상 띄워 다시 한다).」
   - 「표지부터 DB 에 Y 가 보이기까지」의 시작점이 없다(`end pulled` 부터라면 늘 0 이다). 고칠 문구: 「`start` 표지의 기기 시각부터 Y 가 처음 보인 DB 복사 폴링의 시작 시각까지 `SYNC_PULL_LIMIT_MS`.」 B16 도 같은 두 상한을 적는다(프로세스를 새로 띄우는 시간은 `run -f`→`start` 의 `STEP_LIMIT` 에 든다). 다른 값을 원하면 근거와 함께 명시한다.
6. **B6 — Chrome 에서 돌릴 새 테스트가 이름으로 정해지지 않았다.** 「새 순수 Dart 테스트(`background_pull` 등)」로는 스크립트로 판정할 수 없다. 고칠 문구: 「`flutter test --platform chrome test/core test/data/sync/background_pull_test.dart test/data/sync/pull_only_test.dart test/platform/background_sync/background_sync_test.dart` 가 통과한다(drift·`dart:io`·플러그인을 가져오지 않는 파일. 다른 파일을 더하면 progress 에 목록을 적는다).」 drift 를 가져오는 `wal_concurrency_test.dart` 는 VM 만이다(이미 B8 비고).
7. **B19 — 「B13~B18 전 구간을 처음부터 계속 받은 logcat 한 파일」은 이 계약의 절차와 맞지 않는다.** 평가자는 H3-2 에서 멈추고(사람 작업), 2단계는 새 호출로 시작하므로 수집 프로세스가 끊긴다. 고칠 문구: 「logcat 은 **단계마다**(1단계 B13~B16·B20 제외, 2단계 B17·B18) 시작에 `-c` 뒤 끝까지 연속으로 받은 파일 두 개로 판정하고, 두 파일 모두 금지 패턴 0 이다. 두 단계 사이(사람 작업 중)는 판정 구간이 아니다.」
8. **B17 — 확인 수단이 빠진 문장이 둘 있고, 판별력을 서버 설정에 기댄다.**
   - 「제목을 고치면 서버에 올라간다」에 시간이 없다 → 「`저장` 을 누른 기기 시각부터 `STEP_LIMIT` 안에 사용자 토큰 REST 로 본 서버 제목이 새 값이다」.
   - 「이후 앞으로 올 때 당겨오기가 인증 오류 없이 돈다」를 볼 방법이 없다 → 「앱을 앞으로 가져오기 **전에** REST 로 할 일 W 를 넣고, 앞으로 온 시각부터 `SYNC_PULL_LIMIT_MS` 안에 로컬 DB 복사본에 W 가 있다」.
   - (나) 의 판별력은 검사용 프로젝트가 쓰인 갱신 토큰을 재사용 허용 시간 뒤 거절하는 설정(갱신 토큰 회전·재사용 감지, 재사용 허용 시간 10초)에 달렸다. 고칠 문구(H3-2 에 더함): 「사람은 JWT 를 바꿀 때 같은 화면에서 갱신 토큰 회전(재사용 감지)이 켜져 있는지와 재사용 허용 시간 값을 확인해 알린다. 꺼져 있으면 B17 (나) 는 확인 불가(통과 아님)다.」
9. **머리말의 모순.** 「막히는 것은 O1 뿐이며」와 「계약은 기본안으로 진행하고 막지 않는다」가 부딪친다. 고칠 문구: 「막히는 열린 질문은 없다. 각 질문은 기본안으로 진행한다(O1 기본안은 「뺀다」). 단 차단 1 의 O6 은 구현 단계 5 전에 답이 필요하다(답이 없으면 (b) 경로).」

**권장 (승인 조건 아님)**

- P1 `shared_prefs/FlutterSharedPreferences.xml` 에는 접근·갱신 토큰과 이메일이 함께 있다. 평가자·구현자 모두 이 파일은 파이프로만 읽고(해시·`exp` 비교만), artifacts 에 복사·저장하지 않는다 — H9 줄에 한 줄 더한다.
- P2 `am kill` 이 프로세스를 지우지 못하면 3B 원문의 대안 `run-as <패키지> kill <pid>` 를 쓴다(B16, 차단 4).
- P3 B12 (가) 「만료」의 정의를 정한다(`exp <= 지금` 또는 SDK 의 만료 여유 값 포함). 단위 테스트 경계값으로 쓴다.
- P4 백그라운드에서 서버가 갱신 토큰을 거절하면 SDK 가 로그아웃하며 저장된 세션을 지운다. 그때 본체는 「저장소에 세션 없음 → 건드리지 않음」으로 남는다. Q70·Q76 구현 메모에 이 갈래를 적는다.
- P5 B4: 3B 원문(넘길 것 4번)은 웹 산출물에 `workmanager`·`sync-periodic-pull` 문자열 0 이었다. `workmanager_web` 이 실제로 있어 앞쪽은 빼는 것이 맞지만, `sync-periodic-pull`(고유 이름·표지)은 안드로이드 진입점에서만 닿으므로 릴리스 웹 빌드(`main.dart.js`)에 0 으로 남길 수 있다. 되살리기를 권한다.
- P6 2단계 순서: `am force-stop` 은 예약된 작업을 지우므로 B18 은 B17 (나) 뒤 맨 끝에 둔다(시간표 (B) 의 「앞의 대기와 겹쳐 쓴다」를 B18 에는 쓰지 않는다).
- P7 2단계의 REST 확인은 접근 토큰이 300초라 확인 직전마다 새로 받는다.
- P8 1단계에서 앱 탓 FAIL 이 나온 회차에 2단계(사람의 JWT 300초 창)를 돌릴지 정한다. 기본안 제안: B13(작업이 표지 쌍으로 끝남)이 PASS 면 2단계도 돈다(B17·B18 정보를 같은 회차에 얻어 회차를 줄인다), B13 이 FAIL 이면 2단계를 건너뛰고 사람 창을 쓰지 않는다.

**사람이 정할 것 (계약은 기본안으로 진행)**

| # | 내용 | 기본안 |
|---|---|---|
| O1 | 백그라운드 `integration_test`(계정 값 apk) | 뺀다 |
| O2 | 생성자의 만료 토큰 기기 확인용 JWT 300초 창 | 정하지 않음. **평가자 권장: 한 번 열어 준다** — 아니면 B17·B18 이 검수에서 처음 돌고, 실패 회차마다 사람의 창이 또 든다 |
| O3 | `sqliteBusyTimeoutMs` 5000ms | 5000 |
| O4 | G2 가 (B)일 때 15분 띄우기(1단계 약 70분) 또는 H8 디버그 전용 시작 수단 | 15분 띄우기 |
| O5 | `sync-contract.md` §1.2 에 ITEM-109 줄 | 더하지 않음 |
| O6 (새로) | `lib/` 에서 `shared_preferences` 를 쓸지: 직접 의존 허락 / `ignore` / 쓰지 않음(Kotlin 채널 등) | 쓰지 않음(차단 1 (b)) |
| H3 | 검수 회차마다 JWT 300초 창: (A) 약 25분 / (B) 약 50분 사람이 대기, 끝나면 3600 으로 되돌림. 같은 화면에서 갱신 토큰 회전·재사용 허용 시간 확인(차단 8) | 계약대로 |
| P8 | 1단계에 앱 탓 FAIL 이 있을 때 2단계를 돌릴지 | B13 PASS 면 돈다 |

### 2회차 (evaluator, 2026-12-04, HEAD `b0d31f5`) — 수정 요청 (협상 한도 도달, 사람 판단)

- **실제로 돈 모델: Opus 5.5 (`claude-opus-5-5`).** 계약 검토만 했다. `harness/checks/`·앱 코드·`docs/` 는 고치지 않았고 에뮬레이터·서버는 건드리지 않았다. 바꾼 것: 이 파일의 상태 줄·「평가자 수정 요청」·협상 기록 2행 끝·이 절.
- 대조한 파일: 이 계약 전체, `docs/open-questions.md` Q70~Q72·Q76·Q77, `harness/progress.md`(순서 표 5-2), `app/lib/dev/supabase_probe_auth.dart` 18~29행, `app/lib/main.dart` 27~38행, `app/lib/app/production_services.dart` 19~49행, `harness/checks/sprint-1T.sh` 116~122행(A29), pub 캐시 `gotrue-2.27.3`(`gotrue_client.dart`·`constants.dart`·`types/session.dart`·`gotrue.dart`), `supabase_flutter-2.18.3`(`supabase.dart`·`supabase_auth.dart`).

**1회차 차단 9건 — 위치를 열어 확인**

| 차단 | 확인한 위치 | 결과 |
|---|---|---|
| 1 세션 다시 읽기 수단 | 「세션 경합 완화 방식」, 단계 12·15·15a, B12·B13·B17, O6, Q77 | 방식을 바꿔 의존성 충돌(B2·B6·§8)은 없어졌다. 순서 문제(SDK `resumed` 첫 갱신)는 「본체가 살아 있으면 본체만 갱신」으로 없어졌다. **단 「본체 없음」 경로에 새 결함 → 차단 A** |
| 2 잠금 파일 | 단계 2 의 3번(G1), B2 | 해소 (BASE 모든 패키지 버전 그대로, 새 이름 `workmanager`·`workmanager_*` 뿐) |
| 3 허용 경로 | B1 | 해소 (`app/tool/**`·`app/integration_test/**`·Kotlin·Java 변경 0) |
| 4 콜드 스타트 등록 | B14 | 해소 (`am kill`→`am start` 두 번, 작업 1개) |
| 5 기다림·상한·기준점 | B15 (1)(3), B16 | 해소 (`STEP_LIMIT` 대기, `run -f`→`start` `STEP_LIMIT`, before schedule 무효, `start`→DB `SYNC_PULL_LIMIT_MS`) |
| 6 Chrome 테스트 이름 | B6, 단계 7 의 18번 | 해소 (파일 4개 이름) |
| 7 logcat 두 파일 | B19 | 해소 |
| 8 B17 시간·W·서버 설정 | B17, H3-2 | 해소 |
| 9 머리말 모순 | 「열린 질문」 머리말 | 해소 |

권장 P1~P8 반영도 위치를 확인했다(H9 줄, B16, B12 경계, 알려진 위험 (3), B4, B18 비고·시간표, B17 비고, O7·H3 문장).

**대체 방식(본체가 `IsolateNameServer` 포트 `sync-main-session` 으로 접근 토큰을 건네 줌)의 타당성 — 소스로 확인**

| 생성자 근거 | 확인 | 판단 |
|---|---|---|
| 본체 `Supabase.initialize` 가 `lib/dev` 에 있고 `autoRefreshToken` 기본(켜짐) | `supabase_probe_auth.dart` 20~26행(옵션은 `debug`·`detectSessionInUriPredicate` 뿐), `main.dart` 30행 | 맞다 |
| `lib/dev` 를 바꾸면 A29 FAIL | `sprint-1T.sh` 117~122행(`git diff BASE..HEAD -- app/lib/dev` 가 0 이어야 PASS) | 맞다 |
| `startAutoRefresh` 첫 갱신은 `stopAutoRefresh` 로 못 막음 | `gotrue_client.dart` 1334~1350행(`Future.delayed(Duration.zero)` 뒤 `_autoRefreshTokenTick()`, `stop` 은 주기 타이머만 취소) | 맞다 |
| **평가자 1회차 고칠 문구(본체 `autoRefreshToken: false`)는 쓸 수 없었다** | 아래 A 의 근거와 같다: 본체를 `false` 로 두면 **만료 토큰 콜드 스타트에서 SDK 가 세션을 지운다**(B18·Q72 깨짐). 1회차 고칠 문구는 틀렸다 | 생성자가 쓰지 않은 것이 맞다 |
| CLAUDE.md §8 | `dart:ui`·`dart:isolate` 는 SDK. 새 패키지 0. 본체 쪽 REST 클라이언트를 접근 토큰 콜백만으로 만드는 선례가 이미 있다(`production_services.dart` 33~39행) | 어긋나지 않음 |
| H2(당겨오기만)·3B 한계 | 본체가 하는 일은 인증 갱신 한 번이고 대기열 보내기가 아니다. 3B 한계 2개는 「알려진 위험」에 그대로 | 어긋나지 않음 |
| 별도 엔진 이름 표 공유(G8) | 기기 확인 전이므로 게이트로 둔 것이 맞다. G8 은 단계 6 첫 확인이고 순수 부분은 인터페이스라 실패 때 버려지는 것은 안드로이드 구현뿐 | 경로 타당. 단 Q77 의 대안 둘은 A-2 때문에 지금 문구로는 성립하지 않는다 |

**차단 (고쳐야 승인)**

**A. 「본체 없음」 경로의 처방이 SDK 동작과 정면으로 어긋난다 — 만료된 저장 세션이 지워진다.**

- 근거(줄 번호):
  - `supabase_flutter-2.18.3/lib/src/supabase.dart` 161~169: `accessToken` 옵션 없이 `initialize` 하면 끝에서 `supabaseAuth.recoverSession()` 을 **기다리지 않고** 부른다.
  - `supabase_auth.dart` 106~116: 저장된 세션을 `setInitialSession` 으로 넣는다 → `gotrue_client.dart` 1256: 만료된 세션이 그대로 `_currentSession` 이 된다(그래서 1294~1300 의 「이미 갱신됨」 건너뛰기가 걸리지 않는다).
  - `gotrue_client.dart` 1279~1311: 세션이 만료(`isExpired`, 여유 30초)이고 **`!_autoRefreshToken` 이면 `_signOut(scope: local, reason: sessionExpired)`** 후 예외.
  - `gotrue_client.dart` 1088~1096: `_signOut` 은 `_removeSession()` 과 `signedOut` 알림 → `supabase_auth.dart` 195~196: **`removePersistedSession()`(저장소 세션 삭제)**.
  - 반대로 `autoRefreshToken: true` 면 `gotrue_client.dart` 176~177 생성자가 곧바로 `startAutoRefresh()`(주기 타이머 + 첫 틱)를 건다.
- 결과: 계약의 「본체 없음」 처방(방식 둘째 항목, 사실표 64행, 단계 15 (나)「`autoRefreshToken: false`·`detectSessionInUri: false` 로 초기화해 저장된 세션을 복원」)대로 구현하면, 프로세스가 죽은 채 접근 토큰이 만료된 상태(JWT 3600 에서도 앱을 1시간 넘게 안 열면 늘 그렇다)에서 주기 작업이 돌 때 **앱 쪽 「한 번 갱신」 코드가 끼어들기 전에 SDK 가 저장소 세션을 지운다** → 다음 시작은 로그인 화면. B17 (가) 는 구조적으로 FAIL 이고, Q76(작업이 세션을 지우지 않음)·B12 (나)(만료면 한 번 갱신)·Q72 와 모순이다. B12 는 가짜로 돌아 통과하고, G7·B16 은 JWT 3600·갓 받은 토큰이라 잡지 못하며, O2 기본안은 창을 열지 않는다 → **사람의 300초 창 안에서 처음 드러난다**(1회차에 지적한 「B12 통과·B17 실패」 함정과 같은 모양).
- 같은 원인의 **A-2**: 계약 「세션 경합 완화 방식」 끝 항목·「만들지 않는 것」과 Q77 본문의 대안 (가)·(나)는 둘 다 「본체 `Supabase.initialize` 에 `autoRefreshToken: false` 한 줄」에 기댄다. 그러면 본체 콜드 스타트(저장 세션 만료) 때 위와 같은 경로로 세션이 지워져 B18·Q72(만료 토큰·끊긴 채 콜드 스타트 → 받은편지함)가 깨진다. G8 실패 때 사람에게 보여 줄 대안이 지금 문구로는 성립하지 않는다.

**고칠 문구 (결과 기준. 방식은 구현자가 정한다)**

1. 사실표 64행 「계약에 미치는 영향」 칸을 바꾼다: 「본체는 저장소를 다시 읽지 않는다(「세션 경합 완화 방식」). **`Supabase.initialize` 는 `accessToken` 옵션이 없으면 끝에서 저장 세션을 복원(`recoverSession`)하고, 그 세션이 만료(여유 30초)인데 `autoRefreshToken` 이 `false` 면 로컬 로그아웃으로 저장소 세션을 지운다**(`supabase.dart` 161~169, `gotrue_client.dart` 1279~1311·1088~1096, `supabase_auth.dart` 195~196). `true` 면 생성자가 자동 갱신 타이머를 건다(`gotrue_client.dart` 176~177).」
2. 「세션 경합 완화 방식」 둘째 항목(본체가 없을 때)과 단계 15 (나)의 「`autoRefreshToken: false`, `detectSessionInUri: false` 로 초기화해 저장된 세션을 복원」을 다음으로 바꾼다: 「백그라운드가 저장소의 세션을 읽어, 접근 토큰이 만료(여유 포함)면 **갱신을 정확히 한 번** 시도하고 성공하면 같은 저장소에 쓴다. 갱신이 네트워크 오류로 실패하면 **저장소 세션을 남긴 채** 결과 `error`. **저장소 세션이 지워지는 것은 서버가 갱신 토큰을 거절한 경우(P4)뿐이다.** `autoRefreshToken: false` 인 클라이언트로 `Supabase.initialize` 의 자동 복원을 타는 조합은 만료 세션을 지우므로 쓰지 않는다. 자동 갱신 타이머를 남기지 않는다(쓴다면 작업 끝에 멈추고 그 근거를 progress 에 적는다). `detectSessionInUri` 는 끈다.」
3. B12 에 (바)를 더한다: 「(바) **「본체 없음」 경로의 SDK 연결 부분**(순수 부분에 주입되는 저장소 읽기·갱신·쓰기 구현)은 **실제 `GoTrueClient`(또는 실제 `Supabase.initialize`)에 가짜 HTTP 클라이언트·가짜 저장소**를 붙인 VM 단위 테스트를 둔다: 만료 세션 → 갱신 요청 1·저장소에 새 세션·`signedOut` 0·저장소 삭제 0 / 갱신 네트워크 오류 → 저장소 세션 그대로·`signedOut` 0 / 서버 거절(400 `refresh_token_not_found` 등) → 기록만(P4) / 만료 아님 → 갱신 요청 0.」 확인 방식은 단위(VM, Chrome 목록에 넣지 않는다). 「명세 추적」 00 §6 줄의 테스트 파일 칸에 그 파일(예정 이름)을 더한다.
4. B16 비고에 한 줄: 「1단계(JWT 3600)의 B16 은 만료되지 않은 토큰이라 갱신 경로를 보지 못한다. 만료 경로의 기기 확인은 B17 (가), 사람 창 전의 근거는 B12 (바)다.」
5. (A-2) 「세션 경합 완화 방식」 끝 항목과 「만들지 않는 것」의 대안 문구에서 「`lib/dev` 한 줄 변경(`autoRefreshToken: false`)」을 「본체 초기화를 바꾸는 대안(`lib/dev` 변경, A29 갱신)은 **만료 저장 세션 콜드 스타트에서 SDK 가 세션을 지우지 않게 하는 처리가 함께 있어야** 한다(B18·Q72)」로 바꾸고, Q77 본문도 같은 내용으로 고친다(`docs(spec)` 커밋, 생성자).

**사람이 결정하면 승인할 수 있는가: 예.** A 는 방식이 아니라 계약 문구(처방 한 줄과 사실 한 줄)가 SDK 소스와 어긋난 것이고 위 고칠 문구 1~5 로 풀린다. 범위·패키지·기준 수는 바뀌지 않는다(B12 에 단위 줄 하나). 협상 한도가 찼으므로, 사람이 고칠 문구 1~5 를 생성자가 넣는 것을 받아들이면 그 반영을 확인하는 것으로 승인해도 된다. 그 밖의 1회차 차단은 모두 해소됐다.

**권장 (승인 조건 아님)**

- R1 「응답 없음」에서 이름을 지우는 것(B12 (다) 「이름 지우기 호출 1」)은 본체가 살아 있는데 느린 경우(본체 갱신 한 번이 `remoteRequestTimeoutMs` 를 넘김) 이름이 사라진 채 남고(본체는 `resumed` 에서만 다시 등록), **다음 주기가 「본체 없음」으로 가서 저장소의 갱신 토큰을 쓴다** — 정확히 Q70 경합이다. 지우지 않거나(본체를 다시 열 때까지 `error` 가 이어짐), 찾은 포트가 지금 표의 포트와 같을 때만 지우고 「알려진 위험 (1)」을 「다음 주기에 경합 가능」으로 정확히 고친다.
- R2 B6 의 Chrome 목록에 든 `test/platform/background_sync/background_sync_test.dart` 가 `android/`(`dart:isolate`·`workmanager`)를 전이로 가져오면 Chrome 에서 컴파일이 실패한다. 등록 규칙(B11)은 순수 파일에 두고 그 테스트는 순수 파일만 가져온다고 적는다.
- R3 B10 (라)의 「표지가 정확히 `start`/`end <결과>`」와 새 `session main|storage` 표지가 부딪칠 수 있다. 「B10 은 `runPeriodicPull` 이 직접 남기는 줄만 본다. `session …` 은 주입된 세션 얻기 쪽이 남긴다」를 더한다.
- R4 B12 경계: SDK `Session.isExpired` 는 `now + 30초` 가 `exp` 보다 **뒤일 때**(남은 시간 < 30초)만 만료다(`types/session.dart` 90~96). 계약의 「30초 남음 → 갱신 1」(≤)은 정확히 30초에서 SDK 와 다르다. 「SDK 를 따른다」는 말을 빼거나 경계를 「29초 남음 → 갱신 1, 30초 남음 → 갱신 0」으로 맞춘다. 어느 쪽이든 판정 가능하므로 차단은 아니다. `Constants` 는 `gotrue.dart` 4~5행에서 `hide` 되어 가져올 수 없으므로 주입 값의 출처를 progress 에 적는다.
- R5 G8 골격의 요청·응답은 **원시 값만**(String·int·`Map<String,String>`·`SendPort`) 보낸다. 별도 엔진의 isolate 는 다른 isolate 그룹이라 클래스 객체를 보내면 실패한다. G8 에서 이 형식으로 확인한다.
- R6 시간표 2단계: H3-3 의 `pm clear`·재로그인으로 작업이 다시 등록되고 자동 첫 실행이 한 칸을 쓴다. (B) 에서 2단계 첫 강제 실행은 그 실행 시각 +15분 뒤다. 「(B) 약 50분」 안에 들어가지만 평가자 계획에 적는다.

**기준·게이트 수와 모순**

- 새 게이트 G8·질문 O7·표지 4가지는 각각 logcat 표지(`session main`·`session storage`)와 B13 PASS 여부로 판정할 수 있다. O7(B13 PASS 면 2단계)과 B13(두 경로 모두)·B15(`session main`)·B16(`session storage`)은 서로 맞다. R3 외의 모순은 찾지 못했다.
- 기준 수(B1~B24·D1, 게이트 G1·G2·G3a·G7·G8, E9·E10)는 많지만 정적·단위는 `sprint-3C.sh` 한 번, 기기는 `sprint-3C-android.sh` 1단계·2단계로 묶여 평가가 불가능하지 않다. 평가 시간은 (A) 약 1시간, (B) 약 2시간 + 사람 창이다.

**사람이 정할 것 (막힘 여부 확인)**

| # | 막히는가 | 평가자 의견 |
|---|---|---|
| A (이 검토의 차단) | **승인을 막는다** | 고칠 문구 1~5 를 받아들일지. 받아들이면 승인 가능 |
| O1 | 안 막힘 | 기본안(뺀다) 동의 |
| O2 | 안 막힘 | **A 때문에 「한 번 열어 준다」 권장이 더 강해졌다.** B12 (바)가 있어도 기기에서 만료 경로를 처음 보는 것이 검수 2단계가 되지 않게 한다 |
| O3 | 안 막힘 | 5000ms 사람 검토 |
| O4 | 안 막힘(G2 결과 뒤 기본안 (가)) | 동의 |
| O5 | 안 막힘 | 사람 파일 |
| O6 | 안 막힘(기본안 「쓰지 않는다」) | 동의 |
| O7 | 안 막힘 | 동의 |
| Q77 | G8 실패 때만 단계 6 을 막는다 — 서술 정확 | 대안 문구는 A-2 대로 고쳐야 사람에게 보여 줄 수 있다 |
| H3 | 안 막힘(검수 때 사람 창) | (A) 약 25분 / (B) 약 50분 |

### 3회차 (evaluator, 2026-12-04, HEAD `95e6a7a`) — 승인 (사람이 허락한 협상 한도 예외)

- **실제로 돈 모델: Opus 5.5 (`claude-opus-5-5`).** 계약 검토만 했다. 앱 코드·`harness/checks/`·`docs/` 는 고치지 않았고 에뮬레이터·서버는 건드리지 않았다. 바꾼 것: 이 파일의 상태 줄·「평가자 수정 요청」 3회차 줄·협상 기록 3행 끝·이 절.
- 대조한 것: 생성자 커밋 `ff88b2a`(이 계약)·`95e6a7a`(`docs/open-questions.md` Q77), 이 계약 전체, pub 캐시 `gotrue-2.27.3/lib/src/gotrue_client.dart`(`getSession` 206~234, `_doRefresh` 1590~1648), `supabase_flutter-2.18.3/lib/{supabase_flutter.dart,src/local_storage.dart}`, `supabase-2.16.5/lib/supabase.dart`(7행 `export 'package:gotrue/gotrue.dart'`), `app/pubspec.yaml`, `app/analysis_options.yaml`, `app/test/support/fake_http.dart`·`app/test/data/remote/remote_reset_test.dart`(3~9행), `app/lib/dev/supabase_probe_auth.dart` 18~29, `app/lib/data/sync/{guarded_remote,sync_engine}.dart`.

**고칠 문구 1~5 — 위치를 열어 확인**

| # | 확인한 위치 | 결과 |
|---|---|---|
| 1 | 사실표 `supabase_flutter 2.18.3` 행(67행) 「계약에 미치는 영향」 칸 | 반영. `recoverSession`·만료(여유 30초)·`autoRefreshToken: false` 면 로컬 로그아웃으로 저장소 삭제·`true` 면 생성자 타이머, 줄 번호 모두 있다 |
| 2 | 「세션 경합 완화 방식」 둘째 항목(83행), 단계 12 (나)(122행), 단계 15 (나)(127행) | 반영. 세 곳 모두 결과 조건(만료면 **정확히 한 번** 갱신·성공하면 같은 저장소에 쓰기 / 네트워크 오류면 저장소 세션 유지·`error` / 지워지는 것은 서버 거절(P4)뿐 / `false`+자동 복원 금지 / 타이머 남기지 않음 / `detectSessionInUri` 끔)으로 쓰였다. 옛 처방(「`autoRefreshToken: false`·`detectSessionInUri: false` 로 초기화해 저장된 세션을 복원」)은 협상 기록·평가자 검토(이력)에만 남았다. G7(123행)도 「저장소 세션 읽기·만료일 때 1회 갱신」으로 맞다 |
| 3 | B12 (바)(244행), 「명세 추적」 00 §6 줄(286행), 단계 12 끝 | 반영. 실제 `GoTrueClient`(또는 `Supabase.initialize`) + 가짜 HTTP·저장소, 네 갈래(만료 → 요청 1·새 세션 저장·`signedOut` 0·삭제 0 / 네트워크 오류 → 그대로·`signedOut` 0 / 서버 거절 → 기록만 / 만료 아님(30초 남음) → 요청 0). 비고에 「(바)는 VM 만(Chrome 목록에 넣지 않는다)」, 명세 추적에 `session_storage_sdk_test.dart`(VM 만, 예정 이름) |
| 3 (모순 검사) | B6·단계 18 의 Chrome 목록, B4, 단계 12 의 「`workmanager`·`dart:isolate` 를 가져오지 않는 별도 파일」 | **모순 없음.** Chrome 목록 4개에 `session_storage_sdk_test.dart` 가 없다. SDK 연결 파일은 `supabase_flutter` 만 있으면 된다 — `GoTrueClient` 는 `supabase` 가 `gotrue` 를 다시 내보내므로 닿고, 저장소는 `supabase_flutter` 가 내보내는 `SharedPreferencesLocalStorage`(`local_storage.dart` 67~110)로 읽고 쓸 수 있어 `package:shared_preferences` 를 가져오지 않는다(B2·O6 과 맞다). 테스트의 가짜 HTTP 는 `package:http` 가 직접 의존이 아니지만 기존 테스트 두 곳이 `// ignore: depend_on_referenced_packages` 로 이미 쓰고 있고 `test/support/fake_http.dart` 가 있어 새 dev 의존(B2)·잠금 변경(G1) 없이 analyze 0(B6)으로 만들 수 있다. SDK 동작도 네 갈래와 맞다: `_doRefresh` 는 `AuthRetryableFetchException` 이면 세션을 지우지 않고 다시 던지고(1634~1640), 그 밖의 `AuthException` 이면 `_removeSession` + `signedOut`(1627~1633) |
| 4 | B16 비고(249행) | 반영(문구 그대로) |
| 5 | 「세션 경합 완화 방식」 끝 항목(87행), 「만들지 않는 것」(142행), `docs/open-questions.md` Q77(`95e6a7a`) | 반영. 셋 모두 「본체 초기화를 바꾸는 대안은 만료 저장 세션 콜드 스타트에서 SDK 가 세션을 지우지 않게 하는 처리가 함께 있어야 한다(B18·Q72)」. Q77 대안 (가)는 「`autoRefreshToken: false` 한 줄」이 아니라 「`Supabase.initialize` 를 바꾸는 변경」으로 바뀌었고 `false` 만 주면 깨지는 근거(줄 번호)가 있다. 대안 (나)도 「(가)의 본체 초기화 변경(위 만료 세션 처리 포함)」으로 맞췄다. **A-2 와 맞다.** 상태 칸(G8 실패 때만 막힘)은 그대로 |

**R1~R6 (생성자 몫) — 계약 안 모순 검사 (비차단)**

| # | 위치 | 결과 |
|---|---|---|
| R1 | 방식 셋째 항목, 단계 12 (나), B12 (다), 알려진 위험 (1) | 네 곳이 같은 규칙(찾은 포트가 지금 표의 포트와 같을 때만 지움, 다음 주기 경합 가능)이다. 모순 없음. 단 근거 문장 하나가 틀렸다 → N1 |
| R2 | 단계 15 (가) 끝, B6, B11 비고 | 맞다(등록 규칙은 `android/` 밖 순수 파일, 웹 스텁은 가져오지 않음, 테스트는 그 파일만) |
| R3 | B10 (라) | 맞다. 「공통 약속」의 표지 네 가지와도 맞다 |
| R4 | 사실표 75행, 방식 첫 항목, 단계 12 (가), B12 (가), 명세 추적 | 경계 「30초 남음 → 0, 29초 남음 → 1」로 통일. SDK `isExpired` 와 같다 |
| R5 | 단계 12 (나), 15a | 맞다 |
| R6 | 평가 시간표 아래 줄 | 맞다. 2단계 (B) 45분·창 (B) 50분 안에 든다 |

**O2 「생성자 기기 확인 창」·「창 사용 기록」·D3·B23**: 실행할 수 있다. 시작 조건(G7·G8·B12 (바) 통과 뒤), 사람이 바꾸는 것(검사용 프로젝트 JWT 300초, 회전·재사용 허용 시간 알림), 계정 값을 생성자가 다루지 않는 것(사람이 `pm clear`·`android-login.sh`), `expires_in` 300 확인, 끝나면 3600 복구 확인, 기록 칸과 B23 대조가 모두 적혀 있다. H3(평가자 창)과는 시점이 다르고(구현 중 / 검수 1단계 뒤) 「되돌렸다는 알림 없이 다음 작업을 하지 않는다」·H3-6 으로 이어지므로 겹치지 않는다. D3 은 승계 표의 한 줄로 위치 안내가 맞다.

**비차단 정정 (승인 조건 아님. 구현자가 progress·Q70 메모에 바르게 적는다)**

- **N1 본체 갱신은 지금 `remoteRequestTimeoutMs` 로 끊기지 않는다.** 방식 첫 항목(82행) 「그 한 번이 이 상수로 끊기므로 같은 상한을 쓴다」와 셋째 항목(84행) 「본체 갱신은 `remoteRequestTimeoutMs` 로 끊기므로 다음 주기 전에 끝나」는 사실이 아니다: 이 상수는 `SyncEngine` 이 원격을 `GuardedRemote` 로 감쌀 때만 쓰이고(`sync_engine.dart` 39행), 본체의 SDK 인증 HTTP 는 `lib/dev/supabase_probe_auth.dart` 의 기본 클라이언트라 시간 제한이 없다. 어떤 B 기준도 이 문장에 기대지 않고, 결과(다음 주기 Q70 경합 가능)는 알려진 위험 (1)에 이미 있으므로 차단이 아니다. 구현자는 (가) 본체 쪽 응답(순수 부분 (가))이 주입된 갱신의 기다림을 `Scheduler` 로 `remoteRequestTimeoutMs` 에 묶고 넘으면 세션을 지우지 않고 「오류」를 돌려주거나, (나) SDK 갱신에 상한이 없다는 것을 progress·Q70 메모에 적는다. 두 쪽이 같은 15초를 쓰므로 본체가 느리면 대개 백그라운드가 먼저 포기한다(`error`, 손해 없음) — 이것도 적는다.
- **N2 O6 행(34행) 「본체가 없으면 백그라운드가 저장소에서 복원·1회 갱신」** 에 「만료일 때만」이 빠졌다. 판정은 방식 둘째 항목·단계 12 (나)·B12 (나)(바)를 따른다(그쪽이 정확하다).

**구현 단계에서 평가자가 특히 볼 것**

- **W1 만료 판정은 한 곳(D1)**: SDK 연결 파일이 만료를 다시 판정하면 안 된다 — `getSession()`·`recoverSession()` 은 벽시계로 `isExpired` 를 다시 보고(`gotrue_client.dart` 212·1279), `recoverSession` 은 `autoRefreshToken` 값에 따라 세션 삭제 또는 타이머를 낳는다. 기대하는 모양: 순수 부분이 주입 `Clock` 으로 만료를 정하고, SDK 연결 쪽은 저장 세션을 읽어 명시적 갱신 한 번만 한다. B12 (바)의 「30초 남음 → 요청 0」 경계를 SDK 벽시계 시각에 기대어 맞춘 테스트(시각 경계가 흔들림)는 D1 위반으로 본다. 「또는 실제 `Supabase.initialize`」 갈래는 계약의 금지 두 개(`false`+자동 복원, 남는 타이머) 때문에 사실상 닫혀 있다 — `GoTrueClient` 직접 사용을 예상한다.
- **W2 B12 (바)의 저장소 단정**: 「저장소에 새 세션」「저장소 삭제 0」은 `GoTrueClient` 가 아니라 SDK 연결 파일이 저장소에 쓰는 코드로 성립한다. 가짜 저장소의 `persistSession`·`removePersistedSession` 호출 기록으로 판정하고, 서버 거절 갈래(P4)에서 누가 저장소를 지우는지(구현 메모)도 본다.
- **W3 N1 처리**: 본체 쪽 응답의 기다림 상한, 또는 progress·Q70 에 상한이 없다는 기록.
- **W4 이름 지우기 조건(R1)**: 「찾은 포트 == 지금 표의 포트」 비교가 안드로이드 구현에서 실제로 같은 `SendPort` 비교인지, 순수 부분 인터페이스에서 가짜로 두 갈래(같음 1 / 다름 0)가 덮였는지.
- **W5 O2 창과 H3 의 이음매**: 검수 1단계 시작 전에 「창 사용 기록」 마지막 줄의 3600 복구 확인을 보고, 평가자 로그인에서 `expires_in` 을 값 출력 없이 다시 확인한다(창이 닫히지 않았으면 1단계 B16 등이 다른 조건에서 돈다).
- **W6 승인 뒤 계약 변경**: 생성자가 「창 사용 기록」을 채우려고 이 파일을 고친다(B1 허용). 검수 때 이 승인 커밋부터의 계약 diff 를 보고 그 표 밖이 바뀌었으면 기록한다.
