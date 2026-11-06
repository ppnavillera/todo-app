# 열린 질문

명세에 없거나 모순인 것, 결정을 기다리는 것을 적는다 (CLAUDE.md §9).
상태: **막힘**(답이 있어야 진행) / **열림**(임시 처리로 진행 중, 답이 오면 고침) / **닫힘**.

| # | 날짜 | 출처 | 내용 | 지금 처리 | 상태 |
|---|---|---|---|---|---|
| Q1 | 2026-11-02 | spec.md §5.2 자동 저장 | "직전 요청과 간격"의 "요청"에, 이미 예약된 저장이 있어 새로 예약하지 않은 요청도 드는가. spec 예시(100ms 간격 → 150·300·…·2500)는 두 해석 모두 같은 결과라 예시로는 가를 수 없다 | 글자 그대로 읽어 **모든 요청**을 간격 계산에 넣었다 (`core/rules/autosave/autosave_delay.dart`). 결과 차이는 지연 값이 조금 달라지는 정도 | 열림 |
| Q2 | 2026-11-02 | B-flutter §2 `test/`, §5.2 | 공통 규칙 테스트는 `shared-testdata/` JSON 을 읽고, VM 과 Chrome 둘 다에서 돌아야 한다. Chrome 테스트에서는 `dart:io` 로 파일을 읽을 수 없다. 읽는 방법이 문서에 없다 | 2단계 전에 정한다. 후보: (가) JSON → Dart 상수 파일을 만드는 생성 스크립트(추가 패키지 없음), (나) 테스트 자산으로 묶어 읽기 | 열림 |
| Q3 | 2026-11-02 | 명세에 없음 | 안드로이드 패키지 이름(applicationId)과 웹 앱 이름. 앱 링크(00 §6, 0단계 Supabase 재설정 돌아오기)에 쓰여 나중에 바꾸기 번거롭다 | 2026-11-03 답: `io.github.ppnavillera.halilapp` (안드로이드 namespace·applicationId). 앱 이름 "할일앱" | 닫힘 |
| Q4 | 2026-11-06 | 00 §1.1 `supabase/tests/`, CLAUDE.md §7.1 | SQL 테스트를 어떻게 돌리는지 문서에 없다. `supabase test db` 는 기본이 로컬이고, `--remote` 를 붙여도 pgTAP 실행기로 Docker 를 쓰는지 아직 확인하지 못했다(CLI 3.0.0 바이너리에 `supabase/pg_prove:3.36` 이미지 이름이 있어 쓸 가능성이 높다). 로컬 Docker 는 금지다. 이 컴퓨터에 `psql`·`pg_prove` 는 없다 | `harness/checks/db-test-remote.sh` 는 뼈대만 두었고 실패로 끝난다. 검사용 프로젝트가 생기면 사람이 `supabase test db --remote` 를 시험한다. Docker 가 필요하면 (가) 테스트 실행기로만 Docker 허용 (나) `psql` 설치 후 직접 실행 중에서 고른다. 1단계 SQL 테스트 전에 답이 필요하다 | 열림 |
| Q5 | 2026-11-07 | 00 §1.1 `seed.sql`, `harness/checks/db-push-test.sh` | `seed.sql`(plan_limits 기본 행)을 어떻게 올리는지 문서에 없다. `supabase db push` 는 `--include-seed` 없이는 seed 를 넣지 않는데, `db-push-test.sh` 는 인자를 받지 않는다 | 1단계에서 정한다. 후보: (가) 스크립트에 `--include-seed` 추가(사람이 수정), (나) plan_limits 를 마이그레이션에 넣기 | 열림 |
