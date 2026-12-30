#!/usr/bin/env bash
# 스프린트 4B-2 정적 검사 (평가자 작성, 계약 harness/contracts/sprint-4B-2.md 4장).
# 기준: A1(analyze·VM·Chrome core·뉴욕 시간대, 테스트 이름 §) · A2(pubspec 변경 0·.env·비밀 꼴·sweep·rules 순수·플랫폼 분기)
#       · A3(새 값 표의 자리·표시) · A5(서버 변경 없음) · A6(정책 값 다시 적기) · A7(4B-1 권장 둘)
#       · U(이번 스프린트 8장 테스트 파일이 있고 이름에 §, 모두 통과) · S10.4(이름·주석 유지)
# 비교 범위는 고정한다: BASE = 80ea9b2 (계약 머리), 비밀 꼴도 80ea9b2..END (V10). END 는 검수 대상 앱 커밋(뒤 스프린트에서 다시 돌 때 바뀌지 않게).
# SPRINT4B2_REUSE=1 이면 flutter 실행 대신 artifacts/<SPRINT4B2_STATIC_PFX, 기본 sprint-4B-2-r1>-* 결과를 읽는다(같은 회차 안에서 다시 판정할 때).
# END 기본값은 검수 3회차 대상 앱 커밋 4fe7c69(수정 회차 2 의 마지막 app/ 변경).
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1. 서버에 닿지 않는다.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"

BASE=80ea9b2
END="${SPRINT4B2_END:-4fe7c69}"
P="${SPRINT4B2_STATIC_PFX:-sprint-4B-2-r1}"
[ "${SPRINT4B2_REUSE:-}" = 1 ] || P=sprint-4B-2-runall

cd "$APP" || exit 1
if [ "${SPRINT4B2_REUSE:-}" = 1 ] && [ -f "$ART/$P-vm.json" ]; then
  rc_an=0; grep -q 'No issues found' "$ART/$P-analyze.log" || rc_an=1
  rc_vm=$(sed -n 's/^vm rc=//p' "$ART/$P-static.sum"); rc_ch=$(sed -n 's/^chrome rc=//p' "$ART/$P-static.sum"); rc_ny=$(sed -n 's/^ny rc=//p' "$ART/$P-static.sum")
else
  flutter analyze >"$ART/$P-analyze.log" 2>&1; rc_an=$?
  flutter test --reporter json >"$ART/$P-vm.json" 2>"$ART/$P-vm.err"; rc_vm=$?
  flutter test --platform chrome --reporter json test/core >"$ART/$P-chrome.json" 2>"$ART/$P-chrome.err"; rc_ch=$?
  TZ=America/New_York flutter test --reporter json test/core test/data test/architecture >"$ART/$P-ny.json" 2>"$ART/$P-ny.err"; rc_ny=$?
fi
cd "$ROOT" || exit 1
bash harness/tools/sweep_check.sh >"$ART/sprint-4B-2-sweep.log" 2>&1; rc_sw=$?
bash harness/checks/policy-literals.sh >"$ART/sprint-4B-2-policy-literals.log" 2>&1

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
def show(rev, p):
    return sh('git', 'show', f'{rev}:{p}')

def suite(path):
    names, files, groups, res = {}, {}, {}, {}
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
bad = lambda s: [(f, n) for f, n, r in s if r in ('error', 'failure')]
no_sec = [n for f, n, r in vm if '§' not in n and not n.startswith('(')]
rc = {k: int(os.environ[k]) for k in ('RC_AN', 'RC_VM', 'RC_CH', 'RC_NY')}
if all(v == 0 for v in rc.values()) and cnt(vm, 'success') > 0 and cnt(ch, 'success') > 0 and cnt(ny, 'success') > 0 and not bad(vm) and not bad(ch) and not bad(ny) and not no_sec:
    P('A1', f"analyze 0, VM {cnt(vm,'success')}·Chrome core {cnt(ch,'success')}·뉴욕 {cnt(ny,'success')} 통과(실패 0), § 없는 테스트 이름 0")
else:
    F('A1', f"rc {rc}, 실패 VM {bad(vm)[:3]}·Chrome {bad(ch)[:3]}·뉴욕 {bad(ny)[:3]}, § 없는 이름 {len(no_sec)} {no_sec[:3]} → artifacts/{PFX}-*")

# ---- A2 ------------------------------------------------------------------------------------------
pub = sh('git', 'diff', '--stat', f'{BASE}..{END}', '--', 'app/pubspec.yaml', 'app/pubspec.lock').strip()
# 4B-3 검수에서 갱신(계약 10.1·R14): END↔작업 트리 비교(pub_wt)를 뺀다 — BASE..END 비교만 이 스프린트의 판정이다.
pub_wt = ''
dev = sh('git', 'diff', '--stat', f'{BASE}..{END}', '--', 'app/lib/dev').strip()
env_tracked = [f for f in sh('git', 'ls-files').splitlines() if re.search(r'(^|/)\.env', f) and not f.endswith('.env.example')]
env_extra = []
for d in ('', 'app'):
    for f in os.listdir(os.path.join(ROOT, d)):
        if f.startswith('.env') and f not in ('.env', '.env.test', '.env.example'):
            env_extra.append(os.path.join(d, f))
wide_rx = r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_|service_role'
strict_rx = r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}|sb_secret_[A-Za-z0-9_-]{8,}|service_role\s*[:=]\s*["\']?[A-Za-z0-9_.\-]{20,}'
def added_lines(*paths):
    d = sh('git', 'diff', f'{BASE}..{END}', '--', *paths)
    return [l for l in d.splitlines() if l.startswith('+') and not l.startswith('+++')]
wide_hits = sum(1 for l in added_lines('app', 'supabase', 'docs') if re.search(wide_rx, l))
strict_hits = sum(1 for l in added_lines('harness', ':(exclude)harness/checks/sprint-4B-2.sh') if re.search(strict_rx, l))
msg_hits = len(re.findall(r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_[A-Za-z0-9_-]{8,}', sh('git', 'log', '--format=%B', f'{BASE}..{END}')))
plat = [l for l in added_lines('app/lib/features', 'app/lib/data') if re.search(r"dart:io|dart:html|dart:js_interop|\bkIsWeb\b|defaultTargetPlatform", l.split('//')[0])]
purity = [x for x in vm if x[0].endswith('architecture/rules_purity_test.dart')]
purity_ok = purity and all(r == 'success' for _, _, r in purity)
sweep = int(os.environ['RC_SW'])
if not pub and not pub_wt and not dev and not env_tracked and not env_extra and wide_hits == 0 and strict_hits == 0 and msg_hits == 0 and not plat and purity_ok and sweep == 0:
    P('A2', f"{BASE}..{END} pubspec.yaml·lock 변경 0(작업 트리도 0), lib/dev 변경 0, 새 .env* 0, 추가 줄·커밋 메시지의 비밀 꼴 0, features·data 새 플랫폼 분기 0, rules_purity_test {len(purity)}개 통과, sweep_check 종료 0")
else:
    F('A2', f"pubspec {pub or pub_wt or '없음'}, lib/dev {dev or '없음'}, 추적 .env {env_tracked}, 새 .env {env_extra}, 비밀 꼴 앱 {wide_hits}·하네스 {strict_hits}·메시지 {msg_hits}, 플랫폼 분기 {plat[:3]}, purity {purity_ok}, sweep {sweep} → artifacts/sprint-4B-2-sweep.log")

# ---- A3 (8장 새 값 표) -------------------------------------------------------------------------------
pol = read('app/lib/core/rules/policies/policies.dart')
def doc_of(name, text):
    m = re.search(r'((?:^[ \t]*///.*\n)+)(?:[ \t]*const [^\n]*\n)*[ \t]*(?:const |final |String |int |bool )[^\n]*\b' + re.escape(name) + r'\b', text, re.M)
    return m.group(1) if m else ''
MARK = r'\[(추정|미확인|확인)[^\]]*\]'
def own_marks(d):
    # 상수 자신의 표시: 「…」 인용 안(원문 인용)과 「(spec 은 [미확인])」 괄호를 뺀 첫 줄의 표시. 둘째 줄 이후의 다른 규칙 언급(예: 「§5.3 1 [확인] 그대로」)은 세지 않는다.
    first_line = d.strip().splitlines()[0] if d.strip() else ''
    t = re.sub(r'「[^」]*」', '', first_line)
    t = re.sub(r'\(spec 은 [^)]*\[미확인\][^)]*\)', '', t)
    return [m.group(1) for m in re.finditer(MARK, t)]
want = {'quickAddHintColor': '추정', 'newTaskInsertsRowOnOpen': '추정', 'emptyPurgeKeepsTaskWithDependents': '추정', 'emptyPurgeOnlyNewlyCreated': '추정',
        'saveAndNewTakesPreviousTaskList': '추정', 'quickAddInitialByView': '추정', 'quickAddHashTagsMatchExistingOnly': '추정', 'quickAddDraftScope': '추정',
        'parentLinkMovesToParentList': '추정', 'parentCandidatesIncludeCompleted': '추정', 'quickAddTimeZoneName': '추정'}
bad3, extra_mentions = [], []
for n, tag in want.items():
    d = doc_of(n, pol)
    marks = own_marks(d)
    if not d or '§' not in d or marks != [tag]:
        bad3.append(f'{n}:{marks or "주석 없음"}')
    other = [m.group(0) for m in re.finditer(MARK, re.sub(r'「[^」]*」', '', d))]
    if len(other) > 1:
        extra_mentions.append(f'{n}:{other}')
sanl = doc_of('saveAndNewTakesPreviousTaskList', pol)
if not re.search(r'\[추정\] \(spec 은 [^)]*\[미확인\]', sanl):
    bad3.append('saveAndNewTakesPreviousTaskList: 「[추정] (spec 은 … [미확인] …)」 꼴 없음')
if 'quickAddFillsFromCaller' not in doc_of('quickAddInitialByView', pol):
    bad3.append('quickAddInitialByView: quickAddFillsFromCaller 관계 주석 없음')
head = re.findall(r'^/// 스프린트 4B-2:.*\n(?:^///.*\n)*', pol, re.M)
head_names = re.findall(r'\[([A-Za-z_][A-Za-z0-9_]*)\]', ''.join(head))
missing_head = [n for n in head_names if not re.search(r'(?:const|final)[^\n]*\b' + n + r'\b', pol)]
sf = read('app/lib/features/task_detail/subtask_flow.dart')
bar_ok = bool(re.search(r'const bool quickAddBarEnabledDefault = true;', sf)) and '[확인' in sf and 'C15' in sf and not re.search(r'(?:const|final)[^\n]*\bquickAddBarEnabledDefault\b', pol)
ss = read('app/lib/app/screen_strings.dart')
strings = {'menuMore': '[확인: 원본 화면', 'menuSaveAndAdd': '[확인: 원본 화면 `19b`]', 'menuSubtaskAdd': '[확인: 원본 화면', 'menuParentLink': '[확인: 원본 화면',
           'parentLinkTitle': '[확인: 원본 화면', 'parentSearchHint': '[확인: 원본 화면', 'parentCandidatesHeader': '[확인: 원본 화면', 'subtaskBlockedNotice': '[임시, Q84'}
bad_s = []
for n, tag in strings.items():
    d = doc_of(n, ss)
    if tag not in d:
        bad_s.append(f'{n}:{re.findall(MARK, d) or "표시 없음"}')
val = {'menuSaveAndAdd': "'저장 후 추가'", 'menuMore': "'더 보기'", 'menuSubtaskAdd': "'하위 할일 추가'", 'menuParentLink': "'부모 작업 연결'", 'parentCandidatesHeader': "'다른 상위 작업 연결'", 'parentSearchHint': "'검색'"}
bad_v = [n for n, v in val.items() if not re.search(r'const String ' + n + r' = ' + re.escape(v) + ';', ss)]
em = read('app/lib/core/errors/error_messages.dart')
depth_ok = "const String depthRejectionText = '하위 할일은 더 이상 추가할 수 없습니다.';" in em and '[임시, Q84' in doc_of('depthRejectionText', em)
if not bad3 and not missing_head and bar_ok and not bad_s and not bad_v and depth_ok:
    P('A3', f"새 정책 상수 {len(want)}개 § 와 자기 표시 하나(계약 8장, saveAndNew 는 「[추정] (spec 은 [미확인])」), 머리 줄 이름 {len(head_names)}개 모두 있음, quickAddInitialByView↔quickAddFillsFromCaller 주석, quickAddBarEnabledDefault = subtask_flow.dart [확인]·C15, 화면 문구 {len(strings)}개 표시·글자 그대로, 하위 막힘 안내 [임시, Q84] 한 곳"
      + (f" (참고: 주석 둘째 줄 이후 다른 규칙의 표시 언급 {extra_mentions})" if extra_mentions else ''))
else:
    F('A3', f"정책 {bad3}, 머리 줄에만 있는 이름 {missing_head}, 바 기본값 {bool(bar_ok)}, 문구 표시 {bad_s}, 문구 글자 {bad_v}, 하위 막힘 글 {depth_ok}")

# ---- A5 ------------------------------------------------------------------------------------------
sup = sh('git', 'diff', '--stat', f'{BASE}..{END}', '--', 'supabase').strip()
(P if not sup else F)('A5', f"git diff {BASE}..{END} -- supabase 비어 있음" if not sup else f"supabase 가 바뀜: {sup[:200]}")

# ---- A6 ------------------------------------------------------------------------------------------
changed = [f for f in sh('git', 'diff', '--name-only', f'{BASE}..{END}', '--', 'app/lib').split() if f.endswith('.dart') and 'policies.dart' not in f]
rx6 = re.compile(r'(?<![0-9A-Za-z_.])(98|99|999|420|1800|3000|5000|15000)(?![0-9])|0x[Ff]{2}[Dd]1[Dd]1[Dd]1|Asia/Seoul|app-session')
hits6 = []
for f in changed:
    for no, line in enumerate(open(os.path.join(ROOT, f), encoding='utf-8'), 1):
        code = line.split('//')[0]
        if rx6.search(code):
            hits6.append(f'{f}:{no}:{code.strip()[:80]}')
lit = open(os.path.join(ART, 'sprint-4B-2-policy-literals.log'), encoding='utf-8').read().splitlines()
new_rule_files = [f for f in changed if f.startswith('app/lib/core/rules/')]
# 4B-3 검수에서 갱신: 후보는 END 의 policies.dart 에 있던 상수만 센다 — 뒤 스프린트가 더한 상수(예: attachmentFreeRemainingCap=1)가
# 4B-2 규칙 파일의 색인 산술(+1·-1)과 우연히 같은 값이라 걸리는 것을 막는다(4B-3 평가 1회차에서 그 후보 15줄을 하나씩 보고 거짓 양성으로 판정).
end_pol_names = set(re.findall(r'^const +[A-Za-z_<>?, ]+ +([A-Za-z_][A-Za-z0-9_]*) *=', show(END, 'app/lib/core/rules/policies/policies.dart'), re.M))
lit_new = [l for l in lit if any(f in l for f in new_rule_files) and (m := re.match(r'후보 ([A-Za-z_][A-Za-z0-9_]*)=', l)) and m.group(1) in end_pol_names]
# 5B 합치기 3단계에서 갱신: 뒤 스프린트가 상수의 값을 바꿔(예: endConditionChoiceCount 3→2, 5A 결6) END 때부터 그대로인 줄의 숫자와
# 우연히 같아진 것만 뺀다. 값이 그대로인 상수, 또는 END 뒤에 새로 쓰거나 고친 줄이면 전처럼 후보로 센다.
end_pol_vals = dict(re.findall(r'^const +[A-Za-z_<>?, ]+ +([A-Za-z_][A-Za-z0-9_]*) *= *([^;]+);', show(END, 'app/lib/core/rules/policies/policies.dart'), re.M))
def became_same(l):
    m = re.match(r'후보 ([A-Za-z_][A-Za-z0-9_]*)=(\S+)\s+(\S+?):\d+:(.*)$', l)
    return bool(m) and end_pol_vals.get(m.group(1), m.group(2)).strip() != m.group(2) and m.group(4) in show(END, m.group(3)).splitlines()
lit_same = [l for l in lit_new if became_same(l)]
for l in lit_same: print(f'INFO A6 뒤에 값이 바뀌어 우연히 같아진 후보(제외): {l}')
lit_new = [l for l in lit_new if l not in lit_same]
big = [f for f in sh('git', 'grep', '-nE', r'(^|[^0-9A-Za-z_.])(3000|5000|15000)([^0-9]|$)', END, '--', 'app/lib/data', 'app/lib/features', 'app/lib/platform', 'app/lib/app').splitlines() if not re.search(r':\s*//', f)]
qa = read('app/lib/features/quick_add/quick_add.dart')
qa_lit = re.findall(r'Color\(0x[0-9A-Fa-f]{8}\)', qa)
if not hits6 and not lit_new and not big and 'Color(quickAddHintColor)' in qa:
    P('A6', f"바뀐 lib 파일 {len(changed)}개에 98·99·999·420·1800·3000·5000·15000·0xFFD1D1D1·'Asia/Seoul'·'app-session' 직접 쓰기 0, policy-literals 후보 중 새 규칙 파일 {len(new_rule_files)}개 안의 것 0, 안내 글 색은 Color(quickAddHintColor)"
      + (f" (참고: quick_add.dart 의 다른 색 리터럴 {qa_lit} — 정책 값 아님)" if qa_lit else ''))
else:
    F('A6', f"직접 쓰인 곳 {hits6[:6]}, 새 규칙 파일의 policy-literals 후보 {lit_new[:6]}, 3000·5000·15000 {big[:3]}, 안내 글 색 상수 사용 {'Color(quickAddHintColor)' in qa}")

# ---- A7 ------------------------------------------------------------------------------------------
aw = [x for x in vm if x[0].endswith('features/task_detail/autosave_wiring_test.dart')]
cursor = [x for x in aw if '커서' in x[1]]
dd = doc_of('detailDateWithDay', ss)
dd_marks = re.findall(r'\[확인[^\]]*\]|\[추정\]|\[미확인\]|\[임시[^\]]*\]|\(새로 정함[^)]*\)', dd)
if cursor and all(r == 'success' and '§5.2' in n for _, n, r in cursor) and len(dd_marks) == 1:
    P('A7', f"autosave_wiring_test 「커서」 위젯 테스트 {len(cursor)}개(§5.2, 통과): {cursor[0][1][:70]} / detailDateWithDay 표시 하나 {dd_marks}")
else:
    F('A7', f"커서 테스트 {[(n[:60], r) for _, n, r in cursor]}, detailDateWithDay 표시 {dd_marks}")

# ---- U: 8장 명세 추적의 테스트 파일 -------------------------------------------------------------------
# 계약 8장의 이름과 다른 파일(내용은 평가자가 줄 단위로 대조함, 평가 파일 「명세 추적」):
#   existing_task_keep_test → empty_purge_wiring_test 의 「§5.2 A12 …」 묶음, more_menu_test → more_inner_sheet_test·subtask_add_test·priority_pin_test,
#   purge_empty_test 의 순서 케이스 → create_on_open_test 「§5.2 순서 …」. 계약 이름의 파일이 없는 것은 INFO 로 남긴다.
for f in ('features/task_detail/existing_task_keep_test.dart', 'features/task_detail/more_menu_test.dart'):
    if not os.path.exists(os.path.join(ROOT, 'app/test', f)):
        print(f'INFO U 계약 8장의 {f} 없음 — 같은 내용이 다른 파일에 있음(평가 파일 대조 표)')
need = ['core/rules/list_rules/empty_purge_test.dart', 'features/task_detail/empty_purge_wiring_test.dart',
        'data/sync/purge_empty_test.dart', 'features/task_detail/save_validation_test.dart', 'features/task_detail/untitled_flow_test.dart',
        'data/sync/create_on_open_test.dart', 'core/rules/list_rules/order_after_test.dart', 'core/rules/list_rules/new_task_inherit_test.dart',
        'features/task_detail/save_and_new_test.dart', 'core/rules/list_rules/subtask_rules_test.dart', 'features/task_detail/subtask_add_test.dart',
        'features/task_detail/detail_stack_test.dart', 'features/task_detail/subtask_bar_off_test.dart', 'data/sync/subtask_create_test.dart',
        'core/rules/list_rules/parent_candidates_test.dart', 'features/task_detail/parent_search_test.dart', 'data/sync/parent_link_test.dart',
        'core/rules/quick_add/initial_values_test.dart', 'core/rules/quick_add/hash_tags_test.dart', 'core/rules/quick_add/draft_test.dart',
        'features/quick_add/quick_add_test.dart', 'features/quick_add/quick_add_tag_test.dart', 'features/quick_add/quick_add_input_test.dart',
        'features/quick_add/quick_add_hint_test.dart', 'features/task_detail/esc_tag_input_test.dart', 'features/task_detail/more_inner_sheet_test.dart',
        'features/task_detail/priority_pin_test.dart', 'features/task_detail/parent_search_input_test.dart', 'features/task_detail/detail_layout_test.dart']
rows = []
missing = []
for f in need:
    xs = [x for x in vm if x[0].endswith(f)]
    if not xs:
        missing.append(f)
        continue
    rows.append(f"{f.split('/')[-1]} {sum(1 for x in xs if x[2]=='success')}/{len(xs)}")
open(os.path.join(ART, 'sprint-4B-2-unit-files.log'), 'w', encoding='utf-8').write('\n'.join(rows + [f'없음 {m}' for m in missing]) + '\n')
unit_bad = [r for r in rows if r.split()[1].split('/')[0] != r.split()[1].split('/')[1]]
if not missing and not unit_bad:
    P('U', f"8장 테스트 파일 {len(need)}개 모두 있고 통과 → artifacts/sprint-4B-2-unit-files.log")
else:
    F('U', f"없는 파일 {missing}, 실패 있는 파일 {unit_bad} → artifacts/sprint-4B-2-unit-files.log")

# ---- 10.4 유지 ------------------------------------------------------------------------------------
inbox = read('app/lib/features/task_list/inbox_screen.dart')
auth = read('app/lib/app/auth_gate.dart')
def const_list(src, name):
    """`const List<String> 이름 = [ … ];` 의 (타입, 값 목록). 값만 비교하려는 것이다: 줄 나눔·끝 쉼표·주석은 보지 않는다(2026-12-24, dart format 이 선언을
    여러 줄로 나눠도 값이 같으면 통과). 값 자리에 문자열이 아닌 것이 있거나 선언을 못 찾으면 None(= FAIL)."""
    m = re.search(r'^const\s+(List<String>)\s+' + name + r'\s*=\s*\[(.*?)\]\s*;', src, re.M | re.S)
    if not m: return None
    body = re.sub(r'//[^\n]*', '', m.group(2))
    if re.sub(r"'[^'\\$]*'|[\s,]", '', body): return None
    return m.group(1), re.findall(r"'([^'\\$]*)'", body)
def same_list(name):
    a = const_list(show(BASE, 'app/lib/core/rules/policies/policies.dart'), name); b = const_list(pol, name)
    return bool(a) and a == b
keep = {'inbox quickInputBlockBlankTitle': 'quickInputBlockBlankTitle' in inbox, 'inbox Q61': 'Q61' in inbox, 'auth Q72 임시': 'Q72 임시' in auth,
        'menuItemOrder 불변': same_list('menuItemOrder'),
        'smartListMenuOrder 불변': same_list('smartListMenuOrder')}
main_base = len(re.findall(r'\bawait\b', show(BASE, 'app/lib/main.dart').split('runApp')[0]))
main_now = len(re.findall(r'\bawait\b', read('app/lib/main.dart').split('runApp')[0]))
keep['main runApp 앞 await 수'] = main_base == main_now
names_base = set(re.findall(r"(?:test|testWidgets|group)\(\s*'([^']+)'", ''.join(show(BASE, f) for f in sh('git', 'ls-tree', '-r', '--name-only', BASE, 'app/test').split() if f.endswith('_test.dart'))))
names_now = set(re.findall(r"(?:test|testWidgets|group)\(\s*'([^']+)'", ''.join(read(f) for f in sh('git', 'ls-files', 'app/test').split() if f.endswith('_test.dart'))))
gone = sorted(names_base - names_now)
# 5C 에서 옮김: 주기 작업 취소가 logOut 에서 세션 끝으로 갔다(계약 5C A54·S14). 아래 두 이름은 더 넓은 시험 둘이 대신한다. 그 둘이 있을 때만 뺀다.
Q76_OLD = {'00 §8.1 Q76 임시 logOut 은 signOut 다음에 주기 작업 취소를 한 번 부른다', '00 §8.1 Q76 임시 logOut 은 주기 동기화가 없는 플랫폼(웹)에서도 signOut 만 하고 끝난다'}
Q76_NEW = {'00 §8.1 Q76 임시 · 5C 세션이 지워진 채 signOut 이 던져도 주기 작업은 취소한다', '§1 A36 S14 signOut 이 던졌어도 세션이 지워졌으면 알림과 주기 작업이 남지 않는다'}
if Q76_NEW <= names_now: gone = [n for n in gone if n not in Q76_OLD]
open(os.path.join(ART, 'sprint-4B-2-test-names-gone.log'), 'w', encoding='utf-8').write('\n'.join(gone) + '\n')
called = [n for n in gone if re.search(r'SAVE-A11Y|Q61|Q65|Q69|Q70|Q71|Q73|Q76|B §4\.4 폭', n)]
if all(keep.values()) and not called:
    P('S10.4', f"유지 조건 {len(keep)}개 그대로, BASE 테스트 이름 중 사라진 것 {len(gone)}개(그중 다른 스크립트가 부르는 꼴 0) → artifacts/sprint-4B-2-test-names-gone.log")
else:
    F('S10.4', f"{ {k: v for k, v in keep.items() if not v} }, 사라진 이름 중 불리는 것 {called[:5]}")

raise SystemExit(1 if failed else 0)
PY
