#!/usr/bin/env bash
# 검사용 프로젝트에 마이그레이션을 반영한다. 시연용 프로젝트 반영은 사람이 직접 link 를 바꿔서 한다.
# 사람 확인은 settings.json 의 ask 가 맡으므로 supabase 명령에는 --yes 를 붙인다.
# 인자를 받지 않는다: --remote=<ref> 같은 인자로 다른 프로젝트에 가지 못하게 한다.
# supabase CLI 3 은 --remote 가 없으면 로컬 DB 를 가리키고, --remote=<ref> 는 link 와 무관하게
# 그 프로젝트로 가며 환경 변수의 비밀번호도 쓰지 않는다. 그래서 guard 로 link 를 확인한 뒤 --remote 만 쓴다.
set -euo pipefail

cd "$(dirname "$0")"
./guard.sh

if [ "$#" -ne 0 ]; then
  echo "db-push-test.sh 는 인자를 받지 않습니다." >&2
  exit 2
fi

. ./env.sh
ROOT="$(cd ../.. && pwd)"
SUPABASE_DB_PASSWORD="$(env_value "$ROOT/.env.test" SUPABASE_DB_PASSWORD)"
if [ -z "$SUPABASE_DB_PASSWORD" ]; then
  echo ".env.test 에 SUPABASE_DB_PASSWORD 가 비어 있습니다." >&2
  exit 1
fi
export SUPABASE_DB_PASSWORD

cd "$ROOT"
exec supabase db push --remote --yes
