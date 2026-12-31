// 스프린트 6A-1 웹 판정 (평가자 작성). 계약 harness/contracts/sprint-6A.md 7장의 E2E 기준과 device-web-checklist-6a.md 3장.
// 기대값은 계약·spec §5.11.6·§5.11.7·§5.4 에서 가져왔다. 서버 확인은 anon 키 + 사용자 토큰만 쓴다.
// ./init.sh --test 로 띄운 웹을 연다. SPRINT6A1_CHECKS=A2,A16 처럼 고를 수 있다.
// 못 보는 것: 실제 OS 알림 창, 실제 브라우저 창 닫기(탭 닫기는 Page.close 로 beforeunload·pagehide 까지), 화면 읽기 프로그램.
import { mkdirSync } from 'node:fs';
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
async function context({ w = 1280, h = 900, touch = false } = {}) { return br.newContext({ viewport: { width: w, height: h }, hasTouch: touch, isMobile: touch, deviceScaleFactor: touch ? 2 : 1 }); }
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

await K.clean().catch(() => {});
for (const id of lists) await R.rpc(T, 'delete_list', { p_list_id: id }).catch(() => {});
say(errors.length === 0, 'JS', errors.length ? `화면 오류 ${errors.length}: ${errors[0].split('\n')[0].slice(0, 160)}` : '검사 내내 page error 0');
await br.close();
process.exit(st.failed ? 1 : 0);
