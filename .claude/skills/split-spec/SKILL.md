---
name: split-spec
description: docs/ 명세를 planner(명세 분할자)로 나눠 harness/features.json 을 만든다. 새 기능을 만들지 않는다. /split-spec 으로 실행한다.
disable-model-invocation: true
---

# /split-spec 절차

입력은 사용자의 요청이 아니라 `docs/` 입니다. 오케스트레이터가 내용을 보태거나 줄이지 않습니다.

1. `harness/features.json` 이 이미 있으면 덮어쓸지 사용자에게 먼저 묻습니다. `passes: true` 항목이 있으면 그 수를 같이 알립니다.
2. `harness/spec.md` 를 만들지 않습니다. `planner` 서브에이전트를 호출합니다. 전달 내용:
   - 읽을 것: `CLAUDE.md`, `harness/progress.md` 의 "스프린트 순서" 표, `docs/`
   - 출력 경로: `harness/features.json`, 명세에 없는 것은 `docs/open-questions.md`
3. 결과를 확인합니다 (`python3 -m json.tool harness/features.json`).
   - 모든 항목에 `id`, `refs`(비어 있지 않음), `flows`, `description`, `steps`(비어 있지 않음), `sprint`, `passes` 가 있는가
   - `id` 가 겹치지 않는가, 모든 항목이 `passes: false` 인가
   - `sprint` 가 `harness/progress.md` 표에 있는 id 인가
   - 표의 모든 스프린트(`E0`~`E10` 포함)에 항목이 있는가. 없으면 왜 없는지 보고한다
   - 스프린트 `6` 에 `1T` 임시 삭제를 00 §8.5 로 바꾸는 항목이 있는가
4. `evaluator` 를 모드 "review-features" 로 호출합니다 → `harness/evaluations/split-spec-review.md`.
5. 평가자의 지적이 있으면 `planner` 를 한 번 더 호출해 반영합니다. 그래도 남으면 사용자에게 두 쪽 의견을 보여 줍니다.
6. 사용자에게 보고합니다: 항목 수, 스프린트별 항목 수, 평가자 지적 사항, `open-questions.md` 에 새로 적힌 번호(막힘 / 열림).
   막힘 상태의 질문은 답을 받기 전에 그 스프린트를 시작하지 않습니다.
7. `harness/progress.md` 에 "features.json 생성" 기록을 추가합니다. 커밋은 사용자가 검토한 뒤 요청할 때 합니다.
