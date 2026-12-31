// 스프린트 6A-1 웹 판정 (평가자 작성). 계약 harness/contracts/sprint-6A.md 7장의 E2E 기준과 device-web-checklist-6a.md 3장.
// 기대값은 계약·spec §5.11.6·§5.11.7·§5.4 에서 가져왔다. 서버 확인은 anon 키 + 사용자 토큰만 쓴다.
// ./init.sh --test 로 띄운 웹을 연다. SPRINT6A1_CHECKS=A2,A16 처럼 고를 수 있다.
// 못 보는 것: 실제 OS 알림 창, 실제 브라우저 창 닫기(탭 닫기는 Page.close 로 beforeunload·pagehide 까지), 화면 읽기 프로그램.
import { mkdirSync, writeFileSync } from 'node:fs';
import { loadavg } from 'node:os';
import { chromium } from 'playwright';
import * as S from './sprint-5A-lib.mjs';
import { openFlutter } from './flutter-page.mjs';
const { L, D } = S;
const { btn, sleep, until, UNDO_MS, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const u = await R.userToken(E.email, E.password);
const K = await S.makeKit(E, { pre: 'e6w-', account: { email: E.email, password: E.password, ...u } });
const { T, mk, row, st, say, inbox } = K;
st.sort = -20000000; // 기기 검사가 같은 계정에 많이 넣어도 이 검사의 줄이 맨 위에 온다
const ONLY = process.env.SPRINT6A1_CHECKS?.split(',');
const DIR = `${L.ART}/6A1-eval`; mkdirSync(DIR, { recursive: true });
const br = await chromium.launch({ channel: 'chromium' });
const errors = [], notes = [], lists = [];
const need = S.need;
const undoCount = (p) => btn(p, '되돌리기').count();
const undoShown = (p, ms = 2500) => until(async () => (await undoCount(p)) === 1, ms, 40);
const undoGone = (p, ms = UNDO_MS + 3000) => until(async () => (await undoCount(p)) === 0, ms, 50);
const inList = async (p, title) => (await D.rowLocator(p, title).count()) > 0;
const waitRow = async (p, t) => { if (!(await until(() => inList(p, t.title), SYNC_WAIT, 150)).ok) throw new Error(`${t.title} 이 목록에 안 보임`); };
const waitSrv = (id, f, ms = SYNC_WAIT) => until(async () => { const r = await row(id); return f(r) ? r : null; }, ms, 150);
const kept = (a, b) => a.version === b.version && a.updated_at === b.updated_at && a.deleted_at === b.deleted_at && a.status === b.status;
const shot = (p, n) => p.screenshot({ path: `${DIR}/web-${n}.png` });
const changedNotice = async (p) => (await L.nodes(p)).some((n) => /다른 기기에서 바뀜|다른 기기에서/.test(n.label + n.all));
async function mkList(name, f = {}) { const l = await R.ins(T, 'lists', { name, sort_order: 900 + lists.length, ...f }); lists.push(l.id); return l; }
async function context({ w = 1280, h = 900, touch = false } = {}) { return br.newContext({ viewport: { width: w, height: h }, hasTouch: touch, /* isMobile 은 켜지 않는다: 로그인 칸의 자판이 닫힐 때 Flutter 엔진의 디버그 단언(window.dart:350)이 난다. 스택에 앱 코드가 없다 */ deviceScaleFactor: touch ? 2 : 1 }); }
function watch(p, tag) {
  p.setDefaultTimeout(L.STEP_LIMIT);
  p.on('pageerror', (e) => errors.push(`[${tag}] ${e.stack ?? e.message}`));
  p.__rpc = [];
  p.on('request', (r) => { const m = r.url().match(/rest\/v1\/rpc\/([a-z_]+)/); if (m) p.__rpc.push({ name: m[1], at: Date.now(), body: r.postData() ?? '' }); });
  return p;
}
async function open(ctx, tag, { first = true, list = '기본함' } = {}) {
  const p = watch(await ctx.newPage(), tag);
  if (first) await L.login(p, E.email, E.password, openFlutter); else await L.openLoggedIn(p, openFlutter);
  await sleep(1500); if (list) await L.openMenuRow(p, list); return p;
}
const rpcs = (p, name, id) => p.__rpc.filter((r) => r.name === name && r.body.includes(id));
const main = { ctx: null, p: null };
async function desk() { if (!main.p) { main.ctx = await context(); main.p = await open(main.ctx, 'desk'); } return main.p; }
const phone = { p: null };
async function mobile() { if (!phone.p) { phone.ctx = await context({ w: 411, h: 860, touch: true }); phone.p = await open(phone.ctx, 'mobile'); } return phone.p; }
async function touchSwipe(p, title, dx, { ms = 500, from = null, hold = 60 } = {}) {
  const b = await D.rowLocator(p, title).first().boundingBox(); if (!b) throw new Error(`${title} 자리 없음`);
  const c = await p.context().newCDPSession(p); const y = b.y + b.height / 2, x0 = from ?? (dx > 0 ? 110 : 330), n = Math.max(4, Math.round(ms / 16));
  await c.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: x0, y }] });
  for (let i = 1; i <= n; i++) { await c.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: x0 + (dx * i) / n, y }] }); await sleep(ms / n); }
  if (hold) await sleep(hold);
  await c.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] }); await c.detach();
}
async function moreMenu(p, item) { const m = p.getByRole('button', { name: '상세 더보기', exact: true }); await m.first().click(); await sleep(700); const e = p.getByRole('button', { name: item, exact: true }).or(p.getByRole('menuitem', { name: item, exact: true })).first(); await e.waitFor({ timeout: 5000 }); return e; }
const selCircle = (p, title) => p.locator(`flt-semantics[aria-label="${title} 선택"]`).or(p.getByRole('checkbox', { name: `${title} 선택`, exact: true })).or(btn(p, `${title} 선택`)).first();
const hasLabel = async (p, name) => (await L.nodes(p)).some((n) => S.label(n) === name || `${n.label}\n${n.all}`.split('\n').includes(name));
const waitLabel = (p, name, ms = 4000) => until(() => hasLabel(p, name), ms, 60);
async function pressLabel(p, name) { const n = (await L.nodes(p)).filter((x) => S.label(x) === name).sort((a, b) => a.w * a.h - b.w * b.h)[0]; if (!n) throw new Error(`「${name}」 이 화면에 없음`); await p.mouse.click(n.x + n.w / 2, n.y + n.h / 2); await sleep(400); }
async function rightClick(p, title) { const b = await D.rowLocator(p, title).first().boundingBox(); await p.mouse.click(b.x + b.width / 2, b.y + b.height / 2, { button: 'right' }); await sleep(600); }
async function check(id, page, fn) {
  if (ONLY && !ONLY.includes(id)) return;
  try { say(true, id, await fn()); } catch (e) {
    const p = page?.(); await p?.screenshot({ path: `${DIR}/web-${id}-fail.png` }).catch(() => {});
    say(false, id, `${L.first(e)} (부하 ${loadavg()[0].toFixed(1)}) → artifacts/6A1-eval/web-${id}-fail.png`);
    for (let k = 0; p && k < 5; k++) { const names = (await L.nodes(p).catch(() => [])).map(S.label); const x = ['선택 끝내기', '취소', '이동 닫기', '닫기', '상세 닫기'].find((n) => names.includes(n)); if (!x && !names.some((n) => /^(Dismiss|Scrim)/.test(n))) break; if (x) await pressLabel(p, x).catch(() => {}); else await p.keyboard.press('Escape'); await sleep(500); }
    if (p) await L.openMenuRow(p, '기본함').catch(() => {});
  } finally { await sleep(300); await K.clean().catch(() => {}); }
}

// ---- 삭제와 ↶ (글·할 일이 사라지는 길 먼저) ----
await check('A10', () => main.p, async () => {
  const p = await desk(); const t = await mk('A10', { content: '본문 그대로' }); await waitRow(p, t); const v0 = await row(t.id);
  await L.deleteRow(p, t.title); const shown = await undoShown(p); const gone = await until(async () => !(await inList(p, t.title)), 1500, 40); const mid = await row(t.id);
  await btn(p, '되돌리기').click(); const back = await until(() => inList(p, t.title), 2000, 40); await sleep(UNDO_MS + 1500); const v1 = await row(t.id);
  need({ '↶ 하나': shown.ok, '행이 빠짐': gone.ok, '떠 있는 동안 서버 그대로': kept(v0, mid), '↶ 로 돌아옴': back.ok, 'A11 서버 version·updated_at 그대로': kept(v0, v1), 'R4 요청 0': rpcs(p, 'trash_tasks', t.id).length === 0, '↶ 사라짐': (await undoCount(p)) === 0 });
  return `「바로 삭제」 → ↶(${shown.ms}ms)·행 빠짐·서버 불변, ↶ → 돌아옴, 시간이 지나도 version ${v1.version} 그대로·R4 0 (A11 포함)`;
});
await check('A12', () => main.p, async () => {
  const p = await desk(); const par = await mk('A12p', { content: '글' }), kid = await mk('A12k', { parent_id: par.id }), gk = await mk('A12g', { parent_id: kid.id }); await waitRow(p, par);
  const t0 = Date.now(); await L.deleteRow(p, par.title); const hid = await until(async () => !(await inList(p, par.title)) && !(await inList(p, kid.title)), 1500, 40); await undoShown(p);
  const g = await undoGone(p); const rs = await Promise.all([par, kid, gk].map((x) => waitSrv(x.id, (r) => r.deleted_at != null))); const took = Date.now() - t0;
  const calls = rpcs(p, 'trash_tasks', par.id), sent = calls[0] ? calls[0].at - t0 : null;
  need({ '자손까지 감춤': hid.ok, '↶ 사라짐': g.ok, [`셋 다 휴지통(${rs.map((x) => x.ok)})`]: rs.every((x) => x.ok), 'status 그대로': rs.every((x) => x.value?.status === 'open'), [`R4 한 번(${calls.length})`]: calls.length === 1, [`유지 시간 뒤에 보냄(${sent}ms)`]: sent >= UNDO_MS - 100, '본문 그대로': rs[0].value?.content === '글' });
  return `부모 삭제 → 하위·손자 함께 감춤, R4 1번(누른 뒤 ${sent}ms), 셋 다 deleted_at·status open (A19 포함, ${took}ms)`;
});
await check('A16', () => main.p, async () => {
  const p0 = await desk(); const out = [];
  for (const [how, close] of [['탭 닫기', async (p) => { await p.close({ runBeforeUnload: true }); await sleep(600); if (!p.isClosed()) await p.close(); }], ['새로고침', (p) => p.reload()]]) {
    const a = await mk(`A16a`, { content: '앞' }), b = await mk(`A16b`, { content: '뒤' }), va = await row(a.id);
    const p = await open(main.ctx, 'A16', { first: false }); await waitRow(p, a); await waitRow(p, b);
    await L.hoverRow(p, a.title); await btn(p, `${a.title} 바로 삭제`).first().click(); await sleep(700);
    await L.hoverRow(p, b.title); await btn(p, `${b.title} 바로 삭제`).first().click(); await sleep(150); await close(p);
    const q = how === '새로고침' ? p : await open(main.ctx, 'A16q', { first: false, list: null });
    if (how === '새로고침') { await L.openLoggedIn(p, openFlutter); }
    const sb = await waitSrv(b.id, (r) => r.deleted_at != null); await sleep(4000); const ra = await row(a.id), rb = await row(b.id);
    await L.openMenuRow(q, '기본함'); const la = await until(() => inList(q, a.title), 8000), lb = await inList(q, b.title);
    out.push(`${how}: 최근 것 휴지통 ${sb.ok}(version ${b.version}→${rb.version}), 앞 것 서버 그대로 ${kept(va, ra)}·목록에 ${la.ok}`);
    await q.close();
    if (!sb.ok || rb.version !== b.version + 1 || !kept(va, ra) || !la.ok || lb) throw new Error(out.join(' / '));
  }
  return out.join(' / ');
});
await check('A13', () => main.p, async () => {
  const ctx = await context(); const p = await open(ctx, 'A13'); const a = await mk('A13a'), b = await mk('A13b'); await waitRow(p, a); await waitRow(p, b);
  await L.deleteRow(p, a.title); const ta = Date.now(); await sleep(500); await L.deleteRow(p, b.title); await sleep(150);
  const tb = Date.now(); await p.evaluate(() => { for (const [k, v] of [['visibilityState', 'hidden'], ['hidden', true]]) Object.defineProperty(document, k, { configurable: true, get: () => v }); document.dispatchEvent(new Event('visibilitychange')); });
  const sb = await waitSrv(b.id, (r) => r.deleted_at != null, 2500); const at = rpcs(p, 'trash_tasks', b.id)[0]?.at; const aEarly = rpcs(p, 'trash_tasks', a.id)[0]?.at;
  const sa = await waitSrv(a.id, (r) => r.deleted_at != null); const aAt = rpcs(p, 'trash_tasks', a.id)[0]?.at; await ctx.close();
  need({ [`최근 것 바로(${at - tb}ms)`]: sb.ok && at - tb < 1500, [`앞 것은 제 시간(${aAt - ta}ms)`]: sa.ok && aAt - ta >= UNDO_MS - 100, '앞 것이 함께 안 나감': aEarly === undefined || aEarly - ta >= UNDO_MS - 100 });
  return `숨김 → 최근 것 ${at - tb}ms 뒤 R4, 앞 것은 지운 뒤 ${aAt - ta}ms`;
});
await check('A14', () => main.p, async () => {
  const p = await desk(); const a = await mk('A14a'), b = await mk('A14b'), c = await mk('A14c'); for (const x of [a, b, c]) await waitRow(p, x);
  await L.deleteRow(p, a.title); await sleep(300); await L.deleteRow(p, b.title); await until(async () => !(await inList(p, b.title)), 1500, 20); await sleep(100); await btn(p, '되돌리기').click(); const gone = await undoGone(p, 800);
  const sa = await waitSrv(a.id, (r) => r.deleted_at != null); const rb = await row(b.id), lb = await inList(p, b.title);
  await L.deleteRow(p, b.title); await sleep(300); await L.hoverRow(p, c.title); await btn(p, `${c.title} 바로 완료`).first().click(); await undoShown(p); await sleep(200); await btn(p, '되돌리기').click();
  const sb = await waitSrv(b.id, (r) => r.deleted_at != null); await sleep(1500); const rc = await row(c.id);
  need({ '↶ 는 최근 것만·바로 사라짐': gone.ok && lb && rb.deleted_at === null, '앞 묶음 확정': sa.ok, '완료해도 삭제 확정': sb.ok, '↶ 는 완료를 되돌림': rc.status === 'open' && rc.deleted_at === null });
  return '두 묶음에서 ↶ 는 최근 것만, 앞 것은 휴지통. 삭제 대기 중 완료 → ↶ 는 완료를 되돌리고 삭제는 확정';
});
await check('A9', () => main.p, async () => {
  const p = await desk(); const out = [];
  for (const wide of [true, false]) {
    if (!wide) await p.setViewportSize({ width: 500, height: 860 }); await sleep(700);
    const t = await mk('A9', { content: '처음' }); await waitRow(p, t); const v0 = await row(t.id); await D.openDetailByRow(p, t.title);
    await p.getByRole('textbox', { name: '상세 본문', exact: true }).first().click(); await sleep(400); await p.keyboard.press('End'); await p.keyboard.type(' 치던글', { delay: 12 });
    const e = await moreMenu(p, '삭제'); if (wide) await shot(p, 'A9-more'); await e.click(); const u1 = await undoShown(p); const closed = await until(async () => (await D.detailOpenCount(p)) === 0, 3000, 50);
    const mid = await row(t.id); if (wide) await btn(p, '되돌리기').click(); await sleep(UNDO_MS + 2500); const r = await row(t.id);
    out.push(`${wide ? '넓은 폭 ↶' : '좁은 폭 그냥 둠'}: ↶ ${u1.ok}, 닫힘 ${closed.ok}, 대기 중 휴지통 아님 ${mid.deleted_at === null}, 끝 휴지통 ${r.deleted_at !== null}, 본문 「${r.content}」`);
    if (!u1.ok || !closed.ok || mid.deleted_at !== null || (r.deleted_at !== null) !== !wide || r.content !== '처음 치던글' || (await changedNotice(p))) throw new Error(out.join(' / '));
  }
  await p.setViewportSize({ width: 1280, height: 900 }); await sleep(500); return `${out.join(' / ')} (A103 포함)`;
});
await check('A8', () => main.p, async () => {
  const p = await desk(); const t = await mk('A8'); await waitRow(p, t); await D.openDetailByRow(p, t.title); await (await moreMenu(p, '계획 취소')).click();
  const s1 = await waitSrv(t.id, (r) => r.status === 'abandoned', 5000); const closed = (await D.detailOpenCount(p)) === 0; const u1 = (await undoCount(p)) === 1; if (u1) await btn(p, '되돌리기').click();
  const s2 = await waitSrv(t.id, (r) => r.status === 'open'); need({ 'abandoned': s1.ok, '상세 닫힘': closed, '↶': u1, '↶ → open': s2.ok }); return '⋮ 「계획 취소」 → 서버 abandoned, 상세 닫힘, ↶ → open';
});
// ---- 마우스 올림·밀기 ----
await check('A5', () => main.p, async () => {
  const p = await desk(); const t = await mk('A5'), o = await mk('A5o'); await waitRow(p, t); await waitRow(p, o); await L.hoverRow(p, t.title); await sleep(500);
  const names = await S.buttonNames(p, new RegExp(`^${t.title} (바로 완료|상단 고정|이동|바로 삭제|날짜|바로 포기|포기)$`)); const order = names.map((n) => n.slice(t.title.length + 1)); await shot(p, 'A5-hover');
  const boxes = []; for (const n of names) boxes.push(await btn(p, n).first().boundingBox()); const rowB = await D.rowLocator(p, t.title).first().boundingBox();
  await btn(p, `${t.title} 상단 고정`).first().click(); const toast = await S.seen(p, '상단 고정됨', 3000); const pin = await waitSrv(t.id, (r) => r.pinned_at != null); await sleep(500);
  await L.hoverRow(p, t.title); const un = await until(async () => (await btn(p, `${t.title} 상단 고정 해제`).count()) === 1, 3000);
  await btn(p, `${t.title} 바로 완료`).first().click(); const u1 = await undoShown(p); const done = await waitSrv(t.id, (r) => r.status === 'completed', 2800); await shot(p, 'A6-undo'); const txt = (await L.nodes(p)).some((n) => /작업이 완료되었습니다/.test(n.all + n.label));
  if (await undoCount(p)) await btn(p, '되돌리기').click(); const re = await waitSrv(t.id, (r) => r.status === 'open');
  need({ [`단추 다섯(${order.join('·')})`]: ['바로 완료', '상단 고정', '이동', '바로 삭제', '날짜'].every((x) => order.includes(x)) && order.length === 5, '「상단 고정됨」': toast, 'pinned_at': pin.ok, '고정 해제로 바뀜': un.ok, '완료 → 서버': done.ok, '↶': u1.ok, '안내 글 없음': !txt, '↶ → open': re.ok });
  return `올림 단추 ${order.join('·')}(「포기」 없음), 고정 → pinned_at·「상단 고정됨」, 완료 → completed·↶·글 없음, ↶ → open (A2·A3·A6)`;
});
await check('A3', () => main.p, async () => {
  const p = await desk(); const l = await mkList(`e6w-L${Date.now().toString(36).slice(-4)}`); const t = await mk('A3m'), k = await mk('A3k', { parent_id: t.id }), d = await mk('A3d'); await waitRow(p, t); await waitRow(p, d); await sleep(1500);
  await L.hoverRow(p, t.title); await btn(p, `${t.title} 이동`).first().click(); await btn(p, `목록 ${l.name}`).waitFor({ timeout: SYNC_WAIT }); await shot(p, 'A96-move'); const add = await hasLabel(p, '+ 목록 추가'); await btn(p, `목록 ${l.name}`).click();
  const mv = await waitSrv(t.id, (r) => r.list_id === l.id), mk2 = await waitSrv(k.id, (r) => r.list_id === l.id);
  await S.openPopup(p, d.title); await shot(p, 'A3-date'); await btn(p, '내일').click(); const dt = await waitSrv(d.id, (r) => S.wall(r.start_local)?.slice(0, 10) === L.localTs(L.dayOf(1)).slice(0, 10));
  need({ '이동 → 목록': mv.ok, '하위도': mk2.ok, '「+ 목록 추가」': add, '「날짜」 → 내일': dt.ok }); return '「이동」 → 목록 창(+ 목록 추가)·하위까지 옮김, 「날짜」 → 빠른 지정 내일';
});
await check('A1', () => phone.p, async () => {
  const p = await mobile(); const t = await mk('A1'); await waitRow(p, t); const v0 = await row(t.id); const names = async () => (await S.buttonNames(p, new RegExp(`^${t.title} (바로 완료|상단 고정|이동|바로 삭제|날짜)$`))).map((n) => n.slice(t.title.length + 1));
  await touchSwipe(p, t.title, 130); await sleep(700); const right = await names(); await shot(p, 'A1-right'); await p.touchscreen.tap(380, 640); await sleep(600); const closed = await names();
  await touchSwipe(p, t.title, -150); await sleep(700); const left = await names(); await shot(p, 'A1-left'); await sleep(300); const same = kept(v0, await row(t.id)); await p.touchscreen.tap(30, 640); await sleep(600);
  need({ [`오른쪽 ${right}`]: right.sort().join() === ['바로 완료', '상단 고정'].sort().join(), [`밖을 누르면 닫힘 ${closed}`]: closed.length === 0, [`왼쪽 ${left}`]: left.sort().join() === ['이동', '바로 삭제', '날짜'].sort().join(), '누르기 전 서버 불변': same });
  return '터치로 짧게 오른쪽 → 완료·상단 고정, 왼쪽 → 이동·삭제·날짜, 밖을 누르면 닫힘, 서버 불변';
});
await check('A89', () => phone.p, async () => {
  const p = await mobile(); const t = await mk('A89'), f = await mk('A90'); await waitRow(p, t); await waitRow(p, f); const v0 = await row(t.id), vf = await row(f.id);
  await touchSwipe(p, t.title, -325); const pop = await until(() => S.popupOpen(p), 3000, 60); await shot(p, 'A89-date'); if (pop.ok) await p.keyboard.press('Escape'); await sleep(900); const back = await inList(p, t.title);
  await touchSwipe(p, f.title, -300, { ms: 70, hold: 0 }); await sleep(900); if (await S.popupOpen(p)) await p.keyboard.press('Escape'); const undo = await undoCount(p); await sleep(UNDO_MS + 1200);
  need({ '「날짜」 빠른 지정': pop.ok, '닫으면 행 있음': back, '서버 불변': kept(v0, await row(t.id)), '빠른 튕김에도 ↶ 없음': undo === 0, '튕긴 것 서버 불변': kept(vf, await row(f.id)), 'R4 0': rpcs(p, 'trash_tasks', f.id).length + rpcs(p, 'trash_tasks', t.id).length === 0 });
  return '왼쪽 끝까지 → 「날짜」 창, 닫으면 돌아옴. 빠른 튕김 포함 삭제 대기·R4 없음 (A90)';
});
await check('A91', () => phone.p, async () => {
  const p = await mobile(); const t = await mk('A91'); await waitRow(p, t); await touchSwipe(p, t.title, 340, { from: 50 }); const u1 = await undoShown(p); await shot(p, 'A91'); const s1 = await waitSrv(t.id, (r) => r.status === 'completed', 2500); if (await undoCount(p)) await btn(p, '되돌리기').click(); const s2 = await waitSrv(t.id, (r) => r.status === 'open');
  need({ '↶': u1.ok, completed: s1.ok, '↶ → open': s2.ok }); return '오른쪽 끝까지 → 완료·↶, ↶ → open';
});
// ---- 선택 모드 ----
await check('A28', () => main.p, async () => {
  const p = await desk(); const a = await mk('A31a'), b = await mk('A31b'), c = await mk('A31c'); for (const x of [a, b, c]) await waitRow(p, x);
  let menu = false; p.once('dialog', () => { menu = true; }); await rightClick(p, a.title); const one = await waitLabel(p, '1 선택됨'); await selCircle(p, b.title).click(); await selCircle(p, c.title).click(); const three = await waitLabel(p, '3 선택됨'); await shot(p, 'A28-select');
  await pressLabel(p, '선택 더보기'); await sleep(500); await shot(p, 'A31-more'); await p.getByRole('menuitem', { name: '완료', exact: true }).or(btn(p, '완료')).first().click(); const u1 = await undoShown(p); const ended = !(await hasLabel(p, '3 선택됨'));
  const s1 = await Promise.all([a, b, c].map((x) => waitSrv(x.id, (r) => r.status === 'completed', 2500))); if (await undoCount(p)) await btn(p, '되돌리기').click(); const s2 = await Promise.all([a, b, c].map((x) => waitSrv(x.id, (r) => r.status === 'open')));
  need({ '오른쪽 클릭 → 「1 선택됨」': one.ok && !menu, '「3 선택됨」': three.ok, '셋 completed': s1.every((x) => x.ok), '↶': u1.ok, '선택 끝': ended, '↶ → 셋 open': s2.every((x) => x.ok) });
  return '오른쪽 클릭 → 1 선택됨, 셋 → 더보기 「완료」 → 모두 completed·선택 끝·↶ → 모두 open (A31)';
});
await check('A34', () => main.p, async () => {
  const p = await desk(); const l = await mkList(`e6w-S${Date.now().toString(36).slice(-4)}`); const a = await mk('A34a'), k = await mk('A34k', { parent_id: a.id }), b = await mk('A34b'); await waitRow(p, a); await waitRow(p, b); await sleep(1500);
  await rightClick(p, a.title); await waitLabel(p, '1 선택됨'); await selCircle(p, b.title).click(); await pressLabel(p, '선택 이동'); await btn(p, `목록 ${l.name}`).waitFor({ timeout: 8000 }); await btn(p, `목록 ${l.name}`).click();
  const s = await Promise.all([a, k, b].map((x) => waitSrv(x.id, (r) => r.list_id === l.id))); need({ [`셋 다 대상 목록(${s.map((x) => x.ok)})`]: s.every((x) => x.ok) }); return '「선택 이동」 → 고른 둘과 하위가 대상 목록';
});
await check('A36', () => main.p, async () => {
  const p = await desk(); const t0 = L.localTs(L.dayOf(0)); const a = await mk('A36a'), b = await mk('A36b', { start_local: t0, is_all_day: true, is_floating: true, repeat_rule: 'RRULE:FREQ=DAILY;INTERVAL=1', repeat_basis: 'due', repeat_first_date: t0.slice(0, 10) }); await waitRow(p, a); await waitRow(p, b); const n0 = await K.count();
  await rightClick(p, a.title); await waitLabel(p, '1 선택됨'); await selCircle(p, b.title).click(); await pressLabel(p, '선택 날짜'); await sleep(700); await shot(p, 'A36-date'); await btn(p, '내일').click(); await sleep(900);
  const scope = (await L.nodes(p)).some((n) => /모든 회차|이번 회차|이 일정만/.test(n.all)); const day = L.localTs(L.dayOf(1)).slice(0, 10); const s = await Promise.all([a, b].map((x) => waitSrv(x.id, (r) => S.wall(r.start_local)?.slice(0, 10) === day)));
  need({ [`둘 다 내일(${s.map((x) => x.ok)})`]: s.every((x) => x.ok), '범위 창 없음': !scope, '규칙 그대로': s[1].value?.repeat_rule != null, '새 행 없음': (await K.count()) === n0 }); return '「선택 날짜」 → 내일: 둘 다 내일, 반복 포함 범위 창 없음';
});
await check('A35', () => main.p, async () => {
  const p = await desk(); const l = await mkList(`e6w-B${Date.now().toString(36).slice(-4)}`); const ids = (await R.ins(T, 'tasks', Array.from({ length: 50 }, (_, i) => ({ title: `e6w-n${String(i).padStart(2, '0')}`, list_id: l.id, sort_order: i })))).map((x) => x.id); st.made.push(...ids);
  await until(async () => (await L.menuRows(p)).some((r) => r.name === l.name), SYNC_WAIT); await L.openMenuRow(p, l.name); await until(() => inList(p, 'e6w-n00'), SYNC_WAIT); await sleep(2500);
  const count = async () => (await R.rest(T, `tasks?select=id&list_id=eq.${l.id}&deleted_at=not.is.null`)).json.length; const say50 = '50개의 작업을 삭제하시겠습니까?';
  await rightClick(p, 'e6w-n00'); await pressLabel(p, '모두 선택'); const all = await waitLabel(p, '50 선택됨'); const flip = await hasLabel(p, '모두 선택 취소'); await pressLabel(p, '선택 삭제'); const ask = await S.seen(p, say50, 3000); await shot(p, 'A35-50'); await btn(p, '취소').click(); await sleep(UNDO_MS + 1200); const c0 = await count(); const still = await hasLabel(p, '50 선택됨');
  if (!still) { await rightClick(p, 'e6w-n00'); await pressLabel(p, '모두 선택'); } await selCircle(p, 'e6w-n00').click(); const n49 = await waitLabel(p, '49 선택됨'); await pressLabel(p, '선택 삭제'); const ask2 = await S.seen(p, '작업을 삭제하시겠습니까', 900); const u1 = await undoShown(p); await btn(p, '되돌리기').click(); await sleep(UNDO_MS + 1200); const c1 = await count();
  await rightClick(p, 'e6w-n00'); await pressLabel(p, '모두 선택'); await pressLabel(p, '선택 삭제'); await S.seen(p, say50, 3000); await pressLabel(p, '삭제').catch(() => pressLabel(p, '확인')); const u2 = await undoShown(p); const fin = await until(async () => (await count()) === 50, UNDO_MS + SYNC_WAIT, 300); await L.openMenuRow(p, '기본함');
  need({ '50 선택됨': all.ok, '글이 「모두 선택 취소」로': flip, [`창 「${say50}」`]: ask, [`취소 → 서버 불변(${c0})`]: c0 === 0, '49 선택됨': n49.ok, '49개는 창 없음': !ask2, '49개 ↶': u1.ok, [`↶ → 서버 불변(${c1})`]: c1 === 0, '확인 → ↶': u2.ok, '50개 모두 휴지통': fin.ok });
  return '50개 → 확인 창·취소면 불변, 49개 → 창 없이 ↶·되돌림, 50개 확인 → 모두 휴지통 (ITEM-194)';
});
await check('A92', () => main.p, async () => {
  const p = await desk(); await btn(p, '목록 옵션').click(); await sleep(700); const items = (await L.nodes(p)).filter((n) => ['menuitem', 'button', 'checkbox', 'menuitemcheckbox', 'switch'].includes(n.role) && /숨기기|표시|그룹 및 정렬|^선택$/.test(S.label(n))).sort((a, b) => a.y - b.y).map(S.label); await shot(p, 'A92-menu');
  await pressLabel(p, '선택'); const z = await waitLabel(p, '0 선택됨'); const area = await hasLabel(p, '선택 모드'); await pressLabel(p, '선택 끝내기'); await sleep(400); const end = !(await hasLabel(p, '0 선택됨'));
  need({ [`줄 ${items.join('·')}`]: /완료된 할일/.test(items[0] ?? '') && items[1] === '그룹 및 정렬' && items[2] === '선택', '「0 선택됨」': z.ok, '끝내기': end }); return `⋮ ${items.join('·')} → 「0 선택됨」(영역 ${area}) → 끝내기`;
});
// ---- 서버 규칙 ----
await check('A26', () => null, async () => {
  const t = await mk('A26'), k = await mk('A26k', { parent_id: t.id }); const r = await R.rpc(T, 'purge_tasks', { p_task_ids: [t.id, k.id], p_skip_trash: true }); const left = (await R.rest(T, `tasks?select=id&id=in.(${t.id},${k.id})`)).json; const del = (await R.rest(T, `deletions?select=*&row_id=in.(${t.id},${k.id})`)).json;
  need({ [`R6 HTTP ${r.status}`]: r.ok, '행 없음': left.length === 0, [`삭제 기록 ${Array.isArray(del) ? del.length : JSON.stringify(del)}`]: del.length === 2 }); return '사용자 토큰 purge_tasks(휴지통 건너뛰기) → 행 0, 삭제 기록 2';
});
await check('A18', () => main.p, async () => {
  const p = await desk(); const t = await mk('A18'), o = await mk('A18o'); await waitRow(p, t); await waitRow(p, o); const n = async () => (await L.nodes(p)).filter((x) => /^개수 \d+$/.test(x.all) && !x.role).map((x) => x.all.slice(3)).slice(0, 5).join(',') ; const m0 = await n();
  await L.deleteRow(p, t.title); await sleep(300); const m1 = await n(); await R.patch(T, 'tasks', `id=eq.${o.id}`, { title: `${o.title}X` }); let seen = false; const pulled = await until(async () => { if (await inList(p, t.title)) seen = true; return inList(p, `${o.title}X`); }, 2500, 40); for (let i = 0; i < 40; i++) { if (await inList(p, t.title)) seen = true; await sleep(60); }
  const s = await waitSrv(t.id, (r) => r.deleted_at != null); need({ [`메뉴 개수 줄어듦(${m0.replace(/\n/g, ' ')} → ${m1.replace(/\n/g, ' ')})`]: m0 !== m1, '대기 중 당겨오기': pulled.ok, '다시 안 보임(확정 때 포함)': !seen, '휴지통': s.ok }); return `대기 중 당겨오기(${pulled.ms}ms)와 확정 동안 다시 보이지 않음, 메뉴 개수에서 빠짐`;
});
await check('A17', () => main.p, async () => {
  const p = await desk(); const t = await mk('A17', { content: '원래' }); await waitRow(p, t); await main.ctx.setOffline(true); await sleep(500);
  try { await D.editTitleViaDetail(p, t.title, `${t.title}고침`); await L.deleteRow(p, `${t.title}고침`); await undoShown(p); await sleep(UNDO_MS + 800); } finally { await main.ctx.setOffline(false); }
  const s = await waitSrv(t.id, (r) => r.deleted_at != null, 40000); await sleep(1500); need({ '복구 뒤 휴지통': s.ok, '고친 제목': s.value?.title === `${t.title}고침`, '안내 없음': !(await changedNotice(p)) }); return '오프라인에서 고치고 지움 → 복구 뒤 서버 휴지통·고친 제목, 안내 없음';
});
await check('A22', () => main.p, async () => {
  const p = await desk(); const xs = [await mk('A22a', { content: '하나' }), await mk('A22b'), await mk('A22c')]; for (const x of xs) await waitRow(p, x);
  await rightClick(p, xs[0].title); await waitLabel(p, '1 선택됨'); await selCircle(p, xs[1].title).click(); await selCircle(p, xs[2].title).click(); await pressLabel(p, '선택 삭제'); await undoShown(p); await R.patch(T, 'tasks', `id=eq.${xs[0].id}`, { content: '남이 고침' });
  const s = await Promise.all([1, 2].map((i) => waitSrv(xs[i].id, (r) => r.deleted_at != null))); const notice = await until(() => changedNotice(p), 6000, 80); await shot(p, 'A22'); await sleep(1500); const a = await row(xs[0].id);
  need({ '고친 것은 남음': a.deleted_at === null && a.content === '남이 고침', '나머지 둘 휴지통': s.every((x) => x.ok), '안내': notice.ok, '목록에 다시': await inList(p, xs[0].title) }); return '셋 지우고 대기 중 남이 하나를 고침 → 그것은 남고 안내, 둘은 휴지통';
});
await check('A20', () => null, async () => {
  const ctx = await context(); const p = await open(ctx, 'A20'); const a = await mk('A20a'), b = await mk('A20b'), va = await row(a.id); await waitRow(p, a); await waitRow(p, b);
  // 설정을 열면 최근 묶음이 확정되므로(A13), 두 묶음을 만든 뒤 설정 → 로그아웃으로 모두 확정되는지 본다.
  await L.deleteRow(p, a.title); await sleep(200); await L.deleteRow(p, b.title); const t0 = Date.now(); await btn(p, '메뉴 설정').or(btn(p, '설정')).first().click(); await btn(p, '로그아웃').waitFor({ timeout: 8000 }); await btn(p, '로그아웃').click(); const how = await until(async () => (await L.SEL.emailStart(p).count()) > 0, 15000); const out = Date.now() - t0;
  const ra = await waitSrv(a.id, (r) => r.deleted_at != null, 4000), rb = await waitSrv(b.id, (r) => r.deleted_at != null, 4000); await ctx.close();
  need({ '로그인 화면': how.ok, '앞 묶음 휴지통': ra.ok, '최근 묶음 휴지통': rb.ok }); return `두 묶음 지우고 로그아웃(${out}ms) → 둘 다 서버 휴지통`;
});

// ---- 목록 3장 나머지 (탭 둘, 상세를 연 채 하위 지우기, 키보드, 태그 칸, 재설정 링크, 알림 한도) ----
const typeInto = async (p, name, text, o = {}) => { const f = p.getByRole('textbox', { name, exact: true }).first(); await f.click(); await until(async () => ['INPUT', 'TEXTAREA'].includes(await p.evaluate(() => document.activeElement?.tagName)), 4000, 60); await sleep(250); await p.keyboard.type(text, { delay: 25, ...o }); };
await check('TABS', () => main.p, async () => {
  const p = await desk(); const a = await mk('TBa', { content: '글' }), b = await mk('TBb'); const q = await open(main.ctx, 'tab2', { first: false }); for (const x of [a, b]) { await waitRow(p, x); await waitRow(q, x); }
  await L.deleteRow(p, a.title); const u = await undoShown(p); const other = await inList(q, a.title); const sa = await waitSrv(a.id, (r) => r.deleted_at != null); const gone = await until(async () => !(await inList(q, a.title)), SYNC_WAIT);
  await L.deleteRow(p, b.title); await sleep(400); await L.deleteRow(q, b.title); const sb = await waitSrv(b.id, (r) => r.deleted_at != null); await sleep(4000); const rb = await row(b.id); const back = (await inList(p, b.title)) || (await inList(q, b.title)); const n = (await changedNotice(p)) || (await changedNotice(q)); await q.close();
  need({ '↶': u.ok, '휴지통': sa.ok, '다른 탭에서도 빠짐': gone.ok, '둘이 지워도 휴지통': sb.ok, [`한 번만(version ${b.version}→${rb.version})`]: rb.version === b.version + 1, '다시 안 나타남': !back });
  return `한 탭에서 지움 → 대기 중 다른 탭에는 보임 ${other}, 확정 뒤 빠짐. 두 탭이 같은 것을 지움 → version 한 번만 오름, 다시 안 나타남 (안내 ${n})`;
});
await check('SUBDEL', () => main.p, async () => {
  const p = await desk(); const par = await mk('SDp', { content: '부모 글' }), k = await mk('SDk', { parent_id: par.id, content: '하위 글' }), g = await mk('SDg', { parent_id: k.id }); await waitRow(p, par); await waitRow(p, k); await waitRow(p, g);
  await D.openDetailByRow(p, par.title); await L.deleteRow(p, k.title); const u = await undoShown(p); await sleep(400); await shot(p, 'SUBDEL-wide'); const still = await D.detailOpenCount(p); await btn(p, '되돌리기').click(); const back = await until(async () => (await inList(p, k.title)) && (await inList(p, g.title)), 2500, 40); await sleep(UNDO_MS + 1200); const r1 = await row(k.id);
  await L.deleteRow(p, k.title); const s = await Promise.all([k, g].map((x) => waitSrv(x.id, (r) => r.deleted_at != null))); const rp = await row(par.id); const open2 = await D.detailOpenCount(p);
  await D.closeDetail(p); const c = await mk('SDc', { content: '연 채' }); await waitRow(p, c); await D.openDetailByRow(p, c.title); await L.deleteRow(p, c.title); const uc = await undoShown(p); await sleep(700); const shut = await D.detailOpenCount(p); await shot(p, 'SUBDEL-self'); if (await undoCount(p)) await btn(p, '되돌리기').click(); await sleep(UNDO_MS + 1200); const rc = await row(c.id); if (await D.detailOpenCount(p)) await D.closeDetail(p);
  need({ '↶': u.ok, '부모 상세 그대로': still === 1 && open2 === 1, '↶ → 하위·손자 돌아옴': back.ok, '↶ → 서버 불변': r1.version === k.version, '두고 → 하위·손자 휴지통': s.every((x) => x.ok), '부모 그대로': rp.version === par.version && rp.content === '부모 글', '연 것 지우기 ↶': uc.ok && rc.deleted_at === null && rc.content === '연 채' });
  return `부모 상세를 연 채 하위 지우기: 상세 그대로, ↶ → 하위·손자 돌아오고 서버 불변, 두면 둘 다 휴지통·부모 불변. 연 것을 목록에서 지우면 상세 ${shut ? '열린 채' : '닫힘'}, ↶ → 글 그대로`;
});
await check('KEY', () => main.p, async () => {
  const p = await desk(); const b = await mk('KYb'), a = await mk('KYa'), k = await mk('KYk', { parent_id: a.id }); for (const x of [a, k, b]) await waitRow(p, x); await sleep(1200);
  // Flutter 의 포커스는 activeElement 에 안 나온다. 마우스를 치우고 Tab 마다 줄·접기 단추 자리의 그림이 처음과 달라졌는지로 순서를 잰다.
  await L.openMenuRow(p, '기본함'); await p.mouse.move(5, 895); await sleep(600);
  const bx = async (l) => { const b = await l.first().boundingBox(); return { x: Math.round(b.x), y: Math.round(b.y), width: Math.round(b.width), height: Math.round(b.height) }; }; const rb = async (t) => bx(D.rowLocator(p, t.title)); const fold = (await L.nodes(p)).find((n) => n.role === 'button' && /접기|펼치기|펴기/.test(n.label || n.all) && /KYa|하위/.test(n.label || n.all)); const R0 = { 부모줄: await rb(a), 하위줄: await rb(k), 다음줄: await rb(b) }; for (const r of Object.values(R0)) { r.x -= 6; r.width = 200; r.height -= 2; } if (fold) R0.접기 = { x: fold.x, y: fold.y, width: fold.w, height: fold.h };
  const snap = async () => Object.fromEntries(await Promise.all(Object.entries(R0).map(async ([n, clip]) => [n, (await p.screenshot({ clip })).toString('base64')]))); const base = await snap(); const order = []; let steps = 0, opened = null;
  for (let i = 0; i < 40 && order.length < 6; i++) { await p.keyboard.press('Tab'); await sleep(180); steps++; const now = await snap(); const hit = Object.keys(R0).filter((n) => now[n] !== base[n]).join('+'); if (hit) order.push(`${steps}:${hit}`); if (hit.startsWith('부모줄') && !opened) { await shot(p, 'KEY-focus'); await p.keyboard.press('Enter'); const op = await until(async () => (await D.detailOpenCount(p)) > 0, 5000); await sleep(600); await shot(p, 'KEY-open'); const sub = (await L.nodes(p)).some((n) => n.x > 830 && `${n.label}${n.all}`.includes(k.title)); const ttl = sub ? a.title : null; /* 오른쪽 상세에 그 줄의 하위가 보이면 그 줄의 상세다(제목 칸의 값은 누르기 전에는 비어 있다) */ await sleep(500); await D.closeDetail(p); await p.mouse.move(5, 895); await sleep(500); await shot(p, 'KEY-after'); const bk = await snap(); opened = { ok: op.ok && ttl === a.title, ttl, 열림: op.ok, back: bk['부모줄'] === now['부모줄'] }; } if (/다음줄/.test(hit)) break; }
  if (!opened?.ok) throw new Error(`순서 ${order.join(' > ')} 열림 ${JSON.stringify(opened)}`); need({ [`Tab 이 줄에 닿음(${order.join(' > ')})`]: order.length > 0, 'Enter → 그 줄의 상세': opened?.ok }); return `Tab 순서 ${order.join(' > ')} (접기 단추 노드 ${fold ? (fold.label || fold.all) : '없음'}), Enter → 그 줄의 상세, 닫은 뒤 포커스 테두리 돌아옴 ${opened.back}`;
});
await check('TAGIN', () => main.p, async () => {
  const p = await desk(); const t = await mk('TG'); await waitRow(p, t); await D.openDetailByRow(p, t.title); const x = Date.now().toString(36).slice(-4); const tags = async () => [...(await row(t.id)).tags].sort();
  await btn(p, '태그 입력').click(); await sleep(700); await typeInto(p, '태그', `e6a${x}`); await p.keyboard.press('Enter'); await p.keyboard.type(`e6b${x}`, { delay: 25 }); await sleep(500); const left = await p.getByRole('textbox', { name: '태그', exact: true }).first().inputValue().catch(() => null); await p.keyboard.press('Enter');
  const s1 = await until(async () => (await tags()).join() === `e6a${x},e6b${x}`, SYNC_WAIT, 300); const got1 = await tags();
  await sleep(400); await p.getByRole('textbox', { name: '태그', exact: true }).first().click(); await sleep(300); await p.evaluate((s) => { const e = document.activeElement; const d = new DataTransfer(); d.setData('text/plain', s); if (e.dispatchEvent(new ClipboardEvent('paste', { clipboardData: d, bubbles: true, cancelable: true }))) document.execCommand('insertText', false, s); }, `e6c\r\n${x}`); await sleep(500); const pasted = await p.getByRole('textbox', { name: '태그', exact: true }).first().inputValue().catch(() => null); await shot(p, 'TAGIN'); await p.keyboard.press('Enter'); await sleep(2500); const got2 = await tags();
  await D.closeDetail(p).catch(async () => { await p.keyboard.press('Escape'); await sleep(400); await D.closeDetail(p); });
  await D.openDetailByRow(p, t.title); await (await moreMenu(p, '태그')).click(); await sleep(900); await typeInto(p, '새 태그 이름', `e6d${x}`); await p.keyboard.press('Enter'); await sleep(500); await shot(p, 'TAGIN-dialog'); if (await btn(p, '확인').count()) await btn(p, '확인').click(); const s3 = await until(async () => (await tags()).includes(`e6d${x}`), SYNC_WAIT, 300); await D.closeDetail(p).catch(() => {});
  for (const n of [...new Set([...got2, `e6d${x}`])]) await R.rpc(T, 'delete_tag', { p_name: n }).catch(() => {});
  need({ [`Enter 두 번 → ${got1}`]: s1.ok, [`이어 친 글 남음(${left})`]: left === `e6b${x}`, [`붙여 넣은 줄바꿈이 태그에 없음(${JSON.stringify(got2)})`]: got2.length === 3 && got2.every((n) => !/[\r\n]/.test(n)), '「태그 추가」 창 Enter': s3.ok });
  return `Enter → 태그, 이어 친 글 남음, 붙여 넣은 \\r\\n → 칸 ${JSON.stringify(pasted)}·태그 ${JSON.stringify(got2.find((n) => n.startsWith('e6c')))}, 창의 Enter 도 붙음`;
});
await check('RESET', () => main.p, async () => {
  const ctx = await context(); const p = await open(ctx, 'reset'); await openFlutter(p, `${L.APP_URL}/reset-password?error=access_denied&error_code=otp_expired&error_description=LEAKTEXT`, { limitMs: L.LOAD_LIMIT }); const two = ['링크가 만료되었거나 이미 사용되었습니다. 비밀번호 찾기를 다시 해 주세요.', '로그아웃한 뒤 비밀번호 찾기를 다시 해 주세요.'];
  const ok = await until(async () => { const all = (await L.nodes(p)).map((n) => `${n.label}\n${n.all}`).join('\n'); return two.every((x) => all.includes(x)); }, 15000); await shot(p, 'RESET'); const all = (await L.nodes(p)).map((n) => `${n.label}\n${n.all}`).join('\n'); const boxes = await p.getByRole('textbox').count(); const url = p.url(); await p.goBack().catch(() => {}); await ctx.close();
  need({ '두 줄': ok.ok, '링크의 글은 안 보임': !all.includes('LEAKTEXT'), '비밀번호 칸 없음': boxes === 0 }); return `로그인한 채 만료 링크 → 두 줄, 링크의 글·비밀번호 칸 없음 (주소에 남음 ${url.includes('LEAKTEXT')})`;
});
await check('REMLIM', () => main.p, async () => {
  const p = await desk(); const plan0 = (await R.rest(T, 'entitlements?select=plan')).json?.[0]?.plan ?? 'free'; if (plan0 !== 'pro') await R.rpc(T, 'set_plan', { p_new_plan: 'pro' });
  try {
    const d = L.localTs(L.dayOf(3, 9, 0)); const t = await mk('RL', { start_local: d, is_all_day: false, is_floating: false, time_zone: 'Asia/Seoul', reminders: ['TRIGGER:-PT5M', 'TRIGGER:-PT30M'] }); await waitRow(p, t); await sleep(4000); await D.openDetailByRow(p, t.title); await S.openSheetFromDetail(p);
    const rowName = (await S.buttonNames(p, /^알림/))[0]; await btn(p, rowName).click(); await sleep(700); const before = (await S.buttonNames(p, /일찍|시간에|정각/)); await main.ctx.setOffline(true); await pressLabel(p, '1시간 일찍'); await sleep(300); await shot(p, 'REMLIM-pick'); await pressLabel(p, '확인').catch(() => {}); await sleep(500); await S.saveSheet(p); await D.closeDetail(p); await sleep(700);
    await R.rpc(T, 'set_plan', { p_new_plan: 'free' }); await main.ctx.setOffline(false); let txt = null; const sawIt = await until(async () => { txt = (await L.nodes(p)).map((n) => n.label || n.all).find((x) => /알림/.test(x) && /개/.test(x) && x.length < 200) ?? null; return !!txt; }, 45000, 150); await shot(p, 'REMLIM'); const r = await row(t.id);
    need({ [`알림 한도 글 (${txt}; 줄 ${before})`]: sawIt.ok, '서버는 2개': r.reminders.length === 2 }); return `오프라인에서 셋째 알림 저장 → 무료로 바꾸고 온라인 → 「${txt}」, 서버 2개 그대로`;
  } finally { await main.ctx.setOffline(false); await R.rpc(T, 'set_plan', { p_new_plan: plan0 }); }
});
// ---- 목록 4장: 저장소가 다른 두 기기 ----
const second = { p: null, ctx: null };
async function dev2() { if (!second.p) { second.ctx = await context(); second.p = await open(second.ctx, 'dev2'); } return second.p; }
const itemsOf = async (id) => (await R.rest(T, `checklist_items?select=id,title,is_checked&task_id=eq.${id}&order=sort_order`)).json;
async function mkCheck(n, names) { const t = await mk(n, { kind: 'checklist' }); await R.ins(T, 'checklist_items', names.map((title, i) => ({ task_id: t.id, title, sort_order: i + 1, is_checked: false }))); return t; }
async function noticeCount(p, ms, was = false) { // 안내가 새로 뜬 횟수. 언제 뜨고 꺼졌는지와 그 글을 로그에 남긴다.
  let on = was, n = 0; const t0 = Date.now(), tl = []; while (Date.now() - t0 < ms) { const m = (await L.nodes(p)).map((x) => (x.label || x.all).replace(/\s+/g, ' ')).filter((x) => /다른 기기에서/.test(x)).sort((a, b) => a.length - b.length)[0]; const x = !!m; if (x && !on) n++; if (x !== on) tl.push(`${Date.now() - t0}ms ${x ? `뜸 「${m.slice(0, 80)}」` : '꺼짐'}`); on = x; await sleep(100); }
  p.__notice = tl; return n;
}
const addItem = async (p, s) => { await typeInto(p, '항목 추가', s); await p.keyboard.press('Enter'); await sleep(500); };
await check('DEV1', () => main.p, async () => {
  const p = await desk(), q = await dev2(); const t = await mkCheck('D1', ['하나', '둘']); await waitRow(p, t); await waitRow(q, t); await sleep(2500);
  await D.openDetailByRow(q, t.title); await D.openDetailByRow(p, t.title); await sleep(800); await addItem(q, '남이더함'); await sleep(50); const nn = noticeCount(q, 9000), np = noticeCount(p, 9000); await btn(p, '텍스트로 변환').click(); const [cq, cp] = await Promise.all([nn, np]); const r = await row(t.id), it = await itemsOf(t.id); await shot(p, 'DEV1-a'); await shot(q, 'DEV1-b');
  await D.closeDetail(p); await D.closeDetail(q); const text = `${r.content}|${it.map((x) => x.title)}`; need({ [`더한 글이 본문이나 항목에 남음 (${text})`]: text.includes('남이더함'), [`본문에 없으면 안내(${cp}/${cq})`]: r.content.includes('남이더함') || cp + cq > 0, [`안내 한 번씩(${cp}/${cq})`]: cp <= 1 && cq <= 1 });
  return `한쪽이 글 모드로 바꾸는 사이 다른 쪽이 항목 더함: 서버 본문 ${JSON.stringify(r.content)}·항목 ${it.map((x) => x.title).join('·')}, 안내 바꾼 쪽 ${cp}·더한 쪽 ${cq}`;
});
await check('DEV1B', () => main.p, async () => {
  const p = await desk(), q = await dev2(); const t = await mkCheck('D2', ['같은항목']); await waitRow(p, t); await waitRow(q, t); await sleep(2500); await D.openDetailByRow(q, t.title); await sleep(600);
  await second.ctx.setOffline(true); await sleep(300); const f = q.getByRole('textbox', { name: /같은항목|항목 제목|항목 글/ }).first(); const names = (await L.nodes(q)).map(S.label).filter((x) => /항목/.test(x)); if (!(await f.count())) { await second.ctx.setOffline(false); throw new Error(`항목 칸을 못 찾음: ${names.join(' / ')}`); }
  await f.click(); await sleep(400); await q.keyboard.press('End'); await q.keyboard.type(' 내글', { delay: 25 }); await sleep(300); await D.closeDetail(q); await sleep(500); const it0 = await itemsOf(t.id); await R.patch(T, 'checklist_items', `id=eq.${it0[0].id}`, { title: '남이고침' }); await sleep(500);
  await second.ctx.setOffline(false); const c = await noticeCount(q, 12000); const it = await itemsOf(t.id); need({ [`내가 친 글이 이김 (${it[0].title})`]: it[0].title === '같은항목 내글', [`안내 한 번(${c}: ${q.__notice.join(' → ')})`]: c === 1 }); return `끊긴 채 같은 항목을 고침, 그 사이 남이 고침 → 「${it[0].title}」, 안내 ${c}번 (Q215)`;
});
for (const [id, reopen] of [['DEV2', false], ['DEV2R', true]]) await check(id, () => main.p, async () => {
  const p = await desk(); let q = await dev2(); const t = await mkCheck('D3', ['있던것']); await waitRow(p, t); await waitRow(q, t); await sleep(2500); await D.openDetailByRow(q, t.title); await sleep(600); await second.ctx.setOffline(true); await sleep(300); await addItem(q, '끊긴채더함'); await sleep(600); await D.closeDetail(q); if (reopen) await q.close();
  await D.openDetailByRow(p, t.title); await sleep(500); await btn(p, '텍스트로 변환').click(); await waitSrv(t.id, (r) => r.content?.includes('있던것')); await D.closeDetail(p); await second.ctx.setOffline(false); let c; if (reopen) { q = watch(await second.ctx.newPage(), 'dev2'); second.p = q; const cnt = (async () => { await L.openLoggedIn(q, openFlutter); return noticeCount(q, 15000); })(); c = await cnt; await L.openMenuRow(q, '기본함'); } else c = await noticeCount(q, 15000);
  const r = await row(t.id), it = await itemsOf(t.id); await shot(q, id); let c2 = 0; if (!reopen) { const was = await changedNotice(q); await R.patch(T, 'tasks', `id=eq.${t.id}`, { priority: 5 }); c2 = await noticeCount(q, 6000, was); }
  need({ [`글이 서버에 있음(${r.content}|${it.map((x) => x.title)})`]: `${r.content}|${it.map((x) => x.title)}`.includes('끊긴채더함'), [`안내 한 번(${c})`]: c === 1, '다시 안 뜸': c2 === 0 }); return `끊고 항목 더함${reopen ? '·탭을 닫고 다시 엶' : ''}, 다른 쪽이 글 모드로 바꿈, 다시 이음 → 안내 ${c}번, 항목은 서버에 남음(${it.map((x) => x.title).join('·')})`;
});
await check('DEV3', () => main.p, async () => {
  const p = await desk(), q = await dev2(); const out = [];
  { const t = await mk('D4', { content: '글' }); await waitRow(p, t); await waitRow(q, t); await second.ctx.setOffline(true); await sleep(300); await D.editTitleViaDetail(q, t.title, `${t.title}내고침`); await L.deleteRow(p, t.title); await waitSrv(t.id, (r) => r.deleted_at != null); await second.ctx.setOffline(false); const c = await noticeCount(q, 12000); const r = await row(t.id), vis = await inList(q, `${t.title}내고침`); await shot(q, 'DEV3-a'); out.push(`남이 휴지통에 넣은 것을 끊긴 채 고침 → 서버 제목 고침 ${r.title.endsWith('내고침')}·휴지통 ${r.deleted_at !== null}, 목록에 ${vis}, 안내 ${c}`); if (!r.title.endsWith('내고침') && c === 0) throw new Error(out.join(' / ')); if (r.deleted_at !== null && c === 0 && !vis) out.push('안내 없이 목록에서 빠짐(지운 것은 남의 휴지통에 있음)'); }
  { const t = await mk('D5'); await waitRow(p, t); await waitRow(q, t); await L.deleteRow(p, t.title); await waitSrv(t.id, (r) => r.deleted_at != null); await until(async () => !(await inList(q, t.title)), SYNC_WAIT); await R.rpc(T, 'restore_tasks', { p_task_ids: [t.id] }); const s = await waitSrv(t.id, (r) => r.deleted_at === null); const b1 = await until(() => inList(q, t.title), SYNC_WAIT), b2 = await until(() => inList(p, t.title), SYNC_WAIT); out.push(`다른 기기가 복원 → 서버 ${s.ok}, 두 화면에 다시 ${b1.ok}·${b2.ok}`); if (!s.ok || !b1.ok || !b2.ok) throw new Error(out.join(' / ')); }
  { const t = await mk('D6', { content: '원래' }); await waitRow(p, t); await waitRow(q, t); await second.ctx.setOffline(true); await sleep(300); await L.deleteRow(q, t.title); await sleep(UNDO_MS + 700); await R.patch(T, 'tasks', `id=eq.${t.id}`, { content: '남이 고침' }); await second.ctx.setOffline(false); const c = await noticeCount(q, 12000); const r = await row(t.id); out.push(`끊긴 채 지운 것을 남이 고침 → 휴지통 ${r.deleted_at !== null}·본문 「${r.content}」·안내 ${c}·목록에 ${await inList(q, t.title)}`); if (r.deleted_at !== null || c !== 1 || !(await inList(q, t.title))) throw new Error(out.join(' / ')); }
  return out.join(' / ');
});

// 1-9 (Pro) 「지속 시간」에서 알림만, 3-4 선택 화면의 Enter, 3-1 지운 것의 알림, 3-10 일괄 「날짜」의 권한 안내
await check('DUR', () => main.p, async () => {
  const p = await desk(); const plan0 = (await R.rest(T, 'entitlements?select=plan')).json?.[0]?.plan ?? 'free'; const at9 = L.localTs(L.dayOf(5, 9, 0)); const out = [];
  try {
    if (plan0 !== 'pro') { await R.rpc(T, 'set_plan', { p_new_plan: 'pro' }); await sleep(4000); }
    for (const [pickName, wantEnd] of [['5분 일찍', null], ['끝날 때', L.localTs(L.dayOf(5, 10, 0))]]) {
      const t = await mk('DU', { start_local: at9, is_all_day: false, is_floating: true }); await waitRow(p, t); await D.openDetailByRow(p, t.title); await S.openSheetFromDetail(p); await btn(p, '지속 시간').click(); await sleep(700); await btn(p, await S.sheetRow(p, '알림')).click(); await sleep(800);
      const it = p.getByRole('checkbox', { name: pickName, exact: true }).or(btn(p, pickName)).first(); if (!(await it.count())) throw new Error(`「${pickName}」 없음: ${(await S.buttonNames(p, /./)).join('·')}`); await it.click(); await sleep(300); await btn(p, '확인').click(); await sleep(600); await btn(p, '날짜').last().click(); await sleep(500); await S.saveSheet(p); const r = (await waitSrv(t.id, (x) => x.reminders?.length > 0)).value; await D.closeDetail(p);
      out.push(`${pickName} → 마감 ${S.wall(r?.due_local)}, 알림 ${r?.reminders}`); if ((S.wall(r?.due_local) ?? null) !== wantEnd) throw new Error(out.join(' / '));
    }
  } finally { if (plan0 !== 'pro') await R.rpc(T, 'set_plan', { p_new_plan: plan0 }); }
  return out.join(' / ');
});
await check('SELENT', () => main.p, async () => {
  const p = await desk(); const b = await mk('SEb'), a = await mk('SEa'); await waitRow(p, a); await waitRow(p, b); await rightClick(p, a.title); await waitLabel(p, '1 선택됨'); await p.mouse.move(5, 895); let two = false, n = 0;
  for (; n < 14 && !two; n++) { await p.keyboard.press('Tab'); await sleep(120); const f = (await p.screenshot({ clip: await (async () => { const x = await selCircle(p, b.title).boundingBox(); return { x: x.x - 30, y: x.y + 6, width: 160, height: Math.min(34, x.height - 8) }; })() })).toString('base64'); if (n === 0) var f0 = f; else if (f !== f0) { await shot(p, 'SELENT'); await p.keyboard.press('Enter'); two = (await waitLabel(p, '2 선택됨', 2000)).ok; break; } }
  await pressLabel(p, '선택 끝내기'); need({ [`Tab ${n + 1}번 뒤 Enter → 2 선택됨`]: two }); return `선택 화면에서 Tab 으로 줄에 가서 Enter → 「2 선택됨」 (Tab ${n + 1}번)`;
});
const spy = ([perm]) => { const Real = window.Notification; window.__log = []; window.__asked = 0; window.Notification = class extends Real { constructor(t, o) { super(t, o); window.__log.push({ t, at: Date.now() }); } static get permission() { return perm ?? Real.permission; } static requestPermission() { window.__asked++; return Promise.resolve(perm ?? Real.permission); } }; };
await check('DELREM', () => null, async () => {
  const ctx = await context(); await ctx.grantPermissions(['notifications'], { origin: new URL(L.APP_URL).origin }); await ctx.addInitScript(spy, [null]); const p = await open(ctx, 'delrem');
  try {
    const due = new Date(Math.ceil((Date.now() + 60000) / 60000) * 60000); const f = { start_local: L.localTs(due), is_all_day: false, is_floating: true, reminders: ['TRIGGER:PT0S'] }; const a = await mk('DRdel', f), b = await mk('DRkeep', f), c = await mk('DRundo', f); for (const x of [a, b, c]) await waitRow(p, x);
    await L.deleteRow(p, c.title); await undoShown(p); await btn(p, '되돌리기').click(); await sleep(600); await L.deleteRow(p, a.title); await waitSrv(a.id, (r) => r.deleted_at != null); await p.reload(); await L.openLoggedIn(p, openFlutter); await until(async () => (await p.evaluate(() => window.__log.length)) >= 2, due - Date.now() + 80000, 500); await sleep(5000); const log = await p.evaluate(() => window.__log.map((x) => x.t));
    need({ [`남긴 것·↶ 한 것만 (${log})`]: log.includes(b.title) && log.includes(c.title) && !log.includes(a.title) && log.length === 2 }); return '같은 시각 셋: 지우고 새로고침한 것은 알림 없음, ↶ 한 것과 둔 것은 한 번씩';
  } finally { await ctx.close(); }
});
await check('BULKPERM', () => null, async () => {
  const ctx = await context(); await ctx.addInitScript(spy, ['default']); const p = await open(ctx, 'bulkperm');
  try {
    const f = { start_local: L.localTs(L.dayOf(2, 9, 0)), is_all_day: false, is_floating: true, reminders: ['TRIGGER:PT0S'] }; const a = await mk('BPa', f), b = await mk('BPb', f); await waitRow(p, a); await waitRow(p, b); const before = await p.evaluate(() => window.__asked); await rightClick(p, a.title); await waitLabel(p, '1 선택됨'); await selCircle(p, b.title).click(); await pressLabel(p, '선택 날짜'); await sleep(700); await btn(p, '내일').click(); const s = await waitSrv(b.id, (r) => r.version > b.version); const asked = await until(async () => (await p.evaluate(() => window.__asked)) > before, 6000, 100); await p.screenshot({ path: `${DIR}/web-BULKPERM.png` });
    need({ '저장': s.ok, [`저장 뒤 권한을 물음(앞 ${before})`]: asked.ok && before === 0 }); return `일괄 「날짜」 뒤 브라우저 권한을 한 번 물음 ${await p.evaluate(() => window.__asked)}`;
  } finally { await ctx.close(); }
});

await check('MOVEADD', () => main.p, async () => {
  const p = await desk(); const t = await mk('MA'), k = await mk('MAk', { parent_id: t.id }); await waitRow(p, t); await sleep(1000); const nm = `e6w-새목록${Date.now().toString(36).slice(-4)}`;
  await L.hoverRow(p, t.title); await btn(p, `${t.title} 이동`).first().click(); await sleep(900); await pressLabel(p, '+ 목록 추가').catch(() => pressLabel(p, '목록 추가')); await sleep(1200); await shot(p, 'MOVEADD'); await L.typeIntoAny(p, L.SEL.nameInput(p), nm); await btn(p, '목록 저장').first().click();
  const l = (await until(async () => (await R.rest(T, `lists?select=id,name&name=eq.${encodeURIComponent(nm)}`)).json?.[0], SYNC_WAIT, 200)).value; if (l) lists.push(l.id); const s = await Promise.all([t, k].map((x) => waitSrv(x.id, (r) => r.list_id === l?.id))); await sleep(700); await shot(p, 'MOVEADD-after');
  need({ '새 목록이 서버에': !!l, '하위까지 옮겨짐': s.every((x) => x.ok) }); return '이동 창 「+ 목록 추가」 → 만든 목록으로 하위까지 옮겨짐';
});

await K.clean().catch(() => {});
for (const id of lists) await R.rpc(T, 'delete_list', { p_list_id: id }).catch(() => {});
if (errors.length) writeFileSync(`${DIR}/web-pageerror-stack.log`, errors.join('\n----\n'));
say(errors.length === 0, 'JS', errors.length ? `화면 오류 ${errors.length}: ${errors[0].split('\n')[0].slice(0, 160)}` : '검사 내내 page error 0');
await br.close();
process.exit(st.failed ? 1 : 0);
