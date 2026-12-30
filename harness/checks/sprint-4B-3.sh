#!/usr/bin/env bash
# 스프린트 4B-3 정적 검사 (평가자 작성, 계약 harness/contracts/sprint-4B-3.md 4장).
# 기준: A1(analyze·VM·Chrome core·뉴욕 시간대, 테스트 이름 §) · A2(pubspec 직접 의존 둘·CLAUDE.md §8 줄·.env·비밀 꼴·sweep·플러그인 경계·플랫폼 분기·
#       rules 순수·Manifest·「#」 카드의 OverlayPortal 0) · A3(새 값 표의 자리·표시) · A5(서버 변경 없음) · A6(정책 값 다시 적기)
#       · A7(커밋 위생 — 기록용, 판정에 들지 않음: INFO) · A38s(새 전체 높이 화면 없음) · U(8장 테스트 파일·통과) · S10.4(유지 조건)
# 비교 범위는 고정한다: BASE = 4fe7c69(계약 머리), END = 검수 대상 앱 커밋(기본 65d9f48, 3회차. 2회차는 3d909c5, 1회차는 327d9dc). 비밀 꼴도 BASE..END.
# SPRINT4B3_REUSE=1 이면 flutter 실행 대신 artifacts/<SPRINT4B3_STATIC_PFX, 기본 sprint-4B-3-r3>-* 결과를 읽는다(같은 회차 안 다시 판정).
# 출력: 기준 하나당 `PASS|FAIL|INFO <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1. 서버에 닿지 않는다.
set -uo pipefail
echo "MODE static"

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"

BASE=4fe7c69
END="${SPRINT4B3_END:-65d9f48}"
P="${SPRINT4B3_STATIC_PFX:-sprint-4B-3-r3}"
[ "${SPRINT4B3_REUSE:-}" = 1 ] || P=sprint-4B-3-runall

cd "$APP" || exit 1
if [ "${SPRINT4B3_REUSE:-}" = 1 ] && [ -f "$ART/$P-vm.json" ]; then
  rc_an=$(sed -n 's/^analyze rc=//p' "$ART/$P-static.sum"); grep -q 'No issues found' "$ART/$P-analyze.log" || rc_an=1
  rc_vm=$(sed -n 's/^vm rc=//p' "$ART/$P-static.sum"); rc_ch=$(sed -n 's/^chrome rc=//p' "$ART/$P-static.sum"); rc_ny=$(sed -n 's/^ny rc=//p' "$ART/$P-static.sum")
  rc_chny=$(sed -n 's/^chrome-ny rc=//p' "$ART/$P-static.sum")
else
  flutter analyze >"$ART/$P-analyze.log" 2>&1; rc_an=$?
  flutter test --reporter json >"$ART/$P-vm.json" 2>"$ART/$P-vm.err"; rc_vm=$?
  flutter test --platform chrome --reporter json test/core >"$ART/$P-chrome.json" 2>"$ART/$P-chrome.err"; rc_ch=$?
  TZ=America/New_York flutter test --reporter json test/core test/data test/architecture test/platform >"$ART/$P-ny.json" 2>"$ART/$P-ny.err"; rc_ny=$?
  TZ=America/New_York flutter test --platform chrome --reporter json test/core >"$ART/$P-chrome-ny.json" 2>"$ART/$P-chrome-ny.err"; rc_chny=$?
fi
cd "$ROOT" || exit 1
bash harness/tools/sweep_check.sh >"$ART/sprint-4B-3-sweep.log" 2>&1; rc_sw=$?
bash harness/checks/policy-literals.sh >"$ART/sprint-4B-3-policy-literals.log" 2>&1

RC_AN=${rc_an:-1} RC_VM=${rc_vm:-1} RC_CH=${rc_ch:-1} RC_NY=${rc_ny:-1} RC_CHNY=${rc_chny:-1} RC_SW=$rc_sw BASE=$BASE END=$END PFX=$P ROOT="$ROOT" ART="$ART" python3 -I - <<'PY'
import json, os, re, subprocess
ROOT, ART, BASE, END, PFX = os.environ['ROOT'], os.environ['ART'], os.environ['BASE'], os.environ['END'], os.environ['PFX']
failed = False
def P(i, m): print(f'PASS {i} {m}')
def F(i, m):
    global failed
    failed = True
    print(f'FAIL {i} {m}')
def I(i, m): print(f'INFO {i} {m}')
def sh(*a):
    return subprocess.run(a, cwd=ROOT, capture_output=True, text=True).stdout
def read(p):
    return open(os.path.join(ROOT, p), encoding='utf-8').read()
def show(rev, p):
    return sh('git', 'show', f'{rev}:{p}')

def suite(path):
    names, files, res = {}, {}, {}
    try:
        lines = open(path, encoding='utf-8').read().splitlines()
    except FileNotFoundError:
        return None
    for l in lines:
        try: e = json.loads(l)
        except Exception: continue
        t = e.get('type')
        if t == 'suite': files[e['suite']['id']] = e['suite'].get('path') or ''
        elif t == 'testStart': names[e['test']['id']] = (files.get(e['test']['suiteID'], ''), e['test']['name'])
        elif t == 'testDone' and not e.get('hidden'): res[e['testID']] = 'skip' if e.get('skipped') else e.get('result')
    return [(names.get(i, ('', ''))[0].split('/app/test/')[-1], names.get(i, ('', ''))[1], r) for i, r in res.items()]

# ---- A1 ----
vm = suite(os.path.join(ART, f'{PFX}-vm.json')) or []
ch = suite(os.path.join(ART, f'{PFX}-chrome.json')) or []
ny = suite(os.path.join(ART, f'{PFX}-ny.json')) or []
chny = suite(os.path.join(ART, f'{PFX}-chrome-ny.json')) or []
cnt = lambda s, r: sum(1 for x in s if x[2] == r)
bad = lambda s: [(f, n) for f, n, r in s if r in ('error', 'failure')]
no_sec = [n for f, n, r in vm if '§' not in n and not n.startswith('(')]
rc = {k: int(os.environ[k]) for k in ('RC_AN', 'RC_VM', 'RC_CH', 'RC_NY', 'RC_CHNY')}
new_tests = [f for f in sh('git', 'diff', '--name-only', '--diff-filter=A', f'{BASE}..{END}', '--', 'app/test').split() if f.endswith('_test.dart')]
new_names = [(f, n) for f, n, r in vm if any(f.endswith(t.split('app/test/')[-1]) for t in new_tests)]
new_no_sec = [n for f, n in new_names if '§' not in n]
ifocus = [x for x in vm if x[0].endswith('platform/input_focus_test.dart')]
if all(v == 0 for v in rc.values()) and min(cnt(vm, 'success'), cnt(ch, 'success'), cnt(ny, 'success'), cnt(chny, 'success')) > 0 and not (bad(vm) or bad(ch) or bad(ny) or bad(chny)) and not no_sec and not new_no_sec and ifocus:
    P('A1', f"analyze 0, VM {cnt(vm,'success')}·Chrome core {cnt(ch,'success')}·뉴욕(VM core/data/architecture/platform) {cnt(ny,'success')}·뉴욕 Chrome core {cnt(chny,'success')} 통과(실패 0), § 없는 이름 0, 새 시험 파일 {len(new_tests)}개의 시험 {len(new_names)}개 모두 §, input_focus_test {len(ifocus)}개 VM 에서 돎")
else:
    F('A1', f"rc {rc}, 실패 VM {bad(vm)[:3]}·Chrome {bad(ch)[:3]}·뉴욕 {bad(ny)[:3]}·뉴욕 Chrome {bad(chny)[:3]}, § 없는 이름 {len(no_sec)} {no_sec[:3]}, 새 시험 § 없음 {new_no_sec[:3]} → artifacts/{PFX}-*")

# ---- A2 ----
def deps(text, key):
    m = re.search(rf'^{key}:\n((?:[ \t]+.*\n|\n)*)', text, re.M)
    return set(re.findall(r'^  ([a-z_][a-z0-9_]*):', m.group(1), re.M)) if m else set()
pb, pe = show(BASE, 'app/pubspec.yaml'), show(END, 'app/pubspec.yaml')
pw = read('app/pubspec.yaml')
dep_add = deps(pe, 'dependencies') - deps(pb, 'dependencies')
dep_rm = deps(pb, 'dependencies') - deps(pe, 'dependencies')
dev_chg = deps(pe, 'dev_dependencies') ^ deps(pb, 'dev_dependencies')
fonts_same = re.findall(r'^  fonts:.*', pb, re.S | re.M) == re.findall(r'^  fonts:.*', pe, re.S | re.M)
# 5A 를 합친 뒤 갱신(CLAUDE.md §8 2026-12-24 허락, flutter_localizations): 작업 트리 = END 의 pubspec 에 아래 두 줄만 더한 것. 나머지는 글자까지 같아야 한다.
# END 와 똑같거나(그 줄이 없음) 두 번 들어 있거나 다른 줄이 하나라도 다르면 실패다.
LOC = '  flutter_localizations:\n    sdk: flutter\n'
# 5C 에서 옮김: 계약 5C 10장이 flutter_local_notifications 를 22.3.3 으로 고정한다(부팅 수신기가 플러그인의 저장 모양에 기댐). 그 한 줄의 ^ 만 다를 수 있다.
PIN_OLD, PIN_NEW = '  flutter_local_notifications: ^22.3.3\n', '  flutter_local_notifications: 22.3.3\n'
if pe.count(PIN_OLD) == 1 and pw.count(PIN_NEW) == 1: pw = pw.replace(PIN_NEW, PIN_OLD, 1)
wt_same = pw.count(LOC) == 1 and LOC not in pe and pw.replace(LOC, '', 1) == pe and 'flutter_localizations' in deps(pw, 'dependencies')
def lock_direct(text):
    out = set()
    for m in re.finditer(r'^  ([a-z_0-9]+):\n((?:    .*\n)+)', text, re.M):
        if re.search(r'dependency: "direct main"', m.group(2)): out.add(m.group(1))
    return out
lock_add = lock_direct(show(END, 'app/pubspec.lock')) - lock_direct(show(BASE, 'app/pubspec.lock'))
claude = read('CLAUDE.md')
cl_ok = '`url_launcher`(첨부 열기 전용 — 짧은 서명 주소 하나를 웹 새 탭·안드로이드 외부 앱으로 엶, ITEM-154, 스프린트 4B-3, 2026-12-20 허락. 다른 용도로 쓰려면 다시 묻는다)' in claude and '`file_picker`(첨부 파일 고르기, ITEM-154·155, 스프린트 4B-3, 2026-12-09 허락)' in claude
env_tracked = [f for f in sh('git', 'ls-files').splitlines() if re.search(r'(^|/)\.env', f) and not f.endswith('.env.example')]
env_extra = [os.path.join(d, f) for d in ('', 'app') for f in os.listdir(os.path.join(ROOT, d)) if f.startswith('.env') and f not in ('.env', '.env.test', '.env.example')]
wide_rx = r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_|service_role'
strict_rx = r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}|sb_secret_[A-Za-z0-9_-]{8,}|service_role\s*[:=]\s*["\']?[A-Za-z0-9_.\-]{20,}'
def added(*paths, rng=None):
    d = sh('git', 'diff', rng or f'{BASE}..{END}', '--', *paths)
    return [l for l in d.splitlines() if l.startswith('+') and not l.startswith('+++')]
wide = sum(1 for l in added('app', 'supabase', 'docs') if re.search(wide_rx, l))
strict = sum(1 for l in added('harness', ':(exclude)harness/checks/sprint-4B-3.sh', rng=f'{BASE}..HEAD') if re.search(strict_rx, l))
msg = len(re.findall(r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_[A-Za-z0-9_-]{8,}', sh('git', 'log', '--format=%B', f'{BASE}..HEAD')))
plug = [l for l in sh('git', 'grep', '-nE', r"package:(file_picker|url_launcher)", END, '--', 'app/lib').splitlines() if not re.search(r':app/lib/platform/(files|links)/', l)]
plat = [l for l in added('app/lib/features', 'app/lib/data', 'app/lib/core') if re.search(r"dart:io|dart:html|dart:js_interop|package:web/|\bkIsWeb\b|defaultTargetPlatform", l.split('//')[0])]
purity = [x for x in vm if x[0].endswith('architecture/rules_purity_test.dart')]
purity_ok = bool(purity) and all(r == 'success' for _, _, r in purity)
man = sh('git', 'diff', f'{BASE}..{END}', '--', 'app/android').strip()
man_add = [l for l in man.splitlines() if l.startswith(('+', '-')) and not l.startswith(('+++', '---'))]
man_ok = not man_add or (all(re.search(r'queries|intent|action|data|category|^\+\s*$|https|VIEW|BROWSABLE', l) for l in man_add) and not any('uses-permission' in l for l in man_add))
qa_files = [f for f in sh('git', 'ls-tree', '-r', '--name-only', END, 'app/lib/features/quick_add').split() if f.endswith('.dart')]
ovl = [f'{f}:{n}' for f in qa_files for n, l in enumerate(show(END, f).splitlines(), 1) if re.search(r'OverlayPortal|Overlay\.insert|OverlayEntry|Overlay\.of', l.split('//')[0])]
sweep = int(os.environ['RC_SW'])
ok2 = dep_add == {'file_picker', 'url_launcher'} and not dep_rm and not dev_chg and fonts_same and wt_same and lock_add == {'file_picker', 'url_launcher'} and cl_ok and not env_tracked and not env_extra and wide == 0 and strict == 0 and msg == 0 and not plug and not plat and purity_ok and man_ok and not ovl and sweep == 0
(P if ok2 else F)('A2', f"(1) 직접 의존 추가 {sorted(dep_add)}·빠짐 {sorted(dep_rm)}·dev 변경 {sorted(dev_chg)}·fonts 같음 {fonts_same}·작업 트리=END+허락된 flutter_localizations 두 줄 {wt_same}·lock 새 direct main {sorted(lock_add)} (2) CLAUDE.md §8 두 줄 {cl_ok} (3) 추적 .env {env_tracked}·새 .env {env_extra}·비밀 꼴 앱 {wide}·하네스 {strict}·메시지 {msg}·sweep {sweep} (4) lib/platform/files·links 밖 플러그인 import {plug[:3]} (5) features·data·core 새 플랫폼 분기 {plat[:3]} (6) rules_purity {len(purity)}개 {purity_ok} (7) app/android diff 줄 {len(man_add)}(권한 추가 없음 {man_ok}; apk 권한 비교는 평가 파일) (8) quick_add 의 Overlay 계열 {ovl}")

# ---- A3 ----
pol = show(END, 'app/lib/core/rules/policies/policies.dart')
def doc_of(name, text):
    m = re.search(r'((?:^[ \t]*///.*\n)+)(?:[ \t]*const [^\n]*\n)*[ \t]*(?:const |final )[^\n]*\b' + re.escape(name) + r'\b', text, re.M)
    return m.group(1) if m else ''
MARK = r'\[(추정|미확인|확인)[^\]]*\]'
def own_mark(d):
    first = d.strip().splitlines()[0] if d.strip() else ''
    t = re.sub(r'「[^」]*」', '', first)
    for _ in range(3): t = re.sub(r'\([^()]*\)', '', t)   # 괄호 안(「spec 은 …」·다른 값의 표시 설명, 겹친 괄호 포함)은 이 값의 표시가 아니다
    return [m.group(1) for m in re.finditer(MARK, t)]
want = {'attachmentSignedUrlSeconds': '추정', 'attachmentSignedUrlReuseMs': '추정', 'attachmentUploadTimeoutMs': '추정', 'attachmentDailyWindowHours': '미확인',
        'attachmentFreeRemainingCap': '추정', 'attachmentOnlineOnly': '추정', 'attachmentFailureHardDeletes': '추정', 'attachmentMimeByExtension': '추정',
        'attachmentClientSizeCheck': '추정', 'attachmentAllowedOnNotes': '추정', 'attachmentEntryShowsKindCard': '추정', 'attachmentPickSingleFile': '추정'}
vals = {'attachmentSignedUrlSeconds': '60', 'attachmentSignedUrlReuseMs': '45000', 'attachmentUploadTimeoutMs': '120000', 'attachmentDailyWindowHours': '24', 'attachmentFreeRemainingCap': '1'}
bad3 = []
for n, tag in want.items():
    d = doc_of(n, pol)
    if not d or '§' not in d or own_mark(d) != [tag]: bad3.append(f'{n}:{own_mark(d) or "주석 없음"}')
for n, v in vals.items():
    if not re.search(r'const int ' + n + r' = ' + v + ';', pol): bad3.append(f'{n} 값≠{v}')
frc = doc_of('attachmentFreeRemainingCap', pol)
if not re.search(r'\[추정\] \(spec 은 \[미확인\]', frc): bad3.append('attachmentFreeRemainingCap: 「[추정] (spec 은 [미확인]」 꼴 없음')
in_pol_bytes = re.search(r'attachmentMaxBytes(Free|Pro)', ''.join(l for l in pol.splitlines(True) if l.lstrip().startswith('const')))
ar = show(END, 'app/lib/core/rules/list_rules/attachment_rules.dart')
bytes_ok = all(re.search(r'00 §11\.7[^\n]*\[확인: 보조 도구\(dexdump\)\][^\n]*\n\s*const int ' + n, ar) for n in ('attachmentMaxBytesFree', 'attachmentMaxBytesPro'))
ep = doc_of('emptyPurgeKeepsTaskWithDependents', pol)
ep_ok = '첨부는 4B-3' not in ep and '첨부' in ep
head_before = len(re.findall(r'^/// 스프린트 ', show(BASE, 'app/lib/core/rules/policies/policies.dart'), re.M))
head_now = len(re.findall(r'^/// 스프린트 ', pol, re.M))
if not bad3 and not in_pol_bytes and bytes_ok and ep_ok:
    P('A3', f"새 정책 상수 {len(want)}개 § 와 자기 표시 하나(계약 8장, attachmentFreeRemainingCap 은 「[추정] (spec 은 [미확인])」, DailyWindowHours [미확인]), 값 {vals}, 10/20 MiB 는 policies.dart 가 아니라 attachment_rules.dart 의 이름 있는 상수(00 §11.7 [확인: 보조 도구(dexdump)]), emptyPurgeKeepsTaskWithDependents 주석에 첨부·「첨부는 4B-3」 없음 (머리 줄 「/// 스프린트」 {head_before}→{head_now})")
else:
    F('A3', f"정책 {bad3}, policies.dart 에 크기 상수 {bool(in_pol_bytes)}, attachment_rules 크기 상수 주석 {bytes_ok}, 정리 주석 {ep_ok}")

# ---- A5 ----
sup = sh('git', 'diff', '--stat', f'{BASE}..{END}', '--', 'supabase').strip()
(P if not sup else F)('A5', f"(1) git diff {BASE}..{END} -- supabase 비어 있음 ((2) 버킷 실재는 웹 스크립트 [R])" if not sup else f"supabase 가 바뀜: {sup[:200]}")

# ---- A6 ----
changed = [f for f in sh('git', 'diff', '--name-only', f'{BASE}..{END}', '--', 'app/lib').split() if f.endswith('.dart') and 'policies.dart' not in f]
rx6 = re.compile(r'(?<![0-9A-Za-z_.])(45000|120000|1048576|10485760|20971520|3000|5000|15000)(?![0-9])|\b1024\b|\*\s*60\b|Duration\(\s*(hours|seconds):\s*(24|60)\)')
hits6 = []
for f in changed:
    for no, line in enumerate(show(END, f).splitlines(), 1):
        code = line.split('//')[0]
        if rx6.search(code) and not (f.endswith('attachment_mime.dart') and 'bytesPerKiB = 1024' in code):
            hits6.append(f'{f}:{no}:{code.strip()[:90]}')
# 20(할 일당)·24·60·1 을 그 뜻으로 쓴 곳: 새 첨부 파일에서 숫자 20·24·60 이 코드에 있는지(후보만 적고 평가자가 읽는다)
att = [f for f in changed if 'attach' in f or f.endswith(('sync_engine.dart', 'guarded_remote.dart', 'supabase_remote.dart', 'remote.dart'))]
cand = []
for f in att:
    for no, line in enumerate(show(END, f).splitlines(), 1):
        code = line.split('//')[0]
        if re.search(r'(?<![0-9A-Za-z_.])(20|24|60|199)(?![0-9])', code): cand.append(f'{f}:{no}:{code.strip()[:90]}')
big = [l for l in sh('git', 'grep', '-nE', r'(^|[^0-9A-Za-z_.])(3000|5000|15000)([^0-9]|$)', END, '--', 'app/lib/data', 'app/lib/features', 'app/lib/platform', 'app/lib/app').splitlines() if not re.search(r':\s*//', l)]
lit = open(os.path.join(ART, 'sprint-4B-3-policy-literals.log'), encoding='utf-8').read().splitlines()
new_rule = [f for f in changed if f.startswith('app/lib/core/rules/') and 'attachment' in f]
lit_new = [l for l in lit if any(f in l for f in new_rule)]
open(os.path.join(ART, 'sprint-4B-3-a6-candidates.log'), 'w', encoding='utf-8').write('\n'.join(['# 숫자 20·24·60·199 후보(평가자가 읽음)'] + cand + ['# policy-literals 후보 중 새 첨부 규칙 파일'] + lit_new) + '\n')
if not hits6 and not big:
    P('A6', f"바뀐 lib 파일 {len(changed)}개에 45000·120000·1048576·10485760·20971520·3000·5000·15000·맨 1024(bytesPerKiB 정의 밖)·Duration(hours: 24) 직접 쓰기 0. 숫자 20·24·60·199 후보 {len(cand)}줄·새 첨부 규칙 파일의 policy-literals 후보 {len(lit_new)}줄은 평가자가 읽어 판정 → artifacts/sprint-4B-3-a6-candidates.log")
else:
    F('A6', f"직접 쓰인 곳 {hits6[:6]}, 3000·5000·15000 {big[:3]}")

# ---- A7 (기록용) ----
log = sh('git', 'log', '--format=%h%x09%s%x09%b%x1e', f'{BASE}..{END}', '--', 'app')
rows7 = []
for rec in log.split('\x1e'):
    rec = rec.strip()
    if not rec: continue
    h, s, *b = rec.split('\t')
    body = '\t'.join(b)
    ok_subj = bool(re.match(r'^(feat|fix|docs|test|refactor|style|chore|build|ci|perf)\(4B-3\): \S', s)) and not re.search(r'\d+\s*(개|건|줄)', s)
    co = 'Co-Authored-By' in body
    rows7.append(f'{h} {s[:50]} 형식 {ok_subj} 공동저자줄 {co}')
open(os.path.join(ART, 'sprint-4B-3-a7-commits.log'), 'w', encoding='utf-8').write('\n'.join(rows7) + '\n')
I('A7', f"앱을 바꾼 커밋 {len(rows7)}개 기록(형식·공동저자 줄) → artifacts/sprint-4B-3-a7-commits.log, 포맷 섞임은 평가 파일")

# ---- A38 정적: 새 전체 높이 화면 없음 ----
iso = [l for l in added('app/lib') if 'isScrollControlled' in l.split('//')[0] or re.search(r'showModalBottomSheet|MaterialPageRoute|showGeneralDialog', l.split('//')[0])]
(P if not iso else I)('A38s', f"{BASE}..{END} 의 lib 추가 줄에 새 isScrollControlled·showModalBottomSheet·MaterialPageRoute·showGeneralDialog 0" if not iso else f"새 전체 높이 후보 {iso[:4]} — 평가자가 읽음")

# ---- U: 8장 명세 추적 테스트 파일 ----
need = ['core/rules/list_rules/attachment_rules_test.dart', 'core/rules/list_rules/attachment_mime_test.dart', 'core/errors/error_messages_test.dart',
        'data/sync/attachment_upload_test.dart', 'core/rules/list_rules/empty_purge_test.dart', 'features/task_detail/empty_purge_attachments_test.dart',
        'features/quick_add/hash_overlay_test.dart', 'features/quick_add/hash_overlay_semantics_test.dart', 'features/quick_add/focus_return_test.dart',
        'platform/input_focus_test.dart', 'features/task_detail/parent_link_layout_test.dart', 'features/task_detail/attach_card_test.dart',
        'features/task_detail/attachment_section_test.dart', 'platform/files/file_picker_port_test.dart', 'platform/links/link_opener_test.dart',
        'core/rules/list_rules/attachment_lines_test.dart']
rows, missing = [], []
for f in need:
    xs = [x for x in vm if x[0].endswith(f)]
    if not xs: missing.append(f); continue
    rows.append(f"{f.split('/')[-1]} {sum(1 for x in xs if x[2]=='success')}/{len(xs)}")
open(os.path.join(ART, 'sprint-4B-3-unit-files.log'), 'w', encoding='utf-8').write('\n'.join(rows + [f'없음 {m}' for m in missing]) + '\n')
ubad = [r for r in rows if r.split()[1].split('/')[0] != r.split()[1].split('/')[1]]
(P if not missing and not ubad else F)('U', f"8장 시험 파일 {len(need)}개 있고 통과: {', '.join(rows)}" if not missing and not ubad else f"없음 {missing}, 실패 {ubad}")

# ---- 10.4 유지 ----
inbox = show(END, 'app/lib/features/task_list/inbox_screen.dart'); auth = show(END, 'app/lib/app/auth_gate.dart')
polb = show(BASE, 'app/lib/core/rules/policies/policies.dart')
keep = {'inbox quickInputBlockBlankTitle': 'quickInputBlockBlankTitle' in inbox, 'inbox Q61': 'Q61' in inbox, 'auth Q72 임시': 'Q72 임시' in auth,
        'menuItemOrder 불변': re.findall(r'menuItemOrder[\s\S]{0,400}?;', polb)[:1] == re.findall(r'menuItemOrder[\s\S]{0,400}?;', pol)[:1],
        'smartListMenuOrder 불변': re.findall(r'smartListMenuOrder[\s\S]{0,400}?;', polb)[:1] == re.findall(r'smartListMenuOrder[\s\S]{0,400}?;', pol)[:1],
        'lib/dev 무변경': not sh('git', 'diff', '--stat', f'{BASE}..{END}', '--', 'app/lib/dev').strip(),
        'main runApp 앞 await 수': len(re.findall(r'\bawait\b', show(BASE, 'app/lib/main.dart').split('runApp')[0])) == len(re.findall(r'\bawait\b', show(END, 'app/lib/main.dart').split('runApp')[0]))}
tf = lambda rev: ''.join(show(rev, f) for f in sh('git', 'ls-tree', '-r', '--name-only', rev, 'app/test').split() if f.endswith('_test.dart'))
nb = set(re.findall(r"(?:test|testWidgets|group)\(\s*'([^']+)'", tf(BASE))); nn = set(re.findall(r"(?:test|testWidgets|group)\(\s*'([^']+)'", tf(END)))
gone = sorted(nb - nn)
open(os.path.join(ART, 'sprint-4B-3-test-names-gone.log'), 'w', encoding='utf-8').write('\n'.join(gone) + '\n')
if all(keep.values()):
    P('S10.4', f"유지 조건 {len(keep)}개 그대로, BASE 시험 이름 중 사라진 것 {len(gone)}개(다른 스크립트가 부르는지는 run-all 이 판정) → artifacts/sprint-4B-3-test-names-gone.log")
else:
    F('S10.4', f"{ {k: v for k, v in keep.items() if not v} }")
raise SystemExit(1 if failed else 0)
PY
