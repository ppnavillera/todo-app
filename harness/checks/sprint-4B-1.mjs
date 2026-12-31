// 스프린트 4B-1 웹 E2E 검사 (평가자 작성). 계약 harness/contracts/sprint-4B-1.md 4장의 자동 기준 가운데 웹 화면·REST 로 판정하는 것.
//
// 기본 실행(run-all.sh): 새 계정 없이 TEST_EMAIL 로 한 할 일을 REST 로 만들어 `{제목} 열기` → `할 일 상세` → 닫기(A8 일부)와 A4 만 보고 지운다.
// SPRINT4B1_FULL=1: 계약 5장의 새 계정 ①~④(한 번에 최대 4개)로 A8~A13·A16~A28·A30·A34 와 6장 원본 비교용 화면.
//   SPRINT4B1_ONLY=1,2,3,4 처럼 주면 그 계정 묶음만 돈다(다시 잴 때 새 계정 수를 줄이려고).
// - 서버 확인은 anon 키 + 사용자 토큰만. service role 키를 쓰지 않는다. 계정 값·토큰·비밀번호는 출력·저장하지 않는다(5장).
// - 입력 칸은 클릭 뒤 포커스가 INPUT/TEXTAREA 로 간 것을 확인하고 키보드로 친다(`fill` 은 Flutter 컨트롤러에 반영되지 않는다).
// 출력: 기준 하나당 `PASS|FAIL|INFO <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.

import { writeFileSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';

const { sleep, until, first, btn, SEL, nodes, menuRows, dayOf, localTs, md, ART, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { rest, ins, patch, rpc } = R;
const FULL = process.env.SPRINT4B1_FULL === '1';
const ONLY = (process.env.SPRINT4B1_ONLY ?? '1,2,3,4').split(',');
const PFX = process.env.SPRINT4B1_PFX ?? 'sprint-4B-1';

let failed = 0;
const pageErrors = [];
const names28 = new Map(); // A28: 이름 → 본 곳
const pass = (id, msg) => console.log(`PASS ${id} ${msg}`);
const fail = (id, msg) => { failed++; console.log(`FAIL ${id} ${msg}`); };
const info = (id, msg) => console.log(`INFO ${id} ${msg}`);
process.on('unhandledRejection', (e) => fail('A4', `처리되지 않은 거절: ${first(e)}`));
async function shot(page, name) {
  await page.screenshot({ path: join(ART, `${PFX}-${name}.png`) }).catch(() => {});
  return `harness/checks/artifacts/${PFX}-${name}.png`;
}
async function check(id, fn, page) {
  try {
    pass(id, await fn());
  } catch (e) {
    fail(id, `${first(e)}${page ? ' → ' + (await shot(page, 'fail-' + id.toLowerCase().replace(/[^a-z0-9]+/g, '-'))) : ''}`);
  }
}
function track(page, tag) {
  page.on('pageerror', (e) => pageErrors.push(`[${tag}] ${new Date().toISOString()} ${page.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
  page.setDefaultTimeout(L.STEP_LIMIT);
}
const browser = await chromium.launch();
async function newPage(tag, { w = 1280, h = 900, state, dpr } = {}) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: dpr ?? (w < 600 ? 2.625 : 1), ...(state ? { storageState: state } : {}) });
  const p = await ctx.newPage();
  track(p, tag);
  return { ctx, p };
}

// ---- 화면 도우미 -------------------------------------------------------------------------------------
const btnRx = (p, rx) => p.getByRole('button', { name: rx }).first();
const tb = (p, name) => p.getByRole('textbox', { name, exact: true }).first();
const menuItem = (p, name) => p.getByRole('menuitem', { name, exact: true }).or(btn(p, name)).first();
const detailCount = (p) => D.detailOpenCount(p);
const detailBox = (p) => p.locator('flt-semantics[aria-label="할 일 상세"]').first().boundingBox();
async function visTexts(p) {
  return p.evaluate(() => [...document.querySelectorAll('flt-semantics')].filter((n) => { const r = n.getBoundingClientRect(); return r.width && r.height; })
    .map((n) => ({ label: n.getAttribute('aria-label') || '', all: (n.innerText || '').trim(), role: n.getAttribute('role') || '' })));
}
const hasText = async (p, t) => (await visTexts(p)).some((n) => n.all.includes(t) || n.label.includes(t));
async function waitText(p, t, limit = 6000) { return until(async () => hasText(p, t), limit, 100); }
async function toastNow(p) {
  return p.evaluate(() => {
    const n = [...document.querySelectorAll('flt-semantics')].find((x) => x.getAttribute('aria-label') === '상세 안내');
    return n ? (n.innerText || '').trim() : null;
  });
}
async function waitToast(p, text, limit = 6000) {
  const r = await until(async () => { const t = await toastNow(p); return t && t.includes(text) ? t : null; }, limit, 80);
  return r.ok;
}
async function note28(p, where) {
  for (const n of await nodes(p)) {
    const nm = n.label || n.all.split('\n')[0];
    if (nm && !names28.has(nm)) names28.set(nm, where);
  }
}
async function focusInput(p) {
  const r = await until(async () => ['INPUT', 'TEXTAREA'].includes(await p.evaluate(() => document.activeElement?.tagName)), 5000, 80);
  if (!r.ok) throw new Error('입력 칸에 포커스가 가지 않음');
}
async function typeField(p, loc, text, { delay = 15, clear = true } = {}) {
  await loc.click();
  await focusInput(p);
  await sleep(300);
  if (clear) { await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.press('Backspace'); }
  if (text) await p.keyboard.type(text, { delay });
  return loc.inputValue().catch(() => null);
}
// 칸 값: Flutter 웹은 포커스가 없는 칸의 INPUT 값을 비워 둘 수 있어, 누르고 포커스가 간 뒤 읽는다(커서 이동은 저장을 예약하지 않는다, A13).
async function fieldValue(p, name) {
  const loc = tb(p, name);
  await loc.click();
  await focusInput(p);
  await sleep(200);
  return loc.inputValue().catch(() => null);
}
async function goList(p, name) {
  const menuVisible = (await SEL.row(p, name).count()) > 0;
  if (!menuVisible && (await SEL.menuOpen(p).count()) > 0) { await SEL.menuOpen(p).click(); await sleep(700); }
  await SEL.row(p, name).first().click();
  await sleep(1200);
}
async function openMore(p) { await btn(p, '상세 더보기').click(); await sleep(700); }
async function escape(p, n = 1) { for (let i = 0; i < n; i++) { await p.keyboard.press('Escape'); await sleep(500); } }
async function settings(token) { return (await rest(token, 'user_settings?select=id,data,version')).json[0]; }
async function setVisible(token) {
  const st = await settings(token);
  await patch(token, 'user_settings', `id=eq.${st.id}`, { data: { ...st.data, smartListVisibility: { all: 'show', today: 'show', tomorrow: 'show', week: 'show' } } });
}
const taskBy = async (t, title, sel = '*') => (await rest(t, `tasks?select=${sel}&title=eq.${encodeURIComponent(title)}`)).json?.[0];
const taskById = async (t, id, sel = '*') => (await rest(t, `tasks?select=${sel}&id=eq.${id}`)).json?.[0];
const itemsOf = async (t, taskId) => (await rest(t, `checklist_items?select=*&task_id=eq.${taskId}&order=sort_order`)).json ?? [];
const liveItems = async (t, taskId) => (await itemsOf(t, taskId)).filter((x) => !x.deleted_at);
async function waitSrv(fn, limit = SYNC_WAIT) { return until(fn, limit, 300); }
const pol = readFileSync(join(L.ROOT, 'app/lib/core/rules/policies/policies.dart'), 'utf8');
function argbToRgb(hex) { const v = parseInt(hex, 16); return [(v >> 16) & 255, (v >> 8) & 255, v & 255]; }
const PRIO = { 5: argbToRgb(pol.match(/\b5: 0x([0-9A-Fa-f]{8})/)[1]), 3: argbToRgb(pol.match(/\b3: 0x([0-9A-Fa-f]{8})/)[1]), 1: argbToRgb(pol.match(/\b1: 0x([0-9A-Fa-f]{8})/)[1]), 0: argbToRgb(pol.match(/\b0: 0x([0-9A-Fa-f]{8})/)[1]) };
// 화면 사각형 안에서 기준 색에 가장 가까운 픽셀까지의 거리(채널 최대 차이). PNG 를 브라우저에서 읽는다.
async function nearestColor(p, box, rgb) {
  const buf = await p.screenshot({ clip: box });
  return p.evaluate(async ({ b64, rgb }) => {
    const img = new Image(); img.src = 'data:image/png;base64,' + b64; await img.decode();
    const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
    const x = c.getContext('2d'); x.drawImage(img, 0, 0); const d = x.getImageData(0, 0, c.width, c.height).data;
    let best = 999;
    for (let i = 0; i < d.length; i += 4) { const m = Math.max(Math.abs(d[i] - rgb[0]), Math.abs(d[i + 1] - rgb[1]), Math.abs(d[i + 2] - rgb[2])); if (m < best) best = m; }
    return best;
  }, { b64: buf.toString('base64'), rgb });
}
// 일회용 계정: harness-s4b1-<시각>@example.com, 비밀번호는 실행 때 만들고 저장·출력하지 않는다(계약 5장 R1).
async function signup(tag) {
  const email = `harness-s4b1-${Date.now()}-${tag}@example.com`;
  const password = `S4b1!${Math.random().toString(36).slice(2)}${Date.now() % 100000}`;
  const r = await R.authPost('signup', { email, password });
  if (r.status === 429) throw new Error('가입 429 — 환경 확인 불가(인증 횟수 제한)');
  if (r.status !== 200 || !r.json?.access_token) throw new Error(`가입 HTTP ${r.status}`);
  return { email, password, token: r.json.access_token };
}
// 5A 를 합친 뒤 갱신(계약 sprint-5A.md 4장): 상세 날짜 줄은 단추이고 이름은 「날짜 {보이는 글자}」다. 옛 기대 「오늘, M월 d일」.
const todayDetailText = () => `날짜 오늘, ${md(dayOf(0))}`;

// ---------------------------------------------------------------------------------------------------
// 기본 실행: 새 계정 없이 TEST_EMAIL 로 상세 열기·닫기 한 번 (A8 일부, A4)
async function basic() {
  const { token } = await R.userToken(E.email, E.password);
  const inb = (await rest(token, 'lists?select=id&is_inbox=eq.true')).json[0];
  const title = `s4b1basic${Date.now() % 100000}`;
  const t = await ins(token, 'tasks', { title, list_id: inb.id, sort_order: 990 });
  const { ctx, p } = await newPage('basic');
  try {
    await check('A8-basic', async () => {
      await L.login(p, E.email, E.password, openFlutter);
      await D.openDetailByRow(p, title);
      const v = await fieldValue(p, '상세 제목');
      if (v !== title) throw new Error(`상세 제목 칸 「${v}」`);
      await D.closeDetail(p);
      return `TEST_EMAIL: 「${title} 열기」 → 할 일 상세(제목 칸 값 같음) → 닫힘`;
    }, p);
  } finally {
    await rpc(token, 'purge_tasks', { p_task_ids: [t.id], p_skip_trash: true });
    await ctx.close();
  }
}

// ---------------------------------------------------------------------------------------------------
// 계정 ①: 6장 원본 비교 화면 + A8~A13·A16·A18·A19·A23·A24·A27·A28·A30·A34
async function account1() {
  const acc = await signup('a1');
  const t = acc.token;
  await setVisible(t);
  const inb = (await rest(t, 'lists?select=id&is_inbox=eq.true')).json[0];
  const per = await ins(t, 'lists', { name: 'Personal', sort_order: 1 });
  const g = await ins(t, 'list_groups', { name: 'Project', sort_order: 2 });
  const work = await ins(t, 'lists', { name: 'Work', group_id: g.id, sort_order: 3 });
  const colorOf = (n) => (pol.match(new RegExp(`'${n}':\\s*'(#[0-9A-Fa-f]{6,8})'`)) ?? [])[1];
  await patch(t, 'lists', `id=eq.${work.id}`, { color: colorOf('빨강') ?? null });
  await patch(t, 'lists', `id=eq.${per.id}`, { color: colorOf('파랑') ?? null });
  const gro = await ins(t, 'tasks', { title: 'Groceries', list_id: inb.id, priority: 5, start_local: localTs(dayOf(0)), is_all_day: true, content: 'milk, eggs', sort_order: 3 });
  await ins(t, 'tasks', { title: 'Return book', list_id: inb.id, start_local: localTs(dayOf(1)), is_all_day: true, sort_order: 2 });
  await ins(t, 'tasks', { title: 'Workout', list_id: inb.id, tags: ['home'], sort_order: 1 });
  const wr = await ins(t, 'tasks', { title: 'Write report', list_id: work.id, priority: 3, start_local: localTs(dayOf(0)), is_all_day: true, sort_order: 1, is_collapsed: true });
  await ins(t, 'tasks', { title: 'Research', list_id: work.id, parent_id: wr.id, sort_order: 2 });
  const trip = await ins(t, 'tasks', { title: 'Trip prep', list_id: per.id, kind: 'checklist', tags: ['important'], progress: 33, sort_order: 1 });
  await ins(t, 'checklist_items', [{ task_id: trip.id, title: 'Charger', sort_order: 1, is_checked: false }, { task_id: trip.id, title: 'Passport', sort_order: 2, is_checked: true }, { task_id: trip.id, title: 'Cash', sort_order: 3, is_checked: false }]);
  await ins(t, 'tasks', { title: 'Meeting notes', list_id: per.id, kind: 'note', content: 'agenda 1\nagenda 2', sort_order: 2 });
  await ins(t, 'tags', { name: 'important', sort_order: 1 }).catch(() => {});
  await ins(t, 'tags', { name: 'home', sort_order: 2 }).catch(() => {});

  // ---- 6장 원본 비교 화면 (411×840 ×2.625) + A9b 시트 끌기 + A28 이름 ---------------------------------------
  const { ctx: c0, p: login } = await newPage('a1-login');
  await L.login(login, acc.email, acc.password, openFlutter);
  await sleep(1500);
  const state = await c0.storageState();
  await c0.close();
  const { ctx: cs, p: s } = await newPage('a1-shot', { w: 411, h: 840, dpr: 2.625, state });
  await L.openLoggedIn(s, openFlutter);
  const drag = async (fromY, toY) => {
    await s.mouse.move(205, fromY); await s.mouse.down();
    for (let k = 1; k <= 12; k++) { await s.mouse.move(205, fromY + ((toY - fromY) * k) / 12); await sleep(16); }
    await s.mouse.up(); await sleep(700);
  };
  const dragState = async () => { const b = await detailBox(s); const back = await btn(s, '상세 닫기').count(); return b ? { y: Math.round(b.y), h: Math.round(b.height), back } : null; };
  const a9b = [];
  const sheetFlow = async (title, shotA, shotB, open) => {
    await open();
    await sleep(1200);
    await note28(s, `411 ${title}`);
    if (shotA) await shot(s, `shot-${shotA}`);
    const st0 = await dragState();
    let full = null;
    for (let k = 0; k < 3 && !full; k++) {
      await drag(st0.y + 12, 60);
      const st = await dragState();
      if (st && st.y <= 2 && st.back) full = st;
    }
    a9b.push(`${title}: 시트 y ${st0?.y} → 위로 끌기 ${full ? `전체 화면 y ${full.y}·h ${full.h}·← 있음` : '전체 화면 안 됨'}`);
    if (full && shotB) { await sleep(400); await shot(s, `shot-${shotB}`); }
    return { st0, full };
  };
  try {
    await goList(s, '기본함');
    await until(async () => (await D.rowLocator(s, 'Groceries').count()) > 0, SYNC_WAIT);
    await sleep(1500);
    const g1 = await sheetFlow('Groceries', '12-detail-text', '12b-detail-text-full', () => D.rowLocator(s, 'Groceries').click());
    // 전체 화면 → 아래로 끌기 → 시트, 시트 → 아래로 끌기 → 닫힘
    if (g1.full) {
      let back = null;
      for (let k = 0; k < 3 && !back; k++) { await drag(12, 520); const st = await dragState(); if (st && st.y > 200 && !st.back) back = st; }
      a9b.push(`전체 화면 → 아래로 끌기 ${back ? `시트 y ${back.y}` : '시트로 안 돌아옴'}`);
      let closed = false;
      if (back) for (let k = 0; k < 3 && !closed; k++) { await drag(back.y + 12, 820); closed = (await detailCount(s)) === 0; }
      a9b.push(`시트 → 아래로 끌기 ${closed ? '닫힘' : '안 닫힘'}`);
      if (back && closed) pass('A9b', `(웹 Playwright, 접근성 켬, 411) ${a9b.join(' / ')}`);
      else fail('A9b', `(웹 Playwright) ${a9b.join(' / ')} → ${await shot(s, 'fail-a9b')}`);
    } else {
      info('A9b', `(웹 Playwright 3번) ${a9b.join(' / ')} — 안드로이드 adb swipe 로 다시 본다(V1)`);
    }
    if (await detailCount(s)) await escape(s);
    // 13·13b Trip prep, 15·15b Meeting notes (Personal), 14·14b Write report (Project)
    await goList(s, 'Personal'); await sleep(1200);
    await sheetFlow('Trip prep', '13-detail-checklist', '13b-detail-checklist-full', () => D.rowLocator(s, 'Trip prep').click());
    await escape(s); if (await detailCount(s)) await escape(s);
    await sheetFlow('Meeting notes', '15-detail-note', '15b-detail-note-full', () => D.rowLocator(s, 'Meeting notes').click());
    await escape(s); if (await detailCount(s)) await escape(s);
    await goList(s, 'Project'); await sleep(1200);
    await sheetFlow('Write report', '14-detail-subtask', '14b-detail-subtask-full', () => D.rowLocator(s, 'Write report').click());
    await escape(s); if (await detailCount(s)) await escape(s);
    // 16·17·17b·18·19 (Groceries)
    await goList(s, '기본함'); await sleep(1000);
    await D.rowLocator(s, 'Groceries').click(); await sleep(1200);
    await btnRx(s, /^우선순위/).click(); await sleep(900); await note28(s, '411 우선순위 팝업'); await shot(s, 'shot-16-priority');
    await escape(s);
    if (!(await detailCount(s))) { await D.rowLocator(s, 'Groceries').click(); await sleep(1000); }
    await btn(s, '태그 입력').click(); await sleep(900); await note28(s, '411 태그 입력'); await shot(s, 'shot-17-tag-picker');
    await btn(s, '태그 입력').click(); await sleep(500);
    await openMore(s); await note28(s, '411 ⋮'); await shot(s, 'shot-19-detail-more');
    await menuItem(s, '태그').click(); await sleep(1000); await note28(s, '411 태그 추가 창'); await shot(s, 'shot-17b-tag-dialog');
    await btn(s, '취소').click(); await sleep(700);
    await btnRx(s, /^목록 이동/).click(); await sleep(1000); await note28(s, '411 이동 창'); await shot(s, 'shot-18-move-list');
    await btn(s, '이동 닫기').click(); await sleep(700);
    await escape(s); if (await detailCount(s)) await escape(s);
    // 20 목록 추가 화면의 빈 이름 칸 (A34)
    await SEL.menuOpen(s).click(); await sleep(600);
    await SEL.menuAdd(s).click(); await btn(s, '새로 만들기').click(); await sleep(400); await btn(s, '목록').click(); await sleep(1500);
    const nb = await tb(s, '이름').boundingBox().catch(() => null);
    writeFileSync(join(ART, `${PFX}-shot-20-name-box.json`), JSON.stringify(nb));
    await shot(s, 'shot-20-list-new');
    await btn(s, '닫기').click(); await sleep(800);
  } catch (e) {
    info('SHOT', `화면 찍기 중단: ${first(e)} → ${await shot(s, 'shot-error')}`);
  }
  await cs.close();
  info('SHOT', `artifacts/${PFX}-shot-{12,12b,13,13b,14,14b,15,15b,16,17,17b,18,19,20}*.png`);

  // ---- 그 밖의 준비 데이터 (화면 비교 뒤) ------------------------------------------------------------------
  const today = localTs(dayOf(0));
  const mk = (title, extra = {}) => ins(t, 'tasks', { title, list_id: inb.id, sort_order: 100 + Math.floor(Math.random() * 800), ...extra });
  const edA = await mk('EditA');
  const crlf = await mk('CrlfBody', { content: 'a\r\nb\rc' });
  const cur = await mk('CursorB');
  const cls = await mk('CloseC');
  const off = await mk('OffD');
  const swA = await mk('SwapA'); const swB = await mk('SwapB');
  const mdT = await mk('MdFmt', { content: '**bold** item\nplain' });
  const prA = await mk('PrioA', { sort_order: 4 });
  const tgA = await mk('TagA'); const tgB = await mk('TagB');
  const u1 = await mk('U1task'); const u2 = await mk('U2task'); const u3 = await mk('U3task');
  const typ = await mk('TypeT', { sort_order: 6 });
  const typCL = await mk('TypeCL', { kind: 'checklist', sort_order: 7 });
  await ins(t, 'checklist_items', [{ task_id: typCL.id, title: 'it1', sort_order: 1, is_checked: false }]);
  const offCL = await mk('OffCL', { kind: 'checklist' });
  await ins(t, 'checklist_items', [{ task_id: offCL.id, title: 'oc1', sort_order: 1, is_checked: false }, { task_id: offCL.id, title: 'oc2', sort_order: 2, is_checked: false }]);
  const offP = await mk('OffP'); const offSeq = await mk('OffSeq');
  const cbT = await mk('CheckBoxT', { sort_order: 5 });
  const fullE = await mk('FullE');
  const longT = await mk('L'.repeat(100));
  const many = await mk('Many19', { kind: 'checklist' });
  await ins(t, 'checklist_items', Array.from({ length: 19 }, (_, k) => ({ task_id: many.id, title: `m${k + 1}`, sort_order: k + 1, is_checked: false })));
  const trT = await mk('TrashT'); const trN = await mk('TrashN', { kind: 'note' });
  const arc = await ins(t, 'lists', { name: 'S4B1 보관', sort_order: 9 });
  const arcCL = await ins(t, 'tasks', { title: 'ArcCL', list_id: arc.id, kind: 'checklist', sort_order: 1 });
  await ins(t, 'checklist_items', [{ task_id: arcCL.id, title: 'ai1', sort_order: 1, is_checked: false }]);
  const arcN = await ins(t, 'tasks', { title: 'ArcNote', list_id: arc.id, kind: 'note', sort_order: 2 });
  const tCL = await ins(t, 'tasks', { title: 'TodayCL', list_id: per.id, kind: 'checklist', sort_order: 5 });
  await ins(t, 'checklist_items', [{ task_id: tCL.id, title: 'TodayItem', sort_order: 1, is_checked: false, start_local: today, is_all_day: true }]);
  const ver = async (id) => (await taskById(t, id, 'version,changed_at,title,content,priority,tags,kind,list_id'));

  const { ctx, p } = await newPage('a1', { state, h: 1800 });
  await L.openLoggedIn(p, openFlutter);
  await until(async () => (await D.rowLocator(p, 'EditA').count()) > 0, SYNC_WAIT);
  await sleep(1000);

  // ---- A8 열기·닫기 ------------------------------------------------------------------------------------
  await check('A8', async () => {
    const out = [];
    for (const title of ['Groceries', 'MdFmt']) {
      await D.openDetailByRow(p, title);
      if ((await detailCount(p)) !== 1) throw new Error(`${title} 상세 노드 수 ${await detailCount(p)}`);
      const v = await fieldValue(p, '상세 제목');
      if (v !== title) throw new Error(`${title} 상세 제목 칸 「${v}」`);
      await D.closeDetail(p);
      out.push(title);
    }
    await goList(p, 'Personal');
    for (const title of ['Trip prep', 'Meeting notes']) { await D.openDetailByRow(p, title); await D.closeDetail(p); out.push(title); }
    await goList(p, '오늘');
    await D.openDetailByRow(p, 'Groceries'); await D.closeDetail(p); out.push('오늘 보기 Groceries');
    const itemOpen = await D.rowLocator(p, 'TodayItem').count();
    const itemNode = (await nodes(p)).find((n) => n.label === 'TodayItem' || n.all === 'TodayItem');
    if (itemNode) { await p.mouse.click(itemNode.x + Math.min(40, itemNode.w / 2), itemNode.y + itemNode.h / 2); await sleep(1200); }
    const opened = await detailCount(p);
    if (itemOpen !== 0 || opened !== 0) throw new Error(`오늘 보기 항목 행: 「TodayItem 열기」 ${itemOpen}개, 눌러 열린 상세 ${opened}`);
    out.push('오늘 보기 항목 행 TodayItem: 열기 단추 0·눌러도 안 열림');
    await goList(p, 'Project');
    await D.openDetailByRow(p, 'Write report'); await D.closeDetail(p); out.push('폴더 보기 Write report');
    // 접기·체크 상자·수정 단추는 상세를 열지 않는다
    if (await btn(p, 'Write report 펼치기').count()) { await btn(p, 'Write report 펼치기').click(); await sleep(800); }
    const fold = await detailCount(p);
    await goList(p, '기본함');
    await p.getByRole('checkbox', { name: 'CheckBoxT 완료', exact: true }).click(); await sleep(1200);
    const cb = await detailCount(p);
    const done = await waitSrv(async () => (await taskById(t, cbT.id, 'status'))?.status === 'completed');
    // 2회차(단계 8 뒤): 행의 `{제목} 수정` 단추가 없다(C8 (7), A37). 6A-1 부터 🗑 `{제목} 삭제` 도 없고(결 Q101·A9) 마우스를 올리면 `{제목} 바로 삭제` 가 나온다.
    const editLabels = await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((n) => n.getAttribute('aria-label') || '').filter((l) => / 수정$/.test(l)));
    const oldDel = await btn(p, 'Workout 삭제').count(); await L.hoverRow(p, 'Workout'); await sleep(400);
    const delBtn = (await btn(p, 'Workout 바로 삭제').count()) === 1 && oldDel === 0; await p.mouse.move(5, 5);
    if (fold || cb || editLabels.length || !delBtn || !done.ok) throw new Error(`접기 뒤 상세 ${fold}, 체크 뒤 상세 ${cb}(서버 완료 ${done.ok}), 「… 수정」 이름 ${editLabels.length}개 ${editLabels.slice(0, 3)}, 옛 Workout 삭제 ${oldDel}개·올리면 바로 삭제 ${delBtn}`);
    out.push('접기·체크 상자(서버 completed)는 상세를 열지 않음, 「… 수정」 이름 0개, 옛 삭제 단추 0·올리면 「바로 삭제」');
    // 닫기 길: 1280(패널)은 ←·Escape. 500(시트) 가림막·Escape, 900(팝업) ←·가림막·Escape
    let escFail = null;
    await D.openDetailByRow(p, 'Groceries'); await p.keyboard.press('Escape');
    const escClosed = await until(async () => (await detailCount(p)) === 0, 4000);
    let escInside = { ok: null };
    if (!escClosed.ok) {
      // 패널 안(제목 칸)을 누른 뒤에는 닫히는지 따로 본다(판정 근거 기록용)
      await tb(p, '상세 제목').click(); await sleep(300); await p.keyboard.press('Escape');
      escInside = await until(async () => (await detailCount(p)) === 0, 4000);
      if (await detailCount(p)) await D.closeDetail(p).catch(() => {});
      escFail = `1280 패널: 행을 눌러 연 직후 Escape 로 안 닫힘(4초), 패널 안 제목 칸을 누른 뒤 Escape → ${escInside.ok ? '닫힘' : '안 닫힘'}`;
    }
    const ways = [];
    for (const [w, h] of [[500, 900], [900, 900]]) {
      const { ctx: c2, p: q } = await newPage(`a8-${w}`, { w, h, state });
      await L.openLoggedIn(q, openFlutter);
      await until(async () => (await D.rowLocator(q, 'Groceries').count()) > 0, SYNC_WAIT);
      await D.openDetailByRow(q, 'Groceries'); await q.mouse.click(10, 10); const scrim = await until(async () => (await detailCount(q)) === 0, 4000);
      await D.openDetailByRow(q, 'Groceries'); await q.keyboard.press('Escape'); const esc = await until(async () => (await detailCount(q)) === 0, 4000);
      let back = { ok: true };
      if (w === 900) { await D.openDetailByRow(q, 'Groceries'); await btn(q, '상세 닫기').click(); back = await until(async () => (await detailCount(q)) === 0, 4000); }
      // 창이 닫힌 뒤 행의 접근성 노드는 30~40ms 늦게 돌아올 때가 있다(2026-12-29 실측, cd585f1 도 같음). 바로 세지 않고 1초까지 기다린다.
      const still = (await until(async () => (await D.rowLocator(q, 'Groceries').count()) > 0, 1000, 30)).ok;
      ways.push(`${w}: 가림막 ${scrim.ok}·Escape ${esc.ok}${w === 900 ? `·← ${back.ok}` : ''}·목록 그대로 ${still}`);
      await c2.close();
      if (!scrim.ok || !esc.ok || !back.ok || !still) throw new Error(ways.join(' / '));
    }
    out.push(`닫기 길 1280 ←·Escape${escFail ? '(Escape 실패)' : ''} / ${ways.join(' / ')}`);
    if (escFail) throw new Error(`${escFail} — 나머지: ${out.join(' · ')}`);
    return out.join(' · ');
  }, p);

  // ---- A8-esc (2회차): 1280 패널 위에 팝업·시트·창이 떠 있을 때 Escape 는 위에 뜬 것만 닫고, 그다음 Escape 가 패널을 닫는다.
  //      필수 수정 1 이 더한 전역 Esc 처리(HardwareKeyboard)가 위에 뜬 것보다 먼저 패널을 닫지 않는지, 여러 번 열고 닫아도 같은지 본다.
  await check('A8-esc', async () => {
    const res = [];
    const cases = [
      ['우선순위 팝업', async () => btnRx(p, /^우선순위/).click(), async () => p.getByRole('menuitem', { name: '우선순위 중간', exact: true }).count()],
      ['⋮ 시트', async () => openMore(p), async () => menuItem(p, '노트로 변환').count()],
      ['이동 시트', async () => btnRx(p, /^목록 이동/).click(), async () => btn(p, '이동 닫기').count()],
      ['태그 추가 창', async () => { await openMore(p); await menuItem(p, '태그').click(); }, async () => tb(p, '새 태그 이름').count()],
    ];
    await goList(p, '기본함');
    for (let round = 1; round <= 2; round++) {
      await D.openDetailByRow(p, 'Groceries');
      for (const [nm, open, present] of cases) {
        await open(); await sleep(900);
        const was = await present();
        await p.keyboard.press('Escape'); await sleep(900);
        const after = await present(); const det = await detailCount(p);
        res.push(`${round}·${nm}: 열림 ${was > 0} → Esc 뒤 ${after > 0 ? '남음' : '닫힘'}·상세 ${det}`);
        if (!was || after || det !== 1) throw new Error(res.join(' / '));
      }
      await p.keyboard.press('Escape');
      const closed = await until(async () => (await detailCount(p)) === 0, 4000);
      res.push(`${round}·마지막 Esc → 패널 ${closed.ok ? '닫힘' : '남음'}`);
      if (!closed.ok) throw new Error(res.join(' / '));
    }
    await p.keyboard.press('Escape'); await sleep(600);
    const still = await D.rowLocator(p, 'Groceries').count();
    if (!still || (await detailCount(p))) throw new Error(`${res.join(' / ')} / 패널 닫은 뒤 Esc → 목록 행 ${still}·상세 ${await detailCount(p)}`);
    return `${res.join(' / ')} / 패널 닫은 뒤 Esc → 목록 그대로`;
  }, p);

  // ---- A9 폭별 모양 -------------------------------------------------------------------------------------
  await check('A9', async () => {
    const res = [];
    for (const [w, h] of [[500, 900], [900, 900], [1400, 900]]) {
      const { ctx: c2, p: q } = await newPage(`a9-${w}`, { w, h, state });
      await L.openLoggedIn(q, openFlutter);
      await until(async () => (await D.rowLocator(q, 'Groceries').count()) > 0, SYNC_WAIT);
      const before = await detailCount(q);
      await D.openDetailByRow(q, 'Groceries');
      await sleep(600);
      const b = await detailBox(q);
      await shot(q, `a9-${w}`);
      const list = await q.getByRole('group', { name: '할 일 목록', exact: true }).first().boundingBox().catch(() => null);
      let shape = '';
      if (w === 500) shape = b.x === 0 && Math.round(b.width) === 500 && b.y > 300 && Math.abs(b.y + b.height - 900) < 2 ? '아래 시트' : '';
      if (w === 900) shape = b.y > 10 && b.x > 100 && b.x + b.width < 800 && Math.abs((b.x + b.width / 2) - 450) < 4 ? '가운데 팝업' : '';
      if (w === 1400) shape = before === 0 && Math.abs(b.x + b.width - 1400) < 2 && b.y < 2 && b.height > 850 && list && list.x + list.width <= b.x + 1 ? '오른쪽 패널(열기 전 없음, 목록 옆)' : '';
      if (w === 1400 && shape) {
        await D.rowLocator(q, 'Workout').click(); await sleep(1200);
        const v = await fieldValue(q, '상세 제목');
        if (v !== 'Workout') shape = '';
        else shape += ', 다른 행 → 패널이 Workout 으로';
      }
      res.push(`${w}: ${shape || '모양 다름'} (x ${Math.round(b.x)} y ${Math.round(b.y)} w ${Math.round(b.width)} h ${Math.round(b.height)})`);
      await c2.close();
    }
    if (res.some((r) => r.includes('모양 다름'))) throw new Error(res.join(' / '));
    return res.join(' / ') + ` → artifacts/${PFX}-a9-{500,900,1400}.png`;
  }, p);

  // ---- A9b 폭 500 에서 끌기 + 전체 화면에서 입력·저장 ---------------------------------------------------------------
  await check('A9b-500', async () => {
    const { ctx: c2, p: q } = await newPage('a9b-500', { w: 500, h: 900, state });
    try {
      await L.openLoggedIn(q, openFlutter);
      await until(async () => (await D.rowLocator(q, 'FullE').count()) > 0, SYNC_WAIT);
      await D.openDetailByRow(q, 'FullE', { verify: true }); // 4B-2 2회차: 다른 행이 열리면 여기서 멈춘다(제목을 바꿔 뒤 기준을 깨지 않게)
      const drag = async (fromY, toY) => { await q.mouse.move(250, fromY); await q.mouse.down(); for (let k = 1; k <= 12; k++) { await q.mouse.move(250, fromY + ((toY - fromY) * k) / 12); await sleep(16); } await q.mouse.up(); await sleep(700); };
      const b0 = await detailBox(q);
      let full = null;
      for (let k = 0; k < 3 && !full; k++) { await drag(b0.y + 12, 60); const b = await detailBox(q); if (b && b.y <= 2 && (await btn(q, '상세 닫기').count())) full = b; }
      if (!full) throw new Error(`위로 끌어도 전체 화면이 안 됨 (시트 y ${Math.round(b0.y)})`);
      await shot(q, 'a9b-500-full');
      const v = await typeField(q, tb(q, '상세 제목'), 'FullE2');
      await btn(q, '상세 닫기').click();
      const srv = await waitSrv(async () => (await taskById(t, fullE.id, 'title'))?.title === 'FullE2', 8000);
      await D.openDetailByRow(q, 'FullE2');
      const b1 = await detailBox(q);
      await drag(b1.y + 12, 60);
      const f2 = await detailBox(q);
      await drag(12, 600);
      const back = await detailBox(q);
      const backOk = back && back.y > 200 && (await btn(q, '상세 닫기').count()) === 0;
      let closed = false;
      for (let k = 0; k < 3 && !closed && backOk; k++) { await drag(back.y + 12, 890); closed = (await detailCount(q)) === 0; }
      if (v !== 'FullE2' || !srv.ok || !(f2 && f2.y <= 2) || !backOk || !closed) throw new Error(`전체 화면 입력 「${v}」·서버 ${srv.ok}, 다시 위로 ${f2 && Math.round(f2.y)}, 아래로 → 시트 ${backOk}, 시트 아래로 → 닫힘 ${closed}`);
      return `500: 시트 y ${Math.round(b0.y)} → 위로 끌기 전체 화면(← 있음) → 제목 FullE2 입력·← 닫기 → 서버 FullE2(${srv.ms}ms) / 다시 열어 위로 → 전체, 아래로 → 시트 y ${Math.round(back.y)}, 시트에서 아래로 → 닫힘`;
    } finally { await c2.close(); }
  }, p);

  // ---- A10 네 영역 ------------------------------------------------------------------------------------
  await check('A10', async () => {
    const out = [];
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'Groceries');
    const n1 = await visTexts(p);
    const has = (rx) => n1.some((n) => rx.test(n.all) || rx.test(n.label));
    const need = [/^목록 이동 기본함$/, /^우선순위 높음$/, /^상세 더보기$/, /^상세 완료$/, /^상세 제목$/, /^상세 본문$/, /^태그 입력$/, /^체크리스트로 변환$/];
    const miss = need.filter((rx) => !has(rx)).map(String);
    if ((await fieldValue(p, '상세 본문')) !== 'milk, eggs') miss.push('본문 값');
    // 5A 4장: 날짜 줄은 누를 수 있는 단추 하나. 5B 계약 2장·9장: ⏰ 단추 「알림」 은 노트에만 있다.
    const btnCount = (name) => p.getByRole('button', { name, exact: true }).count();
    const d1 = await btnCount(todayDetailText()), r1 = await btnCount('알림');
    if (d1 !== 1) miss.push(`날짜 단추 「${todayDetailText()}」 ${d1}개`);
    if (r1 !== 0) miss.push(`할 일 상세에 「알림」 단추 ${r1}개`);
    await note28(p, '1280 Groceries');
    await D.closeDetail(p);
    out.push(`할 일: 도구 막대(목록 이동 기본함·우선순위 높음·상세 더보기)·날짜 줄(상세 완료·단추 「${todayDetailText()}」)·제목·본문·입력 막대(태그 입력·체크리스트로 변환)`);
    await goList(p, 'Personal');
    await D.openDetailByRow(p, 'Trip prep');
    const n2 = await visTexts(p);
    const has2 = (rx) => n2.some((n) => rx.test(n.all) || rx.test(n.label));
    for (const rx of [/^진행률 33%$/, /^날짜 및 주의사항$/, /^Charger 체크$/, /^Cash 체크$/, /^Passport 체크 해제$/, /^태그 important$/, /^텍스트로 변환$/, /^항목 추가$/]) if (!has2(rx)) miss.push(`Trip ${rx}`);
    const d2 = await btnCount('날짜 및 주의사항'), r2 = await btnCount('알림');
    if (d2 !== 1) miss.push(`Trip 「날짜 및 주의사항」 단추 ${d2}개`);
    if (r2 !== 0) miss.push(`체크리스트 상세에 「알림」 단추 ${r2}개`);
    await note28(p, '1280 Trip prep');
    await D.closeDetail(p);
    out.push('체크리스트: 진행률 33%·「날짜 및 주의사항」·항목 셋·칩 important·텍스트로 변환');
    await D.openDetailByRow(p, 'Meeting notes');
    const n3 = await visTexts(p);
    const has3 = (rx) => n3.some((n) => rx.test(n.all) || rx.test(n.label));
    if (has3(/^우선순위/) || has3(/^날짜 및 주의사항$/) || (await p.getByRole('button', { name: /^날짜 / }).count()) !== 0 || has3(/^상세 완료$/) || has3(/로 변환$/) || !has3(/^태그 입력$/) || (await fieldValue(p, '상세 본문')) !== 'agenda 1\nagenda 2') miss.push('노트 모양');
    // 5B 를 합친 뒤 갱신(계약 sprint-5B.md 2장·A50·9장): 노트 입력 막대에 ⏰ 단추 「알림」 이 정확히 하나.
    const r3 = await btnCount('알림');
    if (r3 !== 1) miss.push(`노트의 「알림」 단추 ${r3}개`);
    await D.closeDetail(p);
    out.push('노트: 깃발·날짜 줄·모드 아이콘 없음, 태그 입력과 「알림」 단추 하나(할 일·체크리스트에는 없음)');
    await goList(p, 'Project');
    await D.openDetailByRow(p, 'Write report');
    const db = await detailBox(p);
    const n4 = (await nodes(p)).filter((n) => db && n.x >= db.x - 1 && n.y >= db.y - 1);   // 상세(패널) 안 노드만
    // 4B-2 로 옮김(A40, 계약 sprint-4B-2.md V4·A29): 하위 줄은 이제 `하위 Research 열기` 단추 하나(체크 모양 포함)이고 칸 맨 아래 「+ 하위 할일 추가」(button) 줄이 있다.
    // 「부모 작업 연결」은 ⋮ 줄이라 칸 안에 없다.
    // 4B-3 로 옮김(계약 sprint-4B-3.md 10.1): 입력 막대에 📎 단추 `첨부 추가` 가 정확히 하나 있고, 첨부가 없는 할 일에는 `첨부 목록` 칸과 `첨부 {이름}` 줄이 없다.
    const resBtn = n4.filter((n) => n.role === 'button' && n.label === '하위 Research 열기');
    const addRow = { length: await p.getByRole('button', { name: '하위 할일 추가', exact: true }).count() };
    const clip = n4.filter((n) => n.role === 'button' && (n.label || n.all) === '첨부 추가');
    const extra = n4.filter((n) => /부모 작업|첨부 목록/.test(n.all + n.label) || (n.role === 'button' && /^첨부 (?!추가$)\S/.test(n.label || n.all)));
    if (resBtn.length !== 1 || addRow.length !== 1 || clip.length !== 1 || extra.length) miss.push(`하위 칸 「하위 Research 열기」 ${resBtn.length}·「하위 할일 추가」 단추 ${addRow.length}·📎 단추 ${clip.length}·첨부 칸/부모 줄 ${extra.length}`);
    // 하위 줄을 누르면 Research 상세로 들어가고 `상세 뒤로` 로 Write report 에 돌아온다(F5 6, H-l)
    if (resBtn.length === 1) {
      await btn(p, '하위 Research 열기').click(); await sleep(1000);
      const inChild = await fieldValue(p, '상세 제목');
      const back = await btn(p, '상세 뒤로').count();
      if (back) { await btn(p, '상세 뒤로').click(); await sleep(900); }
      const parentAgain = await fieldValue(p, '상세 제목');
      if (inChild !== 'Research' || !back || parentAgain !== 'Write report') miss.push(`하위 줄 → 「${inChild}」·상세 뒤로 ${back} → 「${parentAgain}」`);
    }
    await D.closeDetail(p);
    out.push('하위 할 일 칸(4B-2 기대): 「하위 Research 열기」 단추 → Research 상세 → 상세 뒤로 → Write report, 「+ 하위 할일 추가」 단추 있음, 📎 단추 하나, 첨부 칸·부모 줄 없음');
    if (miss.length) throw new Error(`없음/다름: ${miss.join(', ')}`);
    return out.join(' / ');
  }, p);

  // ---- A19 노트 ↔ 할 일 변환 -------------------------------------------------------------------------------
  await check('A19', async () => {
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'Return book');
    await openMore(p); await menuItem(p, '노트로 변환').click();
    if (!(await waitToast(p, '노트로 변환되었습니다.'))) throw new Error(`토스트 「${await toastNow(p)}」`);
    const k1 = await waitSrv(async () => (await taskBy(t, 'Return book', 'kind'))?.kind === 'note');
    const flag = await btnRx(p, /^우선순위/).count();
    await openMore(p);
    const items1 = await p.getByRole('menuitem').allInnerTexts().catch(() => []);
    await menuItem(p, '작업으로 변환').click();
    if (!(await waitToast(p, '작업으로 변환되었습니다.'))) throw new Error(`토스트 「${await toastNow(p)}」`);
    const k2 = await waitSrv(async () => (await taskBy(t, 'Return book', 'kind'))?.kind === 'text');
    await D.closeDetail(p);
    await goList(p, 'Project');
    await D.openDetailByRow(p, 'Write report');
    await openMore(p); await menuItem(p, '노트로 변환').click();
    const blocked = await waitToast(p, '하위 작업이 있는 작업은 노트로 변환할 수 없습니다.');
    await sleep(1500);
    const k3 = (await taskBy(t, 'Write report', 'kind'))?.kind;
    await D.closeDetail(p);
    await goList(p, 'Personal');
    await D.openDetailByRow(p, 'Trip prep');
    await openMore(p);
    const tripMenu = await p.getByRole('menuitem').evaluateAll((ns) => ns.map((n) => n.getAttribute('aria-label') || n.innerText));
    await escape(p); await D.closeDetail(p).catch(() => {});
    if (!k1.ok || flag || !k2.ok || !blocked || k3 !== 'text' || tripMenu.includes('노트로 변환')) throw new Error(`note ${k1.ok}, 노트 깃발 ${flag}, text ${k2.ok}, 막힘 토스트 ${blocked}·kind ${k3}, Trip prep ⋮ ${tripMenu.join('·')}`);
    return `Return book → 「노트로 변환되었습니다.」 kind=note(깃발 없음, 노트 ⋮ ${items1.length || '?'}줄) → 「작업으로 변환되었습니다.」 kind=text / Write report → 「하위 작업이 있는 작업은 노트로 변환할 수 없습니다.」 kind=text / Trip prep ⋮ = ${tripMenu.join('·')}`;
  }, p);

  // ---- A18 마크다운 확인 ---------------------------------------------------------------------------------
  await check('A18', async () => {
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'MdFmt', { verify: true });
    await btn(p, '체크리스트로 변환').click(); await sleep(1000);
    const want = ['검사 대상/항목', '모드를 전환하면, 현재의 인쇄 형식은 더 이상 사용할 수 없습니다. 계속 진행하시겠습니까?'];
    const miss = [];
    for (const w of want) if (!(await hasText(p, w))) miss.push(w);
    const bc = await btn(p, '계속').count(); const bx = await btn(p, '취소').count();
    await note28(p, '1280 마크다운 확인');
    await shot(p, 'a18-dialog');
    await btn(p, '취소').click(); await sleep(1500);
    const k1 = (await taskBy(t, 'MdFmt', 'kind'))?.kind;
    const still = await btn(p, '체크리스트로 변환').count();
    await btn(p, '체크리스트로 변환').click(); await sleep(1000);
    await btn(p, '계속').click();
    const k2 = await waitSrv(async () => (await taskBy(t, 'MdFmt', 'kind'))?.kind === 'checklist');
    const its = (await liveItems(t, mdT.id)).map((x) => x.title);
    await D.closeDetail(p);
    if (miss.length || !bc || !bx || k1 !== 'text' || !still || !k2.ok || its.length !== 2) throw new Error(`문구 없음 ${miss}, 계속 ${bc}·취소 ${bx}, 취소 뒤 kind ${k1}·단추 ${still}, 계속 뒤 checklist ${k2.ok}·항목 ${JSON.stringify(its)}`);
    return `대화상자 제목·본문·「계속」「취소」 글자 그대로, 취소 → kind=text, 계속 → kind=checklist 항목 ${JSON.stringify(its)} (서식 없는 본문은 계정 ② A17 에서 대화상자 없이 바뀜)`;
  }, p);

  // ---- A23 우선순위 ------------------------------------------------------------------------------------
  await check('A23', async () => {
    await D.openDetailByRow(p, 'PrioA', { verify: true });
    await btnRx(p, /^우선순위/).click(); await sleep(900);
    const its = await p.getByRole('menuitem').evaluateAll((ns) => ns.map((n) => ({ l: n.getAttribute('aria-label'), cur: n.getAttribute('aria-current'), y: n.getBoundingClientRect().y })));
    its.sort((a, b) => a.y - b.y);
    const order = its.map((x) => x.l).join('·');
    const cur = its.filter((x) => x.cur === 'true').map((x) => x.l);
    if (order !== '우선순위 높음·우선순위 중간·우선순위 낮음·우선순위 없음' || cur.join() !== '우선순위 없음') throw new Error(`순서 ${order}, 선택 ${cur}`);
    await menuItem(p, '우선순위 중간').click();
    const srv = await waitSrv(async () => (await taskBy(t, 'PrioA', 'priority'))?.priority === 3);
    await sleep(800);
    const flagBox = await btnRx(p, /^우선순위/).boundingBox();
    const flagD = await nearestColor(p, flagBox, PRIO[3]);
    const name = await btnRx(p, /^우선순위/).innerText().catch(() => '');
    await D.closeDetail(p);
    const cbBox = await p.getByRole('checkbox', { name: 'PrioA 완료', exact: true }).boundingBox();
    const cbD = await nearestColor(p, cbBox, PRIO[3]);
    const cb0 = await nearestColor(p, cbBox, PRIO[0]);
    if (!srv.ok || flagD > 12 || cbD > 12) throw new Error(`서버 3 ${srv.ok}, 깃발 색 거리 ${flagD}, 행 체크 상자 색 거리 ${cbD}(회색 ${cb0})`);
    return `팝업 위에서부터 높음·중간·낮음·없음, 지금 값(없음)에 aria-current, 중간 → 서버 priority=3, 깃발 「${name.replace(/\n/g, ' ')}」 색·행 체크 상자 색이 priorityColors[3] (거리 ${flagD}·${cbD})`;
  }, p);

  // ---- A24 태그 ---------------------------------------------------------------------------------------
  await check('A24', async () => {
    await D.openDetailByRow(p, 'TagA', { verify: true });
    await btn(p, '태그 입력').click(); await sleep(700);
    const v = await typeField(p, tb(p, '태그'), '업무', { delay: 60 });
    await p.keyboard.press('Enter');
    const s1 = await waitSrv(async () => (await taskBy(t, 'TagA', 'tags'))?.tags?.includes('업무'));
    const row = (await rest(t, `tags?select=name&name=eq.${encodeURIComponent('업무')}`)).json ?? [];
    const chip = await until(async () => hasText(p, '태그 업무'), 4000);
    await D.closeDetail(p);
    await goList(p, '태그'); await sleep(500); await SEL.row(p, '업무').first().click(); await sleep(1500);
    const inView = await D.rowLocator(p, 'TagA').count();
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'TagA', { verify: true });
    await openMore(p); await menuItem(p, '태그').click(); await sleep(1000);
    const choice = p.getByRole('checkbox', { name: '태그 선택 업무', exact: true }).or(btn(p, '태그 선택 업무')).first();
    const checkedBefore = await choice.getAttribute('aria-checked').catch(() => null);
    await choice.click(); await sleep(400);
    await btn(p, '확인').click(); await sleep(800);
    const s2 = await waitSrv(async () => { const r = await taskBy(t, 'TagA', 'tags'); return r && !r.tags.includes('업무'); });
    await D.closeDetail(p);
    await goList(p, '태그'); await sleep(500);
    let gone = true;
    if (await SEL.row(p, '업무').count()) { await SEL.row(p, '업무').first().click(); await sleep(1500); gone = (await D.rowLocator(p, 'TagA').count()) === 0; }
    // 대소문자: TagB 에 Work, TagA 에 work → 같은 태그
    await goList(p, '기본함');
    for (const [task, nm] of [['TagB', 'Work'], ['TagA', 'work']]) {
      await D.openDetailByRow(p, task);
      await btn(p, '태그 입력').click(); await sleep(600);
      await typeField(p, tb(p, '태그'), nm, { delay: 40 });
      await p.keyboard.press('Enter'); await sleep(1500);
      await D.closeDetail(p);
    }
    const s3 = await waitSrv(async () => (await taskBy(t, 'TagA', 'tags'))?.tags?.length === 1 ? (await taskBy(t, 'TagA', 'tags')).tags : null);
    const works = ((await rest(t, 'tags?select=name')).json ?? []).map((x) => x.name).filter((x) => x.toLowerCase() === 'work');
    if (v !== '업무' || !s1.ok || row.length !== 1 || !chip.ok || !inView || checkedBefore !== 'true' || !s2.ok || !gone || JSON.stringify(s3.value) !== '["Work"]' || works.join() !== 'Work')
      throw new Error(`칸 「${v}」, 붙음 ${s1.ok}·tags 행 ${row.length}·칩 ${chip.ok}, 태그 보기 ${inView}, 창 체크 ${checkedBefore}, 뗌 ${s2.ok}·보기에서 사라짐 ${gone}, work → ${JSON.stringify(s3.value)}·태그 행 ${works}`);
    return '입력 막대 「업무」 Enter → 서버 tasks.tags·tags 행·칩 「태그 업무」, 메뉴 태그 「업무」 보기에 TagA, ⋮ → 태그 → 「태그 선택 업무」 체크 풀고 확인 → 서버에서 떨어지고 보기에서 사라짐, 「work」 → 기존 「Work」 로 붙고 새 태그 없음';
  }, p);

  // ---- A12 제목·본문 저장 ------------------------------------------------------------------------------
  const { ctx: c2, p: p2 } = await newPage('a1-second', { state, h: 1800 });
  await L.openLoggedIn(p2, openFlutter);
  await check('A12', async () => {
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'EditA', { verify: true });
    const v = await typeField(p, tb(p, '상세 제목'), 'EditA2');
    const s1 = await waitSrv(async () => (await taskById(t, edA.id, 'title'))?.title === 'EditA2', 8000);
    await D.closeDetail(p);
    const seen = await until(async () => (await D.rowLocator(p2, 'EditA2').count()) > 0, SYNC_WAIT);
    await D.openDetailByRow(p, 'CrlfBody', { verify: true });
    const body = tb(p, '상세 본문');
    await body.click(); await focusInput(p); await sleep(300);
    await p.keyboard.type('Z', { delay: 30 });   // 커서 자리(누른 곳)에 한 글자 더한다
    const s2 = await waitSrv(async () => { const c = (await taskById(t, crlf.id, 'content'))?.content; return c && c.includes('Z') ? c : null; }, 8000);
    await D.closeDetail(p);
    if (v !== 'EditA2' || !s1.ok || !seen.ok || !s2.ok || /\r/.test(s2.value)) throw new Error(`칸 「${v}」, 서버 제목 ${s1.ok}, 두 번째 브라우저 ${seen.ok}, 본문 ${JSON.stringify(s2.value)}`);
    return `제목 EditA → EditA2: 닫기 전에 서버 title 바뀜(${s1.ms}ms), 두 번째 브라우저 목록 ${seen.ms}ms. 본문 a\\r\\nb\\rc 에 Z 를 더함 → 서버 ${JSON.stringify(s2.value)} (\\r 없음)`;
  }, p);

  // ---- A13 바뀔 때만 예약·닫을 때 저장·오프라인·갈아 끼우기 ------------------------------------------------------
  await check('A13', async () => {
    const out = [];
    const v0 = await ver(cur.id);
    await D.openDetailByRow(p, 'CursorB', { verify: true });
    const f = tb(p, '상세 제목');
    await f.click(); await focusInput(p); await sleep(300);
    for (const k of ['ArrowLeft', 'ArrowLeft', 'ArrowRight', 'Home', 'End']) { await p.keyboard.press(k); await sleep(120); }
    await sleep(3000);
    const v1 = await ver(cur.id);
    // 같은 값을 한 번에 다시 넣는다(전체 선택 → 같은 글 붙여 넣기). 한 글자씩 치면 중간 값이 달라 저장이 맞게 예약된다.
    await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.insertText('CursorB');
    await sleep(3000);
    const v2 = await ver(cur.id);
    await D.closeDetail(p);
    await sleep(2000);
    const v3 = await ver(cur.id);
    if (v1.version !== v0.version || v2.version !== v0.version || v3.version !== v0.version || v3.changed_at !== v0.changed_at) throw new Error(`커서·같은 값 뒤 version ${v0.version}→${v1.version}→${v2.version}→${v3.version}`);
    out.push(`커서만 옮김·같은 값 다시 넣음(전체 선택 + 같은 글 붙여 넣기)·닫기 → version ${v0.version} 그대로·changed_at 그대로`);
    await D.openDetailByRow(p, 'CloseC', { verify: true });
    await typeField(p, tb(p, '상세 제목'), 'CloseC2', { delay: 10 });
    await p.keyboard.press('Escape');
    const s = await waitSrv(async () => (await taskById(t, cls.id, 'title'))?.title === 'CloseC2', 6000);
    if (!s.ok) throw new Error('친 직후 닫았는데 서버 제목이 안 바뀜');
    out.push(`친 직후 Escape → 서버 CloseC2 (${s.ms}ms)`);
    await ctx.setOffline(true);
    await D.openDetailByRow(p, 'OffD', { verify: true });
    await typeField(p, tb(p, '상세 제목'), 'OffD2');
    await D.closeDetail(p);
    await sleep(1500);
    const mid = (await taskById(t, off.id, 'title'))?.title;
    await ctx.setOffline(false);
    const so = await waitSrv(async () => (await taskById(t, off.id, 'title'))?.title === 'OffD2');
    if (mid !== 'OffD' || !so.ok) throw new Error(`오프라인 동안 서버 ${mid}, 복구 뒤 ${so.ok}`);
    out.push(`오프라인에서 OffD → OffD2·닫기 → 복구 뒤 서버 OffD2 (${so.ms}ms)`);
    // C9 갈아 끼우기 (1400 패널)
    // 행 순서가 실행마다 달라 SwapB 가 창 밖이면 굴리기 전의 자리를 눌러 다른 할 일이 열린다. 휠로 굴리면 「친 직후」 가 아니게 되므로
    // 두 행을 맨 위에 두어 굴리지 않고 누른다(5B 합치기 3단계).
    await patch(t, 'tasks', `id=eq.${swA.id}`, { sort_order: -2e9 }); await patch(t, 'tasks', `id=eq.${swB.id}`, { sort_order: -2e9 + 1 });
    const { ctx: c3, p: q } = await newPage('a13-1400', { w: 1400, h: 900, state });
    await L.openLoggedIn(q, openFlutter);
    await until(async () => (await D.rowLocator(q, 'SwapA').count()) > 0, SYNC_WAIT);
    const yB = await until(async () => { const r = await D.rowLocator(q, 'SwapB').boundingBox(); return r && r.y + r.height < 900; }, SYNC_WAIT, 300);
    if (!yB.ok) throw new Error('SwapB 행이 창 안에 없음(준비)');
    await D.openDetailByRow(q, 'SwapA');
    await typeField(q, tb(q, '상세 제목'), 'SwapA2', { delay: 10 });
    await D.rowLocator(q, 'SwapB').click();
    await sleep(3500);
    const a = (await taskById(t, swA.id, 'title'))?.title, b = (await taskById(t, swB.id, 'title'))?.title;
    const shown = await fieldValue(q, '상세 제목').catch(() => null);
    await c3.close();
    if (a !== 'SwapA2' || b !== 'SwapB' || shown !== 'SwapB') throw new Error(`갈아 끼우기 뒤 서버 A ${a}, B ${b}, 패널 ${shown}`);
    out.push('1400 패널 SwapA 에 SwapA2 친 직후 SwapB 행 → 서버 A=SwapA2, B=SwapB 그대로, 패널 SwapB');
    return out.join(' / ');
  }, p);

  // ---- A27 오프라인·충돌 --------------------------------------------------------------------------------
  await check('A27', async () => {
    const out = [];
    const noticeSeen = { v: false };
    const watch = setInterval(async () => { if (await hasText(p, '다른 기기에서 바뀜').catch(() => false)) noticeSeen.v = true; }, 300);
    await ctx.setOffline(true);
    await D.openDetailByRow(p, 'OffCL', { verify: true });
    await btn(p, 'oc1 체크').click(); await sleep(600);
    await D.closeDetail(p);
    await D.openDetailByRow(p, 'OffP', { verify: true });
    await btnRx(p, /^우선순위/).click(); await sleep(600); await menuItem(p, '우선순위 중간').click(); await sleep(500);
    await btn(p, '태그 입력').click(); await sleep(500);
    await typeField(p, tb(p, '태그'), 'offtag', { delay: 30 }); await p.keyboard.press('Enter'); await sleep(600);
    await D.closeDetail(p);
    await D.openDetailByRow(p, 'OffSeq', { verify: true });
    await typeField(p, tb(p, '상세 제목'), 'OffSeq2');
    await btnRx(p, /^우선순위/).click(); await sleep(600); await menuItem(p, '우선순위 높음').click(); await sleep(500);
    await D.closeDetail(p);
    await ctx.setOffline(false);
    const a = await waitSrv(async () => { const its = await liveItems(t, offCL.id); const tk = await taskById(t, offCL.id, 'progress'); return its.find((x) => x.title === 'oc1')?.is_checked && tk.progress === 50; });
    const c = await waitSrv(async () => { const r = await taskById(t, offP.id, 'priority,tags'); return r.priority === 3 && JSON.stringify(r.tags) === '["offtag"]'; });
    if (!c.ok) info('A27', `OffP 서버 ${JSON.stringify(await taskById(t, offP.id, 'priority,tags,title,content'))}`);
    const sq = await waitSrv(async () => { const r = await taskById(t, offSeq.id, 'title,priority'); return r.title === 'OffSeq2' && r.priority === 5; });
    await sleep(2000);
    const n0 = noticeSeen.v;
    out.push(`오프라인 (b) 항목 체크 → 서버 is_checked·progress 50 ${a.ok}, (c) 우선순위 중간·태그 → 서버 ${c.ok}, 같은 행 제목→우선순위 연달아 → 서버 ${sq.ok}, 「다른 기기에서 바뀜」 ${n0 ? '보임' : '없음'}`);
    if (!a.ok || !c.ok || !sq.ok || n0) throw new Error(out.join(' / '));
    // U2: 다른 기기가 먼저 제목을 바꾼 뒤 상세에서 제목을 고침 → 내 값, 덮인 남의 글은 보관하고 안내한다
    // (00 §8.3, 2026-12-25 사람 결정. 전 기대는 「안내 없음」 — 5B 합치기 3단계에서 갱신)
    await ctx.setOffline(true);
    await patch(t, 'tasks', `id=eq.${u2.id}`, { title: 'U2server' });
    await D.openDetailByRow(p, 'U2task', { verify: true });
    await typeField(p, tb(p, '상세 제목'), 'U2mine');
    await D.closeDetail(p);
    noticeSeen.v = false;
    await ctx.setOffline(false);
    const u2r = await waitSrv(async () => (await taskById(t, u2.id, 'title'))?.title === 'U2mine');
    await sleep(2500);
    const u2n = noticeSeen.v;
    // U3: 서로 다른 필드 → 둘 다
    // U2 의 안내 줄이 남아 있으면 아래 U3·U1 의 안내를 가릴 수 없다 → 새로 고쳐 사라진 것을 확인하고 시작한다
    await L.openLoggedIn(p, openFlutter);
    if (!(await until(async () => !(await hasText(p, '다른 기기에서 바뀜')), 5000, 200)).ok) throw new Error(`${out.join(' / ')} / U3 준비: U2 의 안내가 새로 고침 뒤에도 남음`);
    await ctx.setOffline(true);
    await patch(t, 'tasks', `id=eq.${u3.id}`, { priority: 5 });
    await D.openDetailByRow(p, 'U3task', { verify: true });
    await typeField(p, tb(p, '상세 제목'), 'U3mine');
    await D.closeDetail(p);
    noticeSeen.v = false;
    await ctx.setOffline(false);
    const u3r = await waitSrv(async () => { const r = await taskById(t, u3.id, 'title,priority'); return r.title === 'U3mine' && r.priority === 5; });
    await sleep(2500);
    const u3n = noticeSeen.v;
    // U1: 우선순위를 양쪽이 바꿈 → 서버 값 + 안내
    await ctx.setOffline(true);
    await patch(t, 'tasks', `id=eq.${u1.id}`, { priority: 1 });
    await D.openDetailByRow(p, 'U1task', { verify: true });
    await btnRx(p, /^우선순위/).click(); await sleep(600); await menuItem(p, '우선순위 중간').click(); await sleep(500);
    await D.closeDetail(p);
    noticeSeen.v = false;
    await ctx.setOffline(false);
    const u1n = await until(async () => noticeSeen.v, SYNC_WAIT, 200);
    await sleep(1500);
    const u1p = (await taskById(t, u1.id, 'priority'))?.priority;
    clearInterval(watch);
    out.push(`U2 제목(자동 저장) → 서버 U2mine ${u2r.ok}·안내 ${u2n ? '있음' : '없음'} / U1 우선순위 → 서버 1 유지 ${u1p === 1}·안내 ${u1n.ok ? '있음' : '없음'} / U3 제목·우선순위 → 둘 다 ${u3r.ok}·안내 ${u3n ? '있음' : '없음'}`);
    if (!u2r.ok || !u2n || u1p !== 1 || !u1n.ok || !u3r.ok || u3n) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);

  // ---- A11 보관·휴지통 편집 막기 (1400 패널) -----------------------------------------------------------------
  {
    const { ctx: c4, p: q } = await newPage('a11-1400', { w: 1400, h: 900, state });
    await L.openLoggedIn(q, openFlutter);
    await check('A11', async () => {
      const out = [];
      const tryTitle = async (orig, msg) => {
        const f = tb(q, '상세 제목');
        await f.click(); await sleep(300); await q.keyboard.type('X', { delay: 30 });
        const ok = await waitToast(q, msg, 4000);
        await sleep(300);
        const v = await f.inputValue().catch(() => null);
        return { ok, v, toast: await toastNow(q) };
      };
      // 체크리스트 할 일(보관 목록): 제목·우선순위·항목 체크
      await goList(q, 'S4B1 보관');
      await D.openDetailByRow(q, 'ArcCL');
      await patch(t, 'lists', `id=eq.${arc.id}`, { is_closed: true });
      const pulled = await until(async () => (await SEL.row(q, 'S4B1 보관').count()) === 0, SYNC_WAIT);
      await sleep(1000);
      const stays = await detailCount(q);
      await shot(q, 'a11-archived-open');
      const r1 = await tryTitle('ArcCL', '보관된 목록의 작업은 편집할 수 없습니다.');
      await sleep(2200);
      await btnRx(q, /^우선순위/).click(); await sleep(700);
      if (await menuItem(q, '우선순위 중간').count()) await menuItem(q, '우선순위 중간').click();
      const r2 = await waitToast(q, '보관된 목록의 작업은 편집할 수 없습니다.', 4000);
      await sleep(2200);
      await btn(q, 'ai1 체크').click();
      const r3 = await waitToast(q, '보관된 목록의 작업은 편집할 수 없습니다.', 4000);
      await sleep(1500);
      const srv = await taskById(t, arcCL.id, 'title,priority');
      const it = (await itemsOf(t, arcCL.id))[0];
      const uiItem = await btn(q, 'ai1 체크').count();
      out.push(`보관(REST is_closed) 뒤 당겨옴 ${pulled.ok}(${pulled.ms}ms)·상세 남음 ${stays}, 제목 입력 → 토스트 ${r1.ok}·칸 「${r1.v}」, 우선순위 → ${r2}, 항목 체크 → ${r3}·화면 체크 안 됨 ${uiItem === 1}, 서버 제목 ${srv.title}·priority ${srv.priority}·항목 ${it.is_checked}`);
      const okA = pulled.ok && stays === 1 && r1.ok && r1.v === 'ArcCL' && r2 && r3 && srv.title === 'ArcCL' && srv.priority === 0 && !it.is_checked && uiItem === 1;
      await D.closeDetail(q).catch(() => {});
      // 노트: 보관을 풀었다가 노트를 연 채 다시 보관
      await patch(t, 'lists', `id=eq.${arc.id}`, { is_closed: false });
      await until(async () => (await SEL.row(q, 'S4B1 보관').count()) > 0 || (await SEL.menuOpen(q).count()) > 0, SYNC_WAIT);
      await sleep(1500);
      await goList(q, 'S4B1 보관');
      await D.openDetailByRow(q, 'ArcNote');
      await patch(t, 'lists', `id=eq.${arc.id}`, { is_closed: true });
      await until(async () => (await SEL.row(q, 'S4B1 보관').count()) === 0, SYNC_WAIT);
      await sleep(1000);
      const rn = await tryTitle('ArcNote', '보관된 목록의 메모는 편집할 수 없습니다.');
      out.push(`노트 → 「${rn.toast}」 칸 「${rn.v}」`);
      await D.closeDetail(q).catch(() => {});
      // 휴지통: 연 채 REST deleted_at
      await goList(q, '기본함');
      const trashRes = [];
      for (const [title, id, msg] of [['TrashT', trT.id, '휴지통의 작업은 편집할 수 없습니다.'], ['TrashN', trN.id, '휴지통의 노트는 편집할 수 없습니다.']]) {
        await D.openDetailByRow(q, title);
        await patch(t, 'tasks', `id=eq.${id}`, { deleted_at: new Date().toISOString() });
        const gone = await until(async () => (await D.rowLocator(q, title).count()) === 0, SYNC_WAIT);
        await sleep(800);
        const st = await detailCount(q);
        const r = await tryTitle(title, msg);
        const sv = (await taskById(t, id, 'title'))?.title;
        trashRes.push({ title, gone: gone.ok, st, ...r, sv });
        await D.closeDetail(q).catch(() => {});
        await sleep(500);
      }
      out.push(trashRes.map((x) => `${x.title} 휴지통 → 행 사라짐 ${x.gone}·상세 남음 ${x.st}·토스트 「${x.toast}」·칸 「${x.v}」·서버 ${x.sv}`).join(' / '));
      if (!okA || !rn.ok || rn.v !== 'ArcNote' || trashRes.some((x) => !x.ok || x.v !== x.title || x.sv !== x.title || x.st !== 1)) throw new Error(out.join(' / '));
      return out.join(' / ');
    }, q);
    await c4.close();
  }

  // ---- A16 입력 칸 일곱 (접근성 켬) ------------------------------------------------------------------------
  const a16 = [];
  for (const [w, h] of [[1280, 900], [411, 840]]) {
    const { ctx: c5, p: q } = await newPage(`a16-${w}`, { w, h, state });
    await L.openLoggedIn(q, openFlutter);
    try {
      await goList(q, '기본함');
      await until(async () => (await D.rowLocator(q, 'TypeT').count()) > 0 || (await D.rowLocator(q, 'ab12').count()) > 0, SYNC_WAIT);
      const rowName = (await D.rowLocator(q, 'TypeT').count()) ? 'TypeT' : 'ab12';
      await D.openDetailByRow(q, rowName);
      const fields = [
        ['상세 제목', null, null],
        ['상세 본문', null, null],
      ];
      for (const [name] of fields) {
        for (const delay of [15, 150, 400]) {
          const v = await typeField(q, tb(q, name), 'ab12', { delay });
          a16.push({ w, field: name, delay, v });
        }
      }
      await D.closeDetail(q);
      // 태그(입력 막대), 새 태그 이름(⋮ → 태그 창), 목록 검색(이동 창)
      await D.openDetailByRow(q, 'ab12');
      for (const delay of [15, 150, 400]) {
        if (!(await tb(q, '태그').count())) { await btn(q, '태그 입력').click(); await sleep(600); }
        const v = await typeField(q, tb(q, '태그'), 'ab12', { delay });
        a16.push({ w, field: '태그', delay, v });
        await q.keyboard.press('ControlOrMeta+A'); await q.keyboard.press('Backspace');
      }
      if (await tb(q, '태그').count()) { await btn(q, '태그 입력').click(); await sleep(500); }
      for (const delay of [15, 150, 400]) {
        await openMore(q); await menuItem(q, '태그').click(); await sleep(900);
        const v = await typeField(q, tb(q, '새 태그 이름'), 'ab12', { delay });
        a16.push({ w, field: '새 태그 이름', delay, v });
        await btn(q, '취소').click(); await sleep(600);
      }
      for (const delay of [15, 150, 400]) {
        await btnRx(q, /^목록 이동/).click(); await sleep(900);
        const v = await typeField(q, tb(q, '목록 검색'), 'ab12', { delay });
        a16.push({ w, field: '목록 검색', delay, v });
        await btn(q, '이동 닫기').click(); await sleep(600);
      }
      await D.closeDetail(q);
      // 항목 제목·항목 추가 (TypeCL)
      await D.openDetailByRow(q, 'TypeCL');
      for (const delay of [15, 150, 400]) {
        const v = await typeField(q, tb(q, '항목 제목'), 'ab12', { delay });
        a16.push({ w, field: '항목 제목', delay, v });
      }
      for (const delay of [15, 150, 400]) {
        const v = await typeField(q, tb(q, '항목 추가'), 'ab12', { delay });
        a16.push({ w, field: '항목 추가', delay, v });
        await q.keyboard.press('ControlOrMeta+A'); await q.keyboard.press('Backspace');
      }
      await D.closeDetail(q);
      const one = await D.rowLocator(q, 'ab12').count();
      await D.openDetailByRow(q, 'ab12');
      const titleBoxes = await q.getByRole('textbox', { name: '상세 제목', exact: true }).count();
      a16.push({ w, field: '상세 제목 textbox 개수', delay: 0, v: String(titleBoxes), want: '1' });
      void one;
      await D.closeDetail(q);
    } catch (e) {
      a16.push({ w, field: '진행', delay: 0, v: `중단: ${first(e)} → ${await shot(q, `fail-a16-${w}`)}`, want: '-' });
    }
    await c5.close();
  }
  const bad16 = a16.filter((x) => x.v !== (x.want ?? 'ab12'));
  writeFileSync(join(ART, `${PFX}-a16.json`), JSON.stringify(a16, null, 1));
  if (!bad16.length && a16.length >= 2 * 7 * 3) pass('A16', `(접근성 켬) 1280·411 × 일곱 칸 × 15·150·400ms 모두 「ab12」 (${a16.length}건), 상세 제목 textbox 하나`);
  else fail('A16', `(접근성 켬) 다름 ${bad16.length}/${a16.length}: ${bad16.slice(0, 6).map((x) => `${x.w} ${x.field} ${x.delay}ms 「${x.v}」`).join(' / ')} → artifacts/${PFX}-a16.json`);

  // ---- A30 세 폭 겹침·넘침 (화면은 직접 본다) ----------------------------------------------------------------------
  await check('A30', async () => {
    const out = [];
    for (const [w, h] of [[500, 900], [900, 900], [1400, 900]]) {
      const { ctx: c6, p: q } = await newPage(`a30-${w}`, { w, h, state });
      await L.openLoggedIn(q, openFlutter);
      await until(async () => (await D.rowLocator(q, 'L'.repeat(100)).count()) > 0, SYNC_WAIT);
      for (const title of ['L'.repeat(100), 'Many19']) {
        await D.openDetailByRow(q, title);
        await sleep(600);
        const sw = await q.evaluate(() => [document.documentElement.scrollWidth, window.innerWidth]);
        await shot(q, `a30-${w}-${title === 'Many19' ? 'many' : 'long'}`);
        if (title === 'Many19') { await q.mouse.move(w > 1200 ? w - 200 : w / 2, h - 200); await q.mouse.wheel(0, 2000); await sleep(800); await shot(q, `a30-${w}-many-scrolled`); }
        out.push(`${w} ${title.length > 10 ? '긴 제목' : 'Many19'}: 가로 넘침 ${sw[0] > sw[1] ? '있음' : '없음'}`);
        await D.closeDetail(q);
      }
      await c6.close();
    }
    if (out.some((x) => x.includes('있음'))) throw new Error(out.join(' / '));
    return out.join(' / ') + ` → artifacts/${PFX}-a30-*.png (겹침·잘림은 직접 판정)`;
  }, p);

  await c2.close();
  await ctx.close();
  // A28 이름표 대조
  const want28 = ['할 일 상세', '상세 제목', '상세 본문', '상세 더보기', '태그 입력', '체크리스트로 변환', '텍스트로 변환', '진행률 33%', '항목 추가', '이동', '이동 닫기', '목록 검색',
    '우선순위 높음', '우선순위 중간', '우선순위 낮음', '우선순위 없음', '상단 고정', '노트로 변환', '태그', '태그 추가', '새 태그 이름', '태그 선택 home', '태그 선택 important', '취소', '확인', '태그 important', '태그 후보 home'];
  const seen = [...names28.keys()];
  const miss28 = want28.filter((n) => !seen.some((s) => s === n || s.startsWith(n + '\n') || s === n));
  const pref = ['목록 이동 ', '우선순위 '].filter((pf) => !seen.some((s) => s.startsWith(pf)));
  writeFileSync(join(ART, `${PFX}-a28-names.json`), JSON.stringify(Object.fromEntries(names28), null, 1));
  if (!miss28.length && !pref.length) pass('A28', `(웹) 3장 이름 ${want28.length}개 + 「목록 이동 {목록}」·「우선순위 {단계}」 이 DOM 에 있음 (상세 완료·상세 완료 해제 는 3장 표 밖 이름 — 확인 필요)`);
  else fail('A28', `(웹) 없는 이름 ${miss28.join('·')} ${pref.join('·')} → artifacts/${PFX}-a28-names.json`);
  return { t, state };
}

// ---------------------------------------------------------------------------------------------------
// 계정 ②: A17 모드 변환·한도, A22 항목 한도, R15 pro
async function account2() {
  const acc = await signup('a2');
  const t = acc.token;
  const lim = await ins(t, 'lists', { name: 'Lim', sort_order: 1 });
  const lines = (n) => Array.from({ length: n }, (_, k) => `l${k + 1}`).join('\n');
  const t5 = await ins(t, 'tasks', { title: 'T5', list_id: lim.id, content: lines(5), sort_order: 1 });
  const t19 = await ins(t, 'tasks', { title: 'T19', list_id: lim.id, content: lines(19), sort_order: 2 });
  const t20 = await ins(t, 'tasks', { title: 'T20', list_id: lim.id, content: lines(20), sort_order: 3 });
  const c18 = await ins(t, 'tasks', { title: 'C18', list_id: lim.id, kind: 'checklist', sort_order: 4 });
  await ins(t, 'checklist_items', Array.from({ length: 18 }, (_, k) => ({ task_id: c18.id, title: `c${k + 1}`, sort_order: k + 1, is_checked: false })));
  const { ctx, p } = await newPage('a2', { h: 1800 });
  await L.login(p, acc.email, acc.password, openFlutter);
  await goList(p, 'Lim');
  await until(async () => (await D.rowLocator(p, 'C18').count()) > 0, SYNC_WAIT);
  const LIMIT_MSG = '죄송합니다. 하위 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 할일마다 최대 199개의 하위 할일을 추가하세요.';
  await check('A17', async () => {
    const out = [];
    await D.openDetailByRow(p, 'T5');
    await btn(p, '체크리스트로 변환').click(); await sleep(800);
    const dlg = await hasText(p, '검사 대상/항목');
    const s5 = await waitSrv(async () => { const r = await taskById(t, t5.id, 'kind,content'); const its = await liveItems(t, t5.id); return r.kind === 'checklist' && r.content === '' && its.length === 5 ? its.map((x) => x.title).join(',') : null; });
    out.push(`T5 → 대화상자 ${dlg ? '뜸' : '없음'}, 서버 kind=checklist·content ''·항목 ${s5.value}`);
    await btn(p, '텍스트로 변환').click(); await sleep(800);
    const back = await waitSrv(async () => { const r = await taskById(t, t5.id, 'kind,content'); const its = await liveItems(t, t5.id); return r.kind === 'text' && its.length === 0 ? r.content : null; });
    out.push(`체크리스트 → 텍스트 바로: kind=text·항목 삭제 표시·content ${JSON.stringify(back.value)}`);
    await D.closeDetail(p);
    await D.openDetailByRow(p, 'T19');
    await btn(p, '체크리스트로 변환').click();
    const s19 = await waitSrv(async () => { const r = await taskById(t, t19.id, 'kind,content'); return r.kind === 'checklist' && r.content === '' && (await liveItems(t, t19.id)).length === 19; });
    await D.closeDetail(p);
    await D.openDetailByRow(p, 'T20');
    await btn(p, '체크리스트로 변환').click();
    const toast20 = await waitToast(p, LIMIT_MSG, 5000);
    await sleep(2500);
    const r20 = await taskById(t, t20.id, 'kind,content');
    const i20 = (await itemsOf(t, t20.id)).length;
    const ui20 = await btn(p, '체크리스트로 변환').count();
    const body20 = await fieldValue(p, '상세 본문').catch(() => null);
    await D.closeDetail(p);
    out.push(`T19 → 항목 19 ${s19.ok}, T20 → 토스트 ${toast20}, 서버 kind ${r20.kind}·content 20줄 그대로 ${r20.content === lines(20)}·항목 ${i20}, 화면 모드 그대로 ${ui20 === 1}·본문 그대로 ${body20 === lines(20)}`);
    if (dlg || !s5.ok || back.value !== lines(5) || !s19.ok || !toast20 || r20.kind !== 'text' || r20.content !== lines(20) || i20 || ui20 !== 1 || body20 !== lines(20)) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);
  await check('A22', async () => {
    const out = [];
    await D.openDetailByRow(p, 'C18');
    const v19 = await typeField(p, tb(p, '항목 추가'), 's19', { delay: 20 }); await p.keyboard.press('Enter');
    const n19 = await waitSrv(async () => (await liveItems(t, c18.id)).length === 19);
    if (!n19.ok) info('A22', `s19 칸 값 「${v19}」, 서버 항목 ${(await liveItems(t, c18.id)).length}`);
    await sleep(800);
    await typeField(p, tb(p, '항목 추가'), 's20', { delay: 20 }); await p.keyboard.press('Enter');
    const toast = await waitToast(p, LIMIT_MSG, 5000);
    await sleep(2500);
    const n = (await liveItems(t, c18.id)).length;
    const ui = await p.getByRole('textbox', { name: '항목 제목', exact: true }).count();
    await D.closeDetail(p);
    out.push(`무료 C18 + s19 → 서버 19 ${n19.ok}, + s20 → 토스트 ${toast}·서버 ${n}행·화면 항목 칸 ${ui}`);
    if (!n19.ok || !toast || n !== 19 || ui !== 19) throw new Error(out.join(' / '));
    const pr = await rpc(t, 'set_plan', { p_new_plan: 'pro' });
    if (!pr.ok) throw new Error(`set_plan HTTP ${pr.status}`);
    await L.openLoggedIn(p, openFlutter); await sleep(2000);
    await goList(p, 'Lim');
    await D.openDetailByRow(p, 'C18');
    // Q257: 무료에서 막혀 칸에 남은 s20 은 새로 고친 앱이 스스로 더한다. 그것을 기다린 뒤 새 글자 s21 을 치고 제목으로 본다.
    const titles = async () => (await liveItems(t, c18.id)).map((x) => x.title).sort().join(',');
    const base = [...Array.from({ length: 18 }, (_, k) => `c${k + 1}`), 's19', 's20'];
    const n20 = await waitSrv(async () => (await titles()) === [...base].sort().join(','));
    await typeField(p, tb(p, '항목 추가'), 's21', { delay: 20 }); await p.keyboard.press('Enter');
    const n21 = await waitSrv(async () => (await titles()) === [...base, 's21'].sort().join(','));
    await sleep(2500);
    const got = await titles(), same = got === [...base, 's21'].sort().join(',');
    await D.closeDetail(p);
    await D.openDetailByRow(p, 'T20');
    await btn(p, '체크리스트로 변환').click();
    const t20p = await waitSrv(async () => { const r = await taskById(t, t20.id, 'kind'); return r.kind === 'checklist' && (await liveItems(t, t20.id)).length === 20; });
    await D.closeDetail(p);
    out.push(`R15 pro + 새로고침 → C18 남은 s20 이 저장돼 서버 20 ${n20.ok}, 새로 친 s21 까지 제목 하나씩 21 ${n21.ok && same}${same ? '' : ` (서버 ${got.split(',').length}: ${got})`}, T20(20줄) → 체크리스트 20 ${t20p.ok} (A17 Pro)`);
    if (!n20.ok || !n21.ok || !same || !t20p.ok) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);
  await ctx.close();
}

// ---------------------------------------------------------------------------------------------------
// 계정 ③: A25 이동·한도
async function account3() {
  const acc = await signup('a3');
  const t = acc.token;
  const A = await ins(t, 'lists', { name: 'LA', sort_order: 1 });
  const B98 = await ins(t, 'lists', { name: 'LB98', sort_order: 2 });
  const B97 = await ins(t, 'lists', { name: 'LB97', sort_order: 3 });
  const Dl = await ins(t, 'lists', { name: 'LD', sort_order: 4 });
  const C = await ins(t, 'lists', { name: 'LC', sort_order: 5 });
  const g = await ins(t, 'list_groups', { name: 'FG', sort_order: 6 });
  const FL = await ins(t, 'lists', { name: 'LF', group_id: g.id, sort_order: 7 });
  await ins(t, 'tasks', Array.from({ length: 98 }, (_, k) => ({ title: `b98-${k}`, list_id: B98.id, sort_order: k })));
  await ins(t, 'tasks', Array.from({ length: 97 }, (_, k) => ({ title: `b97-${k}`, list_id: B97.id, sort_order: k })));
  await patch(t, 'lists', `id=eq.${C.id}`, { is_closed: true });
  const X = await ins(t, 'tasks', { title: 'MoveX', list_id: A.id, sort_order: 1 });
  const Z = await ins(t, 'tasks', { title: 'MoveZ', list_id: A.id, sort_order: 2 });
  const Y = await ins(t, 'tasks', { title: 'MoveY', list_id: A.id, parent_id: Z.id, sort_order: 3 });
  const { ctx, p } = await newPage('a3');
  await L.login(p, acc.email, acc.password, openFlutter);
  await goList(p, 'LA');
  await until(async () => (await D.rowLocator(p, 'MoveX').count()) > 0, SYNC_WAIT);
  const MSG = '죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 999개의 할 일을 추가하세요.';
  const listOf = async (id) => (await taskById(t, id, 'list_id'))?.list_id;
  const move = async (title, target) => {
    await D.openDetailByRow(p, title);
    await btnRx(p, /^목록 이동/).click(); await sleep(900);
    await btn(p, `목록 ${target}`).click(); await sleep(300);
  };
  await check('A25', async () => {
    const out = [];
    await D.openDetailByRow(p, 'MoveX');
    await btnRx(p, /^목록 이동/).click(); await sleep(900);
    const rows = await p.evaluate(() => [...document.querySelectorAll('flt-semantics[role="button"]')].map((n) => ({ t: (n.getAttribute('aria-label') || n.innerText || '').trim(), cur: n.getAttribute('aria-current'), dis: n.getAttribute('aria-disabled'), x: Math.round(n.getBoundingClientRect().x) })).filter((x) => x.t.startsWith('목록 ') && x.t !== '목록 옵션' && x.t !== '목록 검색' && !x.t.startsWith('목록 이동')));
    const cur = rows.find((x) => x.t === '목록 LA');
    const has = (n) => rows.some((x) => x.t === `목록 ${n}`);
    await btn(p, '목록 LA').click({ force: true }); await sleep(800);
    const stillOpen = await btn(p, '이동 닫기').count();
    const indent = (rows.find((x) => x.t === '목록 LF')?.x ?? 0) - (rows.find((x) => x.t === '목록 LD')?.x ?? 0);
    await shot(p, 'a25-move-dialog');
    out.push(`이동 창: ${rows.map((x) => x.t.slice(3)).join('·')} / LA aria-current ${cur?.cur}·disabled ${cur?.dis}, 눌러도 창 그대로 ${stillOpen === 1}, 보관 LC 없음 ${!has('LC')}, 폴더 아래 LF 들여쓰기 ${indent}px`);
    if (!cur || cur.cur !== 'true' || cur.dis !== 'true' || stillOpen !== 1 || has('LC') || !has('LF') || !has('LB98') || !has('기본함')) throw new Error(out.join(' / '));
    await btn(p, '이동 닫기').click(); await sleep(600);
    await D.closeDetail(p);
    await move('MoveZ', 'LB97');
    const tz = await waitToast(p, MSG, 5000);
    await sleep(2500);
    const z1 = await listOf(Z.id), y1 = await listOf(Y.id);
    await D.closeDetail(p).catch(() => {});
    out.push(`Z(+Y) → LB97(97+2) 토스트 ${tz}, 서버 Z ${z1 === A.id ? 'LA' : z1}·Y ${y1 === A.id ? 'LA' : y1}`);
    await move('MoveZ', 'LD');
    const zd = await waitSrv(async () => (await listOf(Z.id)) === Dl.id && (await listOf(Y.id)) === Dl.id);
    await sleep(800);
    await D.closeDetail(p).catch(() => {});
    const goneA = await until(async () => (await D.rowLocator(p, 'MoveZ').count()) === 0, 5000);
    await goList(p, 'LD');
    const inD = await until(async () => (await D.rowLocator(p, 'MoveZ').count()) > 0, 8000);
    out.push(`Z → LD: 서버 Z·Y 둘 다 LD ${zd.ok}, LA 에서 사라짐 ${goneA.ok}, LD 에 보임 ${inD.ok}`);
    await goList(p, 'LA');
    await move('MoveX', 'LF');
    const xf = await waitSrv(async () => (await listOf(X.id)) === FL.id);
    await D.closeDetail(p).catch(() => {});
    await goList(p, 'LF');
    await move('MoveX', 'LB98');
    const tx = await waitToast(p, MSG, 5000);
    await sleep(2500);
    const x1 = await listOf(X.id);
    await D.closeDetail(p).catch(() => {});
    await move('MoveX', 'LB97');
    const x2 = await waitSrv(async () => (await listOf(X.id)) === B97.id);
    await D.closeDetail(p).catch(() => {});
    out.push(`X → LF(폴더 아래) ${xf.ok}, X → LB98(98+1) 토스트 ${tx}·서버 그대로 LF ${x1 === FL.id}, X → LB97(97+1) ${x2.ok}`);
    if (!tz || z1 !== A.id || y1 !== A.id || !zd.ok || !goneA.ok || !inD.ok || !xf.ok || !tx || x1 !== FL.id || !x2.ok) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);
  await ctx.close();
}

// ---------------------------------------------------------------------------------------------------
// 계정 ④: A20 항목·진행률, A21 마지막 항목 완료·되돌리기, A26 고정
async function account4() {
  const acc = await signup('a4');
  const t = acc.token;
  const l = await ins(t, 'lists', { name: 'CK', sort_order: 1 });
  const K3 = await ins(t, 'tasks', { title: 'K3', list_id: l.id, kind: 'checklist', sort_order: 1 });
  const K2 = await ins(t, 'tasks', { title: 'K2', list_id: l.id, kind: 'checklist', sort_order: 2 });
  await ins(t, 'checklist_items', [{ task_id: K2.id, title: 'ka', sort_order: 1, is_checked: false }, { task_id: K2.id, title: 'kb', sort_order: 2, is_checked: false }]);
  const K2b = await ins(t, 'tasks', { title: 'K2b', list_id: l.id, kind: 'checklist', sort_order: 3 });
  await ins(t, 'checklist_items', [{ task_id: K2b.id, title: 'kc', sort_order: 1, is_checked: false }]);
  await ins(t, 'tasks', { title: 'K2bChild', list_id: l.id, parent_id: K2b.id, sort_order: 4 });
  const Kr = await ins(t, 'tasks', { title: 'Krep', list_id: l.id, kind: 'checklist', repeat_rule: 'FREQ=DAILY', start_local: localTs(dayOf(0)), is_all_day: true, sort_order: 5 });
  await ins(t, 'checklist_items', [{ task_id: Kr.id, title: 'kr', sort_order: 1, is_checked: false }]);
  const P = await ins(t, 'tasks', { title: 'PinP', list_id: l.id, sort_order: 6 });
  const P1 = await ins(t, 'tasks', { title: 'PinP1', list_id: l.id, parent_id: P.id, sort_order: 7 });
  const P2 = await ins(t, 'tasks', { title: 'PinP2', list_id: l.id, parent_id: P.id, sort_order: 8 });
  const P1a = await ins(t, 'tasks', { title: 'PinP1a', list_id: l.id, parent_id: P1.id, sort_order: 9 });
  const { ctx, p } = await newPage('a4', { h: 1800 });
  await L.login(p, acc.email, acc.password, openFlutter);
  const state = await ctx.storageState();
  await goList(p, 'CK');
  await until(async () => (await D.rowLocator(p, 'K3').count()) > 0, SYNC_WAIT);
  const itemOrder = async (q) => q.evaluate(() => [...document.querySelectorAll('flt-semantics[role="button"]')].map((n) => ({ t: (n.innerText || n.getAttribute('aria-label') || '').trim(), y: n.getBoundingClientRect().y }))
    .filter((x) => / 체크( 해제)?$/.test(x.t)).sort((a, b) => a.y - b.y).map((x) => x.t));
  await check('A20', async () => {
    const out = [];
    await D.openDetailByRow(p, 'K3');
    for (const nm of ['one', 'two', 'three']) { await typeField(p, tb(p, '항목 추가'), nm, { delay: 20 }); await p.keyboard.press('Enter'); await sleep(700); }
    const three = await waitSrv(async () => { const its = await liveItems(t, K3.id); return its.length === 3 ? its.map((x) => x.title).join(',') : null; });
    const sortBefore = (await liveItems(t, K3.id)).map((x) => `${x.title}:${x.sort_order}`).join(',');
    await btn(p, 'two 체크').click();
    const srv = await waitSrv(async () => { const tk = await taskById(t, K3.id, 'progress'); const it = (await liveItems(t, K3.id)).find((x) => x.title === 'two'); return tk.progress === 33 && it.is_checked && it.completed_at ? it.completed_at : null; });
    await sleep(800);
    const ui33 = await hasText(p, '진행률 33%');
    const ord = await itemOrder(p);
    // 연한 글자: two 칸 글자 색이 one 보다 밝다
    // 글자의 가장 진한 값: 체크 상자 단추(「{제목} 체크」·「… 체크 해제」) 오른쪽 글자 자리(60px)를 잘라 잰다.
    const lum = async (cbName) => { const b = await btn(p, cbName).boundingBox(); if (!b) return null; const buf = await p.screenshot({ clip: { x: b.x + b.width + 4, y: b.y + 4, width: 60, height: b.height - 8 } }); return p.evaluate(async (b64) => { const img = new Image(); img.src = 'data:image/png;base64,' + b64; await img.decode(); const c = document.createElement('canvas'); c.width = img.width; c.height = img.height; const x = c.getContext('2d'); x.drawImage(img, 0, 0); const d = x.getImageData(0, 0, c.width, c.height).data; let m = 255; for (let i = 0; i < d.length; i += 4) m = Math.min(m, (d[i] + d[i + 1] + d[i + 2]) / 3); return Math.round(m); }, buf.toString('base64')); };
    const lOne = await lum('one 체크'), lTwo = await lum('two 체크 해제');
    await shot(p, 'a20-checked');
    // 두 번째 브라우저
    const { ctx: c2, p: q } = await newPage('a20-second', { state, h: 1800 });
    await L.openLoggedIn(q, openFlutter);
    await goList(q, 'CK');
    await D.openDetailByRow(q, 'K3');
    const q33 = await until(async () => hasText(q, '진행률 33%'), SYNC_WAIT);
    const qOrd = await itemOrder(q);
    await c2.close();
    await btn(p, 'two 체크 해제').click();
    const un = await waitSrv(async () => { const it = (await liveItems(t, K3.id)).find((x) => x.title === 'two'); return !it.is_checked && !it.completed_at; });
    await sleep(1200);
    const ord2 = await itemOrder(p);
    const sortAfter = (await liveItems(t, K3.id)).map((x) => `${x.title}:${x.sort_order}`).join(',');
    await D.closeDetail(p);
    out.push(`항목 3개(Enter 연속) 서버 ${three.value}, two 체크 → 서버 progress 33·completed_at 있음 ${srv.ok}, 화면 「진행률 33%」 ${ui33}, 순서 ${ord.join('·')}, 글자 가장 진한 값 one ${lOne}·two ${lTwo}, 두 번째 브라우저 33% ${q33.ok}·순서 ${qOrd.join('·')}, 해제 → completed_at 지움 ${un.ok}·순서 ${ord2.join('·')}, sort_order 그대로 ${sortBefore === sortAfter}`);
    if (three.value !== 'one,two,three' || !srv.ok || !ui33 || ord.join() !== 'one 체크,three 체크,two 체크 해제' || !(lTwo > lOne + 40) || !q33.ok || qOrd.join() !== ord.join() || !un.ok || ord2.join() !== 'one 체크,two 체크,three 체크' || sortBefore !== sortAfter) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);
  await check('A21', async () => {
    const out = [];
    await D.openDetailByRow(p, 'K2');
    await btn(p, 'ka 체크').click(); await sleep(800);
    await btn(p, 'kb 체크').click();
    const done = await waitSrv(async () => (await taskById(t, K2.id, 'status,progress'))?.status === 'completed');
    await sleep(800);
    await btn(p, 'kb 체크 해제').click();
    const open = await waitSrv(async () => (await taskById(t, K2.id, 'status'))?.status === 'open');
    await D.closeDetail(p);
    out.push(`K2 두 항목 체크 → 서버 completed ${done.ok}, 하나 해제 → open ${open.ok}`);
    await D.openDetailByRow(p, 'K2b');
    await btn(p, 'kc 체크').click(); await sleep(3000);
    const k2b = await taskById(t, K2b.id, 'status,progress');
    await D.closeDetail(p);
    await D.openDetailByRow(p, 'Krep');
    await btn(p, 'kr 체크').click(); await sleep(3000);
    const kr = await taskById(t, Kr.id, 'status,progress');
    await D.closeDetail(p);
    out.push(`K2b(미완료 하위) 마지막 항목 → ${k2b.status}·progress ${k2b.progress}, Krep(반복) → ${kr.status}·progress ${kr.progress}`);
    if (!done.ok || !open.ok || k2b.status !== 'open' || k2b.progress !== 100 || kr.status !== 'open') throw new Error(out.join(' / '));
    return out.join(' / ') + ' (420ms 는 위젯 테스트 checklist_ui_test·checklist_uncheck_test)';
  }, p);
  await check('A26', async () => {
    const ids = [P.id, P1.id, P2.id, P1a.id];
    const pins = async () => ((await rest(t, `tasks?select=id,pinned_at&id=in.(${ids.join(',')})`)).json ?? []).map((x) => x.pinned_at);
    await D.openDetailByRow(p, 'PinP');
    await openMore(p); await menuItem(p, '상단 고정').click();
    const t1 = await waitToast(p, '상단 고정됨', 4000);
    const on = await waitSrv(async () => (await pins()).every((x) => x));
    await openMore(p);
    const items = await p.getByRole('menuitem').evaluateAll((ns) => ns.map((n) => n.getAttribute('aria-label') || n.innerText));
    await menuItem(p, '상단 고정 해제').click();
    const t2 = await waitToast(p, '상단 고정 해제', 4000);
    const off = await waitSrv(async () => (await pins()).every((x) => !x));
    await D.closeDetail(p);
    if (!t1 || !on.ok || !items.includes('상단 고정 해제') || !t2 || !off.ok) throw new Error(`고정 토스트 ${t1}·4개 pinned ${on.ok}, 메뉴 ${items.join('·')}, 해제 토스트 ${t2}·4개 null ${off.ok}`);
    return `PinP ⋮ 상단 고정 → 「상단 고정됨」, 부모·하위 2·손자 pinned_at 모두 있음, ⋮ = ${items.join('·')}, 상단 고정 해제 → 「상단 고정 해제」, 넷 모두 null (Q112)`;
  }, p);
  await ctx.close();
}

// ---------------------------------------------------------------------------------------------------
try {
  if (!FULL) {
    await basic();
  } else {
    for (const [k, fn] of [['1', account1], ['2', account2], ['3', account3], ['4', account4]]) {
      if (!ONLY.includes(k)) continue;
      try { await fn(); } catch (e) { fail(`ACC${k}`, `계정 ${k} 진행 중단: ${first(e)}`); }
    }
  }
} catch (e) {
  fail('RUN', `진행 실패: ${first(e)}`);
}
if (D.rowScrollLog.length) {
  writeFileSync(join(ART, `${PFX}-rowscroll.json`), JSON.stringify(D.rowScrollLog, null, 1));
  info('ROWSCROLL', `화면 밖이라 접근성 트리에 없던 행 ${D.rowScrollLog.length}건을 굴려 찾음: ${D.rowScrollLog.map((r) => `${r.title}(${r.vp.width}×${r.vp.height}, ${r.found ? `${r.found.dir} ${r.found.steps}번` : '못 찾음'})`).join(', ')} → artifacts/${PFX}-rowscroll.json`);
}
if (pageErrors.length) {
  writeFileSync(join(ART, `${PFX}-pageerrors.txt`), pageErrors.join('\n\n'));
  fail('PE', `페이지 예외 ${pageErrors.length}건 → artifacts/${PFX}-pageerrors.txt`);
} else pass('A4', '페이지 예외 0');
await browser.close();
process.exit(failed ? 1 : 0);
