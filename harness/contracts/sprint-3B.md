# 스프린트 3B 계약

- 상태: **승인** (evaluator 2회차, 2026-11-29 — 차단 없음. 확정 해석·권장 P1~P6 은 맨 아래 「평가자 검토 › 2회차」)
- 이전 상태: 제안(2회차) (generator, 2026-11-29 — 평가자 1회차 수정 요청을 반영) ← 수정 요청 (evaluator 1회차, 2026-11-29, `b0e2483`) ← 제안 (generator, 1회차, 사람 결정 H1~H9 반영)
- 제안 때 HEAD: `5d1629d` (변경 범위 검사의 비교 기준 BASE)
- 대상 항목: **ITEM-107, ITEM-108** (2개). 새 ITEM 없음.
  107 (안드로이드) 비행기 모드 편집·복구 / 108 (안드로이드) 끊긴 채 앱을 껐다 켜도 대기열 유지
- **ITEM-109(주기 동기화 작업, workmanager)는 스프린트 `3C` 로 나눴다**(사람 결정 H1, 2026-11-29). `features.json` ITEM-109 의 `sprint` 를 `3C` 로 바꾼 것과 `progress.md` 순서 표의 3C 줄은 사람이 고쳤고 커밋 `0baa0f8` 에 들어갔다. 109 쪽 내용은 맨 아래 「3C 계약으로 넘길 것」에 보존한다.
- 작성: generator / 검토: evaluator
- 합격 조건: `harness/sync-contract.md` §1.2 **A1~A3**(이 계약에서는 `SC-A1~SC-A3` 로 부른다. 계약 기준 번호 `B…` 와 겹치지 않게). 이미 통과한 S1~S5·U1~U7 은 회귀. 스프린트 3 이 만든 데이터 층(로컬 DB, 쓰기 대기열, 충돌 처리, 웹 보내기 잠금 `SendLock`, 메모리 DB 폴백)은 **다시 만들지 않고** 안드로이드에서 넓히는 부분만 한다.
- 스프린트 3(`3A`)은 통과했다(2026-11-20, 평가 `harness/evaluations/sprint-3.md`). 그 계약의 「3B 계약으로 넘길 것」 1~9번과 평가자 차단 1~3·R6·P5 중 107·108 에 해당하는 것은 이 계약이, 109 에 해당하는 것은 「3C 계약으로 넘길 것」이 이어받는다.

## 1회차 수정 요청 반영표 (평가자 2회차 대조용)

기준 번호(B1~B21, D1·D2)는 1회차와 같다. 바뀐 곳은 문장이다. 새로 생긴 이름은 게이트 G6(계정 값 임시 파일 삭제 시점)뿐이다.

| 1회차 지적 | 이 계약에서 | 처리 |
|---|---|---|
| 차단 1 복구 표지 출력 방식 | 단계 2 의 6번 | 반영: `debugPrint`, `log`·`print` 금지 |
| 차단 2 T0 이름 해석·재시도 조항 | 「시각과 로그 수집 규칙」 T0, B13·B14 | 반영: 호스트 **이름**으로 `nc -z` 첫 성공. 「한 번 더 돈다」 삭제 → 넘으면 FAIL, 시간·logcat 을 artifacts 에 |
| 차단 3 시계 하나·logcat 연속·순서 조건 | 「시각과 로그 수집 규칙」, B13 (다), B15 | 반영: 모든 시각 기기 시계, logcat 백그라운드 연속 수집, 표지↔행 순서는 기록만 |
| 차단 4 기기에서 대기열 순서 | B12, B13 (가) | 반영: 같은 할 일 두 번 수정, 서버 값 = 값2·version +2, 값2 다음 값1 이 보이면 FAIL |
| 차단 5 첫 값 규칙과 끊긴 채 콜드 스타트 | 단계 2 의 5번, G4, B8, B14, 임시 처리 표 | 반영: 구독을 먼저 걸고 `checkConnectivity()` 로 첫 값을 채움(두 갈래 모두에서 맞게), G4 는 이 방식이 맞는지 정하는 게이트, B8 경우 추가, B14 에 복구 표지, 임시 처리 표 B11·B14 줄에 Q68 |
| 차단 6 H9 빌드 직후 삭제·실행 로그 | 단계 5 의 15번 (나)(마), 게이트 G6, B18 | 반영: 빌드 완료/설치 줄을 보면 바로 삭제(`trap` 보조), 못 잡으면 멈추고 묻기. 실행 로그의 계정 값 일치 **줄 수만** 세고 0 이 아니면 로그 삭제 |
| 차단 7 재시작 대기열 항목 종류 | B14, 단계 4 의 12-1번, 명세 추적 00 §8.1 쓰기 줄 | 반영 (가): 끊긴 동안 다른 할 일 삭제(`trash_tasks`) 포함, 단위 테스트 「파일 DB 를 닫았다 다시 열어도 `update_row`·`rpc`·`trash_tasks` 가 순서대로 남음」 |
| 차단 8 3C 로 넘길 세부 | 「3C 계약으로 넘길 것」 머리말·4·5·6·8번 | 반영: 옛 B19·B20·B22·B24 세부와 「`deec2de` 원문을 같이 읽고 다르면 원문(보내기 부분 제외)을 따른다」 |
| R1 `sprint-3.sh` 단위 집계 | 단계 3 의 9번, 「회귀 확인」 7 | 반영 |
| R2 E5 측정 위치 | E5 | 반영 |
| R3 환경 값 | E1·E4, 「알려진 위험」 | 반영: 22Gi, `en_US` 확인됨 |
| R4 토큰 유효 근거 | B14 | 반영 |
| R5 B1 제외 범위·낡은 문장 | 머리말, B1 비고 | 반영 |
| R6 B12 (가) 시간 정의·DB 경로 | B12 (가), E8, 단계 6 의 20번 | 반영 |
| R7 접근성 이름 목록 | 단계 3 의 8번, B12 | 반영 |
| R8 빌드 캐시의 계정 값 | 단계 5 의 15번 (다), B18 | 반영 |
| R9 VM 테스트에서 플러그인 안 부르기 | 단계 2 의 5번 | 반영: 연결 상태 원천을 주입 |
| R10 원격 플래그 문자열 | — | 평가자 몫(메모) |

## 사람 결정 반영 (2026-11-29)

| # | 질문 | 사람 결정 | 이 계약에서 |
|---|---|---|---|
| H0 | 검사용 Supabase 프로젝트 일시정지(DNS NXDOMAIN, `run-all.sh` 종료 코드 1) | **사람에게 다시 알림.** 계약은 그대로 두고 구현·검수 시작 전 E0 에서 확인 | 「환경 확인과 중단 조건」 E0. 접속이 안 되면 구현·검수를 시작하지 않는다. 기준선은 복구 뒤 다시 잰다(계약 때 로그 `harness/checks/artifacts/sprint-3B-contract-baseline-runall.log`) |
| H1 | 스프린트 크기 | **3B(ITEM-107·108) / 3C(ITEM-109) 로 나눔.** 분리선은 옛 단계 5 와 6 사이 | 단계 1~6 이 3B. 옛 단계 6~8(SQLite WAL·busy timeout, 백그라운드 진입점·주기 작업, 3C 점검)과 반 b 기준, 109 전용 게이트 G2·G3a, `workmanager` 는 이 계약의 기준에서 뺐다 → 「3C 계약으로 넘길 것」 |
| H2 | 주기 작업이 보내기도 하나 | **당겨오기만** | 3C 로 넘김(옛 판단 2 그대로) |
| H3 | 검사용 JWT 만료 300초 | **필요한 스프린트의 검수 직전에 사람이 바꾸고 끝나면 3600초로 되돌림** | **3B 에는 필요 없다.** 접근 토큰 만료가 필요한 기준(옛 B19 오프라인 콜드 스타트·만료 토큰, 옛 B22 갱신 토큰 경합)을 모두 3C 로 넘겼다(아래 판단 3). 3B 에는 같은 동작을 위젯 테스트(B11)로만 둔다 |
| H4 | `http` 를 `dev_dependencies` 로 | 사람 답 없음 → **기본안: 하지 않음**(기존 `// ignore: depend_on_referenced_packages` 유지) | 단계 1 |
| H5 | 환경 때문에 나온 「확인 불가」가 3회 실패 한도에 드는가 | 사람 답 없음 → **기본안(권장): 들지 않는다. 단 「사람 확인 필요」로 남긴다** | 「환경 확인과 중단 조건」. 평가자는 그런 회차를 평가 결과 「확인 필요」에 적고 사람이 정한다 |
| H6 | 에뮬레이터 `/data` 여유·영어 자판 | 사람 답 없음 → **기본안: 평가자가 E 단계(E3·E4)에서 확인** | 「환경 확인과 중단 조건」 |
| H7 | 주기 작업 간격 | 사람 답 없음 → **기본안: 15분** | 3C 로 넘김 |
| H8 | 디버그 전용 일회성 작업 시작 수단 | 사람 답 없음 → **기본안: 3C 의 G2 결과가 나쁠 때만 다시 묻기** | 3C 로 넘김 |
| H9 | `integration_test` 디버그 apk 에 검사용 계정 이메일·비밀번호 | **허락.** 단 저장소 밖 임시 파일은 빌드 직후 지우고, 계정 값이 든 apk 는 커밋·공유하지 않는다. 값을 명령 줄·로그·커밋에 적지 않는다 | 단계 5(실행 절차·`app/build` 가 git 제외인지 확인하는 절차), B18 |

## 판단이 필요한 것

**막힘은 H0 하나이고(위 표), 아래는 이 계약의 판단이다.**

1. **3B 에 넣는 패키지는 `connectivity_plus`·`integration_test` 둘이다.** `workmanager` 는 109 만 쓰므로 3C 에서 넣는다(쓰지 않는 패키지를 먼저 넣지 않는다). 그 밖의 패키지는 넣기 전에 사람에게 묻고 멈춘다.
2. **네트워크 복구 신호는 `connectivity_plus` 로 구현한다**(사용자 결정 2026-11-17 허락, CLAUDE.md §8). 따라서 Q31 의 안드로이드 부분과 Q65 (3)이 풀리고, 「보류 쓰기가 없는 복구」도 **통과 기준(B13)**이다. 복구는 「`none` → 연결됨」 전환 한 가지로 정의한다. 첫 값은 구독을 시작할 때의 현재 상태(조회로 채움)이고 그 자체는 복구가 아니다 — 그래서 끊긴 채 켠 앱이 처음 연결되는 것은 복구 1회다(단계 2 의 5번). 이 신호는 **연결 상태이지 서버 도달이 아니다**(Q68).
3. **접근 토큰 만료가 필요한 에뮬레이터 기준은 3C 로 보낸다(H3 판단).** ITEM-108 의 steps 는 「끊고 고침 → 완전 종료 → 다시 엶 → 복구 뒤 올라감」이고 토큰 만료를 요구하지 않는다. 짧은 오프라인(만료 시간 3600초 안)에서는 접근 토큰이 유효하므로 108 은 만료 없이 판정된다(B14). 「끊긴 채 만료 토큰으로 콜드 스타트」(Q72)는 3C 의 갱신 토큰 경합 검사와 **같은 기다림**(만료까지)으로 만들 수 있어 그쪽에 모으면 사람이 JWT 설정을 한 번만 바꾼다. 3B 에서는 같은 규칙을 위젯 테스트 B11(갱신이 네트워크 오류로 실패해도 받은편지함)로 확인하고, 구현자 게이트 G5 는 토큰이 유효한 콜드 스타트만 본다. 3B 의 검수에서는 **JWT 300초 요청이 없다.**
4. **`integration_test` 는 3B 에 둔다(107 흐름).** sync-contract §1.2 가 안드로이드 시나리오의 수단으로 `app/integration_test/` 를 적었고 B-flutter §5.2 가 흐름 시험을 에뮬레이터에서 하라고 한다. 107 의 「로그인 → 할 일 → 수정 대화상자로 고침 → 로컬 반영」은 앱 한 번 실행 안에서 끝나므로 3B 에서 쓸 수 있다. 앱이 끝날 때 지워지는지(G3b)도 3B 에서 먼저 알아 두면 3C 가 그 결과를 쓴다. 백그라운드 진입점을 기기에서 직접 부르는 시나리오(옛 범위 (나))는 3C 로 넘긴다.
5. **서버(`supabase/`)는 바꾸지 않는다.** 이유는 맨 아래 「서버 변경 필요 여부」.
6. **평가자가 안드로이드 검사를 못 할 때**: 「확인 불가」는 통과가 아니다(sync-contract §1.2). 중단 조건과 처리는 「환경 확인과 중단 조건」.

## 넘겨받은 것 반영표

| 스프린트 3 에서 넘어온 것 | 이 계약(3B) | 3C 로 |
|---|---|---|
| 넘길 것 1 범위·산출물 | 수정 대화상자, `connectivity_plus`, `integration_test`, 껐다 켜기. 「껐다 켜도 대기열(`update_row`·`rpc` 에서도)」은 화면에서 만들 수 있는 `update_row`·`trash_tasks` 를 기기(B14)에서, `rpc` 는 화면에서 부를 곳이 없어 단위 테스트(단계 4 의 12-1번)로 본다 | WAL·busy timeout, `workmanager` 주기 당겨오기·백그라운드 진입점 |
| 차단 1 (ITEM-109 판정) | — | 전부 (옛 B20~B22) |
| 차단 2 (재는 시작점) | B12·B13·B14 비고(서버 도달 확인 시각부터). 「보류 쓰기 없는 복구」는 통과 기준 | — |
| 차단 3 (판정 수단·`integration_test`) | 평가자 `adb` 직접 조작(B12~B15), G3b·B18 `PHASE` 사이 앱 데이터 확인 | 백그라운드 쪽 `integration_test` |
| R6 호스트 여유 공간 | 「환경 확인과 중단 조건」 E1·E3 | 같은 조건 |
| P5 웹 U1 E2E | B16 | — |
| 평가 권장: `connectivity_web.dart` 위치 | 단계 2 | — |
| 평가 권장: `ignore: depend_on_referenced_packages` | H4 기본안(유지) | — |
| 평가 권장: `auth_errors_test` 인자 없는 `authErrorCodeOf()` | 단계 3 | — |
| 평가 권장: 안내 줄 사라짐(Q61)·문구 중복·P2 | 다루지 않음(사용자 지시) | — |

## 기준 번호 대응표 (옛 → 새)

같은 날 먼저 커밋한 제안본(`deec2de`, 107~109 한 계약)의 번호와 이 계약의 번호다. 「3C」는 이 계약에서 빠지고 「3C 계약으로 넘길 것」에 보존된 것이다.

| 옛 | 새 | 옛 | 새 | 옛 | 새 |
|---|---|---|---|---|---|
| B1~B7 | B1~B7 (범위는 3B 로 좁힘) | B14 | B10 | B21 | 3C |
| B8 | B8 | B15 | B11 | B22 | 3C |
| B9 | B9 | B16 | B12 | B23 | B15 (3B 구간만, 3C 는 자기 구간) |
| B10 | 3C | B17 | B13 | B24 | 3C |
| B11 | 3C | B18 | B14 | B25 | B16 |
| B12 | 3C | B19 | 3C | B26 | B17 |
| B13 | 3C | B20 | 3C | B27 | B18 (3B 범위) |
| B28·B29·B30 | B19·B20·B21 | D1·D2 | D1·D2 (D2 는 3B 파일만) | | |

게이트: G1·G4·G5·G3b 는 3B 에 남는다(G3b 는 단계 5 로 옮김). 2회차에 G6(계정 값 임시 파일을 빌드 완료 줄 직후 지움)을 더했다. **G2(강제 실행)·G3a(동시 쓰기)는 3C.** 단계: 옛 1~4 → 새 1~4(옛 단계 4 의 14번 「앞으로 올 때 다시 읽기」는 다른 엔진의 쓰기 때문에만 필요해 3C), 옛 9 → 새 5(107 범위), 옛 5 → 새 6(마무리), 옛 6~8 → 3C.

## 시작 전 조건 / 사람이 해야 하는 일

값은 계약·로그·커밋에 적지 않는다. **G0: `bash harness/checks/guard.sh` 통과**, E0(검사용 프로젝트 접속, H0). 서버에는 쓰지 않는다. `db-push-test.sh`·`db-test-remote.sh` 를 쓰지 않는다. 사람이 하지 않는 일: 시연용 프로젝트 반영, 인증 설정(JWT 만료 변경은 3C), Playwright 설치(이미 됨).

## 이번 스프린트에서 만드는 것

구현은 **번호 순서대로** 나눠 한다. 각 단계 끝에 `flutter analyze`(경고 0)와 `flutter test`(VM)를 통과시키고 커밋한다(CLAUDE.md §5). `lib/core/` 는 바꾸지 않는다(새 상수가 필요하면 `policies.dart` 만). **단계 6 이 끝나면 평가 가능 상태**다.

**공통 약속 (아래 단계에 다시 적지 않는다)**
- `lib/data/sync/` 는 시계·타이머를 직접 읽지 않는다. `Clock`·`Scheduler` 를 주입받는다(`sprint-1T.sh` A24). 새 동기화 관련 테스트는 가짜 원격·가짜 시계로 **실제로 기다리지 않고** 돈다.
- 정책 값(시간·크기)은 `lib/data`·`lib/platform`·`lib/app`·`lib/features` 에 숫자로 다시 적지 않는다(`sprint-1T.sh` A11). 새 값이 필요하면 `policies.dart` 에 (새로 정함)·질문 번호 주석과 함께 상수로 둔다(3B 는 새 상수가 없을 것으로 본다).
- **플랫폼 분리**: `connectivity_plus`·`dart:io` 를 `lib/data`·`lib/features`·`lib/app` 에 가져오지 않는다(`sprint-1T.sh` A31 의 `outside_plat`: `lib/platform/`·`lib/dev/` 밖에서 `kIsWeb`·`defaultTargetPlatform`·`dart:js_interop`·`dart:io`·`dart:html` 0). 안드로이드 전용 코드는 `lib/platform/connectivity/` 의 조건부 내보내기 뒤에 둔다.
- **소스 매니페스트는 건드리지 않는다**: `app/android/app/src/main/AndroidManifest.xml` 의 권한·receiver·service·activity 속성은 `sprint-0.sh` A10 이 BASE 와 비교한다. 플러그인이 병합하는 권한(`connectivity_plus` 의 `ACCESS_NETWORK_STATE`)은 빌드 산출물에만 들어간다. 꼭 바꿔야 하면 멈추고 알린다.
- 테스트 이름에 § 번호를 넣는다(CLAUDE.md §4). 임시 처리는 질문 번호(`Q68` 등)도 단다. 테스트할 위젯에 `Semantics(label: …)`.
- 로그에 제목·이메일·토큰 같은 사용자 데이터를 쓰지 않는다. 이번에 더하는 로그는 복구 표지 고정 문구 하나뿐이다.

### 단계 1 — 패키지·빌드 준비 (`build(3B)`)

1. `pubspec.yaml` 에 `connectivity_plus`(dependencies), `integration_test`(`dev_dependencies`, `sdk: flutter`)를 넣는다. `workmanager` 는 넣지 않는다(3C). `http` 는 옮기지 않는다(H4 기본안). 안드로이드 빌드가 요구하는 gradle 설정만 `app/android/` 에서 바꾼다(소스 매니페스트 제외).
2. **게이트 G1**: `flutter analyze` 0, `flutter build apk --debug --dart-define-from-file=.env.test` 성공, `flutter build web --dart-define-from-file=.env.test` 성공, `pubspec.lock` 에서 **drift·sqlite3 버전이 그대로**이다(바뀌면 `app/tool/build_web_db_assets.sh` 를 다시 돌려야 하므로 멈추고 알린다, CLAUDE.md §8). 실패하면 중단한다.
3. 커밋: `build(3B): 연결 감지와 통합 테스트 패키지 추가`. 본문에 이름·버전·`pubspec.lock` 변경 요지.

### 단계 2 — 안드로이드 네트워크 복구 신호 (ITEM-107 (복구), Q31, Q68)

4. `lib/platform/connectivity/` 를 `{connectivity.dart(조건부 내보내기), connectivity_stub.dart, web/connectivity_web.dart, android/connectivity_android.dart}` 로 정리한다(웹 전용 코드를 `web/` 폴더에 둔다는 스프린트 3 규칙. 이 폴더를 이번에 만지므로 `refactor(3B)` 한 커밋으로 `git mv` 만). 평가 스크립트가 옛 경로를 쓰지 않는지 확인했다(`harness/checks/*` 에서 `connectivity_web` 문자열은 `sprint-3.sh` 주석 한 줄뿐).
5. **순수 변환 함수**(플러그인 없이 테스트 가능, `lib/platform/connectivity/` 안): 연결 상태 목록의 스트림을 「복구 이벤트」 스트림으로 바꾼다. 규칙: **`none`(연결 없음) 다음에 `none` 이 아닌 상태가 오면 복구 1회.** **「첫 값」은 구독을 시작할 때의 현재 상태다**: 변환은 변화 스트림을 **먼저 구독하고** 현재 상태 조회(`checkConnectivity()`)를 부른다. 조회 결과가 오기 전에 변화 이벤트가 먼저 오면 조회 결과는 버린다(이벤트가 더 새 값). 조회 결과가 먼저 오면 그것이 첫 값이다. 그래서 플러그인이 구독 직후 현재 상태를 내보내든 안 내보내든(G4) **끊긴 채 켠 앱이 처음 연결되는 것도 복구 1회**이고, 연결된 채 켠 앱에는 복구가 없다. 첫 값 자체는 복구가 아니다. `wifi` → `mobile` 같은 전환은 복구가 아니다. 조회 실패·스트림 오류는 삼키고(복구 아님, 예외로 번지지 않음) 이후 값으로 계속한다(조회가 실패하면 첫 이벤트가 첫 값). **연결 상태 원천은 주입한다(R9)**: 변환 함수는 「변화 스트림」과 「현재 상태 조회 함수」를 인자로 받는다. 플러그인 쪽(`connectivity_android.dart`)은 `Connectivity().onConnectivityChanged`·`Connectivity().checkConnectivity` 를 넣을 뿐이고, 단위 테스트는 가짜를 넣어 실제 플러그인을 부르지 않는다(조건부 내보내기를 `dart.library.io` 로 가르면 VM 테스트도 안드로이드 구현을 고르므로).
6. 앱 연결: `networkRecoveryEvents()` 가 안드로이드에서 위 스트림을 돌려주고 `SyncSession` 이 그대로 `engine.networkRecovered()` 를 부른다(기존 웹 경로와 같음). **복구 경로 표지(B13 (다))**: 안드로이드 복구 신호가 복구 1회를 내보낼 때 고정 문구 `[sync-recovery] recovered` 를 한 줄 남긴다(`lib/platform/connectivity/android/` 안, 값·제목 없음). **표지는 `debugPrint('[sync-recovery] recovered')` 로 남긴다**(디버그 apk 에서 logcat 태그 `flutter`). `dart:developer` 의 `log`(logcat 에 안 나옴)·`print`(`avoid_print` 린트, B6 과 부딪침)는 쓰지 않는다. **게이트 G4(5번 방식이 맞는지 정하는 게이트, 중단 조건은 아님)**: 에뮬레이터에서 (가) `connectivity_plus` 가 구독 직후 현재 상태를 내보내는지, (나) 비행기 모드 켜기·끄기에서 어떤 값이 나오는지, (다) **비행기 모드에서 앱을 켠 뒤 연결이 올라올 때 복구 표지가 1번 나오는지**, (라) 연결된 채 앱을 켜면 표지가 나오지 않는지를 보고 결과를 `progress.md` 에 적는다. (다)(라) 가 어긋나면 5번 방식을 고치고, 고칠 수 없으면 멈추고 알린다.
7. 커밋: `refactor(3B)` 폴더 정리 → `feat(3B)` 안드로이드 복구 신호 + `test(3B)`. 관련: ITEM-107, Q31, Q68.

### 단계 3 — 임시 수정 대화상자 (ITEM-107 의 「할 일을 고침」, Q61·Q73)

8. 받은편지함 행마다 접근성 이름 `{제목} 수정` 버튼 → 대화상자(칸 `제목 수정`, 버튼 `저장`) → 엔진 `updateTask(id, {'title': 새 제목})`(스프린트 3 이 만든 진입점, 인자 `autosave` 는 쓰지 않는다). 새 제목이 지금과 같거나 공백뿐이면 아무것도 하지 않고 대화상자만 닫는다(Q73 임시). 오류는 스프린트 3 단계 1 의 3번과 같이 잡아 `저장 오류` 줄로 보이고 잡히지 않는 예외로 번지지 않는다. 화면 문구는 Q61 임시(4단계 상세 화면이 바꾼다). 이 이름들과 함께 **로그인 세 칸(`로그인 이메일`·`로그인 비밀번호`·`로그인 버튼`)·`동기화 오류`·`{제목} 삭제`** 가 안드로이드 uiautomator 의 `content-desc` 로 보여야 한다(B12, 스프린트 3 차단 3 (가) 원문).
9. 평가 권장 정리: `auth_errors_test.dart` 네트워크 끊김 케이스의 인자 없는 `authErrorCodeOf()` 단정을 `SupabaseAuthService` 가 던진 값으로 확인하는 단정으로 **바꾼다**. **테스트는 지우지 않는다**(`sprint-3.sh` A21 이 이 파일의 테스트를 최소 4개로 센다, R1). 이 파일만 바꾼다.
10. 커밋: `feat(3B): 받은편지함 임시 수정 대화상자` + `test(3B)`, `test(3B): 인증 오류 단정 정리`. 관련: ITEM-107, Q61, Q73.

### 단계 4 — 끊긴 채 콜드 스타트 (ITEM-108, Q72)

11. **무엇을 보장하나**: 저장된 세션이 있는 상태에서 앱을 **끊긴 채로 처음부터 켜면**(프로세스 없음 = `am force-stop` 뒤 `am start`) 로그인 화면이 아니라 받은편지함이 열리고, 로컬 DB 에 있는 할 일(대기열에 남은 수정 포함)이 보인다. 세션이 정말 폐기된 경우(SDK 가 로그아웃(null) 이벤트를 냄)만 로그인 화면으로 간다.
12. **게이트 G5 (구현자가 먼저 한다)**: 현재 코드(`AuthGate` 는 `currentUserId` 로 첫 화면을 정함, SDK 가 시작 때 저장된 세션을 복원)가 **접근 토큰이 유효한** 상태에서 11번을 이미 만족하는지 에뮬레이터에서 `adb` 로 본다. **이미 만족하면 코드를 바꾸지 않고** 확인 방법과 결과를 `progress.md` 에 적고 위젯 테스트(B11)만 더한다. 만족하지 않으면 원인을 Q72 에 구현 메모로 적고 고친다. 고칠 때도 `lib/features/auth` 는 범위 밖이라 `lib/app/`·`lib/data/remote/` 안에서 한다. **토큰이 만료된 콜드 스타트의 에뮬레이터 확인은 3C**(판단 3). 다만 B11 위젯 테스트는 「갱신이 네트워크 오류로 실패해도 받은편지함」을 3B 에서 확인하므로, 그 갈래를 코드가 막고 있으면 3B 에서 고친다.
12-1. **껐다 켠 뒤 대기열 항목 종류(차단 7)**: 단위 테스트 — 임시 폴더의 **파일** DB 에 `update_row` 2건(같은 행)·`rpc` 1건·`trash_tasks` 1건을 넣고 DB 를 닫았다가 같은 파일로 다시 열면 네 항목이 **넣은 순서대로** 남아 있고 엔진이 그 순서로 보낸다(가짜 원격의 호출 순서). 코드가 이미 그렇다면 테스트만 더한다(00 §8.1 쓰기, B-flutter §4.3). `rpc` 는 화면에서 부를 곳이 없어 기기 검사(B14)는 `update_row`·`trash_tasks` 만 본다.
13. 커밋: (필요하면) `fix(3B): 끊긴 채 콜드 스타트` + `test(3B): 끊긴 채 콜드 스타트 첫 화면`, `test(3B): 다시 연 파일 DB 의 대기열 순서`. 관련: ITEM-108, Q72.

### 단계 5 — `integration_test` (ITEM-107 흐름, B-flutter §5.2, H9)

14. **게이트 G3b — 먼저 확인한다(시나리오 쓰기 전에)**: 최소 한 개짜리 `app/integration_test/` 파일로 아래 15번 절차대로 한 번 돌리고, 끝난 **뒤** (가) `adb shell pm list packages` 에 `io.github.ppnavillera.halilapp` 가 남아 있는지, (나) `run-as io.github.ppnavillera.halilapp ls` 로 앱 데이터 폴더(로컬 DB 파일)가 남아 있는지를 확인해 `progress.md` 에 적는다. 이 앱은 **평가자의 디버그 앱과 같은 패키지 이름**이라 실행하면 평가자의 로그인·데이터를 덮거나 지운다(그래서 평가자 스크립트는 맨 앞에서 `adb install -r`·`pm clear`·다시 로그인을 한다). 3C 도 이 결과를 쓴다.
15. **실행 절차와 계정 값 다루기 (H9 허락 조건)**:
   - (가) 값을 명령 줄에 적지 않는다. 실행 스크립트가 루트 `.env.test` 에서 `TEST_EMAIL`·`TEST_PASSWORD` 를, `app/.env.test` 에서 `SUPABASE_URL`·`SUPABASE_ANON_KEY` 를 읽어 **저장소 밖의 임시 파일**(예: `mktemp` 로 만든 시스템 임시 폴더의 파일, 권한 600)에 이 네 줄만 쓰고 `flutter test integration_test/<파일> -d emulator-5554 --dart-define-from-file=<그 임시 파일>` 로 넘긴다. **루트 `.env.test` 를 `--dart-define-from-file` 에 직접 쓰지 않는다**(DB 비밀번호가 앱에 들어간다, CLAUDE.md §7).
   - (나) **임시 파일은 빌드 직후 지운다(게이트 G6).** 실행 스크립트는 `flutter test` 출력을 한 줄씩 읽어 **빌드 완료 줄(`✓ Built …apk`) 또는 `Installing …` 줄이 처음 나오면 바로** 임시 파일을 지우고 그 시각(기기·호스트 어느 쪽인지 밝혀)을 로그에 남긴다. 정의 값은 빌드 때만 읽히므로 그 뒤에는 필요 없다. `trap` 은 실패·중단 때의 보조다. **그 줄을 잡지 못하면(출력 형식이 다르면) 멈추고 사람에게 「명령 끝 삭제」로 바꿔도 되는지 묻는다.**
   - (다) **계정 값이 든 apk 를 커밋·공유하지 않는다.** 산출물은 `app/build/` 아래에 생긴다. 실행 뒤 `git check-ignore -q app/build/app/outputs/flutter-apk/app-debug.apk` 가 0(무시됨)이고 `git status --porcelain --ignored=no app/build` 가 비어 있는지 확인한다(지금 `app/.gitignore` 29줄 `/build/` 가 막는다, 2026-11-29 확인). 이어서 계정 값 없는 일반 디버그 apk(`flutter build apk --debug --dart-define-from-file=.env.test`)를 다시 만들어 `app/build` 의 apk 를 덮는다. apk 를 다른 곳에 복사하지 않는다. **빌드 캐시**(`app/.dart_tool/flutter_build/*/`, `app/build/app/intermediates/`)에도 정의 값이 남는다(git 은 무시함, 평가자 확인) — 이것도 복사·공유하지 않으며 `git ls-files app/build app/.dart_tool` 이 비어 있는지 확인한다(R8).
   - (라) 값을 출력·로그·커밋 메시지에 쓰지 않는다. 시험 코드는 로그인 칸에 값을 넣기만 하고 찍지 않는다.
   - (마) **실행 로그 확인**: `flutter test` 출력은 `harness/checks/artifacts/`(git 무시됨)에 저장하고, 끝난 뒤 계정 이메일·비밀번호와 **일치하는 줄 수만** 센다(값은 출력하지 않는다. 시험 실패 출력이 칸의 글자를 찍을 수 있다). 0 이 아니면 그 로그를 지우고 `progress.md` 에 「지움, 줄 수」만 적는다.
16. **PHASE 가 성립하는지에 따라 설계한다**: G3b 에서 앱 데이터가 남으면 「끊고 고침 → 종료 → 다시 켬」을 여러 `PHASE` 로 나눌 수 있다. **앱이 지워지면 나누지 않고 각 시나리오가 혼자 끝나게 한다.** 어느 쪽이든 실행 명령을 `progress.md` 에 적는다. `adb` 가 필요한 동작(비행기 모드, `am force-stop`)은 `integration_test` 안에서 못 하므로 **이 파일의 범위가 아니고 평가자 스크립트(B12~B14)가 판정한다.**
17. **범위**: 로그인 → 받은편지함 → 할 일 추가 → `{제목} 수정` 으로 제목 수정 → 화면과 로컬 DB 에 바로 반영. 접근성 이름만으로 조작한다. 만든 검사 데이터는 끝에 R6 `purge_tasks(p_skip_trash)` 로 지운다.
18. 커밋: `test(3B): 안드로이드 수정 흐름 통합 테스트`(실행 스크립트를 두면 `app/integration_test/` 안 또는 `app/tool/` — 후자를 쓰면 B1 허용 경로에 이미 있다). 관련: ITEM-107.

### 단계 6 — 마무리 (평가 가능 상태)

19. **자체 점검(통과 선언 아님)**: `flutter analyze` 0, `flutter test`(VM), `flutter test --platform chrome test/core` 와 drift 를 가져오지 않는 새 순수 Dart 테스트(복구 변환, 파일 머리에 `@TestOn('vm')` 없음), `TZ=America/New_York flutter test test/core`, apk·web 빌드, `bash harness/checks/policy-literals.sh`, `./init.sh --test` 로 웹 1T 흐름과 새 수정 대화상자를 한 번 직접 돌려 보기, 에뮬레이터에서 게이트 결과 정리, `bash harness/checks/run-all.sh`.
20. `docs/open-questions.md` 의 Q68·Q72·Q73 구현 메모는 계약과 별도의 `docs(spec)` 커밋. `harness/progress.md` 에 기록: 스프린트 id, 한 일, 게이트 G1·G4·G5·G3b·G6 결과, **안드로이드 로컬 DB 파일 경로와 지금의 저널 모드**(R6, 평가자가 `-wal`·`-shm` 복사 여부를 정함), `integration_test` 실행 명령과 앱 데이터 유지 여부, 임시 처리 목록, 남은 문제, 3C 가 알아야 할 것.

## 만들지 않는 것

- **ITEM-109 전부(3C)**: `workmanager`, 주기 당겨오기·백그라운드 진입점·등록, SQLite WAL·busy timeout, 앞으로 올 때 로컬 관찰 다시 읽기, 갱신 토큰 경합 완화, 접근 토큰이 만료된 에뮬레이터 검사, 백그라운드 쪽 `integration_test`. 내용은 「3C 계약으로 넘길 것」.
- **서버 변경**: `supabase/`(마이그레이션·SQL 테스트·함수) 전부. `db-push-test.sh`·`db-test-remote.sh` 를 쓰지 않는다.
- **정식 화면**: 상세·빠른 추가·반응형 틀·라우팅·설정·로그아웃(Q17). 이번 화면 변경은 임시 수정 대화상자(`{제목} 수정`)뿐이다(Q61 임시, 4단계가 바꾼다).
- **규칙 변경**: `lib/core/rules/` 는 바꾸지 않는다(새 상수가 생기면 `policies.dart` 만). 충돌 처리·대기열·로컬 DB 구조(스프린트 3)도 바꾸지 않는다.
- **그 밖의 새 패키지**(단계 1 의 둘 말고, `http` 옮기기 포함), `app/web/` 의 drift 자산 재생성, 소스 매니페스트 변경, 새 `.env.*`, service role 키를 클라이언트·`app/.env*` 에 넣는 것, `docs/` 명세 파일 수정(`open-questions.md` 추가는 한다), `features.json` 의 `passes`·`steps`·`sprint` 수정, `lib/dev` 변경.
- 계정 값이 든 apk 를 저장소에 넣거나 다른 곳에 두는 것. 시연용 프로젝트 반영.

### 사람 결정 2026-11-30 (검수 1회차 뒤)

- **예외**: 위 「충돌 처리·대기열·로컬 DB 구조(스프린트 3)도 바꾸지 않는다」와 별개로, 검수 1회차 필수 수정 1(재구독 사이 변경 누락)은 3B 범위다 — 서버가 postgres 변경 구독을 확인한 때(`system` 메시지 「Subscribed to PostgreSQL」, `status` `ok`·`extension` `postgres_changes`)에 한 번 더 당겨오도록 `lib/data/remote`·`lib/data/sync` 의 구독 경로만 고치고 § 가 든 단위 테스트를 더한다(평가자가 2회차에 확인).
- **검수 2회차 뒤: 대기열 보내기 경로 수정(B13) 예외** (사람 결정 2026-11-30) — 위 「대기열 … 바꾸지 않는다」와 별개로, 끊기기 전 연결에 걸린 보내기(검수 2회차 이어서 (2) 필수 수정 1)는 3B 범위다. (나) 네트워크 복구 신호 때 진행 중인 요청을 끊고 HTTP 클라이언트(연결 묶음)를 새로 만들어 대기열을 순서대로 다시 보낸다(옛 연결은 다시 쓰지 않는다). (가) 원격 요청에 시간 제한을 둔다 — 값은 `policies.dart` 새 상수 15초(새로 정함, 〔바뀔 수 있음〕, Q74), 넘으면 일시 오류로 기존 재시도(`syncRetryIntervalMs`)를 탄다. 끊거나 시간이 넘은 요청이 서버에 닿았을 수 있으므로, 다시 보낸 요청이 충돌하면 서버 행과 보내려던 값을 먼저 비교해 같으면 성공으로 보고 「다른 기기에서 바뀜」 안내를 띄우지 않는다(넣기는 같은 ID 무시로 이미 안전). 바꾸는 곳: `lib/data/remote`·`lib/data/sync`, `policies.dart` 상수 한 줄, 연결 값을 넘기는 `lib/app`·`lib/main.dart`. § 가 든 단위 테스트를 더하고, 넘기기 전에 생성자가 에뮬레이터에서 B13 시나리오를 2~3회 스스로 확인한다.

## 알려진 위험 (평가자가 알아 둘 것)

- **`connectivity_plus` 는 연결 상태일 뿐 서버 도달이 아니다**(Q68). 링크가 올라온 직후 이름 해석이 준비되기 전에 당겨오기가 실패할 수 있고 그때는 재시도 간격(`syncRetryIntervalMs`)이 메운다. 평가자는 기기가 서버에 닿은 것을 확인한 시각부터 잰다.
- **앞에 있는 앱은 실시간 소켓 재연결과 재시도 타이머로도 당겨온다**(1T 의 「재연결 때 당겨오기」 Q31 (1), 끊긴 동안 실패한 당겨오기의 `_scheduleRetry()` 3000ms). 그래서 복구 뒤 행이 들어온 것만으로는 `connectivity_plus` 경로가 돌았는지 모른다 → 복구 표지를 요구한다(B13 (다)·B14). 표지와 행의 앞뒤 순서는 타이머가 먼저 당겨올 수 있어 통과 근거로 쓰지 않는다.
- **`uiautomator dump` 가 느리다**(10초를 넘기도 하고 ANR 이 나기도 한다, 스프린트 0 기록). 그래서 시간은 화면이 아니라 로컬 DB 복사본(`run-as` 로 본 파일과 `-wal`·`-shm` 을 함께 복사)과 로그 표지로 재고, 화면은 존재만 본다. 본 파일만 복사하면 WAL 안의 최신 행을 놓칠 수 있다(지금 안드로이드 DB 의 저널 모드는 구현자가 `progress.md` 에 적는다).
- **같은 패키지 이름**: `integration_test` 앱과 평가자 앱이 같아 서로 덮는다(「평가자 확인 절차」의 순서).
- **에뮬레이터 디스크·자판**: `/data` 여유 약 3.3GB(6GB 중), 호스트 22Gi(2026-11-29 평가자 측정). 디버그 apk 약 190MB. 영어 자판 subtype 은 English (US) 로 확인됐고(평가자) 입력 시험은 검수 때 한다(E4). 기기 부하가 크다(load 약 8, 여유 메모리 약 215MB) — `uiautomator dump` 가 느린 원인이며, 사람이 콜드 부팅(`-no-snapshot-load`)을 고려할 수 있다.
- **한 계정**: 검사는 `TEST_EMAIL` 한 계정으로 돈다. 웹 E2E 와 안드로이드 검사가 같은 시각에 돌면 서로 영향을 줄 수 있어 평가자가 순서를 나눈다(`run-all.sh` 는 안드로이드 스크립트를 `SKIP` 으로 건너뛴다).

## 구현 단계 한눈에 (게이트와 커밋)

| 단계 | 내용 | 게이트(실패하면 멈춤) | 커밋 |
|---|---|---|---|
| 1 | 패키지·빌드 (`connectivity_plus`, `integration_test`) | G1 apk·web 빌드, 락 파일에서 drift·sqlite3 불변 | `build(3B)` |
| 2 | 안드로이드 복구 신호(+ 폴더 정리, 복구 표지) | 복구 변환 단위 테스트, **G4 첫 값 방식 확인**(끊긴 채 켠 앱의 첫 연결 = 복구 1회) | `refactor(3B)`, `feat(3B)`, `test(3B)` |
| 3 | 임시 수정 대화상자, 인증 단정 정리 | 위젯 테스트, uiautomator 이름 보임 | `feat(3B)`, `test(3B)` |
| 4 | 끊긴 채 콜드 스타트, 다시 연 파일 DB 의 대기열 순서 | G5 에뮬레이터에서 토큰 유효 콜드 스타트 | `fix(3B)`(필요 시), `test(3B)` |
| 5 | `integration_test` (107 흐름) | **G3b 앱이 지워지는지**, **G6 빌드 완료 줄 직후 임시 파일 삭제**, 실행 로그 계정 값 일치 0, `app/build`·`.dart_tool` git 제외 확인 | `test(3B)` |
| 6 | 마무리 | 전체 점검 | `docs(3B)` (progress) |

`.gitignore` 가 작업 트리에서 바뀌어 있으므로 **파일을 하나씩 지정해 add** 한다(`git add -A` 금지). 커밋 제목에 숫자를 넣지 않고 꼬리말에 시스템이 정한 공동 작성자 줄을 붙인다. `git push` 는 하지 않는다.

## 환경 확인과 중단 조건

「확인 불가」는 통과가 아니다(sync-contract §1.2). 구현자는 단계 1 전에, 평가자는 안드로이드 스크립트 맨 앞에서 아래를 확인한다. **하나라도 어긋나면 중단하고 `progress.md`(구현자) 또는 평가 결과 「확인 불가」(평가자)에 어느 것이 어긋났는지 적는다.** 환경 때문에 중단된 회차를 3회 실패 한도에 넣을지는 **사람 확인 필요**이고 기본안은 「넣지 않는다」(H5).

| # | 확인 | 중단 조건 | 지금(2026-11-29) |
|---|---|---|---|
| E0 | 검사용 프로젝트 접속(`run-all.sh` 의 health 확인) | HTTP 200 이 아니면 중단 | **NXDOMAIN — H0, 사람에게 다시 알림** |
| E1 | 호스트 디스크 여유 | 10Gi 미만 | 22Gi (평가자 2026-11-29) |
| E2 | 에뮬레이터 `adb devices` 에 `device`, `getprop sys.boot_completed` = 1 | 120초 안에 안 켜지면 | emulator-5554 켜짐 |
| E3 | 에뮬레이터 `/data` 여유 | 1.5GB 미만(`adb shell df /data`) | 약 3.3GB (H6 기본안: 평가자가 여기서 확인) |
| E4 | 영어 자판: 로그인 이메일 칸에 `adb shell input text abc` 를 넣고 `uiautomator dump` 로 읽어 `abc` 가 그대로(한글 자모 아님) | 다르면 중단 | subtype **English (US) qwerty 확인됨**(평가자 2026-11-29). 입력 시험은 앱 로그인 화면이 필요해 검수 때 |
| E5 | `uiautomator dump` 가 10초 안에 끝남 — **앱의 받은편지함이 그려진 뒤 앱 안에서 잰다**(런처 화면에서 재지 않는다) | 연속 3번 10초 초과 또는 ANR. `null root node returned by UiTestAutomationBridge` 오류는 실패가 아니라 **다시 시도**(최대 30초)하고, 30초 안에 한 번도 성공하지 못하면 1번 실패로 센다 | 앱 안 15초 뒤 4899·3989·3826ms, 런처 29181·11246·11505ms, 띄운 직후 `null root node` 3번(평가자 2026-11-29) |
| E6 | `cmd connectivity airplane-mode enable/disable` 가 먹고 기기 안에서 서버 도달이 끊김/이어짐 | 끊기지 않으면 `svc wifi disable`·`svc data disable` 도 시험, 그래도 안 끊기면 | 스프린트 3 검토 때 사용 가능 확인됨 |
| E7 | 검사용 계정 로그인(앱 UI) | 실패하면 | 서버 복구 뒤 |
| E8 | 기록만(중단 조건 아님): 기기 시계와 호스트 시계 차이(`adb shell date +%s%3N` 와 호스트 시각), `run-as` 로 DB 세 파일을 한 번 복사하는 왕복 시간(3000ms 의 몇 할을 쓰는지, R6) | — | 검수 때 |

## 시각과 로그 수집 규칙 (B12~B15 공통, 차단 2·3)

- **시계는 기기 하나**: 비행기 모드를 켠·끈 때, `저장` 입력 때, T0, DB 복사 폴링을 시작할 때마다 `adb shell date +%s%3N` 로 기기 시각을 적는다. logcat 은 `-v epoch`(기기 시계). 호스트 시계로 잰 값과 섞지 않는다.
- **logcat 은 처음부터 끝까지 계속 받는다**: 스크립트 시작에 `logcat -c`(되면 `logcat -G` 로 버퍼를 키움) 뒤 **백그라운드로 파일에 계속 받고**(`harness/checks/artifacts/`), 판정은 그 파일로 한다. 끝에 `logcat -d` 로 덤프하는 방식은 링 버퍼가 돌아 표지를 잃을 수 있어 쓰지 않는다.
- **T0(서버 도달 시각)** = 비행기 모드를 끈 뒤 기기 안에서 `nc -z -w 2 <검사용 프로젝트 호스트 이름> 443` 이 **처음 성공한 시각**(호스트 **이름**으로 — 이름 해석 포함. IP 로 재지 않는다. 호스트 이름은 출력하지 않는다). 서버가 일시정지 중이면 이름 해석이 안 되므로 이 절차는 서버 복구 뒤에만 시험할 수 있다.
- **로컬 DB 복사본**: `run-as` 로 DB 본 파일과 `-wal`·`-shm`(있으면)을 함께 복사해 호스트에서 읽는다. 「처음 보인 시각」은 **새 값이 처음 보인 폴링의 시작 시각**(기기 시계)이다.
- **시간 제한을 넘으면 FAIL**(sync-contract §2). 다시 돌려 통과시키지 않는다. 걸린 시간과 그 구간의 logcat 을 `harness/checks/artifacts/` 에 남긴다.

## 검증 기준 (평가자가 실제로 확인할 항목)

> 확인 방식: **자동** = 평가자가 검증 스크립트로 판정 / **직접** = 눈으로 보거나 읽어야 하는 것. **단위** = `flutter test`. 스크립트: `sprint-3B.sh`(정적·단위·범위), `sprint-3B.mjs`(웹), `sprint-3B-android.sh`(에뮬레이터 `adb`, `SPRINT3B_ANDROID=1` 일 때만, 아니면 `SKIP` 한 줄 + exit 0). 안드로이드 판정은 **평가자가 `adb`(uiautomator `content-desc`, `input`)로 직접 조작**한다(생성자 테스트를 판정에 다시 쓰지 않는다). 시간 제한은 `harness/sync-contract.md` §2(`SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 5000, 로컬 먼저 3000, `STEP_LIMIT` 20000).

| # | 기준 (확인 가능한 문장) | 근거 § | 확인 방식 | 유형 | 비고 |
|---|----------------------|-------|----------|------|-----|
| **범위·정적** | | | | | |
| B1 | `5d1629d..<마지막 구현 커밋>` 의 바뀐 파일이 모두 허용 경로이다: `app/lib/{app,data,platform}/**`, `app/lib/features/task_list/**`, `app/lib/main.dart`, `app/lib/core/rules/policies/policies.dart`, `app/android/**`(소스 매니페스트 제외), `app/integration_test/**`, `app/tool/**`(통합 테스트 실행 스크립트를 둘 때만), `app/test/**`, `app/pubspec.yaml`, `app/pubspec.lock`, `docs/open-questions.md`, `harness/progress.md`, 이 계약 파일 `harness/contracts/sprint-3B.md`. `supabase/`·`app/web/`·`app/lib/dev/`·`app/lib/core/rules/`(policies 제외)·`app/lib/features/auth`·소스 AndroidManifest·`harness/features.json`·`harness/criteria.md`·`harness/sync-contract.md`·`CLAUDE.md` 변경 0 | 계약 | 자동 | 정상 | 평가자 커밋(`harness/checks/sprint-3B*`, `harness/evaluations/sprint-3B.md`, 평가자 갱신 스크립트)과 사람 결정분은 평가자가 제외 범위를 고정해 적는다: **`0baa0f8` 의 `harness/features.json`(ITEM-109 `sprint` 한 줄)·`harness/progress.md`(순서 표 3B·3C 줄) 변경분은 사람 결정(H1) 반영분으로 제외**하고, 그 밖에서 두 파일이 바뀌면 B1 실패다. 비교 범위의 끝은 평가자가 구현 마지막 커밋으로 고정한다 |
| B2 | `pubspec.yaml` 에 새로 생긴 의존성 이름이 `connectivity_plus`(dependencies), `integration_test`(dev_dependencies)뿐이다(`workmanager` 없음). 금지 목록(`go_router`·`uuid`·`web`·`freezed`·`json_serializable`·`riverpod_generator`·`intl` 직접)은 그대로 없다. `pubspec.lock` 에서 **drift·sqlite3 계열 버전이 BASE 와 같다**. 새 `.env.*` 0, service role 키 모양 0, **커밋된 파일과 커밋 메시지에 검사용 계정 이메일·비밀번호 값 0**, `app/build` 아래 파일이 git 에 하나도 없다 | CLAUDE.md §7·§8, H9 | 자동 | 정상 | 불변이어야 `app/web/` 자산을 다시 만들 일이 없다. 계정 값 검사는 평가자가 값을 출력하지 않고 일치 여부만 센다 |
| B3 | 서버 불변: `supabase/` 변경 0, `db-push-test.sh`·`db-test-remote.sh` 를 구현자가 부르지 않았다 | 계약 | 자동 | 정상 | |
| B4 | 플랫폼 분리: `lib/data`·`lib/features`·`lib/app` 에 `connectivity_plus`·`dart:io`·`kIsWeb`·`defaultTargetPlatform` import/사용 0. `lib/platform/connectivity/` 는 조건부 내보내기 뒤에 있고 웹 구현은 `web/` 폴더, 안드로이드 구현은 `android/` 폴더에 있다. `flutter build web` 이 성공한다 | B-flutter §2·§3, CLAUDE.md §3 | 자동 | 정상 | `connectivity_plus` 는 웹 플러그인 등록 코드에 들어갈 수 있어 웹 번들 문자열 0 을 요구하지 않는다(웹은 `web/connectivity_web.dart` 의 자기 구현을 쓴다). `rules_purity_test` 통과 |
| B5 | 정책 값: 새 시간·크기 값이 생겼다면 `policies.dart` 상수로만 있고 (새로 정함)·질문 번호 주석이 있다. `lib/data`·`lib/platform`·`lib/app`·`lib/features` 에 300·500·3000·5000 리터럴 0(`sprint-1T.sh` A11). `lib/data/sync` 에 `DateTime.now`·`Timer`·`Future.delayed`·`sleep` 직접 호출 0(A24) | CLAUDE.md §2 | 자동 | 정상 | 후보 판단은 평가자(`policy-literals.sh`) |
| B6 | `flutter analyze` 이슈 0, `flutter test` 전부 통과·건너뜀 0·이름에 § 없는 테스트 0, `flutter test --platform chrome test/core`(+ 새 순수 Dart 테스트) 통과, `TZ=America/New_York flutter test test/core` 통과 수가 서울과 같다, `flutter build apk --debug`·`flutter build web`(`--dart-define-from-file=.env.test`) 성공 | CLAUDE.md §5 | 자동 | 정상 | |
| B7 | 소스 매니페스트의 권한·receiver·service·activity 속성이 BASE 와 같다(`sprint-0.sh` A10 통과) | 스프린트 0 | 자동 | 정상 | 바꿔야 하면 평가자가 A10 을 갱신(「회귀 확인」) |
| **단위** | | | | | |
| B8 | 복구 변환(순수 함수, 첫 값 = 현재 상태): 상태열(첫 값부터) `[wifi]` → 복구 0 / `[none, wifi]` → 1 / `[wifi, none, mobile]` → 1 / `[none, none, wifi]` → 1 / `[wifi, mobile]` → 0 / `[none]` → 0 / `[wifi, none]` → 0. **현재 상태 조회로 첫 값을 채우는 경우**: 조회 `none` 뒤 이벤트 `[wifi]` → 1 / 조회 `wifi` 뒤 `[wifi]` → 0 / 조회보다 이벤트 `[wifi]` 가 먼저 오고 조회가 늦게 `none` → 0(늦은 조회는 버림) / 조회 실패 → 예외 없이 이후 값으로 계속(`[none, wifi]` 이면 1). 스트림에 오류가 섞여도 예외로 번지지 않고 이후 값은 계속 처리 | 00 §8.1 「네트워크 복구」, Q31·Q68 | 단위 | 정상·경계 | 가짜 스트림, 플러그인 없이 VM·Chrome 둘 다 통과(순수 Dart) |
| B9 | 복구 → 엔진: `SyncSession` 에 복구 스트림을 넣으면 `engine.networkRecovered()` 가 불리고, 보류 쓰기가 **없어도** 당겨오기 호출이 1번 나간다(가짜 원격·가짜 시계, 실제 대기 0). 보류 쓰기가 있으면 보내기도 간다 | 00 §8.1 당겨오는 때 | 단위 | 정상 | 이미 있는 1T 테스트와 겹치면 이름을 맞춰 재사용 |
| B10 | 임시 수정 대화상자(위젯): 행마다 접근성 이름 `{제목} 수정` 버튼, 눌러 `제목 수정` 칸에 새 제목을 넣고 `저장` → 엔진 `updateTask` 가 `{title: 새 제목}` 로 정확히 1번 불린다. 같은 제목·공백뿐 → 호출 0(Q73). `updateTask` 가 던지면 `takeException` 이 null 이고 `저장 오류` 줄이 보인다 | 00 §8.1 쓰기, Q61·Q73 | 단위 | 정상·예외 | 안드로이드에서 같은 이름이 uiautomator 에 보이는지는 B12 |
| B11 | 끊긴 채 콜드 스타트(위젯): 사용자 ID 가 있고 세션 갱신이 네트워크 오류로 실패해도 받은편지함이 열린다(로그인 화면 아님). 로그아웃(null) 이벤트가 오면 로그인 화면 | B-flutter §4.3, Q72 | 단위 | 정상·예외 | 만료 토큰의 에뮬레이터 확인은 3C |
| **안드로이드 직접 (`sprint-3B-android.sh`, adb·uiautomator)** | | | | | |
| B12 | **[SC-A1 · ITEM-107] 비행기 모드 편집**: 비행기 모드를 켜고 **기기 안에서 서버에 못 닿는 것을 먼저 확인**한다(무효 검사). 받은편지함의 할 일 X 에서 `{제목} 수정` → `제목 수정`·`저장` 으로 제목을 **두 번** 고친다(값1 → 값2, `저장` 각각). (가) **로컬 먼저**: 두 번째 `저장` 입력 시각부터 **새 값(값2)이 처음 보인 폴링의 시작 시각**까지(기기 시계) **3000ms 안**이다(로컬 DB 복사본, 「시각과 로그 수집 규칙」). (나) 화면(uiautomator)에는 값2 가 **있다**(존재만 본다 — 덤프가 느려 시간은 화면으로 재지 않는다. 오프라인에서 새 제목이 보이는 것 자체가 로컬 먼저의 증거). (다) `SYNC_SIGNAL_LIMIT_MS` 끝까지 기다린 뒤에도 사용자 토큰 REST 로 읽은 서버 제목은 **끊기 전 제목 그대로**이고 `version` 도 그대로다 | 00 §8.1 쓰기, B-flutter §4.3, sync-contract §1.2 SC-A1 | 자동 | 정상 | 「서버 값 그대로」는 없음 확인이라 끝까지 기다린 뒤 판정. 접근성 이름(`{제목} 수정`·`제목 수정`·`저장`·로그인 세 칸·`동기화 오류`)이 `content-desc` 로 보여야 조작할 수 있다. 임시 화면(Q61): 문구·위치는 통과 근거로 세지 않는다 |
| B13 | **[SC-A2 · ITEM-107] 복구**: B12 의 끊긴 동안 **웹(사용자 토큰 REST)에서 다른 할 일 W 의 제목을 고친다**(다른 기기 변경). 비행기 모드를 끈다. T0 = 「시각과 로그 수집 규칙」의 서버 도달 시각(호스트 이름으로 `nc -z` 첫 성공). (가) **대기열 순서**: T0 부터 `SYNC_PULL_LIMIT_MS` 안에 서버의 X 제목이 **값2** 이고 `version` 이 **끊기 전 + 2** 다(두 항목이 순서대로 모두 나감). 폴링 중 값2 다음에 값1 이 보이면 FAIL. (나) 같은 시간 안에 **W 의 웹 수정이 로컬 DB 복사본에 들어온다**(시간은 DB 복사본 폴링으로 잰다, 화면은 그 뒤 존재 확인만). (다) **복구 경로 표지**: 연속 수집한 logcat 에 `[sync-recovery] recovered`(태그 `flutter`)가 **비행기 모드를 끈 시각 이후, T0 + `SYNC_PULL_LIMIT_MS` 이전**에 1번 이상 있다. 표지가 없으면 행이 들어와도 FAIL 이다. 표지와 (나) 행이 처음 보인 폴링의 앞뒤는 **기록만** 한다(재시도 타이머가 먼저 당겨올 수 있어 통과 근거로 쓰지 않는다, 복구 → 당겨오기 연결은 B9 가 본다). **시간을 넘으면 FAIL**(다시 돌리지 않는다), 걸린 시간·logcat 을 artifacts 에 남긴다 | 00 §8.1 쓰기(「대기열이 순서대로」)·당겨오는 때 「네트워크 복구」, sync-contract §1.2 SC-A2, Q68 | 자동 | 정상 | **보류 쓰기가 없는 복구도 따로 본다**: 끊긴 동안 쓰기 없이 웹에서만 고치고 복구 → (나)(다) 모두. 이것이 통과 기준이다(플러그인 없이 갈 때와 다름). 같은 행 연속 수정은 합쳐지지 않고 두 항목으로 나간다(스프린트 3 `rpc_queue_test` A24) — (가)의 version +2 근거 |
| B14 | **[SC-A3 · ITEM-108] 끊긴 채 껐다 켜기**: 비행기 모드(도달 불가 확인 먼저) → 할 일 X 의 제목을 두 번 고치고(값1 → 값2) **다른 할 일 Y 를 삭제 버튼(`{제목} 삭제`)으로 지운다** → **토큰 유효 확인**: `am start` 직전에 `run-as` 로 `shared_prefs/FlutterSharedPreferences.xml` 의 세션 `exp` 가 기기 시각보다 미래인지 **비교만** 한다(값은 출력하지 않는다. 로그인에서 50분이 넘었으면 다시 로그인하고 그 회차를 다시 한다 — 이것은 환경 준비이지 시간 초과 재시도가 아니다) → `am force-stop` → `am start`(끊긴 채 콜드 스타트). (가) 로그인 화면이 아니라 받은편지함이고, X 는 **값2** 로 보이고 Y 는 **목록에 없다**(로컬, 존재만). (나) 서버의 X·Y 는 그대로다(`SYNC_SIGNAL_LIMIT_MS` 끝까지). (다) 껐다 켠 뒤 `run-as` 로 본 DB(`-wal`·`-shm` 포함 복사)의 `write_queue` 에 **X 의 `update_row` 2건과 Y 의 `trash_tasks` 1건이 넣은 순서대로** 남아 있다. (라) 비행기 모드를 끄면 T0 부터 `SYNC_PULL_LIMIT_MS` 안에 서버의 X 제목이 값2·`version` 끊기 전 + 2 이고 Y 는 R4 삭제 상태(`deleted_at` 켜짐)다. (마) **다시 켠 앱의 복구 경로**: 비행기 모드를 끈 시각 이후 T0 + `SYNC_PULL_LIMIT_MS` 이전에 복구 표지 `[sync-recovery] recovered` 가 1번 이상 있다(B13 (다)와 같은 창, 같은 기록 규칙) | 00 §8.1, B-flutter §4.3, sync-contract §1.2 SC-A3, Q68 | 자동 | 정상 | `run-as` 는 디버그 apk 에서만 된다. 접근 토큰이 만료된 경우는 3C(판단 3). `rpc` 항목의 재시작 유지는 화면에서 만들 수 없어 단계 4 의 12-1번 단위 테스트로 본다. 1T 예외대로 삭제는 즉시 R4 를 대기열에 넣는 임시 동작이다(6단계가 교체) |
| B15 | **logcat 청결**: B12~B14 전 구간의 logcat(앱 패키지·`flutter` 태그·`AndroidRuntime`)에 다음이 **0건**이다: `FATAL EXCEPTION`, `Unhandled Exception`, `SQLITE_BUSY`, `database is locked`, `SQLiteDatabaseLockedException`, `ANR in io.github.ppnavillera.halilapp`, `refresh_token_already_used`, `Invalid Refresh Token`. (네트워크가 끊긴 동안의 `ClientException`·`AuthRetryableFetchException` 처럼 **잡혀서 재시도로 이어진** 로그는 세지 않는다. 평가자는 패턴 목록을 스크립트 머리에 적고 걸린 줄의 앞뒤를 읽어 판단한다) | 계약 | 자동+직접 | 예외 | 「시각과 로그 수집 규칙」대로 처음부터 백그라운드로 계속 받은 파일로 판정한다(끝에 덤프하지 않는다) |
| **웹·회귀** | | | | | |
| B16 | **웹 U1 E2E (P5)**: 한 탭의 REST 요청을 막은 채, 사용자 토큰 REST 로 그 할 일의 제목을 고쳐 version 을 올리고, 탭에서 `{제목} 수정` → 같은 필드를 다른 값으로 저장, 막은 것을 푼다 → 서버 값이 남고 `동기화 안내` 줄에 「다른 기기에서 바뀜」이 보이며 `동기화 오류` 줄은 없다(00 §8.3 U1). 같은 값이면 안내가 없다 | 00 §8.3, sync-contract U1, Q60 | 자동 | 정상 | 스프린트 3 의 삭제 충돌 E2E 와 같은 방식. 임시 UI(Q61)라 통과 근거는 U1 단위 테스트와 이 E2E 의 서버 값·안내 줄이다 |
| B17 | **회귀**: `bash harness/checks/run-all.sh` 종료 코드 0(안드로이드 스크립트는 환경 변수가 없으면 `SKIP` 한 줄 + exit 0 이고 **SKIP 은 통과 근거가 아니다**), 브라우저를 띄우는 모든 검사에서 **페이지 예외 0**, 대기 제한(`SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 5000, `STEP_LIMIT` 20000, 로컬 먼저 3000) 유지. 평가자가 갱신한 `sprint-1T.sh` A31·`sprint-2.sh` A42 포함 | criteria.md §1 | 자동 | 정상 | 기준선은 H0 복구 뒤 다시 잰다 |
| **`integration_test`·기록** | | | | | |
| B18 | `app/integration_test/` 에 파일이 있고 계약 단계 5 의 절차로 에뮬레이터에서 통과한다. 접근성 이름만으로 조작한다. **G3b 결과(앱이 지워지는지, 데이터가 남는지)를 `progress.md` 에 적었고 설계가 그에 맞다**(지워지면 시나리오가 각각 혼자 끝남). **임시 파일이 빌드 완료(또는 설치) 줄 직후 지워졌다**(스크립트가 남긴 삭제 시각이 그 줄 뒤이고 테스트 실행보다 앞, G6), 실행 뒤 임시 파일이 남아 있지 않다, **저장된 실행 로그에서 계정 이메일·비밀번호와 일치하는 줄 수가 0**(값은 출력하지 않음, 0 이 아니면 로그를 지우고 기록), `app/build` 가 git 제외이고 `git ls-files app/build app/.dart_tool` 이 비어 있으며, `app/build` 의 apk 를 계정 값 없는 일반 디버그 apk 로 다시 만들었다 | B-flutter §5.2, sync-contract §1.2, H9 | 자동+직접 | 정상 | **통과 근거가 아니다**(판정은 B12~B14 의 평가자 `adb` 조작). 평가자는 먼저 이 절차를 돌려 앱이 지워지는지 직접 확인하고, 그 뒤 자기 스크립트에서 `adb install -r` 과 `pm clear` 후 다시 로그인한다 |
| B19 | 명세 추적: 아래 「명세 추적」 표의 모든 줄에 단위 테스트가 있고, 새 테스트 이름에 §(와 임시면 질문 번호)가 있다 | CLAUDE.md §4 | 자동+직접 | 정상 | |
| B20 | 기록: 커밋 제목이 Conventional Commits(`타입(3B): …`, 숫자 없음), `progress.md` 에 게이트 G1·G4·G5·G3b·G6 결과·DB 경로·저널 모드·`integration_test` 명령·임시 처리 목록·3C 가 알아야 할 것이 있다. Q68·Q72·Q73 이 `open-questions.md` 에 있다 | CLAUDE.md §5·§9 | 자동+직접 | 정상 | 「고치기 전 실패를 확인했다」 주장은 실제로 한 것만 |
| B21 | 임시 처리 구현 확인: 아래 「임시 처리 표시」 표의 임시 갈래마다 코드와 테스트가 있고 질문 번호 주석이 달려 있다 | CLAUDE.md §2 | 자동+직접 | 정상 | |
| D1 | 임시 화면(수정 대화상자·`저장 오류` 줄)을 웹 폭 390·800·1280 와 에뮬레이터 화면에서 찍어 겹침·잘림·넘침이 없다 | criteria.md ⑤ | 직접 | 디자인 | 문구·위치는 Q61 임시 |
| D2 | `connectivity_android.dart`·복구 변환 함수·수정 대화상자 코드를 읽어 복구 판정·`updateTask` 호출을 복사한 곳이 없다(한 곳) | 00 §8.1 | 직접 | 코드 | |

## 임시 처리 표시

아래 기준은 임시 처리(Q61·Q68·Q72·Q73)에 기대는 부분이 있다. **임시인 부분은 계약대로 구현됐는지만 판정하고, ITEM 통과의 명세 근거로 세지 않으며 평가 결과 「확인 필요」에 적는다.** 명세 근거가 있는 부분은 정상 판정한다.

| 기준 | 질문 | 명세 근거가 있는 부분 | 임시인 부분 |
|---|---|---|---|
| B8·B9·B13 | Q31·Q68 | 00 §8.1 「네트워크 복구」는 안드로이드 당겨오는 때다 | 복구를 `none` → 연결됨 전환으로 보는 정의, 첫 값은 복구 아님, 서버 도달이 아닌 연결 상태만 본다, 복구 표지 문구 |
| B11·B14 | Q72·Q68 | B-flutter §4.3 「로컬 DB 우선」, 00 §8.1 쓰기 | 갱신이 네트워크로 실패했을 때의 첫 화면 정책, 다시 켠 앱의 첫 연결을 복구로 보는 정의(첫 값 = 현재 상태 조회) |
| B10·D1 | Q61·Q73 | 00 §8.1 쓰기(`updateTask` 로 로컬 먼저), 00 §8.3 | 대화상자 문구·위치·이름, 같은 제목·공백 제목 처리 |
| B12 | Q61 | 00 §8.1 쓰기, B-flutter §4.3 | 화면 요소(수정 대화상자) |
| B16 | Q60·Q61 | 00 §8.3 U1(서버 값 + 안내) | 「같은 값이면 안내 없음」(Q60), 임시 UI |
| B18 | — | B-flutter §5.2 | 범위(앱이 지워지면 PHASE 없음) |

## 명세 추적

> 이번 스프린트 § 의 예시·표·경계값과 그것을 덮을 테스트. 테스트 파일은 구현자가 정한 이름으로 `progress.md` 에 적는다(아래는 예정). 값은 명세에서 그대로 가져온다.

| § | 예시·표·경계값 | 테스트 파일(예정) | 정책 값이면 `policies.dart` 상수 |
|---|---|---|---|
| 00 §8.1 표 「당겨오는 때」(안드로이드 열) 중 3B 몫 | 「앱 시작, 앞으로 올 때, 구독 신호, 네트워크 복구」에서 당겨오기가 불린다(「주기 작업」은 3C) | `test/data/sync/pull_triggers_test.dart`(기존에 있으면 재사용·보강), `test/app/sync_session_recovery_test.dart` | — |
| 00 §8.1 「네트워크 복구」 | 연결 없음 → 연결됨 전환일 때만 복구 1회. 첫 값(= 현재 상태 조회, 늦은 조회는 버림)·`wifi`↔`mobile` 전환·`연결됨 → 없음`은 복구 아님. 조회 `none` 뒤 연결 = 복구. 오류는 삼킴 | `test/platform/connectivity/recovery_events_test.dart` (VM·Chrome) | — |
| 00 §8.1 쓰기(안드로이드) | 로컬에 먼저 쓰고 대기열에 넣는다(`updateTask`), 오프라인에서도 화면에 바로. 「대기열이 순서대로」: 파일 DB 를 닫았다 다시 열어도 `update_row`·`rpc`·`trash_tasks` 가 넣은 순서대로 남고 그 순서로 보낸다 | `test/features/task_list/edit_dialog_test.dart`, `test/data/local/queue_reopen_test.dart`, 기존 `rpc_queue_test`·`inbox_screen_test` | — |
| B-flutter §4.3 | 로컬 DB 우선: 끊긴 채 콜드 스타트 → 받은편지함 | `test/app/offline_cold_start_test.dart` | — |
| 00 §8.3 U1 | 같은 필드 동시 수정 → 서버 값 + 안내 (E2E 한 줄) | `sprint-3B.mjs`(평가자), 스프린트 3 단위 테스트 그대로 | — |

## 동기화 영향

- 이번 스프린트에서 쓰는 테이블/열(00 §2 와 같은가): **같다.** 로컬 DB 구조·서버 스키마는 바뀌지 않는다. 명세에 없는 필드·테이블을 더하지 않는다.
- 이번 스프린트에 시작하는 `harness/sync-contract.md` 시나리오: **SC-A1·SC-A2·SC-A3**(안드로이드, 시작 3B). 이미 통과한 S1~S5·U1~U7 은 회귀(B16 이 웹에서 U1 을 한 줄 더 본다).
- 명세에 없거나 모순인 것(`docs/open-questions.md`, 임시 처리로 진행): **Q68** 복구 신호 정의, **Q72** 끊긴 채 콜드 스타트, **Q73** 수정 대화상자 빈 값·같은 값 처리. 3C 몫: **Q65·Q69·Q70·Q71**(질문은 이미 적어 둠). 이미 열려 있는 것 중 걸리는 것: **Q31**(안드로이드 부분이 이번에 해결됨), **Q61**(임시 수정 대화상자 추가), **Q17**(로그아웃, 4단계). 새 질문은 없다(Q74 를 쓰지 않았다).

## 회귀 확인

- `harness/checks/run-all.sh` 로 이전 스프린트 전체(0·0-web·0-android·1·1T·2·3·sync-acceptance)를 다시 실행합니다. 새 `sprint-3B.sh`·`sprint-3B.mjs` 는 함께 돌고 `sprint-3B-android.sh` 는 `SPRINT3B_ANDROID=1` 이 없으면 `SKIP` 한 줄 + exit 0 입니다. **SKIP 은 통과 근거가 아니다.**
- **criteria.md §1**: `run-all.sh` exit 0, 어느 E2E 에서도 페이지 예외 1건이라도 나면 실패, 대기 제한(5000·5000·20000·3000) 유지.
- **평가자가 갱신할 스크립트(검수 때)** — 생성자가 `pubspec.yaml`·`pubspec.lock`·`app/android/` 를 바꾸므로 아래 검사가 의도된 변경으로 걸린다. 고치는 것은 평가자이고, 느슨하게 고쳐 통과시키지 않는다(허용은 계약 단계 1 의 패키지 이름만. `workmanager` 는 3C 검수 때 더한다).
  1. **`sprint-1T.sh` A31**: 비교가 `BASE(8bdef9f)..HEAD` 의 `pubspec.yaml` diff 라 새 패키지에 **걸린다.** 허용 목록(`flutter_riverpod`·`drift_dev`·`build_runner`·`rrule`)에 `connectivity_plus`·`integration_test` 를 더하고, 금지 목록에서 **`connectivity_plus` 를 뺀다**(CLAUDE.md §8 허락). 주의: 추출 정규식(`^\+[[:space:]]+[a-z_]+:`)이 `integration_test` 아래의 `sdk: flutter` 줄도 패키지로 읽으므로 그 줄은 제외해야 한다. `outside_plat`(lib 밖 플랫폼 분기 0)는 그대로 지켜야 하는 검사다.
  2. **`sprint-2.sh` A42**: 작업 폴더의 `pubspec.yaml` 을 스프린트 2 기준 커밋(`a9689c6`)과 비교하므로 `dependencies` 추가 0 이 깨진다. 허용: `dependencies` 에 `connectivity_plus`, `dev_dependencies` 에 `rrule`·`integration_test`. 나머지(금지 패키지·`intl` 직접·비밀값·새 env)는 그대로.
  3. **`sprint-3.sh` A1·A4**: 비교 범위가 **고정 커밋 범위**(`3fb5fed..cb4f2a1`, `BASE..END`)라 3B 의 `pubspec` 변경에 걸리지 않는다(스크립트에서 `HEAD` 비교 없음을 확인함). 평가자가 실행으로 확인한다.
  4. **`sprint-0.sh` A10**: 소스 매니페스트를 BASE 와 비교한다. 이 계약은 매니페스트를 바꾸지 않는다(B7). 바뀌면 평가자가 A10 을 갱신하고 평가 결과에 적는다.
  5. **`sprint-1T.sh` A29**: `lib/dev` 변경 0 비교. 이번에 `lib/dev` 를 바꾸지 않는다.
  6. **`sprint-0-android.sh`**: 이미 `SPRINT0_ANDROID=1` 일 때만 돈다. 앱 첫 화면이 3B 에서 바뀌지 않으므로 그대로.
  7. **`sprint-3.sh` 의 단위 집계**(R1): 이 스크립트는 지금 테스트 묶음에서 돈다 — A21 은 `auth_errors_test.dart` 테스트 최소 4개(지금 정확히 4개, 그래서 단계 3 의 9번은 지우지 않고 단정만 바꾼다), A10w 는 `inbox_errors_test.dart` 최소 5개, A33·D-notice 는 이름 패턴, 488행은 `inbox_screen.dart` 의 Q61 주석을 본다. 이 테스트 수·이름·주석을 유지한다(수정 대화상자를 더할 때 Q61 주석을 지우지 않는다).
- `sprint-1T.mjs`·`sync-acceptance.mjs`·`sprint-3.mjs`: 조작이 정확한 이름 일치(`exact`)라 행마다 `{제목} 수정` 버튼이 늘어도 그대로일 것으로 본다(평가자가 실행으로 확인). 인박스 화면 테스트(`inbox_screen_test`)의 기존 본문을 바꾸게 되면 `progress.md` 에 적는다.

## 평가자 확인 절차 (스크립트 이름)

- `harness/checks/sprint-3B.sh` (정적·단위·범위): B1~B7, B8~B11 과 B19~B21 의 테스트 집계(JSON 보고에서 기준별), 허용 경로·패키지·락 파일 비교, 계정 값·`app/build` 커밋 여부(B2), `supabase/` 불변.
- `harness/checks/sprint-3B.mjs` (웹, `./init.sh --test` 앱): B16 웹 U1 E2E 와 전 구간 페이지 예외 0(`FAIL PE`), 수정 대화상자가 웹에서 보이는지.
- `harness/checks/sprint-3B-android.sh` (에뮬레이터 `adb`, `SPRINT3B_ANDROID=1`): 맨 앞에서 「환경 확인과 중단 조건」 E0~E7, `adb install -r` 로 방금 만든 **계정 값 없는** 디버그 apk 를 올리고 `pm clear` 와 UI 로 다시 로그인한 뒤 B12~B15. 판정은 평가자의 `adb`·uiautomator(`content-desc`, `input text`)·`run-as`(`-wal`·`-shm` 포함 복사)·`logcat`(백그라운드 연속 수집, `-v epoch`)·`cmd connectivity airplane-mode`·기기 안 `nc -z`(호스트 이름). 시각은 모두 기기 시계(「시각과 로그 수집 규칙」). 스크립트 본문에 `run-all.sh` 가 찾는 원격 플래그 문자열을 넣지 않는다(R10, 평가자 메모). 사용자 토큰(service role 키 아님)으로 서버를 REST 로 확인하고 검사 데이터는 제목에 실행 시각을 붙여 끝에 R6 `purge_tasks(p_skip_trash)` 로 지운다.
- **`integration_test` 를 돌릴 때(B18)**: 순서를 지킨다. (1) 실행 전 `pm list packages`·`run-as` 로 앱·로컬 DB 유무를 기록한다. (2) 계약 단계 5 의 절차(저장소 밖 임시 파일, `trap` 으로 삭제)로 돌린다. (3) 실행 후 같은 확인을 해서 **앱이 지워졌는지·데이터가 남았는지**를 판정한다(생성자의 G3b 기록과 대조). 임시 파일이 남지 않았는지, `app/build` 가 git 제외인지 확인하고 일반 디버그 apk 를 다시 만든다. (4) **그 뒤에** B12~B15 스크립트를 돌린다(스크립트가 새로 설치하고 `pm clear` 한다). 반대 순서로 돌리면 평가자의 로그인·데이터가 지워진다.
- 직접: D1·D2. 스크립트 파일은 평가자가 쓴다(생성자는 만들지 않는다).

## 서버 변경 필요 여부

**필요 없다.** 이번에 서버가 하는 일은 기존 REST 읽기·쓰기·인증 갱신뿐이다(스프린트 3 의 원격 대응 그대로). 새 RPC·테이블·열이 없고 마이그레이션 파일 이름도 없다. JWT 만료 변경(H3)은 3C 검수 직전의 대시보드 설정이고 3B 에는 없다. 구현 중 서버 변경이 꼭 필요해지면 **멈추고 사람에게 알린다**(새 파일 `supabase/migrations/20261130…_<이름>.sql` 로만, `db-push-test.sh`(guard → 사람 확인 → 검사용 프로젝트 반영 → `db-test-remote.sh`)로만 반영, 시연용 프로젝트는 사람이 직접).

## 3C 계약으로 넘길 것

3C(ITEM-109, 주기 동기화 작업)는 **3B 가 통과한 뒤** 한다. 3C 계약을 쓸 때 아래를 이어받는다(이 계약의 먼저 커밋된 제안본 `deec2de` 의 옛 단계 6~8·기준 B10~B13·B19~B24 와 게이트 G2·G3a 의 내용을 버리지 않고 모았다). **3C 계약은 `deec2de` 의 옛 단계 6~8·B10~B13·B19~B24·G2·G3a 원문을 같이 읽고, 이 요약과 다르면 원문을 따른다**(단 H2 로 바뀐 「보내기」 부분은 이 요약 — 당겨오기만 — 을 따른다). 3B 가 이 계약에서 바꾼 공통 규칙(「시각과 로그 수집 규칙」의 기기 시계·logcat 연속 수집·호스트 이름 T0·넘으면 FAIL, 복구 표지 `debugPrint`, H9 의 빌드 직후 삭제와 로그 확인)은 3C 에도 그대로 쓴다.

1. **사람 결정**: 주기 작업은 **당겨오기만** 한다(H2, Q69 — 구독·대기열 보내기·알림 재예약 없음, 끊긴 동안 고친 것은 앱을 열 때만 올라간다는 알려진 한계). 간격은 `policies.dart` 상수 **15분**(H7 기본안, Q65 (1)). JWT 만료는 **3C 검수 직전에 사람이 300초로 바꾸고 끝나면 3600초로 되돌린다**(H3) — 3C 계약에 「검수 직전 사람에게 JWT 300초 요청」 단계를 적는다. 디버그 전용 일회성 작업 시작 수단(H8)은 G2 결과가 나쁠 때만 다시 묻는다. 패키지 `workmanager` 를 3C 에서 넣는다(평가자는 `sprint-1T.sh` A31·`sprint-2.sh` A42 허용 목록에 더한다).
2. **SQLite 동시 접근(옛 단계 6, Q71)**: `open_database.dart` 의 `driftDatabase` 에 `native: DriftNativeOptions(setup: …)` 로 `PRAGMA journal_mode=WAL`·`PRAGMA busy_timeout=<policies 값>`. `setup` 은 isolate 로 보내지므로 **닫힌 변수를 쓰지 않는 람다(타입은 추론)** 로 쓰고 최상위 상수를 읽는다. **`package:sqlite3` 를 직접 가져오지 않는다**(새 직접 의존이 되어 패키지 검사·린트에 걸린다). `shareAcrossIsolates` 는 켜지 않는다 — `drift_flutter 0.3.1` 문서(`lib/src/connect.dart` 53~61줄)가 「`IsolateNameServer` 로 찾기 때문에 서로 독립한 Flutter 엔진 사이에서는 동작하지 않는다」고 하며, 백그라운드 작업은 별도 엔진이다. 게이트 G3a: 임시 폴더 파일 DB 두 연결의 동시 쓰기가 busy timeout 안에서 성공하고 `SQLITE_BUSY` 없음, PRAGMA 값 확인. DB 파일 경로를 `progress.md` 에 적는다(평가자가 `-wal`·`-shm` 도 복사).
3. **앞으로 올 때 로컬 관찰 다시 읽기(옛 단계 4 의 14번, Q71)**: 다른 엔진(백그라운드)이 쓴 행은 본체의 `watch` 에 알림이 가지 않으므로, 앱이 `resumed` 가 될 때 drift `markTablesUpdated` 로 관찰 스트림을 다시 읽게 한다. 옛 기준 B12(단위: 다른 연결이 쓴 행이 `resumed` 처리 뒤 `watch` 에 나온다).
4. **백그라운드 진입점(옛 단계 7, Q65·Q69)**: 순수 부분 `lib/data/sync/background_pull.dart` — 주입(세션 확인·DB 열기·원격·`Clock`·`Scheduler`·로그). (가) 세션 없음 → DB 열기 0·원격 0·결과 `noSession`, (나) 세션 있음 → `pull()` 한 번(구독 0·보내기 0·알림 재예약 0)·DB 닫음·결과 `pulled`, (다) 오류(네트워크·원격·DB·세션 갱신) → 예외 없이 `error`, DB 닫힘, (라) 표지 로그 `[sync-periodic-pull] start` / `[sync-periodic-pull] end pulled|noSession|error`(값·제목·토큰 없음). 플랫폼 부분 `lib/platform/background_sync/{background_sync.dart(조건부 내보내기: 웹·테스트 = 스텁), android/…}` — 세션이 있을 때만 `registerPeriodicTask`(고유 이름 `sync-periodic-pull`, 간격 상수, `keep`), `@pragma('vm:entry-point')` 진입점에서 `DartPluginRegistrant.ensureInitialized()` 뒤 같은 환경 값으로 Supabase 초기화·저장된 세션 복원. 웹 빌드 산출물에 `workmanager`·`sync-periodic-pull` 문자열 0. 옛 기준 B13(단위)·B24: 로그인한 뒤 `dumpsys jobscheduler` 에 이 앱의 WorkManager 작업이 **하나** 있고 **앱을 두 번 열어도 하나**다, 로그아웃 상태·새로 설치한 로그인 전 상태에서는 등록이 없다(**`pm clear` 후 로그인 화면에서 확인** — 3C 평가자 스크립트의 준비 단계에서), 간격은 `policies.dart` 상수와 같다, **로그아웃 때 취소는 4단계(Q17)라 보지 않는다**.
5. **갱신 토큰 경합(Q70)**: 본체와 백그라운드가 같은 갱신 토큰을 따로 갱신하면 세션이 깨질 수 있다. 완화 방식은 구현자가 정해 Q65 메모·`progress.md` 에 적는다(예: 백그라운드는 자동 갱신 타이머 없이 만료일 때만 한 번 갱신해 같은 저장소에 쓰고, 앱은 `resumed` 때 저장된 세션을 다시 읽는다). 옛 기준 B22: 접근 토큰 만료 상태에서 (가) 프로세스가 죽은 채 작업이 갱신 → 앱을 열면 로그인 화면이 아니고 수정이 올라감, (나) 프로세스가 살아 있는 채 작업이 갱신 → **재사용 허용 시간(기본 10초)보다 길게 60초 이상 기다린 뒤** 앞으로 → 로그인 화면 아님·수정이 올라감. **저장된 갱신 토큰의 해시(sha256)만** 작업 전후로 비교해 바뀌지 않았으면 그 실행은 무효(값은 출력·저장하지 않음, `run-as` 로 `shared_prefs/FlutterSharedPreferences.xml`). **접근 토큰 만료는 같은 prefs 파일의 `exp` 로 확인한다**(값은 출력하지 않음, 만료되지 않았으면 판정 무효). **60초 이상 기다리지 않은 (나)는 판정 무효.** **두 경우 모두 이후 앞으로 올 때 당겨오기도 인증 오류 없이 돈다.**
6. **만료 토큰의 끊긴 채 콜드 스타트(옛 B19, Q72)**: 로그인 → 비행기 모드 → 접근 토큰 만료까지 기다림(JWT 300초. **만료 시각은 로그인 응답의 `expires_in` 또는 prefs 의 `exp` 로 안다**, 값은 출력하지 않음) → 제목 수정 → `am force-stop` → `am start` → 받은편지함·고친 제목이 보임 → 복구 뒤 T0 부터 `SYNC_PULL_LIMIT_MS` 안에 세션이 갱신되고 서버에 올라감. 5번과 같은 기다림으로 만든다.
7. **게이트 G2 (강제 실행, 옛 단계 7 의 24번)**: (가) 등록 직후 자동 첫 실행이 있는지 표지로 확인, (나) `dumpsys jobscheduler` 에서 작업 번호를 **매번 다시 읽어** `cmd jobscheduler run -f io.github.ppnavillera.halilapp <번호>` 를 ① 마지막 실행으로부터 간격(15분) 이상 지난 뒤, ② 간격 안에서 돌려 본다. ①은 표지 쌍이 나와야 한다. ②가 건너뛰어지면(표지 없음, `WM-…` 로그) 평가자는 실행마다 직전 실행(자동 포함)으로부터 한 간격 이상 띄운다(평가에 1시간 넘게 걸릴 수 있다 → H8). 어느 때도 표지가 안 나오면 그때만 중단. **기준은 디스패치가 아니라 표지 로그다.**
8. **ITEM-109 판정(스프린트 3 평가자 차단 1, 옛 B20·B21)**: (가) **무효 검사 먼저** — 앱을 홈으로, 웹에서 X 추가, 작업을 돌리지 않은 채 네트워크를 끊고 앱을 앞으로 → X 가 **없다**. **무효 검사에서 X 가 보이면 판정 무효이자 FAIL.** 본 검사 — 웹에서 Y 추가 → 강제 실행 → `start`·`end pulled` 표지 확인(강제 실행 시각 이후) → 네트워크를 끊고 앱을 앞으로 → Y 가 **있다**(프로세스가 살아 있는 이 경로는 3번의 다시 읽기가 필요하다). **작업을 한 번 더 돌려 표지 쌍이 한 번 더 나온다**(G2 가 정한 간격을 띄워). (나) **프로세스가 죽은 상태** — `am kill`(안 되면 `run-as … kill`) + `pidof` 확인(**`force-stop` 은 예약을 지우므로 쓰지 않는다**) → 웹에서 Z 추가 → 강제 실행 → `end pulled` → 끊고 `am start` → Z 가 있다.
9. **logcat 청결(옛 B23 의 3C 구간)**: 3C 전 구간에 `FATAL EXCEPTION`, `Unhandled Exception`, `SQLITE_BUSY`, `database is locked`, `SQLiteDatabaseLockedException`, `ANR in io.github.ppnavillera.halilapp`, `refresh_token_already_used`, `Invalid Refresh Token` 0건.
10. **`integration_test` 의 3C 범위(옛 단계 9 의 (나))**: 백그라운드 진입점의 순수 부분을 같은 기기·같은 SQLite 파일(WAL)에서 직접 불러, REST 로 만든 할 일이 화면을 열지 않고도 로컬 DB 에 들어오고 본체 쪽 연결과 같이 열려 있어도 `SQLITE_BUSY` 가 없다. 3B 의 G3b 결과(앱이 지워지는지)와 단계 5 의 계정 값 다루기 절차(H9 조건)를 그대로 쓴다.
11. **알려진 위험**: 별도 엔진의 Supabase 초기화와 SQLite 동시 접근, 갱신 토큰 경합, 다른 엔진의 쓰기가 `watch` 에 안 닿음(앱이 이미 앞에 있을 때는 낡아 보일 수 있다), 강제 실행이 간격 안에서 건너뛰어짐, `force-stop` 은 예약을 지움, 배터리 최적화·제조사 정책으로 주기 작업 지연(검사는 `adb` 강제 실행), 백그라운드가 같은 엔진이라는 가정이 틀리면 계약이 달라짐(G2 에서 확인).
12. 관련 질문: **Q65**(3B 계약 메모 있음), **Q69·Q70·Q71**(이미 적음), Q72 의 만료 토큰 갈래.

## 평가자 수정 요청
- 1회차(2026-11-29): 차단 8건 + 권장 R1~R10. 내용은 맨 아래 「평가자 검토 › 1회차」.
- 2회차(2026-11-29): 차단 없음 — 승인. 확정 해석·권장 P1~P6 은 맨 아래 「평가자 검토 › 2회차」.

## 협상 기록 (최대 2회)
| 회차 | 요청 | 반영 |
|------|-----|-----|
| 1 | (generator 2026-11-29) 제안. 먼저 ITEM-107~109 한 계약으로 커밋했다(`4264ac9`, 보강 `deec2de`). 같은 날 사람 결정 H1(3B/3C 나눔)·H2(당겨오기만)·H3(JWT 300초는 필요한 스프린트 검수 직전)·H9(계정 값 apk 허락, 조건 있음)와 H4~H8 기본안을 받아 이 계약을 ITEM-107·108 로 좁혀 다시 썼다. 109 쪽은 「3C 계약으로 넘길 것」에 보존했고 옛 번호는 「기준 번호 대응표」. 평가자 검토 전 | **수정 요청**(evaluator 1회차, 2026-11-29). 차단 8건 + 권장 R1~R10 (아래 「평가자 검토 › 1회차」) |
| 2 | (generator 2026-11-29) 차단 1~8 모두 반영, 권장 R1~R9 반영, R10 은 평가자 메모(맨 위 「1회차 수정 요청 반영표」). 기준 번호는 그대로이고 새 게이트 G6. 차단 5 는 평가자 제안(G4 결과에 따라 조회 갈래를 고름)을 「구독을 먼저 걸고 늘 조회로 첫 값을 채움, 늦은 조회는 버림」으로 구현해 두 갈래 모두에서 맞게 했고 G4 는 그 방식이 맞는지 정하는 게이트로 둠 — 이견이 아니라 같은 목적의 한 방식이다. Q68 에 구현 메모를 덧붙임(`docs(spec)` 따로) | **승인**(evaluator 2회차, 2026-11-29). 차단 없음. 차단 5 의 방식은 받아들임(이견 아님). 확정 해석·권장 P1~P6 은 「평가자 검토 › 2회차」 |

## 평가자 검토

### 1회차 (evaluator, 2026-11-29, HEAD `0baa0f8`) — 수정 요청

- **실제로 돈 모델: Opus 5.5 (`claude-opus-5-5`).** 새로 시작한 평가자다(스프린트 3 의 평가자와 다른 세션).
- 대상: ITEM-107·108. `features.json` 에서 107·108 = `3B`, 109 = `3C` 이고, `progress.md` 순서 표에 5-1 `3B`·5-2 `3C` 줄이 있으며, `sync-contract.md` §1.2 A1~A3 「시작」 = 3B 인 것을 파일에서 확인했다. steps 대응: 107 ① ② → B12, ③ ④ → B13 / 108 ①~③ → B14.
- 서버(H0)가 멈춰 있어 E0·E7·B13~B17 처럼 서버가 필요한 확인은 하지 않았다 → **서버 복구 뒤 확인**. link 는 바꾸지 않았고 앱 데이터를 지우는 명령은 쓰지 않았다.

**이번 검토에서 실행으로 확인한 것** (로그 `harness/checks/artifacts/sprint-3B-contract-review-env.log`, 화면 `…/sprint-3B-contract-review-app.png`)

| # | 결과 | 계약과 맞나 |
|---|---|---|
| E1 | 호스트 여유 **22Gi** | 기준(10Gi) 이상. 계약의 「29Gi」는 낡았다(R3) |
| E2 | `emulator-5554 device`, `sys.boot_completed=1`, API 35 | 맞다 |
| E3 | `/data` 여유 3.3G (5.8G 중) | 맞다 |
| E4 | 기본 입력기 Gboard `LatinIME`, 선택 subtype 해시 `1594443099` = **English (US) qwerty (`en_US`)**. 입력 시험(`input text abc`)은 앱 로그인 화면이 필요해 하지 않았다(지금 설치된 앱은 0단계 화면 「할일앱 · 0단계 위험 확인」을 띄우는 옛 apk) | subtype 은 확인됨, 입력 시험은 검수 때 |
| E5 | 런처 화면에서 `uiautomator dump` **29181·11246·11505ms**(연속 3번 10초 초과 = 계약 문구 그대로면 지금 중단). 앱 안: 띄운 직후 3번은 `null root node returned by UiTestAutomationBridge`(4150~6514ms), 15초 뒤 4899·3989·3826ms. 기기 load average 약 8, 여유 메모리 약 215MB | 측정 위치가 정해지지 않았다(R2) |
| E6 | `cmd connectivity airplane-mode enable` → `airplane_mode_on=1`, 기본 네트워크 `none`, `ping`·`nc` 도달 불가. `disable` 뒤 **9초** 만에 IP 로 TCP 도달. 끝에 0 으로 되돌림. 기기에 `nc`·`ping`·`toybox` 있음, `nslookup`·`getent` 없음. `logcat -v epoch` 동작 | 맞다. T0 정의는 차단 2 |
| E0·E7 | 서버 일시정지(H0) | 서버 복구 뒤 확인 |

**계약 주장 대조** (파일을 읽어 확인)

- `sprint-1T.sh` A31: 추출 정규식 `^\+[[:space:]]+[a-z_]+:` 이 `+    sdk: flutter` 를 `sdk` 로 읽는다 — 맞다. 금지 목록에 `connectivity_plus` 가 있다 — 맞다. `outside_plat` 유지 — 맞다.
- `sprint-2.sh` A42: `deps()` 는 두 칸 들여쓴 이름(`^  (\w+):`)만 읽어 `sdk:` 는 걸리지 않는다. `dep_added` 0·`dev_added ⊆ {rrule}` 라 `connectivity_plus`·`integration_test` 에 걸린다 — 계약 2번이 맞다.
- `sprint-3.sh` A1·A4: `BASE=3fb5fed`·`END=b338996`·`FIX_END=cb4f2a1` 고정 범위 — 맞다. **단 `sprint-3.sh` 의 단위 집계 `unit()` 은 지금 테스트 묶음에서 돈다**: A21 은 `auth_errors_test.dart` 최소 4개(지금 정확히 4개), A10w 는 `inbox_errors_test.dart` 최소 5개, A33·D-notice 는 이름 패턴, 488행은 `inbox_screen.dart` 의 Q61 주석을 본다(R1).
- `sprint-0.sh` A10: 작업 폴더 소스 매니페스트를 BASE `031a3b7` 와 비교 — 맞다.
- `run-all.sh`: `sprint-*`·`sync-*` 를 모두 돌리고, 스크립트 본문에서 `--remote|--linked|--db-url|--project-ref`·`db-(push-test|test-remote).sh` 문자열을 찾으면 전부 중단한다(R10).
- 엔진: `_runPull()` 이 실패하면 `_scheduleRetry()`(`syncRetryIntervalMs` = 3000)가 보내기와 당겨오기를 다시 건다. 그래서 **끊긴 동안 당겨오기가 한 번이라도 실패했으면 복구 뒤 재시도 타이머만으로도 5000ms 안에 당겨온다** — B13 (다) 표지가 필요한 이유이고, 표지가 없는 B14 가 복구 경로를 가리지 못하는 이유다(차단 5).
- 같은 행 연속 수정은 합쳐지지 않는다: `rpc_queue_test.dart` 132행(A24) — 항목 2건, version +2. 차단 4 의 판정 근거.
- `app/.gitignore` 29행 `/build/`·24행 `.dart_tool/`, 루트 `.gitignore` 의 `harness/checks/artifacts/` 로 모두 git 무시됨(`git check-ignore -v`).
- `app/analysis_options.yaml` 에 `avoid_print` 가 켜져 있다(차단 1).
- `app/integration_test/` 에는 지금 `.gitkeep` 만 있다.

**H3 판단(3B 에 JWT 300초가 필요 없다)**: **맞다.** ITEM-107·108 steps 와 sync-contract A1~A3 의 기대 결과 어디에도 접근 토큰 만료가 없다. 평가자 스크립트는 `pm clear` 뒤 새로 로그인하므로 B12~B14 는 접근 토큰 수명(3600초) 안에서 끝난다. 토큰이 유효했다는 근거를 남기는 것은 R4.

**H9 조건 대조**

| H9 조건 | 계약 | 판정 |
|---|---|---|
| 저장소 밖 임시 파일 | 15 (가) `mktemp`, 권한 600, 네 줄만 | 있음 |
| **빌드 직후 삭제** | 15 (나) 「명령이 끝나는 즉시(`trap`)」, 더 이르게는 「구현자가 확인해 적는다」(선택) | **약해짐 → 차단 6** |
| 계정 값 든 apk 커밋·공유 금지 | 15 (다), 만들지 않는 것, B2 | 있음 |
| `app/build` 가 git 제외인지 확인 | 15 (다) `git check-ignore`, B18 | 있음 |
| 값을 명령 줄·로그·커밋에 적지 않음 | 15 (가)(라), B2 | 명령 줄·커밋은 있음. **로그**: 시험 실패 출력이 칸의 글자를 찍을 수 있는데 확인 절차가 없다 → 차단 6 |

**차단 (고쳐야 승인)**

1. **복구 표지가 logcat 에 나온다는 보장이 없다 (단계 6, B13 (다)).** 디버그 apk 에서 `dart:developer` 의 `log()` 는 logcat 에 나오지 않고, `print` 는 `avoid_print` 에 걸려 `flutter analyze` 0(B6)과 부딪친다. 고칠 문구(단계 6 끝): 「표지는 `debugPrint('[sync-recovery] recovered')` 로 남긴다(디버그 apk 에서 logcat 태그 `flutter`). `dart:developer` `log`·`print` 는 쓰지 않는다.」
2. **T0 가 이름 해석을 포함하지 않을 수 있고, 「한 번 더 돈다」는 sync-contract §2 를 느슨하게 한다 (B13·B14).** E6 에서 IP 도달은 9초였지만 IP 도달은 링크만 증명한다. Q68 이 말한 위험(이름 해석이 늦음)이 바로 이 구간이다. 또 §2 는 「넘으면 FAIL」인데 B13 은 한 번 넘어도 다시 돌게 한다. 고칠 문구: 「T0 = 비행기 모드를 끈 뒤 기기 안에서 `nc -z -w 2 <검사용 프로젝트 호스트 이름> 443` 이 처음 성공한 시각(호스트 **이름**으로, 이름 해석 포함. 호스트 이름은 출력하지 않는다). IP 로 재지 않는다.」 B13 의 「한 번 넘으면 … 한 번 더 돈다. 두 번 모두 넘으면 FAIL」을 「넘으면 FAIL. 걸린 시간·logcat 을 artifacts 에 남긴다」로 바꾼다. (호스트가 지금 NXDOMAIN 이라 `nc` 이름 해석은 서버 복구 뒤에만 시험할 수 있다.)
3. **B13 (다)의 시계가 하나가 아니고, logcat 을 끝에 덤프하면 표지를 잃을 수 있으며, 「행이 DB 에 들어오기 전」 순서 조건은 맞는 구현도 떨어뜨릴 수 있다.** logcat `-v epoch` 는 기기 시계, DB 복사 폴링은 호스트 시계다. 몇 분짜리 실행에서 `logcat -d` 는 링 버퍼가 돌아 표지를 잃을 수 있다(B15 도 같다). 또 위 엔진 대조대로 재시도 타이머가 표지보다 먼저 당겨올 수 있어, 「표지 → 행」 순서를 통과 조건으로 두면 플러그인 경로가 살아 있어도 FAIL 이 난다. 고칠 문구: 「B12~B15 의 시각은 모두 **기기 시계**로 적는다(비행기 모드 끈 때·T0·DB 복사 폴링 시작마다 `adb shell date +%s%3N`, logcat 은 `-v epoch`). logcat 은 스크립트 시작에 `logcat -c`(되면 `logcat -G` 로 버퍼를 키움) 뒤 **백그라운드로 파일에 계속 받고** 판정은 그 파일로 한다. (다) 표지가 **비행기 모드를 끈 시각 이후, T0 + `SYNC_PULL_LIMIT_MS` 이전**에 1번 이상 있다. 표지와 (나) 행이 처음 보인 폴링의 앞뒤는 기록만 한다(재시도 타이머가 먼저 당겨올 수 있어 통과 근거로 쓰지 않는다). 복구 → 당겨오기 연결은 B9 가 본다.」
4. **sync-contract A2 의 「대기열이 순서대로」가 기기에서 한 번도 돌지 않는다 (B12·B13).** B12~B14 는 각각 쓰기 한 건뿐이라 순서를 볼 수 없다. §1.2 는 수단을 에뮬레이터로 적었다(단위 테스트 A24 는 있지만 그것으로 갈음하지 않는다). 고칠 문구: B12 「끊긴 동안 같은 할 일 X 의 제목을 **두 번** 고친다(값1 → 값2, `저장` 각각). (가)(나)는 값2 로 본다.」 B13 (가) 「T0 부터 `SYNC_PULL_LIMIT_MS` 안에 서버의 X 제목이 값2 이고 `version` 이 끊기 전 + 2 다(두 항목이 순서대로 모두 나감). 폴링 중 값2 다음에 값1 이 보이면 FAIL.」
5. **「첫 값은 복구가 아니다」 규칙과 끊긴 채 콜드 스타트가 부딪칠 수 있다 (단계 2 의 5번, G4, B8, B14).** `onConnectivityChanged` 가 구독 직후 현재 상태를 내보내지 않으면, 비행기 모드에서 켠 앱에는 연결이 올라올 때의 `[wifi]` 가 첫 값이라 복구가 0번이다. 그래도 B14 는 재시도 타이머(3000ms)만으로 5000ms 안에 통과하므로, 지금 기준으로는 **껐다 켠 뒤의 복구 경로가 죽어 있어도 알 수 없다.** G4 를 「기록용」으로 두면 이 갈래를 누구도 정하지 않는다. 고칠 문구: 단계 2 의 5번 「"첫 값" 은 구독을 시작할 때의 **현재 상태**다. 플러그인이 구독 직후 현재 상태를 내보내지 않으면(G4) 변환은 `checkConnectivity()` 결과를 첫 값으로 쓴다. 그래서 끊긴 채 켠 앱이 처음 연결되는 것도 복구 1회다.」 G4 를 「이 갈래를 정하는 게이트(중단 조건은 아님), 결과와 고른 갈래를 `progress.md` 에」로. B8 에 「현재 상태 조회로 첫 값을 채우는 경우: 조회 `none` 뒤 `[wifi]` → 1 / 조회 `wifi` 뒤 `[wifi]` → 0 / 조회 실패 → 예외 없이 이후 값으로 계속」(고른 갈래에 맞는 줄). B14 에 한 줄 더 「비행기 모드를 끈 뒤 B13 (다)와 같은 창 안에 복구 표지가 있다(다시 켠 앱의 복구 경로)」. 임시 처리 표 B11·B14 줄에 Q68 을 더한다.
6. **H9 「빌드 직후 삭제」가 「명령 끝 삭제」로 약해졌고, 실행 로그의 계정 값 확인이 없다 (단계 15 (나), B18).** `flutter test` 는 빌드 뒤 설치·실행이 몇 분 걸릴 수 있어 그동안 파일이 남는다. 고칠 문구: 15 (나) 「실행 스크립트는 `flutter test` 출력을 한 줄씩 읽어 **빌드 완료 줄(`✓ Built …apk`) 또는 `Installing …` 줄이 처음 나오면 바로** 임시 파일을 지운다. `trap` 은 실패·중단 때의 보조다. 그 줄을 잡지 못하면 멈추고 사람에게 「명령 끝 삭제」로 바꿔도 되는지 묻는다.」 (마) 「`flutter test` 출력은 `harness/checks/artifacts/` 에 저장하고, 끝난 뒤 계정 이메일·비밀번호와 일치하는 줄 **수만** 센다(값은 출력하지 않는다). 0 이 아니면 그 로그를 지우고 `progress.md` 에 적는다.」 B18 에 「임시 파일이 빌드 완료 줄 직후 지워졌다(스크립트가 남긴 시각)」, 「실행 로그의 계정 값 일치 0」.
7. **넘겨받은 요구 하나가 반영표에서 빠졌다.** 스프린트 3 「3B 계약으로 넘길 것」 1 은 「앱을 껐다 켜도 대기열(새 항목 종류 `update_row`·`rpc` 에서도)」인데 B14 는 `update_row` 만 본다. 화면에서 만들 수 있는 다른 종류는 1T 삭제 버튼의 `trash_tasks` 다(`rpc` 종류는 화면에서 부를 곳이 없다). 고칠 문구(둘 중 하나): (가) B14 「끊긴 동안 다른 할 일 Y 를 삭제 버튼으로 지운다. 껐다 켠 뒤 `write_queue` 에 X 의 `update_row` 2건과 Y 의 `trash_tasks` 1건이 남아 있고, 복구 뒤 T0 부터 `SYNC_PULL_LIMIT_MS` 안에 서버에서 Y 가 R4 삭제 상태다」 + 단위 테스트 「파일 DB 를 닫았다 다시 열어도 `update_row`·`rpc`·`trash_tasks` 항목이 순서대로 남는다」(명세 추적 00 §8.1 쓰기 줄). (나) 빼기로 하면 반영표 「넘길 것 1」 줄에 뺀 것과 이유를 적는다.
8. **「3C 계약으로 넘길 것」이 `deec2de` 원문보다 몇 가지를 잃었다.** 109 판정에 직접 걸리는 것이라 승인 전에 보탠다. (가) 8번(옛 B20): 「무효 검사에서 X 가 보이면 판정 무효이자 FAIL」, 「작업을 한 번 더 돌려 표지 쌍이 한 번 더 나온다(G2 가 정한 간격을 띄워)」. (나) 5번(옛 B22): 「접근 토큰 만료는 같은 prefs 파일의 `exp` 로 확인한다(값은 출력하지 않음)」, 「60초 이상 기다리지 않은 (나)는 판정 무효」, 「두 경우 모두 이후 앞으로 올 때 당겨오기도 인증 오류 없이 돈다」. (다) 4번(옛 B24): 「앱을 두 번 열어도 등록은 하나」, 「`pm clear` 후 로그인 화면에서 등록 없음」, 「로그아웃 때 취소는 4단계(Q17)라 보지 않는다」. (라) 6번(옛 B19): 「만료 시각은 로그인 응답의 `expires_in`(또는 prefs `exp`)로 안다」. (마) 머리말에 「3C 계약은 `deec2de` 의 옛 단계 6~8·B10~B13·B19~B24·G2·G3a 원문을 같이 읽고, 이 요약과 다르면 원문(H2 로 바뀐 보내기 부분 제외)을 따른다」.

**권장 (승인을 막지 않음)**

- R1. **`sprint-3.sh` 단위 집계와 부딪치지 않게**: 단계 9 는 `auth_errors_test.dart` 의 테스트를 지우지 말고 단정 줄만 바꾼다(A21 이 최소 4개를 센다). `inbox_errors_test.dart` 의 테스트 수(A10w 최소 5)와 `inbox_screen.dart` 의 Q61 주석(488행)을 유지한다. 「회귀 확인」에 7번으로 적는다.
- R2. **E5 측정 위치**: 「앱의 받은편지함이 그려진 뒤 앱 안에서 잰다. `null root node` 오류는 실패가 아니라 다시 시도(최대 30초)」로 적는다. 런처 기준이면 지금 이미 중단이다. 기기 부하(load 약 8, 여유 메모리 약 215MB)가 크면 사람이 콜드 부팅(`-no-snapshot-load`)을 고려한다.
- R3. 「알려진 위험」·E1 의 호스트 여유를 22Gi 로 고친다. E4 의 「미확인」은 「subtype English (US) 확인됨(2026-11-29 평가자), 입력 시험은 검수 때」로.
- R4. **토큰이 유효했다는 근거**: B14 의 `am start` 직전에 `run-as` 로 `shared_prefs/FlutterSharedPreferences.xml` 의 세션 `exp` 가 기기 시각보다 미래인지 **비교만** 한다(값은 출력하지 않음). 로그인에서 50분이 넘으면 다시 로그인하고 그 회차는 다시 돈다.
- R5. **BASE·B1 제외 범위**: `0baa0f8` 은 계약과 함께 `features.json`(ITEM-109 `sprint` 한 줄)·`progress.md`(3C 줄)를 바꿨다. B1 에 「`0baa0f8` 의 `features.json`·`progress.md` 변경분은 사람 결정(H1) 반영분으로 제외」를 고정해 적는다. 7행의 「(이 계약 작성 때 아직 안 됐을 수 있다)」는 낡았다.
- R6. **B12 (가) 시간 정의**: 「`저장` 입력 시각부터 **새 값이 처음 보인 폴링의 시작 시각**까지」로 적고, DB 복사 한 번의 왕복 시간을 E 단계에 기록한다(3000ms 의 몇 할을 쓰는지). DB 파일 경로와 저널 모드는 3B 의 `progress.md` 에 적는다(지금은 저널 모드만, 경로는 3C 몫으로 적혀 있음).
- R7. 접근성 이름 목록에 로그인 세 칸·`동기화 오류` 도 uiautomator `content-desc` 로 보여야 한다고 적는다(스프린트 3 차단 3 (가) 원문).
- R8. 빌드 캐시(`app/.dart_tool/flutter_build/*/`, `app/build/app/intermediates/`)에도 계정 값이 남는다. git 은 무시한다(확인함). 「복사·공유 금지」의 대상에 넣고, B18 에 `git ls-files app/build app/.dart_tool` 이 비어 있는지를 더한다.
- R9. 조건부 내보내기를 `dart.library.io` 로 가르면 VM 테스트도 안드로이드 구현을 고른다. 플러그인 채널이 없어 생기는 오류는 변환이 삼키지만, 테스트에서 실제 플러그인을 부르지 않도록 주입 지점을 두는 것을 권한다.
- R10. 평가자 메모: `sprint-3B-android.sh` 본문에 `run-all.sh` 가 찾는 원격 플래그 문자열을 넣지 않는다.

**H4~H8 기본안**: H4(`http` 이동 안 함)·H6(평가자가 E3·E4 확인)은 받아들인다. **H5 는 사람 확인 필요 그대로**다 — 평가자는 정해진 것으로 보지 않고, 환경 때문에 「확인 불가」가 나면 그 회차를 평가 결과 「확인 필요」에 적는다(criteria.md 「동기화」는 확인 불가를 8점 미만으로 친다). H7·H8 은 3C 몫.

**스프린트 3 평가자 차단 1~3·R6·P5 가 풀렸는지**

| 원문 | 3B 에서 | 판정 |
|---|---|---|
| 차단 1 (109) | 3C 「넘길 것」 1·4·5·7·8·9 | 이관, 보존됨 — 단 차단 8 의 세부 |
| 차단 2 (재는 시작점, 없음 확인은 끝까지) | B12 (다)·B13·B14, 보류 쓰기 없는 복구는 통과 기준 | 방향은 맞음 — T0 의 이름 해석·재시도 조항은 차단 2 |
| 차단 3 (가) 평가자 adb 판정, `content-desc` | B12~B15, 단계 8 | 있음 — 이름 목록은 R7 |
| 차단 3 (나) 실행 명령, PHASE 사이 데이터 유지, 끝날 때 앱을 지우는지 먼저 | G3b(단계 14)·16·B18·「평가자 확인 절차」 순서 | 있음 |
| R6 (호스트 여유) | E1·E3 | 있음 — 값은 R3 |
| P5 (웹 U1 E2E) | B16 | 있음 |
| 넘길 것 1 의 「`update_row`·`rpc` 에서도」 | 없음 | 차단 7 |

**그대로 받아들인 것**: 3B/3C 경계(B 기준에 109 갈래 없음, G2·G3a·`workmanager`·WAL 은 3C), 패키지 범위(B2, `workmanager` 없음, drift·sqlite3 락 불변), 서버 불변(B3, 새 RPC·테이블·열 없음), 플랫폼 분리(B4), 정책 값(B5), 소스 매니페스트 불변(B7), B9~B11 단위 기준, B12 의 무효 검사·없음 확인 끝까지 대기, B13 의 「보류 쓰기 없는 복구」를 통과 기준으로 둔 것, B15 패턴 목록, 웹 U1 E2E(B16), 회귀(B17 — criteria.md §1 그대로: `run-all.sh` exit 0, 페이지 예외 1건이라도 실패, 5000·5000·20000·3000, SKIP 은 통과 근거 아님), 임시 처리 표시 표(Q61·Q68·Q72·Q73 은 통과의 명세 근거로 세지 않음 — 차단 5 로 B14 줄에 Q68 추가), 평가자가 갱신할 스크립트 목록 1~6(위 대조대로 맞음, R1 을 더함), 새 스크립트 이름 셋(`sprint-3B.sh`·`sprint-3B.mjs`·`sprint-3B-android.sh`), 「평가자 확인 절차」의 `integration_test` → 평가자 스크립트 순서. `docs/` 명세 파일을 바꿔야 하는 것은 없다.

**평가자 스크립트 계획 (승인되면 이대로)**

- 기존 스크립트 갱신(검수 때): `sprint-1T.sh` A31(허용에 `connectivity_plus`·`integration_test`, 금지에서 `connectivity_plus` 빼기, `sdk` 줄 제외), `sprint-2.sh` A42(`dependencies` 허용 `connectivity_plus`, `dev_dependencies` 허용 `rrule`·`integration_test`). 그 밖은 고치지 않고 돌린다. 느슨하게 고치지 않는다.
- `sprint-3B.sh`: B1~B7(비교 끝은 구현 마지막 커밋으로 고정), B8~B11·B19~B21 은 `flutter test -r json` 에서 기준별 집계, 계정 값 일치 수(값 출력 없음).
- `sprint-3B.mjs`: B16, 전 구간 `FAIL PE`.
- `sprint-3B-android.sh`(`SPRINT3B_ANDROID=1`): E0~E7 → 계정 값 없는 apk `install -r` → `pm clear` → UI 로그인 → B12~B15(기기 시계, 백그라운드 logcat, 호스트 이름 T0). 검사 데이터는 RPC R6 `purge_tasks(p_skip_trash)` 로 지운다.

### 2회차 (evaluator, 2026-11-29, HEAD `5199098`) — 승인

- **실제로 돈 모델: Opus 5.5 (`claude-opus-5-5`).** 1회차와 같은 평가자가 이어서 했다.
- 대조한 것: 계약 `40bb5a0`, Q68 메모 `5199098`. 1회차 검토 본문은 바뀌지 않았다(`b0e2483` 과 지금 파일의 해당 구간이 같다). 기준 번호 B1~B21·D1·D2 그대로, 새 이름은 G6 뿐이다.
- 서버(H0)가 아직 멈춰 있어 실행 확인은 하지 않았다 — 호스트 이름 T0(`nc -z`), E0·E7, B13~B17 은 **서버 복구 뒤**. 에뮬레이터에도 이번 회차에는 아무 명령을 보내지 않았다.

**1회차 차단이 풀렸는지**

| 1회차 | 판정 | 확인한 곳 |
|---|---|---|
| 차단 1 표지 출력 | 풀림 | 단계 2 의 6번: `debugPrint('[sync-recovery] recovered')`, `log`·`print` 금지와 이유 |
| 차단 2 T0·재시도 조항 | 풀림 | 「시각과 로그 수집 규칙」 T0 = 호스트 **이름**으로 `nc -z -w 2 … 443` 첫 성공, 이름 출력 안 함, 서버 복구 뒤에만 시험. 「넘으면 FAIL, 다시 돌려 통과시키지 않는다」(같은 절 끝, B13 끝). 「한 번 더 돈다」 문장 없음(파일 검색) |
| 차단 3 시계·logcat·순서 | 풀림 | 같은 절: 모든 시각 기기 시계(`date +%s%3N`), logcat `-c`·`-G` 뒤 백그라운드 연속 수집, `-d` 덤프 금지, 「처음 보인 시각 = 폴링 시작 시각」. B13 (다) 창 = 끈 시각 이후 ~ T0 + `SYNC_PULL_LIMIT_MS`, 순서는 기록만. B15 비고. E8 기록 |
| 차단 4 대기열 순서 | 풀림 | B12 두 번 수정, B12 (다) version 그대로, B13 (가) 값2·version +2·값2 다음 값1 이면 FAIL, 근거 `rpc_queue_test` A24 |
| 차단 5 첫 값·콜드 스타트 | 풀림 | 단계 2 의 5번, G4 (가)~(라), B8 새 경우 넷, B14 (마), 임시 처리 표 B11·B14 줄 Q68, Q68 메모 |
| 차단 6 H9 | 풀림 | 15 (나) G6(빌드 완료/설치 줄을 보면 바로 삭제, `trap` 보조, 못 잡으면 멈추고 묻기), 15 (마) 로그 일치 줄 수만, B18 두 조건, 한눈에 표 단계 5 |
| 차단 7 재시작 대기열 종류 | 풀림 ((가)안) | B14 Y 삭제·(다) `update_row` 2건 + `trash_tasks` 1건 순서·(라) `deleted_at`, 단계 4 의 12-1 `queue_reopen_test`, 반영표 「넘길 것 1」 줄, 명세 추적 00 §8.1 쓰기 줄. 이름 대조: `write_queue` 테이블·`queueUpdateRow = 'update_row'`·`queueTrashTasks = 'trash_tasks'`(`local_store.dart`), 삭제 버튼 접근성 이름 `{제목} 삭제`(`inbox_screen.dart` 346행), 00 §2 `tasks.deleted_at` — 맞다 |
| 차단 8 3C 세부 | 풀림 | 3C 머리말에 「`deec2de` 원문을 같이 읽고 다르면 원문(보내기 부분 제외)」과 3B 공통 규칙 승계. 4번(B24 두 번 열어도 하나·`pm clear` 후 없음·Q17), 5번(`exp`·60초 무효·이후 당겨오기 인증 오류 없음), 6번(`expires_in`/`exp`), 8번(무효 검사 FAIL·한 번 더 돌려 표지 쌍) |
| R1 | 반영 | 단계 3 의 9번 「테스트는 지우지 않는다」, 「회귀 확인」 7(A21·A10w·A33·D-notice·488행 Q61 주석) |
| R5 | 반영 | B1 비고: `0baa0f8` 의 `features.json`(ITEM-109 `sprint` 한 줄)·`progress.md`(5-1 줄 고침 + 5-2 줄 추가) 제외, 그 밖 변경은 B1 실패. `git show 0baa0f8` 의 두 파일 변경과 맞다. 머리말 7행 낡은 문장 고쳐짐 |
| R2~R4·R6~R9 | 반영 | E5(앱 안, `null root node` 다시 시도 30초), E1·E4·알려진 위험 값, B14 `exp` 비교, B12 (가)·E8·단계 6 의 20번(DB 경로·저널 모드), 단계 3 의 8번 이름 목록, 15 (다) 빌드 캐시·`git ls-files`, 단계 2 의 5번 원천 주입 |
| R10 | 평가자 몫 | 아래 스크립트 계획 |

**차단 5 의 방식 판단 (generator 의 「구독 먼저 + 조회로 첫 값, 늦은 조회는 버림」)** — **받아들인다. 이견이 아니다.** 플러그인의 두 동작에서 따져 봤다.

| 플러그인 동작 | 시작 상태 | 먼저 오는 것 | 첫 값 | 이후 | 복구 |
|---|---|---|---|---|---|
| 구독 직후 현재 상태를 보냄 | 끊김 | 이벤트 `none` | `none`(늦은 조회 `none` 버림) | 연결 → `wifi` | 1 |
| 〃 | 끊김 | 조회 `none` | `none` | 늦게 온 첫 이벤트 `none`(none→none) → 연결 `wifi` | 1 |
| 〃 | 연결 | 어느 쪽이든 `wifi` | `wifi` | `wifi`(같음) | 0 |
| 보내지 않음 | 끊김 | 조회 `none` | `none` | 연결 → `wifi` | 1 |
| 〃 | 연결 | 조회 `wifi` | `wifi` | — | 0 |

- 중복 표지: 복구는 `none` → 연결됨 전환마다 1번이라, 처음 상태가 두 번 들어와도(이벤트 + 조회) 표지가 두 번 나지 않는다. 연결 중의 종류 바뀜(`[wifi]` → `[wifi, mobile]`)도 표지가 없다.
- 남는 틈(받아들임): 구독과 조회 응답 사이(수 ms)에 실제로 연결이 올라오면 첫 값이 `wifi` 가 되어 그 연결은 복구로 세지 않는다. 이때도 앱 시작 당겨오기·재시도 타이머가 메우고, B14 는 끊긴 채 켠 뒤 수 초 지나 비행기 모드를 끄므로 이 틈에 들지 않는다. 구현 메모(Q68)에 한 줄 적기를 권한다(P1).
- 끊긴 동안 연결이 흔들려(`none` → `wifi` → `none` → `wifi`) 표지가 둘 나오는 것은 정의대로이고 B13 (다)·B14 (마)는 「1번 이상」이라 맞다.

**승인하며 확정하는 해석** (평가는 이 해석으로 한다. 구현자가 다르게 읽었다면 구현 전에 사람에게 알린다)

1. **G4 (다) 「표지가 1번 나오는지」는 「1번 이상, 횟수 기록」으로 읽는다.** 연결이 흔들려 2번 나오는 것을 「어긋남」으로 보지 않는다(B13 (다)·B14 (마)와 같게). 0번이면 어긋남이다.
2. **「평가자 확인 절차」 (2) 의 「`trap` 으로 삭제」는 G6 절차로 읽는다** — 평가자도 빌드 완료/설치 줄을 보면 바로 지우고 `trap` 은 보조다. 같은 절차를 평가자 스크립트에도 쓴다.
3. **B18 의 「테스트 실행보다 앞」** = 스크립트가 남긴 삭제 기록 줄이 `flutter test` 출력의 첫 테스트 진행 줄(`00:00 +0:` 꼴)보다 앞이다(같은 출력 파일의 줄 순서로 본다, 시계 비교 아님).
4. **B12 (가) 의 시작 시각**은 두 번째 `저장` 탭을 보내기 **직전**에 읽은 기기 시각으로 잰다(평가자에게 엄한 쪽). adb 왕복 시간은 E8 에 기록한다.
5. **B14 의 토큰 유효 확인**은 `am force-stop` 전에 한다(본문 순서대로). 「50분이 넘으면 다시 로그인하고 그 회차를 다시」는 끊기 전 준비 단계에서만 쓰고, 비행기 모드를 끈 뒤의 시간 초과에는 쓰지 않는다(「넘으면 FAIL」 우선).
6. **H5 는 사람 답이 없다.** 환경 때문에 「확인 불가」가 나면 그 회차는 통과가 아니고(criteria.md 「동기화」 8점 미만), 3회 한도에 넣을지는 평가 결과 「확인 필요」에 적어 사람이 정한다.

**권장·구현 중 확인 (승인을 막지 않음. 평가 결과에는 「권장 수정」 또는 「확인 필요」로 적는다)**

- P1. Q68 구현 메모에 「구독~조회 응답 사이에 연결이 올라오면 그 연결은 복구로 세지 않는다(앱 시작 당겨오기·재시도 타이머가 메움)」 한 줄.
- P2. G6 의 빌드 완료 줄 문구는 Flutter 버전마다 다를 수 있다. 구현자가 실제로 잡은 줄의 모양을 `progress.md` 에 적는다(평가자 스크립트가 같은 패턴을 쓴다).
- P3. `queue_reopen_test` 는 파일 DB 를 쓰므로 VM 전용(`@TestOn('vm')` 또는 `test/data/local/` 아래 기존 규칙)이고 Chrome 묶음에 넣지 않는다. 임시 폴더는 테스트 끝에 지운다.
- P4. B14 의 Y 삭제는 1T 임시 동작(즉시 R4)이다. 6단계가 되돌리기 대기로 바꾸면 B14 문장이 바뀐다 — `progress.md` 「3C·이후가 알아야 할 것」에 적는다.
- P5. 단계 2 의 G4 (나) 에서 비행기 모드 끄기 때 나온 값 순서(`[none]` 다음에 무엇이 몇 번)를 그대로 적는다. 평가자가 표지 횟수를 판단할 때 쓴다.
- P6. `run-all.sh` 를 `SPRINT3B_ANDROID=1` 로 돌리지 않는다(웹 E2E 와 같은 계정이 겹침). 평가자는 안드로이드 스크립트를 따로, 웹 E2E 와 다른 시각에 돈다.

**평가자 스크립트 계획 (확정)**

- **기존 스크립트 갱신(검수 때, 구현이 끝난 뒤. 느슨하게 고치지 않는다)**
  - `sprint-1T.sh` A31: 허용 목록에 `connectivity_plus`·`integration_test` 를 더하고, 추출에서 `sdk` 줄을 뺀다(`sdk` 를 패키지 이름으로 세지 않음). 금지 목록에서 `connectivity_plus` 만 뺀다(`go_router`·`uuid`·`web`·`freezed`·`json_serializable`·`riverpod_generator` 그대로). `rrule` 은 여전히 `dev_dependencies` 에만, `feat_plat`·`outside_plat` 0 그대로.
  - `sprint-2.sh` A42: `dep_added ⊆ {connectivity_plus}`, `dev_added ⊆ {rrule, integration_test}`. 금지·`intl` 직접·비밀값·새 env 검사는 그대로.
  - 그 밖(`sprint-0.sh` A10, `sprint-1T.sh` A29, `sprint-3.sh` A1·A4·A10w·A21·A33·D-notice·488행, `sprint-0-android.sh`, `sprint-1T.mjs`·`sync-acceptance.mjs`·`sprint-3.mjs`·`sprint-0-web.mjs`)은 고치지 않고 그대로 돌려 통과해야 한다. 걸리면 원인을 평가 결과에 적는다. 고칠 필요가 생기면 무엇을 왜 고쳤는지 평가 결과에 적는다.
- **`harness/checks/sprint-3B.sh`** (정적·단위·범위, 서버 안 닿음): B1(`5d1629d..<구현 마지막 커밋>`, 평가자 커밋 `b0e2483`·이번 승인 커밋·검수 커밋과 `0baa0f8` 의 두 파일 변경분 제외), B2(패키지 이름·락 파일의 drift·sqlite3 계열 버전 BASE 비교·새 `.env.*`·키 모양·커밋된 파일과 커밋 메시지의 계정 값 일치 수(값 출력 없음)·`git ls-files app/build app/.dart_tool` 0), B3, B4(grep + 폴더 구조 + `flutter build web`), B5(A11·A24 와 같은 검사 + `policy-literals.sh` 후보 목록, 판단은 직접), B6(analyze·VM·Chrome `test/core` + 복구 변환 테스트·NY·apk·web), B7(`sprint-0.sh` A10 결과), B8~B11·B19·B21 은 `flutter test -r json` 에서 파일·이름별 집계(B8 은 계약의 경우 11개가 각각 있는지 이름·본문을 직접 읽어 맞춘다), B20(커밋 제목 형식·`progress.md` 항목·Q68·Q72·Q73).
- **`harness/checks/sprint-3B.mjs`** (웹, `./init.sh --test`): B16(한 탭의 REST 를 `page.route` 로 막고 → 사용자 토큰 REST 로 같은 할 일 제목 수정(version 증가) → 탭에서 `{제목} 수정`·다른 값 `저장` → 풀기 → 서버 값 = REST 값, `동기화 안내` 에 「다른 기기에서 바뀜」, `동기화 오류` 없음 / 같은 값이면 안내 없음), 수정 대화상자가 웹에서 보이고 저장이 서버에 오르는지, 전 구간 `FAIL PE`. 검사 데이터는 제목에 실행 시각, 끝에 RPC R6 `purge_tasks(p_skip_trash)`.
- **`harness/checks/sprint-3B-android.sh`** (`SPRINT3B_ANDROID=1` 일 때만, 아니면 `SKIP` 한 줄 + exit 0 — SKIP 은 통과 근거 아님):
  0. `guard.sh`, 원격 플래그 문자열 없음(R10). 값은 `env.sh` 로 읽고 출력하지 않는다.
  1. E0~E8 (E5 는 앱 안, `null root node` 다시 시도).
  2. (B18 을 먼저 돌린 경우에만 그 뒤) 계정 값 없는 디버그 apk 를 `flutter build apk --debug --dart-define-from-file=.env.test` 로 만들고 `adb install -r` → `pm clear` → UI 로 로그인(E4 입력 시험 포함). `logcat -c`·`-G` 뒤 백그라운드 `-v epoch` 수집 시작.
  3. 사용자 토큰 REST 로 검사용 할 일 X·W·Y 를 만들고 앱 로컬 DB 에 들어온 것을 확인.
  4. B12 → B13(+ 보류 쓰기 없는 복구 한 번) → B14 → B15. 시각은 기기 시계, T0 는 호스트 이름 `nc -z`, DB 는 `run-as` 로 본 파일·`-wal`·`-shm` 복사(경로는 `progress.md`), 서버는 사용자 토큰 REST. 넘으면 FAIL, 다시 돌리지 않는다.
  5. 끝: 비행기 모드 끄기 확인, 검사 데이터 RPC R6, 출력은 기준 하나당 `PASS|FAIL <기준#> <사유>`, 실패는 artifacts 경로만.
- **B18 (`integration_test`)**: 평가자가 안드로이드 스크립트보다 **먼저** 손으로 한 번 돈다 — 실행 전 `pm list packages`·`run-as ls` 기록 → 단계 5 절차(G6 삭제, 해석 2) → 실행 후 같은 확인으로 앱·데이터가 남았는지(G3b 기록과 대조) → 로그 일치 줄 수 0 → `git check-ignore`·`git ls-files` → 일반 apk 다시 만들기. 그 뒤 위 2번부터.
- 직접: D1(웹 폭 390·800·1280, 에뮬레이터 스크린샷), D2(코드 읽기), B15 걸린 줄의 앞뒤 판단. 원본 화면 비교는 임시 화면이라 해당 원본 스크린샷이 없으면 확인 불가로 적는다.
