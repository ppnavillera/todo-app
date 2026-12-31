#!/usr/bin/env bash
# 스프린트 3B 안드로이드 검사 (평가자 작성). 계약 harness/contracts/sprint-3B.md B12~B15 (sync-contract §1.2 SC-A1~A3,
# ITEM-107·108)와 「환경 확인과 중단 조건」 E0~E8, 「시각과 로그 수집 규칙」.
# - 에뮬레이터가 필요하므로 SPRINT3B_ANDROID=1 일 때만 돈다(그 밖에는 SKIP 한 줄 + exit 0 — SKIP 은 통과 근거가 아니다).
#   run-all.sh 와 함께 돌리지 않는다(같은 계정이 웹 E2E 와 겹침, 계약 P6).
# - B18(통합 테스트)을 먼저 돌린 뒤에 돈다: 계정 값 없는 일반 디버그 apk(app/build/…/app-debug.apk)를 `adb install -r` 로 올리고
#   앱 데이터를 지운 뒤, 로그인은 사람이 쓴 harness/checks/android-login.sh 로만 한다(2026-11-30 사람 결정 1). 계정 값을 기기에 직접 치지 않는다.
# - 판정은 평가자의 adb 조작: uiautomator content-desc 로 찾아 input tap/text, 비행기 모드(cmd connectivity), 기기 안 nc(호스트 이름),
#   run-as 로 로컬 DB 파일(저널·-wal·-shm 이 있으면 함께) 복사, logcat(-v epoch, 처음부터 끝까지 백그라운드 수집).
#   서버 확인은 사용자 토큰 REST(service role 키 없음). 시각은 모두 기기 시계(date +%s%3N).
# - 값(토큰·계정·호스트 이름)을 출력하지 않는다. 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6(p_skip_trash)로 지운다.
# - 시간 제한을 넘으면 FAIL 이고 다시 돌리지 않는다(계약 「시각과 로그 수집 규칙」). 걸린 시간과 logcat 은 artifacts 에 남긴다.
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 환경 확인(E0~E7)이 어긋나면 `FAIL E# … (확인 불가)` 를 찍고 종료 코드 2.
# 3C 검수 4회차(2026-12-06, criteria.md §1 「안드로이드 시간 기준의 환경 탓 판정」, 3C 계약 E11) — 판정 기준·한계값은 그대로다:
# - T0 는 전과 같이 「비행기 모드를 끈 뒤 기기 안 연결 확인(nc, 호스트 이름)이 처음 성공한 시도의 시작 시각」이다(= 기기 네트워크가 실제로
#   연결된 시각). 해제 → T0 시간은 PASS·FAIL 줄 모두에 적는다.
# - 네트워크 전환 기록: logcat 을 하나 더 받는다(ConnectivityService·UpstreamNetworkMonitor·JobService 만, 모든 등급 →
#   artifacts/sprint-3B-android-<RUN>-net.log). 금지 패턴 판정(B15)의 파일은 그대로다. 「전환」으로 세는 줄: onNetworkChanged,
#   Switching to new default network, NetReassign 의 「X → Y」(X 가 null 이 아닌 것; null → X 는 다시 연결 그 자체라 T0 직전에 난다),
#   New/Lost default Internet network, Setting inactive, 연결 상태 going from … to CONNECTED/DISCONNECTED, Adding/Removing iface.
# - 측정 구간은 시작점 ~ 시작점+한계(도착 시각이 아니라 한계까지): B12 = 두 번째 저장 ~ +3000, B13·B13(보류 없음)·B14 = T0 ~ T0+5000.
# - 한계를 넘어도 STEP_LIMIT(20000ms)까지 계속 지켜본다(늦게 온 것과 아예 안 온 것을 가르려고). 아예 안 오면 동작 실패(E11 면제 없음).
#   늦게 왔고 구간에 전환 기록이 있으면 `FAIL <기준#> … (확인 불가 E11 …)`, 없으면 시간 실패다.
# - 종료 코드: 앱 쪽 FAIL 이 있으면 1, E11 확인 불가만 있으면 3, 모두 PASS 면 0. E11 이면 평가자가 다시 돌린다(같은 문제 2회 연속이면 멈춤, H5).
# 4회차 2단계 준비(2026-12-07): 파일 이름은 artifacts/sprint-3B-android-<RUN>-* (RUN = SPRINT3B_RUN, 없으면 시작 시각) — 이전 실행을 덮어쓰지 않는다.
# 끝에서 모든 측정 구간의 전환 기록을 구간이 끝난 뒤 다시 세어 `INFO E11-구간 …` 으로 낸다(PASS 줄의 값은 판정 시점까지라 덜 셀 수 있음).
# 해석 바꾸기(사람 답 대기, 평가 4회차 확인 필요 1·2): E11_COUNT_ONNETWORKCHANGED=1(기본)/0, E11_VOID_PASS=0(기본)/1 — sprint-3C-android.sh 와 같다.
set -uo pipefail

if [ "${SPRINT3B_ANDROID:-0}" != 1 ]; then
  echo "SKIP B12~B15 안드로이드 기준 — SPRINT3B_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }

# SPRINT3B_APK: 다른 경로의 계정 값 없는 일반 디버그 apk(예: 기기에 깔린 것을 받아 둔 것). 2회차 이어서 — 호스트 정리로 app/build 가 지워졌고
# 다시 빌드하면 E1(10Gi) 아래로 내려가서, 기기의 apk 를 받아 수정 코드가 들었는지·계정 값 0 을 확인한 뒤 그것을 쓴다(평가 파일에 기록).
APK="${SPRINT3B_APK:-$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk}"
[ -f "$APK" ] || { echo "FAIL E2 일반 디버그 apk 가 없음 — flutter build apk --debug --dart-define-from-file=.env.test 먼저 (확인 불가)"; exit 2; }

SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" \
SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
python3 -I - "$ROOT" "$ART" "$APK" "${ANDROID_SERIAL:-emulator-5554}" <<'PY'
import base64, html, io, json, os, re, shutil, signal, sqlite3, subprocess, sys, tarfile, tempfile, time, urllib.request, urllib.error

ROOT, ART, APK, SERIAL = sys.argv[1:5]
PKG = 'io.github.ppnavillera.halilapp'
A = ['adb', '-s', SERIAL]
URL, ANON = os.environ['SUPA_URL'].rstrip('/'), os.environ['SUPA_ANON']
HOST = re.sub(r'^https://([^/]+).*$', r'\1', URL)
EMAIL, PASSWORD = os.environ['U_EMAIL'], os.environ['U_PASSWORD']
for k in ('SUPA_URL', 'SUPA_ANON', 'U_EMAIL', 'U_PASSWORD'):
    os.environ.pop(k, None)  # 자식 프로세스(adb 등)에 넘기지 않는다
SIGNAL_LIMIT = int(os.environ.get('SYNC_SIGNAL_LIMIT_MS', 5000))
PULL_LIMIT = int(os.environ.get('SYNC_PULL_LIMIT_MS', 5000))
LOCAL_LIMIT = 3000
OBS_CAP = int(os.environ.get('STEP_LIMIT', 20000))   # 4회차: 한계를 넘긴 뒤에도 이만큼(시작점 기준)까지 지켜본다
STAMP = str(int(time.time() * 1000))
RUN = re.sub(r'[^\w.-]', '_', os.environ.get('SPRINT3B_RUN') or time.strftime('%Y%m%d-%H%M%S'))
PFX = f'sprint-3B-android-{RUN}'   # 4회차: 실행마다 다른 이름(덮어쓰기 막기)
for _suf in ('-steps.log', '-logcat.log', '-net.log'):
    if os.path.exists(os.path.join(ART, PFX + _suf)):
        print(f'FAIL E0 {PFX}{_suf} 가 이미 있음 — SPRINT3B_RUN 을 바꿔서 다시 (덮어쓰지 않음, 확인 불가)'); sys.exit(2)
STEPS = open(os.path.join(ART, f'{PFX}-steps.log'), 'w', encoding='utf-8')
LOGCAT_FILE = os.path.join(ART, f'{PFX}-logcat.log')
NET_FILE = os.path.join(ART, f'{PFX}-net.log')
COUNT_ONC = os.environ.get('E11_COUNT_ONNETWORKCHANGED', '1') == '1'
VOID_PASS = os.environ.get('E11_VOID_PASS', '0') == '1'
WINDOWS = []   # (이름, 시작점, 한계) — 끝에서 다시 센다
TMP = tempfile.mkdtemp(prefix='s3b-android-')
failed = False
e11 = False
results = []

def out(line):
    print(line, flush=True)
    STEPS.write(line + '\n'); STEPS.flush()
def step(msg):
    STEPS.write(f'[{dev_ms_safe()}] {msg}\n'); STEPS.flush()
def PASS(cid, msg): out(f'PASS {cid} {msg}')
def FAIL(cid, msg):
    global failed
    failed = True
    out(f'FAIL {cid} {msg}')
def FAIL_E11(cid, msg):
    """시간 기준만 넘었고 측정 구간에 기기 네트워크 전환 기록이 있다 → 확인 불가(E11). 실패 횟수에 세지 않는다."""
    global e11
    e11 = True
    out(f'FAIL {cid} {msg}')
class EnvStop(Exception):
    pass

def run(args, inp=None, timeout=120, binary=False):
    r = subprocess.run(args, input=inp, capture_output=True, timeout=timeout)
    return r.returncode, (r.stdout if binary else r.stdout.decode('utf-8', 'replace')), r.stderr.decode('utf-8', 'replace')
def adb(*args, inp=None, timeout=120, binary=False):
    return run(A + list(args), inp=inp, timeout=timeout, binary=binary)
def dev_ms():
    rc, o, _ = adb('shell', 'date', '+%s%3N', timeout=20)
    return int(o.strip())
def dev_ms_safe():
    try: return dev_ms()
    except Exception: return -1

# ── 사용자 토큰 REST ──────────────────────────────────────────────────────────────────────────────
def http(method, path, body=None, token=None, headers=None):
    h = {'apikey': ANON, 'Content-Type': 'application/json'}
    if token: h['Authorization'] = f'Bearer {token}'
    h.update(headers or {})
    req = urllib.request.Request(f'{URL}{path}', data=None if body is None else json.dumps(body).encode(), method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            t = r.read().decode() ; return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        return e.code, None
TOKEN = None
def rest(method, path, body=None, prefer=None):
    return http(method, f'/rest/v1/{path}', body, TOKEN, {'Prefer': prefer} if prefer else None)
def server_task(tid):
    st, j = rest('GET', f'tasks?select=id,title,version,deleted_at&id=eq.{tid}')
    return j[0] if st == 200 and j else None
def purge(ids):
    if ids: rest('POST', 'rpc/purge_tasks', {'p_task_ids': list(ids), 'p_skip_trash': True})

# ── 기기 화면 (uiautomator) ─────────────────────────────────────────────────────────────────────
NODE_RE = re.compile(r'<node [^>]*>')
def dump(limit_s=30):
    """노드 목록 [(class, desc, text, cx, cy)] 과 걸린 ms. `null root node` 등은 limit_s 안에서 다시 시도."""
    t0 = time.time()
    while True:
        rc, o, e = adb('shell', 'uiautomator', 'dump', '/sdcard/s3b-ui.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            rc2, xml, _ = adb('exec-out', 'cat', '/sdcard/s3b-ui.xml', timeout=30)
            nodes = []
            for m in NODE_RE.finditer(xml):
                n = m.group(0)
                g = lambda k: html.unescape((re.search(k + r'="([^"]*)"', n) or [None, ''])[1])
                b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', g('bounds'))
                if not b: continue
                x1, y1, x2, y2 = map(int, b.groups())
                nodes.append((g('class').split('.')[-1], g('content-desc'), g('text'), (x1 + x2) // 2, (y1 + y2) // 2))
            return nodes, int((time.time() - t0) * 1000)
        if time.time() - t0 > limit_s:
            return None, int((time.time() - t0) * 1000)
        time.sleep(0.5)
def has(nodes, desc): return any(n[1] == desc for n in nodes or [])
def has_prefix(nodes, p): return any(n[1].startswith(p) for n in nodes or [])
def find(nodes, desc):
    for n in nodes or []:
        if n[1] == desc: return n
    return None
def wait_screen(cond, limit_s):
    end = time.time() + limit_s
    while True:
        nodes, _ = dump()
        if nodes is not None and cond(nodes): return nodes
        if time.time() > end: return nodes
        time.sleep(0.3)
def tap(node): adb('shell', 'input', 'tap', str(node[3]), str(node[4]))
def screencap(name):
    # 화면은 증거일 뿐 판정 기준이 아니다: 늦거나 실패하면 기록만 하고 이어 간다(2회차 이어서 — 기기 부하로 30초 넘김).
    try:
        rc, png, _ = adb('exec-out', 'screencap', '-p', binary=True, timeout=30)
    except subprocess.TimeoutExpired:
        step(f'screencap {name} 30초 넘김 — 화면 없이 이어 감')
        return f'(화면 없음: screencap {name} 30초 넘김)'
    p = os.path.join(ART, f'{PFX}-{name}.png')
    open(p, 'wb').write(png)
    return f'harness/checks/artifacts/{PFX}-{name}.png'

# ── 로컬 DB 복사본 (run-as, 저널·-wal·-shm 함께) ────────────────────────────────────────────────────
DBNAME = None
def db_copy():
    """(복사 시작 기기 시각, sqlite 연결). 파일들을 tar 하나로 한 번에 복사한다."""
    t = dev_ms()
    rc, data, _ = adb('exec-out', 'run-as', PKG, 'sh', '-c', f'cd app_flutter && tar cf - {DBNAME}*', binary=True, timeout=60)
    d = tempfile.mkdtemp(dir=TMP)
    with tarfile.open(fileobj=io.BytesIO(data)) as tf:
        names = tf.getnames()
        tf.extractall(d, filter='data')
    con = sqlite3.connect(os.path.join(d, DBNAME))
    return t, con, names
def local_title(con, tid):
    r = con.execute('SELECT title, deleted_at FROM tasks WHERE id = ?', (tid,)).fetchone()
    return r
def queue(con):
    return [(k, json.loads(ids), s) for k, ids, s in con.execute('SELECT kind, row_ids, status FROM write_queue ORDER BY seq')]

# ── 네트워크 ──────────────────────────────────────────────────────────────────────────────────────
def loads():
    # 3C 검수에서 더함: 시간 한계 구간의 시작·끝 load 를 남긴다(3B 3회차 규칙·3C 계약 E9 로 환경 탓을 가리려고). 판정 기준은 그대로다.
    try:
        h = re.search(r'averages?:\s*([\d.]+)', subprocess.run(['uptime'], capture_output=True, text=True).stdout).group(1)
        rc, d, _ = adb('shell', 'cat', '/proc/loadavg', timeout=20)
        return f'load 호스트 {h} 기기 {d.split()[0]}'
    except Exception:
        return 'load ?'
TOGGLES = []   # 평가자가 비행기 모드를 바꾼 기기 시각(명령 직전) — report_windows 가 구간을 그 앞에서 자른다
def airplane(on):
    TOGGLES.append(dev_ms())
    adb('shell', 'cmd', 'connectivity', 'airplane-mode', 'enable' if on else 'disable')
    t = dev_ms()
    step(f'비행기 모드 {"켬" if on else "끔"} {t} {loads()}')
    return t
def reach_once():
    """(시도 시작 기기 시각, 성공 여부). 호스트 이름은 표준 입력으로 넘긴다(출력·인자에 남기지 않음)."""
    rc, o, _ = adb('shell', 'read -r h; t=$(date +%s%3N); nc -z -w 2 "$h" 443 </dev/null >/dev/null 2>&1; echo "$? $t"', inp=HOST.encode(), timeout=30)
    code, t = o.split()
    return int(t), code == '0'
def wait_unreachable(limit_s=20):
    end = time.time() + limit_s
    while time.time() < end:
        t, ok = reach_once()
        if not ok: return t
        time.sleep(0.3)
    return None
def wait_t0(limit_s=90):
    end = time.time() + limit_s
    while time.time() < end:
        t, ok = reach_once()
        if ok: return t
        time.sleep(0.1)
    return None

# ── logcat ───────────────────────────────────────────────────────────────────────────────────────
MARK = '[sync-recovery] recovered'
def markers_between(a_ms, b_ms):
    out_ = []
    for line in open(LOGCAT_FILE, encoding='utf-8', errors='replace'):
        if MARK in line:
            m = re.match(r'\s*(\d+)\.(\d+)', line)
            if m:
                t = int(m.group(1)) * 1000 + int(m.group(2)[:3].ljust(3, '0'))
                if a_ms <= t <= b_ms: out_.append(t)
    return out_
BAD = ['FATAL EXCEPTION', 'Unhandled Exception', 'SQLITE_BUSY', 'database is locked', 'SQLiteDatabaseLockedException',
       f'ANR in {PKG}', 'refresh_token_already_used', 'Invalid Refresh Token']

# ── 4회차: 기기 네트워크 전환 기록 (E11) ──────────────────────────────────────────────────────────────────
NET_PATS = [re.compile(p) for p in (
    r'Switching to new default network',
    r'NetReassign \[[^\]]*\b\d+ : \d+ → \d+',
    r'(New|Lost) default Internet network',
    r'Setting inactive \[',
    r'going from \w+ to (CONNECTED|DISCONNECTED)',
    r'(Adding|Removing) iface',
)] + ([re.compile(r'onNetworkChanged')] if COUNT_ONC else [])   # 확인 필요 1
def net_changes(a_ms, b_ms):
    """[(시각, 줄 요약)] — a_ms ≤ t ≤ b_ms 의 전환 기록. 2단계 준비 때 3C 와 맞춰 B15 파일(*:W, JobServiceContext 줄)도 함께 본다."""
    res = []
    for f in (NET_FILE, LOGCAT_FILE):
        try:
            for line in open(f, encoding='utf-8', errors='replace'):
                if not any(p.search(line) for p in NET_PATS): continue
                m = re.match(r'\s*(\d+)\.(\d+)', line)
                if not m: continue
                t = int(m.group(1)) * 1000 + int(m.group(2)[:3].ljust(3, '0'))
                if a_ms <= t <= b_ms:
                    body = re.sub(r'^\s*\S+\s+\d+\s+\d+\s+\w\s+', '', line.strip())
                    res.append((t, body[:90]))
        except FileNotFoundError:
            pass
    return sorted(set(res))
def net_desc(ch, base):
    if not ch: return '전환 기록 0'
    return f'전환 기록 {len(ch)}줄(첫 {ch[0][0] - base:+d}ms 「{ch[0][1]}」, 시각 {[c[0] - base for c in ch][:8]})'
def timed_judge(cid, arrived_at, base, limit, base_name, extra):
    """시간 기준 판정. arrived_at None → 동작 실패. 한계 안 → None(통과 쪽). 넘었으면 E11 또는 시간 실패를 찍고 True."""
    WINDOWS.append((f'{cid} {base_name}', base, limit))
    if arrived_at is not None and arrived_at - base <= limit:
        if not VOID_PASS: return None
        while dev_ms() < base + limit + 500: time.sleep(0.2)   # 확인 필요 2 의 다른 해석: 구간 끝까지 본 뒤 센다
        ch = net_changes(base, base + limit)
        if not ch: return None
        FAIL_E11(cid, f'{extra} — {base_name}{arrived_at - base:+d}ms(한계 안) (확인 불가 E11, E11_VOID_PASS=1: 구간 [{base_name}, +{limit}] {net_desc(ch, base)})')
        return True
    ch = net_changes(base, base + limit)
    if arrived_at is None:
        FAIL(cid, f'{extra} — {base_name}부터 {OBS_CAP}ms 까지 지켜봤는데 오지 않음(동작 실패, E11 면제 없음); 구간 [{base_name}, +{limit}] {net_desc(ch, base)}')
        return True
    if ch:
        FAIL_E11(cid, f'{extra} — {base_name}{arrived_at - base:+d}ms(한계 {limit}) (확인 불가 E11: 구간 [{base_name}, +{limit}] {net_desc(ch, base)})')
    else:
        FAIL(cid, f'{extra} — {base_name}{arrived_at - base:+d}ms(한계 {limit}), 구간 [{base_name}, +{limit}] 전환 기록 0 → 시간 실패')
    return True

def report_windows():
    """4회차(확인 필요 3): 모든 측정 구간의 전환 기록을 구간이 끝난 뒤 다시 센다(기록, 판정은 바꾸지 않는다)."""
    time.sleep(1)
    for label, base, limit in WINDOWS:
        cut = min([t for t in TOGGLES if t > base] + [base + limit])   # 평가자 자신의 비행기 모드 조작 뒤는 빼고 센다
        if cut < base + limit: label = f'{label}(평가자 비행기 모드 조작 {cut - base:+d}ms 에서 자름)'
        out(f'INFO E11-구간 {label} 구간 [{base}, +{limit}] {net_desc(net_changes(base, cut), base)} (onNetworkChanged 셈 {COUNT_ONC}, 한계 안 결과도 E11 {VOID_PASS})')

logcat = None
netcat = None
created = []
def redact_artifacts():
    # 4A-1 검수 2회차: 에뮬레이터에 깔린 다른 앱(원본 앱)의 로그·창 이름이 logcat 에 섞이면 sweep 에 걸린다.
    # 이 실행이 만든 글 파일에서 sweep 과 같은 기준(harness/tools/replica/brand.json 의 avoid·domains)의 글자를 「<다른 앱>」으로 바꾼다.
    # 찾는 이름은 이 스크립트에 적지 않고 출력하지 않는다. brand.json 이 없으면 아무것도 하지 않는다(sweep 도 건너뛴다).
    try:
        STEPS.flush()
        brand = json.load(open(os.path.join(ROOT, 'harness/tools/replica/brand.json'), encoding='utf-8'))
        words = [str(w) for w in (brand.get('avoid') or []) + (brand.get('domains') or []) if str(w).strip()]
        if not words: return
        pat = re.compile('|'.join(re.escape(w) for w in sorted(words, key=len, reverse=True)), re.I)
        n = 0
        for name in os.listdir(ART):
            if not name.startswith(PFX) or not name.endswith(('.log', '.txt', '.xml')): continue
            path = os.path.join(ART, name)
            text = open(path, encoding='utf-8', errors='replace').read()
            new, k = pat.subn('<다른 앱>', text)
            if k:
                open(path, 'w', encoding='utf-8').write(new); n += k
        if n: print(f'INFO REDACT 이 실행의 산출물에서 다른 앱 이름 {n}곳을 「<다른 앱>」으로 바꿈 (sweep 기준, 이름은 출력하지 않음)')
    except FileNotFoundError:
        return
    except Exception as ex:
        print(f'INFO REDACT 실패: {type(ex).__name__} (sweep 으로 확인할 것)')

def cleanup():
    try: adb('shell', 'cmd', 'connectivity', 'airplane-mode', 'disable', timeout=30)
    except Exception: pass
    for p in (logcat, netcat):
        if p and p.poll() is None:
            p.send_signal(signal.SIGTERM)
            try: p.wait(5)
            except Exception: p.kill()
    try:
        if TOKEN: purge(created)
    except Exception: pass
    shutil.rmtree(TMP, ignore_errors=True)
    try: adb('shell', 'rm', '-f', '/sdcard/s3b-ui.xml', timeout=20)
    except Exception: pass
    redact_artifacts()

try:
    # ═════ E0~E3 ═════════════════════════════════════════════════════════════════════════════════
    st, _ = http('GET', '/auth/v1/health')
    if st != 200: FAIL('E0', f'검사용 프로젝트 health HTTP {st} (확인 불가)'); raise EnvStop
    PASS('E0', 'health 200')
    free_gi = shutil.disk_usage(ROOT).free / 2**30
    if free_gi < 10: FAIL('E1', f'호스트 여유 {free_gi:.1f}Gi < 10Gi (확인 불가)'); raise EnvStop
    PASS('E1', f'호스트 여유 {free_gi:.1f}Gi')
    rc, o, _ = adb('get-state', timeout=20)
    rc2, boot, _ = adb('shell', 'getprop', 'sys.boot_completed', timeout=20)
    if o.strip() != 'device' or boot.strip() != '1': FAIL('E2', f'에뮬레이터 상태 {o.strip()} boot {boot.strip()} (확인 불가)'); raise EnvStop
    PASS('E2', f'{SERIAL} device, boot_completed 1')
    rc, o, _ = adb('shell', 'df', '/data', timeout=20)
    avail_kb = int(o.strip().splitlines()[-1].split()[3])
    if avail_kb < 1.5 * 1024 * 1024: FAIL('E3', f'/data 여유 {avail_kb/1024/1024:.2f}GB < 1.5GB (확인 불가)'); raise EnvStop
    PASS('E3', f'/data 여유 {avail_kb/1024/1024:.2f}GB')

    # ═════ 설치·데이터 지우기·E4 자판·로그인(E7) ══════════════════════════════════════════════════
    rc, o, e = adb('install', '-r', APK, timeout=300)
    step(f'install -r rc {rc} {o.strip()[-40:]}')
    if rc != 0 or 'Success' not in o: FAIL('E2', f'adb install -r 실패 (확인 불가)'); raise EnvStop
    adb('shell', 'pm', 'clear', PKG)
    adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
    # 4A-1 검수에서 갱신(계약 4A-1 10.1): 첫 화면은 「이메일로 로그인」 단추뿐이다. 눌러서 이메일 화면(EditText 1)으로 간 뒤 자판을 확인한다.
    nodes = wait_screen(lambda n: has(n, '이메일로 로그인'), 90)
    if not has(nodes, '이메일로 로그인'): FAIL('E4', '데이터를 지운 뒤 첫 화면(「이메일로 로그인」)이 90초 안에 안 뜸 (확인 불가)'); raise EnvStop
    tap([n for n in nodes if n[1] == '이메일로 로그인'][0])
    nodes = wait_screen(lambda n: any(x[0] == 'EditText' for x in n), 30)
    edits = [n for n in nodes or [] if n[0] == 'EditText']
    if not edits: FAIL('E4', '「이메일로 로그인」 뒤 이메일 칸(EditText)이 안 뜸 (확인 불가)'); raise EnvStop
    tap(edits[0]); time.sleep(0.7)
    adb('shell', 'input', 'text', 'abc')
    nodes, _ = dump()
    e_text = [n[2] for n in nodes or [] if n[0] == 'EditText'][:1]
    if e_text != ['abc']: FAIL('E4', f'이메일 칸에 input text abc → 읽은 값이 abc 가 아님(길이 {len(e_text[0]) if e_text else "-"}) — 자판 확인 (확인 불가)'); raise EnvStop
    PASS('E4', '로그인 이메일 칸(EditText 1)에 input text abc → uiautomator 로 abc 그대로(영어 자판)')
    adb('shell', 'am', 'force-stop', PKG)
    # E4 에서 띄운 자판이 닫힌 뒤에 로그인 스크립트를 부른다(그 스크립트의 hide_keyboard 가 남은 표시를 보고 뒤로 가기를 보내 앱을 내보내지 않게).
    for _ in range(30):
        rc, ime, _ = adb('shell', 'dumpsys', 'input_method', timeout=30)
        if 'mInputShown=true' not in ime: break
        time.sleep(1)
    time.sleep(1)
    lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
    login_line = (lr.stdout.strip().splitlines() or [''])[-1]
    step(f'android-login.sh 종료 {lr.returncode}: {login_line}')
    if lr.returncode != 0: FAIL('E7', f'android-login.sh 종료 {lr.returncode} 「{login_line}」 (확인 불가)'); raise EnvStop
    nodes = wait_screen(lambda n: has(n, '받은편지함 화면'), 90)
    if not has(nodes, '받은편지함 화면'): FAIL('E7', '로그인 뒤 받은편지함 화면이 안 보임 (확인 불가)'); raise EnvStop
    PASS('E7', f'android-login.sh 「{login_line}」, 받은편지함 화면')

    # ═════ logcat 연속 수집 시작 (-c, -G 뒤 백그라운드, -v epoch, flutter:V + 나머지 W 이상) ════════════
    adb('logcat', '-c'); adb('logcat', '-G', '4M')
    logcat = subprocess.Popen(A + ['logcat', '-v', 'epoch', 'flutter:V', '*:W'], stdout=open(LOGCAT_FILE, 'w'), stderr=subprocess.DEVNULL)
    # 4회차: 네트워크 전환 기록만 따로(E11). 바로 위에서 버퍼를 지웠으므로 지금부터다.
    netcat = subprocess.Popen(A + ['logcat', '-v', 'epoch', 'ConnectivityService:V', 'UpstreamNetworkMonitor:V', 'JobService:V', '*:S'],
                              stdout=open(NET_FILE, 'w'), stderr=subprocess.DEVNULL)
    time.sleep(1)

    # ═════ E5 덤프 시간 (앱 안) ═══════════════════════════════════════════════════════════════════
    times, over = [], 0
    for _ in range(3):
        nodes, ms = dump()
        times.append(ms if nodes is not None else None)
        if nodes is None or ms > 10000: over += 1
    if over == 3: FAIL('E5', f'uiautomator dump 연속 3번 10초 초과·실패 {times} (확인 불가)'); raise EnvStop
    PASS('E5', f'앱 안 uiautomator dump {times}ms')

    # ═════ 사용자 토큰·검사 데이터 X·W·Y ══════════════════════════════════════════════════════════
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: FAIL('E7', f'사용자 토큰 HTTP {st} (확인 불가)'); raise EnvStop
    TOKEN, UID = j['access_token'], j['user']['id']
    DBNAME = f'todo_{UID}.sqlite'
    st, stale = rest('GET', 'tasks?select=id&title=like.S3BA-*')
    purge([r['id'] for r in stale or []])
    st, inbox = rest('GET', 'lists?select=id&is_inbox=eq.true')
    INBOX = inbox[0]['id']
    st, live = rest('GET', f'tasks?select=id&list_id=eq.{INBOX}&deleted_at=is.null')
    step(f'받은편지함 삭제 표시 없는 할 일 {len(live or [])}개 (이전 S3BA 행 {len(stale or [])}개 지움)')
    import uuid
    def insert(title):
        tid = str(uuid.uuid4()); created.append(tid)
        st, j = rest('POST', 'tasks', {'id': tid, 'list_id': INBOX, 'title': title}, prefer='return=representation')
        if st not in (200, 201): raise EnvStop(f'REST 넣기 HTTP {st}')
        return j[0]
    X0, W0, Y0 = f'S3BA-x-{STAMP}', f'S3BA-w-{STAMP}', f'S3BA-y-{STAMP}'
    X, W, Y = insert(X0), insert(W0), insert(Y0)
    nodes = wait_screen(lambda n: has(n, X0) and has(n, W0) and has(n, Y0), 60)
    if not (has(nodes, X0) and has(nodes, W0) and has(nodes, Y0)):
        FAIL('E7', f'REST 로 넣은 X·W·Y 가 60초 안에 기기 화면에 안 보임 → {screencap("prep")} (확인 불가)'); raise EnvStop
    # ═════ E8 (기록만) ══════════════════════════════════════════════════════════════════════════
    h0 = int(time.time() * 1000); d = dev_ms(); h1 = int(time.time() * 1000)
    t0 = time.time(); _, con, names = db_copy(); rt = int((time.time() - t0) * 1000)
    out(f'INFO E8 기기−호스트 시계 차 {d - (h0 + h1) // 2}ms(왕복 {h1 - h0}ms), DB 복사 왕복 {rt}ms = 3000ms 의 {rt / 30:.0f}%, 복사한 파일 {names}')
    if local_title(con, X['id']) is None: FAIL('E7', 'X 가 로컬 DB 복사본에 없음 (확인 불가)'); raise EnvStop

    # ═════ E6 비행기 모드가 기기 안 서버 도달을 끊고 잇는가 ═════════════════════════════════════════════
    t, ok = reach_once()
    if not ok: FAIL('E6', '비행기 모드 전인데 기기 안 nc(호스트 이름) 실패 (확인 불가)'); raise EnvStop
    airplane(True)
    tu = wait_unreachable()
    airplane(False)
    tr = wait_t0()
    if tu is None or tr is None: FAIL('E6', f'비행기 모드로 도달이 끊김 {tu is not None} / 다시 이어짐 {tr is not None} (확인 불가)'); raise EnvStop
    PASS('E6', '비행기 모드 전 nc 성공(양성 대조) → 켜면 실패(음성 대조) → 끄면 다시 성공')
    time.sleep(3)

    # ═════ B12 [SC-A1 · ITEM-107] 비행기 모드 편집 ═════════════════════════════════════════════════
    SAVE_NODE_SAVED = []
    # 4B-1 이전(Q101, 평가자 2026-12-13): 행의 `{제목} 수정` 대화상자 대신 「`{제목} 열기` → 상세 제목 칸 → 뒤로가기」.
    # 시각 기준은 「닫는 뒤로가기 직전」(닫으면 예약된 저장이 바로 나간다, H-g). 도우미는 sprint-4B-1-android-lib.sh.
    exec(subprocess.run(['bash', os.path.join(os.path.dirname(os.path.abspath(ART)), 'sprint-4B-1-android-lib.sh'), '--py'], capture_output=True, text=True).stdout, globals())
    def edit(current, new, shot=None, after_back=None):
        return edit_title_via_detail(current, new, shot=shot, after_back=after_back)
    b12 = {}
    try:
        xv0 = server_task(X['id'])
        airplane(True)
        if wait_unreachable() is None: raise AssertionError('비행기 모드인데 기기 안에서 서버에 닿음(무효 검사)')
        X1, X2 = f'{X0}-v1', f'{X0}-v2'
        edit(X0, X1, shot='b12-dialog')
        time.sleep(1.0)
        # 4B-1 2회차(평가자 2026-12-14): 1회차는 close_detail 이 돌아온 뒤(뒤로가기 + 0.8초 + 덤프 약 2초)에야 첫 복사를 해서
        # 앱이 언제 쓰든 약 2.9초 아래를 잴 수 없었다(측정 결함). 시작점(닫는 뒤로가기 직전)·한계(3000)는 그대로 두고,
        # 뒤로가기를 보낸 바로 뒤 화면 확인 전에 로컬 DB 를 폴링한다. 뒤로가기마다·복사마다 원자료를 INFO B12-RAW 로 남긴다.
        POLL = {'copies': []}
        def poll_after_back(k, t_press):
            if 'found' in POLL: return
            while dev_ms() - t_press < OBS_CAP:
                tp, con, _ = db_copy(); te = dev_ms()
                r = local_title(con, X['id'])
                POLL['copies'].append((k, tp, te, (r[0] if r else None) == X2))
                if r and r[0] == X2: POLL['found'] = tp; POLL['found_end'] = te; POLL['found_after_press'] = (k, t_press); return
        t_save2 = edit(X1, X2, after_back=poll_after_back)
        first = POLL.get('found')
        while first is None and dev_ms() - t_save2 < OBS_CAP:   # 4회차: 한계(3000)를 넘어도 늦게 오는지 지켜본다
            tp, con, _ = db_copy()
            r = local_title(con, X['id'])
            if r and r[0] == X2: first = tp; break
        local_ms = None if first is None else first - t_save2
        lc = dict(LAST_CLOSE)
        rel = lambda v: None if v is None else v - t_save2
        out(f'INFO B12-RAW 기준 = 닫는 뒤로가기 직전(t0). 마지막 입력 묶음 보낸 뒤 {rel(lc.get("typed"))}ms, 값 확인 끝 {rel(lc.get("verified"))}ms, '
            f'뒤로가기 {[rel(x) for x in lc.get("presses", [])]}ms(닫은 것 {lc.get("closed_by")}번째), 도우미 반환 {rel(lc.get("returned"))}ms, '
            f'값2 처음 본 복사 시작 {local_ms}ms·끝 {rel(POLL.get("found_end"))}ms(그 복사를 시작한 뒤로가기 {POLL.get("found_after_press", (None,))[0]}번째), '
            f'복사 [(뒤로가기, 시작, 끝, 값2)] {[(k, rel(a), rel(b), f) for k, a, b, f in POLL["copies"]][:12]}')
        nodes = wait_screen(lambda n: has(n, X2), 20)
        on_screen = has(nodes, X2)
        b12_shot = screencap('b12-offline')
        while dev_ms() - t_save2 < SIGNAL_LIMIT: time.sleep(0.2)
        srv = server_task(X['id'])
        b12.update(xv0=xv0, X2=X2)
        # 4회차: 동작 기준((나)(다), 값2 가 아예 안 옴)을 먼저 보고, 그다음 시간 기준(가)를 E11 규칙으로 본다.
        if first is not None and not on_screen:
            FAIL('B12', f'(나) 화면에 값2 가 없음 → {b12_shot}')
        elif srv['title'] != X0 or srv['version'] != xv0['version']:
            FAIL('B12', f'(다) {SIGNAL_LIMIT}ms 뒤 서버 값이 바뀜 (제목 그대로 {srv["title"] == X0}, version {xv0["version"]}→{srv["version"]})')
        elif timed_judge('B12', first, t_save2, LOCAL_LIMIT, '두 번째 저장', f'(가) 두 번째 저장 → 로컬 DB 값2 {local_ms}ms (제한 {LOCAL_LIMIT}) → {b12_shot}'):
            pass
        else:
            PASS('B12', f'비행기 모드(기기 안 도달 불가 확인) → 상세 제목으로 두 번 고침(뒤로가기로 닫음): (가) 두 번째 저장 → 로컬 DB 값2 {local_ms}ms(≤{LOCAL_LIMIT}), (나) 화면에 값2, (다) {SIGNAL_LIMIT}ms 뒤 서버 제목·version({xv0["version"]}) 그대로 [화면 {b12_shot}]')
    except EnvStop:
        raise  # 4A-1 3회차: 기기 입력 누락(환경)은 기준 실패가 아니라 확인 불가로 멈춘다
    except Exception as ex:
        FAIL('B12', f'{str(ex).splitlines()[0]} → {screencap("b12-fail")}')

    # ═════ B13 [SC-A2 · ITEM-107] 복구 (끊긴 동안 웹에서 W 수정) ══════════════════════════════════
    try:
        if 'X2' not in b12: raise AssertionError('B12 가 끝나지 않아 할 수 없음')
        W1 = f'{W0}-web1'
        st, j = rest('PATCH', f'tasks?id=eq.{W["id"]}', {'title': W1}, prefer='return=representation')
        if st != 200 or not j: raise AssertionError(f'REST 로 W 고치기 실패 {st}')
        time.sleep(1)
        t_off = airplane(False)
        T0 = wait_t0()
        if T0 is None: raise AssertionError('비행기 모드를 끈 뒤 90초 안에 서버 도달(nc) 없음')
        deadline = T0 + PULL_LIMIT
        load_a = loads()
        seen, srv_ok, w_ok = [], None, None
        while True:   # 4회차: 한계 뒤에도 T0+OBS_CAP 까지 지켜본다(늦게 옴 / 아예 안 옴 가르기). 값2 뒤 값1 검사는 그동안 계속.
            tp = dev_ms()
            s = server_task(X['id'])
            if not seen or seen[-1] != s['title']: seen.append(s['title'])
            # 4B-1 이전: 상세의 자동 저장은 입력 중에도 저장해 한 번 고칠 때 쓰기가 여러 건(§5.2) → version 은 +2 이상
            if srv_ok is None and s['title'] == b12['X2'] and s['version'] >= b12['xv0']['version'] + 2: srv_ok = tp
            if w_ok is None:
                tc, con, _ = db_copy()
                r = local_title(con, W['id'])
                if r and r[0] == W1: w_ok = tc
            if (srv_ok and w_ok) or tp > T0 + OBS_CAP: break
        load_b = loads()
        # 값2 다음 값1 이 보이면 FAIL
        X1 = f'{X0}-v1'
        regress = b12['X2'] in seen and X1 in seen[seen.index(b12['X2']):]
        nodes = wait_screen(lambda n: has(n, W1), 20)
        marks = markers_between(t_off, T0 + PULL_LIMIT)
        marks_all = markers_between(t_off, T0 + OBS_CAP)
        ch = net_changes(T0, deadline)
        rec = (f'해제→T0 {T0 - t_off}ms, X 서버 {("T0%+dms" % (srv_ok - T0)) if srv_ok else "없음"}, W 로컬 {("T0%+dms" % (w_ok - T0)) if w_ok else "없음"}, '
               f'복구 표지 전부 {[m - T0 for m in marks_all]}(T0 기준), 구간 [T0, +{PULL_LIMIT}] {net_desc(ch, T0)}, 구간 시작 {load_a} / 끝 {load_b}')
        step(f'B13 {load_b} T0 {T0} (끈 뒤 {T0 - t_off}ms), X 서버 {srv_ok}, W 로컬 {w_ok}, 표지 {marks_all}, 전환 {ch}, 서버 제목 순서 {seen}')
        order = '기록: 표지 ' + (f'{marks[0] - T0:+d}ms' if marks else '없음') + (f', W 행 처음 보인 폴링 {w_ok - T0:+d}ms' if w_ok else '')
        if regress:
            FAIL('B13', f'(가) 서버 폴링 중 값2 다음에 값1 이 보임 (동작) — {rec}')
        elif w_ok is not None and not has(nodes, W1):
            FAIL('B13', f'(나) W 의 웹 수정이 화면에 안 보임 (동작) — {rec}')
        elif not marks_all:
            FAIL('B13', f'(다) 비행기 모드를 끈 뒤 ~ T0+{OBS_CAP}ms 사이 logcat 에 「{MARK}」 없음 (동작) → harness/checks/artifacts/{PFX}-logcat.log — {rec}')
        elif timed_judge('B13', srv_ok, T0, PULL_LIMIT, 'T0', f'(가) 서버 X 값2·version+2 (본 순서 {["값1" if t == X1 else "값2" if t == b12["X2"] else "처음" for t in seen]}, 마지막 version {s["version"]}); {rec}'):
            pass
        elif timed_judge('B13', w_ok, T0, PULL_LIMIT, 'T0', f'(나) W 의 웹 수정이 로컬 DB 에; {rec}'):
            pass
        elif not marks:
            ch2 = net_changes(t_off, T0 + PULL_LIMIT)
            (FAIL_E11 if ch2 else FAIL)('B13', f'(다) 끈 뒤 ~ T0+{PULL_LIMIT}ms 사이 「{MARK}」 없음(그 뒤에는 있음)' + (f' (확인 불가 E11: {net_desc(ch2, T0)})' if ch2 else '') + f' — {rec}')
        else:
            PASS('B13', f'끊긴 동안 웹(REST)에서 W 수정 → 비행기 모드 끔, T0(호스트 이름 nc 첫 성공)=끈 뒤 {T0 - t_off}ms: (가) 서버 X = 값2·version +2 (T0{srv_ok - T0:+d}ms, 값2 뒤 값1 없음), (나) W 웹 수정이 로컬 DB 에 (T0{w_ok - T0:+d}ms)·화면에 보임, (다) 복구 표지 {len(marks)}번 ({order}); {rec}')
    except EnvStop:
        raise  # 4A-1 3회차: 기기 입력 누락(환경)은 기준 실패가 아니라 확인 불가로 멈춘다
    except Exception as ex:
        FAIL('B13', f'{str(ex).splitlines()[0]} → {screencap("b13-fail")}')

    # ═════ B13 (보류 쓰기 없는 복구) ════════════════════════════════════════════════════════════════
    try:
        time.sleep(2)
        tc, con, _ = db_copy()
        q = queue(con)
        if q: raise AssertionError(f'시작 전 대기열이 비어 있지 않음 {[(k, s) for k, _, s in q]}')
        airplane(True)
        if wait_unreachable() is None: raise AssertionError('비행기 모드인데 기기 안에서 서버에 닿음(무효 검사)')
        W2 = f'{W0}-web2'
        st, j = rest('PATCH', f'tasks?id=eq.{W["id"]}', {'title': W2}, prefer='return=representation')
        if st != 200 or not j: raise AssertionError(f'REST 로 W 고치기 실패 {st}')
        time.sleep(2)
        tc, con, _ = db_copy()
        if local_title(con, W['id'])[0] == W2: raise AssertionError('끊긴 동안 W 의 웹 수정이 이미 로컬에 들어옴(무효 검사)')
        t_off = airplane(False)
        T0 = wait_t0()
        if T0 is None: raise AssertionError('비행기 모드를 끈 뒤 90초 안에 서버 도달 없음')
        load_a = loads()
        w_ok = None
        while True:
            tc, con, _ = db_copy()
            r = local_title(con, W['id'])
            if r and r[0] == W2: w_ok = tc; break
            if tc > T0 + OBS_CAP: break   # 4회차: 한계 뒤에도 지켜본다
        load_b = loads()
        marks = markers_between(t_off, T0 + PULL_LIMIT)
        marks_all = markers_between(t_off, T0 + OBS_CAP)
        ch = net_changes(T0, T0 + PULL_LIMIT)
        rec = (f'해제→T0 {T0 - t_off}ms, W 로컬 {("T0%+dms" % (w_ok - T0)) if w_ok else "없음"}, 복구 표지 전부 {[m - T0 for m in marks_all]}(T0 기준), '
               f'구간 [T0, +{PULL_LIMIT}] {net_desc(ch, T0)}, 구간 시작 {load_a} / 끝 {load_b}')
        step(f'B13(보류 없음) {load_b} T0 {T0} (끈 뒤 {T0 - t_off}ms), W 로컬 {w_ok}, 표지 {marks_all}, 전환 {ch}')
        nodes = wait_screen(lambda n: has(n, W2), 20)
        if w_ok is not None and not has(nodes, W2): FAIL('B13(보류 없음)', f'W 의 웹 수정이 화면에 안 보임 (동작) — {rec}')
        elif not marks_all: FAIL('B13(보류 없음)', f'(다) 끈 뒤 ~ T0+{OBS_CAP}ms 사이 복구 표지 없음 (동작) → harness/checks/artifacts/{PFX}-logcat.log — {rec}')
        elif timed_judge('B13(보류 없음)', w_ok, T0, PULL_LIMIT, 'T0', f'(나) W 의 웹 수정이 로컬 DB 에; {rec}'): pass
        elif not marks:
            ch2 = net_changes(t_off, T0 + PULL_LIMIT)
            (FAIL_E11 if ch2 else FAIL)('B13(보류 없음)', f'(다) 끈 뒤 ~ T0+{PULL_LIMIT}ms 사이 복구 표지 없음(그 뒤에는 있음)' + (f' (확인 불가 E11: {net_desc(ch2, T0)})' if ch2 else '') + f' — {rec}')
        else:
            PASS('B13(보류 없음)', f'대기열 0 인 채 끊고 웹에서 W 수정(끊긴 동안 로컬에 없음 확인) → 끔, T0=끈 뒤 {T0 - t_off}ms: (나) 로컬 DB 에 T0{w_ok - T0:+d}ms·화면에 보임, (다) 복구 표지 {len(marks)}번 (표지 T0{marks[0] - T0:+d}ms, 기록만); {rec}')
    except EnvStop:
        raise  # 4A-1 3회차: 기기 입력 누락(환경)은 기준 실패가 아니라 확인 불가로 멈춘다
    except Exception as ex:
        FAIL('B13(보류 없음)', f'{str(ex).splitlines()[0]} → {screencap("b13n-fail")}')

    # ═════ B14 [SC-A3 · ITEM-108] 끊긴 채 껐다 켜기 ═══════════════════════════════════════════════
    try:
        time.sleep(2)
        xv0, yv0 = server_task(X['id']), server_task(Y['id'])
        cur = xv0['title']
        airplane(True)
        if wait_unreachable() is None: raise AssertionError('비행기 모드인데 기기 안에서 서버에 닿음(무효 검사)')
        X3, X4 = f'{X0}-v3', f'{X0}-v4'
        edit(cur, X3); time.sleep(1.0); edit(X3, X4)
        # 6A-1 검수에서 옮김(계약 sprint-6A.md 12장): 행을 왼쪽으로 짧게 밀어 「바로 삭제」. 확정(3초)된 뒤 이어 간다.
        nodes = wait_screen(lambda n: has(n, f'{Y0} 열기'), 30); yr = find(nodes, f'{Y0} 열기')
        if not yr: raise AssertionError('「{Y} 열기」 행이 uiautomator 에 없음')
        adb('shell', f'input swipe 900 {yr[4]} 430 {yr[4]} 700'); time.sleep(.6)
        nodes = wait_screen(lambda n: has(n, f'{Y0} 바로 삭제'), 15)
        if not has(nodes, f'{Y0} 바로 삭제'): raise AssertionError('왼쪽으로 밀어도 「{Y} 바로 삭제」 가 없음')
        tap(find(nodes, f'{Y0} 바로 삭제')); time.sleep(4)
        nodes = wait_screen(lambda n: not has(n, Y0) and has(n, X4), 20)
        if has(nodes, Y0) or not has(nodes, X4): raise AssertionError('끊긴 채 고친 X·지운 Y 가 화면에 반영되지 않음(껐다 켜기 전)')
        # 토큰 유효 확인: 세션 exp 가 기기 시각보다 미래인지 비교만 한다(값 출력 없음)
        rc, xml, _ = adb('exec-out', 'run-as', PKG, 'cat', 'shared_prefs/FlutterSharedPreferences.xml')
        m = re.search(r'<string name="flutter\.sb-[^"]*-auth-token">([^<]*)</string>', xml)
        exp = json.loads(html.unescape(m.group(1))).get('expires_at') if m else None
        now_s = dev_ms() / 1000
        if not exp or exp <= now_s + 60: raise AssertionError(f'세션 접근 토큰이 유효하지 않음(남은 {int(exp - now_s) if exp else "?"}초) — 환경 준비 다시')
        step(f'B14 토큰 남은 시간 {int(exp - now_s)}초(값 아님)')
        adb('shell', 'am', 'force-stop', PKG)
        time.sleep(1)
        rc, pid, _ = adb('shell', 'pidof', PKG)
        if pid.strip(): raise AssertionError('force-stop 뒤에도 프로세스가 있음')
        t_start = dev_ms()
        adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity')
        step(f'B14 끊긴 채 am start {t_start}')
        # 4A-1 검수에서 갱신: 로그인 화면 표지는 첫 화면의 「이메일로 로그인」(옛 「로그인 버튼」은 비밀번호 화면에만 있다). 둘 다 본다.
        nodes = wait_screen(lambda n: has(n, '받은편지함 화면') or has(n, '이메일로 로그인') or has(n, '로그인 버튼'), 90)
        b14_shot = screencap('b14-coldstart')
        ga = has(nodes, '받은편지함 화면') and not has(nodes, '이메일로 로그인') and not has(nodes, '로그인 버튼') and has(nodes, X4) and not has(nodes, Y0)
        tc, con, names = db_copy()
        q = queue(con)
        want = [('update_row', [X['id']], 'pending'), ('update_row', [X['id']], 'pending'), ('trash_tasks', [Y['id']], 'pending')]
        def q_ok(q):   # 4B-1 이전: X 의 update_row 가 2건 이상(자동 저장), 그 뒤 trash_tasks Y 하나, 모두 pending
            if not q or tuple(q[-1]) != ('trash_tasks', [Y['id']], 'pending'): return False
            xs_ = q[:-1]
            return len(xs_) >= 2 and all(tuple(e) == ('update_row', [X['id']], 'pending') for e in xs_)
        while dev_ms() - t_start < SIGNAL_LIMIT: time.sleep(0.2)
        xs, ys = server_task(X['id']), server_task(Y['id'])
        gn = xs['title'] == cur and xs['version'] == xv0['version'] and ys['deleted_at'] is None
        t_off = airplane(False)
        T0 = wait_t0()
        if T0 is None: raise AssertionError('비행기 모드를 끈 뒤 90초 안에 서버 도달 없음')
        load_a = loads()
        ok_t = None
        while True:
            tp = dev_ms()
            xs2, ys2 = server_task(X['id']), server_task(Y['id'])
            if xs2['title'] == X4 and xs2['version'] >= xv0['version'] + 2 and ys2['deleted_at'] is not None: ok_t = tp; break   # 4B-1: +2 이상
            if tp > T0 + OBS_CAP: break   # 4회차: 한계 뒤에도 지켜본다
        load_b = loads()
        marks = markers_between(t_off, T0 + PULL_LIMIT)
        marks_all = markers_between(t_off, T0 + OBS_CAP)
        ch = net_changes(T0, T0 + PULL_LIMIT)
        rec = (f'해제→T0 {T0 - t_off}ms, 서버 반영 {("T0%+dms" % (ok_t - T0)) if ok_t else "없음"}, 복구 표지 전부 {[m - T0 for m in marks_all]}(T0 기준), '
               f'구간 [T0, +{PULL_LIMIT}] {net_desc(ch, T0)}, 구간 시작 {load_a} / 끝 {load_b}')
        step(f'B14 {load_b} 대기열 {[(k, s) for k, _, s in q]}, 파일 {names}, T0 {T0} (끈 뒤 {T0 - t_off}ms), 서버 반영 {ok_t}, 표지 {marks_all}, 전환 {ch}')
        qdesc = [(k, 'X' if ids == [X['id']] else 'Y' if ids == [Y['id']] else '?', s) for k, ids, s in q]
        if not ga: FAIL('B14', f'(가) 끊긴 채 콜드 스타트 화면: 받은편지함 {has(nodes, "받은편지함 화면")}, 로그인 화면 {has(nodes, "이메일로 로그인") or has(nodes, "로그인 버튼")}, X 값2 {has(nodes, X4)}, Y 없음 {not has(nodes, Y0)} → {b14_shot}')
        elif not gn: FAIL('B14', f'(나) {SIGNAL_LIMIT}ms 동안 서버 X·Y 가 바뀜')
        elif not q_ok(q): FAIL('B14', f'(다) 껐다 켠 뒤 write_queue {qdesc} (기대(4B-1 이전): update_row X 2건 이상(자동 저장), 그다음 trash_tasks Y, 모두 pending, 순서대로)')
        elif not marks_all: FAIL('B14', f'(마) 끈 뒤 ~ T0+{OBS_CAP}ms 사이 다시 켠 앱의 복구 표지 없음 (동작) → harness/checks/artifacts/{PFX}-logcat.log — {rec}')
        elif timed_judge('B14', ok_t, T0, PULL_LIMIT, 'T0', f'(라) 서버 X 값2·version+2·Y deleted_at (X version {xs2["version"]}, 값2 {xs2["title"] == X4}, Y 삭제 {ys2["deleted_at"] is not None}); {rec}'): pass
        elif not marks:
            ch2 = net_changes(t_off, T0 + PULL_LIMIT)
            (FAIL_E11 if ch2 else FAIL)('B14', f'(마) 끈 뒤 ~ T0+{PULL_LIMIT}ms 사이 복구 표지 없음(그 뒤에는 있음)' + (f' (확인 불가 E11: {net_desc(ch2, T0)})' if ch2 else '') + f' — {rec}')
        else:
            PASS('B14', f'끊긴 채 X 두 번 고침·Y 삭제 → 토큰 유효(exp 미래) → force-stop(pid 없음) → 끊긴 채 am start: (가) 받은편지함·X 값2·Y 없음 [{b14_shot}], (나) {SIGNAL_LIMIT}ms 동안 서버 X·Y 그대로, (다) write_queue = update_row X·update_row X·trash_tasks Y 순서·pending (복사 파일 {names}), (라) 끈 뒤 T0={T0 - t_off}ms, T0{ok_t - T0:+d}ms 에 서버 X 값2·version +2·Y deleted_at, (마) 복구 표지 {len(marks)}번 (T0{marks[0] - T0:+d}ms); {rec}')
    except EnvStop:
        raise  # 4A-1 3회차: 기기 입력 누락(환경)은 기준 실패가 아니라 확인 불가로 멈춘다
    except Exception as ex:
        FAIL('B14', f'{str(ex).splitlines()[0]} → {screencap("b14-fail")}')

    # ═════ B15 logcat 청결 ══════════════════════════════════════════════════════════════════════
    report_windows()
    time.sleep(2)
    logcat.send_signal(signal.SIGTERM); logcat.wait(5)
    if netcat and netcat.poll() is None:
        netcat.send_signal(signal.SIGTERM); netcat.wait(5)
    lines = open(LOGCAT_FILE, encoding='utf-8', errors='replace').read().splitlines()
    hits = [(i, l) for i, l in enumerate(lines) if any(p in l for p in BAD)]
    if hits:
        with open(os.path.join(ART, f'{PFX}-b15-hits.log'), 'w') as f:
            for i, l in hits:
                f.write('\n'.join(lines[max(0, i - 5): i + 6]) + '\n----\n')
        FAIL('B15', f'logcat 금지 패턴 {len(hits)}건 → harness/checks/artifacts/{PFX}-b15-hits.log (앞뒤를 읽어 판단)')
    else:
        PASS('B15', f'B12~B14 전 구간 logcat {len(lines)}줄(-v epoch, flutter:V + *:W, 처음부터 백그라운드 수집)에 금지 패턴 {len(BAD)}종 0건')
except EnvStop as ex:
    if str(ex): FAIL('E7', f'{ex} (확인 불가)')
    cleanup(); sys.exit(2)
except Exception as ex:
    FAIL('ENV', f'예상하지 못한 오류: {type(ex).__name__} {str(ex).splitlines()[0] if str(ex) else ""} (확인 불가)')
    cleanup(); sys.exit(2)
cleanup()
sys.exit(1 if failed else 3 if e11 else 0)
PY
