#!/usr/bin/env bash
# 모든 검증 스크립트를 실행하는 회귀 검사. 검사용 Supabase 프로젝트에서만 돈다.
#  - sprint-*           : 스프린트별 기능 검증 (평가자가 작성)
#  - sync-*.{mjs,js,..} : 두 클라이언트 동기화 검증 (*.example.* 템플릿은 건너뜀)
# 결과 요약만 출력하고, 상세 로그는 harness/checks/artifacts/ 에 저장합니다.
# 여기서 supabase db push 를 부르지 않습니다 (확인 없이 도는 허용 목록에 있음).
set -uo pipefail

cd "$(dirname "$0")"
./guard.sh || exit 1

. ./env.sh
ROOT="$(cd ../.. && pwd)"
ROOT_ENV="$ROOT/.env.test"
APP_ENV="$ROOT/app/.env.test"

# --- 연결 확인 -------------------------------------------------------------
url="$(env_value "$APP_ENV" SUPABASE_URL)"
key="$(env_value "$APP_ENV" SUPABASE_ANON_KEY)"
if [ -z "$key" ]; then
  echo "app/.env.test 에 SUPABASE_ANON_KEY 가 비어 있습니다." >&2
  exit 1
fi
# 키가 프로세스 목록에 보이지 않게 표준 입력으로 넘긴다.
status="$(printf 'header = "apikey: %s"\n' "$key" |
  curl -sS -o /dev/null -w '%{http_code}' --max-time 15 --config - "${url%/}/auth/v1/health" 2>/dev/null)"
if [ "$status" != "200" ]; then
  echo "검사용 프로젝트 접속 실패 (HTTP ${status:-응답 없음})." >&2
  echo "7일 미사용으로 일시정지됐을 수 있음. 대시보드에서 Restore 하세요" >&2
  exit 1
fi
unset key

# --- 검사 스크립트에 넘길 값 (DB 비밀번호는 넘기지 않는다) -----------------
export SUPABASE_URL="$url"
SUPABASE_ANON_KEY="$(env_value "$APP_ENV" SUPABASE_ANON_KEY)"
export SUPABASE_ANON_KEY
for name in TEST_EMAIL TEST_PASSWORD TEST_EMAIL_2 TEST_PASSWORD_2; do
  export "$name=$(env_value "$ROOT_ENV" "$name")"
done

# --- 원격 플래그 검사 -------------------------------------------------------
# run-all.sh 는 확인 없이 돈다. 검증 스크립트가 원격 작업이나 사람 확인을 거칠 스크립트를
# 부르면 그 확인을 건너뛰게 되므로, 하나라도 있으면 아무것도 실행하지 않고 중단한다.
scripts=()
for f in sprint-* sync-*; do
  [ -f "$f" ] || continue
  case "$f" in *.example.*) continue ;; esac
  scripts+=("$f")
done
if [ "${#scripts[@]}" -gt 0 ]; then
  hits="$(grep -nE -- '--(remote|linked|db-url|project-ref)([^a-zA-Z0-9_-]|$)|db-(push-test|test-remote)\.sh' "${scripts[@]}" /dev/null | cut -d: -f1,2)"
  if [ -n "$hits" ]; then
    echo "검증 스크립트에 supabase 원격 플래그가 있어 실행하지 않고 중단합니다:" >&2
    echo "$hits" >&2
    exit 1
  fi
fi

# --- 검사 실행 --------------------------------------------------------------
mkdir -p artifacts
export PLAYWRIGHT_BROWSERS_PATH=0   # 브라우저는 node_modules 안에 있다
fail=0
found=0
ok=0
skipped=0
failed=0

# 원본 이름·도메인 검사. 출력은 파일 경로:줄 번호뿐이다.
../tools/sweep_check.sh || fail=1

for f in "${scripts[@]+"${scripts[@]}"}"; do
  case "$f" in
    *.sh)       cmd=(bash "$f") ;;
    *.py)       cmd=(python3 "$f") ;;
    *.js|*.mjs) cmd=(node "$f") ;;
    *.ts)       cmd=(npx --yes tsx "$f") ;;
    *.dart)     cmd=(dart run "$f") ;;
    *) continue ;;
  esac
  found=1
  # 확장자까지 넣는다: sprint-1.mjs 와 sprint-1.sh 처럼 이름이 같은 스크립트의 로그가 덮어써지지 않게.
  log="artifacts/run-all-${f}.log"
  if "${cmd[@]}" >"$log" 2>&1; then
    # 종료 0 이어도 PASS 줄이 하나도 없으면 검사한 것이 아니다. OK 로 적지 않는다 (2026-12-24 사람 결정).
    passes="$(grep -c '^PASS' "$log" || true)"
    if [ "$passes" -gt 0 ]; then
      ok=$((ok + 1))
      echo "OK    $f  ($passes pass)"
    else
      skipped=$((skipped + 1))
      reason="$(grep -m1 '^SKIP' "$log" | cut -c6- || true)"
      echo "SKIP  $f  (${reason:-PASS 줄 없음})"
    fi
  else
    fail=1
    failed=$((failed + 1))
    echo "FAIL  $f  → $log"
    grep '^FAIL' "$log" | head -10
  fi
done

[ "$found" -eq 1 ] || echo "검증 스크립트가 아직 없습니다."
echo "요약: OK $ok, SKIP $skipped, FAIL $failed (SKIP 은 통과 근거가 아니다)"
exit $fail
