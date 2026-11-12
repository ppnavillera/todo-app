#!/usr/bin/env bash
# 스프린트 1 파일·구조 검사 (평가자 작성). 계약 harness/contracts/sprint-1.md 의 A2, A28(grep 부분), A46(파일 형태), A47.
# 서버에 닿지 않는다. 비밀값을 출력하지 않는다 (판정과 개수만).
# SQL 테스트 실행(A46 의 PASS 부분)과 마이그레이션 반영(A1)은 평가자가 따로 부른다 (run-all.sh 규칙 R8).
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"

# 계약 승인 때 HEAD (A47 의 app/ 비교 기준). 1T 부터 app/ 이 바뀌므로 비교 끝을 1T 제안 때 HEAD 로 고정한다
# (계약 1T 「회귀 확인」 2. 50b37db..8bdef9f 사이에 app/ 변경 없음).
BASE=7623361
TIP=8bdef9f

failed=0
pass() { echo "PASS $1 $2"; }
fail() { echo "FAIL $1 $2"; failed=1; }

cd "$ROOT" || exit 1
MIG="$ROOT/supabase/migrations"

# --- A2: 마이그레이션 순서, seed.sql 없음, plan_limits 기본 행 -------------------------
if python3 -I - "$MIG" >"$ART/sprint-1-a2.txt" 2>&1 <<'PY'
import os, re, sys
mig = sys.argv[1]
files = sorted(f for f in os.listdir(mig) if f.endswith('.sql'))
def kind(text):
    t = text.lower()
    if re.search(r'^\s*create table ', t, re.M): return 'table'
    if 'enable row level security' in t or 'create policy' in t: return 'rls'
    if re.search(r'create or replace function public\.(set_task_status|trash_tasks|save_focus_record)', t): return 'rpc'
    if re.search(r'create (or replace )?function app_internal\.t[0-9]+_', t) or 'create trigger' in t: return 'trigger'
    return 'other'
kinds = [(f, kind(open(os.path.join(mig, f), encoding='utf-8').read())) for f in files]
for f, k in kinds: print(f, k)
order = {'table': 0, 'trigger': 1, 'rls': 2, 'rpc': 3}
# 첫 등장 순서가 테이블 → 트리거 → RLS → RPC 인지 본다. 이미 반영한 파일을 고치지 않으려고 뒤에 더한 보완 파일(trigger·rpc)은
# 그 종류의 첫 파일보다 뒤에 있으면 된다 (계약 「반영한 파일은 고치지 않는다」).
first = {}
for i, (f, k) in enumerate(kinds):
    first.setdefault(k, i)
need = ['table', 'trigger', 'rls', 'rpc']
ok = all(k in first for k in need) and [first[k] for k in need] == sorted(first[k] for k in need)
print('first-order', {k: first.get(k) for k in need}, ok)
sys.exit(0 if ok else 1)
PY
then a2_order=1; else a2_order=0; fi
seed_absent=1; [ -e "$ROOT/supabase/seed.sql" ] && seed_absent=0
pl_insert=0
grep -qE 'insert into public\.plan_limits' "$MIG"/*.sql && grep -qE 'on conflict \(plan\) do update' "$MIG"/*.sql && pl_insert=1
if [ "$a2_order" = 1 ] && [ "$seed_absent" = 1 ] && [ "$pl_insert" = 1 ]; then
  pass A2 "마이그레이션 첫 등장 순서 테이블→트리거→RLS→RPC, seed.sql 없음, plan_limits insert … on conflict (보완 파일 04·13 은 artifacts/sprint-1-a2.txt)"
else
  fail A2 "순서 $a2_order, seed 없음 $seed_absent, plan_limits insert $pl_insert → artifacts/sprint-1-a2.txt"
fi

# --- A28(grep): 한도 숫자 99/999/199/299 가 plan_limits insert 의 값 줄 밖에 없다 -------------
# 한 자리 값(9·19·20·5·2·1)은 version 1 같은 다른 뜻과 섞여 grep 으로 가릴 수 없어 평가자가 J2 에서 읽는다.
if python3 -I - "$MIG" >"$ART/sprint-1-a28.txt" 2>&1 <<'PY'
import os, re, sys
mig = sys.argv[1]
hits = []
for f in sorted(os.listdir(mig)):
    if not f.endswith('.sql'): continue
    in_values = False
    for n, line in enumerate(open(os.path.join(mig, f), encoding='utf-8'), 1):
        code = line.split('--', 1)[0]
        if re.search(r"^\s*\('(free|pro)',", code):
            continue  # plan_limits insert 의 값 줄
        for m in re.finditer(r'(?<![0-9A-Za-z_.])(99|999|199|299)(?![0-9A-Za-z_.])', code):
            hits.append(f'{f}:{n}')
print('hits', hits)
sys.exit(1 if hits else 0)
PY
then pass A28 "한도 숫자 99·999·199·299 가 plan_limits insert 값 줄 밖 코드에 없음"
else fail A28 "한도 숫자 리터럴 후보 → artifacts/sprint-1-a28.txt"; fi

# --- A46(파일 형태): 테스트 파일이 begin…finish…rollback 이고 commit 이 없다, [D1]~[D4] 이름 ---------
t_ok=1; d_missing=""
for f in "$ROOT"/supabase/tests/*.sql; do
  grep -qE '^[[:space:]]*begin;' "$f" || t_ok=0
  grep -qE 'finish\(\)' "$f" || t_ok=0
  grep -qE '^[[:space:]]*rollback;' "$f" || t_ok=0
  grep -qiE '^[[:space:]]*commit' "$f" && t_ok=0
done
for d in D1 D2 D3 D4; do grep -qF "'[$d]" "$ROOT"/supabase/tests/*.sql || d_missing="$d_missing $d"; done
n_files="$(ls "$ROOT"/supabase/tests/*.sql 2>/dev/null | wc -l | tr -d ' ')"
if [ "$t_ok" = 1 ] && [ -z "$d_missing" ] && [ "$n_files" -ge 11 ]; then
  pass A46-form "테스트 파일 ${n_files}개 모두 begin…finish()…rollback, commit 없음, [D1]~[D4] 이름 있음"
else
  fail A46-form "형태 $t_ok, 빠진 D:${d_missing:- 없음}, 파일 $n_files"
fi

# --- A47: 비밀값, .env 추적, app/ 무변경 ------------------------------------------------
tracked="$(git ls-files -- supabase harness app)"
jwt_hits=0; secret_hits=0; value_hits=0
while IFS= read -r f; do
  [ -f "$f" ] || continue
  grep -qE 'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.' "$f" && jwt_hits=$((jwt_hits + 1))
  grep -qE 'sb_secret_[A-Za-z0-9_-]{8,}' "$f" && secret_hits=$((secret_hits + 1))
done <<<"$tracked"
# .env 류의 비밀 값(이름에 KEY·PASSWORD·SECRET·TOKEN)이 추적 파일에 그대로 있는지. 값은 표준 입력으로만 grep 에 넘긴다.
for envf in "$ROOT/.env" "$ROOT/.env.test" "$ROOT/app/.env" "$ROOT/app/.env.test"; do
  [ -f "$envf" ] || continue
  while IFS= read -r key; do
    v="$(env_value "$envf" "$key")"
    [ "${#v}" -ge 8 ] || continue
    if printf '%s\n' "$tracked" | tr '\n' '\0' | xargs -0 grep -lF -f <(printf '%s\n' "$v") -- 2>/dev/null | grep -q .; then
      value_hits=$((value_hits + 1))
    fi
  done < <(sed -nE 's/^[[:space:]]*(export[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*(KEY|PASSWORD|SECRET|TOKEN)[A-Za-z0-9_]*)[[:space:]]*=.*/\2/p' "$envf")
done
unset v
# service_role 은 DB 역할 이름(grant/revoke … service_role)으로만 허용
sr_bad="$(grep -rnE 'service_role' "$ROOT/supabase" 2>/dev/null | grep -vE '(grant|revoke)[^;]*service_role' | wc -l | tr -d ' ')"
env_tracked="$(git ls-files -- .env .env.test app/.env app/.env.test | wc -l | tr -d ' ')"
ex_tracked="$(git ls-files -- .env.example app/.env.example | wc -l | tr -d ' ')"
app_diff="$(git diff --name-only "$BASE".."$TIP" -- app/ | wc -l | tr -d ' ')"
app_dirty="$(git status --porcelain -- app/ | wc -l | tr -d ' ')"
if [ "$jwt_hits" = 0 ] && [ "$secret_hits" = 0 ] && [ "$value_hits" = 0 ] && [ "$sr_bad" = 0 ] \
   && [ "$env_tracked" = 0 ] && [ "$ex_tracked" = 2 ] && [ "$app_diff" = 0 ] && [ "$app_dirty" = 0 ]; then
  pass A47 "추적 파일에 JWT·비밀 키·.env 값 없음, service_role 은 역할 이름뿐, .env·.env.test 추적 안 됨, app/ 변경 없음(${BASE}..${TIP})"
else
  fail A47 "jwt $jwt_hits, sb_secret $secret_hits, env 값 $value_hits, service_role 그 밖 $sr_bad, env 추적 $env_tracked, example 추적 $ex_tracked, app diff $app_diff, app 작업 트리 $app_dirty"
fi

exit $failed
