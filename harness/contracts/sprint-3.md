# 스프린트 3 계약

- 상태: 제안 (generator, 2026-11-17)
- 제안 때 HEAD: `3fb5fed` (변경 범위 검사의 비교 기준)
- 대상 항목: ITEM-100 ~ ITEM-111 (features.json id, sprint `3` 12개). 새 ITEM 없음.
  100 로컬 DB 나머지 테이블·테이블별 커서 / 101 원격 대응(00 §7 전체) / 102 RPC 대기열·멱등 / 103 오류 대응 / 104 version 충돌 / 105 자동 저장 충돌 예외 / 106 RPC 충돌 / 107 (안드로이드) 오프라인 편집 → 복구 / 108 (안드로이드) 껐다 켜도 대기열 / 109 (안드로이드) 주기 동기화 작업 / 110 (웹) 메모리 DB 폴백 / 111 당겨오는 때·구독 범위
- 이 스프린트에 같이 하는 것(사용자 결정 2026-11-17): **Q33 웹 탭 두 개 보내기 잠금**, 스프린트 2 평가 권장 수정 중 **테스트 이름 § 달기·시간대 꼬리표**, 1T 에서 미룬 **화면 오류 처리·`DriftLocalStore.close()` 대기 제한**.
- 작성: generator / 검토: evaluator
- 스프린트 3 = `docs/B-flutter.md` §6 의 3단계 「데이터 층」(1T 가 앞당긴 범위는 다시 만들지 않고 넓히기만 한다). **서버(`supabase/`)는 바꾸지 않는다**(기준 A3). 바뀌는 곳은 `app/lib/data/`, `app/lib/platform/`, `app/lib/app/`, `app/lib/features/task_list/`(작은 화면 연결), `app/lib/core/rules/policies/policies.dart`(새 상수), `app/test/`, `app/integration_test/`, `app/android/`, `app/pubspec.*`, `docs/open-questions.md`, `harness/progress.md` 이다(기준 A1).
- 합격 조건: `harness/sync-contract.md` 의 **U1~U4**(단위, 시작 3), **A1~A3**(안드로이드, 시작 3), 그리고 이미 통과한 S1~S5·U5~U7 회귀. 거기에 Q33 의 **탭 두 개 E2E**(아래 A31).

## 판단이 필요한 것 (맨 위)

**막힘은 없다.** 아래는 기본안으로 진행하고, 사람이 다르게 정하면 고친다.

1. **스프린트 크기 (사람이 정함, 기본안: 나누지 않는다)** — 의견: **12개 한 번은 크다.** 서버·규칙은 이미 있어 새로 짜는 양은 적지만, 데이터 층 확장(테이블 11개·RPC 15개 대응), 충돌 처리, 웹 잠금·메모리 DB, **안드로이드 에뮬레이터 검수 3건**, 앞 스프린트 정리가 한꺼번에 평가된다. 3회 수정 한도(CLAUDE.md §10.3)에 부담이고, 안드로이드 쪽이 환경(에뮬레이터·adb)에 걸리면 웹·단위 쪽 통과까지 같이 막힌다. **나누는 선을 이미 만들어 두었다**: **3A = 단계 1~7**(웹·단위: ITEM-100~106, 110, 111, Q33, 정리) / **3B = 단계 8~9**(안드로이드: ITEM-107~109). 3A 끝에 게이트가 있어(단계 7 끝) 나누기로 하면 계약을 다시 쓰지 않고 3B 항목의 `sprint` 값만 사람이 바꾸면 된다. 기본안은 sprint-2 와 같이 CLAUDE.md §5 대로 **한 스프린트**다.
2. **안드로이드 에뮬레이터 준비 (사람, H2)** — ITEM-107~109 와 sync-contract A1~A3 는 에뮬레이터 + adb 가 있어야 판정된다. 「확인 불가는 통과가 아니다」(sync-contract §1.2)라서 에뮬레이터가 없으면 이 스프린트는 통과하지 못한다(3A/3B 로 나누면 3A 는 영향 없음). 스프린트 0 때처럼 Gboard 를 **영어 자판**으로 두어야 `adb shell input text` 가 맞게 들어간다.
3. **네트워크 복구 감지 플러그인 (사람에게 묻기, H3)** — Q31 이 「3단계 계약에서 사람에게 묻는다」고 했다. 안드로이드의 「네트워크가 되살아났다」를 알려면 `connectivity_plus` 같은 플러그인이 필요한데 CLAUDE.md §8 의 허락 목록에 없고 `sprint-1T.sh` A31 의 금지 목록에도 있다. **기본안 = 넣지 않는다.** 안드로이드는 재시도 타이머(`syncRetryIntervalMs`)·앞으로 옴·주기 작업·내 쓰기 뒤 당겨오기로 복구한다. A2 「복구 사이의 다른 기기 변경도 당겨 온다」는 재시도 타이머만으로 `SYNC_PULL_LIMIT_MS` 안에 닿는지 평가자가 잰다(재시도 간격 3000ms < 5000ms). 못 맞추면 그때 허락을 구한다. 허락하면 `lib/platform/connectivity/` 안에서만 쓴다.
4. **화면에 둘 임시 수정 UI (사람, H4, 기본안: 포함)** — ITEM-107 이 「할 일 제목을 고친다」인데 편집 화면은 4단계다. 기본안은 1T 처럼 **받은편지함 행에 아주 작은 임시 수정**(「{제목} 수정」 버튼 → 칸 하나가 든 대화상자 → 저장)을 둬서 안드로이드·웹 검사가 사용자처럼 조작하게 한다. 4단계가 정식 상세 화면으로 바꾼다(1T 임시 삭제와 같은 취급). 문구는 명세에 없어 **Q61 임시**다. 뺀다고 정하면 `integration_test` 가 엔진을 직접 불러 고치는 것으로 A38~A40 을 대신한다(그 경우 「사용자 조작」 확인이 약해진다).
5. **새 패키지 알림 (승인 요청 아님)**: `workmanager`(B-flutter §1·CLAUDE.md §8 허락 목록), `integration_test`(`dev_dependencies`, `sdk: flutter`, B-flutter §1). 이름·버전은 `progress.md` 에 적는다. 그 밖의 새 패키지는 **넣기 전에 사람에게 묻고 멈춘다**(`connectivity_plus`·`web`·`uuid` 포함). 웹 Web Locks 는 `dart:js_interop` 만으로 한다(SDK 기본, 기존 `connectivity_web.dart` 선례). 패키지 `web` 은 쓰지 않는다.
6. **웹 전용 코드 위치 (알림)**: 사용자 지시대로 웹 전용 코드는 `lib/platform/` 아래 **`web/` 폴더**에만 둔다. 저장소 방식(B-flutter §2 「`android/ · web/` 로 나눔」, 기존 `platform/notifications/web/`·`focus_service/web/`)과 기존 조건부 내보내기(`platform/connectivity/`)에 맞춰 `lib/platform/send_lock/{send_lock.dart(조건부 내보내기), send_lock_stub.dart(늘 권한 있음), web/send_lock_web.dart}`, `lib/platform/local_db/{…, web/…}`, `lib/platform/background_sync/{…, android/…}` 로 둔다. `lib/data`·`lib/features`·`lib/app` 에는 `dart:js_interop`·`kIsWeb`·`dart:io`·`package:drift/wasm.dart` 를 쓰지 않는다(`sprint-1T.sh` A31).
7. **서버 변경 없음 (확인함)**: R1 `set_task_status` 는 완료 사본 ID 가 이미 있으면 version 검사보다 **먼저** 저장된 결과를 돌려주고(마이그레이션 `…0010` 줄 ~273), R4 는 서버 오류에 현재 행을 담아 `VERSION_CONFLICT` 로 올린다(`app_internal.fail`). 그래서 대기열 재전송 멱등과 충돌 처리는 **클라이언트만으로** 된다. 이미 반영한 마이그레이션은 고치지 않는다. 구현 중 서버 변경이 꼭 필요해지면 **멈추고 사람에게 알린다**(새 파일 `supabase/migrations/20261118…_<이름>.sql` 로만, `db-push-test.sh`(사람 확인)로만 반영, 시연용 프로젝트는 사람이 직접).
8. **열림 질문 (임시 처리로 진행, 막지 않음)**: 이번에 새로 적은 **Q59~Q65**(아래 「동기화 영향」). 걸리는 기존 질문: **Q28**(대기열 오류 분류 — `VERSION_CONFLICT` 만 이번에 `failed` 가 아니라 충돌 처리로 바뀜), **Q29**(당겨오기와 보류 항목 — 이번에 덧입히기로 확장), **Q31**(복구 감지, H3), **Q56**(예전 회차 완료 사본 식별 — **규칙 결과 ↔ 행 변환 어댑터를 이번에 만들지 않으므로 6단계 계약에서 정한다**, H5), **Q17**(로그아웃 범위, 4단계 전). 평가자가 임시 처리를 받아들일 수 없으면 수정 요청에 쓴다.
9. **앞 평가 지적의 개수 차이 (알림)**: 스프린트 2 평가는 § 없는 테스트 이름을 「4개」라 적었지만 VM 전체를 돌려 보니 **10개**였다(아래 단계 1). 평가자가 짚은 4개 + 같은 종류 6개를 모두 바꾸는 것을 기본안으로 한다. 이름 문자열 줄만 바꾼다.

## 시작 전 조건 / 사람이 해야 하는 일

값은 계약·로그·커밋에 적지 않는다. **G0: `bash harness/checks/guard.sh` 통과.** 서버에는 쓰지 않는다. `db-push-test.sh`·`db-test-remote.sh` 는 쓰지 않는다(기준 A3).

| # | 사람이 하는 일 | 필요한 때 | 확인 |
|---|---|---|---|
| H1 | 스프린트 크기 결정(위 1) | 계약 승인 전 | 나누면 3B 의 `features.json` `sprint` 값 변경(사람) |
| H2 | 안드로이드 에뮬레이터 준비(위 2): 앱 설치 가능, 영어 자판, `adb` 접속 | 단계 8 (3B 검수 전) | 평가자 `sprint-3-android.sh` 가 `SKIP` 이 아니라 `PASS`. 없으면 확인 불가 |
| H3 | 네트워크 복구 플러그인 허락 여부(위 3) | 단계 8 | 기본안은 안 넣음 |
| H4 | 임시 수정 UI 포함 여부(위 4) | 단계 7 | 기본안 포함 |
| H5 | Q56(예전 회차 완료 사본 식별)을 6단계 계약으로 미루는 것 동의(위 8) | 계약 승인 전 | 기본안 미룸 |

사람이 하지 않는 일: 시연용 프로젝트 반영, 인증 설정, Playwright 설치(이미 됨).

## 이번 스프린트에서 만드는 것

구현은 **번호 순서대로** 나눠 한다. 각 단계 끝에 `flutter analyze`(경고 0)와 `flutter test`(VM)를 통과시키고 커밋한다(CLAUDE.md §5). `lib/core/` 를 바꾼 단계는 `flutter test --platform chrome test/core` 도 돌린다. **단계 7 끝이 3A 게이트**(전체 자체 점검 후 평가 가능 상태).

**공통 약속 (아래 단계에 다시 적지 않는다)**
- `lib/data/sync/` 는 시계·타이머를 직접 읽지 않는다. `Clock`·`Scheduler` 를 주입받고 원격(`Remote`)·로컬(`LocalStore`)은 인터페이스로 받는다(`sprint-1T.sh` A24). 새 동기화 코드는 가짜 원격·가짜 시계로 **실제로 기다리지 않고** 돈다(`Future.delayed`·`sleep`·`pumpAndSettle(const Duration…)` 를 `test/data/sync`·`test/support` 에 쓰지 않는다).
- 정책 값(300·500·3000·5000 같은 시간·크기)은 `lib/data`·`lib/platform`·`lib/app`·`lib/features` 에 숫자로 다시 적지 않는다(`sprint-1T.sh` A11). 새 시간·크기 값이 필요하면 `policies.dart` 에 (새로 정함)·질문 번호 주석과 함께 상수로 둔다.
- 서버 열 이름은 snake_case 그대로, 행은 `JsonRow`, 시각은 서버 문자열(마이크로초 보존) 그대로(기존 규칙).
- **서버 오류 전달**: `RemoteException` 은 상태·메시지(= spec §7.1 코드 문자열)에 더해 **PostgREST `details`(JSON 문자열)** 를 담는다. `VERSION_CONFLICT` 의 `details` 는 현재 서버 행이고 `LIMIT_EXCEEDED` 의 `details` 는 `limit`·`attempted` 다(00 §7).
- 테스트 이름(또는 group 이름)에 spec/00/B-flutter § 번호를 넣는다(CLAUDE.md §4). 이번에 새로 만드는 테스트도 마찬가지이고, 아직 명세에 없는 임시 처리는 `Q60` 처럼 질문 번호를 함께 단다.
- 테스트할 위젯에는 `Semantics(label: ...)` 를 단다(criteria.md 「Flutter 웹 테스트 준비」).

### 단계 1 — 앞 스프린트에서 미룬 것 정리 (사용자 결정 2·3)

1. **§ 없는 테스트 이름 10개** (`flutter test -r json` 으로 찾은 전부, 2026-11-17 HEAD `3fb5fed`). 이름 문자열만 바꾼다(기대값·본문은 diff 0). 아래 § 는 제안이고 평가자가 더 맞는 § 를 요구하면 고친다.

   | 파일:줄 | 지금 이름(앞부분) | 평가자 지적 | 붙일 § |
   |---|---|---|---|
   | `test/app/app_test.dart:8` | 0단계 첫 화면에 위험 확인 다섯 가지가… | **지적(app_test)** | `B-flutter §6 0단계` |
   | `test/app/app_test.dart:36` | 한글 입력 화면: 엔터로 저장하면… | 추가 | `B-flutter §6 0단계 · spec §5.2` |
   | `test/dev/probe_db_test.dart:14` | 0단계 drift 확인용 DB: 한글을 쓰고… | 추가 | `B-flutter §6 0단계 · B §4.3` |
   | `test/dev/probe_db_test.dart:25` | 0단계 drift 확인용 DB: 대량 쓰기와 지우기 | 추가 | `B-flutter §6 0단계 · B §4.3` |
   | `test/features/task_list/inbox_screen_test.dart:76` | Q34 공백만 있거나 빈 입력이면… | 추가 | `spec §5.2 · 00 §10 · Q34` |
   | `test/features/task_list/inbox_screen_test.dart:93` | Q30 한글 제목이 그대로… | 추가 | `spec §2 S1 · 00 §10 · Q30` |
   | `test/features/task_list/inbox_screen_test.dart:107` | Q30 로컬에 받은편지함 행이 아직 없으면… | 추가 | `spec §2 S1 · 00 §8.1 · Q30` |
   | `test/features/task_list/inbox_screen_test.dart:163` | criteria.md 웹 테스트 준비: 받은편지함 접근성 이름들 | **지적** | `00 §8.1 · criteria.md 웹 테스트 준비` |
   | `test/features/auth/login_screen_test.dart:90` | Q30 자격 증명 말고 다른 실패… | **지적(login Q30)** | `spec §7.3 · Q30` |
   | `test/features/auth/login_screen_test.dart:106` | criteria.md 웹 테스트 준비: 로그인 화면의 접근성 이름 4종 | **지적** | `spec §7.3 · criteria.md 웹 테스트 준비` |

2. **회차 펼치기·3000번 상한 테스트에 시간대 꼬리표**: `test/core/rules/recurrence/occurrences_test.dart` 의 그룹 **`§5.9.4 반복 돌리기 제한`**(3000번 상한 포함)과 **`§5.13.1 Q12 회차 펼치기`** 둘을 `forEachZone`(`test/support/zones.dart`)으로 감싸 `[Asia/Seoul]`·`[America/New_York]` 로 두 번 돈다. 기대값 줄은 바꾸지 않는다(벽시계 값만 쓰므로 두 시간대 결과가 같다). 같은 파일의 다른 그룹은 건드리지 않는다. 시작 전에 `grep -n forEachZone` 으로 두 그룹이 아직 감싸이지 않은 것을 확인한다.
3. **화면 오류 처리 (1T 권장 수정 1)**: `inbox_screen.dart` 에서 (가) `engine.createTask`·`deleteTask`(그리고 아래 단계 7 의 수정)가 던진 오류가 잡히지 않는 예외로 번지지 않게 잡고, 화면에 오류 한 줄(접근성 이름 `저장 오류`, 문구는 Q61 임시)을 보인다. (나) `watchInbox`·`watchTasks`·`watchSyncError` 스트림이 오류를 내면 `StreamBuilder` 가 `snapshot.hasError` 를 처리해 같은 오류 줄을 보이고 화면이 죽지 않는다. 위젯 테스트: 로컬 저장소 가짜가 던지게 하고 `tester.takeException()` 이 null, 오류 줄이 보임.
4. **`DriftLocalStore.close()` 대기 제한 (1T 권장 수정 2)**: 열기가 끝나기를 기다리는 시간에 상한(`policies.dart` 의 새 상수 `localStoreCloseWaitMs`, (새로 정함))을 둔다. 상한을 넘으면 기다리기를 멈추고 닫기를 이어 한다(오류는 삼키지 않고 닫는 쪽 오류만 올림). 단위 테스트: 열기가 영영 끝나지 않는 가짜(완료되지 않는 Future)에서 `close()` 가 시계를 앞으로 돌리면 끝난다. 기존 `local_store_close_test.dart` 4개는 그대로 통과.
5. 커밋: `test(3)` 이름 바꾸기·꼬리표(한 커밋), `fix(3)` 화면 오류 처리·`close()` 제한.

### 단계 2 — 로컬 DB 확장 (ITEM-100)

6. **drift 테이블 추가**(`lib/data/local/tables.dart`): 00 §2.2 의 `checklist_items`, `attachments`, `focus_records`, `focus_segments`, `sort_orders`, `pins`, `tags`, `list_groups`, `user_settings`, `entitlements`, `plan_limits`. 열은 00 §2.1 공통 열 + §2.2 열 그대로(이름·널 허용, 서버 마이그레이션 `…0001_tables.sql` 과 대조). 시각은 서버 문자열 TEXT, 배열·`jsonb`·`text[]` 는 JSON 문자열, `focus_records.duration_ms`(계산 열)는 서버가 준 값을 그대로 저장하고 로컬에서 계산하지 않는다. **`profiles` 는 만들지 않는다**(ITEM-100 목록에 없고 쓰는 곳이 없다, Q59). `plan_limits` 는 `id`·`user_id` 가 없고 키가 `plan` 이다(Q22) — 로컬 키도 `plan`. `entitlements`·`plan_limits` 는 **읽기 사본**이라 로컬에서 쓰지 않는다(쓰기 대기열 대상 아님, 00 §2.2 메모).
7. **스키마 버전 2 + 이전 버전 이어받기**: `schemaVersion` 을 올리고 `MigrationStrategy.onUpgrade` 로 새 테이블만 만든다(기존 `lists`·`tasks`·대기열·커서 행은 그대로). 1T 에서 쓰던 로컬 DB 파일을 열어도 데이터가 남는다. `app_database.g.dart` 는 `dart run build_runner build --delete-conflicting-outputs` 로 다시 만들어 커밋한다. `pubspec.lock` 의 drift·sqlite3 버전이 바뀌면 `app/tool/build_web_db_assets.sh` 를 다시 돌린다(안 바뀌면 안 돌림).
8. **`LocalStore`**: `getRow`/`putRow`/`deleteRow`/`allRows` 가 새 테이블을 이름으로 받는다. 키 열 이름 대응(`plan_limits` → `plan`, 그 밖 → `id`)을 한 곳에 둔다. `LocalStore.isPersistent`(메모리 DB 폴백 구분, 단계 6)와 대기열 변화 스트림 `watchQueue()`(단계 6 잠금용)를 더한다.
9. **커서·묘비**: 당겨오는 테이블은 `lists`, `tasks`, **위 11개**, `deletions` 로 늘고 테이블마다 커서가 따로 저장된다. `deletions` 의 `table_name` 이 로컬에 있는 어느 테이블이든 `row_id` 로 로컬 행을 지운다(지금은 `tasks`·`lists` 만).

### 단계 3 — 원격 대응, 오류 대응 (ITEM-101, 103)

10. **`Remote` 확장** (`lib/data/remote/`): 00 §7 표의 서버를 부르는 줄(방식 「읽기」·「쓰기」·「R…」·「E1」·「인증」. 「클라이언트」줄 제외) 마다 대응 호출. (가) **읽기**: 테이블별 변경분 읽기(`changed_at` 조건 + 키 열로 이어 읽기, 단계 2 의 키 대응), `GET /me/limits` = `plan_limits`, 첨부 서명 주소는 이번에 만들지 않음. (나) **일반 넣기**: 같은 ID 무시(`on_conflict=id` + `Prefer: resolution=ignore-duplicates`), 본문에 `user_id` 를 넣지 않는다. (다) **버전 조건 수정**: `PATCH /rest/v1/<table>?id=eq.<id>&version=eq.<기대>` + `Prefer: return=representation`; 바뀐 행이 0이면 같은 ID 를 다시 읽어 구분한다 — **행이 보이면 `VERSION_CONFLICT`(서버 행 포함), 안 보이면 `NOT_FOUND`**(00 §5.3 「0행이면 충돌」과 00 §7 「RLS 로 안 보이면 NOT_FOUND」를 합친 해석, Q60). (라) **여러 행 upsert**(`sort_orders`). (마) **RPC R1~R15**: 이름·인자 이름이 마이그레이션 `create or replace function public.<이름>(` 의 인자와 같다(R1 `set_task_status`, R2 `catch_up_task_repeat`, R3 `apply_repeat_scope`, R4 `trash_tasks`, R5 `restore_tasks`, R6 `purge_tasks`, R7 `delete_list`, R8 `bulk_tasks`, R9 `set_checklist_item_checked`, R10 `switch_task_to_checklist`, R11 `save_focus_record`, R12 `rename_tag`·`delete_tag`, R13 `put_pins`, R14 `search_parent_candidates`, R15 `set_plan`). (바) **E1 탈퇴**: 인터페이스 메서드와 호출 모양까지만 만든다(서버 함수는 스프린트 9, ITEM-037). 함수 이름은 명세에 없어 임시 `delete-account` 로 두고 Q64 에 적는다.
11. **Supabase 구현**: `supabase_remote.dart` 가 위를 구현하고, 모든 호출이 `RemoteException`(상태·코드 문자열·`details`·네트워크 여부)으로 바꾼다. 테스트는 `SupabaseClient` 에 **가짜 HTTP 클라이언트**(`httpClient` 인자)를 넣어 요청 모양(메서드·경로·쿼리·헤더·본문 키)을 단정한다. 실제 서버를 부르지 않는다.
12. **오류 대응** (`lib/data/remote/error_mapping.dart` 또는 같은 역할의 한 곳, 순수 Dart): (가) 트리거·RPC 가 올린 메시지를 `ErrorCode.fromCode` 로 spec §7.1 코드(15개 중 해당)로. 모르는 문자열은 코드 없음. (나) `details` 에서 `LimitDetail` 로 `limit`·`attempted` 읽기(`LIMIT_EXCEEDED`). (다) 버전 조건 수정이 0행이고 행이 안 보이면 `NOT_FOUND`(남의 할 일 포함). (라) **인증 SDK 오류**: `invalid_credentials` → `INVALID_CREDENTIALS`, 이미 가입된 이메일(`user_already_exists`/`email_exists`) → `EMAIL_TAKEN`, 429·`over_request_rate_limit`·`over_email_send_rate_limit` → `RATE_LIMITED`(00 §6). 네트워크 끊김은 코드가 아니다. 기존 `permanentErrorCodes`·`permanentErrorStatuses`·`AuthFailure`·`ErrorCode` 의 이름·값은 바꾸지 않는다. 기존 `SupabaseAuthService._isInvalidCredentials` 는 이 매핑을 쓰도록 모은다.

### 단계 4 — 쓰기 대기열 확장, 당겨오기 확장 (ITEM-100, 102, 111 일부)

13. **대기열 종류** (`local_store.dart` 의 상수 + `sync_engine.dart`): 기존 `insert_task`·`trash_tasks` 는 이름·동작을 유지하고 **(a) 일반 넣기(같은 ID 무시, 모든 사용자 테이블), (b) 버전 조건 수정(`update_row`), (c) RPC 호출(`rpc`: 이름·인자·대상 행 ID·기대 version·로컬 효과), (d) 여러 행 upsert** 를 더한다. 항목의 `row_ids` 가 같은 행의 순서를 지킨다(앞 항목이 `failed` 면 같은 행의 뒤 항목도 `failed`, 기존 규칙).
14. **RPC 도 로컬 먼저** (ITEM-102): 엔진에 「로컬 효과를 한 트랜잭션으로 쓰고(행 넣기·바꾸기·지우기 목록) 같은 트랜잭션에서 대기열에 RPC 호출을 넣는」 진입점을 둔다. 새 ID(완료 사본 등)와 계산값은 **호출하는 쪽이 만들어 넘긴다**. 서버를 기다리지 않는다. 대기열은 순서대로 보낸다. 같은 요청을 다시 보내도(앱이 응답을 받기 전에 끊겼다가 재전송) 결과가 한 번만 생기고 클라이언트 상태도 틀어지지 않는다 — 서버 쪽은 R1 이 완료 사본 ID 로 멱등이고, **클라이언트는 `VERSION_CONFLICT` 를 받았는데 서버 행이 이미 목표 상태면 성공으로 친다**(단계 5 의 15번 (다)). **규칙 결과(`RepeatCompleteResult` 등) ↔ `repeatResult` JSON·행 변환 어댑터는 이번에 만들지 않는다**(6단계 F8 이 쓴다, Q56 과 함께). 이번 테스트의 로컬 효과는 테스트가 직접 만든 행이다.
15. **같은 행 연속 수정 순서**: 같은 행의 보류 수정이 둘 이상이면 앞 항목 성공 때 받은 서버 version 으로 뒤 항목의 기대 version 을 올려 둘 다 반영된다(충돌 없이).
16. **당겨오기 확장**: `_pulledTables` 가 위 14개(= `lists`, `tasks`, 새 11개, `deletions`)이고, 이어 읽기·`_applyRow` 가 테이블별 키 열을 쓴다. **보류 중인 내 수정이 있는 행**을 서버 행(더 높은 version)으로 덮을 때는 보류 항목의 `changes` 를 서버 행 위에 다시 입혀 화면이 되돌아가 보이지 않게 한다(Q60). 겹침 시간 5초·쪽 크기·`version` 큰 쪽 남기기(U5·U6·U7 의 기존 동작)는 그대로.
17. **실시간 신호 범위**: 신호를 구독하는 테이블은 서버 publication 에 있는 것 중 당겨오는 테이블(`plan_limits` 는 publication 에 없으므로 제외, `profiles` 는 당겨오지 않으므로 제외)이다. `plan_limits` 는 앱 시작·앞으로 올 때·화면 진입 때의 당겨오기로만 갱신된다(Q59).

### 단계 5 — 충돌 처리 (ITEM-104, 105, 106)

18. **감지와 병합** (`lib/data/sync/conflict.dart`, 순수 Dart, 00 §8.3): 버전 조건 수정이 `VERSION_CONFLICT`(서버 행 포함)를 받으면 항목의 `base`(내가 고치기 전 값)와 서버 행을 비교한다. 내가 바꾼 필드마다: (가) 서버 값이 `base` 와 같다(서버는 그 필드를 안 바꿨다) → **내 값을 다시 적용** — 서버 행 version 을 기대 version 으로 새 수정을 보내고 로컬은 서버 행 + 내 값. 둘 다 남는다(U3). (나) 서버 값이 바뀌었고 내 값과 다르다 → **서버 값을 두고** 로컬 그 필드는 서버 값, **「다른 기기에서 바뀜」 안내 이벤트**를 낸다(U1). (다) 서버 값이 바뀌었는데 내 값과 같다 → 할 일 없음, 안내 없음(Q60). 다시 적용할 필드가 없으면 보낼 것이 없어 항목을 끝낸다. 다시 보낸 수정이 또 충돌하면 같은 방식으로 반복하되 무한 반복하지 않는다(상한 상수는 `policies.dart` (새로 정함), 넘으면 `failed` `VERSION_CONFLICT`).
19. **자동 저장 예외 (ITEM-105, U2)**: 자동 저장으로 들어온 `title`·`content` 수정은 `autosave` 표시를 달아 대기열에 넣고(엔진 진입점의 인자), 충돌 때 (나) 갈래라도 **내 값을 다시 적용**한다(안내 없음, 사용자가 치던 글을 잃지 않게). 같은 수정의 다른 필드는 위 규칙대로. 자동 저장 컨트롤러(스프린트 2 `autosave`)는 이번에 화면에 연결하지 않고 엔진 진입점만 둔다.
20. **RPC 충돌 (ITEM-106, U4)**: RPC 가 `VERSION_CONFLICT` 를 받으면 **다시 계산해 보내지 않는다.** 서버 행(오류 `details`, 없으면 다시 읽기)으로 로컬을 바꾸고 안내 이벤트를 내며 항목은 `failed` 가 아니라 **끝난 것으로 지운다.** 단 서버 행이 이미 목표 상태(R1: `status` 가 요청한 값, R4: `deleted_at` 이 켜짐)이면 성공으로 치고 안내를 내지 않는다(내 쓰기가 이미 서버에 닿은 재전송). 영구 오류 분류(`permanentErrorCodes`)에서 `VERSION_CONFLICT` 만 충돌 처리가 먼저 가로챈다 — 배열 값은 바꾸지 않는다(스프린트 2 A17).
21. **삭제 중복 방지 (Q33 (1)의 로컬 쪽)**: `deleteTask` 는 트랜잭션 안에서 행을 다시 읽어, 이미 `deleted_at` 이 켜졌거나 같은 행에 보류 중인 `trash_tasks` 가 있으면 대기열에 다시 넣지 않는다(1T 임시 삭제 동작은 그대로, 6단계가 교체).
22. **안내 이벤트 전달**: 엔진이 안내를 `Stream` 으로 내보낸다(종류: 다른 기기에서 바뀜, 저장 못 함). 화면 연결은 단계 7.

### 단계 6 — 웹: 보내기 잠금(Q33), 메모리 DB 폴백(ITEM-110), 구독 범위(ITEM-111)

23. **보내기 권한 인터페이스** (`lib/data/sync/send_lock.dart`): 「이 엔진이 대기열을 서버로 보낼 권한을 가졌는가」를 알리는 작은 인터페이스(권한을 얻으면 콜백, 잃으면 콜백, 놓기). 기본 구현은 **늘 권한 있음**(안드로이드, 테스트). 엔진은 권한이 없을 때 대기열을 **보내지 않는다**(로컬 쓰기·화면·**당겨오기·구독은 그대로 한다**, 로컬 DB 는 탭이 공유). 권한을 얻는 즉시 `flush(force)`, 다른 탭이 넣은 항목도 보내도록 **대기열 변화(`watchQueue`)가 있을 때마다 권한이 있으면 `flush`**. 변화 알림이 탭 사이에 닿지 않는 경우에도 재시도 간격 안에 보내도록 권한이 있으면 주기적으로(`Scheduler`) 한 번 확인한다.
24. **웹 구현** (`lib/platform/send_lock/web/send_lock_web.dart`, `dart:js_interop` 만): 브라우저 Web Locks(`navigator.locks.request`, 배타) — **잠금 이름 `todo-send-queue:<사용자 ID>`**. 요청은 엔진 시작 때 한 번 걸어 두고, 얻으면 콜백이 끝나지 않는 약속을 쥐고 있다가 세션을 닫을 때(로그아웃·사용자 바뀜·`dispose`) 놓는다. 탭이 닫히면 브라우저가 잠금을 놓고 기다리던 다른 탭이 이어받는다. 같은 브라우저 컨텍스트의 탭이 아닌 다른 컨텍스트(1T E2E 처럼 컨텍스트를 나눠 연 브라우저)는 잠금 관리자도 따로라 서로 영향이 없다. **`navigator.locks` 가 없는 환경**은 권한 있음으로 동작한다(전과 같음, Q63). **메모리 DB 로 내려간 모드에서는 잠금을 걸지 않는다**(대기열이 탭마다 따로라서). 안드로이드·테스트 구현은 `lib/platform/send_lock/send_lock_stub.dart`(늘 권한 있음). 화면에 보이지 않는 접근성 이름 `동기화 보내기 담당 탭`(권한 있음) / `동기화 보내기 대기 탭`(없음)을 둔다(웹 지속 모드에서만, 안드로이드·메모리 모드에는 노드 자체가 없다).
25. **메모리 DB 폴백 (ITEM-110, B-flutter §4.3)**: `openAppDatabase` 가 `DriftWebOptions(onResult: …)` 로 선택된 구현을 알아낸다. 결과 타입(`WasmDatabaseResult`·`WasmStorageImplementation`)은 `package:drift/wasm.dart` 에서 와서 `lib/data/local` 이 가져오면 VM 테스트와 apk 컴파일이 깨지므로, **감지는 `lib/platform/local_db/web/` 에 두고 「메모리로 떨어졌는가」 불리언만 `lib/data/local` 에 넘긴다**(안드로이드·VM 은 항상 영속). 메모리(`inMemory`)면 `LocalStore.isPersistent == false`. 이때: (가) 화면에 **「오프라인 사용 불가」** 표시(접근성 이름 같음, 문구는 B-flutter §4.3 따옴표 그대로, 위치·모양은 Q61 임시). (나) **온라인 우선처럼**: 로컬 쓰기 직후 곧바로 보내고(재시도 타이머 대기 없이), 보내기가 실패하면 대기열에서 지우고 **로컬을 되돌린다**(넣은 행은 지우고, 바꾼 행은 서버 행으로 복원해 당겨온다) + 「저장 못 함」 안내 이벤트(Q62). (다) 보내기 잠금 없음. 평가자가 재현하는 방법: 웹 컨텍스트에 `addInitScript` 로 `indexedDB`·`navigator.storage.getDirectory`·`SharedWorker` 를 못 쓰게 한다(Chromium 시크릿 창은 IndexedDB 를 막지 않을 수 있다). **구현자는 이 방법으로 폴백이 실제로 `inMemory` 로 떨어지는지 먼저 확인하고** 결과를 `progress.md` 에 적는다.
26. **구독·당겨오는 때 (ITEM-111)**: 이미 있는 `setForeground`·`screenEntered`·`networkRecovered`·내 쓰기 뒤 당겨오기를 새 테이블에도 그대로 적용한다. 숨겨진 동안(웹 `visibilitychange` → hidden, Flutter 생명주기 `hidden`)에는 구독을 해제하고(채널 떠남), 다시 보이면 구독 + 당겨오기 + 대기열 전송(`flush(force)`)을 한다. 새로 만들 코드는 거의 없고 **새 테이블이 늘어난 상태에서 같은 동작이 유지됨을 단위 테스트와 E2E 로 확인**한다.
27. 커밋: 기능 `feat(3)`, 테스트 `test(3)` 로 나눈다.

### 단계 7 — 화면 연결과 3A 게이트

28. **받은편지함 화면(최소)**: (가) **임시 수정**: 행마다 접근성 이름 `{제목} 수정` 버튼 → 대화상자(칸 이름 `제목 수정`, 버튼 `저장`) → `engine.updateTask`(버전 조건 수정을 로컬 먼저 + 대기열)로 고친다. (나) 엔진 안내 이벤트를 받아 한 줄 안내(접근성 이름 `동기화 안내`)로 보인다: 「다른 기기에서 바뀜」(00 §8.3 따옴표 문구 그대로)·「저장 못 함」(Q61 임시). (다) 메모리 모드면 「오프라인 사용 불가」 표시. (라) 보내기 담당/대기 보이지 않는 접근성 노드(24번). 정식 화면은 4단계이고 이 UI 는 임시다.
29. **엔진 수정 진입점** `updateTask(id, 변경 필드 맵, {autosave})`: 한 트랜잭션으로 행을 바꾸고(version 은 올리지 않는다, 서버가 올림) 대기열에 `update_row`(`base` = 바꾸기 전 값, 기대 version = 로컬 version)를 넣고 바로 보낸다. 같은 값으로 고치면 아무것도 안 넣는다.
30. **3A 게이트**: `flutter analyze` 0, `flutter test` 전체, `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart`(+ 새 순수 Dart 테스트) 통과, `./init.sh --test` 로 띄워 1T 흐름·탭 두 개 시나리오를 한 번 직접 돌려 본다(통과 선언 아님). `bash harness/checks/run-all.sh` exit 0 확인.

### 단계 8 — 안드로이드 (ITEM-107, 108, 109) — 3B

31. **로컬 DB 공유 설정**: 안드로이드 SQLite 파일을 앱 본체와 백그라운드 작업이 함께 연다. 같은 파일을 두 연결이 열 때 잠김이 나지 않게 쓰기 대기 시간(busy timeout)과 WAL 모드를 `DriftNativeOptions.setup` 으로 켠다(값은 `policies.dart` (새로 정함)). 위험으로 기록(아래 「알려진 위험」).
32. **주기 당겨오기 (ITEM-109, B-flutter §1 workmanager)**: `lib/platform/background_sync/`(조건부 내보내기: `dart.library.io` 일 때만 `android/` 의 구현, 웹은 빈 구현 — 웹 빌드가 `workmanager` 를 가져오지 않는다). 안드로이드 세션이 시작되면 주기 작업을 **고유 이름 `sync-periodic-pull`** 로 등록(최소 간격 15분 이하로 못 줄임, 간격은 `policies.dart` 상수)하고 로그아웃·세션 닫힘에서 취소한다. 백그라운드 진입점은 별도 isolate 에서 Supabase 를 같은 환경 값(`--dart-define-from-file`)으로 초기화해 **저장된 세션을 복원**하고, 그 사용자의 로컬 DB 를 열어 엔진으로 **당겨오기 + 대기열 보내기를 한 번** 하고 끝낸다(구독·화면 없음). 세션이 없으면 아무것도 하지 않는다. 진입점은 가짜 원격·가짜 저장소로 단위 테스트할 수 있게 `main` 과 분리한 함수로 둔다. 안드로이드 설정(매니페스트·Gradle)이 필요하면 `app/android/` 에서만 바꾼다.
33. **앱을 껐다 켜도 대기열 (ITEM-108)**: 대기열·커서는 이미 파일 DB 에 있다. 앱 시작이 남은 대기열을 `flush(force)` 로 보내는지(1T 구현)를 새 항목 종류(`update_row`·`rpc`)에서도 확인한다.
34. **`app/integration_test/`**: ITEM-107~109 시나리오를 **단계별로** 돌릴 수 있는 테스트(단계는 `--dart-define=PHASE=<이름>` 으로 고른다. 네트워크는 스크립트가 `adb` 로 끊고 잇는다, sync-contract §1.2). 화면은 받은편지함 임시 UI 의 접근성 이름으로 조작한다. 평가자가 `harness/checks/sprint-3-android.sh` 로 묶는다(`SPRINT3_ANDROID=1` 일 때만, 스프린트 0 방식).
35. **네트워크 복구**: H3 기본안(플러그인 없음)이면 재시도 타이머·앞으로 옴·주기 작업·내 쓰기 뒤 당겨오기를 쓴다. 허락받으면 `lib/platform/connectivity/` 에 안드로이드 구현을 더한다.

### 단계 9 — 마무리와 기록

36. 자체 점검(통과 선언 아님): `flutter analyze`, `flutter test`, `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart` 와 drift 를 가져오지 않는 새 순수 Dart 테스트(`test/data/remote/error_mapping_test.dart`·`test/data/sync/conflict_merge_test.dart`·`conflict_autosave_test.dart`, 파일 머리에 `@TestOn('vm')` 없음), `TZ=America/New_York flutter test test/core`(통과 수가 `TZ` 없는 실행과 같음), `flutter build apk --debug --dart-define-from-file=.env.test`, `flutter build web --dart-define-from-file=.env.test`(웹이 `workmanager` 를 끌어오지 않음), `bash harness/checks/policy-literals.sh`, `bash harness/checks/run-all.sh`.
37. `docs/open-questions.md` 에 Q59~Q65 (이미 적음) 갱신. `harness/progress.md` 에 기록: 스프린트 id, 한 일, 남은 문제, 다음 세션이 알아야 할 것, 새 패키지 이름·버전, 메모리 폴백 재현 확인 결과, 임시 UI 목록(4단계가 바꿀 것).

## 만들지 않는 것

- **서버 변경**: `supabase/` 는 건드리지 않는다. 마이그레이션 추가·`db-push-test.sh`·`db-test-remote.sh` 를 쓰지 않는다.
- **규칙 변경**: `lib/core/rules/` 는 `policies.dart` 의 새 상수 말고 바꾸지 않는다. 규칙 결과(`RepeatCompleteResult` 등) ↔ RPC 인자 JSON·행 변환 어댑터는 6단계(F8) 몫이다. Q56(예전 회차 완료 사본 식별)도 그때 정한다.
- **정식 화면**: 반응형 틀, 라우팅(`go_router`), 메뉴, 상세, 빠른 추가, 자동 저장 컨트롤러 연결, 설정 화면, 로그아웃(Q17)은 4단계 이후. 이번 화면 변경은 받은편지함의 임시 수정·안내·오류 줄·표시뿐이다.
- **삭제 대기열·되돌리기(00 §8.5)**: 6단계. **1T 예외 그대로**: 삭제는 spec §5.11.7 과 다르게 즉시 R4 를 보낸다(6단계가 교체). 이번에는 그 즉시 삭제가 중복으로 두 번 들어가지 않게 하는 것(21번)만 더한다.
- **알림 재예약**(00 §8.1 표의 「알림 재예약」), 집중 서비스, 첨부 올리기·서명 주소·저장소: 5·8단계 및 확장.
- **공유·협업 동기화(00 §11.6)**: E8. `granted`/`revoked` 처리 없음.
- **웹의 다른 탭 기능**: 숨겨진 탭 안 알림, 탭 닫을 때 삭제 확정(6단계 U13).
- **새 패키지**: 위 판단 5 의 `workmanager`·`integration_test` 외에는 넣기 전에 사람에게 묻는다.
- service role 키를 클라이언트·`app/.env*` 에 넣는 것, 새 `.env.*` 파일, `docs/` 명세 파일 수정(`open-questions.md` 추가는 한다), `features.json` 의 `passes`·`steps`·`sprint` 수정.

## 알려진 위험 (평가자가 알아 둘 것)

- **숨겨진 탭이 잠금을 쥐면** 브라우저가 그 탭의 타이머를 늦춘다. 잠금 보유 탭이 한참 숨겨져 있으면 다른 탭이 쓴 대기열 전송이 늦을 수 있다. 이번에는 대기열 변화 알림으로 즉시 보내게 해서 줄이되, 탭 사이 변화 알림이 닿지 않으면 재시도 간격만큼 늦어질 수 있다(Q63). 검사 E2E 의 두 탭은 둘 다 보이는 상태다.
- **웹 drift 의 탭 사이 변화 알림**: 공유 작업자를 쓰면 한 탭의 쓰기가 다른 탭의 `watch` 에 닿는다(0단계 기록: 탭 두 개 동기화 유지). 닿지 않는 구현으로 떨어지면 폴링으로 메운다(23번).
- **안드로이드 백그라운드 isolate**: 별도 isolate 에서 Supabase 초기화와 SQLite 열기가 필요하고 앱 본체와 같은 파일을 동시에 연다(31번). `SQLITE_BUSY`·`database is locked` 가 logcat 에 나오지 않는지 평가자가 본다. 배터리 최적화·제조사 정책으로 주기 작업이 지연될 수 있어 검사는 `adb` 강제 실행으로 한다.
- **`navigator.locks` 지원**: 최신 Chromium 계열은 지원하고 보안 컨텍스트(`https` 또는 `localhost`)에서만 쓸 수 있다. 검사는 `http://localhost:8080` 이다.

## 커밋 계획

Conventional Commits(CLAUDE.md §5): `타입(3): 요약`(한국어), 제목에 바뀌기 쉬운 숫자 없음, 본문은 빈 줄 + 한 일 목록, 해당하면 마지막 줄 `관련: ITEM-…, Q…`. 끝에 시스템이 정한 공동 작성자 줄. `git push` 는 하지 않는다. 각 커밋은 `flutter analyze`(0)와 `flutter test` 를 통과한 상태. 한 커밋에 여러 타입을 섞지 않는다.

| 순서 | 단계 | 커밋 |
|---|---|---|
| 1 | 1 | `test(3): 앞 스프린트 테스트 이름에 § 번호를 달고 회차 펼치기 테스트를 두 시간대로 돌림` |
| 2 | 1 | `fix(3): 받은편지함 화면 오류 처리와 로컬 DB 닫기 대기 제한` — 관련: 1T 권장 수정 |
| 3 | 2 | `feat(3): 로컬 DB 나머지 테이블과 스키마 이어받기` + `test(3): …` — 관련: ITEM-100, Q59 |
| 4 | 3 | `feat(3): 원격 대응 전체와 오류 대응` + `test(3): …` — 관련: ITEM-101, 103, Q60, Q64 |
| 5 | 4 | `feat(3): 쓰기 대기열 종류 확장과 모든 테이블 당겨오기` + `test(3): …` — 관련: ITEM-100, 102, 111 |
| 6 | 5 | `feat(3): version 충돌 처리와 삭제 중복 방지` + `test(3): …` — 관련: ITEM-104~106, Q60 |
| 7 | 6 | `feat(3): 웹 보내기 잠금과 메모리 DB 폴백` + `test(3): …` — 관련: ITEM-110, 111, Q33, Q62, Q63 |
| 8 | 7 | `feat(3): 받은편지함 임시 수정과 안내 표시` + `test(3): …` — 관련: Q61 |
| 9 | 8 | `build(3): workmanager·integration_test 추가` → `feat(3): 안드로이드 주기 당겨오기` + `test(3): …` — 관련: ITEM-107~109, Q65 |
| 10 | 9 | `docs(3): progress 기록` |
| — | 수정 | 평가 실패 시 `fix(3): …` 로 나눠 커밋 |

`docs/open-questions.md` 의 Q59~Q65 는 계약과 별도로 `docs(spec): …` 커밋이다(이 계약 커밋에 섞지 않는다).

## 검증 기준 (평가자가 실제로 확인할 항목)
> 확인 방식: **자동** = 평가자가 검증 스크립트(`harness/checks/sprint-3.sh`·`sprint-3.mjs`·`sprint-3-android.sh`)나 테스트로 판정 / **직접** = 눈으로 읽어 봐야 하는 것. **단위** = `flutter test`(VM)와 `flutter test --platform chrome test/core` 와 Chrome 대상 지정 파일(아래 A2). 서버 SQL 기준은 없다(서버 불변). 웹 E2E 는 `./init.sh --test` 로 띄운 `http://localhost:8080` 에서 Playwright 로 돈다. 대기 제한은 `harness/sync-contract.md` §2 (`SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 5000, `STEP_LIMIT` 20000, 로컬 먼저 3000). 안드로이드 기준(A38~A40)은 에뮬레이터가 없으면 **확인 불가 = 통과 아님**.

| # | 기준 (확인 가능한 문장) | 근거 § | 확인 방식 | 유형 | 비고 |
|---|----------------------|-------|----------|------|-----|
| **범위·정적 검사** | | | | | |
| A1 | `git diff 3fb5fed..HEAD --name-only` 에 `supabase/`, `app/lib/core/rules/`(`policies/policies.dart` 제외), `app/lib/dev/`, `app/web/`(단 `sqlite3.wasm`·`drift_worker.js` 는 `pubspec.lock` 의 drift·sqlite3 버전이 바뀐 경우에만 허용), `docs/` 의 명세 파일(`open-questions.md` 제외), `harness/checks/`, `harness/features.json`, `shared-testdata/`, `shared-data/` 가 없다. 있는 것은 `app/lib/{app,data,platform,features/task_list}`, `app/lib/core/rules/policies/policies.dart`, `app/lib/core/errors/`(필요할 때만), `app/test/`, `app/integration_test/`, `app/android/`, `app/pubspec.*`, `docs/open-questions.md`, `harness/progress.md`, `harness/contracts/` 안의 것뿐이다 | 계약(범위), CLAUDE.md §10.2 | 자동 | 정상 | 평가자 스크립트(`harness/checks/`)는 평가 중 평가자가 바꿀 수 있어 제외 |
| A2 | `flutter analyze` 이슈 0, `flutter test`(VM) 전부 통과·건너뜀 0, `flutter test --platform chrome test/core` 와 `test/data/sync/pull_cursor_test.dart`·drift 를 가져오지 않는 새 순수 Dart 테스트(`error_mapping_test`·`conflict_merge_test`·`conflict_autosave_test`) 전부 통과(drift 메모리 DB 를 쓰는 동기화·원격 테스트는 1T 와 같이 `@TestOn('vm')`), `TZ=America/New_York flutter test test/core` 통과 수가 `TZ` 없는 실행과 같다, `flutter build apk --debug --dart-define-from-file=.env.test` 성공, `flutter build web --dart-define-from-file=.env.test` 성공 | CLAUDE.md §4·§5 | 자동 | 정상 | 웹 빌드는 `workmanager` 가 웹 번들에 안 들어가는지 확인용 |
| A3 | **서버 불변**: `git diff 3fb5fed..HEAD -- supabase` 가 비어 있다. 이미 반영한 마이그레이션 파일은 그대로다 | 계약(서버), CLAUDE.md §7.1 | 자동 | 정상 | 서버 변경이 필요했다면 `progress.md` 에 사유와 사람 확인 기록(A3 은 그때 달라짐) |
| A4 | `app/pubspec.yaml` 에서 `3fb5fed` 대비 늘어난 패키지는 `dependencies` 의 `workmanager` 와 `dev_dependencies` 의 `integration_test`(sdk: flutter) 뿐이다(H3 허락이 있으면 `connectivity_plus` 가 `lib/platform/connectivity/` 에서만 쓰임). `web`·`uuid`·`go_router` 등 금지 패키지 0. `.env*` 에 service role 키 모양 0, 새 `.env.*` 파일 0 | 계약 판단 5, CLAUDE.md §7·§8 | 자동 | 실패 | `sprint-1T.sh` A31 허용 목록 갱신은 평가자 몫 |
| A5 | **플랫폼 분리**: `dart:js_interop`·`dart:html`·`dart:io`·`kIsWeb`·`defaultTargetPlatform` 이 `app/lib/platform/` 와 `app/lib/dev/` 밖에 0건이다(`lib/data`·`lib/app`·`lib/features` 포함). `workmanager` import 는 `lib/platform/background_sync/` 안뿐이다. `lib/core/rules/` 순수성 테스트(`rules_purity_test`)가 그대로 통과한다 | CLAUDE.md §3, B-flutter §2 | 자동 | 정상 | `sprint-1T.sh` A31 의 outside_plat 와 같은 기준 |
| A6 | **동기화 코드 시계 주입**: `lib/data/sync/` 에 `DateTime.now(`·`Timer(`·`Future.delayed(`·`sleep(` 직접 호출 0, 엔진 생성자가 `Remote`·`LocalStore`·`Clock`·`Scheduler` 를 받는다. `test/data/sync`·`test/support` 에 `Future.delayed(`·`sleep(`·`pumpAndSettle(const Duration` 0 | CLAUDE.md §3, sync-contract §1.3 | 자동 | 정상 | `sprint-1T.sh` A24 |
| A7 | **정책 값**: `lib/data`·`lib/features`·`lib/platform`·`lib/app` 에 300·500·3000·5000 리터럴 0(주석 제외). 새 시간·크기 값(`localStoreCloseWaitMs`, 충돌 반복 상한, 주기 작업 간격, SQLite 대기 시간, 잠금 점검 간격 등)은 `policies.dart` 에 (새로 정함)·질문 번호 주석과 함께 있고 코드가 그 이름으로 읽는다 | CLAUDE.md §2 | 자동 + 직접 | 정상 | `policy-literals.sh` 후보를 평가자가 하나씩 판단 |
| **앞 스프린트 정리 (사용자 결정 2·3)** | | | | | |
| A8 | **테스트 이름 §**: `flutter test -r json` 전체 실행(VM)에서 이름에 `§` 가 없는 테스트가 **0개**다. 단계 1 의 `test(3)` 이름 커밋에서 바뀐 줄은 표 10개의 이름 문자열 줄뿐이고(기대값·본문 줄 diff 0), 기존 테스트 본문은 스프린트 끝까지 그대로다(같은 파일에 새 테스트를 추가하는 것은 허용) | CLAUDE.md §4, 스프린트 2 평가 권장 수정 | 자동 | 정상 | 표의 4개가 평가자 지적, 6개는 같은 종류 |
| A9 | **시간대 꼬리표**: `occurrences_test.dart` 의 `§5.9.4 반복 돌리기 제한`·`§5.13.1 Q12 회차 펼치기` 두 그룹이 `[Asia/Seoul]`·`[America/New_York]` 로 각각 한 번씩 돈다(출력 집계: 두 꼬리표의 통과 수가 같고 각각 이전 단일 실행의 테스트 수와 같다). 기대값 줄 diff 0. 같은 파일의 다른 그룹과 `test/core` 의 다른 파일은 바뀌지 않았다. VM·Chrome·`TZ=America/New_York` 모두 통과 | 스프린트 2 평가 권장 수정, CLAUDE.md §4 | 자동 | 정상 | Chrome 에서 3000번 상한 테스트 통과 |
| A10 | **화면 오류 처리**: 로컬 저장소 가짜가 `createTask`·`deleteTask`·`updateTask` 에서 던지거나 `watchInbox`·`watchTasks`·`watchSyncError` 스트림이 오류를 내도 위젯 테스트에서 `tester.takeException()` 이 null 이고 접근성 이름 `저장 오류` 줄이 보인다(화면은 계속 동작). 웹 E2E 에서도 페이지 예외 0 | 1T 권장 수정 1, criteria.md §1 | 자동 | 실패 | 임시 문구는 Q61 |
| A11 | **`close()` 대기 제한**: 열기가 끝나지 않는 가짜에서 `DriftLocalStore.close()` 가 가짜 시계를 `localStoreCloseWaitMs` 만큼 앞으로 돌리면 끝난다. 정상 열기 후 닫기·열기 실패 후 닫기는 전과 같고 `local_store_close_test.dart` 4개가 그대로 통과한다 | 1T 권장 수정 2 | 단위 | 예외 | 상한 값은 `policies.dart` |
| **로컬 DB·당겨오기 (ITEM-100, 111 일부)** | | | | | |
| A12 | 로컬 DB 에 00 §2.2 의 11개 테이블이 있고(`profiles` 제외, Q59), 각 테이블의 열 이름·널 허용이 서버 마이그레이션 `…0001_tables.sql` 과 같다(`PRAGMA table_info` 대조, 테스트가 열 목록을 00 §2.2 에서 옮겨 적는다). `plan_limits` 의 키가 `plan`(`id` 없음)이다 | 00 §2.1~§2.2, Q22 | 단위 | 정상 | 공통 6열 + 테이블별 열 |
| A13 | **당겨오기 14개**: 가짜 원격에 각 테이블 행을 넣고 당겨오면 로컬에 같은 행이 생긴다. 테이블마다 커서가 따로 저장되고(14개 키) 서로 영향이 없다. 한 테이블의 읽기가 실패하면 어느 테이블도 로컬·커서가 바뀌지 않는다(기존 규칙). 쪽 크기 경계에서 `plan_limits` 도 키 `plan` 으로 이어 읽는다 | 00 §8.2-1~2, Q31 | 단위 | 정상 | 기존 pull_* 테스트 그대로 통과 |
| A14 | **묘비**: `deletions` 의 `table_name` 이 위 11개 중 어느 것이어도 `row_id` 로 로컬 행이 사라진다(테이블별 케이스). 로컬에 없는 행·모르는 테이블 이름은 넘긴다 | 00 §8.2-3, §2.2 | 단위 | 정상 | U7 확장 |
| A15 | **스키마 이어받기**: 버전 1 로컬 DB(`lists`·`tasks` 행, 대기열 항목, 커서가 든 파일)를 새 코드로 열면 그 행·항목·커서가 그대로 있고 새 테이블이 생겼다 | B-flutter §4.3 | 단위 | 예외 | 테스트가 버전 1 파일을 원시 SQL 로 만들어 연다 |
| A16 | **같은 행 두 번 받기·겹침**: 새 테이블에서도 `version` 큰 쪽만 남고(U5), 커밋 순서와 `changed_at` 순서가 달라도 겹침 시간 안의 행을 놓치지 않는다(U6). 보류 중인 내 수정이 있는 행은 서버 행이 와도 내가 바꾼 필드가 로컬에 남는다(덧입히기, Q60) | 00 §8.2-2, sync-contract U5·U6 | 단위 | 정상 | 1T 의 U5~U7 테스트 그대로 통과 + 새 테이블 케이스 |
| **원격 대응·오류 (ITEM-101, 103)** | | | | | |
| A17 | **00 §7 표 줄 대응**: 00 §7 표에서 서버를 부르는 모든 줄(읽기·쓰기·R1~R15·E1·인증, 「클라이언트」 줄 제외)에 대응하는 `Remote`/인증 호출이 있고, 가짜 HTTP 를 통해 요청 모양(메서드·경로·헤더·본문 키)이 단정된다. 표의 줄 목록을 테스트가 코드 안에 그대로 옮겨 적고 돈 줄 수를 단정한다 | 00 §7, B-flutter §2 data/remote | 단위 | 정상 | 평가자가 00 §7 표와 줄 단위로 대조 |
| A18 | **요청 모양**: 일반 넣기는 `on_conflict=id` + `Prefer: resolution=ignore-duplicates`, 본문에 `user_id` 없음. 버전 조건 수정은 `PATCH …?id=eq.<id>&version=eq.<기대>` + `Prefer: return=representation` 이고 본문에 `version`·`changed_at` 이 없다(서버 트리거가 올림). 읽기는 `changed_at` 조건과 키 열 이어 읽기를 쓴다. 0행 수정 뒤 재조회가 행을 보이면 충돌(서버 행 포함), 안 보이면 `NOT_FOUND` | 00 §5.3, §7, §2.1 | 단위 | 정상 | Q60 |
| A19 | **RPC 인자 이름 일치**: `Remote` 의 R1~R15 호출이 쓰는 함수 이름·인자 이름이 `supabase/migrations/*.sql` 의 `create or replace function public.<이름>(…)` 선언과 같다(평가자 스크립트가 마이그레이션에서 인자를 읽어 코드와 대조). R12 는 `rename_tag`·`delete_tag` 둘 | 00 §5.2, §7 | 자동 | 정상 | 인자가 추가·누락·오타면 실패 |
| A20 | **E1**: 인터페이스에 탈퇴 호출이 있고 호출 모양이 테스트에 있다. 서버 함수가 없으므로 실제 호출은 하지 않는다. 함수 이름이 임시임이 Q64 에 있다 | 00 §7 `DELETE /me`, ITEM-037(스프린트 9) | 단위 + 직접 | 예외 | |
| A21 | **오류 대응 표**: 가짜 서버 오류로 (가) 15개 코드 문자열(spec §7.1 12개 + `EMAIL_TAKEN` + `INVALID_CREDENTIALS` + `CANNOT_DELETE_INBOX`)이 각각 `ErrorCode` 로, (나) `LIMIT_EXCEEDED` 의 `details` 에서 `limit`·`attempted`, (다) 남의 할 일 수정 → `NOT_FOUND`, (라) 인증 SDK 오류: `invalid_credentials`→`INVALID_CREDENTIALS`, `user_already_exists`·`email_exists`→`EMAIL_TAKEN`, 429·`over_request_rate_limit`→`RATE_LIMITED`, (마) 네트워크 끊김은 코드 없음·재시도 대상이다. 모르는 문자열은 코드 없음 | 00 §7 오류 대응, 00 §6, spec §7.1 | 단위 | 정상 | `permanentErrorCodes` 값 불변 |
| **쓰기 대기열 (ITEM-102)** | | | | | |
| A22 | **RPC 도 로컬 먼저**: 오프라인(가짜 원격이 네트워크 오류)에서 RPC 로컬 효과(완료 사본 행 넣기 + 원본 바꾸기)를 쓰면 원격 호출 전에 로컬 DB 에 그 행이 있고 대기열에 RPC 항목 1건(이름·인자·행 ID·기대 version)이 있다. 연결이 되면 대기열이 **순서대로**(앞 항목이 막히면 뒤도 안 나감) 보낸다 | 00 §5.1, B-flutter §4.3 | 단위 | 정상 | 가짜 시계로 재시도 |
| A23 | **멱등 재전송**: 가짜 원격이 첫 호출을 처리하고 응답은 유실(네트워크 오류)시킨 뒤 같은 항목을 다시 보내도, 가짜 서버의 완료 사본은 1행이고(완료 사본 ID 로 멱등) 클라이언트 대기열은 비며 `failed` 가 없다. 일반 수정·`trash_tasks` 처럼 사본 ID 가 없는 RPC 는 재전송이 `VERSION_CONFLICT` 로 와도 서버 행이 이미 목표 상태면 성공으로 끝난다(단계 5) | 00 §5.1, §8.1 | 단위 | 예외 | |
| A24 | **같은 행 연속 수정**: 같은 행을 보류 중에 두 번 고치면 앞 항목 성공 후 뒤 항목이 서버 version 으로 올려져 둘 다 반영되고 충돌·`failed` 가 없다 | 00 §8.1 | 단위 | 정상 | |
| A25 | **영구 오류 분류 유지**: 400·403·404·422(+ 코드 문자열)는 항목을 `failed` 로 표시하고 같은 행의 뒤 항목도 `failed`, 다른 행은 계속 보낸다. 일시 오류(네트워크·5xx·429·401 반복)는 남기고 멈춘다. 이 동작은 새 항목 종류에서도 같다. 단 `VERSION_CONFLICT` 는 `failed` 가 아니라 단계 5 의 충돌 처리로 간다 | Q28 | 단위 | 실패 | 1T `write_queue_errors_test` 그대로 통과 |
| **충돌 처리 (ITEM-104, 105, 106)** | | | | | |
| A26 | **U3 다른 필드**: 기기 1 은 `title` '가'→'나', 기기 2(서버) 는 `priority` 0→3 으로 먼저 바꿨다. 기기 1 의 수정이 충돌하면 결과가 `title='나'`, `priority=3`, 서버 version 에서 새 수정이 나가 서버·로컬이 같다. 안내 이벤트 없음 | 00 §8.3, sync-contract U3 | 단위 | 정상 | 가짜 원격·가짜 시계 |
| A27 | **U1 같은 필드**: 둘 다 `priority` 를 고쳤다(내 0→1, 서버 0→3). 충돌 뒤 로컬·서버 모두 `priority=3`(서버 값)이고 「다른 기기에서 바뀜」 안내 이벤트가 정확히 1번 난다. 서버 값이 내 값과 같으면(내 0→3, 서버 0→3) 안내 없이 끝난다 | 00 §8.3, sync-contract U1 | 단위 | 정상 | Q60 임시: 「서버 값이 내 값과 같으면 안내 없음」 갈래는 통과 근거로 세지 않음(00 §8.3 문장 그대로의 갈래 = 서로 다른 값 충돌만 근거) |
| A28 | **U2 자동 저장**: 다른 기기가 `title` 을 'B'로 바꾼 사이 내가 `autosave` 로 'C'를 쳤다. 충돌 뒤 로컬·서버 모두 'C', 안내 없음. 같은 수정이 `autosave` 가 아니면 서버 값 'B' + 안내(U1). `content` 도 같다 | 00 §8.3 「자동 저장 중인 제목·본문은 예외」, sync-contract U2 | 단위 | 정상 | |
| A29 | **U4 RPC 충돌**: 다른 기기가 이미 완료한 반복 할 일을 내가 R1 로 완료(기대 version 이 낡음)하면 `VERSION_CONFLICT`(서버 행 포함)이 온다. 클라이언트는 **다시 보내지 않고**(가짜 원격의 호출 횟수 1) 로컬을 서버 행으로 바꾸고 안내 이벤트 1번, 대기열 항목은 지워지며 `failed` 없음. 서버 행이 이미 내가 요청한 목표 상태(재전송 상황)이면 안내 없이 끝난다 | 00 §8.3, sync-contract U4 | 단위 | 정상 | 「이미 목표 상태면 성공·안내 없음」 갈래는 Q60 임시 처리라 통과 근거로 세지 않음(근거는 낡은 version → 다시 보내지 않고 서버 행 + 안내 1회) |
| A30 | **삭제 중복 방지·충돌 반복 상한**: 같은 행에 `deleteTask` 를 두 번 불러도(같은 DB 를 공유하는 두 엔진이 번갈아 불러도) 대기열의 `trash_tasks` 는 1건이고 이미 `deleted_at` 이 켜진 행에는 넣지 않는다. 충돌이 상한 횟수를 넘게 반복되면 `failed` `VERSION_CONFLICT` 로 끝나고 무한 반복하지 않는다 | Q33 (1), 00 §8.3 | 단위 | 예외 | |
| **웹: 탭 두 개 보내기 잠금 (Q33)** | | | | | |
| A31 | **같은 브라우저 컨텍스트의 탭 두 개 E2E** (`harness/checks/sprint-3.mjs`; **1T 평가자 E2E 와 다른 점: 1T·S1~S5 는 컨텍스트를 나눠 열어 잠금 관리자도 따로라 이번 기능과 무관했지만, 이번은 컨텍스트 하나에 탭 둘이다**). 같은 계정 로그인 상태의 탭 P·Q: (가) `navigator.locks.query()` 에 이름 `todo-send-queue:<사용자 ID>` 의 보유 1·대기 1, 한 탭만 접근성 이름 `동기화 보내기 담당 탭`이고 다른 탭은 `동기화 보내기 대기 탭`. (나) 대기 탭에서 할 일을 추가하면 서버에 `SYNC_SIGNAL_LIMIT_MS` 안에 나타나고, **대기 탭의 `page.on('request')` 에 `/rest/v1` 쓰기(POST·PATCH·`rpc`) 요청 0건, 담당 탭이 그 항목을 정확히 1번 보낸다.** 두 탭 화면에 모두 나타난다. (다) 같은 항목을 **두 탭에서 거의 동시에 삭제** 눌러도 어느 탭에도 `동기화 오류` 줄이 없고 서버 행은 `deleted_at` 이 켜졌으며 컨텍스트 전체에서 그 ID 의 `trash_tasks` 요청이 정확히 1번이다. (라) **담당 탭의 REST 를 `page.route` 로 막은** 채 다른 탭에서 추가하면, 기다리는 동안 서버에 없다(무효 검사). 담당 탭을 **닫으면** `SYNC_PULL_LIMIT_MS` 안에 남은 탭이 이어받아 서버에 올리고 `동기화 오류` 가 없다. (마) 위 전 구간 페이지 예외 0 | 00 §8.1, B-flutter §4.3, Q33 결정 | 자동 | 정상 | 담당 탭 판별은 `navigator.locks.query()` 의 보유 정보와 접근성 노드 둘 다. 숨겨진 탭 한계(알려진 위험)는 이 검사 범위 밖 |
| A32 | **보내기 권한 단위 테스트**: 같은 `LocalStore` 를 공유하는 두 엔진(= 탭 둘)과 가짜 잠금 중재자: 권한 없는 엔진은 로컬 쓰기와 당겨오기는 하지만 가짜 원격의 쓰기 호출이 0번이다. 권한 있는 엔진이 상대가 넣은 대기열 항목도 보낸다. 권한 엔진을 닫으면(권한 놓기) 다른 엔진이 얻어 남은 항목을 보낸다. 안드로이드·기본 구현은 늘 권한 있음. 잠금 이름 형식이 `todo-send-queue:<사용자 ID>` 이고 사용자가 다르면 이름이 다르다. 세션을 닫으면 잠금을 놓는다 | Q33, Q63 | 단위 | 정상 | 웹 구현 자체는 A31 이 판정 |
| **웹: 메모리 DB 폴백 (ITEM-110)** | | | | | |
| A33 | **단위**: 저장소가 비영속(`isPersistent` false)이면 (가) 표시 노드 `오프라인 사용 불가` 가 있고 영속이면 없다. (나) 쓰기 직후 곧바로 보낸다(재시도 대기 없음, 가짜 원격 호출이 가짜 시계를 돌리지 않고 일어남). (다) 보내기가 실패하면 항목이 대기열에서 사라지고 넣은 행은 로컬에서 지워지며 바꾼 행은 서버 행으로 복원되고 「저장 못 함」 안내 이벤트가 난다. (라) 잠금을 걸지 않는다 | B-flutter §4.3, Q62 | 단위 | 정상 | 임시 문구·모양은 Q61 |
| A34 | **E2E**: `addInitScript` 로 `indexedDB`·`navigator.storage.getDirectory`·`SharedWorker` 를 못 쓰게 한 컨텍스트로 앱을 열면 로그인 뒤 `오프라인 사용 불가` 표시가 보이고, 할 일을 추가하면 서버에 `SYNC_SIGNAL_LIMIT_MS` 안에 저장된다(REST 확인). 새로고침하면 로컬 데이터는 없지만 서버 데이터가 다시 나타난다. 막지 않은 일반 컨텍스트에서는 표시가 없다. 페이지 예외 0 | B-flutter §4.3 | 자동 | 정상 | 재현 방법이 폴백을 실제로 일으키는지는 구현자가 `progress.md` 에 확인해 둠 |
| **웹: 당겨오는 때·구독 (ITEM-111)** | | | | | |
| A35 | **단위**: 가짜 원격·가짜 시계로 (가) 시작: 구독 + 당겨오기 + 대기열 전송, (나) 숨김: 구독 해제(이후 신호 무시), (다) 다시 보임: 구독 + 당겨오기 + 전송, (라) 화면 진입 당겨오기, (마) 내 쓰기 성공 뒤 당겨오기, (바) 네트워크 복구 때 전송 + 당겨오기, (사) 구독이 (재)연결되면 당겨오기. 구독하는 테이블 집합 = 당겨오는 14개 중 서버 publication 에 있는 13개(`plan_limits` 제외, `deletions` 포함)이고 신호를 모으는 창은 `signalCollectMs` | 00 §8.1, Q31 | 단위 | 정상 | 정확한 집합은 코드의 상수와 마이그레이션 publication 목록 대조 |
| A36 | **E2E**: 탭이 숨겨진 동안(`document.visibilityState` 를 hidden 으로 바꾸고 `visibilitychange` 를 보냄) 실시간 채널이 떠난 것이 WebSocket 프레임(`phx_leave`)으로 보이고, 숨김 동안 다른 컨텍스트에서 추가한 할 일은 이 탭 화면에 나타나지 않는다. 다시 보이게 하면 `SYNC_PULL_LIMIT_MS` 안에 나타난다. 로그인 직후 한 번은 구독(`phx_join`)이 보인다 | 00 §8.1 | 자동 | 정상 | 평가자가 프레임 수집 방식을 정함 |
| **안드로이드 (ITEM-107~109, sync-contract A1~A3)** — 에뮬레이터 없으면 확인 불가 | | | | | |
| A37 | **백그라운드 진입점 단위**: 분리된 진입점 함수가 가짜 원격·가짜 저장소로 (가) 세션이 있으면 당겨오기 + 대기열 보내기를 한 번 하고 끝낸다(구독 안 함), (나) 세션이 없으면 아무것도 하지 않는다, (다) 오류가 나도 예외로 번지지 않고 다음 주기에 다시 시도하도록 끝난다. 등록 이름이 `sync-periodic-pull` 이고 웹 빌드는 이 코드를 포함하지 않는다(A2 웹 빌드) | 00 §8.1, B-flutter §1 | 단위 | 정상 | |
| A38 | **A1·ITEM-107** (`sprint-3-android.sh`): 에뮬레이터에서 `adb` 로 네트워크를 끊고 할 일 제목을 고친다(임시 수정 UI) → 화면에 바로 보이고(`STEP_LIMIT` 안, 로컬 먼저 3000ms 안) 사용자 토큰 REST 로 본 서버 값은 그대로다. **끊긴 동안** 웹에서 다른 할 일을 고친다. 네트워크를 잇는다 → `SYNC_PULL_LIMIT_MS` 안에 서버에 내 수정이 올라가고 기기 화면에 웹 수정이 보인다 | 00 §8.1, B-flutter §4.3, sync-contract A1·A2 | 자동 | 정상 | H3 기본안(재시도 타이머)으로 5000ms 안에 닿는지 잰다 |
| A39 | **A3·ITEM-108**: 네트워크를 끊고 고친 뒤 앱을 **완전히 종료**(`am force-stop`)하고 다시 연다. 화면에 고친 값이 있고(로컬 DB) 대기열이 남아 있다. 네트워크를 잇는다 → 고친 값이 서버에 올라간다(`SYNC_PULL_LIMIT_MS` 안) | 00 §8.1, sync-contract A3 | 자동 | 정상 | |
| A40 | **ITEM-109**: 앱을 뒤로 보낸다(홈 키). 웹에서 할 일을 추가한다. `adb` 로 주기 작업(`sync-periodic-pull`)을 강제 실행한 뒤 앱을 열면, 실시간 신호 없이 그 할 일이 로컬 DB 에 있다(화면에 보임). 주기 작업 실행 로그에 `SQLITE_BUSY`·`database is locked`·페이지 예외 급 오류가 없다 | 00 §8.1 당겨오는 때 주기 작업 | 자동 | 정상 | 강제 실행 방법(`cmd jobscheduler run`)은 평가자 |
| A41 | `app/integration_test/` 가 있고 ITEM-107~109 를 단계별(`PHASE`)로 돌릴 수 있다. 접근성 이름만으로 조작한다 | sync-contract §1.2 | 자동 + 직접 | 정상 | 평가자 스크립트가 감싸 돌림 |
| **기록·회귀** | | | | | |
| A42 | **회귀**: `harness/checks/run-all.sh` exit 0. 브라우저를 띄우는 모든 검사(스프린트 0·1T·sync-acceptance·sprint-3.mjs)에서 **페이지 예외 0건**. S1~S5 와 U5~U7 이 그대로 통과한다(컨텍스트를 나눈 기존 E2E 는 잠금과 무관하게 같은 시간 안에 통과). 대기 제한(5000·5000·20000·3000)을 지킨다 | criteria.md §1, sync-contract §1·§2 | 자동 | 정상 | 아래 「회귀 확인」의 의도된 변경은 평가자 스크립트 갱신 몫 |
| A43 | **명세 추적**: 이번 스프린트 §(00 §2.2·§5.1~5.2·§7·§8.1~§8.3, B-flutter §4.3)의 예시·표·경계값이 「명세 추적」 표의 테스트에 있고, 새 테스트 이름에 모두 `§`(또는 `00 §`·`B §`)가 있다 | CLAUDE.md §4 | 자동 + 직접 | 정상 | 평가자가 줄 단위 대조 |
| A44 | **기록**: 커밋 제목이 Conventional Commits 형식(`타입(3): 요약`, 숫자 없음, 한국어), `progress.md` 에 스프린트 3 기록(새 패키지 이름·버전, 메모리 폴백 재현 확인, 임시 UI 목록, 못 한 것), `open-questions.md` 에 Q59~Q65, 「고치기 전 실패를 확인했다」고 적은 곳은 그 로그가 `artifacts/sprint-3-<주제>-<번호>.log`(덮어써지지 않는 이름)로 있다 | CLAUDE.md §5·§9 | 자동 + 직접 | 정상 | |
| D1 | **직접 — 충돌 병합 읽기**: `conflict.dart` 를 읽고 00 §8.3 문장(「내가 바꾼 필드가 서버에서 바뀌지 않았으면 내 값 다시 적용 / 같은 필드면 서버 값 + 안내 / 자동 저장 예외 / RPC 는 다시 보내지 않고 안내만」)과 갈래마다 대조한다. 같은 분기를 복사한 곳이 없다. Q60 임시 처리에 질문 번호 주석이 있다 | 00 §8.3 | 직접 | 정상 | |
| D2 | **직접 — 임시 화면**: 받은편지함의 임시 수정·안내·오류 줄·`오프라인 사용 불가` 표시가 폭 390·800·1280 에서 깨지지 않는다(오버플로·잘림 없음). 문구가 Q61 에 임시로 적혀 있다 | criteria.md §2, Q61 | 직접 | 디자인 | 정식 디자인은 4단계 |

## 명세 추적
> 이번 스프린트 § 의 예시·표·경계값과 그것을 덮을 단위 테스트. 값은 명세에서 그대로 가져온다. 테스트 파일 이름은 예정이고 구현 중 바뀌면 `progress.md` 에 적는다.

| § | 예시·표·경계값 | 테스트 파일(예정) | 정책 값이면 `policies.dart` 상수 |
|---|---|---|---|
| 00 §2.2 | 11개 테이블의 열 이름·널 허용(공통 6열 + 테이블별), `plan_limits` 키 `plan`, `profiles` 없음 | `test/data/local/local_tables_test.dart` | — |
| 00 §8.2-1 | 테이블별 커서 14개, 서로 독립 | `test/data/sync/pull_tables_test.dart` | `pullOverlapMs`(기존) |
| 00 §8.2-2 | 겹침 5초, 같은 행 두 번 → `version` 큰 쪽(새 테이블 포함), 쪽 크기 경계 | `pull_overlap_test.dart`·`pull_version_test.dart`(기존) + `pull_tables_test.dart` | `pullPageSize`(기존) |
| 00 §8.2-3 | 묘비: 11개 테이블 각각 | `pull_deletions_test.dart`(확장) | — |
| 00 §7 표 | 서버를 부르는 줄마다 요청 모양, 줄 수 단정 | `test/data/remote/remote_table_test.dart` | — |
| 00 §5.2 R1~R15 | 함수·인자 이름(마이그레이션 대조는 `sprint-3.sh`) | `test/data/remote/remote_rpc_test.dart` | — |
| 00 §5.3 | 일반 수정 `version` 조건 PATCH, 0행 → 재조회로 충돌/없음 | `test/data/remote/remote_update_test.dart` | — |
| 00 §7 오류 대응·00 §6·spec §7.1 | 12+3 코드, `limit`/`attempted`, NOT_FOUND, 인증 3종 | `test/data/remote/error_mapping_test.dart` | — |
| 00 §5.1 | 로컬 먼저, 순서, 멱등 재전송, 대기열 영속(재시작) | `test/data/sync/rpc_queue_test.dart` | — |
| 00 §8.1 쓰기 | 연속 수정 순서, 영구/일시 오류 분류 유지(새 종류) | `write_queue_update_test.dart`·`write_queue_errors_test.dart`(기존) | `syncRetryIntervalMs`(기존) |
| 00 §8.3 U3 | 제목 '가'→'나' vs 서버 우선순위 0→3 → 제목 '나'·우선순위 3, 안내 없음 | `test/data/sync/conflict_merge_test.dart` | 충돌 반복 상한 |
| 00 §8.3 U1 | 내 우선순위 0→1 vs 서버 0→3 → 3 + 안내 1회. 내 0→3 vs 서버 0→3 → 안내 없음 (Q60) | `conflict_merge_test.dart` | — |
| 00 §8.3 U2 | `autosave` 제목 'C' vs 서버 'B' → 'C' 안내 없음. `autosave` 아니면 'B' + 안내 | `conflict_autosave_test.dart` | — |
| 00 §8.3 U4 | R1 기대 version 낡음 → 다시 보내지 않음(원격 호출 1회), 로컬은 서버 행, 안내 1회, 항목 삭제. 이미 목표 상태면 안내 없음 | `conflict_rpc_test.dart` | — |
| Q33 | 삭제 중복 방지, 두 엔진 공유 DB, 권한 있는 쪽만 보냄, 권한 이어받기, 잠금 이름 | `send_lock_test.dart`·`trash_dedupe_test.dart` | — |
| B-flutter §4.3 | 메모리 DB 모드: 표시·바로 보내기·실패 되돌리기·잠금 없음 | `memory_mode_test.dart` | 재시도/되돌림 관련 상수 |
| 00 §8.1 당겨오는 때·실시간 구독 | 시작·숨김·보임·화면 진입·내 쓰기 뒤·복구·재연결, 구독 테이블 집합 | `sync_lifecycle_test.dart`(기존 확장)·`subscription_tables_test.dart` | `signalCollectMs`(기존) |
| 00 §8.1 주기 작업·B §1 | 백그라운드 진입점: 세션 있음/없음/오류 | `test/platform/background_sync_test.dart` | 주기 작업 간격 |
| 1T 권장 수정 1·2 | 화면 오류 줄, `close()` 대기 상한 | `inbox_screen_test.dart`·`local_store_close_test.dart` | `localStoreCloseWaitMs` |
| 스프린트 2 평가 권장 수정 | 테스트 이름 §(10개), 회차 펼치기·3000번 두 시간대 | 위 표의 파일들, `occurrences_test.dart` | — |
| sync-contract U1~U4, A1~A3 | 위 행들 + `sprint-3.sh`·`sprint-3.mjs`·`sprint-3-android.sh` | — | — |

## 동기화 영향
- 이번 스프린트에서 쓰는 테이블/열 (00 §2 와 같은가): **같다.** 서버는 그대로이고 로컬 DB 만 00 §2.2 의 나머지 11개 테이블로 넓힌다(열은 서버 마이그레이션과 1:1 대조, A12). `profiles` 는 로컬에 두지 않는다(Q59). 명세에 없는 필드·테이블을 더하지 않는다.
- 이번 스프린트에 시작하는 `harness/sync-contract.md` 시나리오: **U1~U4**(단위, A26~A29), **A1~A3**(안드로이드, A38~A40). 이미 통과한 S1~S5·U5~U7 은 회귀. 거기에 계약이 더하는 **탭 두 개 E2E**(A31, Q33 결정).
- 명세에 없거나 모순인 것 (`docs/open-questions.md`, 이번에 새로 적음 **Q59~Q65**, 임시 처리로 진행):
  - **Q59** 로컬 테이블 범위·키: `profiles` 제외, `plan_limits`(키 `plan`, 실시간 없음)·`entitlements` 읽기 사본, 당겨오는 때.
  - **Q60** 충돌 처리의 빈 곳: `base` 비교 기준, 같은 값이면 안내 없음, 일반 수정 0행의 충돌/없음 구분, 이미 목표 상태면 성공, 당겨오기 덧입히기, `VERSION_CONFLICT` 가 `failed` 가 아님(Q28 변경), 반복 상한.
  - **Q61** 3단계 임시 화면: 임시 수정 UI, 안내·오류 줄·`오프라인 사용 불가` 표시의 위치·문구(원본 문구 없음).
  - **Q62** 메모리 DB 모드의 「온라인 우선」: 바로 보내기, 실패 시 로컬 되돌리고 안내.
  - **Q63** 웹 보내기 잠금: 이름 형식, `navigator.locks` 없을 때, 숨겨진 탭 지연, 메모리 모드 제외.
  - **Q64** E1 탈퇴 호출 이름·방식(서버 함수는 스프린트 9).
  - **Q65** 안드로이드 주기 작업: 간격, 백그라운드 세션·DB 공유, 네트워크 복구 감지 플러그인(H3).
- 이미 열려 있는 것 중 걸리는 것: **Q28**(→ Q60 으로 일부 변경), **Q29**(덧입히기 확장), **Q31**, **Q56**(6단계로), **Q22**(`plan_limits` 키), **Q17**(4단계 전). **Q51**(반복 알림 「오늘부터」)은 스프린트 5 라 이번에 다루지 않는다.

## 회귀 확인
- `harness/checks/run-all.sh` 로 이전 스프린트(0, 1, 1T, 2)와 `sync-acceptance.mjs` 를 다시 실행합니다. 새 `sprint-3.sh`·`sprint-3.mjs` 가 들어가면 함께 돕니다(`sprint-3-android.sh` 는 `SPRINT3_ANDROID=1` 일 때만, 아니면 `SKIP` 한 줄 — `SKIP` 은 A38~A40 의 통과 근거가 아니다).
- **criteria.md §1**: `run-all.sh` exit 0, 어느 E2E 에서도 페이지 예외 1건이라도 나면 실패. 새 코드가 던지는 오류(대기열·충돌·잠금·메모리 모드)가 잡히지 않는 예외로 번지면 A42 실패다.
- 이번 변경으로 영향받을 수 있는 기존 기능과 **의도된 변경(평가자 스크립트 갱신 몫)**:
  1. **`sprint-1T.sh` A31**: 허용 패키지 목록에 `workmanager`·`integration_test` 추가(금지 목록의 `connectivity_plus` 는 H3 가 허락될 때만). `outside_plat` 검사는 `lib/platform/` 밖 0건으로 그대로 유효하다(웹 잠금은 `lib/platform/send_lock/web/`).
  2. **`sprint-1T.sh` A24·A11**: `lib/data/sync` 시계·타이머 직접 호출 0, 300·500·3000·5000 리터럴 0 — 이번 새 코드도 그대로 지킨다.
  3. **`sprint-2.sh`·`sprint-1T.sh` 의 고정 수**: `harness/checks/sprint-2.sh`·`sprint-1T.sh` 를 `927|944|1098|260|301|171|177` 로 grep 해 본 결과 **고정 테스트 수 단정은 없었다**(스프린트 2 의 A1 은 `a9689c6..<끝>` 범위 고정). A8·A43 의 시간대별 통과 수는 「서울 = 뉴욕」 비교라서 단계 1 의 꼬리표 두 그룹이 같은 수로 늘어도 유지된다. 평가자의 `sprint-2.sh` 가 총 개수를 새로 단정하게 바뀌었다면 「꼬리표 두 그룹 때문에 늘어난 수만큼」이 의도된 변경이다.
  4. **`sync-acceptance.mjs`/`sprint-1T.mjs`**: 컨텍스트를 나눠 연 브라우저라 보내기 잠금과 무관하다. 단 모든 탭이 이제 잠금을 요청하므로 로그인 직후 대기열 전송 시작이 한 번의 잠금 획득을 거친다(체감 지연 없음이어야 하며 S1·S2 시간으로 확인).
  5. **1T 의 `trash_tasks` 영구 오류 분류**: `VERSION_CONFLICT` 가 `failed` 에서 충돌 처리로 바뀐다(`write_queue_errors_test.dart` 의 해당 케이스는 새 동작으로 갱신하고 이름에 Q60 을 단다).
  6. **`lib/dev`·`sprint-0-web.mjs`**: 화면 변경 없음 → 그대로.
  7. **로컬 DB 파일**: 스키마 버전이 오르므로 1T 에서 쓰던 브라우저 저장소로 열어도 이어서 열린다(A15). 문제가 나면 `sprint-0-web.mjs` A8/A11f 가 먼저 잡는다.

## 평가자 확인 절차 (스크립트 이름)
- `harness/checks/sprint-3.sh` (정적·단위·범위): A1~A9, A11~A25, A26~A30(단위 실행), A32·A33·A35·A37, A43·A44. 마이그레이션 함수 인자와 `Remote` RPC 인자 대조(A19), `flutter test -r json` 으로 § 없는 이름 0(A8), 꼬리표별 통과 수(A9).
- `harness/checks/sprint-3.mjs` (웹 E2E, `./init.sh --test` 앱): A10(웹 부분)·A31·A34·A36 + 페이지 예외 0. `PASS|FAIL <id> … (<ms>ms)` 한 줄씩, 제한값은 sync-contract §2, 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6 `purge_tasks(p_skip_trash)` 로 지운다.
- `harness/checks/sprint-3-android.sh` (`SPRINT3_ANDROID=1`, 에뮬레이터): A38~A41. 에뮬레이터를 띄울 수 없으면 「확인 불가」.
- 직접: D1·D2. 스크립트 파일은 평가자가 쓴다(생성자는 만들지 않는다).

## 서버 변경 필요 여부
**필요 없다**(위 판단 7). 반영할 마이그레이션 파일 이름도 없다. 구현 중 필요해지면 멈추고 사람에게 알린다: 새 파일 이름만 정하고(`supabase/migrations/20261118…_<이름>.sql`), 생성자는 `db-push-test.sh` 승인 흐름(guard → 사람 확인 → 검사용 프로젝트 반영 → `db-test-remote.sh`)으로만 반영한다. 이미 반영한 마이그레이션은 고치지 않는다.

## 평가자 수정 요청
- (evaluator가 작성)

## 협상 기록 (최대 2회)
| 회차 | 요청 | 반영 |
|------|-----|-----|
| 1 | (evaluator 1회차 대기) | |
