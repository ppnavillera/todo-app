# 서브에이전트 하네스

Planner(명세 분할자) · Generator · Evaluator 세 역할이 파일로 소통하며 스프린트를 돈다. 규칙은 `CLAUDE.md` §10 이 기준이고, 이 문서는 지도다. 명세의 기준은 `docs/` 이고 `harness/spec.md` 는 없다.

```
/split-spec  planner(Opus)  docs/ → features.json, 없는 것은 open-questions.md
             evaluator(Opus) 분할 결과 검토
     │
/sprint ──┬─ 계약   generator(Sonnet) 제안 ⇄ evaluator(Opus) 승인 (최대 2회)
          ├─ 구현   generator
          ├─ 검수   evaluator
          │         ① analyze·test(VM·Chrome) ② § 단위 테스트 대조 ③ 정책 값 검사
          │         ④ 기능 검증 스크립트 ⑤ 동기화 표 ⑥ run-all.sh 회귀 ⑦ 직접 확인
          ├─ 실패 시 수정 → 재검수 (최대 3회)
          └─ 커밋 → 멈추고 보고 → 사용자 "go" 를 기다림
```

## 시작하기
1. 검사용 Supabase 프로젝트를 만들고 `.env.test`, `app/.env.test` 를 채운 뒤 link 한다
2. `harness/checks/guard.sh` 통과 확인
3. `/agents` 에서 planner, generator, evaluator, `/permissions` 에서 차단 규칙 확인
4. `/split-spec` → `/sprint`

## 파일 구조
```
CLAUDE.md §10              역할, 파일 규칙, 스프린트 절차, 검사용 프로젝트 운영
init.sh                    앱 실행 (개발 / --test / --stop)
.claude/settings.json      권한, 훅 (dart format, supabase 원격 차단)
.claude/agents/            planner, generator, evaluator
.claude/skills/            split-spec, sprint, harness-audit
harness/features.json      /split-spec 이 만든다 (아직 없음)
harness/sync-contract.md   docs/ 를 가리키는 동기화 검증표, 기다리는 시간의 근거
harness/criteria.md        평가 기준 (사람 전용)
harness/progress.md        진행 기록, 스프린트 순서 표
harness/harness-log.md     실행 기록 (audit 근거)
harness/checks/            guard.sh, run-all.sh, db-*.sh, Playwright, 검증 스크립트
harness/tools/             sweep_check.sh, features_to_csv.py, replica/(외부 도구)
harness/reference/         원본 스크린샷 (git 제외)
harness/contracts/         스프린트 계약
harness/evaluations/       검수 결과
harness/templates/         계약·검수 양식
```

## 원본에서 바꾼 것
| 원본 | 이 프로젝트 |
|---|---|
| `/plan <요청>` 으로 스펙을 넓힘 | `/split-spec` 은 `docs/` 를 나누기만 한다 (내장 `/plan` 과 겹치지 않게 이름도 바꿈) |
| `harness/spec.md` | 없음. `docs/` 가 기준 |
| 스프린트 3~5개 | B-flutter §6 단계 + `1T` (`progress.md` 표) |
| sync-contract 가 규칙을 정함 | `docs/` 를 가리키는 검증표 |
| 로컬 BaaS | 검사용 프로젝트 + `guard.sh` |
| 반영 3초 고정 | 00 §8 경로에 맞춘 제한값 (`sync-contract.md` §2) |
| "끝까지" 연속 실행 | 없음. 스프린트마다 멈추고 "go" 대기 (CLAUDE.md §5) |
| 품질 기준 독창성 | 빼고 명세 충실도·명세 추적을 넣음 |
