# 스프린트 4B-1 검수 (1회차)

# 1회차 — 웹·정적 단계 (안드로이드·단계 8 앞에서 멈춤)

## 판정: (작성 중 — 웹·정적 단계 결과는 아래, 최종 판정은 안드로이드·단계 8 뒤)

- 평가자: evaluator, 실제로 돈 모델 **Opus 5.5 (`claude-opus-5-5`)**. 2026-12-13 12:43~ (KST).
- 대상: 앱 HEAD `6c3bf5f` (생성자 단계 0~7, `3df45eb`~`6c3bf5f`). 실패 횟수 0/3 에서 시작.
- 생성자 자체 점검 로그(`sprint-4B-1-q94-*`, `-s*-*`)는 판정 근거로 쓰지 않았다. 모두 평가자가 다시 돌렸다.
- 바꾼 평가자 파일: `harness/checks/sprint-4B-1.sh`(새, 정적), `sprint-4B-1.mjs`(새, 웹 E2E), `sprint-4B-1-lib.mjs`·`sprint-4B-1-android-lib.sh`(새, Q101 도우미), `sprint-4A-2.sh`(A35 비교 끝).

## 정적 검사와 단위 테스트 (평가자 재실행, `artifacts/sprint-4B-1-r1-*`)
- `flutter analyze`: 0 (`sprint-4B-1-r1-analyze.log`)
- `flutter test` (VM): 통과 2315 / 실패 0
- `flutter test --platform chrome test/core`: 통과 1242 / 실패 0
- `TZ=America/New_York flutter test test/core test/data test/architecture`: 통과 1864 / 실패 0
- 테스트 이름에 § 없는 것 0 (setUpAll·tearDownAll 제외, `sprint-4B-1-r1-testnames.txt`)
- `sprint-4B-1.sh`(SPRINT4B1_REUSE=1, `sprint-4B-1-r1-sh.log`): A1·A2·A3·A5·A6·A7d·A14·A15·A35 PASS 9 / FAIL 0
- 정책 값 검사(`policy-literals.sh`, `sprint-4B-1-r1-policy-literals.log`): 후보 88(BASE 와 같음), 이번 스프린트의 새 규칙 파일 후보 0. A6 범위(바뀐 lib 17곳)의 19·199·99·999·420·1800·3000·5000·15000 직접 쓰기 0 — 걸린 것은 주석 4줄과 `checklist_uncheck.dart` 의 이름 있는 상수 420(계약 예외)뿐. `menu_panel.dart` 는 `noticeToastDuration` 을 쓴다.
- [추정]·[미확인] 값 자리: 새 상수 9개가 모두 `policies.dart` 에 § 와 표시 하나(계약 8장 새 값 표와 같음). `walSwitchMaxWaitMs`·반복 자동 완료 상수 없음(Q94 가 (다)이고 Q111 은 범위 미룸).

## 명세 추적 대조 (계약 8장)
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| §5.1 | 휴지통 → 닫힌 목록 순서, 문구 4개, 제목·본문·우선순위·항목 체크·태그·이동·고정·변환 막힘 | `editable_test`(기존), `task_detail/blocked_test`(할 일/노트 × 보관/휴지통, 순서, 본문), `priority_pin_test`·`checklist_ui_test`·`tag_move_test`·`mode_switch_test`·`convert_test` 의 §5.1 A11 줄 | 있음 |
| §7.1 LIST_CLOSED·IN_TRASH | 당겨오기 전 거절 → 로컬 되돌림 + 할 일/노트 문구 | `data/sync/detail_edit_test` §7.1(4건), `checklist_check_test` §7.1, `detail_props_test` §7.1, `move_task_test` §7.1, `blocked_test` §7.1(2) | 있음 |
| §5.2 자동 저장 | 150·300·600·1200·2400·2500, 바뀔 때만, 실행 때 최신 값 | `autosave_delay_test`·`_cases_test`(기존), `task_detail/autosave_wiring_test`(같은 값 → 0건, 150ms, 최신 값), `detail_dirty_test`(커서 이동·같은 값 = 안 바뀜) | 있음 (아래 「빠진 줄」 1) |
| §5.2 본문 정규화 | `\r\n`·`\r` → `\n`, `\r\r\n` | `content_normalize_test` 5건, `autosave_wiring_test` A12 | 있음 |
| §5.2 닫을 때·갈아 끼울 때 | Esc·가림막 닫기 바로 저장, C9 A 의 ID 로 먼저 | `switch_flush_test` 5건 | 있음 |
| §5.2 빈 할 일 정리 | 제목×본문×바뀜 표, 쳤다 지움 = 삭제, R6 인자 | `empty_purge_test` 7건, `purge_empty_test` 7건 | 있음 |
| §5.2 저장 전 검증 | 빈 제목 본문만·1000자·「제목 없음」 | `save_validation_test` 5건 | 있음 |
| §5.4 표 | 1·5·19 통과·20 거절·Pro 건너뜀, 나누기(빈 줄·공백·한 줄), 항목 → 본문 | `checklist_split_test` 18건, `limits_test`, `data/sync/mode_switch_test`(R10 거절 복원) | 있음 |
| §5.4 순서 | 본문 저장 → R10 → 본문 비우기 → 화면 | `data/sync/mode_switch_test` 「§5.4 순서」 | 있음 |
| §5.4 마크다운 | 표지 7종·평범한 글·`- `·줄 중간 `#`/`>`, 대화상자 문구·취소/계속 | `markdown_markers_test` 15건, `task_detail/mode_switch_test` Q107 2건 | 있음 |
| §5.4·Q8 | 노트 ↔ 할 일 문구 3개, 하위 있으면 막음 | `convert_test` 5건, `detail_props_test` 3건 | 있음 |
| §5.5 체크 | 진행률·마지막 항목 완료(조건 3)·해제 부모 먼저·420ms·completed_at 넣고 지움 | `checklist_check_test`, `checklist_uncheck_test`(419/420ms), `checklist_ui_test` | 있음 |
| §5.5 반복 | 자동 완료 안 함(범위 미룸) | `checklist_check_test` 「ITEM-192 반복 할 일」 | 있음 |
| §4.5 progress | 1/3=33·2/3=67·0개·이미 완료 | `checklist_check_test` §4.5 2건 | 있음 |
| §4.6 | 항목은 task_id 로, 하위 할 일과 섞이지 않음 | `checklist_check_test` §4.6, `checklist_limit_test` §4.6 | 있음 |
| §4.1 한도 | 19/199, 미리 막기, 서버 거절 되돌림 | `checklist_limit_test` 7건, `error_messages_test` 체크리스트 줄 2건 | 있음 |
| §5.11.5 | 항목 완료/미완료 두 줄 | `checklist_uncheck_test`·`checklist_check_test` §5.11.5 | 있음 |
| Q83 (8)·D-15 | 체크한 항목 아래로, 풀면 원래 자리 | `checklist_order_test` 5건 | 있음 |
| §4.5 priority | 5·3·1·0 순서·이름, 묶기(4→중간·2→낮음·7→높음·빈 0) | `priority_pin_test`, `group_sections_test`(기존 4A-2) | 있음 |
| §4.4 tags | 공백·대소문자, 붙이기·떼기 | `tag_name_test`(기존), `detail_props_test` §4.4 4건, `tag_move_test` | 있음 |
| §5.11.11 | 지금 목록 제외·정보 없음 → 가능, 98+1 거절·97+1 통과·97+2 거절, 받은편지함 Pro 한도, 자손 함께 | `move_target_test` 13건, `move_task_test` 11건 | 있음 |
| §4.5 pinnedAt | 자손 포함, 해제 정책, 일부만 성공 | `pin_targets_test` 6건, `pin_task_test` 6건 | 있음 |
| §8.3 U1·U2·U3 | 필드별 | `detail_edit_test` §8.3 3건 + `detail_props_test`·`pin_task_test`·`move_task_test`·`checklist_check_test` 의 U1 | 있음 |
| B §4.4 | 500·599·600·900·1199·1200·1400 | `responsive_test`(기존 이름 유지), `detail_layout_test`(폭 기준값·500·600·900·1199·1200·1400) | 있음 |
| Q94 | 단언 불변 | `wal_concurrency_test`(A7d) | 있음 |
| 권장 8 | 안내 글 색·구조 불변 | `hint_color_test` 4건, `name_field_test`(기존) | 있음 |

- 빠진 줄 1(작음): 계약 8장 §5.2 줄은 `autosave_wiring_test` 에 「커서 이동 = 0건」을 적었으나 그 위젯 테스트에는 같은 값 0건만 있고 커서 이동 케이스가 없다(규칙 테스트 `detail_dirty_test` 에는 있다). 웹 E2E A13 에서 커서만 옮겼을 때 서버 version·changed_at 이 그대로임을 확인했다(아래). → 권장.

## A7 (Q94) — 항목 passes·스프린트 판정과 분리 (계약 V3·V9, 사람 결정 2026-12-12)
- (1) 평가자 재현(`artifacts/sprint-4B-1-r1-a7.log`, 각 실행 로그 `-r1-a7-<갈래>-<n>.log`): BASE `57e06b8` 를 `git archive` 로 스크래치에 풀어 `flutter pub get --offline` 뒤, CPU 부하 `yes`(코어 10개) 아래 `flutter test test/data/local/wal_concurrency_test.dart` 를 단독 20번 → **0/20 실패**. 계약대로 부하를 코어 × 2(`yes` 20개, 호스트 load 30 안팎)로 올려 다시 20번 → **0/20 실패**. 자기가 띄운 `yes` 만 PID 로 껐다(끝난 뒤 `pgrep yes` 0).
  → **계약 A7 (1)「그래도 0이면 A7 은 확인 불가」 — A7 은 확인 불가.** 생성자의 「같은 파일 사본 12개 동시 + 부하」 재현은 계약 방식이 아니어서 돌리지 않았고 판정 근거로도 쓰지 않았다(확인 필요 1).
- (2) 고친 HEAD: 같은 부하(코어 × 2) 20번 **0/20**, 부하 없이 단독 **5/5**. `run-all.sh` 첫 실행의 wal 테스트: 아래 「회귀」.
- (3) 고치기 전 로그 `artifacts/sprint-4B-1-q94-before.log` 있음, 원인 갈래 (다)(시험 고정물 `plain` 연결의 COMMIT, busy timeout 0)가 `progress.md` 2026-12-12 단계 0 절에 있음. 앱 코드 변경 0 이라 `walSwitchMaxWaitMs` 없음(맞음).
- (4) V9 바뀐 줄 전부(`git diff 57e06b8..HEAD -- app/test/data/local/wal_concurrency_test.dart`):

| 줄 | 판정 |
|---|---|
| − `final plain = DriftLocalStore(AppDatabase(NativeDatabase(File(path))));` | 아래 + 줄들과 같은 연결을 여러 줄로 풀어 쓴 것 |
| + `final plain = DriftLocalStore(` / `AppDatabase(` / `NativeDatabase(` / `File(path),` | 같은 파일·같은 연결(형태만 줄바꿈) — 시나리오 그대로 |
| + `setup: (db) =>` / `db.execute('PRAGMA busy_timeout=$sqliteBusyTimeoutMs'),` | **H-k 허용 (1)**: 잠금을 쥐는 `plain` 연결을 여는 줄에 busy timeout(프로덕션과 같은 정책 상수 5000)을 더함 |
| + `),` / `),` / `);` | 괄호 닫기 |
| + 주석 2줄(「잠금을 쥐는 쪽도 프로덕션 연결처럼 busy timeout …」) | 설명 주석, 동작 변경 없음 — 허용·금지 목록 어디에도 없고 약화가 아님 |

  `expect(`·기대값·이름·`@TestOn`·`retry:`·`skip:`·`timeout:`·`@Retry`·`@Timeout`·`@Tags` 변경 0, 경합 시나리오(holding·새 연결 `busyTimeoutMs: 2000`) 변경 0. 전역 설정 파일(`app/dart_test.yaml`·`flutter_test_config.dart`) 없음. BASE 에 있던 `app/test` 의 나머지 파일에 `retry:`·`skip:`·`timeout:`·`@Retry`·`@Timeout`·`@Tags`·`@Skip` 새 줄 0(`sprint-4B-1.sh` A7d 가 grep). → **바뀐 줄은 모두 H-k 허용 범위.**
- 결론: A7 **확인 불가**(BASE 재현 실패, 계약이 정한 결과). 분리 규칙에 따라 스프린트 실패 사유로 세지 않고 사람에게 알린다. 고친 시험 자체는 약화가 아니며 HEAD 에서 부하 20/0·단독 5/5.

## 웹 검증 (접근성 켠 검사 모드, `./init.sh --test` 8080)
- 스크립트: `harness/checks/sprint-4B-1.mjs`(기본 = TEST_EMAIL 로 열기·닫기 한 번, `SPRINT4B1_FULL=1` = 계약 5장 새 계정 ①~④). 계정은 `harness-s4b1-<시각>-a<n>@example.com`(비밀번호는 실행 때 만들고 저장·출력 안 함). 디버그 실행을 포함해 이번 회차에 만든 일회용 계정: ①×3·②×2·③·④ = 7개(스프린트 4 끝에 정리, 사람 결정).
- 마지막 결과 로그: 계정 ① `artifacts/sprint-4B-1-r1-acc1-try3.log`, ② `-r1-acc12-try2.log`, ③④ `-r1-acc234-try1.log`. 모든 실행 PE 0.
- 앞선 실행의 FAIL 중 평가자 스크립트 탓이었던 것(판정에 쓰지 않음): 화면 밖 행을 누를 때 Flutter 가 목록을 굴리며 다른 행이 눌림(A12·A27 1회차) → 행을 굴린 뒤 자리가 멈춘 것을 보고 누르고 열린 상세 제목을 확인하게 고침 / 행 체크 상자 역할을 button 으로 찾음(A23) / 같은 값을 한 글자씩 다시 쳐 중간 값이 저장됨(A13) → 전체 선택 + 같은 글 붙여 넣기로 고침 / U1 안내 줄이 남아 U3 판정을 가림 → U2·U3·U1 순서 / 목록에서 펼친 하위 행을 상세 안 노드로 셈(A10) / 무료 C18 의 「항목 추가」 칸이 패널 밖(A22) → 높이 1800.

| # | 결과 | 근거 |
|---|---|---|
| A8 | **실패(일부)** | 기본함·오늘 보기(Groceries)·폴더 보기(Project › Write report)·Personal(Trip prep·Meeting notes) 행 `{제목} 열기` → `할 일 상세` 하나, 제목 칸 값 같음. 오늘 보기의 체크리스트 항목 행 TodayItem: `TodayItem 열기` 0개, 눌러도 상세 안 열림(Q113). 접기·체크 상자(서버 completed)·`Workout 수정` 은 상세를 열지 않음. 닫기: 500 시트 가림막·Escape ✓, 900 팝업 ←·가림막·Escape ✓, 목록 그대로. **1280·1400 패널: 행을 눌러 연 직후 Escape 를 눌러도 닫히지 않는다(4초 대기). 패널 안(제목 칸)을 먼저 누른 뒤에는 Escape 로 닫힌다.** (`artifacts/sprint-4B-1-r1-a8close.log`, `-fail-a8.png`) → 필수 수정 1 |
| A9 | 통과 | 500: 아래 시트 x0·y522·w500·바닥까지, 900: 가운데 팝업 x190·w520(가운데 450), 1400: 열기 전 상세 없음 → 열면 오른쪽 패널 x960·w440·h900(목록 오른쪽), 다른 행(Workout) 누르면 패널이 Workout 으로(`-a9-{500,900,1400}.png`) |
| A9b | 통과(웹, V1 첫 갈래) | Playwright(접근성 켬) 마우스 끌기 1번째에 성공: 411 Groceries 시트 y487 → 위로 끌기 → 전체 화면 y0·h840·← 있음 → 아래로 끌기 → 시트 y487 → 다시 아래로 → 닫힘. 500 에서도 같음(시트 y522 → 전체 → 제목 FullE2 입력·← 닫기 → 서버 FullE2 384ms → 다시 위·아래·닫힘). 눈으로 12b 와 비교: ← 도구 막대·내용 위로 붙음·입력 막대 맨 아래(위 끌기 띠 24dp 만큼 내용이 조금 낮다, 임시 값 H-i — 판정 근거 아님) |
| A10 | 통과 | 할 일(Groceries): `목록 이동 기본함`·`우선순위 높음`·`상세 더보기`·`상세 완료`·「오늘, 12월 13일」·`상세 제목`·`상세 본문`(milk, eggs)·`태그 입력`·`체크리스트로 변환`. 체크리스트(Trip prep): `진행률 33%`·「날짜 및 주의사항」·`Charger 체크`·`Cash 체크`·`Passport 체크 해제`·`태그 important`·`텍스트로 변환`·`항목 추가`. 노트: 깃발·날짜 줄·모드 아이콘 없음, 태그 입력만, 본문 agenda 1/2. Write report: 패널 안 Research 줄은 버튼이 아니고 눌러도 상세 그대로, 「하위 할일 추가」·첨부·부모 줄 없음 → 생성자가 `detail_layout_test` A10 단언을 「하위 할 일 제목 글자 조상에 InkWell 없음」으로 좁힌 것은 이 화면 결과와 맞는다(타당) |
| A11 | 통과 | 1400 패널. 보관 목록의 체크리스트 ArcCL 을 연 채 REST `is_closed=true` → 메뉴에서 목록이 사라짐(당겨옴 1572ms), **상세 남음**. 제목에 X 입력 → 「보관된 목록의 작업은 편집할 수 없습니다.」, 칸 ArcCL 그대로. 우선순위 중간 → 같은 토스트. 항목 ai1 체크 → 같은 토스트, 화면 체크 안 됨. 서버 제목·priority 0·항목 미체크 그대로(V8). 노트 ArcNote → 「보관된 목록의 메모는 편집할 수 없습니다.」. 휴지통: TrashT·TrashN 을 연 채 REST `deleted_at` → 행 사라짐·상세 남음 → 「휴지통의 작업은 편집할 수 없습니다.」·「휴지통의 노트는 편집할 수 없습니다.」, 서버 제목 그대로 |
| A12 | 통과 | EditA → EditA2: 닫기 전에 서버 title 바뀜(자동 저장 2.8s), 두 번째 브라우저 목록에 340ms. 본문 `a\r\nb\rc`(REST) 에 Z 를 더함 → 서버 `"a\nbZ\nc"`(`\r` 없음) |
| A13 | 통과 | CursorB: 커서만 옮김(←←→ Home End) 3초·같은 값 붙여 넣기 3초·닫기 → 서버 version 1·changed_at 그대로. CloseC: CloseC2 친 직후 Escape → 서버 366ms. 오프라인: OffD → OffD2·닫기 → 복구 뒤 서버 OffD2. **C9**: 1400 패널 SwapA 에 SwapA2 친 직후 SwapB 행 → 서버 A=SwapA2, B=SwapB 그대로, 패널 SwapB |
| A14·A15 | 통과(단위, passes 와 무관) | `sprint-4B-1.sh` A14 14건·A15 5건 통과·§ 이름 |
| A16 | 통과(접근성 켬) / 접근성 끔: (작성 중) | 1280·411 × 일곱 칸(상세 제목·본문·항목 제목·항목 추가·태그·새 태그 이름·목록 검색) × 15·150·400ms 42건 모두 「ab12」, 상세 제목 textbox 하나(`-a16.json`) |
| A17 | 통과 | T5 → 대화상자 없이 체크리스트, 서버 kind=checklist·content ''·항목 l1~l5 / 텍스트로 변환 → 확인 없이 kind=text·항목 삭제 표시·content `l1\n…\nl5` / T19 → 19개 / T20 → 「죄송합니다. 하위 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 할일마다 최대 199개의 하위 할일을 추가하세요.」(글자 같음), 서버 kind text·content 20줄 그대로·항목 0, 화면 모드·본문 그대로 / R15 pro + 새로고침 → T20 체크리스트 20개 |
| A18 | 통과 | 「검사 대상/항목」·「모드를 전환하면, 현재의 인쇄 형식은 더 이상 사용할 수 없습니다. 계속 진행하시겠습니까?」·「계속」·「취소」 글자 그대로, 취소 → kind text·단추 그대로, 계속 → kind checklist 항목 `**bold** item`·`plain`. 서식 없는 본문은 대화상자 없음(A17 T5) |
| A19 | 통과 | Return book → 「노트로 변환되었습니다.」 kind=note(깃발 사라짐) → 「작업으로 변환되었습니다.」 kind=text. Write report → 「하위 작업이 있는 작업은 노트로 변환할 수 없습니다.」 kind=text. Trip prep ⋮ = 상단 고정·태그(노트로 변환 없음, Q113) |
| A20 | 통과 | K3 에 Enter 로 one·two·three → 서버 3행. two 체크 → 서버 progress 33·completed_at 있음, 화면 「진행률 33%」, 순서 one·three·two(체크 해제 단추), two 글자 가장 진한 값 192(one 34, 연한 글자). 두 번째 브라우저 같은 33%·같은 순서. 해제 → completed_at 지움, 순서 one·two·three, sort_order 그대로 |
| A21 | 통과 | K2 두 항목 체크 → 서버 completed, kb 해제 → open. K2b(미완료 하위) 마지막 항목 → open·progress 100. Krep(반복) → open(범위 미룸, Q111). 420ms 는 위젯 테스트(`checklist_ui_test` 419/420, `checklist_uncheck_test`) |
| A22 | 통과 | 무료 C18(REST 18개) + s19 → 서버 19, + s20 → 같은 한도 문구·서버 19행·화면 칸 19. R15 pro + 새로고침 → s20 들어감(서버 20). 서버 거절 경로는 단위(`checklist_limit_test`) |
| A23 | 통과 | 팝업 위에서부터 높음·중간·낮음·없음(`aria-current` 로 지금 값 없음 표시), 중간 → 서버 priority=3, 깃발·행 체크 상자 색이 priorityColors[3](픽셀 거리 0·0) |
| A24 | 통과 | 입력 막대 「업무」 Enter → tasks.tags·tags 행·칩 `태그 업무`, 메뉴 태그 「업무」 보기에 TagA, ⋮ → 태그 → `태그 선택 업무`(체크됨) 풀고 확인 → 떨어지고 보기에서 사라짐, 「work」 → 기존 「Work」 로 붙고 새 태그 없음 |
| A25 | 통과 | 이동 창 줄: 기본함·LA·LB98·LB97·LD·LF(폴더 FG 아래), LA aria-current·disabled·눌러도 창 그대로, 보관 LC 없음. Z(+Y) → LB97(97+2) 「죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 999개의 할 일을 추가하세요.」·안 옮겨짐 / Z → LD: Z·Y 둘 다 LD, LA 에서 사라지고 LD 에 보임 / X → LF(폴더 아래) / X → LB98(98+1) 같은 문구·안 옮겨짐 / X → LB97(97+1) 옮겨짐. (폴더 아래 LF 들여쓰기 0px — A29 차이) |
| A26 | 통과 | PinP ⋮ 상단 고정 → 「상단 고정됨」, 부모·하위 2·손자 pinned_at 모두 있음, ⋮ = 상단 고정 해제·노트로 변환·태그, 해제 → 「상단 고정 해제」, 넷 모두 null |
| A27 | 통과 | 오프라인 (a) A13 OffD, (b) OffCL 항목 체크 → 서버 is_checked·progress 50, (c) OffP 우선순위 중간·태그 offtag → 서버, 같은 행 제목 → 우선순위(OffSeq2·5) → 서버, 「다른 기기에서 바뀜」 없음. U2 상세 제목(서버가 먼저 U2server) → 서버 U2mine·안내 없음. U3 제목/우선순위 → 둘 다 남음·안내 없음. U1 우선순위(서버 1, 나 3) → 서버 1·「다른 기기에서 바뀜」 |
| A28 | 통과(웹) | 3장 이름 27개 + `목록 이동 {목록}`·`우선순위 {단계}`(Flutter 웹은 값을 이름 뒤에 붙인다) DOM 에 있음, INPUT 이 aria-label 을 가짐(상세 제목·본문·항목·태그·새 태그 이름·목록 검색). `상세 완료`·`상세 완료 해제` 는 3장 표 밖(확인 필요 2). 안드로이드는 H6 뒤 |
| A29 | **실패** | 아래 「원본 화면 비교」 — ⋮ 메뉴(19)·우선순위 팝업(16)·이동 창(18)·태그 후보(17) 모양이 원본과 다름 → 필수 수정 2 |
| A30 | 통과(직접) | 500·900·1400 × 100자 제목·항목 19개: 가로 넘침 0, 겹침·잘림 없음(`-a30-*.png` 직접 봄), 스크롤 끝에 「항목 추가」 줄까지 보임, 막다른 단추 없음(⋮ 세 줄·입력 막대 두 아이콘) |
| A34 | 통과 | 411×840 ×2.625 「목록 추가」 빈 이름 칸 안내 글 가장 진한 픽셀 우리 (193,195,199) = 원본 (193,195,199)(차 0). 상세 「날짜 및 주의사항」·「설명」 도 (193,195,199). `name_field_test`·`hint_color_test` 통과, name-typing 은 회귀에서 |

## 원본 화면 비교 (411×840 ×2.625, 계정 ① 의 ⑤ 데이터, `artifacts/sprint-4B-1-shot-*.png`, 점수 `artifacts/sprint-4B-1-r1-imgdiff.txt`)
| 화면 | 원본 | layout | pixel | 크게 다른 곳 (직접 봄) |
|---|---|---|---|---|
| 12 시트 | `12-detail-text` | 48.6 | 97.2 | 시트 위치·모서리·도구 막대·날짜 줄·제목·본문·입력 막대 같음. 입력 막대 위 구분선(우리만), 📎 없음(예외) |
| 12b 전체 | `12b-detail-text-full` | 35.4 | 98.5 | 같은 구성, 위 끌기 띠만큼 내용이 약 15dp 낮음(H-i 임시) |
| 13 체크리스트 | `13-detail-checklist` | 26.7 | 87.5 | 시트 높이가 원본보다 낮아 Passport·important 칩이 스크롤 아래(H-i 임시 값 — 기록만). 진행률 원형이 고리 꼴(원본 부채꼴), 깃발이 채운 회색(원본 빈 깃발) |
| 13b 전체 | `13b-detail-checklist-full` | 31.3 | 96.4 | 구성 같음(체크한 Passport 아래·연한 글자·33%·칩). 우리만 「+ 항목 추가」 줄(임시, Q84) |
| 14·14b 하위 | `14-*` | 24.7·28.5 | 96.3·98.2 | 하위 카드(연한 파랑)·Research 같음, 「하위 할일 추가」 없음(예외). 뒤 목록이 Project 폴더 보기(원본은 Work) — 평가자 찍기 조건 차이 |
| 15·15b 노트 | `15-*` | 54.0·19.0 | 95.3·98.5 | 깃발·날짜 줄 없음 같음, 입력 막대 태그만(⏰·📎·변환 예외) |
| **16 우선순위** | `16-priority` | 35.2 | 96.7 | **원본: 깃발 자리에 겹쳐 뜨는 흰 둥근 카드, 줄마다 색 깃발(빨강·노랑·파랑·빈 깃발) + 이름, 고른 줄 오른쪽 끝에 파란 ✓. 우리: 깃발 아래 왼쪽의 회보라 머티리얼 메뉴, 색 깃발 없음, ✓ 가 이름 바로 옆 검정.** 6장의 「네 줄(색 깃발 + …)·✓ 위치·깃발 색 4개 비교」를 할 수 없음 |
| **17 태그 입력** | `17-tag-picker` | 17.8 | 35.4 | **원본: 입력 막대 자리의 회색 채운 둥근 입력 칸 + 그 위에 뜨는 흰 카드 팝업(home·important 줄). 우리: 입력 막대 위에 밑줄 없는 칸 + 칸 아래 테두리 칩(home·important).** 원본은 칸에 포커스·자판(전체 화면, H-i 임시·자판 예외) |
| 17b 태그 추가 창 | `17b-tag-dialog` | 17.0 | 24.9 | 구성(제목·입력·체크 목록·취소/확인) 같음. 창 바탕 연보라(원본 흰색), 제목 보통 굵기(원본 굵게), 입력 칸 채움 없음(원본 회색 채운 둥근 칸), 창 폭 좁음 |
| **18 이동** | `18-move-list` | 17.8 | 18.7 | **원본: 아래에서 올라오는 둥근 시트, 왼쪽 ×·제목 「이동」, 회색 채운 검색 칸, 흰 카드 목록(목록 종류 아이콘·폴더 줄 Project(⌄)·그 아래 Work 들여쓰기·현재 목록 파란 ✓). 우리: 화면 가운데 대화상자, 오른쪽 ×, 돋보기 + 밑줄 없는 검색, 아이콘 없음, 폴더는 회색 머리글 글자, 폴더 아래 목록 들여쓰기 0, 현재 목록은 회색 글자 + 검정 ✓** |
| **19 ⋮** | `19-detail-more` | 16.2 | 40.0 | **원본: 아래에서 올라오는 둥근 시트, 위 아이콘 타일 줄(상단 고정·…)과 아래 카드 목록(노트로 변환·태그 등, 오른쪽 아이콘). 우리: ⋮ 아래의 작은 머티리얼 팝업 메뉴 세 줄(상단 고정·노트로 변환·태그)** — 6장의 비교 대상 「메뉴 모양(둥근 시트, 위 아이콘 줄 + 목록)」과 다름 |
| 20 목록 추가 | `20-list-new` | 22.2 | 95.9 | 안내 글 색 같음(A34) |

- 생성자가 알려 둔 한계 (4)(「⋮ 메뉴·우선순위 팝업은 showMenu 팝업, 캡처와 직접 비교」)를 이렇게 판정했다: 계약 A29 는 「예외를 뺀 구성 요소(… 팝업·창)가 원본과 같다」이고 6장 예외 목록에 메뉴·팝업·창의 **모양**은 없다(예외는 아이콘 모양·없는 줄·📎 등). → 실패.


## 계약 기준 — 공통·회귀·Q101 (1회차, 안드로이드 앞)
| # | 결과 | 근거 |
|---|---|---|
| A1 | 통과 | analyze 0, VM 2315·Chrome core 1242·뉴욕 1864, § 없는 이름 0 |
| A2 | 통과 | 새 패키지 0·fonts 0(BASE 57e06b8), 새 .env* 0, 70586dc..HEAD 추가 줄·메시지 비밀 꼴 0, sweep 0 |
| A3 | 통과 | 새 정책 상수 9개 § 와 표시 하나, 화면 문구 21개 표시 하나, 420 은 `checklist_uncheck.dart` [확인] 모듈 상수 |
| A4 | 통과(지금까지) | 모든 웹 실행 PE 0 |
| A5 | 통과 | `git diff 57e06b8..HEAD -- supabase` 비어 있음 |
| A6 | 통과 | 위 정적 절 |
| A7 | **확인 불가(분리)** | 위 A7 절 — BASE 를 계약 방식으로 재현 못 함 |
| A31·A32 | 대기 | H6 뒤(안드로이드) |
| A33 | (작성 중) | 아래 「회귀」 |
| A35 | 통과 | `sprint-4A-2.sh` END=70586dc, `sprint-4A-2.sh` 통과는 회귀에서 |
| A36 | (작성 중) | 아래 「Q101」 |
| A37 | 대기 | 생성자 단계 8 뒤 |
