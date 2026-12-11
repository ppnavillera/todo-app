# 스프린트 4A-2 검수 (1회차) — 진행 중 기록

- 평가자: evaluator, 실제로 돈 모델 **Opus 5.5 (`claude-opus-5-5`)**. 시작 2026-12-11 (KST).
- 대상: 앱 코드 = 생성자 마지막 커밋 `06e7e7d`(구현 `4472e89`~`d351a6a`, 문구 수정안 적용 `37ef339`). 비교 기준 BASE = `19f81a0`(계약 머리).
- 상태: **진행 중** (사용 한도 429 로 한 번 끊겼다. 아래는 끊기기 전까지와 그 뒤 이어 한 것). 웹·정적 검수를 마친 뒤 안드로이드(A57·A58·A60·A63 안드로이드 쪽·A66, A41 대체 판정) 전에 멈추고 H6 를 요청한다.

## 판정: (검수 중 — 아직 없음)

## 정적 검사와 단위 테스트 (끝남)
- `flutter analyze`: 이슈 0 (`artifacts/sprint-4A-2-r1-analyze.log`)
- `flutter test` (VM): 통과 2015 / 실패 0 / 건너뜀 0, § 없는 이름 0
- `flutter test --platform chrome test/core`: 통과 1137 / 실패 0
- `TZ=America/New_York flutter test test/core`: 통과 1137 / 실패 0
- 정책 값 검사(`policy-literals.sh`, `artifacts/sprint-4A-2-r1-policy-literals.log`): 4A-2 에서 바뀐 lib 파일의 후보 6개 — 모두 `group_sections.dart` 의 우선순위 값 0/1/3/5(spec §4.5 [확인])가 `conflictRetryMax=5`·`endConditionChoiceCount=3` 과 우연히 같은 숫자. 위반 0.
- `sprint-4A-2.sh`(평가자 새 스크립트, `SPRINT4A2_REUSE=1` 로 위 결과 재사용): PASS 10 / FAIL 0 — A1·A2·A3(8장 새 값 표 18개 상수, V3 `showChecklistItemsInSmartLists` 있음, V4 `defaultShowCompleted` 표시 `[미확인]` = Q87)·A5·A65·A59·A44·A47·A52·A54(단위·위젯).

## 평가자 스크립트 갱신 (계약 10.1) — 전후 PASS 수
- 갱신 전 `run-all.sh`(`artifacts/sprint-4A-2-r1-runall-before.log`, 종료 1): `sprint-1.sh` FAIL A47(「app 작업 트리 1」 = 생성자가 남긴 추적 안 된 `app/test/tmp_capture/`, 사람이 지울 파일), `sprint-4A-1.mjs` 14 PASS / FAIL 3(A23 완료 칸에 완료 할 일, A26 이름 한 칸 창 흐름, A19 = A26 실패로 남은 창 때문). 나머지 OK: 0-web 6·0.sh 13·1.mjs 30·1T.mjs 6·1T.sh 11·2.sh 21·3.mjs 10·3.sh 40·3B.mjs 6·3B.sh 20·3C.sh 18·4A-1.sh 13·sync-acceptance 7, 4A-2.sh 10. 안드로이드 스크립트는 SKIP(통과 근거 아님).
- 고친 것 `sprint-4A-1.mjs`: A26 목록 → 「목록 추가」 화면(INPUT 「이름」 + ✓ 「목록 저장」), 태그 이름 칸 찾기, 서버 거절 블록(FULL) 「목록 추가」 흐름 + 문구 「무료 목록의 개수 제한에 도달했습니다.」(10.1 2행, 고쳐 씀), 태그 중복 블록(FULL)은 창 안 안내를 적고 닫은 뒤 메뉴를 봄(R1), A55h 에 자동 포커스 판정 추가(A61), A23 은 완료 할 일이 「완료 칸」(「… 완료 해제」)에만 있으면 새는 것으로 보지 않음(ITEM-217, 10.1 에 없던 줄 — 「확인 필요」).
- 갱신 뒤 `sprint-4A-1.mjs` 기본 실행: **PASS 17 / FAIL 0** (`artifacts/sprint-4A-2-r1-4A1mjs-after.log`). `SPRINT4A1_FULL=1` 은 아직 안 돌림.

## 웹 E2E `sprint-4A-2.mjs` (진행 중)
- 기본 실행: A61 PASS(가)~(라) 모두 클릭 없이 INPUT 포커스·글자 들어감, A4 PASS.
- 계정 ③(`artifacts/sprint-4A-2-r1-mjs-a3b.log`): PASS A36·A36b·A37·A39·A40c(오늘·일반)·A40b·A41(Playwright 1번째 시도에 성공)·A41(그룹)·A35·A42·A43·A45·A50·A46·A48·A49. A40·A38·A53 은 평가자 스크립트 문제로 고친 뒤 다시 잰다.
- 계정 ①②④(`artifacts/sprint-4A-2-r1-mjs-a124c.log`): PASS A32·A34·A29·A30·A28·A28b·A51·A64(목록). A27·A27b·A31·A33·A63·A64(할 일) 은 조사 중(A63 은 폴더·태그 「이름 바꾸기」 칸의 INPUT 에 aria-label 이 없다 — 앱 쪽 후보).
- N2 화면(사람 요청): `harness/checks/artifacts/sprint-4A-2-n2-week.png`(다음 7일), `-n2-today.png`, `-n2-tomorrow.png` (411×840 ×2.625, 날짜 데이터 d1~d11, 실행일 12월 11일 금).

### 이어서 (사용 한도 뒤, 2026-12-11 오후)
- `SPRINT4A2_FULL=1` 전체 실행(`artifacts/sprint-4A-2-r1-mjs-full.log`, 새 계정 4개): PASS A61·A36·A36b·A37·A39·A40·A40b·A40c(오늘·일반)·A41(Playwright 첫 시도에 길게 눌러 끌기 성공, sort_orders `list:{id}` 3행, 새로고침·두 번째 브라우저 같음)·A41(그룹)·A35·A42·A38·A43·A45·A50·A46·A48·A49·A53·A27·A27b·A31·A32·A34·A29·A30·A28·A28b·A51·A64(목록)·A4. FAIL: **A63(앱)** — 「목록 편집」 이름 칸은 textbox 「이름」이 0개, 「폴더 이름 바꾸기」·「태그 이름 바꾸기」 칸은 INPUT 에 aria-label 없음. A33·A64(할 일 한도의 VALIDATION 부분)는 평가자 스크립트를 고쳐 다시 잰다.
