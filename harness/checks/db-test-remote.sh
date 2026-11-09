#!/usr/bin/env bash
# 검사용 프로젝트에서 SQL 테스트(supabase/tests/**/*.sql)를 psql 로 돌린다 (Q4 결정: Docker 를 쓰지 않는다).
# 사람 확인은 settings.json 의 ask 가 맡는다. 인자를 받지 않는다.
#
# - 접속: Supabase Session pooler (IPv4). 사용자 postgres.<검사용 ref>, 비밀번호는 .env.test 의
#   SUPABASE_DB_PASSWORD. ref 는 guard.sh 가 확인한 검사용 ref 만 쓴다. 값은 출력하지 않는다.
# - 각 파일을 begin; … rollback; 으로 감싸 실행한다. 파일 안에 commit 이 있으면 돌리지 않는다.
# - 실패 판정: psql 오류, "not ok" 줄, pgTAP finish() 의 "# Looks like …" 줄, ok 줄이 하나도 없음.
# - 테스트 파일이 없으면 접속과 pgTAP 설치만 확인하고 실패로 끝낸다 (빈 통과를 막는다).
set -euo pipefail

cd "$(dirname "$0")"
./guard.sh

if [ "$#" -ne 0 ]; then
  echo "db-test-remote.sh 는 인자를 받지 않습니다." >&2
  exit 2
fi

. ./env.sh
ROOT="$(cd ../.. && pwd)"

# 검사용 프로젝트(서울 리전)의 Session pooler 주소. 대시보드 Connect → Session pooler 에서 확인 (2026-11-09).
POOLER_HOST="aws-0-ap-northeast-2.pooler.supabase.com"
POOLER_PORT="5432"

PSQL="$(command -v psql || true)"
for p in /opt/homebrew/opt/libpq/bin/psql /usr/local/opt/libpq/bin/psql; do
  [ -n "$PSQL" ] && break
  [ -x "$p" ] && PSQL="$p"
done
if [ -z "$PSQL" ]; then
  echo "psql 이 없습니다. brew install libpq 를 실행하세요." >&2
  exit 1
fi

TEST_REF="$(env_value "$ROOT/.env.test" SUPABASE_TEST_PROJECT_REF)"
DB_PASSWORD="$(env_value "$ROOT/.env.test" SUPABASE_DB_PASSWORD)"
if [ -z "$DB_PASSWORD" ]; then
  echo ".env.test 에 SUPABASE_DB_PASSWORD 가 비어 있습니다." >&2
  exit 1
fi

export PGHOST="$POOLER_HOST" PGPORT="$POOLER_PORT" PGDATABASE="postgres"
export PGUSER="postgres.$TEST_REF" PGPASSWORD="$DB_PASSWORD"
export PGSSLMODE="require" PGCONNECT_TIMEOUT="15" PGAPPNAME="db-test-remote"
unset DB_PASSWORD

run_psql() {
  "$PSQL" -X -q -A -t -v ON_ERROR_STOP=1 "$@"
}

# 접속과 pgTAP 확인
if ! pgtap="$(run_psql -c "select extversion from pg_extension where extname = 'pgtap'" 2>&1)"; then
  echo "검사용 DB 에 접속하지 못했습니다:" >&2
  echo "$pgtap" | sed 's/^/  /' >&2
  exit 1
fi
if [ -z "$pgtap" ]; then
  echo "검사용 DB 에 pgtap 확장이 없습니다 (대시보드 Database → Extensions)." >&2
  exit 1
fi
echo "접속 확인: 검사용 DB, pgtap $pgtap"

TEST_DIR="$ROOT/supabase/tests"
files=()
if [ -d "$TEST_DIR" ]; then
  while IFS= read -r f; do files+=("$f"); done < <(find "$TEST_DIR" -type f -name '*.sql' | LC_ALL=C sort)
fi
if [ "${#files[@]}" -eq 0 ]; then
  echo "SQL 테스트 파일이 없습니다 (supabase/tests/**/*.sql). 실패로 끝냅니다." >&2
  exit 1
fi

total_ok=0
total_fail=0
failed_files=()
for f in "${files[@]}"; do
  rel="${f#"$ROOT"/}"
  if grep -Eiq '^[[:space:]]*commit[[:space:]]*;' "$f"; then
    echo "FAIL $rel: commit 이 있습니다. 테스트는 rollback 으로 끝나야 합니다."
    failed_files+=("$rel"); continue
  fi
  status=0
  out="$( { echo 'begin;'; cat "$f"; echo; echo 'rollback;'; } | run_psql -f - 2>&1 )" || status=$?
  ok=$(printf '%s\n' "$out" | grep -Ec '^ok [0-9]+' || true)
  bad=$(printf '%s\n' "$out" | grep -Ec '^not ok [0-9]+' || true)
  looks=$(printf '%s\n' "$out" | grep -Ec '^# Looks like' || true)
  total_ok=$((total_ok + ok))
  total_fail=$((total_fail + bad))
  if [ "$status" -ne 0 ] || [ "$bad" -gt 0 ] || [ "$looks" -gt 0 ] || [ "$ok" -eq 0 ]; then
    echo "FAIL $rel (ok $ok, not ok $bad, psql 종료 $status)"
    printf '%s\n' "$out" | grep -Ev '^ok [0-9]+' | grep -Ev '^[[:space:]]*$' | sed 's/^/    /' | head -60
    failed_files+=("$rel")
  else
    echo "PASS $rel (ok $ok)"
  fi
done

echo "SQL 테스트: 파일 ${#files[@]}개, ok $total_ok, not ok $total_fail, 실패 파일 ${#failed_files[@]}개"
[ "${#failed_files[@]}" -eq 0 ]
