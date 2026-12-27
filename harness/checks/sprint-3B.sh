#!/usr/bin/env bash
# 스프린트 3B (안드로이드 데이터 층 — 정적·단위·범위) 검사 — 평가자 작성. 계약 harness/contracts/sprint-3B.md
# 「평가자 스크립트 계획 (확정)」: B1~B7, B8~B11 (단위 JSON 집계), B19~B21.
# 2회차: FIX1-SCOPE·FIX1-UNIT·FIX2-UNIT. 3회차: FIX3-SCOPE·FIX3-UNIT(B13, Q74)·Q75-UNIT, B2 키 모양 대조, B5 의 Q74 상수 한 줄.
# 서버에 닿지 않는다. 작업 폴더의 파일을 바꾸지 않는다(빌드 산출물 app/build 제외). 계정 값·키를 출력하지 않는다(일치 수만).
# 테스트 본문의 값이 명세 값인지, policy-literals 후보 판단, D2 는 평가자가 직접 읽어 평가 파일에 적는다.
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
# SPRINT3B_SKIP_BUILD=1 이면 apk·web 빌드를 건너뛰고 B4·B6 은 FAIL 로 찍는다(통과 근거 아님).
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"

# 비교 범위 고정: 계약 제안 때 HEAD(BASE) ~ 생성자의 마지막 3B 커밋(END). 뒤의 평가자 커밋이 섞이지 않게.
# 2회차: END 를 1회차 수정의 마지막 커밋(21020c3)으로 옮겼다(1회차 END 는 c5c09a4).
# 3회차: END 를 2회차 수정(B13, Q74)·Q75 의 마지막 생성자 커밋(3817a7e)으로 옮겼다.
BASE=5d1629d
END=3817a7e
# 범위 안의 평가자 커밋(계약 검토, 1·2회차 검수 스크립트·평가)과 사람 커밋. 이 커밋들만 바꾼 파일은 B1 에서 뺀다.
# 3회차에 더한 것: d075901(검사 갱신)·2b52750·e5f6ac5·dab1015·cf215b4(평가 기록)·b07c90e(안드로이드 검사).
EVAL_COMMITS="b0e2483 718d5cf ee07b6a f6e6c04 128c241 f4aa4a6 d075901 2b52750 e5f6ac5 b07c90e dab1015 cf215b4"
# 사람이 쓴 잠긴 파일 android-login.sh 와 settings.json (2026-11-30 사람 결정 1), 0851488 = 자판 닫기 BACK 제거(2회차 사람 결정 1)
HUMAN_LOGIN_COMMIT="a5f8608 0851488"
HUMAN_SPLIT_COMMIT=0baa0f8   # H1: features.json ITEM-109 sprint 한 줄 · progress.md 순서 표 (계약 B1 비고)

failed=0
pass() { echo "PASS $1 $2"; }
fail() { echo "FAIL $1 $2"; failed=1; }

cd "$ROOT" || exit 1

# --- B1: 바뀐 경로 ---------------------------------------------------------------------------------
allowed() {
  case "$1" in
    app/android/app/src/main/AndroidManifest.xml) return 1 ;;
    app/lib/app/*|app/lib/data/*|app/lib/platform/*|app/lib/features/task_list/*|app/lib/main.dart|\
    app/lib/core/rules/policies/policies.dart|app/android/*|app/integration_test/*|app/tool/*|app/test/*|\
    app/pubspec.yaml|app/pubspec.lock|docs/open-questions.md|harness/progress.md|harness/contracts/sprint-3B.md) return 0 ;;
  esac
  return 1
}
out=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  allowed "$f" && continue
  others=0
  for c in $(git log --format=%h --abbrev=7 "$BASE..$END" -- "$f"); do
    case " $EVAL_COMMITS $HUMAN_LOGIN_COMMIT " in *" ${c:0:7} "*) continue ;; esac
    if [ "${c:0:7}" = "$HUMAN_SPLIT_COMMIT" ] && [ "$f" = harness/features.json ]; then continue; fi
    others=$((others + 1))
  done
  [ "$others" = 0 ] && continue
  out="$out $f"
done < <(git diff --name-only "$BASE..$END")
# features.json 은 0baa0f8 의 ITEM-109 sprint 한 줄만 바뀌어야 한다.
fj="$(git diff -U0 "$BASE..$END" -- harness/features.json | grep -E '^[+-]\{' || true)"
fj_n="$(printf '%s\n' "$fj" | grep -c . || true)"
fj_ok=0
if [ "$fj_n" = 2 ] && printf '%s\n' "$fj" | grep -q '^-.*"ITEM-109".*"sprint":"3B"' && printf '%s\n' "$fj" | grep -q '^+.*"ITEM-109".*"sprint":"3C"'; then fj_ok=1; fi
forbid="$(git diff --name-only "$BASE..$END" -- supabase app/web app/lib/dev app/lib/features/auth app/android/app/src/main/AndroidManifest.xml \
  harness/criteria.md harness/sync-contract.md CLAUDE.md | wc -l | tr -d ' ')"
core_other="$(git diff --name-only "$BASE..$END" -- app/lib/core | grep -v 'app/lib/core/rules/policies/policies.dart' | wc -l | tr -d ' ')"
if [ -z "$out" ] && [ "$fj_ok" = 1 ] && [ "$forbid" = 0 ] && [ "$core_other" = 0 ]; then
  pass B1 "$BASE..$END 의 바뀐 파일이 모두 허용 경로(평가자 ${EVAL_COMMITS}·사람 ${HUMAN_LOGIN_COMMIT} 변경분 제외), features.json 은 ${HUMAN_SPLIT_COMMIT} 의 ITEM-109 sprint 한 줄만, 금지 경로 변경 0, lib/core(policies 밖) 0"
else
  fail B1 "허용 밖:${out:- 없음} / features.json 줄 $fj_n(정상 $fj_ok) / 금지 경로 $forbid / lib/core $core_other"
fi

# --- B2: 패키지·락·비밀값·계정 값·app/build ----------------------------------------------------------
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT
pkg_report="$(python3 -I - "$ROOT" "$BASE" "$END" <<'PY'
import re, subprocess, sys
root, base, end = sys.argv[1:4]
sh = lambda *a: subprocess.run(a, cwd=root, capture_output=True, text=True).stdout
def deps(s, key):
    m = re.search(rf'^{key}:\n((?:[ \t]+.*\n|\n)*)', s, re.M)
    return set(re.findall(r'^  (\w+):', m.group(1), re.M)) if m else set()
# 스프린트 3C 검수에서 갱신: 패키지·락 비교는 3B 범위(BASE..END)로 고정한다. 작업 폴더를 읽으면 뒤 스프린트(3C 의 workmanager)가
# 3B 의 금지 목록에 걸린다. 3B 범위 안에서는 workmanager 가 여전히 금지다(3C 계약 「회귀 확인」, 평가 파일 기록).
old, new = sh('git', 'show', f'{base}:app/pubspec.yaml'), sh('git', 'show', f'{end}:app/pubspec.yaml')
da = deps(new, 'dependencies') - deps(old, 'dependencies')
dd = deps(new, 'dev_dependencies') - deps(old, 'dev_dependencies')
allp = deps(new, 'dependencies') | deps(new, 'dev_dependencies')
forb = allp & {'go_router', 'uuid', 'web', 'freezed', 'json_serializable', 'riverpod_generator', 'intl', 'workmanager'}
def lockv(s):
    out, cur = {}, None
    for l in s.splitlines():
        m = re.match(r'^  ([a-z0-9_]+):$', l)
        if m: cur = m.group(1)
        m = re.match(r'^    version: "(.*)"$', l)
        if m and cur: out[cur] = m.group(1)
    return out
lo, ln = lockv(sh('git', 'show', f'{base}:app/pubspec.lock')), lockv(sh('git', 'show', f'{end}:app/pubspec.lock'))
fam = [k for k in lo if re.match(r'^(drift|sqlite3|sqlparser)', k)]
changed = [k for k in fam if lo.get(k) != ln.get(k)]
removed_or_changed = [k for k in lo if ln.get(k) != lo[k]]
ok = da == {'connectivity_plus'} and dd == {'integration_test'} and not forb and not changed and not removed_or_changed
print(f"{int(ok)}|dependencies +{sorted(da)} dev +{sorted(dd)}, 금지 {sorted(forb)}, drift·sqlite3 계열 {len(fam)}개 중 바뀜 {changed}, 기존 락 항목 바뀜 {removed_or_changed[:5]}")
PY
)"
EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
EMAIL2="$(env_value "$ROOT/.env.test" TEST_EMAIL_2)" PASSWORD2="$(env_value "$ROOT/.env.test" TEST_PASSWORD_2)" \
DBPW="$(env_value "$ROOT/.env.test" SUPABASE_DB_PASSWORD)" \
python3 -I - "$ROOT" "$BASE" >"$TMPD/acct.txt" <<'PY'
import os, re, subprocess, sys, base64, json
root, base = sys.argv[1:3]
# 계정 값 + 3회차: 검사용 DB 비밀번호의 실제 값도 같은 방식(일치 수만)으로 센다 — 키 모양이 아니어도 진짜 값이면 걸린다.
vals = [v for v in (os.environ.get(k, '') for k in ('EMAIL', 'PASSWORD', 'EMAIL2', 'PASSWORD2', 'DBPW')) if len(v) >= 4]
n_dbpw = int(len(os.environ.get('DBPW', '')) >= 4)
for k in ('EMAIL', 'PASSWORD', 'EMAIL2', 'PASSWORD2', 'DBPW'):
    os.environ.pop(k, None)
sh = lambda *a: subprocess.run(a, cwd=root, capture_output=True, text=True, errors='replace').stdout
# (1) HEAD 에 커밋된 파일 내용, (2) BASE..HEAD 커밋 메시지와 패치. 값은 출력하지 않고 일치 수만 센다.
files = [f for f in sh('git', 'ls-files', '-z').split('\0') if f]
hit_files = 0
for f in files:
    blob = subprocess.run(['git', 'show', f'HEAD:{f}'], cwd=root, capture_output=True).stdout.decode('utf-8', 'replace')
    if any(v in blob for v in vals):
        hit_files += 1
log = sh('git', 'log', '-p', '--format=%B', f'{base}..HEAD')
hit_log = sum(1 for l in log.splitlines() if any(v in l for v in vals))
added = '\n'.join(l for l in log.splitlines() if l.startswith('+'))
# 키 모양 검사. 2회차: 이 검사 줄 자신(정규식 원문)이 평가자 커밋의 추가 줄로 걸렸다(ee07b6a). 그래서 비밀 키 접두어
# 뒤에 실제 키 글자(8자 이상)가 이어질 때만 센다 — 정규식 원문에서는 접두어 바로 뒤가 `|` 라 걸리지 않고, 진짜 키는 걸린다.
# 파일·커밋은 빼지 않는다(검사 스크립트에 붙인 진짜 키도 걸려야 한다). 양성 대조 결과는 평가 파일 B2 근거에 적었다.
# 3회차: `service_role[:=]`·`SUPABASE_DB_PASSWORD=` 도 같은 원칙으로, 뒤에 실제 값 모양(키 글자 20자 이상 / 비밀번호 8자 이상,
# 따옴표 허용)이 이어질 때만 센다. 평가 기록의 예시 문구(`service_role: x`, `SUPABASE_DB_PASSWORD=…`, `…=값`)는 값이 없어 걸리지 않는다.
# 파일·커밋은 여전히 빼지 않는다. 진짜 값은 키 모양과 따로, 위 vals 의 실제 값 일치로도 잡는다.
KEY_RE = (r'sb_secret_[A-Za-z0-9_-]{8,}'
          r'|service_role\s*[:=]\s*["\']?[A-Za-z0-9_.\-]{20,}'
          r'|SUPABASE_DB_PASSWORD\s*=\s*["\']?[^\s"\'`…<>]{8,}')
def key_hits(text):
    n = len(re.findall(KEY_RE, text))
    for m in re.findall(r'eyJ[A-Za-z0-9_-]{10,}\.([A-Za-z0-9_-]{10,})\.[A-Za-z0-9_-]{10,}', text):
        try:
            if json.loads(base64.urlsafe_b64decode(m + '=' * (-len(m) % 4))).get('role') == 'service_role': n += 1
        except Exception: pass
    return n
# 대조(매번, 메모리 안 가짜 값만 — 파일에 키 모양을 남기지 않게 실행 때 조립한다). 양성은 모두 1, 음성은 모두 0 이어야 한다.
_p, _s = 'sb_' + 'secret_', 'service' + '_role'
_jwt = lambda payload: 'eyJ' + 'hbGciOiJIUzI1NiJ9.' + base64.urlsafe_b64encode(json.dumps(payload).encode()).decode().rstrip('=') + '.' + 'Q' * 20
pos = [_p + 'Ab3' * 11, '{"k": "' + _p + 'x' * 16 + '"}', _s + ': ' + 'eyJ' + 'k' * 30, _s + '="' + 'Z9' * 12 + '"',
       'SUPABASE_DB_' + 'PASSWORD=' + 'Fk9' * 4, "SUPABASE_DB_" + "PASSWORD = 'Fk9Fk9Fk9'", _jwt({'role': _s})]
neg = [_p, _s + ': x', 'SUPABASE_DB_' + 'PASSWORD=…', 'SUPABASE_DB_' + 'PASSWORD=값', 'SUPABASE_DB_' + 'PASSWORD=<값>',
       _s + '[:=]', _jwt({'role': 'anon'})]
ctl_ok = int(all(key_hits(t) == 1 for t in pos) and all(key_hits(t) == 0 for t in neg))
# 실제 값 일치의 대조: 가짜 값이 든 줄은 1, 없는 줄은 0
_fake = 'Fk' + '9q' * 6
ctl_ok &= int(sum(1 for l in ('a ' + _fake + ' b', 'none') if any(v in l for v in [_fake])) == 1)
keys = key_hits(added)
new_env = [l for l in sh('git', 'diff', '--name-only', '--diff-filter=A', f'{base}..HEAD').splitlines() if re.search(r'(^|/)\.env', l)]
disk_env = [os.path.relpath(os.path.join(d, n), root) for d in (root, os.path.join(root, 'app')) for n in os.listdir(d)
            if n.startswith('.env') and n not in ('.env', '.env.test', '.env.example')]
build = len([l for l in sh('git', 'ls-files', 'app/build', 'app/.dart_tool').splitlines() if l])
print(f"{len(vals)} {hit_files} {hit_log} {keys} {len(new_env)} {len(disk_env)} {build} {ctl_ok} {n_dbpw}")
PY
read -r n_vals hit_files hit_log keys new_env disk_env build_files key_ctl n_dbpw <"$TMPD/acct.txt"
if [ "${pkg_report%%|*}" = 1 ] && [ "$n_vals" -ge 2 ] && [ "$hit_files" = 0 ] && [ "$hit_log" = 0 ] && [ "$keys" = 0 ] && [ "$new_env" = 0 ] && [ "$disk_env" = 0 ] && [ "$build_files" = 0 ] && [ "$key_ctl" = 1 ]; then
  pass B2 "${pkg_report#*|}; 계정 값·검사용 DB 비밀번호(${n_vals}개, DB ${n_dbpw}) 일치: 커밋된 파일 0·커밋 메시지·패치 줄 0, 키 모양 0(대조 양성 7·음성 7 통과), 새 .env 0(커밋 ${new_env}·디스크 ${disk_env}), git 의 app/build·app/.dart_tool 파일 0"
else
  fail B2 "${pkg_report#*|}; 값 ${n_vals}개 — 파일 ${hit_files}·로그 줄 ${hit_log}, 키 ${keys}, 키 대조 ${key_ctl}, 새 env ${new_env}/${disk_env}, app/build 커밋 ${build_files}"
fi

# --- B3: 서버 불변 ----------------------------------------------------------------------------------
sup="$(git diff --name-only "$BASE..$END" -- supabase | wc -l | tr -d ' ')"
# 구현자가 db-* 를 불렀는지: 스크립트가 남기는 기록이 없으므로 진행 기록·커밋 메시지에서 실행 주장을 찾는다(직접 확인 보조).
dbcall="$(git log --format=%B "$BASE..$END" | grep -cE 'db-(push-test|test-remote)\.sh (실행|돌림|반영)' || true)"
[ "$sup" = 0 ] && [ "$dbcall" = 0 ] && pass B3 "supabase/ 변경 0, 커밋 기록에 db-push-test·db-test-remote 실행 0" || fail B3 "supabase 변경 $sup, db 스크립트 실행 기록 $dbcall"

# --- B4 (grep·구조), B5, B7 ------------------------------------------------------------------------
plat="$(cd "$APP" && grep -rnE "connectivity_plus|dart:io|kIsWeb|defaultTargetPlatform" lib/data lib/features lib/app --include='*.dart' \
  | grep -vE '^[^:]+:[0-9]+:\s*//' || true)"
outside="$(cd "$APP" && grep -rlE 'kIsWeb|defaultTargetPlatform|dart:js_interop|dart:io|dart:html|package:connectivity_plus' lib --include='*.dart' | grep -vE '^lib/(platform|dev)/' || true)"
cp_files="$(cd "$APP" && grep -rlE 'package:connectivity_plus' lib | sort | tr '\n' ' ')"
struct=1
for f in connectivity.dart connectivity_stub.dart web/connectivity_web.dart android/connectivity_android.dart recovery_events.dart; do
  [ -f "$APP/lib/platform/connectivity/$f" ] || struct=0
done
grep -q "if (dart.library.js_interop) 'web/connectivity_web.dart'" "$APP/lib/platform/connectivity/connectivity.dart" || struct=0
grep -q "if (dart.library.io) 'android/connectivity_android.dart'" "$APP/lib/platform/connectivity/connectivity.dart" || struct=0
web_imports_outside="$(cd "$APP" && grep -rlE "^import '(dart:js_interop|dart:html)" lib/platform/connectivity | grep -v '/web/' || true)"
pure_imports="$(grep -cE "^import '(package:(flutter|connectivity_plus|supabase|drift)|dart:(io|ui|html|js_interop))" "$APP/lib/platform/connectivity/recovery_events.dart" || true)"

# 3회차: Q74 의 15000(remoteRequestTimeoutMs)도 리터럴로 다시 쓰면 안 된다. `seconds: 15` 모양도 본다.
lit="$(cd "$APP" && grep -rnwE "300|500|3000|5000|15000" lib/data lib/features lib/platform lib/app lib/main.dart --include='*.dart' \
  | grep -v 'app_database.g.dart' | grep -vE '^[^:]+:[0-9]+:\s*///?' | grep -vE '//.*\b(300|500|3000|5000|15000)\b' || true)"
lit15="$(cd "$APP" && grep -rnE "seconds:\s*15\b|milliseconds:\s*15000\b" lib --include='*.dart' | grep -v 'lib/core/rules/policies/' || true)"
lit="$lit$lit15"
clock_hits="$(cd "$APP" && grep -rnE "DateTime\.now\(|Timer\(|Timer\.periodic\(|Future\.delayed\(|sleep\(|\.timeout\(" lib/data/sync | grep -vE '^[^:]+:[0-9]+:\s*///?' || true)"
# 3회차: policies.dart 의 추가는 사람 결정(계약 「검수 2회차 뒤: 대기열 보내기 경로 수정(B13) 예외」, Q74)의 상수 한 줄만 허용한다.
# 주석이 아닌 추가 줄이 정확히 `const int remoteRequestTimeoutMs = 15000;` 하나, 지운 줄 0, 그 앞 주석에 Q74·(새로 정함)이 있어야 한다.
# 그 밖의 상수가 하나라도 더해지거나 값이 다르면 FAIL.
pol_report="$(git diff -U0 "$BASE..$END" -- app/lib/core/rules/policies/policies.dart | python3 -I -c '
import re, sys
add, rem = [], []
for l in sys.stdin.read().splitlines():
    if l.startswith(("+++", "---")): continue
    if l.startswith("+"): add.append(l[1:])
    elif l.startswith("-"): rem.append(l[1:])
code = [l.strip() for l in add if l.strip() and not l.strip().startswith("//")]
doc = " ".join(l for l in add if l.strip().startswith("///"))
q74, new = "Q74" in doc, "새로 정함" in doc
ok = code == ["const int remoteRequestTimeoutMs = 15000;"] and not rem and q74 and new
print(f"{int(ok)}|추가 코드 줄 {code}, 지운 줄 {len(rem)}, 주석 Q74 {q74}·새로 정함 {new}")
')"
pol_diff="$([ "${pol_report%%|*}" = 1 ] && echo 0 || echo "${pol_report#*|}")"
bash "$HERE/policy-literals.sh" >"$ART/sprint-3B-policy-literals.log" 2>&1
pl_n="$(grep -c '^후보 [A-Za-z]' "$ART/sprint-3B-policy-literals.log" || true)"
pl_outside="$(grep '^후보 [A-Za-z]' "$ART/sprint-3B-policy-literals.log" | grep -vc ' app/lib/core/rules/' || true)"
if [ -z "$lit" ] && [ -z "$clock_hits" ] && [ "$pol_diff" = 0 ]; then
  pass B5 "새 정책 상수는 사람 결정(Q74)의 remoteRequestTimeoutMs = 15000 한 줄뿐(${pol_report#*|}), lib/data·features·platform·app·main 에 300·500·3000·5000·15000 리터럴 0, lib/data/sync 시계·타이머·.timeout( 직접 호출 0, policy-literals 후보 ${pl_n}건(lib/core/rules 밖 ${pl_outside}, 판단은 평가 파일)"
else
  fail B5 "리터럴 [$lit] 시계 [$clock_hits] policies 추가 줄 $pol_diff"
fi
man="$(git diff --name-only "$BASE..$END" -- app/android/app/src/main/AndroidManifest.xml | wc -l | tr -d ' ')"
[ "$man" = 0 ] && pass B7 "소스 AndroidManifest.xml 이 BASE 와 같다($BASE..$END 변경 0, sprint-0.sh A10 은 run-all 회귀에서)" || fail B7 "소스 매니페스트 변경 $man"

# --- 테스트·빌드 실행 -----------------------------------------------------------------------------------
cd "$APP" || exit 1
flutter analyze >"$ART/sprint-3B-analyze.log" 2>&1; rc_an=$?
grep -q 'No issues found' "$ART/sprint-3B-analyze.log" && analyze_ok=1 || analyze_ok=0
flutter test --reporter json >"$ART/sprint-3B-vm.json" 2>"$ART/sprint-3B-vm.err"; rc_vm=$?
CHROME_FILES="test/core test/platform/connectivity/recovery_events_test.dart test/data/remote/realtime_system_test.dart test/data/sync/pull_cursor_test.dart test/data/remote/error_mapping_test.dart test/data/sync/conflict_merge_test.dart test/data/sync/conflict_autosave_test.dart test/platform/connectivity/network_events_test.dart test/data/sync/guarded_remote_test.dart"
# shellcheck disable=SC2086
flutter test --platform chrome --reporter json $CHROME_FILES >"$ART/sprint-3B-chrome.json" 2>"$ART/sprint-3B-chrome.err"; rc_ch=$?
TZ=Asia/Seoul flutter test --reporter json test/core >"$ART/sprint-3B-core-seoul.json" 2>"$ART/sprint-3B-core-seoul.err"; rc_cs=$?
TZ=America/New_York flutter test --reporter json test/core >"$ART/sprint-3B-core-ny.json" 2>"$ART/sprint-3B-core-ny.err"; rc_ny=$?
re_vm="$(head -3 test/platform/connectivity/recovery_events_test.dart | grep -c "@TestOn" || true)"
if [ "${SPRINT3B_SKIP_BUILD:-0}" = 1 ]; then
  rc_apk=skip; rc_web=skip
else
  flutter build apk --debug --dart-define-from-file=.env.test >"$ART/sprint-3B-apk.log" 2>&1; rc_apk=$?
  flutter build web --dart-define-from-file=.env.test >"$ART/sprint-3B-web.log" 2>&1; rc_web=$?
fi
cd "$ROOT" || exit 1

summ() { # $1 = json → "visible success skipped fail 허용한PNG건너뜀" (visible 은 허용한 것을 뺀 수)
  python3 -I - "$1" <<'PY'
import json, sys
tests, res, suites = {}, {}, {}
# 건너뛴 시험 가운데 이것 하나만 세지 않는다(사람 결정 2026-12-27, sprint-5A.checks-updated.md 7장). 파일과 이름이 둘 다 같고 하나뿐일 때만.
PNG_SKIP = ('/app/test/screens/sprint5_screen_png_test.dart', '§5.6·§5.10 화면 PNG 는 SCREEN_PNG_DIR 를 준 때만 만든다')
for line in open(sys.argv[1], encoding='utf-8', errors='ignore'):
    if not line.startswith('{'): continue
    try: e = json.loads(line)
    except Exception: continue
    if e.get('type') == 'suite':
        suites[e['suite']['id']] = e['suite'].get('path') or ''
    elif e.get('type') == 'testStart':
        t = e['test']
        if t.get('url') is None and t['name'].startswith('loading '): continue
        tests[t['id']] = (suites.get(t.get('suiteID'), ''), t['name'])
    elif e.get('type') == 'testDone':
        res[e['testID']] = (e['result'], e.get('skipped', False), e.get('hidden', False))
vis = [i for i in tests if i in res and not res[i][2]]
png = [i for i in vis if res[i][0] == 'success' and res[i][1] and tests[i][0].endswith(PNG_SKIP[0]) and tests[i][1] == PNG_SKIP[1]]
# 통과가 0 이면 빼지 않는다(허용한 건너뜀만 있는 보고가 통과하지 않게).
if len(png) == 1 and any(res[i][0] == 'success' and not res[i][1] for i in vis):
    vis.remove(png[0])
else:
    png = []
ok = sum(1 for i in vis if res[i][0] == 'success' and not res[i][1])
sk = sum(1 for i in vis if res[i][1])
print(len(vis), ok, sk, len(vis) - ok - sk, len(png))
PY
}
read -r v_n v_ok v_sk v_f v_png < <(summ "$ART/sprint-3B-vm.json")
read -r c_n c_ok c_sk c_f _ < <(summ "$ART/sprint-3B-chrome.json")
read -r s_n s_ok s_sk s_f _ < <(summ "$ART/sprint-3B-core-seoul.json")
read -r n_n n_ok n_sk n_f _ < <(summ "$ART/sprint-3B-core-ny.json")
b6="analyze rc ${rc_an} 이슈0 ${analyze_ok}, VM rc ${rc_vm} ${v_ok}/${v_n}(건너뜀 ${v_sk}, 허용한 PNG ${v_png}), Chrome rc ${rc_ch} ${c_ok}/${c_n}(복구 변환 @TestOn ${re_vm}), core 서울 ${s_ok}/${s_n}·NY ${n_ok}/${n_n}, apk ${rc_apk}, web ${rc_web}"
if [ "$analyze_ok" = 1 ] && [ "$rc_vm" = 0 ] && [ "$v_f" = 0 ] && [ "$v_sk" = 0 ] && [ "$rc_ch" = 0 ] && [ "$c_f" = 0 ] && [ "$c_sk" = 0 ] && [ "$re_vm" = 0 ] \
  && [ "$rc_cs" = 0 ] && [ "$rc_ny" = 0 ] && [ "$s_ok" = "$n_ok" ] && [ "$n_f" = 0 ] && [ "$rc_apk" = 0 ] && [ "$rc_web" = 0 ]; then
  pass B6 "$b6"
else
  fail B6 "$b6 → harness/checks/artifacts/sprint-3B-{analyze.log,vm.json,chrome.json,core-*.json,apk.log,web.log}"
fi
if [ -z "$plat" ] && [ -z "$outside" ] && [ "$struct" = 1 ] && [ -z "$web_imports_outside" ] && [ "$pure_imports" = 0 ] && [ "$rc_web" = 0 ]; then
  pass B4 "lib/data·features·app 에 connectivity_plus·dart:io·kIsWeb·defaultTargetPlatform 0, lib/platform·lib/dev 밖 플랫폼 낱말 0, connectivity_plus 가져오는 파일 [${cp_files}], 조건부 내보내기 web/·android/ 구조, 웹 전용 가져오기는 web/ 안에만, 복구 변환은 플러그인·Flutter 를 가져오지 않음, flutter build web ${rc_web}"
else
  fail B4 "플랫폼 [$plat] 밖 [$outside] 구조 $struct 웹 가져오기 [$web_imports_outside] 변환 가져오기 $pure_imports web $rc_web"
fi

# --- 단위 기준 집계 (B8~B11, B19, B21) ------------------------------------------------------------
python3 -I - "$ART/sprint-3B-vm.json" "$ART/sprint-3B-chrome.json" "$ROOT" "$BASE" "$END" >"$ART/sprint-3B-units.txt" <<'PY'
import json, re, subprocess, sys
vm, chrome, root, base, end = sys.argv[1:6]
def load(path):
    suites, tests, res = {}, {}, {}
    for line in open(path, encoding='utf-8', errors='ignore'):
        if not line.startswith('{'): continue
        try: e = json.loads(line)
        except Exception: continue
        t = e.get('type')
        if t == 'suite': suites[e['suite']['id']] = e['suite']['path'] or ''
        elif t == 'testStart':
            x = e['test']
            if x.get('url') is None and x['name'].startswith('loading '): continue
            tests[x['id']] = (x['name'], suites.get(x['suiteID'], ''))
        elif t == 'testDone':
            res[e['testID']] = (e['result'] == 'success' and not e.get('skipped', False), e.get('hidden', False))
    return [(n, p.split('/test/', 1)[-1], res[i][0]) for i, (n, p) in tests.items() if i in res and not res[i][1]]
V, C = load(vm), load(chrome)
out = []
def line(ok, cid, msg): out.append(f"{'PASS' if ok else 'FAIL'} {cid} {msg}")
def pick(rows, file, pat=None): return [r for r in rows if r[1].endswith(file) and (pat is None or re.search(pat, r[0]))]
def need(rows, file, pat, least, label, bad):
    got = pick(rows, file, pat)
    if len(got) < least or not all(r[2] for r in got):
        bad.append(f"{label} {file}:{pat or '*'} 통과 {sum(r[2] for r in got)}/{len(got)} (최소 {least})")
    return len(got)

RE = 'platform/connectivity/recovery_events_test.dart'
# B8: 계약의 상태열 7개(두 갈래 각각) + 조회 갈래 4개 + 스트림 오류 — VM·Chrome 둘 다
seqs = [r"\[wifi\] → 복구 0", r"\[none, wifi\] → 복구 1", r"\[wifi, none, mobile\] → 복구 1", r"\[none, none, wifi\] → 복구 1",
        r"\[wifi, mobile\] → 복구 0", r"\[none\] → 복구 0", r"\[wifi, none\] → 복구 0"]
extra = [r"조회 none 뒤 이벤트 \[wifi\] → 복구 1", r"조회 wifi 뒤 이벤트 \[wifi\] → 복구 0", r"조회가 늦게 none → 복구 0",
         r"조회 실패 → 예외 없이 이후 값으로 계속 \(\[none, wifi\] 이면 1\)", r"스트림에 오류가 섞여도 예외로 번지지 않고"]
bad, n = [], 0
for rows, lab in ((V, 'VM'), (C, 'Chrome')):
    for s in seqs:
        n += need(rows, RE, re.escape('§8.1 Q68 ') + s + r" \(첫 값 = 현재 상태 조회\)", 1, lab, bad)
        n += need(rows, RE, re.escape('§8.1 Q68 ') + s + r" \(첫 값 = 구독 직후 첫 이벤트", 1, lab, bad)
    for s in extra: n += need(rows, RE, s, 1, lab, bad)
need(V, 'platform/connectivity/connectivity_android_test.dart', None, 2, 'VM', bad)
line(not bad, 'B8', f"복구 변환 계약 경우 {len(seqs)}×2 + {len(extra)} 가 VM·Chrome 모두 통과(합 {n}), 안드로이드 어댑터 테스트 통과" if not bad else '; '.join(bad))

bad = []
need(V, 'app/sync_session_recovery_test.dart', r'보류 쓰기가 없어도 당겨오기 호출이 1번', 1, 'VM', bad)
need(V, 'app/sync_session_recovery_test.dart', r'보류 쓰기도 보낸다', 1, 'VM', bad)
line(not bad, 'B9', "SyncSession 복구 스트림 → 보류 쓰기 없이 당겨오기 1번 / 보류 쓰기 보냄" if not bad else '; '.join(bad))

bad = []
ED = 'features/task_list/edit_dialog_test.dart'
need(V, ED, r'정확히 1번', 1, 'VM', bad); need(V, ED, r'같은 제목', 1, 'VM', bad)
need(V, ED, r'공백뿐', 1, 'VM', bad); need(V, ED, r'저장 오류 줄', 1, 'VM', bad)
line(not bad, 'B10', f"수정 대화상자 위젯 테스트 {len(pick(V, ED))}개 통과(1번 호출·같은 제목·공백·던짐 → 저장 오류 줄)" if not bad else '; '.join(bad))

bad = []
OC = 'app/offline_cold_start_test.dart'
need(V, OC, r'네트워크 오류로 실패해도 받은편지함', 1, 'VM', bad); need(V, OC, r'로그아웃\(null\).*로그인 화면', 1, 'VM', bad)
line(not bad, 'B11', "끊긴 채 콜드 스타트 위젯 2개 통과(갱신 네트워크 실패 → 받은편지함, 로그아웃(null) → 로그인 화면)" if not bad else '; '.join(bad))

# B19: 명세 추적 표의 줄마다 테스트, 새 테스트 이름에 §, 임시면 질문 번호
bad = []
need(V, 'app/sync_session_recovery_test.dart', None, 2, '00 §8.1 당겨오는 때', bad)
need(V, RE, None, 20, '00 §8.1 네트워크 복구', bad)
need(V, ED, None, 5, '00 §8.1 쓰기', bad); need(V, 'data/local/queue_reopen_test.dart', None, 1, '00 §8.1 쓰기(대기열 순서)', bad)
need(V, OC, None, 2, 'B-flutter §4.3', bad)
need(V, 'data/sync/conflict_engine_test.dart', r'U1', 1, '00 §8.3 U1(스프린트 3)', bad)
need(V, 'data/sync/subscription_ready_test.dart', None, 5, '00 §8.1 구독 신호(2회차 필수 수정 1)', bad)
new_files = [f.split('app/test/', 1)[1] for f in subprocess.run(['git', '-C', root, 'diff', '--name-only', '--diff-filter=A', f'{base}..{end}', '--', 'app/test'],
             capture_output=True, text=True).stdout.split()]
new_rows = [r for r in V if any(r[1].endswith(f) for f in new_files)]
no_sect = [r[0] for r in new_rows if '§' not in r[0]]
temp_files = {'platform/connectivity/recovery_events_test.dart': 'Q68', 'platform/connectivity/connectivity_android_test.dart': 'Q68',
              'app/sync_session_recovery_test.dart': 'Q68', 'app/offline_cold_start_test.dart': 'Q72', 'features/task_list/edit_dialog_test.dart': r'Q61|Q73'}
no_q = [r[0][:60] for r in new_rows for f, q in temp_files.items() if r[1].endswith(f) and not re.search(q, r[0])]
all_no_sect = [r[0][:60] for r in V if '§' not in r[0]]
ok = not bad and not no_sect and not no_q and not all_no_sect
line(ok, 'B19', f"명세 추적 줄마다 테스트 있음, 새 테스트 파일 {len(new_files)}개 {len(new_rows)}개 이름 모두 §, 임시 테스트 이름에 질문 번호, VM 전체 § 없는 이름 0" if ok else
     f"{'; '.join(bad)} § 없음 {no_sect[:3]} 질문 번호 없음 {no_q[:3]} 전체 § 없음 {all_no_sect[:3]}")

# B21: 임시 처리 표의 갈래마다 코드 주석과 테스트
def has(path, pat): return re.search(pat, open(f'{root}/{path}', encoding='utf-8').read()) is not None
code = {
    'Q68 변환': has('app/lib/platform/connectivity/recovery_events.dart', r'Q68 임시 처리'),
    'Q68 표지': has('app/lib/platform/connectivity/android/connectivity_android.dart', r'Q68'),
    'Q72 첫 화면': has('app/lib/app/auth_gate.dart', r'Q72 임시'),
    'Q61·Q73 대화상자': has('app/lib/features/task_list/inbox_screen.dart', r'Q61·Q73'),
    'Q61 기존 주석(회귀 7)': has('app/lib/features/task_list/inbox_screen.dart', r'Q61'),
}
tests = {'Q68': len(pick(V, RE, r'Q68')), 'Q72': len(pick(V, OC, r'Q72')), 'Q73': len(pick(V, ED, r'Q73')), 'Q61': len(pick(V, ED, r'Q61'))}
ok = all(code.values()) and all(v >= 1 for v in tests.values())
line(ok, 'B21', f"임시 갈래 코드 주석 {sum(code.values())}/{len(code)}, 테스트 {tests}" if ok else f"주석 {code} 테스트 {tests}")
print('\n'.join(out))
PY
cat "$ART/sprint-3B-units.txt"
grep -q '^FAIL' "$ART/sprint-3B-units.txt" && failed=1

# --- 2회차: 검수 1회차 필수 수정 1·2 (FIX1·FIX2) ---------------------------------------------------------
# FIX1-SCOPE: 사람 결정(계약 「사람 결정 2026-11-30 (검수 1회차 뒤)」)의 예외는 lib/data/remote·lib/data/sync 의 구독 경로뿐이다.
FIX1_CODE=548d385; FIX1_TEST=c25f72f
python3 -I - "$ROOT" "$FIX1_CODE" "$FIX1_TEST" "$ART/sprint-3B-vm.json" "$ART/sprint-3B-chrome.json" >"$ART/sprint-3B-fix.txt" <<'PY2'
import json, re, subprocess, sys
root, code_c, test_c, vm, chrome = sys.argv[1:6]
sh = lambda *a: subprocess.run(a, cwd=root, capture_output=True, text=True).stdout
out = []
def line(ok, cid, msg): out.append(f"{'PASS' if ok else 'FAIL'} {cid} {msg}")
files_code = sh('git', 'show', '--name-only', '--format=', code_c).split()
files_test = sh('git', 'show', '--name-only', '--format=', test_c).split()
ok_paths = all(f.startswith(('app/lib/data/remote/', 'app/lib/data/sync/', 'app/test/')) for f in files_code) and all(f.startswith('app/test/') for f in files_test)
lib_sync = [f for f in files_code if f.startswith('app/lib/data/sync/')]
# sync_engine.dart 의 바뀐 덩어리가 구독 경로(_subscribe·_onConnected 옆 _onReady)만인가: 바뀐 줄(+/-)을 모아 본다
diff = sh('git', 'show', '-U0', '--format=', code_c, '--', 'app/lib/data/sync/sync_engine.dart')
chg = [l[1:] for l in diff.splitlines() if l[:1] in '+-' and not l.startswith(('+++', '---'))]
allowed = re.compile(r'subscribeSignals\(onSignal: _onSignal, onConnected: _onConnected|_onReady|_disposed|return;|unawaited\(pull\(\)\);|^\s*}\s*$|^\s*$|^\s*///')
stray = [l.strip()[:70] for l in chg if not allowed.search(l)]
other_sync = [f for f in lib_sync if f != 'app/lib/data/sync/sync_engine.dart']
# 그 밖의 lib 변경 파일(remote): 대기열·충돌·로컬 DB 가 아닌가
local_or_queue = [f for f in files_code if re.search(r'lib/data/(local|sync/(write_queue|conflict|send_lock))', f)]
ok = ok_paths and not stray and not other_sync and not local_or_queue
line(ok, 'FIX1-SCOPE', f"{code_c} 파일 {files_code} — lib/data/remote·sync 와 test 만, sync_engine.dart 바뀐 줄 {len(chg)}개가 모두 구독 경로(_subscribe 의 onReady 인자·_onReady), 대기열·충돌·로컬 DB 0; {test_c} 는 test 만" if ok
     else f"경로 {ok_paths} 구독 밖 줄 {stray[:4]} 다른 sync 파일 {other_sync} 대기열·로컬 {local_or_queue}")

def load(path):
    suites, tests, res = {}, {}, {}
    for l in open(path, encoding='utf-8', errors='ignore'):
        if not l.startswith('{'): continue
        try: e = json.loads(l)
        except Exception: continue
        t = e.get('type')
        if t == 'suite': suites[e['suite']['id']] = e['suite']['path'] or ''
        elif t == 'testStart':
            x = e['test']
            if x.get('url') is None and x['name'].startswith('loading '): continue
            tests[x['id']] = (x['name'], suites.get(x['suiteID'], ''))
        elif t == 'testDone':
            res[e['testID']] = (e['result'] == 'success' and not e.get('skipped', False), e.get('hidden', False))
    return [(n, p.split('/test/', 1)[-1], res[i][0]) for i, (n, p) in tests.items() if i in res and not res[i][1]]
V, C = load(vm), load(chrome)
def rows(R, f, pat=None): return [r for r in R if r[1].endswith(f) and (pat is None or re.search(pat, r[0]))]
bad = []
for R, lab, f, least in ((V, 'VM', 'data/remote/realtime_system_test.dart', 5), (C, 'Chrome', 'data/remote/realtime_system_test.dart', 5),
                         (V, 'VM', 'data/remote/supabase_signals_test.dart', 3), (V, 'VM', 'data/sync/subscription_ready_test.dart', 5)):
    g = rows(R, f)
    if len(g) < least or not all(r[2] for r in g) or any('§' not in r[0] for r in g):
        bad.append(f"{lab} {f} 통과 {sum(r[2] for r in g)}/{len(g)}(최소 {least}), § 없음 {sum('§' not in r[0] for r in g)}")
for pat, lab in ((r'처음 구독', '처음 구독'), (r'다시 보임\(재구독\)', '재구독'), (r'구독 확인이 없으면', '대조'), (r'닫은 뒤', '닫은 뒤')):
    if len([r for r in rows(V, 'data/sync/subscription_ready_test.dart', pat) if r[2]]) < 1: bad.append(f"엔진 {lab} 테스트 없음")
for pat, lab in ((r'가입 응답 때는 onConnected 만', 'SDK 가입·확인'), (r'status error', 'SDK error'), (r'새로 구독한 채널', 'SDK 새 채널')):
    if len([r for r in rows(V, 'data/remote/supabase_signals_test.dart', pat) if r[2]]) < 1: bad.append(f"{lab} 테스트 없음")
line(not bad, 'FIX1-UNIT', "구독 확인 단위 테스트: realtime_system VM·Chrome 각 5+, supabase_signals 3+, subscription_ready 5+ 모두 통과·이름에 §, 처음 구독·재구독·대조·닫은 뒤 / SDK 가입·error·새 채널 각각 있음" if not bad else '; '.join(bad))

bad = []
ED = 'features/task_list/edit_dialog_test.dart'
for plat in ('android', 'iOS', 'macOS'):
    g = rows(V, ED, r'SAVE-A11Y.*variant: TargetPlatform\.' + plat + r'\)')
    if len(g) != 1 or not g[0][2]: bad.append(f"{plat} {len(g)}개 통과 {sum(r[2] for r in g)}")
src = open(f'{root}/app/lib/features/task_list/inbox_screen.dart', encoding='utf-8').read()
m = re.search(r"Semantics\(\s*label: '저장',(.*?)\)", src, re.S)
cont = bool(m and re.search(r'container: true', m.group(1)))
if not cont: bad.append('저장 Semantics 에 container: true 없음')
line(not bad, 'FIX2-UNIT', "저장 노드 위젯 테스트 android·iOS·macOS 변형 각 1개 통과, inbox_screen.dart 의 저장 Semantics 에 container: true" if not bad else '; '.join(bad))
print('\n'.join(out))
PY2
cat "$ART/sprint-3B-fix.txt"
grep -q '^FAIL' "$ART/sprint-3B-fix.txt" && failed=1

# --- 3회차: 검수 2회차 이어서 (2) 필수 수정 1(B13, Q74)과 Q75 (FIX3·Q75) ----------------------------------------
# FIX3-SCOPE: 계약 「검수 2회차 뒤: 대기열 보내기 경로 수정(B13) 예외」 줄이 있고, 21020c3..END 의 lib 변경이 그 예외(lib/data/remote·
#   lib/data/sync·policies.dart 한 줄·lib/app·lib/main.dart)와 Q75(lib/platform/connectivity) 안에 있으며, 로컬 DB·충돌 파일은 바뀌지 않았다.
# FIX3-UNIT: (a) 끝나지 않는 요청 → 복구 때 다시 보냄·순서 유지 (b) 시간 제한 → 재시도 (c) 닿았지만 응답 없음 → 충돌이어도 성공·안내 없음.
# Q75-UNIT: classifyNetworkChange·networkEvents 의 사람 결정 갈래, 표지는 recovered 일 때만(원문).
python3 -I - "$ROOT" "$END" "$ART/sprint-3B-vm.json" "$ART/sprint-3B-chrome.json" >"$ART/sprint-3B-fix3.txt" <<'PY3'
import json, re, subprocess, sys
root, end, vm, chrome = sys.argv[1:5]
sh = lambda *a: subprocess.run(a, cwd=root, capture_output=True, text=True).stdout
out = []
def line(ok, cid, msg): out.append(f"{'PASS' if ok else 'FAIL'} {cid} {msg}")
contract = open(f'{root}/harness/contracts/sprint-3B.md', encoding='utf-8').read()
exc = re.search(r'검수 2회차 뒤: 대기열 보내기 경로 수정\(B13\) 예외.*?remoteRequestTimeoutMs|검수 2회차 뒤: 대기열 보내기 경로 수정\(B13\) 예외.*?15초.*?Q74', contract, re.S) is not None
exc_commit = '1f2da38' in sh('git', 'log', '--format=%h', '--abbrev=7', '--', 'harness/contracts/sprint-3B.md')
files = [f for f in sh('git', 'diff', '--name-only', f'21020c3..{end}', '--', 'app/lib').split() if f]
allowed = re.compile(r'^app/lib/(data/remote/|data/sync/|app/|main\.dart$|core/rules/policies/policies\.dart$|platform/connectivity/)')
outside = [f for f in files if not allowed.match(f)]
forbidden = [f for f in files if re.search(r'lib/data/(local/|sync/(write_queue|conflict|send_lock))', f)]
line(exc and exc_commit and not outside and not forbidden, 'FIX3-SCOPE',
     f"계약 예외 줄 있음(1f2da38), 21020c3..{end} 의 lib 변경 {len(files)}개 파일이 예외·Q75 경로 안, 로컬 DB·대기열 저장·충돌 파일 변경 0" if exc and exc_commit and not outside and not forbidden
     else f"예외 줄 {exc}/{exc_commit} 밖 {outside} 금지 {forbidden}")

def load(path):
    suites, tests, res = {}, {}, {}
    for l in open(path, encoding='utf-8', errors='ignore'):
        if not l.startswith('{'): continue
        try: e = json.loads(l)
        except Exception: continue
        t = e.get('type')
        if t == 'suite': suites[e['suite']['id']] = e['suite']['path'] or ''
        elif t == 'testStart':
            x = e['test']
            if x.get('url') is None and x['name'].startswith('loading '): continue
            tests[x['id']] = (x['name'], suites.get(x['suiteID'], ''))
        elif t == 'testDone':
            res[e['testID']] = (e['result'] == 'success' and not e.get('skipped', False), e.get('hidden', False))
    return [(n, p.split('/test/', 1)[-1], res[i][0]) for i, (n, p) in tests.items() if i in res and not res[i][1]]
V, C = load(vm), load(chrome)
def rows(R, f, pat=None): return [r for r in R if r[1].endswith(f) and (pat is None or re.search(pat, r[0]))]
def need(R, lab, f, least, pats, bad):
    g = rows(R, f)
    if len(g) < least or not all(r[2] for r in g) or any('§' not in r[0] for r in g):
        bad.append(f"{lab} {f} 통과 {sum(r[2] for r in g)}/{len(g)}(최소 {least}), § 없음 {sum('§' not in r[0] for r in g)}")
    for pat, name in pats:
        if not [r for r in rows(R, f, pat) if r[2]]: bad.append(f"{lab} {name} 없음")
bad = []
SR = 'data/sync/stuck_request_test.dart'
need(V, 'VM', SR, 10, [
    (r'복구 신호가 오면 걸린 요청을 끊고 연결 묶음을 새로 만든 뒤 대기열을 순서대로 다시 보낸다', '(a) 복구 때 다시 보냄'),
    (r'넣은 순서\(X 값1 → Y 넣기 → X 값2\)', '(a) 순서 유지'),
    (r'\(대조\) 첫 요청이 걸려 끝나지 않으면 복구 신호 없이는', '(a) 대조'),
    (r'remoteRequestTimeoutMs 에 끊겨 일시 오류가 되고 syncRetryIntervalMs 뒤', '(b) 시간 제한 → 재시도'),
    (r'VERSION_CONFLICT 여도 서버 값 = 보낸 값이면 성공, 안내 없음', '(c) 복구 갈래'),
    (r'시간 제한으로 끊은 수정이 서버에 닿아 있었다', '(c) 시간 제한 갈래'),
    (r'\(대조\) 끊은 수정이 닿지 않았고', '(c) 대조'),
    (r'넣기가 서버에 닿았지만 응답이 없다', '넣기 같은 ID'),
], bad)
need(V, 'VM', 'data/sync/guarded_remote_test.dart', 6, [(r'1ms 전에는 기다린다', '시간 제한 경계')], bad)
need(C, 'Chrome', 'data/sync/guarded_remote_test.dart', 6, [], bad)
need(V, 'VM', 'data/remote/remote_reset_test.dart', 5, [(r'새 연결 묶음으로만 나간다', '새 연결 묶음')], bad)
line(not bad, 'FIX3-UNIT', "stuck_request 10+·guarded_remote VM·Chrome 6+·remote_reset 5+ 모두 통과·이름에 §, (a) 복구 재전송·순서·대조 (b) 시간 제한 1ms 전·재시도 (c) 닿았지만 응답 없음 → 충돌이어도 성공·안내 없음(복구·시간 제한 갈래, 대조)" if not bad else '; '.join(bad))

bad = []
NE = 'platform/connectivity/network_events_test.dart'
pats = [(r'첫 값\(이전 없음\)은 이벤트가 아니다', '첫 값'), (r'같은 연결 종류 목록이 또 오면 무시', '같은 집합 무시'),
        (r'mobile → wifi 는 네트워크 바뀜\(changed\)', 'mobile → wifi'), (r'연결 없음 → 연결됨은 여전히 복구', '없음 → 연결됨 복구'),
        (r'연결됨 → 연결 없음은 .*이벤트가 아니다', '연결됨 → 없음'), (r'순서가 달라도 같은 집합이라 무시', '여러 종류 순서'),
        (r'none → \[mobile\] → \[wifi\] 는 복구 1번 뒤 changed 1번', 'none → mobile → wifi'),
        (r'연결된 채 켠 앱.*이벤트 0', '첫 값(스트림)')]
need(V, 'VM', NE, 12, pats, bad)
need(C, 'Chrome', NE, 12, pats, bad)
need(V, 'VM', 'platform/connectivity/connectivity_android_test.dart', 3, [(r'다른 순서·중복으로 줄 세워도 같은 집합', '어댑터 집합')], bad)
src = open(f'{root}/app/lib/platform/connectivity/android/connectivity_android.dart', encoding='utf-8').read()
marker_only_recovered = re.search(r'if \(event == NetworkEvent\.recovered\)\s*\{\s*debugPrint\(recoveryMarker\);\s*\}', src) is not None and src.count('debugPrint(recoveryMarker)') == 1
if not marker_only_recovered: bad.append('표지가 recovered 일 때만이 아님')
line(not bad, 'Q75-UNIT', "network_events VM·Chrome 각 12+ 통과·이름에 §, 첫 값·같은 집합·mobile → wifi·없음 → 연결됨·연결됨 → 없음·여러 종류 순서·none → mobile → wifi(복구 1 + 바뀜 1), 어댑터 집합 테스트, 표지는 recovered 일 때만(원문)" if not bad else '; '.join(bad))
print('\n'.join(out))
PY3
cat "$ART/sprint-3B-fix3.txt"
grep -q '^FAIL' "$ART/sprint-3B-fix3.txt" && failed=1

# --- B20: 기록 -------------------------------------------------------------------------------------
cd "$ROOT" || exit 1
check_subjects() {
  local h subj
  while IFS='|' read -r h subj; do
    [ -n "$h" ] || continue
    case " $EVAL_COMMITS $HUMAN_LOGIN_COMMIT " in
      *" $h "*) continue ;;
    esac
    if ! printf '%s' "$subj" | grep -qE '^(feat|fix|docs|test|refactor|style|chore|build|ci|perf)\((3B|spec|harness)\): '; then
      echo "$h"; continue
    fi
    # 바뀌기 쉬운 숫자(항목 수·테스트 수 등, CLAUDE.md §5): 숫자 + 개·건·줄·가지. 「1회차」·「2회차」 같은 검토 회차와
    # 게이트·단계 이름(G5, 단계 4)은 바뀌지 않는 이름표라 세지 않는다.
    # 「G6 줄 모양」처럼 글자에 붙은 숫자(게이트 이름)는 수량이 아니다.
    if printf '%s' "$subj" | grep -qE '(^|[^A-Za-z0-9])[0-9]+ ?(개|건|줄|가지)'; then echo "$h"; fi
  done < <(git log --format='%h|%s' --abbrev=7 "$BASE..$END")
}
bad_subj="$(check_subjects | tr '\n' ' ')"
prog="$ROOT/harness/progress.md"
miss=""
for k in 'G1' 'G4' 'G5' 'G3b' 'G6' 'todo_<사용자 ID>.sqlite' '저널 모드' 'run_integration_test.sh' '임시 처리' '3C·이후가 알아야 할 것'; do
  grep -qF "$k" "$prog" || miss="$miss [$k]"
done
q_miss=""
for q in Q68 Q72 Q73; do grep -qE "^\| $q \|" "$ROOT/docs/open-questions.md" || q_miss="$q_miss $q"; done
if [ -z "$bad_subj" ] && [ -z "$miss" ] && [ -z "$q_miss" ]; then
  pass B20 "구현 커밋 제목 모두 Conventional Commits(타입(3B|spec|harness)), 바뀌기 쉬운 숫자 0, progress.md 에 게이트 G1·G4·G5·G3b·G6·DB 경로·저널 모드·통합 테스트 명령·임시 처리·3C 항목, Q68·Q72·Q73 있음"
else
  fail B20 "형식 밖 커밋 [$bad_subj] progress 빠짐$miss 질문 빠짐$q_miss"
fi

exit $failed
