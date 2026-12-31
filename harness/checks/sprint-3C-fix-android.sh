#!/usr/bin/env bash
# 스프린트 3C 동기화 수정 묶음 — 안드로이드 확인 (평가자 작성). 계약 harness/contracts/sprint-3C-fix-sync.md 끝의 「사람 결정 추가」.
# 백업 끄기, 앱이 뒤로 갈 때 저장(제목·본문·항목·「항목 추가」, 한글 조합 중), 알림창만 내림, 공백만, 두 번 생기지 않음,
# S18 터치 경로, H3(비행기 모드), 거절돼 남은 할 일(kept)·보관한 글(held).
# - SPRINT3CFIX_ANDROID=1 일 때만 돈다. SPRINT3CFIX_AONLY=N3,N4 처럼 고른다. 에뮬레이터를 켜거나 끄지 않는다.
# - 로그인은 android-login.sh 로만. REST 는 anon 키 + 사용자 토큰. 토큰이 든 shared_prefs 는 복사하지 않는다(app_flutter 의 DB 만).
set -uo pipefail
if [ "${SPRINT3CFIX_ANDROID:-0}" != 1 ]; then echo "SKIP N0 SPRINT3CFIX_ANDROID=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"; exit 0; fi
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../.." && pwd)"; ART="$HERE/artifacts"
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL E0 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
APK="$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk"
SUPA_URL="$(env_value "$ROOT/app/.env.test" SUPABASE_URL)" SUPA_ANON="$(env_value "$ROOT/app/.env.test" SUPABASE_ANON_KEY)" \
U_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" U_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
SPRINT4B2_ANDROID_PFX=sprint-3C-fixrev-android-direct \
python3 -I - "$ROOT" "$ART" "$APK" "${ANDROID_SERIAL:-emulator-5554}" <<'PY'
import sys
_src = open(sys.argv[1] + '/harness/checks/sprint-4B-2-android.sh', encoding='utf-8').read()
exec(_src[_src.index('import html, io, json'):_src.index('\nnames = {}\n')], globals())  # 4B-2 안드로이드 도우미(평가자 작성)를 그대로 쓴다
names = {}
def note(nodes, where): pass
import uuid
ONLY = os.environ.get('SPRINT3CFIX_AONLY', '')
ONLY = ONLY.split(',') if ONLY else None
KO, EN = '-1906255757', '1594443099'
def sh(*a, **k): return adb('shell', *a, **k)[1].strip()
def home(): adb('shell', 'input', 'keyevent', '3')
def back(): adb('shell', 'input', 'keyevent', '4')
def front(): adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity'); time.sleep(1.5)
def edits(nodes): return [n for n in nodes or [] if n[0] == 'EditText']
def local(q, args=()):
    _, _, con = db_copy(); return con.execute(q, args).fetchall()
def litems(tid): return [r[0] for r in local('SELECT title FROM checklist_items WHERE task_id=? AND deleted_at IS NULL ORDER BY sort_order', (tid,))]
def sitems(tid):
    _, r = http('GET', f'/rest/v1/checklist_items?select=title&task_id=eq.{tid}&deleted_at=is.null&order=sort_order', None, tok); return [x['title'] for x in r or []]
def field(label, nodes=None):
    # 안드로이드 덤프의 EditText 에는 이름이 없다 → 위에서 아래 자리로 고른다: 제목, 본문, (항목 …), 항목 추가
    es = sorted(edits(nodes or dump()), key=lambda n: n[4])
    k = {'상세 제목': 0, '상세 본문': 1, '항목 제목': 2, '항목 추가': -1}[label]
    if len(es) < (4 if label.startswith('항목') else 2): raise AssertionError(f'「{label}」 칸을 못 고름: {[n[1:5] for n in es]}')
    return es[k]
def focus(label):
    f = field(label); tap(f); time.sleep(1.2); adb('shell', 'input', 'keyevent', '123'); return f
def typ(t):
    for i in range(0, len(t), 4): adb('shell', 'input', 'text', t[i:i + 4]); time.sleep(0.12)
def airplane(on):
    adb('shell', 'cmd', 'connectivity', 'airplane-mode', 'enable' if on else 'disable'); time.sleep(2)
def subtype(s): adb('shell', 'settings', 'put', 'secure', 'selected_input_method_subtype', s); time.sleep(1.5)
def kb_rect():
    # Gboard 화면의 자리: 입력 창의 touchable region
    o = sh('dumpsys', 'window', 'windows'); i = o.find('InputMethod}'); return o[i:i + 6000]
KEYS = {'ㅂ': (0, 0), 'ㅈ': (0, 1), 'ㄷ': (0, 2), 'ㄱ': (0, 3), 'ㅅ': (0, 4), 'ㅛ': (0, 5), 'ㅕ': (0, 6), 'ㅑ': (0, 7), 'ㅐ': (0, 8), 'ㅔ': (0, 9),
        'ㅁ': (1, 0), 'ㄴ': (1, 1), 'ㅇ': (1, 2), 'ㄹ': (1, 3), 'ㅎ': (1, 4), 'ㅗ': (1, 5), 'ㅓ': (1, 6), 'ㅏ': (1, 7), 'ㅣ': (1, 8),
        'ㅋ': (2, 0), 'ㅌ': (2, 1), 'ㅊ': (2, 2), 'ㅍ': (2, 3), 'ㅠ': (2, 4), 'ㅜ': (2, 5), 'ㅡ': (2, 6)}
ROWY = [int(y) for y in os.environ.get('SPRINT3CFIX_KBY', '1690,1845,2000').split(',')]
def ko(jamo):
    W = 1080 / 10
    for j in jamo:
        r, c = KEYS[j]; x = W * (c + .5) + (0 if r == 0 else W * .5 if r == 1 else W * 1.5)
        adb('shell', 'input', 'tap', str(int(x)), str(ROWY[r])); time.sleep(0.15)
def close_all():
    for _ in range(4):
        n = dump()
        if n is None or not detail_open(n): return
        back(); time.sleep(0.9)
# 6A-1 검수에서 옮김(계약 sprint-6A.md 12장): 행의 삭제 단추가 없어져 왼쪽으로 짧게 밀어 「바로 삭제」를 누른다. 확정은 3초 뒤.
def swipe_delete(n, title):
    r = find_name(n, f'{title} 열기'); adb('shell', f'input swipe 900 {r[4]} 430 {r[4]} 700'); time.sleep(1); tap(find_name(dump(), f'{title} 바로 삭제'))
def check(cid, fn):
    if ONLY and cid not in ONLY: return
    adb('logcat', '-c')
    try: PASS(cid, fn())
    except EnvStop: raise
    except Exception as e: FAIL(cid, f'{type(e).__name__}: {str(e)[:600]} → {screencap("fail-" + cid.lower())}')
    crash = [l for l in adb('logcat', '-d', '-v', 'brief')[1].splitlines() if ('FATAL EXCEPTION' in l or f'ANR in {PKG}' in l or 'Unhandled Exception' in l)]
    if crash: FAIL(cid + '-crash', crash[0][:300])
    try: subtype(EN); close_all()
    except Exception as e: step(f'정리 실패 {e}')
def need(d):
    bad = [k for k, v in d.items() if not v]
    if bad: raise AssertionError('아님: ' + ' / '.join(bad))
def pend():
    return local("SELECT count(*) FROM write_queue WHERE status='pending'")[0][0]

ids = []; LID = None
try:
    st, j = http('POST', '/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': PASSWORD})
    if st != 200: raise EnvStop(f'토큰 HTTP {st}')
    tok, uid = j['access_token'], j['user']['id']; DBNAME = f'todo_{uid}.sqlite'
    st, j = http('POST', '/rest/v1/lists', {'name': f'FX{S}', 'sort_order': 952}, tok, 'return=representation'); LID = j[0]['id']
    n_ = [0]
    def mk(title, **o):
        n_[0] += 1
        st, j = http('POST', '/rest/v1/tasks', {'list_id': LID, 'title': title, 'sort_order': -n_[0], **o}, tok, 'return=representation')
        if st != 201: raise EnvStop(f'준비 행 HTTP {st}')
        ids.append(j[0]['id']); return j[0]
    def mki(tid, title, k=0): http('POST', '/rest/v1/checklist_items', {'task_id': tid, 'title': title, 'sort_order': k}, tok)
    front(); subtype(EN)
    n = wait_screen(lambda n: has_name(n, '이메일로 로그인') or has_name(n, '메뉴 열기'), 90)
    lr = subprocess.run(['bash', os.path.join(ROOT, 'harness/checks/android-login.sh')], capture_output=True, text=True, timeout=400)
    step((lr.stdout.strip().splitlines() or [''])[-1])
    if lr.returncode: raise EnvStop('android-login.sh 실패')
    def goto_list(name):
        close_all(); n = wait_screen(lambda n: has_name(n, '메뉴 열기'), 30); tap(find_name(n, '메뉴 열기'))
        n = wait_screen(lambda n: has_name(n, f'메뉴 {name}'), 30); tap(find_name(n, f'메뉴 {name}')); time.sleep(1.5)
    goto_list(f'FX{S}')

    def n1():
        o = sh('dumpsys', 'package', PKG); fl = re.search(r'flags=\[ DEB[^\]]*\]', o).group(0)
        # bmgr 는 결과 줄(「Backup is not allowed」)을 찍기 전에 끝날 때가 있다(2026-12-29: 3번 중 2번). 결과 줄이 나올 때까지 다시 한다.
        for _ in range(8):
            b = sh('bmgr', 'backupnow', PKG, timeout=120); step(f'bmgr: {b}')
            if 'result' in b.lower(): break
            time.sleep(1)
        need({f'ALLOW_BACKUP 없음({fl})': 'ALLOW_BACKUP' not in fl, f'백업 거부({b[-200:]})': 'not allowed' in b.lower() or 'not eligible' in b.lower()})
        return f'설치된 앱 flags 에 ALLOW_BACKUP 없음, bmgr backupnow 거부'
    check('N1', n1)
    def leave(label, kind, get, what):
        def f():
            t = mk(f'hm{what}{S}', kind=kind)
            if kind == 'checklist': mki(t['id'], 'orig')
            open_detail_by_row(t['title']); time.sleep(1); focus(label); typ('abcdefgh'); home(); t0 = time.time()
            v = until(lambda: (lambda x: x if 'abcdefgh' in (x or '') else None)(get(t['id'], True)), 8, .3); s = until(lambda: 'abcdefgh' in (get(t['id'], False) or ''), 20)
            r = get(t['id'], False); front(); time.sleep(1); screencap(f'home-{what}'); close_all()
            need({f'로컬 저장({v})': v, f'서버 저장({r})': s, f'한 번만({r})': (r or '').count('abcdefgh') == 1}); return f'{label}: 치자마자 HOME → 로컬·서버에 저장 「{r}」'
        return f
    row1 = lambda c: (lambda tid, loc: (lambda r: r[0][0] if r else None)(local(f'SELECT {c} FROM tasks WHERE id=?', (tid,))) if loc else (task(tok, tid, c) or {}).get(c))
    its = lambda tid, loc: '|'.join(litems(tid) if loc else sitems(tid))
    check('N2', leave('상세 제목', 'text', row1('title'), 'title'))
    check('N3', leave('상세 본문', 'text', row1('content'), 'body'))
    check('N4', leave('항목 제목', 'checklist', its, 'item'))
    check('N5', leave('항목 추가', 'checklist', its, 'add'))
    def n6():
        t = mk(f'ret{S}', kind='checklist'); mki(t['id'], 'orig'); open_detail_by_row(t['title']); time.sleep(1); focus('항목 추가'); typ('back'); home(); time.sleep(3); a = litems(t['id'])
        front(); time.sleep(1.5); n = dump(); f = screencap('return'); vals = [x[2] for x in edits(n)]; addv = field('항목 추가', n)[2]
        focus('항목 추가'); typ('two'); back(); time.sleep(.6); back(); time.sleep(4); close_all(); b = until(lambda: len(sitems(t['id'])) >= 3 and sitems(t['id']), 15) or sitems(t['id']); time.sleep(3); b2 = sitems(t['id'])
        need({f'HOME 때 한 번({a})': a == ['orig', 'back'], f'돌아오면 칸이 빔({addv!r})': addv in ('', '항목 추가'), f'항목이 보임({vals})': 'back' in vals, f'이어 치고 닫으면 한 번씩({b2})': b2 == ['orig', 'back', 'two']}); return f'돌아오면 칸이 비고 「back」 이 목록에 보임({f}), 이어 치고 뒤로가기로 닫아도 한 번씩 {b2}'
    check('N6', n6)
    def n7():
        t = mk(f'shade{S}', kind='checklist'); mki(t['id'], 'orig'); open_detail_by_row(t['title']); time.sleep(1); focus('항목 추가'); typ('shade'); adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(4); w = sh('dumpsys', 'window'); foc = re.search(r'mCurrentFocus=.*', w).group(0); a = litems(t['id']); screencap('shade'); adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(2); v = field('항목 추가')[2]; b = litems(t['id'])
        need({f'알림창이 앞({foc})': 'NotificationShade' in foc, f'항목 안 생김({a},{b})': a == b == ['orig'], f'친 글 그대로({v})': v == 'shade'}); return f'알림창만 내림 → 항목 안 생기고 칸에 「shade」 그대로'
    check('N7', n7)
    def n8():
        t = mk(f'sp{S}', kind='checklist'); mki(t['id'], 'orig'); open_detail_by_row(t['title']); time.sleep(1); focus('항목 추가'); adb('shell', 'input', 'keyevent', '62', '62', '62'); time.sleep(.3); home(); time.sleep(4); a = litems(t['id']); front(); close_all(); time.sleep(3); b = sitems(t['id'])
        need({f'항목 그대로({a},{b})': a == b == ['orig']}); return '공백만 치고 HOME·닫기 → 항목 안 생김'
    check('N8', n8)
    def n9():
        out_ = []
        for k, seq in enumerate((('4', '4', '3'), ('4', '3', '3'), ('3',))):
            t = mk(f'seq{k}{S}', kind='checklist'); mki(t['id'], 'orig'); front(); open_detail_by_row(t['title']); time.sleep(1); focus('항목 추가'); typ('once'); adb('shell', 'input', 'keyevent', *seq)
            time.sleep(1); front(); close_all(); time.sleep(5); s = sitems(t['id']); out_.append(s)
        need({f'한 번씩({out_})': all(s == ['orig', 'once'] for s in out_)}); return f'뒤로가기·뒤로가기·HOME, 뒤로가기·HOME·HOME, HOME 뒤 돌아와 닫기 모두 항목 하나 {out_}'
    check('N9', n9)
    def composing(label, kind, get, what):
        def f():
            t = mk(f'ko{what}{S}', kind=kind)
            if kind == 'checklist': mki(t['id'], 'orig')
            open_detail_by_row(t['title']); time.sleep(1); focus(label); subtype(KO); time.sleep(1); shot_ = screencap(f'ko-kb-{what}')
            ko('ㅎㅏㄴㄱㅡㄹ'); time.sleep(.25); under = screencap(f'ko-typing-{what}'); home(); time.sleep(4); v = get(t['id'], True)
            front(); time.sleep(2); n = dump(); vals = [x[2] for x in edits(n)]; screencap(f'ko-return-{what}'); time.sleep(3); v2 = get(t['id'], True); close_all(); time.sleep(4); s = get(t['id'], False)
            need({f'로컬에 「한글」({v})': '한글' in (v or ''), f'돌아온 뒤 그대로({v2})': v2 == v, f'서버({s})': s == v, f'한 번만({s})': (s or '').count('한글') == 1, f'돌아온 칸({vals})': what != 'add' or ('한글' in vals and vals.count('한글') == 1)}); return f'{label}: 마지막 글자 조합 중({under}) HOME → 「{v}」, 돌아온 칸 {vals}, 서버 「{s}」'
        return f
    check('N10', composing('항목 추가', 'checklist', its, 'add'))
    check('N11', composing('상세 제목', 'text', row1('title'), 'title'))
    check('N12', composing('상세 본문', 'text', row1('content'), 'body'))
    check('N13', composing('항목 제목', 'checklist', its, 'item'))
    def n14():
        t = mk(f'tt{S}', kind='checklist'); mki(t['id'], 'orig'); open_detail_by_row(t['title']); time.sleep(1); focus('항목 제목'); typ('T1'); n = dump(); tap(find_name(n, '텍스트로 변환')); r = until(lambda: (lambda x: x if x and x['kind'] == 'text' and 'T1' in (x['content'] or '') else None)(task(tok, t['id'], 'kind,content')), 15); close_all()
        c = mk(f'sb{S}', kind='checklist'); mki(c['id'], 'orig'); mk(f'kid{S}', parent_id=c['id']); time.sleep(4); open_detail_by_row(c['title']); time.sleep(1); focus('항목 제목'); typ('T2'); time.sleep(.3)
        for _ in range(3):  # 자판을 내리고(칸의 포커스는 그대로) 하위 줄이 보일 때까지 올린다
            if ime_shown(): back(); time.sleep(.8)
            n = dump()
            if any(f'kid{S}' in (x[1] or '') and x[4] > 1450 and x[5][3] < 2200 for x in n or []): break
            adb('shell', 'input', 'swipe', '900', '2100', '900', '1750', '400'); time.sleep(.8)
        n = dump()
        k = next((x for x in n if f'kid{S}' in (x[1] or '') and x[4] > 1450), None)
        if not k: back(); time.sleep(.8); raise AssertionError('하위 줄이 안 보임')
        tap(k); r2 = until(lambda: any('T2' in x for x in sitems(c['id'])), 15); inn = has_name(dump(), '상세 뒤로'); close_all()
        need({f'텍스트로 → 본문({r})': r, '하위 줄 터치 → 저장': r2, '하위 단계로 들어감': inn}); return f'터치로 「텍스트로」 → 본문 「{r["content"]}」, 하위 줄을 눌러 들어갈 때 저장'
    check('N14', n14)
    def n15():
        a = mk(f'fly{S}'); goto_list(f'FX{S}'); wait_screen(lambda n: has_name(n, f'{a["title"]} 열기'), 20); time.sleep(3); airplane(True)
        try:
            open_detail_by_row(a['title']); time.sleep(.8); focus('상세 제목'); typ('ED'); close_all(); n = wait_screen(lambda n: has_name(n, f'{a["title"]}ED 열기'), 10); swipe_delete(n, f'{a["title"]}ED'); time.sleep(1.5)
            still = task(tok, a['id'], 'version,deleted_at'); gone = not has_name(dump(), f'{a["title"]}ED 열기')
            # 새로 만들기 → 고치기 → 지우기
            tap(find_name(dump(), '빠른 추가 열기')); time.sleep(1.5); typ(f'nw{S}'); tap(find_name(dump(), '할 일 추가')); time.sleep(1); back(); time.sleep(.6); n = dump()
            if has_name(n, '새 할 일 제목') or has_name(n, '빠른 추가'): back(); time.sleep(.8)
            open_detail_by_row(f'nw{S}'); time.sleep(.8); focus('상세 제목'); typ('ED'); close_all(); n = wait_screen(lambda n: has_name(n, f'nw{S}ED 열기'), 10); swipe_delete(n, f'nw{S}ED'); time.sleep(1.2); ask = any('영구 삭제' in (x[1] or '') + (x[2] or '') for x in dump())
        finally: airplane(False)
        r = until(lambda: (task(tok, a['id'], 'deleted_at') or {}).get('deleted_at'), 60, 1); q = lambda: http('GET', f'/rest/v1/tasks?select=id,deleted_at,title&title=eq.nw{S}ED', None, tok)[1]
        r2 = until(lambda: q() and q()[0]['deleted_at'], 30, 1); time.sleep(4); n = dump(); note_ = [x[1] for x in n if '동기화' in (x[1] or '')]
        need({'끊긴 동안 서버 그대로': still and not still['deleted_at'] and still['version'] == 1, '지우자 사라짐': gone, '전송 전 새 할 일은 안 물음': not ask, '서버 휴지통': r, f'새로 만든 것도 휴지통({q()})': r2, '되살아나지 않음': not has_name(n, f'{a["title"]}ED 열기'), f'안내 없음({note_})': not note_}); return '비행기 모드에서 고치고 지움·만들고 고치고 지움 → 복구 뒤 둘 다 서버 휴지통, 되살아남·안내 없음'
    check('N15', n15)
    def n16():
        st, j = http('POST', '/rest/v1/lists', {'name': f'FL{S}', 'sort_order': 953}, tok, 'return=representation'); FL = j[0]['id']
        http('POST', '/rest/v1/tasks', [{'list_id': FL, 'title': f'f{i}', 'sort_order': 100 + i} for i in range(97)], tok); p = mk(f'pg{S}')
        try:
            goto_list(f'FX{S}'); wait_screen(lambda n: has_name(n, f'{p["title"]} 열기'), 20); goto_list(f'FL{S}'); wait_screen(lambda n: has_name(n, 'f0 열기'), 20); time.sleep(5); airplane(True)
            tap(find_name(dump(), '빠른 추가 열기')); time.sleep(1.5); typ(f'kp{S}'); tap(find_name(dump(), '할 일 추가')); time.sleep(1); back(); time.sleep(.6); n = dump()
            if has_name(n, '새 할 일 제목') or has_name(n, '빠른 추가'): back(); time.sleep(.8)
            goto_list(f'FX{S}'); open_detail_by_row(p['title']); time.sleep(.8); focus('상세 제목'); typ('HELD'); close_all()
            http('POST', '/rest/v1/tasks', {'list_id': FL, 'title': 'fx', 'sort_order': 300}, tok); http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': [p['id']], 'p_skip_trash': True}, tok)
        finally: airplane(False)
        n = wait_screen(lambda n: any('동기화 오류' in (x[1] or '') for x in n), 60); line = [x[1] for x in n if '동기화' in (x[1] or '')]; time.sleep(4)
        q = local("SELECT status, op, payload FROM write_queue" if 'op' in [c[1] for c in local('PRAGMA table_info(write_queue)')] else "SELECT status, '', payload FROM write_queue"); kept = [r for r in q if r[0] == 'kept']; held = [r for r in q if r[0] == 'held']
        adb('shell', 'am', 'force-stop', PKG); front(); wait_screen(lambda n: has_name(n, '메뉴 열기'), 60); time.sleep(6); goto_list(f'FL{S}'); n = wait_screen(lambda n: has_name(n, f'kp{S} 열기'), 20); after = has_name(n, f'kp{S} 열기'); line2 = any('동기화 오류' in (x[1] or '') for x in n); back_ = (task(tok, p['id'], 'id') is None)
        swipe_delete(n, f'kp{S}'); time.sleep(1.5);  # 6A-1 검수에서 옮김: 밀어서 「바로 삭제」
         n = dump(); f = screencap('confirm'); dl = ' '.join((x[1] or '') + (x[2] or '') for x in n); tap(find_name(n, '확인')); time.sleep(6);  # 확정 3초
         n = dump(); g = not has_name(n, f'kp{S} 열기'); l3 = any('동기화 오류' in (x[1] or '') for x in n); kept2 = [r for r in local('SELECT status FROM write_queue') if r[0] == 'kept']
        http('POST', '/rest/v1/rpc/delete_list', {'p_list_id': FL, 'p_expected_version': 1}, tok)
        need({f'오류 줄({line})': line, f'kept 1({len(kept)})': len(kept) == 1, f'held 에 글({len(held)})': any('HELD' in str(r[2]) for r in held), '영구 삭제된 것 안 되살아남': back_, '강제 종료 뒤 행': after, '강제 종료 뒤 줄': line2, '확인 창 문구': '이러한 내용을 영구적으로 삭제하시겠습니까?' in dl, '지우면 행·줄 없음': g and not l3, f'kept 0({len(kept2)})': not kept2}); return f'한도 거절 → {line}, kept 1; 강제 종료 뒤에도 행·줄; 확인 창({f}) → 삭제하면 행·줄 없음. 영구 삭제된 할 일의 오프라인 수정은 되살리지 않고 글은 held 에 보관'
    check('N16', n16)
except EnvStop as e:
    out(f'FAIL E 환경: {e} (확인 불가)')
    failed = True
finally:
    try:
        subtype(EN); adb('shell', 'cmd', 'connectivity', 'airplane-mode', 'disable'); adb('shell', 'cmd', 'statusbar', 'collapse'); close_all()
        if ids: http('POST', '/rest/v1/rpc/purge_tasks', {'p_task_ids': ids, 'p_skip_trash': True}, tok)
        if LID:
            _, r = http('GET', f'/rest/v1/lists?select=version&id=eq.{LID}', None, tok); http('POST', '/rest/v1/rpc/delete_list', {'p_list_id': LID, 'p_expected_version': r[0]['version']}, tok)
    except Exception as e: step(f'정리 {e}')
sys.exit(1 if failed else 0)
PY
