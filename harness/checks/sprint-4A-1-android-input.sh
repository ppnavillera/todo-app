#!/usr/bin/env bash
# 스프린트 4A-1 검수 3회차 — 안드로이드 입력 누락이 앱 탓인지 환경 탓인지 가른다(평가자 작성, 평가 2회차 필수 수정 2·사람 결정 2026-12-10 ③).
# 기준: cold boot 뒤 같은 1분 안에 같은 20자(@ 포함)를 빠른 추가 칸과 로그인 이메일 칸에 친다.
#   이메일 칸만 빠지면 → 앱 실패(criteria §1 「동작이 틀린 경우」), 둘 다 빠지면 → 환경(확인 불가), 둘 다 그대로면 → 입력 누락 없음.
# 이 확인만은 **한 번에 보내는** `adb shell input text '<20자>'` 를 그대로 쓴다(나눠 보내면 가를 수 없다, 사람 결정 ③ 단서).
# 순서(빠른 추가는 로그인, 이메일 칸은 로그아웃 상태에서만 열린다): 빠른 추가 ×2 → 로그아웃 → 이메일 칸 ×2. 매번 시각·load 기록.
# - SPRINT4A1_ANDROID=1 일 때만 돈다(그 밖에는 SKIP — 통과 근거 아님). 로그인은 사람 파일 android-login.sh 로만 한다(실패하면 그 출력 한 줄을 그대로 적고 멈춘다).
# - 치는 글은 계정이 아닌 시험 글이다. 빠른 추가는 저장하지 않고 닫는다.
# 출력: `PASS|FAIL INPUT …` 한 줄(판정) + INFO 줄. 환경이면 `INFO INPUT … 확인 불가` 와 종료 코드 2.
set -uo pipefail
if [ "${SPRINT4A1_ANDROID:-0}" != 1 ]; then
  echo "SKIP INPUT 안드로이드 입력 구분 — SPRINT4A1_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
bash "$HERE/sprint-4A-1-android-prep.sh" input-probe || true
python3 -I - "$ROOT" "$ART" "${ANDROID_SERIAL:-emulator-5554}" <<'PY'
import html, os, re, subprocess, sys, time
ROOT, ART, SERIAL = sys.argv[1:4]
PKG = 'io.github.ppnavillera.halilapp'
A = ['adb', '-s', SERIAL]
WANT = 'qzprobe1@example.com'   # 20자, @ 포함, 계정 아님
assert len(WANT) == 20
LOG = open(os.path.join(ART, 'sprint-4A-1-android-input.log'), 'w', encoding='utf-8')
def out(s): print(s, flush=True); LOG.write(s + '\n'); LOG.flush()
def adb(*a, timeout=60):
    r = subprocess.run(A + list(a), capture_output=True, text=True, timeout=timeout)
    return r.returncode, r.stdout
NODE_RE = re.compile(r'<node [^>]*>')
def dump(limit_s=30):
    t0 = time.time()
    while True:
        rc, o = adb('shell', 'uiautomator', 'dump', '/sdcard/s4a1-in.xml', timeout=60)
        if rc == 0 and 'dumped to' in o:
            _, x = adb('exec-out', 'cat', '/sdcard/s4a1-in.xml', timeout=30)
            ns = []
            for m in NODE_RE.finditer(x):
                t = m.group(0); g = lambda k: html.unescape((re.search(k + r'="([^"]*)"', t) or [None, ''])[1])
                b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', g('bounds'))
                if not b: continue
                x1, y1, x2, y2 = map(int, b.groups())
                ns.append((g('class').split('.')[-1], g('content-desc'), g('text'), (x1 + x2) // 2, (y1 + y2) // 2))
            return ns
        if time.time() - t0 > limit_s: return None
        time.sleep(0.5)
def has(ns, d): return any(n[1] == d for n in ns or [])
def find(ns, d): return next((n for n in ns or [] if n[1] == d), None)
def edit(ns): return next((n for n in ns or [] if n[0] == 'EditText'), None)
def tap(n): adb('shell', 'input', 'tap', str(n[3]), str(n[4]))
def wait(cond, s):
    end = time.time() + s
    while True:
        ns = dump()
        if ns is not None and cond(ns): return ns
        if time.time() > end: return ns
        time.sleep(0.4)
def shot(name):
    r = subprocess.run(A + ['exec-out', 'screencap', '-p'], capture_output=True, timeout=30)
    p = os.path.join(ART, f'sprint-4A-1-android-input-{name}.png'); open(p, 'wb').write(r.stdout)
    return f'artifacts/sprint-4A-1-android-input-{name}.png'
def emu_load():
    _, o = adb('shell', 'cat', '/proc/loadavg', timeout=20); return ' '.join(o.split()[:3])
T0 = None
rows = []
def type_once(kind, i):
    """칸(EditText)을 누르고 지운 뒤 20자를 한 번에 보내고 1초 뒤 칸 값을 읽는다."""
    global T0
    e = edit(dump())
    if not e: raise RuntimeError(f'{kind} 칸 없음')
    tap(e); time.sleep(0.6)
    adb('shell', 'input', 'keyevent', '123', *(['67'] * 40)); time.sleep(0.3)
    t = time.time(); T0 = T0 or t
    adb('shell', 'input', 'text', WANT)
    time.sleep(1.0)
    got = (edit(dump()) or (None, None, None))[2]
    ok = got == WANT
    h = os.getloadavg()[0]
    rows.append((kind, ok))
    # 빠짐(키 누락)과 바뀜(앱이 글을 고침)을 가르려고 읽은 값과 「친 글의 부분열인가」를 적는다(시험 글이라 값을 적어도 된다).
    def subseq(a, b):
        it = iter(b); return all(c in it for c in a)
    sub = got is not None and subseq(got, WANT)
    out(f'INFO INPUT {kind} {i}: +{t - T0:.1f}s 같음={ok} 길이={len(got) if got is not None else "-"}/20 읽은 값 「{got}」 부분열={sub} (호스트 load {h:.1f}, 에뮬레이터 load {emu_load()})')
    adb('shell', 'input', 'keyevent', '123', *(['67'] * 40)); time.sleep(0.3)
try:
    ns = wait(lambda n: has(n, '이메일로 로그인') or has(n, '메뉴 열기'), 60)
    if not has(ns, '메뉴 열기'):
        lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
        line = (lr.stdout.strip().splitlines() or [''])[-1]
        out(f'INFO INPUT android-login.sh 종료 {lr.returncode}: {line}')
        if lr.returncode != 0:
            out(f'INFO INPUT 로그인 실패로 멈춤 (확인 불가): 「{line}」'); sys.exit(2)
        ns = wait(lambda n: has(n, '메뉴 열기') and has(n, '빠른 추가 열기'), 60)
    # ── 빠른 추가 칸 ×2 ──
    for i in (1, 2):
        ns = wait(lambda n: has(n, '빠른 추가 열기'), 30)
        qa = find(ns, '빠른 추가 열기')
        if not qa: raise RuntimeError('「빠른 추가 열기」 없음')
        tap(qa)
        wait(lambda n: edit(n) is not None, 20); time.sleep(0.6)
        type_once('빠른 추가 칸', i)
        if i == 1: shot('quickadd')
        adb('shell', 'input', 'keyevent', '111'); time.sleep(0.6)   # 자판 닫기
        adb('shell', 'input', 'keyevent', '111'); time.sleep(0.8)   # 시트 닫기(저장하지 않음)
    # ── 로그아웃 ──
    ns = wait(lambda n: has(n, '메뉴 열기'), 20); tap(find(ns, '메뉴 열기'))
    ns = wait(lambda n: has(n, '설정'), 20); tap(find(ns, '설정'))
    ns = wait(lambda n: has(n, '로그아웃'), 20); tap(find(ns, '로그아웃'))
    ns = wait(lambda n: has(n, '이메일로 로그인'), 30)
    if not has(ns, '이메일로 로그인'): raise RuntimeError('로그아웃 뒤 첫 화면이 안 뜸')
    tap(find(ns, '이메일로 로그인'))
    wait(lambda n: edit(n) is not None, 20); time.sleep(0.6)
    # ── 로그인 이메일 칸 ×2 ──
    for i in (1, 2):
        type_once('로그인 이메일 칸', i)
        if i == 1: shot('email')
except Exception as ex:
    out(f'INFO INPUT 진행 실패: {type(ex).__name__} {str(ex).splitlines()[0] if str(ex) else ""} (확인 불가) → {shot("fail")}')
    sys.exit(2)
qa = [ok for k, ok in rows if k.startswith('빠른')]
em = [ok for k, ok in rows if k.startswith('로그인')]
span = f'처음~끝 {time.time() - T0:.0f}초'
if all(qa) and all(em):
    out(f'PASS INPUT 빠른 추가 칸 {sum(qa)}/2·로그인 이메일 칸 {sum(em)}/2 모두 20자 그대로 ({span}) — 입력 누락 없음')
elif all(qa) and not all(em):
    out(f'FAIL INPUT 로그인 이메일 칸만 빠짐(이메일 {sum(em)}/2, 빠른 추가 {sum(qa)}/2, {span}) → 앱 실패(criteria §1 동작이 틀림)')
    sys.exit(1)
elif not any(qa) and not any(em):
    out(f'INFO INPUT 두 칸 모두 빠짐(이메일 {sum(em)}/2, 빠른 추가 {sum(qa)}/2, {span}) → 환경(확인 불가)')
    sys.exit(2)
else:
    out(f'INFO INPUT 섞임(이메일 {sum(em)}/2, 빠른 추가 {sum(qa)}/2, {span}) → 가를 수 없음(확인 불가, 다시 잰다)')
    sys.exit(2)
PY
