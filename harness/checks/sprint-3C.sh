#!/usr/bin/env bash
# 스프린트 3C (안드로이드 주기 동기화, ITEM-109) 정적·단위·범위 검사 — 평가자 작성.
# 계약 harness/contracts/sprint-3C.md 「검증 기준」 B1~B12·B22~B24 의 자동 부분과 「공통 약속」의 로그 줄(LOG).
# 기기·서버에 닿지 않는다(안드로이드 기준 B13~B19 는 sprint-3C-android.sh). 비밀값·계정 값을 출력하지 않는다(일치 수만).
# 비교 범위는 고정한다: BASE(계약 제안 때 HEAD) ~ END(생성자의 마지막 3C 커밋). 그 뒤 평가자 커밋이 섞이지 않게.
# 빌드를 건너뛰려면 SPRINT3C_SKIP_BUILD=1 (그때 B4·B6 의 빌드 부분은 FAIL 이 아니라 「건너뜀」으로 적고 B4·B6 은 FAIL 로 낸다).
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"

BASE=21a9790
# 2회차(2026-12-06): END 를 생성자의 마지막 3C 커밋으로 옮겼다. 범위 안의 평가자 커밋(1baf1ce·a58c41e)과 사람 커밋(ee244e4, android-login.sh)은
# 바뀐 경로·커밋 제목 검사에서 뺀다(EXCLUDE). 1회차 END 는 654da79.
# 3회차(2026-12-06): END 를 8670139 로, 평가자 2회차 커밋 42a2056·5421c80 도 뺀다. 2회차 END 는 2346965.
# 4회차(2026-12-07): END 를 생성자의 마지막 3C 커밋 7146b9a(문서만, 앱 코드는 8670139 이후 변경 0)로, 평가자 3회차 커밋 680a808·8ab6af7 과
# 사람 커밋 d4f2ff4(criteria.md) 도 뺀다. 3회차 END 는 8670139.
END=7146b9a
EXCLUDE="1baf1ce a58c41e ee244e4 42a2056 5421c80 680a808 8ab6af7 d4f2ff4"

cd "$APP" || exit 1
flutter analyze >"$ART/sprint-3C-analyze.log" 2>&1; rc_an=$?
flutter test --reporter json >"$ART/sprint-3C-vm.json" 2>"$ART/sprint-3C-vm.err"; rc_vm=$?
# 2회차: 스텁 테스트(B11)도 Chrome 에서 돈다(그 파일 머리말). 계약 B6 의 「다른 파일을 더하면」 갈래.
CHROME_FILES="test/core test/data/sync/background_pull_test.dart test/data/sync/pull_only_test.dart test/data/sync/session_link_test.dart test/platform/background_sync/background_sync_test.dart test/platform/background_sync/background_sync_stub_test.dart"
# shellcheck disable=SC2086
flutter test --platform chrome --reporter json $CHROME_FILES >"$ART/sprint-3C-chrome.json" 2>"$ART/sprint-3C-chrome.err"; rc_ch=$?
TZ=Asia/Seoul flutter test --reporter json test/core >"$ART/sprint-3C-core-seoul.json" 2>"$ART/sprint-3C-core-seoul.err"; rc_cs=$?
TZ=America/New_York flutter test --reporter json test/core >"$ART/sprint-3C-core-ny.json" 2>"$ART/sprint-3C-core-ny.err"; rc_ny=$?
if [ "${SPRINT3C_SKIP_BUILD:-0}" = 1 ]; then
  rc_apk=skip; rc_web=skip
else
  flutter build apk --debug --dart-define-from-file=.env.test >"$ART/sprint-3C-apk.log" 2>&1; rc_apk=$?
  flutter build web --dart-define-from-file=.env.test >"$ART/sprint-3C-web.log" 2>&1; rc_web=$?
fi
cd "$ROOT" || exit 1

EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
EMAIL2="$(env_value "$ROOT/.env.test" TEST_EMAIL_2)" PASSWORD2="$(env_value "$ROOT/.env.test" TEST_PASSWORD_2)" \
DBPW="$(env_value "$ROOT/.env.test" SUPABASE_DB_PASSWORD)" \
python3 -I - "$ROOT" "$ART" "$BASE" "$END" "$EXCLUDE" "$rc_an" "$rc_vm" "$rc_ch" "$rc_cs" "$rc_ny" "$rc_apk" "$rc_web" <<'PY'
import base64, json, os, re, subprocess, sys, zipfile
ROOT, ART, BASE, END, EXCLUDE = sys.argv[1:6]
EXCLUDE = EXCLUDE.split()
rc_an, rc_vm, rc_ch, rc_cs, rc_ny, rc_apk, rc_web = sys.argv[6:13]
vals = [v for v in (os.environ.get(k, '') for k in ('EMAIL', 'PASSWORD', 'EMAIL2', 'PASSWORD2', 'DBPW')) if len(v) >= 4]
for k in ('EMAIL', 'PASSWORD', 'EMAIL2', 'PASSWORD2', 'DBPW'):
    os.environ.pop(k, None)
APP = os.path.join(ROOT, 'app')
failed = False
def line(ok, cid, msg):
    global failed
    if not ok: failed = True
    print(f"{'PASS' if ok else 'FAIL'} {cid} {msg}", flush=True)
sh = lambda *a: subprocess.run(a, cwd=ROOT, capture_output=True, text=True, errors='replace').stdout
read = lambda p: open(os.path.join(ROOT, p), encoding='utf-8', errors='replace').read()
def lib_files(sub):
    d = os.path.join(APP, 'lib', sub)
    if os.path.isfile(d): return [d]
    return [os.path.join(r, f) for r, _, fs in os.walk(d) for f in fs if f.endswith('.dart')]
rel = lambda p: os.path.relpath(p, ROOT)

# ── B1: 바뀐 경로 ──────────────────────────────────────────────────────────────────────────────────
own = [c for c in sh('git', 'rev-list', f'{BASE}..{END}').split() if not any(c.startswith(x) for x in EXCLUDE)]
changed = sorted({f for c in own for f in sh('git', 'show', '--name-only', '--format=', c).splitlines() if f})
MANIFEST = 'app/android/app/src/main/AndroidManifest.xml'
def allowed(p):
    if p == MANIFEST or re.search(r'\.(kt|java)$', p): return False
    if re.match(r'app/lib/(app|data|platform)/', p): return True
    return p in ('app/lib/main.dart', 'app/lib/core/rules/policies/policies.dart', 'app/pubspec.yaml', 'app/pubspec.lock',
                 'docs/open-questions.md', 'harness/progress.md', 'harness/contracts/sprint-3C.md') \
        or p.startswith('app/test/') or p.startswith('app/android/')
bad = [p for p in changed if not allowed(p)]
forbidden_touch = [p for p in changed if re.match(r'(supabase/|app/web/|app/lib/dev/|app/lib/features/|app/tool/|app/integration_test/|app/lib/core/rules/)', p)
                   and p != 'app/lib/core/rules/policies/policies.dart'] + \
                  [p for p in changed if p in (MANIFEST, 'harness/features.json', 'harness/criteria.md', 'harness/sync-contract.md', 'CLAUDE.md')]
kt = [p for p in changed if re.search(r'\.(kt|java)$', p)]
line(not bad and not forbidden_touch and not kt, 'B1',
     f"{BASE}..{END} 바뀐 파일 {len(changed)}개 모두 허용 경로, 금지 경로(supabase·web·lib/dev·features·core/rules(policies 밖)·tool·integration_test·소스 매니페스트·features.json·criteria·sync-contract·CLAUDE.md) 0, Kotlin·Java 0"
     if not bad and not forbidden_touch and not kt else f"허용 밖 {bad[:6]}, 금지 경로 {forbidden_touch[:6]}, Kotlin·Java {kt}")

# ── B2: 패키지·락·계정 값·키·app/build·apk ────────────────────────────────────────────────────────
def deps(s, key):
    m = re.search(rf'^{key}:\n((?:[ \t]+.*\n|\n)*)', s, re.M)
    return set(re.findall(r'^  (\w+):', m.group(1), re.M)) if m else set()
pub_old, pub_new = sh('git', 'show', f'{BASE}:app/pubspec.yaml'), sh('git', 'show', f'{END}:app/pubspec.yaml')
da = deps(pub_new, 'dependencies') - deps(pub_old, 'dependencies')
dd = deps(pub_new, 'dev_dependencies') - deps(pub_old, 'dev_dependencies')
gone = (deps(pub_old, 'dependencies') | deps(pub_old, 'dev_dependencies')) - (deps(pub_new, 'dependencies') | deps(pub_new, 'dev_dependencies'))
allp = deps(pub_new, 'dependencies') | deps(pub_new, 'dev_dependencies')
forb = allp & {'go_router', 'uuid', 'web', 'freezed', 'json_serializable', 'riverpod_generator', 'intl', 'shared_preferences'}
sp_import = [rel(f) for f in lib_files('') if 'package:shared_preferences' in open(f, encoding='utf-8').read()]
def lockv(s):
    out, cur = {}, None
    for l in s.splitlines():
        m = re.match(r'^  ([a-z0-9_]+):$', l)
        if m: cur = m.group(1)
        m = re.match(r'^    version: "(.*)"$', l)
        if m and cur: out[cur] = m.group(1)
    return out
lo, ln = lockv(sh('git', 'show', f'{BASE}:app/pubspec.lock')), lockv(sh('git', 'show', f'{END}:app/pubspec.lock'))
lock_changed = [k for k in lo if ln.get(k) != lo[k]]
lock_new = sorted(set(ln) - set(lo))
lock_new_bad = [k for k in lock_new if not re.match(r'^workmanager(_[a-z_]+)?$', k)]
prog = read('harness/progress.md')
# 2회차: 3C 기록이 위(최신)에 더해지므로 「## 기록」 부터 3C 계약 제안 절 앞까지를 3C 절로 본다.
prog3c = prog[prog.find('## 기록'):prog.find('### 2026-12-04 스프린트 3C 계약 제안')]
ver_recorded = [k for k in lock_new if re.search(re.escape(k) + r'[`\s]*[ (:=@]*\^?' + re.escape(ln[k]), prog)]
# 계정 값: HEAD 의 커밋된 파일, BASE..HEAD 커밋 메시지·패치 (일치 수만)
files = [f for f in sh('git', 'ls-files', '-z').split('\0') if f]
hit_files = 0
for f in files:
    blob = subprocess.run(['git', 'show', f'HEAD:{f}'], cwd=ROOT, capture_output=True).stdout.decode('utf-8', 'replace')
    if any(v in blob for v in vals): hit_files += 1
log = sh('git', 'log', '-p', '--format=%B', f'{BASE}..HEAD')
hit_log = sum(1 for l in log.splitlines() if any(v in l for v in vals))
added = '\n'.join(l for l in log.splitlines() if l.startswith('+'))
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
keys = key_hits(added)
new_env = [l for l in sh('git', 'diff', '--name-only', '--diff-filter=A', f'{BASE}..HEAD').splitlines() if re.search(r'(^|/)\.env', l)]
disk_env = [n for d in (ROOT, APP) for n in os.listdir(d) if n.startswith('.env') and n not in ('.env', '.env.test', '.env.example')]
build_tracked = len([l for l in sh('git', 'ls-files', 'app/build', 'app/.dart_tool').splitlines() if l])
apk = os.path.join(APP, 'build/app/outputs/flutter-apk/app-debug.apk')
apk_hits, apk_note = None, '없음'
if os.path.isfile(apk) and rc_apk == '0':
    apk_hits = 0
    with zipfile.ZipFile(apk) as z:
        for n in z.namelist():
            b = z.read(n)
            if any(v.encode() in b or v.encode('utf-16-le') in b for v in vals): apk_hits += 1
    apk_note = f'항목 일치 {apk_hits}'
ok2 = (da == {'workmanager'} and not dd and not gone and not forb and not sp_import and not lock_changed and not lock_new_bad
       and len(vals) >= 2 and hit_files == 0 and hit_log == 0 and keys == 0 and not new_env and not disk_env and build_tracked == 0
       and apk_hits == 0 and len(ver_recorded) == len(lock_new))
line(ok2, 'B2', f"dependencies +{sorted(da)} dev +{sorted(dd)} 빠짐 {sorted(gone)}, 금지(shared_preferences 직접 포함) {sorted(forb)}, lib 의 shared_preferences 가져오기 {len(sp_import)}, "
     f"BASE 락 {len(lo)}개 중 버전 바뀜 {lock_changed[:4]}, 새 락 이름 {lock_new}(허용 밖 {lock_new_bad}), progress 에 이름+버전이 적힌 새 락 항목 {len(ver_recorded)}/{len(lock_new)}; "
     f"계정 값 {len(vals)}개 일치: 커밋 파일 {hit_files}·메시지·패치 줄 {hit_log}, 키 모양 {keys}, 새 .env {len(new_env)}/{len(disk_env)}, git 의 app/build·.dart_tool {build_tracked}, 평가자 apk {apk_note}")

# ── B3: 서버 불변 ─────────────────────────────────────────────────────────────────────────────────
sup = [l for l in sh('git', 'diff', '--name-only', f'{BASE}..{END}', '--', 'supabase/').splitlines() if l]
base_t = int(sh('git', 'show', '-s', '--format=%ct', BASE).strip())
db_logs = [n for n in os.listdir(ART) if re.search(r'db-(push|test)', n) and os.path.getmtime(os.path.join(ART, n)) > base_t]
msgs_db = [l for l in sh('git', 'log', '--format=%B', f'{BASE}..{END}').splitlines() if re.search(r'db-(push-test|test-remote)\.sh', l) and not re.search(r'(않|쓰지|안 )', l)]
line(not sup and not db_logs and not msgs_db, 'B3', f"supabase/ 변경 {len(sup)}, BASE 이후 db-push/db-test 로그 {db_logs}, 커밋 메시지의 db-*.sh 실행 언급 {len(msgs_db)}")

# ── B4: 플랫폼 분리 ───────────────────────────────────────────────────────────────────────────────
ANDROID_DIR = os.path.join(APP, 'lib/platform/background_sync/android') + os.sep
imp_bad = []
for f in lib_files(''):
    s = open(f, encoding='utf-8').read()
    if re.search(r"^import 'package:workmanager|^import 'dart:isolate'|IsolateNameServer", s, re.M) and not f.startswith(ANDROID_DIR):
        imp_bad.append(rel(f))
dfa = []
for sub in ('data', 'features', 'app'):
    for f in lib_files(sub):
        s = open(f, encoding='utf-8').read()
        if re.search(r"dart:io|kIsWeb|defaultTargetPlatform|package:workmanager|IsolateNameServer", s): dfa.append(rel(f))
bs = read('app/lib/platform/background_sync/background_sync.dart')
cond = "if (dart.library.io) 'android/background_sync_android.dart'" in bs and "background_sync_stub.dart" in bs
stub = read('app/lib/platform/background_sync/background_sync_stub.dart')
stub_imports = re.findall(r"^import '([^']+)'", stub, re.M)
stub_ok = stub_imports == ['background_sync_api.dart']
reg = read('app/lib/platform/background_sync/periodic_registration.dart')
reg_pure = not re.search(r"^import '(package:(workmanager|flutter|supabase)|dart:(isolate|io|ui))", reg, re.M)
js = os.path.join(APP, 'build/web/main.dart.js')
if rc_web == '0' and os.path.isfile(js):
    jss = open(js, encoding='utf-8', errors='replace').read()
    n_pp, n_ms = jss.count('sync-periodic-pull'), jss.count('sync-main-session')
else:
    n_pp = n_ms = None
ok4 = not imp_bad and not dfa and cond and stub_ok and reg_pure and rc_web == '0' and n_pp == 0
line(ok4, 'B4', f"workmanager·dart:isolate·IsolateNameServer 를 쓰는 android/ 밖 파일 {imp_bad}, lib/data·features·app 의 dart:io·kIsWeb·defaultTargetPlatform·workmanager·IsolateNameServer {dfa}, "
     f"조건부 내보내기 {cond}, 스텁 가져오기 {stub_imports}, 등록 규칙 파일 순수 {reg_pure}, flutter build web {rc_web}, main.dart.js 의 sync-periodic-pull {n_pp}(기록: sync-main-session {n_ms})")

# ── B5: 정책 값 ───────────────────────────────────────────────────────────────────────────────────
pd = sh('git', 'diff', '-U0', f'{BASE}..{END}', '--', 'app/lib/core/rules/policies/policies.dart').splitlines()
pa = [l[1:] for l in pd if l.startswith('+') and not l.startswith('+++')]
pr = [l for l in pd if l.startswith('-') and not l.startswith('---')]
code_lines = [l.strip() for l in pa if l.strip() and not l.strip().startswith('//')]
want = ['const int periodicPullIntervalMs = 900000;', 'const int sqliteBusyTimeoutMs = 5000;']
pol = read('app/lib/core/rules/policies/policies.dart').splitlines()
def comment_above(name):
    for i, l in enumerate(pol):
        if name in l and l.strip().startswith('const'):
            return pol[i - 1] if i else ''
    return ''
c1, c2 = comment_above('periodicPullIntervalMs'), comment_above('sqliteBusyTimeoutMs')
com_ok = all(('(새로 정함)' in c and '§' in c) for c in (c1, c2)) and 'Q65 (1)' in c1 and 'Q71' in c2
lit = []
for sub in ('data', 'platform', 'app', 'features', 'main.dart'):
    for f in lib_files(sub):
        for i, l in enumerate(open(f, encoding='utf-8'), 1):
            s = l.split('//')[0]
            if re.search(r'(?<![\d.])(900000|5000)(?![\d])|minutes:\s*15\b', s): lit.append(f'{rel(f)}:{i}')
clk = []
for f in lib_files('data/sync'):
    for i, l in enumerate(open(f, encoding='utf-8'), 1):
        s = l.split('//')[0]
        if re.search(r'DateTime\.now|\bTimer\(|Timer\.periodic|Future\.delayed|\bsleep\(|\.timeout\(', s): clk.append(f'{rel(f)}:{i}')
uses = [rel(f) for f in lib_files('platform') if 'periodicPullIntervalMs' in open(f, encoding='utf-8').read()]
ok5 = sorted(code_lines) == sorted(want) and not pr and com_ok and not lit and not clk and uses
line(ok5, 'B5', f"policies.dart 추가 코드 줄 {code_lines}, 지운 줄 {len(pr)}, 바로 위 주석 (새로 정함)·§·Q65 (1)/Q71 {com_ok}, lib/data·platform·app·features·main.dart 의 900000·5000·minutes: 15 {lit}, "
     f"lib/data/sync 의 시계·타이머 직접 호출 {clk}, 간격 상수 사용 {uses}")

# ── 단위 결과 읽기 ────────────────────────────────────────────────────────────────────────────────
def load(p):
    tests, done, suites = {}, {}, {}
    for l in open(os.path.join(ART, p), encoding='utf-8', errors='replace'):
        try: e = json.loads(l)
        except Exception: continue
        if not isinstance(e, dict): continue
        t = e.get('type')
        if t == 'suite': suites[e['suite']['id']] = e['suite'].get('path') or ''
        elif t == 'testStart':
            tt = e['test']
            if tt.get('url') is None and tt['name'].startswith('loading '): continue
            tests[tt['id']] = (tt['name'], suites.get(tt.get('suiteID'), ''))
        elif t == 'testDone':
            done[e['testID']] = (e.get('result'), e.get('skipped'), e.get('hidden'))
    vis = {i: v for i, v in tests.items() if i in done and not done[i][2]}
    ok = [i for i in vis if done[i][0] == 'success' and not done[i][1]]
    sk = [i for i in vis if done[i][1]]
    bad_ = [i for i in vis if done[i][0] != 'success']
    return vis, ok, sk, bad_
vm, vm_ok, vm_sk, vm_bad = load('sprint-3C-vm.json')
ch, ch_ok, ch_sk, ch_bad = load('sprint-3C-chrome.json')
cs, cs_ok, cs_sk, cs_bad = load('sprint-3C-core-seoul.json')
ny, ny_ok, ny_sk, ny_bad = load('sprint-3C-core-ny.json')
# 건너뛴 시험 가운데 이것 하나만 세지 않는다(사람 결정 2026-12-27, sprint-5A.checks-updated.md 7장). 파일과 이름이 둘 다 같고 하나뿐일 때만.
PNG_SKIP = ('/app/test/screens/sprint5_screen_png_test.dart', '§5.6·§5.10 화면 PNG 는 SCREEN_PNG_DIR 를 준 때만 만든다')
png = [i for i in vm_sk if i not in vm_bad and vm[i][1].endswith(PNG_SKIP[0]) and vm[i][0] == PNG_SKIP[1]]
png = png if len(png) == 1 else []
vm_sk = [i for i in vm_sk if i not in png]
no_sec = [vm[i][0] for i in vm if '§' not in vm[i][0]]
ch_files = sorted({os.path.relpath(v[1], APP) if v[1].startswith('/') else v[1] for v in ch.values()} - {''})
analyze_ok = 'No issues found' in open(os.path.join(ART, 'sprint-3C-analyze.log'), encoding='utf-8', errors='replace').read()
bs_test = read('app/test/platform/background_sync/background_sync_test.dart')
bs_test_imp = re.findall(r"^import '([^']+)'", bs_test, re.M)
bs_test_pure = not any('android/' in i or 'workmanager' in i or i == 'dart:isolate' for i in bs_test_imp)
ok6 = (analyze_ok and rc_an == '0' and rc_vm == '0' and len(vm_ok) == len(vm) - len(png) > 0 and not vm_sk and not no_sec
       and rc_ch == '0' and len(ch_ok) == len(ch) > 0 and not ch_sk and rc_cs == '0' and rc_ny == '0' and len(cs_ok) == len(cs) == len(ny_ok) == len(ny) > 0
       and bs_test_pure and rc_apk == '0' and rc_web == '0')
line(ok6, 'B6', f"analyze {'이슈 0' if analyze_ok else '이슈 있음'}(rc {rc_an}), VM {len(vm_ok)}/{len(vm)} 통과·건너뜀 {len(vm_sk)}(허용한 PNG {len(png)})·이름에 § 없음 {len(no_sec)}, "
     f"Chrome(test/core + 3C 순수 4파일) {len(ch_ok)}/{len(ch)} 건너뜀 {len(ch_sk)} rc {rc_ch}, test/core 서울 {len(cs_ok)}/{len(cs)}·뉴욕 {len(ny_ok)}/{len(ny)}, "
     f"background_sync_test 가져오기 순수 {bs_test_pure}, apk {rc_apk}, web {rc_web}" + (f" — 실패 {[vm[i][0][:80] for i in vm_bad][:3]}" if vm_bad else '') + (f" — § 없음 {no_sec[:3]}" if no_sec else ''))

# ── B7: 소스 매니페스트 불변 + 병합 결과 기록 ─────────────────────────────────────────────────────────
man_diff = sh('git', 'diff', f'{BASE}..{END}', '--', MANIFEST).strip()
merged = None
for r_, _, fs in os.walk(os.path.join(APP, 'build/app/intermediates/merged_manifest')):
    for f in fs:
        if f == 'AndroidManifest.xml' and 'debug' in r_: merged = os.path.join(r_, f)
merged_new = []
if merged:
    m = open(merged, encoding='utf-8').read()
    for name in ('android.permission.FOREGROUND_SERVICE_SHORT_SERVICE', 'androidx.work.impl.foreground.SystemForegroundService', 'android.permission.POST_NOTIFICATIONS', 'android.permission.FOREGROUND_SERVICE"'):
        if name in m: merged_new.append(name.rstrip('"').split('.')[-1])
rec = [k for k in ('FOREGROUND_SERVICE_SHORT_SERVICE', 'SystemForegroundService') if k in prog3c]
ok7 = not man_diff and len(rec) == 2
line(ok7, 'B7', f"소스 매니페스트 {BASE}..{END} 변경 {'0' if not man_diff else '있음'}, 병합 매니페스트(평가자 빌드)에 있는 것 {merged_new}, progress 3C 절에 병합 결과로 적힌 것 {rec}/2(FOREGROUND_SERVICE_SHORT_SERVICE·SystemForegroundService)")

# ── B8~B12: 단위 (테스트 이름으로 찾아 통과 여부. VM 결과, Chrome 대상은 Chrome 결과도) ───────────────────────
def find(res, subs, path=None):
    vis, ok = res[0], set(res[1])
    hit = [i for i, (n, p) in vis.items() if all(s in n for s in subs) and (path is None or p.endswith(path))]
    return len(hit), sum(1 for i in hit if i in ok)
VM, CH = (vm, vm_ok), (ch, ch_ok)
def unit(cid, reqs, chrome_reqs=()):
    bad_ = []
    for path, subs in reqs:
        n, k = find(VM, subs, path)
        if n == 0 or k != n: bad_.append(f'VM {path.split("/")[-1]} {subs} {k}/{n}')
    for path, subs in chrome_reqs:
        n, k = find(CH, subs, path)
        if n == 0 or k != n: bad_.append(f'Chrome {path.split("/")[-1]} {subs} {k}/{n}')
    line(not bad_, cid, f"단위 {len(reqs)}묶음(VM)" + (f" + {len(chrome_reqs)}묶음(Chrome)" if chrome_reqs else '') + " 이름으로 찾아 모두 통과" if not bad_ else f"빠짐·실패 {bad_[:4]}")
W = 'test/data/local/wal_concurrency_test.dart'
unit('B8', [(W, ['B8', 'journal_mode=wal', 'busy_timeout']), (W, ['B8', '다른 연결이 읽는다']), (W, ['B8', '짧으면', '성공']),
            (W, ['B8', '길면', '실패']), (W, ['B8', 'delete', 'wal']), (W, ['B8', '웹'])])
unit('B9', [('test/app/resume_refresh_test.dart', ['B9', 'resumed', 'inactive', 'paused'])])
BP, PO = 'test/data/sync/background_pull_test.dart', 'test/data/sync/pull_only_test.dart'
b10 = [(BP, ['B10 (가)', 'noSession']), (BP, ['B10 (나)', '구독 0', '쓰기 호출 0', 'pulled']), (BP, ['Q69', '보류 쓰기']),
       (BP, ['B10 (다) 원격 오류', '재시도 타이머 0']), (BP, ['B10 (다) DB 열기 오류']), (BP, ['B10 (다) 세션 얻기가 예외']), (BP, ['B10', '401']),
       (BP, ['§8.2', '두 번']), (PO, ['대조', '재시도 타이머']), (PO, ['Q69'])]
unit('B10', b10, [(p, s) for p, s in b10])
BS = 'test/platform/background_sync/background_sync_test.dart'
b11 = [(BS, ['세션이 없으면', 'initialize 0']), (BS, ['sync-periodic-pull', 'periodicPullIntervalMs', '유지']), (BS, ['두 번']),
       # 2회차: 첫 지연(사람 결정 2026-12-06, 계약 단계 15 (가)·B14)
       (BS, ['R0 첫 실행', '미룬다']), (BS, ['첫 지연', '한 번만'])]
unit('B11', b11, b11)
# B11 끝 문장 「웹·테스트 스텁은 아무것도 하지 않는다」: 스텁(createBackgroundSync / background_sync_stub.dart)을 부르는 테스트가 있어야 한다.
stub_tests = []
for r_, _, fs in os.walk(os.path.join(APP, 'test')):
    for f in fs:
        if f.endswith('.dart'):
            s = open(os.path.join(r_, f), encoding='utf-8').read()
            if re.search(r"background_sync_stub\.dart|createBackgroundSync\(", s): stub_tests.append(f)
stub_pass = [i for i, (n, p) in vm.items() if any(p.endswith(t) for t in stub_tests)]
stub_ch = [i for i, (n, p) in ch.items() if p.endswith('background_sync_stub_test.dart')]
line(bool(stub_tests) and stub_pass and all(i in set(vm_ok) for i in stub_pass) and stub_ch and all(i in set(ch_ok) for i in stub_ch), 'B11(스텁)',
     f"스텁을 부르는 테스트 파일 {stub_tests}, VM {len(stub_pass)}개·Chrome {len(stub_ch)}개 통과" if stub_tests else "웹·테스트 스텁이 아무것도 하지 않는다는 단위 테스트 없음(createBackgroundSync·background_sync_stub.dart 를 부르는 테스트 0)")
SL, SS, NS = 'test/data/sync/session_link_test.dart', 'test/platform/background_sync/session_storage_sdk_test.dart', 'test/platform/background_sync/name_server_channel_test.dart'
b12_pure = [(SL, ['(가)', '30초 남음', '갱신 0']), (SL, ['(가)', '29초 남음', '정확히 1']), (SL, ['(가)', '세션 없음']), (SL, ['(가)', '네트워크 오류', '지우지 않는다']),
            (SL, ['N1', 'remoteRequestTimeoutMs', 'error']), (SL, ['(가)(마)', '갱신 0·저장소 읽기 0·저장소 쓰기 0']), (SL, ['(마)', '본체 메모리의 갱신 토큰']),
            (SL, ['(다)', 'remoteRequestTimeoutMs', '이름 지우기 1']), (SL, ['R1', '이름 지우기 0']), (SL, ['(나)', '30초 남음', '갱신 0']),
            (SL, ['(나)', '29초 남음', '정확히 1', '쓰기 1']), (SL, ['(나)', '네트워크 오류', '저장소 세션 그대로']), (SL, ['(라)', 'resumed', 'detached']), (SL, ['(라)', '등록 0'])]
b12_vm = [(SS, ['(바)', '29초 남음', '갱신 요청 1', '삭제 0', 'signedOut 0']), (SS, ['(바)', '30초 남음', '갱신 요청 0']), (SS, ['(바)', '네트워크 오류', '그대로']),
          (SS, ['(바)', 'P4', '지우지 않는다']), (SS, ['(바)', 'W1']), (SS, ['Session.isExpired']), (NS, ['R1', '실제 SendPort'])]
unit('B12', b12_pure + b12_vm, b12_pure)
ss_head = read('app/' + SS)[:200]
line('@TestOn(\'vm\')' in ss_head and not any(SS.endswith(p) or p.endswith('session_storage_sdk_test.dart') for p in ch_files), 'B12(바)VM만',
     f"session_storage_sdk_test 는 @TestOn('vm') 이고 Chrome 목록에 없음 (Chrome 이 돈 파일 {len(ch_files)}개)")

# ── LOG: 「공통 약속」 새 로그는 표지 넷뿐 (sprint-0.sh A11f-src 를 줄 모양만 바꿔 피한 8a500be 의 양성 대조) ───────────
diff = sh('git', 'diff', f'{BASE}..{END}', '--', 'app/lib').splitlines()
calls = [l[1:].strip() for l in diff if l.startswith('+') and not l.startswith('+++') and re.search(r'\b(print|debugPrint|log|developer\.log)\(', l)]
# 2회차 갱신(사후 공개): 사람 허락(2026-12-05) 「end error <클래스>[ <코드>]」 예외에 맞춰, 끝 표지는 여러 줄 `log(` 호출 하나로 바뀌었다.
# 허용: start 한 줄, session main|storage(log(marker)), 여러 줄 `log(` 는 background_pull.dart 의 끝 표지 하나뿐이고 그 문자열이 아래 두 모양뿐.
ALLOWED = [r"^log\('\$periodicPullTag start'\);$", r"^log\(marker\);$", r"^log\($"]
bp = read('app/lib/data/sync/background_pull.dart')
end_lits = sorted(set(re.findall(r"'\$periodicPullTag end [^']*'", bp)))
end_ok = end_lits == sorted(["'$periodicPullTag end ${run.result.name}'", "'$periodicPullTag end ${run.result.name} $detail'"]) and 'detail = run.errorDetail' in bp
multi = [c for c in calls if c == 'log(']
markers = re.findall(r"final marker = '\$periodicPullTag (session (?:main|storage))';", read('app/lib/data/sync/session_link.dart'))
other = [c for c in calls if not any(re.match(a, c) for a in ALLOWED)]
line(not other and sorted(markers) == ['session main', 'session storage'] and end_ok and len(multi) <= 1, 'LOG',
     f"3C 에서 더한 로그 호출 {len(calls)}개가 모두 고정 표지(start·session main|storage·끝 표지 {end_lits} — end <결과>[ <describePullError>], 사람 허락 예외)"
     if not other and end_ok and len(multi) <= 1 else
     f"계약 「공통 약속」 밖의 로그 호출 {len(other)}개: {[c[:70] for c in other]}, 끝 표지 문자열 {end_lits}(맞음 {end_ok}), 여러 줄 log( {len(multi)}")

# ── B22: 명세 추적 표의 테스트 파일 ────────────────────────────────────────────────────────────────
track = ['test/data/sync/background_pull_test.dart', 'test/data/sync/pull_only_test.dart', 'test/platform/background_sync/background_sync_test.dart',
         'test/data/local/wal_concurrency_test.dart', 'test/app/resume_refresh_test.dart', 'test/data/sync/session_link_test.dart',
         'test/platform/background_sync/session_storage_sdk_test.dart', 'test/platform/background_sync/name_server_channel_test.dart']
miss = []
for t in track:
    hits = [i for i, (n, p) in vm.items() if p.endswith(t)]
    if not hits or any(i not in set(vm_ok) for i in hits) or any('§' not in vm[i][0] for i in hits): miss.append(t.split('/')[-1])
new_tests = [l for l in sh('git', 'diff', f'{BASE}..{END}', '--', 'app/test').splitlines() if re.match(r"^\+\s*(test|testWidgets|group)\('", l)]
new_no_sec = [l for l in new_tests if '§' not in l and not re.search(r'Q\d+', l)]
line(not miss and not new_no_sec, 'B22', f"명세 추적 표의 테스트 파일 {len(track)}개 모두 VM 통과·이름에 §, 3C 에서 더한 test·group 줄 {len(new_tests)}개 중 §·질문 번호 없음 {len(new_no_sec)}"
     if not miss and not new_no_sec else f"빠짐·실패 {miss}, § 없는 새 이름 {new_no_sec[:3]}")

# ── B23: 기록 ─────────────────────────────────────────────────────────────────────────────────────
subs = [l for l in sh('git', 'log', '--format=%h %s', f'{BASE}..{END}').splitlines() if not any(l.startswith(x) for x in EXCLUDE)]
bad_subj = [s for s in subs if not re.match(r'^\w+ (feat|fix|docs|test|refactor|style|chore|build|ci|perf)\((3C|spec|harness)\): \S', s)]
# 숫자: CLAUDE.md §5 「바뀌기 쉬운 숫자(항목 수, 테스트 수 등)」. 스프린트 id·질문 번호와 설정 이름 「JWT 300초」(사람 작업 창의 이름, 바뀌는 수가 아님)는 뺀다.
# 계약 검토 회차(「3회차」)는 지난 사실의 순번이라 바뀌지 않는다 — 함께 뺀다.
# 2회차(사후 공개): 기준·게이트·실행 이름(B20·G2·R0 등, 대문자+숫자)도 고정된 이름이라 뺀다.
num_subj = [s for s in subs if re.search(r'\d', re.sub(r'^\w+ |\((3C|spec|harness)\)|\b3C\b|Q\d+|\b[A-Z]\d+[a-z]?\b|JWT 300초|\d+회차', '', s))]
need = {'G1': r'\*\*G1\*\*', 'G2': r'\*\*G2\*\*', 'G3a': r'\*\*G3a\*\*', 'G7': r'\*\*G7\*\*', 'G8': r'\*\*G8\*\*', '창 사용 기록': r'JWT 300초 창 사용',
        'DB 경로(app_flutter/todo_<사용자 ID>.sqlite)': r'app_flutter/todo_', '저널 모드 wal': r'`wal`', '경합 완화 방식': r'세션 경합 완화 방식',
        '정책 상수 둘': r'periodicPullIntervalMs = 900000.*sqliteBusyTimeoutMs = 5000', '임시 처리 목록': r'임시 처리 목록', '사람이 할 일': r'사람이 할 일',
        '만료 여유 출처(R4)': r'sdkSessionExpiryMarginSeconds'}
pmiss = [k for k, r in need.items() if not re.search(r, prog3c, re.S)]
oq = read('docs/open-questions.md')
qmiss = [q for q in ('Q65', 'Q69', 'Q70', 'Q71', 'Q72', 'Q76', 'Q77') if not re.search(rf'^\| {q} \|', oq, re.M)]
oq_diff = sh('git', 'diff', f'{BASE}..{END}', '--', 'docs/open-questions.md')
q_noted = [q for q in ('Q65', 'Q69', 'Q70', 'Q71', 'Q72', 'Q76', 'Q77') if re.search(rf'^\+\| {q} \|.*3C', oq_diff, re.M)]
contract_tbl = read('harness/contracts/sprint-3C.md')
row1 = re.search(r'^\| 1 \| 2026-12-04 22:07.*$', contract_tbl, re.M)
window_same = bool(row1) and all(k in prog3c for k in ('22:07', 'B17(가)', 'B17(나)', 'B18', 'B19'))
ok23 = not bad_subj and not num_subj and not pmiss and not qmiss and len(q_noted) == 7 and window_same
line(ok23, 'B23', f"커밋 {len(subs)}개 형식 밖 {bad_subj[:3]}, 바뀌기 쉬운 숫자 {num_subj[:3]}, progress 3C 절 빠짐 {pmiss}, 질문 없음 {qmiss}, 3C 메모가 붙은 질문 {q_noted}, 창 사용 기록(계약 표 ↔ progress) {window_same}")

# ── B24: 임시 처리 갈래의 코드 주석·테스트 ─────────────────────────────────────────────────────────────
tmp = {'Q65': ['app/lib/platform/background_sync/periodic_registration.dart', 'app/lib/core/rules/policies/policies.dart'],
       'Q69': ['app/lib/data/sync/background_pull.dart', 'app/lib/data/sync/sync_engine.dart'],
       'Q70': ['app/lib/data/sync/session_link.dart', 'app/lib/platform/background_sync/android/session_storage_sdk.dart'],
       'Q71': ['app/lib/data/local/native_options.dart', 'app/lib/data/sync/sync_lifecycle.dart'],
       'Q76': ['app/lib/data/sync/background_pull.dart', 'app/lib/platform/background_sync/android/background_sync_android.dart']}
cmiss = [f'{q}:{f.split("/")[-1]}' for q, fs in tmp.items() for f in fs if q not in read(f)]
tq = {q: sum(1 for i in vm if q in vm[i][0]) for q in tmp}
tmiss = [q for q, n in tq.items() if n == 0]
q72 = 'Q72' in read('app/lib/app/auth_gate.dart') if os.path.isfile(os.path.join(APP, 'lib/app/auth_gate.dart')) else False
line(not cmiss and not tmiss and q72, 'B24', f"임시 갈래 코드 주석 빠짐 {cmiss}, 질문 번호가 이름에 든 테스트 {tq}, Q72 auth_gate 주석 {q72}")

sys.exit(1 if failed else 0)
PY
