# 스프린트 3 계약

- 상태: 승인 (evaluator 2회차, 2026-11-17 — 맨 아래 「평가자 검토」 2회차의 「승인하며 확정하는 해석」과 함께 읽는다. 제안(2회차): generator, 2026-11-17)
- 제안 때 HEAD: `3fb5fed` (변경 범위 검사의 비교 기준). 2회차 작성 때 HEAD: `cd224c0`
- 대상 항목: **ITEM-100 ~ ITEM-106, ITEM-110, ITEM-111 (9개, features.json `sprint` `3`)**. 새 ITEM 없음. **ITEM-107~109(안드로이드)는 사람이 `sprint` `3B` 로 옮겼다**(2026-11-17, 커밋 `cd224c0`). 이 계약은 3B 를 다루지 않고, 3B 로 넘길 것은 맨 아래 「3B 계약으로 넘길 것」에 모아 둔다.
  100 로컬 DB 나머지 테이블·테이블별 커서 / 101 원격 대응(00 §7) / 102 RPC 대기열·멱등 / 103 오류 대응 / 104 version 충돌 / 105 자동 저장 충돌 예외 / 106 RPC 충돌 / 110 (웹) 메모리 DB 폴백 / 111 당겨오는 때·구독 범위
- 이 스프린트에 같이 하는 것(사용자 결정 2026-11-17): **Q33 웹 탭 두 개 보내기 잠금**, 스프린트 2 평가 권장 수정 중 **테스트 이름 § 달기·시간대 꼬리표**, 1T 에서 미룬 **화면 오류 처리·`DriftLocalStore.close()` 대기 제한**.
- 작성: generator / 검토: evaluator
- 스프린트 3 = `docs/B-flutter.md` §6 의 3단계 「데이터 층」 중 **웹·단위로 판정되는 부분**(1T 가 앞당긴 범위는 다시 만들지 않고 넓히기만 한다). **서버(`supabase/`)는 바꾸지 않는다**(기준 A3). 바뀌는 곳은 `app/lib/data/`, `app/lib/platform/`, `app/lib/app/`, `app/lib/main.dart`(필요할 때만), `app/lib/features/task_list/`(작은 화면 연결), `app/lib/core/rules/policies/policies.dart`(새 상수), `app/lib/core/errors/`(필요할 때만), `app/test/`, `app/pubspec.lock`(생성된 변경이 있을 때만), `docs/open-questions.md`, `harness/progress.md` 이다(기준 A1). **새 패키지는 넣지 않는다**(`pubspec.yaml` 불변, A4).
- 합격 조건: `harness/sync-contract.md` 의 **U1~U4**(단위, 시작 3), 이미 통과한 S1~S5·U5~U7 회귀, Q33 의 **탭 두 개 E2E**(A31). sync-contract §1.2 **A1~A3(안드로이드)는 시작이 3B 로 바뀌었으므로 이번 스프린트의 합격 조건이 아니다**.

## 1회차 수정 요청 반영표 (평가자 2회차 대조용)

| 1회차 차단·권장 | 이번 계약에서 | 처리 |
|---|---|---|
| 차단 1·2·3 (A38~A41 안드로이드 판정) | 「3B 계약으로 넘길 것」 1~3 | 3B 로 이관(내용 보존) |
| 차단 4 (RPC 충돌·이미 목표 상태) | 단계 4 의 14번·단계 5 의 20번, A22·A23·A29 | 반영 |
| 차단 5 (`sort_orders` 키) | 단계 2 의 8번, 단계 3 의 10번 (라), A13·A18, 명세 추적 00 §2.2 줄, Q59 | 반영 |
| 차단 6 (A17 표) | 단계 3 아래 「00 §7 줄 대응표」, A17 | 반영 |
| 차단 7 (어긋난 문장) | A8·A9·A25 비고, 커밋 계획 1·2, 회귀 확인 5 | 반영 |
| 차단 8 (임시 처리 표시) | 「임시 처리 표시」 절, A40 | 반영 |
| 차단 9 (A34 재현) | 단계 6 의 25번, A34 | 반영 |
| 차단 10 (나누기) | 범위 전체, 판단 1, H1, 판단 7 인용 `…0013` | 반영(사람 결정 H1 = 3A/3B 나눔) |
| R1 | A31 (바), 비고 | 반영 |
| R2 | A11 | 반영 |
| R3 | A27 | 반영 |
| R4 | 머리말·A1(`main.dart`, `core/errors`) | 반영 |
| R5 | Q56 문구를 6단계로 고침(open-questions) | 반영 |
| R6 | 「3B 계약으로 넘길 것」 4 (호스트 여유 공간) | 3B 로 이관 |

**기준 번호 대응표**: A1~A36 은 1회차와 같은 번호다(안드로이드 옛 A37~A41 은 3B 로 이관). 옛 **A42 → A37**(회귀), 옛 **A43 → A38**(명세 추적), 옛 **A44 → A39**(기록), 새로 **A40**(임시 처리 구현 확인), D1·D2 그대로. 번호가 비는 곳은 없다.

## 판단이 필요한 것 (맨 위)

**막힘은 없다.** 사람이 정한 것(2026-11-17)과 이 계약의 판단이다.

1. **스프린트 크기 — 사람이 정함: 3A/3B 로 나눈다.** 이번 스프린트 id 는 `3`(= 옛 3A)이고 안드로이드 ITEM-107~109 는 `3B`(3 이 통과한 뒤 바로 한다). 사람이 이미 고친 것: `features.json` ITEM-107~109 `sprint` → `3B`, `sync-contract.md` §1.2 A1~A3 「시작」 → 3B, `progress.md` 순서 표에 3B 추가(커밋 `cd224c0`). 따라서 이 스프린트에서는 안드로이드 기준·`workmanager`·`integration_test`·`connectivity_plus`·주기 작업·`sprint-3-android.sh` 를 다루지 않는다.
2. **안드로이드 에뮬레이터 준비(H2)** — 3B 몫. 영어 자판·호스트 여유 공간 확인 결과는 「3B 계약으로 넘길 것」 4.
3. **`connectivity_plus` (H3) — 허락됨**(CLAUDE.md §8, 커밋 `cd224c0`). 안드로이드 「네트워크 복구」 감지용이고 웹은 이미 `online` 이벤트를 쓴다. **판단: 쓰는 쪽은 3B** — 이번 스프린트의 어떤 기준도 안드로이드 복구에 기대지 않는다. 그래서 이번에는 넣지 않고 「3B 계약으로 넘길 것」 5에 적는다. 평가자 갱신 목록(회귀 확인)에는 `sprint-1T.sh` 금지 목록의 `connectivity_plus` 제거를 넣어 둔다.
4. **임시 수정 UI (H4) — 포함이지만 3B 쪽으로 옮긴다.** 소비자가 ITEM-107(안드로이드 「제목을 고친다」)뿐이다. 이번에는 엔진의 수정 진입점(`updateTask`, U1~U3 단위 테스트가 쓴다)과 **안내 한 줄**(충돌 안내를 화면에 띄움, ITEM-104 「안내를 띄운다」)만 화면에 둔다. 수정 대화상자는 3B.
5. **새 패키지 없음.** 웹 Web Locks 는 `dart:js_interop` 만으로 한다(SDK 기본, 기존 `connectivity_web.dart` 선례). 패키지 `web` 은 쓰지 않는다. 필요해지면 **넣기 전에 사람에게 묻고 멈춘다**.
6. **웹 전용 코드 위치 (알림)**: 웹 전용 코드는 `lib/platform/` 아래 **`web/` 폴더**에만 둔다. 저장소 방식(B-flutter §2 「`android/ · web/` 로 나눔」, 기존 `platform/notifications/web/`·`focus_service/web/`)과 기존 조건부 내보내기(`platform/connectivity/`)에 맞춰 `lib/platform/send_lock/{send_lock.dart(조건부 내보내기), send_lock_stub.dart(늘 권한 있음), web/send_lock_web.dart}`, `lib/platform/local_db/{…, web/…}` 로 둔다. `lib/data`·`lib/features`·`lib/app` 에는 `dart:js_interop`·`kIsWeb`·`dart:io`·`package:drift/wasm.dart` 를 쓰지 않는다(`sprint-1T.sh` A31).
7. **서버 변경 없음 (확인함)**: 지금 유효한 `set_task_status` 정의는 `20261109120013_r1_next_none_completed_at.sql`(`…0010` 을 덮어쓴 것)이고, 거기서도 **`p_repeat_result.completedInstance.id` 가 있고 그 ID 가 이미 내 행이면** version 검사(`lock_task`)보다 먼저 저장된 결과를 돌려준다. 이 멱등은 그 키 경로가 있을 때만 걸린다 — **반복이 아닌 R1 과 R4 의 재전송은 멱등이 아니라 `VERSION_CONFLICT` 가 된다**(그래서 클라이언트의 「이미 목표 상태」 처리가 필요하다, 단계 5 의 20번). R4 `trash_tasks` 는 `VERSION_CONFLICT` 의 `detail` 에 현재 행(`to_jsonb(t)`)을 담는다(`app_internal.fail`). 그래서 충돌 처리와 재전송은 **클라이언트만으로** 된다. 이미 반영한 마이그레이션은 고치지 않는다. 구현 중 서버 변경이 꼭 필요해지면 **멈추고 사람에게 알린다**(새 파일 `supabase/migrations/20261118…_<이름>.sql` 로만, `db-push-test.sh`(사람 확인)로만 반영, 시연용 프로젝트는 사람이 직접).
8. **열림 질문 (임시 처리로 진행, 막지 않음)**: **Q59~Q64, Q66**(이번에 새로 적음 또는 고침. **Q65 는 안드로이드라 3B**). 걸리는 기존 질문: **Q28**(`VERSION_CONFLICT` 만 이번에 `failed` 가 아니라 충돌 처리로 바뀜), **Q29**(당겨오기와 보류 항목 — 덧입히기로 확장), **Q56**(예전 회차 완료 사본 식별 — **사람 결정(H5): 규칙 결과 ↔ 행 변환 어댑터를 이번에 만들지 않으므로 6단계 계약에서 정한다**. Q56 본문 문구도 그에 맞게 고쳤다), **Q17**(로그아웃 범위, 4단계 전), **Q31**(복구 감지 — 웹은 해결, 안드로이드는 3B). 임시 처리와 그것에 기대는 기준은 아래 「임시 처리 표시」에 표로 모았다.
9. **앞 평가 지적의 개수 차이 (알림)**: 스프린트 2 평가의 「§ 없는 이름 4개」는 실제 **10개**였다(평가자가 1회차 검토에서 실행으로 확인함). 10개 모두 바꾼다.

## 시작 전 조건 / 사람이 해야 하는 일

값은 계약·로그·커밋에 적지 않는다. **G0: `bash harness/checks/guard.sh` 통과.** 서버에는 쓰지 않는다. `db-push-test.sh`·`db-test-remote.sh` 는 쓰지 않는다(기준 A3).

| # | 사람이 하는 일 | 상태 |
|---|---|---|
| H1 | 스프린트 크기 | **결정됨**: 3A/3B 로 나눔. 사람이 파일 세 개(`features.json`, `progress.md` 순서 표, `sync-contract.md` §1.2)를 이미 고침(`cd224c0`) |
| H2 | 안드로이드 에뮬레이터 디스크·영어 자판 준비 | 3B 시작 전(이 스프린트와 무관) |
| H3 | `connectivity_plus` 허락 | **허락됨**(CLAUDE.md §8). 쓰는 쪽은 3B |
| H4 | 임시 수정 UI | **포함, 3B 쪽으로 옮김**(판단 4) |
| H5 | Q56 을 6단계로 | **결정됨** |

사람이 하지 않는 일: 시연용 프로젝트 반영, 인증 설정, Playwright 설치(이미 됨).

## 이번 스프린트에서 만드는 것

구현은 **번호 순서대로** 나눠 한다. 각 단계 끝에 `flutter analyze`(경고 0)와 `flutter test`(VM)를 통과시키고 커밋한다(CLAUDE.md §5). `lib/core/` 를 바꾼 단계는 `flutter test --platform chrome test/core` 도 돌린다. **단계 7 이 끝나면 평가 가능 상태**(전체 자체 점검).

**공통 약속 (아래 단계에 다시 적지 않는다)**
- `lib/data/sync/` 는 시계·타이머를 직접 읽지 않는다. `Clock`·`Scheduler` 를 주입받고 원격(`Remote`)·로컬(`LocalStore`)은 인터페이스로 받는다(`sprint-1T.sh` A24). 새 동기화 코드는 가짜 원격·가짜 시계로 **실제로 기다리지 않고** 돈다(`Future.delayed`·`sleep`·`pumpAndSettle(const Duration…)` 를 `test/data/sync`·`test/support` 에 쓰지 않는다).
- 정책 값(300·500·3000·5000 같은 시간·크기)은 `lib/data`·`lib/platform`·`lib/app`·`lib/features` 에 숫자로 다시 적지 않는다(`sprint-1T.sh` A11). 새 시간·크기 값이 필요하면 `policies.dart` 에 (새로 정함)·질문 번호 주석과 함께 상수로 둔다.
- 서버 열 이름은 snake_case 그대로, 행은 `JsonRow`, 시각은 서버 문자열(마이크로초 보존) 그대로(기존 규칙).
- **서버 오류 전달**: `RemoteException` 은 상태·메시지(= spec §7.1 코드 문자열)에 더해 **PostgREST `details`(JSON 문자열)** 를 담는다. `VERSION_CONFLICT` 의 `details` 는 현재 서버 행이고 `LIMIT_EXCEEDED` 의 `details` 는 `limit`·`attempted` 다(00 §7).
- 테스트 이름(또는 group 이름)에 spec/00/B-flutter § 번호를 넣는다(CLAUDE.md §4). 이번에 새로 만드는 테스트도 마찬가지이고, 임시 처리는 `Q60` 처럼 질문 번호를 함께 단다.
- 테스트할 위젯에는 `Semantics(label: ...)` 를 단다(criteria.md 「Flutter 웹 테스트 준비」).

### 단계 1 — 앞 스프린트에서 미룬 것 정리 (사용자 결정 2·3)

1. **§ 없는 테스트 이름 10개** (`flutter test -r json` 으로 찾은 전부, 평가자가 1회차에 실행으로 같은 10개를 확인). 이름 문자열만 바꾼다(기대값·본문은 diff 0). 아래 § 는 제안이고 평가자가 더 맞는 § 를 요구하면 고친다.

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

2. **회차 펼치기·3000번 상한 테스트에 시간대 꼬리표**: `test/core/rules/recurrence/occurrences_test.dart` 의 그룹 **`§5.9.4 반복 돌리기 제한`**(3000번 상한 포함, 지금 5개)과 **`§5.13.1 Q12 회차 펼치기`**(지금 4개) 둘을 `forEachZone`(`test/support/zones.dart`)으로 감싸 `[Asia/Seoul]`·`[America/New_York]` 로 두 번 돈다. 기대값 줄은 바꾸지 않는다(벽시계 값만 쓰므로 두 시간대 결과가 같다). 감싸면 들여쓰기가 바뀌므로 A9 는 공백을 무시한 diff 로 판정한다. 같은 파일의 다른 그룹은 건드리지 않는다.
3. **화면 오류 처리 (1T 권장 수정 1)**: `inbox_screen.dart` 에서 (가) `engine.createTask`·`deleteTask` 가 던진 오류가 잡히지 않는 예외로 번지지 않게 잡고, 화면에 오류 한 줄(접근성 이름 `저장 오류`, 문구는 Q61 임시)을 보인다. (나) `watchInbox`·`watchTasks`·`watchSyncError` 스트림이 오류를 내면 `StreamBuilder` 가 `snapshot.hasError` 를 처리해 같은 오류 줄을 보이고 화면이 죽지 않는다. 위젯 테스트: 로컬 저장소 가짜가 던지게 하고 `tester.takeException()` 이 null, 오류 줄이 보임. (엔진의 `updateTask` 호출은 화면에서 부르는 곳이 3B 의 수정 UI 이므로 그때 같은 처리를 더한다.)
4. **`DriftLocalStore.close()` 대기 제한 (1T 권장 수정 2)**: 열기가 끝나기를 기다리는 시간에 상한(`policies.dart` 의 새 상수 `localStoreCloseWaitMs`, (새로 정함))을 둔다. 상한을 넘으면 기다리기를 멈추고 닫기를 이어 한다(닫는 쪽 오류는 삼키지 않음). 단위 테스트: 열기가 영영 끝나지 않는 가짜에서 가짜 시계를 상한 − 1ms 앞으로 돌려도 `close()` 가 끝나지 않고 상한까지 돌리면 끝난다. 기존 `local_store_close_test.dart` 4개는 그대로 통과.
5. 커밋: `test(3)` 이름 바꾸기(한 커밋), `test(3)` 꼬리표 감싸기(한 커밋), `fix(3)` 화면 오류 처리·`close()` 제한.

### 단계 2 — 로컬 DB 확장 (ITEM-100)

6. **drift 테이블 추가**(`lib/data/local/tables.dart`): 00 §2.2 의 `checklist_items`, `attachments`, `focus_records`, `focus_segments`, `sort_orders`, `pins`, `tags`, `list_groups`, `user_settings`, `entitlements`, `plan_limits`. 열은 00 §2.1 공통 열 + §2.2 열 그대로(이름·널 허용, 서버 마이그레이션 `…0001_tables.sql` 과 대조). 시각은 서버 문자열 TEXT, 배열·`jsonb`·`text[]` 는 JSON 문자열, `focus_records.duration_ms`(계산 열)는 서버가 준 값을 그대로 저장하고 로컬에서 계산하지 않는다. **`profiles` 는 로컬 테이블로 만들지 않는다**(ITEM-100 목록에 없고 쓰는 곳이 없다, Q59. 원격 읽기 호출은 있다 — 단계 3 의 표). `plan_limits` 는 `id`·`user_id` 가 없고 키가 `plan` 이다(Q22). `entitlements`·`plan_limits` 는 **읽기 사본**이라 로컬에서 쓰지 않는다(쓰기 대기열 대상 아님, 00 §2.2 메모).
7. **스키마 버전 2 + 이전 버전 이어받기**: `schemaVersion` 을 올리고 `MigrationStrategy.onUpgrade` 로 새 테이블만 만든다(기존 `lists`·`tasks`·대기열·커서 행은 그대로). 1T 에서 쓰던 로컬 DB 파일을 열어도 데이터가 남는다. `app_database.g.dart` 는 `dart run build_runner build --delete-conflicting-outputs` 로 다시 만들어 커밋한다. `pubspec.lock` 의 drift·sqlite3 버전은 바뀌지 않으므로 `build_web_db_assets.sh` 는 돌리지 않는다.
8. **`LocalStore` 와 키 (00 §2.2 의 키)**: `getRow`/`putRow`/`deleteRow`/`allRows` 가 새 테이블을 이름으로 받는다. **테이블별 키 대응을 한 곳에 둔다**: 기본 키 = `id`(`plan_limits` 만 `plan`) + **자연 키**(서버에 유일 제약이 있는 것): `sort_orders` = (`user_id`, `view_key`, `task_id`) → 로컬은 (`view_key`, `task_id`) 유일, `tags` = (`user_id`, 이름을 소문자로 바꾼 값) → 로컬은 소문자 이름 유일, `user_settings`·`entitlements` = 사용자당 한 행(로컬도 한 행). 로컬 테이블에 이 자연 키의 유일 인덱스를 둔다. 서버 행을 받았는데 **자연 키가 같고 `id` 가 다른 로컬 행**이 있으면 로컬 행을 서버 행으로 바꾼다(`sort_orders` 를 로컬에서 먼저 쓴 뒤 서버의 다른 `id` 행이 올 때. 묘비 `row_id` 는 서버 `id` 이므로 교체 뒤 맞는다, Q59). `LocalStore.isPersistent`(단계 6)와 대기열 변화 스트림 `watchQueue()`(단계 6 잠금용)를 더한다.
9. **커서·묘비**: 당겨오는 테이블은 `lists`, `tasks`, **위 11개**, `deletions` 로 14개이고 테이블마다 커서가 따로 저장된다. `deletions` 의 `table_name` 이 로컬에 있는 어느 테이블이든 `row_id` 로 로컬 행을 지운다(지금은 `tasks`·`lists` 만).

### 단계 3 — 원격 대응, 오류 대응 (ITEM-101, 103)

10. **`Remote` 확장** (`lib/data/remote/`): 아래 「00 §7 줄 대응표」의 「이번 범위」 칸이 「함」인 줄마다 대응 호출. (가) **읽기**: 테이블별 변경분 읽기(`changed_at` 조건 + 키 열 이어 읽기, 단계 2 의 키 대응), 행 하나 읽기(`fetchRow`, 0행 재조회와 `GET /tasks/{id}` 용), 내 프로필 읽기(`GET /me`). (나) **일반 넣기**: 같은 ID 무시(`on_conflict=id` + `Prefer: resolution=ignore-duplicates`), 본문에 `user_id` 를 넣지 않는다. (다) **버전 조건 수정**: `PATCH /rest/v1/<table>?id=eq.<id>&version=eq.<기대>` + `Prefer: return=representation`; 바뀐 행이 0이면 같은 ID 를 다시 읽어 구분한다 — **행이 보이면 `VERSION_CONFLICT`(서버 행 포함), 안 보이면 `NOT_FOUND`**(00 §5.3 와 00 §7 을 합친 해석, Q60). (라) **여러 행 upsert**(`sort_orders` 수동 정렬): **요청 한 번**으로 여러 행을 보내고(00 §5.3 「한 요청은 원자적」), 충돌 키는 서버의 유일 제약 `on_conflict=user_id,view_key,task_id` + `Prefer: resolution=merge-duplicates`, **본문에 `id` 를 넣지 않는다**(겹치면 서버 행의 `id` 가 바뀌지 않게, Q59). (마) **RPC R1~R15**: 이름·인자 이름이 마이그레이션 `create or replace function public.<이름>(` 의 인자와 같다(R1 `set_task_status`, R2 `catch_up_task_repeat`, R3 `apply_repeat_scope`, R4 `trash_tasks`, R5 `restore_tasks`, R6 `purge_tasks`, R7 `delete_list`, R8 `bulk_tasks`, R9 `set_checklist_item_checked`, R10 `switch_task_to_checklist`, R11 `save_focus_record`, R12 `rename_tag`·`delete_tag`, R13 `put_pins`, R14 `search_parent_candidates`, R15 `set_plan`). (바) **행 지우기**: `DELETE /rest/v1/list_groups?id=eq.<id>`(00 §7 `/list-groups` 전부의 지우기, 명세에 모양 없음 → Q66). (사) **E1 탈퇴**: 인터페이스 메서드와 호출 모양까지만 만든다(서버 함수는 스프린트 9, ITEM-037). 함수 이름은 명세에 없어 임시 `delete-account` 로 두고 Q64 에 적는다.
11. **Supabase 구현**: `supabase_remote.dart` 가 위를 구현하고, 모든 호출이 `RemoteException`(상태·코드 문자열·`details`·네트워크 여부)으로 바꾼다. 테스트는 `SupabaseClient` 에 **가짜 HTTP 클라이언트**(`httpClient` 인자)를 넣어 요청 모양(메서드·경로·쿼리·헤더·본문 키)을 단정한다. 실제 서버를 부르지 않는다.
12. **오류 대응** (`lib/data/remote/error_mapping.dart` 또는 같은 역할의 한 곳, 순수 Dart): (가) 트리거·RPC 가 올린 메시지를 `ErrorCode.fromCode` 로 spec §7.1 코드로. 모르는 문자열은 코드 없음. (나) `details` 에서 `LimitDetail` 로 `limit`·`attempted` 읽기. (다) 버전 조건 수정이 0행이고 행이 안 보이면 `NOT_FOUND`(남의 할 일 포함). (라) **인증 SDK 오류**: `invalid_credentials` → `INVALID_CREDENTIALS`, 이미 가입된 이메일(`user_already_exists`/`email_exists`) → `EMAIL_TAKEN`, 429·`over_request_rate_limit`·`over_email_send_rate_limit` → `RATE_LIMITED`(00 §6). 네트워크 끊김은 코드가 아니다. 기존 `permanentErrorCodes`·`permanentErrorStatuses`·`AuthFailure`·`ErrorCode` 의 이름·값은 바꾸지 않는다. 기존 `SupabaseAuthService._isInvalidCredentials` 는 이 매핑을 쓰도록 모은다.

**00 §7 줄 대응표** (A17. 평가자가 이 표와 00 §7 을 줄 단위로 맞춘다. 「읽기」 줄 여러 개가 `fetchChanges(table)` 하나로 모이는 것은 테이블 목록을 적었다. 「미룸」은 ITEM-101 의 통과 근거에서 뺀다.)

| 00 §7 줄 | 대응 호출 | 이번 범위 |
|---|---|---|
| `POST /auth/*` | 인증 SDK | **함: 기존 로그인·세션 갱신 + 오류 대응(A21 (라))만. 가입·재설정·로그아웃 호출은 미룸(4단계 F1)** |
| `GET /me` | 내 프로필 읽기(`profiles`) + `fetchChanges('entitlements')` | 함(원격 읽기 호출. `profiles` 는 로컬에 두지 않음, Q59) |
| `PATCH /me {plan}` | R15 `set_plan` | 함 |
| `DELETE /me` | E1 | 함: 인터페이스·호출 모양까지(Q64) |
| `GET /me/limits` | `fetchChanges('plan_limits')` | 함 |
| `GET/PATCH /settings` | `fetchChanges('user_settings')` / 버전 조건 수정 | 함. **수정 응답 행(T7 보정 결과)을 로컬 행에 반영하는 단정 포함** |
| `GET/POST/PATCH /lists` | `fetchChanges('lists')` / 일반 넣기 / 버전 조건 수정 | 함 |
| `DELETE /lists/{id}` | R7 `delete_list` | 함 |
| `/list-groups` 전부 | `fetchChanges('list_groups')` / 일반 넣기 / 버전 조건 수정 / 행 지우기 | 함(지우기 모양 Q66) |
| `GET/POST /tags` | `fetchChanges('tags')` / 일반 넣기 | 함 |
| `PATCH/DELETE /tags/{name}` | R12 `rename_tag`·`delete_tag` | 함 |
| `GET /pins` · `PUT /pins` | `fetchChanges('pins')` · R13 `put_pins` | 함 |
| `GET /tasks`(목록·특수 목록·태그) | `fetchChanges('tasks')`·`('sort_orders')`·`('lists')` + 클라이언트 | 함(그룹·정렬·거름은 클라이언트 = 로컬, 호출 아님) |
| `GET /tasks/search` | R14 `search_parent_candidates` | 함 |
| `POST /tasks` | 일반 넣기(`insert_task`, 1T) | 이미 있음 |
| `GET /tasks/{id}` | `fetchRow('tasks', id)` + 자식 수는 로컬에서 센다 | 함 |
| `PATCH /tasks/{id}` | 버전 조건 수정 · R3 `apply_repeat_scope` · R10 `switch_task_to_checklist` | 함 |
| `DELETE /tasks/{id}` | R4 `trash_tasks`(1T) · R6 `purge_tasks` · R3 | 함 |
| `POST /tasks/{id}/status` | R1 `set_task_status` | 함 |
| `POST /tasks/{id}/repeat/catch-up` | R2 `catch_up_task_repeat` | 함 |
| `POST /tasks/bulk` | R8 `bulk_tasks` | 함 |
| `GET /tasks/completed`·`abandoned` | 로컬에 당겨온 `tasks` 에서 거른다(별도 호출 없음) | 해당 없음(클라이언트) |
| `PUT /sort-orders/{viewKey}` | 여러 행 upsert(10번 (라)) | 함 |
| `GET/POST /tasks/{id}/items` | `fetchChanges('checklist_items')` / 일반 넣기 | 함 |
| `PATCH /checklist-items/{id}` | 버전 조건 수정 · R9 `set_checklist_item_checked` | 함 |
| `DELETE /checklist-items/{id}` | 버전 조건 수정(`deleted_at`) | 함 |
| `POST /tasks/{id}/attachments` | `fetchChanges('attachments')` / 일반 넣기(행 쓰기) | **함: 행 쓰기까지. 저장소 올리기·서명 주소는 미룸(확장 단계)** |
| `DELETE /attachments/{id}` | 버전 조건 수정(`deleted_at`) | 함 |
| `GET /trash` | 로컬 `tasks` 에서 거른다 | 해당 없음(클라이언트) |
| `POST /trash/restore` | R5 `restore_tasks` | 함 |
| `POST /trash/purge`·`DELETE /trash` | R6 `purge_tasks` | **함: 호출까지. 돌려받은 경로로 저장소 파일을 지우는 부분은 미룸** |
| `GET /calendar/items` | 로컬 `tasks`·`checklist_items`·`focus_records` | 해당 없음(클라이언트, 7단계) |
| `GET /calendar/agenda` | 클라이언트 | 해당 없음 |
| `PUT /focus-records/{id}` | R11 `save_focus_record` | 함 |
| `GET /focus-records` | `fetchChanges('focus_records')`·`('focus_segments')` | 함 |
| `PATCH/DELETE /focus-records/{id}` | 버전 조건 수정(메모, `deleted_at`) | 함 |
| `GET /focus/summary` | 로컬 `focus_records` 에서 더한다 | 해당 없음(클라이언트) |
| `GET /changes` | `fetchChanges(table)` 14개 테이블 + `deletions` | 함 |
| §7.12 알림 전달 | 클라이언트 | 해당 없음 |

### 단계 4 — 쓰기 대기열 확장, 당겨오기 확장 (ITEM-100, 102, 111 일부)

13. **대기열 종류** (`local_store.dart` 의 상수 + `sync_engine.dart`): 기존 `insert_task`·`trash_tasks` 는 이름·동작을 유지하고 **(a) 일반 넣기(같은 ID 무시, 모든 사용자 테이블), (b) 버전 조건 수정(`update_row`), (c) RPC 호출(`rpc`: 이름·인자·대상 행 ID·기대 version·로컬 효과), (d) 여러 행 upsert, (e) 행 지우기** 를 더한다. 항목의 `row_ids` 가 같은 행의 순서를 지킨다(앞 항목이 `failed` 면 같은 행의 뒤 항목도 `failed`, 기존 규칙).
14. **RPC 도 로컬 먼저** (ITEM-102): 엔진에 「로컬 효과를 한 트랜잭션으로 쓰고(행 넣기·바꾸기·지우기 목록) 같은 트랜잭션에서 대기열에 RPC 호출을 넣는」 진입점을 둔다. 새 ID(완료 사본 등)와 계산값은 **호출하는 쪽이 만들어 넘긴다**. 서버를 기다리지 않는다. 대기열은 순서대로 보낸다. **재전송 안전**: (가) 반복 할 일을 R1 로 완료하는 호출은 본문 `p_repeat_result.completedInstance.id` 가 로컬 완료 사본 행의 `id` 와 **같아야** 한다(서버 멱등이 이 키 경로에만 걸리므로, 위 판단 7). (나) 이 ID 가 없는 호출(R4, 반복이 아닌 R1)의 재전송은 서버에서 `VERSION_CONFLICT` 가 되므로 단계 5 의 20번 「이미 목표 상태」 처리로 끝낸다. **규칙 결과(`RepeatCompleteResult` 등) ↔ `repeatResult` JSON·행 변환 어댑터는 이번에 만들지 않는다**(6단계 F8 이 쓴다, Q56 과 함께). 이번 테스트의 로컬 효과는 테스트가 직접 만든 행이다.
15. **같은 행 연속 수정 순서**: 같은 행의 보류 수정이 둘 이상이면 앞 항목 성공 때 받은 서버 version 으로 뒤 항목의 기대 version 을 올려 둘 다 반영된다(충돌 없이).
16. **당겨오기 확장**: `_pulledTables` 가 위 14개(= `lists`, `tasks`, 새 11개, `deletions`)이고, 이어 읽기·`_applyRow` 가 단계 2 의 키 대응(기본 키·자연 키)을 쓴다. **보류 중인 내 수정이 있는 행**을 서버 행(더 높은 version)으로 덮을 때는 보류 항목의 `changes` 를 서버 행 위에 다시 입혀 화면이 되돌아가 보이지 않게 한다(Q60). 겹침 시간 5초·쪽 크기·`version` 큰 쪽 남기기(U5·U6·U7 의 기존 동작)는 그대로.
17. **실시간 신호 범위**: 신호를 구독하는 테이블은 서버 publication 에 있는 것 중 당겨오는 테이블이다 = 당겨오는 14개 중 `plan_limits` 를 뺀 **13개**(`profiles` 는 당겨오지 않으므로 제외, `deletions` 는 포함). `plan_limits` 는 앱 시작·앞으로 올 때·화면 진입 때의 당겨오기로만 갱신된다(Q59).

### 단계 5 — 충돌 처리 (ITEM-104, 105, 106)

18. **감지와 병합** (`lib/data/sync/conflict.dart`, 순수 Dart, 00 §8.3): 버전 조건 수정이 `VERSION_CONFLICT`(서버 행 포함)를 받으면 항목의 `base`(내가 고치기 전 값)와 서버 행을 비교한다. 내가 바꾼 필드마다: (가) 서버 값이 `base` 와 같다(서버는 그 필드를 안 바꿨다) → **내 값을 다시 적용** — 서버 행 version 을 기대 version 으로 새 수정을 보내고 로컬은 서버 행 + 내 값. 둘 다 남는다(U3). (나) 서버 값이 바뀌었고 내 값과 다르다 → **서버 값을 두고** 로컬 그 필드는 서버 값, **「다른 기기에서 바뀜」 안내 이벤트**를 내며 그 필드는 다시 보내지 않는다(U1). (다) 서버 값이 바뀌었는데 내 값과 같다 → 할 일 없음, 안내 없음(Q60). 다시 적용할 필드가 없으면 보낼 것이 없어 항목을 끝낸다. 다시 보낸 수정이 또 충돌하면 같은 방식으로 반복하되 무한 반복하지 않는다(상한 상수는 `policies.dart` (새로 정함), 넘으면 `failed` `VERSION_CONFLICT`).
19. **자동 저장 예외 (ITEM-105, U2)**: 자동 저장으로 들어온 `title`·`content` 수정은 `autosave` 표시를 달아 대기열에 넣고(엔진 진입점의 인자), 충돌 때 (나) 갈래라도 **내 값을 다시 적용**한다(안내 없음, 사용자가 치던 글을 잃지 않게). 같은 수정의 다른 필드는 위 규칙대로. 자동 저장 컨트롤러(스프린트 2 `autosave`)는 이번에 화면에 연결하지 않고 엔진 진입점만 둔다.
20. **RPC 충돌 (ITEM-106, U4)**: RPC 가 `VERSION_CONFLICT` 를 받으면 **다시 계산해 보내지 않는다.** (가) 서버 행(오류 `details`, 없으면 다시 읽기)으로 로컬을 바꾸고 안내 이벤트를 내며 항목은 `failed` 가 아니라 **끝난 것으로 지운다.** (나) **로컬 효과로 먼저 넣은, 서버에 없는 행(완료 사본 등)은 로컬에서 지운다**(00 §8.3 「서버 상태를 보여 준다」 — 서버에 없는 사본이 남으면 안 된다). (다) 단 **「서버 행이 이미 목표 상태」이면 성공으로 치고 안내를 내지 않는다 — 클라이언트가 만든 ID 가 없는 호출(R4, 반복이 아닌 R1)에만 적용한다.** 목표 상태 판정: R4 = 서버 행 `deleted_at` 이 켜짐, 반복이 아닌 R1 = 서버 행 `status` 가 요청한 값. **반복 할 일의 R1 은 완료해도 원본 `status` 가 바뀌지 않으므로 `status` 로 판단하지 않는다**(그 경우는 `completedInstance.id` 멱등이 서버에서 처리한다). (라) 성공으로 쳐도 **로컬 행은 서버 행으로 맞춘다**(다른 기기가 먼저 완료했다면 `completed_at`·`version` 이 내 값과 다르다). 영구 오류 분류(`permanentErrorCodes`)에서 `VERSION_CONFLICT` 는 **`update_row`·`rpc` 항목에서만** 충돌 처리가 먼저 가로챈다(`insert_task` 는 같은 ID 를 무시해 충돌이 없으므로 기존대로 `failed`). 배열 값은 바꾸지 않는다(스프린트 2 A17).
21. **삭제 중복 방지 (Q33 (1)의 로컬 쪽)**: `deleteTask` 는 트랜잭션 안에서 행을 다시 읽어, 이미 `deleted_at` 이 켜졌거나 같은 행에 보류 중인 `trash_tasks` 가 있으면 대기열에 다시 넣지 않는다(1T 임시 삭제 동작은 그대로, 6단계가 교체).
22. **안내 이벤트 전달**: 엔진이 안내를 `Stream` 으로 내보낸다(종류: 다른 기기에서 바뀜, 저장 못 함). 화면 연결은 단계 7.

### 단계 6 — 웹: 보내기 잠금(Q33), 메모리 DB 폴백(ITEM-110), 구독 범위(ITEM-111)

23. **보내기 권한 인터페이스** (`lib/data/sync/send_lock.dart`): 「이 엔진이 대기열을 서버로 보낼 권한을 가졌는가」를 알리는 작은 인터페이스(권한을 얻으면 콜백, 잃으면 콜백, 놓기). 기본 구현은 **늘 권한 있음**(안드로이드, 테스트). 엔진은 권한이 없을 때 대기열을 **보내지 않는다**(로컬 쓰기·화면·**당겨오기·구독은 그대로 한다**, 로컬 DB 는 탭이 공유). 권한을 얻는 즉시 `flush(force)`, 다른 탭이 넣은 항목도 보내도록 **대기열 변화(`watchQueue`)가 있을 때마다 권한이 있으면 `flush`**. 변화 알림이 탭 사이에 닿지 않는 경우에도 재시도 간격 안에 보내도록 권한이 있으면 주기적으로(`Scheduler`) 한 번 확인한다.
24. **웹 구현** (`lib/platform/send_lock/web/send_lock_web.dart`, `dart:js_interop` 만): 브라우저 Web Locks(`navigator.locks.request`, 배타) — **잠금 이름 `todo-send-queue:<사용자 ID>`**. 요청은 엔진 시작 때 한 번 걸어 두고, 얻으면 콜백이 끝나지 않는 약속을 쥐고 있다가 세션을 닫을 때(로그아웃·사용자 바뀜·`dispose`) 놓는다. 탭이 닫히면 브라우저가 잠금을 놓고 기다리던 다른 탭이 이어받는다. 컨텍스트를 나눠 연 브라우저(1T E2E)는 잠금 관리자도 따로라 서로 영향이 없다. **`navigator.locks` 가 없는 환경**은 권한 있음으로 동작한다(전과 같음, Q63). **메모리 DB 로 내려간 모드에서는 잠금을 걸지 않는다**(대기열이 탭마다 따로라서). 안드로이드·테스트 구현은 `lib/platform/send_lock/send_lock_stub.dart`(늘 권한 있음). 화면에 보이지 않는 접근성 이름 `동기화 보내기 담당 탭`(권한 있음) / `동기화 보내기 대기 탭`(없음)을 둔다(웹 지속 모드에서만, 메모리 모드·안드로이드에는 노드 자체가 없다).
25. **메모리 DB 폴백 (ITEM-110, B-flutter §4.3)**: `openAppDatabase` 가 `DriftWebOptions(onResult: …)` 로 선택된 구현을 알아낸다. 결과 타입은 `package:drift/wasm.dart` 에서 와서 `lib/data/local` 이 가져오면 VM 테스트와 apk 컴파일이 깨지므로, **감지는 `lib/platform/local_db/web/` 에 두고 「메모리로 떨어졌는가」 불리언만 `lib/data/local` 에 넘긴다**(안드로이드·VM 은 항상 영속). 메모리(`inMemory`)면 `LocalStore.isPersistent == false`. 이때: (가) 화면에 **「오프라인 사용 불가」** 표시(접근성 이름 같음, 문구는 B-flutter §4.3 따옴표 그대로, 위치·모양은 Q61 임시). (나) **온라인 우선처럼**: 로컬 쓰기 직후 곧바로 보내고(재시도 타이머 대기 없이), 보내기가 실패하면 대기열에서 지우고 **로컬을 되돌린다**(넣은 행은 지우고, 바꾼 행은 서버 행으로 복원해 당겨온다) + 「저장 못 함」 안내 이벤트(Q62). (다) 보내기 잠금 없음. **재현 방법 (A34)**: 앱 쪽 강제 스위치·`dart-define` 없이 **브라우저 기능을 막는 것만으로** 폴백이 일어나야 한다. `addInitScript` 는 페이지에만 들어가고 drift 가 저장소를 살피는 **작업자(Worker) 안에는 닿지 않으므로**, 페이지의 `indexedDB`·`navigator.storage.getDirectory`·`SharedWorker` 만 막아서는 메모리로 떨어지지 않을 수 있다. 구현자는 이 단계에서 `Worker` 생성자까지 막기, `drift_worker.js` 요청 차단 같은 방법 중 **실제로 폴백을 일으키는 것을 확인해 `progress.md` 에 적는다**. **브라우저 기능 차단으로 재현하지 못하면 구현을 멈추고 사람에게 알린다**(단위 테스트 A33 만으로 ITEM-110 을 통과시키지 않는다).
26. **구독·당겨오는 때 (ITEM-111)**: 이미 있는 `setForeground`·`screenEntered`·`networkRecovered`·내 쓰기 뒤 당겨오기를 새 테이블에도 그대로 적용한다. 숨겨진 동안(웹 `visibilitychange` → hidden, Flutter 생명주기 `hidden`)에는 구독을 해제하고(채널 떠남), 다시 보이면 구독 + 당겨오기 + 대기열 전송(`flush(force)`)을 한다. 새로 만들 코드는 거의 없고 **새 테이블이 늘어난 상태에서 같은 동작이 유지됨을 단위 테스트와 E2E 로 확인**한다.
27. 커밋: 기능 `feat(3)`, 테스트 `test(3)` 로 나눈다.

### 단계 7 — 화면 연결 (3 의 끝)

28. **받은편지함 화면(최소)**: (가) 엔진 안내 이벤트를 받아 한 줄 안내(접근성 이름 `동기화 안내`)로 보인다: 「다른 기기에서 바뀜」(00 §8.3 따옴표 문구 그대로)·「저장 못 함」(Q61 임시). (나) 메모리 모드면 「오프라인 사용 불가」 표시. (다) 보내기 담당/대기 보이지 않는 접근성 노드(24번). **수정 대화상자(임시 수정 UI)는 3B**(판단 4). 정식 화면은 4단계이고 이 UI 는 임시다.
29. **엔진 수정 진입점** `updateTask(id, 변경 필드 맵, {autosave})`: 한 트랜잭션으로 행을 바꾸고(version 은 올리지 않는다, 서버가 올림) 대기열에 `update_row`(`base` = 바꾸기 전 값, 기대 version = 로컬 version)를 넣고 바로 보낸다. 같은 값으로 고치면 아무것도 안 넣는다. 화면에서 부르는 곳은 3B 이고, 이번에는 U1~U3·ITEM-105 단위 테스트와 A31 이외의 화면 없이 확인한다.
30. **자체 점검(통과 선언 아님)**: `flutter analyze` 0, `flutter test` 전체(VM), `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart` 와 drift 를 가져오지 않는 새 순수 Dart 테스트(`test/data/remote/error_mapping_test.dart`·`test/data/sync/conflict_merge_test.dart`·`conflict_autosave_test.dart`, 파일 머리에 `@TestOn('vm')` 없음), `TZ=America/New_York flutter test test/core`(통과 수가 `TZ` 없는 실행과 같음), `flutter build apk --debug --dart-define-from-file=.env.test`, `flutter build web --dart-define-from-file=.env.test`, `bash harness/checks/policy-literals.sh`, `./init.sh --test` 로 띄워 1T 흐름·탭 두 개 시나리오를 한 번 직접 돌려 보기, `bash harness/checks/run-all.sh` exit 0.
31. `docs/open-questions.md` 의 Q59~Q64·Q66 갱신. `harness/progress.md` 에 기록: 스프린트 id, 한 일, 남은 문제, 다음 세션이 알아야 할 것, 메모리 폴백을 일으킨 브라우저 차단 방법(25번), 임시 처리 목록, **3B 로 넘긴 것**.

## 만들지 않는 것

- **안드로이드 전부(3B)**: ITEM-107~109, `workmanager`·`integration_test`·`connectivity_plus`, `app/android/`, `app/integration_test/`, 주기 작업·백그라운드 진입점, 임시 수정 대화상자, `sprint-3-android.sh`, Q65.
- **서버 변경**: `supabase/` 는 건드리지 않는다. 마이그레이션 추가·`db-push-test.sh`·`db-test-remote.sh` 를 쓰지 않는다.
- **규칙 변경**: `lib/core/rules/` 는 `policies.dart` 의 새 상수 말고 바꾸지 않는다. 규칙 결과(`RepeatCompleteResult` 등) ↔ RPC 인자 JSON·행 변환 어댑터는 6단계(F8) 몫이다. Q56 도 그때 정한다.
- **정식 화면**: 반응형 틀, 라우팅(`go_router`), 메뉴, 상세, 빠른 추가, 자동 저장 컨트롤러 연결, 설정 화면, 로그아웃(Q17)은 4단계 이후. 이번 화면 변경은 받은편지함의 안내·오류 줄·표시뿐이다.
- **삭제 대기열·되돌리기(00 §8.5)**: 6단계. **1T 예외 그대로**: 삭제는 spec §5.11.7 과 다르게 즉시 R4 를 보낸다(6단계가 교체). 이번에는 그 즉시 삭제가 중복으로 두 번 들어가지 않게 하는 것(21번)만 더한다.
- **알림 재예약**(00 §8.1 표의 「알림 재예약」), 집중 서비스, 첨부 올리기·서명 주소·저장소 파일 삭제: 5·8단계 및 확장.
- **인증 호출 확장**: 가입·재설정·로그아웃은 4단계 F1(오류 대응 매핑만 이번에 한다).
- **공유·협업 동기화(00 §11.6)**: E8. `granted`/`revoked` 처리 없음.
- **웹의 다른 탭 기능**: 숨겨진 탭 안 알림, 탭 닫을 때 삭제 확정(6단계 U13).
- **새 패키지**: 없음(`pubspec.yaml` 불변).
- service role 키를 클라이언트·`app/.env*` 에 넣는 것, 새 `.env.*` 파일, `docs/` 명세 파일 수정(`open-questions.md` 추가는 한다), `features.json` 의 `passes`·`steps`·`sprint` 수정.

## 알려진 위험 (평가자가 알아 둘 것)

- **숨겨진 탭이 잠금을 쥐면** 브라우저가 그 탭의 타이머를 늦춘다. 잠금 보유 탭이 한참 숨겨져 있으면 다른 탭이 쓴 대기열 전송이 늦을 수 있다. 이번에는 대기열 변화 알림으로 즉시 보내게 해서 줄이되, 탭 사이 변화 알림이 닿지 않으면 재시도 간격만큼 늦어질 수 있다(Q63). 검사 E2E 의 두 탭은 둘 다 보이는 상태다.
- **웹 drift 의 탭 사이 변화 알림**: 공유 작업자를 쓰면 한 탭의 쓰기가 다른 탭의 `watch` 에 닿는다(0단계 기록: 탭 두 개 동기화 유지). 닿지 않는 구현으로 떨어지면 폴링으로 메운다(23번).
- **메모리 폴백 재현**: 페이지 스크립트만으로는 작업자 안의 저장소 검사를 막지 못할 수 있다(25번). 재현 방법을 찾지 못하면 멈춘다.
- **`navigator.locks` 지원**: 최신 Chromium 계열은 지원하고 보안 컨텍스트(`https` 또는 `localhost`)에서만 쓸 수 있다. 검사는 `http://localhost:8080` 이다.
- **자연 키 교체**: `sort_orders`·`tags` 를 로컬에서 먼저 쓴 뒤 서버의 다른 `id` 행을 받는 경우의 교체(8번)가 보류 대기열 항목과 어긋나지 않는지(대기열은 자연 키로 upsert 하므로 `id` 에 기대지 않는다).

## 커밋 계획

Conventional Commits(CLAUDE.md §5): `타입(3): 요약`(한국어), 제목에 바뀌기 쉬운 숫자 없음, 본문은 빈 줄 + 한 일 목록, 해당하면 마지막 줄 `관련: ITEM-…, Q…`. 끝에 시스템이 정한 공동 작성자 줄. `git push` 는 하지 않는다. 각 커밋은 `flutter analyze`(0)와 `flutter test` 를 통과한 상태. 한 커밋에 여러 타입을 섞지 않는다.

| 순서 | 단계 | 커밋 |
|---|---|---|
| 1 | 1 | `test(3): 앞 스프린트 테스트 이름에 § 번호 달기` (이름 문자열 줄만 바꿈) |
| 2 | 1 | `test(3): 회차 펼치기·3000번 상한 테스트를 두 시간대로 돌림` (`occurrences_test.dart` 만) |
| 3 | 1 | `fix(3): 받은편지함 화면 오류 처리와 로컬 DB 닫기 대기 제한` — 관련: 1T 권장 수정 |
| 4 | 2 | `feat(3): 로컬 DB 나머지 테이블과 스키마 이어받기` + `test(3): …` — 관련: ITEM-100, Q59 |
| 5 | 3 | `feat(3): 원격 대응 전체와 오류 대응` + `test(3): …` — 관련: ITEM-101, 103, Q60, Q64, Q66 |
| 6 | 4 | `feat(3): 쓰기 대기열 종류 확장과 모든 테이블 당겨오기` + `test(3): …` — 관련: ITEM-100, 102, 111 |
| 7 | 5 | `feat(3): version 충돌 처리와 삭제 중복 방지` + `test(3): …` — 관련: ITEM-104~106, Q60 |
| 8 | 6 | `feat(3): 웹 보내기 잠금과 메모리 DB 폴백` + `test(3): …` — 관련: ITEM-110, 111, Q33, Q62, Q63 |
| 9 | 7 | `feat(3): 받은편지함 안내·표시 연결` + `test(3): …` — 관련: Q61 |
| 10 | 8 | `docs(3): progress 기록` |
| — | 수정 | 평가 실패 시 `fix(3): …` 로 나눠 커밋 |

`docs/open-questions.md` 의 Q59 이후는 계약과 별도로 `docs(spec): …` 커밋이다(이 계약 커밋에 섞지 않는다).

## 임시 처리 표시

아래 기준은 임시 처리(Q59~Q64·Q66)에 기대는 부분이 있다. **임시인 부분은 계약대로 구현됐는지만 판정하고, ITEM 통과의 명세 근거로 세지 않으며, 평가 결과 「확인 필요」에 적는다.** 명세 근거가 있는 부분은 정상 판정한다.

| 기준 | 질문 | 명세 근거가 있는 부분 | 임시인 부분 |
|---|---|---|---|
| A12·A13·A35 | Q59 | 00 §2.2 열·키(`sort_orders` 키 포함), §8.2 커서 | `profiles` 로컬 제외, `plan_limits` 키 `plan`·신호 없음, 자연 키 교체 처리 |
| A16 | Q29·Q60 | 00 §8.2-2 `version` 큰 쪽 남기기 | 보류 변경 덧입히기 |
| A18·A21 (다) | Q60 | 00 §5.3 「0행이면 충돌」, 00 §7 「안 보이면 NOT_FOUND」 | 재조회로 충돌/없음을 가르는 방식 |
| A23·A25·A29 | Q60·Q28 | 00 §5.1 「다시 보내도 안전」, 00 §8.3 「RPC 충돌은 다시 보내지 않고 서버 상태 + 안내」, 로컬 사본 지움 | 「이미 목표 상태면 성공·안내 없음」(ID 없는 호출만), 성공 때 로컬 행 맞춤, `VERSION_CONFLICT` 가 `failed` 가 아님(Q28 변경) |
| A26·A28 | — | 00 §8.3 (U3·U2) | 없음 |
| A27 | Q60 | 00 §8.3 (서로 다른 값 충돌 → 서버 값 + 안내) | 「서버 값이 내 값과 같으면 안내 없음」 |
| A30 | Q60 | (삭제 중복 방지는 1T 임시 삭제 안, 명세와 부딪치지 않음) | 충돌 반복 상한 |
| A32 | Q63 | Q33 결정(한 탭만 보냄·이어받기·잠금 없는 탭은 화면·당겨오기만) | 잠금 이름 형식, API 없을 때 동작, 변화 알림 방식 |
| A33·A34 | Q62·Q61 | B-flutter §4.3 (메모리 DB·「오프라인 사용 불가」 표시·온라인 우선처럼) | 바로 보내기·실패 시 되돌림·표시 위치 |
| A17·A20 | Q64·Q66 | 00 §7 표 | E1 호출 이름, 행 지우기 모양 |
| A10·D2 | Q61 | spec §7.1 코드 | 오류·안내 문구와 위치 |

## 검증 기준 (평가자가 실제로 확인할 항목)
> 확인 방식: **자동** = 평가자가 검증 스크립트(`harness/checks/sprint-3.sh`·`sprint-3.mjs`)나 테스트로 판정 / **직접** = 눈으로 읽어 봐야 하는 것. **단위** = `flutter test`(VM)와 Chrome 지정 파일. 서버 SQL 기준은 없다(서버 불변). 웹 E2E 는 `./init.sh --test` 로 띄운 `http://localhost:8080` 에서 Playwright 로 돈다. 대기 제한은 `harness/sync-contract.md` §2 (`SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 5000, `STEP_LIMIT` 20000, 로컬 먼저 3000). 번호 대응은 위 「기준 번호 대응표」.

| # | 기준 (확인 가능한 문장) | 근거 § | 확인 방식 | 유형 | 비고 |
|---|----------------------|-------|----------|------|-----|
| **범위·정적 검사** | | | | | |
| A1 | `git diff 3fb5fed..HEAD --name-only` 에 `supabase/`, `app/lib/core/rules/`(`policies/policies.dart` 제외), `app/lib/dev/`, `app/web/`(`sqlite3.wasm`·`drift_worker.js` 는 `pubspec.lock` 의 drift·sqlite3 버전이 바뀐 경우에만 허용), `app/android/`, `app/integration_test/`, `docs/` 의 명세 파일(`open-questions.md` 제외), `harness/checks/`, `harness/features.json`, `shared-testdata/`, `shared-data/` 가 없다. 있는 것은 `app/lib/{app,data,platform,features/task_list}`, `app/lib/main.dart`, `app/lib/core/rules/policies/policies.dart`, `app/lib/core/errors/`(필요할 때만), `app/test/`, `app/pubspec.lock`(생성 변경만), `docs/open-questions.md`, `harness/progress.md`, `harness/contracts/` 안의 것뿐이다 | 계약(범위), CLAUDE.md §10.2 | 자동 | 정상 | 평가자 스크립트(`harness/checks/`)·사람 커밋(`cd224c0` 의 `CLAUDE.md`·`features.json`·`sync-contract.md`·`progress.md` 순서 표)은 제외 |
| A2 | `flutter analyze` 이슈 0, `flutter test`(VM) 전부 통과·건너뜀 0, `flutter test --platform chrome test/core` 와 `test/data/sync/pull_cursor_test.dart`·drift 를 가져오지 않는 새 순수 Dart 테스트(`error_mapping_test`·`conflict_merge_test`·`conflict_autosave_test`) 전부 통과(drift 메모리 DB 를 쓰는 동기화·원격 테스트는 1T 와 같이 `@TestOn('vm')`), `TZ=America/New_York flutter test test/core` 통과 수가 `TZ` 없는 실행과 같다, `flutter build apk --debug --dart-define-from-file=.env.test` 성공(안드로이드 컴파일 확인용), `flutter build web --dart-define-from-file=.env.test` 성공 | CLAUDE.md §4·§5 | 자동 | 정상 | apk 빌드는 안드로이드 기능 검증이 아니라 조건부 가져오기가 안드로이드 컴파일을 깨지 않는지 보는 것 |
| A3 | **서버 불변**: `git diff 3fb5fed..HEAD -- supabase` 가 비어 있다. 이미 반영한 마이그레이션 파일은 그대로다 | 계약(서버), CLAUDE.md §7.1 | 자동 | 정상 | 서버 변경이 필요했다면 `progress.md` 에 사유와 사람 확인 기록(A3 은 그때 달라짐) |
| A4 | **패키지 불변**: `git diff 3fb5fed..HEAD -- app/pubspec.yaml` 이 비어 있다(새 패키지 0). `.env*` 에 service role 키 모양 0, 새 `.env.*` 파일 0 | 계약 판단 5, CLAUDE.md §7·§8 | 자동 | 실패 | |
| A5 | **플랫폼 분리**: `dart:js_interop`·`dart:html`·`dart:io`·`kIsWeb`·`defaultTargetPlatform`·`package:drift/wasm.dart` 가 `app/lib/platform/` 와 `app/lib/dev/` 밖에 0건이다(`lib/data`·`lib/app`·`lib/features` 포함). 웹 전용 파일은 `lib/platform/**/web/` 에 있다. `rules_purity_test` 가 그대로 통과한다 | CLAUDE.md §3, B-flutter §2 | 자동 | 정상 | `sprint-1T.sh` A31 의 outside_plat 와 같은 기준 |
| A6 | **동기화 코드 시계 주입**: `lib/data/sync/` 에 `DateTime.now(`·`Timer(`·`Future.delayed(`·`sleep(` 직접 호출 0, 엔진 생성자가 `Remote`·`LocalStore`·`Clock`·`Scheduler` 를 받는다. `test/data/sync`·`test/support` 에 `Future.delayed(`·`sleep(`·`pumpAndSettle(const Duration` 0 | CLAUDE.md §3, sync-contract §1.3 | 자동 | 정상 | `sprint-1T.sh` A24 |
| A7 | **정책 값**: `lib/data`·`lib/features`·`lib/platform`·`lib/app` 에 300·500·3000·5000 리터럴 0(주석 제외). 새 시간·크기 값(`localStoreCloseWaitMs`, 충돌 반복 상한, 잠금 점검 간격 등)은 `policies.dart` 에 (새로 정함)·질문 번호 주석과 함께 있고 코드가 그 이름으로 읽는다 | CLAUDE.md §2 | 자동 + 직접 | 정상 | `policy-literals.sh` 후보를 평가자가 하나씩 판단 |
| **앞 스프린트 정리 (사용자 결정 2·3)** | | | | | |
| A8 | **테스트 이름 §**: `flutter test -r json` 전체 실행(VM)에서 이름에 `§` 가 없는 테스트가 **0개**다. 단계 1 의 이름 커밋(`test(3)` 첫 커밋)에서 바뀐 줄은 표 10개의 이름 문자열 줄뿐이다(기대값·본문 줄 diff 0). **표 10개 테스트의 본문은 스프린트 끝까지 그대로**다(같은 파일에 새 테스트를 추가하거나 다른 기존 테스트가 아래 A25 비고처럼 갱신되는 것은 허용) | CLAUDE.md §4, 스프린트 2 평가 권장 수정 | 자동 | 정상 | 표의 4개가 평가자 지적, 6개는 같은 종류 |
| A9 | **시간대 꼬리표**: `occurrences_test.dart` 의 `§5.9.4 반복 돌리기 제한`(5개)·`§5.13.1 Q12 회차 펼치기`(4개) 두 그룹이 `[Asia/Seoul]`·`[America/New_York]` 로 각각 한 번씩 돈다(출력 집계: 두 꼬리표의 통과 수가 같고 각각 이전 단일 실행의 테스트 수 5·4 와 같다). 꼬리표 커밋(`test(3)` 둘째 커밋)의 **공백을 무시한 diff(`git diff -w`)에서 바뀐 줄이 감싸는 줄(`forEachZone` 호출·닫는 괄호·그룹 이름)뿐**이다(기대값 줄 변경 0). 같은 파일의 다른 그룹과 `test/core` 의 다른 파일은 바뀌지 않았다. VM·Chrome·`TZ=America/New_York` 모두 통과 | 스프린트 2 평가 권장 수정, CLAUDE.md §4 | 자동 | 정상 | Chrome 에서 3000번 상한 테스트 통과 |
| A10 | **화면 오류 처리**: 로컬 저장소 가짜가 `createTask`·`deleteTask` 에서 던지거나 `watchInbox`·`watchTasks`·`watchSyncError` 스트림이 오류를 내도 위젯 테스트에서 `tester.takeException()` 이 null 이고 접근성 이름 `저장 오류` 줄이 보인다(화면은 계속 동작). 웹 E2E 에서도 페이지 예외 0 | 1T 권장 수정 1, criteria.md §1 | 자동 | 실패 | 임시 문구는 Q61 |
| A11 | **`close()` 대기 제한**: 열기가 끝나지 않는 가짜에서 `DriftLocalStore.close()` 가 가짜 시계를 `localStoreCloseWaitMs` **− 1ms** 돌린 시점에는 끝나지 않고, 상한까지 돌리면 끝난다. 정상 열기 후 닫기·열기 실패 후 닫기는 전과 같고 `local_store_close_test.dart` 4개가 그대로 통과한다 | 1T 권장 수정 2 | 단위 | 예외 | 상한 값은 `policies.dart` |
| **로컬 DB·당겨오기 (ITEM-100, 111 일부)** | | | | | |
| A12 | 로컬 DB 에 00 §2.2 의 11개 테이블이 있고(`profiles` 제외, Q59), 각 테이블의 열 이름·널 허용이 서버 마이그레이션 `…0001_tables.sql` 과 같다(`PRAGMA table_info` 대조, 테스트가 열 목록을 00 §2.2 에서 옮겨 적는다). `plan_limits` 의 키가 `plan`(`id` 없음)이다. `sort_orders` 는 (`view_key`, `task_id`), `tags` 는 소문자 이름의 유일 인덱스가 있다 | 00 §2.1~§2.2, Q22 | 단위 | 정상 | 공통 6열 + 테이블별 열 |
| A13 | **당겨오기 14개**: 가짜 원격에 각 테이블 행을 넣고 당겨오면 로컬에 같은 행이 생긴다. 테이블마다 커서가 따로 저장되고(14개 키) 서로 영향이 없다. 한 테이블의 읽기가 실패하면 어느 테이블도 로컬·커서가 바뀌지 않는다(기존 규칙). 쪽 크기 경계에서 `plan_limits` 도 키 `plan` 으로 이어 읽는다. **같은 (`view_key`, `task_id`) 를 로컬에서 먼저 쓰고 서버의 다른 `id` 행을 당겨와도 로컬에 1행이다**(`tags` 는 같은 소문자 이름, `user_settings`·`entitlements` 는 한 행) | 00 §8.2-1~2, 00 §2.2 키, Q31 | 단위 | 정상 | 기존 pull_* 테스트 그대로 통과 |
| A14 | **묘비**: `deletions` 의 `table_name` 이 위 11개 중 어느 것이어도 `row_id` 로 로컬 행이 사라진다(테이블별 케이스). 로컬에 없는 행·모르는 테이블 이름은 넘긴다 | 00 §8.2-3, §2.2 | 단위 | 정상 | U7 확장 |
| A15 | **스키마 이어받기**: 버전 1 로컬 DB(`lists`·`tasks` 행, 대기열 항목, 커서가 든 파일)를 새 코드로 열면 그 행·항목·커서가 그대로 있고 새 테이블이 생겼다 | B-flutter §4.3 | 단위 | 예외 | 테스트가 버전 1 파일을 원시 SQL 로 만들어 연다 |
| A16 | **같은 행 두 번 받기·겹침**: 새 테이블에서도 `version` 큰 쪽만 남고(U5), 커밋 순서와 `changed_at` 순서가 달라도 겹침 시간 안의 행을 놓치지 않는다(U6). 보류 중인 내 수정이 있는 행은 서버 행이 와도 내가 바꾼 필드가 로컬에 남는다(덧입히기, Q60) | 00 §8.2-2, sync-contract U5·U6 | 단위 | 정상 | 1T 의 U5~U7 테스트 그대로 통과 + 새 테이블 케이스 |
| **원격 대응·오류 (ITEM-101, 103)** | | | | | |
| A17 | **00 §7 줄 대응**: 위 「00 §7 줄 대응표」의 「이번 범위」가 「함」인 모든 줄에 대응하는 `Remote`/인증 호출이 있고, 가짜 HTTP 를 통해 요청 모양(메서드·경로·헤더·본문 키)이 단정된다. 표의 줄 목록을 테스트가 코드 안에 그대로 옮겨 적고 돈 줄 수를 단정한다. 「미룸」·「해당 없음」 줄은 호출이 없어도 된다(미룸은 ITEM-101 근거에서 뺀다). `GET/PATCH /settings` 의 수정 응답 행이 로컬 행에 반영된다 | 00 §7, B-flutter §2 data/remote | 단위 | 정상 | 평가자가 00 §7 표와 줄 단위로 대조. 행 지우기 모양은 Q66 임시 |
| A18 | **요청 모양**: 일반 넣기는 `on_conflict=id` + `Prefer: resolution=ignore-duplicates`, 본문에 `user_id` 없음. 버전 조건 수정은 `PATCH …?id=eq.<id>&version=eq.<기대>` + `Prefer: return=representation` 이고 본문에 `version`·`changed_at` 이 없다(서버 트리거가 올림). 읽기는 `changed_at` 조건과 키 열 이어 읽기를 쓴다. 0행 수정 뒤 재조회가 행을 보이면 충돌(서버 행 포함), 안 보이면 `NOT_FOUND`. **`sort_orders` 여러 행은 요청 한 번**으로 나가고 `on_conflict=user_id,view_key,task_id` + `Prefer: resolution=merge-duplicates`, 본문에 `id` 가 없다 | 00 §5.3, §7, §2.1, §2.2 | 단위 | 정상 | Q59·Q60 (0행 구분은 임시) |
| A19 | **RPC 인자 이름 일치**: `Remote` 의 R1~R15 호출이 쓰는 함수 이름·인자 이름이 `supabase/migrations/*.sql` 의 `create or replace function public.<이름>(…)` 선언 중 **나중에 덮어쓴 것까지 합친 최신 정의**(R1 은 `20261109120013_r1_next_none_completed_at.sql`, R10 은 `20261111100001_r10_pro_skips_t6.sql`)와 같다(평가자 스크립트가 마이그레이션에서 인자를 읽어 코드와 대조). R12 는 `rename_tag`·`delete_tag` 둘. **반복 R1 의 본문 키 경로 `p_repeat_result.completedInstance.id` 도 마이그레이션의 멱등 검사 경로와 대조한다** | 00 §5.2, §7 | 자동 | 정상 | 인자가 추가·누락·오타면 실패 |
| A20 | **E1**: 인터페이스에 탈퇴 호출이 있고 호출 모양이 테스트에 있다. 서버 함수가 없으므로 실제 호출은 하지 않는다. 함수 이름이 임시임이 Q64 에 있다 | 00 §7 `DELETE /me`, ITEM-037(스프린트 9) | 단위 + 직접 | 예외 | |
| A21 | **오류 대응 표**: 가짜 서버 오류로 (가) 15개 코드 문자열(spec §7.1 12개 + `EMAIL_TAKEN` + `INVALID_CREDENTIALS` + `CANNOT_DELETE_INBOX`)이 각각 `ErrorCode` 로, (나) `LIMIT_EXCEEDED` 의 `details` 에서 `limit`·`attempted`, (다) 남의 할 일 수정 → `NOT_FOUND`, (라) 인증 SDK 오류: `invalid_credentials`→`INVALID_CREDENTIALS`, `user_already_exists`·`email_exists`→`EMAIL_TAKEN`, 429·`over_request_rate_limit`→`RATE_LIMITED`, (마) 네트워크 끊김은 코드 없음·재시도 대상이다. 모르는 문자열은 코드 없음 | 00 §7 오류 대응, 00 §6, spec §7.1 | 단위 | 정상 | `permanentErrorCodes` 값 불변. 평가자가 검사용 프로젝트에서 다른 계정 토큰으로 남의 할 일을 버전 조건 수정하면 0행인지 확인(전제) |
| **쓰기 대기열 (ITEM-102)** | | | | | |
| A22 | **RPC 도 로컬 먼저**: 오프라인(가짜 원격이 네트워크 오류)에서 RPC 로컬 효과(완료 사본 행 넣기 + 원본 바꾸기)를 쓰면 원격 호출 전에 로컬 DB 에 그 행이 있고 대기열에 RPC 항목 1건(이름·인자·행 ID·기대 version)이 있다. 연결이 되면 대기열이 **순서대로**(앞 항목이 막히면 뒤도 안 나감) 보낸다 | 00 §5.1, B-flutter §4.3 | 단위 | 정상 | 가짜 시계로 재시도 |
| A23 | **멱등 재전송**: (가) 가짜 원격이 첫 호출을 처리하고 응답은 유실(네트워크 오류)시킨 뒤 같은 항목을 다시 보내도, 가짜 서버의 완료 사본은 1행이고(완료 사본 ID 로 멱등) 클라이언트 대기열은 비며 `failed` 가 없다. **대기열이 보낸 R1 본문의 `p_repeat_result.completedInstance.id` 가 로컬 완료 사본 행의 `id` 와 같다**고 단정한다(서버 멱등이 이 키 경로에만 걸린다). (나) ID 가 없는 호출(R4, 반복이 아닌 R1)의 재전송이 `VERSION_CONFLICT` 로 와도 서버 행이 이미 목표 상태면 성공으로 끝나고 **로컬 행이 서버 행과 같아진다**(`completed_at`·`version` 포함). 반복 할 일의 R1 은 `status` 로 판단하지 않는다 | 00 §5.1, §8.1 | 단위 | 예외 | (나)는 Q60 임시 처리, ITEM-102 통과의 명세 근거로 세지 않음. 평가자가 R1 을 같은 완료 사본 ID 로 두 번 불러 사본이 1행인지 서버에서 확인(전제) |
| A24 | **같은 행 연속 수정**: 같은 행을 보류 중에 두 번 고치면 앞 항목 성공 후 뒤 항목이 서버 version 으로 올려져 둘 다 반영되고 충돌·`failed` 가 없다 | 00 §8.1 | 단위 | 정상 | |
| A25 | **영구 오류 분류 유지**: 400·403·404·422(+ 코드 문자열)는 항목을 `failed` 로 표시하고 같은 행의 뒤 항목도 `failed`, 다른 행은 계속 보낸다. 일시 오류(네트워크·5xx·429·401 반복)는 남기고 멈춘다. 이 동작은 새 항목 종류에서도 같다. 단 `update_row`·`rpc` 의 `VERSION_CONFLICT` 는 `failed` 가 아니라 단계 5 의 충돌 처리로 간다(`insert_task` 의 409 `VERSION_CONFLICT` 는 기존대로 `failed`) | Q28 | 단위 | 실패 | `write_queue_errors_test.dart` 에서 **바뀌는 것은 테스트 하나뿐**: `§8.1 Q28 실패한 trash_tasks 는 보류가 아니라서 …`(409 `VERSION_CONFLICT` 를 받은 `trash_tasks`)가 새 동작(Q60)으로 갱신되고 이름에 Q60 이 붙는다. `(409, 'VERSION_CONFLICT')` insert 케이스와 나머지 줄은 그대로. Q60 임시 |
| **충돌 처리 (ITEM-104, 105, 106)** | | | | | |
| A26 | **U3 다른 필드**: 기기 1 은 `title` '가'→'나', 기기 2(서버) 는 `priority` 0→3 으로 먼저 바꿨다. 기기 1 의 수정이 충돌하면 결과가 `title='나'`, `priority=3`, 서버 version 에서 새 수정이 나가 서버·로컬이 같다. 안내 이벤트 없음 | 00 §8.3, sync-contract U3 | 단위 | 정상 | 가짜 원격·가짜 시계 |
| A27 | **U1 같은 필드**: 둘 다 `priority` 를 고쳤다(내 0→1, 서버 0→3). 충돌 뒤 로컬·서버 모두 `priority=3`(서버 값)이고 「다른 기기에서 바뀜」 안내 이벤트가 정확히 1번 난다. **충돌 뒤 가짜 원격의 수정 호출이 더 나가지 않는다**(서버 값을 두는 갈래에서 다시 보내지 않음). 서버 값이 내 값과 같으면(내 0→3, 서버 0→3) 안내 없이 끝난다 | 00 §8.3, sync-contract U1 | 단위 | 정상 | 「서버 값이 내 값과 같으면 안내 없음」 갈래는 Q60 임시라 통과 근거로 세지 않음(근거는 서로 다른 값 충돌만) |
| A28 | **U2 자동 저장**: 다른 기기가 `title` 을 'B'로 바꾼 사이 내가 `autosave` 로 'C'를 쳤다. 충돌 뒤 로컬·서버 모두 'C', 안내 없음. 같은 수정이 `autosave` 가 아니면 서버 값 'B' + 안내(U1). `content` 도 같다 | 00 §8.3 「자동 저장 중인 제목·본문은 예외」, sync-contract U2 | 단위 | 정상 | |
| A29 | **U4 RPC 충돌**: 다른 기기가 이미 완료한 반복 할 일을 내가 R1 로 완료(기대 version 이 낡음)하면 `VERSION_CONFLICT`(서버 행 포함)이 온다. 클라이언트는 **다시 보내지 않고**(가짜 원격의 호출 횟수 1) 로컬을 서버 행으로 바꾸고 안내 이벤트 1번, 대기열 항목은 지워지며 `failed` 없음. **충돌 뒤 로컬에 내가 먼저 넣은 완료 사본 행이 0개이고 원본 행은 서버 행과 같다.** 서버 행이 이미 내가 요청한 목표 상태(ID 가 없는 호출의 재전송)이면 안내 없이 끝난다 | 00 §8.3, sync-contract U4 | 단위 | 정상 | 「이미 목표 상태면 성공·안내 없음」 갈래는 Q60 임시라 통과 근거로 세지 않음(근거는 낡은 version → 다시 보내지 않고 서버 행 + 안내 1회 + 로컬 사본 제거) |
| A30 | **삭제 중복 방지·충돌 반복 상한**: 같은 행에 `deleteTask` 를 두 번 불러도(같은 DB 를 공유하는 두 엔진이 번갈아 불러도) 대기열의 `trash_tasks` 는 1건이고 이미 `deleted_at` 이 켜진 행에는 넣지 않는다. 충돌이 상한 횟수를 넘게 반복되면 `failed` `VERSION_CONFLICT` 로 끝나고 무한 반복하지 않는다 | Q33 (1), 00 §8.3 | 단위 | 예외 | 반복 상한은 Q60 임시 |
| **웹: 탭 두 개 보내기 잠금 (Q33)** | | | | | |
| A31 | **같은 브라우저 컨텍스트의 탭 두 개 E2E** (`harness/checks/sprint-3.mjs`; **1T 평가자 E2E 와 다른 점: 1T·S1~S5 는 컨텍스트를 나눠 열어 잠금 관리자도 따로라 이번 기능과 무관했지만, 이번은 컨텍스트 하나에 탭 둘이다**). 같은 계정 로그인 상태의 탭 P·Q: (가) `navigator.locks.query()` 에 이름 `todo-send-queue:<사용자 ID>` 의 보유 1·대기 1, 한 탭만 접근성 이름 `동기화 보내기 담당 탭`이고 다른 탭은 `동기화 보내기 대기 탭`. (나) 대기 탭에서 할 일을 추가하면 서버에 `SYNC_SIGNAL_LIMIT_MS` 안에 나타나고, **대기 탭의 `page.on('request')` 에 `/rest/v1` 쓰기(POST·PATCH·`rpc`) 요청 0건, 담당 탭이 그 항목을 정확히 1번 보낸다.** 두 탭 화면에 모두 나타난다. (다) 같은 항목을 **두 탭에서 거의 동시에 삭제** 눌러도 어느 탭에도 `동기화 오류` 줄이 없고 서버 행은 `deleted_at` 이 켜졌으며 컨텍스트 전체에서 그 ID 의 `trash_tasks` 요청이 정확히 1번이다. (라) **담당 탭의 REST 를 `page.route` 로 막은** 채 다른 탭에서 추가하면, 기다리는 동안 서버에 없다(무효 검사). 담당 탭을 **닫으면**(`page.close()` 가 끝난 시각부터 잼) `SYNC_PULL_LIMIT_MS` 안에 남은 탭이 이어받아 서버에 올리고 `동기화 오류` 가 없다. (마) 위 전 구간 페이지 예외 0. **(바) 다른 컨텍스트에서 추가한 할 일이 대기 탭 화면에도 `SYNC_SIGNAL_LIMIT_MS` 안에 나타난다**(잠금 없는 탭은 화면·당겨오기만) | 00 §8.1, B-flutter §4.3, Q33 결정 | 자동 | 정상 | 담당 탭 판별은 `navigator.locks.query()` 의 보유 정보와 접근성 노드 둘 다. (다)는 두 탭의 삭제 버튼을 먼저 잡아 둔 뒤 동시에 누르고, 한쪽 버튼이 누르기 전에 사라져 두 번째 누름이 들어가지 않으면 새 항목으로 다시 한다(3번 안에 두 누름이 모두 들어가지 않으면 확인 불가). `trash_tasks` 요청이 2번 나가면 `failed` 가 없어도 A31 실패(계약이 Q33 결정보다 엄격하게 건 기준). 숨겨진 탭 한계는 이 검사 범위 밖 |
| A32 | **보내기 권한 단위 테스트**: 같은 `LocalStore` 를 공유하는 두 엔진(= 탭 둘)과 가짜 잠금 중재자: 권한 없는 엔진은 로컬 쓰기와 당겨오기는 하지만 가짜 원격의 쓰기 호출이 0번이다. 권한 있는 엔진이 상대가 넣은 대기열 항목도 보낸다. 권한 엔진을 닫으면(권한 놓기) 다른 엔진이 얻어 남은 항목을 보낸다. 기본 구현은 늘 권한 있음. 잠금 이름 형식이 `todo-send-queue:<사용자 ID>` 이고 사용자가 다르면 이름이 다르다. 세션을 닫으면 잠금을 놓는다 | Q33, Q63 | 단위 | 정상 | 웹 구현 자체는 A31 이 판정. 이름 형식·API 없을 때는 Q63 임시 |
| **웹: 메모리 DB 폴백 (ITEM-110)** | | | | | |
| A33 | **단위**: 저장소가 비영속(`isPersistent` false)이면 (가) 표시 노드 `오프라인 사용 불가` 가 있고 영속이면 없다. (나) 쓰기 직후 곧바로 보낸다(재시도 대기 없음, 가짜 원격 호출이 가짜 시계를 돌리지 않고 일어남). (다) 보내기가 실패하면 항목이 대기열에서 사라지고 넣은 행은 로컬에서 지워지며 바꾼 행은 서버 행으로 복원되고 「저장 못 함」 안내 이벤트가 난다. (라) 잠금을 걸지 않는다 | B-flutter §4.3, Q62 | 단위 | 정상 | (나)(다)는 Q62 임시, 임시 문구·모양은 Q61 |
| A34 | **E2E**: **앱 쪽 강제 스위치·`dart-define` 없이 브라우저 기능을 막는 것만으로** 메모리 폴백이 일어난 컨텍스트로 앱을 열면 로그인 뒤 `오프라인 사용 불가` 표시가 보이고, 할 일을 추가하면 서버에 `SYNC_SIGNAL_LIMIT_MS` 안에 저장된다(REST 확인). 새로고침하면 로컬 데이터는 없지만 서버 데이터가 다시 나타난다. 막지 않은 일반 컨텍스트에서는 표시가 없다. 페이지 예외 0. 막는 방법: 구현자가 단계 6 의 25번에서 실제로 폴백을 일으킨다고 확인해 `progress.md` 에 적은 방법 하나 + 평가자가 스스로 고른 방법 하나(페이지 스크립트만으로 막는 것은 작업자 안에 닿지 않으므로 `Worker` 생성자 차단·`drift_worker.js` 요청 차단 등) | B-flutter §4.3 | 자동 | 정상 | **브라우저 기능 차단으로 재현하지 못하면 구현자는 멈추고 사람에게 알리며, 단위 테스트 A33 만으로 ITEM-110 을 통과시키지 않는다** |
| **웹: 당겨오는 때·구독 (ITEM-111)** | | | | | |
| A35 | **단위**: 가짜 원격·가짜 시계로 (가) 시작: 구독 + 당겨오기 + 대기열 전송, (나) 숨김: 구독 해제(이후 신호 무시), (다) 다시 보임: 구독 + 당겨오기 + 전송, (라) 화면 진입 당겨오기, (마) 내 쓰기 성공 뒤 당겨오기, (바) 네트워크 복구 때 전송 + 당겨오기, (사) 구독이 (재)연결되면 당겨오기. 구독하는 테이블 집합 = 당겨오는 14개 중 서버 publication 에 있는 13개(`plan_limits` 제외, `deletions` 포함)이고 신호를 모으는 창은 `signalCollectMs` | 00 §8.1, Q31 | 단위 | 정상 | 정확한 집합은 코드의 상수와 마이그레이션 publication 목록 대조. `plan_limits` 제외는 Q59 임시 |
| A36 | **E2E**: 탭이 숨겨진 동안(`document.visibilityState` 를 hidden 으로 바꾸고 `visibilitychange` 를 보냄) 실시간 채널이 떠난 것이 WebSocket 프레임(`phx_leave`)으로 보이고, 숨김 동안 다른 컨텍스트에서 추가한 할 일은 이 탭 화면에 나타나지 않는다. 다시 보이게 하면 `SYNC_PULL_LIMIT_MS` 안에 나타난다. 로그인 직후 한 번은 구독(`phx_join`)이 보인다 | 00 §8.1 | 자동 | 정상 | 평가자가 프레임 수집 방식을 정함 |
| **기록·회귀** | | | | | |
| A37 | **회귀**(옛 A42): `harness/checks/run-all.sh` exit 0. 브라우저를 띄우는 모든 검사(스프린트 0·1T·sync-acceptance·sprint-3.mjs)에서 **페이지 예외 0건**. S1~S5 와 U5~U7 이 그대로 통과한다(컨텍스트를 나눈 기존 E2E 는 잠금과 무관하게 같은 시간 안에 통과). 대기 제한(5000·5000·20000·3000)을 지킨다 | criteria.md §1, sync-contract §1·§2 | 자동 | 정상 | 아래 「회귀 확인」의 의도된 변경은 평가자 스크립트 갱신 몫 |
| A38 | **명세 추적**(옛 A43): 이번 스프린트 §(00 §2.2·§5.1~5.3·§7·§8.1~§8.3, B-flutter §4.3)의 예시·표·경계값이 「명세 추적」 표의 테스트에 있고, 새 테스트 이름에 모두 `§`(또는 `00 §`·`B §`)가 있다 | CLAUDE.md §4 | 자동 + 직접 | 정상 | 평가자가 줄 단위 대조 |
| A39 | **기록**(옛 A44): 커밋 제목이 Conventional Commits 형식(`타입(3): 요약`, 숫자 없음, 한국어), `progress.md` 에 스프린트 3 기록(메모리 폴백을 일으킨 브라우저 차단 방법, 임시 처리 목록, 못 한 것, 3B 로 넘긴 것), `open-questions.md` 에 Q59~Q64·Q66, 「고치기 전 실패를 확인했다」고 적은 곳은 그 로그가 `artifacts/sprint-3-<주제>-<번호>.log`(덮어써지지 않는 이름)로 있다 | CLAUDE.md §5·§9 | 자동 + 직접 | 정상 | |
| A40 | **임시 처리 구현 확인**(새로): 위 「임시 처리 표시」 표의 「임시인 부분」이 계약 문장대로 구현됐다(단위 테스트 또는 코드 읽기). 이 기준은 구현 여부만 보고 ITEM 통과의 명세 근거로 세지 않는다. 임시 갈래마다 코드에 질문 번호 주석이 있다 | CLAUDE.md §9 | 자동 + 직접 | 정상 | 평가 결과 「확인 필요」에 임시 처리 값을 적음 |
| D1 | **직접 — 충돌 병합 읽기**: `conflict.dart` 를 읽고 00 §8.3 문장(「내가 바꾼 필드가 서버에서 바뀌지 않았으면 내 값 다시 적용 / 같은 필드면 서버 값 + 안내 / 자동 저장 예외 / RPC 는 다시 보내지 않고 안내만」)과 갈래마다 대조한다. 같은 분기를 복사한 곳이 없다. Q60 임시 처리에 질문 번호 주석이 있다 | 00 §8.3 | 직접 | 정상 | |
| D2 | **직접 — 임시 화면**: 받은편지함의 안내 줄·오류 줄·`오프라인 사용 불가` 표시가 폭 390·800·1280 에서 깨지지 않는다(오버플로·잘림 없음). 문구가 Q61 에 임시로 적혀 있다 | criteria.md §2, Q61 | 직접 | 디자인 | 정식 디자인은 4단계 |

## 명세 추적
> 이번 스프린트 § 의 예시·표·경계값과 그것을 덮을 단위 테스트. 값은 명세에서 그대로 가져온다. 테스트 파일 이름은 예정이고 구현 중 바뀌면 `progress.md` 에 적는다.

| § | 예시·표·경계값 | 테스트 파일(예정) | 정책 값이면 `policies.dart` 상수 |
|---|---|---|---|
| 00 §2.2 | 11개 테이블의 열 이름·널 허용(공통 6열 + 테이블별), `plan_limits` 키 `plan`, `profiles` 없음. **키: `sort_orders` = (`user_id`, `view_key`, `task_id`), `tags` = (`user_id`, 소문자 이름), `user_settings`·`entitlements` = 사용자당 한 행**, 로컬 키와 어긋날 때(같은 자연 키·다른 `id`) 교체 | `test/data/local/local_tables_test.dart`, `pull_tables_test.dart` | — |
| 00 §8.2-1 | 테이블별 커서 14개, 서로 독립 | `test/data/sync/pull_tables_test.dart` | `pullOverlapMs`(기존) |
| 00 §8.2-2 | 겹침 5초, 같은 행 두 번 → `version` 큰 쪽(새 테이블 포함), 쪽 크기 경계 | `pull_overlap_test.dart`·`pull_version_test.dart`(기존) + `pull_tables_test.dart` | `pullPageSize`(기존) |
| 00 §8.2-3 | 묘비: 11개 테이블 각각 | `pull_deletions_test.dart`(확장) | — |
| 00 §7 표 | 서버를 부르는 줄마다 요청 모양, 줄 수 단정 (위 대응표) | `test/data/remote/remote_table_test.dart` | — |
| 00 §5.2 R1~R15 | 함수·인자 이름·R1 본문 키 경로(마이그레이션 대조는 `sprint-3.sh`) | `test/data/remote/remote_rpc_test.dart` | — |
| 00 §5.3 | 일반 수정 `version` 조건 PATCH, 0행 → 재조회로 충돌/없음, 수동 정렬 한 요청 upsert | `test/data/remote/remote_update_test.dart` | — |
| 00 §7 오류 대응·00 §6·spec §7.1 | 12+3 코드, `limit`/`attempted`, NOT_FOUND, 인증 3종 | `test/data/remote/error_mapping_test.dart` | — |
| 00 §5.1 | 로컬 먼저, 순서, 멱등 재전송(R1 본문 키 = 로컬 사본 `id`), 대기열 영속(재시작) | `test/data/sync/rpc_queue_test.dart` | — |
| 00 §8.1 쓰기 | 연속 수정 순서, 영구/일시 오류 분류 유지(새 종류) | `write_queue_update_test.dart`·`write_queue_errors_test.dart`(기존, 하나 갱신) | `syncRetryIntervalMs`(기존) |
| 00 §8.3 U3 | 제목 '가'→'나' vs 서버 우선순위 0→3 → 제목 '나'·우선순위 3, 안내 없음 | `test/data/sync/conflict_merge_test.dart` | 충돌 반복 상한 |
| 00 §8.3 U1 | 내 우선순위 0→1 vs 서버 0→3 → 3 + 안내 1회, 다시 보내지 않음. 내 0→3 vs 서버 0→3 → 안내 없음 (Q60) | `conflict_merge_test.dart` | — |
| 00 §8.3 U2 | `autosave` 제목 'C' vs 서버 'B' → 'C' 안내 없음. `autosave` 아니면 'B' + 안내 | `conflict_autosave_test.dart` | — |
| 00 §8.3 U4 | R1 기대 version 낡음 → 다시 보내지 않음(원격 호출 1회), 로컬은 서버 행·완료 사본 0, 안내 1회, 항목 삭제. 이미 목표 상태면 안내 없음·로컬 행 서버 행으로 | `conflict_rpc_test.dart` | — |
| Q33 | 삭제 중복 방지, 두 엔진 공유 DB, 권한 있는 쪽만 보냄, 권한 이어받기, 잠금 이름 | `send_lock_test.dart`·`trash_dedupe_test.dart` | — |
| B-flutter §4.3 | 메모리 DB 모드: 표시·바로 보내기·실패 되돌리기·잠금 없음 | `memory_mode_test.dart` | 재시도/되돌림 관련 상수 |
| 00 §8.1 당겨오는 때·실시간 구독 | 시작·숨김·보임·화면 진입·내 쓰기 뒤·복구·재연결, 구독 테이블 집합 13개 | `sync_lifecycle_test.dart`(기존 확장)·`subscription_tables_test.dart` | `signalCollectMs`(기존) |
| 1T 권장 수정 1·2 | 화면 오류 줄, `close()` 대기 상한(상한 −1ms) | `inbox_screen_test.dart`·`local_store_close_test.dart` | `localStoreCloseWaitMs` |
| 스프린트 2 평가 권장 수정 | 테스트 이름 §(10개), 회차 펼치기·3000번 두 시간대 | 위 표의 파일들, `occurrences_test.dart` | — |
| sync-contract U1~U4 | 위 행들 + `sprint-3.sh`·`sprint-3.mjs` | — | — |

## 동기화 영향
- 이번 스프린트에서 쓰는 테이블/열 (00 §2 와 같은가): **같다.** 서버는 그대로이고 로컬 DB 만 00 §2.2 의 나머지 11개 테이블로 넓힌다(열은 서버 마이그레이션과 1:1 대조, A12). `profiles` 는 로컬에 두지 않는다(Q59). 명세에 없는 필드·테이블을 더하지 않는다.
- 이번 스프린트에 시작하는 `harness/sync-contract.md` 시나리오: **U1~U4**(단위, A26~A29). A1~A3(안드로이드)는 시작이 3B 다. 이미 통과한 S1~S5·U5~U7 은 회귀. 거기에 계약이 더하는 **탭 두 개 E2E**(A31, Q33 결정).
- 명세에 없거나 모순인 것 (`docs/open-questions.md`, **Q59~Q64, Q66**, 임시 처리로 진행; Q65 는 3B):
  - **Q59** 로컬 테이블 범위·키: `profiles` 제외, `plan_limits`·`entitlements` 읽기 사본, **`sort_orders`·`tags`·`user_settings`·`entitlements` 의 자연 키와 로컬 키가 어긋날 때의 교체**.
  - **Q60** 충돌 처리의 빈 곳: `base` 비교 기준, 같은 값이면 안내 없음, 일반 수정 0행의 충돌/없음 구분, 이미 목표 상태면 성공(ID 없는 호출만, 성공 때 로컬 행 맞춤, 충돌 때 로컬 사본 지움), 당겨오기 덧입히기, `VERSION_CONFLICT` 가 `failed` 가 아님(Q28 변경), 반복 상한.
  - **Q61** 이번 임시 화면: 안내·오류 줄·`오프라인 사용 불가` 표시의 위치·문구(수정 대화상자는 3B).
  - **Q62** 메모리 DB 모드의 「온라인 우선」: 바로 보내기, 실패 시 로컬 되돌리고 안내.
  - **Q63** 웹 보내기 잠금: 이름 형식, `navigator.locks` 없을 때, 숨겨진 탭 지연, 메모리 모드 제외.
  - **Q64** E1 탈퇴 호출 이름·방식(서버 함수는 스프린트 9).
  - **Q66** 목록 그룹 지우기 호출 모양(00 §7 에 「쓰기」만 있음).
- 이미 열려 있는 것 중 걸리는 것: **Q28**(→ Q60 으로 일부 변경), **Q29**(덧입히기 확장), **Q31**(웹 해결, 안드로이드는 3B), **Q56**(6단계로), **Q22**(`plan_limits` 키), **Q17**(4단계 전). **Q51**(반복 알림 「오늘부터」)은 스프린트 5 라 다루지 않는다.

## 회귀 확인
- `harness/checks/run-all.sh` 로 이전 스프린트(0, 1, 1T, 2)와 `sync-acceptance.mjs` 를 다시 실행합니다. 새 `sprint-3.sh`·`sprint-3.mjs` 가 들어가면 함께 돕니다.
- **criteria.md §1**: `run-all.sh` exit 0, 어느 E2E 에서도 페이지 예외 1건이라도 나면 실패. 새 코드가 던지는 오류(대기열·충돌·잠금·메모리 모드)가 잡히지 않는 예외로 번지면 A37 실패다.
- 이번 변경으로 영향받을 수 있는 기존 기능과 **의도된 변경(평가자 스크립트 갱신 몫)**:
  1. **평가자가 갱신할 스크립트**: `sprint-1T.sh` A31 — 이번 스프린트는 `pubspec.yaml` 불변이라 영향이 없지만, 3B 가 `workmanager`·`integration_test` 를 허용 목록에 넣고 금지 목록에서 **`connectivity_plus` 를 빼야** 한다(CLAUDE.md §8 에 허락됨, `cd224c0`). `sprint-2.sh` A42 — 작업 폴더의 `pubspec.yaml` 을 스프린트 2 기준 커밋과 비교하므로 3B 에서 새 패키지가 들어오면 걸린다. 둘 다 이번에는 평가자가 미리 고쳐 두어도 된다.
  2. **`sprint-1T.sh` A24·A11·A31 outside_plat**: `lib/data/sync` 시계·타이머 직접 호출 0, 300·500·3000·5000 리터럴 0, 플랫폼 분기는 `lib/platform/` 안뿐 — 이번 새 코드도 그대로 지킨다(웹 잠금은 `lib/platform/send_lock/web/`, 메모리 감지는 `lib/platform/local_db/web/`).
  3. **`sprint-2.sh`·`sprint-1T.sh` 의 고정 수**: 두 스크립트를 `927|944|1098|260|301|171|177` 로 grep 해 본 결과 **고정 테스트 수 단정은 없었다**(스프린트 2 의 A1 은 `a9689c6..<끝>` 범위 고정). 스프린트 2 검사(`sprint-2.sh`)의 A8·A43 에서 보는 시간대별 통과 수는 「서울 = 뉴욕」 비교라서 단계 1 의 꼬리표 두 그룹이 같은 수로 늘어도 유지된다.
  4. **`sync-acceptance.mjs`/`sprint-1T.mjs`**: 컨텍스트를 나눠 연 브라우저라 보내기 잠금과 무관하다. 조작이 정확한 이름 일치(`exact`)라 안내·표시 노드가 늘어도 그대로일 것으로 본다(평가자가 실행으로 확인). 모든 탭이 이제 잠금을 요청하므로 로그인 직후 대기열 전송 시작이 한 번의 잠금 획득을 거친다(S1·S2 시간으로 확인).
  5. **1T 의 `trash_tasks` 영구 오류 분류**: `VERSION_CONFLICT` 가 `failed` 에서 충돌 처리로 바뀐다. `write_queue_errors_test.dart` 의 해당 테스트 **하나**(`§8.1 Q28 실패한 trash_tasks 는 보류가 아니라서 …`)만 새 동작으로 갱신하고 이름에 Q60 을 단다(A25 비고). `inbox_screen_test.dart` 의 기존 본문은 안내 줄이 늘어도 바꿀 일이 생기지 않아야 하며, 바꾸게 되면 `progress.md` 에 적는다.
  6. **`lib/dev`·`sprint-0-web.mjs`**: 화면 변경 없음 → 그대로.
  7. **로컬 DB 파일**: 스키마 버전이 오르므로 1T 에서 쓰던 브라우저 저장소로 열어도 이어서 열린다(A15). 문제가 나면 `sprint-0-web.mjs` A8/A11f 가 먼저 잡는다.
  8. **`sprint-3-android.sh`**: 이번에 쓰지 않는다(3B). `run-all.sh` 는 `sprint-*` 를 모두 돌리므로 3B 에서 이 스크립트가 들어올 때 `SKIP` 한 줄 + exit 0 이어야 하고 `SKIP` 은 통과 근거가 아니다.

## 평가자 확인 절차 (스크립트 이름)
- `harness/checks/sprint-3.sh` (정적·단위·범위): A1~A9, A11~A25, A26~A30(단위 실행), A32·A33·A35, A38~A40. 마이그레이션 함수 인자와 `Remote` RPC 인자 대조(A19), `flutter test -r json` 으로 § 없는 이름 0(A8), 꼬리표별 통과 수(A9).
- `harness/checks/sprint-3.mjs` (웹 E2E, `./init.sh --test` 앱): A10(웹 부분)·A31·A34·A36 + 페이지 예외 0. `PASS|FAIL <id> … (<ms>ms)` 한 줄씩, 제한값은 sync-contract §2, 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6 `purge_tasks(p_skip_trash)` 로 지운다.
- 직접: D1·D2. 스크립트 파일은 평가자가 쓴다(생성자는 만들지 않는다). 안드로이드 스크립트는 3B.

## 서버 변경 필요 여부
**필요 없다**(위 판단 7). 반영할 마이그레이션 파일 이름도 없다. 구현 중 필요해지면 멈추고 사람에게 알린다: 새 파일 이름만 정하고(`supabase/migrations/20261118…_<이름>.sql`), 생성자는 `db-push-test.sh` 승인 흐름(guard → 사람 확인 → 검사용 프로젝트 반영 → `db-test-remote.sh`)으로만 반영한다. 이미 반영한 마이그레이션은 고치지 않는다.

## 3B 계약으로 넘길 것

3B(ITEM-107~109, sync-contract A1~A3)는 **3 이 통과한 뒤 바로** 한다. 3B 계약을 쓸 때 아래를 이어받는다(평가자 1회차 차단 1~3·R6 과 H2·H3·H4 결정의 내용을 버리지 않고 모았다).

1. **범위와 산출물**: 옛 단계 8~9 — 안드로이드 SQLite 를 앱 본체와 백그라운드가 함께 열 때의 WAL·busy timeout(`DriftNativeOptions.setup`, 값은 `policies.dart`), `workmanager` 주기 당겨오기(고유 이름 `sync-periodic-pull`, `lib/platform/background_sync/{…, android/…}` 조건부 내보내기라 웹 빌드가 `workmanager` 를 가져오지 않음, 별도 isolate 에서 Supabase 를 같은 환경 값으로 초기화·저장된 세션 복원·그 사용자 DB 로 당겨오기 + 대기열 보내기 한 번), 앱을 껐다 켜도 대기열(새 항목 종류 `update_row`·`rpc` 에서도), `app/integration_test/`, **임시 수정 UI**(행마다 `{제목} 수정` 버튼 → 칸 `제목 수정`·버튼 `저장` 대화상자 → 엔진 `updateTask`, 오류 처리는 이번 단계 1 의 3번과 같이, Q61), `connectivity_plus`(`lib/platform/connectivity/` 안에서만, 안드로이드 복구 감지), 새 패키지 `workmanager`·`integration_test`(이름·버전은 `progress.md`). 이번 스프린트가 3B 에 넘기는 엔진 쪽 기반: `updateTask`·안내 이벤트·`LocalStore` 확장·보내기 권한 기본 구현(늘 권한 있음).
2. **평가자 차단 1 — ITEM-109(주기 작업) 판정**: 앱을 열면 「앞으로 올 때 당겨오기」가 돌아서 주기 작업이 아무것도 안 해도 그 할 일이 화면에 보인다. 그래서 (가) 앱을 뒤로 보내고 웹에서 추가 → `adb` 로 `sync-periodic-pull` 강제 실행, 작업이 끝난 것을 logcat 으로 확인 → **네트워크를 끊은 뒤** 앱을 연다 → 그 할 일이 화면에 있다(끊긴 상태라 앞으로 올 때 당겨오기로는 올 수 없다). (나) **프로세스가 죽은 상태**(`am kill`, 주기 작업 등록은 남음)에서 같은 절차 → 화면에 있다(저장된 세션 복원과 DB 열기가 본체 없이 되는지). (다) 주기 작업 뒤 네트워크를 잇고 앱에서 제목을 고치면 서버에 올라간다 — 로그인 화면으로 돌아가지 않는다(본체와 백그라운드가 같은 갱신 토큰을 따로 갱신해 세션이 깨지지 않는지). (라) logcat 에 `SQLITE_BUSY`·`database is locked`·잡히지 않은 예외 0. 갱신 토큰 경합은 3B 의 「알려진 위험」에도 적는다.
3. **평가자 차단 2 — A38·A39(옛, 오프라인 편집·껐다 켜기) 재는 시작점**: 에뮬레이터는 비행기 모드를 풀어도 OS 가 다시 연결되는 데 몇 초가 걸리고 이것은 앱 동작이 아니다. 「네트워크를 잇는다 → `SYNC_PULL_LIMIT_MS` 안」은 「**기기가 검사용 프로젝트 주소에 실제로 닿는 것을 스크립트가 확인한 시각부터** `SYNC_PULL_LIMIT_MS` 안」으로 쓴다. 「서버 값은 그대로다」는 없음 확인이므로 `SYNC_SIGNAL_LIMIT_MS` 끝까지 기다린 뒤 판정한다(sync-contract §2). 또 플러그인 없이는 00 §8.1 안드로이드 「네트워크 복구」 때 당겨오기가 **보류 중인 쓰기가 있을 때만**(재시도 타이머 → 내 쓰기 뒤 당겨오기) 성립한다. `connectivity_plus` 를 쓰면(허락됨) 이 한계가 풀린다. 어느 쪽이든 3B 계약의 해당 기준 비고와 Q65 에 적고, 「보류 쓰기가 없는 복구」는 평가자가 시간을 재서 기록만 한다(통과 근거 아님, 플러그인 없이 갈 때).
4. **평가자 차단 3 — 판정 수단과 `integration_test` 실행 방법**: (가) 평가자는 생성자의 테스트 코드를 판정에 다시 쓰지 않는다. 옛 A38~A40 은 평가자의 안드로이드 스크립트(3B 이름, 제안 `sprint-3B-android.sh`)가 설치된 디버그 앱(`flutter build apk --debug --dart-define-from-file=.env.test`)을 `adb`(uiautomator 접근성 이름, `input`)로 직접 조작해 판정한다(스프린트 0 방식, 그래서 영어 자판이 필요하다). 필요한 접근성 이름(`{제목} 수정`·`제목 수정`·`저장`·로그인 3종·`동기화 오류`)이 안드로이드 uiautomator 에서도 `content-desc` 로 보여야 한다. (나) `integration_test` 는 생성자 산출물로 따로 확인한다. **실행 명령을 계약에 적고**, `PHASE` 사이에 앱 데이터(로컬 DB·대기열·세션)가 남는 실행 방법을 구현자가 먼저 확인해 적는다. `flutter test integration_test` 는 끝날 때 앱을 지우는 것으로 알려져 있어(평가자 미확인) 「끊고 고침 → 강제 종료 → 다시 엶」을 여러 `PHASE` 로 나누는 설계가 성립하지 않을 수 있다. 성립하지 않으면 각 `PHASE` 를 혼자 끝나는 시나리오로 줄이고 그 범위를 기준에 적는다.
5. **H3 `connectivity_plus` 쓰는 쪽은 3B**(이 계약 판단 3). 쓰면 Q31 의 안드로이드 부분과 Q65 (3)이 풀린다. 평가자는 `sprint-1T.sh` 금지 목록에서 `connectivity_plus` 를 뺀다(회귀 확인 1).
6. **H2 확인 결과(평가자 1회차 실행)**: `adb`·`emulator` 있음, AVD `Pixel_6a_API_35` 있음, 가속 사용 가능. 평가자가 화면 없이(`-no-window`) 띄워 부팅을 확인하고 껐다(API 35, 앱 패키지 설치돼 있음, `/data` 여유 3.4G, `cmd connectivity airplane-mode`·`cmd jobscheduler run`·`run-as` 사용 가능). **평소에는 떠 있지 않다.** 선택된 자판 subtype 이 영어인지 **확인하지 못했다** — 3B 시작 전에 사람이 에뮬레이터 디스크 여유와 영어 자판을 준비·확인한다.
7. **3B 의 알려진 위험(R6 포함)**: 호스트 여유 공간(지금 12Gi, 스프린트 0 통과 때는 21GB, 디버그 apk 약 190MB), 별도 isolate 의 Supabase 초기화와 SQLite 동시 접근(`SQLITE_BUSY`), 갱신 토큰 경합, 배터리 최적화·제조사 정책으로 주기 작업 지연(검사는 `adb` 강제 실행), 웹 번들에 `workmanager` 가 들어가지 않는지(`flutter build web`).
8. **옛 기준 문장 보존**(3B 계약이 새 번호로 다시 쓴다): 옛 A37 백그라운드 진입점 단위(세션 있음 → 당겨오기 + 대기열 보내기 한 번·구독 안 함 / 세션 없음 → 아무것도 안 함 / 오류 → 예외로 번지지 않고 다음 주기), 등록 이름 `sync-periodic-pull`, 웹 빌드에 코드 미포함. 옛 A41 `app/integration_test/` 가 있고 ITEM-107~109 를 단계별(`PHASE`)로 돌릴 수 있다, 접근성 이름만으로 조작. ITEM-107: 비행기 모드에서 제목 수정 → 로컬에 바로 보임(로컬 먼저 3000ms 안)·서버 값 그대로·끊긴 동안 웹 수정·복구 뒤 내 수정이 서버에 올라가고 웹 수정이 기기에 보임. ITEM-108: 끊고 고침 → 완전 종료(`am force-stop`) → 다시 엶 → 고친 값이 로컬에 있고 복구 뒤 서버에 올라감. 안드로이드 쪽 새 질문은 Q65 이어서 적는다.
9. **(평가자 P5 반영, generator 2026-11-17)** 임시 수정 UI 가 들어오면 웹에서도 U1(같은 필드 충돌 → `동기화 안내` 줄에 「다른 기기에서 바뀜」)을 E2E 로 볼 수 있다 — 3B 기준에 웹 E2E 한 줄을 넣는다. 「회귀 확인」 1 의 `sprint-2.sh` A42 갱신(작업 폴더 `pubspec.yaml` 을 스프린트 2 기준 커밋과 비교)도 5번과 같이 3B 검수 때 한다. 이번에 엔진에는 이미 `updateTask`(autosave 인자 포함)·안내 이벤트·`동기화 안내` 줄이 있다.

## 평가자 수정 요청
- 1회차(2026-11-17): 차단 10건 + 권장 R1~R6. 내용은 맨 아래 「평가자 검토」 1회차. 2회차 반영은 맨 위 「1회차 수정 요청 반영표」.

## 협상 기록 (최대 2회)
| 회차 | 요청 | 반영 |
|------|-----|-----|
| 1 | 평가자 1회차: 차단 10건 + 권장 R1~R6 (아래 「평가자 검토」) | 2회차 행에 반영 |
| 2 | (generator 2026-11-17) 사람 결정 H1(3A/3B 나눔)·H3(`connectivity_plus` 허락, 쓰는 쪽 3B)·H4(임시 수정 UI 3B 쪽)·H5(Q56 6단계) 반영. 안드로이드 차단 1~3·R6 은 「3B 계약으로 넘길 것」으로 이관. 차단 4·5·6·7·8·9·10 과 R1~R5 는 맨 위 반영표대로 이번 계약에 반영(이견 없음). 기준 번호: A1~A36 유지, 옛 A42~A44 → A37~A39, 새 A40 | **승인**(evaluator 2회차, 2026-11-17). 차단 없음. 해석 6건·권장 P1~P5 는 「평가자 검토」 2회차 |

## 평가자 검토

### 1회차 (evaluator, 2026-11-17, HEAD `05b7c81`) — 수정 요청

- **실제로 돈 모델: Fable 5.2 (`claude-fable-5-2`).** 에이전트 정의의 Opus 가 아니다.
- 대상 12개(ITEM-100~111)의 `steps` 는 모두 A 기준에 대응 줄이 있다(100 → A12·A13, 101 → A17~A20, 102 → A22·A23, 103 → A21, 104 → A26·A27, 105 → A28, 106 → A29, 107 → A38, 108 → A39, 109 → A40, 110 → A33·A34, 111 → A35·A36). 아래는 승인 전에 고쳐야 하는 것이다.
- 이번 검토에서 실행으로 확인한 것 (로그 `harness/checks/artifacts/sprint-3-contract-*`):
  - `flutter test -r json`(VM, HEAD `05b7c81`): 보이는 테스트 1098개 전부 통과·건너뜀 0, **이름에 `§` 가 없는 것 정확히 10개**이고 단계 1 표의 10줄(파일·줄 번호·이름)과 같다. 스프린트 2 평가의 「4개」는 평가자가 적게 센 것이다. `occurrences_test.dart` 의 두 그룹은 지금 꼬리표 없이 5개·4개가 한 번씩 돈다(A9 의 비교 기준값).
  - 안드로이드: `adb`·`emulator` 있음, AVD `Pixel_6a_API_35` 있음, 가속 사용 가능. 평가자가 화면 없이(`-no-window`) 띄워 부팅을 확인하고 다시 껐다(API 35, 앱 패키지 설치돼 있음, `/data` 여유 3.4G, `cmd connectivity airplane-mode`·`cmd jobscheduler run`·`run-as` 사용 가능). **평소에는 떠 있지 않다.** 선택된 자판 subtype 해시가 `en_US` 의 값과 달라 **영어 자판인지 확인하지 못했다**(H2 그대로 사람 확인 필요). 호스트 여유 공간은 **12Gi** 로, 스프린트 0 이 통과한 때(21GB)보다 적다.
  - 서버 불변 주장: 맞다. R1 은 완료 사본 ID 가 이미 있으면 `lock_task`(version 검사)보다 먼저 저장된 결과를 돌려주고, R4 는 `VERSION_CONFLICT` 의 `detail` 에 현재 행(`to_jsonb(t)`)을 담는다. publication 은 `plan_limits` 를 뺀 14개라 A35 의 13개(= 당겨오는 14개 − `plan_limits`, `profiles` 는 당겨오지 않음)와 맞다. 단 **판단 7 의 인용이 틀렸다**: 지금 유효한 `set_task_status` 정의는 `…0010` 이 아니라 그것을 덮어쓴 **`20261109120013_r1_next_none_completed_at.sql`** 이다(멱등 검사는 거기에도 그대로 있다). 인용을 고친다. 또 이 멱등은 **`p_repeat_result.completedInstance.id` 가 있을 때만** 걸린다(반복이 아닌 R1 은 재전송이 `VERSION_CONFLICT` 가 된다).

**Q33 의 로컬 중복 방지·「이미 목표 상태면 성공」에 대한 판단**

- generator 의 진단은 맞다. 잠금은 **보내기**를 한 탭으로 줄일 뿐이고, 두 탭이 각각 `deleteTask` 를 부르면 공유 대기열에 `trash_tasks` 가 두 건 들어가 두 번째가 `VERSION_CONFLICT` 가 된다. 로컬 중복 방지(단계 21)는 1T 임시 삭제 안의 동작이고 spec·00 과 부딪치는 곳이 없다(삭제 정식 동작은 6단계가 §8.5 로 바꾼다).
- 「`VERSION_CONFLICT` 인데 서버 행이 이미 목표 상태면 성공」은 00 §8.3 의 문장에는 없는 갈래다. 다만 00 §5.1 이 「대기열이 같은 요청을 다시 보내도 안전하다」를 약속했고, 이 경우 보여 줄 「다른 서버 상태」가 없어 「다른 기기에서 바뀜」 안내는 사실과 다르다. **충돌로 보지 않는다고 판단한다. 단 아래 조건을 계약에 적어야 한다**(차단 4). Q60 (4) 임시 처리이므로 ITEM-106·U4 의 통과 근거로는 세지 않는다(지금 A29 비고 그대로).
- A31 (다)의 「그 ID 의 `trash_tasks` 요청이 정확히 1번」은 Q33 결정(「`failed` 가 생기지 않는다」)보다 엄격하다. 계약이 스스로 건 기준이므로 2번이 나가면 `failed` 가 없어도 A31 실패로 판정한다.

**차단 (고쳐야 승인)**

1. **A40 은 주기 작업이 당겨온 것인지 가려내지 못한다 (ITEM-109, 단계 32).** 앱을 열면 「앞으로 올 때 당겨오기」(00 §8.1)가 돌아서, 주기 작업이 아무것도 안 해도 그 할 일이 화면에 보인다. 고칠 문구: 「(가) 앱을 뒤로 보내고 웹에서 추가 → `adb` 로 `sync-periodic-pull` 강제 실행, 작업이 끝난 것을 logcat 으로 확인 → **네트워크를 끊은 뒤** 앱을 연다 → 그 할 일이 화면에 있다(끊긴 상태라 앞으로 올 때 당겨오기로는 올 수 없다). (나) **프로세스가 죽은 상태**(`am kill`, 주기 작업 등록은 남음)에서 같은 절차 → 화면에 있다(저장된 세션 복원과 DB 열기가 본체 없이 되는지). (다) 주기 작업 뒤 네트워크를 잇고 앱에서 제목을 고치면 서버에 올라간다 — 로그인 화면으로 돌아가지 않는다(본체와 백그라운드가 같은 갱신 토큰을 따로 갱신해 세션이 깨지지 않는지). (라) logcat 에 `SQLITE_BUSY`·`database is locked`·잡히지 않은 예외 0.」 갱신 토큰 경합은 「알려진 위험」에도 적는다.
2. **A38·A39 의 재는 시작점이 없다.** 에뮬레이터는 비행기 모드를 풀어도 OS 가 다시 연결되는 데 몇 초가 걸리고 이것은 앱 동작이 아니다. 「네트워크를 잇는다 → `SYNC_PULL_LIMIT_MS` 안」을 「**기기가 검사용 프로젝트 주소에 실제로 닿는 것을 스크립트가 확인한 시각부터** `SYNC_PULL_LIMIT_MS` 안」으로 고친다. 「서버 값은 그대로다」는 없음 확인이므로 `SYNC_SIGNAL_LIMIT_MS` 끝까지 기다린 뒤 판정한다고 적는다(sync-contract §2). 또 H3 기본안(플러그인 없음)에서는 00 §8.1 안드로이드 「네트워크 복구」 때 당겨오기가 **보류 중인 쓰기가 있을 때만**(재시도 타이머 → 내 쓰기 뒤 당겨오기) 성립한다. 이 점을 A38 비고와 Q65 에 적고, 「보류 쓰기가 없는 복구」는 평가자가 시간을 재서 기록만 한다(통과 근거 아님)고 적는다.
3. **A38~A40 의 판정 수단과 A41 의 실행 방법이 정해지지 않았다 (단계 34).** (가) 평가자는 생성자의 테스트 코드를 판정에 다시 쓰지 않는다. A38~A40 은 **평가자의 `sprint-3-android.sh` 가 설치된 디버그 앱(`flutter build apk --debug --dart-define-from-file=.env.test`)을 `adb`(uiautomator 접근성 이름, `input`)로 직접 조작**해 판정한다고 적는다(스프린트 0 방식, 그래서 H2 의 영어 자판이 필요하다). 필요한 접근성 이름(`{제목} 수정`·`제목 수정`·`저장`·로그인 3종·`동기화 오류`)이 안드로이드 uiautomator 에서도 `content-desc` 로 보여야 한다고 A41 에 더한다. (나) A41: `integration_test` 는 생성자 산출물로 따로 확인한다. **실행 명령을 계약에 적고**, `PHASE` 사이에 앱 데이터(로컬 DB·대기열·세션)가 남는 실행 방법을 구현자가 먼저 확인해 적는다. `flutter test integration_test` 는 끝날 때 앱을 지우는 것으로 알고 있는데(평가자 미확인), 그렇다면 「끊고 고침 → 강제 종료 → 다시 엶」을 여러 `PHASE` 로 나누는 설계가 성립하지 않는다. 성립하지 않으면 각 `PHASE` 를 혼자 끝나는 시나리오로 줄이고 그 범위를 A41 에 적는다.
4. **RPC 충돌·「이미 목표 상태」 처리에서 빠진 것 (단계 14·20, A23·A29).** (가) RPC 가 충돌해 다시 보내지 않을 때 **로컬 효과로 먼저 넣은 행(완료 사본 등 서버에 없는 행)을 로컬에서 지운다**가 어디에도 없다. 「서버 상태를 보여 준다」(00 §8.3)면 서버에 없는 사본이 남으면 안 된다. A29 에 「충돌 뒤 로컬의 완료 사본 행 0, 원본은 서버 행과 같다」를 더한다. (나) 「이미 목표 상태면 성공」은 **클라이언트가 만든 ID 가 없는 호출(R4, 반복이 아닌 R1)에만** 적용한다고 단계 20 에 적는다. 반복 할 일은 완료해도 원본 `status` 가 바뀌지 않으므로 「`status` 가 요청한 값」으로 판단하면 안 된다. (다) 성공으로 쳐도 **로컬 행은 서버 행으로 맞춘다**(다른 기기가 먼저 완료했다면 `completed_at`·`version` 이 내 값과 다르다). A23·A29 에 단정으로 넣는다. (라) A23: 가짜 서버가 멱등을 흉내 내는 것만으로는 근거가 약하다. 「대기열이 보낸 R1 본문의 `p_repeat_result.completedInstance.id` 가 로컬 완료 사본 행의 `id` 와 같다」를 단정에 넣는다(서버 멱등이 이 키 경로에만 걸리므로). A19 스크립트도 이 키 경로를 마이그레이션과 대조한다.
5. **`sort_orders` 의 키가 계약과 명세에서 다르다 (단계 8·10 (라), A13·A18, 명세 추적 00 §2.2).** 00 §2.2 는 「키 = (`user_id`, `view_key`, `task_id`)」이고 서버에도 그 유일 제약이 있다. 계약은 「`plan_limits` 말고는 키 = `id`」다. upsert 본문에 클라이언트가 만든 `id` 를 넣으면 겹칠 때 서버 행의 `id` 가 바뀌고(묘비 없음) 다른 기기 로컬에는 옛 `id` 행이 남아 같은 (`view_key`, `task_id`) 가 두 줄이 된다. 정할 것: upsert 요청 모양(`on_conflict=user_id,view_key,task_id` + `Prefer: resolution=merge-duplicates`, 본문에 `id` 를 넣는지), 로컬의 유일 키. 기준을 더한다: 「같은 (`view_key`, `task_id`) 를 로컬에서 먼저 쓰고 서버 행(다른 `id`)을 당겨와도 로컬에 1행이다」, 「여러 행이 **요청 한 번**으로 나간다(00 §5.3)」. 추적 표 00 §2.2 줄에 이 키와 `tags`(이름 소문자 유일), `user_settings`·`entitlements`(사용자당 한 행)를 더하고, 로컬 키와 어긋날 때의 처리를 Q59 에 적는다.
6. **A17 「00 §7 표의 모든 줄」이 무엇을 뜻하는지 정해지지 않았다.** 줄마다 대응 호출과 이번에 하는 범위를 계약에 표로 적는다(평가자가 그 표와 00 §7 을 줄 단위로 맞춘다). 지금 모호한 줄: (가) `POST /auth/*` — 지금 인증 호출은 로그인·세션 갱신뿐이다. 가입·재설정·로그아웃 호출을 이번에 만드는지, 4단계(F1)로 미루고 오류 대응(A21)만 하는지. (나) `GET /me` = `profiles` + `entitlements` 읽기 — `profiles` 를 로컬에 두지 않아도(Q59) 원격 읽기 호출은 있어야 하는지. (다) `GET/PATCH /settings` 메모 「T7 보정 결과는 응답 행으로 확인」 — 수정 응답 행을 로컬에 반영하는 단정. (라) `POST /tasks/{id}/attachments`·`POST /trash/purge` 의 저장소 부분(「만들지 않는 것」)은 행 쓰기·R6 호출까지만임을 줄에 표시. (마) 「읽기」 줄 여러 개가 `fetchChanges(table)` 하나로 모이는 것이면 줄 → (테이블 목록) 대응을 적는다. 미루는 줄은 「미룸(단계)」으로 적고 ITEM-101 근거에서 뺀다.
7. **서로 어긋나는 문장.** (가) A8 「기존 테스트 본문은 스프린트 끝까지 그대로다」 ↔ 회귀 확인 5 「`write_queue_errors_test.dart` 의 `VERSION_CONFLICT` 케이스를 새 동작으로 갱신」 ↔ A25 비고 「그대로 통과」. A8 의 범위를 「표 10개 테스트의 본문」으로 줄이고, A25 비고를 「`VERSION_CONFLICT`(409) 케이스 하나만 Q60 으로 바뀌고 나머지 줄은 그대로」로 고친다(바뀌는 테스트 이름을 적는다). 화면에 버튼이 늘어 `inbox_screen_test` 의 기존 본문을 바꿔야 하면 그것도 여기 적는다. (나) A8 「이름 커밋에서 바뀐 줄은 이름 문자열 줄뿐」 ↔ 커밋 계획 1 이 같은 커밋에 꼬리표 감싸기를 넣는다. 커밋을 둘로 나누거나 A8 을 「10개 이름 줄 + `occurrences_test.dart`(A9)」로 고친다. (다) A9 「기대값 줄 diff 0」 — `forEachZone` 으로 감싸면 들여쓰기가 바뀐다. 「공백을 무시한 diff(`git diff -w`)에서 바뀐 줄이 감싸는 줄뿐」으로 고친다.
8. **임시 처리(Q59~Q65) 표시가 A27·A29 두 곳에만 있다.** 임시 갈래에 기대는 기준이 더 있다: A12·A35(Q59: `profiles` 제외, `plan_limits` 구독 제외), A16 덧입히기·A18 0행 구분·A23 둘째 문장·A25 끝 문장·A30 반복 상한(Q60), A33·A34 의 되돌리기(Q62), A32 의 잠금 이름·API 없을 때(Q63), A20(Q64), A37·A40 의 간격·isolate(Q65), D2(Q61). 「기준 # → 질문 번호 → 명세 근거가 있는 부분 / 임시인 부분」 표를 하나 두고 「임시인 부분은 계약대로 구현됐는지만 판정하고 ITEM 통과의 명세 근거로 세지 않으며 평가 결과 '확인 필요'에 적는다」를 적는다.
9. **A34 의 재현 방법이 듣지 않을 수 있다.** `addInitScript` 는 페이지에만 들어가고 **작업자(Worker) 안에는 닿지 않는다.** drift 는 전용 작업자 안에서 저장소를 살피므로 페이지의 `indexedDB`·`getDirectory`·`SharedWorker` 만 막아서는 메모리로 떨어지지 않을 수 있다. 고칠 문구: 「**브라우저 기능을 막는 것만으로**(앱 쪽 강제 스위치·`dart-define` 없이) 폴백이 일어난다. 막는 방법(예: `Worker` 생성자까지 막기, `drift_worker.js` 요청 차단)은 구현자가 단계 6 에서 실제로 확인한 것을 `progress.md` 에 적고 평가자는 그 방법과 스스로 고른 방법 하나로 돈다. 브라우저 기능 차단으로 재현하지 못하면 멈추고 사람에게 알린다(단위 테스트 A33 만으로 ITEM-110 을 통과시키지 않는다).」
10. **나눌 때의 선이 기준 표에 없다 (판단 1, H1).** 「`sprint` 값만 바꾸면 된다」는 맞지 않다. (가) 기준마다 3A/3B 를 표시한다: 3B = 단계 8, A37~A41, A4 의 `workmanager`·`integration_test`, 「평가자 확인 절차」의 A37 은 3B 로. A2 의 apk 빌드는 어느 쪽인지 적는다. (나) 나누면 **사람이 고칠 파일이 셋**이다: `features.json` ITEM-107~109 의 `sprint`, `progress.md` 순서 표(새 id), **`sync-contract.md` §1.2 의 A1~A3 「시작」**(그대로 `3` 이면 3A 가 criteria.md 「동기화」에서 확인 불가로 떨어진다). H1 줄에 적는다. (다) 판단 7 의 마이그레이션 인용(`…0010` → `…0013`)도 이때 고친다.

**권장 (승인을 막지 않음)**

- R1. A31 에 Q33 결정의 「잠금 없는 탭은 화면·당겨오기만」을 E2E 한 줄로 더한다: 「(바) 다른 컨텍스트에서 추가한 할 일이 **대기 탭** 화면에도 `SYNC_SIGNAL_LIMIT_MS` 안에 나타난다」. 평가자는 A31 을 이렇게 돈다: (다)는 두 탭의 삭제 버튼을 먼저 잡아 둔 뒤 동시에 누르고, 한쪽 버튼이 누르기 전에 사라져 두 번째 누름이 들어가지 않으면 새 항목으로 다시 한다(3번 안에 두 누름이 모두 들어가지 않으면 확인 불가). (라)의 시간은 `page.close()` 가 끝난 시각부터 잰다.
- R2. A11 에 경계를 더한다: 상한 − 1ms 까지는 `close()` 가 끝나지 않는다.
- R3. A27: 충돌 뒤 가짜 원격의 수정 호출이 더 나가지 않는다(서버 값을 두는 갈래에서 다시 보내지 않음)를 단정에 넣는다.
- R4. A1 의 허용 경로에 `app/lib/main.dart` 가 없다. 주기 작업 등록·진입점 때문에 바꿔야 하면 허용 목록에 넣는다. 머리말 9번째 줄의 「바뀌는 곳」에 `app/lib/core/errors/` 가 없는데 A1 에는 있다. 맞춘다.
- R5. Q56 본문은 아직 「3단계 데이터 층에서 정해 채운다」다. H5 가 정해지면 Q56 문구를 6단계로 고친다.
- R6. 「알려진 위험」에 호스트 여유 공간(지금 12Gi, 디버그 apk 약 190MB)을 더한다.

**평가자가 갱신할 기존 스크립트 (계약 「회귀 확인」에 더할 것)**

- `sprint-1T.sh` A31: 허용 패키지에 `workmanager`·`integration_test`(H3 허락 시 금지 목록에서 `connectivity_plus` 빼기). 계약에 있음.
- **`sprint-2.sh` A42**: 작업 폴더의 `pubspec.yaml` 을 스프린트 2 기준 커밋과 비교한다. 새 패키지가 들어오면 걸릴 수 있다. 계약의 목록에 없다 — 더한다.
- `sprint-1T.mjs`·`sync-acceptance.mjs`: 조작이 모두 정확한 이름 일치(`exact`)라 `{제목} 수정` 버튼이 늘어도 그대로일 것으로 본다. 실행으로 확인한다.
- 새로 쓰는 것: `sprint-3.sh`(정적·단위·범위·A19 대조), `sprint-3.mjs`(A10 웹·A31·A34·A36), `sprint-3-android.sh`(`SPRINT3_ANDROID=1`, A38~A41). 이름과 역할은 계약대로 받아들인다. `run-all.sh` 는 `sprint-*` 를 모두 돌리므로 안드로이드 스크립트는 `SKIP` 한 줄 + exit 0 이어야 하고, 그 `SKIP` 은 통과 근거가 아니다.
- 평가자가 계약 밖에서 더 확인할 것(검사용 프로젝트, 사용자 토큰): 다른 계정 토큰으로 남의 할 일을 버전 조건 수정하면 0행인지(A18·A21 (다)의 전제), R1 을 같은 완료 사본 ID 로 두 번 불러 사본이 1행인지(A23 의 전제).

**H1~H5 에 대한 평가자 의견 (정하는 것은 사람)**

- **H1 나누기: 나누기를 권한다 (3A / 3B).** 근거: 안드로이드 기준(A38~A41)에 위 차단 1~3 이 걸려 있고, 에뮬레이터는 뜨지만 자판·여유 공간이 확인되지 않았다. 한 스프린트로 가면 안드로이드 쪽 확인 불가 하나가 웹·단위 전체를 3회 한도 안에서 같이 떨어뜨린다. 나누면 차단 10 (나)의 세 파일을 사람이 고쳐야 한다. 나누지 않기로 하면 H2 를 계약 승인 전에 끝내 두는 편이 맞다.
- **H2 에뮬레이터: 적절하다.** 더할 것: 호스트 여유 공간 확인, 영어 자판 확인(이번 검토에서 확인 못 함). 에뮬레이터를 띄우는 것은 평가자가 할 수 있다.
- **H3 `connectivity_plus`: 허락을 권한다.** 00 §8.1 은 안드로이드 당겨오는 때에 「네트워크 복구」를 적었다. 플러그인 없이는 보류 쓰기가 있을 때만 복구 뒤 당겨오기가 돌고, 없으면 실시간 재연결이나 앞으로 옴을 기다린다(명세의 그 줄이 반만 구현된다). 넣지 않기로 하면 차단 2 의 문구대로 임시(Q65)로 남기고 통과 근거에서 뺀다. 넣으면 CLAUDE.md §8 목록(사람)과 `sprint-1T.sh` 금지 목록(평가자)을 고친다.
- **H4 임시 수정 UI: 포함에 동의한다.** 없으면 A38·A39 를 사용자처럼 조작할 수 없다. Q61 임시이고 4단계가 바꾼다는 것을 `progress.md` 에 남긴다.
- **H5 Q56 을 6단계로: 동의한다.** 변환 어댑터를 이번에 만들지 않으므로 지금 정할 근거가 없다(R5).
- 빠진 것: 나눌 때 사람이 고칠 파일(차단 10 (나))을 H1 에 적는다.

**그대로 받아들인 것**: 서버 불변(A3)과 그 근거, 새 패키지 범위(A4), 플랫폼 분리·웹 전용 코드 위치(A5), 시계 주입(A6), 정책 값(A7), § 없는 이름 10개와 붙일 §(A8, 실행으로 확인), `close()` 대기 상한·화면 오류 처리(A10·A11), 스키마 이어받기(A15), RPC 인자 대조(A19), 충돌 병합 U1~U3(A26~A28), 탭 두 개 E2E 의 틀(A31 — `navigator.locks.query()`·요청 수·`page.route`·탭 닫기 모두 Playwright 로 실행할 수 있다), 구독 범위(A35·A36), 회귀(A42 — criteria.md §1 그대로: `run-all.sh` exit 0, 페이지 예외 1건이라도 실패, 5000·5000·20000·3000), 스크립트 이름 셋. `docs/` 명세 파일을 바꿔야 하는 것은 없다.

### 2회차 검토 (evaluator, 2026-11-17, HEAD `bbaa00d`) — 승인

- **실제로 돈 모델: Fable 5.2 (`claude-fable-5-2`).** 에이전트 정의의 Opus 가 아니다. 1회차와 같은 평가자가 이어서 했다.
- 대상은 9개(ITEM-100~106, 110, 111)다. `features.json` 에서 107~109 가 `3B` 인 것, `sync-contract.md` §1.2 A1~A3 「시작」이 3B 인 것, `progress.md` 순서 표에 `3B` 줄이 있는 것을 파일에서 확인했다(커밋 `cd224c0`). 그래서 criteria.md 「동기화」에서 이번에 해당하는 줄은 U1~U4 + 회귀(S1~S5, U5~U7)다.
- 1회차 검토 본문은 바뀌지 않았다(1회차 커밋과 지금 파일의 해당 구간이 같다).

**1회차 차단·권장이 풀렸는지**

| 1회차 | 판정 | 확인한 곳 |
|---|---|---|
| 차단 1·2·3 (안드로이드) | 3B 로 이관, 내용 보존됨 | 「3B 계약으로 넘길 것」 2·3·4. 무효 검사(끊고 열기)·죽은 프로세스·세션 유지·재는 시작점·평가자 adb 판정·`PHASE` 사이 데이터 유지가 모두 있다 |
| 차단 4 (RPC 충돌) | 풀림 | 단계 14 (가)(나), 단계 20 (가)~(라), A23 (가)(나), A29(완료 사본 0·원본 = 서버 행), A19(키 경로 대조). 반복 R1 은 `status` 로 판단하지 않는다는 문장 있음 |
| 차단 5 (`sort_orders` 키) | 풀림 | 단계 8(자연 키·교체), 단계 10 (라)(요청 한 번, `on_conflict=user_id,view_key,task_id`, 본문에 `id` 없음), A12·A13·A18, 추적 00 §2.2 줄, Q59 (4) |
| 차단 6 (00 §7 대응표) | 풀림 | 대응표 39줄 = 00 §7 표 39줄(줄 순서·이름 대조함). 인증 범위·`GET /me`·`/settings` 응답 행·저장소 부분이 줄에 적혔다. 아래 해석 2·3 과 함께 읽는다 |
| 차단 7 (어긋난 문장) | 풀림 | A8·A9(`git diff -w`)·A25 비고·커밋 계획 1·2. 「바뀌는 기존 테스트는 하나」 주장은 실행으로 확인했다: `app/test` 에서 `trash_tasks` 에 409 `VERSION_CONFLICT` 를 주는 곳은 `write_queue_errors_test.dart` 201행 테스트 하나뿐이다 |
| 차단 8 (임시 표시) | 풀림 | 「임시 처리 표시」 표 11줄 + A40 |
| 차단 9 (A34) | 풀림 | 단계 25·A34: 앱 쪽 스위치 금지, 작업자 한계, 재현 못 하면 멈춤 |
| 차단 10 (나누기) | 풀림 | 사람 결정으로 나눔. 판단 7 인용 `…0013` 으로 고쳐짐 |
| R1~R5 | 반영됨 | A31 (바)·비고, A11(상한 − 1ms), A27(다시 보내지 않음), A1(`main.dart`·`core/errors`), Q56 문구 |
| R6 | 3B 로 이관 | 「3B 계약으로 넘길 것」 7 |

기준 번호 대응표는 맞다: A1~A36 은 1회차와 같은 내용이고, A37(회귀)·A38(명세 추적)·A39(기록)·A40(임시 구현 확인)이 표에 그 번호로 있다. 본문에 옛 번호(A41~A44)를 이번 기준처럼 가리키는 곳은 없다(`sprint-2.sh` 의 A8·A43 은 스프린트 2 것이라고 적혀 있다).

**승인하며 확정하는 해석** (계약 문장이 두 가지로 읽히는 곳. 평가는 이 해석으로 한다. 구현자가 다르게 읽었다면 구현 전에 사람에게 알린다)

1. **`trash_tasks` 항목도 RPC 충돌 처리 대상이다.** 단계 20 끝 문장은 「`update_row`·`rpc` 항목에서만 가로챈다」인데 단계 13 은 `trash_tasks` 를 이름을 유지하는 별도 종류로 두었다. 단계 20 (다)의 R4 목표 상태, A23 (나), A25 비고(바뀌는 테스트가 `trash_tasks` 409)로 보아 뜻은 「`insert_task` 만 기존대로 `failed`, R4 인 `trash_tasks` 는 충돌 처리」다.
2. **00 §7 에서 방식이 「읽기」인데 대응표가 「해당 없음(클라이언트)」로 적은 네 줄**(`GET /tasks/completed`·`abandoned`, `GET /trash`, `GET /calendar/items`, `GET /focus/summary`)은 「`fetchChanges` 로 당겨온 로컬 행으로 덮인다」로 읽는다. 따라서 `fetchChanges('tasks')` 가 완료·포기·삭제 표시 행을 거르지 않고 모두 받아야 한다(걸러 내면 A17 실패). 줄 수 단정(A17)은 「함」 줄만 센다.
3. 대응표 `GET /changes` 줄의 「14개 테이블 + `deletions`」는 **`deletions` 를 포함해 14개**다(단계 9·16·A13 과 같게).
4. **단계 28 (가) 안내 줄은 위젯 테스트로 확인한다**: 엔진 안내 이벤트가 나면 접근성 이름 `동기화 안내` 줄에 「다른 기기에서 바뀜」이 보인다. 이 줄이 A 기준에 따로 없으므로 A38(명세 추적, 00 §8.3 「안내를 띄운다」)과 A40 아래에서 본다. 테스트가 없으면 A38 에서 빠진 줄로 적는다.
5. **A1 의 사람 커밋 제외**는 `cd224c0` 이 바꾼 네 파일의 그 변경분만이다. `features.json`·`sync-contract.md`·`CLAUDE.md` 가 그 밖에서 바뀌면 A1 실패다.
6. 단계 29 의 「A31 이외의 화면 없이 확인한다」는 「`updateTask` 는 이번에 화면에서 부르는 곳이 없고 단위 테스트로만 확인한다」로 읽는다.

**권장·구현 중 확인 (승인을 막지 않음. 평가 결과에는 「권장 수정」 또는 「확인 필요」로 적는다)**

- P1. **RPC 충돌 때 대상 행 말고 로컬 효과로 바꾼 다른 기존 행.** `VERSION_CONFLICT` 의 `details` 는 대상 행 하나뿐이다. 로컬 효과가 다른 기존 행(예: 함께 닫은 하위 할 일)도 바꿨다면, 서버에서 바뀌지 않은 그 행은 당겨오기에 다시 오지 않아 로컬이 어긋난 채 남는다. 이번 테스트의 로컬 효과(사본 넣기 + 원본 바꾸기)에는 없는 경우지만 엔진 진입점은 일반형이다. 바꾼 행을 `fetchRow` 로 다시 읽어 되돌리는 것을 권한다. 하지 않으면 Q60 에 적고 6단계(F8) 계약이 이어받는다.
- P2. **`tags` 자연 키 교체와 보류 중인 넣기.** 로컬에서 먼저 넣은 태그(`id` X)가 서버의 같은 이름 행(`id` Y)으로 교체되면, 대기열에 남은 넣기(`on_conflict=id`)는 서버 유일 제약에 걸리고 §7.1 코드가 없는 409 라 일시 오류로 남아 대기열 머리를 막을 수 있다(Q28 의 알려진 대가). 「알려진 위험」의 문장은 `sort_orders` 에만 맞다. 교체할 때 그 넣기 항목을 지우거나, 하지 않으면 Q59 에 적는다.
- P3. 목록 그룹 지우기(Q66)의 로컬 효과: 로컬 `lists` 의 `group_id` 도 같이 비운다(00 §2.2 메모). 서버가 바꾼 목록 행이 당겨져 오기 전까지 없는 그룹을 가리키지 않게.
- P4. 「평가자 확인 절차」의 `sprint-3.sh` 목록에 A10 의 위젯 테스트 부분이 빠져 있다. 평가자는 A10 위젯 부분도 `sprint-3.sh` 에서 돌린다.
- P5. 3B 계약을 쓸 때: 임시 수정 UI 가 들어오면 웹에서도 U1(같은 필드 충돌 → 안내)을 E2E 로 볼 수 있다. 3B 기준에 웹 E2E 한 줄을 넣는 것을 권한다. 「회귀 확인」 1 의 `sprint-2.sh` A42 갱신도 「3B 계약으로 넘길 것」 5 에 같이 적어 둔다.

**「3B 계약으로 넘길 것」이 이어받기에 충분한가**: 충분하다. 범위·산출물(1), 1회차 차단 1~3 의 문장(2~4), 사람 결정 H2·H3·H4(1·5·6), 위험(7), 옛 기준 문장과 ITEM-107·108 시나리오(8)가 있다. 영어 자판과 호스트 여유 공간은 여전히 확인되지 않은 상태로 적혀 있다(3B 시작 전 사람 몫).

**H3 `connectivity_plus` 와 `sprint-1T.sh` 금지 목록**: 이번 검수에서는 **고치지 않는다.** 이번 스프린트는 `pubspec.yaml` 이 불변(A4)이라 `sprint-1T.sh` A31 과 `sprint-2.sh` A42 가 지금 그대로 통과해야 하고, 금지 목록을 그대로 두면 이번에 패키지가 잘못 들어오는 것도 잡는다. 허용 목록(`workmanager`·`integration_test`·`connectivity_plus`)과 금지 목록 수정은 패키지가 실제로 들어오는 3B 검수 때 평가자가 한다.

**Q66**: 받아들인다. 00 §7 `/list-groups` 는 「쓰기」뿐이고 00 §5.3 은 수정에만 `version` 조건을 요구하므로 조건 없는 행 지우기는 명세와 부딪치지 않는다. 임시 처리이고 표시 표(A17·A20 줄)에 있다.

**확인하지 못한 것**: `cd224c0` 은 계약이 「사람 커밋」이라 적었지만 커밋 꼬리말에 에이전트 공동 작성자 줄이 있다. 누가 만들었는지는 저장소만으로 알 수 없다. 내용(H1·H3 결정 반영)은 오케스트레이터가 전한 사람 결정과 같다.

**평가자 스크립트 계획 (확정)**

- 기존 스크립트: 이번에 **고치는 것 없음.** `sprint-1T.sh`·`sprint-2.sh`·`sprint-1T.mjs`·`sync-acceptance.mjs`·`sprint-0-web.mjs` 는 그대로 돌려 통과해야 한다. 안내·표시 노드가 늘어 조작이 깨지면 원인을 보고 평가 결과에 적는다(검사를 통과시키려고 기준을 느슨하게 고치지 않는다).
- `harness/checks/sprint-3.sh` (정적·단위·범위):
  - A1(해석 5 포함), A3, A4, A5, A6, A7(`policy-literals.sh` 후보 판단은 직접).
  - A2: analyze, VM, Chrome 지정 파일, `TZ=America/New_York`, apk·web 빌드.
  - A8: `flutter test -r json` 의 § 없는 이름 0 + 이름 커밋의 diff. A9: 꼬리표별 통과 수 5·4 + `git diff -w`.
  - A10 위젯 부분, A11~A16, A17·A18·A20·A21, A22~A30, A32, A33, A35: 해당 테스트가 돌았고 통과했는지를 JSON 보고에서 기준별로 집계한다. 테스트 본문의 값이 명세 값인지는 직접 읽는다.
  - A12: 로컬 테이블 열을 마이그레이션 `…0001_tables.sql` 에서 평가자가 따로 읽은 열 목록과 대조. A35: 구독 테이블 상수를 publication 목록과 대조.
  - A19: 마이그레이션의 최신 함수 정의에서 인자 이름을 읽어 `Remote` 호출과 대조, `completedInstance.id` 키 경로 대조.
  - A38(새 테스트 이름의 §), A39(커밋 제목·`progress.md`·로그 파일), A40(질문 번호 주석).
- `harness/checks/sprint-3.mjs` (웹 E2E, `./init.sh --test`):
  - A31 (가)~(바): 컨텍스트 하나에 탭 둘. (다)는 1회차 R1 의 방식(3번 안에 두 누름이 들어가지 않으면 확인 불가).
  - A34: 구현자가 적은 차단 방법 + 평가자가 고른 방법(`Worker` 생성자 차단 또는 `drift_worker.js` 요청 차단).
  - A36: WebSocket 프레임 수집(`phx_join`·`phx_leave`), 숨김 동안 없음 확인은 `SYNC_SIGNAL_LIMIT_MS` 끝까지.
  - A10 웹 부분과 전 구간 페이지 예외 0(`FAIL PE`).
  - **삭제 충돌 안내**(ITEM-106 의 직접 확인이자 D2 의 화면 만들기): 한 탭의 REST 를 막은 채 그 할 일을 평가자가 사용자 토큰 REST 로 고쳐 version 을 올리고, 탭에서 삭제를 누른 뒤 막은 것을 푼다 → 할 일이 되살아나고 `동기화 안내` 줄에 「다른 기기에서 바뀜」이 보이며 `동기화 오류` 줄은 없다. 단계 20 (가)에서 바로 나오는 동작이다. 이것이 확인되지 않으면 ITEM-106 의 `passes` 를 올리지 않는다.
  - 전제 확인(계약 기준은 아님, 검사용 프로젝트·사용자 토큰): 다른 계정 토큰으로 남의 할 일을 버전 조건 수정하면 0행, R1 을 같은 완료 사본 ID 로 두 번 불러 사본 1행. 만들지 못하면 확인 불가로 적는다.
  - 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6 로 지운다.
- 안드로이드 스크립트는 쓰지 않는다(3B).
- 직접: D1(`conflict.dart` 읽기), D2(안내 줄·오류 줄·`오프라인 사용 불가` 표시를 폭 390·800·1280 에서 캡처). 원본 화면 비교는 이번 화면이 임시 줄뿐이라 해당하는 원본 스크린샷이 없으면 확인 불가로 적는다.
