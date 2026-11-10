# 스프린트 1 검수 (2회차, evaluator, 2026-11-10)

## 판정: 통과

- 대상 HEAD `50b37db` (수정 커밋 `3f1d27d`·`bcb23d6`·`2d99381`·`50b37db`). 1회차 필수 수정 F1·F2 해소, 권장 수정 1·2 반영, A1 판정, 회귀 없음. 계약 기준 A1~A57·J1·J2 전부 통과. guard 통과, service role 키 쓰지 않음, `.env*` 값 출력 없음, 재설정 메일 보내지 않음, 평가자는 서버 스키마를 바꾸지 않음.

### 2회차에 한 것
- 반영 규칙: 기존 마이그레이션 8개는 `git diff ccd5f12..HEAD` 에 없다. 수정은 새 파일 `20261110100001_inbox_flag_guard.sql`·`20261110100002_attachment_server_clock.sql` 둘뿐이다(계약 「반영한 파일은 고치지 않고 새 파일로」 지킴). `app/` 변경 없음(`7623361..HEAD`).
- F1 재현(평가자 REST, `sprint-1.mjs` 의 `F1`, 계정 A, 일반 목록을 9개로 채운 상태): 받은편지함 `is_inbox:false` PATCH → 400 VALIDATION, `is_inbox:true` 로 넣기 → 400, 일반 목록 `is_inbox:true` PATCH → 400, `on_conflict=id` merge upsert 로 끄기 → 거절, 그 뒤 `is_inbox = true` 행은 원래 받은편지함 1개, 보관 안 한 일반 목록 9개 그대로, 받은편지함 DELETE 409. 1회차의 T10·T21 우회 경로(끄기 → 지우기, 끄기 → `is_inbox` 로 넣기 → 끄기)가 첫 단계에서 막힌다. **해소.** 새 가입(`SPRINT1_SIGNUP=1`, `sprint-1-signup-r2.log`)도 받은편지함 1개를 그대로 만든다(A22 PASS) — 보충 함수의 `app.provisioning` 경로가 동작한다.
- F2 재현(`F2`, 무료 계정 C): `created_at` 을 48시간 전으로 보낸 첫 첨부 → 201, 저장된 `created_at` 은 서버 시각, 둘째 → 422 `{"limit":1,"attempted":2}`, `created_at` 을 과거로 PATCH → 값 그대로, 셋째 → 422. **해소.** 만든 행은 스크립트가 지웠고 A48(행 수 전후 같음) PASS.
- SQL 테스트 재실행(평가자): 파일 12개 PASS, ok 625, not ok 0 (`sprint-1-db-test-r2.log`). generator 주장과 같다. 새 `12_inbox_flag_attachment_clock.sql` 21개 단정문 모두 이름에 § 또는 `Q27`. `04_trigger_limits.sql` 은 「어제 것」 준비 동안만 `t6_attachment_clock` 을 끄고 다시 켠다(트랜잭션 안, rollback) — 받아들인다.
- 회귀: `run-all.sh` exit 0 — SWEEP 0, `sprint-0-web.mjs` PASS 5(재설정 메일 버튼 누르지 않음), `sprint-0.sh` PASS 13, `sprint-1.mjs` PASS 30(28 + F1 + F2), `sprint-1.sh` PASS 4 (`sprint-1-run-all-r2.log`, 단독 실행 `sprint-1-mjs-r2.log`). `flutter analyze` 0, VM 34 / Chrome 5 통과, `policy-literals.sh` 후보 0. 1회차에 true 로 둔 33개 ITEM 의 기준에 회귀 없음.
- J2 다시 판정: (라) 통과 — 하루 업로드가 서버가 정한 `created_at` 으로 세어 Q21 (2) 「서버 시각 기준」과 맞고, 상한 100 은 Q27 (11) 에 「명세에 없는 새 값」으로 적혔다. (가) 권장 1 해소 — `…100002` 의 새 `t6_attachment_limit` 머리 주석에 「00 §9 무료 하루 업로드 검사 위치 [미확인] … 〔바뀔 수 있음: T6〕」. 권장 2 해소(방식 받아들임) — 반영한 파일을 고치지 못해 함수 정의는 두 파일에 남지만 `policy_*` 9개 모두에 §·표시를 `comment on function` 으로 단다. 한 이름 규칙(`app_internal.policy_*`) 안에 있어 「한곳」으로 본다.
- A1 판정: **통과 — 사용자 확인(2026-11-10).** 사용자가 F1·F2 마이그레이션 반영 뒤 저장소 맨 위에서 `bash harness/checks/db-push-test.sh` 를 직접 실행: GUARD 통과, 대상 `todo-app-test`(검사용 ref), 오류 없이 「Remote database is up to date.」. 평가자 쪽 보강 근거 둘. (가) generator 가 저장한 `artifacts/a1-push-summary.txt`: 첫 실행 `migrations` 2개 적용 「Finished supabase db push」, 둘째 실행 `upToDate: true` 「Remote database is up to date」, 두 줄 모두 `project_ref` 가 `.env.test` 의 검사용 ref 와 같다(평가자가 값 출력 없이 대조). (나) 평가자가 직접 돌린 원격 SQL 테스트가 로컬 마이그레이션 10개 각각의 동작에 의존한다(`…01~03` 스키마·RLS, `…10~12` RPC, `…13` 은 `08` 172행, `…100001`·`…100002` 는 `12` 전체). 그래서 원격에 적용 안 된 로컬 마이그레이션이 없다. 명령 출력 자체는 평가자가 다시 만들지 못했지만, 기준이 확인하려는 상태(오류 없이 반영됨, 남은 마이그레이션 없음)는 독립적으로 확인됐다.
- Q27 (9)·(10) 판단: 받아들인다. (9) `is_inbox` 를 가입 트리거·보충 함수만 바꾸게 한 것은 00 §8.4 「가입 때 만들고 지울 수 없다」의 뜻을 지키는 가장 좁은 임시 처리이다. `app.provisioning` 은 일반 사용자가 켤 수 없다(`rpc/set_config` 404, A56). 1T 클라이언트는 목록을 upsert 할 때 `is_inbox` 를 바꾸어 보내면 400 이 난다는 점을 계약에 적어야 한다(확인 필요 6). (10) 첨부 `created_at` 을 서버 시각으로 고정한 것은 첨부가 온라인에서만 만들어진다는 00 §5.3 과 맞다.

### 2회차 확인 필요 (추가)
6. 스프린트 1T 계약: 클라이언트의 목록 쓰기·upsert 가 `is_inbox` 를 바꾸어 보내면 400 VALIDATION(Q27 (9)), 첨부 `created_at` 은 서버가 덮어쓴다(Q27 (10)) — 1T·3단계 동기화 설계에 반영할 것.
7. Q27 (12)(체크리스트·첨부를 삭제 표시로 넣은 뒤 되살리면 T6 를 거치지 않음)는 아직 열림. 이번 필수 아님(1회차 확인 필요 3).
8. 가입 검사로 검사용 프로젝트에 `harness-s1-*@example.com` 사용자가 모두 2명 남았다(H8).
9. `run-all.sh` 는 로그 이름을 `${f%.*}.log` 로 정해 `sprint-1.mjs` 와 `sprint-1.sh` 의 로그가 같은 `artifacts/sprint-1.log` 에 덮어써진다(`sprint-0*` 도 같음). 요약 줄은 맞게 나오지만 상세 로그가 하나 사라진다. 잠긴 파일이라 사람이 고칠 일.

### 2회차 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 8 | 8 | 00 §2 와 1:1, F1·F2 해소. 남은 빈 곳은 Q21·Q27 의 열린 임시 처리 |
| 명세 추적 | 9 | 8 | 빠진 줄 없음, 새 테스트도 § 이름 |
| 동기화 | 9 | 8 | D1~D4, A45 |
| 기능성 | 8 | 7 | 사용자 토큰 REST 로 전 흐름 동작 |
| 제품 완성도 | 8 | 6 | 스텁 없음 |
| 디자인 품질·craft | 해당 없음 | 6 | 화면 없음 |
| 코드 상태 | 8 | 6 | analyze 0, 주석·근거 정리 |

### 2회차 features.json 변경
- passes → true: ITEM-004, ITEM-016, ITEM-020, ITEM-522 (1회차의 33개는 그대로 true)
- ITEM-037 은 Q18 로 스프린트 9 (대상 아님, false)

---

# 스프린트 1 검수 (1회차, evaluator, 2026-11-09~10)

## 판정: 실패

- 필수 수정 2건(F1 받은편지함 표시를 끄면 지우기·목록 수 한도가 뚫림, F2 하루 업로드 한도가 클라이언트가 보낸 `created_at` 으로 뚫림). 둘 다 계약 기준의 문장(A25·A26·A19·A54)은 통과하지만, 그 기준이 지키려는 규칙(00 §4 T10·T21·T6, 00 §8.4, Q21 (2) 「서버 시각 기준」)을 클라이언트가 두 번의 일반 요청으로 깬다. 명세 충실도 7 < 8.
- A1 은 평가자 실행이 권한 분류기에 거절돼 「사람 대기」(아래 절).
- 나머지 기준(A2~A57, J1, J2 (가)~(다))은 통과. 검사 대상 HEAD `ccd5f12`. guard 통과. service role 키 쓰지 않음, `.env*` 값 출력 없음, 재설정 메일 보내지 않음, 서버 스키마를 바꾸지 않음.

## 정적 검사와 단위 테스트
- `flutter analyze`: 경고 0 (`harness/checks/artifacts/sprint-1-analyze.log`)
- `flutter test` (VM): PASS 34 / FAIL 0 (`sprint-1-flutter-test.log`)
- `flutter test --platform chrome test/core`: PASS 5 / FAIL 0 (`sprint-1-flutter-chrome.log`)
- `app/` 변경: `git diff 7623361..HEAD -- app/` 비어 있음 (A47)
- 정책 값 검사 (`policy-literals.sh`): 후보 0 → 위반 0 (`sprint-1-policy-literals.txt`). 서버 쪽: 한도 숫자 99·999·199·299 는 `plan_limits` insert 값 줄 밖 코드에 없음(`sprint-1.sh` A28). 한 자리 값은 직접 읽음: T4 `v_max - 1`(§5.5 식), R10 `v_n - 1`(§5.4 식), T6 `+ 1` 은 한도 값이 아니라 식이다. 정책 상수 `policy_*` 는 `20261109120001_tables.sql` 에 모였으나 `policy_search_default_limit`(20)·`policy_search_max_limit`(100) 둘은 `…12` 파일에 따로 있다(권장 2).

## SQL 테스트 (`db-test-remote.sh`, 평가자 직접 실행)
- 접속 확인: 검사용 DB, pgtap 1.3.3. 파일 11개 PASS, ok 604, not ok 0, 실패 파일 0 (`sprint-1-db-test.log`). generator 보고와 같다.
- 형태: 11개 모두 `begin; … finish(); rollback;`, `commit` 없음, `[D1]`~`[D4]` 이름 있음 (`sprint-1.sh` A46-form).
- 테스트 이름: 단정문 486개(정적) 전부 설명에 § 또는 `[Dn]`·`Q`·`ITEM-`·`F5` 표지가 있다(평가자 파서로 확인, 표지 없는 단정문 0).

## 명세 추적 대조
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| spec §4.1·§7.4 한도 | 9/299, 99/999, 19/199, 1/199, 2/5, 20/20, 5/5 | `01_schema.sql` `§4.1 plan_limits free/pro`, REST A6 | 있음 |
| 00 §2.1~§2.3 | 15개 테이블, 열 목록 (`columns_are`), 인덱스, `is_inbox` 하나, `tags`·`sort_orders` 키, `pins.type`, `duration_ms` | `01_schema.sql` `00 §2.2`·`00 §2.3`, REST A3·A4 | 있음. 열은 00 과 1:1 (아래 명세 일치) |
| spec §4.5 priority | 0·1·3·5 / 2·4·−1·6 | `01_schema.sql` `§4.5 priority`, REST A5 | 있음 |
| 00 §4 T1, §4.5 isCollapsed | 제목 → version +1·시각 갱신, 접힘만 → `updated_at` 그대로, `app.keep_updated_at` | `02_trigger_common.sql` `§7.1 T1`·`§4.5 T1 접힘`, REST A12 | 있음 |
| T2 §5.1·§5.11.4 | IN_TRASH·LIST_CLOSED·순서·복원, 닫힌 목록으로 옮기기, 연쇄·우회 | `03_trigger_tasks.sql` `§5.1 T2`, `09_rpc_trash.sql` A35·A56, REST A13·A56·A57 | 있음 |
| T3 §5.2·§5.10.1·§5.9.1 | `\r\n`·`\r`, 시작일 null → 알림 비움, 2/5, A50 통과 22줄·거절 11줄 전부, `BYMONTHDAY=0` | `03_trigger_tasks.sql` (목록 `unnest` 두 개, 줄마다 이름에 규칙 문자열) | 있음, A50 값 그대로 |
| T4 §5.5 표 | 조상 3 가능·4 불가, 하위 트리, 순환 | `03_trigger_tasks.sql` `§5.5 T4` | 있음 |
| T5 §5.3·§5.11.5·§7.6 | 97+1 / 98+1 (99, 99), 이동·되돌리기, 받은편지함 997/998 (999), Pro 받은편지함, Pro 일반, 더할 수 (완료·삭제 표시·R1 사본·R3 future) | `04_trigger_limits.sql`, `08_rpc_status_repeat.sql`, REST A16·A49 | 있음 |
| T6 §5.4·§5.8·§7.7·Q21 | 19/20, 20/21, 하루 2개째 (1, 2), Pro, 유효 20+삭제 1 / 19+삭제 1, 체크리스트 19+1 / 18+1, 삭제 표시도 셈, 25시간 전 안 셈 | `04_trigger_limits.sql` | 있음 |
| 00 §2.1 멱등 | 목록·항목·목록 수 한도에서 같은 ID 무시, 새 ID 거절 | `04_trigger_limits.sql` `§7.1 멱등`, REST A55 | 있음 |
| T7 §5.14.4 | 3→5, 5→5, 600→600 | `04_trigger_limits.sql` `§5.14.4 T7`, REST A20 | 있음 |
| T21 §4.1·Q15 | 9 통과·10번째 (9, 10), 보관 안 셈, 보관 해제 거절·8개 뒤 통과, Pro 299/300, `plan_limits` 열에서 읽음 | `04_trigger_limits.sql`, `07_rpc_common_plan.sql` A28, REST A26 | 있음 |
| T8 §6·§7.4 | 4개 행, 체험 +7일, 기본값 JSON 정확히 같음, 보충 멱등·권한 | `05_trigger_account.sql`, REST A22·A23 | 있음 |
| T9·T10 | 묘비(연쇄 포함), C 못 읽음, 받은편지함 409 | `05_trigger_account.sql` `[D1]`·`§7.5 T10`, REST A24·A25 | 있음 |
| 00 §3 RLS·D2~D4·저장소·publication | 전 테이블 반복, 7개 참조 열, 쓰기 거절, 정책 존재, 14개 테이블 | `06_rls.sql`, REST A7~A11·A45 | 있음 |
| 00 §5.1 RPC 공통, R15 | VERSION_CONFLICT+현재 행, 멱등, NOT_FOUND, `prosecdef`, set_plan | `07_rpc_common_plan.sql`, REST A29·A43 | 있음 |
| R1~R3 §5.9.7·§5.9.8 | §5.9.7 예 (10-28 09:00/10:00, COUNT=2, 사본 10-21), 이 회차만, 포기, 다음 발생일 없음(완료 시각), 반복 아닌 할 일 VALIDATION, `completedChildIds`, IN_TRASH·LIST_CLOSED, R2 사본 3·`processedCount` 3·skipAll, R3 future/this/all/삭제/scope 밖 | `08_rpc_status_repeat.sql` | 있음 |
| R4~R7 §5.11.7·§5.11.8·§5.11.12·§7.8 | 부모 그대로, 지운 할 일 `updated_at`, `ex_dates`, 복원 목록 2개·받은편지함, 골라서·비우기 `emptiedAt`·빈 할 일·VALIDATION, 부모만 지우기, R7 휴지통 할 일 든 목록 | `09_rpc_trash.sql`, REST A24·A36 | 있음 |
| R8~R10 §7.6·§5.5·§5.4 | 일곱 op, `updated` 1+`failed` 1, R9 되돌림·한 번에·휴지통/닫힌, R10 19/20·Pro·200개 | `10_rpc_bulk_checklist.sql` | 있음 |
| R11 §5.14.6·§5.14.7·§7.10 | 25분 예(1500000), 4:59/5:00, [A,없음,B,없음]→B, 조정 값 관문, 기록 길이 4:59 무효, 스톱워치 4:59/5:00/13시간/`state` 0, `todayTotalMs` 합·Asia/Seoul 경계·UTC·삭제 표시 제외 | `11_rpc_focus_tags_pins.sql` | 있음 |
| R12~R14 §4.4·§4.11·F5 | 업무→회사 2개, 지우기, 이미 있는 이름 VALIDATION, 고정 3개 순서·unknown 거절, 보고서 자기·자손 제외 | `11_rpc_focus_tags_pins.sql` | 있음 |
| §7.1 오류 코드·HTTP | 400·403·404·409·422 | 각 파일(SQLSTATE `PTnnn`), REST(HTTP 상태와 `message`) | 있음 |

빠진 줄: 없음.

## 검증 스크립트 결과
- `harness/checks/sprint-1.sh`(파일·구조): PASS 4 / FAIL 0 — A2, A28, A46-form, A47
- `harness/checks/sprint-1.mjs`(REST·저장소·Realtime): PASS 28 / FAIL 0 (마지막 `run-all.sh`, 2026-11-10). `SPRINT1_SIGNUP=1` 로 한 번 따로 돌려 A22·A44 가입 부분 PASS (`sprint-1-signup.log`, 검사용 프로젝트에 `harness-s1-*@example.com` 사용자 1명이 남음, 계약 H8).
  - 2026-11-09 첫 실행: A44 FAIL (`mailer_autoconfirm` false, H5 전). 2026-11-10 H5 뒤 PASS.
  - 2026-11-10 가입 실행에서 A10 이 한 번 FAIL(자기 파일을 지운 뒤 읽기가 200). 같은 조작을 두 번 다시 해 보니 지우기 응답이 지운 1건을 돌려주고 바로 뒤 읽기가 400 이었다(`scratchpad` 탐색, 남은 객체 0). 앞단 캐시로 보고 스크립트가 캐시를 피하는 쿼리로 3초까지 다시 읽게 고쳤다(지운 건수 1 도 확인). 기준을 느슨하게 한 것이 아니다.
- 회귀 `run-all.sh`: exit 0. SWEEP 0건, `sprint-0-web.mjs` PASS 5 (로그인·로그아웃·갱신 토큰 폐기·재설정 경로, 재설정 메일 버튼은 누르지 않음), `sprint-0.sh` PASS 13, `sprint-0-android.sh` SKIP(에뮬레이터 없이 도는 기본 실행, 스프린트 0 과 같음), `sprint-1.mjs` PASS 28, `sprint-1.sh` PASS 4 (`sprint-1-run-all.log`).
- `guard.sh`: 통과 (시작·각 스크립트 앞).

## 동기화 (`harness/sync-contract.md`, 이번 스프린트까지 해당하는 줄만)
| 수단 | 시나리오 | 결과 | 근거 |
|---|---|---|---|
| SQL | D1 영구 삭제 묘비 | PASS | `05_trigger_account.sql` `[D1]` 10개, REST A24 |
| SQL | D2 다른 사용자 읽기·쓰기 | PASS | `06_rls.sql` `[D2]`, REST A7 (C 토큰) |
| SQL | D3 남의 행을 가리키는 자식 | PASS | `06_rls.sql` `[D3]` 18개, REST A8 (403/42501) |
| SQL | D4 `entitlements` 직접 쓰기 | PASS | `06_rls.sql` `[D4]`, REST A9 |
| REST | (P7 바탕) 남의 행 실시간 신호 | PASS | A45: C 의 구독에 C 자기 넣기 신호 1건, A 의 넣기·고치기 신호 0건 (`sprint-1-realtime.json`) |

- 명세 일치: 15개 테이블의 열이 00 §2.1~§2.3 과 1:1 (평가자가 00 에서 옮긴 열 목록으로 REST 선택 성공 + `columns_are` 대조). 00 에 없는 열·테이블 없음. 다른 점은 계약에 적힌 셋(Q22 `plan_limits` 키, Q20 null 열, `tasks.list_id` 외래 키 없음)뿐. 클라이언트 모델은 이번 범위 밖.

## 계약 기준
| # | 결과 | 근거 |
|---|------|------|
| A1 | 확인 불가(사람 대기) | 평가자의 `db-push-test.sh` 재실행이 권한 분류기에 거절됨. 간접 증거: 마지막 두 파일 `…04`(삭제 표시 첨부 행 넣기)·`…13`(다음 발생일 없음 완료 시각)의 동작을 원격 SQL 테스트가 확인(`04_trigger_limits.sql` 168행 준비 단계, `08_rpc_status_repeat.sql` 172행) — 원격에 8개가 모두 반영된 상태다 |
| A2 | 통과 | `sprint-1.sh` (첫 등장 순서 테이블→트리거→RLS→RPC, 보완 `…04`·`…13` 은 뒤에 붙음, seed.sql 없음, `insert … on conflict (plan)`) |
| A3·A4 | 통과 | REST 15개 테이블 200, 00 열 전부 선택, `plan_limits.id` 400(Q22) + `01_schema.sql` |
| A5·A6 | 통과 | REST + SQL |
| A7·A8·A9·A10·A11 | 통과 | REST (C = `TEST_EMAIL_2` 로그인 성공, H6) + `06_rls.sql`. A10: 공개 주소 400, C 읽기 400, C 지우기 0건, 남의 ID 경로 올리기 400 |
| A12~A15 | 통과 | REST(A12~A14) + SQL |
| A16~A18·A49·A55 | 통과 | SQL + REST(A16 422 `PT422`/`LIMIT_EXCEEDED`/`{"limit":99,"attempted":99}`, A55 재전송 201 [] 행 수 98) |
| A19·A54 | 통과(문장) | SQL. 단 F2 |
| A20 | 통과 | REST 3→5, 5→5, 600→600 + SQL |
| A21·A22 | 통과 | SQL(JSON 정확히 같음) + 새 가입 REST (`SPRINT1_SIGNUP=1`) |
| A23 | 통과 | REST(TEST_EMAIL 4개 행, 보충 함수 사용자 403·anon 401) + SQL(`has_function_privilege` public·anon·authenticated false) |
| A24·A25 | 통과(문장) | REST + SQL. 단 A25 는 F1 |
| A26~A28 | 통과(문장) | SQL + REST(A26) + grep(A28). 단 F1 로 목록 수 한도가 뚫림 |
| A29 | 통과 | REST(409+현재 행, 404, 비로그인 401) + SQL(`prosecdef`) |
| A30~A42 | 통과 | SQL (`08`~`11`), REST(A36 대표) |
| A43 | 통과 | REST + SQL |
| A44 | 통과 | `GET /auth/v1/settings` `mailer_autoconfirm` true·`disable_signup` false (2026-11-10), 7자 가입 422 `weak_password`, 8자 이상 가입 세션 옴 |
| A45 | 통과 | Realtime 소켓(Node 내장 WebSocket, 새 패키지 없음) + `06_rls.sql` publication |
| A46 | 통과 | `db-test-remote.sh` 11 PASS / ok 604 / not ok 0 + 형태 검사 |
| A47 | 통과 | `sprint-1.sh` (추적 파일에 JWT·`sb_secret_`·`.env` 비밀 값 없음, `service_role` 역할 이름도 없음, `.env`·`.env.test` 추적 안 됨, `app/` 무변경) |
| A48 | 통과 | `run-all.sh` exit 0, 스프린트 0 웹 통과, TEST_EMAIL·TEST_EMAIL_2 의 13개 테이블 행 수 전후 같음, 요금제 free |
| A50~A53 | 통과 | SQL. A53 은 Q25 임시 처리 |
| A56·A57 | 통과 | SQL + REST(`rpc/set_config`·`current_setting` 404, 휴지통 할 일 parent_id 수정 403 IN_TRASH, 닫힌 목록으로 옮기기 LIST_CLOSED, 보관으로 넣기 201) |
| J1 | 통과(사용자 확인) | 캡처 없음. `progress.md` 「2026-11-10 사람 확인」: 이메일 확인 꺼짐, 가입 허용, 최소 길이 8, Site URL `http://localhost:8080`, Redirect URLs 2개, 횟수 제한은 Supabase 기본값 유지. 스프린트 0 D2·D3b 재설정 메일 통과도 돌아올 주소의 증거 |
| J2 | (가)~(다) 통과, (라) 실패 | 아래 |

### J2 마이그레이션 읽기
- (가) 00 §9 줄마다 코드 옆 주석: 한도 운영 값(01 428행), 빈 제목(02 229), 하루 업로드 위치(02 388, 단 실제로 쓰이는 `…04` 의 새 함수 본문 주석에는 00 §9 표시가 없다 — 권장 1), 부모 완료 때 하위 닫기(10 205), N+1(10 323), `repeat_origin_id`(10 106), 삭제 때 수정 시각(11 9), 하위도 휴지통(11 7·58), 원래 목록·받은편지함(11 57), T10(02 437), T21(02 453), 새 목록 기본값(01 192), 집중 상한(01 45·02 421), 월 격자 7일(01 41), Q21(02 309·364). 직접 추가 30일은 넣지 않고 이유를 R11 주석과 Q26 에 적었다.
- (나) 한도 숫자 리터럴은 `plan_limits` insert 밖에 없음.
- (다) `security definer` 는 `t9_record_deletion`·`provision_user_defaults`·`t8_after_user_insert`·`set_plan` 넷뿐이고 모두 `search_path = ''`. 나머지 RPC 는 `security invoker` + `search_path = public`.
- (라) 실패: Q21 (2) 는 「하루 = **서버 시각 기준** 지난 24시간」인데 구현은 클라이언트가 넣는 `created_at` 으로 센다(F2). 또 R14 의 상한 100(`policy_search_max_limit`)은 명세·계약·Q 어디에도 없는 새 값이다(권장 2).

## Q27 판단 (오케스트레이터 요청)
- (1) `parent_id`·`repeat_origin_id` 참조 검사를 트리거 `t0_refs` 로: 받아들인다. RLS 정책이 같은 테이블을 다시 읽으면 재귀 오류가 나는 것은 사실이고, 트리거가 호출자 권한(invoker)으로 돌아 호출자의 행만 보이므로 판정이 같다. 같은 오류 코드 42501(HTTP 403)이 나는 것을 REST 로 확인했다(A8: 넣기·바꾸기 둘 다). 계약 17번은 「WITH CHECK」로 적었지만 기준 A8 은 동작이고 통과다. 사람은 Q27 (1) 만 확인하면 된다.
- (2) 삭제 표시 행은 `list_id` 존재 검사를 면제: 받아들인다. 그 결과 C 가 A 의 목록 ID 를 담은 휴지통 할 일을 자기 행으로 넣을 수는 있다. 그 행은 C 에게만 보이고 R5 복원 때 C 의 받은편지함으로 간다(C 는 A 의 목록을 못 본다). 정보가 새거나 A 의 데이터가 바뀌지 않는다. 확인 필요 3 에 적는다.
- (3)~(6), (8): 받아들인다. (7) T10 의 연쇄 예외는 받아들이되 F1 과 같이 보아야 한다.
- 마이그레이션 `…04`·`…13` 을 새 파일로 보완: 계약 「이미 `db-push-test.sh` 로 반영한 마이그레이션 파일은 고치지 않는다 … 더 늦은 시각의 새 파일로 고친다」와 맞다. A2 의 「테이블 → 트리거 → RLS → RPC」는 첫 등장 순서로 판정했다(보완 파일이 생기면 글자 그대로의 순서는 지킬 수 없다 — 확인 필요 1).

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 7 | 8 | 00 §2 와 1:1, 대부분 규칙이 명세대로다. 그러나 F1(00 §8.4 「받은편지함 지울 수 없다」, T10·T21 이 일반 수정 두 번으로 뚫림), F2(Q21 (2) 「서버 시각 기준」과 다름) |
| 명세 추적 | 9 | 8 | 위 표, 빠진 줄 없음, 이름에 § |
| 동기화 | 9 | 8 | D1~D4, A45 |
| 기능성 | 8 | 7 | RPC 16개·트리거·RLS 가 사용자 토큰 호출로 끝까지 동작 |
| 제품 완성도 | 8 | 6 | 스텁 없음. ITEM-037 은 Q18 로 스프린트 9 |
| 디자인 품질 | 해당 없음 | 6 | 화면 없음 |
| 완성도(craft) | 해당 없음 | 6 | 화면 없음 |
| 코드 상태 | 8 | 6 | analyze 0, 함수마다 근거 주석. 정책 상수가 두 파일에 나뉨(권장 2) |

## 필수 수정 (실패 사유)
1. **F1 [`lists.is_inbox` 를 일반 수정으로 바꿀 수 있다 → 받은편지함 지우기·목록 수 한도가 뚫림]** (ITEM-020, ITEM-522)
   - 재현(계정 C 토큰, REST, 평가자가 되돌려 놓음): (가) `PATCH /rest/v1/lists?id=eq.<받은편지함>` `{"is_inbox":false}` → 200. 이제 T10 은 `old.is_inbox` 만 보므로 `DELETE` 가 통과한다(지우지는 않음). (나) 일반 목록 9개인 무료 계정: 10번째 넣기 422 → 받은편지함 `is_inbox:false` 200 → `POST lists {"is_inbox":true}` 201(T21 은 `is_inbox` 넣기를 세지 않음) → 그 목록 `is_inbox:false` 200 → 보관 안 한 일반 목록 **11개**. 반복하면 무제한.
   - 또 받은편지함이 0개가 되면 R5 의 「원래 목록이 없으면 받은편지함」 대상이 없어 복원이 `list_id` not null 위반으로 실패할 수 있다.
   - 기대: 00 §8.4 「받은편지함: 가입 때 만들고 지울 수 없다 (T8, T10)」, 00 §4 T10, T21 「한도에 이르면 거절」. `is_inbox` 를 일반 쓰기로 켜거나 끄지 못해야 한다(넣기의 `is_inbox = true` 도 T8 만). 명세에 「바꿀 수 없다」는 문장이 직접은 없으므로 막는 방식은 `open-questions.md` 에 적고(Q27 에 더하기) 새 마이그레이션으로 고친다. SQL 테스트와 REST 재검사가 필요하다.
   - 근거 파일: `supabase/migrations/20261109120002_triggers.sql` `t10_inbox_guard`(443행), `t21_list_limit`(465·469행).
2. **F2 [하루 업로드 한도가 클라이언트가 보낸 `created_at` 으로 센다]** (ITEM-016)
   - 재현(계정 C, 무료, REST): 자기 할 일에 `POST /rest/v1/attachments {"task_id":…, "file_name":"o0", "created_at":"<48시간 전>"}` 를 세 번 → 셋 다 201. 같은 날 첨부 3개가 들어간다(무료 한도 1). 평가자가 지움.
   - 원인: `…04` `t6_attachment_limit` 이 `a.created_at > clock_timestamp() - 24h` 로 센다. `created_at` 은 클라이언트가 값을 정할 수 있는 열이다(00 §2.1).
   - 기대: Q21 (2) 임시 처리 「하루 = **서버 시각 기준** 지난 24시간」, 00 §4 T6 「무료 하루 업로드 1」. 서버가 정한 시각으로 세야 한다(방법은 generator 가 정하고, 00 §2 에 없는 열은 만들지 않는다). A54 의 SQL 테스트가 `created_at` 을 25시간 전으로 넣어 「어제 것」을 흉내 내는 방식도 그에 맞게 바꾼다.

## 권장 수정
1. `…04` 의 새 `t6_attachment_limit` 본문 주석에 00 §9 「무료 하루 업로드 검사 위치 〔바뀔 수 있음〕」 표시를 다시 단다 (J2 (가), 지금은 대체된 `…02` 에만 있다).
2. `policy_search_default_limit`·`policy_search_max_limit` 를 다른 `policy_*` 와 같은 곳의 규칙(같은 파일 또는 같은 머리 주석)으로 모으고, 상한 100 은 명세에 없는 새 값이므로 `open-questions.md` Q27 에 더한다.

## 사람 확인 대기
- **A1 (H4)**: 평가자의 `db-push-test.sh` 실행이 권한 분류기(자동 모드)에 거절됐다. 사람이 저장소 맨 위에서 `bash harness/checks/db-push-test.sh` 를 한 번 실행한다. 통과 조건: 오류 없이 끝나고 「Remote database is up to date」(새로 적용할 마이그레이션 없음). F1·F2 수정 마이그레이션이 올라간 뒤라면, 그 반영 직후 한 번 더 실행해 같은 문구가 나오면 된다. 이것이 오면 ITEM-004 를 판정한다.
- H5·H6: 끝남(2026-11-10). A44 는 평가자가 직접 확인, J1 은 사용자 확인으로 판정.

## 확인 필요 (사람 확인 대상, `passes` 에 영향 없음)
1. 계약 A2 「시각 순서로 테이블 → 트리거 → RLS → RPC」와 「반영한 파일은 고치지 않고 새 파일로」가 보완 파일이 생기면 함께 지켜질 수 없다. 이번에는 첫 등장 순서로 판정했다. 다음 계약부터 문장을 맞추면 좋다.
2. 임시 처리: Q22(`plan_limits` 에 `id`·`user_id` 없음, A4), Q25(`todayTotalMs` 의 `tz` 인자·없으면 UTC, A53), Q21 (9)(Pro R10 200개를 T6 가 막음, A57 (바)). 사람이 맞는지 정한다.
3. Q21 확장 후보(명세에 없음, 이번 필수 아님): (가) 체크리스트 항목을 `deleted_at` 이 켜진 채 넣은 뒤 `deleted_at` 을 비우면 T6(넣기 때만)가 돌지 않아 무료 할 일에 유효 항목 20개가 된다(평가자 재현, 지움). 첨부도 같은 길(유효 21개)이 있다. Q21 (6) 의 복원과 같은 종류다. (나) Q27 (2) 로 다른 사용자의 목록 ID 를 담은 휴지통 할 일을 자기 행으로 넣을 수 있다(해는 없음).
4. 스프린트 1 가입 검사로 검사용 프로젝트에 `harness-s1-*@example.com` 사용자 1명이 남았다(H8, 사람이 지워도 됨).
5. 커밋 메시지 규칙: CLAUDE.md §5 는 `N단계: …`, 실제 기록은 Conventional Commits(계약도 후자). 사람이 정리할 일(1회차 계약 검토 참고와 같음).

## features.json 변경
- passes → true: ITEM-005, 006, 007, 008, 009, 010, 011, 012, 013, 014, 015, 017, 018, 019, 021, 022, 023, 024, 025, 026, 027, 028, 029, 030, 031, 032, 033, 034, 035, 036, 038, 039, 040
- 보류(false 그대로): ITEM-004 (A1 사람 대기), ITEM-016 (F2), ITEM-020 (F1), ITEM-522 (F1). ITEM-037 은 Q18 로 스프린트 9 (대상 아님).
