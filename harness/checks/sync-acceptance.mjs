// 동기화 인수 검사 S1~S5 (브라우저 두 개) — 평가자 작성 (sync-acceptance.example.mjs 를 앱에 맞게 채움).
// harness/sync-contract.md §1.1 의 대표 흐름만 다룬다. 계약 1T 의 A36(S1)·A37(S2)·A38(S3)·A39(S4)·A40(S5).
//
// - 독립 브라우저 컨텍스트 A·B(같은 계정 TEST_EMAIL), C(TEST_EMAIL_2)로 "기기"를 흉내 낸다.
// - 입력 칸은 클릭한 뒤 키보드로 친다 (`fill` 은 Flutter 컨트롤러에 반영되지 않는다, 스프린트 0 기록).
// - 서버 확인은 사용자 토큰(비밀번호 로그인)으로만 한다. service role 키를 쓰지 않는다. 값은 출력하지 않는다.
// - 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6 `purge_tasks(p_skip_trash)` 로 지운다 (가입·재설정 메일 없음).
// - 서버에 닿기 전에 guard.sh 를 부른다. 제한값은 sync-contract.md §2 (명세 값이 아니라 검사의 제한값).
// 출력: 시나리오 하나당 "PASS|FAIL <id> … (<ms>ms)". 하나라도 FAIL 이면 종료 코드 1.

import { execFileSync } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import { hoverRow, UNDO_MS } from './sprint-4A-2-lib.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..', '..');
const ART = join(HERE, 'artifacts');
mkdirSync(ART, { recursive: true });

// --- guard ------------------------------------------------------------------
try {
  execFileSync('bash', [join(HERE, 'guard.sh')], { stdio: ['ignore', 'ignore', 'inherit'] });
} catch {
  console.log('FAIL S0 guard.sh 가 중단시킴 — 서버 검사를 하지 않음');
  process.exit(1);
}

// --- 값 읽기 (run-all.sh 가 넘긴 값, 없으면 env.sh 로 직접. 출력하지 않는다) -----------
function envFrom(file, key) {
  return execFileSync('bash', ['-c', '. "$1"; env_value "$2" "$3"', '_', join(HERE, 'env.sh'), file, key], {
    encoding: 'utf8',
  });
}
const E = {
  url: process.env.SUPABASE_URL || envFrom(join(ROOT, 'app/.env.test'), 'SUPABASE_URL'),
  anon: process.env.SUPABASE_ANON_KEY || envFrom(join(ROOT, 'app/.env.test'), 'SUPABASE_ANON_KEY'),
  email: process.env.TEST_EMAIL || envFrom(join(ROOT, '.env.test'), 'TEST_EMAIL'),
  password: process.env.TEST_PASSWORD || envFrom(join(ROOT, '.env.test'), 'TEST_PASSWORD'),
  email2: process.env.TEST_EMAIL_2 || envFrom(join(ROOT, '.env.test'), 'TEST_EMAIL_2'),
  password2: process.env.TEST_PASSWORD_2 || envFrom(join(ROOT, '.env.test'), 'TEST_PASSWORD_2'),
};
for (const [k, v] of Object.entries(E)) {
  if (!v) {
    console.log(`FAIL S0 검사 값 ${k} 가 비어 있음 (.env.test 확인 필요)`);
    process.exit(1);
  }
}
const APP_URL = process.env.APP_URL ?? 'http://localhost:8080';
const SIGNAL_LIMIT = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000);
const PULL_LIMIT = Number(process.env.SYNC_PULL_LIMIT_MS ?? 5000);
const LOAD_LIMIT = Number(process.env.APP_LOAD_LIMIT_MS ?? 60000);
const STEP_LIMIT = 20000;

// ---- 앱의 접근성 이름 (계약 1T 「웹 검사 접근성 이름」 표) -------------------------
// 4A-1 검수에서 갱신(계약 4A-1 10.1): 두 단계 로그인(「이메일로 로그인」 → 이메일 → 「다음」 → 비밀번호 → 「로그인 버튼」),
// 화면 제목 「기본함」(로드 완료는 「목록 불러옴」 표지 — 로컬 데이터를 읽은 뒤에만 있고 웹에서는 글자 노드로 나온다),
// 줄 입력 칸 대신 빠른 추가(「빠른 추가 열기」 → 「새 할 일 제목」 → 「할 일 추가」, 저장 뒤에도 열려 있으므로 Esc 로 닫는다).
// 입력 칸: 감싼 그룹(「로그인 이메일」·「로그인 비밀번호」) 안의 INPUT 이 보이는 이름 「이메일」·「비밀번호」를 가진다.
const SEL = {
  emailStart: (p) => p.getByRole('button', { name: '이메일로 로그인', exact: true }),
  // 4A-1 검수 2회차: 로그인 칸을 원본 배치로 바꾼 뒤 INPUT 자체 이름(이름표 「이메일」·「비밀번호」)이 없어졌다. 계약 4A-1 3장의 칸 이름(감싼 노드)으로 찾는다.
  email: (p) => p.getByRole('group', { name: '로그인 이메일', exact: true }).getByRole('textbox'),
  next: (p) => p.getByRole('button', { name: '다음', exact: true }),
  password: (p) => p.getByRole('group', { name: '로그인 비밀번호', exact: true }).getByRole('textbox'),
  loginButton: (p) => p.getByRole('button', { name: '로그인 버튼', exact: true }),
  listLoaded: (p) => p.getByText('목록 불러옴', { exact: true }),
  quickAddOpen: (p) => p.getByRole('button', { name: '빠른 추가 열기', exact: true }),
  quickAdd: (p) => p.getByRole('group', { name: '빠른 추가', exact: true }),
  newItemInput: (p) => p.getByRole('textbox', { name: '새 할 일 제목', exact: true }),
  addButton: (p) => p.getByRole('button', { name: '할 일 추가', exact: true }),
  item: (p, text) => p.getByText(text, { exact: true }),
  deleteButtonFor: (p, text) => p.getByRole('button', { name: `${text} 바로 삭제`, exact: true }),
};

// 입력 칸을 클릭하고 포커스가 옮겨진 것을 확인한 뒤 잠시 기다렸다가 키보드로 친다 (빨리 치면 앞 글자가 사라진다).
async function typeInto(page, locator, label, text) {
  await locator.click();
  const start = Date.now();
  // 4A-1 검수 2회차: 이름이 같거나, 포커스가 바로 그 칸(로케이터의 INPUT)이면 된다.
  while ((await page.evaluate(() => document.activeElement?.getAttribute('aria-label'))) !== label &&
    !(await locator.evaluate((el) => el === document.activeElement).catch(() => false))) {
    if (Date.now() - start > 5000) throw new Error(`입력칸 "${label}" 에 포커스가 가지 않음`);
    await page.waitForTimeout(100);
  }
  await page.waitForTimeout(600);
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  await page.keyboard.type(text, { delay: 15 });
  const got = await locator.inputValue();
  if (got !== text) throw new Error(`입력칸 "${label}" 값이 친 글과 다름 (길이 ${got.length}/${text.length})`);
}

async function login(page, email, password) {
  page.setDefaultTimeout(STEP_LIMIT);
  await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
  await SEL.emailStart(page).waitFor({ timeout: LOAD_LIMIT });
  await SEL.emailStart(page).click();
  await typeInto(page, SEL.email(page), '이메일', email);
  await SEL.next(page).click();
  await SEL.password(page).waitFor({ timeout: STEP_LIMIT });
  await typeInto(page, SEL.password(page), '비밀번호', password);
  await SEL.loginButton(page).click();
  // 받은편지함 행이 로컬에 들어와 제목 줄이 보일 때까지 (그 전에는 추가 버튼이 비활성이다).
  await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
}

async function addItem(page, text) {
  if ((await SEL.quickAdd(page).count()) === 0) await SEL.quickAddOpen(page).click();
  await typeInto(page, SEL.newItemInput(page), '새 할 일 제목', text);
  await SEL.addButton(page).click();
  // 저장되면 칸이 빈다(창은 열린 채, quickAddKeepsOpenAfterSave). 그 뒤 Esc 로 닫고 닫힌 것을 확인한다(남은 장막이 다음 클릭을 막지 않게).
  const until = Date.now() + STEP_LIMIT;
  while ((await SEL.newItemInput(page).inputValue().catch(() => '')) !== '' && Date.now() < until) await page.waitForTimeout(100);
  const savedAt = Date.now(); // 칸이 빈 때 = 로컬 저장. S1 은 B 쪽 시간을 이때부터 잰다(창을 닫는 시간이 측정에 섞이지 않게).
  await page.keyboard.press('Escape');
  await SEL.quickAdd(page).waitFor({ state: 'detached', timeout: STEP_LIMIT });
  return savedAt;
}

// 6A-1 부터: 행에 마우스를 올려 「바로 삭제」를 누르고, ↶ 단추가 사라질 때(확정)까지 기다린다.
//     S2 의 시간은 그 뒤부터 잰다 (sync-contract.md §2). ↶ 가 떠 있는 동안 서버가 그대로인 것도 본다.
async function deleteAndConfirm(page, text) {
  await hoverRow(page, text);
  await SEL.deleteButtonFor(page, text).click();
  const undo = page.getByRole('button', { name: '되돌리기', exact: true });
  await undo.waitFor({ timeout: 2000 });
  if ((await tasksByTitle(tokenA, text)).json?.[0]?.deleted_at) throw new Error('↶ 가 떠 있는 동안 서버 행이 이미 휴지통');
  await undo.waitFor({ state: 'detached', timeout: UNDO_MS + 3000 });
}

// --- 사용자 토큰 REST (service role 키 없음) ---------------------------------------
async function userToken(email, password) {
  const res = await fetch(`${E.url}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: E.anon, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  if (!res.ok) throw new Error(`사용자 토큰 로그인 실패 HTTP ${res.status}`);
  const body = await res.json();
  return { token: body.access_token, userId: body.user?.id };
}
async function rest(token, path, init = {}) {
  const res = await fetch(`${E.url}/rest/v1/${path}`, {
    ...init,
    headers: { apikey: E.anon, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json', ...(init.headers ?? {}) },
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch { /* 본문이 JSON 이 아님 */ }
  return { status: res.status, ok: res.ok, json, text };
}
const tasksByTitle = (token, title) =>
  rest(token, `tasks?select=id,title,user_id,list_id,status,deleted_at,version&title=eq.${encodeURIComponent(title)}`);
async function purge(token, ids) {
  if (!ids.length) return;
  const r = await rest(token, 'rpc/purge_tasks', { method: 'POST', body: JSON.stringify({ p_task_ids: ids, p_skip_trash: true }) });
  if (!r.ok) throw new Error(`R6 purge_tasks 실패 HTTP ${r.status}`);
}

// --- 판정 도우미 -------------------------------------------------------------------
let failed = false;
async function check(id, desc, fn, pageForShot) {
  const started = Date.now();
  try {
    const note = await fn();
    console.log(`PASS ${id} ${desc}${note ? ` — ${note}` : ''} (${Date.now() - started}ms)`);
  } catch (e) {
    failed = true;
    const shot = join(ART, `sync-${id}.png`);
    if (pageForShot) await pageForShot.screenshot({ path: shot }).catch(() => {});
    console.log(`FAIL ${id} ${desc} → harness/checks/artifacts/sync-${id}.png (${String(e.message).split('\n')[0]}) (${Date.now() - started}ms)`);
  }
}

// 없음을 확인할 때만 제한값까지 기다린다 (sync-contract.md §2).
async function assertStaysAbsent(page, text, ms) {
  await page.waitForTimeout(ms);
  if (await SEL.item(page, text).count()) throw new Error(`"${text}" 가 보이면 안 되는데 보임`);
}

// WebSocket 관찰: 끊김(S3)과 받은 프레임(S4). 페이지를 열기 전에 건다.
const pageErrors = [];
function watchSockets(page, tag) {
  const log = { opened: 0, closed: 0, frames: [] };
  page.on('websocket', (ws) => {
    log.opened++;
    ws.on('close', () => log.closed++);
    ws.on('framereceived', (f) => log.frames.push(typeof f.payload === 'string' ? f.payload : String(f.payload)));
  });
  // 페이지 예외는 검사 전체에서 1건이라도 나면 실패다 (criteria.md §1 회귀 기준, Q35. 스프린트 2 검수에서 판정으로 바꿈). 스택은 artifacts 에 남긴다.
  page.on('pageerror', (e) => pageErrors.push(`[${tag}] ${new Date().toISOString()} ${page.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
  return log;
}

const browser = await chromium.launch();
const ctxA = await browser.newContext({ viewport: { width: 1280, height: 900 } }); // 기기 A
const ctxB = await browser.newContext({ viewport: { width: 1280, height: 900 } }); // 기기 B (같은 계정)
const ctxC = await browser.newContext({ viewport: { width: 1280, height: 900 } }); // 다른 계정
const a = await ctxA.newPage();
const b = await ctxB.newPage();
const c = await ctxC.newPage();
const wsB = watchSockets(b, 'B');
const wsC = watchSockets(c, 'C');
a.on('pageerror', (e) => pageErrors.push(`[A] ${new Date().toISOString()} ${a.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
const stamp = Date.now();
const made = [];
let tokenA = null;

try {
  const auth = await userToken(E.email, E.password);
  tokenA = auth.token;
  // 앞선 실행이 중간에 죽어 남긴 이 스크립트의 검사 데이터부터 지운 뒤 「검사 전」 행 수를 센다.
  const stale0 = await rest(tokenA, `tasks?select=id&or=${encodeURIComponent('(title.like.sync-add-*,title.like.sync-reconnect-*,title.like.sync-other-*)')}`);
  if (stale0.json?.length) await purge(tokenA, stale0.json.map((r) => r.id));
  const before = await rest(tokenA, 'tasks?select=id', { headers: { Prefer: 'count=exact' } });
  await login(a, E.email, E.password);
  await login(b, E.email, E.password);

  const t1 = `sync-add-${stamp}`;
  await check('S1', 'A 에서 추가 → B 에 새로고침 없이 나타남 (신호 경로)', async () => {
    const started = await addItem(a, t1);
    await SEL.item(a, t1).waitFor({ timeout: STEP_LIMIT });
    await SEL.item(b, t1).waitFor({ timeout: Math.max(1, SIGNAL_LIMIT - (Date.now() - started)) });
    const rows = await tasksByTitle(tokenA, t1);
    if (rows.json?.length !== 1) throw new Error(`서버 행 ${rows.json?.length}개 (1개여야 함)`);
    made.push(rows.json[0].id);
    return `B 에 나타나기까지 ${Date.now() - started}ms`;
  }, b);

  await check('S2', 'B 에서 삭제 → B 에서 곧바로 사라지고 서버 deleted_at 켜짐 → A 에서 사라짐 (신호 경로)', async () => {
    await deleteAndConfirm(b, t1);
    const started = Date.now();
    await SEL.item(b, t1).waitFor({ state: 'detached', timeout: 3000 });
    const localGone = Date.now() - started;
    await SEL.item(a, t1).waitFor({ state: 'detached', timeout: SIGNAL_LIMIT });
    const aGone = Date.now() - started;
    const rows = await tasksByTitle(tokenA, t1);
    if (rows.json?.length !== 1) throw new Error(`서버 행 ${rows.json?.length}개`);
    if (!rows.json[0].deleted_at) throw new Error('서버 행의 deleted_at 이 켜지지 않음');
    return `B 로컬 ${localGone}ms, A 반영 ${aGone}ms, 서버 deleted_at 켜짐`;
  }, a);

  const t2 = `sync-reconnect-${stamp}`;
  await check('S3', 'B 연결 끊고 A 에서 추가 → 끊긴 동안 B 에 안 보임 → 복구 뒤 나타남 (당겨오기 경로)', async () => {
    const closedBefore = wsB.closed;
    await ctxB.setOffline(true);
    await b.waitForTimeout(1500);
    const wsClosed = wsB.closed > closedBefore;
    await addItem(a, t2);
    await SEL.item(a, t2).waitFor({ timeout: STEP_LIMIT });
    // 나타나면 끊기가 듣지 않은 것이다. 이 검사는 무효이므로 FAIL 로 친다 (sync-contract §1.1).
    await assertStaysAbsent(b, t2, SIGNAL_LIMIT);
    await ctxB.setOffline(false);
    const started = Date.now();
    await SEL.item(b, t2).waitFor({ timeout: PULL_LIMIT });
    const rows = await tasksByTitle(tokenA, t2);
    if (rows.json?.length !== 1) throw new Error(`서버 행 ${rows.json?.length}개`);
    made.push(rows.json[0].id);
    return `끊긴 동안 WebSocket close ${wsClosed ? '관찰됨' : '관찰 안 됨(신호가 와도 당겨오기 실패로 안 보임)'}, 복구 뒤 ${Date.now() - started}ms`;
  }, b);

  await check('S4', '다른 계정 C: 화면·REST 모두에 A 의 데이터 없음, WebSocket 프레임에 A 의 제목 없음 (00 §3)', async () => {
    await login(c, E.email2, E.password2);
    const framesAtLogin = wsC.frames.length;
    // C 가 보는 동안 A 가 한 번 더 쓴다 (C 에게 신호가 가더라도 데이터가 새지 않아야 한다).
    const t3 = `sync-other-${stamp}`;
    await addItem(a, t3);
    await SEL.item(a, t3).waitFor({ timeout: STEP_LIMIT });
    await assertStaysAbsent(c, t2, SIGNAL_LIMIT);
    if (await SEL.item(c, t3).count()) throw new Error(`"${t3}" 가 C 화면에 보임`);
    const { token: tokenC } = await userToken(E.email2, E.password2);
    const other = await tasksByTitle(tokenC, t2);
    if (other.json?.length !== 0) throw new Error(`다른 계정 토큰으로 ${other.json?.length}행이 읽힘`);
    const other3 = await tasksByTitle(tokenC, t3);
    if (other3.json?.length !== 0) throw new Error(`다른 계정 토큰으로 ${other3.json?.length}행이 읽힘 (t3)`);
    const own = await tasksByTitle(tokenA, t2);
    if (own.json?.length !== 1) throw new Error(`본인 토큰으로 ${own.json?.length}행. 위 0행 결과를 믿을 수 없음`);
    const own3 = await tasksByTitle(tokenA, t3);
    if (own3.json?.length !== 1) throw new Error(`본인 토큰으로 ${own3.json?.length}행 (t3)`);
    made.push(own3.json[0].id);
    const leaked = wsC.frames.filter((f) => f.includes(t2) || f.includes(t3) || f.includes(t1));
    writeFileSync(join(ART, 'sync-S4-frames-C.txt'), wsC.frames.join('\n---\n'));
    if (leaked.length) throw new Error(`C 의 WebSocket 프레임 ${leaked.length}개에 A 의 제목이 있음 → artifacts/sync-S4-frames-C.txt`);
    return `C 프레임 ${wsC.frames.length}개(로그인 뒤 ${wsC.frames.length - framesAtLogin}개), 제목 문자열 없음, C 토큰 0행·A 토큰 1행`;
  }, c);

  await check('S5', 'A 새로고침 후 유지 + 저장소가 빈 새 컨텍스트로 로그인해도 보임 (서버 저장 확인)', async () => {
    await a.reload();
    await openFlutter(a, APP_URL, { limitMs: LOAD_LIMIT });
    await SEL.listLoaded(a).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
    const s1 = Date.now();
    await SEL.item(a, t2).waitFor({ timeout: PULL_LIMIT });
    const afterReload = Date.now() - s1;
    const ctxD = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const d = await ctxD.newPage();
    d.on('pageerror', (e) => pageErrors.push(`[D] ${new Date().toISOString()} ${d.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
    await login(d, E.email, E.password);
    const s2 = Date.now();
    await SEL.item(d, t2).waitFor({ timeout: PULL_LIMIT });
    const fresh = Date.now() - s2;
    await ctxD.close();
    return `새로고침 뒤 ${afterReload}ms, 새 컨텍스트 로그인 뒤 ${fresh}ms`;
  }, a);

  // 정리: 검사 데이터 지우기 (R6, 사용자 토큰). 받은편지함이 검사 전과 같은 상태인지 본다.
  await check('S9', '정리: 검사 데이터를 R6 로 지워 tasks 행 수가 검사 전과 같다', async () => {
    const extra = await Promise.all([t1, t2, `sync-other-${stamp}`].map((t) => tasksByTitle(tokenA, t)));
    const ids = new Set(made);
    for (const r of extra) for (const row of r.json ?? []) ids.add(row.id);
    // 앞선 실행이 중간에 죽어 남긴 이 스크립트의 검사 데이터(같은 제목 모양)도 함께 지운다.
    const stale = await rest(tokenA, `tasks?select=id&or=${encodeURIComponent('(title.like.sync-add-*,title.like.sync-reconnect-*,title.like.sync-other-*)')}`);
    for (const row of stale.json ?? []) ids.add(row.id);
    await purge(tokenA, [...ids]);
    for (const t of [t1, t2, `sync-other-${stamp}`]) {
      const r = await tasksByTitle(tokenA, t);
      if (r.json?.length) throw new Error(`"${t}" 가 지워지지 않음`);
    }
    const after = await rest(tokenA, 'tasks?select=id', { headers: { Prefer: 'count=exact' } });
    if (before.json?.length !== after.json?.length) throw new Error(`tasks 행 수 ${before.json?.length} → ${after.json?.length}`);
    return `tasks 행 수 ${after.json?.length} (검사 전과 같음)`;
  });
} catch (e) {
  failed = true;
  console.log(`FAIL S0 준비 단계 실패: ${String(e.message).split('\n')[0]}`);
  await a.screenshot({ path: join(ART, 'sync-S0-a.png') }).catch(() => {});
  await b.screenshot({ path: join(ART, 'sync-S0-b.png') }).catch(() => {});
} finally {
  await browser.close();
}

writeFileSync(join(ART, 'sync-pageerrors.log'), pageErrors.join('\n\n') + '\n');
if (pageErrors.length === 0) {
  console.log('PASS PE 페이지 예외 0건 (검사 전체)');
} else {
  failed = true;
  console.log(`FAIL PE 페이지 예외 ${pageErrors.length}건 (검사 전체; 첫 줄: ${pageErrors[0].split('\n')[1]?.slice(0, 120) ?? ''}) → harness/checks/artifacts/sync-pageerrors.log`);
}
process.exit(failed ? 1 : 0);
