// 스프린트 3C 동기화 수정 묶음(H1·H2·H3·D2·C1~C5·S18·「항목 추가」) 웹 두 브라우저 검사 (평가자 작성).
// 계약: harness/contracts/sprint-3C-fix-sync.md 8절 「두 기기·오프라인 확인」 + 끝의 「사람 결정 추가」.
//
// 기본 실행(run-all.sh)은 아무것도 하지 않고 SKIP (새 데이터를 많이 만들고 오래 걸린다).
// SPRINT3CFIX_FULL=1 이면 돈다. SPRINT3CFIX_ONLY=H3,H1,H2,D2,C2,C3,C5,P2,S18 처럼 묶음을 고른다.
// 계정: SPRINT3CFIX_ACC=<이메일·비밀번호 JSON 경로, 저장소 밖> 이 있으면 그 계정, 없으면 새 계정 하나.
// - 끊기: ctx.setOffline(true). 끊긴 동안 서버에 나타나면 그 검사는 FAIL(무효).
// - 응답 유실: route.fetch() 로 서버에는 보내고 route.abort() 로 답만 버린다.
// - 서버 확인은 anon 키 + 사용자 토큰만. 계정 값·토큰은 출력하지 않는다.
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { randomUUID as uid } from 'node:crypto';

if (process.env.SPRINT3CFIX_FULL !== '1') {
  console.log('SKIP FIX SPRINT3CFIX_FULL=1 일 때만 돈다 (판정 없음)');
  process.exit(0);
}
const { chromium } = await import('playwright');
const { openFlutter } = await import('./flutter-page.mjs');
const L = await import('./sprint-4A-2-lib.mjs');
const D = await import('./sprint-4B-1-lib.mjs');
const { sleep, until, first, btn, SEL, ART, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { rest, ins, patch, rpc } = R;
const ONLY = (process.env.SPRINT3CFIX_ONLY ?? 'H3,H1,H2,D2,C2,C3,C5,P2,S18').split(',');
const PFX = process.env.SPRINT3CFIX_PFX ?? 'sprint-3C-fixrev';
const MOVED = '목록이 없어져 받은편지함에 저장했습니다';
const CHANGED = '다른 기기에서 바뀜';

let failed = 0;
const pageErrors = [];
const pass = (id, m) => console.log(`PASS ${id} ${m}`);
const fail = (id, m) => { failed++; console.log(`FAIL ${id} ${m}`); };
process.on('unhandledRejection', (e) => fail('ERR', `처리되지 않은 거절: ${first(e)}`));
const shot = async (p, n) => { const f = join(ART, `${PFX}-${n}.png`); await p.screenshot({ path: f }).catch(() => {}); return `harness/checks/artifacts/${PFX}-${n}.png`; };
const net = [];
function track(p, tag) {
  p.setDefaultTimeout(L.STEP_LIMIT);
  p.on('pageerror', (e) => pageErrors.push(`[${tag}] ${new Date().toISOString()}\n${String(e.stack ?? e.message)}`));
  if (process.env.SPRINT3CFIX_CONSOLE) p.on('console', (m) => { if (m.text().includes(process.env.SPRINT3CFIX_CONSOLE)) console.log(`INFO [${tag}] ${m.text().slice(0, 1500)}`); });
  p.on('request', (r) => {
    const u = r.url();
    if (!u.startsWith(`${E.url}/rest/v1/`) || r.method() === 'GET') return;
    const e = { t: Date.now(), tag, m: r.method(), path: u.slice(E.url.length + 9).split('?')[0], q: u.split('?')[1] ?? '', body: r.postData() ?? '' };
    net.push(e);
    r.response().then(async (x) => { e.st = x?.status() ?? null; e.res = (await x?.text().catch(() => '') ?? '').slice(0, 300); }).catch(() => {});
  });
}
const browser = await chromium.launch();
let acc;
if (process.env.SPRINT3CFIX_ACC) {
  acc = JSON.parse(readFileSync(process.env.SPRINT3CFIX_ACC, 'utf8'));
  Object.assign(acc, await R.userToken(acc.email, acc.password));
} else { acc = await R.signup('3cfix'); console.log('INFO 새 계정 1개'); }
const T = acc.token;
const st = Date.now().toString(36).slice(-4);
const inbox = (await rest(T, 'lists?select=*&is_inbox=eq.true')).json[0];

async function open(tag, { w = 1280, h = 900 } = {}) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h }, hasTouch: w < 600 });
  const p = await ctx.newPage();
  track(p, tag);
  await L.login(p, acc.email, acc.password, openFlutter);
  await sleep(2500);
  return { ctx, p };
}
// ---- 서버
const mkTask = (title, o = {}) => ins(T, 'tasks', { id: uid(), list_id: inbox.id, title, sort_order: -(Date.now() % 1e9), ...o });
const mkList = (name) => ins(T, 'lists', { id: uid(), name, sort_order: 1 });
const byId = async (id, t = 'tasks') => (await rest(T, `${t}?select=*&id=eq.${id}`)).json?.[0] ?? null;
const byTitle = async (title) => (await rest(T, `tasks?select=*&title=eq.${encodeURIComponent(title)}`)).json?.[0] ?? null;
const srv = (fn, limit = SYNC_WAIT) => until(fn, limit, 250);
// ---- 화면
const tb = (p, n) => p.getByRole('textbox', { name: n, exact: true });
const mi = (p, n) => p.getByRole('menuitem', { name: n, exact: true }).or(btn(p, n)).first();
const has = async (p, title) => (await D.rowLocator(p, title).count()) > 0;
const waitRow = async (p, title, yes = true, limit = SYNC_WAIT) => (await until(async () => (await has(p, title)) === yes, limit, 200)).ok;
// 안내 모으기: 0.1초마다 「동기화 안내」·「동기화 오류」·「상세 안내」 글자를 모은다 (금방 사라지는 것도 잡으려고)
async function collect(p) {
  await p.evaluate(() => {
    window.__n = new Map(); clearInterval(window.__t);
    window.__t = setInterval(() => {
      for (const n of document.querySelectorAll('flt-semantics')) {
        const a = n.getAttribute('aria-label') || ''; const x = (n.innerText || '').trim();
        const k = ['동기화 안내', '동기화 오류', '상세 안내'].find((q) => a.startsWith(q) || x.startsWith(q));
        if (!k) continue;
        const s = `${k}|${(a.startsWith(k) ? a.slice(k.length) + ' ' + x : x.slice(k.length)).replace(/\s+/g, ' ').trim()}`;
        if (s.length < 300) window.__n.set(s, (window.__n.get(s) || 0) + 1);
      }
    }, 100);
  });
}
// 안내 줄은 다음 안내가 올 때까지 남는다 → 앞 검사의 문구가 섞이지 않게 새로 열고 모은다
async function fresh(p) { await p.reload(); await SEL.listLoaded(p).waitFor({ state: 'attached', timeout: L.LOAD_LIMIT }); await sleep(3500); if (await lineNow(p, '동기화 안내')) throw new Error('새로 연 화면에 안내가 이미 있음'); await collect(p); }
const notes = (p) => p.evaluate(() => [...window.__n.keys()]);
const clean = async (p, what = ['동기화 안내', '동기화 오류']) => (await notes(p)).filter((x) => what.some((w) => x.startsWith(w)));
const lineNow = async (p, k) => (await L.nodes(p)).filter((n) => n.label.startsWith(k) || n.all.startsWith(k)).map((n) => (n.label + ' ' + n.all).trim())[0] ?? null;
async function goList(p, name) {
  if (!(await SEL.row(p, name).count()) && (await SEL.menuOpen(p).count())) { await SEL.menuOpen(p).click(); await sleep(700); }
  const r = await until(async () => (await SEL.row(p, name).count()) > 0, SYNC_WAIT);
  if (!r.ok) throw new Error(`메뉴에 「${name}」 없음`);
  await SEL.row(p, name).first().click(); await sleep(1100);
}
async function quickAdd(p, text) {
  if (!(await SEL.quickAdd(p).count())) await SEL.quickAddOpen(p).click();
  await L.typeIntoAny(p, SEL.newItemInput(p), text);
  await SEL.addButton(p).click();
  await until(async () => (await SEL.newItemInput(p).inputValue().catch(() => '')) === '', 8000, 100);
  for (let i = 0; i < 4 && await SEL.quickAdd(p).count(); i++) { await p.keyboard.press('Escape'); await sleep(500); }
  if (await SEL.quickAdd(p).count()) throw new Error('빠른 추가가 안 닫힘');
  if (!(await waitRow(p, text, true, 6000))) throw new Error(`빠른 추가한 「${text}」 행이 안 보임`);
}
// 6A-1 검수에서 옮김(계약 sprint-6A.md 12장): 행에 마우스를 올려 「바로 삭제」. del 은 확정(3초)까지 기다린다. 확인 창이 뜨면 기다리지 않는다.
const pressDel = L.deleteRow;
async function del(p, title) { await pressDel(p, title); await sleep(500); if (!(await dialog(p))) await sleep(L.UNDO_MS + 500); }
const dialog = async (p) => (await p.getByText('영구 삭제', { exact: true }).count()) > 0 || (await L.nodes(p)).some((n) => /영구 삭제/.test(n.label));
async function typeIn(p, loc, text, { clear = false } = {}) {
  // 화면 밖의 칸을 바로 누르면 스크롤이 자리 잡기 전에 눌러 가운데의 다른 칸에 들어간다(5B 합치기 3단계, step3-addprobe.log).
  // 사람처럼 칸을 보이게 하고 자리가 멈춘 뒤 누르고, 고른 칸에 포커스가 갔는지 확인한다.
  await loc.scrollIntoViewIfNeeded(); let y = null;
  const still = await until(async () => { const b = await loc.boundingBox(); const same = b && y !== null && Math.abs(b.y - y) < 0.5; y = b?.y ?? null; return same; }, 5000, 250);
  if (!still.ok) throw new Error('입력 칸의 자리가 멈추지 않음');
  await loc.click();
  const f = await until(async () => ['INPUT', 'TEXTAREA'].includes(await p.evaluate(() => document.activeElement?.tagName)), 5000, 60);
  if (!f.ok) throw new Error('입력 칸에 포커스가 안 감');
  if (!(await until(async () => loc.evaluate((n) => n === document.activeElement || n.contains(document.activeElement)), 3000, 60)).ok) throw new Error('고른 칸이 아닌 다른 칸에 포커스가 감');
  await sleep(250);
  if (clear) { await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.press('Backspace'); } else await p.keyboard.press('End');
  if (text) await p.keyboard.type(text, { delay: 12 });
}
async function editTitle(p, old, neu, { close = true } = {}) {
  await D.openDetailByRow(p, old);
  await typeIn(p, tb(p, '상세 제목').first(), neu, { clear: true });
  if (close) await D.closeDetail(p);
}
async function renameTag(p, a, b) {
  if (!(await SEL.row(p, a).count())) { await SEL.row(p, '태그').first().click(); await sleep(700); }
  await SEL.row(p, a).first().click({ button: 'right' }); await sleep(700);
  await mi(p, '이름 바꾸기').click(); await sleep(600);
  await L.typeIntoAny(p, SEL.nameInput(p).or(p.getByRole('textbox')).first(), b);
  await p.keyboard.press('Enter'); await sleep(900);
}
async function deleteListUi(p, name) {
  await SEL.row(p, name).first().click({ button: 'right' }); await sleep(700);
  await mi(p, '삭제').click(); await sleep(600);
  await btn(p, '확인').click(); await sleep(900);
}
async function moreMenu(p, name) {
  await btn(p, '상세 더보기').click();
  await until(async () => (await p.getByRole('menuitem', { name, exact: true }).count()) > 0, 5000, 80);
  await sleep(350); await p.getByRole('menuitem', { name, exact: true }).first().click(); await sleep(900);
}
// 첫 번째 맞는 요청의 답만 버린다. between: 서버에 반영된 뒤, 답을 버리기 전에 할 일
async function loseOnce(p, rx, method, between) {
  const s = { n: 0, status: null };
  const h = async (route) => {
    if (route.request().method() !== method || s.n > 0) return route.fallback();
    s.n++;
    const r = await route.fetch(); s.status = r.status();
    if (between) await between();
    await route.abort('connectionreset');
  };
  await p.route(rx, h);
  s.off = () => p.unroute(rx, h);
  return s;
}
async function check(id, fn, pages = []) {
  if (ONLYC && !ONLYC.includes(id)) return;
  try { pass(id, await fn()); } catch (e) {
    const s = [];
    for (const p of pages) { s.push(await shot(p, `fail-${id.toLowerCase()}-${s.length}`)); }
    fail(id, `${first(e)} → ${s.join(', ')}`);
    for (const p of pages) for (let k = 0; k < 4; k++) if (await D.detailOpenCount(p).catch(() => 0) || await SEL.quickAdd(p).count().catch(() => 0) || await dialog(p).catch(() => false)) { await p.keyboard.press('Escape'); await sleep(500); }
  }
}
const ONLYC = process.env.SPRINT3CFIX_CHECKS?.split(',');
const need = (o) => { const bad = Object.entries(o).filter(([, v]) => !v).map(([k]) => k); if (bad.length) throw new Error(`아님: ${bad.join(' / ')}`); };
const group = async (g, fn) => { if (!ONLY.includes(g)) return; try { await fn(); } catch (e) { fail(g, `묶음이 멈춤: ${first(e)}`); } };

const { ctx: ctxA, p: A } = await open('A');
const { ctx: ctxB, p: B } = await open('B');
const off = async () => { await ctxB.setOffline(true); await sleep(500); };
const on = async () => { await ctxB.setOffline(false); };
// 뒤의 쓰기가 막히지 않는지: B 에서 새 할 일을 넣어 서버에 오는지
async function queueFlows(tag) { const n = `flow${tag}${st}`; await goList(B, '기본함'); await quickAdd(B, n); const r = await srv(async () => byTitle(n)); if (r.ok) await rpc(T, 'trash_tasks', { p_tasks: [{ id: r.value.id, expected_version: r.value.version }] }).catch(() => {}); return r.ok ? r.ms : false; }

// =================================================================== H3
await group('H3', async () => {
  await check('H3-1', async () => {
    const a = await mkTask(`h3a${st}`), c = await mkTask(`h3c${st}`), g = await mkTask(`h3g${st}`, { tags: [`tx${st}`] });
    await ins(T, 'tags', { id: uid(), name: `tx${st}`, sort_order: 1 }).catch(() => {});
    await ins(T, 'checklist_items', [{ id: uid(), task_id: c.id, title: 'ci1', sort_order: 0 }, { id: uid(), task_id: c.id, title: 'ci2', sort_order: 1 }]);
    await patch(T, 'tasks', `id=eq.${c.id}`, { kind: 'checklist' });
    for (const x of [a, c, g]) if (!(await waitRow(B, x.title)) || !(await waitRow(A, x.title))) throw new Error(`준비: ${x.title} 이 안 보임`);
    await sleep(2500); await fresh(B); await off();
    await editTitle(B, a.title, `${a.title}고침`); await del(B, `${a.title}고침`);
    await D.openDetailByRow(B, c.title); await btn(B, 'ci1 체크').click(); await sleep(400); await D.closeDetail(B); await del(B, c.title);
    await renameTag(B, `tx${st}`, `ty${st}`); await del(B, g.title);
    // 전송 전 새 할 일: 만들기 → 고치기 → 지우기
    await quickAdd(B, `h3n${st}`); await editTitle(B, `h3n${st}`, `h3n${st}고침`); await del(B, `h3n${st}고침`);
    const askP2 = await dialog(B);
    await sleep(1500);
    const during = [await byId(a.id), await byId(c.id), await byId(g.id)].every((r) => !r.deleted_at && r.version >= 1) && (await has(A, a.title));
    await on();
    const r = await srv(async () => { const x = [await byId(a.id), await byId(c.id), await byId(g.id), await byTitle(`h3n${st}고침`)]; return x.every((y) => y?.deleted_at) ? x : null; }, SYNC_WAIT + 10000);
    const goneA = (await waitRow(A, a.title, false)) && (await waitRow(A, c.title, false)) && (await waitRow(A, g.title, false));
    await sleep(6000);
    const back = (await has(B, `${a.title}고침`)) || (await has(B, c.title)) || (await has(B, g.title));
    need({ '끊긴 동안 서버 그대로': during, '전송 전 할 일은 안 물음': !askP2, '서버 넷 다 휴지통': r.ok, 'A 에서 사라짐': goneA, 'B 에 되살아나지 않음': !back, [`B 안내 없음(${(await clean(B)).join(';')})`]: (await clean(B)).length === 0, '태그 이름도 바뀜': (await byId(g.id)).tags.includes(`ty${st}`), '제목 수정도 감': (await byId(a.id)).title.endsWith('고침') });
    return `오프라인 제목 수정·항목 체크·태그 이름 바꾸기·새로 만들고 고침 뒤 각각 삭제 → 넷 다 서버 휴지통(${r.ms}ms), A 에서 사라짐, 되살아남·안내 없음`;
  }, [A, B]);
  await check('H3-2', async () => {
    const a = await mkTask(`h3r${st}`); if (!(await waitRow(B, a.title))) throw new Error('준비'); await sleep(2500); await fresh(B);
    const s = await loseOnce(B, /\/rest\/v1\/tasks\?/, 'PATCH');
    await editTitle(B, a.title, `${a.title}고침`);
    await until(async () => s.status !== null, 8000, 50); await del(B, `${a.title}고침`);
    const r = await srv(async () => (await byId(a.id)).deleted_at, SYNC_WAIT + 15000); await sleep(5000); await s.off();
    need({ [`답을 잃은 PATCH 1번(HTTP ${s.status})`]: s.n === 1 && s.status === 200, '서버 휴지통': r.ok, 'B 에 안 돌아옴': !(await has(B, `${a.title}고침`)), [`안내 없음(${(await clean(B)).join(';')})`]: (await clean(B)).length === 0 });
    return `제목 수정이 반영되고 답만 잃음 → 바로 삭제 → 휴지통(${r.ms}ms), 안내 없음`;
  }, [B]);
  await check('H3-3', async () => {
    const a = await mkTask(`h3z${st}`); if (!(await waitRow(B, a.title))) throw new Error('준비'); await sleep(2500); await fresh(B); await off();
    await editTitle(B, a.title, `${a.title}내것`); await del(B, `${a.title}내것`);
    await patch(T, 'tasks', `id=eq.${a.id}`, { priority: 5 });
    await on(); const back = await waitRow(B, `${a.title}내것`, true, SYNC_WAIT + 8000); await sleep(3000);
    const row = await byId(a.id); const n = await clean(B);
    need({ '서버 행 살아 있음': !row.deleted_at, '다른 기기가 바꾼 우선순위 유지': row.priority === 5, '내 제목은 내 값(00 §8.3 자동 저장 예외)': row.title.endsWith('내것'), 'B 에 다시 보임': back, [`안내 「다른 기기에서 바뀜」(${n.join(';')})`]: n.some((x) => x.includes(CHANGED)) });
    return '대조: 끊긴 사이 다른 기기가 고친 할 일은 지워지지 않고 다른 기기가 바꾼 값(우선순위)이 남으며 「다른 기기에서 바뀜」';
  }, [B]);
});
// =================================================================== H1
await group('H1', async () => {
  await check('H1-1', async () => {
    const l = await mkList(`L${st}`); const z = await mkTask(`h1z${st}`);
    if (!(await waitRow(B, z.title))) throw new Error('준비'); await until(async () => (await SEL.row(A, l.name).count()) && (await SEL.row(B, l.name).count()), SYNC_WAIT); await sleep(2500);
    await fresh(B); await off();
    await deleteListUi(A, l.name);
    const ld = await srv(async () => (await rest(T, `lists?select=id&id=eq.${l.id}`)).json.length === 0);
    await D.openDetailByRow(B, z.title); await typeIn(B, tb(B, '상세 제목').first(), `h1z${st}고침`, { clear: true });
    await B.getByRole('button', { name: /^목록 이동/ }).first().click(); await sleep(900); await btn(B, `목록 ${l.name}`).click(); await sleep(900);
    if (await D.detailOpenCount(B)) await D.closeDetail(B);
    await goList(B, l.name); await quickAdd(B, `h1x${st}`);
    await goList(B, '기본함'); await quickAdd(B, `h1y${st}`);
    await sleep(1000); const during = !(await byTitle(`h1x${st}`)) && !(await byTitle(`h1y${st}`));
    await on();
    const r = await srv(async () => { const x = await byTitle(`h1x${st}`), y = await byTitle(`h1y${st}`), zz = await byId(z.id); return x && y && zz.title === `h1z${st}고침` ? { x, y, zz } : null; }, SYNC_WAIT + 15000);
    const seen = (await waitRow(A, `h1x${st}`)) && (await waitRow(A, `h1y${st}`)); await sleep(2500);
    const seenB = (await has(B, `h1x${st}`)) && (await has(B, `h1z${st}고침`));
    await shot(B, 'h1-notice');
    const n = await clean(B); const flow = await queueFlows('h1');
    need({ '목록 지워짐': ld.ok, '끊긴 동안 서버에 없음': during, '셋 다 서버에': r.ok, 'X 는 받은편지함': r.value?.x?.list_id === inbox.id, 'Y 는 받은편지함': r.value?.y?.list_id === inbox.id, 'Z 는 원래 목록·제목 감': r.value?.zz?.list_id === inbox.id && !r.value.zz.deleted_at, 'A 에 X·Y': seen, 'B 에 X·Z': seenB, [`안내 문구 정확(${n.join(';')})`]: n.some((x) => x.includes(MOVED)), '동기화 오류 줄 없음': !n.some((x) => x.startsWith('동기화 오류')), '뒤의 쓰기 감': flow });
    return `지워진 목록의 새 할 일·그 목록으로 옮긴 기존 할 일·그 뒤 받은편지함 할 일 모두 받은편지함(${r.ms}ms), 두 기기에 보임, 안내 ${n.join(' ; ')}, 뒤의 쓰기 ${flow}ms`;
  }, [A, B]);
  await check('H1-d', async () => {
    const l = await mkList(`Ld${st}`); await until(async () => (await SEL.row(B, l.name).count()) > 0, SYNC_WAIT); await sleep(2000); await fresh(B);
    let dl; await goList(B, l.name);
    const s = await loseOnce(B, /\/rest\/v1\/tasks(\?|$)/, 'POST', async () => { dl = (await rpc(T, 'delete_list', { p_list_id: l.id, p_expected_version: l.version })).status; });
    const n0 = net.length; await quickAdd(B, `h1d${st}`);
    await until(async () => s.status !== null && dl, 10000, 50); await sleep(12000); await s.off();
    const rows = (await rest(T, `tasks?select=id,list_id,deleted_at,title&title=eq.h1d${st}`)).json; const posts = net.slice(n0).filter((x) => x.tag === 'B' && x.m === 'POST' && x.path === 'tasks').length;
    const n = await clean(B); const flow = await queueFlows('hd');
    console.log(`INFO H1-d 넣기 HTTP ${s.status}, 목록 삭제 HTTP ${dl}, 넣기 요청 ${posts}번, 서버 행 ${JSON.stringify(rows.map((x) => ({ 휴지통: !!x.deleted_at, 받은편지함: x.list_id === inbox.id })))}, B 안내 ${JSON.stringify(n)}, 뒤의 쓰기 ${flow}ms, B 화면에 남음 ${await has(B, `h1d${st}`)}`);
    need({ '행 하나(두 번 안 생김)': rows.length === 1, '뒤의 쓰기 감': flow, '오류 줄 없음': !n.some((x) => x.startsWith('동기화 오류')) });
    return `서버 확인: 넣기 반영·답 유실 → 목록 삭제 → 재전송 ${posts}번, 서버 행 하나(휴지통 ${!!rows[0].deleted_at}), 대기열 안 막힘`;
  }, [B]);
});
// =================================================================== H2
await group('H2', async () => {
  await check('H2-1', async () => {
    const g = await mkTask(`h2g${st}`, { tags: [`ga${st}`] }); await ins(T, 'tags', { id: uid(), name: `ga${st}`, sort_order: 1 });
    await goList(B, '기본함'); if (!(await waitRow(B, g.title))) throw new Error('준비'); await sleep(2500); await fresh(B);
    const s = await loseOnce(B, /\/rpc\/rename_tag/, 'POST'); await renameTag(B, `ga${st}`, `gb${st}`);
    await until(async () => s.status !== null, 8000, 50); await editTitle(B, g.title, `${g.title}고침`);
    const r = await srv(async () => { const x = await byId(g.id); return x.title.endsWith('고침') && x.tags.includes(`gb${st}`) ? x : null; }, SYNC_WAIT + 15000);
    const a = await waitRow(A, `${g.title}고침`); await sleep(2500); await s.off(); const n = await clean(B);
    need({ [`답 유실(HTTP ${s.status})`]: s.n === 1 && s.status < 300, '다음 수정이 서버에': r.ok, 'A 에 보임': a, [`안내 없음(${n.join(';')})`]: n.length === 0 });
    return `태그 이름 바꾸기 답 유실 뒤 그 할 일의 수정이 서버(${r.ms}ms)·A 에, 안내 없음`;
  }, [A, B]);
  await check('H2-2', async () => {
    const g = await mkTask(`h2t${st}`, { tags: [`ta${st}`] }); await ins(T, 'tags', { id: uid(), name: `ta${st}`, sort_order: 1 });
    if (!(await waitRow(B, g.title))) throw new Error('준비'); await sleep(2500); await fresh(B); await off();
    await ins(T, 'tags', { id: uid(), name: `tu${st}`, sort_order: 2 });
    await renameTag(B, `ta${st}`, `tu${st}`); await on(); await sleep(9000);
    const n = await clean(B); await shot(B, 'h2-rename-rejected'); const menu = (await L.menuRows(B)).map((x) => x.name);
    await editTitle(B, g.title, `${g.title}고침`); const r = await srv(async () => (await byId(g.id)).title.endsWith('고침'), SYNC_WAIT + 5000);
    const x = await byId(g.id); const flow = await queueFlows('h2');
    need({ '안내 하나 이상': n.some((y) => y.startsWith('동기화 안내')), '오류 줄 없음': !n.some((y) => y.startsWith('동기화 오류')), '서버 태그 그대로': JSON.stringify(x.tags) === JSON.stringify([`ta${st}`]), [`B 메뉴 태그 되돌림(${menu.filter((m) => m.startsWith('t')).join()})`]: menu.includes(`ta${st}`) && menu.includes(`tu${st}`), '이후 수정 감': r.ok, '무관한 쓰기 감': flow });
    return `이름이 겹친 태그 바꾸기 → 되돌림·안내 「${n.join(';')}」, 같은 할 일의 다음 수정·무관한 쓰기 도착`;
  }, [B]);
  await check('H2-3', async () => {
    const l = await mkList(`Lr${st}`); await until(async () => (await SEL.row(B, l.name).count()) > 0, SYNC_WAIT); await sleep(2000); await fresh(B);
    const s = await loseOnce(B, /\/rpc\/delete_list/, 'POST'); await deleteListUi(B, l.name); await sleep(9000); await s.off();
    const n = await clean(B); const flow = await queueFlows('hl');
    need({ [`답 유실(HTTP ${s.status})`]: s.n === 1, '목록 없음': !(await SEL.row(B, l.name).count()), [`안내 없음(${n.join(';')})`]: n.length === 0, '뒤의 쓰기 감': flow });
    return '목록 지우기 답 유실 → 재전송 NOT_FOUND 를 성공으로, 안내 없음, 뒤의 쓰기 감';
  }, [B]);
});
// =================================================================== 한도로 거절된 새 할 일을 만드는 준비
// 목록에 97개(미완료)를 넣고, B 가 끊긴 사이 다른 기기가 하나 더 넣는다 → B 의 98번째(로컬에서는 됨)가 서버에서 거절된다
async function fullList(name) {
  const l = await mkList(name);
  await ins(T, 'tasks', Array.from({ length: 97 }, (_, i) => ({ id: uid(), list_id: l.id, title: `f${i}`, sort_order: 1000 + i })));
  const r = await until(async () => (await L.menuRows(B)).some((x) => x.name === name), SYNC_WAIT); if (!r.ok) throw new Error('목록이 B 에 없음');
  await goList(B, name); await waitRow(B, 'f0'); await sleep(6000); return l;
}
let extra = 0;
async function fillOne(l) { const r = await rest(T, 'tasks', { method: 'POST', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ id: uid(), list_id: l.id, title: `ex${extra++}`, sort_order: 5000 }) }); return r.ok ? r.json[0] : null; }
async function fillUp(l) { let k = 0; while (await fillOne(l)) k++; return k; }
const freeOne = async (l) => { const x = (await rest(T, `tasks?select=id,version&list_id=eq.${l.id}&deleted_at=is.null&or=(title.like.ex*,title.like.f*)&limit=1`)).json[0]; const r = await rpc(T, 'purge_tasks', { p_task_ids: [x.id], p_skip_trash: true }); if (!r.ok) throw new Error('자리 비우기 실패'); };
async function rejected(l, title, { before } = {}) {
  await goList(B, l.name); await off(); await quickAdd(B, title); if (before) await before(); await fillUp(l); await collect(B); await on();
  const r = await until(async () => lineNow(B, '동기화 오류'), SYNC_WAIT + 5000, 200);
  if (!r.ok) throw new Error('「동기화 오류」 줄이 안 뜸'); return r.value;
}
const posts = (from, id) => net.slice(from).filter((x) => x.tag === 'B' && x.m === 'POST' && x.path === 'tasks' && (!id || x.body.includes(id))).length;

// 하위 할 일 창의 보내기 단추 (spec §5.5, Q248): 창이 닫히고 부모 상세에 남는다. 그 뒤 커서가 없는 채로 Esc 한 번이 상세를 닫는다.
// (전에는 Esc 를 다섯 번까지 눌러 어느 화면인지 보지 않았다.)
async function sentThenEsc(p) {
  const closed = await until(async () => (await SEL.quickAdd(p).count()) === 0, 5000, 60); await sleep(1200);
  const open = await D.detailOpenCount(p), back = await btn(p, '상세 뒤로').count();
  if (!closed.ok || open !== 1 || back) throw new Error(`하위 창 단추 뒤: 창 닫힘 ${closed.ok}, 상세 ${open}, 상세 뒤로 ${back}(0 이어야: 부모 상세에 남음)`);
  await p.keyboard.press('Escape');
  const r = await until(async () => (await D.detailOpenCount(p)) === 0, 3000, 60);
  if (!r.ok) throw new Error('하위 창 단추 뒤 Esc 한 번으로 상세가 닫히지 않음');
  await sleep(600);
}
await group('D2', async () => {
  let l; await check('D2-0', async () => { l = await fullList(`F${st}`); return '97개 넣은 목록 준비'; }, [B]);
  await check('D2-1', async () => {
    const line = await rejected(l, `d2k${st}`); await shot(B, 'd2-kept');
    const flow = await queueFlows('d2'); await goList(B, l.name); const inList = await has(B, `d2k${st}`);
    await B.reload(); await SEL.listLoaded(B).waitFor({ state: 'attached', timeout: L.LOAD_LIMIT }); await sleep(3000); await goList(B, l.name); const after = await waitRow(B, `d2k${st}`, true, 8000); const line2 = await lineNow(B, '동기화 오류');
    need({ '행 남음': inList, '뒤에 만든 할 일 감': flow, '서버에는 없음': !(await byTitle(`d2k${st}`)), '새로 고침 뒤 행': after, '새로 고침 뒤 줄': line2 });
    return `한도 거절 → 행 남음, 「${line}」, 뒤의 할 일 ${flow}ms 에 도착, 새로 고침 뒤에도 그대로`;
  }, [B]);
  await check('D2-2', async () => {
    await goList(B, l.name); await pressDel(B, `d2k${st}`); const d = await until(() => dialog(B), 4000, 80); await sleep(400);
    const tx = (await L.nodes(B)).map((n) => n.label + '|' + n.all); const f = await shot(B, 'd2-confirm');
    const body = tx.some((x) => x.includes('이러한 내용을 영구적으로 삭제하시겠습니까?'));
    await btn(B, '취소').click(); await sleep(900); const kept = (await has(B, `d2k${st}`)) && (await lineNow(B, '동기화 오류'));
    await pressDel(B, `d2k${st}`); await sleep(700); const n0 = net.length; await btn(B, '확인').click(); await sleep(L.UNDO_MS + 2500);
    const gone = !(await has(B, `d2k${st}`)); const line = await lineNow(B, '동기화 오류');
    need({ '확인 창': d.ok, '본문 글자 그대로': body, '취소면 그대로': kept, '확인이면 행 없음': gone, '줄 없음': !line });
    return `확인 창 「영구 삭제 / 이러한 내용을…」(${f}), 취소면 그대로, 확인이면 행·줄 없음, 그때 서버 쓰기 ${net.slice(n0).filter((x) => x.tag === 'B').length}번`;
  }, [B]);
  await check('D2-3', async () => {
    const name = `d2p${st}`; for (let i = 0; i < 3; i++) await freeOne(l); await sleep(7000); await rejected(l, name, { before: async () => { await D.openDetailByRow(B, name); await moreMenu(B, '하위 할일 추가'); await L.typeIntoAny(B, SEL.newItemInput(B), `sub${st}`); await SEL.addButton(B).click(); await sentThenEsc(B); } });
    await pressDel(B, name); await sleep(900); const f = await shot(B, 'd2-confirm-many'); const tx = (await L.nodes(B)).map((n) => n.label + '|' + n.all).join('\n');
    await btn(B, '확인').click(); await sleep(L.UNDO_MS + 2000);
    need({ '본문 「2개의 작업을 삭제하시겠습니까?」': tx.includes('2개의 작업을 삭제하시겠습니까?'), '행 없음': !(await has(B, name)) && !(await has(B, `sub${st}`)), '줄 없음': !(await lineNow(B, '동기화 오류')) });
    return `하위 딸린 남은 할 일 → 「2개의 작업을 삭제하시겠습니까?」(${f}) → 둘 다 없어짐`;
  }, [B]);
});
await group('C2', async () => {
  let l; await check('C2-0', async () => { l = await fullList(`C${st}`); return '준비'; }, [B]);
  const n = `c2k${st}`;
  await check('C2-1', async () => {
    await rejected(l, n); await sleep(2500);
    let m = net.length; await D.openDetailByRow(B, n); await sleep(800); await D.closeDetail(B); await sleep(4000); const zero = posts(m);
    m = net.length; await D.openDetailByRow(B, n); await typeIn(B, tb(B, '상세 본문').first(), 'body one'); await sleep(3500); await B.keyboard.type(' two', { delay: 15 }); await sleep(3500); const mid = posts(m);
    await D.closeDetail(B); await sleep(6000); const one = posts(m); const still = (await has(B, n)) && (await lineNow(B, '동기화 오류'));
    need({ [`안 바꾸고 닫으면 0회(${zero})`]: zero === 0, [`자동 저장 때 0회(${mid})`]: mid === 0, [`닫을 때 넣기 시도(${one}, 거절이면 확인용 재전송까지 2)`]: one === 1 || one === 2, '또 거절되면 남음': still });
    return `열고 닫기 0회, 치는 동안 0회, 닫을 때 넣기 요청 ${one}번(한 번 시도 + 거절 확인용 재전송), 아직 한도라 남음`;
  }, [B]);
  await check('C2-2', async () => {
    await D.openDetailByRow(B, n); await B.getByRole('button', { name: /^우선순위/ }).first().click(); await sleep(700);
    await B.getByRole('button', { name: '우선순위 높음', exact: true }).or(B.getByRole('menuitem', { name: '우선순위 높음' })).last().click(); await sleep(700);
    await btn(B, '체크리스트로 변환').click(); await sleep(900); await typeIn(B, tb(B, '항목 추가').first(), 'added'); await B.keyboard.press('Enter'); await sleep(700);
    await freeOne(l); const m = net.length; await sleep(1500); const before = posts(m); await D.closeDetail(B);
    const r = await srv(() => byTitle(n), SYNC_WAIT + 5000); await sleep(3000); const its = (await rest(T, `checklist_items?select=title&task_id=eq.${r.value?.id}&order=sort_order`)).json.map((x) => x.title);
    const line = await lineNow(B, '동기화 오류'); await goList(A, l.name); const a = await waitRow(A, n, true, SYNC_WAIT);
    need({ '닫기 전 0회': before === 0, [`닫으니 1회(${posts(m)})`]: posts(m) === 1, '서버에': r.ok, [`우선순위(${r.value?.priority})`]: r.value?.priority > 0, [`항목(${its})`]: its.includes('added') && its.some((x) => x.includes('body one two')), '줄 없음': !line, 'A 에 보임': a });
    return `자리가 난 뒤 고치고 닫음 → 넣기 1회로 우선순위 ${r.value.priority}·항목 [${its}] 까지 도착, 줄 사라짐, A 에 보임`;
  }, [A, B]);
  await check('C2-3', async () => {
    const k = `c2q${st}`; await rejected(l, k); await sleep(2500); await D.openDetailByRow(B, k); await typeIn(B, tb(B, '상세 본문').first(), 'mine'); await sleep(1500); await freeOne(l); await collect(B);
    let id; const s = await loseOnce(B, /\/rest\/v1\/tasks(\?|$)/, 'POST', async () => { const x = await byTitle(k); id = x?.id; await patch(T, 'tasks', `id=eq.${id}`, { content: 'other device' }); });
    await D.closeDetail(B); await until(async () => s.status !== null && id, 10000, 50); await sleep(12000); await s.off(); const x = await byId(id); const nn = await clean(B); const flow = await queueFlows('c3');
    need({ [`넣기 반영·답 유실(HTTP ${s.status})`]: s.status === 201, [`다른 기기 글 보존(${x?.content})`]: x?.content === 'other device', [`안내(${nn.join(';')})`]: nn.some((y) => y.includes(CHANGED)), '뒤의 쓰기 감': flow });
    return `다시 보낸 넣기의 답을 잃은 사이 다른 기기가 고침 → 다른 기기 글이 남고 「${CHANGED}」, 대기열 계속`;
  }, [B]);
  // C1: 남은 부모에 하위·태그를 달고 자리가 나면 부모부터 함께 간다
  await check('C2-4', async () => {
    const k = `c1p${st}`; for (let i = 0; i < 4; i++) await freeOne(l); await sleep(7000);
    await rejected(l, k, { before: async () => { await D.openDetailByRow(B, k); await moreMenu(B, '하위 할일 추가'); await L.typeIntoAny(B, SEL.newItemInput(B), `c1s${st}`); await SEL.addButton(B).click(); await sentThenEsc(B); } });
    await sleep(2500); const none = !(await byTitle(k)) && !(await byTitle(`c1s${st}`)); for (let i = 0; i < 4; i++) await freeOne(l); await collect(B); const m = net.length;
    await D.openDetailByRow(B, k); await btn(B, '태그 입력').click(); await sleep(600); await typeIn(B, tb(B, '태그').first(), `c1t${st}`); await B.keyboard.press('Enter'); await sleep(900); const before = posts(m); await D.closeDetail(B);
    const r = await srv(async () => { const x = await byTitle(k), y = await byTitle(`c1s${st}`); return x && y ? { x, y } : null; }, SYNC_WAIT + 8000); await sleep(3000); const ord = net.slice(m).filter((x) => x.tag === 'B' && x.m === 'POST' && x.path === 'tasks').map((x) => (x.body.includes(k) ? '부모' : '하위'));
    need({ '거절된 동안 서버에 없음': none, '닫기 전 0회': before === 0, '부모·하위 서버에': r.ok, '하위의 부모 연결': r.value?.y?.parent_id === r.value?.x?.id && !!r.value, [`태그(${r.value?.x?.tags})`]: r.value?.x?.tags?.includes(`c1t${st}`), [`순서·횟수(${ord})`]: JSON.stringify(ord) === JSON.stringify(['부모', '하위']), '줄 없음': !(await lineNow(B, '동기화 오류')) });
    return `남은 부모(태그 붙임)와 하위가 부모부터 한 번씩 [${ord}] 도착, 연결·태그 그대로, 줄 없음`;
  }, [B]);
  // C2 ②: 상세를 닫지 않고 목록을 옮기기만 해도 한 번 간다
  await check('C2-5', async () => {
    const k = `c2m${st}`; await freeOne(l); await freeOne(l); await sleep(7000); await rejected(l, k); await sleep(2500); await D.openDetailByRow(B, k); const m = net.length;
    await B.getByRole('button', { name: /^목록 이동/ }).first().click(); await sleep(900); await btn(B, '목록 기본함').click();
    const r = await srv(() => byTitle(k), SYNC_WAIT + 5000); await sleep(3000); const n1 = posts(m); if (await D.detailOpenCount(B)) await D.closeDetail(B); await sleep(4000);
    need({ '받은편지함에 저장': r.value?.list_id === inbox.id, [`옮길 때 1회(${n1})`]: n1 === 1, [`그 뒤 닫아도 더 안 감(${posts(m)})`]: posts(m) === 1, '줄 없음': !(await lineNow(B, '동기화 오류')) });
    return '남은 할 일을 다른 목록으로 옮기면 바로 한 번 보내 저장됨, 줄 없음';
  }, [B]);
});
await group('C3', async () => {
  await check('C3-1', async () => {
    const l = await fullList(`G${st}`); const k = `c3k${st}`; await rejected(l, k, { before: async () => { await D.openDetailByRow(B, k); await typeIn(B, tb(B, '상세 본문').first(), 'c3 body'); await D.closeDetail(B); } }); await collect(B);
    await until(async () => (await SEL.row(A, l.name).count()) > 0, SYNC_WAIT); await deleteListUi(A, l.name);
    const r = await srv(() => byTitle(k), SYNC_WAIT + 15000); await goList(B, '기본함'); const b = await waitRow(B, k); await sleep(2500); const nn = await clean(B); const line = await lineNow(B, '동기화 오류');
    need({ '서버 받은편지함': r.value?.list_id === inbox.id && !r.value.deleted_at, '글 그대로': r.value?.content === 'c3 body', 'B 받은편지함에 보임': b, '줄 없음': !line, [`안내(${nn.join(';')})`]: nn.some((x) => x.includes(MOVED)) });
    return `남은 할 일의 목록을 다른 기기가 지움 → 받은편지함으로 저장(${r.ms}ms), 본문 그대로, 줄 없음, 안내 「${MOVED}」`;
  }, [A, B]);
});
await group('C5', async () => {
  await check('C5-1', async () => {
    const c = await mkTask(`c5${st}`, { kind: 'checklist' }); await ins(T, 'checklist_items', Array.from({ length: 18 }, (_, i) => ({ id: uid(), task_id: c.id, title: `i${i}`, sort_order: i })));
    await goList(B, '기본함'); if (!(await waitRow(B, c.title))) throw new Error('준비'); await sleep(6000); await off();
    await D.openDetailByRow(B, c.title); await typeIn(B, tb(B, '항목 추가').first(), 'c5new'); await B.keyboard.press('Enter'); await sleep(700); await D.closeDetail(B);
    const f = await rest(T, 'checklist_items', { method: 'POST', body: JSON.stringify({ id: uid(), task_id: c.id, title: 'other', sort_order: 50 }) }); await collect(B); await on();
    const r = await until(async () => lineNow(B, '동기화 오류'), SYNC_WAIT + 5000, 200); await D.openDetailByRow(B, c.title); await sleep(600); await shot(B, 'c5-kept-item'); const vis = (await btn(B, 'c5new 체크').count()) > 0;
    const cnt = async () => (await rest(T, `checklist_items?select=title&task_id=eq.${c.id}&deleted_at=is.null`)).json;
    const m = net.length; await btn(B, 'c5new 체크').click(); await sleep(3000); const wr = net.slice(m).filter((x) => x.tag === 'B').length; const p1 = await byId(c.id);
    await btn(B, 'c5new 체크 해제').click(); await sleep(500); await D.closeDetail(B); const flow = await queueFlows('c5');
    // 비우면 로컬에서 없어지고 줄도 없어진다
    await D.openDetailByRow(B, c.title); await sleep(500); const box = await btn(B, 'c5new 체크').boundingBox(); const fs = tb(B, '항목 제목'); let hit = null;
    for (let i = 0; i < await fs.count(); i++) { const b = await fs.nth(i).boundingBox(); if (b && Math.abs(b.y + b.height / 2 - box.y - box.height / 2) < 14) hit = fs.nth(i); }
    if (!hit) throw new Error('c5new 제목 칸을 못 찾음'); await typeIn(B, hit, '', { clear: true }); await D.closeDetail(B); await sleep(4000); const line = await lineNow(B, '동기화 오류');
    need({ [`다른 기기 19번째(HTTP ${f.status})`]: f.ok, '동기화 오류 줄': r.ok, '항목 남음': vis, '서버에는 없음': !(await cnt()).some((x) => x.title === 'c5new'), [`체크해도 서버 쓰기 0(${wr})`]: wr === 0, [`진행률 그대로(${p1.progress})`]: (p1.progress ?? 0) === (c.progress ?? 0) && p1.status === 'open', '뒤의 쓰기 감': flow, '비우면 줄 없음': !line });
    return `거절된 항목이 남고 「${r.value}」, 체크는 보내지 않고 진행률 그대로, 뒤의 쓰기 감, 비우면 줄 사라짐`;
  }, [B]);
});
await group('P2', async () => {
  await check('P2-1', async () => {
    await goList(B, '기본함'); await off(); await quickAdd(B, `p2${st}`); await del(B, `p2${st}`); const d = await dialog(B); await on();
    const r = await srv(async () => { const x = await byTitle(`p2${st}`); return x?.deleted_at ? x : null; }, SYNC_WAIT + 8000);
    const s = await mkTask(`p2s${st}`); await waitRow(B, s.title); await sleep(1500); await del(B, s.title); const d2 = await dialog(B); const r2 = await srv(async () => (await byId(s.id)).deleted_at);
    need({ '전송 전 할 일은 안 물음': !d, '서버 휴지통': r.ok, '서버에 있는 할 일은 안 물음': !d2, '휴지통': r2.ok }); return '전송 전 새 할 일·서버에 있는 할 일 모두 묻지 않고 휴지통으로';
  }, [B]);
});
// =================================================================== S18 · 「항목 추가」
await group('S18', async () => {
  const items = async (id) => (await rest(T, `checklist_items?select=id,title,version&task_id=eq.${id}&deleted_at=is.null&order=sort_order`)).json;
  const { ctx: ctxM, p: M } = await open('M', { w: 411, h: 840 });
  const setup = async (p, k, sub = false) => {
    const c = await mkTask(`s${k}${st}`, { kind: 'checklist' }); await ins(T, 'checklist_items', { id: uid(), task_id: c.id, title: 'orig', sort_order: 0 }); if (sub) await mkTask(`u${k}${st}`, { parent_id: c.id });
    if (p === B) await goList(B, '기본함'); if (!(await waitRow(p, c.title))) throw new Error('준비'); await sleep(2500); await D.openDetailByRow(p, c.title); await sleep(500); return c;
  };
  const other = await mkTask(`other${st}`); await waitRow(B, other.title);
  const X = (p) => btn(p, '상세 닫기').click();
  const ways = [
    ['넓은 Esc', B, (p) => p.keyboard.press('Escape')], ['넓은 닫기 단추', B, X],
    ['넓은 다른 행', B, async (p) => { const b = await D.rowLocator(p, other.title).first().boundingBox(); await p.mouse.click(b.x + 20, b.y + b.height / 2); }],
    ['좁은 Esc', M, (p) => p.keyboard.press('Escape')], ['좁은 가림막', M, (p) => p.mouse.click(8, 8)], // 좁은 시트에는 닫기 단추가 없다
   
    ['좁은 브라우저 뒤로', M, (p) => p.goBack().catch(() => {})],
    ['좁은 끌어내리기', M, async (p) => { const b = await D.detailRoot(p).boundingBox(); const x = b.x + b.width / 2; await p.mouse.move(x, b.y + 12); await p.mouse.down(); for (let i = 1; i <= 14; i++) { await p.mouse.move(x, b.y + 12 + ((836 - b.y - 12) * i) / 14); await sleep(16); } await p.mouse.up(); }],
  ];
  let k = 0;
  for (const [name, p, act] of ways) {
    k++;
    await check(`S18-${k}`, async () => {
      const c = await setup(p, `w${k}`); await typeIn(p, tb(p, '항목 제목').first(), 'EDIT', { clear: true }); await act(p);
      const r1 = await srv(async () => (await items(c.id)).some((x) => x.title === 'EDIT'), SYNC_WAIT);
      for (let i = 0; i < 3 && await D.detailOpenCount(p); i++) { await p.keyboard.press('Escape'); await sleep(600); }
      if (!(await SEL.listLoaded(p).count())) { await L.openLoggedIn(p, openFlutter); }
      await D.openDetailByRow(p, c.title); await sleep(500); await typeIn(p, tb(p, '항목 추가').first(), 'ADDED'); await act(p);
      const r2 = await srv(async () => (await items(c.id)).some((x) => x.title === 'ADDED'), SYNC_WAIT); await sleep(2500);
      const it = (await items(c.id)).map((x) => x.title); for (let i = 0; i < 3 && await D.detailOpenCount(p); i++) { await p.keyboard.press('Escape'); await sleep(600); }
      if (!(await SEL.listLoaded(p).count())) await L.openLoggedIn(p, openFlutter);
      need({ '항목 제목 저장': r1.ok, '항목 추가 저장': r2.ok, [`한 번씩(${it})`]: JSON.stringify(it) === JSON.stringify(['EDIT', 'ADDED']) });
      return `${name}: 치던 항목 제목·「항목 추가」 글 모두 서버에 한 번씩 [${it}]`;
    }, [p]);
  }
  await check('S18-하위', async () => {
    const c = await setup(M, 'sub', true); await typeIn(M, tb(M, '항목 제목').first(), 'EDSUB', { clear: true });
    await M.getByRole('button', { name: new RegExp(`^usub${st}`) }).first().click(); const r1 = await srv(async () => (await items(c.id)).some((x) => x.title === 'EDSUB')); await sleep(600);
    const inSub = await btn(M, '상세 뒤로').count(); await btn(M, '체크리스트로 변환').click(); await sleep(800); await typeIn(M, tb(M, '항목 추가').first(), 'SUBADD'); await btn(M, '상세 뒤로').click();
    const u = await byTitle(`usub${st}`); const r2 = await srv(async () => (await items(u.id)).filter((x) => x.title === 'SUBADD').length === 1); await sleep(800); await D.closeDetail(M);
    need({ '하위로 들어갈 때 저장': r1.ok, '하위 단계': inSub, '← 로 나올 때 저장': r2.ok }); return '하위 줄을 눌러 들어갈 때·하위에서 ← 로 나올 때 치던 글 저장';
  }, [M]);
  await check('S18-텍스트로', async () => {
    const c = await setup(B, 'txt'); await typeIn(B, tb(B, '항목 제목').first(), 'TXT1', { clear: true }); await btn(B, '텍스트로 변환').click();
    const r = await srv(async () => { const x = await byId(c.id); return x.kind === 'text' && x.content?.includes('TXT1') ? x : null; }); const x = await byId(c.id); await D.closeDetail(B);
    need({ [`본문에 새 제목(${x.kind}:${x.content})`]: r.ok }); return `「텍스트로」 → 본문 「${x.content}」`;
  }, [B]);
  await check('S18-f', async () => {
    const c = await setup(B, 'cur'); await tb(B, '항목 제목').first().click(); await sleep(500); const it = (await items(c.id))[0]; const m = net.length;
    await patch(T, 'checklist_items', `id=eq.${it.id}`, { title: 'REMOTE' }); await sleep(SYNC_WAIT / 2); await tb(B, '상세 제목').first().click(); await sleep(1500); await D.closeDetail(B); await sleep(3000);
    const w = net.slice(m).filter((x) => x.tag === 'B'); need({ '서버 이름 그대로': (await items(c.id))[0].title === 'REMOTE', [`보낸 수정 0(${w.map((x) => x.m + x.path)})`]: w.length === 0 }); return '커서만 둔 칸은 다른 기기의 이름 바꾸기를 덮지 않음';
  }, [B]);
  await check('P3-공백', async () => {
    const c = await setup(B, 'sp'); await typeIn(B, tb(B, '항목 추가').first(), '   '); await D.closeDetail(B); await sleep(4000); const it = (await items(c.id)).map((x) => x.title); need({ [`항목 그대로(${it.length})`]: it.length === 1 }); return '공백만 있으면 항목이 생기지 않음';
  }, [B]);
  await check('P3-한도', async () => {
    const c = await mkTask(`slim${st}`, { kind: 'checklist' }); await ins(T, 'checklist_items', Array.from({ length: 19 }, (_, i) => ({ id: uid(), task_id: c.id, title: `i${i}`, sort_order: i }))); await waitRow(B, c.title); await sleep(6000); await collect(B);
    await D.openDetailByRow(B, c.title); const f = tb(B, '항목 추가').first(); if (!(await f.count())) { await B.mouse.move(1100, 600); await B.mouse.wheel(0, 900); await sleep(700); } await typeIn(B, f, 'OVER'); await D.closeDetail(B); await sleep(2500);
    const n = await notes(B); await shot(B, 'p3-limit'); await D.openDetailByRow(B, c.title); await sleep(700); await shot(B, 'p3-limit-toast');
    // 다시 열면 한도 까닭의 토스트가 화면 아래의 그 칸을 덮는다(f223a5c) → 닫힌 뒤 칸을 누르고 값을 읽는다
    if (!(await until(async () => !(await L.nodes(B)).some((x) => x.label.startsWith('상세 안내') || x.all.startsWith('상세 안내')), 8000, 200)).ok) throw new Error('다시 연 상세의 안내가 8초 안에 닫히지 않음');
    await typeIn(B, tb(B, '항목 추가').first(), ''); await sleep(600); await shot(B, 'p3-limit-reopen'); const v = await tb(B, '항목 추가').first().inputValue().catch(() => null); const cnt = (await items(c.id)).length;
    await typeIn(B, tb(B, '항목 추가').first(), '', { clear: true }); await D.closeDetail(B);
    need({ [`한도 안내(${n.join(';')})`]: n.length > 0, [`다시 열면 글이 칸에 있음(${v})`]: v === 'OVER', [`서버 19개(${cnt})`]: cnt === 19 }); return `한도 → 안내 「${n.join(';')}」, 다시 열면 칸에 「OVER」, 서버 19개 그대로`;
  }, [B]);
  await ctxM.close();
});

writeFileSync(join(ART, `${PFX}-web-net-${ONLY.join('_')}.log`), net.map((x) => `${new Date(x.t).toISOString().slice(11, 23)} ${x.tag} ${x.m} ${x.path}?${x.q} ${x.body.slice(0, 400)} → ${x.st} ${x.res ?? ''}`).join('\n'));
writeFileSync(join(ART, `${PFX}-web-pageerrors.log`), pageErrors.join('\n\n'));
if (pageErrors.length) fail('ERR', `pageerror ${pageErrors.length}개 → harness/checks/artifacts/${PFX}-web-pageerrors.log`); else pass('ERR', 'pageerror 0');
await browser.close();
process.exit(failed ? 1 : 0);
