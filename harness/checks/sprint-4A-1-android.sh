#!/usr/bin/env bash
# 스프린트 4A-1 안드로이드 빌드 뒤 짧은 스모크 — 평가자 작성. 계약 harness/contracts/sprint-4A-1.md 7장(1~8), A57·A58·A16b(기기 쪽).
# - 에뮬레이터가 필요하므로 SPRINT4A1_ANDROID=1 일 때만 돈다(그 밖에는 SKIP 한 줄 + exit 0 — SKIP 은 통과 근거가 아니다).
# - 로그인은 사람 파일 android-login.sh 로만 한다(H9). 이 스크립트는 TEST_EMAIL·TEST_PASSWORD 를 기기에 치지 않는다.
#   A58 의 비밀번호 칸 확인에는 이 실행에서 REST 로 가입한 일회용 계정(harness-s4a1-and-<시각>@example.com)의 이메일만 친다.
# - REST 준비·확인은 anon 키 + 사용자 토큰(TEST_EMAIL 은 REST 토큰만). 값은 출력하지 않는다.
# - 미리 할 일: flutter build apk --debug --dart-define-from-file=.env.test (계약 7장 1, 평가자가 따로 부르고 로그를 남긴다).
# - 3회차: 시작 때 sprint-4A-1-android-prep.sh(다른 앱 force-stop·load 기록), 입력은 4글자씩 + 값 확인 + 최대 3번(type_checked).
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
set -uo pipefail

if [ "${SPRINT4A1_ANDROID:-0}" != 1 ]; then
  echo "SKIP A57/A58 안드로이드 스모크 — SPRINT4A1_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
APK="$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk"
[ -f "$APK" ] || { echo "FAIL A57 디버그 apk 가 없음 — flutter build apk --debug --dart-define-from-file=.env.test 먼저 (확인 불가)"; exit 2; }

# 3회차(사람 결정 2026-12-10 ④): 검사 전에 다른 앱 force-stop, 호스트·에뮬레이터 load 기록.
bash "$HERE/sprint-4A-1-android-prep.sh" a57 || true

SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" \
SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
python3 -I - "$ROOT" "$ART" "$APK" "${ANDROID_SERIAL:-emulator-5554}" <<'PY'
import html, json, os, re, secrets, subprocess, sys, time, urllib.request, urllib.error

ROOT, ART, APK, SERIAL = sys.argv[1:5]
PKG = 'io.github.ppnavillera.halilapp'
A = ['adb', '-s', SERIAL]
URL, ANON = os.environ['SUPA_URL'].rstrip('/'), os.environ['SUPA_ANON']
EMAIL, PASSWORD = os.environ['U_EMAIL'], os.environ['U_PASSWORD']
for k in ('SUPA_URL', 'SUPA_ANON', 'U_EMAIL', 'U_PASSWORD'):
    os.environ.pop(k, None)
STAMP = str(int(time.time() * 1000))
STEPS = open(os.path.join(ART, 'sprint-4A-1-android-steps.log'), 'w', encoding='utf-8')
failed = False
def out(line):
    print(line, flush=True); STEPS.write(line + '\n'); STEPS.flush()
def step(msg):
    STEPS.write(f'[{time.strftime("%H:%M:%S")}] {msg}\n'); STEPS.flush()
def PASS(cid, msg): out(f'PASS {cid} {msg}')
def FAIL(cid, msg):
    global failed
    failed = True
    out(f'FAIL {cid} {msg}')

def adb(*args, timeout=120, binary=False):
    r = subprocess.run(A + list(args), capture_output=True, timeout=timeout)
    return r.returncode, (r.stdout if binary else r.stdout.decode('utf-8', 'replace')), r.stderr.decode('utf-8', 'replace')

def http(method, path, body=None, token=None, prefer=None):
    h = {'apikey': ANON, 'Content-Type': 'application/json'}
    if token: h['Authorization'] = f'Bearer {token}'
    if prefer: h['Prefer'] = prefer
    req = urllib.request.Request(f'{URL}{path}', data=None if body is None else json.dumps(body).encode(), method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            t = r.read().decode(); return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        return e.code, None

NODE_RE = re.compile(r'<node [^>]*>')
def dump(limit_s=30):
    t0 = time.time()
    while True:
        rc, o, _ = adb('shell', 'uiautomator', 'dump', '/sdcard/s4a1-ui.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            _, xml, _ = adb('exec-out', 'cat', '/sdcard/s4a1-ui.xml', timeout=30)
            nodes = []
            for m in NODE_RE.finditer(xml):
                n = m.group(0)
                g = lambda k: html.unescape((re.search(k + r'="([^"]*)"', n) or [None, ''])[1])
                b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', g('bounds'))
                if not b: continue
                x1, y1, x2, y2 = map(int, b.groups())
                nodes.append((g('class').split('.')[-1], g('content-desc'), g('text'), (x1 + x2) // 2, (y1 + y2) // 2, (x1, y1, x2, y2)))
            return nodes
        if time.time() - t0 > limit_s:
            return None
        time.sleep(0.5)
def has(nodes, d): return any(n[1] == d for n in nodes or [])
def has_text(nodes, t): return any(t == n[1] or t == n[2] or n[1].startswith(t + '\n') or ('\n' + t) in n[1] for n in nodes or [])
# 로그아웃 확인 창(ITEM-116, 사람 결정 2026-12-27, 948fe7d·a185832): 저장하지 못한 글이 남았을 때만 뜬다.
# 창이 있으면 글이 남은 곳(본문 「{곳}에 남은 글은 …」), 없으면 None. 누르지 않는다.
def logout_popup(nodes):
    t = '\n'.join(x for n in nodes or [] for x in (n[1], n[2]) if x)
    if '저장하지 않은 글이 있습니다' not in t: return None
    m = re.search(r'([^\n]*)에 남은 글은 로그아웃하면 지워집니다', t)
    return m.group(1) if m else '본문을 못 읽음'
def find(nodes, d):
    return next((n for n in nodes or [] if n[1] == d), None)
def wait_screen(cond, limit_s):
    end = time.time() + limit_s
    while True:
        nodes = dump()
        if nodes is not None and cond(nodes): return nodes
        if time.time() > end: return nodes
        time.sleep(0.4)
def tap(node): adb('shell', 'input', 'tap', str(node[3]), str(node[4]))
def shot(name):
    try:
        rc, png, _ = adb('exec-out', 'screencap', '-p', binary=True, timeout=30)
        p = os.path.join(ART, f'sprint-4A-1-android-{name}.png'); open(p, 'wb').write(png)
        return f'harness/checks/artifacts/sprint-4A-1-android-{name}.png'
    except Exception:
        return '(화면 없음)'
def hide_ime():
    rc, ime, _ = adb('shell', 'dumpsys', 'input_method', timeout=30)
    if 'mInputShown=true' in ime: adb('shell', 'input', 'keyevent', '111')  # ESC (BACK 은 앱을 닫을 수 있다)
def jobs():
    _, o, _ = adb('shell', 'dumpsys', 'jobscheduler', PKG, timeout=60)
    return len(re.findall(r'^\s*JOB androidx\.work\.systemjobscheduler:u0a\d+/(\d+): \S+ @androidx\.work\.systemjobscheduler@' + re.escape(PKG) + '/', o, re.M))

# 3회차(사람 결정 2026-12-10 ③): adb 입력은 android-login.sh 처럼 4글자씩 나눠 보내고, 칸 값이 친 글과 **정확히 같은지** 확인해
# 다르면 지우고 다시 넣는다(최대 3번). 글자 수가 아니라 값으로 비교한다(hintText 로 바뀐 뒤 빈 칸·일부 칸의 text 에 안내 글이
# 섞여 보일 수 있어 길이 비교는 거짓 통과가 된다). 여기서 치는 값은 일회용 이메일·검사 제목뿐이라 값을 비교해도 된다(계정 값 아님).
def edit_node(nodes): return next((x for x in nodes or [] if x[0] == 'EditText'), None)
def type_checked(value, what):
    got = None
    for t in range(1, 4):
        e = edit_node(dump())
        if not e: step(f'입력 {what}: {t}/3 칸(EditText) 없음'); return False
        tap(e); time.sleep(0.5)
        adb('shell', 'input', 'keyevent', '123', *(['67'] * (len(value) + 40))); time.sleep(0.3)
        if t == 1:
            e0 = edit_node(dump())
            step(f'입력 {what}: 지운 뒤 빈 칸의 text 길이 {len(e0[2]) if e0 else "-"}' + (f' 「{e0[2]}」' if e0 and e0[2] and '@' not in e0[2] else ''))
        for i in range(0, len(value), 4):
            adb('shell', 'input', 'text', value[i:i + 4]); time.sleep(0.2)
        time.sleep(0.5)
        e = edit_node(dump())
        got = e[2] if e else None
        if got == value:
            step(f'입력 {what}: {t}번째에 값 같음({len(value)}자)'); return True
        step(f'입력 {what}: {t}/3 값 다름(읽은 길이 {len(got) if got is not None else "-"}/{len(value)}) — 지우고 다시')
    out(f'INFO INPUT {what} 입력이 3번 모두 친 글과 다름 (기기 부하 확인, 확인 불가로 볼 수 있음)')
    return False

tok = None
made_lists, made_titles = [], []
try:
    # ── 준비: TEST_EMAIL REST 토큰, 목록·할 일 (A57-3), 일회용 계정(A58 비밀번호 칸) ──
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise RuntimeError(f'TEST_EMAIL REST 토큰 HTTP {st}')
    tok = j['access_token']
    st, j = http('POST', '/rest/v1/lists', {'name': f'S4A1A 목록 {STAMP[-5:]}', 'sort_order': 900}, tok, 'return=representation')
    L = j[0]; made_lists.append(L['id'])
    t_list = f'S4A1A list-task {STAMP[-5:]}'
    http('POST', '/rest/v1/tasks', {'title': t_list, 'list_id': L['id']}, tok)
    made_titles.append(t_list)
    _, inbox = http('GET', '/rest/v1/lists?select=id&is_inbox=eq.true', None, tok)
    _, inbox_titles = http('GET', f'/rest/v1/tasks?select=title&list_id=eq.{inbox[0]["id"]}&deleted_at=is.null&status=eq.open&parent_id=is.null&limit=3', None, tok)
    inbox_titles = [x['title'] for x in inbox_titles or []]
    other_email = f'harness-s4a1-and-{STAMP}@example.com'
    st, _ = http('POST', '/auth/v1/signup', {'email': other_email, 'password': 'Hx-' + secrets.token_hex(8)})
    step(f'일회용 계정 가입 HTTP {st}')

    # ── 1. 설치 (빌드는 평가자가 미리) ──
    rc, o, _ = adb('install', '-r', APK, timeout=300)
    if rc != 0 or 'Success' not in o: raise RuntimeError('adb install 실패')
    # ── 2. 데이터를 지운 설치 → 첫 화면 → (A58) 이메일 칸 이름 ──
    adb('shell', 'pm', 'clear', PKG)
    adb('shell', 'settings', 'put', 'system', 'accelerometer_rotation', '0')
    adb('shell', 'settings', 'put', 'system', 'user_rotation', '0')
    adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
    nodes = wait_screen(lambda n: has(n, '이메일로 로그인'), 90)
    if not has(nodes, '이메일로 로그인'): raise RuntimeError(f'데이터를 지운 뒤 90초 안에 첫 화면이 안 뜸 → {shot("landing")}')
    shot('landing')
    tap(find(nodes, '이메일로 로그인'))
    nodes = wait_screen(lambda n: any(x[0] == 'EditText' for x in n), 30)
    a58 = {'email': has(nodes, '로그인 이메일')}
    if not type_checked(other_email, '일회용 이메일'): raise RuntimeError('일회용 이메일 입력이 3번 모두 빠짐 (확인 불가)')
    hide_ime(); time.sleep(0.5)
    nodes = dump()
    nxt = find(nodes, '다음')
    if nxt: tap(nxt)
    nodes = wait_screen(lambda n: has(n, '로그인 비밀번호') or has(n, '로그인 버튼') or has(n, '가입 비밀번호'), 30)
    a58['password'] = has(nodes, '로그인 비밀번호')
    a58['edit_in_pw'] = any(x[0] == 'EditText' for x in nodes or [])
    shot('password')
    # 가입 화면 칸: 없는 이메일
    back = find(nodes, '뒤로')
    if back: tap(back)
    nodes = wait_screen(lambda n: any(x[0] == 'EditText' for x in n) and has(n, '다음'), 20)
    edit = next((x for x in nodes or [] if x[0] == 'EditText'), None)
    if edit:
        if not type_checked(f'harness-s4a1-none-{STAMP}@example.com', '없는 이메일'): raise RuntimeError('없는 이메일 입력이 3번 모두 빠짐 (확인 불가)')
        hide_ime(); time.sleep(0.5)
        nodes = dump(); tap(find(nodes, '다음'))
        nodes = wait_screen(lambda n: has(n, '가입 비밀번호'), 30)
        a58['signup'] = has(nodes, '가입 비밀번호')
        shot('signup')
    # 첫 화면까지 돌아간다(android-login.sh 가 처음부터)
    for _ in range(3):
        nodes = dump()
        if has(nodes, '이메일로 로그인'): break
        b = find(nodes, '뒤로')
        if not b: break
        tap(b); time.sleep(1.2)
    if a58.get('email') and a58.get('password') and a58.get('edit_in_pw') and a58.get('signup'):
        PASS('A58', 'uiautomator: 이메일 화면 「로그인 이메일」, 비밀번호 화면 「로그인 비밀번호」(EditText 있음), 가입 화면 「가입 비밀번호」 content-desc (화면 artifacts/sprint-4A-1-android-{password,signup}.png)')
    else:
        FAIL('A58', f'content-desc: {a58} → artifacts/sprint-4A-1-android-password.png')

    # ── 2(이어서). android-login.sh 로 로그인 → 기본함에 서버 할 일 ──
    lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
    login_line = (lr.stdout.strip().splitlines() or [''])[-1]
    step(f'android-login.sh 종료 {lr.returncode}: {login_line}')
    if lr.returncode != 0: raise RuntimeError(f'android-login.sh 종료 {lr.returncode} 「{login_line}」 (확인 불가)')
    nodes = wait_screen(lambda n: has(n, '목록 불러옴') and all(has_text(n, t) for t in inbox_titles), 60)
    s2 = has(nodes, '목록 불러옴') and all(has_text(nodes, t) for t in inbox_titles)
    shot('inbox')
    # ── 3. 서랍 → 다른 목록 → 그 할 일 ──
    s3 = False
    mo = find(nodes, '메뉴 열기')
    if mo:
        tap(mo)
        nodes = wait_screen(lambda n: has(n, f'메뉴 {L["name"]}'), 30)
        row = find(nodes, f'메뉴 {L["name"]}')
        if row:
            tap(row)
            nodes = wait_screen(lambda n: has_text(n, t_list), 30)
            s3 = has_text(nodes, t_list)
    shot('list')
    # ── 4. 「+」로 하나 추가 → 보이고 REST 에 있다 ──
    t_add = f'S4A1A-quick-{STAMP[-6:]}'
    s4 = False
    nodes = dump()
    qa = find(nodes, '빠른 추가 열기')
    if qa:
        tap(qa)
        nodes = wait_screen(lambda n: any(x[0] == 'EditText' for x in n), 20)
        time.sleep(0.8)
        typed_ok = type_checked(t_add, '빠른 추가 제목')
        time.sleep(0.5)
        nodes = dump()
        add = find(nodes, '할 일 추가')
        if add: tap(add)
        made_titles.append(t_add)
        end = time.time() + 20
        while time.time() < end:
            _, r = http('GET', f'/rest/v1/tasks?select=id,list_id&title=eq.{urllib.request.quote(t_add)}', None, tok)
            if r: s4 = r[0]['list_id'] == L['id']; break
            time.sleep(0.5)
        hide_ime(); time.sleep(0.5)
        adb('shell', 'input', 'keyevent', '111'); time.sleep(0.8)  # 시트 닫기
        nodes = wait_screen(lambda n: has_text(n, t_add), 15)
        s4 = s4 and has_text(nodes, t_add)
    shot('added')
    # ── 5. 강제 종료 → 다시 켜기 → 로그인 화면 없이 목록 ──
    adb('shell', 'am', 'force-stop', PKG); time.sleep(1)
    adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
    nodes = wait_screen(lambda n: has(n, '목록 불러옴') or has(n, '이메일로 로그인'), 60)
    s5 = has(nodes, '목록 불러옴') and not has(nodes, '이메일로 로그인')
    # ── 6. 가로 → 폭 600 이상이면 왼쪽 메뉴 고정 ──
    adb('shell', 'settings', 'put', 'system', 'user_rotation', '1'); time.sleep(3)
    nodes = wait_screen(lambda n: has(n, '메뉴 기본함') and not has(n, '메뉴 열기'), 30)
    s6 = has(nodes, '메뉴 기본함') and not has(nodes, '메뉴 열기')
    shot('landscape')
    adb('shell', 'settings', 'put', 'system', 'user_rotation', '0'); time.sleep(3)
    # ── 7. 설정 → 로그아웃 → 첫 화면 ──
    jobs_before = jobs()
    nodes = wait_screen(lambda n: has(n, '메뉴 열기'), 30)
    s7 = False; lo_pop = None
    mo = find(nodes, '메뉴 열기')
    if mo:
        tap(mo)
        nodes = wait_screen(lambda n: has(n, '설정'), 20)
        st_ = find(nodes, '설정')
        if st_:
            tap(st_)
            nodes = wait_screen(lambda n: has(n, '로그아웃'), 20)
            lo = find(nodes, '로그아웃')
            if lo:
                tap(lo)
                # 여기까지 친 글은 모두 저장했다 → 확인 창은 뜨면 안 된다. 뜨면 누르지 않고 실패로 둔다.
                nodes = wait_screen(lambda n: has(n, '이메일로 로그인') or logout_popup(n), 30)
                lo_pop = logout_popup(nodes)
                s7 = has(nodes, '이메일로 로그인') and lo_pop is None
                step(f'7 로그아웃 확인 창: {lo_pop or "없음"}')
    shot('logout')
    # ── 8. 주기 작업 ──
    time.sleep(2)
    jobs_after = jobs()
    s8 = jobs_after == 0
    res = {'2 기본함 서버 할 일': s2, '3 서랍→다른 목록': s3, '4 빠른 추가→REST': s4, '5 다시 켜기 목록': s5, '6 가로 고정 메뉴': s6, '7 로그아웃 첫 화면' + (f'(뜨면 안 되는 확인 창: {lo_pop})' if lo_pop else ''): s7}
    if all(res.values()):
        PASS('A57', f'android-login.sh 「{login_line}」; ' + ', '.join(f'{k} OK' for k in res) + ' (화면 artifacts/sprint-4A-1-android-*.png)')
    else:
        FAIL('A57', f'android-login.sh 「{login_line}」; ' + ', '.join(f'{k} {"OK" if v else "실패"}' for k, v in res.items()) + ' → artifacts/sprint-4A-1-android-*.png')
    if s7 and s8:
        PASS('A16b', f'로그아웃 전 이 앱의 WorkManager 작업 {jobs_before}개 → 로그아웃 뒤 0개 (dumpsys jobscheduler)')
    else:
        FAIL('A16b', f'로그아웃 {s7}, 작업 {jobs_before} → {jobs_after}')
except Exception as e:
    FAIL('A57', f'준비·진행 실패: {str(e).splitlines()[0]}')
finally:
    adb('shell', 'settings', 'put', 'system', 'user_rotation', '0')
    if tok:
        ids = []
        for t in made_titles:
            _, r = http('GET', f'/rest/v1/tasks?select=id&title=eq.{urllib.request.quote(t)}', None, tok)
            ids += [x['id'] for x in r or []]
        if ids: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': ids, 'p_skip_trash': True}, tok)
        for lid in made_lists: http('POST', '/rest/v1/rpc/delete_list', {'p_list_id': lid}, tok)
        _, r = http('GET', '/rest/v1/tasks?select=id&title=like.S4A1A*', None, tok)
        if r: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': [x['id'] for x in r], 'p_skip_trash': True}, tok)
sys.exit(1 if failed else 0)
PY
