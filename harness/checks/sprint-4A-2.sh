#!/usr/bin/env bash
# 스프린트 4A-2 (목록·폴더·태그·목록 화면·완료, ITEM-124~138·185·188·191·217) 정적·단위·범위 검사 — 평가자 작성.
# 계약 harness/contracts/sprint-4A-2.md 4장의 자동 기준 가운데 화면 없이 판정하는 것:
#   A1(analyze·VM·Chrome test/core·뉴욕 시간대·§ 이름), A2(새 패키지·.env·비밀 키·원본 이름), A3(8장 새 값 표·V3·V4),
#   A5(서버 변경 없음), A59(10.4 파일·마커), A65(lib/dev 경계), 단위·위젯으로만 판정하는 A44·A47·A52·A54 의 테스트 통과,
#   8장 명세 추적 표의 테스트 파일.
# 서버·브라우저에 닿지 않는다(웹 기준은 sprint-4A-2.mjs). 비밀값·계정 값을 출력하지 않는다.
# 비교 범위는 고정한다: BASE = 계약 머리의 BASE(19f81a0), END = 4A-2 의 마지막 평가 대상 생성자 커밋(70586dc, 검수 3회차).
# (4B-1 계약 A35·V4 로 06e7e7d → 70586dc. HEAD 로 두지 않는다 — 뒤 스프린트의 supabase/·lib/dev 변경으로 영구 실패하지 않게.
#  70586dc..HEAD 의 비밀 꼴 검사는 sprint-4B-1.sh A2 가 본다.)
# SPRINT4A2_REUSE=1 이면 flutter 실행 대신 artifacts 의 sprint-4A-2-r1-* 결과를 읽는다(같은 회차 안에서 다시 판정할 때).
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"

BASE=19f81a0
END=70586dc
P=sprint-4A-2-r1

cd "$APP" || exit 1
if [ "${SPRINT4A2_REUSE:-}" = 1 ] && [ -f "$ART/$P-vm.json" ]; then
  rc_an=0; grep -q 'No issues found' "$ART/$P-analyze.log" || rc_an=1
  rc_vm=$(sed -n 's/.*rc=//p' "$ART/$P-vm.rc"); rc_ch=$(sed -n 's/.*rc=//p' "$ART/$P-chrome.rc"); rc_ny=$(sed -n 's/.*rc=//p' "$ART/$P-ny.rc")
else
  flutter analyze >"$ART/$P-analyze.log" 2>&1; rc_an=$?
  flutter test --reporter json >"$ART/$P-vm.json" 2>"$ART/$P-vm.err"; rc_vm=$?
  flutter test --platform chrome --reporter json test/core >"$ART/$P-chrome.json" 2>"$ART/$P-chrome.err"; rc_ch=$?
  TZ=America/New_York flutter test --reporter json test/core >"$ART/$P-ny.json" 2>"$ART/$P-ny.err"; rc_ny=$?
fi
cd "$ROOT" || exit 1
bash harness/tools/sweep_check.sh >"$ART/sprint-4A-2-sweep.log" 2>&1; rc_sw=$?

RC_AN=$rc_an RC_VM=$rc_vm RC_CH=$rc_ch RC_NY=$rc_ny RC_SW=$rc_sw BASE=$BASE END=$END PFX=$P ROOT="$ROOT" ART="$ART" python3 -I - <<'PY'
import json, os, re, subprocess
ROOT, ART, BASE, END, PFX = os.environ['ROOT'], os.environ['ART'], os.environ['BASE'], os.environ['END'], os.environ['PFX']
failed = False
def P(i, m): print(f'PASS {i} {m}')
def F(i, m):
    global failed
    failed = True
    print(f'FAIL {i} {m}')
def sh(*a):
    return subprocess.run(a, cwd=ROOT, capture_output=True, text=True).stdout
def read(p):
    return open(os.path.join(ROOT, p), encoding='utf-8').read()

def load(path):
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
            out.append((suites.get(tt['suiteID'], '') or '', tt['name'], e['result'], bool(e.get('skipped'))))
        elif t == 'done':
            ok = e.get('success')
    return out, ok

# 건너뛴 시험 가운데 이것 하나만 세지 않는다(사람 결정 2026-12-27, sprint-5A.checks-updated.md 7장). 파일과 이름이 둘 다 같고 하나뿐일 때만.
PNG_SKIP = ('/app/test/screens/sprint5_screen_png_test.dart', '§5.6·§5.10 화면 PNG 는 SCREEN_PNG_DIR 를 준 때만 만든다')
def png_skip(tests):
    n = sum(1 for t in tests if t[3] and t[2] == 'success' and (t[0] or '').endswith(PNG_SKIP[0]) and t[1] == PNG_SKIP[1])
    return 1 if n == 1 else 0

runs = {}
for key, rc in [('vm', 'RC_VM'), ('chrome', 'RC_CH'), ('ny', 'RC_NY')]:
    tests, ok = load(f'{ART}/{PFX}-{key}.json')
    runs[key] = dict(tests=tests, ok=ok, rc=int(os.environ[rc] or 1),
                     passed=sum(1 for t in tests if t[2] == 'success' and not t[3]),
                     bad=[t for t in tests if t[2] != 'success'], skipped=sum(1 for t in tests if t[3]) - png_skip(tests), png=png_skip(tests))
def clean(r):
    return r['rc'] == 0 and r['ok'] is True and not r['bad'] and r['skipped'] == 0 and r['passed'] > 0
vm, ch, ny = runs['vm'], runs['chrome'], runs['ny']

# ---- A1 -------------------------------------------------------------------------------------------
an = open(f'{ART}/{PFX}-analyze.log', encoding='utf-8', errors='replace').read()
an_ok = int(os.environ['RC_AN']) == 0 and 'No issues found' in an
no_sec = [n for (_, n, _, _) in vm['tests'] if not n.startswith('loading ') and '§' not in n]
if an_ok and clean(vm) and clean(ch) and clean(ny) and not no_sec:
    P('A1', f"analyze 이슈 0, VM 통과 {vm['passed']}, Chrome test/core 통과 {ch['passed']}, test/core(America/New_York) 통과 {ny['passed']}, 실패·건너뜀 0(허용한 PNG {vm['png']}), § 없는 테스트 이름 0")
else:
    F('A1', f"analyze {an_ok}, VM {vm['passed']}/실패 {len(vm['bad'])}/건너뜀 {vm['skipped']}(허용한 PNG {vm['png']})/rc {vm['rc']}, Chrome {ch['passed']}/실패 {len(ch['bad'])}/rc {ch['rc']}, "
            f"NY {ny['passed']}/실패 {len(ny['bad'])}/rc {ny['rc']}, § 없는 이름 {len(no_sec)} {no_sec[:3]} → harness/checks/artifacts/{PFX}-*.json")

# ---- A2 -------------------------------------------------------------------------------------------
def deps(text):
    names, block = set(), None
    for line in text.splitlines():
        if re.match(r'^[A-Za-z_]+:', line):
            block = line.split(':')[0]
            continue
        m = re.match(r'^  ([a-z_][a-z0-9_]*):', line)
        if m and block in ('dependencies', 'dev_dependencies'):
            names.add(m.group(1))
    return names
pub_base = sh('git', 'show', f'{BASE}:app/pubspec.yaml')
# 4B-3 검수에서 갱신(계약 10.1): 작업 트리 대신 END(70586dc)의 pubspec 으로 비교한다.
pub_now = sh('git', 'show', f'{END}:app/pubspec.yaml')
new_pk = sorted(deps(pub_now) - deps(pub_base))
fonts_changed = re.findall(r'fonts:.*', pub_base, re.S) != re.findall(r'fonts:.*', pub_now, re.S)
env_tracked = [f for f in sh('git', 'ls-files').splitlines() if re.search(r'(^|/)\.env', f) and not f.endswith('.env.example')]
env_extra = []
for d in ('', 'app'):
    for f in os.listdir(os.path.join(ROOT, d)):
        if f.startswith('.env') and f not in ('.env', '.env.test', '.env.example'):
            env_extra.append(os.path.join(d, f))
added = sh('git', 'diff', f'{BASE}..{END}', '--', 'app', 'supabase', 'docs')
added_lines = [l for l in added.splitlines() if l.startswith('+') and not l.startswith('+++')]
secret_rx = r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_|service_role'
secret_hits = sum(1 for l in added_lines if re.search(secret_rx, l))
msg_hits = len(re.findall(r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_', sh('git', 'log', '--format=%B', f'{BASE}..{END}')))
sweep = int(os.environ['RC_SW'])
if not new_pk and not fonts_changed and not env_tracked and not env_extra and secret_hits == 0 and msg_hits == 0 and sweep == 0:
    P('A2', f"{BASE}..지금 pubspec 새 패키지 0·fonts 절 변경 0, 새 .env* 0, {BASE}..{END} 추가 줄·커밋 메시지의 JWT·비밀 키·service_role 0, sweep_check 종료 0")
else:
    F('A2', f"새 패키지 {new_pk}, fonts 변경 {fonts_changed}, 추적 .env {env_tracked}, 새 .env {env_extra}, 비밀 꼴 추가 줄 {secret_hits}·메시지 {msg_hits}, sweep {sweep} → artifacts/sprint-4A-2-sweep.log")

# ---- A3 (8장 새 값 표, V3·V4) ----------------------------------------------------------------------
pol = read('app/lib/core/rules/policies/policies.dart')
def doc_of(name, text=pol):
    m = re.search(r'((?:^\s*///.*\n)+)\s*(?:const|final)[^\n]*\b' + name + r'\b', text, re.M)
    return m.group(1) if m else ''
in_policies = ['rowDateUsesDueElseStart', 'sortDateFollowsRowDate', 'groupCustomBehavesAsNone', 'specialViewDefaults',
               'weekOverdueGroupedTogether', 'weekSpanningGroupDay', 'sortGroupStoredValues', 'closeAllDescendants',
               'defaultShowCompleted', 'priorityColors', 'listColorChoices', 'groupHeaderOverdueText',
               'groupHeaderNoDateText', 'groupHeaderNoTagText', 'groupHeaderDatePattern', 'groupHeaderCreatedPattern',
               'showChecklistItemsInSmartLists']
bad3, notes3 = [], []
for name in in_policies:
    d = doc_of(name)
    if not d:
        bad3.append(f'{name} 가 policies.dart 에 없음(또는 주석 없음)')
    elif '§' not in d or not re.search(r'\[확인|\[추정|\[미확인|새로 정함', d):
        bad3.append(f'{name} 주석에 § 또는 표시 없음')
# 적용 뒤 옮김(D-20·D-24 적용됨, 37ef339): policies.dart 에 남으면 안 된다. [확인…] 모듈 값도 policies 밖.
for name, where in [('newTaskAtTop', 'app/lib/core/rules/list_rules/custom_order.dart'), ('priorityGroupNames', 'app/lib/app/screen_strings.dart'),
                    ('sortDirectionChoiceKeys', 'app/lib/core/rules/list_rules/sort_choices.dart')]:
    if re.search(r'\b' + name + r'\b', pol):
        bad3.append(f'{name} 가 policies.dart 에 있음(새 값 표: {where})')
    if name == 'newTaskAtTop':  # D-20 적용 뒤에는 상수 없이 모듈 규칙(새 값 표 「상수는 지운다」)
        if '맨 위' not in read(where): bad3.append(f'{where} 에 새 할 일 맨 위 규칙이 없음')
    elif not re.search(r'\b' + name + r'\b', read(where)):
        bad3.append(f'{name} 가 {where} 에 없음')
# 머리 번호 줄의 [이름] 은 모두 policies.dart 안 상수 (계약 새 값 표, sprint-2.sh A13)
head = pol.split('library;')[0]
for nm in set(re.findall(r'\[([A-Za-z_][A-Za-z0-9_]*)\]', head)):
    if not re.search(r'(?:const|final)[^\n]*\b' + nm + r'\b', pol) and not re.search(r'^enum ' + nm + r'\b', pol, re.M):
        bad3.append(f'머리 줄의 [{nm}] 이 policies.dart 에 없음')
# V4: defaultShowCompleted 의 표시가 하나이고 Q87 과 같다
d_sc = doc_of('defaultShowCompleted')
tags_sc = set(re.findall(r'\[(추정|미확인)\]', d_sc))
q87 = [l for l in read('docs/open-questions.md').splitlines() if l.startswith('| Q87 ')]
q87_tag = set(re.findall(r'defaultShowCompleted`?,?\s*`?\[(추정|미확인)\]', q87[0])) if q87 else set()
if len(tags_sc) != 1 or (q87_tag and q87_tag != tags_sc):
    bad3.append(f'V4 defaultShowCompleted 표시 코드 {sorted(tags_sc)} · Q87 {sorted(q87_tag)}')
else:
    notes3.append(f'V4 defaultShowCompleted 표시 {sorted(tags_sc)} = Q87 {sorted(q87_tag) or "(Q87 에 표시 글자 없음)"}')
# [추정] 문구는 policies 의 String 상수 한 곳, screen_strings 가 가져다 쓴다(다시 적지 않음)
ss = read('app/lib/app/screen_strings.dart')
lib_files = [l for l in sh('git', 'ls-files', 'app/lib').splitlines() if l.endswith('.dart') and not l.endswith('policies.dart')]
for txt in ['작업이 완료되었습니다.', '기한 초과', '날짜 없음', '태그 없음']:
    hits = [f for f in lib_files if f"'{txt}'" in read(f)]
    if hits:
        bad3.append(f'[추정] 문구 「{txt}」 를 policies.dart 밖에 다시 적음: {hits}')
# 6A-1 검수에서 옮김: 결A1(글 없는 ↶)로 이 안내 문구가 없어졌다. 상수도 문구도 남지 않아야 한다(죽은 글 0).
if 'taskCompletedNoticeText' in ss or 'taskCompletedNoticeText' in pol:
    bad3.append('없앤 완료 안내 문구(taskCompletedNoticeText)가 남아 있음')
# 150ms 는 완료 갱신 모듈의 이름 있는 상수
if not re.search(r'Duration\(milliseconds:\s*150\)', read('app/lib/core/rules/list_rules/complete_refresh.dart')):
    bad3.append('complete_refresh.dart 에 150ms 상수 없음')
# 금지 숫자(계약 단계 0): 3000·5000·15000 을 lib/data·features·platform·app 에 쓰지 않는다
num_hits = []
for f in lib_files:
    if re.match(r'app/lib/(data|features|platform|app)/', f):
        body = re.sub(r'//[^\n]*', '', read(f))
        if re.search(r'(?<![\w.])(3000|5000|15000)(?![\w])', body):
            num_hits.append(f)
if num_hits:
    bad3.append(f'3000·5000·15000 숫자: {num_hits}')
if bad3:
    F('A3', '; '.join(bad3))
else:
    P('A3', f"새 값 표의 policies.dart 상수 {len(in_policies)}개(V3 showChecklistItemsInSmartLists 포함)에 § 와 표시, newTaskAtTop·priorityGroupNames(적용 뒤)·sortDirectionChoiceKeys 는 모듈 자리, 머리 번호 줄 이름 모두 파일 안, "
            f"[추정] 문구 다시 적음 0, 150ms 모듈 상수, 금지 숫자 0. {'; '.join(notes3)}")

# ---- A5 -------------------------------------------------------------------------------------------
sup = sh('git', 'diff', '--stat', f'{BASE}..{END}', '--', 'supabase').strip()
(P if not sup else F)('A5', f"git diff {BASE}..{END} -- supabase 비어 있음" if not sup else f"supabase 가 바뀜: {sup[:200]}")

# ---- A65 ------------------------------------------------------------------------------------------
dev_imp = sh('grep', '-rln', '--include=*.dart', '-E', r"import '[^']*dev/", 'app/lib').split()
outside = sorted(f for f in dev_imp if not f.startswith('app/lib/dev/'))
dev_changed = sh('git', 'diff', '--name-only', f'{BASE}..{END}', '--', 'app/lib/dev').strip()
want_tests = ['reset_password_test.dart', 'auth_probe_test.dart', 'auth_link_state_test.dart']
t65 = {w: [t for t in vm['tests'] if t[0].endswith(w)] for w in want_tests}
t65_ok = all(v and all(t[2] == 'success' for t in v) for v in t65.values())
if outside == ['app/lib/app/app.dart', 'app/lib/main.dart'] and not dev_changed and t65_ok:
    P('A65', f"lib/dev 밖 가져오기 = main.dart·app.dart 뿐, {BASE}..{END} lib/dev 변경 0, " + ', '.join(f'{k} {len(v)}개 통과' for k, v in t65.items()))
else:
    F('A65', f"lib/dev 밖 가져오기 {outside}, lib/dev 변경 {dev_changed or 0}, 테스트 {[(k, len(v)) for k, v in t65.items()]}")

# ---- A59 (10.4 파일·마커) ---------------------------------------------------------------------------
inbox = read('app/lib/features/task_list/inbox_screen.dart')
bad59 = []
if 'quickInputBlockBlankTitle' not in inbox: bad59.append('quickInputBlockBlankTitle')
if 'Q61' not in inbox: bad59.append('Q61 주석')
if not re.search(r"Semantics\(\s*label:\s*'저장',\s*container:\s*true", inbox): bad59.append("저장 Semantics container: true")
if 'Q72 임시' not in read('app/lib/app/auth_gate.dart'): bad59.append('auth_gate Q72 임시')
for f in ('app/lib/data/sync/background_pull.dart', 'app/lib/platform/background_sync/android/background_sync_android.dart'):
    if 'Q76' not in read(f): bad59.append(f'{f} Q76')
names = [t[1] for t in vm['tests']]
for rx in [r'SAVE-A11Y.*variant: TargetPlatform\.android', r'SAVE-A11Y.*variant: TargetPlatform\.iOS', r'SAVE-A11Y.*variant: TargetPlatform\.macOS',
           r'네트워크 오류로 실패해도 받은편지함', r'로그아웃\(null\)', r'Q72', r'Q65', r'Q69', r'Q70', r'Q71', r'Q76',
           r'00 §8\.2 앱이 /dev 와 /reset-password 경로를 연다 \(']:
    if not any(re.search(rx, n) for n in names): bad59.append(f'테스트 이름 {rx}')
for suite in ('inbox_errors_test', 'inbox_notices_test', 'offline_cold_start_test', 'sync_session_recovery_test', 'resume_refresh_test', 'insert_row_rejected_test', 'edit_dialog_test'):
    if not any(suite in t[0] for t in vm['tests']): bad59.append(f'스위트 {suite}')
pol_base = sh('git', 'show', f'{BASE}:app/lib/core/rules/policies/policies.dart')
def const_list(src, name):
    """`const List<String> 이름 = [ … ];` 의 (타입, 값 목록). 값만 비교하려는 것이다: 줄 나눔·끝 쉼표·주석은 보지 않는다(2026-12-24, dart format 이 선언을
    여러 줄로 나눠도 값이 같으면 통과). 값 자리에 문자열이 아닌 것이 있거나 선언을 못 찾으면 None(= FAIL)."""
    m = re.search(r'^const\s+(List<String>)\s+' + name + r'\s*=\s*\[(.*?)\]\s*;', src, re.M | re.S)
    if not m: return None
    body = re.sub(r'//[^\n]*', '', m.group(2))
    if re.sub(r"'[^'\\$]*'|[\s,]", '', body): return None
    return m.group(1), re.findall(r"'([^'\\$]*)'", body)
for nm in ('menuItemOrder', 'smartListMenuOrder'):
    a = const_list(pol_base, nm); b = const_list(pol, nm)
    if not a or not b or a != b: bad59.append(f'{nm} 값이 바뀜')
(P if not bad59 else F)('A59', '10.4 파일·마커·테스트 이름·스위트·menuItemOrder/smartListMenuOrder 값 그대로' if not bad59 else f'빠짐: {bad59}')

# ---- 단위로만 판정하는 기준 (A44·A47·A52·A54, 8장) --------------------------------------------------------
def suite_tests(path_end):
    return [t for t in vm['tests'] if t[0].endswith(path_end)]
unit = {
    'A44': ('features/task_list/complete_test.dart', r'150|접근성|되돌리기|undoNotice|안내'),
    'A47': ('data/sync/complete_test.dart', r'다른 기기|충돌|version|§8\.3'),
    'A52': ('data/sync/complete_test.dart', r'한도|LIMIT|T5|목록이 없'),
    'A54': ('core/rules/list_rules/completed_section_test.dart', r'오늘|어제'),
}
for k, (f, rx) in unit.items():
    ts = suite_tests(f) or [t for t in vm['tests'] if t[0].endswith(f.split('/')[-1])]
    hit = [t for t in ts if re.search(rx, t[1])]
    bad = [t for t in ts if t[2] != 'success']
    if hit and not bad:
        P(k, f"(단위·위젯, 명세 추적으로 판정) {f} 통과 {len(ts)}개, 이 기준에 해당하는 이름 {len(hit)}개: {hit[0][1][:70]}")
    else:
        F(k, f"{f}: 테스트 {len(ts)}개, 해당 이름 {len(hit)}개, 실패 {len(bad)}")

if failed:
    raise SystemExit(1)
PY
