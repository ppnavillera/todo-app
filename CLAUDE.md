# 할일앱 — 개발 규칙

Flutter 한 벌로 웹(PC·모바일)과 안드로이드 앱을 만든다. 서버는 Supabase.

## 1. 문서와 진실의 기준

| 문서 | 다루는 것 |
|---|---|
| `docs/spec.md` | 핵심 기능 규칙 §0~§11 |
| `docs/spec-ext.md` | 확장 기능 규칙 §12~§19 |
| `docs/00-shared-backend.md` | 서버(테이블·RLS·트리거·RPC·동기화), 클라이언트 공통 정책 1차 구현(§10, §11.8) |
| `docs/B-flutter.md` | Flutter 구조·모듈 배치·플랫폼 처리·개발 단계 |
| `docs/open-questions.md` | 명세에 없거나 모순인 것, 결정을 기다리는 것 |

- **명세가 진실의 기준이다. 코드는 명세를 따른다.** 코드와 명세가 다르면 코드를 고친다. 명세를 고쳐야 할 것 같으면 `docs/open-questions.md` 에 적고 묻는다. `docs/` 의 명세 파일은 사용자 허락 없이 고치지 않는다.
- 충돌을 푸는 우선순위:
  1. `spec-ext.md` §19.2 의 **"제안"** 칸
  2. `spec.md`·`spec-ext.md` 본문
  3. 플랫폼 문서(`00-shared-backend.md`, `B-flutter.md`)
- 화면 문구는 spec 에 적힌 원본 문구를 그대로 쓴다(B-flutter §0). 문구 속 `{앱 이름}` 은 임시로 **"할일앱"** 으로 둔다.

## 2. 태그 처리

| spec 표시 | 처리 |
|---|---|
| [확인], [확인: 보조 도구(…)], [확인: 웹 기준] | 규칙 그대로 구현한다. 그 규칙을 쓰는 모듈 안에 둔다 |
| [추정], [추정: smali 단서], [미확인], "앱에서 확인 필요" | 값·갈래를 **`app/lib/core/rules/policies/policies.dart` 한 곳**에 상수로 모은다. 각 상수 옆에 spec 위치(§번호)와 표시를 주석으로 단다 |
| (새로 정함) | 문서에 적힌 대로 구현한다 |

- 정책 상수의 1차 값은 `00-shared-backend.md` §10 표(§11.8 로 바뀐 줄 포함)를 따른다.
- 정책 값은 규칙 코드에 숫자·문자열로 다시 적지 않는다. 늘 `policies.dart` 의 상수를 가져다 쓴다.
- 주석 형식: `/// §5.13.4 체험 기간 [미확인] — 앱에서 확인 필요. 00 §10.`

## 3. 구조 (B-flutter.md §2)

```
app/                    Flutter 프로젝트 (안드로이드·웹)
  lib/app/              시작, 라우팅, 테마, 반응형 틀
  lib/core/rules/       공통 규칙 — 순수 Dart
  lib/core/rules/policies/policies.dart   바뀔 수 있는 값 한 곳
  lib/core/clock/       지금 시각·시간대 주입
  lib/core/errors/      spec §7.1 오류 코드
  lib/data/             remote(Supabase) · local(drift) · sync
  lib/features/         화면. 플랫폼을 모른다
  lib/platform/         플랫폼 차이는 여기서만 나눈다 (android/ · web/)
  lib/dev/              0단계 위험 확인용 임시 화면. 확인이 끝나면 지운다
  test/                 단위·위젯 테스트 (lib 와 같은 경로)
  integration_test/     F1~F13 흐름
supabase/               migrations, seed.sql, tests, functions (00 §1.1)
shared-testdata/        spec 예시표를 옮긴 테스트 케이스 JSON (00 §1.1)
shared-data/            holidays-kr.json 등 (00 §1.1)
```

- `lib/core/rules/` 는 Flutter·Supabase·drift·Riverpod·`dart:ui` 를 가져오지 않는다. `test/architecture/rules_purity_test.dart` 가 검사한다.
- 규칙 코드는 시계를 직접 읽지 않는다(`DateTime.now()` 금지). 시각은 인자로 받거나 `core/clock` 의 `Clock` 을 주입받는다.

## 4. 테스트

- 공통 규칙(반복·알림·필터 엔진·습관·디데이·정렬 등)은 **규칙마다 단위 테스트**를 둔다.
- 테스트 이름(또는 group 이름)에 **spec § 번호**를 넣는다. 예: `test('§5.2 예: 100ms 간격으로 계속 타이핑 → 150·300·…·2500', …)`
- spec 의 예시·표는 테스트 데이터로 옮긴다. 값은 spec 에서 그대로 가져오고 케이스마다 근거 §(예: `§5.9.6 A`)를 단다. 여러 클라이언트가 같이 쓸 표는 `shared-testdata/` JSON 으로 둔다(2단계부터).
- 공통 규칙 테스트는 Dart VM 과 Chrome 둘 다에서 돌린다(B-flutter §5.2). 날짜 테스트는 `Asia/Seoul` 과 서머타임이 있는 시간대 하나로 두 번 돌린다(시간대 패키지를 넣는 2단계부터).

명령 (`app/` 에서):

```sh
flutter analyze
flutter test                                   # VM
flutter test --platform chrome test/core       # 공통 규칙을 Chrome 에서
```

## 5. 작업 단위

- **B-flutter.md §6 의 단계 하나씩** 한다.
- 단계가 끝나면: `flutter analyze` 경고 0 → `flutter test` 통과 → git 커밋 → **멈추고 보고**한다.
- 다음 단계는 사용자가 **"go"** 라고 할 때 시작한다.
- 커밋 메시지는 **Conventional Commits** 로 쓴다. 이 규칙은 2026-11-08 부터 적용한다. push 된 커밋은 고치지 않는다.
  - 제목: `타입(범위): 요약`. 타입은 `feat`, `fix`, `docs`, `test`, `refactor`, `style`, `chore`, `build`, `ci`, `perf` 중 하나. 요약은 한국어.
  - 범위: 스프린트 작업은 스프린트 id(`0`, `1`, `1T`, `2` … `E10`). 스프린트 밖은 `spec`(`docs/`·open-questions·`features.json`·`progress.md`) 또는 `harness`(`.claude/`·`harness/`·검사 도구).
  - 한 스프린트 안에서도 내용에 따라 타입을 나눈다(기능은 `feat`, 테스트는 `test`, 수정은 `fix`). 한 커밋에 여러 타입을 섞지 않는다.
  - 제목에는 바뀌기 쉬운 숫자(항목 수, 테스트 수 등)를 넣지 않고 본문에 쓴다.
  - 본문: 빈 줄 + 한 일 목록. 마지막에 `관련: ITEM-…, Q…` 한 줄(해당하는 것이 있을 때).
  - 예: `feat(1T): 로그인과 할 일 동기화 경로`, `test(2): 반복 규칙 예시표 단위 테스트`, `docs(spec): Q7·Q15 결정, 00 문서 반영`, `chore(harness): 커밋 메시지 규칙을 Conventional Commits 로`.
- 보고에 넣을 것: 만든·바꾼 파일, 실행 명령, 확인 방법, 남은 일·막힌 일, `open-questions.md` 에 새로 적은 것.

## 6. 금지

- `../myapp` 의 `analysis/`, `evidence/` 등 원본 분석 자료를 읽지 않는다.
- REA(리버스 엔지니어링 도구)를 쓰지 않는다.
- 원본 앱의 이름·로고·아이콘·그림·소리 파일을 쓰지 않는다. 새로 만들거나 무료 라이선스 자산을 쓰고 출처·라이선스를 남긴다.
- `.claude/settings.json` 의 읽기 차단은 `grep -r` 이나 스크립트처럼 파일 이름을 직접 쓰지 않는 읽기를 막지 못한다. 그런 방법으로 차단된 파일을 읽지 않는다.

## 7. 비밀값

- Supabase URL·키·DB 비밀번호는 `.env` 에만 둔다. `.env` 는 git 에 올리지 않는다(`.gitignore`). 예시는 `.env.example` 에 값 없이 둔다.
  - `app/.env` — 앱이 쓰는 값(URL, anon 키)만. `flutter run --dart-define-from-file=.env` 로 넣는다.
  - `.env`(저장소 맨 위) — 서버 작업에만 쓰는 값(DB 비밀번호 등). **앱 빌드에 넣지 않는다.**
  - `app/.env.test`, `.env.test`(저장소 맨 위) — 검사용 프로젝트의 값. 나눠 두는 기준은 위 두 파일과 같다 (§10.4).
- `--dart-define-from-file` 로 쓰는 파일(`app/.env`, `app/.env.test`)에는 **URL·anon 키만** 넣는다. service role 키는 절대 넣지 않는다. 이 파일의 값은 앱 빌드에 들어가 사용자에게 보인다.
- 루트와 app/ 에 .env, .env.test 말고 새 .env.* 파일을 만들지 않는다. 꼭 필요하면 만들기 전에 사람에게 말한다(settings.json 의 deny 에 먼저 넣어야 하는데, 그 파일은 사람만 고칠 수 있다).
- 값이 필요하면 사용자에게 넣어 달라고 말한다. 비밀값을 코드·로그·커밋 메시지에 적지 않는다. `.env` 내용을 화면에 출력하지 않는다(키 이름만 확인).

## 7.1 Supabase CLI

- **클라우드 프로젝트에 `supabase link` 해서 쓴다. 로컬 Docker(`supabase start` 등)는 쓰지 않는다.**
- `link`·`db push` 에 DB 비밀번호가 필요하면 루트 `.env` 의 `SUPABASE_DB_PASSWORD` 를 읽어 넘긴다. 명령 줄에 값을 그대로 적거나 출력하지 않는다.
- `supabase/.temp/` 는 CLI 로컬 상태라 git 에 올리지 않는다.
- 설치된 supabase CLI: **3.1.0** (2026-11-10 확인). 3.x 는 `--linked` 대신 `--remote` 를 쓰고, `--remote` 가 없으면 로컬을 가리킨다. `guard.sh` 는 주 버전이 3 이 아니면 경고한다.

## 8. 패키지·도구

- `B-flutter.md` 에 적힌 것(Riverpod, go_router, supabase_flutter, drift, workmanager, flutter_local_notifications, 포그라운드 서비스 플러그인, timezone, 표준 RRULE 패키지(테스트 비교용), flutter_test, integration_test 등)은 바로 써도 된다. 필요한 단계에서 넣는다.
- 그 밖의 패키지나 도구 설치는 **먼저 묻는다**. (`flutter create` 기본 템플릿의 `flutter_lints` 는 린트용으로 쓴다.)
- 지금 고른 것: 포그라운드 서비스 = `flutter_foreground_task`, drift 의 Flutter 연결 = `drift_flutter`(drift 공식).
- 허락받은 개발 도구: `drift_dev`·`build_runner`(`dev_dependencies`, drift 코드 생성용, 2026-11-11 허락).
- 허락받은 패키지: `connectivity_plus`(네트워크 복구 감지, 00 §8.1, 2026-11-17 허락), `file_picker`(첨부 파일 고르기, ITEM-154·155, 스프린트 4B-3, 2026-12-09 허락), `url_launcher`(첨부 열기 전용 — 짧은 서명 주소 하나를 웹 새 탭·안드로이드 외부 앱으로 엶, ITEM-154, 스프린트 4B-3, 2026-12-20 허락. 다른 용도로 쓰려면 다시 묻는다).
- 허락받은 패키지: `flutter_localizations`(Flutter 공식 SDK 패키지, 달력·시계 창의 한국어 표시용, 스프린트 5A, 2026-12-24 허락).
- 하네스 검사 도구: Playwright 1.65.0 (`harness/checks/package.json`, Chromium 포함, 2026-11-07 허락받음). 앱에 들어가지 않는다.
- 외부 도구: `harness/tools/replica/` (MIT, 그곳 README 참고). 원본 파일은 고치지 않는다.
- 웹 drift 파일(`web/sqlite3.wasm`, `web/drift_worker.js`)은 `app/tool/build_web_db_assets.sh` 로 만든다. `pubspec.lock` 의 drift·sqlite3 버전이 바뀌면 다시 실행한다.

## 9. 명세에 없거나 모순일 때

- 추측해서 진행하지 않는다. `docs/open-questions.md` 에 번호·출처(§)·내용·막히는지를 적는다.
- 진행에 막히면 멈추고 묻는다. 막히지 않으면(다른 일을 먼저 할 수 있으면) 그 일을 하고 보고 때 알린다.

## 10. 하네스

세 역할이 파일로 소통하며 스프린트를 돈다. **1~9장이 먼저다.** 하네스 문서가 1~9장이나 `docs/` 와 다르면 1~9장과 `docs/` 를 따른다.

### 10.1 역할

| 역할 | 서브에이전트 | 모델 | 하는 일 |
|---|---|---|---|
| 오케스트레이터 | 메인 세션 | | `/split-spec`·`/sprint` 에서 순서만 제어한다. 그 안에서는 코드를 쓰거나 판정하지 않는다 |
| 명세 분할자 | `planner` | Opus | `docs/` → `harness/features.json`. 새 기능을 만들지 않는다. 명세에 없는 것은 `docs/open-questions.md` 에 적는다 |
| 개발자 | `generator` | Sonnet | 스프린트 계약 제안, 구현, 자체 점검, 커밋. 통과를 선언하지 않는다 |
| 평가자 | `evaluator` | Opus | 계약 검토, 실제 앱 조작과 채점, 통과 판정. 앱 코드를 고치지 않는다 |

서브에이전트는 다른 서브에이전트를 부를 수 없으므로 순서 제어는 메인 세션이 한다. 호출마다 새 컨텍스트이므로 대화가 아니라 파일 경로로 넘긴다.

스킬: `/split-spec`(명세 분할), `/sprint`(스프린트 1회), `/harness-audit`(하네스 구성요소 점검).

### 10.2 파일 규칙

| 파일 | 쓰는 쪽 | 읽는 쪽 |
|---|---|---|
| `docs/` 명세 | 사람 (`open-questions.md` 는 에이전트도 적는다) | 모두. **명세의 진실의 기준.** `harness/spec.md` 는 만들지 않는다 |
| `harness/features.json` | planner(생성), **evaluator 만 `passes` 변경** | 모두 |
| `harness/sync-contract.md` | 사람. `docs/` 를 가리키는 동기화 검증표. 규칙을 정하지 않는다 | 모두 |
| `harness/contracts/sprint-<id>.md` | generator(제안) → evaluator(승인) | 모두 |
| `harness/evaluations/sprint-<id>.md` | evaluator | generator, 오케스트레이터 |
| `harness/checks/sprint-<id>.*`, `sync-*` | evaluator. 평가자는 `harness/checks/` 에서 이 파일들만 쓴다 | 모두 실행 가능 |
| `harness/checks/run-all.sh`, `guard.sh`, `db-push-test.sh`, `db-test-remote.sh` | 사람 | 모두 실행 가능 (`db-*` 는 사람 확인을 거친다) |
| `harness/progress.md` | generator(매 스프린트 끝), 오케스트레이터 | 모두 (작업 시작 시 가장 먼저) |
| `harness/criteria.md` | 사람. 에이전트는 고칠 수 없다. 바꿀 점은 평가 결과의 "확인 필요"에 적는다 | evaluator |
| `harness/harness-log.md` | 오케스트레이터 | 사람 |
| `harness/tools/replica/` | 고치지 않는다. `brand.json`(git 제외)만 사람이 만든다 | `sweep_check.sh`(`run-all.sh` 가 부름), evaluator |
| `harness/reference/` | 사람. 원본 스크린샷, git 제외 | evaluator |

- 작업을 시작할 때 `harness/progress.md` 와 최근 git 로그를 먼저 읽는다.
- `features.json` 의 항목을 삭제하거나 `steps` 를 고치지 않는다. 바꿔야 하면 사람에게 묻는다.
- 긴 출력(로그, 테스트 결과, 응답 본문)은 컨텍스트에 그대로 넣지 말고 `harness/checks/artifacts/` 에 저장한 뒤 요약만 읽는다.

### 10.3 스프린트 절차

스프린트 = `B-flutter.md` §6 의 단계다. 순서와 범위는 `harness/progress.md` 의 "스프린트 순서" 표를 따른다(1단계 다음에 얇은 전체 경로 `1T` 를 넣었다. `B-flutter.md` 는 고치지 않는다).

1. **계약**: generator 제안 ⇄ evaluator 승인 (최대 2회). 2회 안에 승인이 안 되면 멈추고 사람에게 보여 준다.
2. **구현**: 승인된 계약 범위만. 커밋 전에 5장의 조건을 지킨다.
3. **검수**: evaluator 가 `flutter analyze`·`test`(VM·Chrome), 이번 스프린트 § 의 단위 테스트 대조, `policies.dart` 값을 코드에 직접 쓴 곳 검사, 검증 스크립트, 동기화 표, `run-all.sh` 회귀, 직접 조작을 수행한다.
4. **수정**: 실패하면 고치고 다시 검수한다. 3회 실패하면 멈추고 사람에게 보고한다.
5. **끝**: 5장대로 커밋하고 **멈추고 보고**한다. 다음 스프린트는 사용자가 **"go"** 라고 할 때 시작한다. 여러 스프린트를 이어서 돌리지 않는다.

- 커밋 메시지는 5장의 Conventional Commits 규칙을 따른다. 범위는 스프린트 id 다 (`feat(1T): …`, `test(1T): …`). 스프린트 끝에 코드는 `main` 에 바로 올려도 되는 상태여야 한다.

### 10.4 검사용 Supabase 프로젝트

7.1 장(클라우드에 link, 로컬 Docker 금지)에 더하는 운영 규칙이다.

- **평소 이 폴더는 검사용 프로젝트에 link 해 둔다. 시연용 프로젝트에 반영할 때만 사람이 직접 link 를 바꾸고, 끝나면 되돌린다.** 에이전트는 link 를 바꾸지 않는다.
- 평가자의 검사와 동기화 스크립트는 검사용 프로젝트에서만 돈다. 값은 `.env.test`(저장소 맨 위)와 `app/.env.test` 에 둔다. 변수 이름은 각 `.env.example` 에 있다.
- `harness/checks/guard.sh` 는 접속 URL 의 ref 와 `supabase/.temp/project-ref` 를 검사용 ref(`.env.test` 의 `SUPABASE_TEST_PROJECT_REF`)와 비교해, 하나라도 다르면 중단한다. **`run-all.sh`, `init.sh --test`, 그리고 `supabase db push` 처럼 서버를 바꾸는 명령을 부르는 모든 스크립트는 맨 앞에서 `guard.sh` 를 부른다.** guard 가 중단시키면 우회하지 말고 멈춰서 보고한다.
- 원격 반영과 원격 테스트는 `db-push-test.sh`·`db-test-remote.sh` 로만 한다. supabase 원격 명령과 link 변경은 settings 와 훅으로 막혀 있다. `--remote=<ref>` 는 link 와 무관하게 그 프로젝트로 가므로 쓰지 않는다.
- `db-test-remote.sh` 의 내용(Q4)은 에이전트가 제안하고, 사람이 반영하거나 Edit 차단을 잠시 푼다.
- 훅은 실수를 막는 장치다. 변수로 글자를 쪼개는 식의 우회는 막지 못하므로, 그런 방법을 쓰지 않는다.
- `.claude/settings.json` 의 Read·Edit 규칙에서 `/` 없이 쓴 경로는 **그때의 작업 위치**를 기준으로 맞춘다 (`cd app` 뒤에는 `Edit(harness/criteria.md)` 가 듣지 않는다). 위치와 무관하게 지켜야 하는 파일은 프로젝트 기준인 `/` 로 시작하는 규칙을 함께 둔다.
- 검사에는 service role 키를 쓰지 않는다. 사용자 토큰으로만 확인한다.
- `run-all.sh` 가 접속에 실패하면 프로젝트가 일시정지됐을 수 있다. 사람이 대시보드에서 Restore 한다.
- 앱 실행: `./init.sh`(개발, `app/.env`), `./init.sh --test`(검사, `app/.env.test`), `./init.sh --stop`.
