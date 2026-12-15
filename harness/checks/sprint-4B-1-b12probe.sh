#!/usr/bin/env bash
# 스프린트 4B-1 검수 2회차 — 안드로이드 「상세를 닫은 뒤 로컬 DB 반영」 원자료 (평가자 작성, 판정 보조, passes 근거 아님).
# 계약 harness/contracts/sprint-4B-1.md A32(sync-contract A1, B12)·H-g(닫으면 예약된 저장을 바로 실행).
# 1회차 필수 수정 4(B12 약 3초)가 앱의 지연인지 평가자 도우미(close_detail: 뒤로가기 + 0.8초 + 덤프)의 시간인지 가르려고,
# 같은 앱·같은 오프라인 상태에서 세 갈래를 번갈아 여러 번 잰다. 시각은 모두 기기 시계(date +%s%3N), 복사는 run-as tar.
#   close  : 마지막 글자 묶음 → (자판이 떠 있으면 뒤로가기로 자판만 닫음) → 닫는 뒤로가기 → 곧바로 로컬 DB 폴링 (H-g 확인)
#   noclose: 마지막 글자 묶음 → (자판만 닫음) → 닫지 않고 폴링 (대조: 자동 저장 타이머만으로 언제 쓰이나)
#   helper : 1회차 B12 와 같은 도우미 edit_title_via_detail(값 확인 덤프 → close_detail) 뒤에야 폴링 (1회차 측정 재현)
# 단독(run-all) 실행은 SKIP·종료 0. SPRINT4B1_B12PROBE=1 과 에뮬레이터가 있을 때만 돈다. 앱은 로그인된 상태여야 한다
# (로그인 화면이면 사람 파일 android-login.sh 를 부른다). 계정 값·토큰을 출력하지 않는다. 만든 할 일은 끝에 R6 로 지운다.
# 출력: INFO 줄(원자료)과 마지막 SUMMARY 줄. 판정은 평가 파일에서 한다.
set -uo pipefail
if [ "${SPRINT4B1_B12PROBE:-0}" != 1 ]; then
  echo "SKIP B12PROBE — SPRINT4B1_B12PROBE=1 과 에뮬레이터가 있을 때만 돈다(판정 없음)"
  exit 0
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }

SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" \
SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
python3 -I - "$ROOT" "$ART" "${ANDROID_SERIAL:-emulator-5554}" "${B12PROBE_N:-4}" <<'PY'
import html, io, json, os, re, sqlite3, subprocess, sys, tarfile, tempfile, time, urllib.request, urllib.error, uuid
ROOT, ART, SERIAL, N = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
PKG = 'io.github.ppnavillera.halilapp'
A = ['adb', '-s', SERIAL]
URL, ANON = os.environ['SUPA_URL'].rstrip('/'), os.environ['SUPA_ANON']
HOST = re.sub(r'^https://([^/]+).*$', r'\1', URL)
EMAIL, PASSWORD = os.environ['U_EMAIL'], os.environ['U_PASSWORD']
for k in ('SUPA_URL', 'SUPA_ANON', 'U_EMAIL', 'U_PASSWORD'):
    os.environ.pop(k, None)
RUN = time.strftime('%Y%m%d-%H%M%S')
STEPS = open(os.path.join(ART, f'sprint-4B-1-b12probe-{RUN}.log'), 'w', encoding='utf-8')
TMP = tempfile.mkdtemp(prefix='s4b1-b12probe-')
class EnvStop(Exception): pass
def out(line): print(line, flush=True); STEPS.write(line + '\n'); STEPS.flush()
def step(msg): STEPS.write(f'[{time.strftime("%H:%M:%S")}] {msg}\n'); STEPS.flush()
def adb(*args, inp=None, timeout=120, binary=False):
    r = subprocess.run(A + list(args), input=inp, capture_output=True, timeout=timeout)
    return r.returncode, (r.stdout if binary else r.stdout.decode('utf-8', 'replace')), r.stderr.decode('utf-8', 'replace')
def dev_ms():
    return int(adb('shell', 'date', '+%s%3N', timeout=20)[1].strip())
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
        rc, o, _ = adb('shell', 'uiautomator', 'dump', '/sdcard/s4b1p-ui.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            _, xml, _ = adb('exec-out', 'cat', '/sdcard/s4b1p-ui.xml', timeout=30)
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
        time.sleep(0.3)
def tap(node): adb('shell', 'input', 'tap', str(node[3]), str(node[4]))
def screencap(name):
    try:
        _, png, _ = adb('exec-out', 'screencap', '-p', binary=True, timeout=30)
        p = os.path.join(ART, f'sprint-4B-1-b12probe-{RUN}-{name}.png'); open(p, 'wb').write(png); return p
    except Exception: return '(화면 없음)'
exec(subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/sprint-4B-1-android-lib.sh'), '--py'], capture_output=True, text=True).stdout, globals())
DBNAME = None
def db_copy():
    t = dev_ms()
    _, data, _ = adb('exec-out', 'run-as', PKG, 'sh', '-c', f'cd app_flutter && tar cf - {DBNAME}*', binary=True, timeout=60)
    d = tempfile.mkdtemp(dir=TMP)
    with tarfile.open(fileobj=io.BytesIO(data)) as tf:
        tf.extractall(d, filter='data')
    con = sqlite3.connect(os.path.join(d, DBNAME))
    return t, dev_ms(), con
def local_title(con, tid):
    r = con.execute('SELECT title FROM tasks WHERE id = ?', (tid,)).fetchone()
    return r[0] if r else None
def ime_shown():
    _, o, _ = adb('shell', 'dumpsys', 'input_method', timeout=30)
    return 'mInputShown=true' in o
def reach_once():
    _, o, _ = adb('shell', 'read -r h; t=$(date +%s%3N); nc -z -w 2 "$h" 443 </dev/null >/dev/null 2>&1; echo "$? $t"', inp=HOST.encode(), timeout=30)
    code, t = o.split(); return int(t), code == '0'
def airplane(on):
    adb('shell', 'cmd', 'connectivity', 'airplane-mode', 'enable' if on else 'disable')
def loads():
    try:
        h = re.search(r'averages?:\s*([\d.]+)', subprocess.run(['uptime'], capture_output=True, text=True).stdout).group(1)
        return f'호스트 {h} 기기 {adb("shell", "cat", "/proc/loadavg", timeout=20)[1].split()[0]}'
    except Exception: return '?'
def poll_until(tid, want, base, cap=20000):
    """want 가 로컬 DB 에 처음 보이는 복사의 (시작, 끝) — base 기준 ms. 복사 목록도 돌려준다."""
    copies = []
    while dev_ms() - base < cap:
        a, b, con = db_copy(); v = local_title(con, tid)
        copies.append((a - base, b - base, v == want))
        if v == want: return a - base, b - base, copies
    return None, None, copies

tok = None; tid = None
results = {'close': [], 'noclose': [], 'helper': []}
try:
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise EnvStop(f'토큰 HTTP {st}')
    tok, uid = j['access_token'], j['user']['id']
    DBNAME = f'todo_{uid}.sqlite'
    _, inbox = http('GET', '/rest/v1/lists?select=id&is_inbox=eq.true', None, tok)
    adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity', timeout=60)
    nodes = wait_screen(lambda n: has_name(n, '받은편지함 화면') or has_name(n, '이메일로 로그인'), 90)
    if has_name(nodes, '이메일로 로그인'):
        lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
        step(f'android-login.sh {lr.returncode}: {(lr.stdout.strip().splitlines() or [""])[-1]}')
        if lr.returncode != 0: raise EnvStop('android-login.sh 실패')
    S = str(int(time.time()))[-5:]
    cur = f'S4B1B{S}'
    tid = str(uuid.uuid4())
    st, _ = http('POST', '/rest/v1/tasks', {'id': tid, 'list_id': inbox[0]['id'], 'title': cur, 'sort_order': -60}, tok, 'return=representation')
    if st not in (200, 201): raise EnvStop(f'REST 넣기 {st}')
    if not has_name(wait_screen(lambda n: has_name(n, f'{cur} 열기'), 60), f'{cur} 열기'): raise EnvStop('준비한 행이 화면에 안 보임')
    out(f'INFO B12PROBE 시작 load {loads()}, 반복 {N}번 × 세 갈래')
    airplane(True)
    for _ in range(40):
        if not reach_once()[1]: break
        time.sleep(0.3)
    else: raise EnvStop('비행기 모드인데 기기 안에서 서버에 닿음')
    seq = 0
    for i in range(N):
        for kind in ('close', 'noclose', 'helper'):
            seq += 1
            new = f'S4B1B{S}-{seq:02d}{kind[0]}'
            if kind == 'helper':
                t0 = edit_title_via_detail(cur, new)
                lc = dict(LAST_CLOSE); ret = lc.get('returned')
                a, b, copies = poll_until(tid, new, t0)
                rec = dict(seq=seq, kind=kind, 마지막입력=lc.get('typed', 0) - t0, 값확인끝=lc.get('verified', 0) - t0,
                           뒤로가기=[x - t0 for x in lc.get('presses', [])], 닫은것=lc.get('closed_by'), 도우미반환=(ret - t0 if ret else None),
                           처음복사시작=copies[0][0] if copies else None, 값2복사시작=a, 값2복사끝=b, 복사수=len(copies), 첫복사에이미=bool(copies and copies[0][2]))
            else:
                nodes = open_detail_by_row(cur)
                e_ = next((x for x in nodes or [] if x[0] == 'EditText' and x[2] == cur), None)
                if not e_: raise AssertionError('상세 제목 칸이 덤프에 없음')
                tap(e_); time.sleep(0.6)
                adb('shell', 'input', 'keyevent', '123', *(['67'] * (len(new) + len(cur) + 20))); time.sleep(0.3)
                for k in range(0, len(new), 4):
                    adb('shell', 'input', 'text', new[k:k + 4]); time.sleep(0.2)
                t_typed = dev_ms()
                kb = ime_shown(); t_kb = None
                if kb:
                    t_kb = dev_ms(); adb('shell', 'input', 'keyevent', '4')
                    for _ in range(20):
                        if not ime_shown(): break
                if kind == 'close':
                    t0 = dev_ms(); adb('shell', 'input', 'keyevent', '4')
                    a, b, copies = poll_until(tid, new, t0)
                    still = detail_open(wait_screen(lambda n: not detail_open(n), 6))
                    rec = dict(seq=seq, kind=kind, 마지막입력=t_typed - t0, 자판닫기=(t_kb - t0 if t_kb else None), 닫는뒤로가기=0,
                               값2복사시작=a, 값2복사끝=b, 복사수=len(copies), 첫복사에이미=bool(copies and copies[0][2]), 닫힌뒤상세남음=still,
                               마지막입력기준_도착=(None if a is None else a - (t_typed - t0)))
                    if still: close_detail()
                else:
                    a, b, copies = poll_until(tid, new, t_typed)
                    rec = dict(seq=seq, kind=kind, 기준='마지막 입력 묶음 보낸 뒤', 자판닫기=(t_kb - t_typed if t_kb else None),
                               값2복사시작=a, 값2복사끝=b, 복사수=len(copies), 첫복사에이미=bool(copies and copies[0][2]))
                    close_detail()
            if rec.get('값2복사시작') is None:
                fin = local_title(db_copy()[2], tid)
                rec['로컬최종값'] = fin
                out(f'INFO B12PROBE {json.dumps(rec, ensure_ascii=False)} — 값2 가 {20000}ms 안에 안 보임(입력 누락이면 무효) → {screencap(f"miss-{seq}")}')
                cur = fin or cur
            else:
                out(f'INFO B12PROBE {json.dumps(rec, ensure_ascii=False)} load {loads()}')
                results[kind].append(rec['값2복사시작'])
                cur = new
            time.sleep(1.0)
    def stat(v):
        return f'n={len(v)} 최소 {min(v)} 중앙 {sorted(v)[len(v)//2]} 최대 {max(v)}' if v else 'n=0'
    out(f'SUMMARY B12PROBE close(닫는 뒤로가기 → 값2 복사 시작) {stat(results["close"])} ms / '
        f'noclose(마지막 입력 → 값2, 닫지 않음) {stat(results["noclose"])} ms / helper(닫는 뒤로가기 → 도우미 반환 뒤 첫 값2 복사) {stat(results["helper"])} ms')
except EnvStop as e:
    out(f'INFO ENV 확인 불가: {e}')
except Exception as e:
    out(f'INFO B12PROBE 진행 실패: {str(e).splitlines()[0] if str(e) else type(e).__name__} → {screencap("fail")}')
finally:
    try:
        airplane(False)
        for _ in range(60):
            if reach_once()[1]: break
            time.sleep(0.5)
    except Exception: pass
    if tok and tid:
        time.sleep(5)
        http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': [tid], 'p_skip_trash': True}, tok)
PY
