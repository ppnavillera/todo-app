#!/usr/bin/env bash
# 스프린트 4A-1 (로그인 F1·반응형 틀·메뉴, ITEM-112~123) 정적·단위·범위 검사 — 평가자 작성.
# 계약 harness/contracts/sprint-4A-1.md 4장의 자동 기준 가운데 화면 없이 판정하는 것:
#   A1(analyze·VM·Chrome test/core·§ 이름), A2(새 패키지·.env·비밀 키·원본 이름), A3(정책 상수),
#   A9·A11b·A14(라)·A16b·A20·A21(위젯)·A23c·A26(숨김)의 단위·위젯 테스트 통과, A20 의 `main()` await 수, A59(10.4 파일·마커).
# 서버·브라우저에 닿지 않는다(웹 기준은 sprint-4A-1.mjs). 비밀값·계정 값을 출력하지 않는다.
# 비교 범위는 고정한다: BASE = 계약 2회차 승인 커밋 직후 구현 시작점(7416302), END = 생성자의 마지막 4A-1 커밋.
#   1회차 5341745 → 2회차 37c7f01(수정 1회차 끝, 검수 2회차에서 바꿈) → 3회차 9580067(수정 2회차 끝). 평가자 커밋이 범위에 섞이지 않게 고정값으로 둔다.
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"

BASE=7416302
END=9580067

cd "$APP" || exit 1
flutter analyze >"$ART/sprint-4A-1-analyze.log" 2>&1; rc_an=$?
flutter test --reporter json >"$ART/sprint-4A-1-vm.json" 2>"$ART/sprint-4A-1-vm.err"; rc_vm=$?
flutter test --platform chrome --reporter json test/core >"$ART/sprint-4A-1-chrome.json" 2>"$ART/sprint-4A-1-chrome.err"; rc_ch=$?
TZ=America/New_York flutter test --reporter json test/core >"$ART/sprint-4A-1-core-ny.json" 2>"$ART/sprint-4A-1-core-ny.err"; rc_ny=$?
cd "$ROOT" || exit 1
bash harness/tools/sweep_check.sh >"$ART/sprint-4A-1-sweep.log" 2>&1; rc_sw=$?

RC_AN=$rc_an RC_VM=$rc_vm RC_CH=$rc_ch RC_NY=$rc_ny RC_SW=$rc_sw BASE=$BASE END=$END ROOT="$ROOT" ART="$ART" python3 -I - <<'PY'
import json, os, re, subprocess, sys
ROOT, ART, BASE, END = os.environ['ROOT'], os.environ['ART'], os.environ['BASE'], os.environ['END']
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
for key, f, rc in [('vm', 'sprint-4A-1-vm.json', 'RC_VM'), ('chrome', 'sprint-4A-1-chrome.json', 'RC_CH'),
                   ('ny', 'sprint-4A-1-core-ny.json', 'RC_NY')]:
    tests, ok = load(f'{ART}/{f}')
    runs[key] = dict(tests=tests, ok=ok, rc=int(os.environ[rc]),
                     passed=sum(1 for t in tests if t[2] == 'success' and not t[3]),
                     bad=[t for t in tests if t[2] != 'success'], skipped=sum(1 for t in tests if t[3]) - png_skip(tests), png=png_skip(tests))
def clean(r):
    return r['rc'] == 0 and r['ok'] is True and not r['bad'] and r['skipped'] == 0 and r['passed'] > 0

# ---- A1 -------------------------------------------------------------------------------------------
an = open(f'{ART}/sprint-4A-1-analyze.log', encoding='utf-8', errors='replace').read()
an_ok = int(os.environ['RC_AN']) == 0 and 'No issues found' in an
vm, ch, ny = runs['vm'], runs['chrome'], runs['ny']
no_sec = [n for (_, n, _, _) in vm['tests'] if not n.startswith('loading ') and '§' not in n]
if an_ok and clean(vm) and clean(ch) and clean(ny) and not no_sec:
    P('A1', f"analyze 이슈 0, VM 통과 {vm['passed']}, Chrome test/core 통과 {ch['passed']}, test/core(America/New_York) 통과 {ny['passed']}, "
            f"실패·건너뜀 0(허용한 PNG {vm['png']}), § 없는 테스트 이름 0")
else:
    F('A1', f"analyze {an_ok}, VM {vm['passed']}/실패 {len(vm['bad'])}/건너뜀 {vm['skipped']}(허용한 PNG {vm['png']})/rc {vm['rc']}, "
            f"Chrome {ch['passed']}/실패 {len(ch['bad'])}/rc {ch['rc']}, NY {ny['passed']}/실패 {len(ny['bad'])}/rc {ny['rc']}, "
            f"§ 없는 이름 {len(no_sec)} {no_sec[:3]} → harness/checks/artifacts/sprint-4A-1-*.json")

# ---- A2 -------------------------------------------------------------------------------------------
def deps(text):
    """pubspec 의 dependencies·dev_dependencies 블록에 든 패키지 이름 (글꼴·자산 절은 세지 않는다)."""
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
pub_end = sh('git', 'show', f'{END}:app/pubspec.yaml')
# 4B-3 검수에서 갱신(계약 10.1): 작업 트리 대신 END(이 스프린트 마지막 평가 대상)의 pubspec 으로 비교한다.
pub_now = sh('git', 'show', f'{END}:app/pubspec.yaml')
new_pk = sorted(deps(pub_end) - deps(pub_base)) + sorted(deps(pub_now) - deps(pub_base))
fonts_ok = all(os.path.exists(os.path.join(ROOT, 'app/assets/fonts/NotoSansKR', f)) for f in ('OFL.txt', 'SOURCE.md'))
font_files = re.findall(r'asset:\s*(\S+\.otf)', pub_now)
font_missing = [f for f in font_files if not os.path.exists(os.path.join(ROOT, 'app', f))]
env_tracked = [f for f in sh('git', 'ls-files').splitlines() if re.search(r'(^|/)\.env', f) and not f.endswith('.env.example')]
env_extra = []
for d in ('', 'app'):
    p = os.path.join(ROOT, d)
    for f in os.listdir(p):
        if f.startswith('.env') and f not in ('.env', '.env.test', '.env.example'):
            env_extra.append(os.path.join(d, f))
added = sh('git', 'diff', f'{BASE}..{END}', '--', 'app', 'supabase')
added_lines = [l for l in added.splitlines() if l.startswith('+') and not l.startswith('+++')]
secret_hits = sum(1 for l in added_lines if re.search(r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_', l))
msg_hits = len(re.findall(r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_', sh('git', 'log', '--format=%B', f'{BASE}..{END}')))
sweep = int(os.environ['RC_SW'])
if not new_pk and fonts_ok and font_files and not font_missing and not env_tracked and not env_extra and secret_hits == 0 and msg_hits == 0 and sweep == 0:
    P('A2', f"dependencies·dev_dependencies 에 새 패키지 0 (pubspec 추가는 assets·fonts 절뿐, 글꼴 {len(font_files)}개 파일 있음, OFL.txt·SOURCE.md 있음), "
            f"새 .env* 0, {BASE}..{END} 추가 줄·커밋 메시지의 JWT·비밀 키 꼴 0, sweep_check 종료 0")
else:
    F('A2', f"새 패키지 {new_pk}, 라이선스 파일 {fonts_ok}, 없는 글꼴 {font_missing}, 추적 .env {env_tracked}, 새 .env {env_extra}, "
            f"비밀 꼴 추가 줄 {secret_hits}·메시지 {msg_hits}, sweep 종료 {sweep} → artifacts/sprint-4A-1-sweep.log")

# ---- A3 -------------------------------------------------------------------------------------------
pol = read('app/lib/core/rules/policies/policies.dart')
def doc_of(name):
    m = re.search(r'((?:^///.*\n)+)const [^\n]*\b' + name + r'\b', pol, re.M)
    return m.group(1) if m else ''
bad3 = []
for name in ('menuItemOrder', 'smartListMenuOrder', 'quickAddKeepsOpenAfterSave', 'newTaskShortcutKey'):
    d = doc_of(name)
    if not d:
        bad3.append(f'{name} 주석 없음')
    elif not re.search(r'§', d) or not re.search(r'\[확인|\[추정|\[미확인|새로 정함', d):
        bad3.append(f'{name} § 또는 표시 없음')
if '[확인: 원본 화면]' not in doc_of('menuItemOrder'):
    bad3.append('menuItemOrder 에 [확인: 원본 화면] 없음')
lib_files = [l for l in sh('git', 'ls-files', 'app/lib').splitlines() if l.endswith('.dart') and not l.endswith('policies.dart')]
lit = {'menuItemOrder 값': r"'pinned',\s*'smart'", 'smartListMenuOrder 값': r"'all',\s*'today',\s*'tomorrow'",
       '단축키 글자': r"LogicalKeyboardKey\.keyN\b|==\s*'n'|'n'\s*==", }
for label, rx in lit.items():
    hits = [f for f in lib_files if re.search(rx, read(f))]
    if hits:
        bad3.append(f'{label} 을 다시 적음: {hits}')
# 원본 화면 근거 표시는 `[확인: 원본 화면]` 한 꼴만(계약 A3·C9). `[원본]`·`[원본 캡처 …]`·`[원본 용어 …]` 같은 다른 꼴을 센다.
other_marks = []
for f in lib_files:
    for i, line in enumerate(read(f).splitlines(), 1):
        if '//' in line and re.search(r'\[원본[^\]]*\]', line):
            other_marks.append(f'{f.split("/")[-1]}:{i}')
if other_marks:
    bad3.append(f'원본 화면 근거 표시가 [확인: 원본 화면] 이 아닌 꼴 {len(other_marks)}곳: {", ".join(other_marks[:4])}…')
(P if not bad3 else F)('A3', 'policies.dart 새·바뀐 상수 4개에 § 와 표시 주석, menuItemOrder [확인: 원본 화면], 원본 화면 근거 표시는 그 꼴만, '
                       '정책 값(순서 목록·단축키 글자)을 lib 의 다른 곳에 다시 적은 곳 0' if not bad3 else '; '.join(bad3))

# ---- 단위·위젯 테스트로 판정하는 기준 (VM 결과에서 이름으로 찾는다) ---------------------------------------
def need(cid, desc, patterns):
    miss, notok = [], []
    for p in patterns:
        hit = [t for t in vm['tests'] if re.search(p, t[1])]
        if not hit:
            miss.append(p)
        elif any(t[2] != 'success' or t[3] for t in hit):
            notok.append(p)
    if not miss and not notok:
        P(cid, f'{desc} — 테스트 {len(patterns)}개 통과')
    else:
        F(cid, f'{desc} — 없음 {miss}, 실패 {notok}')

need('A9', '가입 비밀번호 7·65 비활성/8·64 활성, 「다음」 a@·@b 비활성/a@b 활성, " A@B.com " → a@b.com (위젯)', [
    r'§6 경계 가입 비밀번호: 7·65자는 「회원가입」 이 눌리지 않고 8·64자는 눌린다',
    r'Q81 경계 「다음」: a@ 와 @b 는 눌리지 않고 a@b 는 눌린다',
    r'Q81 예: " A@B\.com " 은 앞뒤 공백을 지우고 소문자로 바꿔 보낸다',
    r'§6 경계: 7자는 안 되고 8자는 된다', r'§6 경계: 64자는 되고 65자는 안 된다'])
need('A11b', '로그인 끊김·429 → SDK 오류 한 줄, 가입 서버 거절 → 서버 안내·로그인 안 됨 (위젯)', [
    r'Q30 · 계약 A11b 자격 증명 말고 다른 실패\(끊김·429\)는 그 문구가 아니라 SDK 오류를 그대로 한 줄 보인다',
    r'계약 A11b 서버가 가입을 거절하면\(72바이트 넘는 한글 등\) 서버 안내가 그대로 보이고 로그인되지 않는다'])
need('A13b', '재설정 요청이 성공하면 이메일과 관계없이 같은 안내 (서비스·위젯)', [
    r'재설정 요청은 이메일과 돌아올 주소를 보낸다 \(요청이 성공하면 이메일과 관계없이 같다\)',
    r'ITEM-115 「비밀번호 찾기」 → 재설정 요청이 한 번 나가고 안내'])
need('A14', '(라) 재설정 이벤트가 있으면 새 비밀번호 칸과 「저장」 (가짜 인증 위젯), (다) 일반 세션은 칸 없음', [
    r'\(라\) 재설정 이벤트가 있으면 새 비밀번호 칸\(가림\)과 「저장」',
    r'\(라\) 재설정 이벤트가 있으면 「저장」 → 새 비밀번호 저장 호출 한 번',
    r'\(다\) 재설정 이벤트 없이 일반 로그인 세션만 있으면 새 비밀번호 칸이 없고'])
need('A16b', '로그아웃이 주기 작업 취소를 정확히 한 번 (가짜 예약기)', [
    r'Q76 임시 · A16b 로그아웃은 주기 작업 취소를 정확히 한 번 부른다',
    r'Q76 임시: 로그아웃 취소는 주기 작업의 고유 이름으로 정확히 한 번 부른다'])
need('A21', '폭 500·599 서랍+아래 시트, 600·900·1400 고정 메뉴+가운데 대화상자 (위젯)', [
    r'B §4\.4 폭 500:', r'B §4\.4 폭 599:', r'B §4\.4 폭 600:', r'B §4\.4 폭 900:', r'B §4\.4 폭 1400:'])
need('A23c', '숨김·자동+빈 특수 목록을 고정으로 열면 기본함 내용, 태그는 아님 (위젯)', [
    r'§5\.11\.12 숨기기인 오늘을 고정 항목으로 열면', r'§5\.11\.12 자동이고 비었으면 기본함 내용, 할 일이 생기면',
    r'§5\.11\.12 태그 목록이 숨기기여도 고정한 태그를 열면'])
need('A26', 'tags=hide 면 새로 만들기에 태그 없음, 키 없으면 있음 (위젯, ITEM-123 steps)', [
    r'§5\.11\.12 태그 목록이 숨기기면 새로 만들기에 목록만 있고 태그 줄도 없다, 키가 없으면 둘 다 있다'])

# ---- A20 -------------------------------------------------------------------------------------------
def awaits_before_runapp(src):
    body = src.split('Future<void> main() async', 1)[-1]
    body = body.split('runApp(', 1)[0]
    body = re.sub(r'//[^\n]*', '', body)
    return len(re.findall(r'\bawait\b', body))
a_base = awaits_before_runapp(sh('git', 'show', f'{BASE}:app/lib/main.dart'))
a_now = awaits_before_runapp(read('app/lib/main.dart'))
t20 = [t for t in vm['tests'] if 'Q79 · A20 로컬 행이 있으면 당겨오기가 끝나지 않아도' in t[1]]
t20_ok = bool(t20) and all(t[2] == 'success' and not t[3] for t in t20)
if a_now == a_base and t20_ok:
    P('A20', f'main() 의 runApp 앞 await {a_now}개 = BASE {a_base}개, 끝나지 않는 당겨오기 + 로컬 데이터 위젯 테스트 통과')
else:
    F('A20', f'main() 의 runApp 앞 await {a_now}개 ≠ BASE {a_base}개 (계약 단계 2 「늘리지 않는다」) 또는 위젯 테스트 {t20_ok} — app/lib/main.dart')

# ---- A59 -------------------------------------------------------------------------------------------
bad59 = []
inbox = read('app/lib/features/task_list/inbox_screen.dart')
if 'quickInputBlockBlankTitle' not in inbox: bad59.append('inbox_screen quickInputBlockBlankTitle')
if 'Q61·Q73' not in inbox or inbox.count('Q61') < 2: bad59.append('Q61·Q73 주석')
if not re.search(r"Semantics\(\s*label:\s*'저장',\s*container:\s*true", inbox): bad59.append("저장 Semantics container: true")
if 'Q72 임시' not in read('app/lib/app/auth_gate.dart'): bad59.append('auth_gate Q72 임시')
# 5A·5B 를 합친 뒤 갱신: 허락된 변경은 0c34534(5A 계약 1장 시간대, 결정 ④)·328a96b(보안 S1, 2026-12-26 사람 결정)의 두 파일뿐. 그 뒤로 작업 트리까지 바뀐 것이 없어야 한다.
# 5C 검수에서 갱신: 5C 계약이 정한 알림 확인 화면 삭제(838cebe: 그 파일 삭제 + probe_home.dart 에서 7줄 삭제)만 더 허락하고, 그 뒤로 바뀐 것이 없어야 한다.
# 6A-1 검수에서 갱신: 보안 L8(0c07647, 사람 지시)의 두 파일만 더 허락하고, 합친 0dc79e9 뒤로는 바뀐 것이 없어야 한다.
DEV_OK = '328a96b'; DEV_5C = '838cebe'; DEV_L8 = '0dc79e9'
dev_l8 = sh('git', 'diff', '--numstat', DEV_5C, DEV_L8, '--', 'app/lib/dev').split() + sh('git', 'log', '--no-merges', '--format=%h', '--abbrev=7', f'{DEV_5C}..{DEV_L8}', '--', 'app/lib/dev').split()
dev_5c = sh('git', 'diff', '--numstat', DEV_OK, DEV_5C, '--', 'app/lib/dev').split()
dev_st = sorted(sh('git', 'diff', '--name-status', BASE, DEV_OK, '--', 'app/lib/dev').split('\n'))
dev_ci = sorted(sh('git', 'log', '--format=%h', '--abbrev=7', f'{BASE}..{DEV_OK}', '--', 'app/lib/dev').split())
if [x for x in dev_st if x] != ['M\tapp/lib/dev/notification_probe.dart', 'M\tapp/lib/dev/supabase_probe_auth.dart'] or dev_ci != ['0c34534', '328a96b'] or dev_5c != ['0', '216', 'app/lib/dev/notification_probe.dart', '0', '7', 'app/lib/dev/probe_home.dart'] or dev_l8 != ['5', '2', 'app/lib/dev/auth_probe_auth.dart', '11', '4', 'app/lib/dev/supabase_probe_auth.dart', '0c07647'] or sh('git', 'diff', '--name-only', DEV_L8, '--', 'app/lib/dev').strip():
    bad59.append(f'lib/dev 바뀜 {dev_st} {dev_ci}')
for f in ('app/lib/data/sync/background_pull.dart', 'app/lib/platform/background_sync/android/background_sync_android.dart'):
    if 'Q76' not in read(f): bad59.append(f'{f} Q76')
names = [t[1] for t in vm['tests']]
for rx in [r'SAVE-A11Y.*variant: TargetPlatform\.android', r'SAVE-A11Y.*variant: TargetPlatform\.iOS', r'SAVE-A11Y.*variant: TargetPlatform\.macOS',
           r'네트워크 오류로 실패해도 받은편지함', r'로그아웃\(null\)', r'Q72', r'Q65', r'Q69', r'Q70', r'Q71', r'Q76',
           r'00 §8\.2 앱이 /dev 와 /reset-password 경로를 연다 \(']:
    if not any(re.search(rx, n) for n in names): bad59.append(f'테스트 이름 {rx}')
for suite in ('inbox_errors_test', 'inbox_notices_test', 'offline_cold_start_test', 'sync_session_recovery_test', 'resume_refresh_test', 'auth_probe_test'):
    rows = [t for t in vm['tests'] if suite in t[0]]
    if not rows or any(t[2] != 'success' for t in rows): bad59.append(f'{suite} 없음·실패')
(P if not bad59 else F)('A59', '10.4 의 파일·마커(quickInputBlockBlankTitle, Q61·Q73, 저장 container, Q72 임시, lib/dev 무변경, Q76 주석)와 '
                        '기존 테스트 이름(SAVE-A11Y 3변형, Q65·Q69·Q70·Q71·Q72·Q76, /dev·/reset-password 회귀)·파일 유지, 새 이름 모두 §'
                        if not bad59 else '; '.join(bad59))
sys.exit(1 if failed else 0)
PY
