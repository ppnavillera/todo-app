# 스프린트 3 검수 (1회차 실패 → 2회차 통과)

> **최종 판정: 통과 (2회차, 맨 아래 「2회차」 절).** 아래 1회차 기록은 그대로 둔다.

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**. 사용 한도로 한 번 끊겼다가(2026-11-17 시작) 2026-11-20 에 끊긴 곳부터 이어서 마쳤다.
- 대상: ITEM-100~106·110·111 (9개). ITEM-107~109 는 3B 라 대상이 아니다.
- 비교 범위: 계약 제안 때 HEAD `3fb5fed` ~ 생성자의 마지막 스프린트 3 커밋 `b338996` (계약 승인 `4674e79`). 사람 커밋 제외는 `cd224c0` 의 변경분만(해석 5).
- 생성자 자체 점검 로그는 증거로 쓰지 않았다. 아래 수치는 모두 평가자가 직접 돌린 것이다.

## 판정 (1회차): 실패

계약 기준 **A1 실패 1건**(범위 밖 파일 변경)과, 그 때문에 `run-all.sh` 가 종료 코드 1 이 되어 **A37** 도 실패로 적었다(다른 원인 없음). 그 밖의 계약 기준(A2~A36, A38~A40, D1·D2)과 품질 기준은 모두 합격선 이상이다. 필수 수정은 1건이다(아래).

## 정적 검사와 단위 테스트
- `flutter analyze`: 이슈 0 (`artifacts/sprint-3-analyze.log`)
- `flutter test` (VM): PASS 1391 / FAIL 0, 건너뜀 0, 이름에 § 없는 테스트 0 (`artifacts/sprint-3-vm.json`)
- `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart test/data/remote/error_mapping_test.dart test/data/sync/conflict_merge_test.dart test/data/sync/conflict_autosave_test.dart`: PASS 985 / FAIL 0 (`artifacts/sprint-3-chrome.json`)
- `flutter test test/core` 936 = `TZ=America/New_York flutter test test/core` 936 (`artifacts/sprint-3-core-{default,ny}.json`)
- `flutter build apk --debug --dart-define-from-file=.env.test` 성공, `flutter build web --dart-define-from-file=.env.test` 성공 (`artifacts/sprint-3-{apk,web}.log`)
- 정책 값 검사 (`policy-literals.sh`): 후보 82 → 위반 0. 후보는 전부 `lib/core/rules/` 안이고 이번 스프린트에 규칙 코드는 바뀌지 않았다(`policies.dart` 만). 새 상수 `conflictRetryMax=5`·`localStoreCloseWaitMs=5000` 때문에 후보가 늘었을 뿐이며 요일 코드(`'FR': 5`)·종료 유형 5·5분 관문 등 [확인] 값과 우연히 같은 숫자다 (`artifacts/ev3-policy-literals.log`). `lib/data`·`lib/features`·`lib/platform`·`lib/app` 에 300·500·3000·5000 리터럴 0 (A7).

## 명세 추적 대조
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| 00 §2.2 | 11개 테이블 열 이름·널 허용, `plan_limits` 키 `plan`, `profiles` 없음, 자연 키 4종 | `local_tables_test.dart` + 평가자 대조(`sprint-3.sh` A12: `tables.dart` ↔ `…0001_tables.sql` 13개 테이블) | 있음 |
| 00 §2.2 자연 키 교체 | 같은 (`view_key`,`task_id`)·같은 소문자 태그 이름·한 행 테이블 | `pull_tables_test.dart`, `natural_key_queue_test.dart` | 있음 |
| 00 §8.2-1 | 테이블별 커서 14개 | `pull_tables_test.dart` | 있음 |
| 00 §8.2-2 | 겹침 5초, version 큰 쪽(새 테이블 포함), 쪽 크기 경계(`plan_limits` 키 이어 읽기) | `pull_overlap_test`·`pull_version_test`·`pull_tables_test` | 있음 |
| 00 §8.2-3 | 묘비 11개 테이블 | `pull_deletions_test.dart` | 있음 |
| 00 §7 표 | 39줄 그대로 옮김·「함」 33줄 요청 모양·줄 수 단정 | `remote_table_test.dart` (평가자가 00 §7 표 39줄과 순서·이름 대조, A17) | 있음 |
| 00 §5.2 R1~R15 | 함수·인자 이름, R1 키 경로 | `remote_rpc_test.dart` + 평가자 대조(A19: 최신 정의 R1 `…0013`, R10 `…r10_pro_skips_t6`) | 있음 |
| 00 §5.3 | version 조건 PATCH, 0행 재조회 충돌/없음, 정렬 한 요청 upsert(`id` 없음) | `remote_update_test.dart` | 있음 |
| 00 §7 오류·00 §6·spec §7.1 | 15개 코드, `limit`/`attempted`, NOT_FOUND, 인증 3종, 네트워크=코드 없음 | `error_mapping_test.dart`, `auth_errors_test.dart` | 있음 |
| 00 §5.1 | 로컬 먼저, 순서, 멱등 재전송(본문 `completedInstance.id` = 로컬 사본 `id`), 재시작 뒤 대기열 | `rpc_queue_test.dart` | 있음 |
| 00 §8.1 쓰기 | 연속 수정 순서, 영구/일시 분류(새 종류) | `rpc_queue_test.dart`(A24·A25), `write_queue_errors_test.dart` | 있음 (계획 파일 이름 `write_queue_update_test` 대신 `rpc_queue_test` 안 그룹) |
| 00 §8.3 U3 | 제목 가→나 vs 서버 우선순위 0→3 → 나·3, version [1,2], 안내 없음 | `conflict_merge_test`, `conflict_engine_test` | 있음, 값 같음 |
| 00 §8.3 U1 | 내 0→1 vs 서버 0→3 → 3 + 안내 1회 + 수정 호출 1회 / 0→3 vs 0→3 안내 없음(Q60) | 같은 두 파일 | 있음, 값 같음 |
| 00 §8.3 U2 | autosave 'C' vs 서버 'B' → 'C' 안내 없음, 아니면 'B' + 안내, content 도 | `conflict_autosave_test`, `conflict_engine_test` | 있음, 값 같음 |
| 00 §8.3 U4 | R1 기대 version 낡음 → rpc 호출 1회·사본 0·원본 = 서버 행·안내 1회, 30초 뒤에도 재시도 없음 | `conflict_rpc_test.dart` | 있음, 값 같음 |
| 00 §8.3 「안내를 띄운다」 (해석 4) | `동기화 안내` 줄에 「다른 기기에서 바뀜」 | `inbox_notices_test.dart` + E2E DEL | 있음 |
| Q33 | 삭제 중복 방지·두 엔진 공유 DB·권한 있는 쪽만 보냄·이어받기·잠금 이름 | `send_lock_test`, `natural_key_queue_test`(A30) | 있음 |
| B-flutter §4.3 | 메모리 모드 표시·바로 보내기·실패 되돌리기·잠금 없음 | `memory_mode_test`, `inbox_notices_test` | 있음 |
| 00 §8.1 당겨오는 때·구독 | 시작·숨김·보임·화면 진입·내 쓰기 뒤·복구·재연결, 구독 13개 | `subscription_tables_test` (+ A35 평가자 대조) | 있음 |
| 1T 권장 1·2 | 오류 줄, `close()` 상한 − 1ms | `inbox_errors_test`, `local_store_close_test` | 있음 |
| 스프린트 2 권장 | § 없는 이름 10개, 두 시간대 꼬리표 | A8·A9 | 있음 |

빠진 줄: 없음.

## 검증 스크립트 결과
- 이번 스프린트: `harness/checks/sprint-3.sh` → PASS 39 / FAIL 1 (A1) (회귀 실행 `artifacts/run-all-sprint-3.sh.log`. 앞선 `ev3-sprint-3-sh-run3.log` 의 A12·A19 FAIL 은 평가자 파서 잘못(계산 열의 이어진 줄, 테스트 단정 문자열)이었고 고친 스크립트로 PASS)
- `harness/checks/sprint-3.mjs` → PASS 10 / FAIL 0, 페이지 예외 0 (`artifacts/ev3-sprint-3-mjs-run1.log`)
- 회귀 검사: `run-all.sh` → 종료 코드 1, FAIL 은 `sprint-3.sh` A1 하나 (아래 「회귀」)
- `guard.sh`: 통과

## 동기화 (`harness/sync-contract.md`, 이번 스프린트까지 해당하는 줄)
| 수단 | 시나리오 | 결과 | 걸린 시간 / 근거 |
|---|---|---|---|
| E2E | S1~S5 | PASS | S1 1358ms, S2 B 로컬 188ms·A 1500ms, S3 복구 뒤 841ms, S4 C 토큰 0행·프레임에 제목 없음, S5 새로고침 23ms·새 컨텍스트 2ms (`artifacts/run-all-sync-acceptance.mjs.log`) |
| 에뮬레이터 | A1~A3 | 해당 없음 (3B) | sync-contract §1.2 시작 3B |
| 단위 테스트 | U1 | PASS | `conflict_engine_test`·`conflict_merge_test` |
| 단위 테스트 | U2 | PASS | `conflict_autosave_test`·`conflict_engine_test` |
| 단위 테스트 | U3 | PASS | `conflict_merge_test`·`conflict_engine_test` |
| 단위 테스트 | U4 | PASS | `conflict_rpc_test` + 웹 E2E DEL(R4 충돌 → 되살아남·안내) |
| 단위 테스트 | U5~U7 | PASS (회귀) | `pull_version`·`pull_overlap`·`pull_deletions` |
| E2E (계약) | Q33 탭 두 개 | PASS | A31 (가)~(바) |

- 명세 일치: 서버(`supabase/`) 불변. 로컬 13개 테이블의 열 이름·널 허용이 마이그레이션과 같다(A12). RPC 이름·인자가 최신 마이그레이션과 같다(A19). 구독 테이블 13개 = 당겨오는 14개 ∩ publication(A35). 불일치 없음.
- 보안 전제(PRE1): 다른 계정(`TEST_EMAIL_2`) 토큰으로 남의 할 일을 version 조건 수정 → HTTP 200·0행, 다시 조회해도 0행, 서버 값 그대로.

## 원본 화면 비교
| 화면 | 화면 크기 | 원본 파일 | layout | pixel | 크게 다른 영역 |
|---|---|---|---|---|---|
| 받은편지함 안내·오류 줄·「오프라인 사용 불가」 | 390·800·1280 | 확인 불가 — `harness/reference/` 에 README 뿐 | — | — | — |

## 계약 기준
| # | 기준 | 방식 | 결과 | 근거 |
|---|-----|------|------|------|
| A1 | 바뀐 경로가 허용 목록 안 | 자동 | **실패** | `app/lib/features/auth/auth_service.dart` 가 `1de6162`(feat(3) 원격 대응)에서 바뀜 — `AuthFailure` 에 선택 필드 `errorCode` 추가. A1 허용 목록은 `app/lib/features/task_list` 뿐. 나머지 파일·`cd224c0` 제외분·`app/web` 0 은 맞음 |
| A2 | analyze·VM·Chrome·TZ·apk·web | 자동 | 통과 | 위 「정적 검사」. 순수 Dart 세 파일에 `@TestOn('vm')`·drift 가져오기 없음 |
| A3 | 서버 불변 | 자동 | 통과 | `supabase/` 변경 0 |
| A4 | 패키지 불변·비밀값 | 자동 | 통과 | `pubspec.yaml` 변경 0, 새 `.env.*` 0, service role 키 모양 0(값 출력 없이 JWT role 만 확인) |
| A5 | 플랫폼 분리 | 자동 | 통과 | 분기 낱말이 `lib/platform`·`lib/dev` 밖 0. 판정 범위를 「이번에 바뀐 `lib/platform` 파일의 웹 전용 import 줄」로 좁힘: 첫 실행에서 걸린 `connectivity_web.dart` 는 1T 파일(이번 변경 아님), `connectivity.dart`·`local_db.dart` 는 조건부 내보내기 줄뿐이고 import 없음(읽어서 확인). `rules_purity_test` 통과 |
| A6 | 시계 주입 | 자동 | 통과 | `lib/data/sync` 직접 호출 0, 테스트 실제 대기 0, 생성자 4종 주입 |
| A7 | 정책 값 | 자동+직접 | 통과 | 리터럴 0, 새 상수 2개 (새로 정함)·Q60/Q67 주석, 코드가 이름으로 읽음. 잠금 점검 간격은 새 상수 없이 `syncRetryIntervalMs` 재사용(리터럴 아님) |
| A8 | § 없는 이름 0, 이름 커밋 diff | 자동 | 통과 | 1391개 중 0, `0ac895b` 바뀐 줄 −10/+10 모두 이름 줄, 그 뒤 네 파일 변경 0 |
| A9 | 꼬리표 | 자동 | 통과 | VM·Chrome·NY 모두 [Asia/Seoul]·[America/New_York] 각 5·4, `33ae68c` `-w` 바뀐 줄 4개 모두 감싸는 줄 |
| A10 | 화면 오류 처리 | 자동 | 통과 | 위젯 `inbox_errors_test` 5개(throws 2 + 스트림 오류 3, `takeException` null + `저장 오류` 줄), 웹 E2E 전 구간 페이지 예외 0 |
| A11 | `close()` 대기 상한 | 단위 | 통과 | `local_store_close_test` 5개(상한 − 1ms 미완료, 상한에 완료 + 기존 4개) |
| A12 | 로컬 열 = 마이그레이션 | 단위+자동 | 통과 | 평가자 대조 13개 테이블 열·널 허용 같음, `profiles` 없음, `plan_limits` 키 `plan`, 유일 키 4종 |
| A13 | 당겨오기 14개·자연 키 | 단위 | 통과 | `pull_tables_test` 등 56개 |
| A14 | 묘비 11개 | 단위 | 통과 | `pull_deletions_test` 7개 |
| A15 | 스키마 이어받기 | 단위 | 통과 | `local_migration_test` (원시 SQL 버전 1 파일) |
| A16 | version 큰 쪽·겹침·덧입히기 | 단위 | 통과 | 20개. 덧입히기는 Q60 임시 |
| A17 | 00 §7 줄 대응 | 단위+자동 | 통과 | 00 §7 39줄 ↔ 테스트 39줄 순서 같음, 「함」 33, 줄 수 단정 있음, `/settings` 응답 행 반영 테스트 있음 |
| A18 | 요청 모양 | 단위 | 통과 | `remote_update_test` 12개 (0행 구분은 Q60 임시) |
| A19 | RPC 인자 = 마이그레이션 | 자동 | 통과 | 16개 함수 이름·인자·순서와 호출 인자 같음, `completedInstance.id` 경로가 `…0013` 과 테스트 단정 양쪽에 있음 |
| A20 | E1 | 단위+직접 | 통과 | `POST /functions/v1/delete-account` 모양 단정, Q64 에 임시 이름 적힘 |
| A21 | 오류 대응 표 | 단위 | 통과 | 33개. (다)는 PRE1 로 서버 전제도 확인 |
| A22 | RPC 로컬 먼저·순서 | 단위 | 통과 | `rpc_queue_test` 3개 |
| A23 | 멱등 재전송 | 단위 | 통과 | (가) 본문 키 = 로컬 사본 `id` 단정 있음, PRE2 로 서버 멱등 전제 확인(같은 사본 ID 두 번 → 1행). (나)는 Q60 임시라 근거에서 뺌 |
| A24 | 같은 행 연속 수정 | 단위 | 통과 | |
| A25 | 영구 오류 분류 유지 | 단위 | 통과 | 34개. `write_queue_errors_test` 에서 바뀐 테스트는 409 `trash_tasks` 하나(Q60 이름) + import 한 줄 |
| A26 | U3 | 단위 | 통과 | 값 대조함 |
| A27 | U1 | 단위 | 통과 | 수정 호출 1회 단정 있음 |
| A28 | U2 | 단위 | 통과 | |
| A29 | U4 | 단위 | 통과 | 사본 0·원본 = 서버 행 단정 있음 |
| A30 | 삭제 중복·반복 상한 | 단위 | 통과 | 두 엔진 공유 DB 케이스 포함. 상한은 Q60 임시 |
| A31 | 탭 두 개 E2E | 자동 | 통과 | (가) 보유 1·대기 1, 노드 담당 1·대기 1 / (나) 서버 517ms, 대기 탭 쓰기 0건, 담당 탭 넣기 1번, 두 탭에 보임 / (다) 1번째 시도에 두 누름 모두 들어감, `trash_tasks` 1번, 동기화 오류 0, 서버 `deleted_at` / (라) 담당 탭 REST 막고 5000ms 서버에 없음(무효 검사) → 닫은 뒤 236ms 에 남은 탭이 올림, 남은 탭이 담당 노드 / (바) 다른 클라이언트(사용자 토큰 REST, 다른 기기와 같은 경로)가 넣은 할 일이 대기 탭에 1077ms / (마) 페이지 예외 0 |
| A32 | 보내기 권한 단위 | 단위 | 통과 | 8개 |
| A33 | 메모리 모드 단위 | 단위 | 통과 | 13개 (바로 보내기·되돌림은 Q62 임시) |
| A34 | 메모리 폴백 E2E | 자동 | 통과 | 구현자 방법(`drift_worker.js` 요청 중단): 표시 보임, 담당/대기 노드 0, 서버 1341ms, 새로고침 뒤 표시 유지·서버 데이터 다시 보임, IndexedDB `todo_*` 0. 평가자 방법(페이지의 `Worker`·`SharedWorker`·`indexedDB`·`storage.getDirectory` 가림): 같은 결과, 서버 1315ms. 앱 쪽 스위치·`dart-define` 없음 |
| A35 | 구독·당겨오는 때 | 단위+자동 | 통과 | 7개, 구독 13개 = publication ∩ 당겨오는 것, 구독 코드가 `signalTables` 사용 |
| A36 | 숨김 구독 해제 E2E | 자동 | 통과 | 로그인 뒤 `phx_join`(sync-signals), 숨김 뒤 `phx_leave`, 숨긴 동안 5000ms 화면에 없음, 다시 보이면 519ms 에 나타나고 다시 `phx_join` |
| A37 | 회귀 | 자동 | 실패 (A1 때문만) | `run-all.sh` 종료 코드 1. FAIL 줄은 `sprint-3.sh` A1 하나뿐이다. 이전 스크립트(0·0-web·0-android·1·1.mjs·1T·1T.mjs·2·sync-acceptance)는 모두 OK, 브라우저 검사 5개 모두 페이지 예외 0, `sprint-1T.sh` A31·`sprint-2.sh` A42 OK(패키지 불변), S1~S5 대기 제한 안. A1 이 닫히면 따로 고칠 것 없음 |
| A38 | 명세 추적 | 자동+직접 | 통과 | 바뀐 테스트 파일 26개의 436개 모두 §, 위 대조 표 빠진 줄 0 |
| A39 | 기록 | 자동+직접 | 통과 | 범위 커밋 제목 형식 위반 0(제목의 숫자는 스프린트 id `3`·`3B` 뿐), progress 기록(메모리 폴백 방법·임시 목록·남은 문제·3B), Q59~Q64·Q66(+Q67) 있음, 「고치기 전 실패」 주장 0 |
| A40 | 임시 처리 구현 | 자동+직접 | 통과 | 표의 임시 갈래마다 코드·테스트 있음, 질문 번호 주석 있음(Q59·Q60·Q61·Q62·Q63·Q64·Q66·Q67) |
| D1 | `conflict.dart` 읽기 | 직접 | 통과 | 00 §8.3 문장과 갈래 대조: 서버 = base → 내 값 다시 적용 / 서버 ≠ base 이고 ≠ 내 값 → 서버 값 + 안내 / autosave 이고 `title`·`content` → 내 값(안내 없음) / RPC 는 `sync_engine._handleRpcConflict` 에서 다시 보내지 않고 서버 행 + 안내. 「서버 = 내 값 → 안내 없음」은 Q60 주석. 같은 분기를 복사한 곳 없음(`_sendUpdate` 만 부름) |
| D2 | 임시 화면 | 직접 | 통과 | `동기화 안내`(「다른 기기에서 바뀜」)·`동기화 오류`·「오프라인 사용 불가」를 390·800·1280 에서 찍음(`artifacts/sprint-3-d2-{notice,syncerror,offline}-*.png`), 넘침·잘림 없음. `저장 오류` 줄은 브라우저만으로 만들 수 없어 확인 불가(위젯 테스트 있음, `동기화 오류` 줄과 같은 Padding+Text 구조). 문구는 Q61 에 임시로 적힘 |
| 직접 | 삭제 충돌 안내 (ITEM-106) | 직접(스크립트로 재현) | 통과 | 탭 REST 막음 → 사용자 토큰 REST 로 제목 바꿔 version 올림 → 탭에서 삭제(목록에서 사라짐) → 막은 것을 풂 → 3.4초 안에 서버 제목으로 되살아나고 `동기화 안내` 「다른 기기에서 바뀜」, `동기화 오류` 0, 서버 `deleted_at` 없음 |

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 8 | 8 | 「다른 기기에서 바뀜」(00 §8.3)·「오프라인 사용 불가」(B-flutter §4.3) 원문 그대로. U1~U4·Q33 동작이 명세대로. 나머지 문구는 Q61 임시(근거 없음이 아니라 열린 질문) |
| 명세 추적 | 9 | 8 | 위 대조 표 빠진 줄 0, 새 테스트 이름 모두 § |
| 동기화 | 9 | 8 | U1~U4 통과, 회귀 S1~S5·U5~U7 통과, 탭 두 개 E2E 통과, 확인 불가 줄 없음(A1~A3 은 3B) |
| 기능성 | 8 | 7 | 두 탭·메모리 모드·숨김·충돌 되살림을 실제 화면에서 끝까지 수행, 막히는 곳 없음 |
| 제품 완성도 | 7 | 6 | 안내 줄은 다음 안내가 올 때까지 남는 임시 UI(Q61), 수정 UI 는 3B |
| 디자인 품질 | 7 | 6 | 기존 최소 화면과 같은 분위기, 원본 자산 없음 |
| 완성도(craft) | 7 | 6 | 세 폭에서 넘침 없음. 줄 간격이 행마다 조금 다름(안내 줄 2px, 오류 줄 0px) |
| 코드 상태 | 7 | 6 | analyze 0. `// ignore: depend_on_referenced_packages` 로 테스트가 직접 의존이 아닌 `http` 를 가져옴 |

## 필수 수정 (실패 사유)
1. [A1, `app/lib/features/auth/auth_service.dart`] 계약 A1 의 허용 경로 밖 파일을 바꿨다. 재현: `git diff --name-only 3fb5fed..b338996` → `app/lib/features/auth/auth_service.dart` (`1de6162`, `AuthFailure` 에 `final ErrorCode? errorCode` 추가). 기대: A1 「있는 것은 `app/lib/{app,data,platform,features/task_list}` … 뿐」. 이 필드는 `lib/` 어디에서도 읽지 않는다(`grep -rn errorCode app/lib` — 설정하는 곳만 있음). 고치는 방법 둘 중 하나: (가) 필드를 빼고 `SupabaseAuthService` 가 `invalidCredentials` 만 채우던 전처럼 두며 매핑은 `error_mapping.dart` 의 `authErrorCodeOf` 단위 테스트로만 확인(계약 단계 12 (라)는 매핑 한 곳을 요구했지 `AuthFailure` 확장을 요구하지 않았다), 또는 (나) 사람이 A1 허용 목록에 `app/lib/features/auth/auth_service.dart` 를 넣기로 정하면 이 항목은 닫힌다(평가자는 기준을 넓히지 않는다 — 아래 「확인 필요」). 관련: `artifacts/ev3-sprint-3-sh-run3.log` A1 줄.

## 권장 수정
- 1T 의 `lib/platform/connectivity/connectivity_web.dart` 는 웹 전용 파일인데 `web/` 폴더 밖에 있다(이번 계약 판단 6 의 배치 규칙과 다름). 다음에 그 폴더를 건드릴 때 `connectivity/web/` 로 옮긴다.
- 테스트의 `// ignore: depend_on_referenced_packages`(`http` 를 직접 의존 없이 가져옴): `pubspec.yaml` 이 불변이어서 생긴 우회다. 다음 패키지 변경 때 `http` 를 `dev_dependencies` 에 넣고 ignore 를 지운다(사람 허락 필요).
- `rpc_queue_test` A22 의 「앞 항목이 막히면 뒤도 안 나감」 케이스는 뒤 항목으로 `Rpc.setPlan` 을 `tasks/other` 대상으로 넣었다. 동작 확인에는 지장이 없지만 실제로 있을 수 있는 조합(같은 행이 아닌 다른 할 일의 R1 등)으로 바꾸면 읽기 쉽다.
- 안내 줄(`동기화 안내`)이 사라지지 않고 다음 안내가 올 때까지 남는다. 4단계 정식 화면에서 사라지는 때를 정한다(Q61).
- 「저장하지 못했습니다」가 `저장 오류` 줄과 「저장 못 함」 안내 두 곳에 같은 문구로 쓰인다(Q61 임시). 사용자가 둘을 구분할 수 없다.

## 확인 필요 (사람 몫)
- **A1 의 허용 목록**: 계약 단계 12 (라)가 인증 오류 매핑을 「모은다」고 했고 머리말에는 `AuthFailure` 이름·값 불변만 적었다. 화면이 코드를 쓰게 될 4단계 F1 을 내다보고 `features/auth/auth_service.dart` 를 범위에 넣을지는 사람이 정한다. 넣기로 하면 필수 수정 1 은 닫히고, 다른 실패는 없다.
- 임시 처리 값(통과 근거로 세지 않음): Q59(`profiles` 로컬 제외, `plan_limits` 신호 없음, 자연 키 교체·보내기 23505 처리), Q60(`base` 비교, 같은 값 안내 없음, 0행 재조회로 충돌/없음, 이미 목표 상태 성공, 덧입히기, `VERSION_CONFLICT` 가 `failed` 아님, 반복 상한 5), Q61(문구·위치), Q62(메모리 모드 바로 보내기·되돌림, 서버 행 못 받으면 `base`), Q63(잠금 이름 `todo-send-queue:<사용자 ID>`, API 없으면 늘 권한, 대기열 변화 알림 + `syncRetryIntervalMs` 점검), Q64(`delete-account`), Q66(그룹 조건 없는 행 지우기), Q67(닫기 대기 5000ms).
- 계약 밖 추가 작업 P1~P3 (감점 아님): P1 RPC 충돌 때 로컬 효과로 바꾼 다른 행을 `fetchRow` 로 되돌림 — 테스트가 `rowFetches` 에 `child` 가 있는지와 값 복원, 다시 읽기가 끊기면 보류로 남기는 것까지 본다. 00 §8.3 「서버 상태를 보여 준다」와 맞다. P2 태그 자연 키 충돌: 로컬에서 먼저 넣은 행을 서버의 같은 이름 행으로 바꾸고 그 로컬 ID 의 보류 넣기·수정·지우기를 지움, 보내기 23505 는 항목을 지우고 그 테이블 커서를 지워 다시 읽음 — 00 §2.2 「키 = (user_id, 소문자 이름)」과 맞지만 **로컬에서 먼저 한 태그 수정(예: 색)이 조용히 버려진다**. 사람이 받아들일지 Q59 에서 정한다. P3 그룹 지우기 때 로컬 `lists.group_id` 비움 — 00 §2.2 메모와 맞고 테스트가 다른 그룹은 그대로인 것까지 본다.
- 생성자의 「계약과 달리 한 것」 9건 판단: (1) 커밋 묶음 — A39 형식 위반 아님. (2) 메모리 되돌림 `base` 폴백 — Q62 임시. (3) `syncRetryIntervalMs` 재사용 — A7 위반 아님. (4) `isCoordinated` — 허용 경로, 기준 위반 없음. (5) `putRow` `ON CONFLICT(키) DO UPDATE` — 허용 경로, A12·A13 통과. (6) 보내는 중 일시 오류 뒤 재시도 예약이 사라지던 기존 버그 수정(`_forceAgain`) — 허용 경로, 기준 위반 없음(전용 테스트는 이름으로 찾지 못함). (7) `AuthFailure.errorCode` — **A1 위반**. (8) `ignore: depend_on_referenced_packages` — A4 위반 아님(권장). (9) 웹 위젯 테스트 `settle` — 기준 위반 없음.
- ITEM 별 근거 상태(이번에는 판정이 실패라 passes 를 바꾸지 않음): ITEM-100(A12·A13·A14·A15, steps 3개 모두 근거 있음), 101(A17·A18·A19·A20, 「미룸」 부분 제외), 102(A22·A23 (가)·PRE2, steps 「두 번 보내도 사본 하나」 서버 확인), 103(A21·PRE1), 104(A26·A27 + DEL E2E 의 안내), 105(A28), 106(A29 + DEL), 110(A34 두 방법·A33), 111(A35·A36) — 모두 명세 근거가 있는 갈래로 섰다. 임시 갈래에만 기대는 항목은 없다. A1 이 풀리면 9개 모두 올릴 수 있다.
- A31 (바)·A36 의 「다른 컨텍스트에서 추가」는 평가자가 사용자 토큰 REST 넣기로 했다. 대기 탭이 받는 경로(실시간 신호 → 당겨오기)는 다른 브라우저 컨텍스트에서 넣을 때와 같다고 보았다. 다른 브라우저 컨텍스트로 해야 한다고 보면 사람이 알려 준다.

## 회귀
`bash harness/checks/run-all.sh` (`./init.sh --test` 서버, `artifacts/ev3-runall.log`): 종료 코드 **1**.

| 스크립트 | 결과 |
|---|---|
| sweep | 0건 |
| sprint-0-android.sh | OK (0 pass — 에뮬레이터 검사는 환경 변수가 있을 때만, 통과 근거 아님) |
| sprint-0-web.mjs | OK 6, 페이지 예외 0 |
| sprint-0.sh | OK 13 |
| sprint-1.mjs | OK 30, 페이지 예외 0 |
| sprint-1.sh | OK 4 |
| sprint-1T.mjs | OK 6, 페이지 예외 0 |
| sprint-1T.sh | OK 11 (A31 패키지 허용 목록 그대로 통과) |
| sprint-2.sh | OK 21 (A42 그대로 통과) |
| sprint-3.mjs | OK 10, 페이지 예외 0 |
| sprint-3.sh | **FAIL** — A1 만 FAIL, 39 PASS (이번 회귀 실행에서 고친 A12·A19 파서도 PASS) |
| sync-acceptance.mjs | OK 7 (S1~S5 + PE), 페이지 예외 0 |

계약 「회귀 확인」의 기존 스크립트는 고친 것이 없다.

## features.json 변경 (1회차)
- 없음 (판정 실패).

---

# 2회차 (2026-11-20)

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**. 1회차와 같은 평가자.
- 검사 대상: 1회차 뒤 생성자 수정 커밋 `cabe937` fix(3) 필드 되돌림, `6723855` test(3) 인증 오류 단정, `cb4f2a1` docs(3) progress. 생성자 보고는 증거로 쓰지 않고 아래를 직접 돌렸다.

## 판정: 통과

## 필수 수정 1 (A1) 확인
- `git diff 3fb5fed..cb4f2a1 -- app/lib/features/auth/` 결과 0줄이다(`auth_service.dart` 가 계약 전 내용과 같음). `supabase_auth_service.dart` 는 `errorCode:` 전달만 빠졌고, `invalidCredentials` 는 여전히 `authErrorCodeOf` 로 정한다(매핑 한 곳, 계약 단계 12 (라)).
- 범위 확인(`sprint-3.sh` A1 갱신: `sprint-2.sh` 의 `FIX_COMMITS` 방식, A1 은 계약 문장대로 `3fb5fed..cb4f2a1` 최종 diff): 허용 경로 밖에 남은 것은 `CLAUDE.md`·`harness/features.json`·`harness/sync-contract.md`(셋 다 그 범위에서 바꾼 커밋이 `cd224c0` 하나뿐 — 해석 5 의 사람 결정분)와 평가자 파일(`harness/checks/sprint-3.*`, `harness/evaluations/sprint-3.md`, 평가자 커밋 `0510db7`·`3e8cebc`)뿐이다. 수정 커밋 셋은 허용 경로이거나 BASE 로 되돌린 파일(`auth_service.dart`, 최종 diff 0)만 건드렸다.
- 인증 오류 단정이 약해졌는지: 테스트 수는 4개 그대로다(`auth_errors_test.dart`). 400 `invalid_credentials`·429 `over_request_rate_limit` 은 가짜 HTTP 응답을 **실제 SDK 가 던진 `AuthException`** 으로 받아 `authErrorCodeOf` 에 넣어 코드를 단정하고, 같은 응답으로 `SupabaseAuthService.signIn` 의 `invalidCredentials` 참/거짓도 그대로 단정한다. 가입 422 두 코드 → `EMAIL_TAKEN` 테스트는 바뀌지 않았다. 의미 있는 검증이 유지된다. 한 곳만 약해졌다: 네트워크 끊김 케이스의 `expect(authErrorCodeOf(), isNull)` 은 인자 없는 호출이라 서비스 동작과 무관한 단정이다. 그 케이스의 실제 확인은 `invalidCredentials == false` 이고 `error_mapping_test` 의 「네트워크 끊김은 코드 없음」(RemoteException 경로)이 따로 있어 A21 을 흔들지 않는다 → 권장.

## 다시 돌린 것
- `run-all.sh` (`./init.sh --test` 서버): **종료 코드 0** (`artifacts/ev3r2-runall-2.log`). 같은 날 첫 실행(`ev3r2-runall.log`)은 내가 고친 `sprint-3.sh` 의 메시지 줄에서 변수 이름 뒤에 한글 가운뎃점이 붙어 bash 가 변수로 읽은 평가자 스크립트 오류로 멈췄다(앱과 무관). 고친 뒤 다시 돌린 결과를 판정에 썼다.

| 스크립트 | 결과 |
|---|---|
| sweep | 0건 |
| sprint-0-android.sh | OK (SKIP 줄, 통과 근거 아님) |
| sprint-0-web.mjs | OK 6, 페이지 예외 0 |
| sprint-0.sh | OK 13 |
| sprint-1.mjs | OK 30, 페이지 예외 0 |
| sprint-1.sh | OK 4 |
| sprint-1T.mjs | OK 6, 페이지 예외 0 |
| sprint-1T.sh | OK 11 (A31 그대로) |
| sprint-2.sh | OK 21 (A42 그대로) |
| sprint-3.mjs | OK 10 — A31 (가)(나) 서버 252ms·대기 탭 쓰기 0·담당 탭 넣기 1번 (바) 1260ms (다) `trash_tasks` 1번·동기화 오류 0 (라) 막은 동안 5000ms 서버에 없음 → 닫은 뒤 206ms, A36 다시 보이면 659ms, DEL 되살아남 + 「다른 기기에서 바뀜」 3362ms, A34 두 방법(서버 1294ms·1642ms, 새로고침 뒤 다시 보임), PE 0 |
| sprint-3.sh | OK 40 — A1 PASS(위), A2 analyze 이슈 0·VM 1391/1391 건너뜀 0·Chrome 985/985·core 기본 936 = 뉴욕 936·apk·web 빌드 성공, A3~A40 PASS |
| sync-acceptance.mjs | OK 7 — S1 1517ms, S2 B 로컬 140ms, S3·S4·S5 PASS, PE 0 |

## 계약 기준 (2회차)
| # | 결과 | 근거 |
|---|---|---|
| A1 | 통과 | 위 「필수 수정 1 확인」 |
| A2~A36, A38~A40 | 통과 | `artifacts/run-all-sprint-3.sh.log`·`run-all-sprint-3.mjs.log`. 1회차 결과에서 바뀐 것 없음 |
| A37 | 통과 | `run-all.sh` 종료 코드 0, 브라우저 검사 5개 모두 페이지 예외 0, 대기 제한 안 |
| D1·D2 | 통과 | 1회차 판정 그대로(이번 수정은 `conflict.dart`·받은편지함 화면을 건드리지 않음). `저장 오류` 줄 화면은 1회차대로 확인 불가 |
| 삭제 충돌 안내(직접) | 통과 | 위 sprint-3.mjs DEL |

## 품질 점수 (2회차)
1회차 점수 그대로다(명세 충실도 8, 명세 추적 9, 동기화 9, 기능성 8, 제품 완성도 7, 디자인 품질 7, 완성도 7, 코드 상태 7). 모두 합격선 이상. 동기화는 S1~S5·U1~U7·탭 두 개 E2E 가 이번 회귀에서도 통과했다.

## 원본 화면 비교
확인 불가 (1회차와 같음, `harness/reference/` 에 원본 없음).

## 권장 수정 (2회차에 더함)
- `auth_errors_test.dart` 네트워크 끊김 케이스의 `expect(authErrorCodeOf(), isNull)` 은 인자 없는 호출이라 아무것도 확인하지 않는다. 지우거나 `SupabaseAuthService` 가 던진 `AuthFailure` 에서 확인할 수 있는 것으로 바꾼다.
- 1회차 권장 수정은 그대로 남는다.

## 확인 필요 (사람 몫, 2회차)
- 1회차의 「A1 허용 목록」 항목은 생성자가 필드를 되돌려 닫혔다. 4단계 F1 에서 화면이 인증 오류 코드를 쓰게 되면 그 계약에서 `features/auth` 를 범위에 넣는다.
- 임시 처리 값(Q59~Q64·Q66·Q67), P2 의 「로컬에서 먼저 한 태그 수정이 버려진다」, A31 (바)·A36 의 REST 넣기는 1회차 기록 그대로다.

## features.json 변경 (2회차)
- passes → true: **ITEM-100, 101, 102, 103, 104, 105, 106, 110, 111** (9개). 각 항목의 steps 가 명세 근거가 있는 기준으로 섰다. 100 → A12·A13·A14·A15, 101 → A17·A18·A19·A20(줄 안의 「미룸」 부분은 근거에서 뺌), 102 → A22·A23 (가)·서버 전제 PRE2(같은 완료 사본 ID 두 번 → 1행), 103 → A21·서버 전제 PRE1(남의 행 수정 0행), 104 → A26·A27 + DEL 의 화면 안내, 105 → A28, 106 → A29 + DEL, 110 → A33·A34(두 방법), 111 → A35·A36. 임시 처리 갈래(Q59~Q64·Q66·Q67)에만 기대는 항목은 없어 올리지 않은 항목은 없다. 3B 의 ITEM-107~109 는 그대로 `false`.
