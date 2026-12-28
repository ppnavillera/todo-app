#!/usr/bin/env bash
# 스프린트 4B-2 안드로이드 스모크 — 평가자 작성(검수 2회차). 계약 harness/contracts/sprint-4B-2.md 7장 1~9, A34·A35, A32(안드로이드 덤프),
# 1회차 필수 수정 6(보내기 알약 bounds)·7(부모 연결 안내 content-desc 「상세 안내」).
# - 에뮬레이터가 필요하므로 SPRINT4B2_ANDROID=1 일 때만 돈다(그 밖에는 SKIP 한 줄 + exit 0 — 통과 근거 아님).
# - 로그인은 사람 파일 android-login.sh 로만. 계정 값을 치지 않는다. REST 는 anon 키 + TEST_EMAIL 사용자 토큰(service role 없음).
# - 미리 할 일: (app/) flutter build apk --debug --dart-define-from-file=.env.test.
# - 노드는 sprint-4B-1-android-lib.sh 의 name_is(값 앞부분을 뗀 뒤 정확히 같음). 입력은 4글자씩 + 값 확인.
# - A35: 시작 = 조작 명령을 보내기 직전 기기 시각, 끝 = 곧바로 시작한 로컬 DB 복사(run-as tar)가 기대 상태를 처음 본 복사의 끝(기기 시계).
#   구간 안에 덤프·sleep 을 넣지 않는다(계약 V6·A35).
# - 만든 행·목록·태그는 끝에 지운다. 원본 앱은 열지 않는다.
# 출력: `PASS|FAIL|INFO <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1, 환경 탓(확인 불가)은 2.
set -uo pipefail
if [ "${SPRINT4B2_ANDROID:-0}" != 1 ]; then
  echo "SKIP A34 안드로이드 스모크 — SPRINT4B2_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
APK="$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk"
[ -f "$APK" ] || { echo "FAIL A34 디버그 apk 가 없음 (확인 불가)"; exit 2; }
SPRINT4A1_ANDROID=1 bash "$HERE/sprint-4A-1-android-prep.sh" a34-4b2 || true

SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" \
SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
python3 -I - "$ROOT" "$ART" "$APK" "${ANDROID_SERIAL:-emulator-5554}" <<'PY'
import html, io, json, os, re, sqlite3, subprocess, sys, tarfile, tempfile, time, urllib.request, urllib.error
ROOT, ART, APK, SERIAL = sys.argv[1:5]
PKG = 'io.github.ppnavillera.halilapp'
A = ['adb', '-s', SERIAL]
URL, ANON = os.environ['SUPA_URL'].rstrip('/'), os.environ['SUPA_ANON']
EMAIL, PASSWORD = os.environ['U_EMAIL'], os.environ['U_PASSWORD']
for k in ('SUPA_URL', 'SUPA_ANON', 'U_EMAIL', 'U_PASSWORD'):
    os.environ.pop(k, None)
S = str(int(time.time()))[-5:]
PFX = os.environ.get('SPRINT4B2_ANDROID_PFX', 'sprint-4B-2-android')
STEPS = open(os.path.join(ART, f'{PFX}-steps.log'), 'w', encoding='utf-8')
TMP = tempfile.mkdtemp(prefix='s4b2-android-')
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
def dump(limit_s=30):
    t0 = time.time()
    while True:
        rc, o, _ = adb('shell', 'uiautomator', 'dump', '/sdcard/s4b2-ui.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            _, xml, _ = adb('exec-out', 'cat', '/sdcard/s4b2-ui.xml', timeout=30)
            nodes = []
            for m in NODE_RE.finditer(xml):
                n = m.group(0)
                g = lambda k: html.unescape((re.search(' ' + k + r'="([^"]*)"', n) or [None, ''])[1])
                b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', g('bounds'))
                if not b: continue
                x1, y1, x2, y2 = map(int, b.groups())
                nodes.append((g('class').split('.')[-1], g('content-desc'), g('text'), (x1 + x2) // 2, (y1 + y2) // 2, (x1, y1, x2, y2), g('focused') == 'true', g('enabled') == 'true'))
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
        open(os.path.join(ART, f'{PFX}-{name}.png'), 'wb').write(png)
        return f'harness/checks/artifacts/{PFX}-{name}.png'
    except Exception:
        return '(화면 없음)'
exec(subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/sprint-4B-1-android-lib.sh'), '--py'], capture_output=True, text=True).stdout, globals())
def until(fn, limit=20, every=0.5):
    end = time.time() + limit
    while True:
        v = fn()
        if v: return v
        if time.time() > end: return None
        time.sleep(every)
def task(tok, tid, sel='*'):
    _, r = http('GET', f'/rest/v1/tasks?select={sel}&id=eq.{tid}', None, tok); return (r or [None])[0]
def tomb(tok, tid):
    _, r = http('GET', f'/rest/v1/deletions?select=row_id&table_name=eq.tasks&row_id=eq.{tid}', None, tok); return bool(r)
def ime_shown():
    _, o, _ = adb('shell', 'dumpsys', 'input_method', timeout=30)
    return 'mInputShown=true' in o
DBNAME = None
def db_copy():
    a = dev_ms()
    _, data, _ = adb('exec-out', 'run-as', PKG, 'sh', '-c', f'cd app_flutter && tar cf - {DBNAME}*', binary=True, timeout=60)
    d = tempfile.mkdtemp(dir=TMP)
    with tarfile.open(fileobj=io.BytesIO(data)) as tf:
        tf.extractall(d, filter='data')
    con = sqlite3.connect(os.path.join(d, DBNAME))
    return a, dev_ms(), con
def local_ids(con, lid):
    return {r[0] for r in con.execute('SELECT id FROM tasks WHERE list_id = ?', (lid,)).fetchall()}
def poll(cond, base, cap=20000):
    """cond(con) 가 참인 첫 복사의 (시작, 끝) — base 기준 ms."""
    copies = []
    while dev_ms() - base < cap:
        a, b, con = db_copy(); ok = cond(con)
        copies.append((a - base, b - base, bool(ok)))
        if ok: return a - base, b - base, copies, ok
    return None, None, copies, None
def edit_text(node_pred, text, limit=8):
    """EditText 를 눌러 끝으로 옮기고 지운 뒤 4글자씩 치고 값 확인(최대 3번)."""
    for t_ in range(3):
        nodes = dump(); e = next((x for x in nodes or [] if x[0] == 'EditText' and node_pred(x)), None)
        if not e: raise AssertionError('입력 칸(EditText)이 덤프에 없음')
        tap(e); time.sleep(0.5)
        adb('shell', 'input', 'keyevent', '123', *(['67'] * (len(e[2] or '') + len(text) + 12))); time.sleep(0.3)
        for i in range(0, len(text), 4):
            adb('shell', 'input', 'text', text[i:i + 4]); time.sleep(0.2)
        nodes = wait_screen(lambda n: any(x[0] == 'EditText' and x[2] == text for x in n), limit)
        if any(x[0] == 'EditText' and x[2] == text for x in nodes or []): return nodes
        step(f'입력 {t_ + 1}/3 값 다름 — 다시')
    out('INFO INPUT 입력이 3번 모두 친 글과 다름 (기기 입력 누락, 확인 불가로 볼 수 있음)')
    raise EnvStop('기기 입력 누락')
def clear_text(value):
    nodes = dump(); e = next((x for x in nodes or [] if x[0] == 'EditText' and x[2] == value), None)
    if not e: raise AssertionError(f'값 「{value}」 인 EditText 없음')
    tap(e); time.sleep(0.5)
    adb('shell', 'input', 'keyevent', '123', *(['67'] * (len(value) + 8))); time.sleep(0.6)
names = {}
def note(nodes, where):
    for n in nodes or []:
        if n[1]: names.setdefault(n[1], where)
def hide_ime_keep_detail():
    if ime_shown():
        adb('shell', 'input', 'keyevent', '4'); time.sleep(1.0)
    return detail_open(dump())
def open_inner_and_tap_save_and_new(lid):
    """⋮ → 더 보기 → 「저장 후 추가」. 탭 직전 시각부터 로컬 DB 에 새 행이 생기기까지(A35 (b)). 새 행 id 를 돌려준다."""
    nodes = dump(); note(nodes, '상세')
    m = find_name(nodes, '상세 더보기'); tap(m)
    nodes = wait_screen(lambda n: has_name(n, '더 보기'), 15); note(nodes, '⋮ 시트')
    tap(find_name(nodes, '더 보기'))
    nodes = wait_screen(lambda n: has_name(n, '저장 후 추가'), 15); note(nodes, '더 보기 안쪽')
    screencap('inner')
    row = find_name(nodes, '저장 후 추가')
    _, _, con0 = db_copy(); before = local_ids(con0, lid)
    t0 = dev_ms()
    tap(row)
    a, b, copies, new = poll(lambda con: (local_ids(con, lid) - before) or None, t0)
    step(f'A35(b) 저장 후 추가 → 로컬 새 행: 복사 {copies}')
    return (list(new)[0] if new else None), b, copies

tok = None; ids = []; LID = None; TAGID = None
res = {}; times = {}
try:
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise EnvStop(f'TEST_EMAIL REST 토큰 HTTP {st}')
    tok, uid = j['access_token'], j['user']['id']
    DBNAME = f'todo_{uid}.sqlite'
    st, j = http('POST', '/rest/v1/lists', {'name': f'S4B2A{S}', 'sort_order': 951}, tok, 'return=representation'); LID = j[0]['id']
    TAG = f'tg{S}'
    st, j = http('POST', '/rest/v1/tags', {'name': TAG, 'sort_order': 990}, tok, 'return=representation'); TAGID = (j or [{}])[0].get('id')
    def mk(row):
        row = {'list_id': LID, **row}
        st, j = http('POST', '/rest/v1/tasks', row, tok, 'return=representation')
        if st not in (200, 201): raise EnvStop(f'준비 행 HTTP {st}')
        ids.append(j[0]['id']); return j[0]
    tSrc = mk({'title': f'Src{S}', 'sort_order': 1})
    tClr = mk({'title': '지울 글', 'content': '본문 있음', 'sort_order': 2})
    tP = mk({'title': f'Par{S}', 'sort_order': 3})
    tSelf = mk({'title': f'Self{S}', 'sort_order': 4})
    tSelfC = mk({'title': f'SelfC{S}', 'parent_id': tSelf['id'], 'sort_order': 1})
    tPc = mk({'title': f'Pc{S}', 'sort_order': 5})
    d_prev = None; Ds = []
    for k in range(1, 5):
        d_ = mk({'title': f'Dz{k}{S}', 'sort_order': 5 + k, **({'parent_id': d_prev} if d_prev else {})}); Ds.append(d_); d_prev = d_['id']
    # ── 1·2 설치·데이터 지움 → android-login.sh → 목록 ──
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
    nodes = wait_screen(lambda n: has_name(n, '메뉴 열기') or has_name(n, f'메뉴 S4B2A{S}'), 60)
    m = find_name(nodes, '메뉴 열기')
    if m: tap(m); nodes = wait_screen(lambda n: has_name(n, f'메뉴 S4B2A{S}'), 30)
    if not has_name(nodes, f'메뉴 S4B2A{S}'): raise AssertionError('메뉴에 시험 목록이 안 보임')
    tap(find_name(nodes, f'메뉴 S4B2A{S}'))
    nodes = wait_screen(lambda n: has_name(n, f'Src{S} 열기'), 40); note(nodes, '목록')
    res['2 설치·로그인·목록에 서버 할 일'] = has_name(nodes, f'Src{S} 열기')
    # ── 3 상세 → ⋮ → 더 보기 → 저장 후 추가 → 새 상세·제목 포커스 → 뒤로가기 → 정리 (A11·A34·A35) ──
    open_detail_by_row(f'Src{S}'); time.sleep(1.0)
    new1, b1, _ = open_inner_and_tap_save_and_new(LID)
    times['b1'] = b1
    nodes = wait_screen(lambda n: any(x[0] == 'EditText' and x[6] for x in n) and detail_open(n), 10); note(nodes, '새 상세')
    focus_title = any(x[0] == 'EditText' and x[6] and name_is(x[1], '상세 제목') for x in nodes or []) or any(x[0] == 'EditText' and x[6] for x in nodes or [])
    screencap('new-detail')
    title_node = find_name(nodes, '상세 제목')
    step(f'3 새 상세: 새 행 {new1}, 제목 노드 {title_node}, 포커스 EditText {[x[1:3] for x in nodes or [] if x[0] == "EditText" and x[6]]}')
    still = hide_ime_keep_detail()
    t0 = dev_ms()
    adb('shell', 'input', 'keyevent', '4')
    a_, b_, copies, _ = poll(lambda con: new1 not in local_ids(con, LID), t0)
    times['a1'] = b_
    step(f'A35(a) 뒤로가기 → 로컬에서 사라짐: 복사 {copies}')
    n3 = wait_screen(lambda n: not detail_open(n), 8)
    srv_gone = until(lambda: task(tok, new1, 'id') is None and tomb(tok, new1), 25)
    empty_rows = [x for x in n3 or [] if name_is(x[1], '제목 없음 열기')]
    res['3 저장 후 추가 → 새 상세(제목 포커스) → 뒤로가기 → 목록·REST 에 없음·묘비'] = bool(new1) and focus_title and still and not detail_open(n3) and bool(srv_gone) and not empty_rows
    step(f'3 결과: 새 행 {new1}, 제목 포커스 {focus_title}, IME 닫은 뒤 상세 남음 {still}, 목록 빈 행 {len(empty_rows)}, 서버 없음+묘비 {bool(srv_gone)}')
    # ── 4 같은 길로 본문만(4글자씩) → 뒤로가기 → 남음 (A14) ──
    open_detail_by_row(f'Src{S}'); time.sleep(1.0)
    new2, b2, _ = open_inner_and_tap_save_and_new(LID)
    times['b2'] = b2
    wait_screen(lambda n: detail_open(n), 10)
    nodes = dump(); body = find_name(nodes, '상세 본문')
    if body: tap(body); time.sleep(0.6)
    nodes = edit_text(lambda x: name_is(x[1], '상세 본문') or (x[6] and x[2] in ('', '설명')), 'memo')
    close_detail()
    kept = until(lambda: (lambda r: r and r.get('content') == 'memo' and r.get('title') == '')(task(tok, new2, 'title,content')), 25)
    if new2: ids.append(new2)
    n4 = wait_screen(lambda n: has_name(n, '제목 없음 열기'), 10)
    res['4 본문만 → 뒤로가기 → 남음(REST title=\'\' content=memo, 「제목 없음 열기」)'] = bool(kept) and has_name(n4, '제목 없음 열기')
    # ── 5 ClearAll(기존 할 일) 제목·본문 모두 지움 → 뒤로가기 → 남음 (A12 ①) ──
    open_detail_by_row('지울 글'); time.sleep(1.0)
    clear_text('지울 글'); clear_text('본문 있음')
    nodes = dump(); screencap('clearall-empty')
    cleared = not any(x[0] == 'EditText' and x[2] in ('지울 글', '본문 있음') for x in nodes or [])
    close_detail()
    time.sleep(4.0)
    r5 = until(lambda: (lambda r: r and r.get('title') == '' and r.get('content') == '' and r.get('deleted_at') is None)(task(tok, tClr['id'], 'title,content,deleted_at')), 25)
    res['5 기존 ClearAll 비우고 뒤로가기 → 서버에 남음(title·content 빈 값, 삭제 아님, 묘비 없음)'] = cleared and bool(r5) and not tomb(tok, tClr['id'])
    # ── 6 빠른 추가 → 「#」 → 후보 → 저장 → REST tags (A18), 보내기 알약 bounds (필수 수정 6) ──
    nodes = dump(); qa = find_name(nodes, '빠른 추가 열기'); tap(qa)
    nodes = wait_screen(lambda n: has_name(n, '빠른 추가 태그'), 15); note(nodes, '빠른 추가')
    QT = f'Q{S}'
    nodes = edit_text(lambda x: x[6] or name_is(x[1], '새 할 일 제목'), QT)
    tap(find_name(nodes, '빠른 추가 태그')); time.sleep(0.8)
    nodes = wait_screen(lambda n: any(x[0] == 'EditText' and x[2] == f'{QT} #' for x in n), 8)
    v_hash = next((x[2] for x in nodes or [] if x[0] == 'EditText'), None)
    adb('shell', 'input', 'text', TAG[:4])
    nodes = wait_screen(lambda n: has_name(n, f'빠른 추가 태그 후보 {TAG}'), 10); note(nodes, '「#」 후보')
    v_typed = next((x[2] for x in nodes or [] if x[0] == 'EditText'), None)
    cands = [x[1] for x in nodes or [] if x[1].startswith('빠른 추가 태그 후보 ') or '\n빠른 추가 태그 후보 ' in x[1]]
    screencap('quickadd-hash')
    send = find_name(nodes, '할 일 추가')
    send_b = send[5] if send else None
    _, png, _ = adb('exec-out', 'screencap', '-p', binary=True, timeout=30)
    open(os.path.join(ART, f'{PFX}-quickadd-send.png'), 'wb').write(png)
    c = find_name(nodes, f'빠른 추가 태그 후보 {TAG}')
    if c: tap(c); time.sleep(0.8)
    nodes = dump(); v_pick = next((x[2] for x in nodes or [] if x[0] == 'EditText'), None)
    send = find_name(nodes, '할 일 추가')
    if send: tap(send)
    def q_row():
        _, r = http('GET', f'/rest/v1/tasks?select=id,title,tags,list_id&title=eq.{QT}', None, tok); return (r or [None])[0]
    r6 = until(q_row, 25)
    if r6: ids.append(r6['id'])
    for _ in range(3):
        if has_name(dump(), '빠른 추가 태그'): adb('shell', 'input', 'keyevent', '4'); time.sleep(0.8)
    res['6 빠른 추가 「#」 → 후보 → 저장 → REST tags'] = v_hash == f'{QT} #' and v_pick == f'{QT} #{TAG} ' and bool(r6) and r6['tags'] == [TAG] and r6['list_id'] == LID
    step(f'6 「#」 뒤 「{v_hash}」, tg.. 친 뒤 「{v_typed}」, 후보 {cands}, 고른 뒤 「{v_pick}」, REST {r6}, 보내기 bounds {send_b}')
    times['send_bounds'] = send_b
    # 보내기 단추 파랑 영역(화면 픽셀): 노드 가운데를 지나는 가로·세로 줄
    blue = None
    if send_b:
        import zlib, struct
        pos, w, h, idat, ct = 8, 0, 0, b'', 0
        while pos < len(png):
            ln = struct.unpack('>I', png[pos:pos+4])[0]; typ = png[pos+4:pos+8]; body_ = png[pos+8:pos+8+ln]; pos += 12 + ln
            if typ == b'IHDR': w, h, bd, ct = struct.unpack('>IIBB', body_[:10])
            elif typ == b'IDAT': idat += body_
        raw = zlib.decompress(idat); bpp = {2: 3, 6: 4}[ct]; stride = w * bpp; rows = []; prev = bytearray(stride); i_ = 0
        for yy in range(h):
            f_ = raw[i_]; i_ += 1; line = bytearray(raw[i_:i_+stride]); i_ += stride
            for xx in range(stride):
                a2 = line[xx-bpp] if xx >= bpp else 0; b2_ = prev[xx]; c2 = prev[xx-bpp] if xx >= bpp else 0
                if f_ == 1: line[xx] = (line[xx] + a2) & 255
                elif f_ == 2: line[xx] = (line[xx] + b2_) & 255
                elif f_ == 3: line[xx] = (line[xx] + ((a2 + b2_) >> 1)) & 255
                elif f_ == 4:
                    p_ = a2 + b2_ - c2; pa, pb, pc = abs(p_ - a2), abs(p_ - b2_), abs(p_ - c2)
                    line[xx] = (line[xx] + (a2 if pa <= pb and pa <= pc else (b2_ if pb <= pc else c2))) & 255
            rows.append(line); prev = line
        isb = lambda x, y: (lambda p: p[2] > 200 and p[0] < 120)(tuple(rows[y][x*bpp:x*bpp+3]))
        cx, cy = (send_b[0] + send_b[2]) // 2, (send_b[1] + send_b[3]) // 2
        xs = [x for x in range(max(0, cx - 120), min(w, cx + 120)) if isb(x, cy)]
        ys = [y for y in range(max(0, cy - 120), min(h, cy + 120)) if isb(cx, y)]
        if xs and ys: blue = (min(xs), max(xs), min(ys), max(ys), max(xs) - min(xs) + 1, max(ys) - min(ys) + 1)
    times['send_blue'] = blue
    # ── 7 부모 P 의 「하위 할일 추가」 → 팝업 → 보내기 단추 → 창 닫힘·부모 상세에 남음 (spec §5.5, Q248) → 하위 줄로 들어감 → 뒤로 → 부모 (A27) ──
    open_detail_by_row(f'Par{S}'); time.sleep(1.0)
    nodes = dump(); note(nodes, '부모 상세')
    add = find_name(nodes, '하위 할일 추가')
    if not add: raise AssertionError('부모 상세에 「하위 할일 추가」 줄이 없음')
    tap(add)
    nodes = wait_screen(lambda n: has_name(n, '빠른 추가 태그') or has_name(n, '새 할 일 제목'), 15)
    CT = f'C{S}'
    nodes = edit_text(lambda x: x[6] or name_is(x[1], '새 할 일 제목'), CT)
    tap(find_name(nodes, '할 일 추가'))
    qa_open = lambda n: has_name(n, '빠른 추가 태그') or has_name(n, '할 일 추가')
    at_parent = lambda n: any(x[0] == 'EditText' and x[2] == f'Par{S}' for x in n) and has_name(n, f'하위 {CT} 열기') and not qa_open(n)
    nodes = wait_screen(at_parent, 20); time.sleep(1.5); ime7 = ime_shown(); nodes = dump(); note(nodes, '단추 뒤 부모 상세')
    focus7 = [x[2] for x in nodes or [] if x[0] == 'EditText' and x[6]]
    screencap('after-send')
    sent_ok = bool(nodes) and at_parent(nodes) and not has_name(nodes, '상세 뒤로') and not focus7 and not ime7
    step(f'7 단추 뒤: 부모 상세·하위 줄 {bool(nodes) and at_parent(nodes)}, 상세 뒤로 {has_name(nodes, "상세 뒤로")}, 커서 있는 칸 {focus7}, 자판 {ime7}')
    tap(find_name(nodes, f'하위 {CT} 열기'))
    nodes = wait_screen(lambda n: has_name(n, '상세 뒤로') and any(x[0] == 'EditText' and x[2] == CT for x in n), 20); note(nodes, '하위 상세')
    in_child = has_name(nodes, '상세 뒤로') and any(x[0] == 'EditText' and x[2] == CT for x in nodes or [])
    screencap('child-detail')
    if ime_shown(): adb('shell', 'input', 'keyevent', '4'); time.sleep(1.0)
    adb('shell', 'input', 'keyevent', '4'); time.sleep(1.2)
    nodes = wait_screen(lambda n: any(x[0] == 'EditText' and x[2] == f'Par{S}' for x in n), 10); note(nodes, '부모로 돌아옴')
    back_parent = any(x[0] == 'EditText' and x[2] == f'Par{S}' for x in nodes or []) and has_name(nodes, f'하위 {CT} 열기')
    def c_row():
        _, r = http('GET', f'/rest/v1/tasks?select=id,parent_id,list_id&title=eq.{CT}', None, tok); return (r or [None])[0]
    r7 = until(c_row, 25)
    if r7: ids.append(r7['id'])
    close_detail()
    res['7 하위 할일 추가 → 팝업 → 보내기 단추 → 창 닫힘·부모 상세에 남음·커서 없음·자판 내려감 → 하위 줄로 하위 상세(뒤로 이름) → 뒤로 → 부모(하위 줄) · REST parent_id'] = sent_ok and in_child and back_parent and bool(r7) and r7['parent_id'] == tP['id'] and r7['list_id'] == LID
    step(f'7 단추 뒤 부모에 남음 {sent_ok}, 하위 상세 {in_child}, 부모로 {back_parent}, REST {r7}')
    # ── 8 부모 작업 연결: 깊이 막힘 안내(상세 안내 이름, 필수 수정 7) → 다른 후보 ✓ → REST parent_id (A30·A31·A32) ──
    open_detail_by_row(f'Self{S}'); time.sleep(1.0)
    tap(find_name(dump(), '상세 더보기'))
    nodes = wait_screen(lambda n: has_name(n, '부모 작업 연결'), 15); note(nodes, '⋮ 시트(Self)')
    tap(find_name(nodes, '부모 작업 연결'))
    nodes = wait_screen(lambda n: has_name(n, '부모 연결 화면') or has_name(n, '부모 검색'), 15); note(nodes, '부모 연결 화면')
    _, ins, _ = adb('shell', 'dumpsys', 'window', timeout=30)
    sbh = int((re.findall(r'type=statusBars frame=\[0,0\]\[\d+,(\d+)\]', ins) or ['0'])[0])
    hdr = {k: (find_name(nodes, k) or [None] * 6)[5] for k in ('부모 연결 닫기', '부모 연결 확인', '부모 검색')}
    times['parent_header'] = (sbh, hdr)
    step(f'8 부모 연결 화면: 상태 표시줄 높이 {sbh}, 머리 bounds {hdr}, EditText {[(x[1], x[2], x[5]) for x in nodes or [] if x[0] == "EditText"]}')
    screencap('parent-screen')
    confirm0 = find_name(nodes, '부모 연결 확인')
    off0 = bool(confirm0) and not confirm0[7]
    nodes = edit_text(lambda x: name_is(x[1], '부모 검색') or x[6] or x[4] < 500, f'Dz4{S}'[:4])   # 검색 칸은 화면 맨 위(덤프의 EditText 에 이름이 없을 수 있다)
    nodes = wait_screen(lambda n: has_name(n, f'부모 후보 Dz4{S}'), 10); note(nodes, '부모 검색 Dz4')
    self_listed = has_name(nodes, f'부모 후보 SelfC{S}')
    tap(find_name(nodes, f'부모 후보 Dz4{S}')); time.sleep(0.6)
    nodes = dump(); note(nodes, '후보 고름'); conf = find_name(nodes, '부모 연결 확인')
    on1 = bool(conf) and conf[7]
    screencap('parent-picked')
    # 2회차 발견: 이 화면의 머리(✕·✓)가 상태 표시줄 아래로 들어가(SafeArea 없음) 가운데를 누르면 상태 표시줄이 받는다.
    # 가운데 탭이 듣는지 먼저 기록하고(MF-SB), 나머지 동작은 상태 표시줄 바로 아래(노드 아래 끝)를 눌러 본다.
    def tap_below_sb(node):
        y = node[4] if node[5][1] >= sbh else min(node[5][3] - 4, sbh + 6)
        adb('shell', 'input', 'tap', str(node[3]), str(y))
    # 3회차: 가운데 탭 뒤 곧바로(sleep 없이) 덤프를 되풀이해 안내를 찾는다(안내는 잠깐 떠 있다 — 2회차 판독은 1.5초 쉬어 놓칠 수 있었다).
    tap(conf)
    center_ok = False; t_c = time.time() + 6
    while time.time() < t_c and not center_ok:
        nt = dump() or []
        center_ok = any('하위 할일은 더 이상' in (x[1] or '') + (x[2] or '') for x in nt)
    if center_ok: toast_center = nt; note(nt, '부모 연결 막힘 안내(가운데 탭)'); screencap('parent-depth-toast-center')
    times['center_tap'] = (conf[5], center_ok)
    step(f'8 ✓ 가운데({conf[3]},{conf[4]}) 탭 → 깊이 막힘 안내 보임 {center_ok}')
    time.sleep(3.5)   # 안내가 사라진 뒤 아래 판정용으로 한 번 더 누른다
    tap_below_sb(find_name(dump(), '부모 연결 확인') or conf)
    toast = None; toast_raw = []
    t_end = time.time() + 6
    while time.time() < t_end and toast is None:
        nt = dump() or []
        toast_raw = [(x[0], x[1], x[2]) for x in nt if '하위 할일은 더 이상' in (x[1] or '') or '하위 할일은 더 이상' in (x[2] or '') or name_is(x[1], '상세 안내')]
        if toast_raw: toast = nt; note(nt, '부모 연결 막힘 안내'); screencap('parent-depth-toast')
    labeled = [x for x in toast or [] if name_is(x[1], '상세 안내') or (x[1] or '').startswith('상세 안내')]
    still_open = has_name(dump(), '부모 연결 화면') or has_name(dump(), '부모 검색')
    srv_d = (task(tok, tSelf['id'], 'parent_id') or {}).get('parent_id')
    res['8a 깊이 넘는 후보 ✓ → 안내 노드 content-desc 「상세 안내」·화면 열린 채·서버 parent 그대로'] = bool(labeled) and still_open and srv_d is None
    step(f'8a ✓ 처음 꺼짐 {off0}, 고른 뒤 켜짐 {on1}, 자손 후보 {self_listed}, 안내 노드 {toast_raw}, 화면 열린 채 {still_open}, 서버 parent {srv_d}')
    times['toast_nodes'] = toast_raw
    nodes = edit_text(lambda x: name_is(x[1], '부모 검색') or (x[2] or '').startswith('Dz4') or x[4] < 500, f'Pc{S}'[:4])
    nodes = wait_screen(lambda n: has_name(n, f'부모 후보 Pc{S}'), 10)
    tap(find_name(nodes, f'부모 후보 Pc{S}')); time.sleep(0.6)
    tap_below_sb(find_name(dump(), '부모 연결 확인'))
    closed = wait_screen(lambda n: not (has_name(n, '부모 연결 화면') or has_name(n, '부모 검색')), 10)
    r8 = until(lambda: (task(tok, tSelf['id'], 'parent_id') or {}).get('parent_id') == tPc['id'], 25)
    res['8b 후보 고르면 ✓ 켜짐 → ✓ → 화면 닫힘 → REST parent_id'] = off0 and on1 and not self_listed and bool(r8) and not (has_name(closed, '부모 연결 화면'))
    # 3회차: ✕ 가운데 탭으로 닫히는가(필수 수정 8)
    x_ok = None
    nodes = dump()
    if detail_open(nodes):
        tap(find_name(nodes, '상세 더보기'))
        nodes = wait_screen(lambda n: has_name(n, '부모 작업 연결'), 15); tap(find_name(nodes, '부모 작업 연결'))
        nodes = wait_screen(lambda n: has_name(n, '부모 연결 닫기'), 15); xc = find_name(nodes, '부모 연결 닫기')
        tap(xc)
        nn = wait_screen(lambda n: not has_name(n, '부모 연결 닫기'), 6)
        x_ok = not has_name(nn, '부모 연결 닫기') and detail_open(nn)
        times['x_center'] = (xc[5], x_ok)
        step(f'8 ✕ 가운데({xc[3]},{xc[4]}) 탭 → 닫힘·상세 남음 {x_ok}')
    nodes = dump()
    if detail_open(nodes): close_detail()
    # ── 9 설정 → 로그아웃 ──
    nodes = dump(); m = find_name(nodes, '메뉴 열기'); s9 = False; lo_pop = None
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
    (PASS if all(res.values()) else FAIL)('A34', f'android-login.sh 「{login_line}」; ' + ', '.join(f'{k} {"OK" if v else "실패"}' for k, v in res.items()) + f' (화면 artifacts/{PFX}-*.png, 단계 {PFX}-steps.log)')
    ok35 = all(times.get(k) is not None and times[k] <= 3000 for k in ('a1', 'b1', 'b2'))
    (PASS if ok35 else FAIL)('A35', f'(a) 뒤로가기 → 로컬에서 새 빈 행 사라짐 {times.get("a1")}ms, (b) 「저장 후 추가」 탭 → 로컬 새 행 {times.get("b1")}ms·{times.get("b2")}ms (≤ 3000, 시작 = 명령 직전 기기 시각, 끝 = 기대를 본 복사의 끝)')
    sb, bl = times.get('send_bounds'), times.get('send_blue')
    out(f'INFO MF6 보내기 「할 일 추가」 노드 bounds {sb}' + (f' ({sb[2]-sb[0]}×{sb[3]-sb[1]}px)' if sb else '') + f', 화면 파랑 영역 x{bl[0]}~{bl[1]}·y{bl[2]}~{bl[3]} = {bl[4]}×{bl[5]}px' if bl else f'INFO MF6 보내기 노드 bounds {sb}, 파랑 영역 못 잼')
    (PASS if bl and 95 <= bl[4] <= 115 and 70 <= bl[5] <= 86 else FAIL)('MF6(안드로이드)', f'보내기 알약 파랑 {bl and f"{bl[4]}×{bl[5]}px"}(원본 약 104×78px = 40×30dp ×2.625) → artifacts/{PFX}-quickadd-send.png')
    ct = times.get('center_tap'); xc_ = times.get('x_center'); ph = times.get('parent_header') or (0, {})
    tops_ok = all(v and v[1] >= ph[0] for k, v in ph[1].items() if k in ('부모 연결 닫기', '부모 연결 확인'))
    (PASS if ct and ct[1] and xc_ and xc_[1] and tops_ok else FAIL)('MF-SB(안드로이드)', f'상태 표시줄 {ph[0]}px, 머리 bounds {ph[1]} → 위 끝 ≥ 상태 표시줄 {tops_ok}; ✓ 가운데 탭 → 깊이 막힘 안내 {ct and ct[1]}, ✕ 가운데 탭 → 닫힘 {xc_ and xc_[1]} (확정은 8b, 화면 {PFX}-parent-screen.png)')
    out(f'INFO PARENT-HEADER 상태 표시줄 높이·부모 연결 화면 머리 bounds {times.get("parent_header")}')
    (PASS if res.get('8a 깊이 넘는 후보 ✓ → 안내 노드 content-desc 「상세 안내」·화면 열린 채·서버 parent 그대로') else FAIL)('MF7(안드로이드)', f'부모 연결 깊이 막힘 안내 노드 {times.get("toast_nodes")}')
    want = ['더 보기', '더 보기 메뉴', '더 보기 닫기', '저장 후 추가', '하위 할일 추가', '부모 작업 연결', f'하위 {CT} 열기', '상세 뒤로', '부모 연결 화면', '부모 연결 닫기', '부모 연결 확인', '부모 검색', f'부모 후보 Dz4{S}', '빠른 추가 태그', f'빠른 추가 태그 후보 {TAG}', '상세 안내', '빠른 추가', '할 일 추가', '상세 제목', '상세 본문']   # 4A-1 의 `새 할 일 제목` 은 안드로이드 덤프의 EditText 에 이름이 없다(INFO 로만)
    seen = list(names)
    miss = [w for w in want if not any(name_is(s, w) for s in seen)]
    out(f'INFO NAME 「새 할 일 제목」 content-desc 노드 {sum(1 for s_ in seen if name_is(s_, "새 할 일 제목"))}개(4A-1 이름, 이번 3장 새 이름 아님)')
    json.dump(names, open(os.path.join(ART, f'{PFX}-names.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    (PASS if not miss else FAIL)('A32(안드로이드)', f'3장 이름 {len(want)}개 중 덤프 content-desc 에 없는 것 {miss} → artifacts/{PFX}-names.json')
except EnvStop as e:
    out(f'INFO ENV 확인 불가: {e} → {screencap("env")}'); failed = None
except Exception as e:
    FAIL('A34', f'진행 실패: {str(e).splitlines()[0] if str(e) else type(e).__name__} → {screencap("fail")}; 지금까지 {res}')
finally:
    if tok:
        if ids: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': list(dict.fromkeys(ids)), 'p_skip_trash': True}, tok)
        if LID: http('POST', '/rest/v1/rpc/delete_list', {'p_list_id': LID}, tok)
        if TAGID: http('DELETE', f'/rest/v1/tags?id=eq.{TAGID}', None, tok)
sys.exit(2 if failed is None else (1 if failed else 0))
PY
