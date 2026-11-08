# 스프린트 0 계약

- 상태: 승인 (2회차, evaluator 2026-11-08)
- 대상 항목: ITEM-001, ITEM-002, ITEM-003 (features.json id)
- 작성: generator / 검토: evaluator

## 시작 전 조건 (사람이 해야 하는 일이 끝나야 검증할 수 있다)

이번 스프린트를 **막는 명세 문제는 없다.** 다만 아래 G0 와 H1~H5 가 안 되어 있으면 구현은 해도 평가는 못 한다 ("확인 불가"이며 통과로 치지 않는다). 값은 계약·로그·커밋에 적지 않는다.

**G0 (사람 할 일이 아님): `bash harness/checks/guard.sh` 가 "GUARD 통과: 접속 URL 과 link 모두 검사용 프로젝트" 로 통과한다.** 2026-11-08 오케스트레이터가 확인했다(`supabase/.temp/project-ref` 있음). **구현을 시작할 때와 검수를 시작할 때 generator·evaluator 가 각각 다시 돌려 확인한다.** link 가 풀려 있거나 guard 가 중단시키면 우회하지 않고 멈춰서 보고한다 (link 는 에이전트가 바꾸지 않는다, CLAUDE.md §10.4).

| # | 사람이 하는 일 | 왜 | 확인 |
|---|---|---|---|
| H1 | `app/.env`·`app/.env.test` 에 `SUPABASE_URL`, `SUPABASE_ANON_KEY` 넣기 (키 이름은 `app/.env.example`). `.env.test` 는 **검사용** 프로젝트 값. **service role 키는 어느 `app/.env*` 에도 넣지 않는다** | 앱이 서버에 붙는다 | G0 (`guard.sh` 통과) |
| H2 | 검사용 Supabase 프로젝트 Auth > URL Configuration 에서 Redirect URLs 에 `http://localhost:8080/reset-password` 와 `io.github.ppnavillera.halilapp://reset-password` 를 넣고, Site URL 은 `http://localhost:8080` | 메일 링크가 두 곳으로 돌아오려면 허용 목록이 필요하다 (00 §6). 시연용 프로젝트의 설정은 1단계 ITEM-039 에서 한다 | 아래 직접 기준 D2·D3b |
| H3 | 검사용 프로젝트 Auth > Users 에서 검사용 계정 1개를 만들고 (이메일 확인은 건너뛰도록 Auto Confirm), 루트 `.env.test` 의 `TEST_EMAIL`·`TEST_PASSWORD` 에 넣기. **완료(2026-11-08, 사람)**: 로그인 자동 검사(A8·A16)는 `TEST_EMAIL`·`TEST_PASSWORD`(example.com 이라 메일을 받을 수 없다)를 쓰고, 재설정 메일을 받아야 하는 D2·D3b 는 **메일을 받을 수 있는 별도 계정** `TEST_EMAIL_MAIL`·`TEST_PASSWORD_MAIL`(루트 `.env.test`)을 쓴다. 비밀번호는 8자 이상. `TEST_EMAIL_2` 는 이번에 쓰지 않는다 | 로그인 검사와 재설정 메일 수신 | 아래 자동 기준 A8 |
| H4 | 안드로이드 에뮬레이터(Android 15)를 띄우고 인터넷이 되게 한다. 앱은 `app/.env.test` 값으로 `flutter run --dart-define-from-file=.env.test` 로 설치한다 | ITEM-001 (안드로이드)·ITEM-003 | D1·D3a·D3b |
| H5 | 재설정 메일을 직접 열어 링크를 확인·복사해 준다 (평가자는 메일함을 읽지 못한다). **필요한 메일은 최소 3통 + 재시도 여유**다: D2 웹 1통, D3b 안드로이드 앱이 꺼진 상태 1통, D3b 앱이 켜진 상태 1통 (PKCE 코드는 한 번만 쓸 수 있고 요청할 때마다 verifier 가 바뀌어 메일마다 따로 요청해야 한다). Supabase 기본 메일 서버는 시간당 발송 수 한도가 매우 낮을 수 있으니(대시보드 표기 확인) 한도를 넘으면 **시간을 나눠 보낼지, SMTP 를 붙일지 사람이 정한다** | D2·D3b | D2·D3b |

### 사람에게 확인 요청 (CLAUDE.md §8)
- 새로 넣을 패키지는 `supabase_flutter` 하나뿐이다 (B-flutter §1 에 있어 바로 써도 된다). 그 밖의 패키지·도구가 필요해지면 **넣기 전에** 사람에게 묻고 멈춘다. (Playwright 는 이미 허락됨, 앱에 들어가지 않음. `usePathUrlStrategy` 는 Flutter SDK 의 `flutter_web_plugins` 라 새 패키지가 아니다. `go_router` 는 4단계에서 쓰고 이번에는 쓰지 않는다.)

## 이번 스프린트에서 만드는 것
ITEM-001~003 확인에 필요한 것만. 0단계 확인 화면(`lib/dev/`)의 한 칸으로 만든다.

1. **패키지·연결**: `app/pubspec.yaml` 에 `supabase_flutter`. `main.dart` 에서 `--dart-define` 으로 받은 `SUPABASE_URL`·`SUPABASE_ANON_KEY` 로 `Supabase.initialize`. 두 값이 비어 있으면 초기화하지 않고, 인증 확인 화면이 "연결 값이 없다"는 안내만 보인다 (다른 확인 화면과 기존 테스트는 영향 없음).
2. **인증 확인 화면** (`app/lib/dev/auth_probe.dart`, 이름은 바꿔도 됨): `ProbeHomePage` 에 다섯 번째 칸 "Supabase 로그인·재설정" 을 추가한다.
   - 이메일·비밀번호 입력, 로그인(`signInWithPassword`), 로그아웃(`signOut`). 로그아웃은 **기본 범위(global, 갱신 토큰 폐기)** 로 부르고, 이 기기에서만 지우는 `SignOutScope.local` 은 쓰지 않는다 (00 §6). 로그인되면 **현재 사용자 이메일**이 보이고, 로그아웃하면 사라진다. 실패하면 SDK 오류 메시지를 그대로 보인다 (앱 공통 오류 코드 변환은 만들지 않음).
   - 재설정 메일 요청 칸: 이메일 입력 + 요청 버튼(`resetPasswordForEmail`, `redirectTo` 는 아래 3). 성공·실패를 화면에 보인다.
   - **재설정용 세션 상태**: **이번 실행에서** 받은 신호일 때만 "재설정용 세션이 잡혔다" 와 그 세션의 이메일을 보인다. 신호는 두 갈래 중 하나다 — (이벤트) 이번 실행에서 받은 `AuthChangeEvent.passwordRecovery`, (코드 교환) 이번 실행에서 `/reset-password` 의 `code` 를 교환해 세션이 생김. 저장소에 앞서 로그인한 세션이 남아 있어도(앱을 열 때 복원된 세션) 그것만으로는 "재설정용"으로 표시하지 않는다 (그 세션의 이메일은 "현재 사용자 이메일" 칸에만 나온다). 코드 교환이 실패했거나 신호가 없으면 "잡히지 않음" 과 (있으면) 오류를 보인다. **토큰·코드 값은 화면·로그에 나오지 않는다.** 어느 갈래(SDK 자동 처리 / 직접 호출)로 구현할지는 구현자가 고르되, 두 갈래 모두 위 규칙을 따른다.
   - 위 인증 호출은 얇은 인터페이스(로그인·로그아웃·재설정 요청·세션/이벤트 스트림)를 통해 하고, 화면은 그 인터페이스를 받는다. 인터페이스의 로그아웃에는 범위 인자를 두지 않는다. 실제 구현은 Supabase, 테스트는 가짜. 이벤트 스트림은 로그인·로그아웃·`passwordRecovery`·코드 교환 성공/실패를 구분해 내보낸다 (가짜가 두 갈래와 "기존 세션만 있음"을 각각 흉내낼 수 있게).
3. **돌아올 주소** (`app/lib/platform/auth_redirect/`): 웹 = `<현재 origin>/reset-password`, 안드로이드 = `io.github.ppnavillera.halilapp://reset-password`. 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3). 경로 이름 `/reset-password` 는 명세에 이름이 없어 이 계약에서 정했다 (Q16).
4. **웹 재설정 경로**: 브라우저에서 `/reset-password`(코드 있음·없음 모두)를 열면 404 나 빈 화면이 아니라 인증 확인 화면이 재설정 상태 표시로 열린다. 웹 주소 방식(경로/해시)은 구현자가 고른다. 단 Supabase 가 돌려주는 `?code=` 를 읽을 수 있어야 한다.
5. **안드로이드 앱 링크**: `AndroidManifest.xml` 의 `MainActivity` 에 `VIEW`·`DEFAULT`·`BROWSABLE` 인텐트 필터와 사용자 지정 주소 형식(scheme = `io.github.ppnavillera.halilapp`, host = `reset-password`). 앱이 꺼져 있을 때와 켜져 있을 때 모두 그 링크로 열려야 한다. Flutter 기본 딥링크 처리가 모르는 경로 오류를 내지 않게 한다. 또 `src/main` 매니페스트에 `INTERNET` 권한을 넣는다 (지금은 `src/debug`·`src/profile` 에만 있어 release 빌드가 서버에 닿지 못한다). 기존 선언(권한, 알림 receiver, `ForegroundService`, `flutterEmbedding`)은 그대로 둔다.
6. **웹 검사 준비** (criteria.md "Flutter 웹 테스트 준비", 원래는 1T 인데 웹 로그인을 자동으로 확인하려고 이번에 앞당긴다. 1T 가 그대로 쓴다): `--dart-define=ENABLE_SEMANTICS=true` 일 때 `SemanticsBinding.instance.ensureSemantics()` 호출. 인증 확인 화면의 위젯에 `Semantics(label: …)` — 이메일, 비밀번호, 로그인, 로그아웃, 현재 사용자 이메일, 재설정 메일 이메일, 재설정 메일 요청, 재설정용 세션 상태, 인증 오류.
7. **테스트** (아래 명세 추적).

## 만들지 않는 것
- 가입 화면·가입 호출, 표시 이름, 이메일 확인 설정 — 4단계 F1 / 1단계 ITEM-039. 새 비밀번호를 저장하는 화면(`updateUser`) — 4단계 ITEM-115. (재설정 링크로 돌아온 세션이 잡혔는지 보이는 것까지만.)
- 앱 공통 오류 코드(`EMAIL_TAKEN`·`INVALID_CREDENTIALS`)로 바꾸기 — `core/errors` (ITEM-055, 103, 114).
- 앱 본 화면, 정식 로그인 화면·문구, `go_router`, 반응형 틀, 메뉴, 테마 손질. 정식 로그인 화면 문구는 spec 에 없어(F1·S1 "새로 정함") 4단계 계약에서 정한다. 이번 화면은 `lib/dev/` 임시 화면이라 기존 확인 화면처럼 개발자 문구를 쓰고, spec 원본 문구 대상이 아니다.
- **웹 검사 준비(ENABLE_SEMANTICS 앞당김)는 `main.dart` 에서 `ensureSemantics()` 호출만 한다. `Semantics(label: …)` 는 인증 확인 화면 위젯에만 단다. 다른 네 확인 화면(한글 입력, drift, 알림, 포그라운드 서비스)은 고치지 않는다.** 끝날 때 `progress.md` 1T 줄에 "스프린트 0 에서 함"을 적는다.
- drift 테이블, 쓰기 대기열, 동기화, 실시간, Supabase 테이블·RLS·마이그레이션·`supabase/` 변경 (서버에는 반영하지 않는다. `db-push-test.sh` 도 쓰지 않는다).
- 안드로이드 https 앱 링크(`assetlinks.json`, 도메인 검증) — 9단계 배포 때 (Q16).
- 이메일 메일 템플릿을 `token_hash` 로 앱 주소에 바로 보내고 `verifyOTP` 로 받는 방식, 그 밖의 대시보드 메일 설정 변경 — 사람이 고를 일이다 (Q16 의 열린 질문 참조).
- 비밀번호 최소 길이·횟수 제한·토큰 수명 같은 프로젝트 인증 설정 — 1단계 ITEM-039.
- 이미 사람이 통과 확인한 0단계 네 가지(한글 입력, drift 저장, 알림·정확한 알람, 포그라운드 서비스) 코드 수정. (`ProbeHomePage` 에 칸 하나 추가만 한다.)
- 1T 이후 기능 전부. `lib/data/`·`lib/features/` 에 새 파일 없음.
- 정책 상수: 이번에 추가할 `[추정]`·`[미확인]` 값이 없다 (`policies.dart` 변경 없음).

## 검증 기준 (평가자가 실제로 확인할 항목)
> 확인 방식: **자동** = 평가자가 검증 스크립트로 판정 / **직접** = 디자인·사용감처럼 눈으로 봐야 하는 것
> 서버에 닿는 검사는 검사용 프로젝트(`app/.env.test`)에서만 돌고 `harness/checks/guard.sh` 를 먼저 통과해야 한다(G0). 평가자는 `harness/checks/sprint-0.*`(Playwright 등)를 쓴다. **그 스크립트는 재설정 메일을 보내지 않는다** (`run-all.sh` 가 매번 돌리므로 메일 한도를 쓰면 안 된다). 서버 확인에는 anon 키와 사용자 토큰만 쓰고 service role 키는 쓰지 않는다.

| # | 기준 (확인 가능한 문장) | 근거 § | 확인 방식 | 유형 | 비고 |
|---|----------------------|-------|----------|------|-----|
| A1 | `flutter analyze` 경고 0, `flutter test` 통과(기존 테스트 포함), `flutter test --platform chrome test/core` 통과 | CLAUDE.md §5 | 자동 | 정상 | |
| A2 | 가짜 인증으로 위젯 테스트: 이메일·비밀번호를 넣고 로그인하면 인증 호출에 그 값이 전달되고 현재 사용자 이메일이 보인다. 로그아웃하면 사라진다 | 00 §6 이메일 로그인·로그아웃, ITEM-001 | 자동 | 정상 | |
| A3 | 가짜 인증이 오류를 내면 오류 문구가 보이고 사용자 이메일은 보이지 않는다. 이메일 또는 비밀번호 칸이 비어 있으면 인증 호출이 일어나지 않는다 | 00 §6 | 자동 | 실패 | |
| A4 | 돌아올 주소 단위 테스트: 웹(origin `http://localhost:8080`)이면 `http://localhost:8080/reset-password`, 안드로이드면 `io.github.ppnavillera.halilapp://reset-password`. 다른 origin 이면 그 origin 으로 만든다 | 00 §6 비밀번호 재설정, B §6 0단계 | 자동 | 정상 | |
| A5 | 재설정 요청 위젯 테스트: 이메일을 넣고 요청하면 가짜 인증에 그 이메일과 A4 의 주소가 `redirectTo` 로 전달되고 성공이 보인다. 요청 오류(예: 횟수 제한)는 오류 문구로 보인다 | 00 §6, ITEM-002·003 | 자동 | 정상/실패 | |
| A6 | 재설정 세션 위젯 테스트, 갈래마다 따로: (a) 가짜가 `passwordRecovery` 이벤트(이메일 포함)를 내면 "재설정용 세션" 상태와 이메일이 보인다. (b) 가짜가 `/reset-password` 코드 교환 성공(이메일 포함)을 내면 같은 상태가 보인다. (c) 코드 교환 실패를 내면 "잡히지 않음"과 오류가 보인다. (d) **앞서 로그인한 일반 세션만 있고(시작 때 현재 사용자가 이미 있고) 재설정 이벤트·코드 교환이 없으면 「잡히지 않음」** 이 보이고, 현재 사용자 이메일 칸에만 이메일이 보인다. (e) 이벤트가 전혀 없으면 「잡히지 않음」. 어느 경우에도 토큰·코드 값은 화면에 그려지지 않는다 | 00 §6, ITEM-002·003 | 자동 | 정상/예외 | C3 반영 |
| A7 | `SUPABASE_URL`·`SUPABASE_ANON_KEY` 가 비어 있으면 인증 확인 화면이 "연결 값이 없다"고 안내하고, 다른 네 확인 화면 칸은 그대로 열린다 (기존 `app_test` 를 다섯 칸으로 고쳐 통과) | B §6 0단계 | 자동 | 예외 | |
| A8 | **웹(Playwright, `./init.sh --test`)**: 검사용 계정으로 로그인하면 현재 사용자 이메일이 보이고, 로그아웃하면 사라진다. 틀린 비밀번호로는 로그인되지 않고 오류가 보인다 | ITEM-001 웹, 00 §6 | 자동 | 정상/실패 | 첫 로드 제한은 `APP_LOAD_LIMIT_MS` |
| A9 | **웹(Playwright)**: `http://localhost:8080/reset-password` 를 열면 404·빈 화면이 아니라 인증 확인 화면이 열리고, 코드가 없으면 "재설정용 세션이 잡히지 않음", 틀린 `?code=` 를 붙이면 오류가 보인다 (앱이 죽지 않는다). **A8 직후처럼 일반 로그인 세션이 저장소에 남아 있는 상태에서 코드 없이 열어도 「잡히지 않음」** 이다 | 00 §6 웹은 재설정 화면 경로, ITEM-002 | 자동 | 예외 | 실제 메일 링크는 D2 |
| A10 | `AndroidManifest.xml` 매니페스트 판정. (a) `MainActivity` 에 `android.intent.action.VIEW`, 카테고리 `DEFAULT`·`BROWSABLE`, scheme `io.github.ppnavillera.halilapp`, host `reset-password` 인텐트 필터가 있다. (b) `src/main` 매니페스트에 `android.permission.INTERNET` 이 있다. (c) 기존 선언이 그대로 있다: 권한 6개(현재 `src/main` 매니페스트에 있는 `uses-permission` 6개 — 구현 전 목록을 평가자가 `git show HEAD:` 로 뽑아 비교), 알림 receiver 2개, `ForegroundService` service, `flutterEmbedding` meta-data. (d) `flutter build apk --debug` 가 성공한다 | B §2 `android/` 앱 링크, ITEM-003, CLAUDE.md §10.3 | 자동 | 정상 | 기기에서 열리는지는 D3a·D3b |
| A11 | 비밀값 (판정만 출력, 값은 출력하지 않는다): (a) `app/lib`·`app/test`·`app/web`·`app/android`(`app/build/` 는 제외)와 `app/.env*` 에 `service_role`·`SUPABASE_SERVICE` 글자가 없다. (b) `app/.env`·`app/.env.test` 의 `SUPABASE_ANON_KEY` 가 JWT 면 payload 의 `role` 이 `anon` 이고, 새 형식이면 `sb_publishable_` 로 시작하며 `sb_secret_` 로 시작하지 않는다. service role 키는 JWT 라서 (a)의 글자 검사로는 못 잡으므로 (b)가 필수다. (c) `app/.env.example` 은 키 이름만 두고 값이 비어 있다. (d) `.env*` 파일이 git 추적 대상이 아니다. (e) 앱 코드가 URL·anon 키 값을 소스에 적지 않고 `--dart-define` 으로만 받는다. (f) 로그·화면에 토큰·코드를 찍지 않는다 | CLAUDE.md §7 | 자동 | 정상 | `harness/checks/policy-literals.sh` 와 별개로 grep |
| A12 | `harness/checks/guard.sh` 통과 후에만 서버 호출이 일어난다. 이번 스프린트에 `supabase/` 변경과 `db push` 가 없다 (`git diff` 로 `supabase/` 무변경) | CLAUDE.md §10.4 | 자동 | 정상 | |
| A13 | 구조: `test/architecture/rules_purity_test.dart` 통과 (`lib/core/rules/` 에 새 import 없음). `lib/features/`·`lib/data/` 에 새 파일 없음 | CLAUDE.md §3 | 자동 | 정상 | |
| A14 | 회귀: `harness/checks/run-all.sh` 가 FAIL 없이 끝난다. 0단계의 네 확인 화면 칸이 그대로 있다 | 하네스 | 자동 | 정상 | |
| A15 | 로그아웃 위젯 테스트: 로그아웃 버튼이 가짜 인증의 `signOut` 을 정확히 한 번 부른다(범위 인자 없음). 소스에 `SignOutScope.local` 이 없다 (grep) | 00 §6 「로그아웃 = SDK 로그아웃(갱신 토큰 폐기)」 | 자동 | 정상 | C4 |
| A16 | **웹(Playwright, 검사용 프로젝트)**: 로그인한 뒤 로그아웃하기 **전에** 브라우저 저장소에서 갱신 토큰을 읽어 둔다(출력하지 않는다). 앱에서 로그아웃한 뒤 그 토큰으로 `POST <SUPABASE_URL>/auth/v1/token?grant_type=refresh_token` 을 anon 키 헤더로 부르면 성공(200)하지 않고 거절(4xx)된다. 판정(상태 코드와 오류 코드 이름)만 출력한다 | 00 §6 「갱신 토큰 폐기」 | 자동 | 정상 | C4. 로그아웃 전에는 그 토큰으로 갱신을 부르지 않는다(갱신하면 토큰이 바뀌어 검사가 무의미해짐). service role 키·관리자 API 사용 금지 |
| D1 | **안드로이드 에뮬레이터 로그인·로그아웃**: 앱을 열어 인증 확인 화면에서 검사용 계정으로 로그인 → 이메일이 보인다 → 로그아웃 → 사라진다. 틀린 비밀번호는 오류가 보인다 | ITEM-001 안드로이드 | 직접 | 정상/실패 | 단계: ①`flutter run -d <에뮬레이터> --dart-define-from-file=.env.test` ②첫 화면 "Supabase 로그인·재설정" ③로그인·로그아웃 |
| D2 | **웹 재설정 메일 돌아오기** (사람 협조): **로그아웃 상태에서 시작한다(저장소에 앞서 로그인한 세션이 없다).** 웹에서 `TEST_EMAIL_MAIL` 로 재설정 메일을 요청 → 성공 표시 → 사람이 받은 메일의 링크를 **같은 브라우저**에서 연다 → 주소가 `http://localhost:8080/reset-password…` 이고 인증 확인 화면에 "재설정용 세션이 잡혔다"와 `TEST_EMAIL_MAIL` 이 보인다. 링크를 열어도 앱 비밀번호는 바뀌지 않는다 | ITEM-002, 00 §6 | 직접 | 정상 | 메일 링크는 요청한 브라우저에서 열어야 한다(PKCE). 메일이 안 오면 확인 불가 |
| D3a | **안드로이드 사용자 지정 주소 직접 열기** (에뮬레이터만, 메일 불필요): **로그아웃 상태에서 시작한다.** 평가자가 `adb shell am start -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d "io.github.ppnavillera.halilapp://reset-password?code=invalid"` 를 앱이 꺼진 상태에서 한 번, 켜진 상태에서 한 번 실행한다. 브라우저를 거치지 않고 `io.github.ppnavillera.halilapp` 앱이 바로 열리고(`dumpsys` 의 현재 포커스 패키지로 확인), 앱이 죽지 않으며, 틀린 코드이므로 "잡히지 않음"과 오류가 보인다. 가짜 코드이므로 "재설정용 세션이 잡혔다"가 보이면 실패다 | ITEM-003 단계 3 (Q16 (가) 해석: 사용자 지정 주소 딥링크가 앱을 연다), B §2 앱 링크 | 직접 | 정상/예외 | 에뮬레이터가 있으면 평가자가 스크립트로 돌려도 된다. 이 기준은 "메일 링크가 브라우저를 거치는가"와 별개로 앱의 딥링크 해석이 맞는지만 본다 |
| D3b | **안드로이드 메일 링크 돌아오기** (사람 협조): **로그아웃 상태에서 시작한다.** 에뮬레이터 앱에서 `TEST_EMAIL_MAIL` 로 재설정 메일을 요청 → 사람이 메일 링크를 복사 → `adb shell am start -a android.intent.action.VIEW -d "<링크>"` (메일 앱이 있으면 거기서 누른다) → (Supabase 확인 주소를 거쳐 브라우저가 잠깐 뜨더라도) **최종적으로 브라우저가 아니라 이 앱**(`io.github.ppnavillera.halilapp`)이 포그라운드가 되어 열리고 "재설정용 세션이 잡혔다"가 보인다. 앱이 꺼진 상태에서 한 번, 켜진 상태에서 한 번 | ITEM-003 단계 3 (Q16-② 사람 결정으로 브라우저 경유 허용), B §2 앱 링크 | 직접 | 정상/예외 | **Q16-② 사람 결정(2026-11-08): 메일 링크가 Supabase 확인 주소를 거쳐 브라우저가 잠깐 뜬 뒤 앱으로 넘어가면 ITEM-003 단계 3 통과로 본다.** 판정은 ① 최종적으로 이 앱이 포그라운드가 되고 ② "재설정용 세션이 잡혔다"가 보이는 것이다. 브라우저 페이지에 머물러 앱이 열리지 않으면 실패. 9단계에서 https 앱 링크로 바꿀 때 다시 본다. features.json 의 steps 는 고치지 않고 이 결정으로 해석한다 에뮬레이터 Chrome 이 링크를 막으면 다른 경로로 바꾸지 않고 "확인 불가"로 적는다(다른 경로는 사람이 허락해 계약에 적는다) |
| D4 | 인증 확인 화면이 폭 360 정도 좁은 화면(에뮬레이터)에서 잘리거나 겹치지 않고, 오류·상태 문구가 읽힌다 | criteria 완성도 | 직접 | 디자인 | 임시 화면이라 가볍게 본다 |

ITEM 대응: ITEM-001 = A2·A3·A8·A15·A16·D1, ITEM-002 = A4~A6·A9·D2, ITEM-003 = A4~A6·A10·D3a·D3b.

## 명세 추적
> 값은 명세에서 그대로 가져온다. 테스트 이름에 § 번호를 넣는다. 서버 쪽 설정 값(비밀번호 8자, 토큰 수명, 10분 5회, 1시간)은 프로젝트 설정이라 이번에 만들거나 검사하지 않는다 (1단계 ITEM-039).

| § | 예시·표·경계값 | 테스트 파일 | 정책 값이면 `policies.dart` 상수 |
|---|---|---|---|
| 00 §6 「이메일 + 비밀번호 → 이메일 로그인」 | 이메일·비밀번호로 로그인하면 사용자 이메일이 보인다 | `app/test/dev/auth_probe_test.dart` — `testWidgets('00 §6 이메일 로그인: …')` | 해당 없음 |
| 00 §6 「로그아웃 → SDK 로그아웃」 | 로그아웃하면 사용자 이메일이 사라진다 | 같은 파일 `'00 §6 로그아웃: …'` | 해당 없음 |
| 00 §6 「로그아웃 \| SDK 로그아웃(갱신 토큰 폐기)」 | 로그아웃이 SDK `signOut` 을 부르고 local 범위만 지우는 호출이 아니다. 로그아웃 뒤 이전 갱신 토큰으로 갱신하면 거절된다 | 위젯: 같은 파일 `'00 §6 로그아웃은 signOut 을 부른다(갱신 토큰 폐기): …'` (A15). 서버: `harness/checks/sprint-0.*` (평가자, A16) | 해당 없음 |
| 00 §6 「`INVALID_CREDENTIALS` 를 SDK 오류에서 바꾼다」 | 이번에는 변환하지 않고 SDK 오류 문구를 보인다. 변환은 ITEM-103·114 | 같은 파일 `'00 §6 로그인 실패: …'` (변환 아님을 이름에 적지 않고 오류 노출만 확인) | 해당 없음 |
| 00 §6 「비밀번호 재설정: 돌아올 주소 — 웹은 재설정 화면 경로, 안드로이드는 앱 링크」 | 웹 `<origin>/reset-password`, 안드로이드 `io.github.ppnavillera.halilapp://reset-password` | `app/test/platform/auth_redirect/auth_redirect_test.dart` — `test('00 §6 재설정 돌아올 주소: …')` | 해당 없음 (경로 이름은 Q16) |
| 00 §6 재설정 요청 | 요청 시 이메일과 `redirectTo` 가 전달되고, 오류는 보인다 | `auth_probe_test.dart` `'00 §6 재설정 메일 요청: …'` | 해당 없음 |
| 00 §6 재설정 세션 (ITEM-002·003) | `passwordRecovery` 이벤트 / 코드 교환 성공 → 세션 상태 표시, 코드 교환 실패·이벤트 없음·기존 일반 세션만 있음 → "잡히지 않음", 토큰·코드 비노출 | `auth_probe_test.dart` `'00 §6 재설정용 세션 이벤트: …'`, `'00 §6 재설정용 세션 코드 교환: …'`, `'00 §6 재설정용 세션 기존 로그인만 있으면 잡히지 않음: …'` | 해당 없음 |
| spec.md §6 「비밀번호 재설정은 메일로 1회용 토큰(1시간 유효)」·「최소 8자」·「10분에 5회」 | 이번에 구현하지 않음. 프로젝트 인증 설정 | (없음) — 1단계 ITEM-039 | 해당 없음 |
| B-flutter §6 0단계 「Supabase 로그인·재설정 돌아오기(웹 주소, 안드로이드 앱 링크)」 | A8~A10, A15·A16, D1~D3b | `harness/checks/sprint-0.*` (평가자) + 직접 | 해당 없음 |
| B-flutter §2 `android/` 「앱 링크」 | 매니페스트 인텐트 필터, `INTERNET` 권한, 기존 선언 유지 | 평가자 스크립트(A10) | 해당 없음 |

## 동기화 영향
- 이번 스프린트에서 쓰는 테이블/열 (00 §2 와 같은가): **없다.** Supabase Auth(`auth.users`)만 쓴다. 앱 테이블·drift 는 건드리지 않는다.
- 이번 스프린트에 시작하는 `harness/sync-contract.md` 시나리오: **없다** (S1~S5 는 1T 부터).
- 명세에 없거나 모순인 것 (`docs/open-questions.md` 번호): **Q16** (새로 적음, 막지 않음) — 「앱 링크」가 사용자 지정 주소 딥링크인지 https 앱 링크인지, 재설정 경로 이름·웹 주소 방식. 스프린트 0 은 사용자 지정 주소 + `/reset-password` 로 진행한다. Q16 은 2026-11-08 사람이 결정함(아래 「결정된 질문」).
  - **(가) 해석의 근거**: B-flutter §9.2 의 빠른 설정 타일·다른 앱과 주고받기 줄은 「앱 링크로 Flutter 경로를 연다」를 도메인 검증이 없는 앱 안 경로 열기 뜻으로 쓴다. 따라서 이 문서 안에서 「앱 링크」는 https 검증 링크로 한정되지 않는다. (가)는 스프린트를 막지 않는다.

### 결정된 질문 (Q16, 사용자 답 2026-11-08 — 이 스프린트를 막지 않는다)
1. **Q16-①**: 「앱 링크」는 (가) 사용자 지정 주소 딥링크로 간다. https 앱 링크는 9단계 배포 때 정한다.
2. **Q16-②**: 메일 링크가 Supabase 확인 주소를 거쳐 브라우저가 잠깐 뜬 뒤 앱으로 넘어가면 ITEM-003 단계 3 통과로 본다. 9단계에서 https 앱 링크로 바꿀 때 다시 본다. (D3b 에 반영)

## 회귀 확인
- `harness/checks/run-all.sh` 로 이전 스프린트 전체를 다시 실행합니다. (이전 스프린트의 `sprint-*` 스크립트는 아직 없다. `sweep_check.sh` 와 `guard.sh` 가 대상이다.)
- 이번 변경으로 특히 영향받을 수 있는 기존 기능: `main.dart` 수정(0단계 포그라운드 서비스 초기화 `initForegroundServiceProbe()` 유지), `ProbeHomePage` 칸 추가, `AndroidManifest.xml` 수정(기존 알림·포그라운드 서비스 선언 유지 — A10 (c)로 자동 확인), `app_test.dart`.

## 커밋 계획 (Conventional Commits, 범위 `0`, 끝에 `Co-Authored-By` 줄)
모든 커밋 본문 끝에 `관련: ITEM-001, ITEM-002, ITEM-003, Q16` 줄(해당 커밋에 맞게)을 넣는다.
1. `feat(0): supabase_flutter 연결과 인증 확인 화면` — pubspec, `main.dart`(초기화·ENABLE_SEMANTICS), `lib/dev/auth_probe.dart`, `lib/dev/probe_home.dart` 칸 추가, 웹 `/reset-password` 열기
2. `feat(0): 재설정 돌아올 주소와 안드로이드 앱 링크` — `lib/platform/auth_redirect/`, `AndroidManifest.xml`(인텐트 필터, `src/main` 의 `INTERNET`)
3. `test(0): 인증 확인 화면과 돌아올 주소 테스트` — `app/test/dev/auth_probe_test.dart`, `app/test/platform/auth_redirect/auth_redirect_test.dart`, `app/test/app/app_test.dart` 다섯 칸
4. `docs(0): progress 기록` — `harness/progress.md` (「현재 상태」의 "검사용 프로젝트 없음"을 사실에 맞게 고침, 1T 줄에 "ENABLE_SEMANTICS 는 스프린트 0 에서 함" 기록). 수정 요청이 있으면 `fix(0): …` 를 따로
5. 스프린트 범위 밖: 커밋되지 않은 `docs/open-questions.md` Q16 변경은 `docs(spec): …` 로 따로 커밋한다.

## 평가자 수정 요청
1회차 검토 (evaluator, 2026-11-08). 판정: **수정 요청**. 범위(ITEM-001~003)와 "만들지 않는 것"은 맞고, 지어낸 기능(가입, `updateUser`, 오류 코드 변환)은 들어 있지 않다. 새 패키지는 `supabase_flutter` 하나라 CLAUDE.md §8 을 어기지 않는다. 계약에 비밀값은 없다. 아래 차단 C1~C4 를 고쳐야 승인한다.

### 차단
- **C1 (시작 전 조건)**: H1~H5 에 **검사용 프로젝트에 `supabase link`** 하는 일이 빠졌다. 지금 `supabase/.temp/project-ref` 가 없어서 `guard.sh` 가 "supabase link 가 되어 있지 않습니다"로 중단한다. 그러면 A8·A9·A12·A14 와 `run-all.sh`, `init.sh --test` 가 모두 확인 불가다. link 는 에이전트가 바꿀 수 없으므로(CLAUDE.md §10.4) 사람이 하는 일로 H 표에 한 줄 넣는다(DB 비밀번호는 루트 `.env` 에서 읽고 출력하지 않는다, §7.1). 확인 방법은 `guard.sh` 의 "GUARD 통과".
- **C2 (D3 / ITEM-003 단계 3)**: D3 비고의 "브라우저가 한 번 뜨는 것은 괜찮고, 결국 앱이 열려야 한다"는 features.json ITEM-003 단계 3 「브라우저가 아니라 앱(io.github.ppnavillera.halilapp)이 열린다」를 계약이 스스로 느슨하게 고친 것이다. steps 는 사람만 바꿀 수 있다. 기본 메일 템플릿의 링크는 `<ref>.supabase.co/auth/v1/verify` 를 거치므로 (가)·(나) 어느 방식이든 브라우저를 거칠 수 있다. 이 문장을 지우고, Q16 에 **"Supabase 확인 주소를 거쳐 브라우저가 잠깐 뜨고 앱으로 넘어가는 것을 단계 3 통과로 볼지"**를 사람에게 묻는 줄을 더한다. 답이 오기 전에는 D3 를 단계 3 글자 그대로 판정한다. 기기 화면에 브라우저 페이지가 보이면 D3 는 통과가 아니라 "확인 필요"로 남긴다. (메일 템플릿을 `token_hash` 로 앱 주소에 바로 보내고 `verifyOTP` 로 받는 방식도 있지만, 대시보드 설정을 바꾸는 일이라 사람이 고를 일이다.)
- **C3 (재설정용 세션 판정, 2·A6·D2·D3)**: 2절의 "돌아온 주소로 세션이 잡힘"만으로는 평범한 로그인 세션과 재설정 세션을 가를 수 없다. A8·D1 이 같은 브라우저·기기에 검사용 계정 세션을 남기므로, 재설정 링크와 상관없이 "재설정용 세션이 잡혔다"가 보일 수 있다. 판정이 정해지지 않는 기준이다. 다음 세 가지를 고친다.
  - 2절: 재설정용 세션은 **이번 실행에서** 받은 `passwordRecovery` 이벤트, 또는 이번 실행에서 `/reset-password` 의 `code` 를 교환해 생긴 세션일 때만 표시한다. 저장소에 남아 있던 세션은 "재설정용"으로 표시하지 않는다.
  - A6: 구현이 쓰는 갈래(이벤트 / 코드 교환)를 각각 시험한다. "기존 일반 로그인 세션만 있고 재설정 이벤트·교환이 없으면 「잡히지 않음」" 줄을 더한다.
  - D2·D3 단계 맨 앞에 "로그아웃 상태에서 시작한다"를 넣는다.
- **C4 (명세 추적, A2·A8)**: 00 §6 「로그아웃 | SDK 로그아웃(갱신 토큰 폐기)」에서 **갱신 토큰 폐기**가 명세 추적 표와 기준에 없다. criteria.md §2 명세 추적은 빠진 줄이 하나라도 있으면 8점 미만이다. 두 가지를 더한다.
  - 명세 추적 표: 그 줄을 넣고, 가짜 인증 위젯 테스트에서 로그아웃이 SDK `signOut` 을 부르고 local 범위만 지우는 호출이 아님을 확인한다.
  - A8: 로그아웃하기 전에 브라우저 저장소에서 갱신 토큰을 읽어 둔다(출력하지 않는다). 로그아웃한 뒤 그 토큰으로 `POST /auth/v1/token?grant_type=refresh_token` 을 부르면 거절된다(anon 키와 사용자 토큰만 쓴다).

### 수정 권장
- **R1 (A11 비밀값)**: service role 키는 JWT 라서 `service_role` 글자를 grep 해도 걸리지 않는다. A11 에 다음을 더한다. `app/.env`·`app/.env.test` 의 `SUPABASE_ANON_KEY` 가 JWT 면 payload 의 `role` 이 `anon` 인지, 새 형식이면 `sb_publishable_` 로 시작하고 `sb_secret_` 가 아닌지 확인하고, 판정만 출력한다. 소스 grep 대상에서 `app/build/` 는 뺀다.
- **R2 (A10 매니페스트)**: (a) `INTERNET` 권한이 지금 `src/debug`·`src/profile` 매니페스트에만 있다. 이대로면 release 빌드가 Supabase 에 닿지 못해 "main 에 바로 올려도 되는 상태"(CLAUDE.md §10.3)가 아니다. `src/main` 에 넣고 A10 에 넣는다. (b) 매니페스트를 고치면 사람이 확인한 0단계 알림·포그라운드 서비스 선언이 깨질 수 있다. A10 에 "기존 권한 6개, 알림 receiver 2개, `ForegroundService` service, `flutterEmbedding` meta-data 가 그대로 있다"를 자동 기준으로 넣는다. 지금은 회귀 확인 절의 문장일 뿐이다.
- **R3 (H5 메일 수)**: PKCE 코드는 한 번만 쓸 수 있고, 요청할 때마다 verifier 가 바뀐다. 그래서 D3 를 앱이 꺼진 상태·켜진 상태로 한 번씩 하려면 안드로이드 메일만 2통이 든다. D2 까지 더하면 최소 3통이다. H5 의 "웹 1회·안드로이드 1회"를 3통 + 재시도로 고친다. 기본 메일 서버의 시간당 한도를 넘으면 시간을 나눠 보낼지 SMTP 를 붙일지 사람이 정한다는 문장도 함께 둔다.
- **R4 (Q16 근거)**: (가) 해석은 받아들인다. B-flutter §9.2 의 빠른 설정 타일·다른 앱과 주고받기 줄은 「앱 링크로 Flutter 경로를 연다」를 도메인 검증이 없는 앱 안 경로 열기 뜻으로 쓴다. 따라서 이 문서 안에서 "앱 링크"는 https 검증 링크로 한정되지 않는다. 이 근거를 Q16 과 계약 동기화 영향 절에 적는다. (가) 는 막힘이 아니다. 막힘이 될 수 있는 것은 C2 의 브라우저 경유 문제뿐이다.

### 참고
- **N1 (6절 ENABLE_SEMANTICS 앞당김)**: 범위 밖으로 보지 않는다. 근거는 세 가지다. criteria.md §4 「Flutter 웹 테스트 준비」는 검증 수단 준비이지 앱 기능이 아니다(features.json 에 없는 것과 맞다). `init.sh` 는 이미 `--dart-define=ENABLE_SEMANTICS=true` 를 넘긴다. ITEM-001 웹 단계를 A8 로 자동 확인하려면 꼭 필요하다. 조건도 셋이다. `main.dart` 에서는 `ensureSemantics()` 호출만 한다. 라벨은 인증 확인 화면 위젯에만 단다. 다른 네 확인 화면은 고치지 않는다. 끝날 때 `progress.md` 1T 줄에 "스프린트 0 에서 함"을 적는다.
- **N2 (커밋)**: 커밋 본문 끝에 `관련: ITEM-001, ITEM-002, ITEM-003, Q16` 줄을 넣는다(CLAUDE.md §5). 지금 커밋되지 않은 `docs/open-questions.md` Q16 변경은 스프린트 범위 밖이라 `docs(spec): …` 로 따로 커밋한다.
- **N3 (D3 재현 경로)**: 에뮬레이터 Chrome 이 `am start` 로 연 https 링크에서 사용자 지정 주소로 넘어가는 것을 막으면, 평가자는 다른 경로로 바꾸지 않고 "확인 불가"로 적는다. 다른 경로를 쓰려면 사람의 허락을 받아 계약에 적는다.
- **N4**: `progress.md` 「현재 상태」의 "검사용 프로젝트 없음"은 이제 사실과 다르다. `.env.test` 의 값은 채워져 있고 link 만 없다. 스프린트 끝에 고친다.

### 2회차 검토 (evaluator, 2026-11-08). 판정: **승인**
- 확인한 사실: `supabase/.temp/project-ref` 가 있다. `bash harness/checks/guard.sh` 를 평가자가 직접 돌렸고 "GUARD 통과: 접속 URL 과 link 모두 검사용 프로젝트" 가 나왔다. G0 서술이 맞다. `src/main` 매니페스트의 `uses-permission` 6개, receiver 2개, `<service>` 1개, `flutterEmbedding` 이 지금 있어 A10 (c)의 비교 대상이 실제와 맞는다. `docs/open-questions.md` Q16 행에 사람이 답할 질문(브라우저 경유를 단계 3 통과로 볼지)과 (가) 근거가 들어가 있다.
- C1~C4, R1~R4, N1~N4: 모두 반영됐다. C2 는 D3a(딥링크 해석, 메일 없음)와 D3b(단계 3 글자 그대로)로 나뉘었고, 계약이 단계 3 을 느슨하게 고친 문장은 없다. C3 는 2절, A6 (a)~(e), A9, D2·D3a·D3b 의 "로그아웃 상태에서 시작"으로 판정이 정해진다. C4 는 명세 추적 줄과 A15·A16 으로 덮였다.
- A15·A16·D3a·D3b 는 확인 가능한 문장이다. 자동/직접 표시가 있다. A16 은 메일을 보내지 않고, 검사용 프로젝트에서 anon 키와 사용자 갱신 토큰만 쓰며 판정만 출력한다. D3a 는 `adb` + `dumpsys` 로 판정이 정해진다.
- 새 문제: 범위 확장, 지어낸 기능, 비밀값, CLAUDE.md §8 위반 패키지는 없다. 계약이 스스로 느슨하게 정한 곳도 없다.
- Q16 은 막힘이 아니다. 판단 이유: (가)·(나) 어느 답이 와도 이번 구현(사용자 지정 주소 인텐트 필터, `/reset-password`, 재설정 세션 판정)은 그대로 필요하다. 답이 영향을 주는 곳은 D3b 판정 하나이고, 계약은 답이 오기 전에는 D3b 를 통과로 치지 않는다.

### 참고 (2회차)
- **P1 (Q16 답과 ITEM-003)**: Q16-② 답이 오기 전에 D3b 에 브라우저 페이지가 보이면 ITEM-003 의 `passes` 는 `false` 로 남는다. 그러면 스프린트 0 은 ITEM-003 만 "확인 필요"로 끝난다. 오케스트레이터는 계약 요약을 보일 때 Q16-①·② 를 사람에게 함께 묻는다. 답이 "브라우저가 보이면 안 된다"이면 `token_hash` + `verifyOTP` 방식이 필요하다. 그 방식은 대시보드 설정을 바꾸고 인증 확인 화면 코드도 바꾸므로, 사람이 고른 뒤 계약에 적고 진행한다. 평가자가 그 경로를 스스로 받아들이지 않는다.
- **P2 (A16 구현 메모)**: 웹의 `supabase_flutter` 세션은 브라우저 `localStorage` 에 남는다(`shared_preferences` 웹 키 접두사가 붙을 수 있다). 평가자 스크립트는 키 이름 패턴으로 찾고 값은 출력하지 않는다. 계약 문장은 고칠 필요가 없다.
- **P3**: A8 비고의 `APP_LOAD_LIMIT_MS` 는 `harness/sync-contract.md` 에 정의돼 있다. 평가자 스크립트는 그 값을 따른다.

## 협상 기록 (최대 2회)
| 회차 | 요청 | 반영 |
|------|-----|-----|
| 1 | 차단 C1~C4, 수정 권장 R1~R4, 참고 N1~N4 (위) | (2회차에 반영, 아래) |
| 2 | 평가자 재검토: **승인** (2026-11-08). 차단 없음. 참고 P1~P3 (위 "2회차 검토"). Q16-①·② 는 사람 답을 기다리며, D3b 판정만 영향을 받는다 | **C1**: H 표에서 link 일을 빼고 "G0 시작 전 조건: `guard.sh` 통과(2026-11-08 오케스트레이터 확인)"로 적음. 구현·검수 시작 때 다시 돌리고, link 가 풀리면 멈추고 보고. **C2**: D3 비고의 "브라우저가 한 번 뜨는 것은 괜찮다" 삭제. D3 를 D3a(사용자 지정 주소를 `adb` 로 직접 열어 브라우저 없이 앱이 열리는지, 메일 불필요)와 D3b(실제 메일 링크, 단계 3 글자 그대로, 브라우저 페이지가 보이면 "확인 필요")로 나눔. "브라우저 경유를 통과로 볼지"는 계약 "열린 질문" Q16-② 와 `docs/open-questions.md` Q16 에 사람이 답할 질문으로 적음(스스로 정하지 않음). **C3**: 2절에 "이번 실행의 이벤트 또는 코드 교환일 때만 재설정용, 복원된 기존 세션은 아님" 명시. A6 을 (a)이벤트 (b)코드 교환 성공 (c)교환 실패 (d)기존 일반 세션만 있음 (e)이벤트 없음으로 확장. A9 에 일반 세션이 남은 상태 줄 추가. D2·D3a·D3b 를 로그아웃 상태에서 시작. **C4**: 명세 추적 표에 「갱신 토큰 폐기」 줄 추가, 새 기준 A15(위젯: `signOut` 한 번 호출·범위 인자 없음·`SignOutScope.local` 없음)와 A16(Playwright: 로그아웃 전 저장소의 갱신 토큰으로 로그아웃 후 갱신 호출이 4xx, anon 키만 사용, service role 금지) 추가. **R1**: A11 (b) JWT `role=anon` 또는 `sb_publishable_` 접두사(`sb_secret_` 아님) 판정, `app/build/` 제외. **R2**: 5절에 `src/main` `INTERNET` 추가, A10 을 (a)인텐트 필터 (b)INTERNET (c)기존 권한 6개·receiver 2개·ForegroundService·flutterEmbedding 유지 (d)빌드 성공으로 확장. **R3**: H5 를 최소 3통 + 재시도(D2 1, D3b 꺼진 상태 1, 켜진 상태 1)로, 한도 초과 시 나눠 보낼지 SMTP 를 붙일지 사람이 정한다고 씀. **R4**: 동기화 영향 절에 B-flutter §9.2 용례 근거를 적고 Q16 에도 반영. **N1**: "만들지 않는 것"에 `ensureSemantics()` 호출과 인증 확인 화면 라벨만, 다른 네 화면은 안 고침, progress 1T 줄 기록을 명시. **N2**: 커밋 계획에 `관련:` 줄과 Q16 변경 별도 `docs(spec)` 커밋 반영. **N3**: D3b 비고에 반영(Chrome 이 막으면 "확인 불가", 다른 경로는 사람 허락 후 계약에 적음). **N4**: 커밋 4(progress)에서 「현재 상태」 문장 수정 항목으로 반영. |

### 승인 후 변경 (사용자 지시, 2026-11-08)
- Q16 ①② 결정을 D3b 와 「결정된 질문」에 반영했다(D3b: 브라우저 경유 허용, 최종적으로 앱이 열리면 통과).
- H3 갱신: 메일이 필요한 D2·D3b 는 별도 계정 `TEST_EMAIL_MAIL`·`TEST_PASSWORD_MAIL` 을 쓴다(`.env.example` 에 키 이름만 추가). H2·H4 완료 확인. 새 기준·범위 변경 없음 — evaluator 는 검수 때 이 변경을 기준으로 판정한다.
