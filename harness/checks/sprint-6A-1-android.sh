#!/usr/bin/env bash
# 스프린트 6A-1 안드로이드 검사 (평가자 작성). 계약 harness/contracts/sprint-6A.md, device-web-checklist-6a.md 1·2장.
# 에뮬레이터가 필요하므로 SPRINT6A1_ANDROID=1 일 때만 돈다 (그 밖에는 SKIP, 통과 근거가 아니다).
# 쓰임: SPRINT6A1_ANDROID=1 bash sprint-6A-1-android.sh <경우> [<경우> …]
# 계정 값은 env.sh 로 읽어 환경 변수로만 넘기고, 파이썬은 읽자마자 지운다. 로그인은 android-login.sh 만 쓴다.
set -uo pipefail
if [ "${SPRINT6A1_ANDROID:-0}" != 1 ]; then
  echo "SKIP 6A-1 안드로이드 기준 — SPRINT6A1_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"; exit 0
fi
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env.sh
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" \
SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
exec python3 -I "$HERE/sprint-6A-1-android.py" "$ROOT" "$@"
