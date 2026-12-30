#!/usr/bin/env python3
"""스프린트 5C 안드로이드 검사 본체 (평가자 작성). sprint-5C-android.sh 가 부른다. 혼자 부르면 SKIP.

- 판정은 기기에서 읽은 것만 쓴다: dumpsys alarm(우리 앱의 시점·창), dumpsys notification(제목·본문·단추·뜬 시각),
  예약 목록(run-as shared_prefs/scheduled_notifications.xml, 디버그 앱만), 서버 행(사용자 토큰 REST).
- 알림 시각은 분 단위다. 뜬 시각은 알림의 mCreationTimeMs(없으면 when)로 본다. 회차마다 예약 시각·뜬 시각·1분 부하를 적는다(보충 가-2).
- 검사 데이터 제목은 E5C-<경우>-<시각>. 경우가 끝나면 영구 삭제한다.
- 바꾼 권한·시간대·비행기 모드는 끝(중간에 멈춰도)에 되돌린다(보충 차).
출력: PASS|FAIL|INFO <기준#> <사유>. 종료 코드 0 모두 통과, 1 실패 있음, 2 환경.
"""
import html, json, os, re, subprocess, sys, time, traceback, urllib.request, urllib.error, uuid, base64
if 'SUPA_URL' not in os.environ or len(sys.argv) < 2:
    print('SKIP 5C 안드로이드 기준 — sprint-5C-android.sh 로만 돈다(통과 근거 아님)'); sys.exit(0)
ROOT = sys.argv[1]; CASES = sys.argv[2:]
ART = os.path.join(ROOT, 'harness/checks/artifacts/5C-eval'); os.makedirs(ART, exist_ok=True)
PKG = 'io.github.ppnavillera.halilapp'
SERIAL = os.environ.get('ANDROID_SERIAL', 'emulator-5554'); A = ['adb', '-s', SERIAL]
URL, ANON = os.environ['SUPA_URL'].rstrip('/'), os.environ['SUPA_ANON']
EMAIL, PASSWORD = os.environ['U_EMAIL'], os.environ['U_PASSWORD']
for k in ('SUPA_URL', 'SUPA_ANON', 'U_EMAIL', 'U_PASSWORD'): os.environ.pop(k, None)
MISSED = '놓친 할일'
DEBUGGABLE = True
failed = False
LOG = open(os.path.join(ART, 'android-steps.log'), 'a', encoding='utf-8')
def out(l):
    l = l.replace(EMAIL, '<email>'); print(l, flush=True); LOG.write(time.strftime('%m-%d %H:%M:%S ') + l + '\n'); LOG.flush()
def step(m): LOG.write(time.strftime('%m-%d %H:%M:%S   · ') + str(m).replace(EMAIL, '<email>') + '\n'); LOG.flush()
def check(ok, cid, msg):
    global failed
    if not ok: failed = True
    out(f"{'PASS' if ok else 'FAIL'} {cid} {msg}"); return ok
def INFO(cid, msg): out(f'INFO {cid} {msg}')
class Env(Exception): pass

def run(args, inp=None, timeout=120, binary=False):
    r = subprocess.run(args, input=inp, capture_output=True, timeout=timeout)
    return r.stdout if binary else r.stdout.decode('utf-8', 'replace')
def adb(*a, inp=None, timeout=120, binary=False): return run(A + list(a), inp, timeout, binary)
def sh(cmd, timeout=120): return adb('shell', cmd, timeout=timeout)
def load1(): return float(re.search(r'averages?:\s*([\d.]+)', run(['uptime'])).group(1))
def now_ms(): return int(sh('date +%s%3N').strip())
def until(fn, limit, every=1.0):
    end = time.time() + limit
    while True:
        v = fn()
        if v: return v
        if time.time() > end: return v
        time.sleep(every)

# ── REST ──
TOK = UID = INBOX = None; T_TOK = 0
def http(m, path, body=None, tok=None, prefer=None):
    h = {'apikey': ANON, 'Content-Type': 'application/json'}
    if tok: h['Authorization'] = f'Bearer {tok}'
    if prefer: h['Prefer'] = prefer
    q = urllib.request.Request(URL + path, data=None if body is None else json.dumps(body).encode(), method=m, headers=h)
    for k in range(3):
        try:
            with urllib.request.urlopen(q, timeout=60) as r:
                t = r.read().decode(); return r.status, (json.loads(t) if t else None)
        except urllib.error.HTTPError as e: return e.code, e.read().decode()[:200]
        except (urllib.error.URLError, TimeoutError, ConnectionError):
            if k == 2: raise
            time.sleep(2)
def tok():
    global TOK, UID, INBOX, T_TOK
    if TOK is None or time.time() - T_TOK > 1500:
        st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
        if st != 200: raise Env(f'REST 토큰 HTTP {st}')
        TOK, UID, T_TOK = j['access_token'], j['user']['id'], time.time()
        INBOX = http('GET', '/rest/v1/lists?select=id&is_inbox=eq.true', None, TOK)[1][0]['id']
    return TOK
made = []
def local(ms, zone_off=9 * 3600):
    return time.strftime('%Y-%m-%dT%H:%M:%S', time.gmtime(ms / 1000 + zone_off))
def row_of(title, at_ms=None, rem=('TRIGGER:PT0S',), **kw):
    tok(); i = str(uuid.uuid4()); made.append(i)
    r = {'id': i, 'list_id': INBOX, 'title': title, 'sort_order': -9e6 - time.time() % 1e6}
    if at_ms is not None: r.update(start_local=local(at_ms), is_all_day=False, time_zone='Asia/Seoul', reminders=list(rem))
    r.update(kw); return r
def mk(title, at_ms=None, rem=('TRIGGER:PT0S',), **kw):
    r = row_of(title, at_ms, rem, **kw)
    st, j = http('POST', '/rest/v1/tasks', r, tok(), 'return=representation')
    if st not in (200, 201): raise Env(f'REST 넣기 HTTP {st} {j}')
    return j[0]
def patch(i, body):
    st, j = http('PATCH', f'/rest/v1/tasks?id=eq.{i}', body, tok(), 'return=representation')
    if st != 200 or not j: raise Env(f'REST 고치기 HTTP {st} {j}')
    return j[0]
def srv(i):
    st, j = http('GET', f'/rest/v1/tasks?select=*&id=eq.{i}', None, tok()); return j[0] if j else None
def by_title(t):
    from urllib.parse import quote
    return http('GET', f'/rest/v1/tasks?select=*&title=eq.{quote(t)}', None, tok())[1]
def purge(ids):
    for k in range(0, len(ids), 200): http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': ids[k:k + 200], 'p_skip_trash': True}, tok())
def clean():
    st, j = http('GET', '/rest/v1/tasks?select=id&title=like.E5C-*&limit=5000', None, tok())
    ids = list({*made, *[r['id'] for r in (j or [])]}); purge(ids); made.clear()

# ── 기기에서 읽기 ──
def alarms():
    """우리 앱의 시스템 알람 [(시점 ms, 창 ms)]"""
    o = sh('dumpsys alarm', 60); res = []
    for m in re.finditer(r'RTC_WAKEUP #\d+: Alarm\{(?P<h>[^}]*)\}(?P<b>.*?)(?=\n\s+(?:RTC|ELAPSED)\w* #\d+: Alarm|\n\s*\n|\n  \S)', o, re.S):
        if PKG not in m['h'] or 'ScheduledNotificationReceiver' not in m['b']: continue
        w = re.search(r'origWhen[= ](\d+)', m['h'] + m['b']) or re.search(r'when[= ](\d{12,})', m['h'] + m['b'])
        t = re.search(r'origWhen=([\d-]+ [\d:.]+)', m['b'])
        win = re.search(r'window=(\S+)', m['b'])
        at = int(w.group(1)) if w else None
        if at is None and t:
            at = parse_dev(t.group(1))
        res.append((at, win.group(1) if win else None))
    return sorted(res, key=lambda x: x[0] or 0)
def zone_now(): return sh('getprop persist.sys.timezone').strip()
def parse_dev(s):   # 기기 시간대의 벽시계 → ms
    from zoneinfo import ZoneInfo
    from datetime import datetime
    d = datetime.strptime(s[:23], '%Y-%m-%d %H:%M:%S.%f' if '.' in s else '%Y-%m-%d %H:%M:%S').replace(tzinfo=ZoneInfo(zone_now()))
    return int(d.timestamp() * 1000)
def pending():
    """플러그인의 예약 목록 [{id,title,payload,…}] (디버그 앱)"""
    x = adb('exec-out', 'run-as', PKG, 'cat', 'shared_prefs/scheduled_notifications.xml')
    m = re.search(r'<string name="scheduled_notifications">(.*?)</string>', x, re.S)
    l = json.loads(html.unescape(m.group(1))) if m else []
    for p in l:
        try: p['p'] = json.loads(p.get('payload') or '{}')
        except Exception: p['p'] = {}
    return l
def pend_of(title): return sorted((p for p in pending() if p.get('title') == title), key=lambda p: p['p'].get('at', 0))
def notifs():
    """떠 있는 우리 알림 [{id,title,text,actions,when,post}]"""
    o = sh('dumpsys notification --noredact', 60); res = []; seen = set()
    for b in re.split(r'\n    (?=NotificationRecord\()', o)[1:]:
        if not b.startswith('NotificationRecord(') or f'pkg={PKG} ' not in b.split('\n')[0]: continue
        key = re.search(r' key=(\S+)', b); key = key.group(1).rstrip(':') if key else b[:80]
        if key in seen: continue
        seen.add(key)
        g = lambda k: (re.search(re.escape(k) + r'=(?:String|SpannableString|CharSequence)? ?\(?(.*?)\)?\n', b) or [None, None])[1]
        t = re.search(r'mCreationTimeMs=(\d+)', b); w = re.search(r'when=(\d+)', b)
        acts = re.findall(r'\[\d+\] "([^"]*)" ->', b)
        res.append(dict(id=(re.search(r' id=(-?\d+)', b) or [0, '0'])[1], title=g('android.title'), text=g('android.text'), actions=acts,
                        when=int(w[1]) if w else 0, made=int(t[1]) if t else 0, summary='GROUP_SUMMARY' in b))
    return res
def shown(title): return [n for n in notifs() if n['title'] == title]
def jobs():
    o = sh('dumpsys jobscheduler ' + PKG, 60); js = []
    st = list(re.finditer(r'^\s*JOB \S*?u0a\d+/(\d+): .*' + re.escape(PKG), o, re.M))
    for i, m in enumerate(st):
        b = o[m.start(): st[i + 1].start() if i + 1 < len(st) else len(o)]
        req = re.search(r'Required constraints:(.*)', b)
        js.append(dict(id=int(m.group(1)), net='CONNECTIVITY' in (req.group(1) if req else ''), req=(req.group(1).strip() if req else '?')))
    return js
def pidof(): return sh('pidof ' + PKG).strip()

# ── 화면 ──
def dump(limit=30):
    t0 = time.time()
    while time.time() - t0 < limit:
        if 'dumped to' in sh('uiautomator dump /sdcard/e5c.xml 2>&1', 60):
            x = adb('exec-out', 'cat', '/sdcard/e5c.xml'); r = []
            for m in re.finditer(r'<node [^>]*>', x):
                n = m.group(0); g = lambda k: html.unescape((re.search(' ' + k + r'="([^"]*)"', n) or [0, ''])[1])
                b = re.match(r'\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]', g('bounds'))
                if not b: continue
                x1, y1, x2, y2 = map(int, b.groups())
                r.append(dict(cls=g('class').split('.')[-1], d=g('content-desc'), t=g('text'), x=(x1 + x2) // 2, y=(y1 + y2) // 2, box=(x1, y1, x2, y2), pkg=g('package'), ck=g('checked') == 'true', en=g('enabled') == 'true', hint=g('hint'), rid=g('resource-id')))
            return r
        time.sleep(.5)
    return []
def label(n): return n['d'] or n['t'] or n['hint']
def find(ns, want):
    f = want if callable(want) else (lambda n: label(n) == want or label(n).split('\n')[0] == want)
    return next((n for n in ns if f(n)), None)
def wait(want, limit=20):
    end = time.time() + limit
    while True:
        n = find(dump(), want)
        if n or time.time() > end: return n
        time.sleep(.3)
def tap(n): sh(f"input tap {n['x']} {n['y']}")
def tap_on(want, limit=20):
    n = wait(want, limit)
    if not n: raise AssertionError(f'화면에서 못 찾음: {want if isinstance(want, str) else "조건"} — 있는 것 {[label(x)[:24] for x in dump() if label(x)][:25]}')
    tap(n); return n
def shot(name):
    p = os.path.join(ART, f'dev-{name}.png'); open(p, 'wb').write(adb('exec-out', 'screencap', '-p', binary=True)); return p
def home(): sh('input keyevent KEYCODE_HOME'); time.sleep(1.5)
def start(limit=60):
    sh(f'am start -W -n {PKG}/.MainActivity', 90)
    return wait(lambda n: label(n).split('\n')[0] in ('메뉴 열기', '이메일로 로그인', '상세 뒤로', '빠른 추가 태그'), limit)
def swipe_away():
    """최근 앱에서 밀어 닫는다 (강제 종료 아님)."""
    sh('input keyevent KEYCODE_APP_SWITCH'); time.sleep(2)
    sh('input swipe 540 1200 540 100 200'); time.sleep(2); home()
def kill_bg():
    home(); time.sleep(4)
    for _ in range(5):
        sh('am kill ' + PKG); time.sleep(1)
        if not pidof(): return True
    return not pidof()
def shade(open_=True): sh('cmd statusbar ' + ('expand-notifications' if open_ else 'collapse')); time.sleep(1.5)
def shade_tap(title, button=None):
    """알림 창에서 제목(또는 그 알림의 단추)을 누른다."""
    for k in range(4):
        shade(); ns = dump()
        t = find(ns, lambda n: n['t'] == title)
        if t and button is None: tap(t); return True
        if t:
            # 그 알림의 단추: 제목 아래에서 가장 가까운 같은 글자
            bs = sorted((n for n in ns if n['t'] == button and n['y'] > t['y']), key=lambda n: n['y'])
            nxt = sorted(n['y'] for n in ns if n['t'].startswith('E5C-') and n['y'] > t['y'])
            if bs and (not nxt or bs[0]['y'] < nxt[0]): tap(bs[0]); return True
            ex = [n for n in ns if n['t'] == '펼치기' or n['d'] == '펼치기']; ex = min(ex, key=lambda n: abs(n['y'] - t['y'])) if ex else None  # 묶였으면 묶음을 편다
            tap(ex) if ex else None; time.sleep(1.2)
            ns = dump(); t = find(ns, lambda n: n['t'] == title)
            bs = sorted((n for n in ns if n['t'] == button and t and n['y'] > t['y']), key=lambda n: n['y'])
            if bs: tap(bs[0]); return True
        sh('input swipe 540 1500 540 900 300'); time.sleep(1)
    return False
def detail_title():
    """열린 상세의 제목. 없으면 None."""
    n = find(dump(), lambda n: n['cls'] == 'EditText' and (n['d'].startswith('상세 제목') or n['hint'].startswith('상세 제목') or 'E5C-' in n['t']))
    return (n['t'] or n['d']) if n else None
def wait_detail(title, limit=20):
    return until(lambda: (lambda v: v is not None and title in v)(detail_title()), limit, .3)
def back_home_list():
    for _ in range(4):
        ns = dump()
        if find(ns, '메뉴 열기'): return True
        b = find(ns, '상세 뒤로') or find(ns, '상세 닫기') or find(ns, '닫기') or find(ns, '목록으로')
        if b: tap(b)
        else: sh('input keyevent KEYCODE_BACK')
        time.sleep(1)
    return bool(wait('메뉴 열기', 5))
def seen_text(txt, limit=8): return bool(wait(lambda n: txt in label(n) or txt in n['t'], limit))
def login():
    r = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=500)
    l = (r.stdout.strip().splitlines() or [''])[-1]; step(f'login {r.returncode} {l}')
    if r.returncode: raise Env('로그인: ' + l)
def exact(on):  # 설정 화면에서 바꾸면 UID 단위로 남아 패키지 단위를 덮으므로 둘 다 바꾼다
    m = 'allow' if on else 'deny'; sh(f"appops set --uid {PKG} SCHEDULE_EXACT_ALARM {m}"); sh(f"appops set {PKG} SCHEDULE_EXACT_ALARM {m}")
def notify(on):
    if on: sh(f'pm grant {PKG} android.permission.POST_NOTIFICATIONS')
    else: sh(f'pm revoke {PKG} android.permission.POST_NOTIFICATIONS')
def airplane(on): sh(f"cmd connectivity airplane-mode {'enable' if on else 'disable'}")
def tz(name): sh('settings put global auto_time_zone 0'); sh(f'cmd alarm set-timezone {name}'); time.sleep(1)
def tz_back(): sh('cmd alarm set-timezone Asia/Seoul'); sh('settings put global auto_time_zone 1')
def restore():
    sh('settings delete global always_finish_activities'); airplane(False)
    if zone_now() != 'Asia/Seoul' or sh('settings get global auto_time_zone').strip() != '1': tz_back()
def at_min(sec):
    """지금부터 [sec] 초 뒤 이후의 첫 정각(분)."""
    return ((now_ms() + sec * 1000) // 60000 + 1) * 60000
def ts(ms): return time.strftime('%H:%M:%S', time.gmtime(ms / 1000 + 32400)) + f'.{ms % 1000:03d}'
def wait_booked(title, ats, limit=25):
    want = sorted(ats)
    ok = until(lambda: [p['p'].get('at') for p in pend_of(title)] == want and all(any(a[0] == w for a in alarms()) for w in want), limit, 1)
    return bool(ok)
def fired(title, at, limit=75):
    """at 에 울린 알림을 기다린다. (알림, 늦은 ms)"""
    while now_ms() < at - 3000: time.sleep(min(20, max(.5, (at - now_ms() - 2500) / 1000)))
    early = shown(title)
    n = until(lambda: shown(title), max(1, (at - now_ms()) / 1000 + limit), 1)
    if not n: return None, None, early
    return n[0], n[0]['made'] - at if n[0]['made'] else n[0]['when'] - at, early
def clear_shade():
    """앞 경우의 알림이 쌓이면 시스템이 묶어 단추가 접힌다. 비워질 때까지 치우고 시작한다."""
    for _ in range(4):
        if not notifs(): return
        shade(); time.sleep(1); n = find(dump(), lambda n: n['t'] == '모두 지우기'); tap(n) if n else sh('input swipe 540 1500 540 700 300'); time.sleep(3)
    shade(False); step(f'알림이 안 치워짐 {[(n["title"]) for n in notifs()]}')
def ready(fresh_perm=True):
    """로그인된 앱, 권한 허용, 앞에."""
    if fresh_perm: notify(True); exact(True)
    clear_shade()
    start(); back_home_list(); login(); back_home_list()

# ── 경우들 ──
def S(name): return f'E5C-{name}-{int(time.time()) % 100000}'

def c_a32():
    """밀어 닫은 뒤 제때 울림, 앞·뒤·종료에서 누르면 상세. 부하와 시각을 적는다."""
    ready()
    for state in ('dead', 'back', 'front'):
        t = S('a32' + state); at = at_min(75); r = mk(t, at)
        b = wait_booked(t, [at])
        win = [a[1] for a in alarms() if a[0] == at]
        if state == 'dead': swipe_away();
        elif state == 'back': home()
        time.sleep(1); pid = pidof()
        n, lag, early = fired(t, at)
        ok = b and n and not early and 0 <= lag <= 60000 and n['text'] in (None, '', 'null') and len(shown(t)) == 1
        check(ok, 'A32', f'[{state}, pid {"있음" if pid else "없음"}] 예약 {b}(창 {win}), 예약 {ts(at)} → 뜬 {ts(at + lag) if n else "없음"} ({lag}ms), 제목 일치 {bool(n)}, 본문 {n and n["text"]}, 단추 {n and n["actions"]}, 부하 {load1()}')
        if not n: continue
        if state == 'dead' and pidof(): kill_bg()
        if state == 'dead': step(f'누르기 전 pid {pidof()!r}')
        hit = shade_tap(t); d = wait_detail(t)
        check(hit and d, 'A32', f'[{state}] 누르면 그 할 일 상세: 누름 {hit}, 상세 제목 {d}'); shot(f'a32-{state}')
        back_home_list()

def c_a35():
    ready(); t = S('a35'); at = at_min(3600)
    # 알림 시각이 아직 앞인 매일 반복 -PT5M
    r = mk(t, at + 300000, ('TRIGGER:-PT5M',), repeat_rule='RRULE:FREQ=DAILY;INTERVAL=1', repeat_basis='due')
    want = [at + k * 86400000 for k in range(3)]
    b = wait_booked(t, want)
    check(b, 'A35', f'매일 -PT5M: 목록 {[ts(p["p"]["at"]) for p in pend_of(t)]} 3개·하루 간격, 시스템 알람에도 {b}')
    p = pend_of(t); check(p and not any('actions' in x and x.get('actions') for x in p), 'A46', f'반복 할 일의 예약에는 단추 없음 {[len(x.get("actions") or []) for x in p]}')
    n = S('note'); an = at_min(60); mk(n, an, kind='note'); d = S('dayly'); mk(d, an, repeat_rule='RRULE:FREQ=DAILY;INTERVAL=1', repeat_basis='due')
    b = wait_booked(n, [an]); f, lag, _ = fired(n, an); g = until(lambda: shown(d), 20)
    check(b and f and f['actions'] == [] and g and g[0]['actions'] == [], 'A46', f'노트 알림 뜸 {bool(f)}·단추 {f and f["actions"]}, 반복 할 일 알림 뜸 {bool(g)}·단추 {g and g[0]["actions"]}')

def c_a36():
    ready(); base = at_min(5400); ids = {}
    ks = ('rem', 'date', 'done', 'trash', 'purge')
    for k in ks: ids[k] = mk(f'{S(k)}{k}', base)
    ok0 = until(lambda: all(len(pend_of(ids[k]['title'])) == 1 for k in ks), 30)
    check(ok0, 'A36', f'다섯 할 일 모두 예약됨 {ok0}')
    patch(ids['rem']['id'], {'reminders': []}); patch(ids['date']['id'], {'start_local': None, 'reminders': []})
    from datetime import datetime, timezone
    patch(ids['done']['id'], {'status': 'completed', 'completed_at': datetime.now(timezone.utc).isoformat()})
    patch(ids['trash']['id'], {'deleted_at': datetime.now(timezone.utc).isoformat()}); purge([ids['purge']['id']])
    for k in ks:
        g = until(lambda: not pend_of(ids[k]['title']), 40)
        check(g, 'A36', f'다른 기기에서 {k} → 당겨온 뒤 예약 0: {bool(g)}')
    left = [a for a in alarms() if a[0] == base]; check(not left, 'A36', f'시스템 알람도 0: {left}')
    a36_undo()

UNDO = None
def undo_pos():
    """되돌리기 안내(3초)의 자리를 한 번 익힌다. 화면 덤프가 느려(1.5~3초) 찾은 뒤 누르면 이미 닫혀 있다."""
    global UNDO
    if UNDO: return UNDO
    back_home_list(); t = S('upos'); mk(t, at_min(7200)); wait(f'{t} 완료', 20); tap_on(f'{t} 완료'); u = wait('되돌리기', 3)
    if not u: raise Env('되돌리기 자리를 못 잡음')
    UNDO = (u['x'], u['y']); step(f'되돌리기 자리 {UNDO}'); time.sleep(4); return UNDO
def a36_undo():
    """앱 화면에서 완료 → 예약 0. 다른 것은 완료하고 1초 뒤 되돌리기 → 예약 1."""
    x, y = undo_pos(); at = at_min(5400) + 60000; t, u = S('ui'), S('un'); mk(t, at); mk(u, at); wait_booked(t, [at]); wait_booked(u, [at]); back_home_list()
    tap_on(f'{t} 완료'); g = until(lambda: not pend_of(t), 15); check(g, 'A36', f'앱에서 완료 → 예약 0 {bool(g)}')
    time.sleep(4); n = find(dump(), f'{u} 완료'); sh(f"input tap {n['x']} {n['y']}; sleep 1; input tap {x} {y}"); time.sleep(4); r = by_title(u)[0]
    check(len(pend_of(u)) == 1 and r['status'] == 'open' and r['version'] >= 3 and at in [a[0] for a in alarms()], 'A36', f'완료 → 1초 뒤 되돌리기 → 예약 {len(pend_of(u))}, 서버 {r["status"]}, 버전 {r["version"]}')
def c_undo(): ready(); a36_undo()

def c_a46():
    ready()
    for state in ('dead', 'back', 'front'):
        t = S('a46' + state); at = at_min(60); r = mk(t, at); b = wait_booked(t, [at]); v0 = srv(r['id'])['version']
        if state == 'dead': swipe_away()
        if state == 'back': home()
        n, lag, early = fired(t, at)
        if not check(b and n and n['actions'] == ['완료'], 'A46', f'[{state}] 단추 {n and n["actions"]}, {lag}ms, 부하 {load1()}'): continue
        if state == 'dead': kill_bg()
        hit = shade_tap(t, '완료');
        u = wait('되돌리기', 15); shot(f'a46-{state}')
        s = until(lambda: (srv(r['id']) or {}).get('status') == 'completed', 25)
        gone = until(lambda: not shown(t), 8)
        v1 = srv(r['id'])['version']
        check(hit and s and u and gone and not pend_of(t), 'A46', f'[{state}] 「완료」 누름 {bool(hit)} → 서버 completed {bool(s)}, 되돌리기 안내 {bool(u)}, 알림 사라짐 {bool(gone)}, 예약 {len(pend_of(t))}, 버전 {v0}→{v1}')

def c_a46u():
    """「완료」 뒤 안내(3초)를 화면 덤프로 쫓지 않고: 죽은 앱은 연속 촬영, 뒤의 앱은 안내 자리를 미리 알아 두고 바로 되돌리기."""
    ready(); x0, y0 = undo_pos()
    for state in ('back', 'front', 'dead'):
        t = S('und' + state); at = at_min(60); r = mk(t, at); wait_booked(t, [at])
        {'back': home, 'dead': swipe_away, 'front': lambda: None}[state](); n, lag, _ = fired(t, at)
        if state == 'dead': kill_bg()
        if not n or not shade_tap(t, '완료'): check(False, 'A46', f'[{state}] 단추를 못 누름'); continue
        sh('for i in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16; do screencap -p /data/local/tmp/e5c$i.png; ' + (f'if [ $i = 03 ]; then input tap {x0} {y0}; fi; ' if state == 'back' else '') + 'done')
        for i in range(1, 17): adb('pull', f'/data/local/tmp/e5c{i:02d}.png', os.path.join(ART, f'dev-u{state}{i:02d}.png'))
        sh('rm /data/local/tmp/e5c*.png'); time.sleep(4); x = srv(r['id'])
        if state == 'back': check(x['status'] == 'open' and x['version'] >= 3 and not pend_of(t) and not shown(t), 'A46', f'[back] 「완료」 → 바로 되돌리기 → 서버 {x["status"]}, 버전 {x["version"]}, 지난 시각이라 예약 {len(pend_of(t))}·떠 있는 것 {len(shown(t))}')
        else: check(x['status'] == 'completed', 'A46', f'[{state}] 「완료」 → 서버 {x["status"]} (안내는 그림 dev-u{state}*.png 로)')

def c_a46rec():
    """죽은 앱의 「완료」 → 앱이 켜져 안내가 뜨는지 녹화로 본다 (켜지는 데 걸리는 시간은 디버그 빌드라 길다)."""
    ready(); t = S('rec'); at = at_min(60); r = mk(t, at); wait_booked(t, [at]); swipe_away(); fired(t, at); kill_bg()
    rec = subprocess.Popen(A + ['shell', 'screenrecord --size 540x1200 --bit-rate 2000000 --time-limit 28 /data/local/tmp/e5c.mp4']); time.sleep(2)
    hit = shade_tap(t, '완료'); rec.wait(60); time.sleep(1); adb('pull', '/data/local/tmp/e5c.mp4', os.path.join(ART, 'rec-dead.mp4')); sh('rm /data/local/tmp/e5c.mp4')
    x = srv(r['id']); check(hit and x['status'] == 'completed' and not shown(t), 'A46', f'[dead] 「완료」 → 서버 {x["status"]}, 버전 {x["version"]}, 떠 있는 것 {len(shown(t))} (안내는 녹화 rec-dead.mp4)')

def c_a46w():
    """⑧ 앱을 켠 「완료」를 되돌린 뒤 활동 유지 안함 / 프로세스 죽음 + 최근 앱에서 다시 열기 → 다시 완료되지 않음"""
    ready(); x0, y0 = undo_pos(); sh('settings put global always_finish_activities 1')
    t = S('a468'); at = at_min(60); r = mk(t, at); wait_booked(t, [at]); swipe_away(); n, *_ = fired(t, at); kill_bg()
    rec = subprocess.Popen(A + ['shell', 'screenrecord --size 540x1200 --bit-rate 2000000 --time-limit 28 /data/local/tmp/e5c.mp4']); time.sleep(2)
    shade_tap(t, '완료'); sh(f'sleep 3; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do input tap {x0} {y0}; sleep 0.8; done')  # 켜지고 안내가 뜨는 때(녹화로 약 4.5초 뒤)를 덮게 그 자리를 누른다
    rec.wait(60); time.sleep(1); adb('pull', '/data/local/tmp/e5c.mp4', os.path.join(ART, 'rec-w.mp4')); sh('rm /data/local/tmp/e5c.mp4')
    s = srv(r['id'])['version'] >= 3; step(f'완료·되돌리기 뒤 버전 {srv(r["id"])["version"]}')
    o = until(lambda: srv(r['id'])['status'] == 'open', 20); v = srv(r['id'])['version']
    home(); time.sleep(3); sh('input keyevent KEYCODE_APP_SWITCH'); time.sleep(2); sh('input tap 540 1100'); time.sleep(8)
    a = srv(r['id']); ok1 = a['status'] == 'open' and a['version'] == v
    kill_bg(); sh('input keyevent KEYCODE_APP_SWITCH'); time.sleep(2); sh('input tap 540 1100'); time.sleep(12)
    b = srv(r['id']); front = PKG in sh('dumpsys activity activities | grep -m1 topResumedActivity')
    check(s and o and ok1 and front and b['status'] == 'open' and b['version'] == v, 'A46', f'⑧ 완료 {bool(s)} → 되돌리기 {bool(o)} → 활동 유지 안함으로 뒤로 갔다 옴 그대로 {ok1} → 프로세스 죽은 뒤 최근 앱에서 다시(앱이 앞 {front}) {b["status"]}, 버전 그대로 {b["version"] == v}')
    sh('settings delete global always_finish_activities')

def rec_on(sec=20):
    r = subprocess.Popen(A + ['shell', f'screenrecord --size 540x1200 --bit-rate 2000000 --time-limit {sec} /data/local/tmp/e5c.mp4']); time.sleep(1.5); return r
def rec_off(r, name):
    """안내(1.8초)는 화면 덤프로 못 쫓는다. 녹화를 2장/초 한 그림으로 모아 눈으로 본다."""
    r.wait(90); time.sleep(1); f = os.path.join(ART, f'rec-{name}.mp4'); adb('pull', '/data/local/tmp/e5c.mp4', f); sh('rm /data/local/tmp/e5c.mp4')
    run(['ffmpeg', '-v', 'error', '-y', '-i', f, '-vf', 'fps=2,scale=200:-1,tile=10x4', '-frames:v', '1', os.path.join(ART, f'rec-{name}.png')])
def one(name, sec=50):
    """할 일 하나의 알림을 띄우고(하나씩: 여럿이면 시스템이 묶는다) 앱 프로세스를 끝낸 상태로 둔다."""
    clear_shade()
    start(); back_home_list(); t = S(name); at = at_min(sec); r = mk(t, at); wait_booked(t, [at]); swipe_away(); n, *_ = fired(t, at)
    if not n: raise AssertionError(f'{t} 알림이 안 뜸')
    kill_bg(); return t, r
def now_iso():
    from datetime import datetime, timezone
    return datetime.now(timezone.utc).isoformat()
def c_a46del():
    """④⑥ 앱이 꺼진 사이 지운 할 일의 「완료」·본문. 안내 글은 녹화로."""
    ready()
    for k in ('trash', 'purge', 'body'):
        t, r = one('del' + k); patch(r['id'], {'deleted_at': now_iso()}) if k == 'trash' else purge([r['id']])
        q = rec_on(); hit = shade_tap(t, None if k == 'body' else '완료'); rec_off(q, k); d = detail_title(); s = srv(r['id'])
        check(hit and pidof() and not d and (s is None if k != 'trash' else s['status'] == 'open'), 'A46', f'{"⑥" if k == "body" else "④"} [{k}] 누름 {bool(hit)}, 상세 열림 {bool(d)}, 서버 {s and s["status"]}, 앱 살아 있음 {bool(pidof())} (안내는 rec-{k}.png)')
def c_a46kill():
    """⑨ 누르고 앱이 뜨자마자(1초 안) 프로세스가 닫힘 → 알림이 남거나 완료가 저장됨."""
    ready()
    for d in (0.3, 1.0, 2.0, 3.0):
        t, r = one('kill'); hit = shade_tap(t, '완료') or shot(f'a46kill{d}') and False; time.sleep(d); p = pidof(); sh(f'run-as {PKG} kill -9 {p}') if p else None; time.sleep(1.5)
        still = bool(shown(t)); gone = bool(p) and pidof() != p; start()  # 시스템이 맨 앞 화면을 곧 되살릴 수 있어 그 pid 가 죽었는지로 본다
        time.sleep(8); s = srv(r['id'])
        check(hit and p and gone and (still or s['status'] == 'completed'), 'A46', f'⑨ 누름 {bool(hit)}, {d}초 뒤 kill -9 (그때 pid {bool(p)}): 알림 남음 {still}, 다시 연 뒤 서버 {s["status"]}')
def c_a46off():
    """② 비행기 모드의 「완료」 → 복구 뒤 서버 / ① 연달아 두 번"""
    ready(); t, r = one('off'); airplane(True); time.sleep(3); q = rec_on(); hit = shade_tap(t, '완료'); rec_off(q, 'off'); g = not shown(t); s0 = srv(r['id'])['status']; airplane(False)
    s1 = until(lambda: srv(r['id'])['status'] == 'completed', 60); check(hit and g and s0 == 'open' and s1, 'A46', f'② 비행기 모드 「완료」: 알림 사라짐 {g}, 그때 서버 {s0} → 복구 뒤 completed {bool(s1)} (안내는 rec-off.png)')
    t, r = one('twice'); start(); home(); shade(); ns = dump(); n = find(ns, lambda n: n['t'] == t); b = sorted((x for x in ns if x['t'] == '완료' and n and x['y'] > n['y']), key=lambda x: x['y'])
    if b: sh(f"input tap {b[0]['x']} {b[0]['y']} & input tap {b[0]['x']} {b[0]['y']}; wait")
    s = until(lambda: srv(r['id'])['status'] == 'completed', 20); time.sleep(4); v1 = srv(r['id'])['version']; check(b and s and v1 == 2, 'A46', f'① 연달아 두 번 누름: 완료 {bool(s)}, 버전 1→{v1}(한 번만)')

def drop_session():
    x = adb('exec-out', 'run-as', PKG, 'cat', 'shared_prefs/FlutterSharedPreferences.xml')
    y = re.sub(r'\s*<string name="flutter\.sb-[^"]*-auth-token">[^<]*</string>', '', x); n = len(x) != len(y)
    adb('shell', f"run-as {PKG} sh -c 'cat > shared_prefs/FlutterSharedPreferences.xml'", inp=y.encode()); return n
def c_a46out():
    """③⑥⑦ 로그인이 풀린 상태(저장된 세션을 지움, 예약과 알림은 남음)"""
    ready()
    for k in ('outdone', 'outbody'):
        t, r = one(k); cut = drop_session(); q = rec_on(); hit = shade_tap(t, '완료' if k == 'outdone' else None); rec_off(q, k); lg = bool(find(dump(), '이메일로 로그인')); s = srv(r['id'])
        check(cut and hit and lg and s['version'] == 1, 'A46', f'{"③" if k == "outdone" else "⑥"} 로그인 풀림 [{k}]: 누름 {bool(hit)}, 로그인 화면 {lg}, 서버 불변 {s["version"] == 1} (안내는 rec-{k}.png)')
        login(); time.sleep(6); d = detail_title(); s = srv(r['id']); check(s['version'] == 1 and s['status'] == 'open' and not d, 'A46', f'⑦ [{k}] 로그인한 뒤: {s["status"]}, 상세 열림 {bool(d)}'); back_home_list()

def c_a54():
    for air in (True, False):
        ready(); t = S('a54'); at = at_min(45); far = at_min(7200); r = mk(t, at); mk(S('a54far'), far); wait_booked(t, [at]); fired(t, at); sh2 = len(shown(t)); al0 = len(alarms()); jb = jobs()
        back_home_list()
        if air: airplane(True); time.sleep(3)
        tap_on('메뉴 열기'); time.sleep(1); tap_on(lambda n: label(n).split('\n')[0] in ('설정', '설정 열기')); time.sleep(1)
        for _ in range(4):
            n = find(dump(), lambda n: label(n).split('\n')[0] == '로그아웃')
            if n: break
            sh('input swipe 540 1700 540 700 300'); time.sleep(1)
        tap(n); lo = wait('이메일로 로그인', 30)
        z = until(lambda: not pending() and not alarms() and not notifs(), 10); j = jobs()
        check(lo and z and not j and sh2 == 1, 'A54' if air else 'A36', f'{"비행기 모드" if air else "온라인"} 로그아웃: 앞 떠 있는 것 {sh2}·알람 {al0}·작업 {len(jb)} → 로그인 화면 {bool(lo)}, 대기 {len(pending())}·알람 {len(alarms())}·알림 {len(notifs())}·작업 {len(j)}')
        airplane(False); time.sleep(5); login()
        b = until(lambda: any(a[0] == far for a in alarms()), 40); check(b, 'A54' if air else 'A36', f'다시 로그인 → 앞으로의 예약 다시 걸림 {bool(b)}, 작업 {len(jobs())}')

def c_a34():
    """웹(REST)에서 시각을 바꿈: 앞 → 제때 울림 / 뒤 → 주기 작업 뒤 예약 바뀜"""
    ready(); t = S('a34'); far = at_min(7200); r = mk(t, far); wait_booked(t, [far])
    at = at_min(150); patch(r['id'], {'start_local': local(at)}); b = wait_booked(t, [at], 30)
    n, lag, early = fired(t, at)
    check(b and n and not early and 0 <= lag <= 60000, 'A34', f'앱이 앞: 바꾼 시각으로 다시 예약 {b}, 예약 {ts(at)} 뜬 {lag}ms, 부하 {load1()}')
def fire_jobs(kind=None):
    """이 앱의 주기 작업을 돌린다. kind net|nonet|None. 한 주기가 지나야 하므로 WorkManager 의 다음 실행까지 기다린다."""
    js = [j for j in jobs() if kind is None or j['net'] == (kind == 'net')]
    return [(j['id'], sh(f"cmd jobscheduler run -f -n androidx.work.systemjobscheduler {PKG} {j['id']}").strip()[:60]) for j in js]

def c_miss():
    """A53: 정확 둘(1분 뒤, 10분 뒤)을 걸고 force-stop, 18분쯤 뒤 연다. A46 의 「완료」도 놓친 것에서 본다."""
    ready(); a, b = S('missA'), S('missB'); ta = at_min(70); tb = ta + 9 * 60000; far = at_min(7200)
    ra, rb = mk(a, ta), mk(b, tb); mk(S('missfar'), far); wait_booked(a, [ta]); wait_booked(b, [tb])
    sh('am force-stop ' + PKG); t0 = now_ms(); al = alarms(); step(f'force-stop {ts(t0)}, 알람 {len(al)}')
    INFO('A53', f'force-stop {ts(t0)}, 남은 시스템 알람 {len(al)}, 앞의 것 {ts(ta)}·뒤의 것 {ts(tb)}')
    target = ta + 17 * 60000
    while now_ms() < target: time.sleep(20)
    none = not notifs(); start(); time.sleep(6); na, nb = shown(a), shown(b); t1 = now_ms()
    check(none and len(na) == 1 and na[0]['text'] == MISSED and na[0]['actions'] == ['완료'], 'A53', f'앱 열기 전 0건 {none}, {(t1 - ta) // 60000}분 지난 것: {[(x["text"], x["actions"]) for x in na]}')
    check(len(nb) == 1 and nb[0]['text'] in (None, '', 'null') and nb[0]['actions'] == ['완료'], 'A53', f'{(t1 - tb) // 60000}분 지난 것: 보통 알림 하나 {[(x["text"], x["actions"]) for x in nb]}'); shade(); shot('a53'); shade(False)
    check(any(x[0] == far for x in alarms()), 'A53', '앞으로의 예약이 시스템 알람에 돌아옴')
    c0 = (na[0]['made'], nb[0]['made']) if na and nb else None
    kill_bg(); start(); time.sleep(6)
    check(len(shown(a)) == 1 and len(shown(b)) == 1 and (shown(a)[0]['made'], shown(b)[0]['made']) == c0, 'A53', '다시 열어도 늘지 않고 새로 만들지 않음')
    hit = shade_tap(a, '완료'); u = wait('되돌리기', 15); s = until(lambda: srv(ra['id'])['status'] == 'completed', 20)
    check(hit and u and s and until(lambda: not shown(a), 8), 'A53', f'「놓친 할일」의 「완료」 → 서버 completed {bool(s)}, 안내 {bool(u)}, 알림 사라짐')

def c_a57():
    """놓친 60개 (기록만). force-stop 뒤 앱 열기."""
    ready(); at = at_min(150); k = int(time.time()) % 100000
    rows = [row_of(f'E5C-m60-{k}-{i:02d}', at) for i in range(60)]
    st, j = http('POST', '/rest/v1/tasks', rows, tok(), 'return=representation')
    if st not in (200, 201): raise Env(f'60개 넣기 HTTP {st} {str(j)[:120]}')
    until(lambda: sum(1 for p in pending() if '-m60-' in p['title']) == 60, 60); p0 = sum(1 for p in pending() if '-m60-' in p['title'])
    sh('am force-stop ' + PKG); adb('logcat', '-c')
    while now_ms() < at + 16 * 60000: time.sleep(20)
    start(); time.sleep(25)
    ns = [n for n in notifs() if n['title'] and '-m60-' in n['title']]; p1 = sum(1 for p in pending() if '-m60-' in p['title'])
    ev = adb('logcat', '-d', '-b', 'events'); al = [l for l in ev.splitlines() if 'notification_alert' in l and PKG in l]
    lg = adb('logcat', '-d'); lim = sum('already posted or enqueued' in l for l in lg.splitlines())
    INFO('A57', f'예약 {p0} → 16분 뒤 앱 열기: 뜬 것 {len(ns)}(본문 「놓친 할일」 {sum(n["text"] == MISSED for n in ns)}), 안 뜬 것 {60 - len(ns)}, 예약 목록에 남은 것 {p1}, 소리·진동 기록 {len(al)}, 앱당 50개 제한 로그 {lim}, 부하 {load1()}')
    shade(); shot('a57'); shade(False); step([l[-120:] for l in al][:5])

def c_a58():
    """둘째 작업: 매일 반복이 한 번 울려 2건 → 비행기 모드·앱 안 열고 → 3건. 주기(15분)를 기다린다."""
    ready(); t = S('a58'); at = at_min(75); r = mk(t, at, repeat_rule='RRULE:FREQ=DAILY;INTERVAL=1', repeat_basis='due'); b = wait_booked(t, [at + k * 86400000 for k in range(3)])
    f = S('a59f'); g = S('a59z'); far = at_min(3 * 86400);
    mk(f, far, is_floating=True, time_zone=None); mk(g, far); wait_booked(f, [far]); wait_booked(g, [far])
    swipe_away(); n, lag, _ = fired(t, at); kill_bg(); two = len(pend_of(t)); airplane(True); js = jobs(); adb('logcat', '-c')
    check(b and n and two == 2 and len(js) == 2 and sum(j['net'] for j in js) == 1, 'A58', f'처음 3건 {b}, 울린 뒤 {two}건, 단추 {n and n["actions"]}, 작업 {[(j["id"], j["req"]) for j in js]}')
    t0 = time.time(); got = None
    # WorkManager 는 주기 전이면 강제 실행을 건너뛴다(3C G2). 15분까지 1분마다 다시 쏜다.
    while time.time() - t0 < 1080:
        r_ = fire_jobs('nonet'); time.sleep(12)
        if len(pend_of(t)) == 3: got = time.time() - t0; break
        time.sleep(45)
    lg = adb('logcat', '-d'); pull = [l for l in lg.splitlines() if '[sync-periodic-pull]' in l]
    act = PKG in sh('dumpsys activity activities | grep -m1 topResumedActivity')
    check(got is not None and [a[0] for a in alarms() if a[0] in [at + k * 86400000 for k in (1, 2, 3)]] == [at + k * 86400000 for k in (1, 2, 3)] and not act and not pull, 'A58', f'비행기 모드·앱 안 엶: {got and int(got)}초 뒤 {len(pend_of(t))}건, 앱이 앞 {act}, 당겨오기 표지 {len(pull)}')
    # A59: 죽은 채 시간대를 뉴욕으로, 주기 작업만
    airplane(False); tz('America/New_York'); from zoneinfo import ZoneInfo; from datetime import datetime
    ny = int(datetime.strptime(local(far), '%Y-%m-%dT%H:%M:%S').replace(tzinfo=ZoneInfo('America/New_York')).timestamp() * 1000)
    t0 = time.time(); ok = False
    while time.time() - t0 < 1080:
        fire_jobs(); time.sleep(12)
        if [p['p'].get('at') for p in pend_of(f)] == [ny]: ok = True; break
        time.sleep(45)
    al = [a[0] for a in alarms()]
    check(ok and ny in al and [p['p'].get('at') for p in pend_of(g)] == [far] and far in al, 'A59', f'am kill 뒤 뉴욕으로·주기 작업만({int(time.time() - t0)}초): floating 시점 {ok}, 알람에도 {ny in al}, 서울 지정은 그대로 {far in al}, 앱 pid {bool(pidof())}')
    tz_back()

def c_a34tz():
    ready(); far = at_min(3 * 86400); f, e, z = S('tzf'), S('tze'), S('tzz')
    mk(f, far, is_floating=True); mk(e, far, time_zone=None); mk(z, far); [wait_booked(x, [far]) for x in (f, e, z)]
    from zoneinfo import ZoneInfo; from datetime import datetime
    home(); tz('America/New_York'); start(); time.sleep(3)
    ny = int(datetime.strptime(local(far), '%Y-%m-%dT%H:%M:%S').replace(tzinfo=ZoneInfo('America/New_York')).timestamp() * 1000)
    r = [until(lambda x=x, w=w: [p['p'].get('at') for p in pend_of(x)] == [w], 15) for x, w in ((f, ny), (e, ny), (z, far))]
    al = [a[0] for a in alarms()]; check(all(r) and ny in al and far in al, 'A34', f'뉴욕으로 바꾸고 앞으로: floating {bool(r[0])}, 시간대 빈 것 {bool(r[1])}, 서울 지정 그대로 {bool(r[2])}')
    home(); tz_back(); start(); r = [until(lambda x=x: [p['p'].get('at') for p in pend_of(x)] == [far], 15) for x in (f, e, z)]; check(all(r), 'A34', f'서울로 되돌리면 되돌아옴 {[bool(x) for x in r]}')

def c_a60():
    """정확 거부, 늦는 동안 다른 할 일을 저장 → 예약이 남거나 이미 떴다. 최대 3번."""
    ready(); exact(False); start(); n_ok = 0
    for k in range(3):
        t = S(f'a60{k}'); at = at_min(50); r = mk(t, at); until(lambda: pend_of(t), 25); home(); w = [a for a in alarms() if a[0] == at]
        while now_ms() < at + 4000: time.sleep(1)
        start(); back_home_list(); not_yet = not shown(t); o = S('oth'); mk(o, at_min(4000)); until(lambda: pend_of(o), 25); time.sleep(2)
        kept = bool(pend_of(t)); sh_ = shown(t); step(f'A60 {k}: 창 {w}, 저장 때 아직 안 뜸 {not_yet}, 남음 {kept}, 떴음 {len(sh_)}')
        if not_yet:
            n_ok += 1; al = any(a[0] == at for a in alarms())
            check((kept and al) or len(sh_) == 1, 'A60', f'{k + 1}번째: 늦는 동안 저장 → 예약 남음 {kept}·알람 {al} / 이미 뜸 {len(sh_)}, 창 {[x[1] for x in w]}')
            f = until(lambda: shown(t), 240, 5); check(f and len(f) == 1 and f[0]['text'] in (None, '', 'null'), 'A60', f'그 뒤 하나 뜸 {len(f or [])}, 본문 {f and f[0]["text"]}'); break
    if not n_ok: INFO('A60', '3번 모두 늦지 않음: 「상황이 생기지 않음」, 시험으로 판정')
    exact(True)

def c_a56():
    """큰 당겨오기 중 켜기."""
    ready(); far = at_min(7200); t = S('a56'); mk(t, far); wait_booked(t, [far]); sh('am force-stop ' + PKG)
    ent = http('GET', '/rest/v1/entitlements?select=plan', None, tok())[1]; plan = ((ent or [{}])[0] or {}).get('plan') or 'free'
    lists = []
    try:
        http('POST', '/rest/v1/rpc/set_plan', {'p_new_plan': 'pro'}, tok()); n = 0; k = int(time.time()) % 100000
        for q in range(4):
            st, j = http('POST', '/rest/v1/lists', {'name': f'E5C{k}{q}', 'sort_order': 900 + q}, tok(), 'return=representation'); lists.append(j[0]['id'])
        for q in range(12):
            st, j = http('POST', '/rest/v1/tasks', [dict(row_of(f'E5C-bulk-{k}-{q}-{i}'), list_id=lists[q % 4]) for i in range(250)], tok())
            if st in (200, 201): n += 250
            else: step(f'bulk HTTP {st} {str(j)[:100]}')
        a0 = len(alarms()); t0 = time.time(); sh(f'am start -n {PKG}/.MainActivity'); got = until(lambda: any(a[0] == far for a in alarms()), 60, .2); dt = time.time() - t0
        check(a0 == 0 and got, 'A56', f'force-stop 뒤 알람 {a0}, 서버에 {n}행 새로 넣은 상태에서 열기 → 알람이 {dt:.1f}초에 돌아옴, 부하 {load1()}'); time.sleep(40)
    finally:
        clean(); [http('DELETE', f'/rest/v1/lists?id=eq.{l}', None, tok()) for l in lists]
        http('POST', '/rest/v1/rpc/set_plan', {'p_new_plan': plan}, tok()); step(f'요금제 {plan} 로 되돌림')

# ── 화면으로 넣기 ──
def quick_open(text):
    back_home_list(); tap_on('빠른 추가 열기'); time.sleep(1.5); e = edit()
    if e and re.search(r'E5C', e['t']): sh('input keyevent KEYCODE_MOVE_END; input keyevent ' + ' '.join(['67'] * 60)); time.sleep(.5)  # 앞 검사가 남긴 글
    sh(f'input text {text}'); time.sleep(1)
def pick_schedule(day='내일', timed=True, rem=None, rep=None):
    """빠른 추가의 날짜 시트에서 고르고 저장한다."""
    tap_on('날짜'); time.sleep(1.5); tap_on(day); time.sleep(.8)
    if timed: tap_on(lambda n: label(n).startswith('시간 ')); time.sleep(1.2); tap_on('확인'); time.sleep(1)
    if rem and not find(dump(), '알림 ' + rem):  # 시각을 고르면 「정각에」가 이미 켜져 있다 (누르면 꺼진다)
        tap_on(lambda n: label(n).startswith('알림 ')); time.sleep(1.2); tap_on(rem); time.sleep(.4); tap_on('확인'); time.sleep(1)
    if rep: tap_on(lambda n: label(n).startswith('반복 ')); time.sleep(1.2); tap_on(lambda n: label(n).startswith(rep)); time.sleep(1.2)
    line = [label(n) for n in dump() if label(n).startswith(('시간 ', '알림 ', '반복 '))]
    tap_on('저장'); time.sleep(1.2); return line
def fresh_install(apk='debug.apk'):
    """새 설치와 같게: 설치한 뒤 앱 데이터와 권한을 처음 상태로 (pm clear)."""
    o = adb('install', '-r', os.path.join(ART, apk), timeout=300)
    if 'Success' not in o: raise Env('설치 실패')
    sh('pm clear ' + PKG); sh(f'appops reset {PKG}'); sh(f'pm clear-permission-flags {PKG} android.permission.POST_NOTIFICATIONS user-set user-fixed'); notify(False)
    start(); login(); back_home_list()
def edit(): return find(dump(), lambda n: n['cls'] == 'EditText')
def quick_edit():
    """빠른 추가 칸. 닫혀 있으면 연다."""
    e = edit()
    if not e: tap_on('빠른 추가 열기'); time.sleep(1.5); e = edit()
    return e
def close_quick():
    for _ in range(3):
        if wait('메뉴 열기', 1): return
        sh('input keyevent 4'); time.sleep(.8)

ASK = '정확한 시각에 알림을 받으려면 「알람 및 리마인더」 권한이 필요합니다.'
LATE = '정확한 알람이 꺼져 있어 알림이 늦게 울릴 수 있습니다.'
OFF = '알림이 꺼져 있습니다. 기기 설정에서 켜 주세요.'
def perm(btn, limit=10): return wait(lambda n: 'permissioncontroller' in n['pkg'] and n['t'].replace(' ', '') == btn, limit)
def c_a33():
    """새 설치: 첫 알림 저장 → 시스템 권한 창 → 정확한 알람 안내. 갈래: 허용+나중에 / 거부 / 허용+설정 열기."""
    if os.environ.get('E5C_ONLY_SETTINGS'): fresh_install(); return a33_settings()
    fresh_install(); t = S('p1'); quick_open(t); ln = pick_schedule(rem='정각에'); q0 = perm('허용', 0)
    tap_on('할 일 추가'); w = perm('허용'); shot('a33-perm')
    check(w and not q0, 'A33', f'새 설치의 첫 알림 저장({ln}) 뒤에만 시스템 알림 권한 창: 저장 앞 {bool(q0)}, 뒤 {bool(w)}')
    if w: tap(w)
    a = seen_text(ASK, 10); ns = dump(); b1, b2 = find(ns, '설정 열기'), find(ns, '나중에'); shot('a33-ask')
    check(a and b1 and b2, 'A33', f'이어서 정확한 알람 안내 {a}, 「설정 열기」 {bool(b1)}, 「나중에」 {bool(b2)}')
    if b2: tap(b2)
    l = seen_text(LATE, 4); shot('a33-late'); r = until(lambda: by_title(t), 20); time.sleep(1); al = alarms()
    check(l and r and r[0]['reminders'] == ['TRIGGER:PT0S'] and al and all(x[1] not in ('0', None) for x in al), 'A33', f'「나중에」 → 늦음 안내 {l}, 저장 {r and r[0]["reminders"]}, 부정확 알람(시점, 창) {al}')
    close_quick(); time.sleep(4); t2 = S('p2'); quick_open(t2); pick_schedule(rem='정각에'); tap_on('할 일 추가'); again = seen_text('정확한', 5); g = wait('나중에', 1)
    check(not again and not g and until(lambda: by_title(t2), 20), 'A33', f'둘째 저장: 안내 다시 뜸 {again}, 창 {bool(g)}')
    close_quick(); clean()
    fresh_install(); t = S('p3'); quick_open(t); pick_schedule(rem='정각에'); tap_on('할 일 추가'); w = perm('허용안함')
    if w: tap(w)
    m = seen_text(OFF, 8); shot('a33-deny'); r = until(lambda: by_title(t), 20)
    check(w and m and r and r[0]['reminders'] and pidof(), 'A33', f'권한 거부: 안내 {m}, 저장 {bool(r)}, 앱 살아 있음 {bool(pidof())}, 예약 {len(pend_of(t))}')
    a33_settings()
def a33_settings():
    close_quick(); notify(True); start(); t = S('p4'); quick_open(t); pick_schedule(rem='정각에'); tap_on('할 일 추가'); tap_on('설정 열기', 12); time.sleep(3)
    f = sh('dumpsys activity activities | grep -m1 topResumedActivity'); shot('a33-settings')
    check('settings' in f.lower(), 'A33', f'「설정 열기」 → 시스템 화면 {f.strip()[-70:]}')
    sw = find(dump(), lambda n: label(n) == '알람 및 리마인더 설정 허용')
    if sw: tap(sw); time.sleep(1); shot('a33-settings-on')
    sh('input keyevent 4'); time.sleep(2); ok = until(lambda: any(x[1] == '0' for x in alarms()), 20); late = seen_text(LATE, 1)
    check(sw and ok and not late, 'A33', f'허용하고 돌아오면 정확한 알람(창 0)으로 다시 예약 {bool(ok)}, 늦음 안내 {late}')

def channel_screen():
    sh(f'am start -a android.settings.CHANNEL_NOTIFICATION_SETTINGS --es android.provider.extra.APP_PACKAGE {PKG} --es android.provider.extra.CHANNEL_ID task_reminder'); time.sleep(3)
    return find(dump(), lambda n: n['cls'] == 'Switch')
def c_a62():
    ready(); sw = channel_screen(); shot('a62-channel')
    if not sw: raise Env('채널 설정 화면의 스위치를 못 찾음')
    tap(sw); time.sleep(1.5); i = re.search(r"mId='task_reminder'.*?mImportance=(\w+)", sh('dumpsys notification --noredact')); start()
    try:
        t = S('ch'); quick_open(t); pick_schedule(rem='정각에'); tap_on('할 일 추가'); m = seen_text(OFF, 8); shot('a62'); r = until(lambda: by_title(t), 20)
        check(m and r and until(lambda: len(pend_of(t)) == 1, 10) and alarms(), 'A62', f'채널만 끔(중요도 {i and i[1]}): 안내 {m}, 저장 {bool(r)}, 예약 {len(pend_of(t))}')
    finally:
        close_quick(); sw = channel_screen()
        if sw and not sw['ck']: tap(sw); time.sleep(1)
        start()

def lines(): return [label(n) for n in dump() if label(n).startswith(('시간 ', '알림 ', '반복 '))]
def c_a64():
    ready(); t = S('d'); quick_open(t); ln = pick_schedule(rem='정각에', rep='매일'); ok = kill_bg(); start(); e = quick_edit(); shot('a64-back')
    tap_on('날짜'); time.sleep(1.2); l2 = lines(); tap_on('닫기'); time.sleep(3); shot('a64-sent0'); g = bool(e and t in e['t'] + e['d'])
    check(ok and g and l2 == ln, 'A64', f'글을 친 뒤 일정 → 뒤로 → am kill {ok} → 다시 열기: 글 {g}, 일정 {ln} → {l2}')
    tap_on('할 일 추가'); time.sleep(1); shot('a64-sent1'); r = until(lambda: by_title(t), 25); n = until(lambda: len(pend_of(t)) == 3, 15); rr = r[0] if r else {}
    check(r and len(r) == 1 and rr['reminders'] == ['TRIGGER:PT0S'] and rr['start_local'] and not rr['is_all_day'] and rr['repeat_rule'] and n, 'A64', f'그대로 보냄: 서버 {len(r or [])}행 {rr.get("start_local")}·{rr.get("reminders")}·{rr.get("repeat_rule")}, 예약 {len(pend_of(t))}(매일이라 3)')
    close_quick(); t = S('d1'); quick_open(t); pick_schedule(rem='정각에'); kill_bg(); start(); quick_edit(); tap_on('할 일 추가')
    r = until(lambda: by_title(t), 25); time.sleep(2); check(r and len(r) == 1 and len(pend_of(t)) == 1, 'A64', f'반복 없음: 서버 {len(r or [])}행, 예약 {len(pend_of(t))}')
    kill_bg(); start(); e = quick_edit(); check(e and 'E5C' not in e['t'], 'A65', f'보낸 뒤 죽었다 다시 열면 칸이 빔 {e and e["t"]!r}, 서버 {len(by_title(t))}행')

OLD = os.path.join(ROOT, 'harness/checks/artifacts/g1-fix/v3-1f6479d-debug.apk')
def dbq(q):
    import io, sqlite3, tarfile, tempfile
    data = adb('exec-out', 'run-as', PKG, 'sh', '-c', f'cd app_flutter && tar cf - todo_{UID}.sqlite*', binary=True)
    with tempfile.TemporaryDirectory() as d:
        with tarfile.open(fileobj=io.BytesIO(data)) as tf: tf.extractall(d, filter='data')
        return sqlite3.connect(os.path.join(d, f'todo_{UID}.sqlite')).execute(q).fetchall()
def c_a66():
    """앞 판(스키마 2) 위에 adb install -r. 할 일·보낼 것(오프라인에서 만든 것)·적어 둔 저장 전 글이 남아야 한다."""
    if 'Success' not in adb('install', '-r', OLD, timeout=300): raise Env('앞 판 설치 실패')
    sh('pm clear ' + PKG); start(); login(); back_home_list(); far = at_min(7200); a = S('old'); mk(a, far); wait(lambda n: a in label(n), 20)
    airplane(True); time.sleep(3); b = S('queued'); quick_open(b); tap_on('할 일 추가'); time.sleep(2); c = S('draft'); sh(f'input text {c}'); time.sleep(2); home(); time.sleep(2)
    V = "PRAGMA user_version"; N = "SELECT count(*) FROM sqlite_master WHERE name='device_values'"; v0, q0 = dbq(V), dbq(N)
    kill_bg(); o = adb('install', '-r', os.path.join(ART, 'debug.apk'), timeout=300); start(); time.sleep(3); e = quick_edit(); d = bool(e and c in e['t'] + e['d']); shot('a66')
    close_quick(); ns = dump(); la, lb = [bool(find(ns, lambda n, x=x: x in label(n))) for x in (a, b)]
    home(); v1, q1 = dbq(V), dbq(N); off = by_title(b); airplane(False); start(); s = until(lambda: by_title(b), 60)
    check('Success' in o and v0 == [(2,)] and v1 == [(3,)] and q0 == [(0,)] and q1 == [(1,)] and la and lb and d and not off and s and len(s) == 1, 'A66', f'스키마 {v0}→{v1}, 새 표 {q0}→{q1}, 할 일 {la}, 보낼 것 {lb}(그때 서버 {len(off)}행) → 복구 뒤 서버 {len(s or [])}행, 적어 둔 글 {d}')
    exact(True); notify(True); start(); check(until(lambda: any(x[0] == far for x in alarms()), 20), 'A66', '이어받은 할 일의 알림이 예약됨')

def c_a34bg():
    """앱이 뒤(프로세스 없음)일 때 다른 기기가 시각을 바꿈 → 당겨오기 주기 작업 뒤 예약이 바뀜."""
    ready(); t = S('a34bg'); far = at_min(7200); r = mk(t, far); wait_booked(t, [far]); kill_bg(); new = far + 3600000; patch(r['id'], {'start_local': local(new)})
    t0 = time.time(); ok = False
    while time.time() - t0 < 1080:
        fire_jobs('net'); time.sleep(12)
        if [p['p'].get('at') for p in pend_of(t)] == [new]: ok = True; break
        time.sleep(45)
    al = [a[0] for a in alarms()]; act = PKG in sh('dumpsys activity activities | grep -m1 topResumedActivity')
    check(ok and new in al and far not in al and not act, 'A34', f'앱을 열지 않고 당겨오기 주기 작업만({int(time.time() - t0)}초): 예약이 새 시각으로 {ok}, 알람에도 {new in al}, 옛 시각 남음 {far in al}, 부하 {load1()}')
def c_notice():
    """안내가 눈에 보이는지: 저장을 누른 뒤 빠르게 여러 장 찍는다 (안내는 1.8초)."""
    ready(); notify(False); start(); quick_open(S('nt')); pick_schedule(rem='정각에'); tap_on('할 일 추가'); n = perm('허용안함')
    if not n: raise Env('권한 창이 안 뜸')
    sh(f"input tap {n['x']} {n['y']}; for i in 1 2 3 4 5; do screencap -p /data/local/tmp/e5c$i.png; done")
    for i in range(1, 6): adb('pull', f'/data/local/tmp/e5c{i}.png', os.path.join(ART, f'dev-notice{i}.png')); sh(f'rm /data/local/tmp/e5c{i}.png')
    notify(True); INFO('A33', '안내 그림 dev-notice1~5.png')

def al_has(at): return at in [a[0] for a in alarms()]
def install(apk):
    if 'Success' not in adb('install', '-r', os.path.join(ART, apk), timeout=300): raise Env('설치 실패')
def c_a54on():
    """온라인 로그아웃 (a54 의 둘째 반쪽. 머리 위 알림이 「메뉴 열기」를 덮으므로 사라진 뒤 누른다)."""
    ready(); t = S('a54'); at = at_min(45); far = at_min(7200); mk(t, at); mk(S('a54far'), far); wait_booked(t, [at]); fired(t, at); n0 = len(shown(t)); al0 = len(alarms()); jb = len(jobs()); time.sleep(10)
    back_home_list(); tap_on('메뉴 열기'); time.sleep(1); tap_on(lambda n: label(n).split('\n')[0] in ('설정', '설정 열기')); time.sleep(1); n = None
    for _ in range(4):
        n = find(dump(), lambda n: label(n).split('\n')[0] == '로그아웃')
        if n: break
        sh('input swipe 540 1700 540 700 300'); time.sleep(1)
    tap(n); lo = wait('이메일로 로그인', 30); z = until(lambda: not pending() and not alarms() and not notifs(), 10); j = jobs()
    check(lo and z and not j and n0 == 1, 'A36', f'온라인 로그아웃: 앞 떠 있는 것 {n0}·알람 {al0}·작업 {jb} → 로그인 화면 {bool(lo)}, 대기 {len(pending())}·알람 {len(alarms())}·알림 {len(notifs())}·작업 {len(j)}')
    login(); check(until(lambda: al_has(far), 40), 'A36', '다시 로그인 → 앞으로의 예약 다시 걸림')
def c_a32rel():
    """배포 빌드에서 한 번: 밀어 닫은 뒤 울림, 누르면 상세."""
    install('release.apk'); ready(); t = S('rel'); at = at_min(75); mk(t, at); b = until(lambda: al_has(at), 30); swipe_away(); n, lag, early = fired(t, at)
    check(b and n and not early and 0 <= lag <= 60000 and n['actions'] == ['완료'] and n['text'] in (None, '', 'null'), 'A32', f'[배포 빌드] 예약 {ts(at)} → 뜬 {lag}ms, 단추 {n and n["actions"]}, 부하 {load1()}'); shade(); shot('a32-rel')
    hit = shade_tap(t); d = wait_detail(t); check(hit and d, 'A32', f'[배포 빌드] 누르면 상세 {bool(d)}'); install('debug.apk')
def c_inst():
    ready(); far = at_min(7200); t = S('inst'); mk(t, far); wait_booked(t, [far]); kill_bg(); install('debug.apk'); time.sleep(5); act = PKG in sh('dumpsys activity activities | grep -m1 topResumedActivity')
    check(al_has(far) and not act, 'A52', f'adb install -r 뒤 앱을 열지 않아도 앞으로의 예약이 시스템 알람에 남음 {al_has(far)}')
def reboot():
    """adb reboot → sys.boot_completed=1. (명령 시각, 부팅 시각) 기기 시계 ms."""
    a = now_ms(); adb('reboot'); t0 = time.time(); time.sleep(8)
    while time.time() - t0 < 420:
        try:
            if adb('shell', 'getprop', 'sys.boot_completed', timeout=10).strip() == '1': b = now_ms(); step(f'재부팅 {ts(a)} → boot_completed {ts(b)} ({(b - a) // 1000}초), 부하 {load1()}'); return a, b
        except Exception: pass
        time.sleep(.5)
    raise Env('재부팅 뒤 420초 안에 켜지지 않음')
def boot52(tag, apk):
    install(apk); ready(); p, n, f = S('bp'), S('bn'), S('bf'); at = at_min(45); an = at + 6 * 60000; af = at_min(7200)
    r = mk(p, at); rn = mk(n, an); mk(f, af); b = until(lambda: al_has(at) and al_has(an) and al_has(af), 30); home()
    while now_ms() < at - 6000: time.sleep(.3)
    a, z = reboot(); ok = a < at < z
    if not ok: raise Env(f'알림 시각 {ts(at)} 이 재부팅 {ts(a)}~{ts(z)} 사이가 아님')
    g = until(lambda: shown(p), max(1, 120 - (now_ms() - z) / 1000), 2); lag = now_ms() - z; pid = pidof(); time.sleep(8); x = shown(p)
    check(b and g and len(x) == 1 and x[0]['text'] == MISSED and x[0]['actions'] == ['완료'], 'A52', f'[{tag}] 예약 {ts(at)}, 켜진 뒤 {lag // 1000}초 안에 뜸 {bool(g)}(만든 시각 {g and ts(g[0]["made"])}), {[(q["text"], q["actions"]) for q in x]}, 부하 {load1()}')
    shade(); shot(f'a52-{tag}'); shade(False)
    check(al_has(an) and al_has(af), 'A52', f'[{tag}] 앱을 열지 않고 앞으로의 예약 둘 다 남음 {al_has(an)}·{al_has(af)}')
    m, l2, early = fired(n, an); check(m and not early and 0 <= l2 <= 60000 and m['text'] in (None, '', 'null'), 'A52', f'[{tag}] 켠 뒤의 것(A34 재부팅 부분): 예약 {ts(an)} → {l2}ms, 앱 안 엶'); c0 = x[0]['made'] if x else None
    start(); time.sleep(8); y = shown(p); check(len(y) == 1 and y[0]['made'] == c0 and len(shown(n)) == 1 and al_has(af), 'A52', f'[{tag}] 앱을 연 뒤에도 {len(y)}개·새로 만들지 않음 {bool(y) and y[0]["made"] == c0}, 앞으로의 예약 {al_has(af)}')
    home()
    bs = group_done(p, f'a52{tag}'); ok = bool(bs) and until(lambda: srv(r['id'])['status'] == 'completed', 25); time.sleep(3)
    check(ok and srv(rn['id'])['status'] == 'open' and not shown(p) and len(shown(n)) == 1, 'A53', f'[{tag}] 재부팅이 띄운 「놓친 할일」이 보통 알림과 묶인 채 「완료」: 누름 {bool(bs)}, 놓친 것 {srv(r["id"])["status"]}, 다른 것 {srv(rn["id"])["status"]}')
def c_a52(): boot52('디버그', 'debug.apk')
def c_a52rel(): boot52('배포', 'release.apk')
def c_a61():
    """정확으로 예약 → 권한을 끔(시스템이 정확 알람을 지우고 앱을 끝냄) → 앱을 열지 않고 재부팅."""
    install('debug.apk'); exact(True); ready(); t = S('a61'); far = at_min(7200); mk(t, far); wait_booked(t, [far]); home(); kill_bg(); w0 = [a[1] for a in alarms() if a[0] == far]; exact(False); time.sleep(2); w1 = [a[1] for a in alarms() if a[0] == far]
    if '0' in w1: raise Env('권한이 꺼지지 않음')
    reboot(); g = until(lambda: [a[1] for a in alarms() if a[0] == far], 120, 3); act = PKG in sh('dumpsys activity activities | grep -m1 topResumedActivity')
    check(g and g[0] not in ('0', None) and not act, 'A61', f'정확(창 {w0}) → 권한 끔(창 {w1}) → 재부팅 뒤 앱을 열지 않고: 부정확 예약 창 {g}'); start(); time.sleep(5); g = [a[1] for a in alarms() if a[0] == far]; check(g and g[0] not in ('0', None), 'A61', f'앱을 연 뒤에도 부정확 예약 {g}'); exact(True)

def c_missone():
    """A53 끝부분: 「놓친 할일」 하나만 떠 있을 때(묶이지 않음) 「완료」."""
    ready(); a = S('one'); ta = at_min(70); ra = mk(a, ta); wait_booked(a, [ta]); sh('am force-stop ' + PKG)
    while now_ms() < ta + 17 * 60000: time.sleep(20)
    start(); time.sleep(6); home(); na = shown(a); shade(); shot('missone-before'); hit = shade_tap(a, '완료'); time.sleep(1); shot('missone-after'); u = wait('되돌리기', 10); s = until(lambda: srv(ra['id'])['status'] == 'completed', 25)
    check(len(na) == 1 and na[0]['text'] == MISSED and hit and s and until(lambda: not shown(a), 8), 'A53', f'하나만 떠 있는 「놓친 할일」의 「완료」: 누름 {hit} → 서버 completed {bool(s)}, 안내 덤프에 보임 {bool(u)}, 알림 사라짐 {not shown(a)}')

def group_done(a, tag):
    """묶인 알림 가운데 제목 a 의 「완료」를 누른다. 묶음을 펴고, 제목 바로 아래(260픽셀 안) 단추만 누른다."""
    shade(); time.sleep(1); shot(tag + '-0'); g = find(dump(), lambda n: '펼치기' in (n['t'], n['d'])); tap(g) if g else None; time.sleep(2); shot(tag + '-1'); ns = dump()
    t = find(ns, lambda n: n['t'] == a); near = lambda ns, t: [n for n in ns if n['t'] == '완료' and t and 0 < n['y'] - t['y'] < 260]; bs = near(ns, t)
    if not bs:
        ex = [n for n in ns if '펼치기' in (n['t'], n['d']) and t and abs(n['y'] - t['y']) < 130]; tap(ex[0]) if ex else None; time.sleep(2); shot(tag + '-2'); ns = dump(); t = find(ns, lambda n: n['t'] == a); bs = near(ns, t)
    if bs: tap(bs[0])
    return bs
def c_two():
    """알림 둘이 묶여 있을 때 각각의 「완료」가 그 할 일만 완료한다."""
    ready(); a, b = S('twoA'), S('twoB'); at = at_min(70); ra, rb = mk(a, at), mk(b, at); wait_booked(b, [at]); home(); fired(a, at); time.sleep(4); st = lambda: (srv(ra['id'])['status'], srv(rb['id'])['status'])
    bs = group_done(a, 'two')
    ok = bool(bs) and until(lambda: st()[0] == 'completed', 25); time.sleep(3)
    check(ok and st() == ('completed', 'open') and not shown(a) and len(shown(b)) == 1, 'A46', f'묶인 알림 둘 가운데 A 의 「완료」: 누름 {bool(bs)}, 서버 (A, B) = {st()}, 떠 있는 것 A {len(shown(a))}·B {len(shown(b))}')

ALL = {k[2:]: v for k, v in list(globals().items()) if k.startswith('c_')}
extra = os.path.join(ROOT, 'harness/checks/artifacts/5C-eval/extra.py')
if __name__ == '__main__':
    sys.path.insert(0, ART)
    pre = dict(tz=zone_now()); lc = subprocess.Popen(A + ['logcat', '-v', 'epoch', 'flutter:V', 'AndroidRuntime:V', 'ReminderBoot:V', '*:S'], stdout=open(os.path.join(ART, f'logcat-{int(time.time())}.log'), 'w'))
    LCF = lc
    try:
        tok()
        if os.path.exists(extra): exec(compile(open(extra, encoding='utf-8').read(), extra, 'exec')); ALL.update({k[2:]: v for k, v in list(globals().items()) if k.startswith('c_')})
        for c in CASES:
            step(f'==== {c} 부하 {load1()}');
            try: ALL[c]()
            except Env as e: check(False, c, f'환경: {e} (확인 불가)')
            except Exception as e: step(traceback.format_exc()); check(False, c, f'검사 멈춤 {type(e).__name__}: {str(e)[:400]} [{shot("stop-" + c)}]')
            finally:
                shade(False)
                try: clean()
                except Exception as e: INFO('정리', f'실패 {e}')
    finally:
        restore(); lc.terminate()
    sys.exit(1 if failed else 0)
