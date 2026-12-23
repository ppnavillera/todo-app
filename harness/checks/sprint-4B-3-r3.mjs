// 스프린트 4B-3 검수 3회차 (평가자 작성): 수정 회차 2 가 바꾼 곳의 웹 검사.
//   LOST-OBJ : 객체 올리기가 서버에 닿았는데 응답을 잃음(보상 갈래). 첨부 지우기 요청을 잠시 막아 둔 채 당겨오기를 일으킨다.
//   LOST-ROW : 행 넣기가 서버에 닿았는데 응답을 잃음(보상 갈래). 같은 방법.
//     둘 다: 실패 안내, 끝난 첨부 줄이 한순간도 보이지 않음(화면 프레임마다 기록), 막음을 풀면 서버 행 0, 이어서 다시 올리면 성공(무료, 하루 1개).
//   UNREAD-LIVE : 올리기는 성공, 행 읽기만 실패 → 새로고침 없이 행이 들어오면 줄이 보이고, 빈 새 할 일을 닫아도 정리되지 않는다.
//   ESC-<폭> : 태그 단추 → 150ms 뒤 친 글이 태그 칸에 들어감 → Esc 는 칸만 → Esc 는 상세를 닫는다.
//   BACK-1400 : 옆 패널에서 제목을 치고 바로 브라우저 뒤로가기 → 패널만 닫히고 글이 저장되며 앱은 그대로.
// SPRINT4B3_R3=1 일 때만 돈다(run-all 에서는 SKIP). 계정 TEST_EMAIL, 새 계정 0. SPRINT4B3_ONLY=LOST-OBJ,… 로 고른다. 만든 것은 끝에 지운다.
import { chromium } from 'playwright';
import { join } from 'node:path';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';
import { makePng } from './sprint-4B-3-png.mjs';
if (process.env.SPRINT4B3_R3 !== '1') { console.log('SKIP R3 — SPRINT4B3_R3=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv(); const R = L.makeRest(E); const { rest, ins, patch, rpc } = R; const { btn, sleep, until, ART, SEL, first } = L;
const PFX = process.env.SPRINT4B3_PFX ?? 'sprint-4B-3-r3';
const ONLY = process.env.SPRINT4B3_ONLY?.split(',');
let failed = 0; const pe = []; const tasks = [];
const say = (ok, id, m) => { if (!ok) failed++; console.log(`${ok ? 'PASS' : 'FAIL'} ${id} ${m}`); return ok; };
const br = await chromium.launch(); const stamp = Date.now() % 100000;
const { token: tok, userId: uid } = await R.userToken(E.email, E.password);
const inbox = (await rest(tok, 'lists?select=id&is_inbox=eq.true')).json[0].id;
const mi = (p, n) => p.getByRole('menuitem', { name: n, exact: true });
const tb = (p, n) => p.getByRole('textbox', { name: n, exact: true }).first();
const PNG = makePng();
const rowsOf = async (id) => (await rest(tok, `attachments?select=id,file_name,storage_path&task_id=eq.${id}`)).json ?? [];
const planNow = async () => (await rest(tok, 'entitlements?select=plan')).json?.[0]?.plan;
async function wipe(why) {
  const since = new Date(Date.now() - 25 * 3600e3).toISOString();
  const rows = (await rest(tok, `attachments?select=id,storage_path&created_at=gt.${since}`)).json ?? [];
  const paths = new Set(rows.map((r) => r.storage_path));
  for (const id of tasks) {  // 행 없이 남은 객체까지
    const r = await fetch(`${E.url}/storage/v1/object/list/attachments`, { method: 'POST', headers: { apikey: E.anon, Authorization: `Bearer ${tok}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ prefix: `${uid}/${id}/`, limit: 100 }) });
    for (const o of (await r.json().catch(() => [])) ?? []) paths.add(`${uid}/${id}/${o.name}`);
  }
  if (paths.size) await fetch(`${E.url}/storage/v1/object/attachments`, { method: 'DELETE', headers: { apikey: E.anon, Authorization: `Bearer ${tok}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ prefixes: [...paths] }) });
  if (rows.length) await rest(tok, `attachments?id=in.(${rows.map((r) => r.id).join(',')})`, { method: 'DELETE' });
  console.log(`INFO WIPE ${why}: 행 ${rows.length}, 객체 ${paths.size}, 요금제 ${await planNow()}`);
}
let state = null;
async function open(w, h) {
  const ctx = await br.newContext({ viewport: { width: w, height: h }, ...(state ? { storageState: state } : {}) });
  const p = await ctx.newPage(); p.setDefaultTimeout(L.STEP_LIMIT);
  p.on('pageerror', (e) => pe.push(`${w}: ${first(e)}`));
  if (state) await L.openLoggedIn(p, openFlutter); else { await L.login(p, E.email, E.password, openFlutter); state = await ctx.storageState(); }
  if ((await SEL.row(p, '기본함').count()) === 0 && (await SEL.menuOpen(p).count()) > 0) { await SEL.menuOpen(p).click(); await sleep(700); }
  await SEL.row(p, '기본함').first().click(); await sleep(1300);
  return { ctx, p };
}
async function check(id, fn) {
  if (ONLY && !ONLY.includes(id)) return;
  try { const m = await fn(); console.log(`PASS ${id} ${m}`); } catch (e) { failed++; console.log(`FAIL ${id} ${first(e)}`); }
}
// 화면 프레임마다 첨부 줄 이름을 모은다(바뀔 때만 적는다)
const watch = (p) => p.evaluate(() => {
  window.__seen = []; let last = null; const t0 = performance.now();
  const f = () => {
    const now = [...document.querySelectorAll('flt-semantics')].map((n) => n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim() || (n.querySelector('flt-semantics') ? '' : (n.innerText || '').trim()))
      .filter((l) => /^첨부 harness-/.test(l)).sort().join('|');
    if (now !== last) { window.__seen.push([Math.round(performance.now() - t0), now]); last = now; }
    window.__raf = requestAnimationFrame(f);
  }; f();
});
const seen = (p) => p.evaluate(() => window.__seen);
const toast = (p, text, ms) => until(async () => (await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((n) => `${n.getAttribute('aria-label') || ''} ${n.innerText || ''}`).join('\n'))).includes(text), ms, 60);
async function pick(p, name) {
  await btn(p, '첨부 추가').click(); await sleep(700);
  const [fc] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), mi(p, '파일').click()]);
  await fc.setFiles({ name, mimeType: 'image/png', buffer: PNG });
}
const names = (s) => s.map((x) => x[1]);

async function lost(kind) {
  await wipe(`${kind} 앞`);
  const title = `harness-s4b3r3-${kind}-${stamp}`; const task = await ins(tok, 'tasks', { title, list_id: inbox, sort_order: -960 }); tasks.push(task.id);
  const { ctx, p } = await open(1280, 900);
  try {
    await D.openDetailByRow(p, title); await sleep(500);
    let hold = true; let deletes = 0, reached = null, gotRow = 0;
    // 당겨오기 증거: 지우기가 막힌 동안 첨부 GET 응답 본문에 이 할 일의 행이 들어 있던 횟수
    p.on('response', async (r) => {
      if (!hold || r.request().method() !== 'GET' || !/\/rest\/v1\/attachments/.test(r.url())) return;
      const j = await r.json().catch(() => null); if ([].concat(j ?? []).some((x) => x?.task_id === task.id)) gotRow++;
    });
    await p.route(/\/rest\/v1\/attachments/, async (route) => {
      const m = route.request().method();
      if (m === 'DELETE') { deletes++; while (hold) await sleep(100); return route.continue().catch(() => {}); }
      if (m === 'POST' && kind === 'ROW') { const r = await route.fetch(); reached ??= r.status(); await sleep(1500); return route.abort('connectionreset'); }
      return route.continue();
    });
    if (kind === 'OBJ') await p.route('**/storage/v1/object/attachments/**', async (route) => {
      if (route.request().method() !== 'POST') return route.continue();
      await sleep(2500);  // 그동안 실시간 신호로 자기 행이 들어온다
      const r = await route.fetch(); reached ??= r.status(); await sleep(800); return route.abort('connectionreset');
    });
    await watch(p); const name = `harness-lost-${kind.toLowerCase()}.png`;
    await pick(p, name);
    const t = await toast(p, '첨부하지 못했습니다.', 40000);
    const srv1 = (await rowsOf(task.id)).length;
    // 지우기가 막힌 동안 다른 쓰기로 신호를 내어 당겨오기를 일으킨다
    await patch(tok, 'tasks', `id=eq.${task.id}`, { content: `pull-${stamp}` }); await sleep(5000);
    const pulled = gotRow;
    const s1 = names(await seen(p));
    const srv2 = (await rowsOf(task.id)).length;
    hold = false;
    const zero = await until(async () => (await rowsOf(task.id)).length === 0, L.SYNC_WAIT, 300);
    await p.unroute(/\/rest\/v1\/attachments/); await p.unroute('**/storage/v1/object/attachments/**').catch(() => {});
    await sleep(2500);
    const s2 = names(await seen(p));
    const bad = s2.filter((x) => x.split('|').some((y) => y === `첨부 ${name}`));
    const again = `harness-again-${kind.toLowerCase()}.png`;
    await pick(p, again);
    const ok2 = await until(async () => names(await seen(p)).at(-1) === `첨부 ${again}`, 15000, 100);
    const srv3 = (await rowsOf(task.id)).map((r) => r.file_name);
    await p.screenshot({ path: join(ART, `${PFX}-lost-${kind.toLowerCase()}.png`) });
    const msg = `서버에 닿은 응답 ${reached}, 안내 ${t.ok}(${t.ms}ms), 안내 때 서버 행 ${srv1}, 지우기 막힘 ${deletes}회·막힌 동안 이 행이 든 당겨오기 응답 ${pulled}번·그때 서버 행 ${srv2}, 줄 기록 ${JSON.stringify(s1)}, 끝난 줄로 보인 적 ${bad.length}, 막음을 풀고 서버 행 0 ${zero.ok}(${zero.ms}ms), 다시 올리기 ${ok2.ok} 서버 ${JSON.stringify(srv3)}`;
    if (!t.ok || !(reached >= 200 && reached < 300) || !pulled || !s2.some((x) => x.includes(`${name} 올리는 중`)) || bad.length || !zero.ok || !ok2.ok || srv3.length !== 1) throw new Error(msg);
    return msg;
  } finally { await ctx.close(); }
}

try {
  const plan0 = await planNow(); console.log(`INFO PLAN 시작 ${plan0}`);
  if (plan0 !== 'free') await rpc(tok, 'set_plan', { p_new_plan: 'free' });
  await check('LOST-OBJ', () => lost('OBJ'));
  await check('LOST-ROW', () => lost('ROW'));
  await check('UNREAD-LIVE', async () => {
    await wipe('UNREAD 앞');
    const title = `harness-s4b3r3-F-${stamp}`; const f = await ins(tok, 'tasks', { title, list_id: inbox, sort_order: -961 }); tasks.push(f.id);
    const { ctx, p } = await open(1280, 900);
    try {
      let newId = null, purge = 0, blocked = 0, block = true;
      p.on('request', (r) => { if (/rpc\/purge_tasks/.test(r.url())) purge++; if (r.method() === 'POST' && /\/rest\/v1\/tasks(\?|$)/.test(r.url())) { const b = [].concat(JSON.parse(r.postData() || 'null') ?? []); if (b[0]?.id) newId = b[0].id; } });
      await D.openDetailByRow(p, title);
      await btn(p, '상세 더보기').click(); await sleep(600); await mi(p, '더 보기').click(); await sleep(600); await mi(p, '저장 후 추가').click();
      await until(async () => newId, 15000, 50); if (!newId) throw new Error('새 할 일 넣기 요청 없음'); tasks.push(newId);
      await p.route(/\/rest\/v1\/attachments/, (route) => { if (block && route.request().method() === 'GET') { blocked++; return route.abort(); } return route.continue(); });
      await watch(p); await pick(p, 'harness-unread-live.png');
      const up = await until(async () => (await rowsOf(newId)).length === 1, 15000, 200);
      const quiet = await until(async () => { const s = names(await seen(p)); return s.length > 1 && s.at(-1) === ''; }, 60000, 100);
      block = false; await patch(tok, 'tasks', `id=eq.${f.id}`, { content: 'pull' });
      const back = await until(async () => names(await seen(p)).at(-1) === '첨부 harness-unread-live.png', 40000, 100);
      await D.closeDetail(p); await sleep(4000);
      const live = (await rest(tok, `tasks?select=id&id=eq.${newId}`)).json.length, att = (await rowsOf(newId)).length;
      const msg = `서버 행 ${up.ok}, 막은 GET ${blocked}, 줄이 사라진 상태 ${quiet.ok}, 새로고침 없이 줄이 보임 ${back.ok}(${back.ms}ms), 닫은 뒤 purge ${purge}·할 일 ${live}·첨부 ${att}`;
      if (!up.ok || !blocked || !quiet.ok || !back.ok || purge || live !== 1 || att !== 1) throw new Error(msg);
      return msg;
    } finally { await ctx.close(); }
  });
  const et = `harness-s4b3r3-Esc-${stamp}`; const e = await ins(tok, 'tasks', { title: et, list_id: inbox, sort_order: -962 }); tasks.push(e.id);
  // 태그 단추 클릭이 끝난 뒤 첫 글자까지의 간격(ms). Q146 은 150ms 이상이면 정상이라고 적었다.
  const WAIT = Number(process.env.SPRINT4B3_WAIT ?? 200);
  for (const w of [411, 900, 1280, 1400]) await check(`ESC-${w}`, async () => {
    const { ctx, p } = await open(w, 862);
    try {
      const res = [];
      for (const from of ['none', 'title']) {
        await D.openDetailByRow(p, et);
        if (from === 'title') { await tb(p, '상세 제목').click(); await sleep(500); }
        await btn(p, '태그 입력').first().click(); await sleep(WAIT); await p.keyboard.type('ab12', { delay: 30 }); await sleep(300);
        const v = await tb(p, '태그').inputValue().catch(() => null);
        await sleep(1500); const tv = (await rest(tok, `tasks?select=title&id=eq.${e.id}`)).json[0].title;  // 제목으로 샌 글자는 서버에 저장된다
        if (from === 'none') await p.screenshot({ path: join(ART, `${PFX}-tag-${w}.png`) });
        await p.keyboard.press('Escape'); await sleep(600);
        const c1 = await p.getByRole('textbox', { name: '태그', exact: true }).count(), d1 = await D.detailOpenCount(p);
        await p.keyboard.press('Escape'); await sleep(800); const d2 = await D.detailOpenCount(p);
        res.push(`${from}: 태그 칸 「${v}」·제목 「${tv === et ? '그대로' : tv}」, Esc 뒤 칸 ${c1}·상세 ${d1}, Esc 두 번 뒤 상세 ${d2}`);
        if (v !== 'ab12' || tv !== et || c1 || !d1 || d2) throw new Error(res.join(' / '));
      }
      return res.join(' / ');
    } finally { await ctx.close(); }
  });
  await check('BACK-1400', async () => {
    const { ctx, p } = await open(1400, 900);
    try {
      await D.openDetailByRow(p, et); await tb(p, '상세 제목').click(); await sleep(400); await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.type(`${et}Z`, { delay: 10 });
      const typed = await tb(p, '상세 제목').inputValue().catch(() => null); let loads = 0; p.on('load', () => loads++);
      await p.goBack({ timeout: 5000 }).catch(() => {}); await sleep(1500);
      const url = p.url(), d1 = await D.detailOpenCount(p).catch(() => -1), alive = await SEL.row(p, '기본함').count().catch(() => 0);
      const srv = await until(async () => (await rest(tok, `tasks?select=title&id=eq.${e.id}`)).json[0].title === `${et}Z`, 8000, 200);
      await p.screenshot({ path: join(ART, `${PFX}-back-1400.png`) }).catch(() => {});
      const msg = `친 뒤 칸 값에 Z ${typed === `${et}Z`}(「${typed}」), 페이지 다시 불림 ${loads}, 서버 지금 「${(await rest(tok, `tasks?select=title&id=eq.${e.id}`)).json[0].title}」, 뒤로가기 뒤 주소 ${url.replace(/\?.*/, '')}, 상세 ${d1}, 앱 메뉴 ${alive}, 서버 제목 저장 ${srv.ok}`;
      if (d1 !== 0 || !alive || !srv.ok) throw new Error(msg);
      return msg;
    } finally { await ctx.close(); }
  });
} catch (e) { say(false, 'R3', `중단: ${first(e)}`); } finally {
  await wipe('끝');
  if (tasks.length) await rpc(tok, 'purge_tasks', { p_task_ids: tasks, p_skip_trash: true });
  const left = (await rest(tok, `tasks?select=id&id=in.(${tasks.join(',')})`)).json?.length; console.log(`INFO CLEAN 남은 할 일 ${left}, 요금제 ${await planNow()}`);
  await br.close();
}
say(!pe.length, 'PE', `페이지 예외 ${pe.length} ${pe.slice(0, 3).join(' | ')}`);
process.exit(failed ? 1 : 0);
