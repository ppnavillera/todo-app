#!/usr/bin/env bash
# 스프린트 4B-3 검수 3회차 안드로이드 검사 (평가자 작성): 수정 회차 2 가 고친 화면 폭·자판·뒤로가기와 기기의 A26.
#   TAG-411   : 세로. 태그 단추 → 자판이 뜨고 친 글이 태그 칸에 들어가며 칸·막대가 자판 위에 있다.
#   LAND-<회전>: 폭 914dp 가로 양방향. 목록 여백, 팝업에서 제목·본문·태그 칸에 자판을 올려도 넘치지 않고 칸이 보임, 자판을 내리면 막대가 돌아옴.
#   WIDE-<회전>: 폭 1200dp(밀도 320) 가로 양방향. 패널 유무에 따른 목록 여백, 막대 ≤ 내비게이션 바, 태그 칸 ≤ 자판.
#   BACK      : 1200 옆 패널의 뒤로가기(열림·치던 글 저장·태그 칸·⋮ 시트·대화상자·빈 새 할 일 정리·닫힌 뒤 홈).
#   A26-DEV   : 큰 파일을 올리는 중 비행기 모드 → 안내, 화면 녹화에 끝난 줄 없음, 복구 뒤 서버 행 0, 다시 올리기 성공.
# SPRINT4B3_R3_ANDROID=1 일 때만 돈다(그 밖에는 SKIP + exit 0, 통과 근거 아님). SPRINT4B3_ONLY=TAG,LAND,WIDE,BACK,A26 로 고른다.
# 도우미는 sprint-4B-3-android.sh 의 앞부분(함수 정의)을 그대로 읽어 쓴다. 로그인은 android-login.sh 로만. 밀도·방향·비행기 모드는 끝에(중단돼도) 되돌린다.
# 출력: `PASS|FAIL|INFO <줄> <사유>`. FAIL 1, 환경 2.
set -uo pipefail
if [ "${SPRINT4B3_R3_ANDROID:-0}" != 1 ]; then
  echo "SKIP R3 안드로이드 — SPRINT4B3_R3_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
APK="$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk"
[ -f "$APK" ] || { echo "FAIL R3 디버그 apk 가 없음 (확인 불가)"; exit 2; }
(cd "$HERE" && node sprint-4B-3-png.mjs "$ART/harness-attach-android.png") >/dev/null
restore() {
  adb -s "${ANDROID_SERIAL:-emulator-5554}" shell cmd connectivity airplane-mode disable
  adb -s "${ANDROID_SERIAL:-emulator-5554}" shell wm density reset
  adb -s "${ANDROID_SERIAL:-emulator-5554}" shell settings put system user_rotation 0
}
trap restore EXIT
export SPRINT4B3_ANDROID_PFX="${SPRINT4B3_ANDROID_PFX:-sprint-4B-3-r3-android}"

SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" \
SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
python3 -I - "$ROOT" "$ART" "$APK" "${ANDROID_SERIAL:-emulator-5554}" <<'PY'
import sys
src = open(sys.argv[1] + '/harness/checks/sprint-4B-3-android.sh', encoding='utf-8').read()
exec(src.split("<<'PY'\n", 1)[1].split('\nclass Done(Exception)', 1)[0], globals())
ONLY = [x for x in os.environ.get('SPRINT4B3_ONLY', '').split(',') if x]
want = lambda k: not ONLY or k in ONLY
def sh(*a): return adb('shell', *a, timeout=60)[1]
def size():
    m = re.search(r'cur=(\d+)x(\d+)', sh('dumpsys', 'window', 'displays')); return (int(m.group(1)), int(m.group(2))) if m else (0, 0)
def rotate(r, density=None):
    if density: sh('wm', 'density', str(density))
    else: sh('wm', 'density', 'reset')
    sh('settings', 'put', 'system', 'accelerometer_rotation', '0'); sh('settings', 'put', 'system', 'user_rotation', str(r)); time.sleep(3)
    w, h = size(); m = re.search(r'mRotation=(?:ROTATION_)?(\d+)', sh('dumpsys', 'window', 'displays'))
    if (r in (1, 3)) != (w > h): raise EnvStop(f'회전이 안 됨: 바란 {r}, 화면 {w}x{h}')
    step(f'회전 {r} 밀도 {density or "기본"} 화면 {w}x{h} 기록된 회전 {m and m.group(1)}'); return w, h
def ime_top():  # 카메라 구멍이 왼쪽이면 자판 창이 x=0 에서 시작하지 않는다
    m = re.search(r'type=ime frame=\[\d+,(\d+)\]\[\d+,\d+\][^\n]*visible=true', sh('dumpsys', 'window')); return int(m.group(1)) if m else None
def back(): sh('input', 'keyevent', '4'); time.sleep(1.3)
def overflow():
    o = adb('logcat', '-d', timeout=60)[1]; return len(re.findall(r'overflowed by', o))
def clearlog(): adb('logcat', '-c')
# 이 기기의 덤프에서 상세 칸은 이름(content-desc)이 아니라 값으로 찾는다(4B-1 라이브러리와 같은 방식)
KEY = {'상세 제목': 'harness-s4b3-R3', '상세 본문': 'body line'}
def field(n, name): return next((x for x in n or [] if x[0] == 'EditText' and KEY[name][:6] in (x[2] or '')), None)
def tagfield(n): return next((x for x in n or [] if x[0] == 'EditText' and x[6]), None)
def restart():
    sh('am', 'force-stop', PKG); sh('am', 'start', '-W', '-n', f'{PKG}/.MainActivity')
    wait_screen(lambda n: has_name(n, '메뉴 열기') or has_name(n, '메뉴 전체'), 60)
def golist():
    n = wait_screen(lambda n: has_name(n, '메뉴 열기') or has_name(n, '메뉴 전체'), 60)
    if has_name(n, '메뉴 열기'): tap(find_name(n, '메뉴 열기'))
    else:  # 넓은 화면의 고정 메뉴: 높이가 낮으면 목록이 아래에 있어 메뉴를 굴린다
        for _ in range(4):
            if has_name(dump(), f'메뉴 S4R3{S}'): break
            sh('input', 'swipe', '420', '780', '420', '420', '400'); time.sleep(1)
    n = wait_screen(lambda n: has_name(n, f'메뉴 S4R3{S}'), 60); m = find_name(n, f'메뉴 S4R3{S}')
    if not m: raise AssertionError('시험 목록이 메뉴에 없음')
    tap(m); n = wait_screen(lambda n: has_name(n, f'{T} 열기'), 40)
    if not has_name(n, f'{T} 열기'): raise AssertionError('시험 할 일 행이 없음')
    return n
def sect(k, fn):
    if not want(k): return
    try: fn()
    except EnvStop: raise
    except Exception as e:
        import traceback; step(traceback.format_exc()); FAIL(k, f'진행 실패: {str(e).splitlines()[0] if str(e) else type(e).__name__} → {screencap("fail-" + k.lower())}')

def tag411():
    rotate(0); restart(); golist(); open_detail_by_row(T); time.sleep(0.8); clearlog()
    tap(find_name(dump(), '태그 입력')); time.sleep(1.8); ime = ime_shown(); top = ime_top()
    sh('input', 'text', 'ab12'); time.sleep(0.8); n = dump(); f = tagfield(n); p = screencap('tag-411')
    ttl = next((x[2] for x in n or [] if x[0] == 'EditText' and (x[2] or '').startswith('harness')), None)
    ok = ime and f and f[2] == 'ab12' and top and f[5][3] <= top and not overflow()
    back(); a = (ime_shown(), detail_open(dump())); back(); n2 = dump(); b = (has_name(n2, '태그 입력'), detail_open(n2));
    (PASS if ok and a == (False, True) else FAIL)('TAG-411', f'단추 한 번 → 자판 {ime}(위 끝 {top}), 칸 {f and (f[2], f[5])}, 제목 {ttl}, 넘침 {overflow()}; 뒤로 1번 → (자판, 상세) {a}, 2번 → (막대 돌아옴, 상세) {b} → {p}')
    if detail_open(dump()): close_detail()

def gaps(n, w, dens):
    r = find_name(n, f'{T} 열기')[5]; menu = [x[5] for x in n if (x[1] or '').startswith('메뉴 ')]; px = dens / 160
    return r, menu and max(m[2] for m in menu), px

def fields_ime(tagk, names_):
    """칸마다 눌러 자판을 올리고, 칸이 자판 위에 보이는지·넘침·막대 복귀를 본다."""
    res = []; good = True
    for nm in names_:
        n = dump(); clearlog()
        if nm == '태그': tap(find_name(n, '태그 입력'))
        else:
            e = field(n, nm)
            if not e: raise AssertionError(f'{nm} 칸을 덤프에서 못 찾음: {[(x[2], x[5]) for x in n or [] if x[0] == "EditText"]}')
            tap(e)
        time.sleep(2.2); up = ime_shown(); top = ime_top(); sh('input', 'text', 'Q7'); time.sleep(1.0); n = dump(); f = tagfield(n)
        shot = screencap(f'{tagk}-{ {"상세 제목": "title", "상세 본문": "body", "태그": "tag"}[nm]}-ime'); of = overflow()
        ok = up and top and f and 'Q7' in (f[2] or '') and f[5][1] >= 0 and f[5][1] < top and (f[5][3] <= top + 4 or nm == '상세 본문') and of == 0
        back(); time.sleep(0.8); m = dump(); bar = [k for k in (('태그 입력',) if nm != '태그' else ()) + ('상세 더보기',) if has_name(m, k)]
        if nm == '태그':
            tap(tagfield(m) or next(x for x in m if x[0] == 'EditText' and 'Q7' in (x[2] or ''))); time.sleep(1.5); sh('input', 'keyevent', '67', '67'); time.sleep(.4); back()
        ok = ok and len(bar) == (1 if nm == '태그' else 2); good = good and ok
        res.append(f'{nm}: 자판 {up} 위 끝 {top}, 칸 {f and f[5]} 값 {f and f[2][-12:]}, 넘침 {of}, 자판 내린 뒤 {bar}, 화면 {shot.split("/")[-1]} → {ok}')
    return good, res

def land(rot):
    def run():
        w, h = rotate(rot); restart(); n = golist(); time.sleep(1); screencap(f'land{rot}-list'); r, menu, px = gaps(n, w, 420)
        cut = re.findall(r'type=displayCutout frame=(\[\S+\])', sh('dumpsys', 'window'))[:1]
        out(f'INFO LAND-{rot} 화면 {w}x{h} 구멍 {cut}, 메뉴 오른쪽 끝 {menu}, 목록 행 {r} → 화면 오른쪽까지 {w - r[2]}px')
        open_detail_by_row(T); time.sleep(1); screencap(f'land{rot}-detail'); ok, res = fields_ime(f'land{rot}', ('상세 제목', '상세 본문', '태그'))
        (PASS if ok else FAIL)(f'LAND-{rot}', ' / '.join(res))
        reset_task()
    return run
def reset_task():
    for _ in range(4):
        if not detail_open(dump()): break
        back()
    http('PATCH', f'/rest/v1/tasks?id=eq.{t["id"]}', {'title': T, 'content': 'body line'}, tok); time.sleep(3)

def wide(rot):
    def run():
        w, h = rotate(rot, 320); restart(); n = golist(); time.sleep(1); screencap(f'wide{rot}-list'); r0, menu, px = gaps(n, w, 320)
        open_detail_by_row(T); time.sleep(1.2); n = dump(); screencap(f'wide{rot}-panel'); r1, _, _ = gaps(n, w, 320); _, nb = bars()
        d = find_name(n, '할 일 상세'); bar = {k: find_name(n, k)[5] for k in BARN if find_name(n, k)}
        n_ok = len(bar) == 3 and all(b[3] <= nb for b in bar.values())
        for k in BARN[1:2]:
            tap(find_name(n, k)); time.sleep(1.2); m = dump(); n_ok = n_ok and has_name(m, '텍스트로 변환'); x = find_name(m, '텍스트로 변환')
            if x: tap(x); time.sleep(1.2)
        (PASS if n_ok else FAIL)(f'WIDE-{rot}-NAV', f'화면 {w}x{h}, 내비게이션 바 위 끝 {nb}, 막대 {bar}, 체크리스트 단추 가운데 탭 들음')
        left0, left1 = r0[0] - menu, r1[0] - menu; right0 = w - r0[2]; right1 = (d[5][0] - r1[2]) if d else None
        out(f'INFO WIDE-{rot} 목록 행 여백(px): 패널 없음 왼쪽(메뉴 줄 끝에서) {left0}·오른쪽(화면 끝까지) {right0}; 패널 있음 왼쪽 {left1}·패널까지 {right1}, 상세 {d and d[5]}, 첫 행 {r0} → {r1}')
        ok, res = fields_ime(f'wide{rot}', ('상세 제목', '상세 본문', '태그')); (PASS if ok else FAIL)(f'WIDE-{rot}-IME', ' / '.join(res)); reset_task()
    return run

def backs():
    rotate(1, 320); restart(); golist(); res = {}
    here = lambda: resumed().startswith(PKG)
    open_detail_by_row(T); time.sleep(1); back(); n = dump(); res['열린 패널'] = here() and not detail_open(n)
    open_detail_by_row(T); time.sleep(1); e = field(dump(), '상세 제목'); tap(e); time.sleep(1.5); sh('input', 'keyevent', '123'); sh('input', 'text', 'Z9'); back(); a = detail_open(dump()); back(); n = dump()
    saved = until(lambda: (task(tok, t['id'], 'title') or {}).get('title') == T + 'Z9', 15); res['치던 글'] = bool(a and here() and not detail_open(n) and saved); reset_task(); golist()
    open_detail_by_row(T); time.sleep(1); tap(find_name(dump(), '태그 입력')); time.sleep(1.8); k = 0
    while k < 3 and detail_open(dump()): back(); k += 1
    res[f'태그 칸(뒤로 {k}번)'] = here() and not detail_open(dump())
    open_detail_by_row(T); time.sleep(1); tap(find_name(dump(), '상세 더보기')); wait_screen(lambda n: has_name(n, '첨부'), 10); time.sleep(.5); back(); n = dump(); res['⋮ 시트만 닫힘'] = here() and detail_open(n) and not has_name(n, '노트로 변환')
    open_card(); back(); n = dump(); res['대화상자만 닫힘'] = here() and detail_open(n) and not has_name(n, '사진 선택')
    old = {r['id'] for r in http('GET', f'/rest/v1/tasks?select=id&list_id=eq.{LID}', None, tok)[1]}
    tap(find_name(dump(), '상세 더보기')); n = wait_screen(lambda n: has_name(n, '더 보기'), 15); tap(find_name(n, '더 보기')); n = wait_screen(lambda n: has_name(n, '저장 후 추가'), 15); tap(find_name(n, '저장 후 추가'))
    new = until(lambda: next(iter({r['id'] for r in http('GET', f'/rest/v1/tasks?select=id&list_id=eq.{LID}', None, tok)[1]} - old), None), 20); time.sleep(1.5); k = 0
    while k < 3 and detail_open(dump()): back(); k += 1
    gone = until(lambda: task(tok, new, 'id') is None, 20) if new else None; res[f'빈 새 할 일 정리(뒤로 {k}번)'] = bool(new and gone and here());
    if new: ids.append(new)
    open_detail_by_row(P_); time.sleep(1); n = dump(); c = find_name(n, f'하위 {C_} 열기') or next((x for x in n if C_ in ((x[1] or '') + (x[2] or '')) and x[5][0] > 1300), None)
    if c:
        tap(c); time.sleep(1.5); n = dump(); ttl = lambda n: [x[2] for x in n or [] if x[0] == 'EditText' and x[2] in (P_, C_)]; t1 = ttl(n); k0 = ime_shown()
        if k0: back(); t1 = t1 + ttl(dump())  # 자판이 떠 있으면 첫 번은 자판만 닫는다(안드로이드 관례)
        back(); t2 = ttl(dump()); k1 = ime_shown(); back(); t3 = detail_open(dump())
        out(f'INFO BACK 하위: 들어간 뒤 자판 {k0}, 제목 {t1} → 뒤로 → {t2}(자판 {k1}) → 뒤로 → 상세 {t3}')
        res['하위에서 한 단계씩'] = set(t1) == {C_} and t2 == [P_] and not t3 and here()
    else: out(f'INFO BACK 하위 줄을 못 찾음: {[x[1] for x in n if x[1] and x[5][0] > 1300][:20]}'); back()
    screencap('back-end'); back(); time.sleep(1); res['닫힌 뒤 뒤로가기는 홈'] = not here(); sh('am', 'start', '-n', f'{PKG}/.MainActivity'); time.sleep(2)
    (PASS if all(res.values()) else FAIL)('BACK-1200', str(res))

def a26():
    global FNAME, FDATA, FSHA
    small = (FNAME, FDATA, FSHA); rotate(0); normalize('A26 앞'); restart(); golist()
    FNAME = 'harness-attach-big.bin'; FDATA = os.urandom(9 * 1024 * 1024); FSHA = hashlib.sha256(FDATA).hexdigest(); p = os.path.join(TMP, FNAME); open(p, 'wb').write(FDATA)
    adb('push', p, f'/sdcard/Download/{FNAME}'); adb('push', os.path.join(ART, small[0]), f'/sdcard/Download/{small[0]}'); sh('content', 'call', '--uri', 'content://media', '--method', 'scan_volume', '--arg', 'external_primary'); time.sleep(3)
    open_detail_by_row(T); time.sleep(1); open_picker('파일')
    rec = subprocess.Popen(A + ['shell', 'screenrecord', '--time-limit', '60', '--bit-rate', '6000000', '/sdcard/s4r3-a26.mp4']); time.sleep(1.5)
    t0 = pick_try(1)
    if t0 is None: rec.terminate(); raise EnvStop('선택 창에서 큰 파일을 못 찾음')
    row = until(lambda: atts(t['id']), 15, 0.1); t_row = time.time() - t0; time.sleep(0.4)
    sh('cmd', 'connectivity', 'airplane-mode', 'enable'); t_air = time.time() - t0; time.sleep(1.0)
    n = dump(); up = [x[1] for x in n or [] if (x[1] or '').startswith(f'첨부 {FNAME}')]; screencap('a26-uploading')
    objs = objects(f'{uid}/{t["id"]}'); nt = []; end = time.time() + 45; last = None
    while time.time() < end:
        n = dump() or []; nt = nt or notices(n); last = [x[1] for x in n if (x[1] or '').startswith(f'첨부 {FNAME}')]
        if not last: break
    screencap('a26-after'); srv = len(atts(t['id'])); time.sleep(2)
    sh('cmd', 'connectivity', 'airplane-mode', 'disable'); t1 = time.time()
    net = until(lambda: adb('shell', 'nc -w 2 -z 1.1.1.1 443 >/dev/null 2>&1 && echo ok')[1].strip() == 'ok', 60, 0.5); tn = time.time()
    zero = until(lambda: not atts(t['id']), 45, 0.5); tz = time.time()
    time.sleep(3)  # 다시 연결된 뒤 당겨오기까지 녹화에 담는다
    subprocess.run(A + ['shell', 'pkill', '-2', 'screenrecord']); rec.wait(30); adb('pull', '/sdcard/s4r3-a26.mp4', os.path.join(ART, f'{PFX}-a26.mp4'))
    FNAME, FDATA, FSHA = small; time.sleep(2)
    if not detail_open(dump()): open_detail_by_row(T); time.sleep(1)
    open_picker('파일'); t2 = pick_try(1); ms, polls, r = wait_server(t['id'], t2) if t2 else (None, 0, None); n = wait_screen(lambda n: has_name(n, f'첨부 {FNAME}'), 10); screencap('a26-again'); again = has_name(n, f'첨부 {FNAME}')
    out(f'INFO A26-DEV 시각: 고름→행 {t_row:.1f}s, →비행기 {t_air:.1f}s, 해제→실제 연결 {tn - t1:.1f}s, 끊긴 때 객체 {objs}')
    # 안내는 1.8초만 떠서 덤프가 놓친다. 「올리는 중」 줄·안내·끝난 줄 0 은 녹화 프레임으로 평가자가 판정한다(이 줄의 PASS 는 나머지 조건만).
    ok = bool(row) and not last and srv and net and zero and ms and again
    (PASS if ok else FAIL)('A26-DEV', f'올리는 중 줄 {up} → 비행기 모드 → 줄 {last}, 안내 {nt}, 끊긴 동안 서버 행 {srv}, 연결 뒤 서버 행 0 {bool(zero)}({tz - tn:.1f}s), 다시 올리기 {ms}ms·줄 {again}. 녹화 {PFX}-a26.mp4 (끝난 줄이 잠깐 보였는지는 프레임으로 판정)')
    sh('rm', '-f', '/sdcard/s4r3-a26.mp4', '/sdcard/Download/harness-attach-big.bin'); close_detail()

tok = None; ids = []; LID = None; start_plan = None
T = f'harness-s4b3-R3{S}'; P_ = f'Par{S}'; C_ = f'Kid{S}'
try:
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise EnvStop(f'TEST_EMAIL REST 토큰 HTTP {st}')
    tok, uid = j['access_token'], j['user']['id']
    st, prof = http('GET', '/rest/v1/entitlements?select=plan', None, tok); start_plan = ((prof or [{}])[0] or {}).get('plan') or 'free'; set_plan('free')
    st, j = http('POST', '/rest/v1/lists', {'name': f'S4R3{S}', 'sort_order': 953}, tok, 'return=representation'); LID = j[0]['id']
    def mk(row):
        st, j = http('POST', '/rest/v1/tasks', {'list_id': LID, **row}, tok, 'return=representation')
        if st not in (200, 201): raise EnvStop(f'준비 행 HTTP {st}')
        ids.append(j[0]['id']); return j[0]
    t = mk({'title': T, 'content': 'body line', 'sort_order': 1}); par = mk({'title': P_, 'sort_order': 2}); mk({'title': C_, 'sort_order': 3, 'parent_id': par['id']})
    if os.environ.get('SPRINT4B3_ANDROID_KEEP') != '1':
        rotate(0); rc, o, _ = adb('install', '-r', APK, timeout=300)
        if rc != 0 or 'Success' not in o: raise EnvStop('adb install 실패')
        sh('pm', 'clear', PKG); sh('am', 'start', '-W', '-n', f'{PKG}/.MainActivity'); wait_screen(lambda n: has_name(n, '이메일로 로그인') or has_name(n, '메뉴 열기'), 90)
        lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400); step(f'android-login {lr.returncode}')
        if lr.returncode != 0: raise EnvStop(f'android-login.sh 종료 {lr.returncode}')
    sect('TAG', tag411)
    for r in (1, 3): sect('LAND', land(r))
    for r in (1, 3): sect('WIDE', wide(r))
    sect('BACK', backs); sect('A26', a26)
except EnvStop as e:
    out(f'INFO ENV 확인 불가: {e} → {screencap("env")}'); failed = None
except Exception as e:
    import traceback; step(traceback.format_exc()); FAIL('R3', f'진행 실패: {str(e).splitlines()[0] if str(e) else type(e).__name__} → {screencap("fail")}')
finally:
    adb('shell', 'cmd', 'connectivity', 'airplane-mode', 'disable')
    if tok:
        normalize('끝')
        if ids: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': list(dict.fromkeys(ids)), 'p_skip_trash': True}, tok)
        if LID: http('POST', '/rest/v1/rpc/delete_list', {'p_list_id': LID}, tok)
        if start_plan: set_plan(start_plan)
        adb('shell', 'rm', '-f', f'/sdcard/Download/{FNAME}')
sys.exit(2 if failed is None else (1 if failed else 0))
PY
rc=$?
exit $rc
