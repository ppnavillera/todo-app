---
name: sprint
description: 다음 스프린트 1회를 실행한다. generator가 계약을 제안하고 evaluator가 승인한 뒤, 구현 → 검수(정적 검사·단위 테스트 + 검증 스크립트 + 회귀 검사 + 직접 확인) → 수정 루프를 합격까지(최대 3회) 돈다. /sprint 또는 /sprint <id>로 실행한다.
---

# /sprint 절차

오케스트레이터는 순서만 제어합니다. 코드를 직접 쓰거나 판정을 대신하지 않습니다.
서브에이전트에는 대화 내용이 아니라 **파일 경로와 모드**만 넘깁니다.

스프린트 하나가 끝나면 멈춥니다. 다음 스프린트는 사용자가 **"go"** 라고 할 때 시작합니다 (CLAUDE.md §5).

## 0. 준비
- `harness/features.json` 이 없으면 멈추고 `/split-spec` 을 먼저 돌리라고 알립니다.
- `harness/progress.md` 의 "스프린트 순서" 표와 `features.json` 을 읽고, 표 순서로 `passes: false` 가 남은 가장 앞 스프린트 id 를 정합니다. **번호 크기로 정하지 않습니다** (`1T` 가 `2` 앞입니다).
- 해당 스프린트 항목이 없으면 "모든 스프린트 완료"를 보고하고 `harness/checks/run-all.sh` 로 최종 회귀 검사를 한 번 실행합니다.
- `harness/checks/guard.sh` 를 돌립니다. 중단되면 스프린트를 시작하지 않고 사용자에게 알립니다.
- `docs/open-questions.md` 에 이번 스프린트를 막는 `막힘` 질문이 있으면 시작하지 않고 묻습니다.

## 1. 계약 (최대 2회 왕복)
1. `generator` 를 모드 "contract", 스프린트 id 로 호출 → `harness/contracts/sprint-<id>.md`
2. `evaluator` 를 모드 "review-contract" 로 호출
3. 상태가 `수정 요청` 이면 1로 한 번 더 돌아갑니다. 2회 안에 `승인` 이 안 되면 멈추고 사용자에게 두 쪽 의견을 보여줍니다.
4. 계약이 `docs/` 를 바꿔야 한다고 하면 고치지 않고 `docs/open-questions.md` 에 적고 사용자에게 묻습니다.

## 2. 구현
- `generator` 를 모드 "build", 스프린트 id 로 호출합니다.

## 3. 검수
- `evaluator` 를 모드 "evaluate", 스프린트 id 로 호출 → `harness/checks/sprint-<id>.*`, `harness/evaluations/sprint-<id>.md`
- 평가자는 `flutter analyze`·`test`(VM·Chrome), § 단위 테스트 대조, 정책 값 검사, 이번 스프린트 스크립트, 동기화 검사(수단별), `run-all.sh` 회귀 검사, 직접 조작 확인을 모두 수행합니다.

## 4. 판정 처리
- **통과**: 5단계로.
- **실패**: `generator` 를 모드 "fix" 로 호출한 뒤 3단계를 반복합니다.
- 실패가 3회 누적되면 멈추고 사용자에게 보고합니다: 남은 필수 수정, 생성자의 이견, 추천 다음 행동.

## 5. 마무리
1. `harness/harness-log.md` 에 한 줄 추가: 스프린트, 계약 왕복 수, 검수 횟수, 최종 판정, 평가자가 잡은 필수 수정 수, 회귀 실패 여부.
   (이 기록이 나중에 `/harness-audit` 에서 "어떤 구성요소가 실제로 일하는가"를 판단하는 근거가 됩니다.)
2. 커밋되었는지 확인합니다. 메시지 형식은 CLAUDE.md §5 의 Conventional Commits 입니다: 제목 `타입(범위): 요약`(범위는 스프린트 id, 예: `feat(1T): …`), 본문은 빈 줄 + 한 일 목록, 해당하는 것이 있으면 마지막에 `관련: ITEM-…, Q…` 한 줄. 한 스프린트가 내용에 따라 feat·test·fix 커밋 여러 개로 나뉠 수 있습니다. `git push` 는 권한 설정상 사용자 확인을 거칩니다.
3. **멈추고 보고합니다** (CLAUDE.md §5): 만든·바꾼 파일, 실행 명령, 확인 방법, 남은 일·막힌 일, `open-questions.md` 에 새로 적은 것, 다음 스프린트 id.
4. 사용자가 "go" 라고 하기 전에는 다음 스프린트를 시작하지 않습니다.
