# 스프린트 3B 검수 (2회차)

## 판정: 실패 — **앱 실패(B13), 3회 한도 중 2회차 실패**

**최종 판정은 맨 아래 「2회차 이어서 (2)」 를 본다.**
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

## features.json 변경
- passes → true: 없음. ITEM-107·108 은 `false` 그대로다(2회차 이어서 (2): B13 FAIL, B14 판정 못함).
