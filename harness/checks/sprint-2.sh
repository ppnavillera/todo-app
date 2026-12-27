#!/usr/bin/env bash
# 스프린트 2 (공통 규칙) 검사 — 평가자 작성. 계약 harness/contracts/sprint-2.md 의 「자동」 기준:
# A1, A2(analyze·VM·Chrome), A3, A4, A5, A7, A8, A9, A10, A11, A12, A13, A14, A39, A41, A42, A43.
# 서버에 닿지 않는다. 작업 폴더의 파일을 바꾸지 않는다(생성기 시험은 임시 사본에서 한다).
# 단위 기준(A16~A38)의 값 대조와 A6·A15·D1·D2 는 평가자가 직접 읽어 판정한다(평가 파일).
# apk 빌드(A2 뒷부분)는 sprint-0.sh A10d 가 회귀에서 돌린다.
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"

# 비교 범위는 고정한다: 계약 기준 커밋 ~ 생성자의 마지막 스프린트 2 커밋. (그 뒤 평가자 커밋이 섞이지 않게)
BASE=a9689c6
END=e714bea
HUMAN_COMMIT=8e67637   # 사람이 올린 criteria.md·sync-contract.md (범위 안에 끼어 있음)

failed=0
pass() { echo "PASS $1 $2"; }
fail() { echo "FAIL $1 $2"; failed=1; }

cd "$ROOT" || exit 1

# --- A1: 바뀐 경로 ---------------------------------------------------------------------------------
human_files="$(git show --name-only --format= "$HUMAN_COMMIT" | sort -u)"
out_of_scope=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  case "$f" in
    app/lib/core/*|app/test/*|app/tool/*|app/pubspec.yaml|app/pubspec.lock|shared-testdata/*|shared-data/*|docs/open-questions.md|harness/progress.md|harness/contracts/*) continue ;;
  esac
  if printf '%s\n' "$human_files" | grep -qxF "$f"; then
    # 사람 커밋만 이 파일을 바꿨는지 확인한다
    others="$(git log --format=%h "$BASE..$END" -- "$f" | grep -vc "^$HUMAN_COMMIT" || true)"
    [ "$others" = 0 ] && continue
  fi
  out_of_scope="$out_of_scope $f"
done < <(git diff --name-only "$BASE..$END")
# 검수 1회차 뒤의 수정 커밋(사람의 질문 결정 기록, 생성자의 필수 수정 대응)도 같은 허용 경로만 건드려야 한다.
FIX_COMMITS="848d40b 2a347d2"
for c in $FIX_COMMITS; do
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in
      app/lib/core/*|app/test/*|app/tool/*|app/pubspec.yaml|app/pubspec.lock|shared-testdata/*|shared-data/*|docs/open-questions.md|harness/progress.md|harness/contracts/*) continue ;;
    esac
    out_of_scope="$out_of_scope $c:$f"
  done < <(git show --name-only --format= "$c")
done
feat_changed="$(git diff --name-only "$BASE..$END" -- harness/features.json | wc -l | tr -d ' ')"
if [ -z "$out_of_scope" ] && [ "$feat_changed" = 0 ]; then
  pass A1 "$BASE..$END 에서 바뀐 파일 $(git diff --name-only "$BASE..$END" | wc -l | tr -d ' ')개와 수정 커밋($FIX_COMMITS)의 파일이 모두 허용 경로(사람 커밋 $HUMAN_COMMIT 의 파일 제외), 생성자 범위에서 features.json 불변"
else
  fail A1 "허용 밖 경로:$out_of_scope / features.json 변경 $feat_changed"
fi

# --- 테스트 실행 (JSON 보고) -----------------------------------------------------------------------
cd "$APP" || exit 1
if flutter analyze >"$ART/sprint-2-analyze.log" 2>&1 && grep -q 'No issues found' "$ART/sprint-2-analyze.log"; then
  pass A2a "flutter analyze 이슈 0"
else
  fail A2a "flutter analyze 문제 → harness/checks/artifacts/sprint-2-analyze.log"
fi
flutter test --reporter json >"$ART/sprint-2-vm-all.json" 2>"$ART/sprint-2-vm-all.err"; rc_all=$?
TZ=Asia/Seoul flutter test --reporter json test/core >"$ART/sprint-2-core-seoul.json" 2>"$ART/sprint-2-core-seoul.err"; rc_seoul=$?
TZ=America/New_York flutter test --reporter json test/core >"$ART/sprint-2-core-ny.json" 2>"$ART/sprint-2-core-ny.err"; rc_ny=$?
flutter test --platform chrome --reporter json test/core >"$ART/sprint-2-chrome.json" 2>"$ART/sprint-2-chrome.err"; rc_chrome=$?

# --- A3·A4: 생성기 (임시 사본에서) -----------------------------------------------------------------
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
copy_root() { # $1 = 새 뿌리
  mkdir -p "$1/app/test/support/generated" "$1/app/lib/core/rules/recurrence"
  cp -R "$ROOT/shared-testdata" "$1/shared-testdata"
  cp -R "$ROOT/shared-data" "$1/shared-data"
  cp "$APP/test/support/generated/shared_testdata.g.dart" "$1/app/test/support/generated/"
  cp "$APP/lib/core/rules/recurrence/holidays_kr.g.dart" "$1/app/lib/core/rules/recurrence/"
}
gen_imports="$(grep -E "^import " tool/gen_shared_data.dart | grep -vcE "'dart:(io|convert)'" || true)"
dart run tool/gen_shared_data.dart --check >"$ART/sprint-2-gen-check.log" 2>&1; rc_check=$?
copy_root "$TMP/a"
dart run tool/gen_shared_data.dart --root "$TMP/a" >"$ART/sprint-2-gen-run1.log" 2>&1; rc_g1=$?
cp "$TMP/a/app/test/support/generated/shared_testdata.g.dart" "$TMP/first-testdata.g.dart"
cp "$TMP/a/app/lib/core/rules/recurrence/holidays_kr.g.dart" "$TMP/first-holidays.g.dart"
dart run tool/gen_shared_data.dart --root "$TMP/a" >"$ART/sprint-2-gen-run2.log" 2>&1; rc_g2=$?
same=1
cmp -s "$TMP/first-testdata.g.dart" "$TMP/a/app/test/support/generated/shared_testdata.g.dart" || same=0
cmp -s "$TMP/first-holidays.g.dart" "$TMP/a/app/lib/core/rules/recurrence/holidays_kr.g.dart" || same=0
cmp -s "$TMP/first-testdata.g.dart" "$APP/test/support/generated/shared_testdata.g.dart" || same=0
cmp -s "$TMP/first-holidays.g.dart" "$APP/lib/core/rules/recurrence/holidays_kr.g.dart" || same=0
if [ "$rc_check" = 0 ] && [ "$rc_g1" = 0 ] && [ "$rc_g2" = 0 ] && [ "$same" = 1 ] && [ "$gen_imports" = 0 ]; then
  pass A3 "생성기 --check 종료 0, 임시 사본에서 두 번 생성한 결과가 서로 같고 커밋된 생성 파일과도 같음, import 는 dart:io·dart:convert 뿐"
else
  fail A3 "--check $rc_check, 생성 $rc_g1/$rc_g2, 같음 $same, 그 밖 import $gen_imports → artifacts/sprint-2-gen-*.log"
fi

# (가)(라) 값 하나를 바꾼 사본 → --check 가 1 이고 파일 이름을 낸다
copy_root "$TMP/b"
python3 - "$TMP/b/shared-testdata/s5_2_autosave.json" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
assert '2400' in s
open(p, 'w', encoding='utf-8').write(s.replace('2400', '2401', 1))
PY
dart run tool/gen_shared_data.dart --check --root "$TMP/b" >"$ART/sprint-2-gen-tamper.log" 2>&1; rc_t=$?
t_named="$(grep -c 's5_2_autosave.json' "$ART/sprint-2-gen-tamper.log" || true)"
# 공휴일 표를 바꾼 사본
copy_root "$TMP/c"
python3 - "$TMP/c/shared-data/holidays-kr.json" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
assert '2026-10-09' in s
open(p, 'w', encoding='utf-8').write(s.replace('2026-10-09', '2026-10-08', 1))
PY
dart run tool/gen_shared_data.dart --check --root "$TMP/c" >"$ART/sprint-2-gen-tamper-holiday.log" 2>&1; rc_th=$?
# (마) spec 예시 케이스에 zones 를 넣은 사본 → 생성기가 오류
copy_root "$TMP/d"
python3 - "$TMP/d/shared-testdata/s5_12_agenda.json" <<'PY'
import sys, json
p = sys.argv[1]
d = json.load(open(p, encoding='utf-8'))
c = d['cases'][0]
assert 'Q38' not in c['source'] and 'zones' not in c
c['zones'] = ['Asia/Seoul']
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=2)
PY
dart run tool/gen_shared_data.dart --root "$TMP/d" >"$ART/sprint-2-gen-zones.log" 2>&1; rc_z=$?
# id 를 지운 사본 → 생성기가 오류
copy_root "$TMP/e"
python3 - "$TMP/e/shared-testdata/s5_12_agenda.json" <<'PY'
import sys, json
p = sys.argv[1]
d = json.load(open(p, encoding='utf-8'))
del d['cases'][0]['source']
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=2)
PY
dart run tool/gen_shared_data.dart --root "$TMP/e" >"$ART/sprint-2-gen-nosource.log" 2>&1; rc_ns=$?
io_in_core="$(grep -rn "dart:io" test/core | wc -l | tr -d ' ')"
wt_dirty="$(cd "$ROOT" && git status --porcelain -- shared-testdata shared-data app/test/support/generated app/lib/core | wc -l | tr -d ' ')"
if [ "$rc_t" = 1 ] && [ "$t_named" -ge 1 ] && [ "$rc_th" = 1 ] && [ "$rc_z" != 0 ] && [ "$rc_ns" != 0 ] && [ "$io_in_core" = 0 ] && [ "$wt_dirty" = 0 ]; then
  pass A4 "값을 바꾼 사본: --check 종료 1 + 어긋난 JSON 이름 출력, 공휴일 표 변조도 종료 1, spec 케이스에 zones → 생성 실패($rc_z), source 없음 → 생성 실패($rc_ns), test/core 의 dart:io 0건, 작업 폴더 불변 (shared_data_sync_test 통과 여부는 A2b)"
else
  fail A4 "변조 --check $rc_t(이름 $t_named), 공휴일 변조 $rc_th, zones $rc_z, source 없음 $rc_ns, dart:io $io_in_core, 작업 폴더 변경 $wt_dirty → artifacts/sprint-2-gen-*.log"
fi

# --- 나머지는 파이썬으로 한 번에 -------------------------------------------------------------------
ROOT="$ROOT" ART="$ART" BASE="$BASE" END="$END" RC_ALL="$rc_all" RC_SEOUL="$rc_seoul" RC_NY="$rc_ny" RC_CHROME="$rc_chrome" python3 - <<'PY'
import json, os, re, glob, subprocess, sys, collections
ROOT, ART, BASE, END = os.environ['ROOT'], os.environ['ART'], os.environ['BASE'], os.environ['END']
APP = ROOT + '/app'
failed = False
def P(i, m): print(f'PASS {i} {m}')
def F(i, m):
    global failed
    failed = True
    print(f'FAIL {i} {m}')
def sh(*a):
    return subprocess.run(a, cwd=ROOT, capture_output=True, text=True).stdout
def read(p):
    return open(p, encoding='utf-8').read()

def load(path):
    """flutter test JSON 보고 → [(파일, 이름, 결과, 건너뜀)]"""
    suites, tests, out, ok = {}, {}, [], None
    for line in open(path, encoding='utf-8', errors='replace'):
        line = line.strip()
        if not line.startswith('{'):
            continue
        try:
            e = json.loads(line)
        except Exception:
            continue
        t = e.get('type')
        if t == 'suite':
            suites[e['suite']['id']] = e['suite']['path']
        elif t == 'testStart':
            tests[e['test']['id']] = e['test']
        elif t == 'testDone':
            if e.get('hidden'):
                continue
            tt = tests[e['testID']]
            out.append((suites.get(tt['suiteID'], ''), tt['name'], e['result'], bool(e.get('skipped'))))
        elif t == 'done':
            ok = e.get('success')
    return out, ok

# 건너뛴 시험 가운데 이것 하나만 세지 않는다(사람 결정 2026-12-27, sprint-5A.checks-updated.md 7장). 파일과 이름이 둘 다 같고 하나뿐일 때만.
PNG_SKIP = ('/app/test/screens/sprint5_screen_png_test.dart', '§5.6·§5.10 화면 PNG 는 SCREEN_PNG_DIR 를 준 때만 만든다')
def png_skip(tests):
    n = sum(1 for t in tests if t[3] and t[2] == 'success' and (t[0] or '').endswith(PNG_SKIP[0]) and t[1] == PNG_SKIP[1])
    return 1 if n == 1 else 0

runs = {}
for key, f, rc in [('all', 'sprint-2-vm-all.json', 'RC_ALL'), ('seoul', 'sprint-2-core-seoul.json', 'RC_SEOUL'),
                   ('ny', 'sprint-2-core-ny.json', 'RC_NY'), ('chrome', 'sprint-2-chrome.json', 'RC_CHROME')]:
    tests, ok = load(f'{ART}/{f}')
    runs[key] = dict(tests=tests, ok=ok, rc=int(os.environ[rc]),
                     passed=sum(1 for t in tests if t[2] == 'success' and not t[3]),
                     bad=[t for t in tests if t[2] != 'success'], skipped=sum(1 for t in tests if t[3]) - png_skip(tests), png=png_skip(tests))
def clean(r):
    return r['rc'] == 0 and r['ok'] is True and not r['bad'] and r['skipped'] == 0 and r['passed'] > 0

# A2
r = runs['all']
(P if clean(r) else F)('A2b', f"flutter test (VM) 통과 {r['passed']}, 실패 {len(r['bad'])}, 건너뜀 {r['skipped']}(허용한 PNG {r['png']}), 종료 {r['rc']}")
r = runs['chrome']
(P if clean(r) else F)('A2c', f"flutter test --platform chrome test/core 통과 {r['passed']}, 실패 {len(r['bad'])}, 건너뜀 {r['skipped']}, 종료 {r['rc']}")
sync_ok = [t for t in runs['all']['tests'] if t[0].endswith('test/tool/shared_data_sync_test.dart') and t[2] == 'success']
(P if len(sync_ok) >= 3 else F)('A4b', f"test/tool/shared_data_sync_test.dart 통과 {len(sync_ok)}개 (일치·변조·형식)")

# A5: JSON 파일·근거·케이스 수
need = ['§5.2', '§5.6', '§5.9.3', '§5.9.6', '§5.9.7', '§5.9.8', '§5.10.3', '§5.10.5', '§5.12', '§5.13.5', '§5.14.2', '§5.14.3', '§5.14.6', '§5.14.7']
files = sorted(glob.glob(ROOT + '/shared-testdata/*.json'))
docs = {os.path.basename(f): json.load(open(f, encoding='utf-8')) for f in files}
sections = {d['section'] for d in docs.values()}
missing_sec = [s for s in need if s not in sections]
prob, big, zone_bad = [], [], []
def walk_nums(v):
    if isinstance(v, bool): return
    if isinstance(v, int) and abs(v) > 2**53: big.append(v)
    elif isinstance(v, dict):
        for x in v.values(): walk_nums(x)
    elif isinstance(v, list):
        for x in v: walk_nums(x)
all_names = {k: collections.Counter(t[1] for t in runs[k]['tests'] if t[2] == 'success') for k in runs}
count_bad = []
total_cases = 0
for name, d in docs.items():
    ids = [c.get('id') for c in d['cases']]
    if len(set(ids)) != len(ids): prob.append(f'{name}: id 중복')
    for c in d['cases']:
        total_cases += 1
        if not c.get('id') or not c.get('source') or '§' not in c['source'] and 'Q' not in c['source']:
            prob.append(f"{name}:{c.get('id')} id/source")
        if 'zones' in c and 'Q38' not in c['source']:
            zone_bad.append(f"{name}:{c['id']}")
        walk_nums(c)
        title = f"{c['source']} {c['id']}"
        # 케이스가 실제로 돈 횟수: zones 없으면 두 시간대(또는 한 번만 도는 모듈은 1), zones 있으면 그 시간대에서만
        for k in ('seoul', 'ny', 'chrome'):
            hits = [(n, v) for n, v in all_names[k].items() if n.endswith(title)]
            zs = {z for n, v in hits for z in ('[Asia/Seoul]', '[America/New_York]') if z in n}
            n_hits = sum(v for n, v in hits)
            if 'zones' in c:
                want = {f'[{z}]' for z in c['zones']}
                if zs != want or n_hits != len(want): count_bad.append(f'{k}:{name}:{c["id"]} zones {sorted(zs)}')
            else:
                if not (n_hits == 2 and zs == {'[Asia/Seoul]', '[America/New_York]'}) and not (n_hits == 1 and not zs):
                    count_bad.append(f'{k}:{name}:{c["id"]} 돈 횟수 {n_hits} {sorted(zs)}')
if not missing_sec and not prob and not count_bad:
    P('A5', f"shared-testdata {len(docs)}개 파일·케이스 {total_cases}개: 요구 § 14개 모두 있음, 모든 케이스에 id·source, 케이스마다 VM(서울·뉴욕 기기 시간대)·Chrome 에서 돈 횟수가 맞음(zones 없음 = 두 시간대 한 번씩 또는 한 번만 도는 모듈 1번)")
else:
    F('A5', f"없는 § {missing_sec}, 형식 {prob[:5]}, 돈 횟수 불일치 {len(count_bad)}건 {count_bad[:5]}")

# A7: 공휴일 표 형식
h = json.load(open(ROOT + '/shared-data/holidays-kr.json', encoding='utf-8'))
hp = []
for k in ('version', 'source', 'verified', 'years', 'holidays'):
    if k not in h: hp.append(f'{k} 없음')
dates = [x['date'] for x in h.get('holidays', [])]
if dates != sorted(dates): hp.append('오름차순 아님')
if len(set(dates)) != len(dates): hp.append('중복')
for x in h.get('holidays', []):
    if not re.fullmatch(r'\d{4}-\d{2}-\d{2}', x['date']) or int(x['date'][:4]) not in h['years'] or not x.get('name') or not x.get('kind'):
        hp.append('줄 형식 ' + x['date'])
g = read(APP + '/lib/core/rules/recurrence/holidays_kr.g.dart')
gen_dates = set(re.findall(r'\b(20\d{6})\b', g))
if gen_dates != {d.replace('-', '') for d in dates}: hp.append('생성 상수와 날짜 집합이 다름')
used = sh('grep', '-rln', 'holidays_kr.g.dart', 'app/lib/core/rules', 'app/test')
src = h.get('source', '')
src_specific = bool(re.search(r'조회\s*20\d\d-\d\d-\d\d', src)) and '조회하지 않았다' not in src
if hp:
    F('A7', f"공휴일 표 형식 문제 {hp[:5]}")
else:
    P('A7a', f"holidays-kr.json 형식 맞음({len(dates)}줄, 연도 {h['years']}, verified={h['verified']}), 생성 상수의 날짜 집합과 같음, 상수를 읽는 파일 {len(used.split())}개")
    if src_specific:
        P('A7b', 'source 에 자료 이름·조회 날짜 있음')
    else:
        F('A7b', f"source 에 자료 이름과 판·조회 날짜가 없다(공식 자료를 조회하지 않은 초안이라고 적혀 있음). verified={h['verified']}, unverified 줄 {sum(1 for x in h['holidays'] if x.get('unverified'))}개 — 계약 A7 굵은 문장 미충족")

# A8·A9: 시간대 꼬리표 집계와 로컬 시각 의존 grep
def zone_tally(k):
    s = n = q = 0
    for nm, v in all_names[k].items():
        if 'Q38' in nm and ('[Asia/Seoul]' in nm or '[America/New_York]' in nm) and not ('[Asia/Seoul]' in nm and nm.replace('[Asia/Seoul]', '[America/New_York]') in all_names[k]):
            if not (('[America/New_York]' in nm) and nm.replace('[America/New_York]', '[Asia/Seoul]') in all_names[k]):
                q += v
                continue
        if '[Asia/Seoul]' in nm: s += v
        elif '[America/New_York]' in nm: n += v
    return s, n, q
tallies = {k: zone_tally(k) for k in ('seoul', 'ny', 'chrome')}
rules_src = {}
for dp, _, fs in os.walk(APP + '/lib/core/rules'):
    for f in fs:
        if f.endswith('.dart'):
            rules_src[os.path.join(dp, f)] = read(os.path.join(dp, f))
def code_only(s):
    return '\n'.join(re.sub(r'//.*$', '', l) for l in s.split('\n'))
pat = {
    'DateTime( 로컬': r'(?<![A-Za-z_.])DateTime\(', 'toLocal(': r'\.toLocal\(', 'timeZoneOffset': r'\.timeZoneOffset',
    'DateTime.parse(': r'DateTime\.parse\(', 'DateTime.now(': r'DateTime\.now\(', 'Timer(': r'(?<![A-Za-z_.])Timer\(',
    'Future.delayed(': r'Future\.delayed\(', 'dart:io': r"""['"]dart:io['"]""", 'dart:ui': r"""['"]dart:ui['"]""",
    'flutter': r"""['"]package:flutter""", 'supabase': r"""['"]package:supabase""", 'drift': r"""['"]package:drift""", 'riverpod': r"""['"]package:(flutter_)?riverpod""",
}
hits = collections.Counter()
for p, s in rules_src.items():
    c = code_only(s)
    for k, rx in pat.items():
        hits[k] += len(re.findall(rx, c))
local = sum(hits[k] for k in ('DateTime( 로컬', 'toLocal(', 'timeZoneOffset', 'DateTime.parse('))
zone_ok = all(t[0] == t[1] and t[0] > 0 for t in tallies.values())
if zone_ok and local == 0:
    P('A8', f"시간대 꼬리표별 통과 수(서울/뉴욕/Q38 전용 제외분): VM {tallies['seoul']}, VM(TZ=뉴욕) {tallies['ny']}, Chrome {tallies['chrome']} — 두 시간대 같은 수. lib/core/rules 의 로컬 시각 의존 코드 0건")
else:
    F('A8', f"꼬리표 집계 {tallies}, 로컬 시각 의존 {dict((k, v) for k, v in hits.items() if v)}")
q38 = collections.defaultdict(int)
for nm, v in all_names['seoul'].items():
    if 'Q38' in nm and '[America/New_York]' in nm:
        pass
for nm in all_names['seoul']:
    pass
mods = {'quick_date': 0, 'reminder_time': 0, 'recurrence': 0, 'agenda': 0, 'list_rules': 0}
for f, nm, res, sk in runs['seoul']['tests']:
    if 'Q38' in nm and '[America/New_York]' in nm and res == 'success':
        for m in mods:
            if f'/rules/{m}/' in f: mods[m] += 1
dst_text = {m: 0 for m in mods}
if all(v >= 1 for v in mods.values()) and not zone_bad:
    P('A9', f"서머타임 경계(Q38, [America/New_York] 전용) 통과 수 {mods}, zones 가 든 케이스의 source 에 모두 Q38")
else:
    F('A9', f"모듈별 Q38 케이스 {mods}, Q38 없는 zones 케이스 {zone_bad}")

# A10
(P if clean(runs['chrome']) and not big else F)('A10', f"Chrome 통과 {runs['chrome']['passed']}, JSON 에 2^53 넘는 수 {len(big)}개, 3000번 상한 테스트 Chrome 통과 {sum(v for n, v in all_names['chrome'].items() if '3000' in n)}개")

# A11
purity = [t for t in runs['all']['tests'] if t[0].endswith('test/architecture/rules_purity_test.dart')]
pt = read(APP + '/test/architecture/rules_purity_test.dart')
pt_has = all(x in pt for x in ['dart:io', 'Timer', 'Future', 'toLocal', 'timeZoneOffset', 'DateTime', 'parse'])
impure = sum(hits[k] for k in ('DateTime.now(', 'Timer(', 'Future.delayed(', 'dart:io', 'dart:ui', 'flutter', 'supabase', 'drift', 'riverpod'))
g_in = (APP + '/lib/core/rules/recurrence/holidays_kr.g.dart') in rules_src
fake = sh('grep', '-rlE', 'FakeClock|FakeScheduler', 'app/test/core')
if purity and all(t[2] == 'success' for t in purity) and impure == 0 and pt_has and g_in:
    P('A11', f"rules_purity_test {len(purity)}개 통과, lib/core/rules({len(rules_src)}개 파일, holidays_kr.g.dart 포함)에 금지 가져오기·DateTime.now(·Timer(·Future.delayed( 0건, 순수성 테스트가 새 금지 항목을 검사, FakeClock/FakeScheduler 를 쓰는 규칙 테스트 {len(fake.split())}개")
else:
    F('A11', f"순수성 테스트 {[(t[1][:40], t[2]) for t in purity][:3]}, 불순 {impure} {dict((k, v) for k, v in hits.items() if v)}, 금지 항목 검사 {pt_has}")

# A12
clock = set(os.listdir(APP + '/lib/core/clock'))
tzs = read(APP + '/lib/core/clock/time_zones.dart') if 'time_zones.dart' in clock else ''
# 5A 를 합친 뒤 갱신(계약 sprint-5A.md 1장 「`TimeZones` 구현 … 앱 시간대로」, 결정 ④, Q92·Q126): 스프린트 2 때는 화면·데이터가 시간대 보조를 쓰면 안 됐고, 5A 가 그것을 쓴다.
#   옛 조건은 스프린트 2 의 끝(END)에서 그대로 보고, 지금 나무에서는 5A 가 정한 경계를 본다: 시간대 데이터는 core/clock/time_zone_database.dart 한 곳에서만 가져오고,
#   기기 시간대 이름은 lib/platform/time_zone/ 에서만 읽는다.
uses = sh('git', 'grep', '-lE', 'time_zone_database|time_zones\\.dart', END, '--', 'app/lib/app', 'app/lib/data', 'app/lib/features', 'app/lib/platform', 'app/lib/dev')
tz_data = sorted(sh('grep', '-rlE', 'package:timezone/(data/|browser|standalone)', 'app/lib').split())
tz_read = sorted(f for f in sh('grep', '-rlE', 'resolvedOptions|timeZoneChannel|setLocalLocation|\\btz\\.local\\b|package:flutter_timezone', 'app/lib').split() if not f.startswith('app/lib/platform/time_zone/'))
tz_reader = sh('grep', '-rl', 'readDeviceTimeZoneName', 'app/lib/platform/time_zone').split()
tz_ok = tz_data == ['app/lib/core/clock/time_zone_database.dart'] and not tz_read and len(tz_reader) >= 2
clock_diff = sh('git', 'diff', f'{BASE}..{END}', '--', 'app/lib/core/clock/clock.dart', 'app/lib/core/clock/scheduler.dart')
removed = [l for l in clock_diff.split('\n') if l.startswith('-') and not l.startswith('---') and not re.match(r'-\s*//', l)]
sched = [t for t in runs['all']['tests'] if '/test/core/clock/' in t[0] or '/test/data/sync/' in t[0]]
ok12 = ('appZone' in tzs or 'app' in tzs) and 'device' in tzs and 'Fake' in tzs and not uses.strip() and tz_ok and not removed and sched and all(t[2] == 'success' for t in sched)
(P if ok12 else F)('A12', f"core/clock: {sorted(clock)}, 앱·기기 시간대 인터페이스+가짜 구현, clock.dart·scheduler.dart 에서 지워진 코드 줄 {len(removed)}, 스프린트 2 의 끝에서 app·data·features·platform·dev 가 시간대 보조를 가져오는 곳 {len(uses.split())}, 지금 시간대 데이터를 가져오는 곳 {tz_data}, platform/time_zone 밖에서 기기 시간대를 읽는 곳 {tz_read}, clock·sync 테스트 {len(sched)}개 통과")

# A13: 00 §10 표 ↔ policies 머리 주석
doc = read(ROOT + '/docs/00-shared-backend.md')
sec = doc.split('\n## 10. ')[1].split('\n## 11. ')[0]
rows = [l for l in sec.split('\n') if l.startswith('| ') and not l.startswith('| 무엇') and not l.startswith('|---')]
pol = read(APP + '/lib/core/rules/policies/policies.dart')
head = pol.split('\nlibrary;')[0]
mapped = re.findall(r'^/// (\d+)\. (.*?) → (.*)$', head, re.M)
consts = set(re.findall(r'^(?:const|final)\s+[\w<>, ?]+\s+(\w+)\s*=', pol, re.M)) | set(re.findall(r'^enum\s+(\w+)', pol, re.M))
miss_names = []
for num, what, rhs in mapped:
    for nm in re.findall(r"\[([A-Za-z]\w*)\]", rhs):
        if nm not in consts: miss_names.append(nm)
# 표 줄의 첫 낱말이 대응 줄에 순서대로 있는지
order_bad = []
for i, row in enumerate(rows):
    first = re.sub(r'[`"“”]', '', row.split('|')[1]).strip()
    key = re.split(r'[ ,(]', first)[0]
    if i >= len(mapped) or key not in re.sub(r'[`"“”「」]', '', mapped[i][1]):
        order_bad.append(f'{i + 1}:{key}')
# 상수마다 바로 위 주석
blocks = re.findall(r'((?:^///.*\n)+)^(?:const|final)\s+[\w<>, ?]+\s+(\w+)\s*=', pol, re.M)
no_sec = [n for c, n in blocks if '§' not in c]
no_tag = [n for c, n in blocks if not re.search(r'추정|미확인|확인 필요|새로 정함|바뀔 수 있음|명세 「예」|\[확인', c)]
undocumented = sorted(consts - {n for c, n in blocks} - set(re.findall(r'^enum\s+(\w+)', pol, re.M)))
if len(rows) == len(mapped) and not miss_names and not order_bad and not no_sec and not no_tag and not undocumented:
    P('A13', f"00 §10 표 {len(rows)}줄 = 머리 주석 대응 {len(mapped)}줄(순서·첫 낱말 일치), 대응 표의 상수 이름이 모두 파일에 있음, 상수 {len(blocks)}개 모두 위 주석에 §·표시")
else:
    F('A13', f"표 {len(rows)}줄 / 대응 {len(mapped)}줄, 없는 이름 {miss_names[:5]}, 순서 불일치 {order_bad[:5]}, § 없는 주석 {no_sec[:5]}, 표시 없는 주석 {no_tag[:5]}, 주석 없는 상수 {undocumented[:5]}")

# A14: 기존 상수 불변
old = sh('git', 'show', f'{BASE}:app/lib/core/rules/policies/policies.dart')
names = ['validateTitleBeforeSave', 'autosaveSavesValueAtRunTime', 'quickInputBlockBlankTitle', 'occurrenceExpandDaysBefore', 'occurrenceExpandDaysAfter',
         'monthGridTrialDays', 'focusDurationMaxMinutes', 'focusRecordAddWithinDays', 'pullOverlapMs', 'signalCollectMs', 'pullPageSize', 'syncRetryIntervalMs']
def decl(s, n):
    m = re.search(r'^(const [^\n]*\b' + n + r'\s*=[^;]*;)', s, re.M)
    return m.group(1) if m else None
changed = [n for n in names if decl(old, n) is None or decl(old, n) != decl(pol, n)]
(P if not changed else F)('A14', f"기존 정책 상수 {len(names)}개의 선언 줄(이름·타입·값)이 {BASE} 와 같음" if not changed else f"바뀐 상수 {changed}")

# A39: 테스트 이름의 §
core_tests = [t for t in runs['all']['tests'] if any(x in t[0] for x in ('/test/core/', '/test/tool/', '/test/architecture/'))]
no_sec_tests = sorted({t[1] for t in core_tests if '§' not in t[1]})
q_only = sorted({t[1] for t in core_tests if re.search(r'Q\d+', t[1]) and '§' not in t[1]})
want_files = ['autosave/autosave_controller_test', 'quick_date/quick_date_test', 'quick_date/smart_time_test', 'quick_date/postpone_label_test',
    'recurrence/rule_format_test', 'recurrence/custom_rule_test', 'recurrence/preset_test', 'recurrence/end_date_test', 'recurrence/normalize_test',
    'recurrence/occurrences_test', 'recurrence/occurrences_diff_test', 'recurrence/rebuild_rule_test', 'recurrence/complete_test', 'recurrence/past_cycles_test',
    'edit_scope/edit_scope_decide_test', 'edit_scope/edit_scope_result_test', 'reminder_time/reminder_at_test', 'reminder_time/reminder_options_test',
    'list_rules/editable_test', 'list_rules/depth_test', 'list_rules/smart_lists_test', 'list_rules/checklist_progress_test', 'list_rules/limits_test',
    'list_rules/menu_test', 'list_rules/sort_group_test', 'list_rules/list_kind_test', 'list_rules/completed_paging_test', 'agenda/agenda_filter_test',
    'time_grid/position_test', 'time_grid/layout_test', 'focus/pomodoro_transition_test', 'focus/end_types_test', 'focus/end_alert_test',
    'focus/focus_settings_test', 'focus/pomodoro_save_test', 'focus/stopwatch_test', 'policies/policies_test']
ran_files = {t[0] for t in core_tests if t[2] == 'success'}
missing_files = [w for w in want_files if not any(f.endswith(f'/rules/{w}.dart') for f in ran_files)]
if not any(f.endswith('/test/core/errors/error_codes_test.dart') for f in ran_files): missing_files.append('errors/error_codes_test')
if not no_sec_tests and not missing_files:
    P('A39', f"test/core·tool·architecture 의 테스트 {len(core_tests)}개 이름에 모두 §, 열린 질문 이름만 있고 § 없는 것 {len(q_only)}개, 추적 표의 모듈 테스트 파일 {len(want_files) + 1}개가 모두 돌았음")
else:
    F('A39', f"§ 없는 이름 {len(no_sec_tests)}개 {no_sec_tests[:5]}, 돌지 않은 파일 {missing_files}")

# A41: 절차
oq = read(ROOT + '/docs/open-questions.md')
q_missing = [f'Q{i}' for i in range(37, 59) if not re.search(rf'\bQ{i}\b', oq)]
subjects = [s for s in sh('git', 'log', '--no-merges', '--format=%h %s', f'{BASE}..{END}').split('\n') if s]
bad_subj = []
for s in subjects:
    h_, subj = s.split(' ', 1)
    if h_.startswith('8e67637'[:7]): continue
    if not re.match(r'^(feat|fix|docs|test|refactor|style|chore|build|ci|perf)\((2|spec|harness)\): \S', subj) or re.search(r'\d+\s*(개|건|줄)', subj):
        bad_subj.append(s)
prog = read(ROOT + '/harness/progress.md')
if not q_missing and not bad_subj and '스프린트 2 구현' in prog:
    P('A41', f"open-questions 에 Q37~Q58 모두 있음, 커밋 {len(subjects)}개 제목이 Conventional Commits 형식(개수 숫자 없음), progress.md 에 스프린트 2 기록")
else:
    F('A41', f"없는 질문 {q_missing}, 형식 밖 커밋 {bad_subj[:5]}")

# A42: 패키지·비밀값
pub_old = sh('git', 'show', f'{BASE}:app/pubspec.yaml'); pub = read(APP + '/pubspec.yaml')
def deps(s, key):
    m = re.search(rf'^{key}:\n((?:[ \t]+.*\n|\n)*)', s, re.M)
    return set(re.findall(r'^  (\w+):', m.group(1), re.M)) if m else set()
dep_added = deps(pub, 'dependencies') - deps(pub_old, 'dependencies')
dev_added = deps(pub, 'dev_dependencies') - deps(pub_old, 'dev_dependencies')
forbidden = (deps(pub, 'dependencies') | deps(pub, 'dev_dependencies')) & {'go_router', 'uuid', 'freezed', 'json_serializable'}
intl_direct = 'intl' in deps(pub, 'dependencies') | deps(pub, 'dev_dependencies')
diff = sh('git', 'diff', f'{BASE}..{END}')
added = '\n'.join(l for l in diff.split('\n') if l.startswith('+'))
secrets = len(re.findall(r'eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}|sb_secret_|service_role\s*[:=]|SUPABASE_DB_PASSWORD\s*=\s*\S', added))
msg_secrets = len(re.findall(r'eyJ[A-Za-z0-9_-]{20,}|sb_secret_', sh('git', 'log', '--format=%B', f'{BASE}..{END}')))
new_env = [l for l in sh('git', 'diff', '--name-only', '--diff-filter=A', f'{BASE}..{END}').split('\n') if re.search(r'(^|/)\.env', l)]
# 스프린트 3B 검수에서 갱신: dependencies 에 connectivity_plus, dev_dependencies 에 integration_test 허용(3B 계약 「회귀 확인」 2).
# 스프린트 3C 검수에서 갱신: dependencies 에 workmanager 하나만 더 허용(3C 계약 단계 2·「회귀 확인」). dev 는 그대로.
# 스프린트 4B-3 검수에서 갱신: dependencies 에 file_picker·url_launcher(CLAUDE.md §8 허락 줄, 4B-3 계약 10.1).
# 5A 를 합친 뒤 갱신: dependencies 에 flutter_localizations 하나만 더(CLAUDE.md §8 2026-12-24 허락).
if dep_added <= {'connectivity_plus', 'workmanager', 'file_picker', 'url_launcher', 'flutter_localizations'} and dev_added <= {'rrule', 'integration_test'} and not forbidden and not intl_direct and secrets == 0 and msg_secrets == 0 and not new_env:
    P('A42', f"dependencies 추가 {sorted(dep_added)}(허용: connectivity_plus·workmanager·file_picker·url_launcher·flutter_localizations), dev_dependencies 추가 {sorted(dev_added)}, go_router·uuid·intl(직접)·freezed 없음, 추가된 줄·커밋 메시지에 키 모양 0건, 새 .env 파일 0")
else:
    F('A42', f"dependencies 추가 {sorted(dep_added)}, dev 추가 {sorted(dev_added)}, 금지 {sorted(forbidden)}, intl 직접 {intl_direct}, 비밀값 모양 {secrets}/{msg_secrets}, 새 env {new_env}")

# A43
s, n = runs['seoul'], runs['ny']
if clean(s) and clean(n) and s['passed'] == n['passed'] and s['skipped'] == n['skipped']:
    P('A43', f"TZ=America/New_York flutter test test/core 통과 {n['passed']} = TZ=Asia/Seoul {s['passed']}, 건너뜀 {n['skipped']}/{s['skipped']} (TZ 가 먹는지는 평가자가 따로 확인)")
else:
    F('A43', f"서울 {s['passed']}(실패 {len(s['bad'])}, 종료 {s['rc']}) / 뉴욕 {n['passed']}(실패 {len(n['bad'])}, 종료 {n['rc']}), 실패 예 {[t[1][:80] for t in n['bad'][:3]]}")

sys.exit(1 if failed else 0)
PY
[ $? -eq 0 ] || failed=1

exit $failed
