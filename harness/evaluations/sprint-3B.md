# 스프린트 3B 검수 (3회차)

## 최종 판정: **통과 (3회차, 2026-12-04)** — 맨 아래 「3회차」 절을 본다
- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- ITEM-107·ITEM-108 `passes: true`.
- 아래 「2회차」 기록은 그때의 판정(실패, B13)을 그대로 둔 역사 기록이다.

## (역사) 2회차 판정: 실패 — **앱 실패(B13), 3회 한도 중 2회차 실패**

**2회차 최종 판정은 「2회차 이어서 (2)」 를 본다.**
- 깨끗한 환경에서 다시 돌렸다(Mac 재시작, 새 AVD 콜드 부팅, 호스트 load 1분 5~9).
- B13 (가)가 FAIL 이다: 복구 뒤 보류 수정 2건이 서버로 올라가지 않았다.
- 원인은 진단으로 앱 쪽에 있다(끊기기 전 연결에 걸린 요청이 끝나지 않음). 그래서 앱 실패로 친다.
- 아래 「판정」 문단과 「필수 수정」·「확인 필요」 는 2회차 처음 시점(15:30)의 기록이다.

### 2회차 처음 시점의 판정: 실패 (앱 실패 사유 없음 — 남은 것은 환경 때문의 확인 불가뿐, 「2회차 이어서」 포함)

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 대상: ITEM-107, ITEM-108. 계약 `harness/contracts/sprint-3B.md`(승인 `718d5cf`, 예외 줄 `31f671a`). 사람 결정(2026-11-30, 1회차 뒤) 1~6 을 계약보다 먼저 적용했다.
- 비교 범위: BASE `5d1629d` ~ END `21020c3`(생성자의 1회차 수정 마지막 커밋).
  - 제외한 커밋: 평가자 `b0e2483`·`718d5cf`·`ee07b6a`·`f6e6c04`·`128c241`·`f4aa4a6`, 사람 `a5f8608`·`0851488`(`android-login.sh`), `0baa0f8` 의 `features.json` ITEM-109 한 줄.
- 1회차 기록은 git(`128c241`)에 있다. 생성자의 자체 점검 로그는 증거로 쓰지 않았다. 아래 수치는 모두 평가자가 이번 회차에 직접 돌린 결과다.

**이 회차는 3회 실패 한도에 세지 않는다(H5).** 앱 실패 사유가 하나도 남지 않았다. 통과하지 못한 이유는 안드로이드 B12~B15 가 「확인 불가」이기 때문이다. 원인은 환경(E1 호스트 디스크 여유 10Gi 미만)이다. 1회차의 ANR(메모리·부하)과는 다른 문제다.

- 필수 수정 1(재구독 사이 변경 누락): **통과**
- 필수 수정 2(SAVE-A11Y): **통과**(웹). 안드로이드 uiautomator 의 「저장」 은 B12 와 함께 확인 불가
- 필수 수정 3(B12~B15 다시 돌리기): **확인 불가** — 「확인 필요」 1

## 정적 검사와 단위 테스트
`sprint-3B.sh` 가 돌린 결과(`run-all` 안, `artifacts/run-all-sprint-3B.sh.log`)
- `flutter analyze`: 이슈 0
- `flutter test`(VM): 1442/1442 통과, 건너뜀 0, 이름에 § 가 없는 테스트 0
- `flutter test --platform chrome`: 1013/1013 통과
  - 대상: `test/core`, 복구 변환, 스프린트 3 순수 데이터 층 4개
  - 이번에 `test/data/remote/realtime_system_test.dart` 를 더했다(순수 함수, `@TestOn` 없음)
- `test/core`: `TZ=Asia/Seoul` 936 = `TZ=America/New_York` 936
- `flutter build apk --debug`·`flutter build web`(`--dart-define-from-file=.env.test`): 성공. apk 시각 15:06(수정 커밋 14:16 뒤)
- 정책 값(`policy-literals.sh`): 후보 82, 위반 0
  - 후보는 모두 `lib/core/rules/` 안에 있다. `c5c09a4..21020c3` 에서 `lib/core` 변경은 0이다. 그래서 1회차 판단을 그대로 쓴다.
  - `policies.dart` 추가 줄 0.
  - 수정 코드(`realtime_system.dart`, `sync_engine.dart` `_onReady`, `inbox_screen.dart`)에 시간·크기 리터럴 0. `lib/data/sync` 에 시계·타이머 직접 호출 0(B5).
  - [추정]·[미확인] 새 값 없음.

## 명세 추적 대조
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| 00 §8.1 「네트워크 복구」 (Q68 임시) | 계약 B8 상태열 7개 × 첫 값 두 갈래 + 조회 갈래 4 + 스트림 오류 | `test/platform/connectivity/recovery_events_test.dart` (VM·Chrome) | 있음 (1회차와 같음, 합 38) |
| 00 §8.1 당겨오는 때 (안드로이드, 3B 몫) | 복구 → 보류 쓰기 없이 당겨오기 1번 / 보류 쓰기 보냄 | `test/app/sync_session_recovery_test.dart` | 있음 |
| 00 §8.1 「구독 신호」 (2회차 필수 수정 1) | 가입 응답 뒤, 구독 확인(`system` ok·`postgres_changes`) 전에 생긴 행을 확인 때 받는다 — 처음 구독 / 재구독 / tasks 읽기 도중 / 확인 없음 대조 / 닫은 뒤 늦은 확인 | `test/data/sync/subscription_ready_test.dart` 5개 | 있음 |
| 〃 | 확인 프레임 판정: 1회차에 잡은 프레임 그대로 → 확인, `status` error → 아님, 다른 extension → 아님, Map 아님 → 아님 | `test/data/remote/realtime_system_test.dart` 5개 (VM·Chrome) | 있음. 프레임 값은 1회차 평가자 기록(`sprint-3B-eval-race-diag2.log`)과 같다 |
| 〃 | 실제 SDK 채널: 가입 응답 → `onConnected` 만, `system` 확인 → `onReady`, error → 부르지 않음, 해제 뒤 새 채널도 | `test/data/remote/supabase_signals_test.dart` 3개 | 있음 |
| 00 §8.1 쓰기 | `updateTask` `{title}` 1번, 같은 값·공백 → 호출 없음(Q73), 던지면 `저장 오류` 줄 | `test/features/task_list/edit_dialog_test.dart` | 있음 |
| 〃 (2회차 필수 수정 2, Q61) | 「저장」 이 android·iOS·macOS 에서 이름이 정확히 「저장」 인 따로 선 버튼 잎 노드 | 같은 파일, `TargetPlatformVariant` 3개 | 있음 |
| 00 §8.1 쓰기 「대기열이 순서대로」 | 파일 DB 를 다시 열어도 `update_row`·`update_row`·`rpc`·`trash_tasks` 순서 | `test/data/local/queue_reopen_test.dart` | 있음 |
| B-flutter §4.3 (Q72 임시) | 끊긴 채 콜드 스타트 → 받은편지함, 로그아웃(null) → 로그인 화면 | `test/app/offline_cold_start_test.dart` | 있음 |
| 00 §8.3 U1 | 서버 값 + 「다른 기기에서 바뀜」 / 같은 값이면 안내 없음(Q60) | 스프린트 3 단위 테스트 + `sprint-3B.mjs` B16 | 있음 |

빠진 줄 없음. 범위 안의 새 테스트 파일은 9개, 테스트 51개이고 이름에 모두 § 가 있다(B19).

## 검증 스크립트 결과
- 이번 스프린트
  - `sprint-3B.sh`: PASS 17 / FAIL 0
    - B1~B11, B19~B21
    - 새 검사: FIX1-SCOPE, FIX1-UNIT, FIX2-UNIT
  - `sprint-3B.mjs`: PASS 6 / FAIL 0
    - EDIT, B16(같은 값), B16
    - **SUB-READY**(새 검사, 막는 검사)
    - **SAVE-A11Y**: 3번 모두
    - PE
  - `sprint-3B-b18.sh`: 이번에 다시 돌리지 않았다. 1회차 통과를 이어 쓴다. 이유는 아래 「B18」.
  - `sprint-3B-android.sh`(`SPRINT3B_ANDROID=1`, 따로 실행): **확인 불가**(E1). 아래 「확인 필요」 1.
- 회귀 검사: `run-all.sh`(`SPRINT3B_ANDROID` 없이, P6) **종료 코드 0** (`artifacts/sprint-3B-r2-runall-1.log`)
  - OK 18개: `0-android`(SKIP), `0-web` 6, `0` 13, `1.mjs` 30, `1.sh` 4, `1T.mjs` 6, `1T.sh` 11, `2.sh` 21, `3.mjs` 10(DEL 포함), `3.sh` 40, `3B-android`(SKIP), `3B-b18`(SKIP), `3B.mjs` 6, `3B.sh` 17, `sync-acceptance` 7
  - SKIP 은 통과 근거로 세지 않았다.
  - 페이지 예외 0.
- `guard.sh`: 통과.

### 필수 수정 1 — 재구독 사이 변경 누락 (평가자 독립 확인)
- **계약 예외**: 계약 165~167행 「사람 결정 2026-11-30 (검수 1회차 뒤)」 에 예외 줄이 있다(`31f671a`).
- **예외 범위**(FIX1-SCOPE, 자동)
  - `548d385` 이 바꾼 파일은 `lib/data/remote/{realtime_system,remote,supabase_remote}.dart`, `lib/data/sync/sync_engine.dart`, `test/support/fake_remote.dart` 이다.
  - `sync_engine.dart` 에서 바뀐 11줄은 모두 구독 경로다. `_subscribe` 의 `onReady` 인자, 새 `_onReady` 두 곳뿐이다.
  - 대기열·충돌·로컬 DB 파일 변경은 0이다. `c25f72f` 는 `test/` 만 바꿨다.
- **코드 읽기**
  - `SupabaseRemote.subscribeSignals` 는 채널마다 `onSystemEvents` 를 붙인다. `isPostgresChangesReady` 이면 `onReady` 를 부른다.
  - `_onReady` 는 닫힌 뒤가 아니면 `pull()` 을 부른다.
  - `pull()` 은 당겨오는 중이면 `_pullAgain` 으로 끝난 뒤 한 번 더 돈다(`sync_engine.dart` 992~1013행). 그래서 다시 읽기는 늘 확인 뒤에 시작한다.
- **단위 테스트**(FIX1-UNIT): 13개가 VM 에서 통과한다(`realtime_system_test` 는 Chrome 에서도 5개). 이름에 모두 「00 §8.1」 이 있다.
- **웹 E2E — 평가자 반복 실행**
  - `SPRINT3_ONLY=A31,A36,DEL node sprint-3.mjs` 를 **10번 돌려 10번 모두 PASS**(`artifacts/sprint-3B-r2-del-summary.log`, 회차별 `sprint-3B-r2-del-{1..10}.log`). 1회차 수정 전에는 10번 중 2번 실패였다.
  - `run-all` 의 `sprint-3.mjs` 도 DEL 을 포함해 10 pass 였다.
  - 결정적 재현(`artifacts/sprint-3B-race-diag.mjs`)을 2번 돌렸다. 3회차씩 모두 6번 화면에 나타났다(811~1021ms).
    - 6번 모두 구독 확인 프레임이 **넣은 뒤**(475~976ms) 왔다. 모두 틈에 걸렸는데도 받았다.
    - 페이지 예외 0 (`artifacts/sprint-3B-r2-race-{1,2}.log`).
- **처음 구독도 덮이는가(생성자 주장 확인)** — `sprint-3B.mjs` SUB-READY(새 검사, `artifacts/sprint-3B-sub-ready.json`)
  - 방법: 가입 응답(`phx_reply`, 주제 `sync-signals`) 뒤 첫 tasks 읽기가 끝나자마자 REST 로 넣는다. 그 뒤 세 가지를 본다.
    - (가) 넣은 행이 `SYNC_SIGNAL_LIMIT_MS`(5000) 안에 화면에 보이는가
    - (나) 구독 확인 프레임이 왔는가
    - (다) 확인 프레임 **뒤에 시작한** tasks 읽기가 있는가
  - 결과: 6회 모두 통과.

  | 회차 | 화면에 보임 | 확인 프레임 (넣은 때 기준) | 확인 뒤 tasks 읽기 | 가입 뒤 4초의 tasks 읽기 |
  |---|---|---|---|---|
  | 처음 구독(로그인 직후) | 1457ms | −1346ms (넣기 전에 옴, 틈 아님) | 2 | 3 |
  | 처음 구독(새로고침 1) | 644ms | +421ms (**틈**) | 1 | 3 |
  | 처음 구독(새로고침 2) | 642ms | +384ms (**틈**) | 2 | 4 |
  | 재구독 1 | 831ms | +328ms (**틈**) | 2 | 3 |
  | 재구독 2 | 1193ms | +680ms (**틈**) | 1 | 2 |
  | 재구독 3 | 923ms | +490ms (**틈**) | 1 | 2 |

  - 처음 구독 경로의 근거는 **새로고침 두 회차**다(새 앱 인스턴스의 첫 구독, 틈에 걸림). 로그인 직후 회차는 확인이 넣기 전에 와서 틈을 시험하지 못했다.
  - 가입 한 번에 확인 프레임은 1개다. 13개 바인딩이라도 당겨오기 폭주는 없다. 가입 뒤 4초 동안 tasks 읽기는 2~4번이다.
- 판정: **통과.**

### 필수 수정 2 — SAVE-A11Y
- 코드: `inbox_screen.dart` 「저장」 `Semantics` 에 `container: true` (FIX2-UNIT 이 원문을 읽어 확인)
- 위젯 테스트: android·iOS·macOS 변형 각 1개 통과
  - 이름이 정확히 「저장」 인 노드가 1개다.
  - 버튼이고, 누를 수 있다.
  - `alertDialog` 가 아니고, 잎 노드다.
- 웹: `sprint-3B.mjs` SAVE-A11Y PASS(3번 모두 `getByRole('button',{name:'저장'})` 1개). EDIT·B16 이 Enter 대신 「저장」 을 눌러 저장했다.
- 안드로이드: 확인 불가(E1). `sprint-3B-android.sh` 의 B12 가 「저장」 content-desc 로 누르고, 그 노드 줄을 `artifacts/sprint-3B-android-save-node.txt` 에 남기게 고쳤다. 아직 돌지 못했다.
- 판정: 웹 **통과**. 안드로이드 확인은 B12 와 함께 남는다.

### `sprint-3B.sh` B2 이견 — 평가자 결정: 생성자 말이 맞다
- **확인**
  - 옛 정규식으로 `5d1629d..HEAD` 의 추가 줄을 세면 1건이다.
  - 그 줄은 평가자 커밋 `ee07b6a` 가 더한 `sprint-3B.sh` 의 `keys = len(re.findall(r'<접두어>_|…` 줄, 곧 정규식 원문이다(`artifacts/sprint-3B-r2-b2-keyre-control.log`).
  - 생성자 커밋의 추가 줄은 0건이다.
- **고친 것**(`d075901`)
  - 비밀 키 접두어 다음에 키 글자 `[A-Za-z0-9_-]{8,}` 가 이어질 때만 센다.
  - 정규식 원문에서는 접두어 바로 뒤가 `|`·`[` 라서 걸리지 않는다.
  - **파일이나 커밋은 빼지 않았다.** 검사 스크립트에 붙여 넣은 진짜 키도 걸린다.
  - `service_role[:=]`·`SUPABASE_DB_PASSWORD=값`·JWT `role=service_role` 검사는 그대로 두었다.
- **강도를 지켰는가(대조)**: 메모리 안의 가짜 값으로만 시험했고, 파일에 쓰지 않았다.
  - 양성 4건 모두 1이다: 접두어+31자, JSON 안 접두어+16자, `service_role: x`, `SUPABASE_DB_PASSWORD=…`.
  - 음성: 값 없는 접두어는 0이다.
  - 새 정규식으로 `5d1629d..HEAD` 를 세면 0이다. 평가자 커밋 `d075901` 뒤에도 0이다.
- `run-all` 에서 B2 PASS.

### B18 (integration_test 절차) — 1회차 통과를 이어 씀
- `c5c09a4..HEAD` 에서 `app/tool`·`app/integration_test` 변경은 0이다. 실행 절차(G6·임시 파일·계정 값)는 1회차와 같은 코드다.
- 다시 돌리지 않은 이유
  - 통합 테스트는 Gradle 전체 빌드를 한 번 더 한다. 호스트 디스크가 E1 경계 아래인데 그보다 더 줄인다.
  - B18 은 계약에서 「통과 근거가 아니다」.
- 바뀐 「저장」 노드를 기기에서 누르는 확인은 B12 몫이다(확인 불가).

## 동기화 (`harness/sync-contract.md`, 3B 까지 해당하는 줄)
| 수단 | 시나리오 | 결과 | 걸린 시간 / 근거 |
|---|---|---|---|
| E2E | S1~S5 | PASS | `sync-acceptance.mjs` 7 pass (`run-all`) |
| E2E | (S1 계열) 처음 구독·재구독 직후의 변경 | PASS | SUB-READY 6/6(틈 5회 포함, 642~1457ms), race-diag 6/6, DEL 10/10 |
| 에뮬레이터 | A1 / A2 / A3 | **확인 불가** | E1(아래 「확인 필요」 1). 통과로 치지 않음 |
| 단위 테스트 | U1~U7 | PASS | VM 1442 통과(스프린트 3 테스트 그대로) |
| 웹 E2E | U1 (B16) | PASS | 막은 채 REST 가 version 1→2 → 탭에서 다른 값 「저장」 → 풀면 서버 값 + 「다른 기기에서 바뀜」, 동기화 오류 0 (2938ms). 같은 값이면 안내 없음 |
| SQL | D1~D4 | 서버 변경 없음 | `supabase/` 변경 0 (B3) |

- 명세 일치
  - `c5c09a4..21020c3` 의 `lib/data` 변경은 `remote` 의 구독 인터페이스와 `sync_engine` 의 구독 경로뿐이다.
  - 모델·마이그레이션·RLS 는 바뀌지 않았다. 그래서 `docs/00-shared-backend.md` 와의 대조는 스프린트 3 의 결과가 그대로 유효하다.
  - `onReady` 는 00 §8.1 「구독 신호 → 당겨오기」 를 메우는 추가 계기다. 신호의 내용은 읽지 않는다(00 §8.1 그대로).

## 원본 화면 비교
| 화면 | 화면 크기 | 원본 파일 | layout | pixel | 크게 다른 영역 |
|---|---|---|---|---|---|
| 임시 수정 대화상자 (Q61) | 390·800·1280 | 확인 불가: `harness/reference/` 에 README 만 있음 | — | — | — |

## 계약 기준
| # | 기준 | 방식 | 결과 | 근거 |
|---|---|---|---|---|
| B1 | 바뀐 경로 | 자동 | 통과 | 범위 끝 `21020c3`, 수정 커밋 7개의 파일 모두 허용 경로 |
| B2 | 패키지·락·비밀값·계정 값·app/build | 자동 | 통과 | 위 「B2 이견」. 계정 값 4개 일치 0 |
| B3 | 서버 불변 | 자동 | 통과 | |
| B4 | 플랫폼 분리 | 자동 | 통과 | `realtime_system.dart` 는 플러그인·플랫폼 낱말을 가져오지 않는다 |
| B5 | 정책 값 | 자동 | 통과 | |
| B6 | analyze·test·Chrome·NY·빌드 | 자동 | 통과 | |
| B7 | 소스 매니페스트 | 자동 | 통과 | |
| B8~B11 | 단위·위젯 | 단위 | 통과 | B10 은 8개(SAVE-A11Y 변형 3개 포함) |
| B12 | SC-A1 비행기 모드 편집 | 자동 | **확인 불가** | E1 |
| B13 | SC-A2 복구 (+ 보류 쓰기 없는 복구) | 자동 | **확인 불가** | E1 |
| B14 | SC-A3 끊긴 채 껐다 켜기 | 자동 | **확인 불가** | E1 |
| B15 | logcat 청결 | 자동+직접 | **확인 불가** | E1 |
| B16 | 웹 U1 E2E | 자동 | 통과 | 이번에는 「저장」 버튼을 눌러 조작(1회차의 Enter 대체 없음) |
| B17 | 회귀 `run-all.sh` 0, 페이지 예외 0 | 자동 | 통과 | 종료 코드 0 |
| B18 | integration_test 절차 | 자동+직접 | 통과 (1회차 이어 씀) | 위 「B18」 |
| B19 | 명세 추적 | 자동+직접 | 통과 | |
| B20 | 기록 | 자동+직접 | 통과 | 수정 커밋 제목 모두 형식대로, 숫자 0 |
| B21 | 임시 처리 구현 | 자동+직접 | 통과 | |
| D1 | 임시 화면 겹침·잘림 | 직접 | 웹 통과 / 에뮬레이터 확인 불가 | `artifacts/sprint-3B-d1-dialog-{390,800,1280}.png`, `…-d1-notice-…` 를 다시 찍어 보았다 |
| D2 | 한 곳 | 직접 | 통과 | `onReady` 판정은 `realtime_system.dart` 한 곳, 당겨오기 호출은 `_onReady` 한 곳 |
| SAVE-A11Y | 「저장」 이 웹 접근성 트리에 있음 | 자동 | 통과 | |
| SUB-READY | 구독 확인 뒤 다시 당겨오기, 틈의 행 표시 (2회차 새 검사, 막는 검사) | 자동 | 통과 | 위 표 |
| FIX1-SCOPE·FIX1-UNIT·FIX2-UNIT | 계약 예외 범위·필수 수정 단위 테스트 | 자동 | 통과 | |

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 8 | 8 | 임시 화면(Q61)은 채점에서 뺐다. 로컬 먼저(EDIT 203ms), 구독 신호 경로가 00 §8.1 대로 틈 없이 당겨온다 |
| 명세 추적 | 9 | 8 | 빠진 줄 없음 |
| 동기화 | **6** | 8 | 웹 쪽 틈은 고쳐졌다(SUB-READY·DEL·race-diag). 안드로이드 A1~A3 은 확인 불가라 합격선에 못 미친다 |
| 기능성 | 7 | 7 | 웹에서 고치기·충돌 안내가 끝까지 된다. 안드로이드 흐름은 확인 불가 |
| 제품 완성도 | 7 | 6 | 스텁 없음 |
| 디자인 품질 | 7 | 6 | 기존 테마 그대로, SWEEP 0 |
| 완성도(craft) | 7 | 6 | D1 웹 세 폭 문제 없음 |
| 코드 상태 | 8 | 6 | analyze 0, 수정이 작고 한 곳에 있다. 순수 판정 함수를 따로 두고 테스트했다 |

## 필수 수정 (실패 사유)
- 앱 코드의 필수 수정은 없다.
- 통과하려면 **안드로이드 B12~B15 를 한 번 끝까지 돌려야 한다.** 환경을 복구한 뒤 평가자가 돌린다(「확인 필요」 1).
  - 코드가 바뀌지 않으면 웹·정적·회귀 결과는 이 회차 것을 그대로 쓴다.
  - 그 뒤 앱 코드가 바뀌면 전부 다시 한다.

## 권장 수정
- 없음.

## 확인 필요
1. **H5 — E1(호스트 디스크 여유) 때문에 안드로이드 검사를 시작하지 않았다.** 이 회차는 3회 실패 한도에 세지 않는다. 1회차의 ANR 과는 다른 환경 문제다.
   - 측정
     - 세션 시작 때 `df` 여유는 14Gi 였다.
     - 웹·회귀 검사 뒤(15:18)에는 9.7Gi 였다. 검사 스크립트와 같은 `shutil.disk_usage` 로 9.68Gi.
     - 계약 E1 의 중단 기준은 10Gi 미만이다.
   - 원인으로 보이는 것
     - 호스트 스왑이 13.3GB 중 12.5GB 쓰였다(`vm.swapusage`). 스왑 파일은 같은 APFS 컨테이너의 디스크를 쓴다.
     - load 는 44→20 이었다. macOS StorageManagement 프로세스가 CPU 90% 안팎으로 돌고 있었다.
     - 로컬 스냅숏은 없다.
     - 평가자의 `run-all`(apk·web 빌드, 테스트)도 14Gi 측정 뒤에 돌았다. 다만 `app/build` 는 2.4G 로, 빌드가 덮어쓰는 크기다.
   - 기다리며 다시 잼: `artifacts/sprint-3B-r2-e1-watch.log`(30초 간격, 15:24~15:30). **회복하지 않고 더 줄었다.**
     - 9.68 → 7.91(15:25:50) → 7.44 → 2.65 → **0.70Gi**(15:29:51). `df` 로는 727Mi, 사용률 95%.
     - 그동안 평가자는 아무것도 돌리지 않았다(웹 서버도 15:18 에 끔).
     - 그때 CPU 상위는 `DesktopServicesHelper`(Finder 복사·이동) 54%, `StorageManagementService` 36% 였다. 호스트에서 큰 파일 작업이 진행 중인 것으로 보인다.
     - 디스크가 거의 찼으므로 에뮬레이터·빌드를 건드리지 않고 멈췄다.
   - 하지 않은 것
     - 기준을 느슨하게 고치지 않았다.
     - `app/build`·`.dart_tool`·`~/.gradle` 은 평가자 쓰기 범위 밖이라 지우지 않았다.
   - 사람에게 요청: 호스트 디스크를 10Gi 이상 비우거나 스왑을 줄여(재시작 등) 주세요. 그 뒤 평가자가 `sprint-3B-android.sh` 만 따로 돌린다.
     - 이번에 처음으로 사람 수정 `0851488` 의 로그인 스크립트를 탄다.
   - 지금 기기 상태
     - 평가자는 에뮬레이터를 만지지 않았다(설치·`pm clear`·로그인 없음).
     - 생성자 보고대로 일반 디버그 apk 가 설치돼 있다. 로그인된 채 받은편지함, 비행기 모드 꺼짐.
     - 15:31 에 평가자가 확인한 것: 부팅 완료 1, 앞 창은 이 앱의 `MainActivity` 다.
     - 기기 load 0.05, MemAvailable 약 2.1GB.
2. SUB-READY 는 평가자가 이번 회차에 새로 넣은 막는 검사다(1회차 SAVE-A11Y 와 같은 성격). 근거는 1회차 필수 수정 1 의 기대 「구독 중인 화면은 다른 기기의 변경을 신호 경로 안에 당겨 온다(00 §8.1, sync-contract S1)」 이다.
3. 임시 처리(Q61·Q68·Q72·Q73) 부분은 통과 근거로 세지 않았다. 계약 「임시 처리 표시」 대로 계약 구현만 판정했다.

## 2회차 이어서 (2026-11-30 15:37~15:46) — 안드로이드 B12~B15 다시 시도: 확인 불가 (환경)

사람이 「호스트 정리 끝, Mac 재시작」을 알린 뒤, `sprint-3B-android.sh` 만 따로 돌렸다(P6). 웹·정적·회귀는 다시 돌리지 않았다. `git diff 21020c3 HEAD -- app/` 은 0줄이다.

### E1 (호스트 디스크 여유)
- 시작 전 11.74Gi(`shutil.disk_usage`). 같은 때 `df` 로는 `/`·`/System/Volumes/Data` 모두 12Gi.
- 스크립트 안의 E1: 13.6Gi.
- 도는 동안 15초 간격으로 쟀다(`artifacts/sprint-3B-r2b-e1-watch.log`). 13.6~14.5Gi 로, 10Gi 아래로 내려간 적이 없다.

### 쓴 apk
`app/build` 가 호스트 정리로 지워져 있었다. 다시 빌드하면(약 2.5~3Gi) E1 경계에 닿을 수 있어서, 기기에 깔린 apk 를 받아 썼다. 스크립트에 `SPRINT3B_APK` 를 더했다.
- 기기에 깔린 시각: `lastUpdateTime` 14:42:48. 앱 코드의 마지막 커밋 `548d385`(14:16) 뒤다.
- `kernel_blob.bin` 에 있는 것: `isPostgresChangesReady` 3, `_onReady` 3, `[sync-recovery] recovered` 2. 임시 표지 `G4-TEMP` 0.
- 계정 값과 일치하는 항목: 570개 중 0. 양성 대조로 `SUPABASE_URL` 을 찾으면 1개 항목에서 나온다.
- 한계: `container: true`(필수 수정 2)는 문자열로 확인할 수 없다. 이 수정은 `548d385` 보다 앞선 `4c59d88` 이라 같은 트리에 들었을 것으로 보지만 증명하지는 못했다. 그래서 기기의 「저장」 노드를 직접 보는 것이 필요하다.

### 결과 (`artifacts/sprint-3B-r2b-android.log`, 단계 기록 `artifacts/sprint-3B-android-steps.log`)
- PASS 한 환경 확인
  - E0 health 200
  - E1 13.6Gi
  - E2 기기 켜짐
  - E3 `/data` 3.20GB
  - E4 영어 자판(`abc` 그대로)
  - **E7 `android-login.sh` 「PASS LOGIN」.** 사람 수정 `0851488`(BACK 없이 Enter 로 로그인)이 처음 실제로 통과했다.
  - E5 덤프 2244·2256·2203ms
  - E6 비행기 모드 양성·음성 대조
  - E8 기록: 시계 차 −427ms, DB 복사 왕복 105ms
- **멈춘 곳: B12.** 비행기 모드를 켜고 도달 불가를 확인했다. 그 뒤 첫 수정 대화상자에 값1 을 친 다음, 화면 찍기(`screencap`)가 30초 안에 끝나지 않았다. 스크립트가 「FAIL ENV … (확인 불가)」 로 끝났다(종료 코드 2).
  - B12~B15 는 **확인 불가**다. 통과로 치지 않는다.
  - 「저장」·「제목 수정」 노드 줄은 남기지 못했다. 저장 줄을 화면 찍기 뒤에 남기게 짜 둔 탓이다.
- **환경 탓으로 보는 근거**
  - 기기(15:43): load 26~32 가 4분 넘게 이어졌다.
    - `ActivityManager: ANR in com.google.android.bluetooth`(50405ms 기다림), `system_server` 의 `pre_watchdog` 기록, `com.android.phone` 에 `crash_dump64` (`artifacts/sprint-3B-r2b-logcat-after.log`)
    - 화면 찍기 한 번에 64초 걸렸다.
    - top 의 CPU 사용: composer 53%, `system_server` 45%, 앱 21%.
  - 앱 쪽: 두 logcat 파일(연속 수집 `sprint-3B-android-logcat.log`, 멈춘 뒤 덤프)에서 `ANR in io.github…`·`FATAL EXCEPTION`·`Unhandled Exception` 이 0건이다. 앱 문제로 볼 증거는 없다. 다만 기기 부하에 앱이 얼마나 보탰는지는 배제하지 못했다.
  - 호스트(15:43)
    - **uptime 24일** — Mac 은 재시작되지 않았다.
    - load 18~25, 스왑 10.2GB 중 9.0GB 사용.
    - CPU: Whale 보조 프로세스 99%, qemu 95%.
    - 에뮬레이터도 켜진 지 2시간 44분이라, 재시작도 콜드 부팅도 되지 않았다.
- 다시 돌리지 않은 이유: 기기가 계속 느린 채였다. 이 상태로 다시 돌리면 B12(3000ms)·B13·B14(5000ms)의 시간 초과가 환경 탓인데도 FAIL(앱 실패)로 찍힐 수 있다. 계약은 시간 초과를 다시 돌리지 않는다.
- 같은 환경 문제 연속인가: 바로 앞 멈춤은 디스크(E1)였고 이번은 기기 정지다. 그래서 「같은 문제 두 번 연속」은 아니다. 다만 1회차 2번째 멈춤(자원 고갈 ANR)과 같은 종류다.

### 평가자 스크립트 수정 (기준은 그대로)
- `screencap` 이 30초를 넘기면 기록만 하고 이어 간다. 화면은 증거이지 판정 기준이 아니다.
- 「저장」·「제목 수정」 노드 줄을 방금 읽은 덤프에서 화면 찍기보다 먼저 남긴다.

### 지금 기기 상태
- 비행기 모드 꺼짐(`airplane_mode_on` 0).
- E7 에서 로그인됨. 앞 창은 이 앱이다.
- 같은 apk 를 `install -r` 로 다시 깔았다(계정 값 0 확인).
- 평가자는 그 뒤 기기를 건드리지 않았다.

### 사람에게 요청
1. Mac 을 실제로 재시작하거나 무거운 앱(Whale 등)을 닫아 주세요.
2. 에뮬레이터를 `-no-snapshot-load` 로 콜드 부팅해 주세요.
3. 그 뒤 평가자가 `sprint-3B-android.sh` 를 한 번 더 돌린다.
   - 디스크가 넉넉하면 HEAD 로 `flutter build apk --debug --dart-define-from-file=.env.test` 를 먼저 하고, E1 을 계속 잰다.
   - 콜드 부팅 뒤에도 비행기 모드 직후 같은 정지가 나오면, 그것은 같은 문제 두 번 연속이다. 멈추고 보고한다.

## 2회차 이어서 (2) (2026-11-30 16:16~16:30) — 새 AVD 에서 안드로이드 다시 돌림: **B13 FAIL (앱)**

### 시작 전 측정 (평가자, 16:16:54)
- 호스트: uptime 5분(재시작 확인), 스왑 0. load 1/5/15분 = 122.3 / 158.8 / 83.6, 코어 10개.
- 기기 `Pixel_6a`(`ro.boot.qemu.avd_name`): uptime 5분, load 56.3 / 23.8 / 9.3.
- E1: 20.42Gi.
- `git diff 21020c3 HEAD -- app/` 0줄.
- 시간을 재는 단계는 미뤘다. 호스트 1분 load 가 16:21:01 에 18.9 가 됐고, 16:22:50 에는 8.4(기기 1.4)였다.
- 스크립트가 돈 동안(16:23~16:27): 호스트 1분 load 5.5~8.7, 기기 0.5~5.0, E1 14.4~17.9Gi.
- 기록: `artifacts/sprint-3B-r2c-watch.log`(15초 간격, 빌드 때부터).

### 빌드와 설치
- HEAD 로 `flutter build apk --debug --dart-define-from-file=.env.test`: 성공(16:19, Gradle 40.9초, `artifacts/sprint-3B-r2c-apk.log`).
- 빌드 중 E1: 20.4 → 18.4Gi.
- 만든 apk 확인
  - 계정 값과 일치하는 항목: 570개 중 0. 양성 대조로 `SUPABASE_URL` 은 1개 항목에서 나온다.
  - 커널에 `isPostgresChangesReady` 3, `_onReady` 3, `G4-TEMP` 0.
  - `app/build` 는 git 상태 0, `git ls-files app/build app/.dart_tool` 0.
- 설치와 로그인은 스크립트가 했다: `install -r` → `pm clear` → `android-login.sh`(E7 PASS LOGIN). 스크립트는 바꾸지 않았다(기기 이름 `emulator-5554` 그대로).

### 결과 (`artifacts/sprint-3B-r2c-android.log`, 단계 `artifacts/sprint-3B-android-steps.log`, logcat `artifacts/sprint-3B-android-logcat.log`)
- **환경 확인**
  - PASS: E0 health 200, E1 17.7Gi, E2, E3 `/data` 4.71GB, E4 영어 자판, E7 로그인, E5 덤프 2217·2184·2199ms, E6 비행기 모드 양성·음성 대조.
  - E8 기록: 기기−호스트 시계 차 −18107ms. 새 AVD 의 시계가 어긋나 있다. 시각은 모두 기기 시계로만 쟀다. DB 복사 왕복 69ms.
- **B12 PASS**
  - 비행기 모드에서 기기 안 도달 불가를 확인했다.
  - 대화상자로 두 번 고쳤다.
  - (가) 두 번째 저장 → 로컬 DB 값2 까지 182ms(≤3000).
  - (나) 화면에 값2 가 있다.
  - (다) 5000ms 뒤 서버 제목·version(1) 그대로다.
- **「저장」·「제목 수정」 노드 줄**(`artifacts/sprint-3B-android-save-node.txt`, 칸의 글자는 생략)
  ```
  <node … class="android.view.View" … content-desc="제목 수정" … clickable="false" … bounds="[225,646][855,793]">
  <node … class="android.widget.Button" … content-desc="저장" … clickable="true" enabled="true" focusable="true" … bounds="[661,856][855,982]" />
  ```
  - 필수 수정 2(`container: true`) 뒤에도 안드로이드에서 「저장」 은 이름이 정확히 「저장」 인 누를 수 있는 버튼이다. **통과.**
- **B13 FAIL — (가) 대기열 순서**
  - 비행기 모드 끔: 1796023465792.
  - T0: 1796023467077(끈 뒤 1285ms).
  - T0 부터 5000ms 동안 서버의 X 는 처음 제목·version 1 그대로였다. 끊긴 동안 고친 두 수정(값1·값2)이 올라가지 않았다.
  - 같은 회차의 (나)·(다)는 충족했다. 기록만 한다.
    - (나) W 의 웹 수정이 로컬 DB 에 T0+702ms 에 들어왔다.
    - (다) 복구 표지 `[sync-recovery] recovered` 가 1796023467009 에 있다(끈 뒤 1217ms).
- **B13(보류 없음)·B14: 판정하지 못함(B13 실패의 결과)**
  - B13(보류 없음)은 시작 조건 「대기열 0」 이 깨졌다. `update_row` 2건이 `pending` 이었다.
  - B14 는 X 의 화면 제목이 값2 로 남아 「{처음 제목} 수정」 버튼을 찾지 못했다(`artifacts/sprint-3B-android-b14-fail.png`).
  - 둘 다 앱의 기능 판정이 아니다. 앞 단계 실패가 이어진 것이다.
- **B15 PASS**: 전 구간 logcat 4004줄에 금지 패턴 8종 0건(앱 ANR·FATAL·`Unhandled Exception`·SQLITE_BUSY 등 없음).

### B13 원인 진단 (스크립트가 끝난 뒤, 평가자 `adb`, `artifacts/sprint-3B-r2c-stuck-evidence.log`)
- **복구 약 125초 뒤에도 대기열이 그대로였다.** 기기 시각 1796023590523 의 `write_queue`:
  - seq 1 `update_row` `pending` attempts **1**
  - seq 2 `update_row` `pending` attempts 0
  - 비행기 모드는 꺼져 있었다.
  - 일시 오류였다면 `syncRetryIntervalMs`(3000) 마다 attempts 가 늘어야 한다. 1에서 멈췄다는 것은 **첫 보내기 요청이 끝나지 않고 걸려 있다**는 뜻이다. `_flushOnce` 는 `_send` 를 기다리는 중이다.
  - 그 사이 복구(`networkRecovered` → `flush(force: true)`)가 와도 `_flushing` 이 살아 있어 `_forceAgain` 표시만 하고 돌아간다(`sync_engine.dart` 570~600행).
- **앱 uid(10207)의 TCP 소켓**(`/proc/net/tcp*`)
  - `10.0.2.15:… → <서버>:443 ESTABLISHED`, 보내지 못한 바이트(tx_queue) 0x59F = **1439**.
  - `10.0.2.16:… → <서버>:443 ESTABLISHED`, tx_queue 0.
  - 기기의 지금 주소는 `10.0.2.16` 이다. 비행기 모드를 켜고 끄면서 주소가 바뀌었다.
  - 그래서 수정 요청(PATCH)은 **끊기기 전에 열어 둔 연결(옛 주소 .15)** 로 나가 보내지지 못한 채 남아 있다.
  - 복구 뒤 당겨오기는 새 연결(.16)을 열어 정상으로 돌았다. W 가 들어온 것과 맞는다.
- **앱 쪽에 요청 시간 제한이 없다**: `lib/data/remote`·`lib/app` 에 `timeout` 0건. 이 요청은 TCP 재전송 한도(수 분 이상)까지 끝나지 않는다.
- **대조**: 같은 기기에서 `am force-stop` → `am start` 로 프로세스만 새로 띄웠다.
  - 15초 안에 seq 1 이 다시 나갔다(attempts 2).
  - 서버 행은 스크립트 정리 때 이미 지워져 있어서 `NOT_FOUND` 로 끝났다.
  - 새 연결에서는 곧바로 보낸다. 걸린 것은 옛 프로세스의 옛 연결이다.
- **판단: 앱 실패.**
  - 휴대폰이 네트워크를 바꾸면(비행기 모드, 와이파이 ↔ 모바일) 주소가 바뀌는 것은 흔하다.
  - 그때 대기열 머리의 요청이 끝없이 걸리면 00 §8.1 「대기열 … 연결이 오면 올린다」·sync-contract SC-A2 를 지키지 못한다.
  - 환경 지표(호스트 load 5~9, 기기 0.5~5, 디스크 14Gi 이상, 앱 ANR 0)는 정상이었다.
  - 생성자 G5 에서는 올라갔다. 그때는 수정 시점에 쓸 수 있는 오래된 연결이 없었던 것으로 보인다(타이밍에 따라 갈림).
  - 계약대로 시간 초과는 다시 돌리지 않았다.

### 필수 수정 (2회차 이어서 (2))
1. **[보류 쓰기가 끊기기 전 연결에 걸림]** `lib/data/remote/supabase_remote.dart`(HTTP 클라이언트), `lib/data/sync/sync_engine.dart` `_flushOnce`·`networkRecovered`
   - 증상: 연결된 채 쓰던 앱에서 비행기 모드를 켜고 할 일을 고친다. 첫 보내기 요청이 끊기기 전의 keep-alive 연결로 나가 끝나지 않는다. 끄고 나서 2분이 지나도 올라가지 않고, 복구 신호도 그 요청을 끊지 못한다.
   - 재현: `SPRINT3B_ANDROID=1 bash harness/checks/sprint-3B-android.sh`(새 AVD, 연결된 채 로그인 → E6 비행기 모드 켜고 끔 → B12 끊긴 채 두 번 수정 → B13 끔).
     - 확인: `run-as … sqlite` 의 `write_queue` attempts 가 1에서 멈춤.
     - 확인: `/proc/net/tcp` 에 옛 주소의 ESTABLISHED 소켓, tx_queue 0 아님.
   - 기대
     - 00 §8.1 쓰기 「대기열이 순서대로, 연결이 오면 올린다」.
     - SC-A2: 비행기 모드를 끈 뒤 서버 도달(T0)부터 `SYNC_PULL_LIMIT_MS`(5000) 안에 서버 X 가 값2·version +2.
   - 고치는 방향 예(구현은 생성자가 정한다)
     - 원격 요청에 시간 제한을 두어 일시 오류로 바꾸고 재시도 경로를 타게 한다. 값은 `policies.dart` 상수(새로 정함)와 질문 번호로 둔다.
     - 또는 복구 신호 때 걸린 요청·연결을 버리고 새 연결로 다시 보낸다.
     - 어느 쪽이든 `lib/data/remote`·`lib/data/sync` 의 대기열 보내기 경로를 바꾸는 일이다. 계약 「만들지 않는 것」의 「대기열 … 바꾸지 않는다」와 부딪치므로 **사람이 범위 예외를 정해야 한다**(1회차 필수 수정 1 과 같은 절차).
   - 단위 테스트(이름에 §): 가짜 원격의 요청이 끝나지 않을 때(Completer 를 끝내지 않음) 다음을 본다.
     - 시간 제한 뒤 재시도로 이어진다.
     - 또는 복구 신호에 다시 보낸다.
     - 그 사이 뒤 항목 순서가 지켜진다.
2. 고친 뒤 평가자는 안드로이드 B12~B15 를 다시 돌린다. 이번에 판정하지 못한 B13(보류 없음)·B14 를 포함한다. 앱 코드가 바뀌므로 웹·정적·회귀(`run-all.sh`)도 다시 돈다.

### 품질 점수 (2회차 이어서 (2) 반영)
- 동기화 **5**(합격선 8): 안드로이드 복구 뒤 보류 쓰기가 올라가지 않는다(SC-A2 (가) FAIL). 웹은 통과.
- 기능성 **6**(합격선 7): 끊긴 동안 고친 것이 복구 뒤 서버에 오르지 않는다(ITEM-107 steps ④). 다른 점수는 위 표 그대로.

### 기기 상태 (끝)
- 진단 뒤 `pm clear` → `android-login.sh` 「PASS LOGIN」.
- 이번에 만든 일반 디버그 apk(계정 값 0)가 깔려 있다. 로그인된 채 받은편지함, 비행기 모드 꺼짐.
- 서버의 검사 행(`S3BA-*`)은 0개다(스크립트 정리 뒤 사용자 토큰 REST 로 확인).
- `adb root` 는 진단 때 `/proc/net` 을 읽으려고 한 번 썼다. 판정 절차(E6·시각 규칙)에는 쓰지 않았다.

## features.json 변경 (2회차)
- passes → true: 없음. ITEM-107·108 은 `false` 그대로다(2회차 이어서 (2): B13 FAIL, B14 판정 못함).

## 3회차 — 안드로이드 실행 전에 정한 판정 규칙 (2026-12-04 14:05, 결과를 보기 전에 적음)
- B12~B14 의 시간 한계(3000·5000·5000ms)를 넘었을 때
  - 그 구간에 호스트 1분 load ≤ 10, 기기 load 가 낮음(1분 ≤ 10), 그 구간 logcat 에 시스템 ANR·watchdog 없음 → **앱 실패**. 다시 돌리지 않는다.
  - 셋 중 하나라도 어긋나면 → H5 「확인 불가」(환경). 통과로도 실패로도 세지 않는다.
- E7 로그인 실패: 낮은 load 에서 한 번만 다시 한다. 두 번째도 실패하면 같은 환경 문제 2회 연속으로 보고 멈춘다.
- 시간 초과는 다시 돌리지 않는다(계약 「시각과 로그 수집 규칙」).

## 3회차 (2026-12-04 13:56~14:25) — 판정: **통과**

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 대상: ITEM-107·108. 계약 `harness/contracts/sprint-3B.md`, 예외 줄 `31f671a`(재구독)·`1f2da38`(대기열 보내기 경로, B13). Q74(`6fab3b9`)·Q75(`18edc76`) 사람 결정.
- 비교 범위: BASE `5d1629d` ~ END `3817a7e`(생성자의 마지막 커밋). 이 회차에 앱 코드가 바뀌었으므로 웹·정적·회귀·안드로이드를 모두 다시 돌렸다.
- 생성자의 자체 점검(에뮬레이터 2회)은 통과 근거로 쓰지 않았다. 아래 수치는 모두 평가자가 이 회차에 직접 돌린 결과다.

### 환경 측정 (사람 결정 1)
기록: `artifacts/sprint-3B-r3-watch.log`(15초 간격, 호스트 load·E1·기기 load).

| 시점 | 호스트 load 1/5/15분 | 기기 load 1분 | E1(호스트 여유) |
|---|---|---|---|
| 시작 13:56 | 2.05 / 6.53 / 16.76 (`uptime`) | 0.58 | 24Gi (`df`) |
| apk 빌드 14:03~14:04 | 3.9 안팎 | 0.05 | 23.87Gi |
| 안드로이드 직전 14:05:49 | **3.21** / 3.72 / 10.05 | 0.30 | 23.85Gi |
| 안드로이드 도는 동안 14:05~14:07 | 최대 8.15 | 최대 3.26 | 23.81~23.93Gi |
| 안드로이드 끝 14:07:53 | 7.50 | — | — |
| `run-all` 직전 | 3.73 | — | — |
| 전 구간 | 최대 18.27(`run-all` 의 빌드·테스트 중, 시간을 재는 안드로이드 구간 밖) | | 최소 23.12Gi |

- 시간을 재는 안드로이드 단계 직전과 도는 동안 호스트 1분 load 는 10 아래였다. 기다릴 필요가 없었다.
- E1 은 내내 10Gi 이상이었다.
- 에뮬레이터: `Pixel_6a`(`emu avd name`), API 35, 가동 10분, 비행기 모드 0, 앞 창은 이 앱의 `MainActivity`.

### apk (사람 결정 7)
- HEAD(`3817a7e`, 앱 코드 기준 `66b5a35`)로 `flutter build apk --debug --dart-define-from-file=.env.test` 를 했다. 성공(14:03:45~14:04:01, `artifacts/sprint-3B-r3-apk.log`). 빌드 동안 E1 감시를 계속했다(23.87Gi).
- 만든 apk 확인(`artifacts/sprint-3B-r3-apk-check.log`)
  - 항목 570개 중 계정 값 4개·검사용 DB 비밀번호와 일치하는 항목 0. 양성 대조로 `SUPABASE_URL` 은 1개 항목에서 나온다.
  - 커널에 새 코드가 들었다: `GuardedRemote` 5, `classifyNetworkChange` 4, `networkEvents` 4, `resetConnections` 12, `_pullForceAgain` 6, `isPostgresChangesReady` 3, `_onReady` 3, 표지 2. 임시 표지 `B13-TEMP`·`G4-TEMP` 0.
- 스크립트는 `SPRINT3B_APK` 없이 기본 경로(이 apk)를 `install -r` 했다. 그래서 기기에서 시험한 것은 수정된 코드다. 2회차의 「`container: true` 를 옛 빌드에서 보일 수 없음」 한계는 이번에 없어졌다.

### 안드로이드 B12~B15 (사람 결정 6) — **모두 PASS**
`SPRINT3B_ANDROID=1 bash harness/checks/sprint-3B-android.sh` 를 따로 돌렸다(P6). 종료 코드 0. 기록: `artifacts/sprint-3B-r3-android.log`, 단계 `artifacts/sprint-3B-android-steps.log`, logcat `artifacts/sprint-3B-android-logcat.log`.

- 환경 확인 PASS
  - E0 health 200, E1 23.8Gi, E2, E3 `/data` 4.34GB, E4 영어 자판.
  - **E7 `android-login.sh` 「PASS LOGIN」**(첫 시도).
  - E5 덤프 2159·2232·2246ms, E6 비행기 모드 양성·음성 대조.
  - E8 기록: 시계 차 163ms, DB 복사 왕복 67ms.
- **B12 PASS**: 비행기 모드에서 대화상자로 두 번 고침. (가) 로컬 DB 값2 **189ms**(≤3000), (나) 화면에 값2, (다) 5000ms 뒤 서버 제목·version 1 그대로.
- **B13 PASS**: 끈 뒤 T0 = 1267ms.
  - (가) 서버 X = 값2·version +2 **T0+283ms**(≤5000), 값2 뒤 값1 없음. 서버 제목 순서 v1 → v2.
  - (나) W 의 웹 수정이 로컬 DB 에 T0+670ms·화면에 보임.
  - (다) 복구 표지 1번(T0−104ms, 기록만).
- **B13(보류 없음) PASS**: 대기열 0 으로 시작(2회차에 깨졌던 시작 조건이 이번에는 섰다). T0 = 끈 뒤 1153ms, W 로컬 T0+649ms, 표지 1번.
- **B14 PASS**: X 두 번 고침·Y 삭제 → 토큰 유효 → force-stop → 끊긴 채 `am start`.
  - (가) 받은편지함, X 값2, Y 없음(`artifacts/sprint-3B-android-b14-coldstart.png` 를 직접 봄 — 로그인 화면 아님, 비행기 표시, X `-v4`, Y 없음).
  - (나) 5000ms 동안 서버 X·Y 그대로.
  - (다) `write_queue` = `update_row` X·`update_row` X·`trash_tasks` Y 순서, `pending`.
  - (라) 끈 뒤 T0 = 1173ms, **T0+340ms** 에 서버 X 값2·version +2·Y `deleted_at`.
  - (마) 복구 표지 1번(T0−45ms).
- **B15 PASS**: logcat 4405줄에 금지 패턴 8종 0건. 평가자가 더 본 것: `flutter`·`AndroidRuntime` 태그의 exception·error 줄 0, `ANR in`·watchdog 0. `flutter` 줄은 표지 4개(E6·B13·보류 없음·B14)뿐이다.
- 시간 여유: B12 189/3000, B13 283/5000, B14 340/5000. 미리 정한 규칙(위 「판정 규칙」)을 쓸 일이 없었다.

### 필수 수정 확인 (사람 결정 5)
1. **재구독 사이 변경 누락: 통과**
   - FIX1-SCOPE·FIX1-UNIT PASS(구독 확인 단위 테스트 13개, `realtime_system` 은 Chrome 에서도).
   - 웹 SUB-READY PASS: 처음 구독·재구독 6회 모두 5000ms 안에 보이고, 구독 확인 뒤 tasks 읽기가 나감. 틈에 걸린 회차 5.
   - `sprint-3.mjs` DEL·A31·A36 PASS.
2. **SAVE-A11Y: 통과(웹·안드로이드)**
   - 웹: `sprint-3B.mjs` SAVE-A11Y 「3번 모두」. FIX2-UNIT(android·iOS·macOS 변형, `container: true`) PASS.
   - 안드로이드(수정 apk, 이 회차 B12, 14:06:51 파일 `artifacts/sprint-3B-android-save-node.txt`): `class="android.widget.Button" content-desc="저장" clickable="true" enabled="true"`, 경계 `[661,856][855,982]`. 칸 `제목 수정` `[225,646][855,793]` 과 겹치지 않는다. B12 가 이 노드를 눌러 저장했다.
3. **B13 (Q74): 통과**
   - 계약 예외 줄: 계약 168행 「검수 2회차 뒤: 대기열 보내기 경로 수정(B13) 예외」(`1f2da38`). FIX3-SCOPE PASS: `21020c3..3817a7e` 의 `app/lib` 변경 10개 파일이 예외 경로(`lib/data/remote`·`lib/data/sync`·`policies.dart` 한 줄·`lib/app`·`lib/main.dart`)와 Q75(`lib/platform/connectivity`) 안에 있다. 로컬 DB·대기열 저장·충돌 파일 변경 0.
   - 단위 테스트(FIX3-UNIT PASS, 이름 모두 §)
     - (a) 끝나지 않는 요청 → 복구 신호에 끊고 연결 묶음을 새로 만든 뒤 처음부터 순서대로 다시 보냄. 보낸 순서 (값1,v1)·(값1,v1)·(값2,v2), 서버 값2·version 3, 늦게 끝난 버린 요청은 반영 안 됨. X 값1 → Y 넣기 → X 값2 순서 유지. 대조: 복구 신호가 없으면 시간 제한 1ms 전까지 대기열 그대로.
     - (b) 시간 제한: `remoteRequestTimeoutMs` 1ms 전에는 기다리고, 그때 일시 오류(attempts 1, `pending`), `syncRetryIntervalMs` 뒤 순서대로 다시 보냄.
     - (c) 닿았지만 응답 없음: 다시 보낸 수정이 `VERSION_CONFLICT` 여도 서버 값 = 보낸 값이면 성공, 안내 없음(복구 갈래·시간 제한 갈래). 대조: 닿지 않았고 다른 기기가 다른 값으로 고쳤으면 「다른 기기에서 바뀜」. 넣기는 같은 ID 무시로 한 행.
     - `guarded_remote_test` 6개 VM·Chrome, `remote_reset_test` 5개(가짜 HTTP 의 끊기 신호, 새 연결 묶음으로만 나감).
   - **평가자 대조(독립 재현)**: 앱 소스를 스크래치 폴더에 복사해 `sync_engine.dart` 만 `21020c3` 판으로 되돌리고 `stuck_request_test` 를 돌렸다. **10개 중 8개 실패, 2개 통과**(대조 2개). 실패한 것은 모두 30초 시간 초과(걸림)다. `artifacts/sprint-3B-r3-control-engine-before.log`. 생성자의 「8/10」 주장과 같다. 작업 폴더의 앱 코드는 건드리지 않았다.
4. **Q75: 통과**
   - Q75-UNIT PASS(`network_events_test` 12개 VM·Chrome, 이름 모두 §): 첫 값(이전 없음) 이벤트 아님 / 같은 집합 무시 / mobile → wifi = changed(반대 방향도) / 없음 → 연결됨 = recovered / 연결됨 → 없음 = 이벤트 없음 / 여러 종류 목록의 순서만 다르면 무시, 하나 더하거나 빠지면 changed / 상태열 none → [mobile] → [wifi] = recovered 1 + changed 1 / 연결된 채 켠 앱 이벤트 0. 어댑터 `connectionTypes` 집합 테스트 3개.
   - 표지는 `recovered` 일 때만 남는다: `connectivity_android.dart` 원문에 `if (event == NetworkEvent.recovered) { debugPrint(recoveryMarker); }`, `debugPrint(recoveryMarker)` 는 1곳뿐.
   - **평가자 변이 대조**: 스크래치 복사본에서 `classifyNetworkChange` 의 `return NetworkEvent.changed;` 를 `return null;` 로 바꾸면 `network_events_test`+`recovery_events_test` 35개 중 **5개 실패**(changed 갈래), 복구 테스트 30개는 통과. 테스트가 바뀜 갈래를 실제로 잡는다. `artifacts/sprint-3B-r3-control-q75-mutant.log`.
   - B8 이 보는 `recovery_events_test.dart` 는 `1cfdde0` 에서 도우미만 `networkEvents(...).where(recovered)` 로 바뀌었고 상태열·기대 횟수는 그대로다(`git diff 21020c3 HEAD` 로 확인). B8 의 이름 패턴은 바꾸지 않았다.

### 한계 (사람 결정 2·3 — 실패가 아니다)
1. **원래의 「끊기기 전 연결에 걸림」은 기기에서 재현되지 않았다.**
   - 2회차 이어서 (2) 의 걸림(옛 주소 소켓에 보내지 못한 본문 1439바이트)은 생성자의 기기 확인에서 다시 나오지 않았다. 이 회차 B13 도 T0+283ms 에 올라가 걸림이 없었다. 이 회차에 평가자는 소켓 표본을 따로 뜨지 않았다.
   - 그래서 이 수정이 그 걸림을 기기에서 푼다는 직접 증거는 없다. 근거는 단위 테스트와 대조(엔진 수정만 되돌리면 `stuck_request_test` 10개 중 8개 실패 — 평가자가 독립으로 재현)다.
   - 기기 확인이 보여 주는 것은 「새 경로(시간 제한·끊기·새 연결 묶음·종류 바뀜)가 정상 흐름에서 B12~B14 를 깨지 않는다」는 것이다.
2. **종류 바뀜 경로(`changed`)는 단위 테스트로만 덮인다.**
   - `changed` 는 로그를 남기지 않으므로 logcat·소켓 기록으로는 기기에서 그 경로가 돌았는지 말할 수 없다.
   - 이 회차 B13·B14 의 빠른 반영(T0+283·340ms)이 `changed` 덕인지, 와이파이로 바뀌기 전에 끝났기 때문인지 가릴 수 없다.
   - 덮는 것: 위 Q75 단위 테스트 12개 + 변이 대조 5개 실패.

### 웹·정적·회귀 (사람 결정 8)
`./init.sh --stop` → `./init.sh --test`(guard 통과, HEAD 코드 웹 앱) 뒤 `env -u SPRINT3B_ANDROID bash harness/checks/run-all.sh` → **종료 코드 0** (`artifacts/sprint-3B-r3-runall.log`).
- OK: `0-android`(SKIP), `0-web` 6, `0` 13, `1.mjs` 30, `1.sh` 4, `1T.mjs` 6, `1T.sh` 11, `2.sh` 21, `3.mjs` 10(DEL 포함), `3.sh` 40, `3B-android`(SKIP), `3B-b18`(SKIP), `3B.mjs` 6, `3B.sh` 20, `sync-acceptance` 7(S1~S5·S9). SWEEP 0. SKIP 은 통과 근거로 세지 않았다(안드로이드는 위에서 따로 돌림).
- 페이지 예외 0 (모든 mjs 의 `PE` PASS).
- `sprint-3B.sh` 20 PASS(`run-all-sprint-3B.sh.log`)
  - B6: `flutter analyze` 이슈 0, VM **1476/1476**(건너뜀 0), Chrome **1031/1031**(이번에 `network_events_test`·`guarded_remote_test` 를 더함), `test/core` 서울 936 = 뉴욕 936, apk·web 빌드 0.
  - B19: 새 테스트 파일 13개 85개 이름 모두 §, VM 전체 § 없는 이름 0.
  - B1·B3·B4·B7·B8~B11·B20·B21·FIX1·FIX2·FIX3·Q75 모두 PASS.
- `sprint-3B.mjs` 6 PASS: EDIT 201ms, B16(같은 값), B16(2877ms, 「다른 기기에서 바뀜」), SUB-READY, SAVE-A11Y, PE.
- 정책 값(`policy-literals.sh`): 후보 82, `lib/core/rules` 밖 0. 2회차와 같은 후보라 판단도 같다(위반 0).
  - `policies.dart` 추가는 `remoteRequestTimeoutMs = 15000` 한 줄이다. 주석에 「00 §8.1 … (새로 정함) 〔바뀔 수 있음〕. Q74」.
  - `lib/data`·`lib/features`·`lib/platform`·`lib/app`·`main.dart` 에 15000·`seconds: 15` 리터럴 0. 엔진은 상수를 가져다 쓴다(`Duration(milliseconds: remoteRequestTimeoutMs)`).
  - `lib/data/sync` 에 시계·타이머·`.timeout(` 직접 호출 0. `GuardedRemote` 는 주입된 `Scheduler` 로만 잰다.
  - [추정]·[미확인] 새 값 없음.

### 평가자 스크립트 수정 (사람 결정 4) — `harness/checks/sprint-3B.sh`
- **범위**: END `21020c3` → `3817a7e`. 평가자 커밋 `d075901`·`2b52750`·`e5f6ac5`·`b07c90e`·`dab1015`·`cf215b4` 를 B1 제외 목록에 더했다. Chrome 대상에 `network_events_test`·`guarded_remote_test` 를 더했다.
- **B2 오탐 고침 (강도 유지)**
  - 원인: 2회차 평가 기록(`2b52750`)의 예시 문구 3개가 키 모양 정규식에 걸렸다. 평가자가 다시 셌다: 3건 모두 그 파일의 예시 문구이고 값이 없다(가린 출력으로 확인).
  - 고친 것: 서비스 역할 키 이름·DB 비밀번호 변수 이름 뒤에 **실제 값 모양**(키 글자 20자 이상 / 비밀번호 8자 이상, 따옴표 허용)이 이어질 때만 센다. 2회차에 비밀 키 접두어에 한 것과 같은 원칙이다. 말줄임표·`<…>`·한 글자 값은 값으로 치지 않는다.
  - 더한 것: 검사용 DB 비밀번호의 **실제 값**(`.env.test`)도 계정 값과 같은 방식(일치 수만, 출력 없음)으로 커밋된 파일·커밋 메시지·패치에서 찾는다. 키 모양이 아니어도 진짜 값이면 걸린다.
  - 빼지 않은 것: 파일·커밋 제외는 여전히 없다. JWT 의 역할 검사는 그대로다.
  - **대조(매 실행, 메모리 안 가짜 값만)**: 실행 때 문자열을 조립하는 가짜 양성 7개(접두어 키, JSON 안 접두어 키, 서비스 역할 이름 + 긴 값 두 모양, 비밀번호 변수 + 값 두 모양, 역할이 서비스 역할인 가짜 JWT)는 모두 1건, 음성 7개(값 없는 접두어, 2회차 기록의 예시 문구 3가지, 정규식 원문 모양, 역할이 anon 인 가짜 JWT 등)는 모두 0건이어야 B2 가 통과한다. 실제 값 일치도 가짜 값으로 1/0 대조. 이번 실행: 대조 통과, `5d1629d..HEAD` 키 모양 0, 값 일치 0.
- **B5**: `policies.dart` 의 추가 줄 중 주석이 아닌 줄이 정확히 `const int remoteRequestTimeoutMs = 15000;` 하나이고 지운 줄 0, 주석에 Q74·(새로 정함)이 있을 때만 통과한다. 그 밖의 상수 추가·값 변경·지운 줄은 FAIL.
  - 음성 대조(가짜 diff): 상수 하나 더 → 0, 값 20000 → 0, 지운 줄 → 0. 양성(실제 diff) → 1.
  - 리터럴 검사에 15000·`seconds: 15` 를 더했고, 시계 검사에 `.timeout(` 을 더했다.
- **새 검사**: FIX3-SCOPE·FIX3-UNIT·Q75-UNIT(위 「필수 수정 확인」 3·4).
- 커밋 뒤에 B2 를 새 HEAD 로 다시 돌린다(평가자 커밋이 검사 범위에 들어오므로). 결과는 아래 「커밋 뒤 B2」.

### 커밋 뒤 B2
- 평가자 커밋 `d6213b6`(검사)·`314c67e`(이 기록)·`b4d4036`(passes) 뒤 새 HEAD 로 `sprint-3B.sh` 의 정적 부분(B1~B5·B7)을 다시 돌렸다: 모두 PASS. B2 키 모양 0, 값 일치 0, 대조 통과(`artifacts/sprint-3B-r3-b2-after-commit.log`).

### 동기화 (`harness/sync-contract.md`, 3B 까지 해당하는 줄)
| 수단 | 시나리오 | 결과 | 근거 |
|---|---|---|---|
| E2E | S1~S5 | PASS | `sync-acceptance.mjs` 7 pass (S1 1837ms, S2 1877ms) |
| E2E | 처음 구독·재구독 직후의 변경 | PASS | SUB-READY 6/6(틈 5회), DEL PASS |
| 에뮬레이터 | A1 (B12) | PASS | 로컬 값2 189ms, 서버 그대로 |
| 에뮬레이터 | A2 (B13, 보류 없음 포함) | PASS | 서버 X 값2·+2 T0+283ms, W T0+670ms / 보류 없음 W T0+649ms |
| 에뮬레이터 | A3 (B14) | PASS | 끊긴 채 콜드 스타트 받은편지함, 대기열 순서 유지, T0+340ms 반영 |
| 단위 테스트 | U1~U7 | PASS | VM 1476 통과 |
| 웹 E2E | U1 (B16) | PASS | 2877ms, 같은 값이면 안내 없음 |
| SQL | D1~D4 | 서버 변경 없음 | `supabase/` 변경 0 (B3) |

- 명세 일치: 모델·마이그레이션·RLS 는 바뀌지 않았다(`supabase/` 0, `lib/data/local` 0). REST 요청은 같은 사용자 접근 토큰을 쓰는 REST 전용 클라이언트로 나간다(`production_services.dart`). 그래서 RLS 경계는 그대로다. `sync-acceptance` S4(다른 계정 C 의 화면·REST·프레임에 A 의 데이터 0)가 이 회차에도 PASS 다.

### 원본 화면 비교
- 확인 불가: `harness/reference/` 에 원본 스크린샷이 없다(README 만). 임시 대화상자(Q61)는 원본 화면이 아니다.

### 계약 기준 (3회차)
| # | 결과 | 근거 |
|---|---|---|
| B1~B7 | 통과 | 위 「웹·정적·회귀」 |
| B8~B11 | 통과 | 단위·위젯 |
| B12 | **통과** | 189ms |
| B13 | **통과** | T0+283ms, 보류 없음 T0+649ms |
| B14 | **통과** | T0+340ms |
| B15 | **통과** | 금지 패턴 0 |
| B16 | 통과 | 2877ms |
| B17 | 통과 | `run-all` 0, 페이지 예외 0 |
| B18 | 통과 (1회차 이어 씀) | `c5c09a4..HEAD` 에서 `app/tool`·`app/integration_test` 변경 0. 계약에서 통과 근거가 아니다 |
| B19~B21 | 통과 | |
| D1 | 통과 | 웹 세 폭(2회차 스크린샷), 에뮬레이터: B12·B14 화면을 직접 봄 — 겹침·잘림 없음, 「저장」·「제목 수정」 경계 겹치지 않음 |
| D2 | 통과 | 시간 제한·끊기는 `GuardedRemote` 한 곳, 종류 판정은 `classifyNetworkChange` 한 곳, 엔진 진입은 `networkRecovered` 한 곳 |
| SAVE-A11Y·SUB-READY·FIX1~3·Q75-UNIT | 통과 | |

### 품질 점수 (3회차)
| 기준 | 점수 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 8 | 8 | 00 §8.1 「대기열 순서대로, 연결이 오면 올린다」를 기기에서 지킨다. 임시 화면(Q61)은 채점에서 뺐다 |
| 명세 추적 | 9 | 8 | 빠진 줄 없음. Q74 (1)(2)(3)·Q75 의 갈래마다 § 이름 테스트, 대조·변이로 테스트가 실제로 잡는 것을 확인 |
| 동기화 | 8 | 8 | 3B 까지의 표 줄 모두 PASS(E2E·에뮬레이터 A1~A3·단위·웹 U1) |
| 기능성 | 8 | 7 | 끊긴 동안 고치기·지우기 → 복구·콜드 스타트 뒤 서버 반영이 기기에서 끝까지 된다 |
| 제품 완성도 | 7 | 6 | 스텁 없음 |
| 디자인 품질 | 7 | 6 | 기존 테마 그대로, SWEEP 0 |
| 완성도(craft) | 7 | 6 | 웹 세 폭·에뮬레이터 화면 문제 없음 |
| 코드 상태 | 8 | 6 | analyze 0. 감싸개 한 곳, 순수 판정 함수 분리. 아래 권장 수정 참고 |

### 필수 수정
- 없음.

### 권장 수정 (통과에 영향 없음)
- `GuardedRemote` 가 `deleteAccount` 도 15초 시간 제한으로 감싼다. 탈퇴(스프린트 9)는 대기열 요청이 아니다. 그때 계약에서 이 시간 제한을 받아들일지 정한다.
- 시간 제한 하나가 `resetConnections` 로 그때 진행 중인 다른 요청(당겨오기 등)도 끊는다. 생성자가 알려진 한계로 적었다(progress 「알아 둘 것」 (3)). 그 요청은 일시 오류로 다시 하므로 데이터 손실은 없다.

### 확인 필요
1. **한계 2개** (사람 결정 2·3, 위 「한계」): 원래의 걸림은 기기에서 재현되지 않았다. `changed` 경로는 단위 테스트로만 덮인다.
2. B18(통합 테스트)은 이번에도 다시 돌리지 않았다. 계약에서 통과 근거가 아니고, 해당 경로 변경이 0이다.
3. 임시 처리(Q61·Q68·Q72·Q73) 부분은 통과 근거로 세지 않았다. 계약 「임시 처리 표시」 대로 계약 구현만 판정했다.

### 기기 끝 상태
- 스크립트 정리 뒤 비행기 모드 0, 앞 창은 이 앱의 `MainActivity`, 로그인된 채 받은편지함(접근성 이름 `받은편지함 화면`·`repro 수정` 확인), 이번에 만든 일반 디버그 apk(계정 값 0).
- 검사 행: 스크립트가 끝에 `purge_tasks` 로 지웠다. 기기 받은편지함에는 `repro` 하나만 보인다(`S3BA-*` 0).

### features.json 변경 (3회차)
- ITEM-107 `passes: false → true`, ITEM-108 `passes: false → true`. 스크립트(`sprint-3B.sh` 20 PASS, `sprint-3B.mjs` 6 PASS, `sprint-3B-android.sh` E0~E8·B12~B15 PASS, `run-all` 0)와 직접 확인(B14 화면, 「저장」 노드, 대조) 모두에서 통과했다.
