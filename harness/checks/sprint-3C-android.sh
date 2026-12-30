#!/usr/bin/env bash
# 스프린트 3C 안드로이드 검사 (평가자 작성). 계약 harness/contracts/sprint-3C.md B13~B16·B19 (ITEM-109) 와
# 「환경 확인과 중단 조건」(3B 의 E0~E8 중 이 검사에 쓰는 것 + E9·E10), 「시각과 로그 수집 규칙」.
# - 에뮬레이터가 필요하므로 SPRINT3C_ANDROID=1 일 때만 돈다(그 밖에는 SKIP 한 줄 + exit 0 — SKIP 은 통과 근거가 아니다).
#   run-all.sh·sprint-3B-android.sh 와 겹쳐 돌리지 않는다(같은 계정·같은 패키지, 계약 P6).
# - SPRINT3C_PHASE=1(기본): JWT 3600 상태의 1단계 — pm clear → B14(첫 지연, T_reg 기록) → B15(R1 = T_reg+15분 첫 실행, R2) → B16(R3) → B19(1단계 logcat 파일).
#   2회차(2026-12-06): 사람 결정 R0 (가) 첫 지연에 맞춰 R0 대기를 지우고 T_reg·지연 유지·15분 안 표지 없음 검사를 넣었다(계약 B14·G2 갱신).
#   SPRINT3C_PHASE=2: JWT 300초 창의 2단계 — 사람 작업 H3-2 뒤에만. pm clear → android-login.sh → H3-3(세션 exp-iat 300, 아니면 시작하지 않음)
#   → B17 (가)(R4 = T_reg+15분, am kill 뒤 session storage) → B17 (나)(R5 = R4+15분, 앱 뒤 session main, 60초 뒤 앞으로) → B18(맨 끝, force-stop)
#   → B19(2단계 logcat 파일). 4회차(2026-12-07)에 더함. 검사 데이터 제목은 S3CB-*.
# - 설치는 계정 값 없는 일반 디버그 apk(app/build/…/app-debug.apk)를 `adb install -r`. 로그인은 사람이 쓴 android-login.sh 로만.
# - G2 = (B)(15분 안의 강제 실행은 「before schedule」 로 건너뜀). 그래서 강제 실행은 dumpsys 의 「Run time: earliest」(= WorkManager 의
#   다음 실행 시각) 바로 뒤에 기기 안에서 쏜다. 그 시각은 자연 주기 실행이 디스패치되는 시각과 거의 같다 — 어느 쪽이 디스패치했는지는
#   cmd 출력을 기록한다(같은 작업 경로). run -f 앞에 `start` 표지가 이미 나오면 그 회차는 무효(자연 실행이 먼저)로 보고 다시 한다.
# - 판정: adb(uiautomator content-desc, input), cmd jobscheduler run -f, dumpsys jobscheduler <패키지>, pidof, am kill, cmd connectivity
#   airplane-mode, 기기 안 nc(호스트 이름은 표준 입력), run-as 로 DB 본 파일·-wal·-shm 함께 복사, logcat(-v epoch, 처음부터 백그라운드).
#   서버 확인·검사 데이터 넣기는 사용자 토큰 REST(service role 키 없음). 시각은 모두 기기 시계(date +%s%3N).
# - FlutterSharedPreferences.xml 은 파이프로만 읽어 exp-iat 만 비교한다(H9 P1). 값(토큰·계정·호스트 이름)을 출력·저장하지 않는다.
# - 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6(purge_tasks p_skip_trash)로 지운다.
# 출력: 기준 하나당 `PASS|FAIL|INFO <기준#> <사유>`. 환경 확인이 어긋나면 `FAIL E# … (확인 불가)` 를 찍고 종료 코드 2.
# 4회차(2026-12-06, criteria.md §1 「안드로이드 시간 기준의 환경 탓 판정」, 계약 E11) — 판정 기준·한계값은 그대로다:
# - 네트워크 전환 기록: logcat 을 하나 더 받는다(ConnectivityService·UpstreamNetworkMonitor·JobService, 모든 등급 →
#   artifacts/sprint-3C-android-<RUN>-p<단계>-net.log). B19 의 파일은 그대로다. 「전환」으로 세는 줄은 sprint-3B-android.sh 머리말과 같다
#   (onNetworkChanged, Switching to new default network, NetReassign 의 X → Y(X 가 null 아님), New/Lost default Internet network,
#   Setting inactive, going from … to CONNECTED/DISCONNECTED, Adding/Removing iface).
# - 측정 구간은 시작점 ~ 시작점+한계: run -f → start 는 [run -f, +STEP_LIMIT], B15 (3)·B16 의 start → Y/Z 는 [start, +SYNC_PULL_LIMIT_MS].
#   B15·B16 은 비행기 모드 복구가 아니라 start 표지가 시작점이므로 T0 가 따로 없다(비행기 모드 해제 → 연결 시간은 (4) 뒤 복구 때 기록만).
# - 한계를 넘어도 시작점+OBS_CAP(STEP_LIMIT)까지(start 표지는 60초까지) 지켜본다. 아예 안 오거나 표지가 end error·순서 틀림이면
#   동작 실패(E11 면제 없음). 늦게 왔고 구간에 전환 기록이 있으면 `FAIL … (확인 불가 E11 …)` 이고 15분 뒤 같은 경로를 한 번 더 잰다
#   (R1·R3 의 두 번째 시도). 두 번 연속 E11 이면 H5(멈춤). 전환 기록 없이 넘으면 시간 실패이고 다시 재서 통과로 바꾸지 않는다.
# - R2(B15(5), 기록)에도 할 일 Y3 을 넣고 start → Y3 시간을 기록한다(같은 경로 재측정값, 판정 아님).
# - 종료 코드: 앱 쪽 FAIL 이 있으면 1, E11·무효 등 확인 불가만 있으면 3, 모두 PASS 면 0.
# 4회차 2단계 준비(2026-12-07):
# - 파일 이름: artifacts/sprint-3C-android-<RUN>-p<단계>-{steps,logcat,net}.log·-<이름>.png·-b19-hits.log. RUN 은 SPRINT3C_RUN(예: r4-p2-1),
#   없으면 시작 시각(YYYYmmdd-HHMMSS). 이전 회차·단계의 파일을 덮어쓰지 않는다(3회차 1단계 logcat 원본이 덮어써진 일, 평가 4회차 확인 필요 5).
# - 「구간 전환 기록」은 판정 시점까지만 보이므로, 끝에서 모든 측정 구간을 다시 세어 `INFO E11-구간 …` 줄로 낸다(평가 4회차 확인 필요 3).
# - 사람 답을 기다리는 해석(평가 4회차 확인 필요 1·2)은 환경 변수로 바꿀 수 있다. 기본값은 지금 해석이다:
#   E11_COUNT_ONNETWORKCHANGED=1(기본, onNetworkChanged 줄을 전환으로 센다) / 0(ConnectivityService·UpstreamNetworkMonitor 줄만).
#   E11_VOID_PASS=0(기본, 한계를 넘은 결과만 E11) / 1(한계 안이라도 구간에 전환 기록이 있으면 E11 확인 불가).
# 2단계 예행(2026-12-23 고침): SPRINT3C_REHEARSAL 을 명시할 때만. 판정이 아니다. 모든 줄 앞에 「예행」이 붙고, B 기준에는 PASS 대신 「조작끝」을 찍는다.
#   끝까지 가도 종료 코드는 0 이 아니라 4 다(통과로 세지 않게). 기대값·한도는 본 실행과 같다. 토큰 만료 시간은 300초가 아니어도 된다.
#   1    = 짧은 예행: 15분 기다림, 작업 run -f, 표지, 표시 할 일 P, 시간 나누기 표본을 건너뛰고 60초 기다림을 5초로 줄인다.
#   full = 긴 예행: 위의 것을 모두 실제로 한다. 만료 기다림과 「갱신 토큰 sha 가 바뀌어야 유효」만 뺀다(만료되지 않으므로 성립할 수 없다).
#   그 밖의 값이나 1단계와 함께 쓰면 시작하지 않는다.
# 2단계 속도 검사(2026-12-23 사람 결정, 본 실행과 예행 모두): 에뮬레이터가 도중에 낮은 우선순위로 떨어지면 멈춘다.
#   gate()      = PRI·NI + 「설정」 여는 시간. 시작, 로그인 직전, B17 (가)·(나) 첫 시도 직전, B18 직전.
#   pri_check() = 호스트에서 PRI·NI 만. 긴 기다림 중(20초마다), 재시도 직전, 시간을 잰 직후(판정을 찍기 전).
#   PRI 가 한 자리이거나 「설정」이 5초를 넘으면(시간이 안 나온 것 포함) `FAIL ENV-PRI … (확인 불가)`, 정리하고 종료 코드 2.
set -uo pipefail

if [ "${SPRINT3C_ANDROID:-0}" != 1 ]; then
  echo "SKIP B13~B19 안드로이드 기준 — SPRINT3C_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi
PHASE="${SPRINT3C_PHASE:-1}"
if [ "$PHASE" != 1 ] && [ "$PHASE" != 2 ]; then
  echo "SKIP — SPRINT3C_PHASE 는 1 또는 2 (통과 근거 아님)"
  exit 0
fi
export SPRINT3C_PHASE="$PHASE"
case "${SPRINT3C_REHEARSAL:-0}" in
  0) ;;
  1|full)
    if [ "$PHASE" != 2 ]; then echo "FAIL E0 예행(SPRINT3C_REHEARSAL)은 SPRINT3C_PHASE=2 에서만 돈다 (확인 불가)"; exit 2; fi ;;
  *) echo "FAIL E0 SPRINT3C_REHEARSAL 은 0, 1, full 가운데 하나 (확인 불가)"; exit 2 ;;
esac

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }

APK="${SPRINT3C_APK:-$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk}"
[ -f "$APK" ] || { echo "FAIL E2 일반 디버그 apk 가 없음 — flutter build apk --debug --dart-define-from-file=.env.test 먼저 (확인 불가)"; exit 2; }

SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" \
SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
python3 -I - "$ROOT" "$ART" "$APK" "${ANDROID_SERIAL:-emulator-5554}" <<'PY'
import html, io, json, os, re, shutil, signal, sqlite3, subprocess, sys, tarfile, tempfile, time, urllib.request, urllib.error, uuid, base64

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
STEP_LIMIT = int(os.environ.get('STEP_LIMIT', 20000))
INTERVAL_MS = 900000          # policies.dart periodicPullIntervalMs (검사 쪽 기다림 계산용 — 앱 값은 dumpsys 로 읽는다)
FIRE_AFTER_EARLIEST_MS = 30   # dumpsys 「earliest」 뒤 이만큼 지나 강제 실행(기기 안 바쁜 대기)
OBS_CAP = STEP_LIMIT          # 4회차: 한계를 넘긴 뒤에도 시작점 기준 이만큼까지 지켜본다
START_OBS_MS = 60000          # 4회차: run -f 뒤 start 표지를 이만큼까지 지켜본다(판정 한계는 STEP_LIMIT 그대로)
STAMP = str(int(time.time() * 1000))
PHASE = os.environ.get('SPRINT3C_PHASE', '1')
RUN = re.sub(r'[^\w.-]', '_', os.environ.get('SPRINT3C_RUN') or time.strftime('%Y%m%d-%H%M%S'))
PFX = f'sprint-3C-android-{RUN}-p{PHASE}'   # 4회차: 회차·실행·단계마다 다른 이름(덮어쓰기 막기)
for _suf in ('-steps.log', '-logcat.log', '-net.log'):
    if os.path.exists(os.path.join(ART, PFX + _suf)):
        print(f'FAIL E0 {PFX}{_suf} 가 이미 있음 — SPRINT3C_RUN 을 바꿔서 다시 (덮어쓰지 않음, 확인 불가)'); sys.exit(2)
STEPS = open(os.path.join(ART, f'{PFX}-steps.log'), 'w', encoding='utf-8')
LOGCAT_FILE = os.path.join(ART, f'{PFX}-logcat.log')
NET_FILE = os.path.join(ART, f'{PFX}-net.log')
COUNT_ONC = os.environ.get('E11_COUNT_ONNETWORKCHANGED', '1') == '1'
VOID_PASS = os.environ.get('E11_VOID_PASS', '0') == '1'
WINDOWS = []   # (기준, 이름, 시작점, 한계) — 끝에서 다시 센다
TMP = tempfile.mkdtemp(prefix='s3c-android-')
failed = False
e11 = False
TAG = '[sync-periodic-pull]'

REH_MODE = os.environ.get('SPRINT3C_REHEARSAL', '0')
REH = REH_MODE in ('1', 'full')   # 예행(머리말 참고). 판정에 쓰지 않는다
SHORT = REH_MODE == '1'           # 짧은 예행: 작업 실행 구간을 건너뛴다
REACHED = []                      # 예행: 조작을 끝까지 마친 기준
REH_T = [None, None]              # 예행: 시작 시각, 앞 구간이 끝난 시각
def lap(name):
    """예행의 단계별 실측(JWT 창에 필요한 시간을 셈하는 데 쓴다)."""
    if not REH: return
    now = time.time()
    if REH_T[0] is None: REH_T[0] = REH_T[1] = now; return
    out(f'INFO 시간 {name} {(now - REH_T[1]) / 60:.1f}분 (처음부터 {(now - REH_T[0]) / 60:.1f}분)')
    REH_T[1] = now
def out(line):
    if REH: line = '예행 ' + line   # 예행 줄은 판정 줄과 섞이지 않는다(run-all.sh 는 줄 맨 앞의 PASS·FAIL 만 센다)
    print(line, flush=True)
    STEPS.write(line + '\n'); STEPS.flush()
def step(msg):
    STEPS.write(f'[{dev_ms_safe()}] {msg}\n'); STEPS.flush()
def PASS(cid, msg):
    if REH and cid.startswith('B'):   # 예행은 B 기준에 PASS 를 내지 않는다
        REACHED.append(cid); out(f'조작끝 {cid} (판정 아님, 통과 근거 아님) {msg}'); return
    out(f'PASS {cid} {msg}')
def INFO(cid, msg): out(f'INFO {cid} {msg}')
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
class GateStop(BaseException):
    """속도 검사에서 멈춤. 기준마다의 `except Exception` 에 잡혀 앱 FAIL 로 적히지 않게 BaseException 으로 둔다."""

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
def load1():
    return float(re.search(r'averages?:\s*([\d.]+)', subprocess.run(['uptime'], capture_output=True, text=True).stdout).group(1))

# ── 사용자 토큰 REST ──────────────────────────────────────────────────────────────────────────────
def http(method, path, body=None, token=None, headers=None):
    h = {'apikey': ANON, 'Content-Type': 'application/json'}
    if token: h['Authorization'] = f'Bearer {token}'
    h.update(headers or {})
    req = urllib.request.Request(f'{URL}{path}', data=None if body is None else json.dumps(body).encode(), method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            t = r.read().decode(); return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        return e.code, None
TOKEN = None
def login_rest():
    global TOKEN
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise EnvStop(f'사용자 토큰 HTTP {st}')
    TOKEN = j['access_token']
    return j
def rest(method, path, body=None, prefer=None):
    return http(method, f'/rest/v1/{path}', body, TOKEN, {'Prefer': prefer} if prefer else None)
def server_task(tid):
    st, j = rest('GET', f'tasks?select=id,title,version,deleted_at&id=eq.{tid}')
    return j[0] if st == 200 and j else None
def purge(ids):
    if ids: rest('POST', 'rpc/purge_tasks', {'p_task_ids': list(ids), 'p_skip_trash': True})
created = []
INBOX = None
def insert(title):
    tid = str(uuid.uuid4()); created.append(tid)
    st, j = rest('POST', 'tasks', {'id': tid, 'list_id': INBOX, 'title': title}, prefer='return=representation')
    if st not in (200, 201): raise AssertionError(f'REST 넣기 HTTP {st}')
    t = dev_ms()
    s = server_task(tid)
    if not s or s['title'] != title: raise AssertionError('REST 로 넣은 행이 서버에서 안 읽힘')
    return tid, t

# ── 기기 화면 (uiautomator) ─────────────────────────────────────────────────────────────────────
NODE_RE = re.compile(r'<node [^>]*>')
def dump(limit_s=30):
    t0 = time.time()
    while True:
        rc, o, e = adb('shell', 'uiautomator', 'dump', '/sdcard/s3c-ui.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            rc2, xml, _ = adb('exec-out', 'cat', '/sdcard/s3c-ui.xml', timeout=30)
            nodes = []
            for m in NODE_RE.finditer(xml):
                n = m.group(0)
                g = lambda k: html.unescape((re.search(k + r'="([^"]*)"', n) or [None, ''])[1])
                b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', g('bounds'))
                if not b: continue
                x1, y1, x2, y2 = map(int, b.groups())
                nodes.append((g('class').split('.')[-1], g('content-desc'), g('text'), (x1 + x2) // 2, (y1 + y2) // 2, g('package')))
            return nodes, int((time.time() - t0) * 1000)
        if time.time() - t0 > limit_s:
            return None, int((time.time() - t0) * 1000)
        time.sleep(0.5)
def has(nodes, desc): return any(n[1] == desc for n in nodes or [])
def wait_screen(cond, limit_s):
    end = time.time() + limit_s
    while True:
        nodes, _ = dump()
        if nodes is not None and cond(nodes): return nodes
        if time.time() > end: return nodes
        time.sleep(0.3)
def screencap(name):
    try:
        rc, png, _ = adb('exec-out', 'screencap', '-p', binary=True, timeout=30)
    except subprocess.TimeoutExpired:
        return f'(화면 없음: screencap {name} 30초 넘김)'
    p = os.path.join(ART, f'{PFX}-{name}.png')
    open(p, 'wb').write(png)
    return f'harness/checks/artifacts/{PFX}-{name}.png'
def focus():
    rc, o, _ = adb('shell', 'dumpsys', 'window', 'displays', timeout=30)
    m = re.search(r'mCurrentFocus=Window\{[^ ]+ [^ ]+ ([^}]+)\}', o) or re.search(r'mFocusedApp=.*? ([\w.]+)/', o)
    return m.group(1) if m else ''
def go_home():
    adb('shell', 'input', 'keyevent', 'KEYCODE_HOME')
    for _ in range(40):
        f = focus()
        if f and PKG not in f and ('launcher' in f.lower() or 'nexuslauncher' in f.lower()): return dev_ms(), f
        time.sleep(0.25)
    return None, focus()
def pidof():
    rc, o, _ = adb('shell', 'pidof', PKG, timeout=20)
    return o.strip()
def kill_process():
    """홈으로 보낸 뒤 am kill. 남으면 run-as kill (P2). force-stop 은 쓰지 않는다(예약 작업을 지움)."""
    adb('shell', 'am', 'kill', PKG)
    for _ in range(20):
        if not pidof(): return 'am kill'
        time.sleep(0.25)
    p = pidof()
    if p: adb('shell', 'run-as', PKG, 'kill', p.split()[0])
    for _ in range(20):
        if not pidof(): return 'run-as kill'
        time.sleep(0.25)
    return None

# ── 로컬 DB 복사본 (run-as, 본 파일·-wal·-shm 함께) ─────────────────────────────────────────────────
DBNAME = None
def db_copy():
    t = dev_ms()
    rc, data, _ = adb('exec-out', 'run-as', PKG, 'sh', '-c', f'cd app_flutter && tar cf - {DBNAME}*', binary=True, timeout=60)
    d = tempfile.mkdtemp(dir=TMP)
    with tarfile.open(fileobj=io.BytesIO(data)) as tf:
        names = tf.getnames()
        tf.extractall(d, filter='data')
    con = sqlite3.connect(os.path.join(d, DBNAME))
    return t, con, names
def local_has(con, tid):
    return con.execute('SELECT 1 FROM tasks WHERE id = ?', (tid,)).fetchone() is not None
def journal_mode(con):
    return con.execute('PRAGMA journal_mode').fetchone()[0]

# ── 세션 파일(파이프로만, exp-iat 비교만) ───────────────────────────────────────────────────────────
def session_exp_iat():
    rc, xml, _ = adb('exec-out', 'run-as', PKG, 'cat', 'shared_prefs/FlutterSharedPreferences.xml')
    m = re.search(r'<string name="flutter\.sb-[^"]*-auth-token">([^<]*)</string>', xml)
    if not m: return None
    tok = json.loads(html.unescape(m.group(1))).get('access_token', '')
    try:
        p = json.loads(base64.urlsafe_b64decode(tok.split('.')[1] + '=='))
        return p['exp'] - p['iat']
    except Exception:
        return None

# ── 네트워크 ──────────────────────────────────────────────────────────────────────────────────────
TOGGLES = []   # 평가자가 비행기 모드를 바꾼 기기 시각(명령 직전) — report_windows 가 구간을 그 앞에서 자른다
def airplane(on):
    TOGGLES.append(dev_ms())
    adb('shell', 'cmd', 'connectivity', 'airplane-mode', 'enable' if on else 'disable')
    t = dev_ms(); step(f'비행기 모드 {"켬" if on else "끔"} {t}'); return t
def reach_once():
    rc, o, _ = adb('shell', 'read -r h; t=$(date +%s%3N); nc -z -w 2 "$h" 443 </dev/null >/dev/null 2>&1; echo "$? $t"', inp=HOST.encode(), timeout=30)
    code, t = o.split()
    return int(t), code == '0'
def wait_reach(want, limit_s=90):
    end = time.time() + limit_s
    while time.time() < end:
        t, ok = reach_once()
        if ok == want: return t
        time.sleep(0.2)
    return None

# ── 작업 (jobscheduler) ─────────────────────────────────────────────────────────────────────────────
JOB_RE = re.compile(r'^\s*JOB androidx\.work\.systemjobscheduler:u0a\d+/(\d+): \S+ @androidx\.work\.systemjobscheduler@' + re.escape(PKG) + '/', re.M)
def rel_ms(s):
    m = re.match(r'([+-])((?:\d+)d)?((?:\d+)h)?((?:\d+)m)?((?:\d+)s)?((?:\d+)ms)?$', s)
    sign = -1 if m.group(1) == '-' else 1
    d = lambda g, u: int(g[:-len(u)]) if g else 0
    return sign * (d(m.group(2), 'd') * 86400000 + d(m.group(3), 'h') * 3600000 + d(m.group(4), 'm') * 60000 + d(m.group(5), 's') * 1000 + d(m.group(6), 'ms'))
def all_jobs():
    """[(번호, earliest 기기 epoch ms 또는 None, 블록)] — 이 패키지의 WorkManager 작업 전부. 덤프 앞뒤 기기 시각의 가운데를 기준으로 쓴다."""
    rc, o, _ = adb('shell', 'date +%s%3N; dumpsys jobscheduler ' + PKG + '; date +%s%3N', timeout=60)
    lines = o.strip().splitlines()
    t0, t1 = int(lines[0]), int(lines[-1])
    body = '\n'.join(lines[1:-1])
    out_ = []
    starts = [m for m in JOB_RE.finditer(body)]
    for i, m in enumerate(starts):
        blk = body[m.start(): starts[i + 1].start() if i + 1 < len(starts) else len(body)]
        e = re.search(r'Run time: earliest=([+-][\dhdms]+|none)', blk)
        earliest = (t0 + t1) // 2 + rel_ms(e.group(1)) if e and e.group(1) != 'none' else None
        con = re.search(r'Required constraints:(.*)', blk)
        lat = re.search(r'Minimum latency: (\S+)', blk)
        out_.append((int(m.group(1)), earliest, lat.group(1) if lat else None, 'CONNECTIVITY' in (con.group(1) if con else '')))
    return out_, t1 - t0

# 5C 검수에서 갱신(2026-12-30): 5C 계약 D-나(사람 허락)로 네트워크 조건 없는 둘째 주기 작업(알림만 맞춤)이 생겨 작업이 2개다.
# 이 파일의 기준은 모두 당겨오기 작업의 것이므로 **연결 조건(CONNECTIVITY)이 있는 작업**만 고른다. 한계값·표지·「정확히 1개」 단정은 그대로다.
# 약해지지 않게 전체 개수도 본다: 당겨오기 1개일 때 조건 없는 것도 정확히 1개, 당겨오기 0개면 전체도 0개. 어긋나면 멈춘다(앱 실패).
def jobs():
    js, dur = all_jobs()
    pull = [j[:3] for j in js if j[3]]; other = [j for j in js if not j[3]]
    if len(other) != len(pull): raise AssertionError(f'작업 구성이 어긋남: 연결 조건 있는 것 {len(pull)}개, 없는 것 {len(other)}개(같은 수여야)')
    return pull, dur

# ── logcat ───────────────────────────────────────────────────────────────────────────────────────
def lc_lines():
    return open(LOGCAT_FILE, encoding='utf-8', errors='replace').read().splitlines()
def lc_time(l):
    m = re.match(r'\s*(\d+)\.(\d+)', l)
    return int(m.group(1)) * 1000 + int(m.group(2)[:3].ljust(3, '0')) if m else None
def markers(a_ms, b_ms=None):
    """[(시각, 'start'|'session main'|'session storage'|'end pulled'|…)]"""
    res = []
    for l in lc_lines():
        if TAG in l:
            t = lc_time(l)
            if t is not None and t >= a_ms and (b_ms is None or t <= b_ms):
                res.append((t, l.split(TAG, 1)[1].strip()))
    return res
def skip_lines(a_ms, b_ms):
    return [l for l in lc_lines() if 'before schedule' in l and (lambda t: t is not None and a_ms <= t <= b_ms)(lc_time(l))]
def wait_marker(kind, a_ms, limit_ms):
    end = time.time() + limit_ms / 1000 + 2
    while time.time() < end:
        for t, k in markers(a_ms):
            if k.startswith(kind): return t
        time.sleep(0.1)
    return None
BAD = ['FATAL EXCEPTION', 'Unhandled Exception', 'SQLITE_BUSY', 'database is locked', 'SQLiteDatabaseLockedException',
       f'ANR in {PKG}', 'refresh_token_already_used', 'Invalid Refresh Token', 'MissingPluginException']

# ── 4회차: 기기 네트워크 전환 기록 (E11) ──────────────────────────────────────────────────────────────────
NET_PATS = [re.compile(p) for p in (
    r'Switching to new default network',
    r'NetReassign \[[^\]]*\b\d+ : \d+ → \d+',
    r'(New|Lost) default Internet network',
    r'Setting inactive \[',
    r'going from \w+ to (CONNECTED|DISCONNECTED)',
    r'(Adding|Removing) iface',
)] + ([re.compile(r'onNetworkChanged')] if COUNT_ONC else [])   # 확인 필요 1: E11_COUNT_ONNETWORKCHANGED
def net_changes(a_ms, b_ms):
    res = []
    for f in (NET_FILE, LOGCAT_FILE):   # onNetworkChanged(W)는 B19 파일에도 있다 — 두 파일을 합쳐 시각으로 거른다
        try:
            for line in open(f, encoding='utf-8', errors='replace'):
                if not any(p.search(line) for p in NET_PATS): continue
                t = lc_time(line)
                if t is not None and a_ms <= t <= b_ms:
                    res.append((t, re.sub(r'^\s*\S+\s+\d+\s+\d+\s+\w\s+', '', line.strip())[:90]))
        except FileNotFoundError:
            pass
    return sorted(set(res))
def net_desc(ch, base):
    if not ch: return '전환 기록 0'
    return f'전환 기록 {len(ch)}줄(첫 {ch[0][0] - base:+d}ms 「{ch[0][1]}」, 시각 {[c[0] - base for c in ch][:8]})'
def time_verdict(arrived_at, base, limit, label=''):
    """('ok'|'never'|'e11'|'late', 구간 전환 기록). 구간 = [base, base+limit].
    판정 시점에 구간이 덜 끝났을 수 있어 여기서 센 전환 기록은 그때까지의 것이다 — 끝에서 report_windows() 가 다시 센다."""
    WINDOWS.append((label, base, limit))
    if arrived_at is not None and arrived_at - base <= limit and VOID_PASS:
        while dev_ms() < base + limit + 500: time.sleep(0.2)   # 확인 필요 2 의 다른 해석: 구간 끝까지 본 뒤 센다
    ch = net_changes(base, base + limit)
    if arrived_at is None: return 'never', ch
    if arrived_at - base <= limit: return ('e11' if (VOID_PASS and ch) else 'ok'), ch
    return ('e11' if ch else 'late'), ch
def report_windows():
    """4회차(확인 필요 3): 모든 측정 구간의 전환 기록을 구간이 끝난 뒤 다시 센다(기록, 판정은 바꾸지 않는다)."""
    time.sleep(1)
    for label, base, limit in WINDOWS:
        cut = min([t for t in TOGGLES if t > base] + [base + limit])   # 평가자 자신의 비행기 모드 조작 뒤는 빼고 센다
        if cut < base + limit: label = f'{label}(평가자 비행기 모드 조작 {cut - base:+d}ms 에서 자름)'
        INFO('E11-구간', f'{label} 구간 [{base}, +{limit}] {net_desc(net_changes(base, cut), base)} '
                        f'(onNetworkChanged 셈 {COUNT_ONC}, 한계 안 결과도 E11 {VOID_PASS})')

logcat = None
netcat = None
def cleanup():
    try: adb('shell', 'cmd', 'connectivity', 'airplane-mode', 'disable', timeout=30)
    except Exception: pass
    for p in (logcat, netcat):
        if p and p.poll() is None:
            p.send_signal(signal.SIGTERM)
            try: p.wait(5)
            except Exception: p.kill()
    try:
        if TOKEN: login_rest(); purge(created)
    except Exception: pass
    shutil.rmtree(TMP, ignore_errors=True)
    try: adb('shell', 'rm', '-f', '/sdcard/s3c-ui.xml', timeout=20)
    except Exception: pass

# ── 속도 검사 (2단계만, 머리말 참고) ──────────────────────────────────────────────────────────────────
PRI_MIN = 10              # 한 자리면 멈춘다(사람 결정). 정상일 때 46~47, 떨어졌을 때 4 를 봤다
SETTINGS_LIMIT_MS = 5000  # H4 절차 3번
GATE = {'pid': None, 'n': 0, 'min': None, 'last_log': 0.0, 'settings': [], 'sec': 0.0}
def emu_pids():
    """에뮬레이터 프로세스. 창 없는 실행은 이름이 qemu-system-…-headless 라서 앞부분만 맞춘다. 여럿이면 이 기기의 포트를 연 것만."""
    pids = subprocess.run(['pgrep', 'qemu-system'], capture_output=True, text=True).stdout.split()
    m = re.match(r'emulator-(\d+)$', SERIAL)
    if len(pids) > 1 and m:
        o = subprocess.run(['lsof', '-nP', '-t', f'-iTCP:{m.group(1)}', '-sTCP:LISTEN'], capture_output=True, text=True).stdout.split()
        pids = [p for p in pids if p in o]
    return pids
def emu_pri():
    """(pid, PRI, NI). 에뮬레이터를 하나로 정하지 못하면 None."""
    pids = emu_pids()
    if len(pids) != 1: return None
    o = subprocess.run(['ps', '-o', 'pri=,nice=', '-p', pids[0]], capture_output=True, text=True).stdout.split()
    return (pids[0], int(o[0]), int(o[1])) if len(o) == 2 else None
def pri_check(where, quiet=False):
    """호스트에서만 읽는다(기기를 건드리지 않는다). quiet 면 로그는 1분에 한 번만. 1단계에서는 아무것도 하지 않는다."""
    if PHASE != '2': return None
    p = emu_pri()
    if p is None: raise GateStop(f'{where}: 에뮬레이터 프로세스를 하나로 정하지 못함')
    pid, pri, ni = p
    GATE['n'] += 1; GATE['min'] = pri if GATE['min'] is None else min(GATE['min'], pri)
    if GATE['pid'] is None: GATE['pid'] = pid
    if not quiet or pri < PRI_MIN or time.time() - GATE['last_log'] >= 60:
        STEPS.write(f'[호스트 {time.strftime("%H:%M:%S")}] 우선순위 {where}: PRI {pri} NI {ni}\n'); STEPS.flush(); GATE['last_log'] = time.time()
    if pid != GATE['pid']: raise GateStop(f'{where}: 도중에 에뮬레이터 프로세스가 바뀜')
    if pri < PRI_MIN: raise GateStop(f'{where}: 에뮬레이터 PRI {pri}(NI {ni}) — 한 자리로 떨어짐')
    return pri, ni
def gate(where):
    """단계의 경계에서만 부른다. 「설정」을 열면 우리 앱이 뒤로 가고, 끝나면 홈 화면이다."""
    t0 = time.time()
    pri, ni = pri_check(where)
    ms_, why = None, ''
    try:
        adb('shell', 'am', 'force-stop', 'com.android.settings', timeout=30); time.sleep(1)
        rc, o, e = adb('shell', 'am', 'start', '-W', '-a', 'android.settings.SETTINGS', timeout=60)
        m = re.search(r'TotalTime:\s*(\d+)', o)
        if m: ms_ = int(m.group(1))
        else: why = ' | '.join(l.strip() for l in o.splitlines() if re.match(r'\s*(Status|Warning|Error|LaunchState)', l))[:120] or f'rc {rc}'
        adb('shell', 'input', 'keyevent', 'KEYCODE_HOME', timeout=30)
    except subprocess.TimeoutExpired:
        why = 'adb 시간 초과'
    GATE['settings'].append(ms_); GATE['sec'] += time.time() - t0
    INFO('속도', f'{where}: PRI {pri} NI {ni}, 「설정」 {f"{ms_}ms" if ms_ is not None else f"시간 안 나옴({why})"}, 호스트 load {load1()}')
    if ms_ is None: raise GateStop(f'{where}: 「설정」 여는 시간이 나오지 않음({why})')
    if ms_ > SETTINGS_LIMIT_MS: raise GateStop(f'{where}: 「설정」 {ms_}ms > {SETTINGS_LIMIT_MS}ms')
    pri_check(f'{where} 「설정」 뒤')
def gate_summary():
    INFO('속도-요약', f'우선순위 {GATE["n"]}번 읽음, 가장 낮은 PRI {GATE["min"]}, 「설정」 {GATE["settings"]}ms, 「설정」까지 잰 검사가 더한 시간 {GATE["sec"]:.0f}초')
def pause(sec, where):
    """긴 기다림. 20초마다 우선순위를 본다."""
    end = time.time() + sec
    while time.time() < end:
        pri_check(where, quiet=True); time.sleep(max(0, min(20, end - time.time())))

def wait_until_dev(target_ms, label):
    """기기 시각이 target_ms - 3초가 될 때까지 호스트에서 기다린다(긴 기다림). 기다리는 동안 1분마다 load 를 기록."""
    last = 0
    while True:
        pri_check(f'{label} 기다림', quiet=True)
        now = dev_ms()
        left = target_ms - 3000 - now
        if left <= 0: return
        if time.time() - last > 60:
            step(f'{label}: 강제 실행까지 {left // 1000}초 남음, load {load1()}'); last = time.time()
        time.sleep(min(left / 1000, 20))

def fire(label, since_ms):
    """작업 번호와 earliest 를 다시 읽고 earliest+FIRE_AFTER 에 기기 안에서 run -f. (발사 시각, cmd 출력, 번호, earliest)"""
    js, dur = jobs()
    if len(js) != 1: raise AssertionError(f'{label}: 이 앱의 WorkManager 작업 {len(js)}개(1 이어야)')
    jid, earliest, lat = js[0]
    if earliest is None: raise AssertionError(f'{label}: earliest 를 못 읽음')
    wait_until_dev(earliest, label)
    js2, _ = jobs()
    if not js2 or js2[0][0] != jid: raise AssertionError(f'{label}: 기다리는 사이 작업 번호가 바뀜 {jid}→{js2[0][0] if js2 else None} (자연 실행 가능성)')
    target = js2[0][1] + FIRE_AFTER_EARLIEST_MS
    cmd =(f't={target}; while [ $(date +%s%3N) -lt $t ]; do :; done; a=$(date +%s%3N); '
           f'cmd jobscheduler run -f -n androidx.work.systemjobscheduler {PKG} {jid} 2>&1; echo "@@ $a $(date +%s%3N)"')
    rc, o, _ = adb('shell', cmd, timeout=60)
    m = re.search(r'@@ (\d+) (\d+)', o)
    t_fire, t_after = int(m.group(1)), int(m.group(2))
    msg = o.split('@@')[0].strip().replace('\n', ' | ')
    time.sleep(0.5)
    pre = [mk for mk in markers(since_ms) if mk[0] < t_fire]   # run -f 앞에 이미 나온 표지(자연 실행이 먼저) → 무효
    step(f'{label}: 작업 {jid}, earliest {js2[0][1]}, 최소 지연 {lat}, run -f 시작 {t_fire}(earliest{t_fire - js2[0][1]:+d}ms) 끝 {t_after}, cmd 「{msg}」, 덤프 {dur}ms, load {load1()}')
    return t_fire, msg, jid, js2[0][1], pre

def run_and_judge(cid, label, since_ms, expect_session):
    """강제 실행 → start ≤ STEP_LIMIT → session → end. (결과 dict). 무효면 dict['invalid'] 에 이유."""
    r = {'invalid': None}
    t_fire, msg, jid, earliest, pre = fire(label, since_ms)
    r.update(t_fire=t_fire, cmd=msg, jid=jid, earliest=earliest)
    if pre:
        r['invalid'] = f'run -f 앞({since_ms}~{t_fire})에 이미 표지 {pre[:3]}'
        return r
    t_start = wait_marker('start', t_fire, START_OBS_MS)   # 4회차: STEP_LIMIT 뒤에도 지켜본다(판정은 STEP_LIMIT)
    skips = skip_lines(t_fire, t_fire + STEP_LIMIT + 2000)
    if skips and (t_start is None or t_start - t_fire > STEP_LIMIT):
        r['invalid'] = f'before schedule 건너뜀 {len(skips)}줄'
        return r
    r['t_start'] = t_start
    r['start_verdict'], r['start_net'] = time_verdict(t_start, t_fire, STEP_LIMIT, f'{label} run -f→start')
    if t_start is None: return r
    t_end = wait_marker('end', t_start, 60000)
    seq = markers(t_start, t_end + 1 if t_end else None)
    r.update(t_end=t_end, seq=[k for _, k in seq], skips=len(skips))
    if t_end:
        bad = [l for l in lc_lines() if (lambda t: t is not None and t_start <= t <= t_end)(lc_time(l)) and any(p in l for p in ('FATAL EXCEPTION', 'MissingPluginException', 'Unhandled Exception'))]
        r['bad'] = len(bad)
    return r

# ═════ 2단계 (JWT 300초 창, 4회차 2026-12-07 더함): B17 (가)(나) → B18(맨 끝) → B19(2단계 파일) ══════════════════════
import hashlib
def FAIL_NA(cid, msg):
    """무효·환경 불확인(통과도 실패도 아님). 종료 코드 3 쪽으로 센다."""
    global e11
    e11 = True
    out(f'FAIL {cid} {msg} (확인 불가)')
def emsg(ex):
    """예외의 첫 줄. 글이 없는 예외(도우미의 빈 EnvStop 등)에서도 죽지 않는다."""
    s = str(ex).strip()
    if s: return s.splitlines()[0]
    return '도우미가 환경 문제로 멈춤(바로 앞 INFO 줄 참고)' if isinstance(ex, EnvStop) else type(ex).__name__
def leave_detail(cid):
    """제목 입력이 중간에 멈추면 상세가 열린 채 남는다. 다음 기준이 그 화면에서 시작하지 않게 닫는다."""
    try:
        nodes, _ = dump()
        if nodes is not None and detail_open(nodes): close_detail(); step(f'{cid} 멈춘 뒤 남은 상세를 닫음')
    except Exception as ex2:
        step(f'{cid} 멈춘 뒤 상세를 닫지 못함: {emsg(ex2)}')
def jwt_iat(j):
    """로그인 응답의 접근 토큰 발급 시각(초). 토큰은 출력·저장하지 않는다."""
    try: return json.loads(base64.urlsafe_b64decode(j['access_token'].split('.')[1] + '=='))['iat']
    except Exception: return None
def session_state():
    """{exp, iat, sha} — 파이프로만 읽고 갱신 토큰은 sha256 만 비교용으로 둔다(값 출력·저장 없음, H9 P1)."""
    rc, xml, _ = adb('exec-out', 'run-as', PKG, 'cat', 'shared_prefs/FlutterSharedPreferences.xml')
    m = re.search(r'<string name="flutter\.sb-[^"]*-auth-token">([^<]*)</string>', xml)
    if not m: return None
    j = json.loads(html.unescape(m.group(1)))
    try:
        p = json.loads(base64.urlsafe_b64decode(j.get('access_token', '').split('.')[1] + '=='))
    except Exception:
        p = {}
    rt = j.get('refresh_token') or ''
    return {'exp': p.get('exp'), 'iat': p.get('iat'), 'sha': hashlib.sha256(rt.encode()).hexdigest() if rt else None}
def find(nodes, desc):
    for n in nodes or []:
        if n[1] == desc: return n
    return None
def tap(n): adb('shell', 'input', 'tap', str(n[3]), str(n[4]))
# 4B-1 이전(Q101, 평가자 2026-12-13): 「{current} 열기」 → 상세 제목 칸 → 뒤로가기(닫으면 저장, H-g). 닫는 뒤로가기 직전 기기 시각.
exec(subprocess.run(['bash', os.path.join(os.path.dirname(os.path.abspath(ART)), 'sprint-4B-1-android-lib.sh'), '--py'], capture_output=True, text=True).stdout, globals())
def edit_title(current, new):
    return edit_title_via_detail(current, new)
def poll_local(tid, base, title=None):
    while True:
        tp, con, _ = db_copy()
        r = con.execute('SELECT title FROM tasks WHERE id = ?', (tid,)).fetchone()
        if r and (title is None or r[0] == title): return tp
        if tp > base + OBS_CAP: return None
def poll_server_title(tid, title, base):
    login_rest()   # P7: 확인 직전마다 새 토큰
    while True:
        tp = dev_ms()
        s_ = server_task(tid)
        if s_ and s_['title'] == title: return tp
        if tp > base + OBS_CAP: return None
        time.sleep(0.2)
def wait_expired(label, limit_s=420):
    """세션 접근 토큰 exp 가 기기 시각보다 과거가 될 때까지(값 출력 없음). (남은 초, 지난 초)"""
    ss = session_state()
    if not ss or not ss['exp']: raise AssertionError(f'{label}: 세션을 못 읽음')
    end = time.time() + limit_s; t_pri = 0
    while dev_ms() / 1000 <= ss['exp'] + 1:
        if time.time() - t_pri >= 20: pri_check(f'{label} 만료 기다림', quiet=True); t_pri = time.time()
        if time.time() > end: raise AssertionError(f'{label}: {limit_s}초 안에 접근 토큰이 만료되지 않음')
        time.sleep(2)
    return int(dev_ms() / 1000 - ss['exp'])
VERD = {'ok': '한계 안', 'never': '안 옴', 'e11': '확인 불가 E11', 'late': '시간 실패'}
def judge_times(cid, parts, detail):
    """parts = [(이름, verdict, 구간 전환 기록, 시작점)]. 동작(never)은 앞에서 따로 본다. late 가 하나라도 있으면 FAIL, 다음 e11 이면 FAIL_E11."""
    ds = '; '.join(f'{nm} {VERD[v]}({net_desc(ch, b)})' for nm, v, ch, b in parts)
    if REH and any(v in ('late', 'e11') for _, v, _, _ in parts): REACHED.append(cid)   # 시간만 넘겼고 조작은 끝까지 갔다(FAIL 줄은 그대로 찍는다)
    if any(v == 'late' for _, v, _, _ in parts): FAIL(cid, f'시간 한계 넘음, 구간 전환 기록 0 → 시간 실패 [{ds}] — {detail}')
    elif any(v == 'e11' for _, v, _, _ in parts): FAIL_E11(cid, f'시간 한계 넘음 (확인 불가 E11) [{ds}] — {detail}')
    else: PASS(cid, f'{detail} [{ds}]')

import threading
class Sampler(threading.Thread):
    """B17 작업 동안 바깥에서 본 시각(기록). 값은 출력·저장하지 않는다(sha 비교만)."""
    def __init__(self, sha0, P):
        super().__init__(daemon=True)
        self.sha0, self.P, self.ev = sha0, P, threading.Event()
        self.t_sha = None; self.t_p = None; self.db_changes = []; self.samples = 0; self.gaps = []
    def files(self):
        rc, o, _ = adb('exec-out', 'run-as', PKG, 'sh', '-c', f'cd app_flutter && stat -c "%y %s %n" {DBNAME}*', timeout=20)
        return tuple(sorted(l.replace(DBNAME, 'db') for l in o.strip().splitlines()))
    def run(self):
        last = None
        while not self.ev.is_set():
            try:
                t = dev_ms(); self.samples += 1
                if self.t_sha is None:
                    ss = session_state()
                    if ss and self.sha0 and ss['sha'] != self.sha0: self.t_sha = t
                f = self.files()
                if last is not None and f != last: self.db_changes.append(t)
                last = f
                if self.t_p is None:
                    tc, con, _ = db_copy()
                    if local_has(con, self.P): self.t_p = tc
                self.gaps.append(dev_ms() - t)
            except Exception:
                pass
            time.sleep(0.1)
    def halt(self):
        self.ev.set(); self.join(15)
class LocalPoll(threading.Thread):
    """앱을 앞으로 가져온 바로 뒤부터 로컬 DB 를 본다. poll_local 과 같은 규칙(시작점, OBS_CAP)이고 처음 본 시각은 복사 시작 시각이다."""
    def __init__(self, tid, base):
        super().__init__(daemon=True)
        self.tid, self.base = tid, base
        self.first = None; self.n = 0; self.seen = None; self.err = None
    def run(self):
        while True:
            try:
                tp, con, _ = db_copy()
                self.err = None; self.n += 1
                if self.first is None: self.first = tp
                if local_has(con, self.tid): self.seen = tp; return
            except Exception as ex:   # 앱이 DB 를 여는 중이면 복사본이 깨질 수 있다 — 다음 번에 다시 본다
                self.err = ex
                try: tp = dev_ms()
                except Exception: tp = self.base
                time.sleep(0.1)
            if tp > self.base + OBS_CAP: return
    def result(self):
        self.join(120)
        if self.is_alive(): raise EnvStop('로컬 DB 확인이 120초 안에 끝나지 않음')
        if self.seen is None and self.n == 0: raise EnvStop(f'로컬 DB 를 한 번도 읽지 못함({type(self.err).__name__})')
        return self.seen
def split_desc(r, smp):
    """r4-p2-3 의 39.4초가 어디서 났는지 보려는 기록. 나눌 수 없는 것은 「분리 불가」로 쓴다."""
    ts, te = r.get('t_start'), r.get('t_end')
    if not ts: return '분리 불가: start 표지 없음'
    rel = lambda t: ('start%+dms' % (t - ts)) if t else '없음'
    step_ms = (sum(smp.gaps) // len(smp.gaps)) if smp.gaps else None
    after = [t for t in smp.db_changes if smp.t_sha and t >= smp.t_sha]
    first_db = after[0] if after else None
    parts = [f"표본 {smp.samples}개(한 번에 약 {step_ms}ms, 시각은 표본 시작 시각이라 그만큼 늦게 잡힌다)",
             f"갱신 토큰 sha 바뀜 {rel(smp.t_sha)}", f"갱신 뒤 DB 파일 첫 변화 {rel(first_db)}",
             f"표시 할 일 P 로컬에 처음 보임 {rel(smp.t_p)}", f"end 표지 {rel(te)}",
             f"DB 파일 변화 전부 {[t - ts for t in smp.db_changes][:12]}"]
    if smp.t_sha and smp.t_p:
        parts.append(f"→ 토큰 갱신(세션 복원 포함) ≈ start→sha {smp.t_sha - ts}ms / 당겨오기 요청+로컬 반영 ≈ sha→P {smp.t_p - smp.t_sha}ms")
        if first_db:
            parts.append(f"(그 안을 나누면 sha→DB 첫 변화 {first_db - smp.t_sha}ms ≈ 요청 대기, DB 첫 변화→P {smp.t_p - first_db}ms ≈ 로컬 반영. "
                         f"DB 첫 변화가 당겨오기 쓰기인지 다른 쓰기인지는 바깥에서 가릴 수 없어 이 둘은 분리 불가에 가깝다)")
    else:
        parts.append('분리 불가: sha 변화나 P 를 표본에서 못 봄' + ('(본체 갱신이면 표본 사이에 끝났을 수 있음)' if not smp.t_sha else ''))
    ch = net_changes(ts, te or ts)
    parts.append(f"구간 [start, end] {net_desc(ch, ts)}")
    return '; '.join(parts)

def b17_case(case, mode, since_ms):
    """mode = 'storage'(가, am kill) | 'main'(나, 앱 뒤 살아 있음). 결과를 찍는다. 무효면 'invalid' 를 돌려줘 다시 하게 한다."""
    cid = f'B17 ({case})'
    tag = {'가': 'a', '나': 'b'}[case]   # r4-p2-4: adb input text 는 한글을 칠 수 없다(r4-p2-3 에서 「수정 칸 값이 친 글과 다름」) → 제목은 ASCII 만
    if not SHORT:
        js_, _ = jobs()
        earliest = js_[0][1] if js_ and js_[0][1] else since_ms + INTERVAL_MS
        wait_until_dev(earliest - 45000, f'{cid} 준비 전')
    t_home, f = go_home()
    if t_home is None: raise AssertionError(f'홈으로 보낸 뒤 앞 창이 런처가 아님({f})')
    time.sleep(1)
    if mode == 'storage':
        how = kill_process()
        if not how: raise AssertionError('am kill·run-as kill 뒤에도 프로세스가 남음')
        pid0 = ''
    else:
        how = '앱 뒤(살아 있음)'
        pid0 = pidof()
        if not pid0: raise AssertionError('앱 프로세스가 없음(살아 있어야 함)')
    if SHORT:
        # 짧은 예행: 작업·만료 기다림 없이 그 뒤 조작만 돈다. 세션 파일을 읽을 수 있는지만 확인한다.
        ss0 = ss1 = session_state()
        if not ss0 or not ss0['sha'] or not ss0['exp']: raise AssertionError('예행: 세션 파일을 못 읽음')
        la = load1()
        r = {'invalid': None, 't_end': dev_ms()}
    else:
        if REH:
            expired_s = None   # 긴 예행: 만료를 기다리지 않는다
        else:
            expired_s = wait_expired(cid, 360)   # 만료까지 기다림은 환경 준비(fire 가 earliest 를 넘겨 쏘면 run_and_judge 가 무효로 거른다)
        ss0 = session_state()
        if REH and (not ss0 or not ss0['sha'] or not ss0['exp']): raise AssertionError('예행: 세션 파일을 못 읽음')
        la = load1()
        # 4회차 본 실행: 작업 시간 나누기(기록, 판정 아님) — 작업 전에 표시 할 일 P 를 넣고, 작업 동안 바깥에서
        # 갱신 토큰 sha 가 바뀐 시각, DB 파일(본·-wal·-shm)의 크기·수정 시각이 바뀐 시각, P 가 로컬에 처음 보인 시각을 잰다.
        login_rest()
        P, _ = insert(f'S3CB-p{tag}-{STAMP}')
        smp = Sampler(ss0['sha'] if ss0 else None, P)
        smp.start()
        try:
            r = run_and_judge(cid, f'{cid} R', dev_ms(), f'session {mode}')
        finally:
            smp.halt()
        pri_check(f'{cid} 작업 뒤')
        r['split'] = split_desc(r, smp)
        step(f"{cid} 시간 나누기: {r['split']}")
    if r['invalid']: step(f'{cid} 무효: {r["invalid"]}'); return 'invalid', r
    if SHORT:
        pid_ok = (mode == 'storage') or pidof() == pid0
        rec =f'{how}, 작업 실행·표지·토큰 만료·토큰 갱신은 건너뜀(짧은 예행), 세션 파일 읽힘, pid 그대로 {pid_ok}, load {la}'
    else:
        if r.get('t_start') is None:
            FAIL(cid, f'run -f 부터 {START_OBS_MS}ms 까지 start 표지 없음(동작) (작업 {r["jid"]}, cmd 「{r["cmd"]}」)'); return 'done', r
        ss1 = session_state()
        for _ in range(25):   # 저장소 쓰기가 끝 표지보다 늦을 수 있어 5초까지 다시 읽는다
            if ss1 and ss0 and ss1['sha'] != ss0['sha']: break
            time.sleep(0.2); ss1 = session_state()
        pid_ok = (mode == 'storage') or pidof() == pid0
        seq_ok = r.get('seq') == ['start', f'session {mode}', 'end pulled']
        exp_txt = '접근 토큰 만료를 기다리지 않음(예행)' if REH else f'접근 토큰 만료 뒤 {expired_s}초'
        rec = (f"{how}, {exp_txt}, 작업 {r['jid']} run -f(earliest{r['t_fire'] - r['earliest']:+d}ms, cmd 「{r['cmd']}」) → start +{r['t_start'] - r['t_fire']}ms "
               f"→ 표지 {r.get('seq')}, 갱신 토큰 sha 바뀜 {bool(ss1 and ss0 and ss1['sha'] != ss0['sha'])}, 새 exp 미래 {bool(ss1 and ss1['exp'] and ss1['exp'] > dev_ms() / 1000)}, pid 그대로 {pid_ok}, load {la}")
        if not seq_ok:
            FAIL(cid, f'표지 순서가 start → session {mode} → end pulled 가 아님(동작) — {rec}'); return 'done', r
        if not (ss1 and ss0 and ss1['sha'] != ss0['sha']):
            if not REH:
                step(f'{cid} 무효: 갱신 토큰 sha 가 바뀌지 않음 — {rec}'); return 'invalid', r
            INFO(cid, '갱신 토큰 sha 가 바뀌지 않음. 토큰이 만료되지 않았으니 예상한 결과다. 본 실행이면 무효다')
    if not pid_ok: raise AssertionError('작업 동안 앱 프로세스가 바뀜(살아 있어야 함) — ' + rec)
    if mode == 'main':   # (나): 재사용 허용 시간보다 길게 60초 이상 기다린 뒤 앞으로(짧은 예행만 5초)
        need = 5000 if SHORT else 62000
        pause((need - (dev_ms() - (r.get('t_end') or dev_ms()))) / 1000, f'{cid} 60초 기다림')
        while r.get('t_end') and dev_ms() - r['t_end'] < need: time.sleep(1)
    # 앞으로 가져오기 전에 REST 로 W 를 넣는다(작업 뒤라 작업이 가져갈 수 없다)
    login_rest()
    wt = f'S3CB-w{tag}-{STAMP}'
    W, t_w = insert(wt)
    tc, con, _ = db_copy()
    w_pre = local_has(con, W)
    t_front = dev_ms()
    adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity')
    # 2026-12-23 예행: 화면 덤프(약 4초)가 끝난 뒤에야 로컬 DB 를 처음 봐서, 앱이 빨라도 4초로 나왔다(한도 5초). 화면 확인과 동시에 본다.
    # 시작점(t_front)과 한도는 그대로다.
    lp = LocalPoll(W, t_front); lp.start()
    nodes = wait_screen(lambda n: has(n, '받은편지함 화면') or has(n, '이메일로 로그인') or has(n, '로그인 버튼'), 60)
    t_scr = dev_ms()
    inbox = has(nodes, '받은편지함 화면') and not has(nodes, '이메일로 로그인') and not has(nodes, '로그인 버튼')
    w_seen = lp.result()
    step(f"{cid} W 재기: 첫 확인 앞으로{('%+d' % (lp.first - t_front)) if lp.first else ' 없음'}ms, 확인 {lp.n}번, 화면 확인 끝 앞으로{t_scr - t_front:+d}ms, W {('앞으로%+dms' % (w_seen - t_front)) if w_seen else '없음'}")
    pri_check(f'{cid} W 잰 뒤')
    vw, chw = time_verdict(w_seen, t_front, PULL_LIMIT, f'{cid} 앞으로→W')
    shot = screencap(f'b17{tag}-front')
    if not inbox:
        FAIL(cid, f'앱을 열었더니 로그인 화면(또는 받은편지함 아님)(동작) [{shot}] — {rec}'); return 'done', r
    if w_pre:
        step(f'{cid} 무효: 앞으로 오기 전에 W 가 이미 로컬에 있음'); return 'invalid', r
    if vw == 'never':
        FAIL(cid, f'앞으로 온 뒤 {OBS_CAP}ms 까지 W 가 로컬 DB 에 오지 않음(동작, 인증 오류 의심) [{shot}] — {rec}'); return 'done', r
    new = f'{wt}-e'
    t_save = edit_title(wt, new)
    s_ok = poll_server_title(W, new, t_save)
    pri_check(f'{cid} 서버 제목 잰 뒤')
    vs, chs = time_verdict(s_ok, t_save, STEP_LIMIT, f'{cid} 저장→서버 제목')
    nodes = wait_screen(lambda n: has(n, '받은편지함 화면'), 20)
    still = has(nodes, '받은편지함 화면') and not has(nodes, '이메일로 로그인') and not has(nodes, '로그인 버튼')
    detail = (f"{rec} → (60초 대기 {('5초로 줄임(짧은 예행)' if SHORT else '함') if mode == 'main' else '해당 없음'}) → REST 로 W 넣기 → 앱 앞으로: 받은편지함 {inbox}, W 로컬 "
              f"{('앞으로%+dms' % (w_seen - t_front)) if w_seen else '없음'}(한계 {PULL_LIMIT}) → W 제목 수정·저장 → 서버 제목 새 값 "
              f"{('저장%+dms' % (s_ok - t_save)) if s_ok else '없음'}(한계 {STEP_LIMIT}, REST 토큰 새로 받음) → 여전히 받은편지함 {still} [{shot}]")
    if vs == 'never': FAIL(cid, f'저장 뒤 {OBS_CAP}ms 까지 서버 제목이 새 값이 아님(동작) — {detail}'); return 'done', r
    if not still: FAIL(cid, f'수정 뒤 받은편지함이 아님(동작) — {detail}'); return 'done', r
    judge_times(cid, [('앞으로→W', vw, chw, t_front), ('저장→서버', vs, chs, t_save)], detail)
    return ('e11' if 'e11' in (vw, vs) else 'done'), r

if PHASE == '2':
    try:
        lap('시작')
        if REH: INFO('예행', f'{"짧은" if SHORT else "긴"} 예행. 판정이 아니고 B17·B18 의 통과 근거가 아니다')
        # ═════ E0~E3 ═════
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
        INFO('E9', f'시작 load {load1()}')
        # H3-3 앞: REST 로그인의 expires_in 이 300 인지(값 출력 없음). 아니면 기기를 건드리기 전에 멈춘다.
        jr = login_rest()
        if REH: INFO('H3-3(REST)', f"사용자 토큰 expires_in == 300: {jr.get('expires_in') == 300} (예행은 값과 상관없이 이어 간다)")
        elif jr.get('expires_in') != 300: FAIL('H3-3', f"사용자 토큰 expires_in == 300: False — 사람 작업 H3-2 전이거나 값이 다름, 2단계를 시작하지 않음 (확인 불가)"); raise EnvStop
        else: PASS('H3-3(REST)', '사용자 토큰 expires_in == 300')
        gate('시작')
        # ═════ 설치 → logcat → pm clear → 로그인 ═════
        rc, o, e = adb('install', '-r', APK, timeout=300)
        step(f'install -r rc {rc} {o.strip()[-40:]}')
        if rc != 0 or 'Success' not in o: FAIL('E2', 'adb install -r 실패 (확인 불가)'); raise EnvStop
        adb('logcat', '-c'); adb('logcat', '-G', '8M')
        logcat = subprocess.Popen(A + ['logcat', '-v', 'epoch', 'flutter:V', 'AndroidRuntime:V', 'WM-WorkerWrapper:V', 'WM-SystemJobService:V',
                                       'WM-Processor:V', 'JobScheduler:V', '*:W'], stdout=open(LOGCAT_FILE, 'w'), stderr=subprocess.DEVNULL)
        netcat = subprocess.Popen(A + ['logcat', '-v', 'epoch', 'ConnectivityService:V', 'UpstreamNetworkMonitor:V', 'JobService:V', '*:S'],
                                  stdout=open(NET_FILE, 'w'), stderr=subprocess.DEVNULL)
        time.sleep(1)
        # 기기 세션이 pm clear 뒤에 새로 발급된 것인지 보려고, 지우기 바로 앞에 받은 토큰의 발급 시각을 기준으로 둔다(둘 다 서버 시계).
        iat0 = jwt_iat(login_rest())
        if not iat0: FAIL('H3-3', '기준 토큰의 발급 시각을 못 읽음 (확인 불가)'); raise EnvStop
        rc, o, _ = adb('shell', 'pm', 'clear', PKG); step(f'pm clear {o.strip()[:20]}')
        if 'Success' not in o: FAIL('E2', 'pm clear 가 Success 가 아님 (확인 불가)'); raise EnvStop
        adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
        # 4A-1 검수에서 갱신(계약 4A-1 10.1): 첫 화면은 「이메일로 로그인」 단추뿐이다(옛 「로그인 버튼」은 비밀번호 화면에만). 눌러서 이메일 화면의 EditText 로 간다.
        nodes = wait_screen(lambda n: has(n, '이메일로 로그인'), 90)
        if not has(nodes, '이메일로 로그인'): FAIL('E4', '데이터를 지운 뒤 첫 화면(「이메일로 로그인」)이 90초 안에 안 뜸 (확인 불가)'); raise EnvStop
        tap([n for n in nodes if n[1] == '이메일로 로그인'][0])
        # 4회차 r4-p2-2: 설치·첫 실행으로 오른 기기 부하가 가라앉은 뒤 입력한다(r4-p2-1 은 기기 load 8.5→11 에서 입력 누락). 판정 기준은 그대로.
        t_w = time.time()
        while time.time() - t_w < 120:
            try: dl = float(adb('shell', 'cat', '/proc/loadavg', timeout=20)[1].split()[0])
            except Exception: dl = 99.0
            if dl <= 6.0: break
            time.sleep(3)
        step(f'E4 앞 기기 부하 기다림 {int(time.time() - t_w)}초, 기기 load {dl}, 호스트 {load1()}')
        # 예행 reh1: 로그인 화면에서 기기 load 가 다시 10 으로 올라 'abc' 가 'ab' 로 읽혔다(마지막 글자 누락, 자판은 영어).
        # android-login.sh 와 같은 방식으로 칸을 비우고 3번까지 다시 친다(E4 는 자판 확인이다. 판정 기준이 아니다).
        got = None
        for e4_try in (1, 2, 3):
            nodes = wait_screen(lambda n: any(x[0] == 'EditText' for x in n), 30)
            edits = [n for n in nodes or [] if n[0] == 'EditText']
            adb('shell', 'input', 'tap', str(edits[0][3]), str(edits[0][4])); time.sleep(0.7)
            adb('shell', 'input', 'keyevent', '123', *(['67'] * 10)); time.sleep(0.3)
            adb('shell', 'input', 'text', 'abc'); time.sleep(0.5)
            nodes, _ = dump()
            got = [n[2] for n in nodes or [] if n[0] == 'EditText'][:1]
            step(f'E4 {e4_try}회째 읽은 길이 {len(got[0]) if got else "-"}, abc {got == ["abc"]}')
            if got == ['abc']: break
        if got != ['abc']: FAIL('E4', '이메일 칸에 input text abc 를 3번 쳐도 abc 가 아님 — 자판 확인 (확인 불가)'); raise EnvStop
        PASS('E4', f'영어 자판({e4_try}회째)')
        adb('shell', 'am', 'force-stop', PKG)   # 로그인 전(작업 0개)
        for _ in range(30):
            rc, ime, _ = adb('shell', 'dumpsys', 'input_method', timeout=30)
            if 'mInputShown=true' not in ime: break
            time.sleep(1)
        time.sleep(1)
        gate('로그인 직전')   # 앱은 꺼져 있고 세션도 없다
        lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
        login_line = (lr.stdout.strip().splitlines() or [''])[-1]
        step(f'android-login.sh 종료 {lr.returncode}: {login_line}')
        pri_check('로그인 뒤')
        if lr.returncode != 0: FAIL('E7', f'android-login.sh 종료 {lr.returncode} 「{login_line}」 (확인 불가)'); raise EnvStop
        nodes = wait_screen(lambda n: has(n, '받은편지함 화면'), 90)
        if not has(nodes, '받은편지함 화면'): FAIL('E7', '로그인 뒤 받은편지함 화면이 안 보임 (확인 불가)'); raise EnvStop
        ss = session_state()
        # 새 토큰인가: 이번에 실제로 로그인했고(「이미 로그인됨」 아님), 기기 토큰의 발급 시각이 pm clear 앞의 기준보다 이르지 않다. 예행에서도 본다.
        fresh = bool(login_line.startswith('PASS LOGIN') and ss and ss['iat'] and ss['iat'] >= iat0)
        if not fresh:
            FAIL('H3-3', f'기기 토큰이 pm clear 뒤에 새로 발급된 것임: False (android-login.sh 「{login_line}」) — 2단계를 시작하지 않음 (확인 불가)'); raise EnvStop
        INFO('H3-3(새 토큰)', f"pm clear 뒤 새로 로그인, 기기 토큰 발급 시각이 pm clear 앞 기준보다 {ss['iat'] - iat0}초 뒤")
        if REH:
            if not ss or not ss['exp'] or not ss['iat']: FAIL('H3-3', '기기 세션을 못 읽음 (확인 불가)'); raise EnvStop
            INFO('H3-3', f"android-login.sh 「{login_line}」, 받은편지함, 기기 세션 exp-iat == 300: {ss['exp'] - ss['iat'] == 300} (예행은 값과 상관없이 이어 간다)")
        elif not ss or not ss['exp'] or ss['exp'] - ss['iat'] != 300:
            FAIL('H3-3', '기기 세션 접근 토큰 exp-iat == 300: False — 2단계를 시작하지 않음 (확인 불가)'); raise EnvStop
        else: PASS('H3-3', f'android-login.sh 「{login_line}」, 받은편지함, 기기 세션 exp-iat == 300')
        lap('설치·로그인')
        # r4-p2-3: 앱이 앞에 있으면 본체가 만료 전에 스스로 갱신해 B17 (가)의 「접근 토큰 만료 상태」가 안 만들어진다(r4-p2-2 에서 확인).
        # 로그인 직후 홈으로 보내 둔다(뒤에서는 본체가 자동 갱신하지 않는다 — 12-04 창 기록). 판정 기준은 그대로.
        th, f_ = go_home()
        if th is None: FAIL('E7', f'로그인 뒤 홈으로 보냈는데 앞 창이 런처가 아님({f_}) (확인 불가)'); raise EnvStop
        step(f'로그인 직후 홈 {th}')
        js1, _ = jobs()
        if not js1 or js1[0][1] is None: FAIL('E10', f'로그인 뒤 이 앱의 WorkManager 작업을 못 읽음 {js1}'); raise EnvStop
        T_REG = js1[0][1] - INTERVAL_MS
        INFO('T_reg', f'2단계 등록 T_reg {T_REG}, 첫 실행(R4)은 earliest {js1[0][1]}')
        j = login_rest(); UID = j['user']['id']; DBNAME = f'todo_{UID}.sqlite'
        st, stale = rest('GET', 'tasks?select=id&title=like.S3CB-*'); purge([r_['id'] for r_ in stale or []])
        st, inbox = rest('GET', 'lists?select=id&is_inbox=eq.true'); INBOX = inbox[0]['id']
        last = T_REG
        # ═════ B17 (가): 프로세스 죽은 채 백그라운드 갱신(session storage) ═════
        env_stops = []   # 환경 멈춤(EnvStop)의 이유. 같은 이유가 2회 연속이면 H5 로 멈춘다
        for case, mode in (('가', 'storage'), ('나', 'main')):
            tries = []
            gate(f'B17 ({case}) 직전')   # 앱은 이미 뒤(홈)에 있고 다음 작업까지 15분쯤 남아 있다
            for attempt in (1, 2):
                if attempt == 2: pri_check(f'B17 ({case}) 재시도 직전')
                try:
                    res, r = b17_case(case, mode, last)
                except EnvStop as ex:   # 기기 입력 누락·검사용 REST 토큰 실패: 앱 FAIL 도 통과도 아니다
                    FAIL_NA(f'B17 ({case})', emsg(ex)); res, r = 'envstop', {}
                    env_stops.append(emsg(ex)); leave_detail(f'B17 ({case})')
                except Exception as ex:
                    pri_check(f'B17 ({case}) 오류 뒤')   # 느려져서 난 오류를 앱 FAIL 로 적지 않는다
                    FAIL(f'B17 ({case})', emsg(ex)); res, r = 'done', {}; leave_detail(f'B17 ({case})')
                last = (r or {}).get('t_end') or dev_ms()
                tries.append(res)
                if case == '가':
                    # 앱이 앞에 있으면 본체가 만료 전에 스스로 갱신해 (나)의 「만료된 상태」가 안 된다 → 바로 홈으로 보낸다
                    try: go_home()
                    except Exception: pass
                if res in ('invalid', 'e11') and attempt == 1:
                    step(f'B17 ({case}) {attempt}회째 {res} → 15분 뒤 다시'); continue
                break
            if tries[-1] == 'invalid': FAIL_NA(f'B17 ({case})', f'두 번 연속 무효 {tries} (H5)')
            if tries == ['e11', 'e11']: step(f'B17 ({case}) E11 두 번 연속 → H5')
            lap(f'B17 ({case})')
        # ═════ B18 (맨 끝): 만료 토큰의 끊긴 채 콜드 스타트 ═════
        try:
            if len(env_stops) == 2 and env_stops[0] == env_stops[1]:
                raise EnvStop(f'시작하지 않음: 같은 환경 문제가 2회 연속(H5) 「{env_stops[0]}」')
            gate('B18 직전')   # 앱이 뒤로 갔다가 바로 아래에서 앞으로 온다. 만료는 비행기 모드 뒤에 다시 기다리므로 판정에 닿지 않는다
            adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity')   # (나) 뒤 앞에 있지만 확실히
            nodes = wait_screen(lambda n: has(n, '받은편지함 화면'), 30)
            titles = [n[1][:-3] for n in nodes or [] if n[1].startswith('S3CB-') and n[1].endswith(' 열기')]   # 4B-1 이전: 행 = 「{제목} 열기」
            if not titles: raise AssertionError('B17 이 남긴 S3CB 할 일이 화면에 없음(B18 시작 불가)')
            cur = titles[0]
            st, rows = rest('GET', f'tasks?select=id&title=eq.{cur}')
            if st != 200 or not rows: login_rest(); st, rows = rest('GET', f'tasks?select=id&title=eq.{cur}')
            T18 = rows[0]['id']
            airplane(True)
            if wait_reach(False, 20) is None: raise AssertionError('비행기 모드인데 기기 안에서 서버에 닿음(무효 검사)')
            expired_s = 0 if REH else wait_expired('B18', 420)   # 예행은 만료를 기다리지 않는다
            new = f'{cur}-o'
            edit_title(cur, new)
            l_ok = poll_local(T18, dev_ms(), new)
            adb('shell', 'am', 'force-stop', PKG); time.sleep(1)
            if pidof(): raise AssertionError('force-stop 뒤에도 프로세스가 있음')
            t_start = dev_ms()
            adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity')
            nodes = wait_screen(lambda n: has(n, '받은편지함 화면') or has(n, '이메일로 로그인') or has(n, '로그인 버튼'), 90)
            ga = has(nodes, '받은편지함 화면') and not has(nodes, '이메일로 로그인') and not has(nodes, '로그인 버튼') and has_name(nodes, f'{new} 열기')
            shot1 = screencap('b18-offline-coldstart')
            ss0 = session_state()
            login_rest()   # P7: 해제 직전에 새 REST 토큰(폴링은 20초 안)
            la = load1()
            t_off = airplane(False)
            T0 = wait_reach(True, 90)
            if T0 is None: raise AssertionError('비행기 모드를 끈 뒤 90초 안에 기기 안 연결(nc) 없음')
            ok_t = None
            while True:
                tp = dev_ms(); s_ = server_task(T18)
                if s_ and s_['title'] == new: ok_t = tp; break
                if tp > T0 + OBS_CAP: break
                time.sleep(0.2)
            pri_check('B18 서버 제목 잰 뒤')
            v, ch = time_verdict(ok_t, T0, PULL_LIMIT, 'B18 T0→서버')
            ss1 = session_state()
            nodes = wait_screen(lambda n: has(n, '받은편지함 화면'), 20)
            still = has(nodes, '받은편지함 화면') and not has(nodes, '이메일로 로그인') and not has(nodes, '로그인 버튼')
            shot2 = screencap('b18-online')
            exp_txt = '접근 토큰 만료를 기다리지 않음(예행)' if REH else f'접근 토큰 만료 뒤 {expired_s}초'
            detail = (f"비행기 모드(도달 불가) → {exp_txt} → 제목 수정(로컬 반영 {l_ok is not None}) → force-stop(pid 없음) → am start: 끊긴 채 받은편지함·고친 제목 {ga} [{shot1}] "
                      f"→ 해제→T0 {T0 - t_off}ms → 서버 제목 새 값 {('T0%+dms' % (ok_t - T0)) if ok_t else '없음'}(한계 {PULL_LIMIT}), 세션 갱신(갱신 토큰 sha 바뀜) {bool(ss0 and ss1 and ss0['sha'] != ss1['sha'])}, "
                      f"여전히 받은편지함 {still} [{shot2}], load {la}→{load1()}")
            if not ga: FAIL('B18', '끊긴 채 콜드 스타트가 받은편지함·고친 제목이 아님(동작) — ' + detail)
            elif v == 'never': FAIL('B18', f'T0 부터 {OBS_CAP}ms 까지 서버에 안 올라감(동작) — ' + detail)
            elif not still: FAIL('B18', '복구 뒤 받은편지함이 아님(동작) — ' + detail)
            else: judge_times('B18', [('T0→서버', v, ch, T0)], detail)
        except Exception as ex:
            pri_check('B18 오류 뒤')
            (FAIL_NA if isinstance(ex, EnvStop) else FAIL)('B18', emsg(ex))
            try: airplane(False)
            except Exception: pass
        lap('B18')
        # ═════ B19 (2단계 파일) ═════
        report_windows()
        time.sleep(2)
        logcat.send_signal(signal.SIGTERM); logcat.wait(5)
        if netcat and netcat.poll() is None: netcat.send_signal(signal.SIGTERM); netcat.wait(5)
        lines = lc_lines()
        hits = [(i, l) for i, l in enumerate(lines) if any(p in l for p in BAD)]
        if hits:
            with open(os.path.join(ART, f'{PFX}-b19-hits.log'), 'w') as fh:
                for i, l in hits: fh.write('\n'.join(lines[max(0, i - 6): i + 8]) + '\n----\n')
            FAIL('B19', f'2단계 logcat 금지 패턴 {len(hits)}건 → harness/checks/artifacts/{PFX}-b19-hits.log (앞뒤를 읽어 판단)')
        else:
            PASS('B19', f'2단계(B17·B18) logcat {len(lines)}줄에 금지 패턴 {len(BAD)}종 0건, 표지 {len(markers(0))}줄')
        gate_summary()
        if REH:
            lap('B19·정리 전')
            want = ['B17 (가)', 'B17 (나)', 'B18', 'B19']
            INFO('예행-끝', f'조작을 끝까지 마친 것 {[c for c in want if c in REACHED]}, 못 마친 것 {[c for c in want if c not in REACHED]}')
            INFO('예행-확인 안 됨', '만료된 토큰의 갱신(sha 바뀜)·재사용 감지, 만료된 채 콜드 스타트, 만료 기다림'
                 + (', 15분 기다림, 작업 run -f 와 표지, 시간 나누기 표본, (나)의 60초 기다림' if SHORT else ''))
    except GateStop as ex:
        FAIL('ENV-PRI', f'{ex}. 정리하고 멈춘다 (확인 불가)')
        gate_summary(); cleanup()
        # 이 스크립트가 바꾸는 기기 설정은 비행기 모드뿐이다(idle·job 설정은 바꾸지 않는다). 되돌아갔는지 읽어서 남긴다.
        try: am_ = adb('shell', 'settings', 'get', 'global', 'airplane_mode_on', timeout=30)[1].strip()
        except Exception: am_ = '못 읽음'
        INFO('정리', f'비행기 모드 {am_}(0 이면 꺼짐)')
        sys.exit(2)
    except EnvStop as ex:
        if str(ex): FAIL('E7', f'{ex} (확인 불가)')
        cleanup(); sys.exit(2)
    except Exception as ex:
        FAIL('ENV', f'예상하지 못한 오류: {type(ex).__name__} {str(ex).splitlines()[0] if str(ex) else ""} (확인 불가)')
        cleanup(); sys.exit(2)
    cleanup()
    sys.exit(1 if failed else 3 if e11 else 4 if REH else 0)   # 4 = 예행이 끝까지 감(통과 아님)

try:
    # ═════ E0~E3, E9 ═════════════════════════════════════════════════════════════════════════════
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
    INFO('E9', f'시작 load {load1()}')

    # ═════ 설치 → logcat 시작 → pm clear → B14 (0개) ═════════════════════════════════════════════════
    rc, o, e = adb('install', '-r', APK, timeout=300)
    step(f'install -r rc {rc} {o.strip()[-40:]}')
    if rc != 0 or 'Success' not in o: FAIL('E2', 'adb install -r 실패 (확인 불가)'); raise EnvStop
    adb('logcat', '-c'); adb('logcat', '-G', '8M')
    logcat = subprocess.Popen(A + ['logcat', '-v', 'epoch', 'flutter:V', 'AndroidRuntime:V', 'WM-WorkerWrapper:V', 'WM-SystemJobService:V',
                                   'WM-Processor:V', 'JobScheduler:V', '*:W'], stdout=open(LOGCAT_FILE, 'w'), stderr=subprocess.DEVNULL)
    # 4회차: 네트워크 전환 기록만 따로(E11). 바로 위에서 버퍼를 지웠으므로 지금부터다.
    netcat = subprocess.Popen(A + ['logcat', '-v', 'epoch', 'ConnectivityService:V', 'UpstreamNetworkMonitor:V', 'JobService:V', '*:S'],
                              stdout=open(NET_FILE, 'w'), stderr=subprocess.DEVNULL)
    time.sleep(1)
    t_clear = dev_ms()
    adb('shell', 'pm', 'clear', PKG)
    step(f'pm clear {t_clear}')
    adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity', timeout=60)
    # 4A-1 검수에서 갱신(계약 4A-1 10.1): 첫 화면은 「이메일로 로그인」 단추뿐이다(옛 「로그인 버튼」은 비밀번호 화면에만). 눌러서 이메일 화면의 EditText 로 간다.
    nodes = wait_screen(lambda n: has(n, '이메일로 로그인'), 90)
    if not has(nodes, '이메일로 로그인'): FAIL('E4', '데이터를 지운 뒤 첫 화면(「이메일로 로그인」)이 90초 안에 안 뜸 (확인 불가)'); raise EnvStop
    js0, _ = jobs()
    b14 = {'after_clear': len(js0)}
    step(f'B14 pm clear 뒤 로그인 화면에서 작업 {js0}')

    # ═════ E4 자판 → 로그인 (android-login.sh) ═══════════════════════════════════════════════════════
    tap([n for n in nodes if n[1] == '이메일로 로그인'][0])
    nodes = wait_screen(lambda n: any(x[0] == 'EditText' for x in n), 30)
    edits = [n for n in nodes or [] if n[0] == 'EditText']
    if not edits: FAIL('E4', '「이메일로 로그인」 뒤 이메일 칸(EditText)이 안 뜸 (확인 불가)'); raise EnvStop
    adb('shell', 'input', 'tap', str(edits[0][3]), str(edits[0][4])); time.sleep(0.7)
    adb('shell', 'input', 'text', 'abc')
    nodes, _ = dump()
    e_text = [n[2] for n in nodes or [] if n[0] == 'EditText'][:1]
    if e_text != ['abc']: FAIL('E4', '이메일 칸에 input text abc → abc 가 아님 — 자판 확인 (확인 불가)'); raise EnvStop
    PASS('E4', '로그인 이메일 칸에 input text abc → uiautomator 로 abc 그대로(영어 자판)')
    adb('shell', 'am', 'force-stop', PKG)   # 로그인 전(세션 없음 → 작업 0개)이라 예약 작업에 닿지 않는다
    for _ in range(30):
        rc, ime, _ = adb('shell', 'dumpsys', 'input_method', timeout=30)
        if 'mInputShown=true' not in ime: break
        time.sleep(1)
    time.sleep(1)
    js_pre, _ = jobs()
    t_login0 = dev_ms()
    lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
    login_line = (lr.stdout.strip().splitlines() or [''])[-1]
    step(f'android-login.sh 종료 {lr.returncode}: {login_line}')
    if lr.returncode != 0: FAIL('E7', f'android-login.sh 종료 {lr.returncode} 「{login_line}」 (확인 불가)'); raise EnvStop
    nodes = wait_screen(lambda n: has(n, '받은편지함 화면'), 90)
    if not has(nodes, '받은편지함 화면'): FAIL('E7', '로그인 뒤 받은편지함 화면이 안 보임 (확인 불가)'); raise EnvStop
    PASS('E7', f'android-login.sh 「{login_line}」, 받은편지함 화면 (로그인 전 작업 {len(js_pre)}개)')
    ei = session_exp_iat()
    INFO('W5', f'기기 세션 접근 토큰 exp-iat == 3600: {ei == 3600}')

    # ═════ 첫 지연(2회차, 사람 결정 2026-12-06): 로그인 직후 자동 첫 실행 없음, earliest ≈ 등록 +15분 ═══════════════════
    t_after_login = dev_ms()
    js1, _ = jobs()
    b14['after_login'] = len(js1); b14['ids'] = [j[0] for j in js1]
    if not js1 or js1[0][1] is None: FAIL('E10', f'로그인 뒤 dumpsys 에서 이 앱의 WorkManager 작업 번호를 못 읽음 {js1}')
    else: PASS('E10', f'로그인 뒤 작업 번호 {js1[0][0]} 읽음')
    earliest0 = js1[0][1] if js1 and js1[0][1] else None
    T_REG = earliest0 - INTERVAL_MS if earliest0 else None
    delay0 = earliest0 - t_after_login if earliest0 else None
    b14['delay0'] = delay0
    INFO('T_reg', f'등록 시각 T_reg(= earliest − 주기) {T_REG}, 로그인 시작 +{(T_REG - t_login0) if T_REG else "-"}ms, 로그인 직후 남은 지연 {delay0}ms, 최소 지연 {js1[0][2] if js1 else None}')
    last_end = T_REG or dev_ms()

    # ═════ 사용자 토큰·DB 이름·받은편지함 ════════════════════════════════════════════════════════════
    j = login_rest()
    UID = j['user']['id']
    DBNAME = f'todo_{UID}.sqlite'
    st, stale = rest('GET', 'tasks?select=id&title=like.S3CA-*')
    purge([r['id'] for r in stale or []])
    st, inbox = rest('GET', 'lists?select=id&is_inbox=eq.true')
    INBOX = inbox[0]['id']
    tc, con, names = db_copy()
    INFO('G3a', f'기기 DB 복사 파일 {[n.replace(UID, "<uid>") for n in names]}, journal_mode {journal_mode(con)}')

    # ═════ B14: 콜드 스타트 두 번 ═════════════════════════════════════════════════════════════════
    try:
        for k in (1, 2):
            th, f = go_home()
            if th is None: raise AssertionError(f'{k}회: 홈으로 보낸 뒤 앞 창이 런처가 아님({f})')
            time.sleep(1)
            how = kill_process()
            if not how: raise AssertionError(f'{k}회: am kill·run-as kill 뒤에도 프로세스가 남음')
            adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity')
            nodes = wait_screen(lambda n: has(n, '받은편지함 화면'), 90)
            if not has(nodes, '받은편지함 화면'): raise AssertionError(f'{k}회: 콜드 스타트 뒤 받은편지함이 안 보임 → {screencap(f"b14-cold{k}")}')
            time.sleep(3)
            jsk, _ = jobs()
            b14[f'cold{k}'] = (len(jsk), [j[0] for j in jsk], how, (jsk[0][1] - earliest0) if jsk and jsk[0][1] and earliest0 else None)
            step(f'B14 콜드 스타트 {k}: {how}, 작업 {jsk}')
        lat = js1[0][2] if js1 else None
        same_id = b14['cold1'][1] == b14['ids'] and b14['cold2'][1] == b14['ids']
        kept = all(b14[f'cold{k}'][3] is not None and abs(b14[f'cold{k}'][3]) <= 3000 for k in (1, 2))
        delay_ok = b14['delay0'] is not None and 12 * 60000 <= b14['delay0'] <= INTERVAL_MS + 5000
        ok = b14['after_clear'] == 0 and b14['after_login'] == 1 and b14['cold1'][0] == 1 and b14['cold2'][0] == 1 and same_id and kept and delay_ok
        b14['ok'] = ok
        b14['msg'] = (f"pm clear 직후 로그인 화면 작업 {b14['after_clear']}개 → 로그인 뒤 {b14['after_login']}개(번호 {b14['ids']}, 남은 첫 지연 {b14['delay0']}ms) → 홈·{b14['cold1'][2]}(pidof 빈 것)·am start·받은편지함 "
               f"→ {b14['cold1'][0]}개(번호 {b14['cold1'][1]}, earliest 변화 {b14['cold1'][3]}ms) → 다시 → {b14['cold2'][0]}개(번호 {b14['cold2'][1]}, earliest 변화 {b14['cold2'][3]}ms); 최소 지연 {lat}")
        step('B14 (첫 부분) ' + b14['msg'])
    except Exception as ex:
        b14['ok'] = False; b14['msg'] = f'{str(ex).splitlines()[0]}'

    # ═════ B15 (1)(2): 홈 → STEP_LIMIT → X 넣기 → SIGNAL_LIMIT → 로컬에 X 없음 (무효 검사) ══════════════════════
    b15 = {}
    X0, Y0, Y20, Z0 = f'S3CA-x-{STAMP}', f'S3CA-y-{STAMP}', f'S3CA-y2-{STAMP}', f'S3CA-z-{STAMP}'
    for attempt in (1, 2):
        try:
            t_home, f = go_home()
            if t_home is None: raise AssertionError(f'홈으로 보낸 뒤 앞 창이 런처가 아님({f})')
            pid_bg = pidof()
            while dev_ms() - t_home < STEP_LIMIT: time.sleep(0.5)
            xt = f'{X0}-{attempt}'
            X, t_x = insert(xt)
            while dev_ms() - t_x < SIGNAL_LIMIT: time.sleep(0.2)
            tc, con, _ = db_copy()
            x_local = local_has(con, X)
            mk = markers(t_x, tc + 1000)
            if mk:
                b15['x_invalid'] = f'{attempt}회 X 넣기~확인 사이 표지 {mk[:2]}'
                step(f'B15 (2) 무효: {b15["x_invalid"]}')
                continue
            b15.update(x_local=x_local, t_home=t_home, pid_bg=pid_bg, x_attempt=attempt, x_wait=tc - t_x)
            break
        except Exception as ex:
            b15['x_error'] = str(ex).splitlines()[0]; break
    INFO('E9', f'B15 (3) 앞 load {load1()}')

    # ═════ B15 (3): R1 — Y 넣기 → 강제 실행 → session main → 앱을 앞으로 가져오기 전 로컬에 Y ═════════════════════
    try:
        if 'x_local' not in b15: raise AssertionError(f'(2) 를 끝내지 못함: {b15.get("x_error") or b15.get("x_invalid")}')
        r1 = None
        e11_tries = []   # 4회차: E11(시간만 넘음 + 구간 전환 기록) 회차 기록
        for attempt in (1, 2, 3):
            js_, _ = jobs()
            earliest = js_[0][1] if js_ and js_[0][1] else last_end + INTERVAL_MS
            wait_until_dev(earliest - 30000, 'B15 R1 Y 넣기 전')
            yt = Y0 if attempt == 1 else f'{Y20}-{attempt}'
            Y, t_y = insert(yt)
            tc, con, _ = db_copy()
            y_pre = local_has(con, Y)
            if pidof() != b15['pid_bg']: raise AssertionError('앱 프로세스가 바뀜(뒤에서 살아 있어야 함)')
            la = load1()
            r1 = run_and_judge('B15', f'R1-{attempt}', t_y, 'session main')
            r1.update(Y=Y, t_y=t_y, y_pre=y_pre, title=yt, attempt=attempt)
            b15.setdefault('first_fire', r1['t_fire'])   # 4회차: B14 「첫 실행 전 표지 0」은 첫 시도 기준
            if r1['invalid']:
                step(f'B15 (3) 무효 {attempt}회: {r1["invalid"]}')
                last_end = (wait_marker('end', r1['t_fire'] - 5000, 60000) or dev_ms())
                if attempt >= 2 and not e11_tries: break
                continue
            if r1.get('t_start') is None: break
            # Y 가 처음 보인 폴링 시작 시각 — 4회차: 한계 뒤에도 start+OBS_CAP 까지 지켜본다
            y_seen = None
            while True:
                tp, con, _ = db_copy()
                if local_has(con, r1['Y']): y_seen = tp; break
                if tp > r1['t_start'] + OBS_CAP: break
            r1['y_seen'] = y_seen
            r1['y_verdict'], r1['y_net'] = time_verdict(y_seen, r1['t_start'], PULL_LIMIT, f'B15 R1-{attempt} start→Y')
            r1['load'] = f'{la}→{load1()}'
            last_end = r1.get('t_end') or dev_ms()
            step(f"B15 (3) R1-{attempt}: start {r1['t_start']}(run -f{r1['t_start'] - r1['t_fire']:+d}ms, {r1['start_verdict']}, {net_desc(r1['start_net'], r1['t_fire'])}), "
                 f"표지 {r1.get('seq')}, end {r1.get('t_end')}, Y {y_seen}({r1['y_verdict']}, 구간 [start, +{PULL_LIMIT}] {net_desc(r1['y_net'], r1['t_start'])}), 호스트 load {r1['load']}")
            if 'e11' in (r1['start_verdict'], r1['y_verdict']) and r1.get('seq') == ['start', 'session main', 'end pulled']:
                e11_tries.append(attempt)
                if len(e11_tries) >= 2: break   # 같은 환경 문제 2회 연속 → H5 멈춤
                continue
            break
        b15['e11_tries'] = e11_tries
        if r1['invalid']: raise AssertionError(f'무효가 이어짐(환경 불확인): {r1["invalid"]}')
        if r1.get('t_start') is None:
            v, ch = time_verdict(None, r1['t_fire'], STEP_LIMIT)
            raise AssertionError(f'run -f 부터 {START_OBS_MS}ms 까지 start 표지 없음(동작 실패) (작업 {r1["jid"]}, cmd 「{r1["cmd"]}」, 구간 {net_desc(ch, r1["t_fire"])})')
        y_seen = r1['y_seen']
        b15['r1'] = r1
        # (4) 비행기 모드 → 기기 안 도달 불가 → 앱을 앞으로 → 화면에 Y
        airplane(True)
        tu = wait_reach(False, 20)
        adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity')
        nodes = wait_screen(lambda n: has(n, r1['title']), 30)
        on_screen = has(nodes, r1['title'])
        shot = screencap('b15-offline-front')
        t_off = airplane(False); t_on = wait_reach(True, 90)
        step(f'B15 (4) 뒤 비행기 모드 해제 → 기기 안 연결 {(t_on - t_off) if t_on else None}ms (기록)')
        seq_ok = r1.get('seq') == ['start', 'session main', 'end pulled']
        lim = None if y_seen is None else y_seen - r1['t_start']
        detail = (f"R1 {r1['attempt']}회째(앞선 E11 회차 {e11_tries}), (1) 홈(앞 창 런처) 뒤 {STEP_LIMIT}ms 기다림, (2) X 넣기 → {b15['x_wait']}ms 뒤 로컬 DB 에 X {'있음' if b15['x_local'] else '없음'}(무효 검사, 그 사이 표지 0, {b15['x_attempt']}회째), "
                  f"(3) Y 넣기(서버 확인, 직전 로컬에 Y {'있음' if r1['y_pre'] else '없음'}) → 작업 {r1['jid']} run -f(earliest{r1['t_fire'] - r1['earliest']:+d}ms, cmd 「{r1['cmd']}」) → start +{r1['t_start'] - r1['t_fire']}ms "
                  f"→ 표지 {r1.get('seq')}(end start{('%+d' % (r1['t_end'] - r1['t_start'])) if r1.get('t_end') else ' 없음'}ms) → start 부터 Y 처음 보인 폴링 {lim}ms(한계 {PULL_LIMIT}), "
                  f"구간 [run -f, +{STEP_LIMIT}] {net_desc(r1['start_net'], r1['t_fire'])}, 구간 [start, +{PULL_LIMIT}] {net_desc(r1['y_net'], r1['t_start'])}, 호스트 load {r1['load']}, pid 그대로, "
                  f"(4) 비행기 모드(기기 안 도달 불가 {tu is not None}) → 앞으로 → 화면에 Y {on_screen} [{shot}]")
        if b15['x_local']: FAIL('B15', '(2) 작업을 돌리지 않았는데 X 가 로컬 DB 에 있음(신호 없이가 아님) — ' + detail)
        elif not seq_ok: FAIL('B15', '(3) 표지 순서가 start → session main → end pulled 가 아님(동작) — ' + detail)
        elif r1['y_verdict'] == 'never': FAIL('B15', f'(3) start 부터 {OBS_CAP}ms 까지 Y 가 로컬 DB 에 오지 않음(동작, E11 면제 없음) — ' + detail)
        elif tu is None: FAIL('B15', '(4) 비행기 모드인데 기기 안에서 서버에 닿음 — ' + detail)
        elif not on_screen: FAIL('B15', '(4) 앞으로 온 화면에 Y 가 없음(동작) — ' + detail)
        elif 'late' in (r1['start_verdict'], r1['y_verdict']):
            FAIL('B15', f'(3) 시간 한계 넘음(run -f→start {r1["start_verdict"]}, start→Y {r1["y_verdict"]}), 구간 전환 기록 0 → 시간 실패 — ' + detail)
        elif 'e11' in (r1['start_verdict'], r1['y_verdict']):
            FAIL_E11('B15', f'(3) 시간 한계 넘음(run -f→start {r1["start_verdict"]}, start→Y {r1["y_verdict"]}) (확인 불가 E11, {len(e11_tries)}회 연속{" → H5 멈춤" if len(e11_tries) >= 2 else ""}) — ' + detail)
        else: PASS('B15', detail)
    except Exception as ex:
        FAIL('B15', f'{str(ex).splitlines()[0]}')
        try: airplane(False)
        except Exception: pass

    # ═════ B14 끝: 로그인 뒤 첫 실행(R1) 전까지 start 표지 없음 ════════════════════════════════════════════
    t_r1 = b15.get('first_fire') or (b15.get('r1') or {}).get('t_fire') or dev_ms()
    early = markers(t_login0, t_r1 - 1)
    if b14.get('ok') and not early:
        PASS('B14', b14['msg'] + f"; 로그인부터 첫 실행 run -f 까지 {t_r1 - t_login0}ms 동안 start 표지 0 (즉시 자동 첫 실행 없음)")
    else:
        FAIL('B14', b14.get('msg', '') + f"; 로그인~첫 실행 사이 표지 {early[:3]}")

    # ═════ B15 (5): R2 — 간격을 띄워 한 번 더 (기록) ═══════════════════════════════════════════════════
    try:
        t_home, f = go_home()
        # 4회차: 같은 경로 재측정값(기록) — R2 앞에 Y3 를 넣고 start → Y3 를 잰다. 판정에 쓰지 않는다.
        js_, _ = jobs()
        earliest = js_[0][1] if js_ and js_[0][1] else last_end + INTERVAL_MS
        wait_until_dev(earliest - 30000, 'B15(5) R2 Y3 넣기 전')
        Y3, t_y3 = insert(f'S3CA-y3-{STAMP}')
        la = load1()
        r2 = run_and_judge('B15(5)', 'R2', t_y3, 'session main')
        if r2['invalid'] is None and r2.get('t_end'): last_end = r2['t_end']
        else: last_end = wait_marker('end', last_end + 1, 120000) or dev_ms()
        y3_seen = None
        if r2['invalid'] is None and r2.get('t_start'):
            while True:
                tp, con, _ = db_copy()
                if local_has(con, Y3): y3_seen = tp; break
                if tp > r2['t_start'] + OBS_CAP: break
        if r2.get('t_start'): WINDOWS.append(('B15(5) R2 start→Y3 (기록)', r2['t_start'], PULL_LIMIT))
        y3 = (f"start→Y3 {(y3_seen - r2['t_start']) if y3_seen else None}ms, 구간 [start, +{PULL_LIMIT}] {net_desc(net_changes(r2['t_start'], r2['t_start'] + PULL_LIMIT), r2['t_start'])}"
              if r2.get('t_start') else '')
        INFO('B15(5)', f"R2 작업 {r2['jid']} run -f(earliest{r2['t_fire'] - r2['earliest']:+d}ms, cmd 「{r2['cmd']}」) → "
                       + (f"무효: {r2['invalid']}" if r2['invalid'] else f"start +{(r2['t_start'] or 0) - r2['t_fire']}ms, 표지 {r2.get('seq')}, end start{((r2.get('t_end') or 0) - (r2['t_start'] or 0)):+d}ms, {y3}, 호스트 load {la}→{load1()} (기록)"))
        b15['r2'] = r2
    except Exception as ex:
        INFO('B15(5)', f'R2 기록 못 함: {str(ex).splitlines()[0]}')

    # ═════ B16: R3 — 홈 → am kill → Z 넣기 → 강제 실행 → session storage → 앱 시작 전 로컬에 Z → 비행기 모드 → am start → 화면에 Z ═══
    try:
        r3 = None
        e11_tries3 = []   # 4회차
        for attempt in (1, 2, 3):
            js_, _ = jobs()
            earliest = js_[0][1] if js_ and js_[0][1] else last_end + INTERVAL_MS
            wait_until_dev(earliest - 45000, 'B16 R3 죽이기 전')
            t_home, f = go_home()
            if t_home is None: raise AssertionError(f'홈으로 보낸 뒤 앞 창이 런처가 아님({f})')
            time.sleep(1)
            how = kill_process()
            if not how: raise AssertionError('am kill·run-as kill 뒤에도 프로세스가 남음')
            zt = f'{Z0}-{attempt}'
            Z, t_z = insert(zt)
            tc, con, _ = db_copy()
            z_pre = local_has(con, Z)
            if pidof(): raise AssertionError('Z 를 넣는 사이 프로세스가 다시 떴음')
            la = load1()
            r3 = run_and_judge('B16', f'R3-{attempt}', t_z, 'session storage')
            r3.update(Z=Z, z_pre=z_pre, title=zt, how=how, attempt=attempt)
            if r3['invalid']:
                step(f'B16 무효 {attempt}회: {r3["invalid"]}')
                last_end = (wait_marker('end', r3['t_fire'] - 5000, 60000) or dev_ms())
                if attempt >= 2 and not e11_tries3: break
                continue
            if r3.get('t_start') is None: break
            z_seen = None   # 4회차: 한계 뒤에도 start+OBS_CAP 까지 지켜본다
            while True:
                tp, con, _ = db_copy()
                if local_has(con, r3['Z']): z_seen = tp; break
                if tp > r3['t_start'] + OBS_CAP: break
            r3['z_seen'] = z_seen
            r3['z_verdict'], r3['z_net'] = time_verdict(z_seen, r3['t_start'], PULL_LIMIT, f'B16 R3-{attempt} start→Z')
            r3['load'] = f'{la}→{load1()}'
            last_end = r3.get('t_end') or dev_ms()
            step(f"B16 R3-{attempt}: start {r3['t_start']}(run -f{r3['t_start'] - r3['t_fire']:+d}ms, {r3['start_verdict']}, {net_desc(r3['start_net'], r3['t_fire'])}), "
                 f"표지 {r3.get('seq')}, end {r3.get('t_end')}, Z {z_seen}({r3['z_verdict']}, {net_desc(r3['z_net'], r3['t_start'])}), 호스트 load {r3['load']}")
            if 'e11' in (r3['start_verdict'], r3['z_verdict']) and r3.get('seq') == ['start', 'session storage', 'end pulled']:
                e11_tries3.append(attempt)
                if len(e11_tries3) >= 2: break
                # 다음 시도는 위 루프가 다시 홈 → am kill 부터 한다(작업이 띄운 프로세스도 그때 죽인다)
                continue
            break
        if r3['invalid']: raise AssertionError(f'무효가 이어짐(환경 불확인): {r3["invalid"]}')
        if r3.get('t_start') is None:
            v, ch = time_verdict(None, r3['t_fire'], STEP_LIMIT)
            raise AssertionError(f'run -f 부터 {START_OBS_MS}ms 까지 start 표지 없음(동작 실패) (작업 {r3["jid"]}, cmd 「{r3["cmd"]}」, 구간 {net_desc(ch, r3["t_fire"])})')
        z_seen = r3['z_seen']
        b16_pid_after = pidof()
        airplane(True)
        tu = wait_reach(False, 20)
        adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity')
        nodes = wait_screen(lambda n: has(n, r3['title']), 60)
        on_screen = has(nodes, r3['title'])
        shot = screencap('b16-offline-start')
        t_off = airplane(False); t_on = wait_reach(True, 90)
        step(f'B16 뒤 비행기 모드 해제 → 기기 안 연결 {(t_on - t_off) if t_on else None}ms (기록)')
        seq_ok = r3.get('seq') == ['start', 'session storage', 'end pulled']
        lim = None if z_seen is None else z_seen - r3['t_start']
        detail = (f"R3 {r3['attempt']}회째(앞선 E11 회차 {e11_tries3}), 홈 → {r3['how']}(pidof 빈 것) → Z 넣기(서버 확인, 직전 로컬에 Z {'있음' if r3['z_pre'] else '없음'}) → 작업 {r3['jid']} run -f(earliest{r3['t_fire'] - r3['earliest']:+d}ms, cmd 「{r3['cmd']}」) "
                  f"→ start +{r3['t_start'] - r3['t_fire']}ms(새 프로세스) → 표지 {r3.get('seq')} → 앱 시작 전 start 부터 Z 처음 보인 폴링 {lim}ms(한계 {PULL_LIMIT}), "
                  f"구간 [run -f, +{STEP_LIMIT}] {net_desc(r3['start_net'], r3['t_fire'])}, 구간 [start, +{PULL_LIMIT}] {net_desc(r3['z_net'], r3['t_start'])}, 호스트 load {r3['load']} "
                  f"→ 비행기 모드(도달 불가 {tu is not None}) → am start → 화면에 Z {on_screen} [{shot}]")
        if not seq_ok: FAIL('B16', '표지 순서가 start → session storage → end pulled 가 아님(동작) — ' + detail)
        elif r3['z_verdict'] == 'never': FAIL('B16', f'start 부터 {OBS_CAP}ms 까지 Z 가 로컬 DB 에 오지 않음(동작, E11 면제 없음) — ' + detail)
        elif not on_screen: FAIL('B16', '앱을 끊긴 채 시작한 화면에 Z 가 없음(동작) — ' + detail)
        elif 'late' in (r3['start_verdict'], r3['z_verdict']):
            FAIL('B16', f'시간 한계 넘음(run -f→start {r3["start_verdict"]}, start→Z {r3["z_verdict"]}), 구간 전환 기록 0 → 시간 실패 — ' + detail)
        elif 'e11' in (r3['start_verdict'], r3['z_verdict']):
            FAIL_E11('B16', f'시간 한계 넘음(run -f→start {r3["start_verdict"]}, start→Z {r3["z_verdict"]}) (확인 불가 E11, {len(e11_tries3)}회 연속{" → H5 멈춤" if len(e11_tries3) >= 2 else ""}) — ' + detail)
        else: PASS('B16', detail)
        b16 = r3
    except Exception as ex:
        FAIL('B16', f'{str(ex).splitlines()[0]}')
        b16 = None
        try: airplane(False)
        except Exception: pass
    INFO('E9', f'B16 뒤 load {load1()}')

    # ═════ B13: 별도 엔진 초기화 (R1 session main, R3 session storage, 사이 FATAL 등 0) ═════════════════════
    r1 = b15.get('r1') or {}
    okm = r1.get('seq') == ['start', 'session main', 'end pulled'] and r1.get('bad') == 0
    oks = (b16 or {}).get('seq') == ['start', 'session storage', 'end pulled'] and (b16 or {}).get('bad') == 0
    msg = f"앱 뒤(살아 있음) R1 표지 {r1.get('seq')} 사이 FATAL·MissingPlugin·Unhandled {r1.get('bad')}, am kill 뒤 R3 표지 {(b16 or {}).get('seq')} 사이 {(b16 or {}).get('bad')}"
    (PASS if okm and oks else FAIL)('B13', msg)

    # B10 비고(호출자는 어느 결과든 WorkManager 에 성공을 돌려준다)의 기기 쪽 기록: WM-WorkerWrapper 의 Worker result 줄
    # 2회차: 다른 앱(Google 앱)의 WorkManager 줄도 같은 태그로 나와 이 앱의 작업(dev.fluttercommunity.workmanager 태그)만 센다.
    wr = [re.search(r'Worker result (\w+)', l).group(1) for l in lc_lines() if 'Worker result' in l and 'dev.fluttercommunity' in l]
    ends = [k for _, k in markers(0) if k.startswith('end')]
    INFO('B10-기기', f'WorkManager 결과 줄 {wr}, 끝 표지 {ends}')

    # ═════ B19: 1단계 logcat 청결 ═══════════════════════════════════════════════════════════════════
    report_windows()
    time.sleep(2)
    logcat.send_signal(signal.SIGTERM); logcat.wait(5)
    if netcat and netcat.poll() is None:
        netcat.send_signal(signal.SIGTERM); netcat.wait(5)
    lines = lc_lines()
    hits = [(i, l) for i, l in enumerate(lines) if any(p in l for p in BAD)]
    if hits:
        with open(os.path.join(ART, f'{PFX}-b19-hits.log'), 'w') as fh:
            for i, l in hits:
                fh.write('\n'.join(lines[max(0, i - 6): i + 8]) + '\n----\n')
        FAIL('B19', f'1단계 logcat 금지 패턴 {len(hits)}건 → harness/checks/artifacts/{PFX}-b19-hits.log (앞뒤를 읽어 판단)')
    else:
        all_mk = [k for _, k in markers(0)]
        PASS('B19', f'1단계(B14~B16) logcat {len(lines)}줄(-v epoch, flutter·AndroidRuntime·WM-*·JobScheduler + *:W, pm clear 전부터 백그라운드)에 금지 패턴 {len(BAD)}종 0건, 표지 {len(all_mk)}줄')
except EnvStop as ex:
    if str(ex): FAIL('E7', f'{ex} (확인 불가)')
    cleanup(); sys.exit(2)
except Exception as ex:
    FAIL('ENV', f'예상하지 못한 오류: {type(ex).__name__} {str(ex).splitlines()[0] if str(ex) else ""} (확인 불가)')
    cleanup(); sys.exit(2)
cleanup()
sys.exit(1 if failed else 3 if e11 else 0)
PY
