#!/usr/bin/env bash
# 스프린트 4B-1 안드로이드 빌드 뒤 짧은 스모크 — 평가자 작성. 계약 harness/contracts/sprint-4B-1.md 7장(1~9), A31·A28(안드로이드)·A9b(안드로이드 끌기).
# - 에뮬레이터가 필요하므로 SPRINT4B1_ANDROID=1 일 때만 돈다(그 밖에는 SKIP 한 줄 + exit 0 — 통과 근거 아님).
# - 로그인은 사람 파일 android-login.sh 로만(H9). 계정 값을 읽거나 치지 않는다. REST 는 anon 키 + TEST_EMAIL 사용자 토큰.
# - 미리 할 일: flutter build apk --debug --dart-define-from-file=.env.test (7장 1, 평가자가 따로 부르고 로그를 남긴다).
# - 노드 이름은 sprint-4B-1-android-lib.sh 의 name_is(V11: 값 앞부분을 뗀 뒤 정확히 같음)로 찾는다. 입력은 4글자씩 + 값 확인.
# 출력: `PASS|FAIL|INFO <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1, 환경 탓(확인 불가)은 2.
set -uo pipefail
if [ "${SPRINT4B1_ANDROID:-0}" != 1 ]; then
  echo "SKIP A31 안드로이드 스모크 — SPRINT4B1_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
APK="$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk"
[ -f "$APK" ] || { echo "FAIL A31 디버그 apk 가 없음 (확인 불가)"; exit 2; }
SPRINT4A1_ANDROID=1 bash "$HERE/sprint-4A-1-android-prep.sh" a31-4b1 || true

SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" \
SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
python3 -I - "$ROOT" "$ART" "$APK" "${ANDROID_SERIAL:-emulator-5554}" <<'PY'
import html, json, os, re, subprocess, sys, time, urllib.request, urllib.error
ROOT, ART, APK, SERIAL = sys.argv[1:5]
PKG = 'io.github.ppnavillera.halilapp'
A = ['adb', '-s', SERIAL]
URL, ANON = os.environ['SUPA_URL'].rstrip('/'), os.environ['SUPA_ANON']
EMAIL, PASSWORD = os.environ['U_EMAIL'], os.environ['U_PASSWORD']
for k in ('SUPA_URL', 'SUPA_ANON', 'U_EMAIL', 'U_PASSWORD'):
    os.environ.pop(k, None)
S = str(int(time.time()))[-5:]
STEPS = open(os.path.join(ART, 'sprint-4B-1-android-steps.log'), 'w', encoding='utf-8')
failed = False
class EnvStop(Exception): pass
def out(line): print(line, flush=True); STEPS.write(line + '\n'); STEPS.flush()
def step(msg): STEPS.write(f'[{time.strftime("%H:%M:%S")}] {msg}\n'); STEPS.flush()
def PASS(c, m): out(f'PASS {c} {m}')
def FAIL(c, m):
    global failed; failed = True; out(f'FAIL {c} {m}')
def adb(*args, timeout=120, binary=False):
    r = subprocess.run(A + list(args), capture_output=True, timeout=timeout)
    return r.returncode, (r.stdout if binary else r.stdout.decode('utf-8', 'replace')), r.stderr.decode('utf-8', 'replace')
def dev_ms():
    _, o, _ = adb('shell', 'date', '+%s%3N', timeout=30)
    try: return int(o.strip())
    except ValueError: return int(time.time() * 1000)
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
LAST_XML = ['']
def dump(limit_s=30):
    t0 = time.time()
    while True:
        rc, o, _ = adb('shell', 'uiautomator', 'dump', '/sdcard/s4b1-ui.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            _, xml, _ = adb('exec-out', 'cat', '/sdcard/s4b1-ui.xml', timeout=30)
            LAST_XML[0] = xml
            nodes = []
            for m in NODE_RE.finditer(xml):
                n = m.group(0)
                g = lambda k: html.unescape((re.search(k + r'="([^"]*)"', n) or [None, ''])[1])
                b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', g('bounds'))
                if not b: continue
                x1, y1, x2, y2 = map(int, b.groups())
                nodes.append((g('class').split('.')[-1], g('content-desc'), g('text'), (x1 + x2) // 2, (y1 + y2) // 2, (x1, y1, x2, y2)))
            return nodes
        if time.time() - t0 > limit_s: return None
        time.sleep(0.5)
def wait_screen(cond, limit_s):
    end = time.time() + limit_s
    while True:
        nodes = dump()
        if nodes is not None and cond(nodes): return nodes
        if time.time() > end: return nodes
        time.sleep(0.4)
def tap(node): adb('shell', 'input', 'tap', str(node[3]), str(node[4]))
def screencap(name):
    try:
        _, png, _ = adb('exec-out', 'screencap', '-p', binary=True, timeout=30)
        open(os.path.join(ART, f'sprint-4B-1-android-{name}.png'), 'wb').write(png)
        return f'harness/checks/artifacts/sprint-4B-1-android-{name}.png'
    except Exception:
        return '(화면 없음)'
exec(subprocess.run(['bash', os.path.join(os.path.dirname(os.path.abspath(ART)), 'sprint-4B-1-android-lib.sh'), '--py'], capture_output=True, text=True).stdout, globals())
def png_px(png, x, y, r=10):
    import zlib, struct
    pos, w, h, idat, ct = 8, 0, 0, b'', 0
    while pos < len(png):
        ln = struct.unpack('>I', png[pos:pos+4])[0]; typ = png[pos+4:pos+8]; body = png[pos+8:pos+8+ln]; pos += 12 + ln
        if typ == b'IHDR': w, h, bd, ct = struct.unpack('>IIBB', body[:10])
        elif typ == b'IDAT': idat += body
    raw = zlib.decompress(idat); bpp = {2: 3, 6: 4}[ct]; stride = w * bpp; rows = []; prev = bytearray(stride); i = 0
    for yy in range(h):
        f = raw[i]; i += 1; line = bytearray(raw[i:i+stride]); i += stride
        for xx in range(stride):
            a = line[xx-bpp] if xx >= bpp else 0; b = prev[xx]; c = prev[xx-bpp] if xx >= bpp else 0
            if f == 1: line[xx] = (line[xx] + a) & 255
            elif f == 2: line[xx] = (line[xx] + b) & 255
            elif f == 3: line[xx] = (line[xx] + ((a + b) >> 1)) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[xx] = (line[xx] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        rows.append(line); prev = line
    return [(rows[yy][xx*bpp], rows[yy][xx*bpp+1], rows[yy][xx*bpp+2]) for yy in range(max(0, y-r), min(h, y+r)) for xx in range(max(0, x-r), min(w, x+r))]
def task(tok, tid, sel='*'):
    _, r = http('GET', f'/rest/v1/tasks?select={sel}&id=eq.{tid}', None, tok); return (r or [None])[0]
def until(fn, limit=20, every=0.5):
    end = time.time() + limit
    while True:
        v = fn()
        if v: return v
        if time.time() > end: return None
        time.sleep(every)

tok = None; ids = []; LID = None
names = {}
def note_names(nodes, where):
    for n in nodes or []:
        if n[1]: names.setdefault(n[1], where)
try:
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise EnvStop(f'TEST_EMAIL REST 토큰 HTTP {st}')
    tok = j['access_token']
    _, inbox = http('GET', '/rest/v1/lists?select=id&is_inbox=eq.true', None, tok)
    st, j = http('POST', '/rest/v1/lists', {'name': f'S4B1A{S}', 'sort_order': 950}, tok, 'return=representation'); LID = j[0]['id']
    T, T2, C, P, I = f'S4B1At{S}', f'S4B1At{S}x', f'S4B1Ac{S}', f'S4B1Ap{S}', f'S4B1Ai{S}'
    def mk(row):
        st, j = http('POST', '/rest/v1/tasks', row, tok, 'return=representation'); ids.append(j[0]['id']); return j[0]
    tI = mk({'title': I, 'list_id': inbox[0]['id'], 'sort_order': -50})
    tT = mk({'title': T, 'list_id': LID, 'content': 'milk', 'sort_order': 1})
    tC = mk({'title': C, 'list_id': LID, 'kind': 'checklist', 'sort_order': 2})
    tP = mk({'title': P, 'list_id': LID, 'sort_order': 3})
    http('POST', '/rest/v1/checklist_items', [{'task_id': tC['id'], 'title': t_, 'sort_order': k + 1, 'is_checked': False} for k, t_ in enumerate(('ia', 'ib', 'ic'))], tok)
    # ── 1·2 설치·데이터 지움 → android-login.sh → 기본함에 서버 할 일 ──
    rc, o, _ = adb('install', '-r', APK, timeout=300)
    if rc != 0 or 'Success' not in o: raise EnvStop('adb install 실패')
    adb('shell', 'pm', 'clear', PKG)
    adb('shell', 'settings', 'put', 'system', 'accelerometer_rotation', '0'); adb('shell', 'settings', 'put', 'system', 'user_rotation', '0')
    adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
    wait_screen(lambda n: has_name(n, '이메일로 로그인'), 90)
    lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
    login_line = (lr.stdout.strip().splitlines() or [''])[-1]
    step(f'android-login.sh {lr.returncode}: {login_line}')
    if lr.returncode != 0: raise EnvStop(f'android-login.sh 종료 {lr.returncode} 「{login_line}」')
    nodes = wait_screen(lambda n: has_name(n, f'{I} 열기'), 60)
    s2 = has_name(nodes, f'{I} 열기')
    res = {'2 설치·로그인·기본함에 서버 할 일': s2}
    # 목록으로
    nodes = dump(); m = find_name(nodes, '메뉴 열기')
    if m: tap(m); nodes = wait_screen(lambda n: has_name(n, f'메뉴 S4B1A{S}'), 20)
    tap(find_name(nodes, f'메뉴 S4B1A{S}'))
    nodes = wait_screen(lambda n: has_name(n, f'{T} 열기'), 30); note_names(nodes, '목록')
    # ── 3 행 → 아래 시트, 상세 제목·본문 노드 ──
    W, H = 1080, 2205
    _, sz, _ = adb('shell', 'wm', 'size'); mm = re.findall(r'(\d+)x(\d+)', sz)
    if mm: W, H = map(int, mm[-1])
    nodes = open_detail_by_row(T)
    time.sleep(1.0); nodes = dump(); note_names(nodes, f'{T} 상세')
    d = find_name(nodes, '할 일 상세')
    sheet_top = d[5][1] if d else None
    s3 = bool(d) and has_name(nodes, '상세 제목') and has_name(nodes, '상세 본문') and sheet_top > H * 0.3 and not has_name(nodes, '상세 닫기')
    screencap('sheet')
    step(f'3 시트 위 y {sheet_top}/{H}, 상세 제목 {has_name(nodes, "상세 제목")}, 상세 본문 {has_name(nodes, "상세 본문")}')
    res['3 아래 시트·상세 제목·본문 노드'] = s3
    # ── 5(먼저) 시트를 위로 끌기 → 전체 화면, 아래로 → 시트, 다시 아래로 → 닫힘 (A9b 안드로이드) ──
    a9b = {}
    if d:
        adb('shell', 'input', 'swipe', str(W // 2), str(sheet_top + 30), str(W // 2), str(int(H * 0.08)), '400'); time.sleep(1.2)
        n2 = dump(); d2 = find_name(n2, '할 일 상세')
        a9b['위로 → 전체 화면'] = bool(d2) and d2[5][1] < H * 0.08 and has_name(n2, '상세 닫기')
        screencap('full')
        if a9b['위로 → 전체 화면']:
            # 전체 화면에서는 끌기 띠(위 24dp)가 상태 표시줄 아래에 놓인다. 띠 자리(+30)에서 끌면 기기의 알림 창이 내려온다(1번째 실행).
            # 상태 표시줄 바로 아래(도구 막대 위쪽)에서 끌어 본다. 알림 창이 내려오면 접는다.
            _, ins, _ = adb('shell', 'dumpsys', 'window', timeout=30)
            sb = int((re.findall(r'type=statusBars frame=\[0,0\]\[\d+,(\d+)\]', ins) or ['132'])[0])
            tries = {}
            for y0 in (d2[5][1] + 30, sb + 12, sb + 60):
                adb('shell', 'input', 'swipe', str(W // 2), str(y0), str(W // 2), str(int(H * 0.6)), '400'); time.sleep(1.2)
                adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(0.6)
                n3 = dump(); d3 = find_name(n3, '할 일 상세')
                ok = bool(d3) and d3[5][1] > H * 0.3 and not has_name(n3, '상세 닫기')
                tries[f'y{y0}'] = ok
                if ok: break
            a9b['아래로 → 시트'] = any(tries.values())
            a9b['아래로 끈 시작 y(상태 표시줄 %d)' % sb] = str(tries)
            screencap('full-after-down')
            adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(0.5)
            if detail_open(dump()) and not a9b['아래로 → 시트']:
                close_detail(); open_detail_by_row(T); time.sleep(1.0)   # 시트로 다시 열어 「시트 → 아래로 → 닫힘」을 따로 본다
            d4 = find_name(dump(), '할 일 상세')
            if d4 and d4[5][1] > H * 0.3:
                adb('shell', 'input', 'swipe', str(W // 2), str(d4[5][1] + 30), str(W // 2), str(H - 20), '400'); time.sleep(1.2)
                a9b['시트 아래로 → 닫힘'] = not detail_open(dump())
    step(f'A9b 안드로이드 {a9b}')
    adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(0.5)
    nodes = dump()
    if detail_open(nodes): close_detail()
    # ── 4 제목 칸 4글자씩 → 뒤로가기(닫을 때 저장) → REST·목록 ──
    t_close = edit_title_via_detail(T, T2)
    srv = until(lambda: (task(tok, tT['id'], 'title') or {}).get('title') == T2, 20)
    nodes = wait_screen(lambda n: has_name(n, f'{T2} 열기'), 15)
    res['4 제목 고침·닫으면 저장(REST)·목록'] = bool(srv) and has_name(nodes, f'{T2} 열기')
    # ── 8 안드로이드 뒤로가기로 닫힘 ──
    open_detail_by_row(T2); time.sleep(0.8)
    adb('shell', 'input', 'keyevent', '4'); time.sleep(1.2)
    n8 = dump()
    if detail_open(n8):   # 자판이 떠 있었다면 한 번 더
        adb('shell', 'input', 'keyevent', '4'); time.sleep(1.2); n8 = dump()
    res['8 뒤로가기로 닫힘·같은 목록'] = not detail_open(n8) and has_name(n8, f'{T2} 열기')
    # ── 6 체크리스트 항목 체크 → 진행률·아래로(REST) ──
    nodes = open_detail_by_row(C); time.sleep(1.0); nodes = dump(); note_names(nodes, f'{C} 상세')
    b = find_name(nodes, 'ib 체크')
    if b: tap(b)
    def r6():
        _, its = http('GET', f'/rest/v1/checklist_items?select=title,is_checked&task_id=eq.{tC["id"]}', None, tok)
        t_ = task(tok, tC['id'], 'progress')
        return any(x['title'] == 'ib' and x['is_checked'] for x in its or []) and t_ and t_['progress'] == 33
    s6 = until(r6, 20)
    time.sleep(1.0); nodes = dump(); note_names(nodes, f'{C} 체크 뒤')
    dd = find_name(nodes, '할 일 상세')
    if dd and dd[5][1] > H * 0.3:   # 항목 추가 줄은 시트 아래에 가려져 있어 전체 화면으로 올려 이름을 본다
        adb('shell', 'input', 'swipe', str(W // 2), str(dd[5][1] + 30), str(W // 2), str(int(H * 0.08)), '400'); time.sleep(1.2)
        # 4B-3 2회차(2026-12-22): 막대가 안전 영역 위로 올라가 셋째 항목이 반쪽 시트에서 스크롤 아래로 가려진다 → 순서는 전체 화면에서 읽는다(기준은 그대로)
        nodes = dump(); note_names(nodes, f'{C} 전체 화면')
    order = [x[1] for x in sorted([n for n in nodes or [] if re.search(r'(^|\n)i[abc] 체크( 해제)?$', n[1] or '')], key=lambda n: n[4])]
    order = [o.split('\n')[-1] for o in order]
    prog = has_name(nodes, '진행률 33%')
    screencap('checklist')
    step(f'6 순서 {order}, 진행률 노드 {prog}')
    res['6 항목 체크 → REST is_checked·progress 33·아래로'] = bool(s6) and order == ['ia 체크', 'ic 체크', 'ib 체크 해제']
    close_detail()
    # ── 7 깃발 → 중간 → REST priority 3·행 체크 상자 색, ⋮ → 상단 고정 → 토스트·REST ──
    nodes = open_detail_by_row(P); time.sleep(1.0); nodes = dump(); note_names(nodes, f'{P} 상세')
    fl = find_name(nodes, '우선순위')
    s7a = False
    if fl:
        tap(fl); nodes = wait_screen(lambda n: has_name(n, '우선순위 중간'), 15); note_names(nodes, '우선순위 팝업')
        screencap('priority')
        mid = find_name(nodes, '우선순위 중간')
        if mid: tap(mid)
        s7a = bool(until(lambda: (task(tok, tP['id'], 'priority') or {}).get('priority') == 3, 15))
    m = find_name(dump(), '상세 더보기')
    toast = None; s7b = False
    if m:
        tap(m); nodes = wait_screen(lambda n: has_name(n, '상단 고정'), 15); note_names(nodes, '⋮')
        screencap('more')
        pin = find_name(nodes, '상단 고정')
        if pin:
            tap(pin); time.sleep(0.4)
            nt = dump(); toast = any('상단 고정됨' in (x[1] or '') or '상단 고정됨' in (x[2] or '') for x in nt or [])
        s7b = bool(until(lambda: (task(tok, tP['id'], 'pinned_at') or {}).get('pinned_at'), 15))
    close_detail()
    nodes = dump(); cb = find_name(nodes, f'{P} 완료')
    color_ok = False
    if cb:
        _, png, _ = adb('exec-out', 'screencap', '-p', binary=True, timeout=30)
        px = png_px(png, cb[3], cb[4], 22)
        color_ok = any(abs(p[0] - 255) < 20 and abs(p[1] - 178) < 25 and p[2] < 50 for p in px)   # priorityColors[3] 0xFFFFB200
        open(os.path.join(ART, 'sprint-4B-1-android-row.png'), 'wb').write(png)
    step(f'7 우선순위 3 {s7a}, 행 체크 상자 노랑 {color_ok}, 고정 REST {s7b}, 토스트 덤프 {toast}')
    res['7 우선순위 중간(REST 3)·행 체크 상자 색·상단 고정(REST)'] = s7a and color_ok and s7b
    # ── 9 설정 → 로그아웃 ──
    nodes = dump(); m = find_name(nodes, '메뉴 열기')
    s9 = False; lo_pop = None
    if m:
        tap(m); nodes = wait_screen(lambda n: has_name(n, '설정'), 20); s_ = find_name(nodes, '설정')
        if s_:
            tap(s_); nodes = wait_screen(lambda n: has_name(n, '로그아웃'), 20); lo = find_name(nodes, '로그아웃')
            if lo:
                tap(lo)
                # 여기까지 친 글은 모두 저장했다 → 확인 창은 뜨면 안 된다. 뜨면 누르지 않고 실패로 둔다.
                nodes = wait_screen(lambda n: has_name(n, '이메일로 로그인') or logout_popup(n), 30)
                lo_pop = logout_popup(nodes); s9 = has_name(nodes, '이메일로 로그인') and lo_pop is None
                step(f'9 로그아웃 확인 창: {lo_pop or "없음"}')
    res['9 설정 → 로그아웃 → 첫 화면' + (f'(뜨면 안 되는 확인 창: {lo_pop})' if lo_pop else '')] = s9
    (PASS if all(res.values()) else FAIL)('A31', f'android-login.sh 「{login_line}」; ' + ', '.join(f'{k} {"OK" if v else "실패"}' for k, v in res.items()) + ' (화면 artifacts/sprint-4B-1-android-*.png)')
    (PASS if a9b and all(v for k, v in a9b.items() if not k.startswith('아래로 끈')) else FAIL)('A9b(안드로이드 adb swipe)', f'{a9b}')
    want = ['할 일 상세', '상세 제목', '상세 본문', '상세 더보기', '태그 입력', '체크리스트로 변환', '텍스트로 변환', '진행률 33%', '항목 추가', '우선순위 높음', '우선순위 중간', '우선순위 낮음', '우선순위 없음', '상단 고정', '노트로 변환', '태그', f'{T} 열기']
    seen = list(names)
    miss = [w for w in want if not any(name_is(s, w) for s in seen)]
    pre = [p for p in ('목록 이동', '우선순위') if not any(name_is(s, p) and s != p for s in seen)]
    multi = {w: sum(1 for s in seen if name_is(s, w)) for w in ('상세 제목', '상세 본문', '태그')}
    json.dump(names, open(os.path.join(ART, 'sprint-4B-1-android-names.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    # 2회차(단계 8 뒤, 확인 (d)): 행의 `{제목} 수정` 단추가 없다 — 덤프에서 이름이 「 수정」으로 끝나는 노드 0, 행마다 `{제목} 열기`·`{제목} 삭제` 는 있다.
    edits = [s_ for s_ in seen if any(p_.endswith(' 수정') for p_ in re.split(r'\n|, ', s_ or ''))]
    rows_open = [s_ for s_ in seen if s_.endswith(' 열기') and s_.startswith('S4B1A')]
    (PASS if not edits and rows_open else FAIL)('A37-D(안드로이드)', f'이름이 「… 수정」인 노드 {len(edits)}개 {edits[:5]}, 「S4B1A… 열기」 행 {len(rows_open)}개')
    (PASS if not miss and not pre else FAIL)('A28(안드로이드)', f'3장 이름 {len(want)}개 content-desc 에 있음(V11 name_is), 없는 것 {miss + pre}, 같은 이름 노드 수 {multi} → artifacts/sprint-4B-1-android-names.json')
except EnvStop as e:
    out(f'INFO ENV 확인 불가: {e}'); failed = None
except Exception as e:
    FAIL('A31', f'진행 실패: {str(e).splitlines()[0] if str(e) else type(e).__name__} → {screencap("fail")}')
finally:
    if tok:
        if ids: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': ids, 'p_skip_trash': True}, tok)
        if LID: http('POST', '/rest/v1/rpc/delete_list', {'p_list_id': LID}, tok)
sys.exit(2 if failed is None else (1 if failed else 0))
PY
