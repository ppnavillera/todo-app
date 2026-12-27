#!/usr/bin/env bash
# 스프린트 3 (데이터 층 — 웹·단위) 검사 — 평가자 작성. 계약 harness/contracts/sprint-3.md 「평가자 스크립트 계획 (확정)」:
# A1·A3~A7 (정적·범위), A2 (analyze·VM·Chrome·TZ·apk·web 빌드), A8·A9 (§ 없는 이름·시간대 꼬리표),
# A10 위젯 부분·A11~A30·A32·A33·A35 (단위 테스트 JSON 집계), A12 로컬 열 ↔ 마이그레이션, A17 00 §7 줄,
# A19 RPC 인자·키 경로 ↔ 마이그레이션, A35 구독 테이블 ↔ publication, A38~A40 (기록·주석).
# 서버에 닿지 않는다. 작업 폴더의 파일을 바꾸지 않는다(빌드 산출물 app/build 제외).
# 테스트 본문의 값이 명세 값인지와 A7 후보 판단은 평가자가 직접 읽어 평가 파일에 적는다.
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
# SPRINT3_SKIP_BUILD=1 이면 apk·web 빌드(A2 뒷부분)를 건너뛰고 그 줄은 FAIL 로 찍는다(통과 근거 아님).
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"

# 비교 범위 고정: 계약 제안 때 HEAD ~ 생성자의 마지막 스프린트 3 커밋 (뒤의 평가자 커밋이 섞이지 않게).
BASE=3fb5fed
END=b338996
HUMAN_COMMIT=cd224c0   # 사람 결정(3B 분리·connectivity_plus 허락)을 반영한 커밋. 그 변경분만 제외한다(해석 5).
NAME_COMMIT=0ac895b    # 단계 1 이름 바꾸기 커밋
TZ_COMMIT=33ae68c      # 단계 1 꼬리표 감싸기 커밋
# 검수 1회차 뒤 생성자의 수정 커밋(필수 수정 A1)과 그 끝. A1 은 계약 문장대로 BASE..FIX_END 의 최종 diff(--name-only)로 본다.
FIX_COMMITS="cabe937 6723855 cb4f2a1"
FIX_END=cb4f2a1
# 범위 안의 평가자 커밋(검증 스크립트·평가 파일). 이 커밋들만 바꾼 파일은 A1 에서 뺀다.
EVAL_COMMITS="0510db7 3e8cebc"

failed=0
pass() { echo "PASS $1 $2"; }
fail() { echo "FAIL $1 $2"; failed=1; }

cd "$ROOT" || exit 1

# --- A1: 바뀐 경로 ---------------------------------------------------------------------------------
allowed() {
  case "$1" in
    app/lib/app/*|app/lib/data/*|app/lib/platform/*|app/lib/features/task_list/*|app/lib/main.dart|\
    app/lib/core/rules/policies/policies.dart|app/lib/core/errors/*|app/test/*|app/pubspec.lock|\
    docs/open-questions.md|harness/progress.md|harness/contracts/*) return 0 ;;
  esac
  return 1
}
exempt="$HUMAN_COMMIT $EVAL_COMMITS"
out=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  allowed "$f" && continue
  # 이 파일을 바꾼 커밋이 모두 사람 커밋(해석 5)·평가자 커밋이면 뺀다.
  others=0
  for c in $(git log --format=%h "$BASE..$FIX_END" -- "$f"); do
    case " $exempt " in *" ${c:0:7} "*) ;; *) others=$((others + 1)) ;; esac
  done
  [ "$others" = 0 ] && continue
  out="$out $f"
done < <(git diff --name-only "$BASE..$FIX_END")
# 수정 커밋은 허용 경로이거나, BASE 와 같게 되돌린 파일(최종 diff 0)만 건드려야 한다.
fix_out=""
for c in $FIX_COMMITS; do
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    allowed "$f" && continue
    [ -z "$(git diff --name-only "$BASE..$FIX_END" -- "$f")" ] && continue
    fix_out="$fix_out $c:$f"
  done < <(git show --name-only --format= "$c")
done
lock_changed="$(git diff --name-only "$BASE..$FIX_END" -- app/pubspec.lock | wc -l | tr -d ' ')"
web_assets="$(git diff --name-only "$BASE..$FIX_END" -- app/web | wc -l | tr -d ' ')"
if [ -z "$out" ] && [ -z "$fix_out" ] && [ "$web_assets" = 0 ]; then
  pass A1 "$BASE..$FIX_END 의 바뀐 파일이 모두 허용 경로(사람 커밋 ${HUMAN_COMMIT}, 평가자 커밋 ${EVAL_COMMITS} 의 변경분 제외), 수정 커밋($FIX_COMMITS)도 허용 경로이거나 BASE 로 되돌린 파일뿐, pubspec.lock 변경 $lock_changed, app/web 변경 0"
else
  fail A1 "허용 밖 경로:$out / 수정 커밋:$fix_out (app/web 변경 $web_assets)"
fi

# --- A3·A4 ------------------------------------------------------------------------------------------
sup="$(git diff --name-only "$BASE..$END" -- supabase | wc -l | tr -d ' ')"
[ "$sup" = 0 ] && pass A3 "서버 불변: $BASE..$END 에서 supabase/ 변경 0" || fail A3 "supabase/ 변경 $sup 개"

pub="$(git diff --name-only "$BASE..$END" -- app/pubspec.yaml | wc -l | tr -d ' ')"
# .env* 파일: 값은 출력하지 않는다. JWT 모양 값의 payload role 만 본다.
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT
cat >"$TMPD/env.py" <<'PY'
import sys, os, base64, json, re
root = sys.argv[1]
allowed = {'.env', '.env.test', '.env.example'}
extra, svc = [], []
for d in (root, os.path.join(root, 'app')):
    for name in os.listdir(d):
        if not name.startswith('.env'):
            continue
        if name not in allowed:
            extra.append(os.path.relpath(os.path.join(d, name), root))
        try:
            text = open(os.path.join(d, name), encoding='utf-8', errors='ignore').read()
        except OSError:
            continue
        for key, val in re.findall(r'^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*["\']?([^"\'\s#]*)', text, re.M):
            if 'service_role' in val or 'sb_secret_' in val:
                svc.append(f'{os.path.relpath(d, root)}/{name}:{key}')
                continue
            parts = val.split('.')
            if len(parts) == 3 and len(parts[1]) > 10:
                try:
                    pad = parts[1] + '=' * (-len(parts[1]) % 4)
                    payload = json.loads(base64.urlsafe_b64decode(pad))
                    if payload.get('role') == 'service_role':
                        svc.append(f'{os.path.relpath(d, root)}/{name}:{key}')
                except Exception:
                    pass
print(f"extra={len(extra)} {' '.join(extra)}|svc={len(svc)} {' '.join(svc)}")
PY
env_report="$(python3 "$TMPD/env.py" "$ROOT")"
if [ "$pub" = 0 ] && printf '%s' "$env_report" | grep -q '^extra=0 .*|svc=0'; then
  pass A4 "pubspec.yaml 변경 0, 새 .env.* 파일 0, service role 키 모양 0"
else
  fail A4 "pubspec.yaml 변경 $pub, env 검사: $env_report"
fi

# --- A5: 플랫폼 분리 --------------------------------------------------------------------------------
plat="$(cd "$APP" && grep -rnE "dart:js_interop|dart:html|dart:io|kIsWeb|defaultTargetPlatform|package:drift/wasm\.dart" lib \
  --include='*.dart' | grep -vE '^lib/(platform|dev)/' | grep -vE '^[^:]+:[0-9]+:\s*//' || true)"
# 이번 범위에서 바뀐 lib/platform 파일 중 웹 전용 가져오기(import 줄)가 web/ 폴더 밖에 있는 것. (조건부 내보내기 줄의
# `dart.library.js_interop` 와 1T 의 connectivity_web.dart 는 이번 변경이 아니라 넣지 않는다.)
web_outside="$(cd "$ROOT" && for f in $(git diff --name-only "$BASE..$END" -- app/lib/platform); do
  [ -f "$f" ] || continue
  [[ "$f" == */web/* ]] && continue
  grep -lE "^import '(dart:js_interop|dart:js_interop_unsafe|dart:html|package:drift/wasm\.dart)" "$f" || true
done)"
if [ -z "$plat" ] && [ -z "$web_outside" ]; then
  pass A5 "플랫폼 분기 낱말이 lib/platform·lib/dev 밖에 0건, 웹 전용 가져오기는 lib/platform/**/web/ 안에만"
else
  echo "$plat" >"$ART/sprint-3-a5.txt"; echo "$web_outside" >>"$ART/sprint-3-a5.txt"
  fail A5 "플랫폼 분리 위반 → harness/checks/artifacts/sprint-3-a5.txt"
fi

# --- A6: 동기화 코드 시계 주입 -----------------------------------------------------------------------
clock_hits="$(cd "$APP" && grep -rnE "DateTime\.now\(|Timer\(|Future\.delayed\(|sleep\(" lib/data/sync | grep -vE '^[^:]+:[0-9]+:\s*///?' || true)"
test_hits="$(cd "$APP" && grep -rnE "Future\.delayed\(|sleep\(|pumpAndSettle\(const Duration" test/data/sync test/support | grep -vE '^[^:]+:[0-9]+:\s*///?' || true)"
ctor_ok=1
for t in "required Remote remote" "required LocalStore store" "required Clock clock" "required Scheduler scheduler"; do
  grep -q "$t" "$APP/lib/data/sync/sync_engine.dart" || ctor_ok=0
done
if [ -z "$clock_hits" ] && [ -z "$test_hits" ] && [ "$ctor_ok" = 1 ]; then
  pass A6 "lib/data/sync 시계·타이머 직접 호출 0, test/data/sync·test/support 실제 대기 0, 엔진이 Remote·LocalStore·Clock·Scheduler 를 받음"
else
  fail A6 "lib: [$clock_hits] test: [$test_hits] 생성자 $ctor_ok"
fi

# --- A7: 정책 값 ------------------------------------------------------------------------------------
lit="$(cd "$APP" && grep -rnwE "300|500|3000|5000" lib/data lib/features lib/platform lib/app --include='*.dart' \
  | grep -v 'app_database.g.dart' | grep -vE '^[^:]+:[0-9]+:\s*///?' | grep -vE '//.*\b(300|500|3000|5000)\b' || true)"
pol="$APP/lib/core/rules/policies/policies.dart"
new_ok=1
for c in localStoreCloseWaitMs conflictRetryMax; do
  grep -B3 "const int $c" "$pol" | grep -q "새로 정함" || new_ok=0
  grep -B3 "const int $c" "$pol" | grep -qE "Q6[0-9]" || new_ok=0
  grep -rq "$c" "$APP/lib/data" || new_ok=0
done
if [ -z "$lit" ] && [ "$new_ok" = 1 ]; then
  pass A7 "lib/data·features·platform·app 에 300·500·3000·5000 리터럴 0, 새 상수 localStoreCloseWaitMs·conflictRetryMax 가 (새로 정함)·질문 번호 주석과 함께 있고 코드가 이름으로 읽음 (policy-literals 후보 판단은 평가 파일)"
else
  fail A7 "리터럴: [$lit] 새 상수 확인 $new_ok"
fi

# --- 테스트 실행 --------------------------------------------------------------------------------------
cd "$APP" || exit 1
if flutter analyze >"$ART/sprint-3-analyze.log" 2>&1 && grep -q 'No issues found' "$ART/sprint-3-analyze.log"; then
  analyze_ok=1
else
  analyze_ok=0
fi
flutter test --reporter json >"$ART/sprint-3-vm.json" 2>"$ART/sprint-3-vm.err"; rc_vm=$?
CHROME_FILES="test/core test/data/sync/pull_cursor_test.dart test/data/remote/error_mapping_test.dart test/data/sync/conflict_merge_test.dart test/data/sync/conflict_autosave_test.dart"
# shellcheck disable=SC2086
flutter test --platform chrome --reporter json $CHROME_FILES >"$ART/sprint-3-chrome.json" 2>"$ART/sprint-3-chrome.err"; rc_ch=$?
flutter test --reporter json test/core >"$ART/sprint-3-core-default.json" 2>"$ART/sprint-3-core-default.err"; rc_cd=$?
TZ=America/New_York flutter test --reporter json test/core >"$ART/sprint-3-core-ny.json" 2>"$ART/sprint-3-core-ny.err"; rc_ny=$?
pure_heads="$(for f in test/data/remote/error_mapping_test.dart test/data/sync/conflict_merge_test.dart test/data/sync/conflict_autosave_test.dart; do head -5 "$f" | grep -l "@TestOn('vm')" >/dev/null 2>&1 && echo "$f"; grep -lE "package:drift|sync_harness|drift_local_store" "$f" 2>/dev/null; done)"
if [ "${SPRINT3_SKIP_BUILD:-0}" = 1 ]; then
  rc_apk=skip; rc_web=skip
else
  flutter build apk --debug --dart-define-from-file=.env.test >"$ART/sprint-3-apk.log" 2>&1; rc_apk=$?
  flutter build web --dart-define-from-file=.env.test >"$ART/sprint-3-web.log" 2>&1; rc_web=$?
fi

summ() { # $1 = json → "visible success skipped fail 허용한PNG건너뜀" (visible 은 허용한 것을 뺀 수)
  python3 - "$1" <<'PY'
import json, sys
tests, res, suites = {}, {}, {}
# 건너뛴 시험 가운데 이것 하나만 세지 않는다(사람 결정 2026-12-27, sprint-5A.checks-updated.md 7장). 파일과 이름이 둘 다 같고 하나뿐일 때만.
PNG_SKIP = ('/app/test/screens/sprint5_screen_png_test.dart', '§5.6·§5.10 화면 PNG 는 SCREEN_PNG_DIR 를 준 때만 만든다')
for line in open(sys.argv[1], encoding='utf-8', errors='ignore'):
    if not line.startswith('{'):
        continue
    try:
        e = json.loads(line)
    except Exception:
        continue
    if e.get('type') == 'suite':
        suites[e['suite']['id']] = e['suite'].get('path') or ''
    elif e.get('type') == 'testStart':
        t = e['test']
        if t.get('url') is None and t['name'].startswith('loading '):
            continue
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
read -r v_n v_ok v_sk v_f v_png < <(summ "$ART/sprint-3-vm.json")
read -r c_n c_ok c_sk c_f _ < <(summ "$ART/sprint-3-chrome.json")
read -r d_n d_ok d_sk d_f _ < <(summ "$ART/sprint-3-core-default.json")
read -r n_n n_ok n_sk n_f _ < <(summ "$ART/sprint-3-core-ny.json")
a2_msg="analyze ${analyze_ok}, VM rc ${rc_vm} ${v_ok}/${v_n} (건너뜀 ${v_sk}, 허용한 PNG ${v_png}), Chrome rc ${rc_ch} ${c_ok}/${c_n}, core 기본 ${d_ok}/${d_n} · NY ${n_ok}/${n_n}, 순수 Dart 파일 vm 표시/drift [$pure_heads], apk $rc_apk, web $rc_web"
if [ "$analyze_ok" = 1 ] && [ "$rc_vm" = 0 ] && [ "$v_f" = 0 ] && [ "$v_sk" = 0 ] && [ "$rc_ch" = 0 ] && [ "$c_f" = 0 ] && [ "$c_sk" = 0 ] \
  && [ "$rc_cd" = 0 ] && [ "$rc_ny" = 0 ] && [ "$d_ok" = "$n_ok" ] && [ "$n_f" = 0 ] && [ -z "$pure_heads" ] && [ "$rc_apk" = 0 ] && [ "$rc_web" = 0 ]; then
  pass A2 "$a2_msg"
else
  fail A2 "$a2_msg → harness/checks/artifacts/sprint-3-{analyze.log,vm.json,chrome.json,core-*.json,apk.log,web.log}"
fi

# --- 단위 기준 집계 (JSON) --------------------------------------------------------------------------
cd "$ROOT" || exit 1
python3 - "$ART/sprint-3-vm.json" "$ART/sprint-3-chrome.json" "$ART/sprint-3-core-ny.json" "$ROOT" "$NAME_COMMIT" "$TZ_COMMIT" <<'PY' >"$ART/sprint-3-units.txt"
import json, re, subprocess, sys, os
vm, chrome, ny, root, name_commit, tz_commit = sys.argv[1:7]

def load(path):
    suites, tests, res = {}, {}, {}
    for line in open(path, encoding='utf-8', errors='ignore'):
        if not line.startswith('{'):
            continue
        try:
            e = json.loads(line)
        except Exception:
            continue
        t = e.get('type')
        if t == 'suite':
            suites[e['suite']['id']] = e['suite']['path'] or ''
        elif t == 'testStart':
            x = e['test']
            if x.get('url') is None and x['name'].startswith('loading '):
                continue
            tests[x['id']] = (x['name'], suites.get(x['suiteID'], ''))
        elif t == 'testDone':
            res[e['testID']] = (e['result'] == 'success' and not e.get('skipped', False), e.get('hidden', False))
    return [(n, p.split('/test/', 1)[-1], res[i][0]) for i, (n, p) in tests.items() if i in res and not res[i][1]]

V, C, N = load(vm), load(chrome), load(ny)
out = []
def line(ok, cid, msg):
    out.append(f"{'PASS' if ok else 'FAIL'} {cid} {msg}")

def pick(rows, file, pat=None):
    return [r for r in rows if r[1].endswith(file) and (pat is None or re.search(pat, r[0]))]

def unit(cid, specs, note=''):
    """specs = [(file, 이름 정규식 또는 None, 최소 개수)] — 모두 있고 모두 통과해야 PASS."""
    bad, total = [], 0
    for file, pat, least in specs:
        rows = pick(V, file, pat)
        total += len(rows)
        if len(rows) < least or not all(r[2] for r in rows):
            bad.append(f"{file}:{pat or '*'} {sum(r[2] for r in rows)}/{len(rows)} (최소 {least})")
    line(not bad, cid, (f"단위 {total}개 통과 {note}" if not bad else 'FAIL: ' + '; '.join(bad)).strip())

# A8: § 없는 이름 0 + 이름 커밋 diff
nos = [r for r in V if '§' not in r[0]]
diff = subprocess.run(['git', '-C', root, 'show', '-U0', '--format=', name_commit], capture_output=True, text=True).stdout
changed = [l for l in diff.splitlines() if l[:1] in '+-' and not l.startswith(('+++', '---'))]
files = sorted({l[6:] for l in diff.splitlines() if l.startswith('+++ b/')})
non_name = [l for l in changed if not re.search(r"\b(test|testWidgets|group)\(", l)]
later = subprocess.run(['git', '-C', root, 'diff', '--name-only', name_commit, 'b338996', '--',
                        'app/test/app/app_test.dart', 'app/test/dev/probe_db_test.dart',
                        'app/test/features/auth/login_screen_test.dart', 'app/test/features/task_list/inbox_screen_test.dart'],
                       capture_output=True, text=True).stdout.split()
line(not nos and len(changed) == 20 and not non_name and len(files) == 4 and not later, 'A8',
     f"VM {len(V)}개 중 § 없는 이름 {len(nos)}, 이름 커밋 {name_commit} 바뀐 줄 {len(changed)}(−10/+10) 모두 이름 줄 {not non_name}, 파일 {len(files)}, 그 뒤 네 파일 변경 {len(later)}")

# A9: 꼬리표별 수 (VM·Chrome·NY) + 감싸기 커밋 diff -w
def tagcount(rows, grp):
    return {z: sum(1 for r in rows if r[1].endswith('occurrences_test.dart') and r[0].startswith(f'[{z}] {grp}') and r[2])
            for z in ('Asia/Seoul', 'America/New_York')}
ok9, msgs = True, []
for label, rows in (('VM', V), ('Chrome', C), ('NY', N)):
    a, b = tagcount(rows, '§5.9.4 반복 돌리기 제한'), tagcount(rows, '§5.13.1 Q12 회차 펼치기')
    good = set(a.values()) == {5} and set(b.values()) == {4}
    ok9 &= good
    msgs.append(f"{label} 5.9.4 {a['Asia/Seoul']}/{a['America/New_York']} 5.13.1 {b['Asia/Seoul']}/{b['America/New_York']}")
wd = subprocess.run(['git', '-C', root, 'show', '-w', '-U0', '--format=', tz_commit], capture_output=True, text=True).stdout
wl = [l for l in wd.splitlines() if l[:1] in '+-' and not l.startswith(('+++', '---'))]
wfiles = sorted({l[6:] for l in wd.splitlines() if l.startswith('+++ b/')})
wrap_only = all(re.search(r"(group|forEachZone)\('§5\.(9\.4|13\.1)", l) or re.fullmatch(r"[+-]\s*\}\);?\s*", l) for l in wl)
ok9 &= wrap_only and wfiles == ['app/test/core/rules/recurrence/occurrences_test.dart']
line(ok9, 'A9', f"{', '.join(msgs)}; 감싸기 커밋 {tz_commit} 공백 무시 바뀐 줄 {len(wl)} 감싸는 줄뿐 {wrap_only}, 파일 {wfiles}")

unit('A10w', [('features/task_list/inbox_errors_test.dart', None, 5)], '(createTask·deleteTask·watchInbox·watchTasks·watchSyncError, takeException null + 저장 오류 줄)')
unit('A11', [('data/local/local_store_close_test.dart', None, 5), ('data/local/local_store_close_test.dart', 'localStoreCloseWaitMs − 1ms', 1)])
unit('A12u', [('data/local/local_tables_test.dart', None, 1)])
unit('A13', [('data/sync/pull_tables_test.dart', None, 1), ('data/sync/pull_cursor_test.dart', None, 1), ('data/sync/pull_version_test.dart', None, 1)])
unit('A14', [('data/sync/pull_deletions_test.dart', None, 1)])
unit('A15', [('data/local/local_migration_test.dart', None, 1)])
unit('A16', [('data/sync/pull_version_test.dart', None, 1), ('data/sync/pull_overlap_test.dart', None, 1), ('data/sync/conflict_engine_test.dart', r'Q60 \(5\)', 1)])
unit('A17u', [('data/remote/remote_table_test.dart', None, 1), ('data/sync/conflict_engine_test.dart', r'/settings', 1)])
unit('A18', [('data/remote/remote_update_test.dart', None, 1)])
unit('A20', [('data/remote/remote_table_test.dart', r'DELETE /me|deleteAccount|E1', 1)])
unit('A21', [('data/remote/error_mapping_test.dart', None, 1), ('data/remote/auth_errors_test.dart', None, 4)])
unit('A22', [('data/sync/rpc_queue_test.dart', r'A22', 2)])
unit('A23', [('data/sync/rpc_queue_test.dart', r'A23 \(가\)', 1), ('data/sync/conflict_rpc_test.dart', r'A23 \(나\)', 3)])
unit('A24', [('data/sync/rpc_queue_test.dart', r'A24', 1)])
unit('A25', [('data/sync/write_queue_errors_test.dart', None, 20), ('data/sync/rpc_queue_test.dart', r'A25', 4), ('data/sync/conflict_rpc_test.dart', r'insert_task 의 409', 1)])
unit('A26', [('data/sync/conflict_merge_test.dart', r'U3', 1), ('data/sync/conflict_engine_test.dart', r'U3', 1)])
unit('A27', [('data/sync/conflict_merge_test.dart', r'U1', 1), ('data/sync/conflict_engine_test.dart', r'U1', 1)])
unit('A28', [('data/sync/conflict_autosave_test.dart', r'U2', 3), ('data/sync/conflict_engine_test.dart', r'U2', 2)])
unit('A29', [('data/sync/conflict_rpc_test.dart', r'U4', 1)])
unit('A30', [('data/sync/natural_key_queue_test.dart', r'A30', 2), ('data/sync/conflict_engine_test.dart', r'conflictRetryMax', 1)])
unit('A32', [('data/sync/send_lock_test.dart', r'A32', 8)])
unit('A33', [('data/sync/memory_mode_test.dart', None, 10), ('features/task_list/inbox_notices_test.dart', r'오프라인 사용 불가', 1)])
unit('A35u', [('data/sync/subscription_tables_test.dart', None, 7)])
unit('D-notice', [('features/task_list/inbox_notices_test.dart', r'다른 기기에서 바뀜', 1)], '(해석 4: 동기화 안내 줄 위젯 테스트)')
print('\n'.join(out))
PY
cat "$ART/sprint-3-units.txt"
grep -q '^FAIL' "$ART/sprint-3-units.txt" && failed=1

# --- A12: 로컬 열 ↔ 마이그레이션 ---------------------------------------------------------------------
python3 - "$APP/lib/data/local/tables.dart" "$ROOT/supabase/migrations/20261109120001_tables.sql" "$APP/lib/data/local/app_database.dart" <<'PY' >"$ART/sprint-3-a12.txt"
import re, sys
dart, sql, db = (open(p, encoding='utf-8').read() for p in sys.argv[1:4])
def snake(s): return re.sub(r'(?<!^)([A-Z])', r'_\1', s).lower()
local = {}
for name, body in re.findall(r'class (\w+) extends Table \{(.*?)\n\}', dart, re.S):
    cols = {}
    for kind, getter, rest in re.findall(r'(\w+)Column get (\w+) => (.*?)\(\);', body):
        named = re.search(r"\.named\('(\w+)'\)", rest)
        cols[named.group(1) if named else snake(getter)] = '.nullable()' in rest
    local[snake(name)] = (cols, body)
server = {}
for name, body in re.findall(r'create table public\.(\w+) \((.*?)\n\);', sql, re.S):
    cols = {}
    for raw in body.splitlines():
        l = raw.strip().rstrip(',')
        if not l or l.startswith(('--', 'constraint', 'primary key', 'unique', '(', ')')):
            continue  # 여러 줄에 걸친 계산 열 식(focus_records.duration_ms)의 이어진 줄은 열이 아니다
        col = l.split()[0]
        cols[col] = not (' not null' in l or 'primary key' in l)
    server[name] = cols
want = ['checklist_items', 'attachments', 'focus_records', 'focus_segments', 'sort_orders', 'pins', 'tags',
        'list_groups', 'user_settings', 'entitlements', 'plan_limits']
bad = []
for t in want + ['lists', 'tasks']:
    if t not in local:
        bad.append(f'{t}: 로컬 없음'); continue
    lc, sc = local[t][0], server.get(t, {})
    if set(lc) != set(sc):
        bad.append(f'{t}: 열 다름 로컬만 {sorted(set(lc)-set(sc))} 서버만 {sorted(set(sc)-set(lc))}')
    for c in set(lc) & set(sc):
        if lc[c] != sc[c]:
            bad.append(f'{t}.{c}: 널 허용 로컬 {lc[c]} 서버 {sc[c]}')
if 'profiles' in local: bad.append('profiles 가 로컬에 있음 (Q59 와 다름)')
pl = local.get('plan_limits', ({}, ''))
if 'id' in pl[0] or 'user_id' in pl[0] or 'primaryKey => {plan}' not in pl[1]: bad.append('plan_limits 키가 plan 이 아님')
if '{viewKey, taskId}' not in local.get('sort_orders', ({}, ''))[1]: bad.append('sort_orders (view_key, task_id) 유일 없음')
if not re.search(r'CREATE UNIQUE INDEX[^\n]*tags \(lower\(name\)\)', db): bad.append('tags lower(name) 유일 인덱스 없음')
for t in ('user_settings', 'entitlements'):
    if '{userId}' not in local.get(t, ({}, ''))[1]: bad.append(f'{t} user_id 유일 없음')
print(('PASS A12 ' if not bad else 'FAIL A12 ') + (f'로컬 테이블 11개(+lists·tasks)의 열 이름·널 허용이 …0001_tables.sql 과 같음, profiles 없음, plan_limits 키 plan, sort_orders·tags·user_settings·entitlements 유일 키 있음' if not bad else '; '.join(bad)))
PY
cat "$ART/sprint-3-a12.txt"; grep -q '^FAIL' "$ART/sprint-3-a12.txt" && failed=1

# --- A17: 00 §7 표 줄 ↔ 테스트의 줄 목록 --------------------------------------------------------------
python3 - "$ROOT/docs/00-shared-backend.md" "$APP/test/data/remote/remote_table_test.dart" <<'PY' >"$ART/sprint-3-a17.txt"
import re, sys
doc, test = (open(p, encoding='utf-8').read() for p in sys.argv[1:3])
sec = doc.split('## 7. spec §7 API', 1)[1].split('오류 대응:', 1)[0]
rows = [r.split('|')[1].strip() for r in sec.splitlines() if r.startswith('| ') and not r.startswith('| spec.md') and not r.startswith('|---')]
lines = re.findall(r"_Line\('([^']+)', '([^']+)'", test)
norm = lambda s: re.sub(r'[`\s]', '', s).split('(')[0]
miss = [r for r, l in zip(rows, lines) if not norm(r).startswith(norm(l[0])[:8])]
asserts = bool(re.search(r'_lines,\s*hasLength\(39\)|_lines\.length,\s*39|hasLength\(39\)', test))
ok = len(rows) == 39 and len(lines) == 39 and not miss and asserts
print(('PASS' if ok else 'FAIL'), 'A17', f'00 §7 표 {len(rows)}줄, 테스트 줄 목록 {len(lines)}줄(함 {sum(1 for l in lines if l[1]=="함")}), 순서 어긋남 {len(miss)} {miss[:3]}, 줄 수 단정 {asserts}')
PY
cat "$ART/sprint-3-a17.txt"; grep -q '^FAIL' "$ART/sprint-3-a17.txt" && failed=1

# --- A19: RPC 이름·인자 ↔ 마이그레이션 최신 정의, completedInstance.id 키 경로 ------------------------------
python3 - "$ROOT/supabase/migrations" "$APP/lib/data/remote/rpc_calls.dart" "$APP/test" <<'PY' >"$ART/sprint-3-a19.txt"
import os, re, sys
mig_dir, rpc_path, test_dir = sys.argv[1:4]
latest = {}
for f in sorted(os.listdir(mig_dir)):
    text = open(os.path.join(mig_dir, f), encoding='utf-8').read()
    for name, args in re.findall(r'create or replace function public\.(\w+)\s*\((.*?)\)\s*returns', text, re.S | re.I):
        parts, depth, cur = [], 0, ''
        for ch in args:
            if ch == '(' : depth += 1
            if ch == ')' : depth -= 1
            if ch == ',' and depth == 0:
                parts.append(cur); cur = ''
            else:
                cur += ch
        parts.append(cur)
        names = [re.sub(r'--.*', '', p).strip().split()[0] for p in parts if re.sub(r'--.*', '', p).strip()]
        latest[name] = (names, f)
code = open(rpc_path, encoding='utf-8').read()
table = code.split('rpcParameters = {', 1)[1].split('};', 1)[0]
params = {n: re.findall(r"'(p_\w+)'", body) for n, body in re.findall(r"'(\w+)':\s*\[(.*?)\]", table, re.S)}
builders = {}
for n, body in re.findall(r"RpcCall\('(\w+)',\s*_args\(\{(.*?)\}\)\)", code, re.S):
    builders.setdefault(n, set()).update(re.findall(r"'(p_\w+)'", body))
R = ['set_task_status', 'catch_up_task_repeat', 'apply_repeat_scope', 'trash_tasks', 'restore_tasks', 'purge_tasks',
     'delete_list', 'bulk_tasks', 'set_checklist_item_checked', 'switch_task_to_checklist', 'save_focus_record',
     'rename_tag', 'delete_tag', 'put_pins', 'search_parent_candidates', 'set_plan']
bad = []
for n in R:
    if n not in latest: bad.append(f'{n}: 마이그레이션에 없음'); continue
    if params.get(n) != latest[n][0]: bad.append(f'{n}: 표 {params.get(n)} ≠ {latest[n][1]} {latest[n][0]}')
    if builders.get(n) != set(latest[n][0]): bad.append(f'{n}: 호출 인자 {sorted(builders.get(n, []))} ≠ {latest[n][0]}')
if latest.get('set_task_status', ('', ''))[1] != '20261109120013_r1_next_none_completed_at.sql': bad.append(f"R1 최신 정의가 {latest.get('set_task_status')}")
if latest.get('switch_task_to_checklist', ('', ''))[1] != '20261111100001_r10_pro_skips_t6.sql': bad.append(f"R10 최신 정의가 {latest.get('switch_task_to_checklist', ('', ''))[1]}")
r1 = open(os.path.join(mig_dir, '20261109120013_r1_next_none_completed_at.sql'), encoding='utf-8').read()
mig_path = "(p_repeat_result -> 'completedInstance' ->> 'id')" in r1
tests = ''.join(open(os.path.join(dp, f), encoding='utf-8').read() for dp, _, fs in os.walk(test_dir) for f in fs if f.endswith('.dart'))
test_path = "(sent['completedInstance']! as Map)['id']" in tests and "(body['p_repeat_result'] as Map)['completedInstance'] as Map)['id']" in tests
if not (mig_path and test_path): bad.append(f'키 경로: 마이그레이션 {mig_path} 테스트 단정 {test_path}')
print(('PASS A19 ' if not bad else 'FAIL A19 ') + (f'R1~R15({len(R)}개 함수) 이름·인자 이름·순서가 마이그레이션 최신 정의와 같음(R1 …0013, R10 …r10_pro_skips_t6), 호출 인자도 같음, completedInstance.id 키 경로 대조됨' if not bad else '; '.join(bad)))
PY
cat "$ART/sprint-3-a19.txt"; grep -q '^FAIL' "$ART/sprint-3-a19.txt" && failed=1

# --- A35: 구독 테이블 ↔ publication ------------------------------------------------------------------
python3 - "$APP/lib/data/local/table_keys.dart" "$ROOT/supabase/migrations/20261109120003_rls_storage_realtime.sql" "$APP/lib/data/remote/supabase_remote.dart" <<'PY' >"$ART/sprint-3-a35.txt"
import re, sys
keys, mig, remote = (open(p, encoding='utf-8').read() for p in sys.argv[1:4])
def lst(name):
    return re.findall(r"'(\w+)'", keys.split(f'{name} = [', 1)[1].split('];', 1)[0])
pulled, signal = lst('pulledTables'), lst('signalTables')
pub = re.findall(r"'(\w+)'", mig.split('foreach t in array array[', 1)[1].split(']', 1)[0])
want = [t for t in pulled if t in pub]
ok = len(pulled) == 14 and sorted(signal) == sorted(want) and len(signal) == 13 and 'plan_limits' not in signal \
     and 'deletions' in signal and 'for (final table in signalTables)' in remote
print(('PASS' if ok else 'FAIL'), 'A35', f'당겨오는 {len(pulled)}개, publication {len(pub)}개, 구독 {len(signal)}개 = 당겨오는 것 ∩ publication {sorted(signal) == sorted(want)}, 구독 코드가 signalTables 를 씀')
PY
cat "$ART/sprint-3-a35.txt"; grep -q '^FAIL' "$ART/sprint-3-a35.txt" && failed=1

# --- A38: 새 테스트 이름 § (이번 범위에서 바뀐 테스트 파일) ---------------------------------------------------
new_files="$(git diff --name-only "$BASE..$END" -- app/test | grep '_test\.dart$' | sed 's#^app/test/##')"
printf '%s\n' "$new_files" >"$TMPD/a38-files.txt"
cat >"$TMPD/a38.py" <<'PY'
import json, sys
files = open(sys.argv[2], encoding='utf-8').read().split()
suites, names = {}, []
for line in open(sys.argv[1], encoding='utf-8', errors='ignore'):
    if not line.startswith('{'): continue
    try: e = json.loads(line)
    except Exception: continue
    if e.get('type') == 'suite': suites[e['suite']['id']] = e['suite']['path'] or ''
    elif e.get('type') == 'testStart' and e['test'].get('url'):
        p = suites.get(e['test']['suiteID'], '').split('/test/', 1)[-1]
        if p in files: names.append(e['test']['name'])
print(len(files), len(names), sum(1 for n in names if '§' not in n))
PY
a38="$(python3 "$TMPD/a38.py" "$ART/sprint-3-vm.json" "$TMPD/a38-files.txt")"
read -r a38_f a38_n a38_bad <<<"$a38"
[ "$a38_bad" = 0 ] && [ "$a38_n" -gt 0 ] && pass A38 "이번 범위에서 바뀐 테스트 파일 $a38_f 개의 테스트 $a38_n 개 모두 이름에 § (예시·표 줄 대조는 평가 파일)" \
  || fail A38 "바뀐 테스트 파일 $a38_f 개 중 § 없는 이름 $a38_bad / $a38_n"

# --- A39: 기록 --------------------------------------------------------------------------------------
bad_titles="$(git log --format=%s "${BASE}..${FIX_END}" | grep -vE '^(feat|fix|docs|test|refactor|style|chore|build|ci|perf)\((3|3B|spec|harness)\): [^ ].*' || true)"
num_titles="$(git log --format=%s "${BASE}..${END}" | grep -E '\(3\): .*[0-9]' | grep -vE '§|Q[0-9]+|[0-9]+번|3000' || true)"
prog="$ROOT/harness/progress.md"
sec="$(awk '/^### 2026-11-17 스프린트 3 구현/{f=1;print;next} /^### /{f=0} f' "$prog")"
prog_ok=1
for w in "drift_worker.js" "임시 처리 목록" "남은 문제" "3B"; do printf '%s' "$sec" | grep -q "$w" || prog_ok=0; done
oq_ok=1
for q in Q59 Q60 Q61 Q62 Q63 Q64 Q66; do grep -q "^| *$q\b\|^### $q\b\|$q " "$ROOT/docs/open-questions.md" || oq_ok=0; done
claims="$(printf '%s' "$sec" | grep -c '고치기 전' || true)"
if [ -z "$bad_titles" ] && [ "$prog_ok" = 1 ] && [ "$oq_ok" = 1 ] && [ "$claims" = 0 ]; then
  pass A39 "커밋 제목 형식 위반 0 (숫자 후보: ${num_titles:-없음}), progress 스프린트 3 기록 항목 있음, open-questions Q59~Q64·Q66 있음, 「고치기 전 실패」 주장 $claims 건"
else
  fail A39 "제목 위반 [$bad_titles] progress $prog_ok open-questions $oq_ok 고치기 전 주장 $claims"
fi

# --- A40: 임시 갈래의 질문 번호 주석 -------------------------------------------------------------------------
missing=""
for pair in "Q59:lib/data/local/table_keys.dart" "Q60:lib/data/sync/conflict.dart" "Q60:lib/data/sync/sync_engine.dart" \
            "Q60:lib/data/remote/supabase_remote.dart" "Q61:lib/features/task_list/inbox_screen.dart" "Q62:lib/data/sync/sync_engine.dart" \
            "Q63:lib/platform/send_lock/web/send_lock_web.dart" "Q64:lib/data/remote/supabase_remote.dart" "Q66:lib/data/sync/sync_engine.dart" \
            "Q67:lib/core/rules/policies/policies.dart"; do
  q="${pair%%:*}"; f="${pair#*:}"
  grep -q "$q" "$APP/$f" || missing="$missing $pair"
done
[ -z "$missing" ] && pass A40 "임시 갈래(Q59·Q60·Q61·Q62·Q63·Q64·Q66·Q67)마다 해당 코드에 질문 번호 주석 있음 (구현 여부 판정은 평가 파일)" \
  || fail A40 "질문 번호 주석 없음:$missing"

exit $failed
