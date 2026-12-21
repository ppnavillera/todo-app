#!/usr/bin/env bash
# 스프린트 4B-1 정적 검사 (평가자 작성, 계약 harness/contracts/sprint-4B-1.md 4장).
# 기준: A1(analyze·VM·Chrome core·뉴욕 시간대, 테스트 이름 §) · A2(새 패키지·fonts·.env·비밀 꼴·sweep) · A3(새 값 표의 자리·표시)
#       · A5(서버 변경 없음) · A6(정책 값 다시 적기) · A7d(V9: wal 시험 diff·전역 설정·retry/skip 꼴) · A14·A15(단위 테스트 있음·통과)
#       · A35(sprint-4A-2.sh 비교 끝 70586dc).
# 비교 범위는 고정한다: BASE = 계약 머리의 BASE(57e06b8). 비밀 꼴은 70586dc..HEAD(계약 A2·C10).
#   END 를 두지 않는 곳(A2 비밀 꼴·A5·A6)은 HEAD 까지 본다 — 뒤 스프린트에서 이 스크립트를 다시 쓸 때는 END 를 고정한다(평가자 몫).
# SPRINT4B1_REUSE=1 이면 flutter 실행 대신 artifacts/sprint-4B-1-r1-* 결과를 읽는다(같은 회차 안에서 다시 판정할 때).
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1. 서버에 닿지 않는다.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"

BASE=57e06b8
SECRET_FROM=70586dc
P=sprint-4B-1-r1
[ "${SPRINT4B1_REUSE:-}" = 1 ] || P=sprint-4B-1-runall

cd "$APP" || exit 1
if [ "${SPRINT4B1_REUSE:-}" = 1 ] && [ -f "$ART/$P-vm.json" ]; then
  rc_an=0; grep -q 'No issues found' "$ART/$P-analyze.log" || rc_an=1
  rc_vm=$(sed -n 's/^vm rc=//p' "$ART/$P-static.sum"); rc_ch=$(sed -n 's/^chrome rc=//p' "$ART/$P-static.sum"); rc_ny=$(sed -n 's/^ny rc=//p' "$ART/$P-static.sum")
else
  flutter analyze >"$ART/$P-analyze.log" 2>&1; rc_an=$?
  flutter test --reporter json >"$ART/$P-vm.json" 2>"$ART/$P-vm.err"; rc_vm=$?
  flutter test --platform chrome --reporter json test/core >"$ART/$P-chrome.json" 2>"$ART/$P-chrome.err"; rc_ch=$?
  TZ=America/New_York flutter test --reporter json test/core test/data test/architecture >"$ART/$P-ny.json" 2>"$ART/$P-ny.err"; rc_ny=$?
fi
cd "$ROOT" || exit 1
bash harness/tools/sweep_check.sh >"$ART/sprint-4B-1-sweep.log" 2>&1; rc_sw=$?

RC_AN=$rc_an RC_VM=$rc_vm RC_CH=$rc_ch RC_NY=$rc_ny RC_SW=$rc_sw BASE=$BASE SFROM=$SECRET_FROM PFX=$P ROOT="$ROOT" ART="$ART" python3 -I - <<'PY'
import json, os, re, subprocess
ROOT, ART, BASE, SFROM, PFX = os.environ['ROOT'], os.environ['ART'], os.environ['BASE'], os.environ['SFROM'], os.environ['PFX']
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
        elif t == 'testStart':
            names[e['test']['id']] = (files.get(e['test']['suiteID'], ''), e['test']['name'])
        elif t == 'testDone' and not e.get('hidden'):
            res[e['testID']] = 'skip' if e.get('skipped') else e.get('result')
    out = []
    for i, r in res.items():
        f, n = names.get(i, ('', ''))
        out.append((f.split('/app/test/')[-1], n, r))
    return out

# ---- A1 ------------------------------------------------------------------------------------------
vm = suite(os.path.join(ART, f'{PFX}-vm.json')) or []
ch = suite(os.path.join(ART, f'{PFX}-chrome.json')) or []
ny = suite(os.path.join(ART, f'{PFX}-ny.json')) or []
cnt = lambda s, r: sum(1 for x in s if x[2] == r)
no_sec = [n for f, n, r in vm if '§' not in n and not n.startswith('(')]
rc = {k: int(os.environ[k]) for k in ('RC_AN', 'RC_VM', 'RC_CH', 'RC_NY')}
if all(v == 0 for v in rc.values()) and cnt(vm, 'success') > 0 and cnt(vm, 'error') + cnt(vm, 'failure') == 0 and not no_sec:
    P('A1', f"analyze 0, VM {cnt(vm,'success')}·Chrome core {cnt(ch,'success')}·뉴욕 {cnt(ny,'success')} 통과(실패 0), § 없는 테스트 이름 0")
else:
    F('A1', f"rc {rc}, VM 실패 {cnt(vm,'error')+cnt(vm,'failure')}, § 없는 이름 {len(no_sec)} {no_sec[:3]} → artifacts/{PFX}-*")

# ---- A2 ------------------------------------------------------------------------------------------
def deps(text):
    names, block = set(), None
    for line in text.splitlines():
        m = re.match(r'^([a-z_]+):', line)
        if m:
            block = m.group(1)
            continue
        m = re.match(r'^  ([a-z_][a-z0-9_]*):', line)
        if m and block in ('dependencies', 'dev_dependencies'):
            names.add(m.group(1))
    return names
pub_base = sh('git', 'show', f'{BASE}:app/pubspec.yaml')
# 4B-3 검수에서 갱신(계약 10.1): 작업 트리 대신 4B-1 의 마지막 평가 대상 앱 커밋 80ea9b2 의 pubspec 으로 비교한다.
pub_now = sh('git', 'show', '80ea9b2:app/pubspec.yaml')
new_pk = sorted(deps(pub_now) - deps(pub_base))
fonts_changed = re.findall(r'fonts:.*', pub_base, re.S) != re.findall(r'fonts:.*', pub_now, re.S)
env_tracked = [f for f in sh('git', 'ls-files').splitlines() if re.search(r'(^|/)\.env', f) and not f.endswith('.env.example')]
env_extra = []
for d in ('', 'app'):
    for f in os.listdir(os.path.join(ROOT, d)):
        if f.startswith('.env') and f not in ('.env', '.env.test', '.env.example'):
            env_extra.append(os.path.join(d, f))
# 앱·서버·명세: 4A-2 와 같은 넓은 꼴(맨 service_role 글자 포함). 하네스: 값 모양이 붙을 때만(평가 기록·계약의 설명 글자는 걸리지 않게, 3B·3C 방식).
wide_rx = r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_|service_role'
strict_rx = r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}|sb_secret_[A-Za-z0-9_-]{8,}|service_role\s*[:=]\s*["\']?[A-Za-z0-9_.\-]{20,}'
def added_lines(*paths):
    d = sh('git', 'diff', f'{SFROM}..HEAD', '--', *paths)
    return [l for l in d.splitlines() if l.startswith('+') and not l.startswith('+++')]
wide_hits = sum(1 for l in added_lines('app', 'supabase', 'docs') if re.search(wide_rx, l))
strict_hits = sum(1 for l in added_lines('harness', ':(exclude)harness/checks/sprint-4B-1.sh') if re.search(strict_rx, l))
msg_hits = len(re.findall(r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_[A-Za-z0-9_-]{8,}', sh('git', 'log', '--format=%B', f'{SFROM}..HEAD')))
sweep = int(os.environ['RC_SW'])
if not new_pk and not fonts_changed and not env_tracked and not env_extra and wide_hits == 0 and strict_hits == 0 and msg_hits == 0 and sweep == 0:
    P('A2', f"{BASE}..지금 pubspec 새 패키지 0·fonts 절 변경 0, 새 .env* 0, {SFROM}..HEAD 추가 줄(앱·서버·명세·하네스)·커밋 메시지의 비밀 꼴 0, sweep_check 종료 0")
else:
    F('A2', f"새 패키지 {new_pk}, fonts 변경 {fonts_changed}, 추적 .env {env_tracked}, 새 .env {env_extra}, 비밀 꼴 앱 {wide_hits}·하네스 {strict_hits}·메시지 {msg_hits}, sweep {sweep} → artifacts/sprint-4B-1-sweep.log")

# ---- A3 (8장 새 값 표) -------------------------------------------------------------------------------
pol = read('app/lib/core/rules/policies/policies.dart')
def doc_of(name, text):
    # 한 주석 묶음이 바로 아래 여러 상수에 걸리는 꼴(예: 「날짜 및 주의사항」·「설명」)도 같은 주석으로 본다.
    m = re.search(r'((?:^[ \t]*///.*\n)+)(?:[ \t]*const [^\n]*\n)*[ \t]*(?:const|final)[^\n]*\b' + re.escape(name) + r'\b', text, re.M)
    return m.group(1) if m else ''
TAGS = {'추정': r'\[추정', '미확인': r'\[미확인', '확인': r'\[확인'}
want = {'unpinAlsoUnpinsDescendants': '미확인', 'markdownMarkersForConfirm': '추정', 'markdownConfirmDontAskAgain': '추정',
        'checklistToTextAppendsItemsToBody': '추정', 'movedTaskTakesDescendants': '추정', 'closeFlushesPendingAutosave': '추정',
        'detailPanelOnlyWhenOpen': '추정', 'noticeToastDuration': '미확인', 'inputHintColor': '추정'}
bad3 = []
for n, tag in want.items():
    d = doc_of(n, pol)
    kinds = {k for k, rx in TAGS.items() if re.search(rx, d)}
    if not d or '§' not in d or kinds != {tag}:
        bad3.append(f'{n}:{sorted(kinds) or "주석 없음"}')
# 머리 번호 줄에는 policies.dart 안에 있는 이름만 (4A-2 규칙)
head = re.findall(r'^/// 스프린트 4B-1:.*\n(?:^///.*\n)*', pol, re.M)
head_names = re.findall(r'\[([A-Za-z_][A-Za-z0-9_]*)\]', ''.join(head))
missing_head = [n for n in head_names if not re.search(r'(?:const|final)[^\n]*\b' + n + r'\b', pol)]
gone = [n for n in ('checklistLastCheckCompletesRepeatingTask', 'walSwitchMaxWaitMs') if n in pol]
unc = read('app/lib/core/rules/list_rules/checklist_uncheck.dart')
c420 = re.search(r'///.*\n(?:///.*\n)*\s*const Duration checklistUncheckRefreshDelay = Duration\(milliseconds: 420\)', unc)
c420_doc = doc_of('checklistUncheckRefreshDelay', unc) + unc[:unc.find('const Duration')]
ss = read('app/lib/app/screen_strings.dart')
strings = {'detailDatePlaceholder': '[확인: 원본 화면', 'detailBodyHint': '[확인: 원본 화면', 'tagFieldHint': '[확인: 원본 화면', 'moveTitle': '[확인: 원본 화면',
           'moveSearchHint': '[확인: 원본 화면', 'tagAddTitle': '[확인: 원본 화면', 'dialogOk': '[확인: 원본 화면', 'detailMenuPin': '[확인: 원본 화면',
           'menuTag': '[확인: 원본 화면', 'menuConvertToNote': '[확인: 원본 화면', 'itemAddHint': '[임시, Q84', 'pinnedToast': '[확인: 보조 도구(apktool)',
           'unpinnedToast': '[확인: 보조 도구(apktool)', 'menuConvertToTask': '(새로 정함, Q8)', 'convertedToNote': '(새로 정함, Q8)',
           'convertedToTask': '(새로 정함, Q8)', 'convertBlockedByChildren': '(새로 정함, Q8)', 'markdownConfirmTitle': '[확인: 보조 도구(apktool)',
           'markdownConfirmBody': '[확인: 보조 도구(apktool)', 'markdownConfirmContinue': '[확인: 보조 도구(apktool)', 'emptyTitleText': '[임시, Q84'}
bad_s = []
for n, tag in strings.items():
    d = doc_of(n, ss)
    marks = re.findall(r'\[확인[^\]]*\]|\[추정\]|\[미확인\]|\[임시[^\]]*\]|\(새로 정함[^)]*\)', d)
    if tag not in d or len({re.sub(r'[,:].*', '', m) for m in marks}) != 1:
        bad_s.append(f'{n}:{marks}')
if not bad3 and not missing_head and not gone and c420 and '[확인' in c420_doc and not bad_s:
    P('A3', f"새 정책 상수 {len(want)}개 § 와 표시 하나(계약 8장 표와 같음), 머리 줄 이름 {len(head_names)}개 모두 있음, walSwitchMaxWaitMs·반복 자동 완료 상수 없음, 420ms 는 checklist_uncheck.dart [확인] 모듈 상수, 화면 문구 {len(strings)}개 표시 하나")
else:
    F('A3', f"정책 {bad3}, 머리 줄에만 있는 이름 {missing_head}, 없어야 할 상수 {gone}, 420 상수 {bool(c420)}, 문구 {bad_s}")

# ---- A5 ------------------------------------------------------------------------------------------
sup = sh('git', 'diff', '--stat', f'{BASE}..HEAD', '--', 'supabase').strip()
(P if not sup else F)('A5', f"git diff {BASE}..HEAD -- supabase 비어 있음" if not sup else f"supabase 가 바뀜: {sup[:200]}")

# ---- A6 ------------------------------------------------------------------------------------------
rx6 = re.compile(r'(?<![0-9A-Za-z_.])(19|199|99|999|420|1800|3000|5000|15000)(?![0-9])')
scope = ['app/lib/features/task_detail', 'app/lib/features/menu', 'app/lib/data/sync', 'app/lib/data/local', 'app/lib/features/common',
         'app/lib/app/detail_host.dart', 'app/lib/app/layout.dart', 'app/lib/features/task_list/task_row.dart'] + \
        [f'app/lib/core/rules/list_rules/{n}.dart' for n in ('content_normalize', 'detail_dirty', 'empty_purge', 'checklist_split', 'markdown_markers',
                                                              'checklist_order', 'checklist_uncheck', 'pin_targets', 'move_target')]
hits6 = []
for p in scope:
    full = os.path.join(ROOT, p)
    files = [full] if p.endswith('.dart') else [os.path.join(dp, f) for dp, _, fs in os.walk(full) for f in fs if f.endswith('.dart') and not f.endswith('.g.dart')]
    for f in files:
        for no, line in enumerate(open(f, encoding='utf-8'), 1):
            code = line.split('//')[0]
            if rx6.search(code):
                rel = os.path.relpath(f, ROOT)
                if rel.endswith('checklist_uncheck.dart') and 'checklistUncheckRefreshDelay' in code:
                    continue
                hits6.append(f'{rel}:{no}')
menu = read('app/lib/features/menu/menu_panel.dart')
menu_ok = 'Duration(milliseconds: 1800)' not in menu and 'noticeToastDuration' in menu
if not hits6 and menu_ok:
    P('A6', f"바뀐 파일 {len(scope)}곳(task_detail·menu·data/sync·data/local·새 list_rules 등)에 19·199·99·999·420·1800·3000·5000·15000 직접 쓰기 0(예외: checklist_uncheck.dart 420 이름 상수), menu_panel 은 noticeToastDuration")
else:
    F('A6', f"직접 쓰인 곳 {hits6[:8]}, menu_panel 상수 사용 {menu_ok}")

# ---- A7d (V9) ------------------------------------------------------------------------------------
wal = sh('git', 'diff', f'{BASE}..HEAD', '--', 'app/test/data/local/wal_concurrency_test.dart')
wl = [l for l in wal.splitlines() if (l.startswith('+') or l.startswith('-')) and not l.startswith(('+++', '---'))]
removed = [l[1:].strip() for l in wl if l.startswith('-')]
added = [l[1:].strip() for l in wl if l.startswith('+')]
ok_removed = removed == ['final plain = DriftLocalStore(AppDatabase(NativeDatabase(File(path))));']
allowed_added = {'final plain = DriftLocalStore(', 'AppDatabase(', 'NativeDatabase(', 'File(path),', 'setup: (db) =>',
                 "db.execute('PRAGMA busy_timeout=$sqliteBusyTimeoutMs'),", '),', ');'}
other_added = [a for a in added if a not in allowed_added and not a.startswith('//')]
glob_cfg = [f for f in sh('git', 'ls-files', 'app').splitlines() if f.endswith('dart_test.yaml') or f.endswith('flutter_test_config.dart')]
glob_cfg += [p for p in ('app/dart_test.yaml',) if os.path.exists(os.path.join(ROOT, p))]
base_tests = set(sh('git', 'ls-tree', '-r', '--name-only', BASE, 'app/test').split())
weak = []
for f in base_tests:
    d = sh('git', 'diff', f'{BASE}..HEAD', '--', f)
    for l in d.splitlines():
        if l.startswith('+') and not l.startswith('+++') and re.search(r'\b(retry|skip|timeout)\s*:|@(Retry|Timeout|Tags|Skip)\b', l):
            weak.append(f)
if ok_removed and not other_added and not glob_cfg and not weak:
    P('A7d', f"V9: wal 시험 바뀐 줄 = plain 연결을 여는 줄에 busy_timeout(sqliteBusyTimeoutMs) 하나 + 주석 {sum(1 for a in added if a.startswith('//'))}줄, expect·이름·시나리오 변경 0, 전역 설정 파일 0, BASE 시험 파일의 retry/skip/timeout/@Retry/@Timeout/@Tags/@Skip 새 줄 0")
else:
    F('A7d', f"지운 줄 {removed}, 허용 밖 추가 {other_added[:5]}, 전역 설정 {glob_cfg}, 약화 꼴 {sorted(set(weak))[:5]}")

# ---- A14·A15 (단위만, passes 와 무관) ---------------------------------------------------------------
def group(prefixes):
    xs = [x for x in vm if any(x[0].endswith(p) for p in prefixes)]
    return len(xs), sum(1 for x in xs if x[2] == 'success'), sum(1 for x in xs if '§' in x[1])
n14 = group(['core/rules/list_rules/empty_purge_test.dart', 'data/sync/purge_empty_test.dart'])
n15 = group(['features/task_detail/save_validation_test.dart'])
for i, (n, ok, sec) in (('A14', n14), ('A15', n15)):
    (P if n and n == ok == sec else F)(i, f"단위 {n}개 · 통과 {ok} · § 이름 {sec} (ITEM-142·143 passes 와 무관)")

# ---- A35 -----------------------------------------------------------------------------------------
s42 = read('harness/checks/sprint-4A-2.sh')
(P if re.search(r'^END=70586dc$', s42, re.M) else F)('A35', 'sprint-4A-2.sh 비교 끝 END=70586dc (HEAD 아님)')

raise SystemExit(1 if failed else 0)
PY
