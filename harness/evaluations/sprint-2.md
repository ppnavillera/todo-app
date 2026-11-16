# 스프린트 2 검수 (1회차)

- 실제로 돈 모델: **Fable 5.2 (`claude-fable-5-2`)** — 에이전트 정의의 Opus 가 아니다
- 평가자: evaluator (새로 시작, 이전 평가자를 이어받지 않음). 2026-11-16. 대상 HEAD `e714bea`, 비교 기준 `a9689c6`
- 계약: `harness/contracts/sprint-2.md` (승인, 2회차 검토의 「읽는 법」 적용)

## 판정: 실패

계약 기준 A1–A43, D1·D2 가운데 **A7 한 건이 실패**다(공휴일 표 `source` 에 자료 이름·판·조회 날짜 없음). 나머지 기준은 모두 통과했고 회귀(`run-all.sh`, 페이지 예외 0건)도 새 규칙으로 통과했다. `criteria.md` §1 「계약 기준은 전부 통과해야 한다」에 따라 실패로 적는다. 고칠 것은 아래 「필수 수정」 1건뿐이다.

## 정적 검사와 단위 테스트
- `flutter analyze`: 이슈 0
- `flutter test` (VM): PASS 1098 / FAIL 0 / 건너뜀 0
- `flutter test --platform chrome test/core`: PASS 927 / FAIL 0 / 건너뜀 0
- `TZ=Asia/Seoul flutter test test/core`: PASS 927, `TZ=America/New_York flutter test test/core`: PASS 927 (건너뜀 0/0)
  - `TZ` 가 먹는지 먼저 확인함: 같은 `flutter test` 환경에서 `DateTime(2026,3,8,2,30)` 이 `TZ=America/New_York` 이면 03:30 EDT(−240분), 없으면 02:30 KST 로 나온다
- `dart run tool/gen_shared_data.dart --check`: 종료 0
- `flutter build apk --debug --dart-define-from-file=.env.test`: 성공 (`sprint-0.sh` A10d, 회귀 실행 안에서)
- 정책 값 검사 (`policy-literals.sh`): 후보 64 → 위반 0
  - 후보는 모두 우연히 같은 숫자다: 미루기 표의 30·60·180·4320분(§5.6 [확인]), 집중 30초·60초·5분(§5.14 [확인]), 주 7일·분 60·시 24 변환, 최근 7일·종료일 +7일(§5.11.2·§5.9.3 [확인]), 1440 + min(끝난 분, 30)(§5.13.5 [확인]), 월 = 30일 근사(§5.10.3 [확인]), 발생일 3개(§5.10.5 [확인]), 3000번(§5.9.4 [확인]), 500ms(§5.2 [확인]), 상태 값 3·`smartListMode` 3([확인]), 정규식 묶음 번호
  - 문자열·갈래 정책도 따로 찾아봄: `1470`, 범위 선택지 문구, `TT_SKIP=OFFICIAL_WORKDAY`, 무료 배경음 이름은 `policies.dart` 밖 코드에 없다(주석만). [추정]·[미확인] 갈래 20개가 규칙 코드에서 `policies` 상수 이름으로 읽힌다(`smartListUnknownModeShown`, `smartListMode3HiddenForSoloUse`, `chipBottomTrimAppliedOnce`, `creationModifiedTimeChoicesEnabled` 포함). `limits.dart` 에 99·999·19·20 리터럴 없음
  - `lib/` 어디서도 읽지 않는 정책 상수 27개는 모두 이후 단계 화면·확장용 행이다(계약 단계 2 의 8번이 허용, 주석에 사용처 단계)

로그: `harness/checks/artifacts/sprint-2-eval-*.log`, `sprint-2-*.json`

## 명세 추적 대조

JSON 케이스(17개 파일, 301개)를 spec 표와 **줄 단위로** 맞췄다. 테스트는 JSON 의 `expect` 를 단정하고, JSON 값은 spec 에서 온 것임을 확인했다(구현 결과를 옮겨 적은 값이 아님: 날짜·요일은 손으로 다시 계산해 봄 — 2026-10-21 수요일, 주 시작별 토·일·다음 월요일, 종료일 +1개월 등).

| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| §5.2 | 예 150·300·600·1200·2400·2500, 500/501ms 경계, 600ms 복귀 | `s5_2_autosave.json` → `autosave_delay_cases_test`, `autosave_delay_test`, `autosave_controller_test`(Q1 이름) | 있음 |
| §5.6 날짜 | 예 2줄, 계산 표(오늘·내일·토·일·다음 월요일·지우기), 시각 유지 4갈래, 주 시작 월요일·오늘 일요일 | `s5_6_quick_date.json`(24) → `quick_date_test` | 있음 |
| §5.6 스마트 시간 | 08:59/09:00/12:59/13:00/16:59/17:00/19:59/20:00, 기본 4개, 설정 변경 | `s5_6_smart_time.json`(17) → `smart_time_test` | 있음 |
| §5.6 미루기 | 분 값 10개, −1, 45, −10, `+10M` | `s5_6_postpone.json`(15) → `postpone_label_test` | 있음 |
| §5.9.1·§5.9.5·§5.9.2 | 저장 형식 8개, 기준 대응·탭 판정, 사용자 지정 예 5개·간격 0·날짜 비움 | `rule_format_test`, `custom_rule_test` | 있음 |
| §5.9.3 | 프리셋 4종·순서·다시 열 때, 종료일 표 5줄(+분 단위 1) + 공식 근무일, 횟수 줄이기 3줄 | `preset_test`, `s5_9_3_end_count.json`(14) → `end_date_test` | 있음 |
| §5.9.6 A | 11줄(`UNTIL` 두 값은 케이스 2개) | `s5_9_6_a_normalize.json` a01~a12 → `normalize_test` | 있음 |
| §5.9.4 보정 | 1번 3갈래, 2번 3갈래, 3번 길이 7·8·9·14·15·16·17자·`COUNT=1`, 5·6·7번 | 같은 JSON b* + `normalize_test` | 있음 |
| §5.9.6 B | 4줄 | `s5_9_6_b_occurrences.json` b1~b4 → `occurrences_test` | 있음 |
| §5.9.4 돌리기 | 시작점·하한 4줄(`"1"` 완료 시각 없음 포함), 완료/그 밖 쌍, 횟수 1 감소, `UNTIL` 날짜형·날짜시각형 경계 2쌍, 제외 날짜, 3000번, `30,-1`, `31,-1`, `BYMONTHDAY=0` | 같은 JSON + `occurrences_test` | 있음 |
| §5.9.6 B 차등 | 고정 규칙 20개 × 시작일 3개 = 60, `rrule 0.2.18` 과 비교, 돈 수 단정 | `occurrences_diff_test` (VM·Chrome) | 있음 |
| §5.9.1 공휴일·근무일 | 설날·추석 연휴, `TT_SKIP` 3종, `TT_WORKDAY=±1`, `ERULE` | 같은 JSON + `occurrences_test` | 있음 (표 값은 Q37 초안) |
| §5.9.4 날짜를 바꿀 때 | 매주·매월 2모드·매년·매일, `due` 불변 | `rebuild_rule_test` | 있음 |
| §5.9.7 | 예 2줄, 포기, 종일·마감 없음·시간 지정, 이 회차만 3개, 세부 9개 | `s5_9_7_complete.json`(10) + `complete_test` | 있음 |
| §5.1 | N = 3, 최대 1000, 완료 사본 4개, 갈래 | `past_cycles_test` | 있음 |
| §5.13.1 | 91개 / 89개, 제외 날짜·`UNTIL` | `occurrences_test` 「회차 펼치기」 | 있음 |
| §5.9.8 | 날짜 8줄(2번 줄은 케이스 2개)·삭제 6줄·순서 4개·웹 2개, 범위별 결과 18개 | `s5_9_8_scope.json`(21) → `edit_scope_decide_test`, `edit_scope_result_test` | 있음 |
| §5.10.1·§5.10.3·§5.10.4 | 왕복 7개, 시간 지정 9줄, 종일 4줄, 1개월 전, `"0"`, 끝 기준 허용 | `s5_10_3_reminder_at.json`(33) → `reminder_at_test` | 있음 |
| §5.10.5 | 3줄 + 빈 목록 | `s5_10_5_recurring_reminders.json` | 있음 |
| §5.10.2 | 프리셋 5 + 5, n=0/1/2, 구성 순서 2·3번 조건 전부 | `reminder_options_test` | 있음 |
| §5.1·§5.11.4·§5.5·§5.11.2 | 편집·체크 순서, 조상 0/3/4, 오늘·내일·최근 7일·노트, `smartListMode` | `editable_test`, `depth_test`, `smart_lists_test` | 있음 |
| §4.5·§5.3·§5.4·§5.11.12·§5.11.9·§5.11.1·§5.11.10 | 33·67, 97+1/98+1, 997+1/998+1, 19/20, 4/5개, 0·5·3·1, −10003/−10006, 5·6/4/0 | `list_rules/*_test` | 있음 |
| §5.12 | 예 5줄 + 경계 5개, 순서 | `s5_12_agenda.json`(12) → `agenda_filter_test` | 있음 |
| §5.13.5 | 위치 4줄, 정렬 (2)(3)(4)(6), 겹침, 미리보기 870·15, 보정 한 번/두 번 | `s5_13_5_time_grid.json`(13) → `position_test`, `layout_test` | 있음 (A–B, B–C 는 2열 — 확인 필요 2) |
| §5.14.2 | 상태·사건 표, 긴 휴식 4·8·12, 자동 전환 5갈래, 1시간 경계, 종료 유형 9줄 + 30초 경계 9개 | `pomodoro_transition_test`, `s5_14_2_end_types.json`(26) → `end_types_test` | 있음 |
| §5.14.3 | 예 3줄 + 05:59/06:00/22:59/23:00, 같은 ID | `s5_14_3_end_alert.json`(11) → `end_alert_test` | 있음 |
| §5.14.4 | 기본값 9개, 3분 → 5분 | `focus_settings_test` | 있음 |
| §5.14.6 | 예 4줄 + 연결 예, 59/60/61초, 5분 관문 | `s5_14_6_pomodoro_save.json`(13) → `pomodoro_save_test` | 있음 |
| §5.14.7 | 예 5줄, 전환 표 6줄, 경계(30초·5분·1시간·12시간) | `s5_14_7_stopwatch.json`(14) + `stopwatch_test` | 있음 |
| §7.1·§7.3·§7.5 | 15개 코드·HTTP 상태·`limit`/`attempted` | `error_codes_test` | 있음 |
| 00 §10 | 46줄 ↔ 대응 표 46줄 | `policies_test`, `policies_table_test` | 있음 |

빠진 줄: 없음. 값이 spec 과 다른 줄: 없음.

## 검증 스크립트 결과
- 이번 스프린트: `harness/checks/sprint-2.sh` → PASS 20 / FAIL 1 (`A7b`). 첫 실행의 `A13` FAIL 은 내 스크립트의 정규식이 주석 속 `[확인]` 을 상수 이름으로 읽은 것이어서 스크립트를 고쳤다(기준은 그대로: 00 §10 표 46줄 = 대응 표 46줄, 이름 전부 존재)
- 회귀 검사: `run-all.sh`
  - 스프린트 0·1·1T·동기화 스크립트(새 규칙 적용 뒤, `sprint-2.sh` 넣기 전): **exit 0**, 8개 모두 OK (`artifacts/sprint-2-eval-runall-1.log`)
  - `sprint-2.sh` 를 넣은 뒤: **exit 1** — 앞의 8개는 그대로 OK, `sprint-2.sh` 만 `FAIL A7b` (`artifacts/sprint-2-eval-runall-2.log`)
  - 페이지 예외: `sprint-0-web.mjs`·`sprint-1T.mjs`·`sync-acceptance.mjs` 모두 `PASS PE 페이지 예외 0건`
- `guard.sh`: 통과

### 검사 스크립트를 바꾼 것 (사용자 지시 + 평가자 갱신)
| 파일 | 바꾼 것 |
|---|---|
| `sprint-0-web.mjs` | 「INFO PE … 기록만」 → 0건이면 `PASS PE`, 1건이라도 있으면 `FAIL PE` + 종료 코드 1. (`?? 10000` 은 이 파일에 없었다) |
| `sprint-1T.mjs` | 같은 PE 판정. `SYNC_SIGNAL_LIMIT_MS`·`SYNC_PULL_LIMIT_MS` 기본값 `?? 10000` → `?? 5000` |
| `sync-acceptance.mjs` | 같은 PE 판정, 같은 기본값 변경 |
| `sync-acceptance.example.mjs` | 기본값 변경. 템플릿에는 페이지 예외를 모으는 코드가 아예 없어서 `watch()`·`FAIL PE`·로그 저장을 넣었다 |
| `sprint-1T.sh` A10 | 「`list_rules` 는 삭제 표시 판정만」 조건을 뺌. 1T 가 2단계 범위를 앞당기지 않았는지 보던 조건이고, 스프린트 2 는 `progress.md` 순서 표대로 그 나머지를 만든다. 대신 계약 「회귀 확인」 4번대로 `isNotDeleted`·`withoutDeleted` 가 같은 파일·같은 모양으로 있고 화면이 같은 경로로 가져오는지 본다. 순수성 검사는 그대로 |
| `sprint-1T.sh` A31 | 허용 목록에 `rrule` 추가(CLAUDE.md §8 「표준 RRULE 패키지(테스트 비교용)」, 계약 판단 2·H1). `dependencies` 쪽에 있으면 실패하게 함 |

새 기본값 5000ms 로 잰 값: S1 827ms, S2 1370ms, S3 복구 뒤 277ms, S5 28ms·23ms.

**같은 패턴이 더 있는지** (스프린트 0·1 스크립트): `INFO PE`·「기록만」·`?? 10000` 은 남은 곳이 없다. 다만 다음은 그대로 두었고 사람이 정할 일이다.
- `sprint-0-web.mjs`·`sprint-1T.mjs`·`sync-acceptance.mjs` 의 `STEP_LIMIT = 20000`(화면 안 한 단계 대기, 환경 변수 없음). `sync-contract.md` §2 표에 없는 값이다
- `sprint-1.mjs` 의 WebSocket 열기 대기 `15000`. 브라우저를 띄우지 않는 스크립트라 페이지 예외 대상은 아니다
- `sprint-1T.mjs`·`sync-acceptance.mjs` 의 로컬 반영 대기 `3000`(고정값)

## 동기화 (`harness/sync-contract.md`)
이번 스프린트에 시작하는 줄은 없다(계약 「동기화 영향」). 이미 통과한 줄을 회귀로만 돌렸다.

| 수단 | 시나리오 | 결과 | 걸린 시간 / 근거 |
|---|---|---|---|
| E2E | S1 / S2 / S3 / S4 / S5 | PASS | 827ms / 1370ms / 복구 뒤 277ms / 화면·REST·프레임 모두 없음 / 28ms·23ms |
| 에뮬레이터 | — | 해당 없음 | 이번 스프린트 계약 H4. `sprint-0-android.sh` 는 SKIP |
| 단위 테스트 | U5~U7 (1T) | PASS | `test/data/sync/*` VM 통과 |
| SQL | — | 돌리지 않음 | 서버 변경 없음(A1) |

- 명세 일치: `supabase/`·`lib/data` 변경 없음(A1). 대조할 새 모델·마이그레이션 없음

## 원본 화면 비교
화면이 없는 스프린트. 해당 없음.

## 계약 기준
| # | 방식 | 결과 | 근거 |
|---|------|------|------|
| A1 | 자동 | 통과 | `a9689c6..e714bea` 118개 파일이 모두 허용 경로. `harness/criteria.md`·`sync-contract.md` 는 사람 커밋 `8e67637` 만 바꿈. `features.json` 불변 |
| A2 | 자동 | 통과 | analyze 0, VM 1098, Chrome 927, apk 빌드 성공 |
| A3 | 자동 | 통과 | 임시 사본에서 두 번 생성 → 서로 같고 커밋된 생성 파일과도 같음. `--check` 0. import 는 `dart:io`·`dart:convert` |
| A4 | 자동 | 통과 | `--root <임시>` 에서 `2400` → `2401` 로 바꾸면 `--check` 종료 1 + `s5_2_autosave.json` 출력. 공휴일 표 변조도 종료 1. spec 케이스에 `zones` → 생성 실패. `source` 삭제 → 생성 실패. `shared_data_sync_test` 6개 통과. `test/core` 의 `dart:io` 0건. 작업 폴더 불변 |
| A5 | 자동 | 통과 | 요구 § 14개 모두 있음, 301개 케이스 모두 `id`·`source`. 케이스마다 VM(두 기기 시간대)·Chrome 에서 실제로 돈 횟수를 JSON 보고에서 세어 맞춤 |
| A6 | 직접 | 통과 | 위 「명세 추적 대조」. 빠진 줄 0, 다른 값 0 |
| **A7** | 자동 | **실패** | 형식·생성 상수·`--check` 는 통과. **`source` 에 자료 이름과 판·조회 날짜가 없다**: 「생성자(AI)가 기억과 달력 계산으로 쓴 값 … 공식 자료를 조회하지 않았다(조회 날짜 없음)」. 40줄 중 24줄이 `unverified` |
| A8 | 자동 | 통과 | 꼬리표별 통과 수 서울 260 = 뉴욕 260(Q38 전용 12 제외), VM 두 기기 시간대·Chrome 모두 같음. `lib/core/rules` 에 로컬 `DateTime(`·`toLocal(`·`timeZoneOffset`·`DateTime.parse(` 0건 |
| A9 | 자동 | 통과 | Q38 `[America/New_York]` 전용: quick_date 3, reminder_time 3, recurrence 2, agenda 2, list_rules 2. `zones` 가 든 케이스의 `source` 에 모두 `Q38`. (현재 동작 고정, 명세 추적 근거로 세지 않음) |
| A10 | 자동 | 통과 | Chrome 927. 3000번 상한 테스트 Chrome 통과. JSON 에 2^53 넘는 수 0 |
| A11 | 자동 | 통과 | `rules_purity_test` 9개 통과, 47개 파일(생성 파일 포함) 금지 항목 0. 순수성 테스트가 `dart:io`·`Timer(`·`Future.delayed(`·로컬 시각 4종을 검사 |
| A12 | 자동 | 통과 | `time_zones.dart`(앱·기기 시간대, 가짜 구현), `time_zone_database.dart`. `clock.dart`·`scheduler.dart` 에서 지워진 코드 줄 0. 화면·데이터 층이 가져오는 곳 0. clock·sync 테스트 97개 통과 |
| A13 | 자동 | 통과 | 00 §10 표 46줄 = 대응 표 46줄(순서·첫 낱말 일치), 이름 전부 존재, 상수 81개 모두 위 주석에 §·표시. `00 §` 가 주석에 없는 5개는 00 §10 표에 없는 새 갈래(Q39·Q45·§5.11.2)와 1T 의 `autosaveSavesValueAtRunTime`(A14 로 못 바꿈) |
| A14 | 자동 | 통과 | 기존 12개 선언 줄이 `a9689c6` 과 같음. `sprint-1T.sh` A11 통과 |
| A15 | 자동 + 직접 | 통과 | 위 「정책 값 검사」 |
| A16 | 단위 | 통과 | 91/89, 건너뛰기와 `COUNT` 두 갈래, 지난 요일 보정 반대 갈래(10-31), 주 시작 요일 인자 |
| A17 | 단위 | 통과 | `error_codes_test` 5개(15개·HTTP 상태 순서·모르는 문자열 null·detail·`permanentErrorCodes`) |
| A18 | 단위 | 통과 | JSON 6개 + 기존 `autosave_delay_test` 5개 |
| A19 | 단위 | 통과 | `autosave_controller_test` 8개. 주석 「Q1, 2026-11-11 결정」 |
| A20 | 단위 | 통과 | 두 시간대가 다른 입력 케이스(UTC 10-24 16:00: 오늘 10-25(서울)·토요일 10-24(뉴욕)) 포함. 주 시작 요일 **기본값**은 근거로 세지 않음(Q39 는 결정됨이지만 지역별 변화 [미확인]) |
| A21 | 단위 | 통과 | 경계 8개. `pickSmartTime` 은 설정을 받지 않아 경계가 움직일 수 없다 |
| A22 | 단위 | 통과 | 15개 |
| A23 | 단위 | 통과 | `rule_format_test` 11, `custom_rule_test` 12, `preset_test` 8 |
| A24 | 단위 | 통과 | 종료일·횟수 14 + 보정 30 + 보정 2번 3개 |
| A25 | 단위 | 통과 | 발생일 38 케이스. 공휴일 케이스의 **기대 날짜**는 Q37 초안 표에 기댄 값이라 규칙(표의 날을 건너뜀) 확인으로만 센다 |
| A26 | 단위 | 통과 | `rrule` 패키지와 60개 비교(VM·Chrome), 난수 없음, 돈 수 단정. 참조 구현 폴백 아님 |
| A27 | 단위 | 통과 | `rebuild_rule_test` 7×2, `complete_test`, `past_cycles_test`, 회차 펼치기 4개 |
| A28 | 단위 | 통과 | 판정 21 + 결과 18. (사)의 「첫 회차 + 이후 삭제」 케이스는 근거로 세지 않음(확인 필요 4) |
| A29 | 단위 | 통과 | 33 케이스 + 끝 기준 허용 2개 |
| A30 | 단위 | 통과 | 반복 알림 4 + 선택 목록 15. 선택 결과는 정렬하지 않음(Q43, 계약대로) |
| A31 | 단위 | 통과 | `editable_test` 6, `depth_test` 5, `smart_lists_test`(두 시간대 7 + Q38 2 + 모드 5), 1T 삭제 표시 테스트 7 |
| A32 | 단위 | 통과 | 진행률 4, 한도 8, 메뉴 6, 정렬 9, 목록 판정 8, 불러오기 4. 정렬 방향·값 없는 항목·사전순(Q41), 생성·수정 시각 기본값(Q45)은 근거로 세지 않음 |
| A33 | 단위 | 통과 | 12 케이스 + 순서 4개 |
| A34 | 단위 | 통과 (문구 하나는 확인 필요 2) | 위치 4줄, 정렬, 미리보기, 보정 한 번 628 / 두 번 626. 「A–B, B–C → 3열」은 spec §5.13.5 2번대로 하면 2열이다(C 는 A 와 겹치지 않아 첫 열). 구현·테스트는 spec 을 따랐고 감점하지 않았다 |
| A35 | 단위 | 통과 | `pomodoro_transition_test` 25개 |
| A36 | 단위 | 통과 | 종료 유형 26 케이스 + 3, 종료 알림 11×2 + 1 |
| A37 | 단위 | 통과 | 뽀모도로 13 + 2, 스톱워치 14 + 23. 60초 정각(Q46)은 근거로 세지 않음 |
| A38 | 단위 | 통과 | `focus_settings_test` 4개 |
| A39 | 자동 | 통과 | `test/core`·`tool`·`architecture` 944개 이름에 모두 §. 추적 표의 테스트 파일이 모두 돌았다(파일 이름은 계약 「예정」과 일부 다름: 종료·횟수는 `end_date_test`, 기준 대응은 `rule_format_test`, 공휴일·펼치기는 `occurrences_test`, 끝 기준 허용·반복 알림은 `reminder_at_test`) |
| A40 | 자동 | 통과 | `run-all.sh` exit 0(스프린트 0·1·1T·동기화, 새 PE 규칙·5000ms), 페이지 예외 0건 |
| A41 | 자동 + 직접 | 통과 | Q37~Q58 있음. 커밋 33개 제목 형식 맞음. `progress.md` 기록 있음. 「고치기 전 실패 확인」 주장 없음 |
| A42 | 자동 | 통과 | `dependencies` 추가 0, `dev_dependencies` 추가 `rrule` 하나. 키 모양 0건, 새 `.env.*` 0 |
| A43 | 자동 | 통과 | 927 = 927, 건너뜀 0 = 0. `TZ` 가 먹는 것 확인함 |
| D1 | 직접 | 통과 | `policies.dart`, `recurrence/occurrences.dart`, `reminder_time/reminder_time.dart`, `focus/pomodoro_save.dart` 를 읽음. [확인] 값은 모듈 안에 § 주석과 「policies 값과 무관」, [추정] 갈래는 `policies` 상수, 임시 처리에 질문 번호(Q46·Q48·Q49·Q50·Q51) 주석. 같은 분기를 복사한 곳은 찾지 못함 |
| D2 | 직접 | 통과 | A6 과 별개 표본 12개(§ 7개): §5.10.2 프리셋 `PT0S`·`-PT5M`·`-PT30M`·`-PT1H`·`-P1D`, n=0/1/2 산술, §5.14.4 기본값 25/5/15/4/4/4, §5.11.2 숫자 ID 10개, §5.5 조상 0/3/4, §4.5 33·67, §5.9.3 프리셋 순서, §5.11.10 5·6/4, §5.9.2 `BYDAY=2TU`·`-1FR`, §5.11.12 4/5개, §7.1 상태 순서, §5.9.5 대응, §5.14.2 4·8·12. 모두 spec 값 그대로 |

## 품질 점수
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 9 | 8 | 규칙이 spec 문장·표를 따른다. 계약과 spec 이 어긋난 곳(A34)은 spec 을 따름 |
| 명세 추적 | 9 | 8 | 빠진 줄 0, 테스트 이름 § 누락 0. Q38 케이스·임시 처리 값은 세지 않고 매긴 점수 |
| 동기화 | 9 | 8 | 새 줄 없음. S1~S5·U5~U7 회귀 통과 |
| 기능성 | 8 | 7 | 화면 없는 스프린트. 규칙 진입점이 VM·Chrome·두 시간대에서 같은 결과 |
| 제품 완성도 | 6 | 6 | 스텁은 없으나 **기억으로 쓴 공휴일 표가 앱 상수로 들어가 있다**(`verified: false`). 합격선에 걸친 점수이고 필수 수정 1 이 끝나면 오른다 |
| 디자인 품질 | 해당 없음 | 6 | 화면 없음 |
| 완성도(craft) | 해당 없음 | 6 | 화면 없음 |
| 코드 상태 | 8 | 6 | analyze 0, 죽은 코드 못 찾음. 아직 읽히지 않는 정책 상수 27개는 이후 단계용 |

## 필수 수정 (실패 사유)
1. **[`shared-data/holidays-kr.json` 의 `source`] 자료 이름과 판·조회 날짜가 없다 (계약 A7 굵은 문장, 단계 1 의 7번).**
   - 재현: 파일의 `source` 를 읽는다 → 「공식 자료를 조회하지 않았다(조회 날짜 없음)」. `bash harness/checks/sprint-2.sh` → `FAIL A7b`.
   - 기대: 계약대로 **공개 자료를 실제로 보고** 줄을 맞춘 뒤 `source` 에 자료 이름·판·조회 날짜를 적는다(예: 「인사혁신처 월력요항 2026년·2027년, 조회 2026-11-…」). 특정하지 못한 줄만 `unverified` 로 남긴다. 고친 뒤 `dart run tool/gen_shared_data.dart` 로 다시 생성하고, 표에 기대는 케이스(`seollal-…`, `chuseok-…`, `skip-holiday`, `skip-official-workday`, `workday-first`)를 표에 맞춘다.
   - 생성자가 자료를 조회할 수 없으면 지어 적지 말고 그대로 둔 채 사람에게 넘긴다. 그 경우 이 기준은 **사람이 H2 를 끝내(`source`·`verified` 를 채워) 닫거나, 계약 A7 문장을 사람이 고쳐야** 닫힌다.
   - 왜 실패로 적었는가: 계약 A7 비고가 미룬 것은 「표 내용의 정확성」뿐이다. `source` 문장은 1회차 검토에서 「기억으로 쓴 초안」을 막으려고 넣은 것이고, 낸 것이 바로 그 초안이다. 생성자가 숨기지 않고 적은 것은 맞는 처리지만 기준은 채워지지 않았다.
   - 참고(증거 아님): 내가 아는 범위에서 틀린 줄은 눈에 띄지 않았다. 내 기억도 공식 자료가 아니므로 통과 근거로 쓰지 않았다.

## 권장 수정
- `recurringReminders` 는 발생일을 **시작일부터** 최대 3000번 돌린 뒤 오늘 이후 3개를 고른다. 오래된 시·분 단위 반복(예: `FREQ=HOURLY` 로 125일 넘게 지난 시리즈)은 오늘에 닿기 전에 3000번이 끝나 알림이 비게 된다. spec §5.10.5 2번은 「오늘부터 발생일을 구하고」다. Q51 에 이 경우를 더해 적을 것
- 회차 펼치기·3000번 상한 테스트(`occurrences_test` 뒤쪽 두 그룹)는 시간대 꼬리표 없이 한 번만 돈다. 벽시계 값만 써서 결과는 같지만, 계약 A8 의 「recurrence 날짜 계산」에 넣어 두 번 돌리는 편이 맞다
- 이전 스프린트 테스트 4개 이름에 § 가 없다(`app_test`, `inbox_screen_test`·`login_screen_test` 의 「criteria.md 웹 테스트 준비」, `login_screen_test` 의 `Q30 …`). 이번 범위 밖이라 A39 에 넣지 않았다. 4단계에서 정리

## 확인 필요
1. **공휴일 표 대조 (H2, 사람)**: 2026·2027년 40줄을 인사혁신처 월력요항·한국천문연구원 특일 정보와 맞춘다. 특히 `unverified` 24줄(음력·대체공휴일·2026-06-03 지방선거일).
2. **Q53 (계약 A34·`features.json` ITEM-092 단계 문구)**: 「A–B, B–C 로 이어진 겹침이 한 묶음 3열」은 spec §5.13.5 「겹치는 일정 나누기」 2번과 맞지 않는다(2열). spec 을 따른 구현이 맞다고 판단했다. ITEM-092 의 `steps` 문구는 평가자가 고칠 수 없으니 사람이 고친다. 그 전에는 이 항목의 `passes` 를 그대로 올릴 수 없다.
3. **임시 처리 값(통과 근거로 쓰지 않음)**: Q37(공휴일 표), Q38(서머타임 현재 동작), Q41(정렬 방향·값 없는 항목·사전순), Q45(생성·수정 시각 설정 꺼짐), Q46(60초 정각 통과), Q47~Q58. Q39 는 결정됨이고 지역별 기본값 변화만 [미확인]. Q40 은 `미정` 반환, Q43 은 정렬을 만들지 않은 상태 — spec §5.10.2 끝줄 「고르지 않은 항목은 빼고 정렬한다 [확인]」의 정렬 기준이 정해지면 구현해야 한다.
4. **계약 단계 28번 (사)**: 「첫 회차에서 이 회차와 이후 삭제 = 모든 회차 삭제」는 spec §5.9.8 삭제 표에 없는 선택지다. 테스트는 있으나 근거로 세지 않았다.
5. **검사 스크립트의 다른 대기 값**: `STEP_LIMIT = 20000`, 로컬 반영 `3000`, `sprint-1.mjs` 의 `15000` 을 `sync-contract.md` §2 에 넣을지, 줄일지.
6. **`sprint-2.sh` 가 회귀에 들어가면** A7b 가 닫힐 때까지 `run-all.sh` 가 exit 1 이다. 의도한 것이다.
7. **모델**: 이번 검수는 Opus 가 아니라 Fable 5.2 로 돌았다.

## features.json 변경
- 없음. 스프린트가 실패라 `passes` 를 바꾸지 않았다.
- 다음 검수에서 통과하면 올릴 수 있는 것: ITEM-052~091, 093~099 (근거가 섰다). ITEM-051 은 필수 수정 1 이 닫혀야 한다. ITEM-092 는 확인 필요 2 의 문구가 고쳐져야 한다. ITEM-068 은 규칙은 확인됐고 기대 날짜는 표 대조(H2) 뒤에 확정된다.
