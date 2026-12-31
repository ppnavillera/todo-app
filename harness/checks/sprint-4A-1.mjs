// 스프린트 4A-1 웹 E2E 검사 (평가자 작성). 계약 harness/contracts/sprint-4A-1.md 4장의 자동 기준 가운데 웹 화면·REST 로 판정하는 것.
//
// 기본 실행(run-all.sh): 기존 계정 TEST_EMAIL 만 쓴다 — A4·A11·A55h(3회차, 로그인 칸 안내 글)·A12·A13·A14·A16·A17·A18·A19·A21·A22·A23(키 없음)·A23b·A25·A26.
// SPRINT4A1_FULL=1: 새 계정이 필요한 기준과 메일 쪽 요청을 더한다 — A6·A7·A8·A10·A13b·A23(새 계정)·A24·A26(서버 거절)과
//   원본 비교용 화면 찍기(artifacts/sprint-4A-1-shot-*.png). 새 계정은 한 번에 3개(A8·A10·A24, 계약 5장 상한 4).
//   run-all 이 돌 때마다 가입이 쌓이지 않게(인증 횟수 제한, 계약 5장 R1) 기본 실행에서는 돌지 않는다(sprint-1.mjs 의 SPRINT1_SIGNUP 과 같은 방식).
//
// - 입력 칸은 클릭한 뒤 포커스가 그 INPUT 으로 간 것을 확인하고 키보드로 친다 (`fill` 은 Flutter 컨트롤러에 반영되지 않는다).
// - 서버 확인은 anon 키 + 사용자 토큰만. service role 키를 쓰지 않는다. 계정 값·토큰은 출력하지 않는다.
// - 재설정 메일은 보내지 않는다(A13 은 요청을 가로채 200 으로 끝낸다, A13b 는 없는 이메일만). 실제 메일(A15)은 사람 몫(H5).
// - TEST_EMAIL 에 만든 것은 끝에 지우고, 설정·고정은 검사 전 값으로 되돌린다(계약 5장).
// 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.

import { execFileSync } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..', '..');
const ART = join(HERE, 'artifacts');
mkdirSync(ART, { recursive: true });

try {
  execFileSync('bash', [join(HERE, 'guard.sh')], { stdio: ['ignore', 'ignore', 'inherit'] });
} catch {
  console.log('FAIL A0 guard.sh 가 중단시킴 — 서버 검사를 하지 않음');
  process.exit(1);
}
function envFrom(file, key) {
  return execFileSync('bash', ['-c', '. "$1"; env_value "$2" "$3"', '_', join(HERE, 'env.sh'), file, key], { encoding: 'utf8' });
}
const E = {
  url: (process.env.SUPABASE_URL || envFrom(join(ROOT, 'app/.env.test'), 'SUPABASE_URL')).replace(/\/$/, ''),
  anon: process.env.SUPABASE_ANON_KEY || envFrom(join(ROOT, 'app/.env.test'), 'SUPABASE_ANON_KEY'),
  email: process.env.TEST_EMAIL || envFrom(join(ROOT, '.env.test'), 'TEST_EMAIL'),
  password: process.env.TEST_PASSWORD || envFrom(join(ROOT, '.env.test'), 'TEST_PASSWORD'),
};
for (const [k, v] of Object.entries(E)) {
  if (!v) {
    console.log(`FAIL A0 검사 값 ${k} 가 비어 있음 (.env.test 확인 필요)`);
    process.exit(1);
  }
}
const FULL = process.env.SPRINT4A1_FULL === '1';
const APP_URL = process.env.APP_URL ?? 'http://localhost:8080';
const SIGNAL_LIMIT = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000);
const PULL_LIMIT = Number(process.env.SYNC_PULL_LIMIT_MS ?? 5000);
const LOAD_LIMIT = Number(process.env.APP_LOAD_LIMIT_MS ?? 60000);
const STEP_LIMIT = 20000;
const SYNC_WAIT = SIGNAL_LIMIT + PULL_LIMIT + 5000;
const LIMIT_TEXT = '무료 목록의 개수 제한에 도달했습니다.'; // 4A-2 계약 10.1 2행 (Q6) // 다른 쪽 변경이 화면에 오기까지(신호 또는 당겨오기) + 여유

// ---- 판정 -----------------------------------------------------------------------------------------
let failed = 0;
const pageErrors = [];
const pass = (id, msg) => console.log(`PASS ${id} ${msg}`);
const fail = (id, msg) => { failed++; console.log(`FAIL ${id} ${msg}`); };
const info = (id, msg) => console.log(`INFO ${id} ${msg}`);
process.on('unhandledRejection', (e) => fail('A4', `처리되지 않은 거절: ${String(e?.message ?? e).split('\n')[0]}`));
const first = (e) => String(e?.message ?? e).split('\n')[0];
async function shot(page, name) {
  const p = join(ART, `sprint-4A-1-${name}.png`);
  await page.screenshot({ path: p }).catch(() => {});
  return `harness/checks/artifacts/sprint-4A-1-${name}.png`;
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function until(fn, limit = STEP_LIMIT, step = 150) {
  const t0 = Date.now();
  let last;
  for (;;) {
    last = await fn();
    if (last) return { ok: true, ms: Date.now() - t0, value: last };
    if (Date.now() - t0 >= limit) return { ok: false, ms: Date.now() - t0, value: last };
    await sleep(step);
  }
}
async function check(id, fn, page) {
  try {
    const msg = await fn();
    pass(id, msg);
  } catch (e) {
    fail(id, `${first(e)}${page ? ' → ' + (await shot(page, id.toLowerCase().replace(/[^a-z0-9]+/g, '-'))) : ''}`);
  }
}

// ---- 화면 이름 (계약 3장, 10.1 「평가자 참고」) -----------------------------------------------------------
const btn = (p, name) => p.getByRole('button', { name, exact: true });
// 기다리지 않고 지금 화면의 상자만 읽는다(서랍 애니메이션 중 노드가 다시 만들어져도 멈추지 않게).
const boxOf = async (loc) => {
  try {
    const h = await loc.first().elementHandle({ timeout: 300 });
    if (!h) return null;
    return await h.evaluate((n) => { const r = n.getBoundingClientRect(); return r.width || r.height ? { x: r.x, y: r.y, width: r.width, height: r.height } : null; });
  } catch {
    return null;
  }
};
const SEL = {
  emailStart: (p) => btn(p, '이메일로 로그인'),
  // 2회차: 로그인 칸을 원본 배치로 바꾼 뒤 INPUT 자체의 이름(떠 있던 이름표 「이메일」 등)이 없어졌다. 계약 3장의 칸 이름(감싼 노드)으로 찾는다.
  email: (p) => p.getByRole('group', { name: '로그인 이메일', exact: true }).getByRole('textbox'),
  next: (p) => btn(p, '다음'),
  back: (p) => btn(p, '뒤로'),
  password: (p) => p.getByRole('group', { name: '로그인 비밀번호', exact: true }).getByRole('textbox'),
  loginButton: (p) => btn(p, '로그인 버튼'),
  signUpPasswordGroup: (p) => p.getByRole('group', { name: '가입 비밀번호', exact: true }),
  signUpPassword: (p) => p.getByRole('group', { name: '가입 비밀번호', exact: true }).getByRole('textbox'),
  signUpButton: (p) => btn(p, '회원가입'),
  forgot: (p) => btn(p, '비밀번호 찾기'),
  listLoaded: (p) => p.getByText('목록 불러옴', { exact: true }),
  inboxScreen: (p) => p.getByRole('group', { name: '받은편지함 화면', exact: true }),
  quickAddOpen: (p) => btn(p, '빠른 추가 열기'),
  quickAdd: (p) => p.getByRole('group', { name: '빠른 추가', exact: true }),
  newItemInput: (p) => p.getByRole('textbox', { name: '새 할 일 제목', exact: true }),
  addButton: (p) => btn(p, '할 일 추가'),
  menuOpen: (p) => btn(p, '메뉴 열기'),
  menu: (p) => p.getByRole('group', { name: '메뉴', exact: true }),
  row: (p, name) => btn(p, `메뉴 ${name}`),
  settings: (p) => btn(p, '설정'),
  logout: (p) => btn(p, '로그아웃'),
  retry: (p) => btn(p, '다시 시도'),
  menuAdd: (p) => btn(p, '추가'),
  text: (p, t) => p.getByText(t, { exact: true }),
};
// 이름 붙은 줄(Semantics(label: L, child: Text(v)))은 웹에서 "L v" 한 덩어리로 나온다. 잎에 가까운 것 하나를 읽는다.
async function lineText(page, label) {
  return page.evaluate((label) => {
    const hits = [...document.querySelectorAll('flt-semantics')]
      .map((n) => (n.innerText || '').trim())
      .filter((t) => t === label || t.startsWith(label + ' ') || t.startsWith(label + '\n'));
    if (!hits.length) return null;
    hits.sort((a, b) => a.length - b.length);
    return hits[0].slice(label.length).trim();
  }, label);
}

async function typeInto(page, locator, focusLabel, text) {
  await locator.click();
  // 2회차: 포커스가 그 칸(로케이터의 INPUT)으로 갔는지 본다(INPUT 의 aria-label 이 없어도 되게).
  const r = await until(async () => (await page.evaluate(() => document.activeElement?.getAttribute('aria-label'))) === focusLabel ||
    (await locator.evaluate((el) => el === document.activeElement).catch(() => false)), 5000, 100);
  if (!r.ok) throw new Error(`입력칸 "${focusLabel}" 에 포커스가 가지 않음`);
  await sleep(500);
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  if (text) await page.keyboard.type(text, { delay: 15 });
  const got = await locator.inputValue();
  if (got !== text) throw new Error(`입력칸 "${focusLabel}" 값이 친 글과 다름 (길이 ${got.length}/${text.length})`);
}
// 접근성 이름이 없는 INPUT 용: 클릭 뒤 포커스가 INPUT 으로 간 것만 확인하고 친다(값은 끝에 확인).
async function typeIntoAny(page, locator, text) {
  await locator.click();
  const r = await until(async () => (await page.evaluate(() => document.activeElement?.tagName)) === 'INPUT', 5000, 100);
  if (!r.ok) throw new Error('입력칸에 포커스가 가지 않음');
  await sleep(500);
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  if (text) await page.keyboard.type(text, { delay: 15 });
  const got = await locator.inputValue();
  if (got !== text) throw new Error(`입력칸 값이 친 글과 다름 (길이 ${got.length}/${text.length})`);
}
async function toPasswordScreen(page, email) {
  await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
  await SEL.emailStart(page).waitFor({ timeout: LOAD_LIMIT });
  await SEL.emailStart(page).click();
  await typeInto(page, SEL.email(page), '이메일', email);
  await SEL.next(page).click();
}
async function login(page, email, password) {
  await toPasswordScreen(page, email);
  await SEL.password(page).waitFor({ timeout: STEP_LIMIT });
  await typeInto(page, SEL.password(page), '비밀번호', password);
  await SEL.loginButton(page).click();
  await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
}
async function openLoggedIn(page, path = '') {
  await openFlutter(page, APP_URL + path, { limitMs: LOAD_LIMIT });
  await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
}
async function addItem(page, text) {
  if ((await SEL.quickAdd(page).count()) === 0) await SEL.quickAddOpen(page).click();
  await typeInto(page, SEL.newItemInput(page), '새 할 일 제목', text);
  await SEL.addButton(page).click();
  const r = await until(async () => (await SEL.newItemInput(page).inputValue().catch(() => '')) === '', STEP_LIMIT, 100);
  if (!r.ok) throw new Error('빠른 추가 칸이 저장 뒤 비지 않음');
  await page.keyboard.press('Escape');
  await SEL.quickAdd(page).waitFor({ state: 'detached', timeout: STEP_LIMIT });
}
// 메뉴 줄(「메뉴 {이름}」)을 위에서부터. 개수 노드(「개수 n」)는 줄의 세로 범위로 짝짓는다.
async function menuRows(page) {
  return page.evaluate(() => {
    const rows = [];
    for (const n of document.querySelectorAll('flt-semantics[role="button"]')) {
      const t = (n.innerText || '').trim();
      if (!t.startsWith('메뉴 ')) continue;
      const r = n.getBoundingClientRect();
      if (r.width === 0 || r.height === 0) continue;
      rows.push({ name: t.slice(3), x: r.x, y: r.y, w: r.width, h: r.height, current: n.getAttribute('aria-current') });
    }
    const counts = [];
    for (const el of document.querySelectorAll('flt-semantics, span')) {
      if (el.childElementCount) continue;
      const m = /^개수 (\d+)$/.exec((el.textContent || '').trim());
      if (!m) continue;
      const host = el.tagName === 'SPAN' ? el.parentElement : el;
      const r = host.getBoundingClientRect();
      counts.push({ n: Number(m[1]), y: r.y });
    }
    for (const row of rows) {
      const c = counts.find((c) => c.y >= row.y - 1 && c.y < row.y + row.h);
      row.count = c ? c.n : null;
    }
    rows.sort((a, b) => a.y - b.y);
    return rows;
  });
}
async function storedSession(page) {
  return page.evaluate(() => {
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (!/auth-token$/.test(k)) continue;
      try {
        const v = JSON.parse(localStorage.getItem(k));
        return { key: k, refresh: v.refresh_token ?? null, access: v.access_token ?? null, userId: v.user?.id ?? null };
      } catch {
        return { key: k, refresh: null, access: null };
      }
    }
    return null;
  });
}
async function expireStoredToken(page) {
  return page.evaluate(() => {
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (!/auth-token$/.test(k)) continue;
      const v = JSON.parse(localStorage.getItem(k));
      v.expires_at = Math.floor(Date.now() / 1000) - 120;
      v.access_token = 'eyJhbGciOiJIUzI1NiJ9.invalid.invalid';
      localStorage.setItem(k, JSON.stringify(v));
      return true;
    }
    return false;
  });
}
function track(page, tag) {
  page.on('pageerror', (e) => pageErrors.push(`[${tag}] ${new Date().toISOString()} ${page.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
  page.setDefaultTimeout(STEP_LIMIT);
}

// ---- REST (anon 키 + 사용자 토큰) ---------------------------------------------------------------------
async function authPost(path, body) {
  const res = await fetch(`${E.url}/auth/v1/${path}`, {
    method: 'POST', headers: { apikey: E.anon, 'Content-Type': 'application/json' }, body: JSON.stringify(body),
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch { /* JSON 아님 */ }
  return { status: res.status, json, text };
}
async function userToken(email, password) {
  const r = await authPost('token?grant_type=password', { email, password });
  if (r.status !== 200) throw new Error(`사용자 토큰 로그인 실패 HTTP ${r.status}`);
  return { token: r.json.access_token, userId: r.json.user?.id };
}
async function rest(token, path, init = {}) {
  const res = await fetch(`${E.url}/rest/v1/${path}`, {
    ...init,
    headers: { apikey: E.anon, Authorization: `Bearer ${token ?? E.anon}`, 'Content-Type': 'application/json', ...(init.headers ?? {}) },
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch { /* JSON 아님 */ }
  return { status: res.status, ok: res.ok, json, text };
}
const ins = async (token, table, row) => {
  const r = await rest(token, table, { method: 'POST', headers: { Prefer: 'return=representation' }, body: JSON.stringify(row) });
  if (!r.ok) throw new Error(`${table} 넣기 HTTP ${r.status} ${r.text.slice(0, 120)}`);
  return r.json[0];
};
const rpc = (token, fn, args) => rest(token, `rpc/${fn}`, { method: 'POST', body: JSON.stringify(args) });

// ---- 시작 ------------------------------------------------------------------------------------------
const stamp = Date.now();
const S = `S4A1 ${stamp % 100000}`; // 화면에 보일 이름의 머리 (짧게)
const browser = await chromium.launch();
let tokA = null;
let origSettings = null;
let origPins = null;
const madeLists = [];
const madeGroups = [];
const madeTags = [];
let STATE = null; // TEST_EMAIL 세션이 든 저장 상태(같은 세션을 여러 컨텍스트가 쓴다)

async function cleanupA() {
  if (!tokA) return;
  const tasks = await rest(tokA, `tasks?select=id&title=like.${encodeURIComponent('S4A1*')}`);
  const ids = (tasks.json ?? []).map((t) => t.id);
  if (ids.length) await rpc(tokA, 'purge_tasks', { p_task_ids: ids, p_skip_trash: true });
  const lists = await rest(tokA, `lists?select=id&name=like.${encodeURIComponent('S4A1*')}`);
  for (const l of lists.json ?? []) await rpc(tokA, 'delete_list', { p_list_id: l.id });
  const trashed = await rest(tokA, `tasks?select=id&title=like.${encodeURIComponent('S4A1*')}`);
  const tids = (trashed.json ?? []).map((t) => t.id);
  if (tids.length) await rpc(tokA, 'purge_tasks', { p_task_ids: tids, p_skip_trash: true });
  const groups = await rest(tokA, `list_groups?select=id&name=like.${encodeURIComponent('S4A1*')}`);
  for (const g of groups.json ?? []) await rest(tokA, `list_groups?id=eq.${g.id}`, { method: 'DELETE' });
  const tags = await rest(tokA, `tags?select=name&name=like.${encodeURIComponent('s4a1*')}`);
  for (const t of tags.json ?? []) await rpc(tokA, 'delete_tag', { p_name: t.name });
}

try {
  const a = await userToken(E.email, E.password);
  tokA = a.token;
  await cleanupA(); // 앞선 실행이 남긴 것
  const st = await rest(tokA, 'user_settings?select=id,data');
  origSettings = st.json?.[0] ?? null;
  origPins = ((await rest(tokA, 'pins?select=type,ref_id,position&order=position')).json ?? []).map((p) => ({ type: p.type, id: p.ref_id }));
  const inbox = (await rest(tokA, 'lists?select=id&is_inbox=eq.true')).json?.[0];
  if (!origSettings || !inbox) throw new Error('TEST_EMAIL 의 user_settings·기본함 행이 없음');
  info('ENV', `TEST_EMAIL: smartListVisibility 키 ${origSettings.data?.smartListVisibility ? '있음' : '없음'}, 고정 ${origPins.length}개, FULL=${FULL}`);

  // =========================== A11 (TEST_EMAIL 틀린 비밀번호 → 맞는 비밀번호, 세션 S0) ==================
  const ctxMain = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const main = await ctxMain.newPage();
  track(main, 'main');
  await check('A11', async () => {
    await toPasswordScreen(main, E.email);
    await SEL.password(main).waitFor({ timeout: STEP_LIMIT });
    const shape = { forgot: await SEL.forgot(main).count(), back: await SEL.back(main).count(), login: await SEL.loginButton(main).count() };
    await typeInto(main, SEL.password(main), '비밀번호', `${E.password}-wrong-x`);
    await SEL.loginButton(main).click();
    const r = await until(async () => lineText(main, '로그인 오류'));
    const err = r.value;
    if (err !== '이메일 또는 비밀번호가 올바르지 않습니다.') throw new Error(`오류 줄 「${err}」`);
    if (await SEL.inboxScreen(main).count()) throw new Error('틀린 비밀번호인데 목록 화면이 열림');
    // 서버 응답이 계정 유무를 가리지 않는다: 없는 이메일 vs 있는 이메일의 틀린 비밀번호
    const none = await authPost('token?grant_type=password', { email: `harness-s4a1-none-${stamp}@example.com`, password: 'wrong-password-x' });
    const wrong = await authPost('token?grant_type=password', { email: E.email, password: `${E.password}-wrong-x` });
    const code = (x) => x.json?.error_code ?? x.json?.error ?? null;
    if (none.status !== wrong.status || code(none) !== code(wrong) || (none.json?.msg ?? none.json?.error_description) !== (wrong.json?.msg ?? wrong.json?.error_description))
      throw new Error(`REST 응답이 다름: 없는 이메일 ${none.status}/${code(none)}, 틀린 비밀번호 ${wrong.status}/${code(wrong)}`);
    await typeInto(main, SEL.password(main), '비밀번호', E.password);
    await SEL.loginButton(main).click();
    await SEL.listLoaded(main).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
    STATE = await ctxMain.storageState();
    return `비밀번호 화면(「로그인 버튼」${shape.login}·「비밀번호 찾기」${shape.forgot}·「뒤로」${shape.back}) → 틀린 비밀번호 「${err}」, 목록 안 열림; ` +
      `REST 토큰 요청 없는 이메일·틀린 비밀번호 모두 ${none.status} ${code(none)} 같은 문구; 맞는 비밀번호 → 기본함(목록 불러옴)`;
  }, main);
  if (!STATE) throw new Error('TEST_EMAIL 로그인이 안 돼 나머지 기준을 돌릴 수 없음');

  // =========================== A55h (3회차) 로그인 칸 안내 글이 포커스 상태의 빈 칸에도 그려지는가 =================
  // 원본(s1-01-email·s1-02-signup-password)은 자판이 올라온(포커스) 상태에서도 빈 칸에 안내 글이 보인다(2회차 실패 사유 1).
  // 글자는 캔버스에 그려지므로 DOM 이 아니라 칸 상자 화면의 안내 글 회색 픽셀 수로 본다: 포커스·빈 칸 ≈ 포커스 없음·빈 칸,
  // 그리고 한 글자를 넣으면 크게 줄어야 한다(측정이 안내 글을 보는지 확인하는 대조). INPUT 자신의 이름과 감싼 노드 이름도 본다.
  const ctxH = await browser.newContext({ viewport: { width: 411, height: 840 }, deviceScaleFactor: 2.625 });
  const ph = await ctxH.newPage();
  track(ph, 'a55h');
  await check('A55h', async () => {
    const grayIn = async (box, tag) => {
      const buf = await ph.screenshot({ clip: box, path: join(ART, `sprint-4A-1-a55h-${tag}.png`) });
      return ph.evaluate(async (b64) => {
        const img = new Image();
        img.src = 'data:image/png;base64,' + b64;
        await img.decode();
        const c = new OffscreenCanvas(img.width, img.height);
        const x = c.getContext('2d');
        x.drawImage(img, 0, 0);
        const d = x.getImageData(0, 0, img.width, img.height).data;
        let n = 0;
        for (let i = 0; i < d.length; i += 4) {
          const r = d[i], g = d[i + 1], b = d[i + 2];
          if (Math.max(r, g, b) - Math.min(r, g, b) < 12 && r >= 165 && r <= 215) n++; // 안내 글 회색(#BDBDBD 근처)과 그 가장자리
        }
        return n;
      }, buf.toString('base64'));
    };
    const fieldState = async (group, hint) => {
      const g = ph.getByRole('group', { name: group, exact: true });
      await g.waitFor({ timeout: STEP_LIMIT });
      const input = g.getByRole('textbox');
      const isFocused = async () => input.evaluate((el) => el === document.activeElement).catch(() => false);
      // 4A-1 때는 「다음」·Enter 로 넘어온 화면의 자동 포커스가 DOM INPUT 으로 가지 않아 눌러 준 뒤 쟀다. 4A-2(A61)부터는 자동 포커스도 판정한다(아래 bad).
      const auto = (await until(isFocused, 3000, 100)).ok;
      if (!auto) await input.click();
      const ok = auto || (await until(isFocused, 5000, 100)).ok;
      const aria = await input.getAttribute('aria-label').catch(() => null);
      const byName = await ph.getByRole('textbox', { name: hint, exact: true }).count();
      return { g, input, focused: ok, auto, aria, byName };
    };
    const rows = [];
    const probe = async (group, hint, tag, { control = false } = {}) => {
      const f = await fieldState(group, hint);
      await sleep(800);
      const b0 = await f.g.boundingBox();
      const box = { x: b0.x, y: b0.y, width: Math.round(b0.width * 0.6), height: b0.height }; // 오른쪽 「비밀번호 표시」 아이콘은 뺀다
      const focusedN = await grayIn(box, `${tag}-focused`);
      let typedN = null;
      if (control) {
        await ph.keyboard.type('m', { delay: 15 });
        await sleep(500);
        typedN = await grayIn(box, `${tag}-typed`);
        await ph.keyboard.press('Backspace');
        await sleep(400);
      }
      await ph.mouse.click(200, 820); // 칸 밖 빈 곳 → 포커스를 뺀다
      await sleep(900);
      const blurN = await grayIn(box, `${tag}-blurred`);
      const bad = [];
      if (!f.focused) bad.push('칸에 포커스를 줄 수 없음');
      // 4A-2 10.1 (A61): 「다음」·Enter·「←」로 넘어온 화면은 눌러 주지 않아도 INPUT 에 포커스가 있어야 한다(이메일 첫 화면은 「이메일로 로그인」에서 들어와 대상 밖).
      if (tag !== 'email' && !f.auto) bad.push('자동 포커스 없음(4A-2 A61)');
      if (f.aria !== hint || f.byName !== 1) bad.push(`INPUT 이름 「${f.aria}」(textbox 이름 「${hint}」 ${f.byName}개)`);
      if (!(focusedN > 100 && focusedN >= 0.7 * blurN)) bad.push(`포커스·빈 칸 안내 글 픽셀 ${focusedN} (포커스 없음 ${blurN})`);
      if (control && !(typedN < 0.3 * focusedN)) bad.push(`대조 실패: 한 글자 넣은 뒤 ${typedN}`);
      rows.push(`${tag}: 포커스 ${f.focused}(자동 ${f.auto}), INPUT 「${f.aria}」, 감싼 노드 「${group}」, 안내 픽셀 포커스 ${focusedN}/포커스 없음 ${blurN}` + (control ? `/한 글자 ${typedN}` : ''));
      if (bad.length) throw new Error(`${tag}: ${bad.join('; ')} → artifacts/sprint-4A-1-a55h-${tag}-*.png`);
      // 다음 단계 입력을 위해 칸을 다시 누른다
      await f.input.click();
      await sleep(300);
    };
    await openFlutter(ph, APP_URL, { limitMs: LOAD_LIMIT });
    await SEL.emailStart(ph).waitFor({ timeout: LOAD_LIMIT });
    await SEL.emailStart(ph).click();
    await probe('로그인 이메일', '이메일', 'email', { control: true });
    // 가입 화면: 없는 이메일(계정은 만들지 않는다 — 「회원가입」을 누르지 않음)
    await typeInto(ph, SEL.email(ph), '이메일', `h${String(stamp % 1e6).padStart(6, '0')}@example.com`);
    await SEL.next(ph).click();
    await probe('가입 비밀번호', '비밀번호 설정: 8~64자', 'signup');
    await SEL.back(ph).click();
    await SEL.email(ph).waitFor({ timeout: STEP_LIMIT });
    await typeInto(ph, SEL.email(ph), '이메일', E.email);
    await SEL.next(ph).click();
    await probe('로그인 비밀번호', '비밀번호', 'password');
    return rows.join(' | ') + ' (411×840 ×2.625, 화면 artifacts/sprint-4A-1-a55h-*.png)';
  }, ph);
  await ctxH.close();
  const serverInbox = ((await rest(tokA, `tasks?select=title&list_id=eq.${inbox.id}&deleted_at=is.null&status=eq.open&parent_id=is.null&order=sort_order,created_at&limit=5`)).json ?? []).map((t) => t.title);

  // =========================== A12 가입 여부 확인 실패 → 이메일 화면에 남음 ================================
  const ctxP = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const pp = await ctxP.newPage();
  track(pp, 'pre');
  await check('A12', async () => {
    let hit = 0;
    await pp.route('**/rest/v1/rpc/email_exists*', (route) => { hit++; return route.abort('internetdisconnected'); });
    await toPasswordScreen(pp, `harness-s4a1-a12-${stamp}@example.com`);
    const r = await until(async () => lineText(pp, '로그인 오류'));
    await sleep(1000);
    const onEmail = await SEL.email(pp).count();
    const signUp = await SEL.signUpPasswordGroup(pp).count();
    const pw = await SEL.password(pp).count();
    await pp.unroute('**/rest/v1/rpc/email_exists*');
    if (!hit) throw new Error('email_exists 요청이 나가지 않음');
    if (!r.ok) throw new Error('오류 줄이 안 보임');
    if (onEmail !== 1 || signUp || pw) throw new Error(`이메일 칸 ${onEmail}, 가입 화면 ${signUp}, 비밀번호 화면 ${pw}`);
    return `email_exists 요청 ${hit}번 막음 → 이메일 화면에 남고 오류 줄 「${r.value.slice(0, 60)}」, 가입·비밀번호 화면으로 가지 않음`;
  }, pp);

  // =========================== A13 「비밀번호 찾기」 → 재설정 요청(가로채 200) → 안내 =============================
  await check('A13', async () => {
    const reqs = [];
    await pp.route('**/auth/v1/recover*', (route) => {
      reqs.push({ url: route.request().url(), body: route.request().postData() ?? '' });
      return route.fulfill({ status: 200, contentType: 'application/json', body: '{}' });
    });
    await SEL.back(pp).click(); // 이메일 화면에서 첫 화면으로
    await toPasswordScreen(pp, E.email);
    await SEL.forgot(pp).waitFor({ timeout: STEP_LIMIT });
    await SEL.forgot(pp).click();
    const r = await until(async () => (await pp.getByText('비밀번호 재설정 메일을 보냈습니다', { exact: false }).count()) > 0);
    await pp.unroute('**/auth/v1/recover*');
    if (reqs.length !== 1) throw new Error(`재설정 요청 ${reqs.length}번 (기대 1)`);
    if (!r.ok) throw new Error('요청 뒤 안내가 안 보임');
    const redirect = new URL(reqs[0].url).searchParams.get('redirect_to');
    const bodyEmail = JSON.parse(reqs[0].body || '{}').email;
    if (redirect !== `${APP_URL}/reset-password`) throw new Error(`redirect_to=${redirect}`);
    if (bodyEmail !== E.email.trim().toLowerCase()) throw new Error('요청 본문 이메일이 정리한 값과 다름');
    const back = await SEL.back(pp).count();
    return `재설정 요청 1번(가로채 200, 메일 안 나감), redirect_to=${redirect}, 본문 이메일 = 정리한 값, 안내 「…비밀번호 재설정 메일을 보냈습니다…」, 「뒤로」 ${back}`;
  }, pp);

  // =========================== A14 /reset-password 세 갈래 (웹) ==========================================
  await check('A14', async () => {
    const c = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const p = await c.newPage();
    track(p, 'reset');
    const look = async (pg) => ({
      toLogin: await btn(pg, '로그인으로').count(), toList: await btn(pg, '목록으로').count(),
      newPw: await pg.getByRole('group', { name: '새 비밀번호', exact: true }).count(), err: await lineText(pg, '로그인 오류'),
      // 6A-1 검수에서 갱신(보안 검토 L8, 사람 지시): 링크·서버의 오류 글 대신 고정 안내 한 줄만 나온다.
      guide: await pg.getByText('재설정 링크가 없거나 올바르지 않습니다.', { exact: false }).count() + await pg.getByText('링크가 만료되었거나 이미 사용되었습니다.', { exact: false }).count(),
    });
    await openFlutter(p, APP_URL + '/reset-password', { limitMs: LOAD_LIMIT });
    const ga = (await until(async () => { const l = await look(p); return l.toLogin === 1 ? l : null; })).value ?? await look(p);
    if (ga.toLogin !== 1 || ga.toList || ga.newPw) throw new Error(`(가) 세션 없음: ${JSON.stringify(ga)}`);
    await openFlutter(p, APP_URL + '/reset-password?code=invalid-code-for-test', { limitMs: LOAD_LIMIT });
    const na = (await until(async () => { const l = await look(p); return l.toLogin === 1 && l.guide === 1 ? l : null; })).value ?? await look(p);
    if (na.toLogin !== 1 || na.toList || na.newPw || na.err || na.guide !== 1) throw new Error(`(나) 틀린 code: ${JSON.stringify(na)}`);
    if ((await p.evaluate(() => document.body.innerText)).includes('invalid-code-for-test')) throw new Error('(나) code 값이 화면에 그려짐');
    await btn(p, '로그인으로').click();
    if (!(await until(async () => (await SEL.emailStart(p).count()) === 1, 8000)).ok) throw new Error('(나) 「로그인으로」 뒤 첫 화면이 안 나옴');
    await c.close();
    const c2 = await browser.newContext({ viewport: { width: 1280, height: 900 }, storageState: STATE });
    const p2 = await c2.newPage();
    track(p2, 'reset-session');
    await openFlutter(p2, APP_URL + '/reset-password', { limitMs: LOAD_LIMIT });
    const da = (await until(async () => { const l = await look(p2); return l.toList === 1 ? l : null; })).value ?? await look(p2);
    if (da.toList !== 1 || da.toLogin || da.newPw) throw new Error(`(다) 일반 세션: ${JSON.stringify(da)} → ${await shot(p2, 'a14-da')}`);
    await btn(p2, '목록으로').click();
    await SEL.listLoaded(p2).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
    await c2.close();
    return `(가) 세션 없음 → 「로그인으로」만(새 비밀번호 칸·「목록으로」 없음) / (나) 틀린 code → 고정 안내 한 줄(오류 글 없음)+「로그인으로」, 누르면 첫 화면, code 안 그려짐 / ` +
      `(다) 일반 세션 → 「목록으로」만(새 비밀번호 칸·「로그인으로」 없음), 누르면 목록. (라)는 위젯 테스트(sprint-4A-1.sh A14)`;
  });

  // =========================== 준비: TEST_EMAIL 에 메뉴 데이터 (REST) =====================================
  const G = await ins(tokA, 'list_groups', { name: `${S} 폴더`, sort_order: 1000 }); madeGroups.push(G.id);
  const LP = await ins(tokA, 'lists', { name: `${S} Personal`, sort_order: 1001 }); madeLists.push(LP.id);
  const LW = await ins(tokA, 'lists', { name: `${S} Work`, group_id: G.id, sort_order: 1002 }); madeLists.push(LW.id);
  const TAG = `s4a1tag${stamp % 100000}`;
  await ins(tokA, 'tags', { name: TAG }); madeTags.push(TAG);
  const now = new Date().toISOString();
  const P1 = await ins(tokA, 'tasks', { title: `${S} P1`, list_id: LP.id, tags: [TAG] });
  await ins(tokA, 'tasks', { title: `${S} P1 하위`, list_id: LP.id, parent_id: P1.id });
  await ins(tokA, 'tasks', { title: `${S} P2 노트`, list_id: LP.id, kind: 'note' });
  await ins(tokA, 'tasks', { title: `${S} P3 완료`, list_id: LP.id, status: 'completed', completed_at: now });
  await ins(tokA, 'tasks', { title: `${S} P4 삭제`, list_id: LP.id, deleted_at: now });
  await ins(tokA, 'tasks', { title: `${S} W1`, list_id: LW.id });
  await ins(tokA, 'tasks', { title: `${S} W2 완료`, list_id: LW.id, status: 'completed', completed_at: now });
  const LONG = `${S} 긴 제목 ` + '아주 긴 할 일 제목이 화면 폭을 넘어가는지 보는 문장 '.repeat(6);
  await ins(tokA, 'tasks', { title: LONG, list_id: inbox.id });
  const pinR = await rpc(tokA, 'put_pins', { p_items: [...origPins, { type: 'list', id: LP.id }] });
  if (!pinR.ok) throw new Error(`put_pins 준비 실패 HTTP ${pinR.status}`);
  if (origSettings.data?.smartListVisibility) {
    const d = { ...origSettings.data };
    delete d.smartListVisibility;
    await rest(tokA, `user_settings?id=eq.${origSettings.id}`, { method: 'PATCH', body: JSON.stringify({ data: d }) });
  }
  await openLoggedIn(main);
  await until(async () => (await menuRows(main)).some((r) => r.name === `${S} Work`), SYNC_WAIT);

  // =========================== A23 메뉴 순서·없는 줄·누르면 그 목록 ========================================
  await check('A23', async () => {
    // 메뉴는 표마다 따로 그려져 고정 줄이 목록 줄보다 수십 ms 늦게 자리를 잡는다(3C 수정 묶음 검수에서 잼, 앞 빌드도 같음). 도착만 기다리고 단언은 그대로다.
    await until(async () => (await menuRows(main))[0]?.name === `${S} Personal`, SYNC_WAIT);
    const rows = await menuRows(main);
    const names = rows.map((r) => r.name);
    const idx = (n) => names.indexOf(n);
    const want = [`${S} Personal`, '전체', '오늘', '내일', '다음 7일', '기본함', '태그'];
    const pos = want.map(idx);
    if (pos.some((i) => i < 0)) throw new Error(`줄이 없음: ${want.filter((_, k) => pos[k] < 0).join(', ')} (보이는 줄: ${names.join(' / ')})`);
    for (let k = 1; k < pos.length; k++) if (!(pos[k - 1] < pos[k])) throw new Error(`순서가 다름: ${names.join(' / ')}`);
    const folder = idx(`${S} 폴더`), work = idx(`${S} Work`);
    if (!(folder > pos[6] && work > folder)) throw new Error(`폴더·목록이 태그 아래가 아님: ${names.join(' / ')}`);
    const extra = ['완료됨', '포기함', '휴지통'].filter((n) => idx(n) >= 0);
    if (extra.length) throw new Error(`없어야 할 줄: ${extra.join(', ')}`);
    await SEL.row(main, `${S} Work`).click();
    const r = await until(async () => (await SEL.text(main, `${S} W1`).count()) === 1 && (await SEL.text(main, `${S} Work`).count()) >= 1);
    if (!r.ok) throw new Error(`Work 를 눌렀는데 제목·W1 이 안 보임 → ${await shot(main, 'a23-open')}`);
    const others = [`${S} P1`, ...serverInbox.slice(0, 3)];
    const leaked = [];
    for (const t of others) if (await SEL.text(main, t).count()) leaked.push(t);
    // 4A-2 (ITEM-217 완료 칸, 계약 sprint-4A-2.md 단계 4): 완료 할 일은 목록 아래 「완료 칸」에만 「완료 해제」 체크 상자와 함께 보인다.
    // 미완료 줄(「… 완료」 체크 상자)로 보이면 여전히 새는 것이다.
    if (await main.getByRole('checkbox', { name: `${S} W2 완료 완료`, exact: true }).count()) leaked.push(`${S} W2 완료(미완료 줄로)`);
    if ((await SEL.text(main, `${S} W2 완료`).count()) && !(await main.getByRole('checkbox', { name: `${S} W2 완료 완료 해제`, exact: true }).count())) leaked.push(`${S} W2 완료(완료 칸 밖)`);
    const after = await menuRows(main);
    const cur = after.filter((x) => x.current === 'true').map((x) => x.name);
    if (leaked.length) throw new Error(`다른 목록·완료 할 일이 보임: ${leaked.length}개`);
    if (cur.length !== 1 || cur[0] !== `${S} Work`) throw new Error(`강조된 줄: ${cur.join(', ')}`);
    await shot(main, 'a23-menu');
    return `위에서부터 고정(Personal) → 전체·오늘·내일·다음 7일 → 기본함 → 태그 → 폴더 → (폴더 안) Work, 완료됨·포기함·휴지통 없음; ` +
      `Work 를 누르면 제목과 W1 만(완료 W2·다른 목록 할 일 없음), 강조(aria-current)는 Work 하나`;
  }, main);

  // =========================== A23b 줄 개수 =============================================================
  await check('A23b', async () => {
    await SEL.row(main, '태그').click(); // 태그 줄 펼치기
    await until(async () => (await menuRows(main)).some((r) => r.name === TAG), 5000);
    const rows = await menuRows(main);
    const get = (n) => rows.find((r) => r.name === n)?.count;
    const got = { Personal: get(`${S} Personal`), Work: get(`${S} Work`), 폴더: get(`${S} 폴더`), 태그: get(TAG) };
    const want = { Personal: 3, Work: 1, 폴더: 1, 태그: 1 };
    const bad = Object.keys(want).filter((k) => got[k] !== want[k]);
    await SEL.row(main, '태그').click(); // 접기
    if (bad.length) throw new Error(`개수 다름: ${JSON.stringify(got)} (기대 ${JSON.stringify(want)})`);
    return `Personal 3(미완료 P1·하위 할 일·노트, 완료·삭제 제외), 폴더 안 Work 1(완료 제외), 폴더 1(안 목록의 합), 태그 ${TAG.slice(0, 4)}… 1`;
  }, main);

  // =========================== A21 폭 500·599·600·900·1400 ===============================================
  await check('A21', async () => {
    const res = [];
    let stage = '';
    try {
    for (const w of [500, 599, 600, 900, 1400]) {
      stage = `${w} 시작`;
      await main.setViewportSize({ width: w, height: 900 });
      await sleep(1200);
      await SEL.listLoaded(main).waitFor({ state: 'attached' });
      const narrow = w < 600;
      const hasHamburger = await SEL.menuOpen(main).count();
      const menuBox = await boxOf(SEL.menu(main));
      if (narrow) {
        if (hasHamburger !== 1) throw new Error(`${w}: 「메뉴 열기」 없음`);
        if (menuBox && menuBox.x + menuBox.width > 0 && menuBox.width > 0) throw new Error(`${w}: 서랍을 열기 전인데 메뉴가 보임`);
        stage = `${w} 서랍 열기`;
        await SEL.menuOpen(main).click();
        const open = await until(async () => { const b = await boxOf(SEL.menu(main)); return b && b.x >= -1 && b.width > 100 ? b : null; });
        if (!open.ok) throw new Error(`${w}: ☰ 를 눌러도 서랍이 안 열림`);
        await SEL.row(main, '기본함').click();
        const closed = await until(async () => { const b = await boxOf(SEL.menu(main)); return !b || b.x + b.width <= 0; });
        if (!closed.ok) throw new Error(`${w}: 줄을 골라도 서랍이 안 닫힘`);
      } else {
        if (hasHamburger) throw new Error(`${w}: 넓은데 「메뉴 열기」가 있음`);
        stage = `${w} 목록 상자`;
        const screen = await boxOf(SEL.inboxScreen(main));
        if (!menuBox || menuBox.x > 1 || menuBox.width < 100) throw new Error(`${w}: 왼쪽 고정 메뉴 없음`);
        if (!screen || screen.x < menuBox.x + menuBox.width - 1) throw new Error(`${w}: 메뉴와 목록이 겹침 (메뉴 끝 ${menuBox.x + menuBox.width}, 목록 시작 ${screen?.x})`);
      }
      // 겹침·잘림: 보이는 접근성 노드가 창 밖으로 나가지 않고 가로 스크롤이 없다
      const over = await main.evaluate((vw) => {
        const bad = [];
        for (const n of document.querySelectorAll('flt-semantics')) {
          const r = n.getBoundingClientRect();
          if (r.width === 0 || r.height === 0 || r.right <= 0) continue; // 닫힌 서랍
          if (r.right > vw + 1) bad.push(`${(n.innerText || n.getAttribute('aria-label') || '').slice(0, 20)}:${Math.round(r.right)}`);
        }
        return { bad, sw: document.scrollingElement.scrollWidth };
      }, w);
      if (over.bad.length || over.sw > w + 1) throw new Error(`${w}: 창 밖 노드 ${over.bad.slice(0, 3).join(', ')}, scrollWidth ${over.sw}`);
      stage = `${w} 빠른 추가`;
      await SEL.quickAddOpen(main).click();
      await SEL.quickAdd(main).waitFor();
      await sleep(600);
      const qb = await boxOf(SEL.quickAdd(main));
      if (!qb) throw new Error(`${w}: 빠른 추가 상자를 못 읽음`);
      const bottomGap = 900 - (qb.y + qb.height);
      const centerOff = Math.abs(qb.y + qb.height / 2 - 450);
      await shot(main, `a21-${w}`);
      await main.keyboard.press('Escape');
      await SEL.quickAdd(main).waitFor({ state: 'detached' });
      if (narrow && bottomGap > 40) throw new Error(`${w}: 빠른 추가가 아래 시트가 아님(아래 여백 ${Math.round(bottomGap)})`);
      if (!narrow && (centerOff > 60 || bottomGap < 100)) throw new Error(`${w}: 빠른 추가가 가운데 대화상자가 아님(가운데에서 ${Math.round(centerOff)}, 아래 여백 ${Math.round(bottomGap)})`);
      res.push(`${w}:${narrow ? '서랍+아래 시트' : '고정 메뉴+가운데'}`);
    }
    } catch (e) {
      throw new Error(`[${stage}] ${first(e)}`);
    } finally {
      await main.keyboard.press('Escape').catch(() => {});
      await main.setViewportSize({ width: 1280, height: 900 });
      await sleep(800);
    }
    return `${res.join(', ')}; 각 폭에서 창 밖 노드·가로 스크롤 0(긴 제목 할 일 포함), 넓은 폭은 메뉴와 목록이 안 겹침 (화면 artifacts/sprint-4A-1-a21-*.png)`;
  }, main);

  // =========================== A22 오른쪽 클릭 메뉴, N 단축키 ==============================================
  await check('A22', async () => {
    await SEL.row(main, '기본함').click();
    await SEL.listLoaded(main).waitFor({ state: 'attached' });
    await SEL.row(main, `${S} Work`).click({ button: 'right' });
    const pinItem = main.getByRole('menuitem', { name: '고정', exact: true });
    if (!(await until(async () => (await pinItem.count()) === 1, 5000)).ok) throw new Error('목록 줄 오른쪽 클릭에 「고정」 메뉴가 안 뜸');
    await main.keyboard.press('Escape');
    await pinItem.waitFor({ state: 'detached' });
    await SEL.row(main, '기본함').click();
    await sleep(500);
    await main.mouse.click(900, 600); // 글 칸이 아닌 빈 곳
    await main.keyboard.press('n');
    const opened = await until(async () => (await SEL.quickAdd(main).count()) === 1, 5000);
    if (!opened.ok) throw new Error('기본함에서 N 을 눌러도 빠른 추가가 안 열림');
    await until(async () => (await main.evaluate(() => document.activeElement?.getAttribute('aria-label'))) === '새 할 일 제목', 3000, 100);
    await sleep(400);
    await main.keyboard.type('n');
    const v = await SEL.newItemInput(main).inputValue();
    const n = await SEL.quickAdd(main).count();
    await main.keyboard.press('ControlOrMeta+A');
    await main.keyboard.press('Backspace');
    await main.keyboard.press('Escape');
    await SEL.quickAdd(main).waitFor({ state: 'detached' });
    if (v !== 'n' || n !== 1) throw new Error(`빠른 추가 칸에 n → 값 「${v}」, 빠른 추가 창 ${n}개`);
    return '목록 줄 오른쪽 클릭 → 「고정」 메뉴(길게 누르기와 같은 메뉴), 기본함에서 N → 빠른 추가 열림, 빠른 추가 칸에 n → 글자 n(창 1개)';
  }, main);

  // =========================== A25 고정 =================================================================
  await check('A25', async () => {
    const toast = async (t) => (await until(async () => (await main.getByText(t, { exact: true }).count()) > 0, 3000, 80)).ok;
    await SEL.row(main, '오늘').click({ button: 'right' });
    await main.getByRole('menuitem', { name: '고정', exact: true }).click();
    if (!(await toast('고정됨'))) throw new Error('「고정됨」 안내가 안 보임');
    const top = await until(async () => { const r = await menuRows(main); return r[0]?.name === `${S} Personal` && r[1]?.name === '오늘' && r.findIndex((x) => x.name === '전체') > 1 ? r : null; }, 5000);
    if (!top.ok) throw new Error(`고정 뒤 맨 위 순서: ${(await menuRows(main)).slice(0, 4).map((x) => x.name).join(' / ')}`);
    const serverPins = async () => ((await rest(tokA, 'pins?select=type,ref_id,position&order=position')).json ?? []);
    const sp = (await until(async () => { const p = await serverPins(); return p.length === origPins.length + 2 ? p : null; }, SYNC_WAIT)).value;
    if (!sp || sp.at(-1).type !== 'smartList' || sp.at(-2).ref_id !== LP.id) throw new Error(`서버 고정: ${JSON.stringify(sp?.map((p) => p.type))}`);
    // 두 번째 브라우저도 같은 순서
    const c2 = await browser.newContext({ viewport: { width: 1280, height: 900 }, storageState: STATE });
    const q = await c2.newPage();
    track(q, 'second');
    await openLoggedIn(q);
    const q2 = await until(async () => { const r = await menuRows(q); return r[0]?.name === `${S} Personal` && r[1]?.name === '오늘' ? r : null; }, SYNC_WAIT);
    await c2.close();
    if (!q2.ok) throw new Error('두 번째 브라우저의 고정 순서가 다름');
    // 폴더·태그도 고정
    await SEL.row(main, `${S} 폴더`).click({ button: 'right' });
    await main.getByRole('menuitem', { name: '고정', exact: true }).click();
    const t1 = await toast('고정됨');
    await SEL.row(main, '태그').click();
    await until(async () => (await menuRows(main)).some((r) => r.name === TAG), 5000);
    await SEL.row(main, TAG).last().click({ button: 'right' });
    await main.getByRole('menuitem', { name: '고정', exact: true }).click();
    const t2 = await toast('고정됨');
    const sp2 = (await until(async () => { const p = await serverPins(); return p.length === origPins.length + 4 ? p : null; }, SYNC_WAIT)).value;
    const types = (sp2 ?? []).map((p) => p.type);
    if (!t1 || !t2 || !types.includes('listGroup') || !types.includes('tag')) throw new Error(`폴더·태그 고정: 안내 ${t1}/${t2}, 서버 유형 ${types.join(',')}`);
    // 고정한 목록·태그를 지우면 그 고정 줄이 빠진다
    const d1 = await rpc(tokA, 'delete_list', { p_list_id: LP.id });
    const d2 = await rpc(tokA, 'delete_tag', { p_name: TAG });
    if (!d1.ok || !d2.ok) throw new Error(`REST 지우기 HTTP ${d1.status}/${d2.status}`);
    madeTags.length = 0;
    const gone = await until(async () => { const r = await menuRows(main); return !r.some((x) => x.name === `${S} Personal` || x.name === TAG) ? r : null; }, SYNC_WAIT);
    if (!gone.ok) throw new Error(`지운 목록·태그 고정 줄이 남음: ${(await menuRows(main)).slice(0, 5).map((x) => x.name).join(' / ')}`);
    // 고정 취소
    await SEL.row(main, '오늘').click({ button: 'right' });
    await main.getByRole('menuitem', { name: '고정 취소', exact: true }).click();
    // 메뉴 항목 「고정 취소」 글자와 헷갈리지 않게, 메뉴가 닫힌 뒤의 글자만 안내로 본다.
    await main.getByRole('menuitem').first().waitFor({ state: 'detached', timeout: 3000 }).catch(() => {});
    if (!(await toast('고정 취소'))) throw new Error('「고정 취소」 안내가 안 보임');
    const back = await until(async () => { const r = await menuRows(main); const i = r.findIndex((x) => x.name === '오늘'); return i > r.findIndex((x) => x.name === '전체') ? r : null; }, 5000);
    if (!back.ok) throw new Error('고정 취소 뒤 오늘이 특수 목록 자리로 안 돌아감');
    await SEL.row(main, '태그').click();
    return `오늘 오른쪽 클릭 → 「고정」 → 「고정됨」, 맨 위(저장 순서 Personal → 오늘), 서버 pins 끝이 smartList; 두 번째 브라우저 같은 순서; ` +
      `폴더·태그 고정(서버 유형 listGroup·tag); REST 로 고정한 목록·태그 지움 → 메뉴에서 그 고정 줄 빠짐; 「고정 취소」 → 안내·원래 자리`;
  }, main);

  // =========================== A26 새로 만들기 → 목록·태그 이름 창 ==========================================
  await check('A26', async () => {
    const make = async (kind, name) => {
      for (let k = 0; k < 2 && (await main.locator('flt-semantics[role="dialog"], flt-semantics[role="alertdialog"]').count()); k++) await main.keyboard.press('Escape');
      await SEL.menuAdd(main).click();
      await btn(main, '새로 만들기').click();
      await until(async () => (await btn(main, '목록').count()) > 0, 5000);
      await sleep(300);
      const opts = { list: await btn(main, '목록').count(), tag: await btn(main, '태그').count() };
      await btn(main, kind).click();
      // 4A-2 (계약 sprint-4A-2.md 10.1): 목록은 「목록 추가」 화면(이름 칸 INPUT 「이름」 + ✓ 「목록 저장」), 태그는 이름 한 칸 창 그대로.
      const field = main.getByRole('textbox', { name: '이름', exact: true });
      await field.waitFor();
      await typeIntoAny(main, field, name);
      await btn(main, kind === '목록' ? '목록 저장' : '저장').click();
      await field.waitFor({ state: 'detached' });
      return opts;
    };
    const ln = `${S} 새목록`;
    const o1 = await make('목록', `  ${ln}  `); // 앞뒤 공백 (N3)
    const r1 = await until(async () => (await menuRows(main)).some((r) => r.name === ln), 5000);
    const tn = `s4a1new${stamp % 100000}`;
    const o2 = await make('태그', tn);
    await SEL.row(main, '태그').click();
    const r2 = await until(async () => (await menuRows(main)).some((r) => r.name === tn), 5000);
    await SEL.row(main, '태그').click();
    const srv = await until(async () => {
      const l = (await rest(tokA, `lists?select=id,name&name=like.${encodeURIComponent(S + ' 새목록*')}`)).json ?? [];
      const t = (await rest(tokA, `tags?select=name&name=eq.${tn}`)).json ?? [];
      return l.length === 1 && t.length === 1 ? { l, t } : null;
    }, SYNC_WAIT);
    if (srv.value?.t?.length) madeTags.push(tn);
    if (!(o1.list && o1.tag && o2.list && o2.tag)) throw new Error(`새로 만들기의 목록·태그: ${JSON.stringify([o1, o2])}`);
    if (!r1.ok || !r2.ok) throw new Error(`메뉴에 안 생김: 목록 ${r1.ok}, 태그 ${r2.ok}`);
    if (!srv.ok) throw new Error('서버(REST)에 목록·태그가 안 생김');
    if (srv.value.l[0].name !== ln) throw new Error(`서버 목록 이름이 정리되지 않음: 「${srv.value.l[0].name}」`);
    const ghost = (await menuRows(main)).filter((r) => r.name.includes('새목록')).length;
    if (ghost !== 1) throw new Error(`메뉴의 새 목록 줄 ${ghost}개`);
    return `「추가」 → 「새로 만들기」에 목록·태그(키 없음 → 태그 있음), 목록 이름 창(앞뒤 공백 넣음) → 메뉴에 한 줄·서버 이름은 공백 지운 값, 태그 이름 창 → 태그 줄 아래에 생기고 서버에 있음. tags=hide 는 위젯 테스트(sprint-4A-1.sh A26)`;
  }, main);

  // =========================== A18 첫 당겨오기 실패 → 「다시 시도」 (새 컨텍스트, 세션 S2) =======================
  const ctxF = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const pf = await ctxF.newPage();
  track(pf, 'fresh');
  let a18ok = false;
  await check('A18', async () => {
    let blocked = 0;
    const handler = (route) => {
      if (route.request().url().includes('/rest/v1/rpc/email_exists')) return route.continue();
      blocked++;
      return route.abort('internetdisconnected');
    };
    await pf.route(`${E.url}/rest/v1/**`, handler);
    await toPasswordScreen(pf, E.email);
    await SEL.password(pf).waitFor({ timeout: STEP_LIMIT });
    await typeInto(pf, SEL.password(pf), '비밀번호', E.password);
    await SEL.loginButton(pf).click();
    const failShown = await until(async () => (await pf.getByText('목록을 불러오지 못했습니다.', { exact: false }).count()) > 0 && (await SEL.retry(pf).count()) === 1, LOAD_LIMIT);
    const title = await SEL.text(pf, '기본함').count();
    const plusDisabled = await SEL.quickAddOpen(pf).getAttribute('aria-disabled').catch(() => null);
    const loaded = await SEL.listLoaded(pf).count();
    await shot(pf, 'a18-failed');
    if (!failShown.ok) throw new Error(`실패 안내·「다시 시도」가 안 보임 (막은 요청 ${blocked})`);
    if (!title || plusDisabled !== 'true' || loaded) throw new Error(`제목 기본함 ${title}, 「+」 aria-disabled=${plusDisabled}, 목록 불러옴 ${loaded}`);
    await SEL.settings(pf).click();
    await SEL.logout(pf).waitFor();
    const logoutEnabled = (await SEL.logout(pf).getAttribute('aria-disabled')) !== 'true';
    await SEL.back(pf).click();
    await SEL.retry(pf).waitFor();
    await pf.unroute(`${E.url}/rest/v1/**`, handler);
    await SEL.retry(pf).click();
    await SEL.listLoaded(pf).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
    const plusAfter = await SEL.quickAddOpen(pf).getAttribute('aria-disabled').catch(() => null);
    if (!logoutEnabled || plusAfter === 'true') throw new Error(`로그아웃 단추 켜짐 ${logoutEnabled}, 복구 뒤 「+」 aria-disabled=${plusAfter}`);
    a18ok = true;
    return `rest/v1 요청 ${blocked}개 막고(email_exists 는 통과) 로그인 → 제목 「기본함」 + 「목록을 불러오지 못했습니다.」 + 「다시 시도」, 「+」 꺼짐, 목록 불러옴 없음, ` +
      `「설정」 → 「로그아웃」 켜짐(뒤로 돌아옴); 막기를 풀고 「다시 시도」 → 목록 불러옴, 「+」 켜짐`;
  }, pf);

  // =========================== A19 + A17 (main 컨텍스트, 세션 S0) ==========================================
  await check('A19', async () => {
    const want = serverInbox.slice(0, 3);
    if (!want.length) throw new Error('기본함에 서버 할 일이 없어 확인할 수 없음 — 확인 불가');
    for (let k = 0; k < 2 && (await main.locator('flt-semantics[role="dialog"], flt-semantics[role="alertdialog"]').count()); k++) { await main.keyboard.press('Escape'); await sleep(400); }
    await SEL.row(main, '기본함').click();
    await SEL.listLoaded(main).waitFor({ state: 'attached' });
    const host = new URL(E.url).host;
    const blockAll = (route) => route.abort('internetdisconnected');
    const isSupabase = (u) => u.host === host; // unroute 에 같은 함수를 넘겨야 풀린다
    await ctxMain.route(isSupabase, blockAll);
    const res = [];
    for (const expire of [false, true]) {
      if (expire && !(await expireStoredToken(main))) throw new Error('저장된 세션을 못 찾음');
      await openLoggedIn(main);
      const r = await until(async () => { for (const t of want) if (!(await SEL.text(main, t).count())) return null; return true; }, STEP_LIMIT);
      const login = await SEL.emailStart(main).count();
      if (!r.ok || login) throw new Error(`${expire ? '만료 토큰 + ' : ''}모두 막음: 할 일 제목 보임 ${r.ok}, 첫 화면 ${login} → ${await shot(main, 'a19')}`);
      res.push(`${expire ? '만료 토큰+' : ''}모두 막음 → 제목 ${want.length}개 보임(${r.ms}ms)`);
    }
    await ctxMain.unroute(isSupabase, blockAll);
    return `${res.join(', ')}, 첫 화면 없음`;
  }, main);

  await check('A17', async () => {
    if (!(await expireStoredToken(main))) throw new Error('저장된 세션을 못 찾음');
    const refreshes = [];
    main.on('request', (r) => { if (r.url().includes('/auth/v1/token') && r.url().includes('refresh_token')) refreshes.push(r.url()); });
    await openLoggedIn(main);
    if (await SEL.emailStart(main).count()) throw new Error('로그인 화면이 나옴');
    const title = `${S} A17`;
    await addItem(main, title);
    const r = await until(async () => ((await rest(tokA, `tasks?select=id&title=eq.${encodeURIComponent(title)}`)).json ?? []).length === 1, SYNC_WAIT);
    const err = await main.locator('flt-semantics', { hasText: /^동기화 오류/ }).count();
    if (!r.ok) throw new Error(`추가한 할 일이 서버에 없음 (갱신 요청 ${refreshes.length}, 동기화 오류 줄 ${err})`);
    return `만료 시각을 과거로·접근 토큰을 못 쓰게 바꾸고 새로고침 → 로그인 화면 없이 목록, 갱신 요청 ${refreshes.length}번, 빠른 추가한 할 일이 서버에 저장(${r.ms}ms)`;
  }, main);

  // =========================== A16 로그아웃 (ctxF 세션 S2), 다른 브라우저(S0)는 유지 ===========================
  await check('A16', async () => {
    if (!a18ok) await openLoggedIn(pf).catch(() => {});
    const s = await storedSession(pf);
    if (!s?.refresh) throw new Error('로그아웃 전 저장된 갱신 토큰을 못 찾음');
    await SEL.settings(pf).click();
    await SEL.logout(pf).click();
    // 이 세션에서는 친 글이 없다 → 확인 창(ITEM-116, 사람 결정 2026-12-27, 948fe7d·a185832)은 뜨면 안 된다. 뜨면 누르지 않고 실패로 둔다.
    const popup = () => pf.getByText('저장하지 않은 글이 있습니다', { exact: false }).count();
    const out1 = await until(async () => ((await popup()) ? 'popup' : (await SEL.emailStart(pf).count()) ? 'login' : null), STEP_LIMIT);
    if (out1.value === 'popup') {
      const where = await pf.getByText('로그아웃하면 지워집니다', { exact: false }).first().textContent({ timeout: 2000 }).catch(() => '본문을 못 읽음');
      throw new Error(`저장하지 않은 글이 없는데 로그아웃 확인 창이 뜸: 「${where}」 → ${await shot(pf, 'a16-popup')}`);
    }
    if (out1.value !== 'login') throw new Error('로그아웃 뒤 첫 화면이 안 뜸');
    await openFlutter(pf, APP_URL, { limitMs: LOAD_LIMIT });
    const again = await until(async () => (await SEL.emailStart(pf).count()) === 1, LOAD_LIMIT);
    const loadedAfter = await SEL.listLoaded(pf).count();
    const ref = await authPost('token?grant_type=refresh_token', { refresh_token: s.refresh });
    await openLoggedIn(main);
    const mainOk = (await SEL.emailStart(main).count()) === 0;
    if (!again.ok || loadedAfter) throw new Error(`새로고침 뒤 첫 화면 ${again.ok}, 목록 ${loadedAfter}`);
    if (ref.status < 400 || ref.status >= 500) throw new Error(`로그아웃한 갱신 토큰으로 갱신 → HTTP ${ref.status}`);
    if (!mainOk) throw new Error('다른 브라우저가 로그아웃됨');
    return `「설정」 → 「로그아웃」(확인 창 없음) → 첫 화면, 새로고침해도 첫 화면; 로그아웃한 갱신 토큰 REST 갱신 → HTTP ${ref.status} ${ref.json?.error_code ?? ''}; 다른 브라우저(다른 세션) 새로고침 → 계속 목록`;
  }, pf);
  await ctxF.close();
  await ctxMain.close();
  await ctxP.close();

  // =========================== FULL: 새 계정 기준 ==========================================================
  if (FULL) await fullChecks();
  else info('FULL', 'SPRINT4A1_FULL=1 이 아니어서 A6·A7·A8·A10·A13b·A23(새 계정)·A24·A26(서버 거절)·화면 찍기를 돌리지 않음');
} catch (e) {
  fail('A0', `준비 단계 실패: ${first(e)}`);
} finally {
  try {
    await cleanupA();
    if (tokA && origSettings) await rest(tokA, `user_settings?id=eq.${origSettings.id}`, { method: 'PATCH', body: JSON.stringify({ data: origSettings.data }) });
    if (tokA && origPins) await rpc(tokA, 'put_pins', { p_items: origPins });
    if (tokA) {
      const left = {
        lists: ((await rest(tokA, `lists?select=id&name=like.${encodeURIComponent('S4A1*')}`)).json ?? []).length,
        tasks: ((await rest(tokA, `tasks?select=id&title=like.${encodeURIComponent('S4A1*')}`)).json ?? []).length,
        pins: ((await rest(tokA, 'pins?select=id')).json ?? []).length,
      };
      const st2 = (await rest(tokA, 'user_settings?select=data')).json?.[0]?.data;
      const same = JSON.stringify(st2) === JSON.stringify(origSettings?.data);
      if (left.lists || left.tasks || left.pins !== origPins?.length || !same) fail('CLEAN', `정리 뒤 남은 것: ${JSON.stringify(left)}, 설정 원래대로 ${same}`);
      else pass('CLEAN', `TEST_EMAIL 의 검사 목록·할 일·태그·폴더 지움, 고정 ${left.pins}개·설정 검사 전 값으로 되돌림`);
    }
  } catch (e) {
    fail('CLEAN', `정리 실패: ${first(e)}`);
  }
  await browser.close();
}

// ---- 새 계정이 필요한 기준 (SPRINT4A1_FULL=1) ---------------------------------------------------------
async function fullChecks() {
  const pwd = `Hx-${Math.random().toString(36).slice(2)}-${stamp % 997}`; // 실행 때 만들고 저장·출력하지 않는다
  const emailOf = (tag) => `harness-s4a1-${tag}-${stamp}@example.com`;
  const accounts = {};
  // SPRINT4A1_FULL_ONLY=A24 처럼 주면 그 묶음만 돈다(다시 잴 때 새 계정 수를 줄이려고). 묶음: A13b, A8(A7·A6·A23-new·화면 찍기), A10, A24(A26 서버 거절).
  const only = (process.env.SPRINT4A1_FULL_ONLY ?? '').split(',').filter(Boolean);
  const wantFull = (id) => !only.length || only.includes(id);

  // A13b 없는 이메일 재설정 요청 → 200 (메일 안 나감)
  if (wantFull('A13b')) await check('A13b', async () => {
    const r = await authPost('recover', { email: emailOf('none') });
    if (r.status === 429) throw new Error('HTTP 429 (횟수 제한) — 환경 확인 불가, H5 의 메일 한도 시간을 사람에게 알릴 것');
    if (r.status !== 200) throw new Error(`HTTP ${r.status} ${r.text.slice(0, 80)}`);
    return `POST /auth/v1/recover 없는 이메일 → HTTP 200 (앱의 같은 안내는 위젯 테스트, sprint-4A-1.sh A13b)`;
  });

  // A8 가입 흐름 (화면) — 새 계정 1
  if (wantFull('A8')) {
  const c = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const p = await c.newPage();
  track(p, 'signup');
  const e1 = emailOf('a8');
  await check('A8', async () => {
    await toPasswordScreen(p, `  ${e1.toUpperCase()} `);
    await SEL.signUpPasswordGroup(p).waitFor({ timeout: STEP_LIMIT });
    const guide = await p.getByText(`${e1}을(를) 사용하여 가입하세요.`, { exact: true }).count();
    const hint = await SEL.signUpPassword(p).count();
    const boxes = await p.getByRole('textbox').count();
    const title = await SEL.text(p, '회원가입').count();
    if (!guide || !hint || boxes !== 1 || !title) throw new Error(`가입 화면: 안내 ${guide}, 힌트 칸 ${hint}, 입력 칸 ${boxes}(표시 이름 칸 없어야 함), 제목 ${title}`);
    await SEL.back(p).click();
    await SEL.email(p).waitFor();
    const kept = await SEL.email(p).inputValue();
    if (kept.trim().toLowerCase() !== e1) throw new Error('「←」 뒤 이메일 칸 값이 넣은 이메일이 아님');
    await SEL.next(p).click();
    await SEL.signUpPasswordGroup(p).waitFor({ timeout: STEP_LIMIT });
    await typeInto(p, SEL.signUpPassword(p), '비밀번호 설정: 8~64자', pwd);
    await SEL.signUpButton(p).click();
    await SEL.listLoaded(p).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
    const s = await storedSession(p);
    accounts.a8 = { email: e1, token: s?.access };
    return '「이메일로 로그인」 → 대문자·공백 섞은 새 이메일 + 「다음」 → 「회원가입」(정리한 이메일이 든 안내, 힌트 「비밀번호 설정: 8~64자」, 입력 칸 1개) → 「←」 이메일 칸 값 그대로 → 가입 → 메일 확인 없이 기본함(목록 불러옴)';
  }, p);

  // A7 새 계정 기본값 (REST)
  await check('A7', async () => {
    const t = accounts.a8?.token;
    if (!t) throw new Error('A8 가입이 안 돼 확인 불가');
    const prof = (await rest(t, 'profiles?select=display_name')).json ?? [];
    const set = (await rest(t, 'user_settings?select=data')).json ?? [];
    const inb = (await rest(t, 'lists?select=id&is_inbox=eq.true')).json ?? [];
    const v = set[0]?.data?.smartListVisibility;
    const local = e1.split('@')[0];
    if (prof[0]?.display_name !== local) throw new Error('display_name 이 이메일 @ 앞부분이 아님');
    if (!v || v.all !== 'hide' || v.tomorrow !== 'hide' || v.week !== 'hide') throw new Error(`smartListVisibility=${JSON.stringify(v)}`);
    if (inb.length !== 1) throw new Error(`기본함 ${inb.length}개`);
    return `display_name = 이메일 @ 앞부분, smartListVisibility all·tomorrow·week = hide (${Object.keys(v).length}키), 기본함 1`;
  });

  // A6 email_exists (anon)
  await check('A6', async () => {
    const call = async (x) => { const r = await rest(null, 'rpc/email_exists', { method: 'POST', body: JSON.stringify({ p_email: x }) }); return { s: r.status, t: r.text.trim() }; };
    const cases = [[`  ${e1.toUpperCase()}\t`, 'true'], [e1, 'true'], [emailOf('none'), 'false'], ['%', 'false'], ['', 'false'], ['harness-s4a1-%', 'false']];
    const bad = [];
    for (const [x, want] of cases) { const r = await call(x); if (r.s !== 200 || r.t !== want) bad.push(`${x.length}자 → ${r.s} ${r.t.slice(0, 20)}`); }
    if (bad.length) throw new Error(bad.join('; '));
    return `anon 키 rpc/email_exists: 대문자+앞뒤 공백 true, 그대로 true, 없는 이메일·%·''·부분 일치 false, 본문은 true/false 하나뿐`;
  });

  // A23 새 계정: 전체·내일·다음 7일 줄 없음 + 원본 비교 화면 찍기
  await check('A23-new', async () => {
    const rows = (await menuRows(p)).map((r) => r.name);
    const hidden = ['전체', '내일', '다음 7일'].filter((n) => rows.includes(n));
    if (hidden.length || !rows.includes('오늘') || !rows.includes('기본함') || !rows.includes('태그')) throw new Error(`새 계정 메뉴: ${rows.join(' / ')}`);
    return `새 계정 메뉴 = ${rows.join(' / ')} (전체·내일·다음 7일 없음)`;
  }, p);
  await captureShots(accounts.a8?.token, c).catch((e) => info('SHOT', `화면 찍기 실패: ${first(e)}`));
  await c.close();
  }

  // A10 가입 화면을 연 뒤 다른 곳(REST)에서 같은 이메일 가입 → 「이미 가입된 이메일입니다.」 — 새 계정 2
  if (wantFull('A10')) await check('A10', async () => {
    const c2 = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const q = await c2.newPage();
    track(q, 'taken');
    const e2 = emailOf('a10');
    await toPasswordScreen(q, e2);
    await SEL.signUpPasswordGroup(q).waitFor({ timeout: STEP_LIMIT });
    const su = await authPost('signup', { email: e2, password: pwd });
    if (su.status === 429) throw new Error('REST 가입 429 — 환경 확인 불가');
    if (su.status !== 200) throw new Error(`REST 가입 HTTP ${su.status}`);
    await typeInto(q, SEL.signUpPassword(q), '비밀번호 설정: 8~64자', pwd + 'x');
    await SEL.signUpButton(q).click();
    const r = await until(async () => (await q.getByText('이미 가입된 이메일입니다.', { exact: false }).count()) > 0);
    await sleep(1500);
    const loaded = await SEL.listLoaded(q).count();
    const sess = await storedSession(q);
    await shot(q, 'a10');
    await c2.close();
    if (!r.ok) throw new Error('「이미 가입된 이메일입니다.」 가 안 보임');
    if (loaded || sess?.access) throw new Error(`로그인됨 (목록 ${loaded}, 저장 세션 ${!!sess?.access})`);
    return '가입 화면을 연 뒤 REST 로 같은 이메일 가입 → 「회원가입」 → 「이미 가입된 이메일입니다.」, 목록·저장 세션 없음';
  });

  // A24 구분선 — 새 계정 3 (REST 가입, 화면은 로그인). 이어서 같은 계정으로 A26 의 서버 거절(목록 한도).
  if (!wantFull('A24')) return;
  const e3 = emailOf('a24');
  const su3 = await authPost('signup', { email: e3, password: pwd });
  if (su3.status !== 200 || !su3.json?.access_token) { fail('A24', `REST 가입 HTTP ${su3.status} (429 면 환경 확인 불가)`); return; }
  const t3 = su3.json.access_token;
  const c3 = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const q = await c3.newPage();
  track(q, 'divider');
  const gap = async () => {
    const r = await menuRows(q);
    const tag = r.find((x) => x.name === '태그'), firstList = r.find((x) => x.name.startsWith('S4A1'));
    return Math.round(firstList.y - (tag.y + tag.h));
  };
  await check('A24', async () => {
    for (let k = 1; k <= 4; k++) await ins(t3, 'lists', { name: `S4A1 L${k}`, sort_order: 10 + k });
    await login(q, e3, pwd);
    await until(async () => (await menuRows(q)).some((r) => r.name === 'S4A1 L4'), SYNC_WAIT);
    await sleep(500);
    const gPlain4 = await gap();
    await shot(q, 'a24-plain4');
    // 폴더를 만들고 L4 대신 폴더 안 G1 — 일반 목록은 그대로 4개(폴더 안 1)
    const l4 = (await rest(t3, `lists?select=id&name=eq.${encodeURIComponent('S4A1 L4')}`)).json[0];
    await rpc(t3, 'delete_list', { p_list_id: l4.id });
    const g = await ins(t3, 'list_groups', { name: 'S4A1 폴더', sort_order: 30 });
    await ins(t3, 'lists', { name: 'S4A1 G1', group_id: g.id, sort_order: 31 });
    await until(async () => { const r = await menuRows(q); return r.some((x) => x.name === 'S4A1 G1') && !r.some((x) => x.name === 'S4A1 L4'); }, SYNC_WAIT);
    await sleep(500);
    const gFolder4 = await gap();
    await shot(q, 'a24-4');
    await ins(t3, 'lists', { name: 'S4A1 G2', group_id: g.id, sort_order: 32 });
    await until(async () => (await menuRows(q)).some((r) => r.name === 'S4A1 G2'), SYNC_WAIT);
    await sleep(500);
    const gFolder5 = await gap();
    await shot(q, 'a24-5');
    const res = `일반 목록 4개(폴더 없음) → 태그 줄과 첫 목록 사이 ${gPlain4}px, 4개(3개 + 폴더 안 1) → ${gFolder4}px, 폴더 안에 하나 더(5개) → ${gFolder5}px (구분선이 있으면 9px = 높이 1 + 위아래 4)`;
    if (!(gPlain4 < 2 && gFolder4 < 2 && gFolder5 >= 8)) throw new Error(`구분선이 일반 목록 수와 맞지 않음: ${res} → harness/checks/artifacts/sprint-4A-1-a24-{plain4,4,5}.png`);
    return `${res}, 화면 artifacts/sprint-4A-1-a24-{plain4,4,5}.png`;
  }, q);
  // A26 서버 거절: 무료 목록 한도까지 채우고 화면에서 하나 더 → 「저장 오류」, 메뉴에 유령 줄 없음 (Q-a 판정, 4A-1 N3)
  await check('A26', async () => {
    const lim = (await rest(t3, 'plan_limits?select=max_lists&plan=eq.free')).json?.[0]?.max_lists;
    // 한도(T21)는 받은편지함·보관 목록을 빼고 센다
    let n = ((await rest(t3, 'lists?select=id&is_inbox=eq.false&is_closed=eq.false')).json ?? []).length;
    for (let k = 5; n < lim; k++, n++) await ins(t3, 'lists', { name: `S4A1 L${k}`, sort_order: 40 + k });
    await until(async () => (await menuRows(q)).filter((r) => /^S4A1 [LG]\d/.test(r.name)).length >= n, SYNC_WAIT);
    await SEL.menuAdd(q).click();
    await btn(q, '새로 만들기').click();
    await until(async () => (await btn(q, '목록').count()) > 0, 5000);
    await btn(q, '목록').click();
    const field = q.getByRole('textbox', { name: '이름', exact: true });
    await typeIntoAny(q, field, 'S4A1 넘침');
    await btn(q, '목록 저장').click(); // 4A-2 10.1: 「목록 추가」 화면의 ✓
    // 2회차: 되돌림 안내는 기존 「저장 못 함」 경로(Q61·Q62, 접근성 이름 「동기화 안내」)로 나오고 글자는 「저장 오류」 줄과 같은 「저장하지 못했습니다」다.
    // 어느 이름의 줄로 나왔는지 함께 적는다(평가 파일 「확인 필요」).
    // 4A-2 (계약 sprint-4A-2.md 10.1 2행·K6): 목록 한도 거절의 글자는 「무료 목록의 개수 제한에 도달했습니다.」(Q6). 어느 이름의 줄로 나왔는지 적는다.
    let errVia = '';
    const errLine = await until(async () => {
      const hit = await q.evaluate((t) => [...document.querySelectorAll('flt-semantics')].filter((n) => (n.innerText || '').includes(t)).map((n) => n.getAttribute('aria-label') || (n.innerText || '').split('\n')[0]).sort((a, b) => a.length - b.length)[0], LIMIT_TEXT);
      if (hit) { errVia = hit.slice(0, 20); return true; }
      return false;
    }, SYNC_WAIT, 100);
    const ghost = await until(async () => !(await menuRows(q)).some((r) => r.name === 'S4A1 넘침'), SYNC_WAIT);
    const srv = ((await rest(t3, `lists?select=id&name=eq.${encodeURIComponent('S4A1 넘침')}`)).json ?? []).length;
    const codeLine = await q.locator('flt-semantics', { hasText: /LIMIT_EXCEEDED/ }).count();
    await shot(q, 'a26-reject');
    // 2회차: 새로고침 뒤에도 유령 줄·코드 그대로의 오류 줄이 없어야 한다 (1회차 실패가 바로 이 둘)
    await openLoggedIn(q);
    await until(async () => (await menuRows(q)).some((r) => r.name === 'S4A1 L5'), SYNC_WAIT);
    await sleep(2500);
    const ghostAfter = (await menuRows(q)).filter((r) => r.name === 'S4A1 넘침').length;
    const codeAfter = await q.locator('flt-semantics', { hasText: /LIMIT_EXCEEDED|^동기화 오류$/ }).count();
    await shot(q, 'a26-reject-reload');
    // 좁은 폭(서랍)에서도: 서랍을 연 채로 거절되면 서랍 안에서 안내가 보이고 유령 줄이 없다
    await q.setViewportSize({ width: 411, height: 840 });
    await sleep(1500);
    await SEL.menuOpen(q).click();
    await SEL.menu(q).waitFor({ timeout: 5000 });
    await sleep(800);
    await SEL.menuAdd(q).click();
    await btn(q, '새로 만들기').click();
    await until(async () => (await btn(q, '목록').count()) > 0, 5000);
    await btn(q, '목록').click();
    const field2 = q.getByRole('textbox', { name: '이름', exact: true });
    await typeIntoAny(q, field2, 'S4A1 넘침2');
    await btn(q, '목록 저장').click();
    // 4A-2 2장 단계 1: ✓ 뒤 「목록 추가」 화면이 닫히고, 메뉴가 보이는 동안이면 메뉴 안 토스트에 문구
    const narrowNotice = await until(async () => (await SEL.menu(q).count()) > 0 && (await q.getByText(LIMIT_TEXT, { exact: true }).count()) > 0, SYNC_WAIT, 100);
    const narrowGhost = await until(async () => !(await menuRows(q)).some((r) => r.name === 'S4A1 넘침2'), SYNC_WAIT);
    await shot(q, 'a26-reject-narrow');
    await q.keyboard.press('Escape');
    await q.setViewportSize({ width: 1280, height: 900 });
    await sleep(1000);
    if (!errLine.ok || !ghost.ok || srv || codeLine || ghostAfter || codeAfter || !narrowNotice.ok || !narrowGhost.ok)
      throw new Error(`서버 거절(목록 한도 ${lim}) 때 「무료 목록의 개수 제한에 도달했습니다.」 줄 ${errLine.ok}(${errVia || '없음'}), 유령 줄 없음 ${ghost.ok}, 서버 행 ${srv}, 「동기화 오류」·코드 글자 ${codeLine}, 새로고침 뒤 유령 줄 ${ghostAfter}·코드 글자 ${codeAfter}, 411 서랍 안내 ${narrowNotice.ok}·유령 줄 없음 ${narrowGhost.ok} → artifacts/sprint-4A-1-a26-reject{,-reload,-narrow}.png`);
    return `(서버 거절) 목록 ${n}개(무료 한도 ${lim})에서 「목록 추가」 화면으로 하나 더 → 「무료 목록의 개수 제한에 도달했습니다.」 줄(${errVia}), 메뉴에 유령 줄 없음, 서버 행 0, 「동기화 오류」·LIMIT_EXCEEDED 글자 0, 새로고침 뒤에도 유령 줄·코드 글자 0, 411 서랍을 연 채 거절 → 서랍 안에 같은 문구·유령 줄 없음 (4A-2 10.1 로 고쳐 씀)`;
  }, q);
  // A26 태그(2회차): 태그 수 한도는 서버에 없다(마이그레이션에 max_lists 만). 실제로 나는 거절 = 대소문자만 다른 같은 이름(유일 인덱스).
  // 기대: 유령 줄(두 번째 태그 줄)·「동기화 오류」 없음, 새로고침 뒤에도 그 이름의 태그 줄 하나. 이어서 N3: 앞뒤 공백은 다듬고, 공백만이면 만들지 않는다.
  await check('A26', async () => {
    const tagRows = async (re) => {
      if (!(await menuRows(q)).some((r) => re.test(r.name))) { await SEL.row(q, '태그').click(); await sleep(600); }
      return (await menuRows(q)).filter((r) => re.test(r.name));
    };
    const dialogMake = async (name) => {
      await SEL.menuAdd(q).click();
      await btn(q, '새로 만들기').click();
      await until(async () => (await btn(q, '태그').count()) > 0, 5000);
      await btn(q, '태그').click();
      const field = q.getByRole('textbox', { name: '이름', exact: true });
      await field.waitFor();
      await typeIntoAny(q, field, name);
      await btn(q, '저장').click();
      return field;
    };
    await ins(t3, 'tags', { name: 'S4A1Dup', sort_order: 1 });
    await until(async () => (await tagRows(/^S4A1Dup$/i)).length === 1, SYNC_WAIT);
    const f1 = await dialogMake('s4a1dup');
    await f1.waitFor({ state: 'detached', timeout: 5000 }).catch(() => {});
    // 4A-2 10.1 1행: 앱이 대소문자만 다른 이름을 미리 막고 창 안에 안내를 보인다(A32) — 안내를 적고 창을 닫은 뒤 메뉴를 본다.
    const dupNotice = await q.getByText('이미 있는 태그 이름입니다.', { exact: true }).count();
    for (let k = 0; k < 2 && (await q.locator('flt-semantics[role="dialog"], flt-semantics[role="alertdialog"]').count()); k++) { await q.keyboard.press('Escape'); await sleep(400); }
    await sleep(SYNC_WAIT > 8000 ? 8000 : SYNC_WAIT);
    const dupNow = (await tagRows(/^s4a1dup$/i)).map((r) => r.name);
    const codeNow = await q.locator('flt-semantics', { hasText: /동기화 오류|23505|duplicate/i }).count();
    await shot(q, 'a26-tag-dup');
    await openLoggedIn(q);
    await sleep(2500);
    const dupAfter = (await tagRows(/^s4a1dup$/i)).map((r) => r.name);
    const srvDup = ((await rest(t3, 'tags?select=name')).json ?? []).filter((t) => /^s4a1dup$/i.test(t.name)).map((t) => t.name);
    // N3: 앞뒤 공백 → 다듬어 저장, 공백만 → 만들지 않음
    const f2 = await dialogMake('  s4a1sp  ');
    await f2.waitFor({ state: 'detached', timeout: 5000 }).catch(() => {});
    const sp = await until(async () => ((await rest(t3, 'tags?select=name&name=eq.s4a1sp')).json ?? []).length === 1, SYNC_WAIT);
    const before = ((await rest(t3, 'tags?select=id')).json ?? []).length;
    const f3 = await dialogMake('   ');
    await sleep(1500);
    const blankStillOpen = (await f3.count()) > 0;
    for (let k = 0; k < 2 && (await q.locator('flt-semantics[role="dialog"], flt-semantics[role="alertdialog"]').count()); k++) await q.keyboard.press('Escape');
    await sleep(SYNC_WAIT > 5000 ? 5000 : SYNC_WAIT);
    const after = ((await rest(t3, 'tags?select=id')).json ?? []).length;
    const codeEnd = await q.locator('flt-semantics', { hasText: /동기화 오류/ }).count();
    await shot(q, 'a26-tag-trim');
    const res = `대소문자만 다른 태그(서버 S4A1Dup, 화면 s4a1dup) → 창 안 안내 ${dupNotice}, 닫은 뒤 메뉴 ${JSON.stringify(dupNow)}·오류 글자 ${codeNow}, 새로고침 뒤 ${JSON.stringify(dupAfter)}, 서버 ${JSON.stringify(srvDup)}; 「  s4a1sp  」 → 서버 s4a1sp ${sp.ok}; 공백만 → 창 그대로 ${blankStillOpen}, 서버 태그 수 ${before}→${after}, 끝에 「동기화 오류」 ${codeEnd}`;
    if (dupNow.length !== 1 || dupAfter.length !== 1 || srvDup.length !== 1 || codeNow || !sp.ok || after !== before || codeEnd)
      throw new Error(`${res} → artifacts/sprint-4A-1-a26-tag-{dup,trim}.png`);
    return res;
  }, q);
  await c3.close();
}

async function captureShots(token, signedCtx) {
  if (!token) throw new Error('토큰 없음');
  const per = await ins(token, 'lists', { name: 'Personal', sort_order: 10 }); // 원본 순서: Personal → Project(Work)
  const g = await ins(token, 'list_groups', { name: 'Project', sort_order: 11 });
  const work = await ins(token, 'lists', { name: 'Work', group_id: g.id, sort_order: 12 });
  const inb = (await rest(token, 'lists?select=id&is_inbox=eq.true')).json[0];
  for (const [t, l] of [['Workout', inb.id], ['Return book', inb.id], ['Groceries', inb.id], ['Call mom', per.id], ['Read', per.id], ['Write report', work.id], ['Research', work.id]])
    await ins(token, 'tasks', { title: t, list_id: l });
  const state = await signedCtx.storageState();
  const ctx = await browser.newContext({ viewport: { width: 411, height: 840 }, deviceScaleFactor: 2.625, storageState: state });
  const p = await ctx.newPage();
  track(p, 'shot');
  await openLoggedIn(p);
  await until(async () => (await p.getByText('Groceries', { exact: true }).count()) > 0, SYNC_WAIT);
  await sleep(1500);
  await p.screenshot({ path: join(ART, 'sprint-4A-1-shot-03-inbox.png') });
  await SEL.menuOpen(p).click();
  await until(async () => (await menuRows(p)).some((r) => r.name === 'Work'), 5000);
  await sleep(1000);
  await p.screenshot({ path: join(ART, 'sprint-4A-1-shot-02-menu.png') });
  await p.keyboard.press('Escape');
  await sleep(800);
  await SEL.quickAddOpen(p).click();
  await SEL.quickAdd(p).waitFor();
  await sleep(1000);
  await p.screenshot({ path: join(ART, 'sprint-4A-1-shot-10-quickadd-empty.png') });
  await ctx.close();
  const ctx2 = await browser.newContext({ viewport: { width: 411, height: 840 }, deviceScaleFactor: 2.625 });
  const q = await ctx2.newPage();
  track(q, 'shot-login');
  await openFlutter(q, APP_URL, { limitMs: LOAD_LIMIT });
  await SEL.emailStart(q).waitFor({ timeout: LOAD_LIMIT });
  await sleep(1000);
  await q.screenshot({ path: join(ART, 'sprint-4A-1-shot-01-login.png') });
  await SEL.emailStart(q).click();
  await SEL.email(q).waitFor();
  await sleep(1000);
  await q.screenshot({ path: join(ART, 'sprint-4A-1-shot-s1-01-email.png') });
  // 3회차: 원본 캡처의 이메일(19자)과 같은 길이의 없는 이메일 — 안내 줄이 원본처럼 한 줄이 되게(계정은 만들지 않는다).
  await typeInto(q, SEL.email(q), '이메일', `h${String(stamp % 1e6).padStart(6, '0')}@example.com`);
  await SEL.next(q).click();
  await SEL.signUpPasswordGroup(q).waitFor({ timeout: STEP_LIMIT });
  await sleep(1000);
  await q.screenshot({ path: join(ART, 'sprint-4A-1-shot-s1-02-signup-password.png') });
  await ctx2.close();
  info('SHOT', 'artifacts/sprint-4A-1-shot-{01-login,s1-01-email,s1-02-signup-password,02-menu,03-inbox,10-quickadd-empty}.png');
}

writeFileSync(join(ART, 'sprint-4A-1-pageerrors.log'), pageErrors.join('\n\n') + '\n');
if (pageErrors.length === 0) pass('A4', '페이지 예외 0건 (검사 전체)');
else fail('A4', `페이지 예외 ${pageErrors.length}건 (첫 줄: ${pageErrors[0].split('\n')[1]?.slice(0, 120) ?? ''}) → harness/checks/artifacts/sprint-4A-1-pageerrors.log`);
process.exit(failed ? 1 : 0);
