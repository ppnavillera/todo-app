#!/usr/bin/env bash
# 스프린트 4B-3 안드로이드 검사 — 평가자 작성(검수 1회차, 2회차에 ⋮ 대화상자·막대 자판·카드 자리를 더함). 계약 harness/contracts/sprint-4B-3.md 7장, A16·A17 (3)·A35~A39.
# - SPRINT4B3_ANDROID=1 일 때만 돈다(그 밖에는 SKIP + exit 0, 통과 근거 아님).
# - SPRINT4B3_ANDROID_PICK=auto(기본) | prepare | resume. 종료 코드 42(사람 필요)는 prepare 에서만(auto 가 두 번 막히면 이어서 prepare).
# - 로그인은 android-login.sh 로만. REST·저장소는 anon 키 + TEST_EMAIL 사용자 토큰(service role 없음). 서명 토큰은 적지 않는다.
# - 미리 할 일: (app/) flutter build apk --debug --dart-define-from-file=.env.test. 원본 앱은 열지 않는다.
# 출력: `PASS|FAIL|INFO <기준#> <사유>`. FAIL 이 있으면 1, 환경(확인 불가)은 2, 사람 필요는 42.
set -uo pipefail
if [ "${SPRINT4B3_ANDROID:-0}" != 1 ]; then
  echo "SKIP A35 안드로이드 첨부 — SPRINT4B3_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
APK="$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk"
[ -f "$APK" ] || { echo "FAIL A39 디버그 apk 가 없음 (확인 불가)"; exit 2; }
SPRINT4A1_ANDROID=1 bash "$HERE/sprint-4A-1-android-prep.sh" a35-4b3 || true
FILE="$ART/harness-attach-android.png"
(cd "$HERE" && node sprint-4B-3-png.mjs "$FILE") >/dev/null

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
PFX = os.environ.get('SPRINT4B3_ANDROID_PFX', 'sprint-4B-3-android')
STEPS = open(os.path.join(ART, f'{PFX}-steps.log'), 'w', encoding='utf-8')
TMP = tempfile.mkdtemp(prefix='s4b3-android-')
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
        rc, o, _ = adb('shell', 'uiautomator', 'dump', '/sdcard/s4b3-ui.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            _, xml, _ = adb('exec-out', 'cat', '/sdcard/s4b3-ui.xml', timeout=30)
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
import hashlib, struct, zlib
MODE = os.environ.get('SPRINT4B3_ANDROID_PICK', 'auto')
DLG = ('사진 선택', '파일', '취소'); BARN = ('태그 입력', '체크리스트로 변환', '첨부 추가')
FNAME = 'harness-attach-android.png'
FDATA = open(os.path.join(ART, FNAME), 'rb').read(); FSHA = hashlib.sha256(FDATA).hexdigest()
PENDING = os.path.join(ART, 'sprint-4B-3-android-pending.json')
DAY = '죄송합니다, 오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 1개)'
NOTICES = ('첨부하지 못했습니다', '파일을 읽지 못했습니다', '연결이 없어', '파일이 너무 큽니다', '죄송합니다', '파일을 열 수 없습니다')
def raw(method, path, body=None):
    h = {'apikey': ANON, 'Authorization': f'Bearer {tok}'}
    if body is not None: h['Content-Type'] = 'application/json'
    try:
        with urllib.request.urlopen(urllib.request.Request(f'{URL}{path}', data=None if body is None else json.dumps(body).encode(), method=method, headers=h), timeout=20) as r: return r.status, r.read()
    except urllib.error.HTTPError as e: return e.code, b''
def atts(tid): return http('GET', f'/rest/v1/attachments?select=*&task_id=eq.{tid}', None, tok)[1] or []
def obj_sha(path):
    st, b = raw('POST', f'/storage/v1/object/sign/attachments/{path}', {'expiresIn': 60})
    if st != 200: return None
    st, b = raw('GET', '/storage/v1' + json.loads(b)['signedURL'])
    return hashlib.sha256(b).hexdigest() if st == 200 else None
def objects(prefix):
    st, b = raw('POST', '/storage/v1/object/list/attachments', {'prefix': prefix, 'limit': 100}); return [o['name'] for o in json.loads(b)] if st == 200 else None
def normalize(why):
    since = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(time.time() - 24 * 3600 - 60))
    rows = http('GET', f'/rest/v1/attachments?select=id,storage_path&created_at=gt.{since}', None, tok)[1] or []
    if rows:
        raw('DELETE', '/storage/v1/object/attachments', {'prefixes': [r['storage_path'] for r in rows if r['storage_path']]})
        http('DELETE', f'/rest/v1/attachments?id=in.({",".join(r["id"] for r in rows)})', None, tok)
    left = len(http('GET', f'/rest/v1/attachments?select=id&created_at=gt.{since}', None, tok)[1] or [])
    out(f'INFO A43 {why}: 24시간 안 첨부 행 {len(rows)}개 지움, 남은 {left}')
def set_plan(p): return http('POST', '/rest/v1/rpc/set_plan', {'p_new_plan': p}, tok)[0]
def png_pixels(png):
    pos, idat = 8, b''
    while pos < len(png):
        ln = struct.unpack('>I', png[pos:pos+4])[0]; typ = png[pos+4:pos+8]; bd = png[pos+8:pos+8+ln]; pos += 12 + ln
        if typ == b'IHDR': w, h, _, ct = struct.unpack('>IIBB', bd[:10])
        elif typ == b'IDAT': idat += bd
    data = zlib.decompress(idat); bpp = {2: 3, 6: 4}[ct]; stride = w * bpp; rows = []; prev = bytearray(stride); i = 0
    for _ in range(h):
        f = data[i]; i += 1; ln = bytearray(data[i:i+stride]); i += stride
        if f:
            for x in range(stride):
                a = ln[x-bpp] if x >= bpp else 0; b = prev[x]; c = prev[x-bpp] if x >= bpp else 0
                if f == 1: v = a
                elif f == 2: v = b
                elif f == 3: v = (a + b) >> 1
                else:
                    p = a + b - c; pa, pb, pc = abs(p-a), abs(p-b), abs(p-c); v = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                ln[x] = (ln[x] + v) & 255
        rows.append(ln); prev = ln
    return lambda x, y: tuple(rows[y][x*bpp:x*bpp+3])
def resumed():
    _, o, _ = adb('shell', 'dumpsys', 'activity', 'activities', timeout=40)
    m = re.search(r'(?:topResumedActivity|mResumedActivity|ResumedActivity)[^\n]*? ([\w.]+/[\w.$]+)', o); return m.group(1) if m else '?'
def bars():
    _, o, _ = adb('shell', 'dumpsys', 'window', timeout=40)
    s = re.findall(r'type=statusBars frame=\[0,0\]\[\d+,(\d+)\]', o); n = re.findall(r'type=navigationBars frame=\[0,(\d+)\]', o)
    return int((s or ['132'])[0]), int((n or ['2337'])[0])
def notices(nodes): return [x[1] or x[2] for x in nodes or [] if any(k in (x[1] or '') + (x[2] or '') for k in NOTICES)]
def open_card():
    """상세 → ⋮ → 첨부 → 가운데 대화상자(2026-12-22 사람 결정, 캡처 28). 덤프를 돌려준다."""
    tap(find_name(dump(), '상세 더보기'))
    n = wait_screen(lambda n: has_name(n, '첨부'), 15)
    if not has_name(n, '첨부'): raise AssertionError('⋮ 시트에 「첨부」 줄이 없음')
    tap(find_name(n, '첨부'))
    n = wait_screen(lambda n: all(has_name(n, k) for k in DLG), 10)
    if not all(has_name(n, k) for k in DLG): raise AssertionError('⋮ → 첨부 뒤 대화상자(사진 선택·파일·취소)가 안 뜸')
    return n
def ime_top():
    _, o, _ = adb('shell', 'dumpsys', 'window', timeout=40)
    m = re.findall(r'type=ime frame=\[0,(\d+)\]\[\d+,(\d+)\][^\n]*visible=true', o); return int(m[0][0]) if m else None
def dialog_checks(t1id):
    """A44 (3): 가운데·취소·바깥·뒤로가기는 대화상자만 닫는다."""
    n = open_card(); b = {k: find_name(n, k)[5] for k in DLG}; screencap('dialog'); way = {}
    for w in ('취소', '바깥', '뒤로가기'):
        if w != '취소': n = open_card()
        if w == '취소': tap(find_name(n, '취소'))
        elif w == '바깥': adb('shell', 'input', 'tap', '540', '250')
        else: adb('shell', 'input', 'keyevent', '4')
        time.sleep(1.2); m = dump(); way[w] = (not any(has_name(m, k) for k in DLG)) and detail_open(m) and resumed().startswith(PKG) and not notices(m)
    mid = (b['파일'][0] + b['파일'][2]) / 2
    ok = abs(mid - 540) <= 3 and b['사진 선택'][1] < b['파일'][1] < b['취소'][1] and (b['취소'][0] + b['취소'][2]) / 2 > 540 and all(way.values()) and not atts(t1id)
    (PASS if ok else FAIL)('A44 (3)', f'대화상자 {b}, 가운데 x {mid}, 닫기 {way}, 행 {len(atts(t1id))}')
def card_checks():
    """A44 (5)·A38 (1) 자판: 📎 카드 자리(캡처와 같은 방법, 보이는 그림)와 막대 자리."""
    n = dump(); sb, nb = bars(); clip = find_name(n, '첨부 추가')[5]; tap(find_name(n, '첨부 추가'))
    m = wait_screen(lambda n: has_name(n, '사진 선택') and has_name(n, '파일'), 10); path = screencap('attach-card'); f, p_ = find_name(m, '파일')[5], find_name(m, '사진 선택')[5]
    px = png_pixels(open(os.path.join(ART, f'{PFX}-attach-card.png'), 'rb').read())
    dark = [(x, y) for y in range(clip[1], clip[3]) for x in range(clip[0], clip[2]) if sum(px(x, y)) < 400]
    g = (min(x for x, _ in dark), min(y for _, y in dark), max(x for x, _ in dark), max(y for _, y in dark)) if dark else None
    left, bottom = f[0], f[3] + 21; gap = g[1] - bottom if g else None
    ok = g and abs(left - 255) <= 16 and abs(gap - 50) <= 21 and abs((f[2] - f[0]) - 523) <= 32 and abs((f[1] - p_[1]) - 105) <= 8 and not has_name(m, '취소')
    (PASS if ok else FAIL)('A44 (5)', f'카드 왼쪽 {left}(255±16)·폭 {f[2]-f[0]}(523±32)·줄 간격 {f[1]-p_[1]}(105±8)·카드 아래 끝 {bottom} → 📎 그림 {g} 위 끝 간격 {gap}(50±21) → {path}')
    adb('shell', 'input', 'keyevent', '4'); time.sleep(1.0); n = dump()
    r = {}
    for mode in ('시트', '전체 화면'):
        if mode == '전체 화면':
            more = find_name(dump(), '상세 더보기')
            adb('shell', 'input', 'swipe', '540', str(max(more[5][1] - 40, sb + 5)), '540', str(sb + 20), '250'); time.sleep(1.5)
        n = dump(); bar0 = {k: find_name(n, k)[5] for k in BARN if find_name(n, k)}
        e = next((x for x in n or [] if x[0] == 'EditText'), None); tap(e); time.sleep(2.0); up = ime_shown(); top = ime_top(); k1 = dump()
        bar1 = {k: find_name(k1, k)[5] for k in BARN if find_name(k1, k)}; screencap('bar-ime-' + ('sheet' if mode == '시트' else 'full'))
        gap1 = top - max(v[3] for v in bar1.values()) if top and bar1 else None
        r[mode] = (len(bar0) == 3 and all(v[3] <= nb for v in bar0.values()) and up and len(bar1) == 3 and gap1 is not None and 0 <= gap1 <= 12, bar0, f'자판 위 끝 {top}', bar1, gap1)
        if up: adb('shell', 'input', 'keyevent', '4'); time.sleep(1.2)
    (PASS if all(v[0] for v in r.values()) else FAIL)('A38 (1) 막대', f'내비게이션 바 위 끝 {nb}, {r}')
def open_picker(label, shot=None):
    n = open_card(); card = {k: find_name(n, k)[5] for k in ('사진 선택', '파일')}
    if shot: screencap(shot)
    tap(find_name(n, label))
    act = until(lambda: (lambda a: a if not a.startswith(PKG) and a != '?' else None)(resumed()), 15, 0.4)
    if not act: raise AssertionError(f'「{label}」 뒤 시스템 선택 창이 안 뜸(resumed {resumed()})')
    return act, card
def back_to_app(limit=4):
    for _ in range(limit):
        if resumed().startswith(PKG): return True
        adb('shell', 'input', 'keyevent', '4'); time.sleep(1.2)
    return resumed().startswith(PKG)
def pick_try(k):
    """선택 창에서 파일을 고른다. 고르는 탭을 보내기 직전 호스트 시각을 돌려준다(못 찾으면 None)."""
    hit = lambda n: next((x for x in n or [] if x[2] == FNAME or (x[1] or '').startswith(FNAME)), None)
    n = wait_screen(lambda n: hit(n) is not None, 6)
    if not hit(n):
        if k == 1:
            r = next((x for x in n or [] if re.search(r'show roots|루트|뿌리|navigation|메뉴|표시', x[1] or '', re.I)), None)
            if r:
                tap(r); n = wait_screen(lambda n: any(x[2] in ('Downloads', '다운로드', 'Download') for x in n), 10)
                d = next((x for x in n or [] if x[2] in ('Downloads', '다운로드', 'Download')), None)
                if d: tap(d); time.sleep(1.0); n = wait_screen(lambda n: hit(n) is not None, 12)
        else:
            s = next((x for x in n or [] if re.search(r'^(search|검색)', (x[1] or x[2] or ''), re.I)), None)
            if s:
                tap(s); time.sleep(1.0)
                for i in range(0, 14, 4): adb('shell', 'input', 'text', FNAME[:14][i:i+4]); time.sleep(0.2)
                adb('shell', 'input', 'keyevent', '66'); n = wait_screen(lambda n: hit(n) is not None, 12)
    screencap(f'picker-try{k}')
    h = hit(n)
    if not h: step(f'선택 창 시도 {k}: 파일 노드 없음, 보인 글자 {[x[1] or x[2] for x in n or [] if x[1] or x[2]][:25]}'); return None
    time.sleep(1.0)
    t0 = time.time(); tap(h); return t0
def wait_server(tid, t0, cap=30):
    """0.3초마다 REST 만 본다(덤프 없음). 행 1 + 해시 일치까지 걸린 ms."""
    k = 0
    while time.time() - t0 < cap:
        k += 1; r = atts(tid)
        if len(r) == 1 and obj_sha(r[0]['storage_path']) == FSHA: return int((time.time() - t0) * 1000), k, r[0]
        time.sleep(0.3)
    return None, k, (atts(tid) or [None])[0]
def pick_and_measure(tid, tries=2):
    for k in range(1, tries + 1):
        if k > 1:
            back_to_app(); adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity'); time.sleep(1.5)
        act, _ = open_picker('파일'); t0 = pick_try(k)
        if t0 is None: back_to_app(); continue
        ms, polls, row = wait_server(tid, t0)
        if ms is None and not resumed().startswith(PKG): back_to_app(); continue
        return k, act, ms, polls, row
    return None
def verify_uploaded(tid, row, label):
    n = wait_screen(lambda n: has_name(n, f'첨부 {FNAME}'), 10)
    for _ in range(5):
        if has_name(n, f'첨부 {FNAME}'): break
        adb('shell', 'input', 'swipe', '540', '1700', '540', '1300', '300'); time.sleep(0.8); n = dump()
    screencap(label); shown = has_name(n, f'첨부 {FNAME}')
    ok_row = bool(row) and row['task_id'] == tid and row['file_name'] == FNAME and row['mime_type'] == 'image/png' and row['size'] == len(FDATA) and row['storage_path'] == f'{uid}/{tid}/{row["id"]}' and len(atts(tid)) == 1
    sha = obj_sha(row['storage_path']) == FSHA if row else False
    return n, shown, ok_row, sha, notices(n)
def after_pick(st):
    """A35 (3) 뒤: A38 (1)·A36·A35 (4). st = 할 일 id 들"""
    n = dump(); sb, nb = bars()
    it = find_name(n, f'첨부 {FNAME}'); add = find_name(n, '첨부 추가'); more = find_name(n, '상세 더보기')
    b = {'줄': it and it[5], '📎': add and add[5], '⋮': more and more[5]}
    # 상세를 위로 끌어 전체 화면으로(손잡이가 시트 맨 위)
    if more:
        adb('shell', 'input', 'swipe', '540', str(max(more[5][1] - 40, sb + 5)), '540', str(sb + 20), '250'); time.sleep(1.5)
    nf = dump(); f = {k: (find_name(nf, v) or [None]*6)[5] for k, v in {'줄': f'첨부 {FNAME}', '📎': '첨부 추가', '⋮': '상세 더보기'}.items()}; screencap('detail-full')
    good = lambda d: all(d.values()) and all(v[1] >= sb and v[3] <= nb for v in d.values())
    it = find_name(nf, f'첨부 {FNAME}') or it
    adb('logcat', '-c')
    tap(it)
    act = until(lambda: (lambda a: a if not a.startswith(PKG) and a != '?' else None)(resumed()), 4, 0.2)
    t_open = act is not None
    _, o, _ = adb('shell', 'dumpsys', 'activity', 'activities', timeout=40)
    dats = [d.split('?')[0] for d in re.findall(r'dat=(\S+)', o)]
    want = f'{URL}/storage/v1/object/sign/attachments/'
    dat = next((d for d in dats if d.startswith(want)), None); how = 'dumpsys dat='
    time.sleep(4); screencap('browser-open')
    if not dat:
        nn = dump() or []; host = URL.split('//')[1]
        cand = [x[2] for x in nn if host in (x[2] or '')]; dat = next((c.split('?')[0] for c in cand if '/storage/v1/object/sign/attachments/' in c), None); how = f'주소 칸(가려진 dat {[d[:40] for d in dats if "http" in d][:3]}, 주소 칸에 호스트 보임 {bool(cand)})'
    _, lc, _ = adb('logcat', '-d', '-t', '400', timeout=40)
    lg = [re.sub(r'token=\S+', 'token=(가림)', x)[-160:] for x in lc.splitlines() if 'act=android.intent.action.VIEW' in x and 'dat=http' in x]
    back = back_to_app(5); time.sleep(1.0); nb2 = dump(); kept = detail_open(nb2) and has_name(nb2, f'첨부 {FNAME}')
    step(f'A36 resumed {act}, dat {how}: {bool(dat)}, logcat VIEW {lg[:2]}')
    (PASS if good(b) and good(f) and t_open else FAIL)('A38 (1)', f'상태 표시줄 {sb}·내비게이션 바 위 끝 {nb}: 연 그대로 {b}, 전체 화면 {f}, 줄 가운데 탭이 들음 {t_open}')
    ok36 = t_open and back and kept
    if ok36 and dat: PASS('A36', f'줄 가운데 탭 → resumed {act}, 주소 = 서명 경로로 시작({how}, 토큰 가림) → 뒤로가기 → 상세 그대로')
    elif ok36: out(f'INFO A36 외부 앱 {act} 이 열리고 돌아왔으나 주소 경로를 못 읽음({how}, logcat {lg[:1]}) — 화면으로 판정')
    else: FAIL('A36', f'resumed {act}, 주소 {bool(dat)}, 돌아옴 {back}, 상세·줄 {kept} → {screencap("open-fail")}')
    if detail_open(dump()): close_detail()
    # A35 (4)
    open_detail_by_row(st['t2']); time.sleep(1.0)
    tap(find_name(dump(), '상세 더보기')); n = wait_screen(lambda n: has_name(n, '첨부'), 15); tap(find_name(n, '첨부'))
    seen = False; card = False; end = time.time() + 7; shot = False
    while time.time() < end:
        n = dump() or []; card = card or any(has_name(n, k) for k in DLG)
        if any(DAY in (x[1] or '') + (x[2] or '') for x in n):
            seen = True
            if not shot: screencap('day-limit'); shot = True
            break
    r4 = seen and not card and resumed().startswith(PKG) and not atts(st['t2id'])
    (PASS if r4 else FAIL)('A35 (4)', f'같은 날 둘째 올리기: 하루 문구 그대로 {seen}, 카드 뜸 {card}, 서버 행 {len(atts(st["t2id"]))}')
    if detail_open(dump()): close_detail()

class Done(Exception): pass
tok = None; ids = []; LID = None; TAGID = None; keep = False; start_plan = None
res = {}; login_line = ''
try:
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise EnvStop(f'TEST_EMAIL REST 토큰 HTTP {st}')
    tok, uid = j['access_token'], j['user']['id']
    DBNAME = f'todo_{uid}.sqlite'
    if MODE == 'resume':
        P = json.load(open(PENDING, encoding='utf-8')); ids = P['ids']; LID = P['list_id']; TAGID = P['tag_id']; start_plan = P['start_plan']
        adb('shell', 'svc', 'power', 'stayon', 'false')
        _, pid, _ = adb('shell', 'pidof', PKG)
        if pid.strip() != P['app_pid']: raise EnvStop('앱 프로세스가 바뀜(환경) — prepare 를 다시')
        row = (atts(P['task_id']) or [None])[0]
        n, shown, ok_row, sha, nt = verify_uploaded(P['task_id'], row, 'uploaded')
        (PASS if shown and ok_row and sha and not nt else FAIL)('A35 (3)', f'사람 갈래(요청 {P["request_no"]}): 줄 {shown}, 행 {ok_row}, 해시 {sha}, 안내 {nt}. A37 면제')
        if shown and ok_row and sha: after_pick(P)
        out('INFO A39 새 할 일 + 첨부: 확인 불가(사람 갈래 한 번만 씀) — 웹 A31 + 단위 A20 ⑨ 로 판정')
    else:
        st, prof = http('GET', '/rest/v1/entitlements?select=plan', None, tok); start_plan = ((prof or [{}])[0] or {}).get('plan') or 'free'
        normalize('시작'); set_plan('free')
        st, j = http('POST', '/rest/v1/lists', {'name': f'S4B3A{S}', 'sort_order': 952}, tok, 'return=representation'); LID = j[0]['id']
        TAG = f'ho{S}'
        st, j = http('POST', '/rest/v1/tags', {'name': TAG, 'sort_order': -990}, tok, 'return=representation'); TAGID = (j or [{}])[0].get('id')
        def mk(row):
            st, j = http('POST', '/rest/v1/tasks', {'list_id': LID, **row}, tok, 'return=representation')
            if st not in (200, 201): raise EnvStop(f'준비 행 HTTP {st}')
            ids.append(j[0]['id']); return j[0]
        T1 = 'harness-s4b3-AttHuman'; T2 = f'harness-s4b3-Att2'
        t1 = mk({'title': T1, 'sort_order': 1}); t2 = mk({'title': T2, 'sort_order': 2}); tS = mk({'title': f'Self{S}', 'sort_order': 3}); tP = mk({'title': f'Pc{S}', 'sort_order': 4})
        ST = {'t1id': t1['id'], 't2': T2, 't2id': t2['id']}
        rc, o, _ = adb('install', '-r', APK, timeout=300)
        if rc != 0 or 'Success' not in o: raise EnvStop('adb install 실패')
        if os.environ.get('SPRINT4B3_ANDROID_KEEP') != '1': adb('shell', 'pm', 'clear', PKG)   # KEEP=1: 앞 실행에서 android-login.sh 로 로그인된 상태를 그대로 쓴다(다시 잴 때)
        else: adb('shell', 'am', 'force-stop', PKG)
        adb('shell', 'settings', 'put', 'system', 'accelerometer_rotation', '0'); adb('shell', 'settings', 'put', 'system', 'user_rotation', '0')
        adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
        wait_screen(lambda n: has_name(n, '이메일로 로그인') or has_name(n, '메뉴 열기'), 90)
        lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
        login_line = (lr.stdout.strip().splitlines() or [''])[-1]; step(f'android-login.sh {lr.returncode}: {login_line}')
        if lr.returncode != 0: raise EnvStop(f'android-login.sh 종료 {lr.returncode} 「{login_line}」')
        nodes = wait_screen(lambda n: has_name(n, '메뉴 열기'), 60); tap(find_name(nodes, '메뉴 열기'))
        nodes = wait_screen(lambda n: has_name(n, f'메뉴 S4B3A{S}'), 90)
        if not has_name(nodes, f'메뉴 S4B3A{S}'): raise AssertionError('메뉴에 시험 목록이 안 보임')
        tap(find_name(nodes, f'메뉴 S4B3A{S}')); nodes = wait_screen(lambda n: has_name(n, f'{T1} 열기'), 40)
        if not has_name(nodes, f'{T1} 열기'): raise AssertionError('목록에 시험 할 일이 안 보임')
        sb, nb = bars()
        # ── A17 (3) 카드가 뜬 채 뒤로가기 → 시트 닫힘·카드 안 남음·다시 열면 보관된 글 ──
        if os.environ.get('SPRINT4B3_ANDROID_ONLY') in (None, '', 'a17'):
            tap(find_name(nodes, '빠른 추가 열기')); wait_screen(lambda n: has_name(n, '빠른 추가 태그'), 15)
            edit_text(lambda x: x[6] or name_is(x[1], '새 할 일 제목'), 'New'); adb('shell', 'input', 'text', '%s'); time.sleep(0.5); adb('shell', 'input', 'text', "'#'")
            card = lambda n: any('빠른 추가 태그 후보 ' in (x[1] or '') for x in n or [])
            up = card(wait_screen(card, 25)); backs = 0
            while backs < 2 and has_name(dump(), '빠른 추가 태그'):
                adb('shell', 'input', 'keyevent', '4'); backs += 1; time.sleep(1.2)
            n = dump(); closed = not has_name(n, '빠른 추가 태그'); lone = card(n); screencap('a17-closed')
            tap(find_name(n, '빠른 추가 열기')); n = wait_screen(lambda n: any(x[0] == 'EditText' for x in n), 15); kept = next((x[2] for x in n or [] if x[0] == 'EditText'), None); screencap('a17-reopened')
            sent = len(http('GET', f'/rest/v1/tasks?select=id&title=like.New*&list_id=eq.{LID}', None, tok)[1] or [])
            (PASS if up and closed and not lone and kept == 'New #' and not sent else FAIL)('A17 (3)', f'카드 뜸 {up}, 뒤로가기 {backs}번 → 시트 닫힘 {closed}, 카드 남음 {lone}, 다시 연 칸 「{kept}」, 서버에 만들어진 할 일 {sent}')
            edit_text(lambda x: True, 'x'); adb('shell', 'input', 'keyevent', '67'); time.sleep(0.6)   # 보관 글을 비워 다음 단계로
            for _ in range(3):
                if has_name(dump(), '빠른 추가 태그'): adb('shell', 'input', 'keyevent', '4'); time.sleep(1.0)
            nodes = wait_screen(lambda n: has_name(n, '빠른 추가 열기'), 10)
        if os.environ.get('SPRINT4B3_ANDROID_ONLY') == 'a17': raise Done
        ONLY39 = os.environ.get('SPRINT4B3_ANDROID_ONLY') == 'a39'   # 다시 잴 때: 8단계(A39)만
        if not ONLY39:
            # ── 3 「#」 겹침 (A16·A17 (3)·A38 (3)) ──
            tap(find_name(nodes, '빠른 추가 열기')); wait_screen(lambda n: has_name(n, '빠른 추가 태그'), 15)
            nodes = edit_text(lambda x: x[6] or name_is(x[1], '새 할 일 제목'), 'New'); adb('shell', 'input', 'text', '%s'); time.sleep(0.5)   # 끝 공백은 %s 로(셸이 지운다)
            before_b = [(x[1], x[5]) for x in nodes if x[0] == 'EditText' or name_is(x[1], '빠른 추가 태그')]
            adb('shell', 'input', 'text', "'#'")   # 따옴표 없이 보내면 기기 셸이 주석으로 버린다
            cn = f'빠른 추가 태그 후보 {TAG}'
            nodes = wait_screen(lambda n: has_name(n, cn), 25); png_path = screencap('hash-card')
            c = find_name(nodes, cn)
            if not c: raise AssertionError(f'「New #」 뒤 후보 {TAG} 가 덤프에 없음 → {png_path}')
            px = png_pixels(open(os.path.join(ART, f'{PFX}-hash-card.png'), 'rb').read())
            col = px(c[5][2] - 24, c[4]); ed = next(x for x in nodes if x[0] == 'EditText'); after_b = [(x[1], x[5]) for x in nodes if x[0] == 'EditText' or name_is(x[1], '빠른 추가 태그')]
            order = [i for i, x in enumerate(nodes) if '빠른 추가 태그 후보 ' in (x[1] or '')]; tool_i = [i for i, x in enumerate(nodes) if x[0] == 'EditText' or name_is(x[1], '빠른 추가 태그')]
            tops = [x[5][1] for x in nodes if '빠른 추가 태그 후보 ' in (x[1] or '')]
            tap(c); time.sleep(0.8); ime = ime_shown()
            n2 = wait_screen(lambda n: any(x[0] == 'EditText' and x[2] == f'New #{TAG} ' for x in n), 6)
            val = next((x[2] for x in n2 or [] if x[0] == 'EditText'), None); gone = not any('빠른 추가 태그 후보 ' in (x[1] or '') for x in n2 or [])
            screencap('hash-picked'); tap(find_name(n2, '할 일 추가'))
            row = until(lambda: (http('GET', f'/rest/v1/tasks?select=id,title,tags&title=eq.New&list_id=eq.{LID}', None, tok)[1] or [None])[0], 25)
            if row: ids.append(row['id'])
            for _ in range(3):
                if has_name(dump(), '빠른 추가 태그'): adb('shell', 'input', 'keyevent', '4'); time.sleep(0.8)
            ok = val == f'New #{TAG} ' and ime and gone and min(col) >= 240 and min(order) > max(tool_i) and min(tops) >= sb and bool(row) and row['tags'] == [TAG]
            (PASS if ok else FAIL)('A16', f'카드 줄 상자 {c[5]}(칸 {ed[5]} 위로 겹침), 줄 오른쪽 색 {col}, 노드 순서 카드 {order[:3]} 뒤 칸·도구 {tool_i}, 카드 위 끝 {min(tops)} ≥ {sb}, 가운데 탭 → 칸 「{val}」, 자판 남음 {ime}, 카드 사라짐 {gone}, REST {row and row["tags"]}, 칸·# 상자 움직임 {before_b} → {after_b}')
            # ── 4 부모 연결 (A38 (2)) ──
            open_detail_by_row(f'Self{S}'); time.sleep(1.0)
            def open_parent():
                tap(find_name(dump(), '상세 더보기')); n = wait_screen(lambda n: has_name(n, '부모 작업 연결'), 15); tap(find_name(n, '부모 작업 연결'))
                return wait_screen(lambda n: has_name(n, '부모 연결 닫기') and has_name(n, '부모 연결 확인'), 15)
            n = open_parent(); hd = {k: find_name(n, k)[5] for k in ('부모 연결 닫기', '부모 연결 확인')}; screencap('parent')
            tap(find_name(n, '부모 연결 닫기')); n = wait_screen(lambda n: not has_name(n, '부모 연결 닫기'), 8); xok = not has_name(n, '부모 연결 닫기') and detail_open(n)
            n = open_parent(); n = edit_text(lambda x: name_is(x[1], '부모 검색') or x[6] or x[4] < 500, f'Pc{S}'[:4]); n = wait_screen(lambda n: has_name(n, f'부모 후보 Pc{S}'), 10)
            tap(find_name(n, f'부모 후보 Pc{S}')); time.sleep(0.6); tap(find_name(dump(), '부모 연결 확인'))
            pr = until(lambda: (task(tok, tS['id'], 'parent_id') or {}).get('parent_id') == tP['id'], 25)
            (PASS if xok and pr and all(v[1] >= sb for v in hd.values()) else FAIL)('A38 (2)', f'머리 {hd}, 상태 표시줄 {sb}, ✕ 가운데 탭 닫힘 {xok}, ✓ 가운데 탭 → REST parent {bool(pr)}')
            if detail_open(wait_screen(lambda n: detail_open(n), 6)): close_detail()
        # ── 5·6 첨부 ──
        adb('push', os.path.join(ART, FNAME), f'/sdcard/Download/{FNAME}')
        adb('shell', 'content', 'call', '--uri', 'content://media', '--method', 'scan_volume', '--arg', 'external_primary')
        idx = until(lambda: FNAME in adb('shell', f"content query --uri content://media/external/file --projection _display_name --where \"_display_name='{FNAME}'\"")[1], 20)
        out(f'INFO A35 시험 파일 {len(FDATA)}바이트 push·색인 {bool(idx)}')
        if not ONLY39:
            open_detail_by_row(T1); time.sleep(1.0)
            dialog_checks(t1['id']); card_checks()
            if not detail_open(dump()): open_detail_by_row(T1); time.sleep(1.0)
            a1, card = open_picker('파일', 'attach-dialog'); time.sleep(1.0); screencap('picker-file')
            b1 = back_to_app(); time.sleep(1.5); n = dump(); r1 = b1 and detail_open(n) and not notices(n) and not atts(t1['id']) and not objects(f'{uid}/{t1["id"]}')
            (PASS if r1 else FAIL)('A35 (1)', f'대화상자 {card}, 「파일」 창 = {a1}, 뒤로가기 → 앱 멀쩡 {b1 and detail_open(n)}, 안내 {notices(n)}, 행 {len(atts(t1["id"]))}')
            a2, _ = open_picker('사진 선택'); time.sleep(1.5); screencap('picker-photo')
            b2 = back_to_app(); time.sleep(1.5); n = dump(); r2 = b2 and detail_open(n) and not notices(n) and not atts(t1['id'])
            (PASS if r2 else FAIL)('A35 (2)', f'「사진 선택」 창 = {a2}({"같은" if a2 == a1 else "다른"} 창), 뒤로가기 → 앱 멀쩡, 행 {len(atts(t1["id"]))}')
        got = pick_and_measure(t1['id']) if MODE == 'auto' and idx and not ONLY39 else None
        if not got and not ONLY39:
            back_to_app(); adb('shell', 'svc', 'power', 'stayon', 'true')
            if not detail_open(dump()): open_detail_by_row(T1)
            _, pid, _ = adb('shell', 'pidof', PKG); now = time.time()
            json.dump({'task_id': t1['id'], 'task_title': T1, 'file_name': FNAME, 'sha256': FSHA, 'size': len(FDATA), 'device_path': f'/sdcard/Download/{FNAME}', 'app_pid': pid.strip(), 'host_time': now, 'expires_at': now + 1800, 'rows_before': len(atts(t1['id'])), 'objects_before': len(objects(f'{uid}/{t1["id"]}') or []), 'request_no': int(os.environ.get('SPRINT4B3_ANDROID_REQ', '1')), 'auto_attempt_log': f'harness/checks/artifacts/{PFX}-steps.log', 'ids': ids, 'list_id': LID, 'tag_id': TAGID, 'start_plan': start_plan, **ST}, open(PENDING, 'w'), ensure_ascii=False)
            keep = True; out('HUMAN-NEEDED SPRINT4B3-ANDROID-PICK')
        else:
            if not ONLY39:
                k, act, ms, polls, row = got
                n, shown, ok_row, sha, nt = verify_uploaded(t1['id'], row, 'uploaded')
                (PASS if shown and ok_row and sha and not nt else FAIL)('A35 (3)', f'자동 갈래 시도 {k}, 창 {act}, 줄 {shown}, 행 {ok_row}(mime {row and row["mime_type"]}, size {row and row["size"]}), 해시 {sha}, 안내 {nt}')
                (PASS if ms is not None and ms <= 10000 else FAIL)('A37', f'파일 탭 직전 → 서버 행 1 + 객체 해시 일치 {ms}ms(≤ 10000, 호스트 시계, REST 폴링 {polls}번, adb 왕복 포함)')
                if shown and row: after_pick(ST)
            # ── 8 pro → 저장 후 추가 + 첨부 → 닫기 (A39) ──
            set_plan('pro')
            adb('shell', 'am', 'force-stop', PKG); adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)   # 앱이 새 요금제를 받게
            nodes = wait_screen(lambda n: has_name(n, f'{T2} 열기') or has_name(n, '메뉴 열기'), 60)
            if not has_name(nodes, f'{T2} 열기'):
                tap(find_name(nodes, '메뉴 열기')); nodes = wait_screen(lambda n: has_name(n, f'메뉴 S4B3A{S}'), 30); tap(find_name(nodes, f'메뉴 S4B3A{S}')); wait_screen(lambda n: has_name(n, f'{T2} 열기'), 30)
            time.sleep(4); old = {r['id'] for r in http('GET', f'/rest/v1/tasks?select=id&list_id=eq.{LID}', None, tok)[1]}
            open_detail_by_row(T2); time.sleep(1.0); tap(find_name(dump(), '상세 더보기'))
            n = wait_screen(lambda n: has_name(n, '더 보기'), 15); tap(find_name(n, '더 보기')); n = wait_screen(lambda n: has_name(n, '저장 후 추가'), 15); tap(find_name(n, '저장 후 추가'))
            time.sleep(1.5); wait_screen(lambda n: detail_open(n), 10)
            if ime_shown(): adb('shell', 'input', 'keyevent', '4'); time.sleep(1.0)
            new0 = until(lambda: next(iter({r['id'] for r in http('GET', f'/rest/v1/tasks?select=id&list_id=eq.{LID}', None, tok)[1]} - old), None), 15); step(f'8 새 할 일 서버 행(고르기 전) {new0}')
            screencap('a39-new'); open_picker('파일'); t0 = pick_try(1); step(f'8 고르기 탭 {t0}')
            time.sleep(2.5); nn = dump(); screencap('a39-after-pick'); step(f'8 고른 뒤 resumed {resumed()}, 상세 {detail_open(nn)}, 줄 {[x[1] for x in nn or [] if (x[1] or "").startswith("첨부 ")]}, 안내 {notices(nn)}')
            new = new0 or until(lambda: next(iter({r['id'] for r in http('GET', f'/rest/v1/tasks?select=id&list_id=eq.{LID}', None, tok)[1]} - old), None), 25)
            r9 = until(lambda: atts(new) if new else None, 25); step(f'8 새 할 일 {new}, 서버 첨부 {len(r9 or [])}, 할 일 서버 {bool(task(tok, new, "id")) if new else None}'); screencap('a39-before-close')
            if new: ids.append(new)
            wait_screen(lambda n: detail_open(n), 8); close_detail(); time.sleep(6)
            left = task(tok, new, 'id,title,deleted_at') if new else None; la = atts(new) if new else []
            (PASS if t0 and new and r9 and left and left['deleted_at'] is None and len(la) == 1 and not tomb(tok, new) else FAIL)('A39', f'login 「{login_line}」, ⋮ 「첨부」 줄 있음, pro 새 할 일(제목 없음)+첨부 → 닫은 뒤 서버 할 일 {left and {k: left[k] for k in ("title", "deleted_at")}}·첨부 {len(la)}(닫기 전 {len(r9 or [])})·묘비 {tomb(tok, new) if new else None}')
except Done: pass
except EnvStop as e:
    out(f'INFO ENV 확인 불가: {e} → {screencap("env")}'); failed = None
except Exception as e:
    import traceback; step(traceback.format_exc())
    FAIL('A39', f'진행 실패: {str(e).splitlines()[0] if str(e) else type(e).__name__} → {screencap("fail")}')
finally:
    if tok and not keep:
        normalize('끝')
        if ids: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': list(dict.fromkeys(ids)), 'p_skip_trash': True}, tok)
        if LID: http('POST', '/rest/v1/rpc/delete_list', {'p_list_id': LID}, tok)
        if TAGID: http('DELETE', f'/rest/v1/tags?id=eq.{TAGID}', None, tok)
        if start_plan: set_plan(start_plan)
        adb('shell', 'rm', '-f', f'/sdcard/Download/{FNAME}')
        left = http('GET', '/rest/v1/tasks?select=id&title=like.harness-s4b3-*', None, tok)[1]
        out(f'INFO A43 끝: 남은 harness-s4b3 할 일 {len(left or [])}, 요금제 {start_plan}, 기기 시험 파일 지움')
if keep: sys.exit(42)
sys.exit(2 if failed is None else (1 if failed else 0))
PY
