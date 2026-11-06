# 검증 스크립트

| 파일 | 하는 일 |
|---|---|
| `guard.sh` | 안전장치. 접속 URL 과 link 된 프로젝트가 검사용이 아니면 중단. 값을 출력하지 않는다 |
| `env.sh` | `.env` 형식 파일 읽기 (다른 스크립트가 불러 쓴다) |
| `run-all.sh` | guard → 연결 확인 → 원격 플래그 검사 → 지금까지의 스크립트 전부 실행 (회귀 검사) |
| `db-push-test.sh` | guard 후 검사용 프로젝트에 `supabase db push --remote --yes`. 인자를 받지 않는다. 사람 확인을 거친다 |
| `db-test-remote.sh` | guard 후 검사용 프로젝트에서 SQL 테스트. 인자를 받지 않는다. 사람 확인을 거친다. 내용은 Q4 가 정해지면 사람이 채운다 |
| `policy-literals.sh` | `policies.dart` 의 값을 규칙 코드에 다시 쓴 후보를 뽑는다. 판단은 평가자가 한다 |
| `package.json`, `package-lock.json` | Playwright 를 정확한 버전으로 고정한다. Chromium 은 Playwright 버전에 묶인다 |
| `flutter-page.mjs` | Flutter 페이지를 열고 화면이 나타날 때까지 기다린다 |
| `warmup.mjs` | `init.sh` 가 부른다. 새 서버에서 화면이 실제로 뜨는지 확인한다 |
| `sync-acceptance.example.mjs` | 브라우저 두 개 동기화 검사 템플릿 |
| `../tools/sweep_check.sh` | 원본 이름·도메인 검사. `run-all.sh` 가 부른다. `brand.json` 이 없으면 경고만 낸다. 출력은 파일 경로:줄 번호뿐이다 |
| `sprint-<id>.*` | 스프린트 계약의 "자동" 기준을 사용자처럼 조작해 검증 (평가자가 작성) |
| `sync-*.mjs` | 동기화 검사 (템플릿을 복사해 채움) |
| `artifacts/` | 로그, 실패 스크린샷. git 에 올리지 않는다 |

## 새 스크립트 규칙
- 서버에 닿으면 **맨 앞에서** `guard.sh` 를 부른다.
- 비밀값을 출력하지 않는다. service role 키를 쓰지 않는다.
- `sprint-*`·`sync-*` 에는 `--remote`, `--linked`, `--db-url`, `--project-ref`, `db-push-test.sh`, `db-test-remote.sh` 를 쓰지 않는다. 주석에 있어도 `run-all.sh` 가 실행을 거부한다 (`run-all.sh` 는 확인 없이 돌므로 사람 확인을 건너뛰지 못하게 한다).
- 평가자는 이 폴더에서 `sprint-*`·`sync-*` 만 쓴다. 나머지 스크립트는 사람이 고친다.

## Playwright 설치
`harness/checks/` 에서:
```sh
npm ci
npm run install-browser
```
브라우저는 `PLAYWRIGHT_BROWSERS_PATH=0` 으로 `node_modules` 안에 받는다. 그래서 git·sweep 에서 함께 빠진다. 직접 돌릴 때도 이 환경 변수를 넣는다 (`run-all.sh`, `init.sh` 는 넣어 준다).

## 헤드리스 스크린샷
새 `flutter run -d web-server`(디버그)의 **첫 탭은 비어 있다.** 렌더러 문제가 아니다.

| 시험 | 결과 |
|---|---|
| 새 서버, 첫 탭 (GPU 있음·`--disable-gpu` 모두) | 150초가 지나도 `flutter-view` 없음. 대기 중인 요청도 없음. `main` 이 시작되지 않음 |
| 같은 탭 새로고침, 또는 다음 탭 | 2~5초 안에 그려짐 |
| 첫 탭이 아니면서 `--disable-gpu` | CPU 대체 렌더링으로 그려짐 (`Falling back to CPU-only rendering`) |
| Chrome 의 `--screenshot` 을 `--virtual-time-budget` 없이 | Flutter 가 그리기 전에 찍혀 비어 있음 |

Flutter 도구가 첫 연결을 왜 멈춰 두는지는 확인하지 못했다(디버그 연결 쪽으로 추정). 지금 할 일은 다음과 같다.

- `./init.sh` 를 먼저 돌린다. `warmup.mjs` 가 첫 탭을 대신 열어 화면이 뜰 때까지 확인한다. 약 20초 더 걸린다.
- 페이지는 `page.goto` 대신 `openFlutter(page, url)` 로 연다. 화면이 안 뜨면 새로고침한다.
- 찍기 전에 화면이 다 그려지도록 기다리고, Playwright 의 `page.screenshot()` 을 쓴다. Chrome 의 `--screenshot` 은 쓰지 않는다.
- 비교할 때는 화면 크기를 고정한다: `browser.newContext({ viewport: { width, height } })`.
- 디버그 빌드는 오른쪽 위에 DEBUG 띠가 있어 `imgdiff.py --mode pixel` 점수에 들어간다. 그 영역은 빼고 읽는다.

새 서버에서 드물게 `.dart_tool/package_config.json` 을 못 찾아 컴파일이 실패한 적이 있다 (시험 중 1번, 원인 미확정). `init.sh` 가 실패로 알리므로 한 번 더 돌린다.

## 출력 규칙
기준 하나당 한 줄:
```
PASS 1 목록에 새 항목이 즉시 표시됨
FAIL 2 빈 이름 입력 시 오류 문구 없음 → artifacts/sprint-4-c2.png
```
스크립트는 하나라도 FAIL 이면 0이 아닌 종료 코드로 끝나야 합니다.

## 왜 스크립트인가
- 도구를 하나씩 부르며 중간 결과를 전부 읽으면 컨텍스트가 빨리 찹니다. 스크립트로 한 번에 돌리고 요약만 읽습니다.
- 쌓인 스크립트가 그대로 회귀 테스트가 되어, 새 스프린트가 이전 기능을 깨뜨렸는지 매번 확인됩니다.
- 디자인·사용감처럼 눈으로 봐야 하는 기준은 스크립트로 판정하지 않고 평가자가 직접 봅니다.
