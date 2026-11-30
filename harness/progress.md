# 진행 기록

새 세션은 이 파일부터 읽습니다. 최신 항목이 위에 옵니다.

## 현재 상태
- 단계: **스프린트 3 통과(2026-11-20, 검수 2회차, 평가 `harness/evaluations/sprint-3.md`) — ITEM-100~106·110·111 `passes: true`**(ITEM-107~109 는 `3B`, `false`). 다음은 스프린트 3B(안드로이드 데이터 층, 사람이 에뮬레이터 디스크·영어 자판을 먼저 준비)이고 사용자가 "go" 라고 할 때 시작한다. 구현 기록은 아래 「스프린트 3 구현」. 스프린트 2 통과(2026-11-17, 검수 2회차, 평가 `harness/evaluations/sprint-2.md`) — ITEM-051~099 `passes: true`. 스프린트 1T 통과(2026-11-12, 평가 `harness/evaluations/sprint-1T.md`) — ITEM-041~050 `passes: true`. 이전: **스프린트 1 완료(통과, 2026-11-10)** — ITEM-004~036·038~040·522 `passes: true`(37개). ITEM-037 은 스프린트 9 로 옮겨 `passes: false`. 평가 `harness/evaluations/sprint-1.md`. 스프린트 0 완료(통과, 2026-11-09) — ITEM-001~003 `passes: true`. 평가 `harness/evaluations/sprint-0.md`. `features.json` 은 522개(2026-11-08 split-spec 후 사용자 검토 반영), 평가 `harness/evaluations/split-spec-review.md`
- 막힘 질문: 없음. Q1·Q2·Q4·Q5·Q6~Q15·Q18·Q35·Q39 는 결정됨. 열림: Q17·Q19~Q27(Q19~Q27 은 스프린트 1 의 임시 처리로 구현·통과, Q17 은 4단계 F1 계약 전). Q22(plan_limits 에 id·user_id 없음)·Q25(todayTotalMs tz 인자, 없으면 UTC)는 2026-11-10 임시 처리 그대로 결정됨. Q21 (9)는 spec §5.4 대로 고치기로 결정(R10 은 Pro 면 T6 항목 수 검사를 건너뜀) — 스프린트 1T 계약에 작은 서버 수정으로 넣는다. 결정됐지만 빈 곳이 남은 것: 공유받은 목록·팀 목록을 목록 수에 세는지(Q15, E8 계약 전. 지금은 "내가 소유한 목록만" 센다)
- 0단계: 위험 확인 4가지(사람이 확인)와 Supabase 로그인·재설정 돌아오기(스프린트 0, 평가자 통과)까지 모두 끝났다
- 서버 연결: 검사용 프로젝트에 link 됨, `guard.sh` 통과(2026-11-08). `app/.env`·`app/.env.test` 값 채워짐
- 다음 할 일: 스프린트 3B(ITEM-107·108) **구현 끝(2026-11-30, 평가 전, 아래 「스프린트 3B 구현」 — 사람 로그인 뒤 G5·G4 (다) 콜드 스타트·logcat 표지까지 확인)** → 검수. 계약 `harness/contracts/sprint-3B.md` 승인(2026-11-29, 평가자 2회차 `718d5cf`). 그 뒤 3C(ITEM-109). 검사용 Supabase 프로젝트는 사람이 Restore 함(2026-11-30, Healthy). **H5 결정(사용자 2026-11-30)**: 에뮬레이터 멈춤·디스크·네트워크 같은 환경 탓의 「확인 불가」는 3회 실패 한도에 세지 않는다. 단 통과로도 치지 않고 평가 결과 「확인 필요」에 적는다. 같은 환경 문제가 2회 연속 나오면 다시 돌리지 않고 멈춰 사람에게 알린다. P6: `run-all.sh` 를 `SPRINT3B_ANDROID=1` 로 돌리지 않는다(같은 계정이 웹 E2E 와 겹침). JWT 300초(H3)는 3C 검수 직전에 사람이 바꾸고 끝나면 3600초로 되돌린다. (스프린트 3 의 옛 계약 메모는 끝남: Q33 탭 잠금, 테스트 이름 §·시간대 꼬리표, 1T 에서 미룬 화면 오류 처리·close 대기)
- (지난 일) 스프린트 `1T`(얇은 전체 경로: 로그인 → 할 일 1개 생성 → 두 번째 브라우저 반영 → 삭제 반영, 합격 조건 sync-contract S1~S5, "1T 예외"는 아래 「스프린트 1T」 절). 서버는 스프린트 1 로 끝났다.
- (1T 에서 끝남) **1T 계약에 넣을 서버 수정(사용자 결정 2026-11-10, Q21 (9))**: R10(체크리스트로 바꾸기)은 Pro 면 T6 항목 수 검사를 건너뛴다. 무료는 지금처럼 「항목 수 − 1 < 한도」. 새 마이그레이션 + SQL 테스트로 만든다(이미 반영한 파일은 고치지 않는다). ITEM-031 의 「Pro 는 검사하지 않는다」를 코드가 따르게 하는 수정이라 그 항목의 `passes` 는 true 그대로 둔다. 서버 반영은 `db-push-test.sh`(ask)
- **스프린트 8(집중) 계약에 반영(Q25 결정)**: 클라이언트는 `todayTotalMs` 를 요청할 때 항상 기기 시간대(`tz`)를 보낸다
- **1T 계약에 적을 것(스프린트 1 평가 결과에서)**: 목록 upsert 가 `is_inbox` 를 바꾸면 서버가 400 으로 거절하고 첨부 `created_at` 은 서버가 덮어쓴다(클라이언트 로컬 DB 와 서버 값이 다를 수 있으니 당겨오기가 서버 값을 따른다). Q27 (12): 체크리스트 항목·첨부를 삭제 표시로 넣었다가 되살리면 한도 검사를 거치지 않는다(아직 열림, 스프린트 6 복원 때 정할 것). 검사용 프로젝트에 가입 검사 사용자 `harness-s1-*@example.com` 이 남아 있다(H8, 지워도 됨).
- **알아 둘 것(사람이 고칠 일)**: `run-all.sh` 가 `sprint-1.mjs` 와 `sprint-1.sh` 의 로그를 같은 `sprint-1.log` 에 덮어쓴다(잠긴 파일). 계약 A2 문장 충돌(「시각 순서」 vs 「반영한 파일은 새 파일로」)은 다음 계약부터 맞춘다. Supabase CLI 는 사람이 3.1.0 으로 올렸다(2026-11-10). 올린 뒤 `guard.sh` 통과, `db-push-test.sh` 「Remote database is up to date.」, `db-test-remote.sh` 파일 12개 ok 625 not ok 0 확인. CLAUDE.md §7.1 의 버전 서술을 3.1.0 으로 고쳤다
- 스프린트 1 환경(사람이 마련, 2026-11-09): `psql`(`/opt/homebrew/opt/libpq/bin/psql` 18.6, PATH 에는 없음), `harness/checks/db-test-remote.sh` 준비됨(접속·pgtap 1.3.3 확인, 테스트 파일이 없으면 실패로 끝남), 검사용 프로젝트 `pgtap` 켜짐
- **Q18 결정: ITEM-037(탈퇴 서버 함수)은 스프린트 1 에서 `passes: false` 로 남는다.** 옮겨 간 스프린트 `9`(ITEM-275 앞, 같은 스프린트 안에서 함께 만든다). `features.json` 의 `sprint` 값 변경은 사람이 했다(그 한 줄만). 계약의 조건부 단계 7·B1~B3·H10 은 켜지 않는다. 참고(사용자): `supabase functions deploy` 는 Docker 없이 API 번들로 배포할 수 있다
- 알아 둘 것: `signOut()` 기본 범위가 이번 SDK 에서 `local`(계약은 global 로 적음, A16 으로 갱신 토큰 폐기는 확인됨). 다른 기기 세션까지 끊어야 하는지는 명세에 없음 — 4단계 F1 계약 전에 `open-questions.md` 에 적을 것. 안드로이드 검사는 호스트 디스크·에뮬레이터 자판(영어)에 좌우됨
- 스택: Flutter(웹 + 안드로이드) + Supabase 클라우드

## 스프린트 순서

스프린트 = `docs/B-flutter.md` §6 의 단계다. **이 표가 순서의 기준이다** (`B-flutter.md` 는 고치지 않는다). id 는 원래 단계 번호를 그대로 쓰고 새 스프린트 하나만 `1T` 로 끼워 넣었다. 커밋 메시지는 Conventional Commits(CLAUDE.md §5)이고 범위가 스프린트 id 다(`feat(<id>): …`), 파일은 `sprint-<id>.*`.

| 순서 | id | 원래 단계 | 범위 |
|---|---|---|---|
| 1 | `0` | 0단계 | 위험 확인. 남은 항목만 (위 "현재 상태") |
| 2 | `1` | 1단계 | 서버: 테이블, RLS, T1~T10(+T21), R1~R15, SQL 테스트. (E1 탈퇴 서버 함수 ITEM-037 은 스프린트 `9` 로 옮김, Q18 결정 2026-11-09) |
| 3 | `1T` | **새로 넣음** | 얇은 전체 경로 (아래) |
| 4 | `2` | 2단계 | 공통 규칙. `1T` 로 앞당긴 범위 뺌 |
| 5 | `3` | 3단계 | 데이터 층. `1T` 로 앞당긴 범위 뺌. 안드로이드 오프라인 확인(ITEM-107~109)은 `3B` 로 나눔 (스프린트 3 계약 H1, 2026-11-17 사람 결정) |
| 5-1 | `3B` | 3단계 (나눔) | 안드로이드 데이터 층: 비행기 모드 편집·복구, 앱 재시작 뒤 대기열 유지 — ITEM-107·108, sync-contract §1.2 A1~A3. 에뮬레이터 디스크·자판(영어) 준비가 필요하다 |
| 5-2 | `3C` | 3단계 (나눔) | 안드로이드 주기 동기화(workmanager, 당겨오기만 — 3B 계약 H2) — ITEM-109. 3B 계약 H1(2026-11-29 사람 결정)로 3B 에서 나눔. 토큰 만료 경합 검사(B19~B22)는 검수 직전에 사람이 검사용 프로젝트 JWT 만료를 300초로 줄이고 끝나면 3600초로 되돌린다(H3) |
| 6 | `4` | 4단계 | 기본 화면 F1~F5. `1T` 의 최소 화면을 정식으로 바꿈 |
| 7 | `5` | 5단계 | 날짜·반복·알림 F6, F7 |
| 8 | `6` | 6단계 | 완료·삭제·휴지통 F8, F9, F13. `1T` 의 임시 삭제를 §8.5 로 바꿈 |
| 9 | `7` | 7단계 | 캘린더 F10, F11 |
| 10 | `8` | 8단계 | 집중 F12 |
| 11 | `9` | 9단계 | 마무리. ITEM-037 탈퇴 서버 함수를 ITEM-275(설정 화면 탈퇴) 앞에서 함께 만든다 |
| 12~22 | `E0`~`E10` | B-flutter §9.4 | 확장 기능. §9.4 가 "6장 뒤에 이어 붙인다"고 정한 순서 그대로. **이번 범위에 포함**이며 `features.json` 에도 넣는다 (2026-11-07 사용자 확인) |

### 스프린트 1T — 얇은 전체 경로

**경로**: 로그인 → 할 일 1개 생성 → 두 번째 브라우저에 반영 → 삭제 반영.
**이유**: 동기화 구조의 문제는 늦게 발견할수록 고치기 어렵다.

| 앞당기는 곳 | 앞당기는 범위 (이것만) | 원래 단계에 남는 것 |
|---|---|---|
| 2단계 공통 규칙 | `list_rules` 중 삭제 표시 켜진 할 일을 목록에서 빼는 판정 | 나머지 전부 |
| 3단계 데이터 층 | drift 의 `lists`·`tasks` 테이블, 쓰기 대기열, 커서, 원격 대응(할 일 넣기, R4), 당겨오기(00 §8.2, 묘비 포함), 실시간 신호(00 §8.1), 같은 행을 두 번 받을 때 `version` 큰 쪽 남기기 | 나머지 테이블, 충돌 처리(00 §8.3) |
| 4단계 기본 화면 | 로그인 화면, 받은편지함 최소 목록, 제목만 넣는 입력 | 반응형 틀, 메뉴, 상세, 빠른 추가, 하위 할 일 |
| 6단계 삭제 | 삭제 버튼 → R4 바로 보내기 (**임시**) | 삭제 대기열·되돌리기 안내·확정 시점(00 §8.5). 6단계에서 임시 동작을 바꾼다 |

- 지시에는 2·3단계만 적혔지만, 경로 자체에 로그인 화면과 삭제가 들어 있어 4·6단계에서도 위 범위만 앞당겼다. 사용자 검토 대기.
- 임시 삭제는 spec §5.11.7("확정 전에는 서버에 보내지 않는다")과 다르다. 그래서 F9 의 정식 동작 항목은 `passes: false` 로 6단계에 남긴다.
- 합격 조건: `harness/sync-contract.md` 의 S1~S5.

**1T 예외**: 삭제는 §5.11.7 과 다르게 즉시 R4. 6단계에서 §8.5 로 교체 예정. 1T 평가의 명세 충실도에서 이 항목은 제외.

- **1T 줄 메모**: criteria.md "Flutter 웹 테스트 준비"(`ENABLE_SEMANTICS` 일 때 `ensureSemantics()`)는 스프린트 0 에서 함. 1T 는 그대로 쓴다. 라벨은 인증 확인 화면에만 달았다.

## 이견 (생성자 ↔ 평가자)
-

## 기록
### 2026-11-30 스프린트 3B 구현 (generator, 평가 전) — ITEM-107·108
- **만든 것**: 안드로이드 네트워크 복구 신호(`lib/platform/connectivity/recovery_events.dart` 순수 변환 + `android/connectivity_android.dart` 어댑터, 웹 구현은 `web/` 로 옮김), 받은편지함 임시 수정 대화상자(`{제목} 수정` → `제목 수정`·`저장` → `updateTask`), `integration_test/edit_title_test.dart` + 실행 스크립트 `app/tool/run_integration_test.sh`, 단위·위젯 테스트(`test/platform/connectivity/{recovery_events,connectivity_android}_test.dart`, `test/app/{sync_session_recovery,offline_cold_start}_test.dart`, `test/features/task_list/edit_dialog_test.dart`, `test/data/local/queue_reopen_test.dart`), `auth_errors_test.dart` 네트워크 단정 정리. 서버·`lib/core`·`lib/features/auth`·`lib/dev`·소스 매니페스트·`app/android`·`app/web` 변경 없음. 새 정책 상수 없음.
- **게이트 결과**
  - **G1**: analyze 0, apk·web 빌드 성공, `pubspec.lock` 의 drift 2.35.3·drift_flutter 0.3.1·sqlite3 3.8.0·sqlite3_flutter_libs 0.6.0+eol 불변(추가만: connectivity_plus 7.3.2·connectivity_plus_platform_interface 2.1.0·nm 0.6.0·sync_http 0.3.1·webdriver 3.2.0·SDK 패키지).
  - **G4** (에뮬레이터, 임시 확인용 통합 테스트를 계약 실행 스크립트로 한 번 돌림 — 그 파일과 원시 값 `debugPrint` 는 커밋하지 않고 지웠다, `artifacts/sprint-3B-integration-20261130-004832.log`·`sprint-3B-probe-host.log`): (가) 플러그인은 **구독 직후 현재 상태를 내보낸다**(조회 `[wifi]` 다음 이벤트 `[wifi]`). (나) **P5 값 순서**: 비행기 모드 켜기 → `[none]` 1번, 끄기 → `[mobile]` 다음 `[wifi]`, 표지는 `[mobile]` 에서 1번(`wifi` 로 바뀔 때는 없음). (라) 연결된 채 켠 앱에는 표지 0. (다) **근사로만 확인**: 프로세스 안에서 끊긴 채 세션을 새로 열어(새 구독) 조회 `[none]`·늦은 첫 이벤트 `[none]` → 비행기 모드 끄기 → `[mobile]`(표지 1번)·`[wifi]`. 같은 코드 경로(끊긴 채 새 구독)지만 콜드 스타트는 아니었다 — **진짜 콜드 스타트는 아래 「기기 게이트 이어서」에서 확인함**. 결론: 단계 2 의 5번 방식(구독 먼저 + 조회로 첫 값, 늦은 조회 버림)을 고칠 필요가 없었다. **주의: `integration_test` 실행에서는 `debugPrint` 가 logcat 이 아니라 `flutter test` 출력으로 간다**(일반 디버그 apk 는 logcat 태그 `flutter`).
  - **G5**: (처음 기록) 에뮬레이터 확인 못 함 → **아래 「기기 게이트 이어서」에서 확인함** — 저장된 세션이 있는 앱이 필요한데 통합 테스트는 끝나면 앱을 지우고(G3b), 손 로그인용 계정 값 읽기는 권한 분류기에 거절됐다. 코드는 바꾸지 않았고(Q72 메모) 위젯 테스트 B11 만 더했다.
  - **G3b**: `flutter test` 가 끝나면 앱이 **지워진다**(패키지 1 → 0). PHASE 로 나누지 않는다. 평가자 스크립트는 그 뒤 `adb install -r` → 로그인이 필요하다(지금 에뮬레이터에는 계정 값 없는 일반 디버그 apk 가 데이터 없이 깔려 있다).
  - **G6**: 두 번 모두 `✓ Built …app-debug.apk` 줄 바로 다음 줄에 `[G6] 임시 정의 파일 삭제` 를 남겼고 그다음이 `Installing …` 줄이다. **P2 줄 모양**: 1행 `00:00 +0: loading <파일>` → Gradle → `✓ Built build/app/outputs/flutter-apk/app-debug.apk` → `[G6] …` → `Installing build/app/outputs/flutter-apk/app-debug.apk...` → 첫 테스트 이름 줄 `00:00 +0: <테스트 이름>`. 실행 뒤 임시 파일 없음, 로그 계정 값 일치 0(두 번), `app/build` git 제외, `git ls-files app/build app/.dart_tool` 0, 일반 apk 로 덮음.
- **기기 게이트 이어서 (2026-11-30, 사람이 `harness/checks/android-login.sh` 로 로그인한 뒤, 계정 값은 다루지 않음)**. 시각은 모두 기기 시계(ms), logcat 은 `-c`·`-G 4M` 뒤 `-v epoch -s flutter:V AndroidRuntime:E` 로 처음부터 끝까지 백그라운드 수집(`artifacts/sprint-3B-g5-logcat.log`, 단계 기록 `sprint-3B-g5-steps.log`). 첫 값을 보려고 원시 연결 값 `debugPrint`(`[G4-TEMP]`) 를 넣은 임시 apk 를 `adb install -r`(데이터 유지)로 깔았다가, 끝나고 되돌려 일반 apk 로 다시 깔았다(커밋 안 함, `grep G4-TEMP app/lib` 0).
  - 준비: 연결된 채 앱에서 할 일 `3B-g5-…` 추가 → 비행기 모드 켬(1795999241641) → 도달 불가 확인 → `{제목} 수정`·`저장`(Enter)으로 `…-v2` 로 고침(1795999254078) → 화면에 `…-v2`, 로컬 `write_queue` = `update_row` 1건 `pending`.
  - **G5 (토큰 유효 콜드 스타트, 끊긴 채)**: 세션 `exp` 가 기기 시각보다 미래(남은 약 21분, 값 출력 없음) → `am force-stop`(1795999264370, pid 없음 확인) → 끊긴 채 `am start`(1795999266628, 새 pid). 12초 뒤 **받은편지함 화면(로그인 화면 아님), 고친 제목 `…-v2` 보임, `write_queue` 의 `update_row` 1건 `pending` 그대로.** → 11번을 지금 코드가 이미 만족(코드 변경 없음, Q72).
  - **G4 (다) 진짜 프로세스 콜드 스타트**: 새 프로세스의 첫 값 = 조회 `[none]`(1795999269.388), 이어 구독 직후 이벤트 `[none]`(…269.498), **이때 표지 없음**. 비행기 모드 끔(1795999292971) → 이벤트 `[mobile]`(…294.274) → **`[sync-recovery] recovered` 1번**(…294.275) → `[wifi]`(…297.355, 표지 없음). 기기 안 도달 회복 1795999295235(ping 첫 성공, 참고용 — 호스트 이름 `nc` 는 쓰지 않음). 끈 뒤 약 20초 안에 `write_queue` 0건(보내짐, `failed` 없음). G4 (라) 도 같은 기록에서 다시 봄: 연결된 채 켠 프로세스는 조회·이벤트 `[wifi]` 이고 표지 0.
  - **일반 apk 의 logcat 표지**: 원시 값 로그 없는 일반 디버그 apk 로 연결된 채 시작(표지 0) → 비행기 모드 켬(1795999348713) → 끔(1795999354835) → logcat 에 `<기기 epoch 초.ms> <pid> <tid> I flutter : [sync-recovery] recovered` 꼴 한 줄(1795999356.026), 그 구간에 1번.
  - logcat 청결: 수집 파일 전체에 `FATAL EXCEPTION`·`Unhandled Exception`·`SQLITE_BUSY`·`database is locked`·`SQLiteDatabaseLockedException`·`ANR in`·`refresh_token_already_used`·`Invalid Refresh Token` 0건.
  - `동기화 오류` content-desc 는 오류가 나지 않아 이번에도 못 봤다.
  - 정리: 검사용 할 일은 `{제목} 삭제`(1T 임시, 바로 R4)로 지웠다 — 서버에는 휴지통 행으로 남는다(purge 는 하지 않음). 끝 상태: 비행기 모드 꺼짐, **일반 디버그 apk(계정 값 없음) 설치·로그인된 채 받은편지함**, `write_queue` 0. 중간에 자판 떠 있는 메뉴를 닫으려 뒤로 가기를 한 번 눌러 앱이 홈으로 나간 일이 있었다(프로세스는 그대로, 데이터 영향 없음).
- **사람 결정 반영 (2026-11-30)**: (2) B18 기준 줄 = 「설치 줄보다 앞이고 첫 테스트 이름 줄보다 앞」 — 관찰한 순서(`✓ Built` → `[G6] …` → `Installing …` → 첫 테스트 이름)가 이것을 만족한다. (3) 로그인 칸 content-desc 는 4단계 F1 로 미룬다 — 그때까지 EditText 순서(1 = 이메일, 2 = 비밀번호)로 찾는다. (4) `sprint-3.mjs` DEL 은 평가자가 판단한다(코드·검사 스크립트 손대지 않음). 로그인은 사람 스크립트 `harness/checks/android-login.sh` 만 쓴다.
- **4단계 F1 에 넘길 것**: 로그인 칸 content-desc 는 F1 계약에 넣는다.
- **안드로이드 로컬 DB**: `/data/data/io.github.ppnavillera.halilapp/app_flutter/todo_<사용자 ID>.sqlite`(`run-as … ls app_flutter`), **저널 모드 `delete`**(`PRAGMA journal_mode`, 두 번째 연결로 읽음) — 지금은 `-wal`·`-shm` 이 생기지 않는다(3C 에서 WAL 로 바꾸면 생김).
- **uiautomator `content-desc`(에뮬레이터에서 확인)**: `받은편지함 화면`·`받은편지함`·`할 일 목록`·행 제목·`{제목} 수정`·`{제목} 삭제`·`할 일 추가`·`로그인 버튼`·대화상자의 `제목 수정`(칸을 감싼 View, 같은 bounds)·`저장`. **`로그인 이메일`·`로그인 비밀번호` 는 content-desc 가 비어 있다**(Flutter 가 입력칸 이름을 힌트로만 내보냄, 그 화면은 `lib/features/auth` 라 범위 밖 — 아래 「계약과 달리」). `동기화 오류` 는 오류가 없어 화면에 나오지 않아 못 봤다. 덤프 시간 2.0~2.4초(앱 안).
- **integration_test 실행 명령**: 저장소 맨 위에서 `bash app/tool/run_integration_test.sh [integration_test/<파일>]`. 보고는 `artifacts/sprint-3B-integration-<시각>-report.log`.
- **계약과 달리 한 것 / 구현 중 정한 것**: (1) 로그인 두 칸의 `content-desc` 는 계약 단계 3 의 8번·B12 비고와 달리 보이지 않는다. `lib/features/auth` 는 B1 범위 밖이라 고치지 않았다 — 평가자는 `sprint-0-android.sh` 처럼 EditText 순서(1 = 이메일, 2 = 비밀번호)로 찾아야 한다. (2) 임시 정의 파일은 `.env` 네 줄이 아니라 같은 네 키의 JSON(`defines.json`)이다(값의 특수문자로 깨지지 않게). (3) `refactor(3B)` 커밋에서 옮기기와 함께 조건부 내보내기 경로 한 줄을 고쳤다(그 커밋도 빌드되게). (4) 수정 대화상자 칸은 빈 채로 열린다(Q73 메모). (5) 계약 단계 6 의 「웹에서 새 수정 대화상자를 한 번 직접 돌려 보기」·D1 웹 스크린샷은 하지 못했다 — 웹 로그인에 계정 값이 필요한데 내 보조 스크립트의 계정 값 읽기가 거절돼 다시 시도하지 않았다. 웹 1T 흐름은 `run-all.sh` 의 기존 E2E 로만 봤다. (6) `lib/app/sync_session.dart` 주석에서 플러그인 이름을 뺐다(`style(3B)`, B4 grep 오탐 방지). (7) Q72 는 코드 변경이 없어 `lib/app/auth_gate.dart` 의 두 자리에 Q72 주석만 달았다(`style(3B)` `7597cf7`, B21). 마지막 코드로 `flutter build web`·`flutter build apk --debug`(`--dart-define-from-file=.env.test`) 다시 성공(`artifacts/sprint-3B-final-{web,apk}.log`), 에뮬레이터에는 이 일반 apk 를 데이터 없이 깔아 둠.
- **임시 처리(통과 근거로 쓰지 않음)**: Q68(복구 = `none` → 연결됨, 첫 값 = 구독 때 현재 상태, 표지 문구), Q72(갱신이 네트워크로 실패하면 받은편지함), Q73(같은 제목·공백·빈 칸 → 호출 없음, 칸이 빈 채 열림), Q61(대화상자 문구·위치·이름).
- **새 질문**: 없음(Q74 안 씀). Q68·Q72·Q73 에 구현 메모(`94fba33`).
- **평가자에게 알릴 것**: (가) **해석 3 과 실제 출력**: 문자 그대로 「`00:00 +0:` 꼴의 첫 줄」은 Gradle 빌드보다 **먼저** 찍히는 `00:00 +0: loading …` 줄이라 어떤 구현도 그보다 앞에서 지울 수 없다. 삭제 줄은 설치 줄·첫 테스트 이름 줄보다 앞이다. 어느 줄을 기준으로 볼지는 평가자·사람이 정한다(확인 필요). (나) 통합 테스트 실행 중의 `debugPrint` 는 logcat 이 아니라 `flutter test` 출력에 있다 — B13 (다)·B14 (마)는 일반 디버그 apk(logcat 태그 `flutter`)로 본다. 일반 apk 에서 표지가 logcat 에 찍히는 것은 내가 직접 보지 못했다(로그인된 일반 앱이 없어서). (다) `sprint-1T.sh` A31·`sprint-2.sh` A42 는 계약 「회귀 확인」 1·2 의 의도된 변경으로 FAIL(평가자 갱신 몫).
- **자체 점검(통과 선언 아님, `artifacts/sprint-3B-final-*.log`)**: analyze 0, VM 1426 통과·건너뜀 0·이름에 § 없는 테스트 0, Chrome(`test/core` + `test/platform/connectivity/recovery_events_test.dart` + 스프린트 3 의 순수 데이터 층 4개) 1008 통과, `test/core` 서울 936·`TZ=America/New_York` 936, apk·web 빌드 성공, `policy-literals.sh` 후보 82건(모두 `lib/core/rules`, 스프린트 3 과 같음), `lib/data`·`lib/platform`·`lib/app`·`lib/features` 에 300·500·3000·5000 리터럴 0, `lib/data/sync` 시계 직접 호출 0(주석만), `lib/data`·`lib/features`·`lib/app` 에 플러그인 이름·`dart:io`·`kIsWeb`·`defaultTargetPlatform` 0. B1 바뀐 파일은 모두 허용 경로(`features.json` 은 `0baa0f8` 사람 커밋분).
- **`run-all.sh`(P6 대로 `SPRINT3B_ANDROID` 없이) 종료 코드 1** (`artifacts/sprint-3B-final-runall.log`): OK 8개(0-android SKIP 성격 0 pass·0-web·0·1.mjs·1.sh·1T.mjs·3.sh 40·sync-acceptance 7). FAIL 3개: `sprint-1T.sh` A31·`sprint-2.sh` A42 = 계약 「회귀 확인」 1·2 의 **의도된 변경**(평가자 갱신 몫). `sprint-3.mjs` **DEL**(「삭제할 할 일이 화면에 안 보임」, 페이지 예외 0) = **스프린트 전 코드에서도 재현되는 흔들림**: 같은 순서(`SPRINT3_ONLY=A31,A36,DEL`)를 이번 코드로 6번 돌려 5번 실패·1번 통과, `A36,DEL` 만·`A31,DEL` 만은 통과, **`718d5cf` 의 `app/lib`·`pubspec` 으로 되돌려 같은 순서를 2번 돌리면 1번 실패**(전체 `sprint-3.mjs` 는 1번 통과). 원인은 찾지 못했다(A31 뒤 A36 의 숨김·보임을 거친 탭에서 실시간 신호 → 당겨오기가 안 오는 것으로 보임, 기준선 `run-all` 때는 통과). 로그 `artifacts/sprint-3B-{bisect-*,compare-baseline-*,rerun-*}.log`. 평가자 판단 필요.
- **3C·이후가 알아야 할 것**: G3b — 통합 테스트는 끝나면 앱을 지운다(3C 의 백그라운드 통합 테스트도 혼자 끝나야 한다). 저널 모드는 지금 `delete`. **P4**: B14 의 Y 삭제는 1T 임시 동작(삭제 버튼이 바로 R4 대기열)이라 6단계가 되돌리기 대기(00 §8.5)로 바꾸면 B14 문장(「`trash_tasks` 1건이 넣은 순서대로」·「복구 뒤 Y 는 R4 삭제 상태」)이 바뀐다. 통합 테스트의 `debugPrint` 는 `flutter test` 출력으로 간다.
- **사람이 할 일**(처음 기록, (1)~(3)은 2026-11-30 사람 결정·로그인으로 처리됨 — 아래): (1) G5·G4 (다)(진짜 콜드 스타트)·`동기화 오류` content-desc 확인을 하려면 에뮬레이터에서 **한 번 손으로 로그인**해 주세요(지금 깔린 일반 디버그 apk, 데이터 지우지 않음). 또는 내 보조 스크립트의 계정 값 읽기를 허락해 주세요. (2) 해석 3 의 기준 줄 결정. (3) 로그인 두 칸에 content-desc 를 달려면 `lib/features/auth` 를 범위에 넣을지 결정(4단계 F1 로 미뤄도 평가자는 EditText 순서로 조작 가능).
### 2026-11-30 스프린트 3B 구현 진행 (generator, 평가 전 — 진행 기록)
- 시작 루틴: `guard.sh` 통과, `./init.sh --test`, 기준선 `run-all.sh` exit 0(11개 OK, `artifacts/sprint-3B-baseline-runall.log`). E1 호스트 여유 15Gi → 빌드 뒤 12~14Gi(기준 10Gi). E2 `emulator-5554` 켜짐, E3 `/data` 3.3G.
- 단계 1 `build(3B)` `0eb0ab1`: G1 analyze 0·apk·web 빌드 성공, drift 2.35.3·sqlite3 3.8.0 불변. `app/android` 변경 없음.
- 단계 2 `refactor(3B)` `7b839f9`, `feat(3B)` `e485c36`, `test(3B)` `d41825f`. G4 는 아래 막힘 때문에 아직.
- 단계 3 `feat(3B)` `8aa64a7`, `test(3B)` `ff7c39f`·`d926914`. uiautomator 이름 확인은 아래 막힘 때문에 아직.
- **막힘(사람 확인 필요)**: 에뮬레이터에서 손으로 로그인하려고 루트 `.env.test` 의 계정 값을 저장소 밖 보조 스크립트로 읽어 `adb shell input text` 로 넣는 명령이 권한 분류기에 거절됐다(무단 접근). 이 방법은 다시 시도하지 않았고 다른 계정 값 경로도 만들지 않았다. **계약 방법(단계 5 의 15번, `app/tool/run_integration_test.sh`)은 막히지 않고 돌았다**(아래 단계 5).
- 단계 4 `test(3B)` `d598141`(끊긴 채 콜드 스타트 위젯)·`6e182cd`(다시 연 파일 DB 대기열 순서). 코드 변경 없음. G5(에뮬레이터)는 로그인된 앱이 있어야 해 대기.
- 단계 5 `test(3B)` `a6d48c6`. 실행: 저장소 맨 위에서 `bash app/tool/run_integration_test.sh`(기본 `integration_test/edit_title_test.dart`). 결과 통과. **G3b: `flutter test` 가 끝나면 앱이 지워진다**(실행 전 패키지 1 → 실행 뒤 0, `run-as: unknown package`) → PHASE 로 나누지 않고 시나리오 하나가 혼자 끝난다(로그인 → 추가 → 수정 → 화면·로컬 DB 확인 → 정리). **G6(P2 줄 모양)**: 같은 출력 파일에서 1행 `00:00 +0: loading …/edit_title_test.dart`, 2~8행 Gradle, 9행 `✓ Built build/app/outputs/flutter-apk/app-debug.apk`, **10행 `[G6] 임시 정의 파일 삭제 …`**, 11행 `Installing build/app/outputs/flutter-apk/app-debug.apk...`, 12행 첫 테스트 이름 줄 `00:00 +0: 00 §8.1 쓰기 …`. 실행 뒤 임시 파일 없음, 로그 계정 값 일치 0, `app/build` git 제외·`git ls-files app/build app/.dart_tool` 0, 일반 디버그 apk 로 덮음(`artifacts/sprint-3B-integration-20261130-004304{,-report}.log`).
### 2026-11-20 스프린트 3 검수 1회차 수정 (generator)
- A1 실패 1건 처리: `features/auth/auth_service.dart` 를 `3fb5fed` 내용으로 되돌리고(`AuthFailure.errorCode` 제거), `supabase_auth_service.dart` 는 `authErrorCodeOf` 로 `invalidCredentials` 만 정한다. `auth_errors_test.dart` 는 같은 동작을 `authErrorCodeOf` 로 단정(테스트 수 그대로). 아래 구현 기록의 「계약과 달리 한 것」 (7)은 사라졌다. VM 1391·Chrome 985·`TZ=America/New_York` test/core 936·analyze 0·apk·web 빌드 성공(`artifacts/sprint-3-fix1-*.log`). 새 질문 없음.
### 2026-11-17 스프린트 3 구현 (generator, 평가 전) — ITEM-100~106·110·111 (3A, 안드로이드 3B 는 별도)
- 시작 루틴: `guard.sh` 통과, `./init.sh --test`, `run-all.sh` exit 0(기준선). 기준선 테스트 VM 1098 · Chrome 927 (`artifacts/sprint-3-baseline-*.log`).
- **한 일 (커밋 순서)**: 단계 1 `test` § 없는 이름 10개 / `test` 회차 펼치기·3000번 상한 두 시간대 / `fix` 받은편지함 오류 줄(`저장 오류`)·`DriftLocalStore.close()` 대기 상한(`localStoreCloseWaitMs`) → 단계 2 `feat`+`test` 로컬 테이블 11개·스키마 2(버전 1 이어받기)·자연 키 인덱스·키 대응 한 곳(`data/local/table_keys.dart`) → 단계 3 `feat`+`test` `Remote` 확장(행 읽기·프로필·일반 넣기·version 조건 수정·여러 행 upsert·행 지우기·RPC·탈퇴)·`rpc_calls.dart`(R1~R15 이름·인자)·`error_mapping.dart` → 단계 4·5 `feat` 하나로 묶음(대기열 종류 확장·14개 테이블 당겨오기·충돌 처리가 `sync_engine.dart` 한 파일이라 나눌 수 없었다)+`test` → 단계 6 `feat`+`test` 웹 보내기 잠금·메모리 DB 폴백·구독 범위 → 단계 7 `feat`+`test` 받은편지함 안내·표시 → `docs(spec)` Q59~Q67.
- **사용자 지시 반영**: 평가자 확정 해석 6건 그대로(1 `trash_tasks` 도 RPC 충돌 처리, 2 `fetchChanges` 는 행을 거르지 않음, 3 `deletions` 포함 14개, 4 `동기화 안내` 줄 위젯 테스트 있음, 5 사람 커밋 제외는 평가자 몫, 6 `updateTask` 는 화면에서 안 부름). **P1**(RPC 충돌 때 로컬 효과로 바꾼 다른 기존 행을 `fetchRow` 로 되돌림, 다시 읽기가 끊기면 항목을 보류로 남김) 구현+테스트(`conflict_rpc_test.dart`). **P2**(자연 키 충돌은 서버 값을 따름 — 로컬 행을 서버 행으로 바꾸고 그 ID 의 보류 넣기·수정·지우기는 지움, 보내기 쪽 유일 위반 `23505` 는 항목을 지우고 그 테이블을 다시 읽음) 구현+테스트(`natural_key_queue_test.dart`, `pull_tables_test.dart`), 선택 이유는 Q59 구현 메모. **P3**(`deleteListGroup` 이 `lists.group_id` 도 비움) 구현+테스트. **P4**는 평가자 몫(`sprint-3.sh` 에서 A10 위젯 부분 `inbox_errors_test.dart` 를 돌린다). **P5** 는 계약 「3B 계약으로 넘길 것」 9번에 한 줄 보탰다.
- **메모리 폴백을 일으킨 브라우저 차단 방법 (A34)**: `drift_worker.js` 요청을 막는다(Playwright `context.route('**/drift_worker.js', r => r.abort())`, 404 응답으로 막아도 같다). 이때 IndexedDB 에 `todo_<사용자 ID>` 가 생기지 않고, 앱에는 `오프라인 사용 불가` 표시가 보이며 보내기 담당/대기 노드는 없다. 할 일을 추가하면 서버에 1.4초 안에 저장된다(REST 확인). 막지 않은 컨텍스트에는 표시가 없다. 페이지 스크립트만으로 `indexedDB`·`getDirectory`·`SharedWorker`·`Worker` 를 가리는 것은 작업자 안에 닿지 않아 재현에 쓰지 않았다(그때는 확인이 불가능했다). 앱 쪽 강제 스위치·`dart-define` 없음. 직접 해 본 로그 `artifacts/sprint-3-probe-memory-1.log`.
- **직접 돌려 본 웹 E2E (평가자 스크립트 아님, 통과 선언 아님)**: 같은 컨텍스트 탭 둘 — `navigator.locks.query()` 에 `todo-send-queue:<사용자 ID>` 가 보유 1·대기 1, 한 탭 `동기화 보내기 담당 탭`·다른 탭 `동기화 보내기 대기 탭`, 대기 탭에서 추가하면 서버에 약 1.8초, 쓰기 요청은 담당 탭만, 두 탭 화면에 모두 보임, 담당 탭을 닫으면 남은 탭이 담당이 되어 추가가 1.6초 안에 올라감. 두 탭 동시 삭제는 `trash_tasks` 요청 1번·`동기화 오류` 없음·서버 `deleted_at` 켜짐. 숨김(`visibilityState`=hidden + `visibilitychange`)에서 `phx_leave`, 숨긴 동안 서버에서 만든 할 일은 화면에 안 보이고 다시 보이게 하면 0.6초 안에 나타나며 `phx_join`. 페이지 예외 0. 로그 `artifacts/sprint-3-probe-{tabs-2,dedupe-1,hidden-1}.log`. **담당/대기 노드는 `flt-semantics` 의 텍스트로 찾는다**(`getByLabel` 은 안 맞음 — 기존 `동기화 오류` 줄과 같은 방식: `locator('flt-semantics', {hasText: /^동기화 보내기 담당 탭/})`).
- **자체 점검 (통과 선언 아님, 로그 `artifacts/sprint-3-final-*.log`·`sprint-3-selfcheck-static.log`)**: `flutter analyze` 0. `flutter test`(VM) 1391개 전부 통과·건너뜀 0, 이름에 § 없는 테스트 0개(재확인 필요 시 `flutter test -r json`). `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart test/data/remote/error_mapping_test.dart test/data/sync/conflict_merge_test.dart test/data/sync/conflict_autosave_test.dart` 985개 통과. `flutter test test/core` 936개(서울)·`TZ=America/New_York flutter test test/core` 936개로 같음. `flutter build apk --debug --dart-define-from-file=.env.test` · `flutter build web --dart-define-from-file=.env.test` 성공. 플랫폼 분리 grep(A5)·동기화 시계 grep(A6)·300/500/3000/5000 리터럴(A7)·`pubspec`/`supabase`/`core/rules` 변경(A1·A3·A4) 모두 0건(`policies.dart` 만 바뀜). `policy-literals.sh` 후보 82건은 모두 core/rules 안의 우연히 같은 숫자다(새 상수 `localStoreCloseWaitMs`=5000·`conflictRetryMax`=5 가 `5` 를 후보로 늘림). `run-all.sh` 결과는 `artifacts/sprint-3-final-runall.log`.
- **A1~A40 한 줄씩 정리한 로그**: `artifacts/sprint-3-selfcheck-A1-A40.log`. 웹 E2E 성격의 A10(웹)·A31·A34·A36 은 내가 만든 probe 로 한 번 직접 본 것이지 판정이 아니다(평가자가 `sprint-3.mjs` 로 판정). 만들지 않은 확인: A31 (라) 담당 탭 REST 를 막는 무효 검사, (바) 다른 컨텍스트에서 추가한 할 일이 대기 탭에 반영, A34 새로고침 뒤 서버 데이터 재표시. D2: `오프라인 사용 불가` 표시를 390·800·1280 에서 찍음(`artifacts/sprint-3-d2-badge-*.png`, 겹침·잘림 없음). 안내·오류 줄 스크린샷은 안 찍었다.
- **평가자가 알아 둘 것(찾는 법)**: 보내기 담당/대기 노드는 `getByText('동기화 보내기 담당 탭', {exact:true})` 로도, `locator('flt-semantics', {hasText:/^동기화 보내기 담당 탭/})` 로도 찾아진다(`getByLabel` 은 안 됨, 로그 `artifacts/sprint-3-probe-locators-1.log`). `오프라인 사용 불가` 는 `getByText(..., {exact:true})` 로 찾아진다. A25: `write_queue_errors_test.dart` 에서 바뀐 것은 409 `trash_tasks` 테스트 하나 + 그 파일의 `sync_notice.dart` import 한 줄이다.
- **계약과 달리 한 것 / 구현 중 정한 것**: (1) 커밋 계획의 6·7번(대기열 확장 / 충돌 처리)을 한 `feat` 로 묶었다(같은 파일이라). 단계 2 의 test 도 `test(3)` 하나로. (2) 메모리 모드 되돌림에서 서버 행을 못 받으면 `base` 로 되돌림(Q62). (3) 잠금 점검 간격에 새 상수 없이 `syncRetryIntervalMs` 를 재사용. (4) 잠금 보유 상태를 알리려고 `SendLock` 인터페이스에 `isCoordinated` 를 두고, 대기열 변화 구독·주기 점검은 조율하는 잠금(웹 영속)에서만 켠다. (5) `putRow` 가 `INSERT OR REPLACE` 에서 `ON CONFLICT(키) DO UPDATE` 로 바뀌어 자연 키 겹침을 조용히 지우지 않는다(빠진 열은 바뀌는 행이면 그대로). (6) 기존 버그 하나 고침: 보내는 도중 일시 오류가 나고 그 사이 `flush(force)`(복구·앞으로 옴)가 오면 재시도 예약이 취소된 채 사라지던 것(`_forceAgain`). (7) `AuthFailure` 에 선택 필드 `errorCode` 를 더했다(이름·값 불변). (8) 단위 테스트에서 `http` 를 가짜 HTTP 에 쓰려고 `// ignore: depend_on_referenced_packages` 를 달았다(`pubspec` 불변이라 직접 의존에 넣지 못함). (9) 웹 위젯 테스트는 화면이 DB 를 지켜보는 동안 `tester.runAsync` 안에서 엔진 쓰기를 `await` 하면 멈춘다(drift 가짜 타이머) — `settle` 로 돌린다.
- **임시 처리 목록(통과 근거로 쓰지 않음)**: Q59(`profiles` 제외·`plan_limits` 신호 없음·자연 키 교체), Q60(`base` 비교·같은 값 안내 없음·0행 재조회·이미 목표 상태 성공·덧입히기·`VERSION_CONFLICT` 가 `failed` 아님·반복 상한 5), Q61(안내·오류 줄·`오프라인 사용 불가` 문구·위치), Q62(메모리 모드 바로 보내기·되돌림), Q63(잠금 이름·API 없을 때·변화 알림 방식), Q64(`delete-account`), Q66(그룹 행 지우기), Q67(닫기 대기 상한 5000ms).
- **새 질문**: Q67 (닫기 대기 상한 값). Q59·Q60·Q62·Q63·Q64·Q66 에 구현 메모를 덧붙였다.
- **남은 문제 / 평가자에게**: 안드로이드(ITEM-107~109)는 3B. 숨겨진 탭이 잠금을 쥐면 브라우저가 타이머를 늦출 수 있다(Q63 (3), 알려진 한계). 메모리 모드 표시는 DB 가 열리며 알게 되므로 첫 화면 몇 백 ms 뒤에 나타난다. `sprint-1T.sh`/`sprint-2.sh` 의 패키지 검사는 `pubspec` 이 불변이라 그대로 통과해야 한다. 임시 수정 UI(대화상자)는 3B.
### 2026-11-16 스프린트 2 검수 1회차 수정 (generator)
- A7 닫음: 사람이 공식 자료와 대조해 고친 `shared-data/holidays-kr.json`(verified true, 46줄)을 반영해 `holidays_kr.g.dart` 를 다시 생성(`--check` 종료 0). 표에 기대는 테스트·JSON 케이스는 고칠 것이 없었다(2026 연휴·한글날·10-05 대체공휴일·2027-01-01 은 표에서 그대로, 2027 설날을 쓰는 케이스 없음). analyze 0, VM 1098, Chrome 927, 서울·뉴욕 test/core 927/927. 로그 `artifacts/sprint-2-fix1-*.log`.
### 2026-11-16 스프린트 2 구현 (generator, 평가 전)
- 한 일(커밋 순서, 모두 `타입(2): …`): 단계 1 `feat` 시간대 주입·테스트 지원 → `chore` 공유 데이터 생성기 → `test` 생성기 검사 → `feat` 공휴일 표 초안 / 단계 2 `feat` 정책 상수 전체·오류 코드 + `test` / 단계 3 `feat` 자동 저장·빠른 지정 + `test` / `build` rrule / 단계 4 `feat`+`test` 4회(저장 형식·사용자 지정·프리셋·종료·보정 / 발생일·공휴일·회차 펼치기 / 완료·이 회차만·지난 회차·규칙 다시 만들기 / 편집 범위) / 단계 5 알림 `feat`+`test` / 단계 6 목록 규칙, 아젠다·하루 열 배치 각 `feat`+`test` / 단계 7 집중 `feat`+`test` / 단계 8 `test` 순수성 검사 확장, `style` 주석, `docs(spec)` Q47~Q57, 이 기록. 중간에 `fix(2)` 1건(주석의 시계 호출 모양 글자가 순수성 검사에 걸림).
- **H1 표준 RRULE 비교 패키지**: `rrule 0.2.18`(dev_dependencies). 전이 의존성은 `time 2.1.6` 하나만 늘었다(`intl` 은 이미 lock 에 있었음). 확인: 순수 Dart(Flutter 무의존, `dart pub deps` 의 rrule 의존 = collection·intl·meta·time), VM 과 Chrome 모두에서 차등 테스트(고정 규칙 20개 × 시작일 3개 = 60) 통과, UTC `DateTime` 입력만 받아 벽시계-UTC 약속과 맞음. 참조 구현 폴백은 쓰지 않았다(ITEM-067 보류 사유 없음).
- **H2 공휴일 표**: `shared-data/holidays-kr.json` 은 **공식 자료를 조회하지 못한 초안**이다(`verified: false`, `source` 에 조회 날짜 없이 그렇게 적음). 2026·2027 두 해, 음력·대체공휴일·임시공휴일 줄은 `unverified: true`. 사람이 인사혁신처 월력요항·한국천문연구원 특일 정보와 대조해 틀린 줄을 고치고(`cd app && dart run tool/gen_shared_data.dart`) 맞으면 `verified` 를 true 로 바꾼다. 이 표에 기대는 테스트(설날·추석 연휴, 한글날, 대체공휴일 10-05, 2027-01-01)는 표가 바뀌면 같이 고쳐야 한다(JSON 케이스 `note` 에 표시).
- **Q39 처리**: 주 시작 요일은 `enum WeekStartDay { sunday, monday, saturday }`(설정 값 0·1·2, `fromSetting` 은 그 밖이면 null)로 받는다 — 다른 요일은 타입으로 막혀 규칙에 들어올 수 없다. 기본값 `defaultWeekStartDay`(일요일)는 Q39 결정(원본 리소스 `prefkey_start_week`, [확인: apktool 리소스])에 근거하되 지역별 기본값 변화가 [미확인]이라 policies 에 남겼다. spec §5.6 예(주 시작 월요일·오늘 일요일 → 토요일은 어제)와 어긋남 없음.
- **자체 점검(통과 선언 아님)**: `flutter analyze` 0, `flutter test`(VM) 1098개 통과, `flutter test --platform chrome test/core` 927개 통과, `TZ=America/New_York flutter test test/core` 927개 통과(`TZ` 없는 `flutter test test/core` 도 927개)(평소 VM 실행과 같은 수; `TZ` 가 먹는 것은 `DateTime(2026,3,8,2,30)` → 03:30 으로 확인), `dart run tool/gen_shared_data.dart --check` 종료 코드 0(두 번 생성해도 차이 없음), `flutter build apk --debug --dart-define-from-file=.env.test` 성공, `grep dart:io app/test/core` 0건, `rules_purity_test` 의 새 금지 검사 통과. `policy-literals.sh` 후보 64건은 모두 우연히 같은 숫자(주 7일·분 60·30초/30분 등 spec [확인] 값, 분 단위 변환)이고 정책 값을 규칙에 다시 적은 곳은 없다고 판단했다(`artifacts/sprint-2-policy-literals.log`). 이름 있는 로그: `artifacts/sprint-2-gate-*.log`(단계별 analyze·VM·Chrome), `sprint-2-tz-ny.log`·`sprint-2-tz-seoul.log`. 「고치기 전 실패를 확인했다」고 적은 곳은 없다(A41).
- **계약과 달리 한 것 / 구현 중 정한 것**: (1) A34 「A–B, B–C 로 이어진 겹침이 한 묶음 3열」은 spec §5.13.5 알고리즘 결과(C 는 A 와 겹치지 않아 첫 열 → **2열**)와 달라 spec 을 따랐다(Q53). 서로 겹치는 3개는 3열 테스트로 둠. (2) 테스트 파일 이름은 계약 「예정」과 일부 다르다(알림 5개 파일을 `reminder_at_test`·`reminder_options_test` 둘로, 집중은 `pomodoro_transition_test`·`end_types_test`·`end_alert_test`·`pomodoro_save_test`·`stopwatch_test`·`focus_settings_test`, 편집 범위 판정·결과 2개, 반복 `rule_format`·`custom_rule`·`preset`·`end_date`·`normalize`·`occurrences`·`occurrences_diff`·`complete`·`rebuild_rule`·`past_cycles`). (3) 완료 처리 결과에 새 필드를 만들었다(`RepeatCompleteResult` 등) — 쓸 값만 담은 불변 값. (4) 중복 방지·5분 관문 같은 [확인] 숫자는 각 모듈 안에 두고 「policies 값과 무관」 주석을 달았다. (5) `INTERVAL=1` 은 쓰지 않는다(Q57). (6) 평가 전 점검에서 고친 것(`fix(2)`): 읽히지 않던 정책 상수(공식 휴일 규칙 문자열 등 6개)를 코드가 읽게 함, 스톱워치 30초 미만 버림 표시, `focusRecordEditWithinDays`([확인]이라 정책에서 뺌), 평가자 grep 이 오탐할 주석 문구 정리, `--check` 가 어긋난 JSON 이름 출력. (7) 마무리 정책 비교: `occurrences.dart` 등 모듈 안의 [확인] 숫자(3000번·60초·5분·30초 등)는 `policies 값과 무관` 주석을 달았다.
- **run-all.sh 결과(평가자 몫)**: 스프린트 0·1·1T `.mjs`·`sync-acceptance.mjs` 는 모두 OK, 페이지 예외 0건. `sprint-1T.sh` 의 **A10**(list_rules 가 삭제 표시 판정만 — 이제 `list_rules.dart` 가 §5.11 규칙을 내보내 `sort_group.dart` 내보내기 줄이 식별자 검사에 걸림)과 **A31**(개발 의존성 허용 목록에 `rrule` 없음 — H1 알림으로 넣은 것)은 이번 스프린트의 의도된 변경 때문에 FAIL 이다. 평가자 스크립트 갱신 몫이라 건드리지 않았다(`artifacts/run-all-sprint-1T.sh.log`).
- 임시 처리 값(통과 근거로 쓰지 않음): Q37(공휴일 표 `verified: false`), Q38(서머타임: 현재 timezone 동작 고정), Q40(`미정` 반환), Q41(정렬 기본 방향 등), Q43(선택 결과 정렬 안 함), Q44(칩 아래 끝 보정 한 번), Q45(생성·수정 시각 설정 꺼짐), Q46(60초 정각 통과), Q47~Q58(새로 적음). Q39 는 결정(지역별 기본값 변화만 [미확인]).
- 다음 세션이 알아야 할 것: JSON 을 고치면 `cd app && dart run tool/gen_shared_data.dart` 로 생성 파일을 다시 만들어 함께 커밋(안 하면 `shared_data_sync_test` 가 실패). 테스트 보조: `app/test/support/{zones,shared_cases}.dart`(두 시간대 그룹, 케이스 수 단정). 규칙 진입점: `app/lib/core/rules/<모듈>/<모듈>.dart` 또는 개별 파일. 서버·화면·데이터 층은 건드리지 않았다(A1 — `9068346..HEAD` 의 `harness/criteria.md`·`sync-contract.md` 는 8e67637 사람 커밋이고 내가 바꾼 것이 아니다).
### 2026-11-12 스프린트 1T 수정 1회차 (generator, 검수 1회차 실패 대응, 평가 전)
- 필수 수정 1 (인증 스트림 오류): 원인은 평가 기록 그대로 `auth_gate.dart` 의 `userIdChanges.listen` 에 `onError` 가 없던 것. 오류를 무시하고 현재 화면을 유지하게 했다(오류만으로 로그아웃 처리하지 않음: 세션이 실제로 끊기면 SDK 가 로그아웃(null) 이벤트를 따로 보낸다). 재설정 화면(`lib/dev`, 바꾸지 않음)은 자기 구독의 `onError` 로 오류 표시를 그대로 한다. 위젯 테스트 `test/app/auth_gate_test.dart` 2개(가짜 인증 스트림에 `addError`; 고치기 전 코드에서 둘 다 실패함을 확인).
- 필수 수정 2 (세션 닫기 drift 오류): 원인 확정 = 로그인 직후 `/reset-password` 를 새로 열면 `_SessionHost` 가 DB 를 열고 엔진이 곧바로 대기열을 읽는데(`flush` 는 `unawaited`), 열기 요청(drift `EnsureOpen`, 웹은 작업자와 통신)이 끝나기 전에 로그아웃으로 `store.close()` 가 연결을 닫으면 그 요청이 `Channel was closed before receiving a response` 로 끊기고, 그것을 기다리던 Future 의 오류를 아무도 받지 않았다. 고친 곳 2군데: (a) `DriftLocalStore.close()` 가 `doWhenOpened` 로 열기가 끝난 뒤에 닫는다(열기 실패는 무시하고 닫기는 계속), (b) `SyncEngine._runFlush` 가 `dispose()` 뒤에 난 오류만 삼키고 닫는 중이 아니면 그대로 올린다(삼키는 위치를 이 한 곳으로 한정; 보내다 만 항목은 대기열에 남고 같은 ID 재전송은 멱등). 단위 테스트 `test/data/local/local_store_close_test.dart` 4개(열리는 중 닫기: 원격 실행기를 흉내 낸 가짜가 닫히면 실패하게 함, 열기 실패 뒤 닫기, dispose 뒤 오류 삼킴, 닫는 중이 아니면 올림; 고치기 전 코드에서 처음과 셋째가 실패함을 확인).
- 권장 수정 1: `local_store_test.dart` 의 `Q32 …` 이름 2개에 `00 §3 · §11.6` 을 넣었다. 권장 수정 2~4(라우팅 정리·이메일 trim 명시·S3 판정 근거)는 4단계·평가자 몫이라 건드리지 않았다.
- 자체 확인(통과 선언 아님): `flutter analyze` 경고 0, `flutter test` 177개 통과(171 + 6), `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart` 31개 통과. `bash harness/checks/run-all.sh` exit 0 (`sprint-0-web.mjs` 5 pass 포함 8개 스크립트 모두 OK, `artifacts/fix1T-runall.log`). 필수 수정 2 흐름(`sprint-0-web.mjs` 의 A8 흐름 = 로그인 → `/reset-password` 새로 열기 → 로그아웃)을 고친 뒤 5번 되풀이해 `sprint-0-web-pageerrors.log` 가 5번 모두 비었음(`artifacts/fix1T-web-pageerrors-run1~5.log`). 같은 흐름을 필수 수정 2 만 되돌려 4번 돌리면 4번 모두 `Channel was closed…` 가 났다(`artifacts/fix1T-web-prefix2-run*.log`).
- 알아 둘 것: 직접 돌릴 때 Playwright 는 `PLAYWRIGHT_BROWSERS_PATH=0` 이 있어야 한다(`harness/checks/README.md`). 이견: 없음.
### 2026-11-11 스프린트 1T 구현 (generator, 평가 전)
- 한 일(커밋 순서): ① `feat` 서버 R10·T6 새 마이그레이션 `20261111100001_r10_pro_skips_t6.sql`(Pro 이고 R10 이 항목을 넣는 동안만 트랜잭션 로컬 표지 `app.r10_pro_items` 를 켜고 끝나기 전에 원래 값으로 되돌림, T6 는 표지와 Pro 를 둘 다 볼 때만 건너뜀) ② `test` SQL(`10_…` 두 단정문을 새 동작으로, 새 `13_r10_pro_skips_t6.sql` 26개) ③ `feat` list_rules 삭제 표시 판정·policies 상수 5개·Scheduler ④ `test` 그 단위 테스트 ⑤ `build` `drift_dev`·`build_runner`·`flutter_riverpod` 추가 ⑥ `feat` 로컬 DB(drift 코드 생성, `app_database.g.dart` 커밋함)·원격 인터페이스·마이크로초 시각 보조 ⑦ `feat` 동기화 엔진(대기열·당겨오기·신호를 한 커밋으로 묶음, 계약 커밋 5~7 을 나누지 않음) ⑧ `feat` 웹 복구 알림 ⑨ `fix` 재시도 시간 안 새 쓰기 재전송 막음 ⑩ `test` 동기화 엔진 단위 테스트 ⑪ `feat` 로그인·받은편지함 화면 ⑫ `test` 위젯 테스트 ⑬ 이 기록(docs).
- **H3 기록**: `drift_dev`·`build_runner` 를 dev_dependencies 로 추가한 것은 사용자 허락(2026-11-11, CLAUDE.md §8 승인 근거). 이 허락을 CLAUDE.md §8 에 적는 일은 사람 문서라 하지 않았다. `pubspec.lock` 의 drift 2.35.3·sqlite3 3.8.0 은 그대로라 `build_web_db_assets.sh` 는 다시 돌리지 않았다. `flutter_riverpod` 도 추가(B-flutter §1). 그 밖의 새 패키지 없음.
- 서버 반영: `db-push-test.sh` 로 마이그레이션 1개 반영, 다시 부르면 「Remote database is up to date.」. `db-test-remote.sh` 파일 13개, ok 651, not ok 0. service role 키는 쓰지 않았다.
- 자체 점검: `flutter analyze` 0, `flutter test` 171개 통과, `flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart` 31개 통과, `flutter build apk --debug --dart-define-from-file=.env.test` 성공. `./init.sh --test` 로 띄운 웹에서 Playwright 컨텍스트 둘로 로그인 → A 에서 추가(로컬에 251ms) → B 에 1.5초 안에 나타남 → B 에서 삭제 → A 에서 사라짐(0.9초) → 서버 `deleted_at` 켜짐, A 새로고침 뒤 안 보임을 한 번 직접 해 봄(통과 선언 아님). `POST /rest/v1/tasks?on_conflict=id` 에 `Prefer: resolution=ignore-duplicates`, 본문에 클라이언트 `id` 가 있고 `user_id` 는 없음. `run-all.sh`: 스프린트 0 `sprint-0.sh` 13개·스프린트 1 `sprint-1.mjs` 30개 OK, **`sprint-0-web.mjs`(A14 첫 화면 칸·A8·A11f)와 `sprint-1.sh` A47 은 계약 「회귀 확인」 1·2 에 적은 의도된 변경 때문에 FAIL**(평가자 스크립트 갱신 몫: `/` → `/dev`, A47 비교 범위 고정). `/dev`(확인 화면 모음 5칸)와 `/reset-password` 는 웹에서 열림을 직접 확인함.
- 계약과 달리 한 것 / 구현 중 정한 것: (1) 계약 커밋 5·6·7 은 파일이 하나(`sync_engine.dart`)라서 한 커밋으로 묶었다. (2) 일시 오류로 멈춘 뒤 재시도 시간이 예약돼 있으면 새 쓰기가 불러도 바로 다시 보내지 않는다(`flush(force)`는 앱 시작·앞으로 옴·네트워크 복구·재시도 시간에서만). (3) 영구 오류로 항목이 `failed` 가 되면 당겨오기를 한 번 요청한다(실패한 `trash_tasks` 를 서버 값으로 되돌리려고). (4) Q29 의 「같거나 낮고 … 덮어쓴다」는 계약 17번·A12 와 맞게 「낮은 version 은 늘 로컬을 남김, 같은 version 은 보류 없을 때만 덮음」으로 구현하고 Q29 에 구현 해석을 적었다. (5) 앱 시작·화면 진입에서 당겨오기가 겹쳐 두 번 돌 수 있다(한 번에 하나만 돌고 한 번 더 도는 방식이라 무해). (6) `FakeClock.setTo` 를 더했다(가짜 예약 실행기가 예약 시각으로 시계를 옮기려고). (7) `/dev` 로 직접 들어가면 그 밑에 `/`(로그인/받은편지함)가 깔려 있어 뒤로 가기 화살표가 보인다(로그인돼 있으면 밑에서 세션도 열려 있음, 4단계 라우팅에서 정리할 일).
- 남은 문제 / 사람이 알아야 할 것: 웹 `fill()` 로 입력하면 안 되고 **클릭한 뒤 약 0.5초 기다렸다가 키보드로 쳐야** 첫 글자들이 사라지지 않는다(Flutter 웹 입력 칸이 붙기 전에 친 글자는 버려짐, 내 E2E 에서 확인). 검사용 계정(`TEST_EMAIL`) 받은편지함에 제 것 아닌 `repro` 할 일이 남아 있다(이전부터 있던 것, 건드리지 않음). 내 E2E 가 만든 할 일은 R6 `p_skip_trash` 로 모두 지웠다(`deletions` 행은 남음). D3(에뮬레이터)은 하지 못했다(선택). Q17(로그아웃)·Q33(탭 두 개)은 그대로 열림.
- 열린 질문: 새로 적은 것은 없다(Q29 에 구현 해석 한 줄 추가). Q28~Q34 임시 처리를 그대로 구현했다.
- 다음 세션이 알아야 할 것: 엔진 진입점은 `app/lib/data/sync/sync_engine.dart`, 테스트 묶음은 `app/test/support/sync_harness.dart`(가짜 원격 `fake_remote.dart`). 로컬 DB 구조를 바꾸면 `cd app && dart run build_runner build --delete-conflicting-outputs` 로 `app_database.g.dart` 를 다시 만들고 커밋한다. 접근성 이름: 로그인 이메일·로그인 비밀번호·로그인 버튼·로그인 오류, 받은편지함 화면·할 일 목록·새 할 일 제목·할 일 추가·동기화 오류, 행 제목 노드와 `{제목} 삭제` 버튼(오류 줄은 이름 뒤에 값이 합쳐져 `동기화 오류\nLIMIT_EXCEEDED` 로 보인다).
### 2026-11-09 스프린트 1 구현 (generator, 평가 전)
- 한 일: 마이그레이션 9개 `supabase/migrations/20261109120001_tables.sql`(테이블 15개·T1·정책 상수·plan_limits 기본 행), `…02_triggers.sql`(T2~T10·T21·가입 보충), `…03_rls_storage_realtime.sql`(RLS·권한·저장소·publication 14개), `…04_t6_attachment_deleted_row.sql`(보완), `…10_rpc_status_repeat.sql`(R1~R3), `…11_rpc_trash_list_bulk.sql`(R4~R10), `…12_rpc_focus_tags_pins_plan.sql`(R11~R15), `…13_r1_next_none_completed_at.sql`(R1 보완). 이미 반영한 파일은 고치지 않고 새 파일로 고쳤다(04, 13). SQL 테스트 pgTAP 11개 `supabase/tests/01_schema.sql`~`11_rpc_focus_tags_pins.sql`. `app/`·`harness/checks/`·`features.json` 은 건드리지 않았다. ITEM-037(탈퇴)·조건부 단계 7 은 만들지 않았다(Q18).
- 서버 반영: `db-push-test.sh` 4번(반영① 단계 1~3, 보완 04, 반영② 단계 4 세 파일, 보완 13). 모두 첫 시도에 적용, 마지막 확인에서 「Remote database is up to date」. 테스트: `db-test-remote.sh` 파일 11개, ok 604, not ok 0, 실패 0. 사용자 토큰(TEST_EMAIL)으로 PostgREST 스모크(조회 200, 오류 코드 PT400→400·PT404→404, anon 401, 보충 함수 403, `rpc/set_config` 404)도 확인했다. service role 키는 쓰지 않았다.
- 알아 둘 것: (1) `tasks.parent_id`·`repeat_origin_id` 참조 검사는 RLS 가 자기 테이블을 다시 조회하면 재귀 오류라 트리거 `t0_refs` 가 한다(Q27 (1)). (2) 보충 함수 `public.provision_user_defaults(uuid)` 는 public·anon·authenticated 실행 권한이 없다(계약 A23). 그 밖의 서버 내부 함수는 스키마 `app_internal`(PostgREST 에 노출되지 않음). (3) 계약 A2 의 「시각 순서」 중 `…04`(T6 보완)는 RLS 뒤, RPC 앞에 끼어 있다. (4) 저장소 `storage.objects` 는 직접 DELETE 가 막혀 SQL 테스트로는 읽기·올리기만 본다(지우기는 저장소 API 로 평가자가 확인). (5) 풀링 연결이 세션을 재사용해 `current_setting('app.…', true)` 가 null 이 아니라 빈 문자열일 수 있다(테스트는 둘 다 허용). (6) 계정 삭제(ITEM-037, 스프린트 9)를 위해 T9 는 소유자가 없으면 묘비를 남기지 않고 T10 은 외래 키 연쇄에서는 막지 않는다.
- 열린 질문: Q27 새로 적음(구현 중 정한 빈 곳 8가지). Q19~Q26 임시 처리는 그대로 구현했다.
- 사람이 할 일: **H5 인증 설정 확인**(대시보드, 검사용 프로젝트): 이메일 확인 꺼짐(`mailer_autoconfirm`), 새 사용자 가입 허용, 비밀번호 최소 길이 8, 횟수 제한은 Supabase 기본값 유지(원본 값으로 맞출 수 없음, 계약 승인 후 변경 참고), Site URL 과 Redirect URLs(웹 `/reset-password`, 앱 `io.github.ppnavillera.halilapp://reset-password`) 등록 확인. 확인 방법: `GET /auth/v1/settings` 의 `mailer_autoconfirm`, 대시보드 화면(J1). H6 `TEST_EMAIL_2` 로그인은 아직 확인 못 했다(평가자 A7~A11 전). H7 시연용 프로젝트 반영은 이번 범위 밖.
### 2026-11-08 스프린트 0 구현 (generator, 평가 전)
- 한 일: `supabase_flutter` 연결(`--dart-define`), 인증 확인 화면(`lib/dev/auth_probe*.dart`, `supabase_probe_auth.dart`), 돌아올 주소(`lib/platform/auth_redirect/`), 웹 경로 주소 방식(`lib/platform/url_strategy/`), 매니페스트 앱 링크·`INTERNET`, 테스트 34개. 커밋 4개가 아니라 3개 + 이 기록. 매니페스트 커밋을 먼저 둔 것은 앱 코드가 `auth_redirect` 를 가져오기 때문(각 커밋이 빌드되게)
- 자체 확인: analyze 0, test 34 통과, chrome test/core 통과, `flutter build apk --debug` 성공, 웹 `/reset-password`(코드 없음·틀린 코드) 열림, 틀린 비밀번호 오류 표시, 에뮬레이터에서 앱 꺼진/켜진 상태로 사용자 지정 주소 열기 시 앱이 열리고 "잡히지 않음"+오류 표시
- 못 해 본 것: 웹·안드로이드 정상 로그인(아래 문제), D2·D3b(메일, 사람)
- 남은 문제: (1) `.env.test` 의 `TEST_EMAIL`·`TEST_PASSWORD` 로 서버 로그인이 400 `invalid_credentials`(계정이 없거나 비밀번호가 다름) — 평가자 A8·A16 전에 사람이 확인 필요. (2) gotrue 2.27 의 `signOut()` 기본 범위는 `local`(계약은 "기본 범위(global)"로 적음). 소스에 `SignOutScope` 글자는 없고 기본 호출만 쓴다. 갱신 토큰 폐기는 A16 이 서버 응답으로 판정한다. (3) Playwright 크로미움 설치를 위해 `harness/checks` 에서 `npm run install-browser` 를 한 번 실행했다(node_modules 안, git 제외)
- 다음 세션: 평가자는 웹 입력칸을 `fill` 이 아니라 클릭 후 키보드 입력으로 채워야 컨트롤러에 반영된다(라벨: 이메일, 비밀번호, 재설정 메일 이메일, 버튼 라벨 로그인·로그아웃·재설정 메일 요청, 상태 라벨 현재 사용자 이메일·재설정용 세션 상태·인증 오류·재설정 메일 요청 결과)
### 0단계 위험 확인 결과 (사람이 직접 확인, 2026-11-08 기록)
위험 확인 4가지 모두 통과.
- 한글 입력: 웹·에뮬레이터(Gboard 한국어) 정상. 조합 중 엔터에도 마지막 글자가 저장 기록에 정확히 한 번 들어감
- drift 저장: 웹 저장소 sharedIndexedDb(빠진 기능 dedicatedWorkersInSharedWorkers, sharedArrayBuffers). 새로고침·탭 닫기·Chrome 재시작·탭 두 개 동기화 모두 유지, 안드로이드 앱 종료 후에도 유지
- 알림·정확한 알람(Android 15 에뮬레이터): 정상
- 포그라운드 서비스 1초 진행 알림: 정상
- 0단계에 남은 것은 Supabase 로그인·재설정 돌아오기(ITEM-001~003)뿐. 평가 파일 `split-spec-review.md` R1 은 이 기록으로 닫음

### 2026-11-08 사용자 결정 반영 (Q7 남은 6가지, Q15, 00 문서)
- Q7·Q15 결정을 `features.json`(ITEM-125, 155, 185, 186, 189, 193, 194, 195, 207, 216, 378, 492, 522)과 `open-questions.md` 에 반영. 항목 수는 522 그대로
- 사용자 허락으로 `docs/00-shared-backend.md` 수정: §4 에 T21(`lists` 넣기 목록 수 한도, 번호는 11장 T11~T20 과 겹치지 않게), §9 한 줄, §10 되돌리기 안내 시간 3000ms 와 회차 펼치기 양 끝 포함. Q11(pins 유형 8·9)은 E1 때. 00 문서에는 끝 변경 기록이 없어 남기지 않음
- ITEM-207 복원 문구는 이후 사용자 확인으로 spec §5.11.8 대로 고침(아래 "포기·복원 문구, T21 보관 해제" 기록)

### 2026-11-09 사용자 결정 반영 (Q18, 인증 횟수 제한, 스프린트 1 환경)
- Q18: ITEM-037 을 스프린트 9 로 미룸(위 「현재 상태」). `open-questions.md` Q18 결정됨
- 스프린트 1 계약 수정: Q19 보충 함수는 `anon`·`authenticated` 뿐 아니라 `public` 의 실행 권한도 거둔다(Postgres 는 새 함수의 실행 권한을 `public` 에 기본으로 줌, R1~R15 와 같은 방식)
- **H5 인증 횟수 제한: 원본 값으로 맞출 수 없음, 기본값 유지.** Supabase 는 IP 단위·5분 창이라 명세 예시(10분 5회)와 같게 맞출 수 없고, 낮게 걸면 자동 검사가 막혀서 검사용 프로젝트는 Supabase 기본값을 유지한다. 시연용 프로젝트도 1단계 ITEM-039 때 같은 이유를 고려한다
- `db-test-remote.sh` 를 사람이 psql 로 구현함(Q4 결정): 접속·pgtap 1.3.3 확인 끝

### 2026-11-10 사람 확인 (스프린트 1 H5·H6)
- **H5 완료(검사용 프로젝트 인증 설정):** 이메일 확인 꺼짐, 새 사용자 가입 허용 켜짐, 비밀번호 최소 길이 8, Site URL `http://localhost:8080` 과 Redirect URLs 2개(`/reset-password`, 앱 주소 `io.github.ppnavillera.halilapp://reset-password`) 등록 확인. 로그인·재설정 횟수 제한은 Supabase 기본값 유지(원본 값으로 맞출 수 없음, 기본값 유지)
- **H6:** `TEST_EMAIL_2` 계정이 Auth 에 있고 비밀번호는 8자 이상이다. 로그인이 되는지는 평가자가 직접 확인한다
- 스프린트 1 검수(평가자)가 사용량 한도(5시간 창)로 한 번 중단됨. 작업 내용은 저장돼 있어 이어서 진행한다

### 2026-11-08 사용자 결정 반영 (포기·복원 문구, T21 보관 해제)
- ITEM-186 포기 되돌리기 안내 줄 본문: 원본 「작업을 포기했습니다.」
- ITEM-207 복원 스낵바: 1개면 「%1$s으로 복원되었습니다.」(%1$s = 목록 이름), 2개 이상이면 「원래 목록으로 복원되었습니다.」. 앞의 "1개일 때도 같은 문구 [추정]" 결정은 틀려서 지웠다. 조사는 받침과 관계없이 「으로」 고정으로 결정함(원본도 받침을 가리지 않음, Q7·ITEM-207 에 반영)
- Q15: T21 은 `lists` 넣기뿐 아니라 보관 해제(`is_closed` true → false)도 같은 기준으로 검사(새로 정함). 세는 대상은 "내가 소유한 목록만"(새로 정함), 공유받은 목록·팀 목록은 E8 계약 전 확인. `00-shared-backend.md` §4 T21·§9 갱신, ITEM-522 단계 추가(보관 해제가 10번째면 거절), 화면 단계는 E3 ITEM-368(「보관 취소」)에 둠
- 하루 업로드 한도 문구의 `%d` 해석(앞 = 오늘 더 올릴 수 있는 수, 뒤 = 하루 한도)은 사용자가 맞다고 확인함. ITEM-155 그대로

### 2026-11-08 사용자 결정 반영 (Q6~Q14)
- 사용자 검토 후 Q6~Q14 결정을 `open-questions.md` 와 `features.json` 에 반영(`docs/spec*.md`·00·B 문서는 고치지 않음). 항목 521 → 522 (Q6 결정으로 1단계 ITEM-522 `lists` 넣기 트리거 추가, 스프린트 1 은 38개)
- 00 문서 갱신 필요(사람): §4 에 목록 수 트리거(Q6), §10 에 되돌리기 안내 시간 3000ms·회차 펼치기 양 끝 포함(Q10·Q12), §2.2·§7·§11 pins 유형 8·9(Q11, E1 때)
- 제안 문구(오케스트레이터가 지음, 사용자가 바꿀 수 있음): 「이동한 작업이 현재 목록에 보이지 않습니다.」「이미 가입된 이메일입니다.」「이메일 또는 비밀번호가 올바르지 않습니다.」「되돌리기」, 50개 이상 삭제 확인은 「%d개의 작업을 삭제하시겠습니까?」 (모두 새로 정함)
- ITEM-062 refs 에 `[추정]` 표시 추가

### 2026-11-08 features.json 생성 (/split-spec)
- planner 가 520개 생성 → evaluator 검토(차단 1·수정 권장 12·참고 8, 판정 "planner 수정 필요") → planner 1회 수정 → 521개
- 스프린트별: 0:3 1:37 1T:10 2:49 3:12 4:50 5:24 6:34 7:29 8:22 9:12 E0:5 E1:23 E2:27 E3:34 E4:33 E5:38 E6:18 E7:21 E8:27 E9:10 E10:3
- 스프린트 6 의 1T 임시 삭제 교체 항목: ITEM-195 (refs `spec.md §5.11.7`, `00 §8.5`)
- open-questions 새로 적음: Q6~Q14 (Q6·Q7·Q8 막힘, 나머지 열림)
- 수정 후 재검토(evaluator 2차)는 하지 않음. 남은 지적: ITEM-062 refs 에 `[추정]` 표시 없음, 평가 파일 R1(0단계 확인 기록 없음)은 사람이 정할 일
### 2026-11-06 하네스 설치
- `subagents/` 하네스를 이 프로젝트에 맞게 합침. 앱 기능·SQL 은 만들지 않음
- `features.json` 은 만들지 않음 (`/split-spec` 으로 만든다)
