// 스프린트 4A-2 웹 E2E 검사 (평가자 작성). 계약 harness/contracts/sprint-4A-2.md 4장의 자동 기준 가운데 웹 화면·REST 로 판정하는 것.
//
// 기본 실행(run-all.sh): 새 계정 없이 A61(웹 포커스: 없는 이메일 → 가입 화면, TEST_EMAIL → 비밀번호 화면)과 A4.
// SPRINT4A2_FULL=1: 계약 5장의 새 계정 ①~④ 로 A27~A54·A63·A64 와 6장 원본 비교용 화면 찍기, N2 확인용 다음 7일 화면.
//   SPRINT4A2_ONLY=1,2,3,4 처럼 주면 그 계정 묶음만 돈다(다시 잴 때 새 계정 수를 줄이려고).
// - 서버 확인은 anon 키 + 사용자 토큰만. service role 키를 쓰지 않는다. 계정 값·토큰·비밀번호는 출력하지 않는다(5장).
// - 입력 칸은 클릭 뒤 포커스가 INPUT 으로 간 것을 확인하고 키보드로 친다(`fill` 은 Flutter 컨트롤러에 반영되지 않는다).
// 출력: 기준 하나당 `PASS|FAIL|INFO <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.

import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D4B from './sprint-4B-1-lib.mjs';   // 4B-1 이전(Q101). 이름 D 는 아래 날짜 도우미가 쓴다

const { sleep, until, first, btn, SEL, nodes, menuRows, dayOf, localTs, md, WEEK, ART, APP_URL, LOAD_LIMIT, STEP_LIMIT, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { rest, ins, patch, rpc } = R;
const FULL = process.env.SPRINT4A2_FULL === '1';
const optPos = [];
const ONLY = (process.env.SPRINT4A2_ONLY ?? '1,2,3,4').split(',');

let failed = 0;
const pageErrors = [];
const pass = (id, msg) => console.log(`PASS ${id} ${msg}`);
const fail = (id, msg) => { failed++; console.log(`FAIL ${id} ${msg}`); };
const info = (id, msg) => console.log(`INFO ${id} ${msg}`);
process.on('unhandledRejection', (e) => fail('A4', `처리되지 않은 거절: ${first(e)}`));
async function shot(page, name) {
  await page.screenshot({ path: join(ART, `sprint-4A-2-${name}.png`) }).catch(() => {});
  return `harness/checks/artifacts/sprint-4A-2-${name}.png`;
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
  page.setDefaultTimeout(STEP_LIMIT);
}
const browser = await chromium.launch();
async function newPage(tag, { w = 1280, h = 900, state, dpr } = {}) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h }, ...(dpr ? { deviceScaleFactor: dpr } : {}), ...(state ? { storageState: state } : {}) });
  const p = await ctx.newPage();
  track(p, tag);
  return { ctx, p };
}

// ---- 목록 화면 읽기 ----------------------------------------------------------------------------------
// 행 = 「{제목} 열기」 단추(행 제목 영역)가 있는 줄 — 4B-1 이전(Q101): 4A-2 때는 「{제목} 수정」 단추로 찾았다.
// 날짜 글자 = 같은 줄의 잎 노드 가운데 날짜 꼴(제목 영역 오른쪽). 체크 상자 = 「{제목} 완료」·「{제목} 완료 해제」.
// 5A 를 합친 뒤 갱신(spec §5.11.2 「행 날짜」, sprint-5A-wire 차2 2026-12-25 사람 결정): 오늘의 시각 있는 할 일은 「오늘」 대신 「오후 4:00」 꼴이다.
const DATE_RX = /^(오늘|내일|\d{1,2}월 \d{1,2}일|(오전|오후) (1[0-2]|[1-9]):[0-5]\d)$/;
async function screenRows(page) {
  return page.evaluate((rxText) => {
    const dateRx = new RegExp(rxText);
    const vis = [];
    for (const n of document.querySelectorAll('flt-semantics')) {
      const r = n.getBoundingClientRect();
      if (!r.width || !r.height) continue;
      vis.push({ n, r, role: n.getAttribute('role') || '', label: n.getAttribute('aria-label') || '', all: (n.innerText || '').trim(), leaf: !n.querySelector('flt-semantics') });
    }
    const rows = [];
    for (const v of vis) {
      if (v.role !== 'button' || !/ 열기$/.test(v.label)) continue;
      const title = v.label.replace(/ 열기$/, '');
      if (title === '제목') continue;
      const y0 = v.r.y - 14, y1 = v.r.y + v.r.height + 14;
      const same = vis.filter((o) => o.r.y >= y0 && o.r.y < y1);
      const date = same.find((o) => o.leaf && dateRx.test(o.all) && o.r.x > v.r.x);
      const cb = same.find((o) => o.role === 'checkbox' && (o.label === `${title} 완료` || o.label === `${title} 완료 해제`));
      rows.push({ title, y: Math.round(v.r.y), x: Math.round(v.r.x), date: date ? date.all : null,
        cb: cb ? { label: cb.label, disabled: cb.n.getAttribute('aria-disabled'), checked: cb.n.getAttribute('aria-checked') } : null });
    }
    rows.sort((a, b) => a.y - b.y);
    return rows;
  }, DATE_RX.source);
}
// 묶음 머리글 = 「{머리글} 접기/펼치기」 단추 가운데 행 제목이 아닌 것. 개수 = 같은 높이의 숫자 잎.
async function headers(page) {
  return page.evaluate(() => {
    const vis = [];
    for (const n of document.querySelectorAll('flt-semantics')) {
      const r = n.getBoundingClientRect();
      if (!r.width || !r.height) continue;
      vis.push({ n, r, role: n.getAttribute('role') || '', label: n.getAttribute('aria-label') || '', all: (n.innerText || '').trim(), leaf: !n.querySelector('flt-semantics') });
    }
    const titles = new Set(vis.filter((v) => v.role === 'button' && / 열기$/.test(v.label)).map((v) => v.label.replace(/ 열기$/, '')));
    const out = [];
    for (const v of vis) {
      if (v.role !== 'button') continue;
      const m = v.all.match(/^(.*) (접기|펼치기)$/);
      if (!m || titles.has(m[1]) || m[1] === '완료됨') continue;
      const cnt = vis.find((o) => o.leaf && /^\d+$/.test(o.all) && Math.abs(o.r.y - v.r.y) < 20);
      out.push({ name: m[1], state: m[2], count: cnt ? Number(cnt.all) : null, y: Math.round(v.r.y) });
    }
    out.sort((a, b) => a.y - b.y);
    return out;
  });
}
const titlesOf = (rows) => rows.map((r) => r.title);
const textCount = (page, t) => page.getByText(t, { exact: true }).count();
async function waitRows(page, pred, limit = SYNC_WAIT) {
  return until(async () => { const r = await screenRows(page); return pred(r) ? r : null; }, limit, 250);
}
async function goList(page, name) {
  const menuVisible = (await SEL.row(page, name).count()) > 0;
  if (!menuVisible && (await SEL.menuOpen(page).count()) > 0) { await SEL.menuOpen(page).click(); await sleep(700); }
  await until(async () => (await SEL.row(page, name).count()) > 0, SYNC_WAIT);
  await SEL.row(page, name).first().click();
  await sleep(1200);
}
async function openSortSheet(page) {
  await btn(page, '목록 옵션').click();
  await btn(page, '그룹 및 정렬').or(page.getByRole('menuitem', { name: '그룹 및 정렬' })).first().click();
  await until(async () => (await page.getByRole('button', { name: /^정렬 / }).count()) > 0, 5000);
  await sleep(500);
}
async function closeSheet(page) {
  await page.keyboard.press('Escape');
  await until(async () => (await page.getByRole('button', { name: /^정렬 / }).count()) === 0, 5000);
  await sleep(600);
}
async function chips(page) {
  return page.evaluate(() => [...document.querySelectorAll('flt-semantics[role="button"]')]
    .map((n) => ({ all: (n.innerText || '').trim(), label: n.getAttribute('aria-label') || '', selected: n.getAttribute('aria-selected'), checked: n.getAttribute('aria-checked'), value: n.getAttribute('aria-valuetext') || n.getAttribute('aria-description') || '' }))
    .filter((c) => /^(정렬|그룹) /.test(c.all)));
}
const chipSel = (c) => c.selected === 'true' || c.checked === 'true';
const escRx = (x) => x.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
async function tapChip(page, name) {
  // 고른 방향 칩은 이름 뒤에 값(오름차순·내림차순)이 붙을 수 있다
  await page.getByRole('button', { name: new RegExp('^' + escRx(name) + '( (오름차순|내림차순))?$') }).first().click();
  await sleep(900);
}
async function settings(token) {
  return (await rest(token, 'user_settings?select=id,data,version')).json[0];
}
async function setVisible(token, extra = {}) {
  const st = await settings(token);
  await patch(token, 'user_settings', `id=eq.${st.id}`, { data: { ...st.data, smartListVisibility: { all: 'show', today: 'show', tomorrow: 'show', week: 'show' }, ...extra } });
}
const listRow = async (token, name) => (await rest(token, `lists?select=*&name=eq.${encodeURIComponent(name)}`)).json?.[0];
const taskRow = async (token, title) => (await rest(token, `tasks?select=*&title=eq.${encodeURIComponent(title)}`)).json?.[0];
async function quickAdd(page, text) {
  if ((await SEL.quickAdd(page).count()) === 0) await SEL.quickAddOpen(page).click();
  await L.typeIntoAny(page, SEL.newItemInput(page), text);
  await SEL.addButton(page).click();
  await until(async () => (await SEL.newItemInput(page).inputValue().catch(() => '')) === '', STEP_LIMIT, 100);
  await page.keyboard.press('Escape');
  await SEL.quickAdd(page).waitFor({ state: 'detached', timeout: STEP_LIMIT }).catch(() => {});
}
async function longPress(page, locator, ms = 800) {
  const b = await locator.first().boundingBox();
  if (!b) throw new Error('누를 곳의 상자가 없음');
  await page.mouse.move(b.x + b.width / 2, b.y + b.height / 2);
  await page.mouse.down();
  await sleep(ms);
  await page.mouse.up();
  await sleep(700);
}
async function rowMenu(page, name, { right = true } = {}) {
  const row = SEL.row(page, name).first();
  if (right) await row.click({ button: 'right' }); else await longPress(page, row);
  await sleep(700);
}
async function waitScreen(page, name, limit = 8000) {
  const r = await until(async () => (await nodes(page)).some((n) => n.label === name || n.all === name || n.all.startsWith(name + '\n')), limit, 150);
  if (!r.ok) throw new Error(`「${name}」 화면이 안 열림`);
  await sleep(400);
}
async function ensureDrawer(page) {
  if ((await SEL.menuAdd(page).count()) === 0 && (await SEL.menuOpen(page).count()) > 0) { await SEL.menuOpen(page).click(); await sleep(800); }
}
const nameField = (page) => page.getByRole('textbox', { name: '이름', exact: true }).or(page.getByRole('textbox')).first();
const btnStart = (page, name) => page.getByRole('button', { name: new RegExp('^' + escRx(name)) }).first();
// 이름 붙은 줄(「동기화 오류」·「동기화 안내」 등) 안의 글자는 이름과 한 덩어리로 나온다 — 포함 여부로 본다
const hasText = (page, t) => page.evaluate((t) => [...document.querySelectorAll('flt-semantics')].some((n) => { const r = n.getBoundingClientRect(); return r.width && r.height && (n.innerText || '').includes(t); }), t);
const menuItem = (page, name) => page.getByRole('menuitem', { name, exact: true }).or(btn(page, name)).first();

// =========================== 기본 실행: A61 웹 포커스 (계정 만들지 않음) =========================================
async function focusInfo(page) {
  return page.evaluate(() => { const a = document.activeElement; return { tag: a?.tagName, label: a?.getAttribute('aria-label') ?? '' }; });
}
await check('A61', async () => {
  const { ctx, p } = await newPage('focus', { w: 411, h: 840 });
  const res = [];
  const probeType = async (what) => {
    const f = await focusInfo(p);
    await p.keyboard.type('zq', { delay: 30 });
    await sleep(300);
    const v = await p.evaluate(() => document.activeElement?.value ?? null);
    await p.keyboard.press('Backspace'); await p.keyboard.press('Backspace');
    res.push(`${what}: ${f.tag}${f.label ? '(' + f.label + ')' : ''} 값 ${v === null ? '없음' : JSON.stringify(v.slice(-2))}`);
    return f.tag === 'INPUT' && v !== null && v.endsWith('zq');
  };
  const nonexist = `nobody-${Date.now()}@example.com`;
  await openFlutter(p, APP_URL, { limitMs: LOAD_LIMIT });
  await SEL.emailStart(p).waitFor({ timeout: LOAD_LIMIT });
  await SEL.emailStart(p).click();
  await L.typeIntoAny(p, SEL.email(p), nonexist);
  await p.keyboard.press('Enter');                       // (가) Enter
  await p.getByRole('group', { name: '가입 비밀번호', exact: true }).waitFor({ timeout: STEP_LIMIT });
  await sleep(800);
  const a = await probeType('(가) Enter → 가입');
  await btn(p, '뒤로').click();                            // (라) ←
  await SEL.email(p).waitFor({ timeout: STEP_LIMIT });
  await sleep(800);
  const d = await probeType('(라) ← → 이메일');
  await SEL.next(p).click();                              // (나) 「다음」 클릭
  await p.getByRole('group', { name: '가입 비밀번호', exact: true }).waitFor({ timeout: STEP_LIMIT });
  await sleep(800);
  const b = await probeType('(나) 다음 → 가입');
  await btn(p, '뒤로').click();
  await SEL.email(p).waitFor({ timeout: STEP_LIMIT });
  await L.typeIntoAny(p, SEL.email(p), E.email);
  await SEL.next(p).click();                              // (다) 있는 이메일 → 비밀번호
  await SEL.password(p).waitFor({ timeout: STEP_LIMIT });
  await sleep(800);
  const c = await probeType('(다) 다음 → 비밀번호');
  await shot(p, 'a61-password');
  await ctx.close();
  if (!(a && b && c && d)) throw new Error(res.join(' / '));
  return `클릭 없이 포커스가 INPUT 이고 친 글자가 칸에 들어감 — ${res.join(' / ')}`;
});

// =========================== FULL ======================================================================
if (FULL) {
  if (ONLY.includes('3')) await account3().catch((e) => fail('A35', `계정 ③ 묶음이 멈춤: ${first(e)}`));
  if (ONLY.includes('1')) await account1().catch((e) => fail('A27', `계정 ① 묶음이 멈춤: ${first(e)}`));
  if (ONLY.includes('2')) await account2().catch((e) => fail('A28', `계정 ② 묶음이 멈춤: ${first(e)}`));
  if (ONLY.includes('4')) await account4().catch((e) => fail('A28b', `계정 ④ 묶음이 멈춤: ${first(e)}`));
  if (ONLY.includes('shots')) {
    const acc = await R.signup('shots');
    await setVisible(acc.token);
    const { ctx, p } = await newPage('shots-login');
    await L.login(p, acc.email, acc.password, openFlutter);
    const st = await ctx.storageState();
    await ctx.close();
    await captureShots(acc.token, st).catch((e) => info('SHOT', `화면 찍기 실패: ${first(e)}`));
  }
} else {
  info('FULL', 'SPRINT4A2_FULL=1 이 아니어서 새 계정이 필요한 A27~A54·A63·A64·화면 찍기를 돌리지 않음');
}

// ---------------------------------------------------------------------------------------------------
// 계정 ③: 목록 화면·정렬·끌기·접기·완료·완료 칸 (A35~A50·A52~A54), 5장 날짜 데이터 표, N2 화면
async function account3() {
  const acc = await R.signup('a3');
  const t = acc.token;
  await setVisible(t);
  await rpc(t, 'set_plan', { p_new_plan: 'pro' }); // 이 계정은 목록이 많다(9개 한도는 계정 ②·④ 몫)
  const D = (o, h = 0) => localTs(dayOf(o, h));
  const dateList = await ins(t, 'lists', { name: 'S4A2 날짜', sort_order: 10 });
  const spec = [
    ['d1 어제', { start_local: D(-1), is_all_day: true }],
    ['d2 오늘', { start_local: D(0), is_all_day: true, priority: 5 }],
    ['d3 내일 종일', { start_local: D(1), is_all_day: true }],
    ['d4 내일 시간', { start_local: D(1, 10), due_local: D(1, 11), tags: ['home'] }],
    ['d5 걸친 종일', { start_local: D(0), due_local: D(3), is_all_day: true, priority: 3 }],
    ['d6 걸친 시간', { start_local: D(0, 10), due_local: D(2, 10), priority: 1 }],
    ['d7 진행 중', { start_local: D(-2), due_local: D(2), is_all_day: true }],
    ['d8 지난 기간', { start_local: D(-3), due_local: D(-1), is_all_day: true }],
    ['d9 6일 뒤', { start_local: D(6), is_all_day: true, is_collapsed: true }],
    ['d10 8일 뒤', { start_local: D(8), is_all_day: true }],
    ['d11 창 밖 끝', { start_local: D(5), due_local: D(10), is_all_day: true }],
  ];
  const id = {};
  let so = 100;
  for (const [title, extra] of spec) id[title.split(' ')[0]] = (await ins(t, 'tasks', { title, list_id: dateList.id, sort_order: so--, ...extra })).id;
  await ins(t, 'tasks', { title: 'd9 하위', list_id: dateList.id, parent_id: id.d9, sort_order: 1 });
  await ins(t, 'checklist_items', { task_id: id.d2, title: 'd2 항목 오늘', is_all_day: true, start_local: D(0), sort_order: 1 });
  await ins(t, 'checklist_items', { task_id: id.d2, title: 'd2 항목 내일', is_all_day: true, start_local: D(1), sort_order: 2 });
  const tagTitles = { d1: md(dayOf(-1)), d2: '오늘', d5: md(dayOf(2)), d6: md(dayOf(2)), d7: '내일', d8: md(dayOf(-2)) };

  const { ctx, p } = await newPage('a3');
  await L.login(p, acc.email, acc.password, openFlutter);
  await sleep(2000);
  const state = await ctx.storageState();

  // N2: 411 폭에서 다음 7일·오늘·내일 화면 (사람이 머리글·행 글자를 보고 다시 정한다)
  {
    const { ctx: c2, p: q } = await newPage('a3-411', { w: 411, h: 840, dpr: 2.625, state });
    await L.openLoggedIn(q, openFlutter);
    for (const [name, file] of [['다음 7일', 'n2-week'], ['오늘', 'n2-today'], ['내일', 'n2-tomorrow']]) {
      await goList(q, name);
      await waitRows(q, (r) => r.length > 0);
      await sleep(1500);
      await shot(q, file);
    }
    await c2.close();
    info('N2', 'artifacts/sprint-4A-2-n2-{week,today,tomorrow}.png (411×840, 날짜 데이터 d1~d11)');
  }

  // A36 오늘 목록
  await check('A36', async () => {
    await goList(p, '오늘');
    const r = await waitRows(p, (rows) => rows.some((x) => x.title.startsWith('d2')));
    const rows = r.value ?? await screenRows(p);
    const got = rows.filter((x) => /^d\d+ /.test(x.title));
    const want = ['d1', 'd2', 'd5', 'd6', 'd7', 'd8'];
    const have = got.map((x) => x.title.split(' ')[0]).sort();
    const badLabel = got.filter((x) => tagTitles[x.title.split(' ')[0]] !== x.date).map((x) => `${x.title}=${x.date}≠${tagTitles[x.title.split(' ')[0]]}`);
    await shot(p, 'a36-today');
    if (JSON.stringify(have) !== JSON.stringify(want.sort()) || badLabel.length) throw new Error(`오늘 목록 ${have.join('·')} (기대 ${want.join('·')}), 글자 틀림 ${badLabel.join(', ')}`);
    return `오늘 목록 = d1·d2·d5·d6·d7·d8, 행 글자 ${got.map((x) => `${x.title.split(' ')[0]} 「${x.date}」`).join(' ')}`;
  }, p);
  // A36b 오늘 체크리스트 항목 행
  await check('A36b', async () => {
    const vis = await nodes(p);
    const item = vis.find((n) => n.all === 'd2 항목 오늘' || n.label === 'd2 항목 오늘 완료' || n.all.startsWith('d2 항목 오늘'));
    const other = vis.find((n) => n.all.includes('d2 항목 내일'));
    const cb = vis.find((n) => n.role === 'checkbox' && n.label === 'd2 항목 오늘 완료');
    if (!item) throw new Error('오늘 날짜 체크리스트 항목 행이 안 보임');
    if (other) throw new Error('내일 날짜 항목이 오늘에 보임');
    if (cb) await p.getByRole('checkbox', { name: 'd2 항목 오늘 완료' }).click({ force: true }).catch(() => {});
    await sleep(2500);
    const srv = (await rest(t, `checklist_items?select=is_checked&title=eq.${encodeURIComponent('d2 항목 오늘')}`)).json[0];
    if (!cb) throw new Error('체크리스트 항목 행에 「d2 항목 오늘 완료」 체크 상자 노드가 없음');
    if (cb.disabled !== 'true') throw new Error(`체크 상자가 비활성이 아님(aria-disabled=${cb.disabled})`);
    if (srv.is_checked) throw new Error('눌렀더니 서버 is_checked 가 true');
    return '오늘 날짜 체크리스트 항목 행이 보이고 내일 날짜 항목은 없음, 체크 상자 aria-disabled=true, 눌러도 서버 is_checked=false';
  }, p);
  // A37 내일·다음 7일
  await check('A37', async () => {
    await goList(p, '내일');
    const r = await waitRows(p, (rows) => rows.some((x) => x.title.startsWith('d3')));
    const tom = (r.value ?? []).filter((x) => /^d\d+ /.test(x.title));
    const tomIds = tom.map((x) => x.title.split(' ')[0]).sort();
    const tomBad = tom.filter((x) => x.date !== '내일').map((x) => `${x.title}=${x.date}`);
    await shot(p, 'a37-tomorrow');
    await goList(p, '다음 7일');
    const r2 = await waitRows(p, (rows) => rows.some((x) => x.title.startsWith('d11')));
    const wk = (r2.value ?? []).filter((x) => /^d\d+ /.test(x.title));
    const wkIds = wk.map((x) => x.title.split(' ')[0]).sort();
    // 검수 2회차: 사람 결정 N2(2026-12-11) — 다음 7일 행 글자 = 그 행이 놓인 머리글의 날, 「기한 초과」 행만 자기 날짜 (계약 5장 표 「다음 7일」 열 갱신).
    // 1회차 기대(바뀌기 전): d5·d6 md(dayOf(2)), d7 '내일', d11 md(dayOf(9)).
    const wkWant = { d1: md(dayOf(-1)), d2: '오늘', d3: '내일', d4: '내일', d5: '오늘', d6: '오늘', d7: '오늘', d8: md(dayOf(-2)), d9: md(dayOf(6)), d11: md(dayOf(5)) };
    const wkBad = wk.filter((x) => wkWant[x.title.split(' ')[0]] !== x.date).map((x) => `${x.title}=${x.date}`);
    await shot(p, 'a37-week');
    const e1 = JSON.stringify(tomIds) !== JSON.stringify(['d3', 'd4', 'd5', 'd6', 'd7']);
    const e2 = JSON.stringify(wkIds) !== JSON.stringify(['d1', 'd11', 'd2', 'd3', 'd4', 'd5', 'd6', 'd7', 'd8', 'd9']);
    if (e1 || e2 || tomBad.length || wkBad.length) throw new Error(`내일 ${tomIds.join('·')} 글자 틀림 ${tomBad.join(',')}; 다음 7일 ${wkIds.join('·')} 글자 틀림 ${wkBad.join(',')}`);
    return `내일 = d3·d4·d5·d6·d7 모두 「내일」(H-a), 다음 7일 = d10 만 없음, 행 글자 표대로(${wk.map((x) => `${x.title.split(' ')[0]} ${x.date}`).join(', ')})`;
  }, p);
  // A39 다음 7일 머리글 + 오늘 우선 순위 묶음
  await check('A39', async () => {
    const h = await headers(p);
    const today = WEEK[dayOf(0).getDay()], tmr = WEEK[dayOf(1).getDay()];
    const want = [['기한 초과', 2], [`${today}, 오늘`, 4], [`${tmr}, 내일`, 2], [`${WEEK[dayOf(5).getDay()]}, ${md(dayOf(5))}`, 1], [`${WEEK[dayOf(6).getDay()]}, ${md(dayOf(6))}`, 2]];
    const got = h.map((x) => [x.name, x.count]);
    const tagText = await textCount(p, 'home');
    if (JSON.stringify(got) !== JSON.stringify(want)) throw new Error(`다음 7일 머리글 ${JSON.stringify(got)} (기대 ${JSON.stringify(want)})`);
    if (tagText) throw new Error('행에 태그 글자 home 이 보임');
    await goList(p, '오늘');
    await openSortSheet(p);
    await tapChip(p, '그룹 우선순위');
    await closeSheet(p);
    const h2 = (await headers(p)).map((x) => x.name);
    const rows = await screenRows(p);
    await shot(p, 'a39-today-priority');
    const posOf = (name) => h2.indexOf(name);
    const okOrder = ['높음', '중간', '낮음', '없음'].every((n, i, a) => posOf(n) >= 0 && (i === 0 || posOf(a[i - 1]) < posOf(n)));
    // 되돌림: 그룹 없음
    await openSortSheet(p); await tapChip(p, '그룹 없음'); await closeSheet(p);
    if (!okOrder) throw new Error(`오늘 우선순위 묶음 머리글 ${JSON.stringify(h2)}`);
    return `다음 7일 머리글 ${got.map(([n, c]) => `「${n}」 ${c}`).join(' → ')}, 창 밖 머리글 없음, 행에 태그 글자 없음; 오늘 그룹 우선순위 → ${h2.join('·')} (행 ${rows.length}개)`;
  }, p);
  // A40c (오늘 부분, V1: 날짜 데이터만 있는 상태)
  await check('A40c', async () => {
    await openSortSheet(p);
    await tapChip(p, '정렬 날짜');
    await closeSheet(p);
    await sleep(800);
    const rows = (await screenRows(p)).filter((x) => /^d\d+ /.test(x.title)).map((x) => x.title.split(' ')[0]);
    const views = (await settings(t)).data?.listView?.views ?? {};
    await shot(p, 'a40c-today-date');
    const head = rows.slice(0, 4).join('·'), tail = rows.slice(4).sort().join('·');
    if (head !== 'd8·d1·d2·d7' || tail !== 'd5·d6') throw new Error(`오늘 「날짜」 오름 순서 ${rows.join('·')} (기대 d8·d1·d2·d7·{d5·d6})`);
    info('A40', `오늘 정렬 저장 listView.views = ${JSON.stringify(views)}`);
    return `(오늘 부분) 「날짜」 오름차순 → ${rows.join('·')}`;
  }, p);

  // ---- 일반 목록 데이터(V1: 날짜 데이터 판정 뒤에 넣는다)
  const sortList = await ins(t, 'lists', { name: 'S4A2 정렬', sort_order: 20 });
  const A = (title, extra) => ins(t, 'tasks', { title, list_id: sortList.id, ...extra });
  await A('가 내일종일', { start_local: D(1), is_all_day: true, sort_order: 5 });
  await A('나 기간종일', { start_local: D(0), due_local: D(3), is_all_day: true, sort_order: 4 });
  await A('다 오늘10시', { start_local: D(0, 10), due_local: D(0, 11), sort_order: 3 });
  await A('마 오늘15시', { start_local: D(0, 15), due_local: D(0, 16), sort_order: 1 });
  await A('라 날짜없음', { sort_order: 2 });
  const prioList = await ins(t, 'lists', { name: 'S4A2 우선', sort_order: 21 });
  for (const [ti, pr, so2] of [['p0', 0, 1], ['p5', 5, 2], ['p3', 3, 3], ['p1', 1, 4]]) await ins(t, 'tasks', { title: ti, list_id: prioList.id, priority: pr, sort_order: so2 });
  const otherList = await ins(t, 'lists', { name: 'S4A2 개인', sort_order: 22 });
  for (const [ti, pr, so2] of [['o0', 0, 1], ['o5', 5, 2]]) await ins(t, 'tasks', { title: ti, list_id: otherList.id, priority: pr, sort_order: so2 });

  // A40 우선 순위 정렬·방향·그룹·오늘 선택지·두 번째 브라우저
  await check('A40', async () => {
    await goList(p, 'S4A2 우선');
    await waitRows(p, (r) => r.length === 4);
    const before = titlesOf(await screenRows(p));
    await openSortSheet(p);
    const chipsGeneral = (await chips(p)).map((c) => c.all);
    await tapChip(p, '정렬 우선 순위');
    const c1 = (await chips(p)).find((c) => c.all.startsWith('정렬 우선 순위'));
    await closeSheet(p);
    const desc = titlesOf(await screenRows(p));
    let row = await listRow(t, 'S4A2 우선');
    const s1 = [row.sort_by, row.sort_dir];
    await openSortSheet(p);
    await tapChip(p, '정렬 우선 순위');           // 다시 누르기 → 방향 뒤집힘
    const c2 = (await chips(p)).find((c) => c.all.startsWith('정렬 우선 순위'));
    await shot(p, 'a40-chip-asc');
    await closeSheet(p);
    const asc = titlesOf(await screenRows(p));
    row = await listRow(t, 'S4A2 우선');
    const s2 = [row.sort_by, row.sort_dir];
    await L.openLoggedIn(p, openFlutter);
    await goList(p, 'S4A2 우선');
    await waitRows(p, (r) => r.length === 4);
    const afterReload = titlesOf(await screenRows(p));
    // 그룹
    await openSortSheet(p);
    await tapChip(p, '그룹 우선 순위');
    await closeSheet(p);
    row = await listRow(t, 'S4A2 우선');
    const g1 = row.group_by;
    await openSortSheet(p); await tapChip(p, '그룹 없음'); await closeSheet(p);
    const other = await listRow(t, 'S4A2 개인');
    // 오늘의 선택지·저장·두 번째 브라우저
    await goList(p, '오늘');
    await openSortSheet(p);
    const todayChips = (await chips(p)).map((c) => c.all);
    await tapChip(p, '정렬 우선순위');
    await closeSheet(p);
    const views = (await settings(t)).data?.listView?.views ?? {};
    const { ctx: c2x, p: q } = await newPage('a3-second', { state });
    await L.openLoggedIn(q, openFlutter);
    await goList(q, '오늘');
    // 칩의 선택 상태는 웹 DOM 에 aria-selected 로 나오지 않는다(R2: 위젯 테스트로 판정). 두 번째 브라우저는 행 순서로 본다:
    // 우선순위 정렬이면 d2(5)·d5(3)·d6(1) 이 앞, 날짜 정렬이면 d8·d1 이 앞.
    const secRows = (await waitRows(q, (r) => r.some((x) => x.title.startsWith('d2')))).value ?? [];
    const secSel = secRows.filter((x) => /^d\d+ /.test(x.title)).slice(0, 3).map((x) => x.title.split(' ')[0]);
    await c2x.close();
    const errs = [];
    if (JSON.stringify(desc) !== JSON.stringify(['p5', 'p3', 'p1', 'p0'])) errs.push(`우선 순위 내림 ${desc}`);
    if (s1[0] !== 'priority' || s1[1] !== 'desc') errs.push(`저장 ${s1}`);
    if (JSON.stringify(asc) !== JSON.stringify(['p0', 'p1', 'p3', 'p5'])) errs.push(`다시 누른 뒤 ${asc}`);
    if (s2[1] !== 'asc') errs.push(`다시 누른 뒤 sort_dir ${s2}`);
    if (JSON.stringify(afterReload) !== JSON.stringify(asc)) errs.push(`새로고침 뒤 ${afterReload}`);
    if (g1 !== 'priority') errs.push(`group_by ${g1}`);
    if (other.sort_by !== 'custom' || other.group_by !== 'none') errs.push(`다른 목록 ${other.sort_by}/${other.group_by}`);
    if (todayChips.some((c) => /사용자 설정|진행률|완료 시각/.test(c))) errs.push(`오늘 칩 ${todayChips}`);
    if (views['smart:today']?.sortBy !== 'priority') errs.push(`listView.views ${JSON.stringify(views)}`);
    if (secSel.join('·') !== 'd2·d5·d6') errs.push(`두 번째 브라우저 오늘 첫 행 ${secSel}`);
    info('A40', `일반 목록 칩 ${chipsGeneral.join('|')}; 오늘 칩 ${todayChips.join('|')}; 칩 노드 값(DOM) 처음 ${JSON.stringify(c1)} → 다시 ${JSON.stringify(c2)} (접근성 값은 위젯 테스트로 판정, R2)`);
    if (errs.length) throw new Error(errs.join('; '));
    void before;
    return `우선 순위 → p5·p3·p1·p0, lists ${s1.join('/')}; 다시 누름 → p0·p1·p3·p5, sort_dir asc, 새로고침 뒤 같음; 그룹 → group_by priority; 다른 목록 custom/none 그대로; 오늘 칩에 사용자 설정·진행률·완료 시각 없음; listView.views.smart:today.sortBy=priority, 두 번째 브라우저 오늘 첫 행 ${secSel.join('·')}(우선순위 순); 칩 DOM 이름 「${c1?.all}」→「${c2?.all}」`;
  }, p);
  // A40b 방향 고정 칩
  await check('A40b', async () => {
    await goList(p, 'S4A2 우선');
    await openSortSheet(p);
    await tapChip(p, '정렬 우선 순위');           // 지금 asc → desc 로 (기본으로 돌려둠)
    let row = await listRow(t, 'S4A2 우선');
    const before = row.sort_dir;
    await tapChip(p, '정렬 작성 날짜');
    row = await listRow(t, 'S4A2 우선');
    const s1 = [row.sort_by, row.sort_dir];
    const order1 = titlesOf(await screenRows(p));
    await tapChip(p, '정렬 작성 날짜');
    row = await listRow(t, 'S4A2 우선');
    const s2 = [row.sort_by, row.sort_dir];
    const order2 = titlesOf(await screenRows(p));
    const fixed = [];
    for (const n of ['수정된 날짜', '태그', '사용자 설정']) {
      await tapChip(p, `정렬 ${n}`);
      const a = (await listRow(t, 'S4A2 우선')).sort_dir;
      await tapChip(p, `정렬 ${n}`);
      const b = (await listRow(t, 'S4A2 우선')).sort_dir;
      fixed.push(`${n} ${a}→${b}`);
      if (a !== b) throw new Error(`「${n}」 다시 누름에 sort_dir ${a}→${b}`);
    }
    await tapChip(p, '그룹 날짜'); await tapChip(p, '그룹 날짜');
    const g = (await listRow(t, 'S4A2 우선'));
    await tapChip(p, '그룹 없음');
    await closeSheet(p);
    // 오늘: 「태그」 고정, 「사전순」 방향 칩
    await goList(p, '오늘');
    await openSortSheet(p);
    await tapChip(p, '정렬 태그');
    const tv1 = (await settings(t)).data.listView.views['smart:today'];
    await tapChip(p, '정렬 태그');
    const tv2 = (await settings(t)).data.listView.views['smart:today'];
    await tapChip(p, '정렬 사전순');
    const tv3 = (await settings(t)).data.listView.views['smart:today'];
    await tapChip(p, '정렬 사전순');
    const tv4 = (await settings(t)).data.listView.views['smart:today'];
    await tapChip(p, '정렬 우선순위');
    await closeSheet(p);
    if (before !== 'desc' || s1[0] !== 'createdAt' || s1[1] !== 'asc' || s2[1] !== 'asc' || JSON.stringify(order1) !== JSON.stringify(order2))
      throw new Error(`우선 순위 ${before} → 작성 날짜 ${s1} → 다시 ${s2}, 순서 ${order1} / ${order2}`);
    if (tv1.sortDir !== tv2.sortDir || tv3.sortDir === tv4.sortDir) throw new Error(`오늘 태그 ${tv1.sortDir}→${tv2.sortDir}, 사전순 ${tv3.sortDir}→${tv4.sortDir}`);
    return `우선 순위 desc → 작성 날짜(기본 asc) → 다시 눌러도 asc·순서 같음; ${fixed.join(', ')}; 그룹 날짜 두 번 → group_by ${g.group_by}/sort_dir ${g.sort_dir}; 오늘 태그 ${tv1.sortDir}→${tv2.sortDir}(고정), 사전순 ${tv3.sortDir}→${tv4.sortDir}(방향)`;
  }, p);
  // A40c 일반 목록 날짜 정렬
  await check('A40c', async () => {
    await goList(p, 'S4A2 정렬');
    await waitRows(p, (r) => r.length === 5);
    await openSortSheet(p); await tapChip(p, '정렬 날짜'); await closeSheet(p);
    await p.mouse.move(2, 2); await sleep(400);   // 5A: 마우스가 올라간 줄에는 「{제목} 날짜」 단추가 날짜 글자 위에 겹친다
    const asc = await screenRows(p);
    await openSortSheet(p); await tapChip(p, '정렬 날짜'); await closeSheet(p);
    const desc = await screenRows(p);
    await openSortSheet(p); await tapChip(p, '정렬 날짜'); await tapChip(p, '그룹 날짜'); await closeSheet(p);
    const hs = await headers(p);
    const rows = await screenRows(p);
    await shot(p, 'a40c-group-date');
    const nRow = rows.find((x) => x.title === '나 기간종일');
    const headAbove = hs.filter((h) => h.y < nRow.y).pop();
    await openSortSheet(p); await tapChip(p, '그룹 없음'); await tapChip(p, '정렬 사용자 설정'); await closeSheet(p);
    const fmt = (rs) => rs.map((x) => `${x.title.split(' ')[0]}「${x.date ?? '-'}」`).join(' ');
    const wantAsc = ['마', '다', '가', '나', '라'], wantDesc = ['나', '가', '마', '다', '라'];
    const ids = (rs) => rs.map((x) => x.title.split(' ')[0]);
    // 5A 를 합친 뒤 갱신: 옛 기대 「오늘」·「오늘」. (마) 15:00~16:00, (다) 10:00~11:00 은 오늘의 시각 있는 할 일이라 행 날짜(= 마감, spec §5.11.2 [추정])의 시각을 보인다.
    // 시작 시각(「오후 3:00」·「오전 10:00」)이나 「오늘」이면 실패다.
    const wantDates = ['오후 4:00', '오전 11:00', '내일', md(dayOf(2)), null];
    const labelsOk = JSON.stringify(asc.map((x) => x.date)) === JSON.stringify(wantDates);
    const wantHead = `${WEEK[dayOf(2).getDay()]}, ${md(dayOf(2))}`;
    if (JSON.stringify(ids(asc)) !== JSON.stringify(wantAsc) || JSON.stringify(ids(desc)) !== JSON.stringify(wantDesc) || !labelsOk || headAbove?.name !== wantHead)
      throw new Error(`오름 ${fmt(asc)} (날짜 글 기대 ${wantDates.join('·')}) / 내림 ${fmt(desc)} / (나) 위 머리글 ${headAbove?.name} (기대 ${wantHead})`);
    return `(일반 목록) 오름 ${fmt(asc)}; 내림 ${fmt(desc)}; 그룹 날짜에서 (나)는 「${headAbove.name}」 아래`;
  }, p);

  // A41 길게 눌러 끌기 (Playwright 3번)
  const dragList = await ins(t, 'lists', { name: 'S4A2 끌기', sort_order: 23 });
  for (const [ti, so2] of [['k1', 1], ['k2', 2], ['k3', 3]]) await ins(t, 'tasks', { title: ti, list_id: dragList.id, sort_order: so2 });
  await check('A41', async () => {
    await goList(p, 'S4A2 끌기');
    await waitRows(p, (r) => r.length === 3);
    const tries = [];
    let ok = false;
    for (let i = 1; i <= 3 && !ok; i++) {
      const rows = await screenRows(p);
      const src = rows.find((x) => x.title === 'k3'), dst = rows[0];
      const tl = p.getByText('k3', { exact: true }).first();
      const b = await tl.boundingBox();
      const tb = await p.getByText(dst.title, { exact: true }).first().boundingBox();
      await p.mouse.move(b.x + 20, b.y + b.height / 2);
      await p.mouse.down();
      await sleep(900);
      for (let s = 1; s <= 12; s++) { await p.mouse.move(b.x + 20, b.y + b.height / 2 + ((tb.y - 10) - b.y) * s / 12); await sleep(60); }
      await sleep(300);
      await p.mouse.up();
      await sleep(2500);
      const now = titlesOf(await screenRows(p));
      tries.push(`${i}: ${now.join('·')}`);
      ok = now[0] === 'k3';
      void src;
    }
    await shot(p, 'a41-after');
    if (!ok) throw new Error(`Playwright 길게 눌러 끌기 3번 모두 순서 안 바뀜 (${tries.join(' / ')}) — 계약 K4: 안드로이드 motionevent 로 다시 판정`);
    const so3 = (await rest(t, `sort_orders?select=view_key,task_id,sort_order`)).json ?? [];
    const keyOk = so3.length >= 3 && so3.every((r) => r.view_key === `list:${dragList.id}`);
    await L.openLoggedIn(p, openFlutter);
    await goList(p, 'S4A2 끌기');
    await waitRows(p, (r) => r.length === 3);
    const reload = titlesOf(await screenRows(p));
    const { ctx: cx, p: q } = await newPage('a3-drag2', { state });
    await L.openLoggedIn(q, openFlutter);
    await goList(q, 'S4A2 끌기');
    await waitRows(q, (r) => r.length === 3);
    const second = titlesOf(await screenRows(q));
    await cx.close();
    if (!keyOk || reload[0] !== 'k3' || second[0] !== 'k3') throw new Error(`sort_orders ${JSON.stringify(so3).slice(0, 200)}, 새로고침 ${reload}, 두 번째 ${second}`);
    return `길게 눌러 끌기(${tries.join(' / ')}) → k3 맨 위, sort_orders ${so3.length}행 모두 view_key=list:{id}, 새로고침·두 번째 브라우저도 ${second.join('·')}`;
  }, p);
  // A41 예외: 그룹이 있으면 끌어도 안 바뀜
  await check('A41(그룹)', async () => {
    await patch(t, 'lists', `id=eq.${dragList.id}`, { group_by: 'priority' });
    await L.openLoggedIn(p, openFlutter);
    await goList(p, 'S4A2 끌기');
    await waitRows(p, (r) => r.length === 3);
    const before = titlesOf(await screenRows(p));
    const last = before[before.length - 1];
    const b = await p.getByText(last, { exact: true }).first().boundingBox();
    const tb = await p.getByText(before[0], { exact: true }).first().boundingBox();
    await p.mouse.move(b.x + 20, b.y + b.height / 2); await p.mouse.down(); await sleep(900);
    for (let s = 1; s <= 12; s++) { await p.mouse.move(b.x + 20, b.y + b.height / 2 + ((tb.y - 10) - b.y) * s / 12); await sleep(60); }
    await p.mouse.up(); await sleep(2000);
    const after = titlesOf(await screenRows(p));
    await patch(t, 'lists', `id=eq.${dragList.id}`, { group_by: 'none' });
    if (JSON.stringify(before) !== JSON.stringify(after)) throw new Error(`그룹 우선 순위에서 끌었더니 ${before} → ${after}`);
    return `그룹이 있을 때 끌어도 순서 그대로 (${after.join('·')})`;
  }, p);

  // A35 새 할 일 맨 위 (끌기 뒤에도), 두 번째 브라우저, 빈 제목
  await check('A35', async () => {
    await L.openLoggedIn(p, openFlutter);
    await goList(p, 'S4A2 끌기');
    await waitRows(p, (r) => r.length >= 3);
    await quickAdd(p, 'k새것');
    const tNew = Date.now();
    const r1 = await waitRows(p, (r) => r[0]?.title === 'k새것', 8000);
    // 동기화 수정 검수(2026-12-24): 화면의 새 줄은 로컬에 먼저 생긴다. 그 줄이 서버에 도착한 것을 본 뒤에 빈 제목 앞뒤의 행 수를 센다(전에는 도착 전에 세면 3→4 로 읽혔다).
    const sNew = await until(async () => (await rest(t, `tasks?select=id&list_id=eq.${dragList.id}&title=eq.${encodeURIComponent('k새것')}`)).json?.length === 1, 5000, 50);
    const msNew = Date.now() - tNew;
    if (!sNew.ok) throw new Error('새 할 일이 5초 안에 서버에 없음');
    const cnt0 = (await rest(t, `tasks?select=id&list_id=eq.${dragList.id}`)).json.length;
    if ((await SEL.quickAdd(p).count()) === 0) await SEL.quickAddOpen(p).click();
    await SEL.newItemInput(p).click(); await sleep(300); await p.keyboard.press('Enter'); await sleep(400);
    await SEL.addButton(p).click().catch(() => {}); await sleep(1500);
    await p.keyboard.press('Escape');
    const cnt1 = (await rest(t, `tasks?select=id&list_id=eq.${dragList.id}`)).json.length;
    await goList(p, '기본함');
    await quickAdd(p, 'i첫째'); await quickAdd(p, 'i둘째');
    const r2 = await waitRows(p, (r) => r[0]?.title === 'i둘째', 8000);
    const { ctx: cx, p: q } = await newPage('a3-add2', { state });
    await L.openLoggedIn(q, openFlutter);
    await goList(q, 'S4A2 끌기');
    const s2 = await waitRows(q, (r) => r[0]?.title === 'k새것', SYNC_WAIT);
    await cx.close();
    if (!r1.ok || !r2.ok || !s2.ok || cnt1 !== cnt0) throw new Error(`끌기 목록 맨 위 ${r1.ok}, 기본함 맨 위 ${r2.ok}, 두 번째 브라우저 ${s2.ok}, 빈 제목 뒤 서버 행 ${cnt0}→${cnt1}`);
    return `끌어 바꾼 목록·기본함 모두 새 할 일이 맨 위, 두 번째 브라우저도 맨 위, 빈 제목은 안 만들어짐(서버 ${cnt0}행 그대로), 새 할 일 서버 도착 ${msNew}ms`;
  }, p);

  // A42 접기 + 묶음 머리글 접기
  const fold = await ins(t, 'lists', { name: 'S4A2 접기', sort_order: 24 });
  const par = await ins(t, 'tasks', { title: 'f부모', list_id: fold.id, sort_order: 1 });
  await ins(t, 'tasks', { title: 'f자식', list_id: fold.id, parent_id: par.id, sort_order: 2 });
  await check('A42', async () => {
    await goList(p, 'S4A2 접기');
    await waitRows(p, (r) => r.some((x) => x.title === 'f자식'));
    const u0 = await taskRow(t, 'f부모');
    await btn(p, 'f부모 접기').click();
    const hid = await waitRows(p, (r) => !r.some((x) => x.title === 'f자식'), 5000);
    const srv = await until(async () => { const r = await taskRow(t, 'f부모'); return r.is_collapsed ? r : null; }, SYNC_WAIT);
    await L.openLoggedIn(p, openFlutter);
    await goList(p, 'S4A2 접기');
    await waitRows(p, (r) => r.some((x) => x.title === 'f부모'));
    await sleep(1000);
    const still = !(await screenRows(p)).some((x) => x.title === 'f자식') && (await btn(p, 'f부모 펼치기').count()) > 0;
    // 머리글 접기
    await goList(p, '다음 7일');
    await waitRows(p, (r) => r.some((x) => x.title.startsWith('d8')));
    await btn(p, '기한 초과 접기').click(); await sleep(800);
    const hidH = !(await screenRows(p)).some((x) => x.title.startsWith('d8'));
    await btn(p, '기한 초과 펼치기').click(); await sleep(800);
    const backH = (await screenRows(p)).some((x) => x.title.startsWith('d8'));
    const u1 = srv.value;
    if (!hid.ok || !srv.ok || u1.updated_at !== u0.updated_at || u1.version === u0.version || !still || !hidH || !backH)
      throw new Error(`숨김 ${hid.ok}, 서버 is_collapsed ${srv.ok}, updated_at ${u0.updated_at}→${u1?.updated_at}, version ${u0.version}→${u1?.version}, 새로고침 뒤 접힘 ${still}, 머리글 접기 ${hidH}/펼치기 ${backH}`);
    return `접으면 하위 숨음, 서버 is_collapsed=true·updated_at 그대로·version ${u0.version}→${u1.version}·changed_at 바뀜 ${u0.changed_at !== u1.changed_at}, 새로고침 뒤에도 접힘; 「기한 초과」 머리글 ∨ 로 접고 펼침`;
  }, p);

  // A38 전체·태그·폴더 보기
  await check('A38', async () => {
    await ins(t, 'tags', { name: 'home', sort_order: 1 }).catch(() => {}); // 태그 보기 줄은 tags 행이 있어야 메뉴에 나온다
    const g = await ins(t, 'list_groups', { name: 'S4A2 폴더', sort_order: 30 });
    const inF = await ins(t, 'lists', { name: 'S4A2 폴더안', group_id: g.id, sort_order: 31 });
    await ins(t, 'tasks', { title: 'g폴더할일', list_id: inF.id, sort_order: 1 });
    const arch = await ins(t, 'lists', { name: 'S4A2 보관됨', sort_order: 32 });
    await ins(t, 'tasks', { title: 'z보관할일', list_id: arch.id, sort_order: 1 });
    await patch(t, 'lists', `id=eq.${arch.id}`, { is_closed: true });
    await L.openLoggedIn(p, openFlutter);
    await goList(p, '전체');
    const all = await waitRows(p, (r) => r.some((x) => x.title === 'g폴더할일'), SYNC_WAIT);
    const allT = titlesOf(all.value ?? await screenRows(p));
    // 화면이 길어 아래까지 굴린다
    let seen = new Set(allT);
    for (let i = 0; i < 6; i++) { await p.mouse.move(800, 500); await p.mouse.wheel(0, 600); await sleep(500); titlesOf(await screenRows(p)).forEach((x) => seen.add(x)); }
    const okAll = ['p5', 'o5', 'k1', 'g폴더할일', 'd1 어제'].every((x) => seen.has(x)) && !seen.has('z보관할일');
    await goList(p, '태그');
    await sleep(600);
    await SEL.row(p, 'home').first().click(); await sleep(1500);
    const tagRows = titlesOf(await screenRows(p));
    const tagHeads = (await headers(p)).map((h) => h.name);
    await shot(p, 'a38-tag');
    await goList(p, 'S4A2 폴더');
    await sleep(1500);
    const fRows = titlesOf(await screenRows(p));
    const fHeads = (await headers(p)).map((h) => h.name);
    await shot(p, 'a38-folder');
    if (!okAll || JSON.stringify(tagRows) !== JSON.stringify(['d4 내일 시간']) || !tagHeads.includes('S4A2 날짜') || JSON.stringify(fRows) !== JSON.stringify(['g폴더할일']) || !fHeads.includes('S4A2 폴더안'))
      throw new Error(`전체 ${okAll} (보관 할 일 ${seen.has('z보관할일')}), 태그 ${tagRows}/${tagHeads}, 폴더 ${fRows}/${fHeads}`);
    return `전체에 여러 목록 할 일(보관 목록 것 없음), 태그 home = d4 만·머리글 「S4A2 날짜」, 폴더 = g폴더할일·머리글 「S4A2 폴더안」`;
  }, p);

  // A43·A45 완료·안내·되돌리기, 두 번째 브라우저
  // 6A-1 검수에서 옮김(계약 sprint-6A.md 결A1, 12장): 안내 줄 대신 왼쪽 아래 글 없는 ↶ 단추(접근성 이름 「되돌리기」). 옛 안내 글이 없는 것도 본다.
  const doneList = await ins(t, 'lists', { name: 'S4A2 완료', sort_order: 25 });
  for (const [ti, so2] of [['c1', 1], ['c2', 2], ['c3', 3]]) await ins(t, 'tasks', { title: ti, list_id: doneList.id, sort_order: so2 });
  await check('A43', async () => {
    await goList(p, 'S4A2 완료');
    await waitRows(p, (r) => r.length >= 3);
    const { ctx: cx, p: q } = await newPage('a3-done2', { state });
    await L.openLoggedIn(q, openFlutter);
    await goList(q, 'S4A2 완료');
    await waitRows(q, (r) => r.some((x) => x.title === 'c1'));
    const t0 = Date.now();
    await p.getByRole('checkbox', { name: 'c1 완료' }).click();
    const notice = await until(async () => (await btn(p, '되돌리기').count()) === 1, 3000, 50);
    const oldText = (await nodes(p)).filter((n) => /작업이 완료되었습니다/.test(n.label + n.all)).length;
    await shot(p, 'a43-notice');
    const gone = await until(async () => !(await screenRows(p)).some((x) => x.title === 'c1' && x.cb?.label === 'c1 완료'), 3000, 50);
    const srv = await until(async () => (await taskRow(t, 'c1')).status === 'completed', SYNC_WAIT);
    const sec = await until(async () => !(await screenRows(q)).some((x) => x.title === 'c1' && x.cb?.label === 'c1 완료'), SYNC_WAIT);
    const closed = await until(async () => (await btn(p, '되돌리기').count()) === 0, 6000, 100);
    const closeMs = Date.now() - t0;
    await cx.close();
    if (!notice.ok || oldText || !gone.ok || !srv.ok || !sec.ok || !closed.ok) throw new Error(`↶ ${notice.ok}, 옛 안내 글 ${oldText}, 목록에서 빠짐 ${gone.ok}, 서버 completed ${srv.ok}, 두 번째 브라우저 ${sec.ok}, 안내 닫힘 ${closed.ok}`);
    return `체크 → ↶ 「되돌리기」(${notice.ms}ms, 옛 안내 글 없음), 목록에서 빠짐, 서버 completed, 두 번째 브라우저에서 빠짐, 안내는 체크 뒤 약 ${closeMs}ms 에 닫힘`;
  }, p);
  await check('A45', async () => {
    await p.getByRole('checkbox', { name: 'c2 완료' }).click();
    await btn(p, '되돌리기').waitFor({ timeout: 3000 });
    await sleep(400);
    await btn(p, '되돌리기').click();
    const back = await waitRows(p, (r) => r.some((x) => x.title === 'c2' && x.cb?.label === 'c2 완료'), 5000);
    const srv = await until(async () => { const r = await taskRow(t, 'c2'); return r.status === 'open' && r.version > 1 ? r : null; }, SYNC_WAIT);
    if (!back.ok || !srv.ok) throw new Error(`목록에 다시 ${back.ok}, 서버 open ${srv.ok}`);
    return `「되돌리기」 → 목록에 다시 보이고 서버 status=open (version ${srv.value.version})`;
  }, p);
  // A50 완료 칸에서 체크 해제
  await check('A50', async () => {
    const r = await until(async () => (await p.getByRole('checkbox', { name: 'c1 완료 해제' }).count()) > 0, 5000);
    if (!r.ok) throw new Error('완료 칸에 「c1 완료 해제」 가 없음');
    await p.getByRole('checkbox', { name: 'c1 완료 해제' }).click();
    const back = await waitRows(p, (rr) => rr.some((x) => x.title === 'c1' && x.cb?.label === 'c1 완료'), 5000);
    const srv = await until(async () => (await taskRow(t, 'c1')).status === 'open', SYNC_WAIT);
    if (!back.ok || !srv.ok) throw new Error(`목록에 다시 ${back.ok}, 서버 open ${srv.ok}`);
    return '완료 칸의 「c1 완료 해제」 → 목록에 다시 보이고 서버 open';
  }, p);
  // A46 끊긴 상태에서 연속 쓰기
  await check('A46', async () => {
    await ctx.setOffline(true);
    await sleep(500);
    await p.getByRole('checkbox', { name: 'c3 완료' }).click();
    await btn(p, '되돌리기').waitFor({ timeout: 3000 }); await sleep(300); await btn(p, '되돌리기').click();   // (a)
    await sleep(800);
    await quickAdd(p, 'c오프');                                                                                     // (b)
    await waitRows(p, (r) => r.some((x) => x.title === 'c오프'), 5000);
    await p.getByRole('checkbox', { name: 'c오프 완료' }).click(); await sleep(1200);
    await D4B.editTitleViaDetail(p, 'c1', 'c1수정'); await sleep(800);                                              // (c) 4B-1 이전: 상세로 고치고 닫기

    await p.getByRole('checkbox', { name: 'c1수정 완료' }).click(); await sleep(1500);
    await ctx.setOffline(false);
    const srv = await until(async () => {
      const a = await taskRow(t, 'c3'), b = await taskRow(t, 'c오프'), c = await taskRow(t, 'c1수정');
      return a?.status === 'open' && b?.status === 'completed' && c?.status === 'completed' ? [a, b, c] : null;
    }, SYNC_WAIT * 2);
    await sleep(2000);
    const conflict = await p.getByText(/다른 기기에서 바뀜|다른 기기/).count();
    const syncErr = await p.getByRole('group', { name: '동기화 오류' }).count();
    await shot(p, 'a46-after');
    if (!srv.ok || conflict || syncErr) throw new Error(`서버 ${JSON.stringify((srv.value ?? []).map((x) => x?.status))}, 다른 기기 안내 ${conflict}, 동기화 오류 ${syncErr}`);
    return '끊긴 동안 (a) 완료→되돌리기 (b) 추가→완료 (c) 제목 수정→완료 → 복구 뒤 서버 c3 open·c오프 completed·c1수정 completed, 다른 기기 안내·동기화 오류 없음';
  }, p);
  // A48 부모 완료 → 자손 모두, 되돌리기 → 부모만
  await check('A48', async () => {
    const pl = await ins(t, 'lists', { name: 'S4A2 부모', sort_order: 26 });
    const P0 = await ins(t, 'tasks', { title: 'P부모', list_id: pl.id, sort_order: 1 });
    const c1 = await ins(t, 'tasks', { title: 'P자1', list_id: pl.id, parent_id: P0.id, sort_order: 2 });
    await ins(t, 'tasks', { title: 'P자2', list_id: pl.id, parent_id: P0.id, sort_order: 3 });
    await ins(t, 'tasks', { title: 'P손자', list_id: pl.id, parent_id: c1.id, sort_order: 4 });
    await goList(p, 'S4A2 부모');
    await waitRows(p, (r) => r.some((x) => x.title === 'P부모'));
    await p.getByRole('checkbox', { name: 'P부모 완료' }).click();
    await btn(p, '되돌리기').waitFor({ timeout: 3000 });
    const all = await until(async () => { const r = (await rest(t, `tasks?select=title,status&list_id=eq.${pl.id}`)).json; return r.every((x) => x.status === 'completed') ? r : null; }, SYNC_WAIT);
    await btn(p, '되돌리기').click();
    const after = await until(async () => { const r = (await rest(t, `tasks?select=title,status&list_id=eq.${pl.id}`)).json; const m = Object.fromEntries(r.map((x) => [x.title, x.status])); return m['P부모'] === 'open' ? m : null; }, SYNC_WAIT);
    await sleep(1500);
    const m = Object.fromEntries((await rest(t, `tasks?select=title,status&list_id=eq.${pl.id}`)).json.map((x) => [x.title, x.status]));
    if (!all.ok || !after.ok || m['P자1'] !== 'completed' || m['P자2'] !== 'completed' || m['P손자'] !== 'completed') throw new Error(`모두 완료 ${all.ok}, 되돌린 뒤 ${JSON.stringify(m)}`);
    return `부모 완료 → 서버 부모·자식 둘·손자 모두 completed; 「되돌리기」 → ${JSON.stringify(m)}`;
  }, p);
  // A49 반복·노트
  // 5A 를 합친 뒤 갱신(계약 sprint-5A.md 3장·A21, 결정 ⑥): 옛 기대는 `aria-disabled=true`. 이제 누를 수 있고, 누르면 안내가 뜨며 서버는 그대로다.
  // 누름을 force 로 하거나 실패를 삼키지 않는다: 상자가 눌리지 않으면 여기서 실패한다.
  await check('A49', async () => {
    const rl = await ins(t, 'lists', { name: 'S4A2 반복', sort_order: 27 });
    await ins(t, 'tasks', { title: 'r반복', list_id: rl.id, start_local: D(0, 9), repeat_rule: 'RRULE:FREQ=DAILY', repeat_basis: 'due', sort_order: 1 });
    await ins(t, 'tasks', { title: 'n노트', list_id: rl.id, kind: 'note', sort_order: 2 });
    await goList(p, 'S4A2 반복');
    await waitRows(p, (r) => r.some((x) => x.title === 'n노트'));
    const rows = await screenRows(p);
    const rr = rows.find((x) => x.title === 'r반복'), nn = rows.find((x) => x.title === 'n노트');
    const NOTICE = '반복 할 일은 아직 완료할 수 없습니다.';
    const noticeOn = async () => (await nodes(p)).some((n) => n.all.includes(NOTICE) || n.label.includes(NOTICE));
    const cols = 'id,title,status,completed_at,start_local,repeat_rule,version';
    const rowsOf = async () => (await rest(t, `tasks?select=${cols}&list_id=eq.${rl.id}&order=title`)).json;
    const srv0 = await rowsOf();
    const noticeBefore = await noticeOn();
    await p.getByRole('checkbox', { name: 'r반복 완료', exact: true }).click({ timeout: 5000 });
    const notice = await until(noticeOn, 2500, 60);
    await shot(p, 'a49-notice');
    await sleep(SYNC_WAIT / 3);
    const srv1 = await rowsOf();
    const srv = srv1.find((x) => x.title === 'r반복');
    const cbAfter = (await screenRows(p)).find((x) => x.title === 'r반복')?.cb;
    const same = srv0?.length === 2 && JSON.stringify(srv0) === JSON.stringify(srv1);   // status·start_local·repeat_rule·version 그대로, 새 행 0
    if (!rr?.cb || rr.cb.disabled === 'true' || noticeBefore || !notice.ok || !cbAfter || cbAfter.checked === 'true' || cbAfter.label !== 'r반복 완료' || !nn || nn.cb || !same || srv?.status !== 'open' || srv.version !== 1)
      throw new Error(`반복 체크 상자 ${JSON.stringify(rr?.cb)} → 누른 뒤 ${JSON.stringify(cbAfter)}, 안내 누르기 전 ${noticeBefore}·뒤 ${notice.ok}, 노트 체크 상자 ${JSON.stringify(nn?.cb)}, 서버 같음 ${same} ${JSON.stringify(srv1)}`);
    return `반복 할 일 체크 상자를 누를 수 있고 누르면 「${NOTICE}」(${notice.ms}ms), 상자는 미완료 그대로, 서버 두 행의 상태·시작·규칙·version 그대로·새 행 0, 노트 행에 체크 상자 없음`;
  }, p);
  // A53 완료 칸 숨기기·보이기·더 불러오기
  await check('A53', async () => {
    const big = await ins(t, 'lists', { name: 'S4A2 완료51', sort_order: 28 });
    const now = new Date();
    const rowsIns = [];
    for (let i = 0; i < 51; i++) rowsIns.push({ title: `w${String(i).padStart(2, '0')}`, list_id: big.id, status: 'completed', completed_at: new Date(now - i * 60000).toISOString(), sort_order: i });
    await ins(t, 'tasks', rowsIns);
    const inb = (await rest(t, 'lists?select=id&is_inbox=eq.true')).json[0];
    await ins(t, 'tasks', { title: 'i완료', list_id: inb.id, status: 'completed', completed_at: now.toISOString(), sort_order: 1 });
    await L.openLoggedIn(p, openFlutter);
    await goList(p, 'S4A2 완료51');
    const sec = await until(async () => (await p.getByRole('group', { name: '완료 칸' }).count()) > 0 || (await btn(p, '완료됨 접기').count()) > 0, SYNC_WAIT);
    // 아래로 굴려 「더 불러오기」
    let more = false;
    for (let i = 0; i < 25 && !more; i++) { await p.mouse.move(800, 500); await p.mouse.wheel(0, 800); await sleep(300); more = (await btn(p, '더 불러오기').count()) > 0; }
    const before = await p.getByRole('checkbox', { name: /^w\d+ 완료 해제$/ }).count();
    if (more) { await btn(p, '더 불러오기').click(); await sleep(1200); }
    for (let i = 0; i < 10; i++) { await p.mouse.wheel(0, 800); await sleep(200); }
    const w50 = await p.getByRole('checkbox', { name: 'w50 완료 해제' }).count();
    await shot(p, 'a53-loadmore');
    // 숨기기
    await btn(p, '목록 옵션').click();
    await menuItem(p, '완료된 할일 숨기기').click();
    await sleep(1500);
    const sd = (await settings(t)).data.showCompleted;
    const hidden1 = (await p.getByRole('group', { name: '완료 칸' }).count()) + (await btn(p, '완료됨 접기').count());
    await goList(p, '기본함');
    await sleep(1200);
    const hidden2 = (await p.getByRole('group', { name: '완료 칸' }).count()) + (await btn(p, '완료됨 접기').count());
    await btn(p, '목록 옵션').click();
    const label2 = (await until(async () => (await menuItem(p, '완료된 할일 보이기').count()) > 0, 5000)).ok;
    await menuItem(p, '완료된 할일 보이기').click();
    await sleep(1500);
    const shown2 = await until(async () => (await p.getByRole('group', { name: '완료 칸' }).count()) + (await btn(p, '완료됨 접기').count()) > 0, 5000);
    await goList(p, 'S4A2 완료');
    const shown1 = await until(async () => (await p.getByRole('group', { name: '완료 칸' }).count()) + (await btn(p, '완료됨 접기').count()) > 0, 5000);
    const sd2 = (await settings(t)).data.showCompleted;
    if (!sec.ok || !more || w50 === 0 || sd !== false || hidden1 || hidden2 || !label2 || !shown2.ok || !shown1.ok || sd2 !== true)
      throw new Error(`완료 칸 ${sec.ok}, 더 불러오기 ${more} (누르기 전 보인 완료 ${before}), 누른 뒤 w50 ${w50}, showCompleted ${sd}, 숨긴 뒤 완료 칸 ${hidden1}/${hidden2}, 「보이기」 문구 ${label2}, 다시 보임 기본함 ${shown2.ok}·일반 ${shown1.ok}, showCompleted ${sd2}`);
    return `완료 51개 목록에 「더 불러오기」 → 51번째(w50) 보임; ⋮ 「완료된 할일 숨기기」 → showCompleted=false, 일반 목록·기본함 모두 완료 칸 없음, 문구 「완료된 할일 보이기」 → 기본함·다른 일반 목록 모두 완료 칸, showCompleted=true`;
  }, p);
  await ctx.close();
}

// ---------------------------------------------------------------------------------------------------
// 계정 ①: 목록 추가·편집(A27·A27b), 보관·삭제(A29·A30), 폴더(A31), 태그(A32·A33), 스마트 목록에 표시(A34), 입력 칸 이름(A63), 6장 화면 찍기
async function account1() {
  const acc = await R.signup('a1');
  const t = acc.token;
  await setVisible(t);
  const { ctx, p } = await newPage('a1');
  await L.login(p, acc.email, acc.password, openFlutter);
  await sleep(1500);
  const state = await ctx.storageState();
  const a63 = [];
  const nameInputOk = async (where, page = p) => {
    const tb = page.getByRole('textbox', { name: '이름', exact: true });
    const n = await tb.count();
    const aria = n ? await tb.first().getAttribute('aria-label') : null;
    a63.push(`${where} ${n}개(${aria ? 'aria-label 있음' : 'aria-label 없음'})`);
    return n === 1 && !!aria;
  };
  const openNewList = async (page) => {
    await ensureDrawer(page);
    await SEL.menuAdd(page).click();
    await btn(page, '새로 만들기').click();
    await until(async () => (await btn(page, '목록').count()) > 0, 5000);
    await btn(page, '목록').click();
    await waitScreen(page, '목록 추가');
    await sleep(500);
  };
  const pickFolder = async (page, name) => {
    if ((await btnStart(page, '폴더 선택').count()) === 0) await btn(page, '더 보기').or(page.getByText('더 보기', { exact: true })).first().click();
    await sleep(400);
    await btnStart(page, '폴더 선택').click();
    await sleep(600);
    await btn(page, `폴더 ${name}`).or(btn(page, name)).first().click();
    await sleep(600);
  };
  // A27 + A31 (폴더는 고르는 창에서 만든다)
  await check('A27', async () => {
    const errs = [];
    for (const [w, h] of [[500, 840], [900, 840]]) {
      await p.setViewportSize({ width: w, height: h });
      await sleep(800);
      await openNewList(p);
      const view = await nodes(p);
      const fullScreen = view.some((n) => (n.label === '목록 추가' || n.all.startsWith('목록 추가')) && n.w >= w - 2) || w >= 600;
      const has = ['닫기', '목록 저장'].map((n) => view.some((x) => x.all === n || x.label === n));
      const colors = ['없음', '빨강', '주황', '노랑', '연두', '초록', '파랑'].filter((c) => view.some((x) => x.all === `색상 ${c}` || x.label === `색상 ${c}`)).length;
      const saveDisabled = view.find((x) => x.all === '목록 저장')?.disabled;
      await shot(p, `a27-new-${w}`);
      if (!fullScreen || has.includes(false) || colors !== 7 || saveDisabled !== 'true') errs.push(`폭 ${w}: 전체 화면 ${fullScreen}, ×·✓ ${has}, 색 칩 ${colors}, 빈 이름 ✓ 비활성 ${saveDisabled}`);
      if (w === 500) await nameInputOk('목록 추가');
      await btn(p, '닫기').click();
      await sleep(800);
    }
    await p.setViewportSize({ width: 1280, height: 900 });
    await sleep(800);
    const n0 = (await rest(t, 'lists?select=id')).json.length;
    if ((await rest(t, 'lists?select=id')).json.length !== n0) errs.push('× 로 닫았는데 목록이 생김');
    // 만들기: 이름·빨강·폴더(고르는 창에서 「폴더 추가」)
    await openNewList(p);
    await L.typeIntoAny(p, nameField(p), '업무');
    await btn(p, '색상 빨강').click();
    await btn(p, '더 보기').or(p.getByText('더 보기', { exact: true })).first().click(); await sleep(500);
    await btnStart(p, '폴더 선택').click(); await sleep(600);
    const pickerView = await nodes(p);
    await btn(p, '폴더 추가').click(); await sleep(600);
    await nameInputOk('폴더 추가');
    await L.typeIntoAny(p, nameField(p), '프로젝트');
    await p.keyboard.press('Enter'); await sleep(1200);
    if ((await btn(p, '저장').count()) && (await SEL.nameInput(p).count())) { await btn(p, '저장').click(); await sleep(1000); }
    // 고르는 창으로 돌아오면 고른다
    if ((await btn(p, '폴더 프로젝트').count()) > 0) { await btn(p, '폴더 프로젝트').click(); await sleep(600); }
    await btn(p, '목록 저장').click();
    await sleep(2500);
    const row = await until(async () => { const r = await listRow(t, '업무'); return r?.group_id ? r : null; }, SYNC_WAIT);
    const grp = (await rest(t, 'list_groups?select=id,name')).json;
    const menuHas = (await menuRows(p)).some((r) => r.name === '업무');
    await goList(p, '업무');
    const empty = (await screenRows(p)).length === 0;
    const pol = row.value;
    if (!row.ok) errs.push(`서버 행 ${JSON.stringify(await listRow(t, '업무'))}`);
    else if (!/^#?[0-9a-fA-F]{6,8}$/.test(pol.color ?? '') || pol.smart_list_mode !== 1 || pol.sort_by !== 'custom' || pol.group_by !== 'none' || pol.group_id !== grp.find((g) => g.name === '프로젝트')?.id)
      errs.push(`서버 행 color ${pol.color}, smart ${pol.smart_list_mode}, ${pol.sort_by}/${pol.group_by}, group ${pol.group_id}`);
    if (!menuHas || !empty) errs.push(`메뉴 ${menuHas}, 빈 목록 ${empty}`);
    if (pickerView.some((n) => /^폴더 .*폴더/.test(n.all))) errs.push('고르는 창에 폴더 안 폴더 고르기');
    // 이름·색 바꾸기 → 메뉴·두 번째 브라우저
    const { ctx: cx, p: q } = await newPage('a1-second', { state });
    await L.openLoggedIn(q, openFlutter);
    await rowMenu(p, '업무');
    await menuItem(p, '편집').click();
    await waitScreen(p, '목록 편집');
    await sleep(400);
    await L.typeIntoAny(p, nameField(p), '업무2');
    await btn(p, '색상 파랑').click();
    await btn(p, '목록 저장').click();
    await sleep(2000);
    const r2 = await listRow(t, '업무2');
    const m1 = (await menuRows(p)).some((r) => r.name === '업무2');
    const m2 = await until(async () => (await menuRows(q)).some((r) => r.name === '업무2') || ((await SEL.menuOpen(q).count()) && (await SEL.menuOpen(q).click(), await sleep(500), (await menuRows(q)).some((r) => r.name === '업무2'))), SYNC_WAIT);
    await cx.close();
    if (!r2 || r2.color === pol?.color || !m1 || !m2.ok) errs.push(`편집 뒤 서버 ${r2?.color}, 메뉴 ${m1}, 두 번째 ${m2.ok}`);
    if (errs.length) throw new Error(errs.join('; '));
    return `폭 500 전체 화면·900 가운데 창 모두 ×·✓·이름·색 7칩·더 보기, 빈 이름 ✓ 비활성, × 로 닫으면 안 생김; 「업무」+빨강+폴더 「프로젝트」(고르는 창에서 추가) → 메뉴·빈 목록, 서버 color ${pol.color}·smart 1·custom/none·group_id; 이름·색 바꾸기 → 메뉴·두 번째 브라우저`;
  }, p);
  // A27b 목록 편집 화면 구성
  await check('A27b', async () => {
    await rowMenu(p, '업무2');
    await menuItem(p, '편집').click();
    await waitScreen(p, '목록 편집');
    await sleep(600);
    const v = await nodes(p);
    const txt = v.map((n) => n.all).join('\n');
    await shot(p, 'a27b-edit');
    const okEls = ['닫기', '목록 저장', '목록 옵션'].every((n) => v.some((x) => x.all === n || x.label === n)) && /폴더/.test(txt) && txt.includes('모든 작업');
    const noRows = !/보기 유형|새로운 멤버 초대하기|목록 유형/.test(txt);
    const nameOk = await nameInputOk('목록 편집');
    await btn(p, '닫기').click(); await sleep(700);
    if (!okEls || !noRows) throw new Error(`×·✓·⋮·폴더·모든 작업 ${okEls}, 없는 줄 ${noRows}, 이름 칸 ${nameOk}`);
    return '「목록 편집」 ×·✓·⋮·이름·색·폴더 값·「스마트 목록에 표시」 모든 작업이 처음부터 보임, 보기 유형·멤버 초대·목록 유형 줄 없음';
  }, p);
  // A31 폴더: 목록 둘 넣기·이름 바꾸기·삭제
  await check('A31', async () => {
    const l2 = await ins(t, 'lists', { name: '둘째', sort_order: 40 });
    await L.openLoggedIn(p, openFlutter);
    await rowMenu(p, '둘째'); await menuItem(p, '편집').click(); await sleep(800);
    await btnStart(p, '폴더 선택').click(); await sleep(600);
    await btn(p, '폴더 프로젝트').click(); await sleep(500);
    await btn(p, '목록 저장').click(); await sleep(2000);
    const inFolder = await until(async () => (await listRow(t, '둘째'))?.group_id, SYNC_WAIT);
    const rows = await menuRows(p);
    const fRow = rows.find((r) => r.name === '프로젝트');
    const under = rows.filter((r) => ['업무2', '둘째'].includes(r.name)).every((r) => r.x > fRow.x + 4 || r.y > fRow.y);
    await rowMenu(p, '프로젝트');
    const fmItems = (await nodes(p)).filter((n) => ['편집', '보관', '이름 바꾸기', '삭제', '고정'].includes(n.all)).map((n) => n.all);
    await menuItem(p, '이름 바꾸기').click(); await sleep(600);
    const nameOk = await nameInputOk('폴더 이름 바꾸기');
    await L.typeIntoAny(p, nameField(p), '프로젝트2');
    await p.keyboard.press('Enter'); await sleep(1500);
    const rn = await until(async () => (await rest(t, 'list_groups?select=name')).json.some((g) => g.name === '프로젝트2'), SYNC_WAIT);
    await rowMenu(p, '프로젝트2'); await menuItem(p, '삭제').click(); await sleep(600);
    await btn(p, '확인').click(); await sleep(2000);
    const out = await until(async () => { const a = await listRow(t, '업무2'), b = await listRow(t, '둘째'); return a && b && !a.group_id && !b.group_id; }, SYNC_WAIT);
    const stillMenu = (await menuRows(p)).filter((r) => ['업무2', '둘째'].includes(r.name)).length;
    void l2;
    if (!inFolder.ok || !under || !rn.ok || !out.ok || stillMenu !== 2 || fmItems.includes('보관') || fmItems.includes('편집'))
      throw new Error(`넣기 ${inFolder.ok}, 폴더 아래 ${under}, 이름 바꾸기 ${rn.ok}, 삭제 뒤 group_id 비움 ${out.ok}, 메뉴에 남음 ${stillMenu}, 폴더 메뉴 ${fmItems}, 이름 칸 ${nameOk}`);
    return `목록 둘을 고르는 창으로 폴더에 넣음 → 메뉴에서 폴더 아래, 폴더 메뉴 ${fmItems.join('·')}, 이름 바꾸기 → 서버 이름, 삭제 → 두 목록 group_id 비고 메뉴에 남음`;
  }, p);
  // A32 태그 만들기·공백·대소문자
  await check('A32', async () => {
    await SEL.menuAdd(p).click(); await btn(p, '새로 만들기').click(); await sleep(400);
    await btn(p, '태그').click(); await sleep(600);
    const nameOk = await nameInputOk('새로 만들기 → 태그');
    await L.typeIntoAny(p, nameField(p), ' Work ');
    await btn(p, '저장').click(); await sleep(1500);
    const s1 = await until(async () => (await rest(t, 'tags?select=name')).json.some((x) => x.name === 'Work'), SYNC_WAIT);
    await SEL.menuAdd(p).click(); await btn(p, '새로 만들기').click(); await sleep(400);
    await btn(p, '태그').click(); await sleep(600);
    await L.typeIntoAny(p, nameField(p), 'work');
    await btn(p, '저장').click(); await sleep(1200);
    const notice = await p.getByText('이미 있는 태그 이름입니다.', { exact: true }).count();
    await shot(p, 'a32-dup');
    for (let i = 0; i < 2 && (await SEL.nameInput(p).count()); i++) await p.keyboard.press('Escape');
    await sleep(2500);
    const srv = (await rest(t, 'tags?select=name')).json.filter((x) => /^work$/i.test(x.name));
    if (!(await SEL.row(p, 'Work').count())) { await SEL.row(p, '태그').click(); await sleep(600); }
    const menuTags = (await menuRows(p)).filter((r) => /^work$/i.test(r.name));
    if (!s1.ok || !notice || srv.length !== 1 || menuTags.length !== 1) throw new Error(`Work 저장 ${s1.ok}, 중복 안내 ${notice}, 서버 ${JSON.stringify(srv)}, 메뉴 ${menuTags.length}, 이름 칸 ${nameOk}`);
    return '「 Work 」 → 서버 「Work」, 「work」 → 안내 「이미 있는 태그 이름입니다.」·서버 1개·메뉴 태그 아래 1개';
  }, p);
  // A33 태그 이름 바꾸기(고정 유지)·삭제 → 할 일 두 개
  await check('A33', async () => {
    const inb = (await rest(t, 'lists?select=id&is_inbox=eq.true')).json[0];
    await ins(t, 'tasks', { title: 'tg1', list_id: inb.id, tags: ['Work'], sort_order: 1 });
    await ins(t, 'tasks', { title: 'tg2', list_id: inb.id, tags: ['Work'], sort_order: 2 });
    await L.openLoggedIn(p, openFlutter);
    if (!(await SEL.row(p, 'Work').count())) { await SEL.row(p, '태그').click(); await sleep(600); }
    await rowMenu(p, 'Work');
    await menuItem(p, '고정').click(); await sleep(1500);
    await rowMenu(p, 'Work');
    await menuItem(p, '이름 바꾸기').click(); await sleep(600);
    const nameOk = await nameInputOk('태그 이름 바꾸기');
    await L.typeIntoAny(p, nameField(p), 'Job');
    await p.keyboard.press('Enter'); await sleep(2500);
    const ren = await until(async () => { const r = (await rest(t, 'tasks?select=title,tags&title=in.(tg1,tg2)')).json; return r.every((x) => x.tags.includes('Job')) ? r : null; }, SYNC_WAIT);
    const pins = (await rest(t, 'pins?select=type,ref_id')).json;
    const pinned = (await menuRows(p)).filter((r) => r.name === 'Job').length;
    if (!(await SEL.row(p, 'Job').count())) { await SEL.row(p, '태그').click(); await sleep(600); }
    await SEL.row(p, 'Job').first().click(); await sleep(1500);
    const tv = titlesOf(await screenRows(p));
    await rowMenu(p, 'Job');
    await menuItem(p, '삭제').click(); await sleep(600);
    await btn(p, '확인').click(); await sleep(2500);
    const del = await until(async () => { const r = (await rest(t, 'tasks?select=title,tags&title=in.(tg1,tg2)')).json; return r.every((x) => x.tags.length === 0) ? r : null; }, SYNC_WAIT);
    if (!ren.ok || !pins.some((x) => x.ref_id === 'Job') || pinned < 1 || JSON.stringify(tv.sort()) !== JSON.stringify(['tg1', 'tg2']) || !del.ok)
      throw new Error(`이름 바꾸기 반영 ${ren.ok}, 고정 ${JSON.stringify(pins)}, 메뉴 Job 줄 ${pinned}, 태그 보기 ${tv}, 삭제 반영 ${del.ok}, 이름 칸 ${nameOk}`);
    return '고정한 태그 Work → Job: 두 할 일 tags 에 Job, 고정 ref_id=Job(메뉴 고정 줄 이름 Job), 태그 보기에 tg1·tg2; 삭제 → 두 할 일 tags 비움';
  }, p);
  // A34 스마트 목록에 표시
  await check('A34', async () => {
    const sl = await ins(t, 'lists', { name: '스마트', sort_order: 50 });
    await ins(t, 'tasks', { title: 's오늘', list_id: sl.id, start_local: localTs(dayOf(0)), is_all_day: true, sort_order: 1 });
    const m2 = await ins(t, 'lists', { name: '모드2', sort_order: 51, smart_list_mode: 2 });
    await L.openLoggedIn(p, openFlutter);
    await rowMenu(p, '스마트'); await menuItem(p, '편집').click(); await sleep(800);
    await btnStart(p, '스마트 목록에 표시').click(); await sleep(700);
    const txt = (await nodes(p)).map((n) => n.all).join('\n');
    const guide = txt.includes('“모두”, “오늘”, “내일”, “최근 7일”과 같은 스마트 목록에 표시할 작업을 선택하세요.');
    const two = ['모든 작업', '표시하지 않음'].every((x) => txt.includes(x));
    await shot(p, 'a34-dialog');
    await p.getByRole('radio', { name: '표시하지 않음' }).or(btn(p, '표시하지 않음')).first().click(); await sleep(600);
    await btn(p, '목록 저장').click(); await sleep(2000);
    const m3 = await until(async () => (await listRow(t, '스마트')).smart_list_mode === 3, SYNC_WAIT);
    await goList(p, '오늘'); await sleep(1500);
    const hidden = !(await screenRows(p)).some((x) => x.title === 's오늘');
    await rowMenu(p, '스마트'); await menuItem(p, '편집').click(); await sleep(800);
    await btnStart(p, '스마트 목록에 표시').click(); await sleep(600);
    await p.getByRole('radio', { name: '모든 작업' }).or(btn(p, '모든 작업')).first().click(); await sleep(600);
    await btn(p, '목록 저장').click(); await sleep(2000);
    const m1 = await until(async () => (await listRow(t, '스마트')).smart_list_mode === 1, SYNC_WAIT);
    await goList(p, '오늘');
    const back = await waitRows(p, (r) => r.some((x) => x.title === 's오늘'), 5000);
    await rowMenu(p, '모드2'); await menuItem(p, '편집').click(); await sleep(800);
    const shows = (await nodes(p)).map((n) => n.all).join('\n').includes('모든 작업');
    await btn(p, '목록 저장').click(); await sleep(2000);
    const still2 = (await listRow(t, '모드2')).smart_list_mode;
    void m2;
    if (!guide || !two || !m3.ok || !hidden || !m1.ok || !back.ok || !shows || still2 !== 2) throw new Error(`설명 ${guide}, 두 선택지 ${two}, →3 ${m3.ok}, 오늘에서 빠짐 ${hidden}, →1 ${m1.ok}, 다시 보임 ${back.ok}, 2 행 「모든 작업」 ${shows}, 저장 뒤 ${still2}`);
    return '창에 큰따옴표 설명·「모든 작업」·「표시하지 않음」; 표시하지 않음 → smart_list_mode 3·오늘에서 빠짐; 모든 작업 → 1·다시 보임; 저장값 2 는 「모든 작업」으로 보이고 열고 저장해도 2';
  }, p);
  // A29 보관·A30 삭제
  await check('A29', async () => {
    const al = await ins(t, 'lists', { name: '보관대상', sort_order: 60 });
    await ins(t, 'tasks', { title: 'a보관할일', list_id: al.id, start_local: localTs(dayOf(0)), is_all_day: true, sort_order: 1 });
    await L.openLoggedIn(p, openFlutter);
    await goList(p, '오늘');
    const before = await waitRows(p, (r) => r.some((x) => x.title === 'a보관할일'), SYNC_WAIT);
    await rowMenu(p, '보관대상', { right: false });   // 길게 누르기
    const items = (await nodes(p)).filter((n) => ['고정', '편집', '보관', '삭제', '이름 바꾸기'].includes(n.all)).map((n) => n.all);
    await menuItem(p, '보관').click(); await sleep(700);
    const guide = (await nodes(p)).some((n) => n.all.includes("보관된 경우 이 목록은 왼쪽 패널에 표시되지 않는다. 이 목록에 있는 작업과 노트는 '모두' 및 기타 스마트 목록에 표시되지 않는다"));
    const exact = await p.getByText("보관된 경우 이 목록은 왼쪽 패널에 표시되지 않는다. 이 목록에 있는 작업과 노트는 '모두' 및 기타 스마트 목록에 표시되지 않는다", { exact: true }).count();
    await shot(p, 'a29-confirm');
    await btn(p, '확인').click(); await sleep(2000);
    const closed = await until(async () => (await listRow(t, '보관대상')).is_closed, SYNC_WAIT);
    const inMenu = (await menuRows(p)).some((r) => r.name === '보관대상');
    const gone = await waitRows(p, (r) => !r.some((x) => x.title === 'a보관할일'), 5000);
    await goList(p, '전체'); await sleep(1500);
    const goneAll = !(await screenRows(p)).some((x) => x.title === 'a보관할일');
    await rowMenu(p, '기본함');
    const inboxItems = (await nodes(p)).filter((n) => ['고정', '편집', '보관', '삭제'].includes(n.all)).map((n) => n.all);
    await menuItem(p, '보관').click(); await sleep(800);
    const inboxNotice = await textCount(p, '기본 목록은 보관할 수 없습니다');
    await sleep(1500);
    const inboxStill = (await menuRows(p)).some((r) => r.name === '기본함') && !(await rest(t, 'lists?select=is_closed&is_inbox=eq.true')).json[0].is_closed;
    if (!before.ok || !guide || !exact || !closed.ok || inMenu || !gone.ok || !goneAll || !inboxNotice || !inboxStill || inboxItems.includes('삭제'))
      throw new Error(`준비 ${before.ok}, 길게 누르기 메뉴 ${items}, 설명 ${guide}/정확 ${exact}, 서버 보관 ${closed.ok}, 메뉴에 남음 ${inMenu}, 오늘에서 빠짐 ${gone.ok}, 전체에서 빠짐 ${goneAll}, 기본함 메뉴 ${inboxItems}, 안내 ${inboxNotice}, 기본함 그대로 ${inboxStill}`);
    return `길게 누르기 메뉴 ${items.join('·')} → 보관 → 확인 창에 spec 문구 글자 그대로 → 서버 is_closed, 메뉴·오늘·전체에서 빠짐; 기본함 메뉴 ${inboxItems.join('·')}(삭제 없음) → 「기본 목록은 보관할 수 없습니다」, 기본함 그대로`;
  }, p);
  await check('A30', async () => {
    const dl = await ins(t, 'lists', { name: '삭제대상', sort_order: 61 });
    const pp = await ins(t, 'tasks', { title: 'x부모', list_id: dl.id, sort_order: 1 });
    await ins(t, 'tasks', { title: 'x자식', list_id: dl.id, parent_id: pp.id, sort_order: 2 });
    await L.openLoggedIn(p, openFlutter);
    await rowMenu(p, '삭제대상');
    await menuItem(p, '삭제').click(); await sleep(700);
    await shot(p, 'a30-confirm');
    await btn(p, '확인').click(); await sleep(2500);
    const srv = await until(async () => { const r = (await rest(t, 'tasks?select=title,deleted_at,parent_id,list_id&title=in.(x부모,x자식)')).json; return r.length === 2 && r.every((x) => x.deleted_at) ? r : null; }, SYNC_WAIT);
    const inMenu = (await menuRows(p)).some((r) => r.name === '삭제대상');
    await goList(p, '기본함'); await sleep(1200);
    const inInbox = (await screenRows(p)).some((x) => /^x(부모|자식)$/.test(x.title));
    const child = (srv.value ?? []).find((x) => x.title === 'x자식');
    if (!srv.ok || inMenu || inInbox || child?.parent_id) throw new Error(`서버 ${JSON.stringify(srv.value)}, 메뉴 ${inMenu}, 기본함 ${inInbox}`);
    return '길게 누르기 → 삭제 → 확인 → 메뉴에서 사라짐, 기본함에 안 생김, REST 두 할 일 deleted_at 있음·자식 parent_id 없음 (기본함 메뉴에 「삭제」 없음은 A29)';
  }, p);
  info('A63', a63.join(' / '));
  if (a63.length && a63.every((x) => /1개\(aria-label 있음\)/.test(x))) pass('A63', `(웹) 이름 칸 ${a63.length}곳 모두 textbox 「이름」 하나·aria-label 있음 (안드로이드 content-desc 는 H6 뒤)`);
  else fail('A63', `(웹) ${a63.join(' / ')}`);
  await ctx.close();
  // 6장 원본 비교용 화면 (⑤ 데이터, 계정 ① 에 더한다). 앞 검사의 할 일(tg1·tg2 등)은 지워 원본 데이터와 맞춘다.
  const leftovers = ((await rest(t, 'tasks?select=id')).json ?? []).map((x) => x.id);
  if (leftovers.length) await rpc(t, 'purge_tasks', { p_task_ids: leftovers, p_skip_trash: true });
  await captureShots(t, state).catch((e) => info('SHOT', `화면 찍기 실패: ${first(e)}`));
}

// 검수 2회차: A55 ⋮ 위치를 잰다(목록 옵션 단추 상자의 가운데 x, 화면 폭 대비). 원본 03-inbox 의 ⋮ 가운데 ≈385dp(411 폭). optPos 는 파일 머리에 둔다(TDZ).
async function measureOpt(p, where) {
  const b = await btn(p, '목록 옵션').first().boundingBox().catch(() => null);
  const vw = p.viewportSize().width;
  optPos.push(`${where} ${b ? `가운데 x ${Math.round(b.x + b.width / 2)}/${vw}, 오른쪽 여백 ${Math.round(vw - b.x - b.width)}` : '없음'}`);
}
async function captureShots(t, state) {
  const per = await ins(t, 'lists', { name: 'Personal', sort_order: 1, color: null });
  const g = await ins(t, 'list_groups', { name: 'Project', sort_order: 2 });
  const work = await ins(t, 'lists', { name: 'Work', group_id: g.id, sort_order: 3 });
  const inb = (await rest(t, 'lists?select=id&is_inbox=eq.true')).json[0];
  await ins(t, 'tasks', { title: 'Groceries', list_id: inb.id, priority: 5, start_local: localTs(dayOf(0)), is_all_day: true, content: 'milk, eggs', sort_order: 3 });
  await ins(t, 'tasks', { title: 'Return book', list_id: inb.id, start_local: localTs(dayOf(1)), is_all_day: true, sort_order: 2 });
  await ins(t, 'tasks', { title: 'Workout', list_id: inb.id, tags: ['home'], sort_order: 1 });
  const wr = await ins(t, 'tasks', { title: 'Write report', list_id: work.id, priority: 3, start_local: localTs(dayOf(0)), is_all_day: true, sort_order: 1, is_collapsed: true });
  await ins(t, 'tasks', { title: 'Research', list_id: work.id, parent_id: wr.id, sort_order: 2 });
  await ins(t, 'tasks', { title: 'Trip prep', list_id: per.id, kind: 'checklist', tags: ['important'], sort_order: 1 });
  await ins(t, 'tasks', { title: 'Meeting notes', list_id: per.id, kind: 'note', sort_order: 2 });
  await ins(t, 'tags', { name: 'important', sort_order: 1 }).catch(() => {});
  await ins(t, 'tags', { name: 'home', sort_order: 2 }).catch(() => {});
  // Work 를 빨강, Personal 을 파랑으로 — 값은 앱의 칩 값(policies.dart listColorChoices)을 읽어 쓴다(원본 캡처 02-menu·04-today)
  const pol = (await import('node:fs')).readFileSync(join(L.ROOT, 'app/lib/core/rules/policies/policies.dart'), 'utf8');
  const colorOf = (n) => (pol.match(new RegExp(`'${n}':\\s*'(#[0-9A-Fa-f]{6,8})'`)) ?? [])[1];
  await patch(t, 'lists', `id=eq.${work.id}`, { color: colorOf('빨강') ?? null });
  await patch(t, 'lists', `id=eq.${per.id}`, { color: colorOf('파랑') ?? null });
  // 앞 검사의 목록·태그를 숨겨 원본 데이터와 맞춘다(보관)
  for (const n of ['업무2', '둘째', '스마트', '모드2']) { const r = await listRow(t, n); if (r) await patch(t, 'lists', `id=eq.${r.id}`, { is_closed: true }); }
  for (const tg of (await rest(t, 'tags?select=name')).json) if (!['important', 'home'].includes(tg.name)) await rpc(t, 'delete_tag', { p_name: tg.name });
  const { ctx, p } = await newPage('shot', { w: 411, h: 840, dpr: 2.625, state });
  await L.openLoggedIn(p, openFlutter);
  await goList(p, '기본함');
  await waitRows(p, (r) => r.some((x) => x.title === 'Groceries'), SYNC_WAIT);
  await sleep(1500);
  await shot(p, 'shot-03-inbox');
  await measureOpt(p, '411 기본함');
  await SEL.menuOpen(p).click(); await sleep(1200);
  await shot(p, 'shot-02-menu');
  writeFileSync(join(ART, 'sprint-4A-2-shot-02-menu-rows.json'), JSON.stringify(await menuRows(p)));
  await p.keyboard.press('Escape'); await sleep(700);
  await btn(p, '목록 옵션').click(); await sleep(800);
  await shot(p, 'shot-09-sort-menu');
  await btn(p, '그룹 및 정렬').or(p.getByRole('menuitem', { name: '그룹 및 정렬' })).first().click(); await sleep(1200);
  await shot(p, 'shot-09b-sort-panel');
  await closeSheet(p);
  for (const [name, file] of [['오늘', '04-today'], ['다음 7일', '05-next7']]) { await goList(p, name); await sleep(2000); await shot(p, `shot-${file}`); await measureOpt(p, `411 ${name}`); }
  await goList(p, '태그'); await sleep(500); await SEL.row(p, 'home').first().click(); await sleep(2000); await shot(p, 'shot-07-tag'); await measureOpt(p, '411 태그 home');
  await goList(p, 'Project'); await sleep(1000);
  if ((await btn(p, 'Write report 펼치기').count())) { await btn(p, 'Write report 펼치기').click(); await sleep(800); }
  await shot(p, 'shot-08-group');
  await measureOpt(p, '411 폴더 Project');
  await SEL.menuOpen(p).click(); await sleep(600);
  await SEL.menuAdd(p).click(); await btn(p, '새로 만들기').click(); await sleep(400); await btn(p, '목록').click(); await sleep(1500);
  await shot(p, 'shot-20-list-new');
  await btn(p, '닫기').click(); await sleep(800);
  if (!(await SEL.row(p, 'Work').count())) { await SEL.menuOpen(p).click(); await sleep(600); }
  if (!(await SEL.row(p, 'Work').count())) { await SEL.row(p, 'Project').first().click(); await sleep(600); }
  await rowMenu(p, 'Work', { right: false }); await menuItem(p, '편집').click(); await sleep(1500);
  await shot(p, 'shot-21-list-edit');
  await btnStart(p, '스마트 목록에 표시').click(); await sleep(1200);
  await shot(p, 'shot-21b-list-smart-option');
  await ctx.close();
  {
    const { ctx: c3, p: w } = await newPage('opt-1280', { w: 1280, h: 900, dpr: 1, state });
    await L.openLoggedIn(w, openFlutter);
    await goList(w, '기본함'); await sleep(1500);
    await measureOpt(w, '1280 기본함');
    await shot(w, 'r2-a55-1280-inbox');
    await c3.close();
  }
  info('A55', `⋮ 위치: ${optPos.join(' / ')} (원본 03-inbox ≈385/411)`);
  await ctx.close().catch(() => {});
  info('SHOT', 'artifacts/sprint-4A-2-shot-{02-menu,03-inbox,04-today,05-next7,07-tag,08-group,09-sort-menu,09b-sort-panel,20-list-new,21-list-edit,21b-list-smart-option}.png');
}

// ---------------------------------------------------------------------------------------------------
// 계정 ②: 목록 개수 한도(A28) + A64 목록 한도 문구 (set_plan(pro) 앞)
async function account2() {
  const acc = await R.signup('a2');
  const t = acc.token;
  for (let k = 1; k <= 8; k++) await ins(t, 'lists', { name: `L${k}`, sort_order: k });
  const { ctx, p } = await newPage('a2');
  await L.login(p, acc.email, acc.password, openFlutter);
  await until(async () => (await menuRows(p)).some((r) => r.name === 'L8'), SYNC_WAIT);
  const make = async (name) => {
    await ensureDrawer(p);
    await SEL.menuAdd(p).click(); await btn(p, '새로 만들기').click(); await sleep(400);
    await btn(p, '목록').click(); await waitScreen(p, '목록 추가'); await sleep(400);
    await L.typeIntoAny(p, nameField(p), name);
    await btn(p, '목록 저장').click();
    await sleep(3000);
  };
  const LIMIT_TEXT = '무료 목록의 개수 제한에 도달했습니다.';
  const codeOnScreen = async () => p.evaluate(() => [...document.querySelectorAll('flt-semantics')].some((n) => /LIMIT_EXCEEDED|VALIDATION|PT4|\bcode\b/.test(n.innerText || '') || /LIMIT_EXCEEDED|VALIDATION|PT4/.test(n.getAttribute('aria-label') || '')));
  await check('A28', async () => {
    await make('L9');
    const n9 = await until(async () => !!(await listRow(t, 'L9')), SYNC_WAIT);
    await make('L10');
    const txt = await until(async () => await hasText(p, LIMIT_TEXT), SYNC_WAIT);
    await shot(p, 'a28-limit');
    const code1 = await codeOnScreen();
    await sleep(2000);
    const srv10 = await listRow(t, 'L10');
    const menu10 = (await menuRows(p)).some((r) => r.name === 'L10');
    await L.openLoggedIn(p, openFlutter); await sleep(2000);
    const menu10b = (await menuRows(p)).some((r) => r.name === 'L10');
    if (txt.ok && !code1) pass('A64(목록)', `목록 한도 거절 화면 글자 「${LIMIT_TEXT}」·코드 글자 없음 (set_plan(pro) 앞)`);
    else fail('A64(목록)', `문구 ${txt.ok}, 코드 글자 ${code1}`);
    // 화면으로 보관 → 하나 더 → 또 하나
    await rowMenu(p, 'L1'); await menuItem(p, '보관').click(); await sleep(600); await btn(p, '확인').click(); await sleep(2500);
    const arch = await until(async () => (await listRow(t, 'L1'))?.is_closed, SYNC_WAIT);
    await make('L11');
    const n11 = await until(async () => !!(await listRow(t, 'L11')), SYNC_WAIT);
    await make('L12');
    const txt2 = await until(async () => await hasText(p, LIMIT_TEXT), SYNC_WAIT);
    await sleep(2000);
    const srv12 = await listRow(t, 'L12');
    const menu12 = (await menuRows(p)).some((r) => r.name === 'L12');
    // pro
    const sp = await rpc(t, 'set_plan', { p_new_plan: 'pro' });
    await L.openLoggedIn(p, openFlutter); await sleep(1500);
    await make('L13');
    const n13 = await until(async () => !!(await listRow(t, 'L13')), SYNC_WAIT);
    if (!n9.ok || !txt.ok || code1 || srv10 || menu10 || menu10b || !arch.ok || !n11.ok || !txt2.ok || srv12 || menu12 || !sp.ok || !n13.ok)
      throw new Error(`9번째 ${n9.ok}, 10번째 문구 ${txt.ok}·코드 ${code1}·서버 ${!!srv10}·메뉴 ${menu10}/${menu10b}, 화면 보관 ${arch.ok}, 보관 뒤 하나 ${n11.ok}, 또 하나 문구 ${txt2.ok}·서버 ${!!srv12}·메뉴 ${menu12}, set_plan ${sp.status}, pro 뒤 ${n13.ok}`);
    return `9번째(화면) 생김; 10번째 → 「${LIMIT_TEXT}」(코드 글자 없음), 서버·메뉴·새로고침 뒤 없음; 화면으로 L1 보관 → L11 생김 → L12 다시 같은 문구·서버·메뉴 없음; set_plan(pro)+새로고침 → L13 생김`;
  }, p);
  await ctx.close();
}

// ---------------------------------------------------------------------------------------------------
// 계정 ④: A28b 서버 거절 경로, A51 미완료 98+1, A64 할 일 한도·400 VALIDATION
async function account4() {
  const acc = await R.signup('a4');
  const t = acc.token;
  const first4 = await ins(t, 'lists', { name: 'M1', sort_order: 1 });
  for (let k = 2; k <= 8; k++) await ins(t, 'lists', { name: `M${k}`, sort_order: k });
  const LIMIT_TEXT = '무료 목록의 개수 제한에 도달했습니다.';
  const { ctx, p } = await newPage('a4', { w: 411, h: 840 });
  await L.login(p, acc.email, acc.password, openFlutter);
  await until(async () => { if ((await SEL.menuOpen(p).count()) && !(await SEL.row(p, 'M8').count())) { await SEL.menuOpen(p).click(); await sleep(600); } return (await menuRows(p)).some((r) => r.name === 'M8'); }, SYNC_WAIT);
  const makeOffline = async (name, keepDrawer) => {
    if (!(await SEL.menuAdd(p).count())) { await SEL.menuOpen(p).click(); await sleep(700); }
    await SEL.menuAdd(p).click(); await btn(p, '새로 만들기').click(); await sleep(400);
    await btn(p, '목록').click(); await waitScreen(p, '목록 추가'); await sleep(400);
    await L.typeIntoAny(p, nameField(p), name);
    await btn(p, '목록 저장').click(); await sleep(1500);
    const drawerOpen = async () => (await SEL.menu(p).count()) > 0 && (await SEL.menuAdd(p).count()) > 0;
    if (keepDrawer && !(await drawerOpen())) { await SEL.menuOpen(p).click(); await sleep(800); }
    if (!keepDrawer && (await drawerOpen())) { await p.keyboard.press('Escape'); await sleep(800); }
    return drawerOpen();
  };
  await check('A28b', async () => {
    const res = [];
    try {
    for (const [round, keepDrawer, srvName, appName] of [[1, true, 'SRV9', 'APP9'], [2, false, 'SRV9b', 'APP9b']]) {
      if (round === 2) {
        await patch(t, 'lists', `name=eq.M2`, { is_closed: true });
        await L.openLoggedIn(p, openFlutter); await sleep(2000);
      }
      await ctx.setOffline(true); await sleep(500);
      const drawer = await makeOffline(appName, keepDrawer);
      const localRow = (await menuRows(p)).some((r) => r.name === appName) || !keepDrawer;
      await ins(t, 'lists', { name: srvName, sort_order: 9 });
      await ctx.setOffline(false);
      const txt = await until(async () => await hasText(p, LIMIT_TEXT), SYNC_WAIT * 2, 200);
      await shot(p, `a28b-round${round}`);
      const where = await p.evaluate((t) => { const n = [...document.querySelectorAll('flt-semantics')].filter((x) => (x.innerText || '').includes(t)); return n.map((x) => x.getAttribute('aria-label') || (x.innerText || '').slice(0, 20)).join('|'); }, LIMIT_TEXT);
      const errNode = await p.getByRole('group', { name: '동기화 오류' }).count() + await p.locator('flt-semantics[aria-label="동기화 오류"]').count();
      const code = await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].some((n) => /LIMIT_EXCEEDED/.test(n.innerText || '')));
      await sleep(2000);
      if (!keepDrawer && (await SEL.menuOpen(p).count())) { await SEL.menuOpen(p).click(); await sleep(700); }
      const ghost = (await menuRows(p)).some((r) => r.name === appName);
      const srv = (await rest(t, `lists?select=name&name=in.(${appName},${srvName})`)).json.map((x) => x.name);
      await L.openLoggedIn(p, openFlutter); await sleep(2000);
      if ((await SEL.menuOpen(p).count()) && !(await SEL.menuAdd(p).count())) { await SEL.menuOpen(p).click(); await sleep(700); }
      const ghost2 = (await menuRows(p)).some((r) => r.name === appName);
      res.push({ round, drawer, localRow, txt: txt.ok, where, errNode, code, ghost, ghost2, srv });
    }
    } finally { await ctx.setOffline(false); }
    await ctx.setOffline(false);
    const bad = res.filter((r) => !r.txt || r.code || r.ghost || r.ghost2 || r.srv.length !== 1 || r.drawer !== (r.round === 1));
    info('A28b', JSON.stringify(res));
    if (bad.length) throw new Error(`회차 ${JSON.stringify(bad)}`);
    return `오프라인에서 화면으로 9번째 + 그 사이 REST 로 서버 9번째 → 복구 때 서버 거절: (서랍 열림) 「${LIMIT_TEXT}」 ${res[0].where}, (서랍 닫힘, REST 보관으로 슬롯 비움) ${res[1].where}; 코드 글자 0, 화면으로 만든 줄 사라짐(새로고침 뒤에도), 서버에는 REST 행만`;
  }, p);
  await p.setViewportSize({ width: 1280, height: 900 });
  // A51 미완료 98 + 완료 1
  const tl = first4;
  const done = await ins(t, 'tasks', { title: 'q완료', list_id: tl.id, sort_order: 0 });
  const r1 = await rpc(t, 'set_task_status', { p_task_id: done.id, p_expected_version: done.version, p_new_status: 'completed', p_completed_at: new Date().toISOString() });
  if (!r1.ok) info('A51', `준비 R1 HTTP ${r1.status} ${r1.text.slice(0, 120)}`);
  const bulk = [];
  for (let i = 0; i < 98; i++) bulk.push({ title: `q${String(i).padStart(2, '0')}`, list_id: tl.id, sort_order: i + 1 });
  await ins(t, 'tasks', bulk);
  await check('A51', async () => {
    const st = (await taskRow(t, 'q완료')).status;
    if (st !== 'completed') throw new Error(`준비: q완료 status ${st}`);
    await L.openLoggedIn(p, openFlutter);
    await goList(p, 'M1');
    await waitRows(p, (r) => r.length > 5);
    let cb = false;
    for (let i = 0; i < 40 && !cb; i++) { await p.mouse.move(800, 500); await p.mouse.wheel(0, 900); await sleep(250); cb = (await p.getByRole('checkbox', { name: 'q완료 완료 해제' }).count()) > 0; }
    if (!cb) throw new Error('완료 칸에서 「q완료 완료 해제」를 찾지 못함');
    await p.getByRole('checkbox', { name: 'q완료 완료 해제' }).click();
    await sleep(3000);
    const srv = (await taskRow(t, 'q완료')).status;
    const notice = await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((n) => n.getAttribute('aria-label') || '').filter((l) => /동기화 오류|저장 오류|동기화 안내/.test(l)));
    const still = (await p.getByRole('checkbox', { name: 'q완료 완료 해제' }).count()) > 0;
    // 97 이면 해제된다
    const one = (await taskRow(t, 'q97'));
    await rpc(t, 'set_task_status', { p_task_id: one.id, p_expected_version: one.version, p_new_status: 'completed', p_completed_at: new Date().toISOString() });
    await sleep(SYNC_WAIT);
    await L.openLoggedIn(p, openFlutter);
    await goList(p, 'M1');
    await waitRows(p, (r) => r.length > 5);
    cb = false;
    for (let i = 0; i < 40 && !cb; i++) { await p.mouse.move(800, 500); await p.mouse.wheel(0, 900); await sleep(250); cb = (await p.getByRole('checkbox', { name: 'q완료 완료 해제' }).count()) > 0; }
    await p.getByRole('checkbox', { name: 'q완료 완료 해제' }).click();
    const srv2 = await until(async () => (await taskRow(t, 'q완료')).status === 'open', SYNC_WAIT);
    if (srv !== 'completed' || notice.length || !still || !srv2.ok) throw new Error(`98: 서버 ${srv}, 안내 ${notice}, 화면 완료 그대로 ${still}; 97: 해제 ${srv2.ok}`);
    return '미완료 98 + 완료 1 에서 체크 해제 → 서버·화면 완료 그대로, 안내 없음; 미완료 97 로 줄이면 해제되어 서버 open';
  }, p);
  // A64 할 일 한도(98 + 1 추가) · 400 VALIDATION 가로채기
  await check('A64', async () => {
    // 지금 미완료 98 (q00~q96 + q완료)
    await goList(p, 'M1');
    await quickAdd(p, 'q넘침');
    const proMax = (await rest(t, 'plan_limits?select=max_tasks_per_list&plan=eq.pro')).json?.[0]?.max_tasks_per_list;
    const want = `죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 ${proMax}개의 할 일을 추가하세요.`;
    const txt = await until(async () => (await p.getByText(/할일의 개수 제한에 도달했습니다/).count()) > 0, SYNC_WAIT);
    const exact = await hasText(p, want);
    const any = await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((n) => (n.innerText || '').trim()).filter((x) => /개수 제한/.test(x)).slice(0, 3));
    const code = await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].some((n) => /LIMIT_EXCEEDED|VALIDATION|PT4/.test((n.innerText || '') + (n.getAttribute('aria-label') || ''))));
    await shot(p, 'a64-task-limit');
    const names = await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((n) => (n.getAttribute('aria-label') || (n.innerText || '').trim())).filter((l) => /^(동기화 오류|동기화 안내) /.test(l) && /개수 제한/.test(l)).map((l) => l.split(' ')[0] + ' ' + l.split(' ')[1]));
    // 400 VALIDATION 은 새 컨텍스트(로컬 DB 가 새것 — 앞의 영구 거절 줄이 없다)에서 본다
    const st4 = await ctx.storageState();
    const { ctx: cv, p: pv } = await newPage('a4-validation', { state: st4 });
    await L.openLoggedIn(pv, openFlutter);
    // 400 VALIDATION 가로채기: 다음 tasks 쓰기를 400 으로 돌려보낸다
    await pv.route('**/rest/v1/tasks?*', async (route) => {
      if (route.request().method() === 'GET') return route.continue();
      await route.fulfill({ status: 400, contentType: 'application/json', body: JSON.stringify({ code: 'PT400', message: 'VALIDATION', details: null, hint: null }) });
    });
    await goList(pv, 'M3');
    await quickAdd(pv, 'v거절');
    await sleep(SYNC_WAIT);
    const vtxt = await pv.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((n) => (n.innerText || '').trim()).filter((x) => /저장하지 못했습니다|VALIDATION/.test(x)).slice(0, 3));
    const vcode = await pv.evaluate(() => [...document.querySelectorAll('flt-semantics')].some((n) => /VALIDATION|PT4|LIMIT_EXCEEDED/.test(n.innerText || '')));
    await shot(pv, 'a64-validation');
    await pv.unroute('**/rest/v1/tasks?*');
    await cv.close();
    if (!txt.ok || !exact || code || !names.length || !vtxt.some((x) => x.includes('저장하지 못했습니다')) || vcode)
      throw new Error(`할 일 한도 문구 ${txt.ok}/정확 ${exact} (${JSON.stringify(any)}), 코드 ${code}, 접근성 이름 ${names}; VALIDATION → ${JSON.stringify(vtxt)} 코드 ${vcode}`);
    return `할 일 한도 → 「${want}」(글자 그대로, 코드 글자 없음, 접근성 이름 ${[...new Set(names)].join('·')}); 400 VALIDATION → 「저장하지 못했습니다」, 코드 글자 없음`;
  }, p);
  await ctx.close();
}

await browser.close();
writeFileSync(join(ART, 'sprint-4A-2-pageerrors.log'), pageErrors.join('\n\n') + '\n');
if (pageErrors.length === 0) pass('A4', '페이지 예외 0건 (검사 전체)');
else fail('A4', `페이지 예외 ${pageErrors.length}건 (첫 줄: ${pageErrors[0].split('\n')[1]?.slice(0, 120) ?? ''}) → harness/checks/artifacts/sprint-4A-2-pageerrors.log`);
process.exit(failed ? 1 : 0);
