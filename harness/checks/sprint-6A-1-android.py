#!/usr/bin/env python3
"""스프린트 6A-1 안드로이드 검사 본체 (평가자 작성). sprint-6A-1-android.sh 가 부른다. 혼자 부르면 SKIP.
읽기·누르기 도우미는 sprint-5C-android.py 의 것을 쓴다(그 파일의 경우는 돌지 않는다). 판정은 기기에서 읽은 것과 서버 행만 쓴다.
↶ 는 3초라 자리를 미리 익혀 삭제와 ↶ 를 한 줄로 누르고, 그 사이에 화면 덤프를 넣지 않는다."""
import os, sys
if 'SUPA_URL' not in os.environ or len(sys.argv) < 2:
    print('SKIP 6A-1 안드로이드 기준 — sprint-6A-1-android.sh 로만 돈다(통과 근거 아님)'); sys.exit(0)
_p = os.path.join(sys.argv[1], 'harness/checks/sprint-5C-android.py')
_s = open(_p, encoding='utf-8').read(); exec(compile(_s[:_s.index("\nALL = {")], _p, 'exec'))
ART = os.path.join(ROOT, 'harness/checks/artifacts/6A1-eval'); os.makedirs(ART, exist_ok=True)
LOG = open(os.path.join(ART, 'android-steps.log'), 'a', encoding='utf-8')
for k in [k for k in globals() if k.startswith('c_')]: del globals()[k]

def rowy(t, limit=25):
    n = wait(f'{t} 열기', limit)
    if not n: raise AssertionError(f'행 없음 {t}')
    return n['y']
def reveal(t, side='left'):
    y = rowy(t); sh(f'input swipe 900 {y} 430 {y} 700' if side == 'left' else f'input swipe 330 {y} 700 {y} 700'); time.sleep(.6); return y
def btn_of(t, name, side='left'):
    y = reveal(t, side); n = wait(f'{t} {name}', 8)
    if not n: raise AssertionError(f'단추 없음 {t} {name}')
    return n
def quiet():
    """부하 6 아래를 기다린다(3초가 걸린 확인)."""
    until(lambda: load1() < 6, 300, 10); return load1()
def del_undo(t, wait_s=1, undo=True):
    x, y = undo_pos(); n = btn_of(t, '바로 삭제'); l = quiet(); sh(f"input tap {n['x']} {n['y']}" + (f'; sleep {wait_s}; input tap {x} {y}' if undo else '')); return l
def rec_sheet(name, sec=8, fps=5, tile='8x5', ss=0):
    f = os.path.join(ART, f'rec-{name}.mp4'); adb('pull', '/data/local/tmp/e6a.mp4', f); sh('rm /data/local/tmp/e6a.mp4')
    run(['ffmpeg', '-v', 'error', '-y', '-ss', str(ss), '-i', f, '-vf', f'fps={fps},scale=200:-1,tile={tile}', '-frames:v', '1', os.path.join(ART, f'rec-{name}.png')])
def rec6(sec): 
    r = subprocess.Popen(A + ['shell', f'screenrecord --size 540x1200 --bit-rate 3000000 --time-limit {sec} /data/local/tmp/e6a.mp4']); time.sleep(1.5); return r
def trashed(i, limit=20): return bool(until(lambda: (srv(i) or {}).get('deleted_at'), limit, .5))
def same(a, b): return all(a[k] == b[k] for k in ('version', 'updated_at', 'deleted_at', 'status'))

def c_delundo():
    """1-4 A10·A11·A27: 지우고 ↶, 자리·접힘, 확정 때 깜빡임."""
    ready(); undo_pos(); ts_ = [S(f'du{k}') for k in range(3)]; rs = [mk(t, content='본문') for t in ts_]; kid = mk(S('dukid'), parent_id=rs[1]['id']); wait(f'{ts_[2]} 열기', 25); time.sleep(3)
    before = {t: rowy(t) for t in ts_}; v0 = srv(rs[1]['id']); l = del_undo(ts_[1]); time.sleep(1); back = {t: rowy(t, 5) for t in ts_}; k = bool(find(dump(), f'{kid["title"]} 열기')); time.sleep(4); v1 = srv(rs[1]['id'])
    check(back == before and k and same(v0, v1), 'A11', f'지우고 1초 뒤 ↶: 같은 자리 {back == before}, 하위도 {k}, 서버 불변 {same(v0, v1)}, 부하 {l}')
    n = btn_of(ts_[1], '바로 삭제'); quiet(); r = rec6(9); sh(f"input tap {n['x']} {n['y']}"); r.wait(30); rec_sheet('del', 9)
    ok = trashed(rs[1]['id']) and trashed(kid['id']); s = srv(rs[1]['id']); gone = not find(dump(), f'{ts_[1]} 열기')
    check(ok and gone and s['status'] == 'open' and s['content'] == '본문', 'A10', f'그냥 두면 부모·하위 휴지통 {ok}, 목록에 없음 {gone}, status {s["status"]} (깜빡임은 rec-del.png)')
def c_bg():
    """1-6: 지우고 홈 / 최근 앱에서 밀어 끄기 / 강제 종료 (A13·A15)"""
    for how in os.environ.get('BG', 'home,recentwait,recent,force').split(','):
        ready(); a, b = S('bgA' + how), S('bgB' + how); ra, rb = mk(a, content='앞'), mk(b, content='뒤'); wait(f'{b} 열기', 25)
        nb = btn_of(b, '바로 삭제'); sh('input tap 540 1500'); time.sleep(.5); na = btn_of(a, '바로 삭제'); l = quiet()
        # a 를 지운 뒤 b 의 줄 위치는 화면에서 다시 읽지 않는다: 하나만 지운다
        cmd = f"input tap {na['x']} {na['y']}; sleep 0.6; "
        if how == 'home': sh(cmd + 'input keyevent 3')
        if how == 'recent': sh(cmd + 'input keyevent 187; sleep 1; input swipe 540 1200 540 100 200')
        if how == 'recentwait': sh(cmd + 'input keyevent 187; sleep 3.2; input swipe 540 1200 540 100 200')
        if how == 'force': sh(cmd + f'am force-stop {PKG}')
        if how == 'force':
            time.sleep(5); s0 = srv(ra['id']); start(); w = wait(f'{a} 열기', 25); time.sleep(5); s1 = srv(ra['id'])
            check(w and s0['deleted_at'] is None and s1['deleted_at'] is None and same(ra, s1), 'A15', f'대기 중 강제 종료 → 다시 열면 목록에 있음 {bool(w)}, 서버 불변 {same(ra, s1)}, 부하 {l}'); continue
        t0 = time.time(); g = trashed(ra['id'], 12); took = time.time() - t0; pid = pidof(); start(); time.sleep(4); g2 = trashed(ra['id'], 15); inlist = bool(find(dump(), f'{a} 열기')); s = srv(ra['id']); o = srv(rb['id'])
        if how == 'recent' and not g2:
            # 최근 앱 화면에서는 OS 가 앱을 멈춤으로 알리지 않는다(wm_on_paused·stop 이 작업 제거와 같은 순간, am_kill 75ms 전). 유지 시간 안에 밀어 끄면 00 §8.5 「강제 종료」 줄: 할 일은 남는다.
            check(inlist and same(ra, s), 'A15', f'[recent] 지우고 1.8초 만에 최근 앱에서 밀어 끔 → 확정 전에 프로세스가 끝남: 할 일이 목록에 다시 있음 {inlist}, 서버 불변 {same(ra, s)}'); continue
        check(g2 and not inlist and s['version'] == ra['version'] + 1 and s['content'] == '앞' and o['deleted_at'] is None, 'A13', f'[{how}] 지우고 0.6초 뒤 나감 → 서버 휴지통 {g}({took:.1f}초, 앱 다시 열기 전), 다시 연 뒤 {g2}, 목록에 없음 {not inlist}, 한 번만 {s["version"]}, 다른 것 그대로, 부하 {l}')
def typed_in_detail(t, extra):
    tap_on(f'{t} 열기'); time.sleep(1.5); n = wait(lambda n: n['cls'] == 'EditText' and (n['t'] == 'first' or '상세 본문' in n['d'] + n['hint']), 10); tap(n); time.sleep(1); sh('input keyevent 123'); sh(f'input text {extra}'); time.sleep(.4)
def c_detail():
    """A9·A103: 상세에서 치던 글이 있는 채 ⋮ 「삭제」. ↶ 하면 글이 남고, 두면 휴지통의 행에 있다."""
    ready(); undo_pos()
    for keep in (True, False):
        t = S('det' + ('u' if keep else 'd')); r = mk(t, content='first'); wait(f'{t} 열기', 25); typed_in_detail(t, 'TYPED'); shot('detail-typed'); tap_on('상세 더보기'); time.sleep(1); shot('detail-more'); n = wait('삭제', 8); quiet(); x, y = undo_pos()
        sh(f"input tap {n['x']} {n['y']}; sleep 1.6" + (f'; input tap {x} {y}' if keep else '')); 
        if not keep: shot('detail-undo')
        time.sleep(6); s = srv(r['id']); title = detail_title(); check(s['content'] == 'firstTYPED' and bool(s['deleted_at']) != keep and not title, 'A103', f'[{"↶" if keep else "그냥 둠"}] 본문 「{s["content"]}」, 휴지통 {bool(s["deleted_at"])}, 상세 닫힘 {not title}')
        back_home_list()
def c_edge():
    """1-1 A4·D15: 단추 3개 내비게이션이면 가장자리 끌기로 메뉴, 제스처 내비게이션이면 시스템 뒤로가기(앱을 나감). 둘 다 줄은 밀리지 않는다."""
    ready(); t = S('edge'); r = mk(t); wait(f'{t} 열기', 25); nb = 'com.android.internal.systemui.navbar.'
    try:
        sh(f'cmd overlay enable-exclusive --category {nb}threebutton'); time.sleep(4); y = rowy(t); sh(f'input swipe 12 {y} 700 {y} 400'); time.sleep(1.5); ns = dump(); d = bool(find(ns, lambda n: label(n).startswith('메뉴 기본함'))); b = bool(find(ns, f'{t} 바로 완료')); shot('edge-3btn'); v = srv(r['id'])['version']; check(d and not b and v == 1, 'A4', f'[단추 3개] 왼쪽 가장자리 끌기 → 메뉴 {d}, 행 단추 {b}, 버전 {v}')
        sh('input keyevent 4'); time.sleep(1); ns = dump(); INFO('A4', f'[단추 3개] 뒤로가기로 메뉴만 닫힘 {bool(find(ns, f"{t} 열기"))}')
    finally: sh(f'cmd overlay enable-exclusive --category {nb}gestural'); time.sleep(4)
    ready(); y = rowy(t); sh(f'input swipe 12 {y} 700 {y} 400'); time.sleep(1.5); ns = dump(); out = not find(ns, '받은편지함 화면'); shot('edge-gest'); v = srv(r['id'])['version']; check(out and v == 1, 'D15', f'[제스처] 가장자리 끌기는 시스템 뒤로가기(앱을 나감 {out}), 할 일 불변 버전 {v}')
    ready(); y = rowy(t); sh(f'input swipe 90 {y} 420 {y} 400'); time.sleep(1.2); ns = dump(); INFO('D15', f'[제스처] 90px 에서 시작한 끌기 → 행 단추 {bool(find(ns, f"{t} 바로 완료"))}, 메뉴 {bool(find(ns, lambda n: label(n).startswith("메뉴 기본함")))}'); sh('input tap 540 1700')
def c_upos():
    """1-5 ↶ 위치: 서랍·자판·상세 시트와 겹침 (그림으로 본다)"""
    ready(); undo_pos(); o = S('uo'); mk(o); wait(f'{o} 열기', 25); ns = dump(); m, plus, oy = find(ns, '메뉴 열기'), find(ns, '빠른 추가 열기'), rowy(o)
    for k in ('drawer', 'kbd', 'sheet'):
        t = S(f'u{k}'); r = mk(t); wait(f'{t} 열기', 25); time.sleep(1); b = btn_of(t, '바로 삭제'); oy = rowy(o); below = oy - 116 if oy > rowy(t) else oy
        act = {'drawer': f"input tap {m['x']} {m['y']}", 'kbd': f"input tap {plus['x']} {plus['y']}", 'sheet': f'input tap 420 {below}'}[k]
        sh(f"input tap {b['x']} {b['y']}; sleep 0.7; {act}; sleep 1.1; screencap -p /data/local/tmp/u.png"); adb('pull', '/data/local/tmp/u.png', os.path.join(ART, f'dev-upos-{k}.png')); check(trashed(r['id']), 'A7', f'[{k}] 그림 dev-upos-{k}.png, 지운 것은 서버 휴지통'); back_home_list()
def c_gest():
    """1-1·1-2·1-3 A4·A28·A29·A89·A91"""
    ready(); ts_ = [S(f'g{k}') for k in range(3)]; rs = [mk(t) for t in ts_]; wait(f'{ts_[2]} 열기', 25); time.sleep(1); t = ts_[1]; y = rowy(t)
    y = rowy(t); sh(f'input swipe 500 {y} 560 {y + 500} 300'); time.sleep(.6); ns = dump(); check(not find(ns, f'{t} 바로 완료') and not find(ns, f'{t} 바로 삭제'), '1-1', '세로로 끌면 줄이 밀리지 않음')
    reveal(t, 'right'); ns = dump(); r1 = [label(n)[len(t) + 1:] for n in ns if label(n).startswith(t + ' ') and not label(n).endswith(('열기', '완료'))]; two = bool(find(ns, f'{t} 바로 완료')) and bool(find(ns, f'{t} 상단 고정')); shot('right-open')
    y = rowy(t); sh(f'input swipe 500 {y} 640 {y} 500'); time.sleep(1.5); s = srv(rs[1]['id']); ns = dump(); check(two and s['status'] == 'open', '1-2', f'오른쪽 단추 {two}, 연 줄을 같은 방향으로 조금 다시 끌어도 완료 아님 {s["status"]}, 줄 {bool(find(ns, f"{t} 열기"))}'); shot('right-again')
    sh('input tap 540 1700'); time.sleep(.8)
    reveal(t, 'left'); three = [bool(find(dump(), f'{t} {k}')) for k in ('이동', '바로 삭제', '날짜')]; shot('left-open'); y = rowy(t); sh(f'input swipe 700 {y} 560 {y} 500'); time.sleep(1.2); pop = bool(find(dump(), '고급 모드로 전환하기')); check(all(three) and not pop, '1-2', f'왼쪽 단추 {three}, 연 줄을 조금 다시 끌어도 날짜 창 아님 {not pop}'); shot('left-again')
    if pop: sh('input keyevent 4')
    sh('input tap 540 1700'); time.sleep(.8); y = rowy(t); sh(f'input swipe 980 {y} 20 {y} 500'); time.sleep(1.5); pop = bool(find(dump(), '고급 모드로 전환하기')); shot('full-left'); sh('input keyevent 4'); time.sleep(1.5); s = srv(rs[1]['id']); check(pop and s['version'] == 1 and find(dump(), f'{t} 열기'), 'A89', f'왼쪽 끝까지 → 날짜 창 {pop}, 닫으면 행 있음·서버 버전 {s["version"]}')
    x0, y0 = undo_pos(); y = rowy(t); quiet(); sh(f'input swipe 120 {y} 1040 {y} 500; sleep 1.2; input tap {x0} {y0}'); time.sleep(3); s = srv(rs[1]['id']); check(s['status'] == 'open' and s['version'] >= 3, 'A91', f'오른쪽 끝까지 → 완료, ↶ → {s["status"]} 버전 {s["version"]}')
    y = rowy(t); sh(f'input swipe 500 {y} 500 {y} 900'); time.sleep(1); ns = dump(); one = bool(find(ns, '1 선택됨')); shot('select-1'); sh('input keyevent 4'); time.sleep(1); ns = dump(); check(one and not find(ns, '1 선택됨') and find(ns, '메뉴 열기'), 'A28', f'길게 눌렀다 떼면 「1 선택됨」 {one}, 뒤로가기로 끝나고 목록에 남음')
    o0 = [srv(r['id'])['sort_order'] for r in rs]; ys = {q: rowy(q) for q in ts_}; top = min(ys, key=ys.get); bot = max(ys, key=ys.get)
    sh(f'input motionevent DOWN 500 {ys[top]}; sleep 0.9; input motionevent MOVE 500 {ys[top] + 40}; sleep 0.1; input motionevent MOVE 500 {(ys[top] + ys[bot]) // 2}; sleep 0.2; input motionevent MOVE 500 {ys[bot] + 60}; sleep 0.4; input motionevent UP 500 {ys[bot] + 60}'); time.sleep(2.5)
    ns = dump(); sel = bool(find(ns, '1 선택됨')); ys2 = {q: rowy(q) for q in ts_}; check(not sel and max(ys2, key=ys2.get) == top, 'A29', f'누른 채 움직이면 순서만 바뀜: 맨 위가 맨 아래로 {max(ys2, key=ys2.get) == top}, 선택 모드 {sel}')
def c_sel():
    """A30·A31·ITEM-194 화면, ↶ 위치(1-5)"""
    ready(); undo_pos(); ts_ = [S(f's{k}') for k in range(3)]; rs = [mk(t) for t in ts_]; wait(f'{ts_[2]} 열기', 25); y = rowy(ts_[0]); sh(f'input swipe 500 {y} 500 {y} 900'); time.sleep(1)
    for t in ts_[1:]: tap_on(f'{t} 선택')
    ns = dump(); shot('sel-3'); bar = [k for k in ('모두 선택', '선택 날짜', '선택 이동', '선택 삭제', '선택 더보기') if find(ns, k)]; plus = bool(find(ns, '빠른 추가 열기')); n = find(ns, '선택 삭제'); x, yy = undo_pos(); quiet(); sh(f"input tap {n['x']} {n['y']}; sleep 1.2; input tap {x} {yy}"); time.sleep(5)
    ns = dump(); back = all(find(ns, f'{t} 열기') for t in ts_); v = [srv(r['id'])['version'] for r in rs]; check(len(bar) == 5 and not plus and back and v == [1, 1, 1], 'A30', f'아래 줄 {bar}, 「+」 없음 {not plus}, 선택 삭제 → ↶ → 모두 돌아옴 {back}, 버전 {v}')
    y = rowy(ts_[0]); sh(f'input swipe 500 {y} 500 {y} 900'); time.sleep(1); [tap_on(f'{t} 선택') for t in ts_[1:]]; n = wait('선택 삭제', 5); sh(f"input tap {n['x']} {n['y']}"); time.sleep(1); shot('sel-undo'); check(all(trashed(r['id']) for r in rs), 'ITEM-194', '그냥 두면 셋 다 서버 휴지통')
def c_look():
    """1-7 A93~A96 화면: 체크리스트 줄, 진행률 원, 완료 칸, 이동 창"""
    ready(); at = at_min(86400); c = mk(S('chk'), at, (), kind='checklist'); i = [http('POST', '/rest/v1/checklist_items', dict(task_id=c['id'], title=f'i{k}', sort_order=k, is_checked=False), tok(), 'return=representation') for k in range(3)]; step(i[0][0])
    par = mk(S('par')); mk(S('kid'), parent_id=par['id']); d = mk(S('done'), at, ()); from datetime import datetime, timezone
    p2 = mk(S('chk2'), at, (), kind='checklist', progress=33)
    patch(d['id'], {'status': 'completed', 'completed_at': datetime.now(timezone.utc).isoformat()}); time.sleep(8); shot('look'); INFO('A93', '화면 dev-look.png'); n = btn_of(par['title'], '이동'); tap(n); time.sleep(2); shot('move'); sh('input keyevent 4'); time.sleep(1)
def tags_of(i): return srv(i)['tags']

def c_tag():
    """1-8 태그 입력 막대: Enter(66)·이어 친 글. 글이 사라지지 않는가."""
    ready(); t = S('tag'); r = mk(t); wait(f'{t} 열기', 25); k = str(int(time.time()) % 10000); tap_on(f'{t} 열기'); time.sleep(1.5); tap_on('태그 입력'); time.sleep(1.2)
    fld = lambda: find(dump(), lambda n: label(n) == '태그' or (n['cls'] == 'EditText' and re.match(r'g[abc]\d', n['t'] or '')))
    sh(f'input text ga{k}'); time.sleep(.6); shot('tag-typed'); sh('input keyevent 66'); time.sleep(1.5); f1 = fld(); g1 = until(lambda: f'ga{k}' in tags_of(r['id']), 15)
    sh(f'input text gb{k}'); time.sleep(.5); f2 = fld(); sh('input keyevent 66'); g2 = until(lambda: f'gb{k}' in tags_of(r['id']), 15); shot('tag-two'); INFO('1-8', f'막대 노드 {[label(n)[:20] for n in dump() if n["y"] > 1000 and label(n)][:14]}')
    sh(f'input text gc{k}'); time.sleep(.4); f3 = fld(); sh('input keyevent 66'); time.sleep(3); tg = tags_of(r['id'])
    check(g1 and g2 and f1 and f'gc{k}' in tg, '1-8', f'Enter 로 태그 {tg}, 칸 유지 {bool(f1)}, 이어 친 칸 「{f2 and f2["t"]}」·「{f3 and f3["t"]}」')
    back_home_list(); [http('POST', '/rest/v1/rpc/delete_tag', {'p_name': x}, tok()) for x in tg]

# ── 2장 알림 × 삭제 ──
def al_has(at): return at in [a[0] for a in alarms()]
def c_alarm():
    """2-1 지우면 알람에서 빠짐, ↶ 면 다시 생김"""
    ready(); undo_pos(); at = at_min(7200); t = S('al'); r = mk(t, at); b = wait_booked(t, [at]); l = del_undo(t, 1.5); time.sleep(3); b2 = wait_booked(t, [at], 15); s = srv(r['id'])
    check(b and b2 and s['version'] == r['version'], '2-1', f'지우고 ↶: 예약·시스템 알람 다시 있음 {b2}, 서버 버전 {s["version"]}, 부하 {l}')
    del_undo(t, undo=False); time.sleep(1.2); p1, a1 = len(pend_of(t)), al_has(at); g = trashed(r['id']); time.sleep(2); check(p1 == 0 and not a1 and g and not pend_of(t) and not al_has(at), '2-1', f'지우고 1.2초(대기 중) 예약 {p1}·알람 {a1}, 확정 뒤에도 0, 서버 휴지통 {g}')
def c_done():
    """2-2 알림 「완료」 → 3초 안에 ↶: 앱이 앞·뒤·죽음. 죽은 것은 켜지는 동안 ↶ 자리를 이어 누른다(녹화)."""
    ready(); x, y = undo_pos()
    for state in ('front', 'back', 'dead'):
        clear_shade(); start(); back_home_list(); t = S('dn' + state); at = at_min(50); r = mk(t, at); wait_booked(t, [at])
        {'back': home, 'dead': swipe_away, 'front': lambda: None}[state](); n, *_ = fired(t, at)
        if state == 'dead': kill_bg()
        if not n: check(False, '2-2', f'[{state}] 알림이 안 뜸'); continue
        l = quiet(); q = rec6(20); hit = shade_tap(t, '완료'); sh(f'sleep 1; input tap {x} {y}' if state != 'dead' else f'sleep 2; for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do input tap {x} {y}; sleep 0.6; done'); q.wait(60); rec_sheet('done-' + state, fps=3, tile='10x6')
        o = until(lambda: (lambda s: s['status'] == 'open' and s['version'] >= 3)(srv(r['id'])), 15); s = srv(r['id'])
        check(hit and o, '2-2', f'[{state}] 「완료」 {bool(hit)} → ↶ → 서버 {s["status"]} 버전 {s["version"]}, 부하 {l} (rec-done-{state}.png)')
def c_after():
    """2-3 지운 직후 그 알림의 「완료」·본문. 누를 자리를 먼저 익힌다."""
    ready(); undo_pos()
    for what in ('완료', None):
        clear_shade(); start(); back_home_list(); t = S('af' + ('d' if what else 'b')); at = at_min(50); r = mk(t, at); wait_booked(t, [at]); n, *_ = fired(t, at)
        if not n: check(False, '2-3', '알림 안 뜸'); continue
        shade(); ns = dump(); nt = find(ns, lambda n: n['t'] == t); bt = next((m for m in sorted(ns, key=lambda m: m['y']) if m['t'] == '완료' and nt and m['y'] > nt['y']), None); tgt = bt if what else nt; shade(False); d = btn_of(t, '바로 삭제'); l = quiet()
        sh(f"input tap {d['x']} {d['y']}; sleep 0.3; cmd statusbar expand-notifications; sleep 0.8; input tap {tgt['x']} {tgt['y']}"); time.sleep(1); shot('after-' + ('done' if what else 'body')); time.sleep(5); s = srv(r['id']); dt = detail_title(); check(s['status'] == 'open' and s['deleted_at'] and not dt, '2-3', f'지운 직후 알림 {"「완료」" if what else "본문"} → 서버 {s["status"]}·휴지통 {bool(s["deleted_at"])}·버전 {s["version"]}, 상세 열림 {bool(dt)}, 부하 {l}'); shade(False); back_home_list()
def logout_now():
    tap_on('메뉴 열기'); time.sleep(.8); tap_on(lambda n: label(n).split('\n')[0] in ('설정', '설정 열기')); time.sleep(.8)
    for _ in range(4):
        n = find(dump(), lambda n: label(n).split('\n')[0] == '로그아웃')
        if n: tap(n); return True
        sh('input swipe 540 1700 540 700 300'); time.sleep(.8)
    return False
def c_out():
    """2-4 지운 직후 로그아웃(온라인·비행기 모드). 설정을 열면 최근 묶음이 확정된다(결A15)."""
    for air in (False, True):
        ready(); at = at_min(45); far = at_min(7200); t, u = S('ot'), S('ou'); mk(t, at, content='글'); ru = mk(u, far); wait_booked(u, [far]); fired(t, at); on = len(shown(t)); time.sleep(8); d = btn_of(u, '바로 삭제')
        if air: airplane(True); time.sleep(3)
        tap(d); time.sleep(.3); logout_now(); lo = wait('이메일로 로그인', 30); z = until(lambda: not pending() and not alarms() and not notifs(), 10)
        if air:
            s = srv(ru['id']); airplane(False); time.sleep(3); login(); g = trashed(ru['id'], 40); check(lo and z and s['deleted_at'] is None and g and not pend_of(u), '2-4', f'[비행기] 지우고 로그아웃 {bool(lo)}: 예약·알람·알림 0 {bool(z)}, 그때 서버 그대로 {s["deleted_at"] is None}, 다시 로그인 → 서버 휴지통 {g}, 예약 {len(pend_of(u))}')
        else:
            s = srv(ru['id']); check(lo and z and s['deleted_at'] is not None and on == 1, '2-4', f'[온라인] 지우고 로그아웃 {bool(lo)}: 서버 휴지통 {bool(s["deleted_at"])}, 떠 있던 {on} → 예약 {len(pending())}·알람 {len(alarms())}·알림 {len(notifs())}, 작업 {len(jobs())}'); login(); time.sleep(5); check(not pend_of(u) and not al_has(far), '2-4', f'다시 로그인해도 지운 것의 예약 {len(pend_of(u))}·알람 {al_has(far)}')
def c_kill():
    """2-7 강제 종료 뒤 열기: 예약이 돌아옴"""
    ready(); far = at_min(7200); t = S('kl'); mk(t, far); wait_booked(t, [far]); n0 = len(alarms()); sh('am force-stop ' + PKG); time.sleep(2); a0 = len(alarms()); start(); b = until(lambda: al_has(far), 20); check(b, '2-7', f'강제 종료: 알람 {n0} → {a0}, 열면 다시 있음 {bool(b)}')
def c_bulkdate():
    """2-8 권한 없는 상태에서 일괄 「날짜」"""
    ready(); a, b = S('bd0'), S('bd1'); far = at_min(2 * 86400); ra, rb = mk(a, far), mk(b, far); wait_booked(a, [far]); notify(False); time.sleep(1); start(); back_home_list(); y = rowy(a); sh(f'input swipe 500 {y} 500 {y} 900'); time.sleep(1); tap_on(f'{b} 선택'); tap_on('선택 날짜'); time.sleep(1); tap_on('내일'); time.sleep(2.5); shot('bulk-date'); ns = dump(); ask = [label(n)[:60] for n in ns if '알림' in label(n) or '허용' in n['t']]
    st = until(lambda: srv(ra['id'])['version'] > 1 and srv(rb['id'])['version'] > 1, 15); INFO('2-8', f'권한 없이 일괄 날짜 → 서버 반영 {bool(st)}, 화면의 안내 {ask}'); sh('input keyevent 4'); notify(True)
def seed60(n, tag, at):
    k = int(time.time()) % 100000; rows = [row_of(f'E5C-{tag}-{k}-{i:02d}', at) for i in range(n)]; st, j = http('POST', '/rest/v1/tasks', rows, tok(), 'return=representation')
    if st not in (200, 201): raise Env(f'{n}개 넣기 HTTP {st} {str(j)[:120]}')
    until(lambda: sum(f'-{tag}-' in p['title'] for p in pending()) >= n, 90, 2); return sum(f'-{tag}-' in p['title'] for p in pending())
def mine(tag): return [n for n in notifs() if n['title'] and f'-{tag}-' in n['title']]
def bundle(): return [n for n in notifs() if n['id'] == '-1']
MORE = '놓친 할일 {}개 더 있음'
def btext(): return [(n['title'], n['text']) for n in bundle()]
def find_scroll():
    """알림 창에서 할일앱 묶음을 펼친 뒤 내려가며 「… 더 있음」을 찾아 누른다."""
    shade(); ns = dump(); e = find(ns, lambda n: re.search('펼치|확장|[Ee]xpand', n['d']) and n['y'] < 1100)
    step(f"펼치기 {e and (e['d'], e['x'], e['y'])}")
    if e: tap(e); time.sleep(1.2)
    rows = lambda ns: sorted([n for n in ns if (n['t'] or '').startswith('E5C-')], key=lambda n: n['y'])
    for k in range(60):
        ns = dump(); n = find(ns, lambda n: '더 있음' in (n['t'] or '')); r = rows(ns)
        if k == 0: shot('bundle-open'); step(f'펼친 뒤 보이는 줄 {len(r)}개: {[x["t"] for x in r]}, 묶음 보임 {bool(n)}')
        if n: shot('bundle-found'); step(f'낱개 {k}개를 치운 뒤 묶음이 보임 y={n["y"]}'); tap(n); return k + 1
        if not r: return 0
        sh(f"input swipe 300 {r[0]['y']} 1060 {r[0]['y']} 120"); time.sleep(.8)
    return 0
def c_m60():
    """2-9·2-10·2-13 놓친 60개"""
    ready(); undo_pos(); clean(); time.sleep(3); at = at_min(170); p0 = seed60(60, 'm60', at); sh('am force-stop ' + PKG); adb('logcat', '-c')
    while now_ms() < at + 16 * 60000: time.sleep(20)
    sh(f'am start -n {PKG}/.MainActivity'); time.sleep(1.5); js = fire_jobs(); time.sleep(25); fire_jobs(); time.sleep(5)
    m, bt = mine('m60'), btext(); lg = adb('logcat', '-d'); ev = adb('logcat', '-d', '-b', 'events'); lim = lg.count('already posted or enqueued'); lk = lg.count('database is locked'); al = sum('notification_alert' in l and PKG in l for l in ev.splitlines()); left = sum('-m60-' in p['title'] for p in pending())
    check(p0 == 60 and len(m) == 40 and all(n['text'] == MISSED for n in m) and any(MORE.format(20) in f'{a} {b}' for a, b in bt) and len(bt) == 1 and left == 0 and lim == 0, '2-9', f'예약 {p0} → 16분 뒤 열기: 따로 {len(m)}(「놓친 할일」 {sum(n["text"] == MISSED for n in m)}), 묶음 {bt}, 예약에 남은 것 {left}, 제한 로그 {lim}, 소리 기록 {al}, 부하 {load1()}'); check(lk == 0, '2-13', f'여는 때 주기 작업 강제 실행 {js}: database is locked {lk}'); shade(); shot('m60-top'); shade(False)
    made0 = {n['title']: n['made'] for n in m}; kill_bg(); start(); time.sleep(12); m2 = mine('m60'); made2 = {n['title']: n['made'] for n in m2}; check(len(m2) == 40 and btext() == bt and made2 == made0, '2-9', f'다시 열어도 {len(m2)}·{btext()}, 새로 만들지 않음 {made2 == made0}')
    for state in ('front', 'back', 'dead'):
        if not bundle(): INFO('2-10', f'[{state}] 묶음이 없음(앞에서 누르며 사라짐)'); break
        start(); back_home_list(); {'front': lambda: None, 'back': home, 'dead': kill_bg}[state](); hit = find_scroll(); time.sleep(8 if state == 'dead' else 3); ns = dump(); today = bool(find(ns, lambda n: n['y'] < 400 and label(n).split('\n')[0] == '오늘')); shot('bundle-' + state); check(hit and today, '2-10', f'[{state}] 묶음 누름 {hit} → 오늘 목록 {today}, 묶음 남음 {len(bundle())}')
    start(); back_home_list(); logout_now(); lo = wait('이메일로 로그인', 30); z = until(lambda: not notifs() and not pending(), 15); check(lo and z, '2-10', f'로그아웃 → 떠 있는 것 {len(notifs())}(묶음 {len(bundle())}), 예약 {len(pending())}'); login()
def c_btap():
    """2-10 묶음을 상태마다 새로 만들어 누른다. 놓친 것 45개(따로 40 + 5)."""
    for state in os.environ.get('BTAP', 'back,dead').split(','):
        ready(); clean(); time.sleep(3); at = at_min(140); seed60(45, 'bt', at); sh('am force-stop ' + PKG)
        while now_ms() < at + 16 * 60000: time.sleep(10)
        start(); time.sleep(20); bt = btext(); {'front': lambda: None, 'back': home, 'dead': kill_bg}[state](); hit = find_scroll(); time.sleep(9 if state == 'dead' else 3); ns = dump(); today = bool(find(ns, lambda n: n['y'] < 400 and label(n).split('\n')[0] == '오늘')); shot('bundle-' + state); check(hit and today and any(MORE.format(5) in f'{a} {b}' for a, b in bt), '2-10', f'[{state}] 놓친 45개 → 묶음 {bt}, 누름 {bool(hit)}(먼저 치운 낱개 {hit - 1}) → 오늘 목록 {today}, 묶음 남음 {len(bundle())}')
def c_m30():
    """2-12 30개쯤 떠 있는 채 놓친 60개"""
    ready(); clean(); time.sleep(3); a1 = at_min(120); seed60(30, 'm30', a1); swipe_away(); until(lambda: len(mine('m30')) >= 30, max(1, (a1 - now_ms()) / 1000 + 90), 5); n30 = len(mine('m30')); start(); back_home_list(); a2 = at_min(120); p = seed60(60, 'm61', a2); sh('am force-stop ' + PKG); after = len(mine('m30')); adb('logcat', '-c')
    while now_ms() < a2 + 16 * 60000: time.sleep(20)
    start(); time.sleep(25); tot = len(notifs()); lim = adb('logcat', '-d').count('already posted or enqueued'); left = sum('-m61-' in x['title'] for x in pending()); m1 = len(mine('m61')); bt = btext(); check(tot <= 50 and lim == 0, '2-12', f'떠 있던 {n30}(강제 종료 뒤 {after}) + 놓친 {p}: 모두 {tot}, 새로 따로 {m1}, 묶음 {bt}, 예약에 남은 것 {left}, 제한 로그 {lim}')
    shade(); shot('m30'); clear_shade(); kill_bg(); start(); time.sleep(20); m2 = len(mine('m61')); b2 = btext(); l2 = sum('-m61-' in x['title'] for x in pending())
    num = lambda bs: sum(int(g.group(1)) for a, b in bs for g in [re.search(r'(\d+)개', f'{a} {b}')] if g); got = m1 + m2 + num(bt) + num(b2) + l2; check(got == p, '2-12', f'모두 지우고 다시 열기: 따로 {m2}, 묶음 {b2}, 예약에 남은 것 {l2} → 놓친 {p}개가 모두 셈에 있음 {got}')
def c_m30x():
    """2-12 다시: 강제 종료는 떠 있는 알림도 지워 「30개를 둔 채」를 만들지 못한다. 정확한 알람 허용을 끄면 알람만 지워지고 떠 있는 알림은 남는다."""
    ready(); clean(); time.sleep(3); a1 = at_min(120); seed60(30, 'mx', a1); home(); until(lambda: len(mine('mx')) >= 30, max(1, (a1 - now_ms()) / 1000 + 90), 5); start(); back_home_list(); a2 = at_min(120); p = seed60(60, 'my', a2)
    exact(False); time.sleep(3); keep, al, pid = len(mine('mx')), len(alarms()), pidof(); adb('logcat', '-c'); step(f'허용 끔: 떠 있는 것 {keep}, 알람 {al}, pid {pid}')
    while now_ms() < a2 + 16 * 60000: time.sleep(20)
    n0 = len(notifs()); exact(True); start(); time.sleep(25); tot = len(notifs()); lim = adb('logcat', '-d').count('already posted or enqueued'); m1, bt, left = len(mine('my')), btext(), sum('-my-' in x['title'] for x in pending()); num = sum(int(re.search(r'(\d+)개', f'{a} {b}').group(1)) for a, b in bt)
    check(keep >= 30 and tot <= 50 and lim == 0 and m1 + num + left == p, '2-12', f'떠 있던 {keep} + 놓친 {p}(열기 전 {n0}): 모두 {tot}, 새로 따로 {m1}, 묶음 {bt}, 예약에 남은 것 {left}, 제한 로그 {lim}, 셈 {m1 + num + left}')
    shade(); shot('m30x'); clear_shade(); kill_bg(); start(); time.sleep(20); m2, b2, l2 = len(mine('my')), btext(), sum('-my-' in x['title'] for x in pending()); nb = sum(int(re.search(r'(\d+)개', f'{a} {b}').group(1)) for a, b in b2); check(m2 + nb + l2 == left, '2-12', f'모두 지우고 다시 열기: 따로 {m2}, 묶음 {b2}, 예약에 남은 것 {l2} (전에 남은 {left})')

def c_boot():
    """2-11 놓친 60개를 두고 재부팅(기록). 50건을 넘어 버려지는 것은 알려진 한계. 앞으로의 예약은 모두 남아야 한다."""
    ready(); clean(); time.sleep(3); fars = [at_min(7200 + 600 * k) for k in range(3)]
    for k, f in enumerate(fars): mk(S(f'bfar{k}'), f)
    at = at_min(150); p = seed60(60, 'mb', at); booked = until(lambda: all(al_has(f) for f in fars), 30); home()
    while now_ms() < at - 6000: time.sleep(.3)
    a, z = reboot()
    if not a < at < z: raise Env(f'알림 시각 {ts(at)} 이 재부팅 {ts(a)}~{ts(z)} 사이가 아님')
    until(lambda: mine('mb'), 120, 2); time.sleep(25); m, bt, tot = mine('mb'), btext(), len(notifs()); lim = adb('logcat', '-d').count('already posted or enqueued'); left = sum('-mb-' in x['title'] for x in pending()); keep = [al_has(f) for f in fars]
    INFO('2-11', f'예약 {p} → 재부팅, 앱을 열기 전: 따로 {len(m)}, 묶음 {bt}, 모두 {tot}, 제한 로그 {lim}, 예약에 남은 것 {left}')
    check(booked and all(keep), '2-11', f'앞으로의 예약 셋이 재부팅 뒤 시스템 알람에 남음 {keep}'); shade(); shot('boot60'); shade(False)
    start(); time.sleep(25); m2, b2, l2 = mine('mb'), btext(), sum('-mb-' in x['title'] for x in pending()); k2 = [al_has(f) for f in fars]
    INFO('2-11', f'앱을 연 뒤: 따로 {len(m2)}, 묶음 {b2}, 예약에 남은 것 {l2}'); check(all(k2) and wait('할 일 목록', 30), '2-11', f'앱을 연 뒤에도 앞으로의 예약 {k2}, 목록이 열림')

def c_tidy():
    """검사가 만든 데이터만 지우고 남은 것의 이름을 적는다. 권한은 처음 상태(거부·꺼짐)로."""
    clean(); g = lambda q: http('GET', '/rest/v1/' + q, None, tok())[1] or []
    purge([r['id'] for r in g('tasks?select=id&title=like.e6w-*&limit=2000')])
    for t in g('tags?select=name&limit=1000'):
        if re.fullmatch(r'g[abc]\d{3,5}|e6[a-z][0-9a-z]{4}', t['name']): http('POST', '/rest/v1/rpc/delete_tag', {'p_name': t['name']}, tok())
    http('DELETE', '/rest/v1/lists?name=like.e6w-*&is_inbox=eq.false', None, tok())
    INFO('정리', f"남은 할 일 {sorted((r['title'] or '')[:24] for r in g('tasks?select=title&deleted_at=is.null&limit=300'))}, 태그 {[t['name'] for t in g('tags?select=name&limit=1000')]}, 목록 {[l['name'] for l in g('lists?select=name&limit=200')]}")
    clear_shade(); notify(False); exact(False); home()

def c_bun():
    """2회차: 묶음이 자동 묶음 밖에 따로 보이는가. 45개(뒤)·60개(죽음): 접은 모양 → 펼친 모양 → 누르기 → 지우기."""
    seen = lambda: find(dump(), lambda n: '더 있음' in (n['t'] or ''))
    for n, state in ((45, 'back'), (60, 'dead')):
        ready(); clean(); time.sleep(3); at = at_min(150); p0 = seed60(n, f'bn{n}', at); sh('am force-stop ' + PKG); adb('logcat', '-c')
        while now_ms() < at + 16 * 60000: time.sleep(10)
        start(); time.sleep(25); tag = f'bn{n}'; m, bt, tot = mine(tag), btext(), len(notifs()); raw = sh('dumpsys notification --noredact').count('NotificationRecord(') ; lim = adb('logcat', '-d').count('already posted or enqueued'); left = sum(f'-{tag}-' in x['title'] for x in pending())
        check(p0 == n and len(m) == 40 and bt and MORE.format(n - 40) in f'{bt[0][0]} {bt[0][1]}' and len(bt) == 1 and tot <= 50 and lim == 0 and left == 0, '2-9', f'놓친 {n}: 따로 {len(m)}, 묶음 {bt}, 모두 {tot}(기록 {raw}), 제한 로그 {lim}, 예약에 남은 것 {left}')
        {'back': home, 'dead': kill_bg}[state](); shade(); time.sleep(1); ns = dump(); b = find(ns, lambda x: '더 있음' in (x['t'] or '')); shot(f'bun{n}-접음')
        check(b, '묶음', f'[{n}] 접은 알림 창에서 아무것도 치우지 않고 묶음이 보임 {bool(b)} y={b and b["y"]}, 보이는 낱개 {sum((x["t"] or "").startswith("E5C-") for x in ns)}')
        ex = [x for x in ns if re.search('펼치|확장|[Ee]xpand', x['d'])]; step(f'펼치기 {[(x["d"], x["y"]) for x in ex]}')
        if ex: tap(max(ex, key=lambda x: 0 if b and abs(x['y'] - b['y']) < 90 else 1)); time.sleep(1.5)
        ns = dump(); shot(f'bun{n}-펼침'); b2 = find(ns, lambda x: '더 있음' in (x['t'] or '')); k = 0
        while not b2 and k < 4: sh('input swipe 540 1700 540 900 400'); time.sleep(1); k += 1; b2 = seen()
        shot(f'bun{n}-펼침-끝'); check(b2, '묶음', f'[{n}] 낱개 묶음을 펼친 뒤에도 낱개를 치우지 않고 묶음이 보임 {bool(b2)}(내려 본 횟수 {k}), 떠 있는 낱개 {len(mine(tag))}')
        if b2: tap(b2)
        time.sleep(9 if state == 'dead' else 4); ns = dump(); today = bool(find(ns, lambda x: x['y'] < 400 and label(x).split('\n')[0] == '오늘')); shot(f'bun{n}-누름'); check(b2 and today and len(mine(tag)) == 40 and not bundle(), '2-10', f'[{state}] 묶음 누름 → 오늘 목록 {today}, 낱개 {len(mine(tag))} 남음, 묶음 {len(bundle())}')
        clear_shade(); time.sleep(1); c = len(notifs()); kill_bg(); start(); time.sleep(20); check(c == 0 and not notifs(), '2-9', f'[{n}] 모두 지움 {c} → 다시 열어도 다시 뜨지 않음 {len(notifs())}')
    ready(); f = S('bnfar'); far = at_min(7200); mk(f, far); at = at_min(60); t = S('bnone'); mk(t, at); wait_booked(t, [at]); x, lag, early = fired(t, at); check(x and not early and x['actions'] == ['완료'] and al_has(far), 'A32', f'보통 알림 회귀: 뜬 {lag}ms, 단추 {x and x["actions"]}, 앞으로의 예약 {al_has(far)}')
    clear_shade()

def c_off():
    """sync-contract 에뮬레이터 A1~A3: 비행기 모드에서 완료·삭제 → 화면에 바로, 서버 불변 → 껐다 켬 → 복구하면 둘 다 올라가고 남의 변경도 내려온다."""
    ready(); a, b, c = S('offA'), S('offB'), S('offC'); ra, rb = mk(a), mk(b); wait(f'{b} 열기', 25); time.sleep(2)
    try:
        airplane(True); time.sleep(4); tap_on(f'{a} 완료'); time.sleep(1); n = btn_of(b, '바로 삭제'); quiet(); sh(f"input tap {n['x']} {n['y']}"); time.sleep(6); gone = not find(dump(), f'{b} 열기'); s = (srv(ra['id'])['status'], srv(rb['id'])['deleted_at'])
        check(gone and s == ('open', None), 'S-A1', f'비행기 모드: 화면에서 바로 빠짐 {gone}, 서버 {s}')
        kill_bg(); mk(c); start(); time.sleep(8); still = not find(dump(), f'{b} 열기'); s2 = (srv(ra['id'])['status'], srv(rb['id'])['deleted_at'])
    finally: airplane(False)
    g = until(lambda: srv(ra['id'])['status'] == 'completed' and srv(rb['id'])['deleted_at'], 90, 1); w = wait(f'{c} 열기', 40)
    check(still and s2 == ('open', None) and g, 'S-A3', f'끊긴 채 껐다 켬: 지운 것 안 보임 {still} → 복구 뒤 완료·휴지통이 서버에 {bool(g)}'); check(g and w, 'S-A2', f'복구 뒤 끊긴 동안의 남의 새 할 일이 내려옴 {bool(w)}')

ALL = {k[2:]: v for k, v in list(globals().items()) if k.startswith('c_')}
if __name__ == '__main__':
    lc = subprocess.Popen(A + ['logcat', '-v', 'epoch', 'flutter:V', 'AndroidRuntime:V', 'ReminderBoot:V', '*:S'], stdout=open(os.path.join(ART, f'logcat-{int(time.time())}.log'), 'w'))
    try:
        tok()
        for c in CASES:
            step(f'==== {c} 부하 {load1()}')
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
