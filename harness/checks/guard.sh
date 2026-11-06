#!/usr/bin/env bash
# 안전장치: 검사와 서버 반영이 검사용 Supabase 프로젝트에서만 돌게 한다 (CLAUDE.md §10.4).
# 아래를 검사용 ref(.env.test 의 SUPABASE_TEST_PROJECT_REF)와 비교하고, 하나라도 다르면 중단한다.
#   1) 접속 URL 의 ref          — app/.env.test 의 SUPABASE_URL
#   2) link 된 프로젝트의 ref   — supabase/.temp/project-ref
# 값은 출력하지 않는다. 우회용 옵션을 두지 않는다.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=env.sh
. "$ROOT/harness/checks/env.sh"

fail() {
  echo "GUARD 중단: $1" >&2
  exit 1
}

# 플래그의 뜻이 CLI 주 버전마다 달라서(--linked → --remote) 다른 버전이면 알린다. 중단하지는 않는다.
cli_version="$(supabase --version 2>/dev/null | head -1)"
if [ "${cli_version%%.*}" != "3" ]; then
  echo "GUARD 경고: supabase CLI 주 버전이 3 이 아닙니다 (${cli_version:-없음}). CLAUDE.md §7.1 을 확인하세요." >&2
fi

[ -f "$ROOT/.env.test" ] || fail ".env.test 가 없습니다. .env.example 을 보고 만드세요."
[ -f "$ROOT/app/.env.test" ] || fail "app/.env.test 가 없습니다. app/.env.example 을 보고 만드세요."

test_ref="$(env_value "$ROOT/.env.test" SUPABASE_TEST_PROJECT_REF)"
[ -n "$test_ref" ] || fail ".env.test 에 SUPABASE_TEST_PROJECT_REF 가 비어 있습니다."

url="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)"
[ -n "$url" ] || fail "app/.env.test 에 SUPABASE_URL 이 비어 있습니다."
url_ref="$(supabase_url_ref "$url")"
[ -n "$url_ref" ] || fail "app/.env.test 의 SUPABASE_URL 이 https://<ref>.supabase.co 형식이 아닙니다."
[ "$url_ref" = "$test_ref" ] || fail "app/.env.test 의 접속 URL 이 검사용 프로젝트가 아닙니다."

linked_file="$ROOT/supabase/.temp/project-ref"
[ -f "$linked_file" ] || fail "supabase link 가 되어 있지 않습니다 (supabase/.temp/project-ref 없음)."
linked_ref="$(tr -d '[:space:]' <"$linked_file")"
[ "$linked_ref" = "$test_ref" ] || fail "이 폴더가 검사용이 아닌 프로젝트에 link 되어 있습니다. 사람이 link 를 되돌리세요."

# 검사용 값을 시연용에서 복사해 온 실수를 잡는다: 그러면 위 비교가 모두 맞아 버린다.
if [ -f "$ROOT/app/.env" ]; then
  dev_url="$(env_value "$ROOT/app/.env" SUPABASE_URL)"
  if [ -n "$dev_url" ] && [ "$(supabase_url_ref "$dev_url")" = "$test_ref" ]; then
    fail "app/.env 와 검사용 프로젝트가 같습니다. 시연용 값을 .env.test 에 복사하지 않았는지 확인하세요."
  fi
fi

echo "GUARD 통과: 접속 URL 과 link 모두 검사용 프로젝트"
