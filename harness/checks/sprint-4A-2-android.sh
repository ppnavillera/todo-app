#!/usr/bin/env bash
# 스프린트 4A-2 안드로이드 빌드 뒤 짧은 스모크 — 평가자 작성. 계약 harness/contracts/sprint-4A-2.md 7장(1~8), A57·A58·A63(안드로이드)·A66, 행 content-desc 합침(10.1).
# (아래 도우미는 sprint-4A-1-android.sh 에서 그대로 가져왔다.)
# - 에뮬레이터가 필요하므로 SPRINT4A2_ANDROID=1 일 때만 돈다(그 밖에는 SKIP 한 줄 + exit 0 — SKIP 은 통과 근거가 아니다).
# - 로그인은 사람 파일 android-login.sh 로만 한다(H9). 이 스크립트는 TEST_EMAIL·TEST_PASSWORD 를 기기에 치지 않는다.
#   A58 의 비밀번호 칸 확인에는 이 실행에서 REST 로 가입한 일회용 계정(harness-s4a1-and-<시각>@example.com)의 이메일만 친다.
# - REST 준비·확인은 anon 키 + 사용자 토큰(TEST_EMAIL 은 REST 토큰만). 값은 출력하지 않는다.
# - 미리 할 일: flutter build apk --debug --dart-define-from-file=.env.test (계약 7장 1, 평가자가 따로 부르고 로그를 남긴다).
# - 3회차: 시작 때 sprint-4A-1-android-prep.sh(다른 앱 force-stop·load 기록), 입력은 4글자씩 + 값 확인 + 최대 3번(type_checked).
# - 2차 시도(재부팅 뒤, 첫 실행 전 보강): A63 에 폴더 추가(목록 편집 → 폴더 선택 → 폴더 추가)·폴더 이름 바꾸기 칸을 더함,
#   4는 행이 이미 있는 정렬 목록에 더해 새 행 y 가 기존 행보다 위인지 봄, 5는 되돌리기 뒤 6초 기다려 REST open·행 미완료(version 은 INFO).
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
set -uo pipefail

if [ "${SPRINT4A2_ANDROID:-0}" != 1 ]; then
  echo "SKIP A57/A58 안드로이드 스모크 — SPRINT4A2_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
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
SPRINT4A1_ANDROID=1 bash "$HERE/sprint-4A-1-android-prep.sh" a57-4a2 || true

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
STEPS = open(os.path.join(ART, 'sprint-4A-2-android-steps.log'), 'w', encoding='utf-8')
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
        rc, o, _ = adb('shell', 'uiautomator', 'dump', '/sdcard/s4a2-ui.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            _, xml, _ = adb('exec-out', 'cat', '/sdcard/s4a2-ui.xml', timeout=30)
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
        p = os.path.join(ART, f'sprint-4A-2-android-{name}.png'); open(p, 'wb').write(png)
        return f'harness/checks/artifacts/sprint-4A-2-android-{name}.png'
    except Exception:
        return '(화면 없음)'
def notice_px(png):
    """안내 줄 바탕(#323232) 픽셀 수 — 화면 아래 띠(y 1960~2200, x 40~700). 2회차 화면으로 확인: 떠 있으면 약 17640, 없으면 0."""
    try:
        w, h, bpp, R = png_rows(png)
    except Exception:
        return -1
    n = 0
    for y in range(1960, min(2200, h), 2):
        r = R[y]
        for x in range(40, min(700, w), 2):
            q = r[x*bpp:x*bpp+3]
            if abs(q[0]-50) < 10 and abs(q[1]-50) < 10 and abs(q[2]-50) < 10: n += 1
    return n
def notice_probe(tag):
    """체크 직후 부른다: 덤프를 곧바로 시작하고, 0.25초 뒤 화면 A, 덤프가 끝나자마자 화면 B. A·B 둘 다 안내가 떠 있으면 그 덤프는 안내가 떠 있는 동안 찍은 것이다(사람 결정 2026-12-12)."""
    t0 = time.time()
    dp = subprocess.Popen(A + ['shell', 'uiautomator', 'dump', '/sdcard/s4a2-n.xml'], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    time.sleep(0.25)
    pa = subprocess.run(A + ['exec-out', 'screencap', '-p'], capture_output=True, timeout=30).stdout; ta = time.time() - t0
    dp.communicate(timeout=60); td = time.time() - t0
    pb = subprocess.run(A + ['exec-out', 'screencap', '-p'], capture_output=True, timeout=30).stdout; tb = time.time() - t0
    _, xml, _ = adb('exec-out', 'cat', '/sdcard/s4a2-n.xml', timeout=30)
    open(os.path.join(ART, f'sprint-4A-2-android-notice-{tag}-A.png'), 'wb').write(pa)
    open(os.path.join(ART, f'sprint-4A-2-android-notice-{tag}-B.png'), 'wb').write(pb)
    open(os.path.join(ART, f'sprint-4A-2-android-notice-{tag}.xml'), 'w', encoding='utf-8').write(xml)
    ns = []
    for m in NODE_RE.finditer(xml):
        n = m.group(0)
        g = lambda k: html.unescape((re.search(k + r'="([^"]*)"', n) or [None, ''])[1])
        b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', g('bounds'))
        if not b: continue
        x1, y1, x2, y2 = map(int, b.groups())
        ns.append((g('class').split('.')[-1], g('content-desc'), g('text'), (x1 + x2) // 2, (y1 + y2) // 2, (x1, y1, x2, y2)))
    va, vb = notice_px(pa), notice_px(pb)
    hit = {k: any(k in x[1] or k in x[2] for x in ns) for k in ('되돌리기',)}
    hit['옛 안내 글 없음'] = not any('작업이 완료되었습니다' in x[1] + x[2] or '완료 안내' in x[1] for x in ns)   # 6A-1 검수에서 옮김(결A1): 안내 줄 → 글 없는 ↶
    info = {'화면A(+%.1fs) 안내 픽셀' % ta: va, '덤프 끝 +%.1fs' % td: len(ns), '화면B(+%.1fs) 안내 픽셀' % tb: vb, '노드': hit}
    return ns, False, hit, info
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
        step(f'입력 {what}: {t}/3 값 다름(읽은 길이 {len(got) if got is not None else "-"}/{len(value)}' + (f', 읽은 값 「{got}」' if got is not None and '@' not in value else '') + ') — 지우고 다시')
    out(f'INFO INPUT {what} 입력이 3번 모두 친 글과 다름 (기기 부하 확인, 확인 불가로 볼 수 있음)')
    return False

tok = None
q100, q100_ok, a55 = {}, False, {}
notice_nodes = None
made_lists, made_titles, made_tags = [], [], []
def tap_desc(nodes, d):
    n = find(nodes, d)
    if n: tap(n); return True
    return False
def long_press(node, ms=900):
    adb('shell', 'input', 'swipe', str(node[3]), str(node[4]), str(node[3]), str(node[4]), str(ms))
def edit_desc(nodes):
    """EditText 를 감싼 노드 또는 EditText 자신의 content-desc 에 「이름」이 있는가 (3B 결정: 칸을 감싼 노드)."""
    e = edit_node(nodes)
    if not e: return None
    x1, y1, x2, y2 = e[5]
    wraps = [n for n in nodes if n[1] and n[5][0] <= x1 and n[5][1] <= y1 and n[5][2] >= x2 and n[5][3] >= y2]
    return any(n[1] == '이름' or n[1].startswith('이름\n') for n in wraps + [e])
def lum(c):
    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(c[0]) + 0.7152 * ch(c[1]) + 0.0722 * ch(c[2])
def png_rows(png):
    import zlib, struct
    pos, w, h, idat, ct = 8, 0, 0, b'', 0
    while pos < len(png):
        ln = struct.unpack('>I', png[pos:pos+4])[0]; typ = png[pos+4:pos+8]; body = png[pos+8:pos+8+ln]; pos += 12 + ln
        if typ == b'IHDR': w, h, bd, ct = struct.unpack('>IIBB', body[:10])
        elif typ == b'IDAT': idat += body
    raw = zlib.decompress(idat); bpp = {2: 3, 6: 4}[ct]; stride = w * bpp; rows = []; prev = bytearray(stride); i = 0
    for y in range(h):
        f = raw[i]; i += 1; line = bytearray(raw[i:i+stride]); i += stride
        for x in range(stride):
            a = line[x-bpp] if x >= bpp else 0; b = prev[x]; c = prev[x-bpp] if x >= bpp else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + ((a + b) >> 1)) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        rows.append(line); prev = line
    return w, h, bpp, rows
def status_contrast(png, sb_h, x0, x1):
    """상태 표시줄 띠(0..sb_h) 의 [x0,x1) 에서 가장 흔한 색 = 배경, 배경과 가장 멀리 떨어진 밝기 10% 픽셀 = 글자. 대비 (L1+0.05)/(L2+0.05)."""
    w, h, bpp, rows = png_rows(png)
    from collections import Counter
    px = []
    for y in range(2, min(sb_h, h)):
        r = rows[y]
        for x in range(x0, min(x1, w), 2):
            px.append((r[x*bpp], r[x*bpp+1], r[x*bpp+2]))
    if not px: return None
    bg = Counter((p[0] // 8, p[1] // 8, p[2] // 8) for p in px).most_common(1)[0][0]
    bgc = (bg[0] * 8 + 4, bg[1] * 8 + 4, bg[2] * 8 + 4); lb = lum(bgc)
    far = sorted(px, key=lambda p: -abs(lum(p) - lb))
    fg = far[:max(1, len(far) // 200)]
    lf = sum(lum(p) for p in fg) / len(fg)
    hi, lo = max(lf, lb), min(lf, lb)
    return round((hi + 0.05) / (lo + 0.05), 2), bgc
try:
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise RuntimeError(f'TEST_EMAIL REST 토큰 HTTP {st}')
    tok = j['access_token']
    _, inbox = http('GET', '/rest/v1/lists?select=id&is_inbox=eq.true', None, tok)
    # 정렬 확인용 목록(우선순위 0·5·3) — 7장 6
    st, j = http('POST', '/rest/v1/lists', {'name': f'S4A2A 정렬 {STAMP[-5:]}', 'sort_order': 900}, tok, 'return=representation')
    SL = j[0]; made_lists.append(SL['id'])
    for t, p, so in (('S4A2A p0', 0, 1), ('S4A2A p5', 5, 2), ('S4A2A p3', 3, 3)):
        http('POST', '/rest/v1/tasks', {'title': t, 'list_id': SL['id'], 'priority': p, 'sort_order': so}, tok); made_titles.append(t)
    fname = f'S4A2A 폴더 {STAMP[-4:]}'
    st, j = http('POST', '/rest/v1/list_groups', {'name': fname, 'sort_order': 901}, tok, 'return=representation')
    FG = j[0] if j else None
    if FG:
        st, j = http('POST', '/rest/v1/lists', {'name': f'S4A2A 폴더안 {STAMP[-4:]}', 'sort_order': 902, 'group_id': FG['id']}, tok, 'return=representation')
        if j: made_lists.append(j[0]['id'])
    step(f'폴더 준비 {bool(FG)}')
    tagname = f's4a2tag{STAMP[-5:]}'
    http('POST', '/rest/v1/tags', {'name': tagname, 'sort_order': 900}, tok); made_tags.append(tagname)
    other_email = f'harness-s4a2-and-{STAMP}@example.com'
    st, _ = http('POST', '/auth/v1/signup', {'email': other_email, 'password': 'Hx-' + secrets.token_hex(8)})
    step(f'일회용 계정 가입 HTTP {st}')
    # ── 1·2. 설치·데이터 지움 → (A58) 로그인 칸 이름 ──
    rc, o, _ = adb('install', '-r', APK, timeout=300)
    if rc != 0 or 'Success' not in o: raise RuntimeError('adb install 실패')
    adb('shell', 'pm', 'clear', PKG)
    adb('shell', 'settings', 'put', 'system', 'accelerometer_rotation', '0')
    adb('shell', 'settings', 'put', 'system', 'user_rotation', '0')
    adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
    nodes = wait_screen(lambda n: has(n, '이메일로 로그인'), 90)
    if not has(nodes, '이메일로 로그인'): raise RuntimeError(f'첫 화면이 안 뜸 → {shot("landing")}')
    tap(find(nodes, '이메일로 로그인'))
    nodes = wait_screen(lambda n: any(x[0] == 'EditText' for x in n), 30)
    a58 = {'email': has(nodes, '로그인 이메일')}
    if not type_checked(other_email, '일회용 이메일'): raise RuntimeError('일회용 이메일 입력이 3번 모두 빠짐 (확인 불가)')
    hide_ime(); time.sleep(0.5)
    nodes = dump(); tap_desc(nodes, '다음')
    nodes = wait_screen(lambda n: has(n, '로그인 비밀번호'), 30)
    a58['password'] = has(nodes, '로그인 비밀번호')
    for _ in range(3):
        nodes = dump()
        if has(nodes, '이메일로 로그인'): break
        if not tap_desc(nodes, '뒤로'): break
        time.sleep(1.2)
    # ── 2. android-login.sh 로 로그인 ──
    lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
    login_line = (lr.stdout.strip().splitlines() or [''])[-1]
    step(f'android-login.sh 종료 {lr.returncode}: {login_line}')
    if lr.returncode != 0: raise RuntimeError(f'android-login.sh 종료 {lr.returncode} 「{login_line}」 (확인 불가)')
    nodes = wait_screen(lambda n: has(n, '목록 불러옴'), 60)
    s2 = has(nodes, '목록 불러옴')
    shot('inbox')
    # ── 3. 서랍 → 추가 → 새로 만들기 → 목록 → 이름·색 → ✓ ──
    a63 = {}
    s3 = False
    newname = f'S4A2A-new-{STAMP[-4:]}'  # adb input text 는 한글·빈칸을 못 친다(1번째 실행에서 7/14 자만 들어감)
    if tap_desc(nodes, '메뉴 열기'):
        nodes = wait_screen(lambda n: has(n, '추가'), 20); tap_desc(nodes, '추가')
        nodes = wait_screen(lambda n: has(n, '새로 만들기'), 15); tap_desc(nodes, '새로 만들기')
        nodes = wait_screen(lambda n: has(n, '목록'), 15); tap_desc(nodes, '목록')
        nodes = wait_screen(lambda n: edit_node(n) is not None, 20)
        a63['목록 추가'] = edit_desc(nodes)
        shot('list-new')
        typed = type_checked(newname, '새 목록 이름'); hide_ime(); time.sleep(0.6)
        nodes = dump(); tap_desc(nodes, '색상 빨강'); time.sleep(0.4)
        nodes = dump(); tap_desc(nodes, '목록 저장')
        end = time.time() + 20; row = None
        while time.time() < end:
            _, r = http('GET', f'/rest/v1/lists?select=id,color&name=eq.{urllib.request.quote(newname)}', None, tok)
            if r: row = r[0]; made_lists.append(row['id']); break
            time.sleep(0.5)
        nodes = wait_screen(lambda n: has(n, f'메뉴 {newname}'), 20)
        s3 = typed and bool(row and row['color']) and has(nodes, f'메뉴 {newname}')
        shot('list-made')
        # A63: 목록 편집(미리 채운 칸) — 길게 누르기 → 편집
        rn = find(nodes, f'메뉴 {newname}')
        if rn:
            long_press(rn); nodes = wait_screen(lambda n: has_text(n, '편집'), 10)
            e = next((x for x in nodes or [] if x[1] == '편집' or x[2] == '편집'), None)
            if e:
                tap(e); nodes = wait_screen(lambda n: edit_node(n) is not None, 20)
                a63['목록 편집'] = edit_desc(nodes); shot('list-edit')
                hide_ime(); time.sleep(0.5); nodes = dump()
                if not any(x[1].startswith('폴더 선택') for x in nodes or []):
                    mt = next((x for x in nodes or [] if x[1] == '더 보기' or x[2] == '더 보기' or x[1].startswith('더 보기')), None)
                    if mt: tap(mt); time.sleep(0.6); nodes = dump()
                fp = next((x for x in nodes or [] if x[1].startswith('폴더 선택')), None)
                if not fp:
                    step('목록 편집 노드(content-desc|text): ' + ' / '.join(f'{x[0]}「{x[1][:40]}」|「{x[2][:20]}」' for x in nodes or [] if x[1] or x[2]))
                    fp = next((x for x in nodes or [] if '폴더 없음' in x[1] or x[2] == '폴더 없음'), None)
                    if fp: step(f'「폴더 선택」 이름 없이 「폴더 없음」 글자 노드로 엶 (content-desc 「{fp[1][:40]}」)')
                if fp:
                    tap(fp); nodes = wait_screen(lambda n: has(n, '폴더 추가'), 10)
                    if tap_desc(nodes, '폴더 추가'):
                        nodes = wait_screen(lambda n: edit_node(n) is not None, 15)
                        a63['폴더 추가'] = edit_desc(nodes); shot('folder-add')
                else:
                    step('목록 편집: 「폴더 선택」 줄을 찾지 못함')
                for _ in range(4):
                    nodes = dump()
                    if has(nodes, '닫기') and has(nodes, '목록 저장') and edit_node(nodes) is not None and not has(nodes, '폴더 추가'): break
                    adb('shell', 'input', 'keyevent', '111'); time.sleep(0.8)
                tap_desc(dump(), '닫기'); time.sleep(1)
        # A63: 새 태그(빈 칸)·태그 이름 바꾸기(미리 채운 칸)
        nodes = wait_screen(lambda n: has(n, '추가') or has(n, '메뉴 열기'), 10)
        if not has(nodes, '추가'): tap_desc(nodes, '메뉴 열기'); nodes = wait_screen(lambda n: has(n, '추가'), 10)
        tap_desc(nodes, '추가'); nodes = wait_screen(lambda n: has(n, '새로 만들기'), 10); tap_desc(nodes, '새로 만들기')
        nodes = wait_screen(lambda n: has(n, '태그'), 10)
        tg = [x for x in nodes or [] if x[1] == '태그']
        if tg: tap(tg[-1])
        nodes = wait_screen(lambda n: edit_node(n) is not None, 15)
        a63['새 태그'] = edit_desc(nodes)
        adb('shell', 'input', 'keyevent', '111'); time.sleep(0.6); hide_ime(); adb('shell', 'input', 'keyevent', '111'); time.sleep(1)
        nodes = wait_screen(lambda n: has(n, '추가') or has(n, '메뉴 열기'), 10)
        if not has(nodes, '추가'): tap_desc(nodes, '메뉴 열기'); nodes = wait_screen(lambda n: has(n, '추가'), 10)
        if not has(nodes, f'메뉴 {tagname}'):
            tap_desc(nodes, '메뉴 태그'); nodes = wait_screen(lambda n: has(n, f'메뉴 {tagname}'), 10)
        tr = find(nodes, f'메뉴 {tagname}')
        if tr:
            long_press(tr); nodes = wait_screen(lambda n: has_text(n, '이름 바꾸기'), 10)
            e = next((x for x in nodes or [] if x[1] == '이름 바꾸기' or x[2] == '이름 바꾸기'), None)
            if e:
                tap(e); nodes = wait_screen(lambda n: edit_node(n) is not None, 15)
                a63['태그 이름 바꾸기'] = edit_desc(nodes); shot('tag-rename')
                adb('shell', 'input', 'keyevent', '111'); time.sleep(0.6); hide_ime(); adb('shell', 'input', 'keyevent', '111'); time.sleep(1)
    nodes = wait_screen(lambda n: has(n, '추가') or has(n, '메뉴 열기'), 10)
    if not has(nodes, '추가'): tap_desc(nodes, '메뉴 열기'); nodes = wait_screen(lambda n: has(n, '추가'), 10)
    fr = find(nodes, f'메뉴 {fname}')
    if not fr:
        adb('shell', 'input', 'swipe', '400', '1700', '400', '700', '400'); time.sleep(1); nodes = dump(); fr = find(nodes, f'메뉴 {fname}')
    if fr:
        long_press(fr); nodes = wait_screen(lambda n: has_text(n, '이름 바꾸기'), 10)
        e = next((x for x in nodes or [] if x[1] == '이름 바꾸기' or x[2] == '이름 바꾸기'), None)
        if e:
            tap(e); nodes = wait_screen(lambda n: edit_node(n) is not None, 15)
            a63['폴더 이름 바꾸기'] = edit_desc(nodes); shot('folder-rename')
            adb('shell', 'input', 'keyevent', '111'); time.sleep(0.6); hide_ime(); adb('shell', 'input', 'keyevent', '111'); time.sleep(1)
    else:
        step('폴더 줄을 메뉴에서 찾지 못함'); a63['폴더 이름 바꾸기'] = None
    for k in ('폴더 추가', '폴더 이름 바꾸기'): a63.setdefault(k, None)
    step(f'A63 {a63}')
    # ── 4. 「+」 → 맨 위, REST ──
    nodes = wait_screen(lambda n: has(n, '메뉴 열기') or has(n, '빠른 추가 열기'), 15)
    if has(nodes, '메뉴 열기') and not has(nodes, '빠른 추가 열기'): pass
    if not has(nodes, f'메뉴 {SL["name"]}'):
        tap_desc(nodes, '메뉴 열기'); nodes = wait_screen(lambda n: has(n, f'메뉴 {SL["name"]}'), 10)
    tap_desc(nodes, f'메뉴 {SL["name"]}')
    wait_screen(lambda n: has(n, 'S4A2A p5 열기'), 15)
    t_add = f'S4A2A-quick-{STAMP[-6:]}'; made_titles.append(t_add)
    s4 = False; rowinfo = {}
    nodes = dump()
    if tap_desc(nodes, '빠른 추가 열기'):
        nodes = wait_screen(lambda n: edit_node(n) is not None, 20); time.sleep(0.8)
        ok = type_checked(t_add, '빠른 추가 제목')
        nodes = dump(); tap_desc(nodes, '할 일 추가')
        end = time.time() + 20
        while time.time() < end:
            _, r = http('GET', f'/rest/v1/tasks?select=id&title=eq.{urllib.request.quote(t_add)}', None, tok)
            if r: s4 = ok; break
            time.sleep(0.5)
        hide_ime(); time.sleep(0.4); adb('shell', 'input', 'keyevent', '111'); time.sleep(1)
        nodes = wait_screen(lambda n: has(n, f'{t_add} 열기'), 15)
        me = find(nodes, f'{t_add} 열기'); others = [x[4] for x in nodes or [] if x[1].startswith('S4A2A p') and x[1].endswith(' 열기')]   # 4B-1 이전: 행 = 「{제목} 열기」
        top = bool(me) and len(others) == 3 and all(me[4] < y for y in others)
        step(f'4 새 행 y {me[4] if me else None}, 기존 행 y {sorted(others)} → 맨 위 {top}')
        opt = find(nodes, '목록 옵션')
        _, dens, _ = adb('shell', 'wm', 'density'); dm_ = re.findall(r'(\d+)', dens); dpr = (int(dm_[-1]) / 160) if dm_ else 2.625
        _, sz, _ = adb('shell', 'wm', 'size'); wpx = int((re.findall(r'(\d+)x\d+', sz) or ['1080'])[-1])
        a55 = {'⋮ 가운데 dp': round(opt[3] / dpr, 1) if opt else None, '화면 폭 dp': round(wpx / dpr, 1), '⋮ 오른쪽 끝 dp': round(opt[5][2] / dpr, 1) if opt else None}
        step(f'A55 ⋮ {a55} (원본 03-inbox ≈385/411)')
        s4 = s4 and top
        # 행 content-desc: 제목 노드가 따로(제목 글자 그대로) 있고 체크 상자·열기(4B-1, 수정 단추 대신)·삭제가 따로
        rowinfo = {'제목 노드': any(x[1] == t_add or x[2] == t_add for x in nodes or []),
                   '체크 상자': has(nodes, f'{t_add} 완료'), '열기': has(nodes, f'{t_add} 열기'), '옛 삭제 단추 없음': not has(nodes, f'{t_add} 삭제'),
                   '합친 노드': [x[1][:60] for x in nodes or [] if t_add in x[1] and x[1] not in (t_add, f'{t_add} 완료', f'{t_add} 수정', f'{t_add} 열기', f'{t_add} 삭제')]}
        shot('added')
    step(f'행 노드 {rowinfo}')
    # ── 5. 체크 → 안내 → 되돌리기 → REST open ──
    s5 = False
    nodes = dump(); cb = find(nodes, f'{t_add} 완료')
    if cb:
        # 안내는 3000ms(undoNoticeDuration) 뒤 닫히는데 uiautomator 덤프가 1.5~3초 걸려, 덤프로 찾고 누르면 늦는다(1·2번째 실행: 6.0초·3.1초에 눌러 빗나감).
        # 그래서 (가) 한 번 체크해 덤프로 「되돌리기」 자리를 알아 두고, 완료 칸의 「완료 해제」로 다시 연 뒤 (나) 다시 체크하고 약 1.2초 뒤 그 자리를 바로 누른다.
        # 3회차(사람 결정 2026-12-12): 노드 판정은 안내가 화면에 떠 있는 동안 찍은 덤프로만 한다(덤프 앞뒤 화면 A·B 둘 다 안내가 보일 때).
        # 닫힌 뒤 읽은 것이면 스크립트 타이밍 — 완료 해제로 다시 열고 다시 시도(최대 3번).
        u = None; notice = False; decisive = None
        for attempt in range(1, 4):
            nodes = dump(); cb = find(nodes, f'{t_add} 완료')
            if not cb: step(f'5(가) {attempt}번째: 체크 상자 없음'); break
            tap(cb)
            ns, vis, hit, ninfo = notice_probe(f'r3-{attempt}')
            step(f'5(가) {attempt}번째: {ninfo}')
            # 노드가 덤프에 있으면 그 덤프는 안내가 트리에 있는 동안 찍힌 것이다(닫히면 노드도 없어진다) → 「있음」은 그대로 판정.
            # 노드가 없을 때만 덤프 앞뒤 화면 A·B 로 안내가 떠 있었는지 확인해 「없음」을 판정한다(1번째 실행은 이 구분이 거꾸로라 3번 모두 버렸다).
            if all(hit.values()):
                decisive = hit; u = find(ns, '되돌리기') or next((x for x in ns if x[2] == '되돌리기' or x[1].startswith('되돌리기')), None)
                notice = hit['되돌리기'] and hit['옛 안내 글 없음']
                break
            step(f'5(가) {attempt}번째: 덤프 앞뒤 화면에 안내가 다 떠 있지 않음 → 타이밍(판정 아님), 완료 해제 뒤 다시')
            time.sleep(3.5)
            nodes = wait_screen(lambda n: has(n, f'{t_add} 완료 해제'), 10)
            rc0 = find(nodes, f'{t_add} 완료 해제')
            if rc0: tap(rc0); time.sleep(3)
        notice_nodes = decisive
        step(f'5(가) 판정 덤프(안내 떠 있는 동안) 노드 {decisive}, 「되돌리기」 자리 {u[3:5] if u else None}')
        seen = []
        if u:
            time.sleep(3.5)
            nodes = wait_screen(lambda n: has(n, f'{t_add} 완료 해제'), 10)
            rc_ = find(nodes, f'{t_add} 완료 해제')
            if rc_: tap(rc_)
            end = time.time() + 15
            while time.time() < end:
                _, r = http('GET', f'/rest/v1/tasks?select=status&title=eq.{urllib.request.quote(t_add)}', None, tok)
                if r and r[0]['status'] == 'open': break
                time.sleep(0.5)
            nodes = wait_screen(lambda n: has(n, f'{t_add} 완료'), 10)
            cb2 = find(nodes, f'{t_add} 완료')
            step(f'5 완료 해제 {bool(rc_)} → 다시 열림(행) {bool(cb2)}')
            if cb2:
                tap(cb2); t2 = time.time()
                time.sleep(0.6)
                sc = subprocess.Popen(A + ['exec-out', 'screencap', '-p'], stdout=subprocess.PIPE)
                time.sleep(0.6)
                tap(u); step(f'5(나) 체크 → 되돌리기 자리 누름까지 {time.time() - t2:.1f}초')
                png = sc.communicate(timeout=30)[0]
                open(os.path.join(ART, 'sprint-4A-2-android-notice.png'), 'wb').write(png)
                for _ in range(12):
                    _, r = http('GET', f'/rest/v1/tasks?select=status,version&title=eq.{urllib.request.quote(t_add)}', None, tok)
                    if r: seen.append((r[0]['status'], r[0]['version']))
                    time.sleep(0.5)
        nodes = dump()
        row_open = has(nodes, f'{t_add} 완료')
        step(f'5 안내 {notice}, 되돌리기 {bool(u)}, 되돌리기 뒤 6초 REST (status,version) {seen}, 행 체크 상자 미완료 이름 {row_open}')
        s5 = notice and bool(u) and bool(seen) and seen[-1][0] == 'open' and row_open
        # ── 5(다) Q100 안드로이드: 체크 → 서랍 열기 → 서랍을 연 채 「되돌리기」 자리 누르기 → REST open (2회차) ──
        mo = find(nodes, '메뉴 열기'); cb3 = find(nodes, f'{t_add} 완료')
        if u and mo and cb3:
            tap(cb3); t3 = time.time(); time.sleep(0.4)
            tap(mo); time.sleep(0.7)
            sc = subprocess.Popen(A + ['exec-out', 'screencap', '-p'], stdout=subprocess.PIPE)
            time.sleep(0.4)
            tap(u); step(f'5(다) 체크 → 서랍 열기 → 되돌리기 자리 누름까지 {time.time() - t3:.1f}초')
            open(os.path.join(ART, 'sprint-4A-2-android-q100-drawer.png'), 'wb').write(sc.communicate(timeout=30)[0])
            seen3 = []
            for _ in range(10):
                _, r = http('GET', f'/rest/v1/tasks?select=status,version&title=eq.{urllib.request.quote(t_add)}', None, tok)
                if r: seen3.append((r[0]['status'], r[0]['version']))
                time.sleep(0.5)
            nodes = dump(); drawer_still = has(nodes, '추가')
            q100 = {'REST': seen3[-3:], '누른 뒤 서랍 그대로': drawer_still}
            q100_ok = bool(seen3) and seen3[-1][0] == 'open'
            step(f'Q100 안드로이드 {q100}')
            adb('shell', 'input', 'keyevent', '111'); time.sleep(0.8)
            nodes = dump(); q100['행 미완료'] = has(nodes, f'{t_add} 완료'); q100_ok = q100_ok and q100['행 미완료']
        else:
            q100, q100_ok = {'준비': f'되돌리기 자리 {bool(u)}, 메뉴 열기 {bool(mo)}, 체크 상자 {bool(cb3)}'}, False
    # ── 6. 정렬 우선 순위 → 강제 종료 → 다시 켜기 ──
    s6 = False; order = []
    nodes = dump()
    if not has(nodes, f'메뉴 {SL["name"]}'): tap_desc(nodes, '메뉴 열기'); nodes = wait_screen(lambda n: has(n, f'메뉴 {SL["name"]}'), 15)
    tap_desc(nodes, f'메뉴 {SL["name"]}'); time.sleep(1.5)
    nodes = dump()
    if tap_desc(nodes, '목록 옵션'):
        nodes = wait_screen(lambda n: has_text(n, '그룹 및 정렬'), 10)
        g = next((x for x in nodes or [] if x[1] == '그룹 및 정렬' or x[2] == '그룹 및 정렬'), None)
        if g: tap(g)
        nodes = wait_screen(lambda n: any(x[1].startswith('정렬 우선 순위') for x in n), 10)
        c = next((x for x in nodes or [] if x[1].startswith('정렬 우선 순위')), None)
        if c: tap(c); time.sleep(1)
        adb('shell', 'input', 'keyevent', '111'); time.sleep(1)
        _, r = http('GET', f'/rest/v1/lists?select=sort_by&id=eq.{SL["id"]}', None, tok)
        saved = r and r[0]['sort_by'] == 'priority'
        adb('shell', 'am', 'force-stop', PKG); time.sleep(1)
        adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
        nodes = wait_screen(lambda n: has(n, '목록 불러옴') or has(n, '이메일로 로그인'), 60)
        if not has(nodes, f'S4A2A p5 열기'):
            tap_desc(nodes, '메뉴 열기'); nodes = wait_screen(lambda n: has(n, f'메뉴 {SL["name"]}'), 15)
            tap_desc(nodes, f'메뉴 {SL["name"]}'); nodes = wait_screen(lambda n: has(n, 'S4A2A p5 열기'), 15)
        rows = sorted([x for x in nodes or [] if x[1].startswith('S4A2A p') and x[1].endswith(' 열기')], key=lambda x: x[4])
        order = [x[1].split(' ')[1] for x in rows]
        s6 = bool(saved) and not has(nodes, '이메일로 로그인') and order == ['p5', 'p3', 'p0']
        shot('sorted')
    # ── 7. 가로 → 고정 메뉴, 상태 표시줄 대비 (A66) ──
    adb('shell', 'settings', 'put', 'system', 'user_rotation', '1'); time.sleep(3)
    nodes = wait_screen(lambda n: has(n, '메뉴 기본함') and not has(n, '메뉴 열기'), 30)
    s7 = has(nodes, '메뉴 기본함') and not has(nodes, '메뉴 열기')
    time.sleep(1.5)
    rc, png, _ = adb('exec-out', 'screencap', '-p', binary=True, timeout=30)
    open(os.path.join(ART, 'sprint-4A-2-android-landscape.png'), 'wb').write(png)
    _, dm, _ = adb('shell', 'dumpsys', 'window', timeout=30)
    m = re.search(r'statusBars[^\n]*?frame=\[\d+,\d+\]\[\d+,(\d+)\]', dm)
    sb_h = int(m.group(1)) if m else 63
    menu = find(nodes, '메뉴 기본함')
    mx = menu[5][2] if menu else 900
    w0 = png_rows(png)[0]
    c_left = status_contrast(png, sb_h, 0, mx); c_right = status_contrast(png, sb_h, mx, w0)
    a66 = {'상태 표시줄 높이': sb_h, '메뉴 쪽 대비': c_left, '목록 쪽 대비': c_right}
    step(f'A66 {a66}')
    adb('shell', 'settings', 'put', 'system', 'user_rotation', '0'); time.sleep(3)
    # ── 8. 설정 → 로그아웃 → 주기 작업 없음 ──
    nodes = wait_screen(lambda n: has(n, '메뉴 열기'), 30)
    s8 = False; lo_pop = None
    if tap_desc(nodes, '메뉴 열기'):
        nodes = wait_screen(lambda n: has(n, '설정'), 20)
        if tap_desc(nodes, '설정'):
            nodes = wait_screen(lambda n: has(n, '로그아웃'), 20)
            if tap_desc(nodes, '로그아웃'):
                # 여기까지 친 글은 모두 저장했다 → 확인 창은 뜨면 안 된다. 뜨면 누르지 않고 실패로 둔다.
                # (이름 창들은 고치지 않고 닫았고, 새 목록·빠른 추가는 서버에 만들어진 것을 봤다)
                nodes = wait_screen(lambda n: has(n, '이메일로 로그인') or logout_popup(n), 30)
                lo_pop = logout_popup(nodes)
                step(f'8 로그아웃 확인 창: {lo_pop or "없음"}')
                time.sleep(2)
                s8 = has(nodes, '이메일로 로그인') and lo_pop is None and jobs() == 0
    res = {'2 로그인→기본함': s2, '3 새 목록(이름·색·✓)': s3, '4 「+」 맨 위·REST': s4, '5 완료·되돌리기·REST open': s5,
           f'6 정렬 우선 순위·다시 켜기 {order}': s6, '7 가로 고정 메뉴': s7, '8 로그아웃·주기 작업 0' + (f'(뜨면 안 되는 확인 창: {lo_pop})' if lo_pop else ''): s8}
    (PASS if all(res.values()) else FAIL)('A57', f'android-login.sh 「{login_line}」; ' + ', '.join(f'{k} {"OK" if v else "실패"}' for k, v in res.items()) + ' (화면 artifacts/sprint-4A-2-android-*.png)')
    (PASS if a58.get('email') and a58.get('password') else FAIL)('A58', f'로그인 칸 content-desc {a58}')
    (PASS if a63 and all(a63.values()) else FAIL)('A63(안드로이드)', f'이름 칸을 감싼 노드 content-desc 「이름」: {a63}')
    rok = rowinfo.get('제목 노드') and rowinfo.get('체크 상자') and rowinfo.get('열기') and rowinfo.get('삭제')
    (PASS if rok else FAIL)('ROW', f'(10.1·10.4) 행 노드: {rowinfo}')
    nn = notice_nodes
    (PASS if nn and all(nn.values()) else FAIL)('NOTICE(안드로이드 접근성)', f'안내가 떠 있는 동안 찍은 덤프의 노드 {nn} (None 이면 떠 있는 동안의 덤프를 못 얻음 — 타이밍, 판정 불가; 화면 artifacts/sprint-4A-2-android-notice-r3-*-A/B.png)')
    (PASS if q100_ok else FAIL)('Q100(안드로이드)', f'서랍을 연 채 되돌리기: {q100} (화면 artifacts/sprint-4A-2-android-q100-drawer.png)')
    ok55 = a55.get('⋮ 가운데 dp') is not None and abs(a55['⋮ 가운데 dp'] - 385) <= 6
    (PASS if ok55 else FAIL)('A55(안드로이드 ⋮)', f'{a55} (원본 ≈385dp, ±6dp)')
    ok66 = c_left and c_right and c_left[0] >= 4.5 and c_right[0] >= 4.5
    (PASS if ok66 else FAIL)('A66(측정)', f'{a66} → artifacts/sprint-4A-2-android-landscape.png (직접 판정은 평가 파일)')
except Exception as e:
    FAIL('A57', f'준비·진행 실패: {str(e).splitlines()[0]}')
finally:
    adb('shell', 'settings', 'put', 'system', 'user_rotation', '0')
    if tok:
        _, r = http('GET', '/rest/v1/tasks?select=id&title=like.S4A2A*', None, tok)
        if r: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': [x['id'] for x in r], 'p_skip_trash': True}, tok)
        _, r = http('GET', '/rest/v1/lists?select=id&name=like.S4A2A*', None, tok)
        for x in r or []: http('POST', '/rest/v1/rpc/delete_list', {'p_list_id': x['id']}, tok)
        _, r = http('GET', '/rest/v1/tasks?select=id&title=like.S4A2A*', None, tok)
        if r: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': [x['id'] for x in r], 'p_skip_trash': True}, tok)
        _, r = http('GET', '/rest/v1/list_groups?select=id&name=like.S4A2A*', None, tok)
        for x in r or []: http('DELETE', f'/rest/v1/list_groups?id=eq.{x["id"]}', None, tok)
        _, r = http('GET', '/rest/v1/tags?select=name&name=like.s4a2tag*', None, tok)
        for x in r or []: http('POST', '/rest/v1/rpc/delete_tag', {'p_name': x['name']}, tok)
sys.exit(1 if failed else 0)
PY
