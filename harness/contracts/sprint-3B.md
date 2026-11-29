# 스프린트 3B 계약

- 상태: **제안** (generator, 2026-11-29, 1회차)
- 제안 때 HEAD: `5d1629d` (변경 범위 검사의 비교 기준 BASE)
- 대상 항목: **ITEM-107, ITEM-108, ITEM-109** (features.json `sprint` `3B`, 3개). 새 ITEM 없음.
  107 (안드로이드) 비행기 모드 편집·복구 / 108 (안드로이드) 끊긴 채 앱을 껐다 켜도 대기열 유지 / 109 (안드로이드) 주기 동기화 작업(workmanager)
- 작성: generator / 검토: evaluator
- 합격 조건: `harness/sync-contract.md` §1.2 **A1~A3**(이 계약에서는 `SC-A1~SC-A3` 로 부른다. 계약 기준 번호 `B…` 와 겹치지 않게). 이미 통과한 S1~S5·U1~U7 은 회귀. 스프린트 3 이 만든 데이터 층(로컬 DB, 쓰기 대기열, 충돌 처리, 웹 보내기 잠금 `SendLock`, 메모리 DB 폴백)은 **다시 만들지 않고** 안드로이드에서 넓히는 부분만 한다.
- 스프린트 3(`3A`)은 통과했다(2026-11-20, 평가 `harness/evaluations/sprint-3.md`). 이 계약은 거기서 넘어온 「3B 계약으로 넘길 것」 1~9번과 평가자 차단 1~3·R6·P5 를 모두 이어받는다(아래 「넘겨받은 것 반영표」).

## 판단이 필요한 것 (맨 위)

**막힘 하나가 있다(H0). 나머지는 사람이 정하는 항목(H1…)이고 임시 처리로 계약은 진행된다.**

0. **막힘 H0 — 검사용 Supabase 프로젝트에 지금 닿지 않는다(2026-11-29 시작 루틴에서 확인).** `guard.sh` 는 통과했지만(link·접속 URL 일치) `run-all.sh` 가 「검사용 프로젝트 접속 실패 (HTTP 000)」로 첫 단계에서 멈췄고, 원인은 프로젝트 주소의 DNS 가 **NXDOMAIN** 이다(`nslookup` 으로 확인, 다른 외부 주소는 열림). CLAUDE.md §10.4 의 「7일 미사용 일시정지」로 보인다. 사람이 대시보드에서 **Restore** 해야 한다. 이 계약은 서버 없이 쓸 수 있어 제안은 하지만, **기준선(`run-all.sh`)을 못 잰 채로 쓴 계약**이다. 구현·평가 시작 전에 사람이 복구하고 `run-all.sh` 기준선을 다시 잰다(기준선 로그: `harness/checks/artifacts/sprint-3B-contract-baseline-runall.log`).
1. **스프린트 크기 (H1, 사람이 정함) — 의견: 나누기를 권한다.** 항목은 3개지만 환경 의존이 한쪽에 몰려 있다. 107·108 은 「수정 화면 + 연결 복구 + 앱 재시작」이고 모르는 것이 적다. **109 는 불확실성이 대부분 모인다**(주기 작업을 `adb` 로 되풀이해 돌릴 수 있는지, 별도 엔진에서 SQLite 를 같이 여는 동시성, 갱신 토큰 경합, 접근 토큰 만료를 기다리는 시간). 109 에서 환경 때문에 「확인 불가」가 나면 107·108 까지 같이 떨어진다(실패 3회 한도, CLAUDE.md §10.3). 나눈다면 **분리선은 단계 5 와 6 사이**다: `3B`(단계 1~5, ITEM-107·108) / `3C`(단계 6~8, ITEM-109 + 거기서만 쓰는 SQLite 설정). 이때 사람이 고칠 것: `features.json` ITEM-109 `sprint` → `3C`, `progress.md` 순서 표에 3C 줄. 기준표의 「반」 칸이 어느 쪽에 속하는지 적었다(a = 107·108 / b = 109). 나누지 않으면 한 스프린트로 단계 1~9 를 순서대로 한다. 어느 쪽이든 단계 순서는 같다.
2. **백그라운드 주기 작업이 하는 일 — 판단(근거 있음, H2 로 사람 확인): 「당겨오기만」 한다. 대기열 보내기는 하지 않는다.** 넘겨받은 문장(Q65 (2), 3B 넘길 것 1)은 「당겨오기 + 대기열 보내기 한 번」이었다. 그런데 (가) 00 §8.1 표는 주기 작업을 **「당겨오는 때」 한 줄**에만 넣었고 보내는 때로 적지 않았고, ITEM-109 의 steps 도 「당겨온다」뿐이다. (나) 안드로이드의 `SendLock` 기본 구현은 **늘 권한 있음**이다. 앱 프로세스가 살아 있는 동안(앱이 뒤에 있을 때) 주기 작업이 별도 엔진에서 같은 대기열을 보내면 앱 본체의 엔진도 보내서, 웹에서 Q33 으로 막은 **두 곳이 같은 항목을 동시에 보내는 문제가 안드로이드에 생긴다**(`update_row` 는 두 번째가 `VERSION_CONFLICT` 로 충돌 처리에 들어가 안내가 잘못 뜰 수 있다). 막으려면 프로세스·엔진 사이 보내기 잠금이 따로 필요한데 그것은 명세 밖 새 설계다. 그래서 이번에는 주기 작업을 **당겨오기 전용**으로 하고, 끊긴 동안 고친 것은 앱을 열 때(앱 시작·복구 신호·재시도 타이머)만 올라간다. 알려진 한계로 적는다. 사람이 「백그라운드에서도 보내라」고 정하면 별도 잠금을 먼저 계약에 넣어야 한다(H2, Q69).
3. **네트워크 복구 신호는 `connectivity_plus` 로 구현한다**(사용자 결정 2026-11-17 허락, CLAUDE.md §8). H3 기본안(플러그인 없음)이 아니다. 따라서 Q31 의 안드로이드 부분과 Q65 (3)이 풀리고, 「보류 쓰기가 없는 복구」(예전 차단 2 의 기록만 하던 항목)도 **이번에는 통과 기준(B17 (나))**이다. 복구는 「`none` → 연결됨」 전환 한 가지로 정의한다(구독 직후 첫 값은 복구가 아니다). 이 신호는 **연결 상태이지 서버 도달이 아니다**(Q68).
4. **SQLite 를 앱 본체와 백그라운드가 같이 열 때(소스로 확인함)**: `drift_flutter 0.3.1` 의 `DriftNativeOptions.shareAcrossIsolates` 문서는 「`IsolateNameServer` 로 찾기 때문에 **서로 독립한 Flutter 엔진 사이에서는 동작하지 않는다**」고 한다(`~/.pub-cache/hosted/pub.dev/drift_flutter-0.3.1/lib/src/connect.dart` 53~61줄). 백그라운드 주기 작업은 별도 Flutter 엔진이므로 **이 옵션으로 풀리지 않는다.** 그래서 (가) 파일 수준 방어로 `DriftNativeOptions.setup`(같은 파일 131줄)에서 **WAL + busy timeout** 을 건다(값은 `policies.dart`). (나) 더 중요한 것: 다른 엔진이 쓴 행은 본체의 `watch` 스트림에 **알림이 가지 않는다.** 앱 프로세스가 살아 있는 채 주기 작업이 당겨온 행이 DB 에는 있어도 화면에는 안 보이는 거짓 실패가 난다. 그래서 **앱이 앞으로 올 때 로컬 관찰 스트림을 다시 읽게 한다**(drift `markTablesUpdated`). 이 둘이 기준 B10·B11·B12·B20 이다(Q71).
5. **새 패키지**: `workmanager`·`integration_test`(B-flutter 에 적힘)·`connectivity_plus`(허락됨)만 넣는다. 이름·버전은 `progress.md` 에 적는다. **그 밖의 패키지는 넣기 전에 사람에게 묻고 멈춘다.** `http` 를 `dev_dependencies` 에 넣는 것(스프린트 3 평가 권장)은 **사람 허락이 필요해 H4 로 묻는다. 허락이 오기 전에는 넣지 않고 `// ignore: depend_on_referenced_packages` 를 그대로 둔다.**
6. **서버(`supabase/`)는 바꾸지 않는다.** 이유와 근거는 맨 아래 「서버 변경 필요 여부」.
7. **평가자가 안드로이드 검사를 못 할 때**: 「확인 불가」는 통과가 아니다(sync-contract §1.2). 중단 조건과 처리는 「환경 확인과 중단 조건」.

## 넘겨받은 것 반영표 (평가자 2회차 대조용)

| 스프린트 3 에서 넘어온 것 | 이 계약에서 | 처리 |
|---|---|---|
| 넘길 것 1 범위·산출물 | 단계 1~9, 「만드는 것」 | 반영 (주기 작업 내용은 판단 2 로 바꿈) |
| 차단 1 (ITEM-109 판정) | B18~B22 | 반영: 강제 실행·무효 검사(끊고 열기)·죽은 프로세스·세션 유지·logcat |
| 차단 2 (재는 시작점) | B15·B16·B17 비고 | 반영: 서버 도달 확인 시각부터. 「보류 쓰기 없는 복구」는 `connectivity_plus` 라 통과 기준 |
| 차단 3 (판정 수단·`integration_test`) | B24, 「평가자 확인 절차」 | 반영: 평가자 `adb` 직접 조작, `PHASE` 사이 앱 데이터 확인 절차 |
| R6 호스트 여유 공간 | 「환경 확인과 중단 조건」, 「알려진 위험」 | 반영 (지금 호스트 29Gi, 에뮬레이터 `/data` 여유 약 3.3GB) |
| P5 웹 U1 E2E 한 줄 | B25 | 반영 |
| 평가 권장: `connectivity_web.dart` 위치 | 단계 2 | 반영 (이 폴더를 만지므로 `web/` 로 옮김) |
| 평가 권장: `ignore: depend_on_referenced_packages` | 판단 5, H4 | 사람에게 묻기 |
| 평가 권장: `auth_errors_test` 인자 없는 `authErrorCodeOf()` | 단계 3 | 반영 (한 줄 정리, 이 파일만) |
| 평가 권장: 안내 줄 사라짐(Q61)·문구 중복·P2 | — | 다루지 않음(사용자 지시) |

## 시작 전 조건 / 사람이 해야 하는 일

값은 계약·로그·커밋에 적지 않는다. **G0: `bash harness/checks/guard.sh` 통과.** 서버에는 쓰지 않는다. `db-push-test.sh`·`db-test-remote.sh` 를 쓰지 않는다.

| # | 사람이 하는 일 / 정할 것 | 상태 | 내 의견 |
|---|---|---|---|
| H0 | 검사용 Supabase 프로젝트 Restore (지금 DNS NXDOMAIN) | **막힘** | 구현·평가 전에 필요 |
| H1 | 스프린트 크기: 한 스프린트 / 3B(107·108) + 3C(109) | 사람이 정함 | **나누기 권장** (판단 1). 나누면 `features.json` ITEM-109 `sprint`, `progress.md` 순서 표를 사람이 고친다 |
| H2 | 주기 작업이 보내기도 하는가 | 사람이 정함 | **당겨오기만**(판단 2, Q69). 보내려면 프로세스 사이 보내기 잠금 설계를 먼저 계약에 넣는다 |
| H3 | 검사용 프로젝트의 **JWT 만료 시간을 300초로 줄이기**(대시보드 Authentication → Sessions, 검사용만, 시연용은 건드리지 않음) | 사람이 정함 | **권장.** 갱신 토큰 경합(B21·B22)과 「오프라인 콜드 스타트, 접근 토큰 만료」(B19)는 접근 토큰이 **실제로 만료돼야** 재현된다. 지금 만료 시간을 평가자가 로그인 응답의 `expires_in` 으로 확인하고, 길면(예: 3600초) 사람이 줄이거나 평가자가 한 번 기다린다. 줄이면 이전 스프린트 E2E(S1~S5)에 영향이 없는지는 평가자가 `run-all.sh` 로 확인한다. 안 줄이면 B19·B21·B22 는 만료까지 기다려야 하고(평가자가 `expires_in` 을 계약 비고에 적는다), **60분을 넘게 기다려야 하면 확인 불가로 쓰지 않고 사람에게 묻는다** |
| H4 | `http` 를 `dev_dependencies` 에 넣어 `ignore: depend_on_referenced_packages` 를 지우기 | 사람이 정함 | 허락하면 단계 1 에 한 줄 더한다. 안 하면 그대로 둔다. 새 패키지가 이미 들어오는 스프린트라 묻기 좋은 때다 |
| H5 | 환경 때문에 「확인 불가」가 나온 검수(디스크·자판·에뮬레이터 부팅 실패, H0 포함)가 **3회 실패 한도에 드는가** | 사람이 정함 | **들지 않는다고 권장.** 환경을 사람이 고친 뒤 같은 회차를 다시 한다(코드 결함이 아니므로). 이 계약의 중단 조건 G0 와 맞춘다 |
| H6 | 에뮬레이터 `/data` 여유(지금 약 3.3GB / 6GB)와 영어 자판 subtype 확인 | 사람이 확인 | 디버그 apk 약 190MB 를 두 번(본체 + `integration_test` 가 같은 이름으로 덮음) 설치하므로 1.5GB 아래면 중단 |
| H7 | 주기 작업 간격(Q65 (1)) | 사람이 정함 | `policies.dart` 상수 15분(WorkManager 최소). 바꾸면 그 상수만 고친다 |
| H8 | 주기 작업을 `adb` 로 되풀이해 돌리기 위해 **디버그 빌드에만 있는 일회성 작업 시작 수단**(예: 디버그 전용 `OneTimeWorkRequest` 를 `adb` 인텐트로 부르기)을 허락할지 | 사람이 정함 | **G2 결과가 나쁠 때만 필요.** 강제 실행이 간격(15분) 안에서 건너뛰어지면 기준 B20~B22 는 실행 사이를 한 간격 이상 띄워야 해서 평가에 1시간 넘게 걸린다. 그 경우 사람이 이 수단을 허락하면 시간이 줄지만 앱 쪽 스위치가 생기므로(스프린트 3 A34 의 「앱 쪽 스위치 금지」와 반대 방향) 사람이 정한다. 허락이 없으면 간격을 띄워 돈다 |
| H9 | `integration_test` 앱(디버그 apk)에 **검사용 계정의 이메일·비밀번호가 들어가는 것**을 허락할지(단계 9, 29번) | 사람이 정함 | 검사용 프로젝트의 검사용 계정뿐이다(service role 키·DB 비밀번호 아님, 시연용 아님). 허락하지 않으면 `integration_test` 범위를 서버 없이 끝나는 것(수정 대화상자·로컬 DB·백그라운드 진입점의 오류 갈래)으로 줄이고 로그인이 필요한 (가)(나)는 B16~B22 의 평가자 `adb` 조작이 대신한다 |

사람이 하지 않는 일: 시연용 프로젝트 반영, 인증 설정(H3 제외), Playwright 설치(이미 됨).

## 이번 스프린트에서 만드는 것

구현은 **번호 순서대로** 나눠 한다. 각 단계 끝에 `flutter analyze`(경고 0)와 `flutter test`(VM)를 통과시키고 커밋한다(CLAUDE.md §5). `lib/core/` 를 바꾸지 않는다(상수만 `policies.dart`). **단계 9 가 끝나면 평가 가능 상태**(분리하면 단계 5 끝, 단계 8 끝에 각각).

**공통 약속 (아래 단계에 다시 적지 않는다)**
- `lib/data/sync/` 는 시계·타이머를 직접 읽지 않는다. `Clock`·`Scheduler` 를 주입받는다(`sprint-1T.sh` A24). 새 동기화 코드(백그라운드 진입점의 순수 부분 포함)는 가짜 원격·가짜 시계로 **실제로 기다리지 않고** 돈다.
- 정책 값(시간·크기)은 `lib/data`·`lib/platform`·`lib/app`·`lib/features` 에 숫자로 다시 적지 않는다(`sprint-1T.sh` A11). 새 값은 `policies.dart` 에 (새로 정함)·질문 번호 주석과 함께 상수로 둔다. **새 상수 예정**: 주기 작업 간격(15분), SQLite busy timeout, 필요하면 앞으로 올 때 새로고침. 값은 구현자가 정하고 Q65·Q71 구현 메모에 적는다.
- **플랫폼 분리**: `workmanager`·`connectivity_plus`·`dart:io` 를 `lib/data`·`lib/features`·`lib/app` 에 가져오지 않는다(`sprint-1T.sh` A31 의 `outside_plat`: `lib/platform/`·`lib/dev/` 밖에서 `kIsWeb`·`defaultTargetPlatform`·`dart:js_interop`·`dart:io`·`dart:html` 0). 안드로이드 전용 코드는 `lib/platform/<이름>/` 의 조건부 내보내기 뒤에 둔다. 웹 빌드가 `workmanager` 를 가져오지 않는다.
- **소스 매니페스트는 건드리지 않는다**: `app/android/app/src/main/AndroidManifest.xml` 의 권한·receiver·service·activity 속성은 `sprint-0.sh` A10 이 BASE 와 비교한다. 플러그인이 병합하는 것은 빌드 산출물에만 들어간다. 꼭 바꿔야 하면 멈추고 알린다(평가자가 A10 을 갱신해야 한다).
- 테스트 이름에 § 번호를 넣는다(CLAUDE.md §4). 임시 처리는 질문 번호(`Q68` 등)도 단다. 테스트할 위젯에 `Semantics(label: …)`.
- 로그에 제목·이메일·토큰 같은 사용자 데이터를 쓰지 않는다. 백그라운드 표지 로그는 아래 11번의 고정 문구뿐이다.

### 단계 1 — 패키지·빌드 준비 (`build(3B)`)

1. `pubspec.yaml` 에 `workmanager`·`connectivity_plus`(dependencies), `integration_test`(`dev_dependencies`, `sdk: flutter`)를 넣는다. 안드로이드 빌드가 요구하는 gradle 설정만 `app/android/` 에서 바꾼다(소스 매니페스트 제외).
2. **게이트 G1**: `flutter analyze` 0, `flutter build apk --debug --dart-define-from-file=.env.test` 성공, `flutter build web --dart-define-from-file=.env.test` 성공(웹이 `workmanager` 를 가져오지 않음 — 단계 5 에서 조건부 내보내기를 만든 뒤 한 번 더), `pubspec.lock` 에서 **drift·sqlite3 버전이 그대로**이다(바뀌면 `app/tool/build_web_db_assets.sh` 를 다시 돌려야 하므로 멈추고 알린다, CLAUDE.md §8). 실패하면 중단한다.
3. 선택 (H4 허락 시): `http` 를 `dev_dependencies` 에 옮기고 `ignore` 를 지운다.
4. 커밋: `build(3B): 안드로이드 데이터 층 패키지 추가`. 본문에 이름·버전·`pubspec.lock` 변경 요지.

### 단계 2 — 안드로이드 네트워크 복구 신호 (ITEM-107 (복구), Q31, Q68)

5. `lib/platform/connectivity/` 를 `{connectivity.dart(조건부 내보내기), connectivity_stub.dart, web/connectivity_web.dart, android/connectivity_android.dart}` 로 정리한다(웹 전용 코드를 `web/` 폴더에 둔다는 스프린트 3 규칙. 이 폴더를 이번에 만지므로 `refactor(3B)` 한 커밋으로 `git mv` 만). 평가 스크립트가 옛 경로를 쓰지 않는지 확인했다(`harness/checks/*` 에서 `connectivity_web` 문자열은 `sprint-3.sh` 주석 한 줄뿐).
6. **순수 변환 함수**(플러그인 없이 테스트 가능, `lib/platform/connectivity/` 안): 연결 상태 목록의 스트림을 「복구 이벤트」 스트림으로 바꾼다. 규칙: **`none`(연결 없음) 다음에 `none` 이 아닌 상태가 오면 복구 1회.** 구독 후 **첫 값은 복구가 아니다**(첫 값이 연결됨이어도 복구 0). `wifi` → `mobile` 같은 전환은 복구가 아니다. 스트림 오류는 삼키고(복구 아님, 예외로 번지지 않음) 구독은 이어 간다. 플러그인 쪽(`connectivity_android.dart`)은 이 함수에 `Connectivity().onConnectivityChanged` 를 넣을 뿐이다.
7. 앱 연결: `networkRecoveryEvents()` 가 안드로이드에서 위 스트림을 돌려주고 `SyncSession` 이 그대로 `engine.networkRecovered()` 를 부른다(기존 웹 경로와 같음). **복구 경로 표지(B17 (다))**: 안드로이드 복구 신호가 복구 1회를 내보낼 때 고정 문구 `[sync-recovery] recovered` 를 로그로 한 줄 남긴다(`lib/platform/connectivity/android/` 안, 값·제목 없음). **게이트 G4(기록용, 중단 조건 아님)**: 에뮬레이터에서 `connectivity_plus` 가 구독 직후 현재 상태를 한 번 내보내는지, 비행기 모드 켜기·끄기에서 어떤 값이 나오는지를 로그로 보고 `progress.md` 에 적는다(첫 값이 복구가 아니라는 6번 규칙의 근거).
8. 커밋: `refactor(3B)` 폴더 정리 → `feat(3B)` 안드로이드 복구 신호 + `test(3B)`. 관련: ITEM-107, Q31, Q68.

### 단계 3 — 임시 수정 대화상자 (ITEM-107 의 「할 일을 고침」, Q61·Q73)

9. 받은편지함 행마다 접근성 이름 `{제목} 수정` 버튼 → 대화상자(칸 `제목 수정`, 버튼 `저장`) → 엔진 `updateTask(id, {'title': 새 제목})`(스프린트 3 이 만든 진입점, 인자 `autosave` 는 쓰지 않는다). 새 제목이 지금과 같거나 공백뿐이면 아무것도 하지 않고 대화상자만 닫는다(Q73 임시). 오류는 스프린트 3 단계 1 의 3번과 같이 잡아 `저장 오류` 줄로 보이고 잡히지 않는 예외로 번지지 않는다. 화면 문구는 Q61 임시(4단계 상세 화면이 바꾼다). 이 줄들이 안드로이드 uiautomator 의 `content-desc` 로 보여야 한다(B14).
10. 평가 권장 정리: `auth_errors_test.dart` 네트워크 끊김 케이스의 인자 없는 `authErrorCodeOf()` 단정을 `SupabaseAuthService` 가 던진 값으로 확인하거나 지운다(이 파일만).
11. 커밋: `feat(3B): 받은편지함 임시 수정 대화상자` + `test(3B)`, `test(3B): 인증 오류 단정 정리`. 관련: ITEM-107, Q61, Q73.

### 단계 4 — 오프라인 콜드 스타트 (ITEM-108, Q72)

12. **무엇을 보장하나**: 저장된 세션이 있는 상태에서 앱을 **끊긴 채로 처음부터 켜면**(프로세스 없음 = `am force-stop` 뒤 `am start`) 로그인 화면이 아니라 받은편지함이 열리고, 로컬 DB 에 있는 할 일(대기열에 남은 수정 포함)이 보인다. 접근 토큰이 **만료된 상태**(갱신이 네트워크 때문에 실패)여도 같다. 세션이 정말 폐기된 경우(서버가 갱신 토큰을 거절)만 로그인 화면으로 간다.
13. **구현자가 먼저 한다(게이트 G5)**: 현재 코드(`AuthGate` 는 `currentUserId` 로 첫 화면을 정함, SDK 가 시작 때 저장된 세션을 복원하고 만료돼 있으면 갱신을 시도)가 위 12번을 이미 만족하는지 에뮬레이터에서 `adb` 로 본다. **이미 만족하면 코드를 바꾸지 않고** 확인 방법과 결과를 `progress.md` 에 적고 이 단계의 테스트(`test/app/` 위젯 테스트: 사용자 ID 가 있고 갱신이 네트워크 오류로 실패해도 받은편지함)만 더한다. 만족하지 않으면(예: SDK 가 갱신 실패 때 세션을 지움) 그 원인을 Q72 에 적고 고친다. 고칠 때도 `lib/features/auth` 는 범위 밖이라 `lib/app/`·`lib/data/remote/` 안에서 한다.
14. **앞으로 올 때 로컬 관찰 새로고침**: 앱이 `resumed` 가 될 때 로컬 DB 관찰 스트림을 다시 읽게 한다(`SyncSession`/`SyncLifecycleObserver` 쪽, drift `markTablesUpdated`). 이유는 판단 4 (나) — 다른 엔진(백그라운드)이 쓴 행은 이 엔진의 `watch` 에 알림이 가지 않는다. 호출 한 곳, 값 없음.
15. 커밋: `feat(3B): 앞으로 올 때 로컬 목록 다시 읽기` + `test(3B)`, (필요하면) `fix(3B): 오프라인 콜드 스타트` + `test(3B)`. 관련: ITEM-108, Q71, Q72.

### 단계 5 — (분리선) 3B 평가 가능 상태 점검

16. 단계 1~4 가 끝나면 안드로이드 편집·복구·재시작(`SC-A1~A3`)이 평가자 `adb` 로 조작 가능해야 한다. `flutter analyze` 0, VM 전체, Chrome 지정 파일, `TZ=America/New_York flutter test test/core`, apk·web 빌드를 점검하고 `progress.md` 에 적는다. **H1 에서 나누기로 했으면 여기서 3B 를 끝낸다.** 나누지 않았으면 이어서 단계 6 으로 간다.

### 단계 6 — 안드로이드 SQLite 동시 접근 (ITEM-109 의 준비, Q71)

17. `lib/data/local/open_database.dart` 의 `driftDatabase` 에 `native: DriftNativeOptions(setup: …)` 를 넣어 연결 설정을 **연결을 여는 쪽(백그라운드 isolate)** 에서 건다: `PRAGMA journal_mode=WAL`, `PRAGMA busy_timeout=<policies 값>`. `setup` 은 isolate 로 보내지므로 **닫힌 변수를 쓰지 않는 람다(타입은 추론에 맡긴다)** 로 쓰고 정책 값은 최상위 상수를 읽는다. **`package:sqlite3` 를 직접 가져오지 않는다**(새 직접 의존이 되어 B2·`sprint-1T.sh` A31·`sprint-2.sh` A42·`depend_on_referenced_packages` 린트에 걸린다). 웹 쪽 옵션은 바꾸지 않는다. `shareAcrossIsolates` 는 **켜지 않는다**(독립 엔진 사이에서 동작하지 않음, 판단 4 — 켜도 앱 안 isolate 사이 알림 이득만 있고 이번 위험을 못 막는다).
18. **게이트 G3a**: 한 파일 DB 를 연 두 연결로 동시 쓰기를 시험한다(VM 단위 테스트, 임시 폴더의 파일): 한 연결이 트랜잭션을 쥔 동안 다른 연결이 쓰면 busy timeout 안에서 기다렸다가 성공하고 `SQLITE_BUSY`/`database is locked` 예외가 없다. PRAGMA 값 읽기로 `journal_mode=wal`·`busy_timeout` 값 확인.
19. **DB 파일 경로를 `progress.md` 에 적는다**(평가자가 `run-as` 로 읽을 때 `-wal`·`-shm` 도 같이 복사해야 최신 행이 보인다. 본 파일만 가져오면 WAL 안의 행을 놓친다).
20. 커밋: `feat(3B): 안드로이드 로컬 DB 를 WAL 과 busy timeout 으로 연다` + `test(3B)`. 관련: ITEM-109, Q65, Q71.

### 단계 7 — 백그라운드 진입점과 주기 작업 등록 (ITEM-109, Q65·Q69)

21. **순수 부분** `lib/data/sync/background_pull.dart`(순수 Dart, `dart:io`·플러그인 없음): `Future<BackgroundPullResult> runPeriodicPull({…주입…})`. 주입: 세션 확인(저장된 사용자 ID 와 세션 복원 함수), 로컬 DB 열기 함수, 원격, `Clock`, `Scheduler`, 로그 함수. 동작: (가) 복원된 세션이 **없으면** 아무것도 하지 않는다(DB 를 열지 않고 원격을 부르지 않음, 결과 `noSession`). (나) 있으면 사용자 DB 를 열고 엔진을 만들어 **`pull()` 한 번**(구독하지 않음 = 채널 join 0, 쓰기 대기열 보내기 없음(판단 2), 알림 재예약 없음) 하고 대기한 뒤 DB 를 닫는다(결과 `pulled`). (다) 어느 단계에서든 오류(네트워크·원격·DB·세션 갱신)가 나면 **예외로 번지지 않고** 결과 `error` 를 돌려 다음 주기를 기다린다(오류 내용은 종류 이름만 로그). 시작·끝 **표지 로그**를 고정 문구로 남긴다(`[sync-periodic-pull] start` / `[sync-periodic-pull] end pulled|noSession|error`). 값·제목·토큰은 쓰지 않는다. 평가자가 logcat 으로 작업이 돌았는지 판정하는 근거다.
22. **플랫폼 부분** `lib/platform/background_sync/{background_sync.dart(조건부 내보내기: 웹·테스트 = 아무것도 안 하는 스텁), android/…}`: (가) 앱이 로그인된 사용자(세션)로 열린 뒤 `registerPeriodicTask`(고유 이름 `sync-periodic-pull`, 간격 = `policies.dart` 상수, 기본 연결 제약, **기존 것이 있으면 유지**(`keep`)) 한다. 세션이 없으면 등록하지 않는다. 앱을 몇 번 열어도 작업이 하나다. (나) 백그라운드 진입점 `@pragma('vm:entry-point')` 함수: `DartPluginRegistrant.ensureInitialized()` 뒤 **같은 환경 값**(`String.fromEnvironment`, 같은 빌드라 값이 같다)으로 Supabase 를 초기화하고 저장된 세션을 복원해 위 21번 순수 부분을 부른다. 웹 빌드가 `workmanager` 를 가져오지 않는다(`dart.library.io` 조건부 내보내기).
23. **갱신 토큰 경합 완화(Q70, 구현자가 방식을 정해 `progress.md`·Q65 메모에 적는다)**: 본체와 백그라운드가 같은 갱신 토큰을 따로 갱신하면 서버(갱신 토큰 회전)가 앞 것을 폐기해 **세션이 깨질 수 있다**. 어떤 방식이든 기준 B21·B22(로그인 화면으로 돌아가지 않음, 이어서 수정이 서버에 올라감)를 만족해야 한다. 가능한 방식의 예(구속 아님): 백그라운드 작업은 자동 갱신 타이머를 켜지 않고 접근 토큰이 만료됐을 때만 한 번 갱신해 **갱신한 세션을 같은 저장소에 쓴다**, 앱은 `resumed` 때 저장된 세션을 다시 읽어 메모리 세션을 맞춘다.
24. **게이트 G2 (강제 실행이 어떻게 동작하는지 먼저 안다 — 평가 일정을 정하는 확인)**: 디버그 apk 를 에뮬레이터에 올리고 로그인한 뒤 **두 가지를 따로 본다.** (가) **등록 직후의 자동 첫 실행**: 등록에 첫 실행 지연이 없으면 로그인 직후 작업이 한 번 저절로 돌아 그 칸을 쓴다. logcat 의 `start`·`end` 표지와 시각으로 자동 실행이 있었는지 적는다. (나) **강제 실행**: `dumpsys jobscheduler` 에서 이 앱의 WorkManager 작업 번호를 **그때마다 다시 읽어**(번호는 바뀔 수 있다) `adb shell cmd jobscheduler run -f io.github.ppnavillera.halilapp <번호>` 로 ① 마지막 실행(자동 포함)으로부터 **간격(15분) 이상 지난 뒤** 한 번, ② **간격 안에서** 한 번 돌려 본다. ①은 표지 쌍이 나와야 한다. ②는 (A) 표지가 나온다 → 강제 실행이 언제든 먹는다(평가는 연달아 돌 수 있다), 또는 (B) 표지가 없고 WorkManager 로그(`WM-…`)에 「일정보다 일찍 실행됨」 같은 건너뜀이 남는다 → **평가자가 실행마다 직전 실행(자동 포함)으로부터 한 간격 이상 띄워야 한다.** 둘 중 무엇인지, 건너뛴 로그 줄, 작업 번호를 찾는 명령을 `progress.md` 에 적는다. ①도 안 되면(어느 때도 표지가 안 나오면) **그때만 중단하고 보고한다**(반복 가능한 판정 방법이 없다는 뜻이므로 H8 을 포함해 사람이 정한다). **기준은 「작업이 디스패치됐는가」가 아니라 「표지 로그가 나왔는가」**다.
25. 커밋: `feat(3B): 주기 당겨오기 순수 부분` + `test(3B)`, `feat(3B): 주기 작업 등록과 백그라운드 진입점` + `test(3B)`. 관련: ITEM-109, Q65, Q69, Q70.

### 단계 8 — 3C 평가 가능 상태 점검 (분리 시 3C 의 끝)

26. 단계 6~7 의 게이트 G2·G3a 결과, 갱신 토큰 경합 완화 방식, DB 경로를 `progress.md` 에 정리한다. 분리하면 여기서 3C 를 끝낸다.

### 단계 9 — `integration_test` (생성자 산출물, B-flutter §5.2)

27. **게이트 G3b — 먼저 확인한다(코드 쓰기 전에)**: 최소 한 개짜리 `app/integration_test/` 파일로 `flutter test integration_test/<파일> -d emulator-5554 --dart-define-from-file=.env.test` 를 한 번 돌리고, 끝난 **뒤** (가) `adb shell pm list packages` 에 `io.github.ppnavillera.halilapp` 가 남아 있는지, (나) `run-as io.github.ppnavillera.halilapp ls files` 와 앱 데이터 폴더(로컬 DB 파일)가 남아 있는지를 확인해 `progress.md` 에 적는다. 이 앱은 **평가자의 디버그 앱과 같은 패키지 이름**이라 실행하면 평가자의 로그인·데이터를 덮거나 지울 수 있다(그래서 평가자 스크립트는 맨 앞에서 `pm clear` 와 다시 로그인을 한다, 「평가자 확인 절차」).
28. **PHASE 가 성립하는지에 따라 설계한다**: 앱 데이터가 남으면(나) 「끊고 고침 → 종료 → 다시 켬」을 여러 `PHASE` 로 나눌 수 있다. **앱이 지워지면 나누지 않고 각 시나리오가 혼자 끝나게 한다**(아래 범위는 그 경우의 범위). 어느 쪽이든 실행 명령을 이 파일과 `progress.md` 에 적는다. `adb` 가 필요한 동작(비행기 모드, `am kill`, `jobscheduler`)은 `integration_test` 안에서 못 하므로 **이 파일의 범위가 아니고 평가자 스크립트(B15~B22)가 판정한다.**
29. **범위(앱 한 번 실행 안에서 끝나는 것)**: (가) 로그인 → 받은편지함 → 할 일 추가 → `{제목} 수정` 으로 제목 수정 → 화면·로컬 DB 에 바로 반영, 접근성 이름만으로 조작. (나) 백그라운드 진입점의 순수 부분을 같은 기기·같은 SQLite 파일(WAL)에서 직접 불러: 웹/REST 로 만든 할 일이 화면을 열지 않고도 로컬 DB 에 들어오고, 이때 본체 쪽 연결과 같이 열려 있어도 `SQLITE_BUSY` 가 없다. **로그인 값 전달 방식(H9)**: 값을 명령 줄에 적지 않는다. 실행 스크립트가 루트 `.env.test` 에서 `TEST_EMAIL`·`TEST_PASSWORD` 만 읽어 **저장소 밖의 임시 파일(권한 600, 끝나면 지움)** 에 `SUPABASE_URL`·`SUPABASE_ANON_KEY`·`TEST_EMAIL`·`TEST_PASSWORD` 네 줄만 쓰고 `--dart-define-from-file=<그 임시 파일>` 로 넘긴다. **루트 `.env.test` 를 `--dart-define-from-file` 에 직접 쓰지 않는다**(DB 비밀번호가 앱에 들어간다, CLAUDE.md §7). 이 방식에서도 **테스트 apk 에는 검사용 계정의 이메일·비밀번호가 들어간다**(검사용 프로젝트의 검사용 계정뿐, service role 키·DB 비밀번호는 아님). 그래서 사람 허락(H9)이 있을 때만 이 범위로 하고, 이 apk 는 저장소에 올리지 않는다. 값은 출력·로그에 쓰지 않는다.
30. 커밋: `test(3B): 안드로이드 integration_test`. 관련: ITEM-107~109.

### 마무리

31. **자체 점검(통과 선언 아님)**: `flutter analyze` 0, `flutter test`(VM), `flutter test --platform chrome test/core` 와 drift 를 가져오지 않는 새 순수 Dart 테스트(연결 복구 변환 등, 파일 머리에 `@TestOn('vm')` 없음), `TZ=America/New_York flutter test test/core`, apk·web 빌드, `bash harness/checks/policy-literals.sh`, `./init.sh --test` 로 웹 1T 흐름과 새 수정 대화상자를 한 번 직접 돌려 보기, 에뮬레이터에서 단계별 게이트 결과 정리, `bash harness/checks/run-all.sh`.
32. `docs/open-questions.md` 의 Q65 에 구현 메모 덧붙이기와 Q68~Q73 갱신은 계약과 별도의 `docs(spec)` 커밋. `harness/progress.md` 에 기록: 스프린트 id, 한 일, 게이트 G1·G2·G3a·G3b·G5 결과, DB 경로, 갱신 토큰 경합 완화 방식, `integration_test` 실행 명령과 앱 데이터 유지 여부, 임시 처리 목록, 남은 문제.

## 만들지 않는 것

- **서버 변경**: `supabase/`(마이그레이션·SQL 테스트·함수) 전부. `db-push-test.sh`·`db-test-remote.sh` 를 쓰지 않는다.
- **백그라운드에서 대기열 보내기**(판단 2, H2·Q69), **백그라운드 알림 재예약**(00 §8.1 표의 「알림 재예약」은 5단계), **백그라운드 실시간 구독**(앱이 앞에 있는 동안만).
- **프로세스·엔진 사이 보내기 잠금**, `shareAcrossIsolates`.
- **정식 화면**: 상세·빠른 추가·반응형 틀·라우팅·설정·로그아웃(Q17). 이번 화면 변경은 임시 수정 대화상자(`{제목} 수정`)뿐이다(Q61 임시, 4단계가 바꾼다).
- **규칙 변경**: `lib/core/rules/` 는 `policies.dart` 의 새 상수 말고 바꾸지 않는다. 충돌 처리·대기열·로컬 DB 구조(스프린트 3)도 바꾸지 않는다(같은 DB 를 다른 곳에서 여는 설정만 더한다).
- **그 밖의 새 패키지**(단계 1 의 셋 + 허락 시 `http`), `app/web/` 의 drift 자산 재생성, 소스 매니페스트 변경, 새 `.env.*`, service role 키를 클라이언트·`app/.env*` 에 넣는 것, `docs/` 명세 파일 수정(`open-questions.md` 추가는 한다), `features.json` 의 `passes`·`steps`·`sprint` 수정, `lib/dev` 변경.
- 시연용 프로젝트 반영, 배터리 최적화·제조사 정책에 맞춘 지연 대응(주기 작업은 평가 때 `adb` 로 강제 실행).

## 알려진 위험 (평가자가 알아 둘 것)

- **갱신 토큰 경합**(Q70): 본체와 백그라운드 엔진이 같은 갱신 토큰을 따로 갱신하면 세션이 폐기될 수 있다. 접근 토큰이 **실제 만료**돼야 재현되므로 H3(만료 시간 줄이기) 또는 평가자가 만료를 기다려야 한다.
- **SQLite 동시 접근**: 다른 엔진의 쓰기는 본체 `watch` 에 알림이 가지 않는다(판단 4). WAL·busy timeout 은 파일 잠금만 막고 화면 갱신은 못 한다 → 앞으로 올 때 다시 읽기(단계 4 의 14번). 프로세스가 살아 있는 채로 주기 작업이 돈 뒤 **앱이 이미 앞에 있었다면**(알림 없이) 화면이 낡아 보일 수 있는 것은 알려진 한계다(주기 작업은 앱이 뒤에 있을 때를 가정).
- **`shareAcrossIsolates` 아님 확인**: 독립 엔진 사이에서 동작하지 않는다고 문서에 있다(소스 확인). 백그라운드가 별도 엔진이라는 가정이 틀리면(플러그인이 같은 엔진을 쓰는 경우) 계약이 달라지므로 G2 에서 확인한다.
- **`connectivity_plus` 는 연결 상태일 뿐 서버 도달이 아니다**(Q68). 링크가 올라온 직후 DNS 가 준비되기 전에 당겨오기가 실패할 수 있고 그때는 재시도 간격(`syncRetryIntervalMs`)이 메운다. 평가자는 기기가 서버에 닿은 것을 확인한 시각부터 잰다.
- **`am force-stop` 은 예약된 작업도 지운다**: ITEM-108 은 force-stop 을 쓰지만 ITEM-109 의 「프로세스가 죽은 상태」는 `am kill` 로 한다(force-stop 직후에는 WorkManager 가 다시 예약되기 전이라 판정이 어긋난다). 둘을 섞어 쓰지 않는다.
- **강제 실행이 간격 안에서 건너뛰어질 수 있다**(G2): WorkManager 는 예정보다 일찍 온 주기 작업을 미룰 수 있고, 등록 직후에는 자동 첫 실행이 한 칸을 쓴다. 건너뛰면 B20②·B21·B22(가)(나) 는 실행마다 한 간격(15분) 이상 띄워야 해서 평가에 1시간 넘게 걸린다. 평가자는 매 실행 전에 작업 번호를 다시 읽는다. 사람이 H8 을 허락하면 줄어든다.
- **에뮬레이터 디스크·시간**: `/data` 여유 약 3.3GB(6GB 중), 호스트 29Gi(스프린트 3 때 12Gi 에서 늘었다). 디버그 apk 약 190MB. `uiautomator dump` 가 10초를 넘으면 ANR 이 나기도 한다(스프린트 0 기록).
- **같은 패키지 이름**: `integration_test` 앱과 평가자 앱이 같아 서로 덮는다.
- **두 계정/한 계정**: 검사는 `TEST_EMAIL` 한 계정으로 돈다. 웹 E2E 가 같은 시각에 돌면 서로 영향을 줄 수 있어 평가자가 순서를 나눈다(`run-all.sh` 는 안드로이드 스크립트를 `SKIP` 으로 건너뛴다).

## 구현 단계 한눈에 (게이트와 커밋)

| 단계 | 내용 | 게이트(실패하면 멈춤) | 반 | 커밋 |
|---|---|---|---|---|
| 1 | 패키지·빌드 | G1 apk·web 빌드, 락 파일에서 drift·sqlite3 불변 | a | `build(3B)` |
| 2 | 안드로이드 복구 신호(+ 폴더 정리) | 복구 변환 단위 테스트, 에뮬레이터에서 첫 값·전환 기록(G4) | a | `refactor(3B)`, `feat(3B)`, `test(3B)` |
| 3 | 임시 수정 대화상자 | 위젯 테스트, uiautomator 이름 보임 | a | `feat(3B)`, `test(3B)` |
| 4 | 오프라인 콜드 스타트 + 앞으로 올 때 다시 읽기 | G5 에뮬레이터에서 끊긴 채 콜드 스타트(토큰 유효·만료 둘 다) | a | `feat(3B)`, `fix(3B)`(필요 시), `test(3B)` |
| 5 | 3B 점검 (분리선) | 전체 점검 | a | `docs(3B)` (progress) |
| 6 | SQLite WAL·busy timeout | G3a 동시 쓰기 단위 테스트 | b | `feat(3B)`, `test(3B)` |
| 7 | 백그라운드 진입점·등록 | **G2 강제 실행 동작(자동 첫 실행, 간격 안/밖) 확인 — 어느 때도 표지가 안 나올 때만 중단** | b | `feat(3B)`, `test(3B)` |
| 8 | 3C 점검 (분리 시 끝) | 게이트 결과 정리 | b | `docs(3B)` |
| 9 | `integration_test` | **G3b 앱이 지워지는지 확인** | a+b | `test(3B)` |

분리하면 커밋 범위가 `3B`/`3C` 로 나뉜다(`타입(3C): …`). `.gitignore` 가 작업 트리에서 바뀌어 있으므로 **파일을 하나씩 지정해 add** 한다(`git add -A` 금지). 커밋 제목에 숫자를 넣지 않고 꼬리말에 시스템이 정한 공동 작성자 줄을 붙인다. `git push` 는 하지 않는다.

## 환경 확인과 중단 조건

「확인 불가」는 통과가 아니다(sync-contract §1.2). 구현자는 단계 1 전에, 평가자는 안드로이드 스크립트 맨 앞에서 아래를 확인한다. **하나라도 어긋나면 중단하고 `progress.md`(구현자) 또는 평가 결과 「확인 불가」(평가자)에 어느 것이 어긋났는지 적는다. 코드 결함으로 세지 않는다(H5 권장).**

| # | 확인 | 중단 조건 | 지금(2026-11-29) |
|---|---|---|---|
| E0 | 검사용 프로젝트 접속(`run-all.sh` 의 health 확인) | HTTP 200 이 아니면 중단 | **NXDOMAIN — H0** |
| E1 | 호스트 디스크 여유 | 10Gi 미만 | 29Gi |
| E2 | 에뮬레이터 `adb devices` 에 `device`, `getprop sys.boot_completed` = 1 | 120초 안에 안 켜지면 | emulator-5554 켜짐 |
| E3 | 에뮬레이터 `/data` 여유 | 1.5GB 미만(`adb shell df /data`) | 약 3.3GB |
| E4 | 영어 자판: 로그인 이메일 칸에 `adb shell input text abc` 를 넣고 `uiautomator dump` 로 읽어 `abc` 가 그대로(한글 자모 아님) | 다르면 중단 | **미확인(H6 사람 확인)**. 선택된 자판은 Gboard `LatinIME`. 영어 subtype 인지는 입력 시험으로만 안다 |
| E5 | `uiautomator dump` 가 10초 안에 끝남 | 연속 3번 10초 초과 또는 ANR | — |
| E6 | `cmd connectivity airplane-mode enable/disable` 가 먹고 기기 안에서 서버 도달이 끊김/이어짐 | 끊기지 않으면 `svc wifi disable`·`svc data disable` 도 시험, 그래도 안 끊기면 | 스프린트 3 검토 때 사용 가능 확인됨 |
| E7 | 검사용 계정 로그인(앱 UI) | 실패하면 | — |

## 검증 기준 (평가자가 실제로 확인할 항목)

> 확인 방식: **자동** = 평가자가 검증 스크립트로 판정 / **직접** = 눈으로 보거나 읽어야 하는 것. **단위** = `flutter test`. 스크립트: `sprint-3B.sh`(정적·단위·범위), `sprint-3B.mjs`(웹), `sprint-3B-android.sh`(에뮬레이터 `adb`, `SPRINT3B_ANDROID=1` 일 때만, 아니면 `SKIP` 한 줄 + exit 0). 안드로이드 판정은 **평가자가 `adb`(uiautomator `content-desc`, `input`)로 직접 조작**한다(생성자 테스트를 판정에 다시 쓰지 않는다). 시간 제한은 `harness/sync-contract.md` §2(`SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 5000, 로컬 먼저 3000, `STEP_LIMIT` 20000). **「반」: a = ITEM-107·108(3B), b = ITEM-109(3C, 나눌 때).**

| # | 기준 (확인 가능한 문장) | 근거 § | 확인 방식 | 유형 | 반 | 비고 |
|---|----------------------|-------|----------|------|----|-----|
| **범위·정적** | | | | | | |
| B1 | `5d1629d..<마지막 구현 커밋>` 의 바뀐 파일이 모두 허용 경로이다: `app/lib/{app,data,platform}/**`, `app/lib/features/task_list/**`, `app/lib/main.dart`, `app/lib/core/rules/policies/policies.dart`, `app/android/**`(소스 매니페스트 제외), `app/integration_test/**`, `app/test/**`, `app/pubspec.yaml`, `app/pubspec.lock`, `docs/open-questions.md`, `harness/progress.md`, 이 계약 파일 `harness/contracts/sprint-3B.md`. `supabase/`·`app/web/`·`app/lib/dev/`·`app/lib/core/rules/`(policies 제외)·`app/lib/features/auth`·소스 AndroidManifest·`harness/features.json`·`harness/criteria.md`·`harness/sync-contract.md`·`CLAUDE.md` 변경 0 | 계약 | 자동 | 정상 | a+b | 평가자 커밋(`harness/checks/sprint-3B*`, `harness/evaluations/sprint-3B.md`, 평가자 갱신 스크립트)·사람 커밋은 평가자가 제외 범위를 고정해 적는다. 비교 범위의 끝은 평가자가 구현 마지막 커밋으로 고정한다 |
| B2 | `pubspec.yaml` 에 새로 생긴 의존성 이름이 `workmanager`·`connectivity_plus`(dependencies), `integration_test`(dev_dependencies)뿐이다(H4 허락 시 `http` 한 개 더). 금지 목록(`go_router`·`uuid`·`web`·`freezed`·`json_serializable`·`riverpod_generator`·`intl` 직접)은 그대로 없다. `pubspec.lock` 에서 **drift·sqlite3 계열 버전이 BASE 와 같다**. 새 `.env.*` 0, service role 키 모양 0 | CLAUDE.md §7·§8 | 자동 | 정상 | a | 불변이어야 `app/web/` 자산을 다시 만들 일이 없다 |
| B3 | 서버 불변: `supabase/` 변경 0, `db-push-test.sh`·`db-test-remote.sh` 를 구현자가 부르지 않았다 | 계약 | 자동 | 정상 | a+b | |
| B4 | 플랫폼 분리: `lib/data`·`lib/features`·`lib/app` 에 `workmanager`·`connectivity_plus`·`dart:io`·`kIsWeb`·`defaultTargetPlatform` import/사용 0. `lib/platform/connectivity/`·`lib/platform/background_sync/` 는 조건부 내보내기 뒤에 있다. **`flutter build web` 산출물(`app/build/web/main.dart.js`)에 `workmanager`·`sync-periodic-pull` 문자열 0** | B-flutter §2·§3, CLAUDE.md §3 | 자동 | 정상 | a+b | `connectivity_plus` 는 웹 플러그인 등록 코드에 들어갈 수 있어 문자열 0 을 요구하지 않는다(쓰지 않는다는 것은 `lib/platform/connectivity/web/` 가 자기 구현을 쓰는 것으로 확인). `rules_purity_test` 통과 |
| B5 | 정책 값: 새 시간·크기 값(주기 간격, busy timeout 등)이 `policies.dart` 상수로만 있고 (새로 정함)·질문 번호 주석이 있다. `lib/data`·`lib/platform`·`lib/app`·`lib/features` 에 300·500·3000·5000 리터럴 0(`sprint-1T.sh` A11). `lib/data/sync` 에 `DateTime.now`·`Timer`·`Future.delayed`·`sleep` 직접 호출 0(A24) | CLAUDE.md §2 | 자동 | 정상 | a+b | 후보 판단은 평가자(`policy-literals.sh`) |
| B6 | `flutter analyze` 이슈 0, `flutter test` 전부 통과·건너뜀 0·이름에 § 없는 테스트 0, `flutter test --platform chrome test/core`(+ 새 순수 Dart 테스트) 통과, `TZ=America/New_York flutter test test/core` 통과 수가 서울과 같다, `flutter build apk --debug`·`flutter build web`(`--dart-define-from-file=.env.test`) 성공 | CLAUDE.md §5 | 자동 | 정상 | a+b | |
| B7 | 소스 매니페스트의 권한·receiver·service·activity 속성이 BASE 와 같다(`sprint-0.sh` A10 통과) | 스프린트 0 | 자동 | 정상 | a+b | 바꿔야 하면 평가자가 A10 을 갱신(계약 「회귀 확인」) |
| **단위** | | | | | | |
| B8 | 복구 변환(순수 함수): 입력 `[wifi]` → 복구 0 / `[none, wifi]` → 1 / `[wifi, none, mobile]` → 1 / `[none, none, wifi]` → 1 / `[wifi, mobile]` → 0 / `[none]` → 0 / `[wifi, none]` → 0 / 스트림에 오류가 섞여도 예외로 번지지 않고 이후 값은 계속 처리 | 00 §8.1 「네트워크 복구」, Q31·Q68 | 단위 | 정상·경계 | a | 가짜 스트림, 플러그인 없이 VM·Chrome 둘 다 통과(순수 Dart) |
| B9 | 복구 → 엔진: `SyncSession` 에 복구 스트림을 넣으면 `engine.networkRecovered()` 가 불리고, 보류 쓰기가 **없어도** 당겨오기 호출이 1번 나간다(가짜 원격·가짜 시계, 실제 대기 0). 보류 쓰기가 있으면 보내기가 먼저/함께 간다 | 00 §8.1 당겨오는 때 | 단위 | 정상 | a | 이미 있는 1T 테스트와 겹치면 이름을 맞춰 재사용 |
| B10 | 로컬 DB 를 `setup` 으로 열면 `journal_mode=wal` 이고 `busy_timeout` 이 `policies.dart` 값과 같다(임시 폴더의 파일 DB) | Q65·Q71 | 단위 | 정상 | b | |
| B11 | 같은 파일을 연 두 연결에서 한쪽이 쓰기 트랜잭션을 쥐고 있는 동안 다른 쪽 쓰기가 busy timeout 안에서 기다렸다 성공하고 `SQLITE_BUSY`·`database is locked` 예외가 없다. 한 연결이 쓴 행을 다른 연결이 읽는다 | Q71 | 단위 | 경계 | b | 값은 정책 상수로 읽는다 |
| B12 | 앞으로 올 때 새로고침: 같은 파일을 연 다른 연결이 쓴 행은 이 연결의 `watch` 에 자동으로 안 닿고(기록용 단정은 필수 아님), `resumed` 처리 뒤에는 그 행이 `watch` 에 나온다 | Q71 | 단위 | 정상 | a+b | |
| B13 | 백그라운드 순수 진입점(가짜 원격·가짜 시계·가짜 세션): (가) 세션 없음 → DB 열기 0·원격 호출 0·결과 `noSession`, (나) 세션 있음 → 당겨오기 **정확히 1번**·구독(채널 join) 0·쓰기 대기열 보내기 0·알림 재예약 호출 0·끝에 DB 닫힘·결과 `pulled`, (다) 원격 오류·세션 갱신 실패·DB 열기 오류 각각 → 예외가 밖으로 나오지 않고 결과 `error`, DB 는 닫힘, (라) 시작·끝 표지 문구가 정확히 `[sync-periodic-pull] start` / `[sync-periodic-pull] end <결과>`, 로그에 제목·토큰 없음 | 00 §8.1 주기 작업, Q65·Q69 | 단위 | 정상·예외 | b | 판단 2 |
| B14 | 임시 수정 대화상자(위젯): 행마다 접근성 이름 `{제목} 수정` 버튼, 눌러 `제목 수정` 칸에 새 제목을 넣고 `저장` → 엔진 `updateTask` 가 `{title: 새 제목}` 로 정확히 1번 불린다. 같은 제목·공백뿐 → 호출 0(Q73). `updateTask` 가 던지면 `takeException` 이 null 이고 `저장 오류` 줄이 보인다 | 00 §8.1 쓰기, Q61·Q73 | 단위 | 정상·예외 | a | 안드로이드에서 같은 이름이 uiautomator 에 보이는지는 B15 |
| B15 | 오프라인 콜드 스타트(위젯): 사용자 ID 가 있고 갱신이 네트워크 오류로 실패해도 받은편지함이 열린다(로그인 화면 아님). 갱신 토큰이 거절돼 로그아웃(null) 이벤트가 오면 로그인 화면 | B-flutter §4.3, Q72 | 단위 | 정상·예외 | a | |
| **안드로이드 직접 (`sprint-3B-android.sh`, adb·uiautomator)** | | | | | | |
| B16 | **[SC-A1] 비행기 모드 편집**: 비행기 모드를 켜고 **기기 안에서 서버에 못 닿는 것을 먼저 확인**한다(무효 검사). 받은편지함의 할 일 하나에서 `{제목} 수정` → `제목 수정`·`저장` 으로 제목을 고친다 → (가) **로컬 먼저**: `저장` 입력 시각부터 **3000ms 안에** 로컬 DB 복사본(`run-as` 로 본 파일과 `-wal`·`-shm` 을 함께 복사)에서 새 제목이 읽힌다. (나) 화면(uiautomator)에는 새 제목이 **있다**(존재만 본다 — 덤프가 느려 시간은 화면으로 재지 않는다. 오프라인에서 새 제목이 보이는 것 자체가 로컬 먼저의 증거). (다) `SYNC_SIGNAL_LIMIT_MS` 끝까지 기다린 뒤에도 사용자 토큰 REST 로 읽은 서버 제목은 **이전 제목 그대로**다 | 00 §8.1 쓰기, B-flutter §4.3, sync-contract §1.2 SC-A1 | 자동 | 정상 | a | 「서버 값 그대로」는 없음 확인이라 끝까지 기다린 뒤 판정. 임시 화면(Q61): 문구·위치는 통과 근거로 세지 않는다 |
| B17 | **[SC-A2] 복구**: B16 의 끊긴 동안 **웹(사용자 토큰 REST)에서 다른 할 일의 제목을 고친다**(다른 기기 변경). 비행기 모드를 끈다. 재는 시작점 T0 = **기기 안에서 검사용 프로젝트 주소에 실제로 닿는 것을 스크립트가 확인한 시각**(OS 가 다시 연결되는 시간은 재지 않는다). (가) T0 부터 `SYNC_PULL_LIMIT_MS` 안에 서버의 내 할 일 제목이 **내가 고친 값**이 된다(REST). (나) 같은 시간 안에 **웹에서 고친 제목이 로컬 DB 복사본에 들어온다**(시간은 DB 복사본 폴링으로 잰다, 화면은 그 뒤 존재 확인만). (다) **복구 경로 표지**: logcat 에 고정 문구 `[sync-recovery] recovered` 가 **비행기 모드를 끈 시각 이후이고 (나)의 행이 DB 에 들어오기 전**에 있다. 표지가 없으면 행이 들어와도 FAIL 이다(앞에 있던 실시간 소켓 재연결이 대신 당겨왔을 수 있어 `connectivity_plus` 경로가 죽어 있어도 시간은 맞을 수 있다). 한 번 넘으면 logcat 으로 원인을 보고 한 번 더 돈다(링크가 올랐지만 이름 해석이 늦은 경우 재시도 간격이 메우는지). 두 번 모두 넘으면 FAIL | 00 §8.1 쓰기·당겨오는 때 「네트워크 복구」, sync-contract §1.2 SC-A2, Q68 | 자동 | 정상 | a | **보류 쓰기가 없는 복구도 따로 본다**: 끊긴 동안 쓰기 없이 웹에서만 고치고 복구 → (나)(다) 모두. 이것이 통과 기준이다(플러그인 없이 갈 때와 다름). 표지 문구는 `lib/platform/connectivity/android/` 의 복구 신호에서 한 번 로그로 남긴다(제목·값 없음). T0 확인 방법(`toybox nc` 등)은 평가자가 정한다 |
| B18 | **[SC-A3 · ITEM-108] 끊긴 채 껐다 켜기**: 비행기 모드(도달 불가 확인 먼저) → 제목 수정 → `am force-stop` → `am start`(끊긴 채 콜드 스타트). 로그인 화면이 아니라 받은편지함이고, **고친 제목이 화면에 있다**(로컬). 서버 제목은 그대로다. 비행기 모드를 끄면 T0(서버 도달 확인) 부터 `SYNC_PULL_LIMIT_MS` 안에 서버가 고친 값이 된다. 앱을 끄고 켠 뒤에도 대기열 항목이 남아 있었다는 근거로 `run-as` 로 본 DB(`-wal`·`-shm` 포함 복사) 의 `write_queue` 행 1건을 기록한다 | 00 §8.1, B-flutter §4.3, sync-contract §1.2 SC-A3 | 자동 | 정상 | a | `run-as` 는 디버그 apk 에서만 된다. 본 파일만 복사하면 WAL 안의 행을 놓친다 |
| B19 | **오프라인 콜드 스타트, 접근 토큰 만료**: 로그인한 뒤 비행기 모드를 켜고 **접근 토큰이 만료될 때까지 기다린 뒤**(만료 시각은 로그인 응답의 `expires_in`, H3), 제목을 고치고 `am force-stop` → `am start`. 끊긴 채로 받은편지함이 열리고(로그인 화면 아님) 고친 제목이 보인다. 비행기 모드를 끄면 T0 부터 `SYNC_PULL_LIMIT_MS` 안에 세션이 갱신되어 서버에 올라가고, 여전히 받은편지함이다 | B-flutter §4.3 로컬 우선, Q72 | 자동 | 경계 | a | 만료를 못 기다리면(60분 초과) 확인 불가가 아니라 사람에게 묻는다(H3). 같은 기다림으로 B21·B22 의 만료 조건을 만든다 |
| **주기 작업 (ITEM-109)** | | | | | | |
| B20 | **[ITEM-109 (가)] 주기 작업이 한 일**: ① **무효 검사 먼저**: 앱을 홈으로 보내고 웹(REST)에서 할 일 X 를 추가, **작업을 돌리지 않은 채** 네트워크를 끊고 앱을 앞으로 → X 가 화면에 **없다**(앞으로 올 때 당겨오기가 오프라인이라 못 가져옴을 확인). ② 본 검사: (강제 실행은 직전 실행(등록 직후 자동 실행 포함)으로부터 G2 가 정한 만큼 띄우고, 실행마다 `dumpsys jobscheduler` 에서 작업 번호를 다시 읽는다) 같은 방식으로 웹에서 할 일 Y 를 추가한 뒤 `cmd jobscheduler run -f <pkg> <번호>` 로 `sync-periodic-pull` 을 강제 실행하고 logcat 에 **`start`·`end pulled` 표지**가 나온 것을 확인 → **네트워크를 끊은 뒤** 앱을 앞으로 → Y 가 화면에 **있다**(실시간 신호·앞으로 올 때 당겨오기로는 올 수 없는 상태). 표지가 나온 시각이 강제 실행 시각 이후이다. 작업을 한 번 더 돌려 표지 쌍이 한 번 더 나온다(G2 결과에 따라 실행 사이를 간격 이상 띄운다) | 00 §8.1 당겨오는 때 「주기 작업(백그라운드)」, B-flutter §1 workmanager, ITEM-109 | 자동 | 정상 | b | 무효 검사가 먼저 통과하지 않으면(X 가 보이면) 판정 무효, FAIL. 판단 2 에 따라 보내기는 보지 않는다. 앱 프로세스가 살아 있는 이 경로에서는 B12 의 새로고침이 필요하다 |
| B21 | **[ITEM-109 (나)] 프로세스가 죽은 상태**: 앱을 홈으로 보내고 `am kill`(안 죽으면 `run-as … kill`) 로 죽인 것을 `pidof` 로 확인(force-stop 은 쓰지 않는다, 예약이 지워짐) → 웹에서 할 일 Z 추가 → 강제 실행 → 표지 `end pulled`(저장된 세션 복원과 DB 열기가 본체 없이 됐다는 뜻) → 네트워크를 끊고 `am start` → Z 가 화면에 있다 | 00 §8.1 주기 작업, Q65 (2) | 자동 | 정상 | b | |
| B22 | **[갱신 토큰 경합 · 세션 유지]** 접근 토큰이 만료된 상태에서(B19 의 기다림과 같이 만든다), (가) **프로세스가 죽은 채** 주기 작업이 갱신 → 앱을 열고 → 로그인 화면이 **아니다**, 제목을 고치면 서버에 올라간다. (나) **프로세스가 살아 있는 채**(앱 뒤, `pidof` 가 같음) 주기 작업이 갱신 → **서버의 갱신 토큰 재사용 허용 시간(기본 10초, 프로젝트 설정을 모르면 10초로 보고)보다 오래, 60초 이상 기다린 뒤** 앱을 앞으로 → 로그인 화면이 **아니다**, 제목을 고치면 서버에 올라간다. 두 경우 모두 이후 앞으로 올 때 당겨오기도 인증 오류 없이 돈다 | 00 §6(세션), Q70 | 자동 | 경계 | b | **경합이 실제로 일어났는지 확인한다**: 주기 작업 전후로 저장된 세션의 갱신 토큰을 `run-as` 로 `shared_prefs/FlutterSharedPreferences.xml` 에서 읽어 **해시(sha256)만 비교**하고(값은 출력·저장하지 않는다) 해시가 **바뀌지 않았으면 그 실행은 무효**(통과가 아님, 만료 확인 부족)이다. 접근 토큰 만료 확인도 같은 파일의 `exp` 로 한다. 짧은 시간 안의 재사용은 서버가 용인하므로 60초 이상 기다리지 않은 (나)는 판정 무효. 구현자가 정한 완화 방식은 Q65 메모·`progress.md` 에서 읽는다 |
| B23 | **logcat 청결**: 위 B16~B22 전 구간의 logcat(앱 패키지·`flutter` 태그·`AndroidRuntime`)에 다음이 **0건**이다: `FATAL EXCEPTION`, `Unhandled Exception`, `SQLITE_BUSY`, `database is locked`, `SQLiteDatabaseLockedException`, `ANR in io.github.ppnavillera.halilapp`, `refresh_token_already_used`, `Invalid Refresh Token`. (네트워크가 끊긴 동안의 `ClientException`·`AuthRetryableFetchException` 처럼 **잡혀서 표지·재시도로 이어진** 로그는 세지 않는다. 평가자는 패턴 목록을 스크립트 머리에 적고 걸린 줄의 앞뒤를 읽어 판단한다) | 계약 | 자동+직접 | 예외 | a+b | `logcat -c` 로 시작해 판정 직전에 덤프한다 |
| B24 | **주기 작업 등록**: 로그인한 뒤 `dumpsys jobscheduler` 에 이 앱의 WorkManager 작업이 **하나** 있다(앱을 두 번 열어도 하나). 로그아웃 상태·새로 설치한 로그인 전 상태에서는 등록이 없다(`pm clear` 후 로그인 화면에서 확인). 간격은 `policies.dart` 상수와 같다 | Q65 (1), H7 | 자동 | 정상 | b | 로그아웃 때 취소하는 것은 4단계(Q17)라 이번에 보지 않는다 |
| **웹·회귀** | | | | | | |
| B25 | **웹 U1 E2E (P5)**: 한 탭의 REST 요청을 막은 채, 사용자 토큰 REST 로 그 할 일의 제목을 고쳐 version 을 올리고, 탭에서 `{제목} 수정` → 같은 필드를 다른 값으로 저장, 막은 것을 푼다 → 서버 값이 남고 `동기화 안내` 줄에 「다른 기기에서 바뀜」이 보이며 `동기화 오류` 줄은 없다(00 §8.3 U1). 같은 값이면 안내가 없다 | 00 §8.3, sync-contract U1, Q60 | 자동 | 정상 | a | 스프린트 3 의 삭제 충돌 E2E 와 같은 방식. 임시 UI(Q61)라 통과 근거는 U1 단위 테스트와 이 E2E 의 서버 값·안내 줄이다 |
| B26 | **회귀**: `bash harness/checks/run-all.sh` 종료 코드 0(안드로이드 스크립트는 환경 변수가 없으면 `SKIP` 한 줄 + exit 0 이고 **SKIP 은 통과 근거가 아니다**), 브라우저를 띄우는 모든 검사에서 **페이지 예외 0**, 대기 제한(`SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 5000, `STEP_LIMIT` 20000, 로컬 먼저 3000) 유지. 평가자가 갱신한 `sprint-1T.sh` A31·`sprint-2.sh` A42 포함 | criteria.md §1 | 자동 | 정상 | a+b | 기준선은 H0 복구 뒤 다시 잰다 |
| **`integration_test`·기록** | | | | | | |
| B27 | `app/integration_test/` 에 파일이 있고 계약 단계 9 의 실행 명령으로 에뮬레이터에서 통과한다. 접근성 이름만으로 조작한다. **G3b 결과(앱이 지워지는지, 데이터가 남는지)를 `progress.md` 에 적었고 설계가 그에 맞다**(지워지면 시나리오가 각각 혼자 끝남) | B-flutter §5.2, sync-contract §1.2 | 자동+직접 | 정상 | a+b | **통과 근거가 아니다**(판정은 B16~B22 의 평가자 `adb` 조작). H9(검사용 계정이 apk 에 들어가는 것) 허락이 없으면 범위가 줄어든다. 평가자는 먼저 이 명령을 돌려 앱이 지워지는지 직접 확인하고, 그 뒤 자기 스크립트에서 `adb install -r` 과 `pm clear` 후 다시 로그인한다 |
| B28 | 명세 추적: 아래 「명세 추적」 표의 모든 줄에 단위 테스트가 있고, 새 테스트 이름에 §(와 임시면 질문 번호)가 있다 | CLAUDE.md §4 | 자동+직접 | 정상 | a+b | |
| B29 | 기록: 커밋 제목이 Conventional Commits(`타입(3B 또는 3C): …`, 숫자 없음), `progress.md` 에 단계별 게이트 G1·G2·G3a·G3b·G4·G5 결과·DB 경로·완화 방식·`integration_test` 명령·임시 처리 목록이 있다. Q68~Q73 이 `open-questions.md` 에 있다 | CLAUDE.md §5·§9 | 자동+직접 | 정상 | a+b | 「고치기 전 실패를 확인했다」 주장은 실제로 한 것만 |
| B30 | 임시 처리 구현 확인: 아래 「임시 처리 표시」 표의 임시 갈래마다 코드와 테스트가 있고 질문 번호 주석이 달려 있다 | CLAUDE.md §2 | 자동+직접 | 정상 | a+b | |
| D1 | 임시 화면(수정 대화상자·`저장 오류` 줄)을 웹 폭 390·800·1280 와 에뮬레이터 화면에서 찍어 겹침·잘림·넘침이 없다 | criteria.md ⑤ | 직접 | 디자인 | a | 문구·위치는 Q61 임시 |
| D2 | `background_pull.dart`·`connectivity_android.dart`·`open_database.dart` 를 읽어 00 §8.1 의 갈래(구독 안 함·보내기 안 함)와 같은 분기를 복사한 곳이 없다 | 00 §8.1 | 직접 | 코드 | a+b | |

## 임시 처리 표시

아래 기준은 임시 처리(Q65·Q68~Q73)에 기대는 부분이 있다. **임시인 부분은 계약대로 구현됐는지만 판정하고, ITEM 통과의 명세 근거로 세지 않으며 평가 결과 「확인 필요」에 적는다.** 명세 근거가 있는 부분은 정상 판정한다.

| 기준 | 질문 | 명세 근거가 있는 부분 | 임시인 부분 |
|---|---|---|---|
| B8·B9·B17 | Q31·Q68 | 00 §8.1 「네트워크 복구」는 안드로이드 당겨오는 때다 | 복구를 `none` → 연결됨 전환으로 보는 정의, 첫 값은 복구 아님, 서버 도달이 아닌 연결 상태만 본다 |
| B13·B20·B21·B24 | Q65·Q69 | 00 §8.1 「주기 작업(백그라운드)」 은 당겨오는 때다, ITEM-109 | **주기 작업이 보내기를 하지 않는다**(판단 2), 간격(15분 상수), 고유 이름, 등록 정책(`keep`, 세션 있을 때만) |
| B10·B11·B12 | Q65·Q71 | (명세 없음 — 파일 DB 두 곳에서 열기) | WAL·busy timeout 값, 앞으로 올 때 새로고침 |
| B22 | Q70 | 00 §6 세션·갱신 토큰 | 경합 완화 방식 전부(구현자가 정함) |
| B15·B18·B19 | Q72 | B-flutter §4.3 「로컬 DB 우선」, 00 §8.1 쓰기 | 만료된 접근 토큰+네트워크 없음의 첫 화면 정책 |
| B14·D1 | Q61·Q73 | 00 §8.1 쓰기(`updateTask` 로 로컬 먼저), 00 §8.3 | 대화상자 문구·위치·이름, 같은 제목·공백 제목 처리 |
| B16 | Q61 | 00 §8.1 쓰기, B-flutter §4.3 | 화면 요소(수정 대화상자) |
| B25 | Q60·Q61 | 00 §8.3 U1(서버 값 + 안내) | 「같은 값이면 안내 없음」(Q60), 임시 UI |
| B27 | — | B-flutter §5.2 | 범위(앱이 지워지면 PHASE 없음) |

## 명세 추적

> 이번 스프린트 § 의 예시·표·경계값과 그것을 덮을 테스트. 테스트 파일은 구현자가 정한 이름으로 `progress.md` 에 적는다(아래는 예정). 값은 명세에서 그대로 가져온다.

| § | 예시·표·경계값 | 테스트 파일(예정) | 정책 값이면 `policies.dart` 상수 |
|---|---|---|---|
| 00 §8.1 표 「당겨오는 때」(안드로이드 열) | 「앱 시작, 앞으로 올 때, 구독 신호, 주기 작업(백그라운드), 네트워크 복구」 다섯 때 모두 당겨오기가 불린다 | `test/data/sync/pull_triggers_test.dart`(기존에 있으면 재사용·보강), `background_pull_test.dart` | — |
| 00 §8.1 「네트워크 복구」 | 연결 없음 → 연결됨 전환일 때만 복구 1회. 첫 값·`wifi`↔`mobile` 전환·`연결됨 → 없음`은 복구 아님. 오류는 삼킴 | `test/platform/connectivity/recovery_events_test.dart` (VM·Chrome) | — |
| 00 §8.1 쓰기(안드로이드) | 로컬에 먼저 쓰고 대기열에 넣는다(`updateTask`), 오프라인에서도 화면에 바로 | `test/features/task_list/edit_dialog_test.dart`, 기존 `rpc_queue_test`·`inbox_screen_test` | — |
| 00 §8.1 「주기 작업(백그라운드)」 | 세션 있음 → 당겨오기 1번(구독·보내기 없음), 세션 없음 → 아무것도 안 함, 오류 → 예외 없음·다음 주기 | `test/data/sync/background_pull_test.dart` | `backgroundSyncPeriodMinutes` (새로 정함, Q65) |
| 00 §8.1 「앱이 앞에 있는 동안만」(구독) | 주기 작업은 구독하지 않는다 | `background_pull_test.dart` | — |
| B-flutter §4.3 | 로컬 DB 우선: 끊긴 채 콜드 스타트 → 받은편지함 | `test/app/offline_cold_start_test.dart` | — |
| 00 §8.3 U1 | 같은 필드 동시 수정 → 서버 값 + 안내 (E2E 한 줄) | `sprint-3B.mjs`(평가자), 스프린트 3 단위 테스트 그대로 | — |
| Q65·Q71 | WAL, busy timeout, 두 연결 동시 쓰기, 앞으로 올 때 다시 읽기 | `test/data/local/sqlite_concurrency_test.dart`, `test/app/resume_refresh_test.dart` | `sqliteBusyTimeoutMs` (새로 정함, Q71) |

## 동기화 영향

- 이번 스프린트에서 쓰는 테이블/열(00 §2 와 같은가): **같다.** 로컬 DB 구조·서버 스키마는 바뀌지 않는다. 같은 파일을 여는 연결 설정(WAL·busy timeout)만 더한다. 명세에 없는 필드·테이블을 더하지 않는다.
- 이번 스프린트에 시작하는 `harness/sync-contract.md` 시나리오: **SC-A1·SC-A2·SC-A3**(안드로이드, 시작 3B). 이미 통과한 S1~S5·U1~U7 은 회귀(스프린트 3 단위 테스트 U1~U4 포함, B25 가 웹에서 U1 을 한 줄 더 본다).
- 명세에 없거나 모순인 것(`docs/open-questions.md`, 임시 처리로 진행): **Q65**(구현 메모만 덧붙임), **Q68** 복구 신호 정의, **Q69** 주기 작업이 보내지 않는 것(Q65 (2) 와 어긋남), **Q70** 갱신 토큰 경합 완화, **Q71** SQLite 동시 접근과 화면 갱신, **Q72** 오프라인 콜드 스타트(만료 토큰), **Q73** 수정 대화상자 빈 값·같은 값 처리. 이미 열려 있는 것 중 걸리는 것: **Q31**(안드로이드 부분이 이번에 해결됨), **Q61**(임시 수정 대화상자 추가), **Q17**(로그아웃, 4단계).

## 회귀 확인

- `harness/checks/run-all.sh` 로 이전 스프린트 전체(0·0-web·0-android·1·1T·2·3·sync-acceptance)를 다시 실행합니다. 새 `sprint-3B.sh`·`sprint-3B.mjs` 는 함께 돌고 `sprint-3B-android.sh` 는 `SPRINT3B_ANDROID=1` 이 없으면 `SKIP` 한 줄 + exit 0 입니다. **SKIP 은 통과 근거가 아니다.**
- **criteria.md §1**: `run-all.sh` exit 0, 어느 E2E 에서도 페이지 예외 1건이라도 나면 실패, 대기 제한(5000·5000·20000·3000) 유지.
- **평가자가 갱신할 스크립트(검수 때)** — 생성자가 `pubspec.yaml`·`pubspec.lock`·`app/android/` 를 바꾸므로 아래 검사가 의도된 변경으로 걸린다. 고치는 것은 평가자이고, 느슨하게 고쳐 통과시키지 않는다(허용은 계약 단계 1 의 패키지 이름만).
  1. **`sprint-1T.sh` A31**: 비교가 `BASE(8bdef9f)..HEAD` 의 `pubspec.yaml` diff 라 새 패키지에 **걸린다.** 허용 목록(`flutter_riverpod`·`drift_dev`·`build_runner`·`rrule`)에 `workmanager`·`connectivity_plus`·`integration_test` 를 더하고(H4 허락 시 `http`), 금지 목록에서 **`connectivity_plus` 를 뺀다**(CLAUDE.md §8 허락). 주의: 추출 정규식(`^\+[[:space:]]+[a-z_]+:`)이 `integration_test` 아래의 `sdk: flutter` 줄도 패키지로 읽으므로 그 줄은 제외해야 한다. `outside_plat`(lib 밖 플랫폼 분기 0)는 그대로 지켜야 하는 검사다.
  2. **`sprint-2.sh` A42**: 작업 폴더의 `pubspec.yaml` 을 스프린트 2 기준 커밋(`a9689c6`)과 비교하므로 `dependencies` 추가 0 이 깨진다. 허용: `dependencies` 에 `workmanager`·`connectivity_plus`, `dev_dependencies` 에 `rrule`·`integration_test`. 나머지(금지 패키지·`intl` 직접·비밀값·새 env)는 그대로.
  3. **`sprint-3.sh` A1·A4**: 비교 범위가 **고정 커밋 범위**(`3fb5fed..cb4f2a1`, `BASE..END`)라 3B 의 `pubspec` 변경에 걸리지 않는다(스크립트에서 `HEAD` 비교 없음을 확인함). 평가자가 실행으로 확인한다.
  4. **`sprint-0.sh` A10**: 소스 매니페스트를 BASE 와 비교한다. 이 계약은 매니페스트를 바꾸지 않는다(B7). 바뀌면 평가자가 A10 을 갱신하고 평가 결과에 적는다.
  5. **`sprint-1T.sh` A29**: `lib/dev` 변경 0 비교. 이번에 `lib/dev` 를 바꾸지 않는다.
  6. **`sprint-0-android.sh`**: 이미 `SPRINT0_ANDROID=1` 일 때만 돈다. 앱 첫 화면이 3B 에서 바뀌지 않으므로 그대로.
- `sprint-1T.mjs`·`sync-acceptance.mjs`·`sprint-3.mjs`: 조작이 정확한 이름 일치(`exact`)라 행마다 `{제목} 수정` 버튼이 늘어도 그대로일 것으로 본다(평가자가 실행으로 확인). 인박스 화면 테스트(`inbox_screen_test`)의 기존 본문을 바꾸게 되면 `progress.md` 에 적는다.

## 평가자 확인 절차 (스크립트 이름)

- `harness/checks/sprint-3B.sh` (정적·단위·범위): B1~B7, B8~B15 와 B28~B30 의 테스트 집계(JSON 보고에서 기준별), 허용 경로·패키지·락 파일 비교, 웹 빌드 산출물 문자열 검사(B4), 마이그레이션·`supabase/` 불변.
- `harness/checks/sprint-3B.mjs` (웹, `./init.sh --test` 앱): B25 웹 U1 E2E 와 전 구간 페이지 예외 0(`FAIL PE`), 수정 대화상자가 웹에서 보이는지.
- `harness/checks/sprint-3B-android.sh` (에뮬레이터 `adb`, `SPRINT3B_ANDROID=1`): 맨 앞에서 「환경 확인과 중단 조건」 E0~E7, `adb install -r` 로 방금 만든 디버그 apk 를 올리고 `pm clear` 와 UI 로 다시 로그인한 뒤 B16~B24. 판정은 평가자의 `adb`·uiautomator(`content-desc`, `input text`)·`run-as`(`-wal`·`-shm` 포함 복사)·`logcat`·`dumpsys jobscheduler`·`cmd jobscheduler run -f`·`cmd connectivity airplane-mode`. 사용자 토큰(service role 키 아님)으로 서버를 REST 로 확인하고 검사 데이터는 제목에 실행 시각을 붙여 끝에 R6 `purge_tasks(p_skip_trash)` 로 지운다.
- **`integration_test` 를 돌릴 때(B27)**: 순서를 지킨다. (1) 실행 전 `pm list packages`·`run-as` 로 앱·로컬 DB 유무를 기록한다. (2) 계약 단계 9 의 명령을 돌린다. (3) 실행 후 같은 확인을 해서 **앱이 지워졌는지·데이터가 남았는지**를 판정한다(생성자의 G3b 기록과 대조). (4) **그 뒤에** B16~B24 스크립트를 돌린다(스크립트가 새로 설치하고 `pm clear` 한다). 반대 순서로 돌리면 평가자의 로그인·데이터가 지워진다.
- 직접: D1·D2. 스크립트 파일은 평가자가 쓴다(생성자는 만들지 않는다).

## 서버 변경 필요 여부

**필요 없다.** 이번에 서버가 하는 일은 기존 REST 읽기·쓰기·인증 갱신뿐이다(스프린트 3 의 원격 대응 그대로). 주기 작업은 `fetchChanges` 로 읽기만 하고(판단 2) 새 RPC·테이블·열이 없다. 마이그레이션 파일 이름도 없다. **예외**: H3(검사용 JWT 만료 시간)는 대시보드 설정이라 사람이 하는 일이며 마이그레이션이 아니다. 구현 중 서버 변경이 꼭 필요해지면 **멈추고 사람에게 알린다**(새 파일 `supabase/migrations/20261130…_<이름>.sql` 로만, `db-push-test.sh`(guard → 사람 확인 → 검사용 프로젝트 반영 → `db-test-remote.sh`)로만 반영, 시연용 프로젝트는 사람이 직접).

## 평가자 수정 요청
- (evaluator가 작성)

## 협상 기록 (최대 2회)
| 회차 | 요청 | 반영 |
|------|-----|-----|
| 1 | (generator 2026-11-29, 제안 후 같은 날 자체 점검으로 보강: B1 에 계약 파일 경로, G2 를 강제 실행 동작 확인으로, 화면 시간 대신 DB 복사본·복구 표지, 갱신 토큰 해시 비교·60초 대기, `integration_test` 계정 전달 방식, `setup` 람다) 제안. 스프린트 3 의 「3B 계약으로 넘길 것」 1~9 와 평가자 차단 1~3·R6·P5 를 단계 1~9·기준 B1~B30·환경 확인 E0~E7 로 옮김. 사람 결정 H0~H9 는 위 표. 판단 2(주기 작업은 당겨오기만)와 판단 4(독립 엔진 사이 `watch` 알림 없음 → 앞으로 올 때 다시 읽기)는 이 계약이 새로 정한 해석이라 평가자 검토를 요청 | |
