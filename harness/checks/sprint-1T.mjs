// 스프린트 1T 웹 E2E 검사 (평가자 작성). 계약 harness/contracts/sprint-1T.md 의 A33·A34·A35·A41·A42.
// S1~S5(A36~A40)는 sync-acceptance.mjs 에 있다.
//
// - 사용자처럼 조작한다: 입력 칸을 클릭한 뒤 키보드로 친다 (`fill` 은 컨트롤러에 반영되지 않는다).
// - 서버 확인은 사용자 토큰으로만 한다. service role 키를 쓰지 않는다. 비밀값·토큰을 출력하지 않는다.
// - 가입하지 않고 재설정 메일을 보내지 않는다. 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6 로 지운다.
// - 서버에 닿기 전에 guard.sh 를 부른다.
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
  console.log('FAIL A33 guard.sh 가 중단시킴 — 서버 검사를 하지 않음');
  process.exit(1);
}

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
};
for (const [k, v] of Object.entries(E)) {
  if (!v) {
    console.log(`FAIL A33 검사 값 ${k} 가 비어 있음 (.env.test 확인 필요)`);
    process.exit(1);
  }
}
const APP_URL = process.env.APP_URL ?? 'http://localhost:8080';
const SIGNAL_LIMIT = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000);
const PULL_LIMIT = Number(process.env.SYNC_PULL_LIMIT_MS ?? 5000);
const LOAD_LIMIT = Number(process.env.APP_LOAD_LIMIT_MS ?? 60000);
const STEP_LIMIT = 20000;
const UUID_V4 = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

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
  loginError: (p) => p.locator('flt-semantics', { hasText: /^로그인 오류/ }),
  inboxScreen: (p) => p.getByRole('group', { name: '받은편지함 화면', exact: true }),
  taskList: (p) => p.getByRole('group', { name: '할 일 목록', exact: true }),
  listLoaded: (p) => p.getByText('목록 불러옴', { exact: true }),
  quickAddOpen: (p) => p.getByRole('button', { name: '빠른 추가 열기', exact: true }),
  quickAdd: (p) => p.getByRole('group', { name: '빠른 추가', exact: true }),
  newItemInput: (p) => p.getByRole('textbox', { name: '새 할 일 제목', exact: true }),
  addButton: (p) => p.getByRole('button', { name: '할 일 추가', exact: true }),
  item: (p, text) => p.getByText(text, { exact: true }),
  syncError: (p) => p.locator('flt-semantics', { hasText: /^동기화 오류/ }),
};

let failed = 0;
const pageErrors = [];
const pass = (id, msg) => console.log(`PASS ${id} ${msg}`);
const fail = (id, msg) => {
  failed++;
  console.log(`FAIL ${id} ${msg}`);
};
// 처리되지 않은 거절(경로 보류 등)로 정리 단계를 건너뛰지 않게 기록만 하고 계속 간다.
process.on('unhandledRejection', (e) => fail('A35', `처리되지 않은 거절: ${String(e?.message ?? e).split('\n')[0]}`));
async function shot(page, name) {
  const p = join(ART, `sprint-1T-${name}.png`);
  await page.screenshot({ path: p }).catch(() => {});
  return `harness/checks/artifacts/sprint-1T-${name}.png`;
}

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
async function addItem(page, text) {
  if ((await SEL.quickAdd(page).count()) === 0) await SEL.quickAddOpen(page).click();
  await typeInto(page, SEL.newItemInput(page), '새 할 일 제목', text);
  const clickedAt = Date.now(); // 개편 전처럼 「추가」를 누른 때부터 잰다(창을 닫는 시간이 측정에 섞이지 않게)
  await SEL.addButton(page).click();
  // 저장되면 칸이 빈다(창은 열린 채, quickAddKeepsOpenAfterSave). 그 뒤 Esc 로 닫고 닫힌 것을 확인한다(남은 장막이 다음 클릭을 막지 않게).
  const until = Date.now() + STEP_LIMIT;
  while ((await SEL.newItemInput(page).inputValue().catch(() => '')) !== '' && Date.now() < until) await page.waitForTimeout(100);
  await page.keyboard.press('Escape');
  await SEL.quickAdd(page).waitFor({ state: 'detached', timeout: STEP_LIMIT });
  return clickedAt;
}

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
  try { json = text ? JSON.parse(text) : null; } catch { /* JSON 아님 */ }
  return { status: res.status, ok: res.ok, json, text, range: res.headers.get('content-range') };
}
const tasksByTitle = (token, title) =>
  rest(token, `tasks?select=id,title,user_id,list_id,status,deleted_at,version&title=eq.${encodeURIComponent(title)}`);
async function purge(token, ids) {
  if (!ids.length) return { ok: true };
  return rest(token, 'rpc/purge_tasks', { method: 'POST', body: JSON.stringify({ p_task_ids: ids, p_skip_trash: true }) });
}

const stamp = Date.now();
const titles = { a34: `A34-${stamp}`, ko: `한글 제목 ${stamp} 확인`, a35: `A35-${stamp}`, a41: `A41-${stamp}` };
const browser = await chromium.launch();
let tokenA = null;
let before = null;
try {
  const auth = await userToken(E.email, E.password);
  tokenA = auth.token;
  // 앞선 실행이 중간에 죽어 남긴 이 스크립트의 검사 데이터부터 지운 뒤 「검사 전」 행 수를 센다.
  const stale0 = await rest(tokenA, `tasks?select=id&or=${encodeURIComponent('(title.like.A34-*,title.like.A35-*,title.like.A41-*,title.like.한글 제목 * 확인)')}`);
  if (stale0.json?.length) await purge(tokenA, stale0.json.map((r) => r.id));
  before = await rest(tokenA, 'tasks?select=id', { headers: { Prefer: 'count=exact' } });
  const inboxRows = await rest(tokenA, 'lists?select=id,name,is_inbox&is_inbox=eq.true');
  const inboxId = inboxRows.json?.[0]?.id;
  if (inboxRows.json?.length !== 1 || !inboxId) throw new Error(`G1: 받은편지함 행이 ${inboxRows.json?.length}개`);
  const serverTitles = (await rest(tokenA, `tasks?select=title&list_id=eq.${inboxId}&deleted_at=is.null&order=sort_order,created_at`)).json ?? [];

  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await ctx.newPage();
  const posts = [];
  page.on('request', (req) => {
    if (req.method() === 'POST' && /\/rest\/v1\/tasks(\?|$)/.test(req.url())) {
      posts.push({ url: req.url(), headers: req.headers(), body: req.postData() });
    }
  });
  // 페이지 예외는 검사 전체에서 1건이라도 나면 실패다 (criteria.md §1 회귀 기준, Q35. 스프린트 2 검수에서 판정으로 바꿈). 스택은 artifacts 에 남긴다.
  page.on('pageerror', (e) => pageErrors.push(`[main] ${new Date().toISOString()} ${page.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
  page.setDefaultTimeout(STEP_LIMIT);

  // ======================= A33 로그인 (틀린 비밀번호 → 오류, 맞으면 받은편지함) ===================
  try {
    await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
    await SEL.emailStart(page).waitFor({ timeout: LOAD_LIMIT });
    const listBefore = await SEL.taskList(page).count();
    const screenBefore = await SEL.inboxScreen(page).count();
    await SEL.emailStart(page).click();
    await typeInto(page, SEL.email(page), '이메일', E.email);
    await SEL.next(page).click();
    await SEL.password(page).waitFor({ timeout: STEP_LIMIT });
    await typeInto(page, SEL.password(page), '비밀번호', `${E.password}-wrong-x`);
    await SEL.loginButton(page).click();
    await SEL.loginError(page).first().waitFor({ timeout: STEP_LIMIT });
    const errText = (await SEL.loginError(page).first().innerText()).replace(/^로그인 오류\s*/, '').trim();
    await page.waitForTimeout(1500);
    const listAfterWrong = await SEL.inboxScreen(page).count();
    const wrongShot = await shot(page, 'a33-wrong-password');
    if (errText !== '이메일 또는 비밀번호가 올바르지 않습니다.') throw new Error(`오류 문구가 다름: "${errText}" → ${wrongShot}`);
    if (listAfterWrong !== 0) throw new Error(`틀린 비밀번호인데 받은편지함 화면이 열림 → ${wrongShot}`);

    await typeInto(page, SEL.password(page), '비밀번호', E.password);
    const t0 = Date.now();
    await SEL.loginButton(page).click();
    await SEL.inboxScreen(page).waitFor({ timeout: LOAD_LIMIT });
    await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
    // 서버의 받은편지함 제목이 모두 보일 때까지 (당겨오기 경로 제한).
    const deadline = Date.now() + PULL_LIMIT;
    let missing = [];
    do {
      missing = [];
      for (const { title } of serverTitles) {
        if ((await SEL.item(page, title).count()) === 0) missing.push(title);
      }
      if (!missing.length) break;
      await page.waitForTimeout(250);
    } while (Date.now() < deadline);
    if (missing.length) throw new Error(`서버 받은편지함 제목 ${missing.length}개가 안 보임 → ${await shot(page, 'a33-missing')}`);
    await shot(page, 'a33-inbox');
    pass('A33', `로그인 전 목록 없음(${listBefore}/${screenBefore}), 틀린 비밀번호 → 「${errText}」·목록 안 열림, 맞는 비밀번호 → 받은편지함 화면 + 서버 제목 ${serverTitles.length}개 보임 (${Date.now() - t0}ms)`);
  } catch (e) {
    fail('A33', `${String(e.message).split('\n')[0]} → ${await shot(page, 'a33')}`);
  }

  // ======================= A34 클라이언트 ID = 서버 ID, user_id 없음, 중복 무시 ===================
  try {
    posts.length = 0;
    await addItem(page, titles.a34);
    await SEL.item(page, titles.a34).waitFor({ timeout: STEP_LIMIT });
    await addItem(page, titles.ko);
    await SEL.item(page, titles.ko).waitFor({ timeout: STEP_LIMIT });
    // 서버 행
    let rows = null;
    const deadline = Date.now() + PULL_LIMIT;
    while (Date.now() < deadline) {
      rows = await tasksByTitle(tokenA, titles.a34);
      if (rows.json?.length) break;
      await page.waitForTimeout(250);
    }
    if (rows.json?.length !== 1) throw new Error(`제목 ${titles.a34} 행이 ${rows.json?.length}개`);
    const row = rows.json[0];
    if (row.user_id !== auth.userId) throw new Error('user_id 가 A 가 아님');
    if (row.list_id !== inboxId) throw new Error('list_id 가 A 의 받은편지함이 아님');
    if (row.status !== 'open') throw new Error(`status ${row.status}`);
    const ko = await tasksByTitle(tokenA, titles.ko);
    if (ko.json?.length !== 1 || ko.json[0].title !== titles.ko) throw new Error(`한글 제목 행 ${ko.json?.length}개 / 글자 다름`);
    // 잡은 POST 요청
    const post = posts.find((p) => { try { return JSON.parse(p.body)?.title === titles.a34; } catch { return false; } });
    if (!post) throw new Error(`POST rest/v1/tasks 요청을 잡지 못함 (잡힌 POST ${posts.length}개)`);
    const body = JSON.parse(post.body);
    const prefer = post.headers['prefer'] ?? '';
    const dupIgnore = /on_conflict=id/.test(post.url) || /resolution=ignore-duplicates/.test(prefer);
    writeFileSync(join(ART, 'sprint-1T-a34-post.json'), JSON.stringify({ url: post.url.replace(E.url, '<url>'), prefer, bodyKeys: Object.keys(body) }, null, 2));
    if (!UUID_V4.test(body.id ?? '')) throw new Error(`요청 본문 id 가 UUID v4 모양이 아님`);
    if ('user_id' in body) throw new Error('요청 본문에 user_id 가 있음');
    if (body.id !== row.id) throw new Error('요청 본문 id 와 서버 행 id 가 다름');
    if (!dupIgnore) throw new Error(`중복 무시 방식이 아님 (url on_conflict / Prefer: ${prefer})`);
    pass('A34', `같은 제목 행 1개, user_id=A, list_id=받은편지함, status=open, 한글 제목 같음; POST 본문 id(UUID v4)=서버 id, user_id 없음, on_conflict=id·Prefer=${prefer}`);
  } catch (e) {
    fail('A34', `${String(e.message).split('\n')[0]} → ${await shot(page, 'a34')}`);
  }

  // ======================= A35 로컬 먼저 (서버 응답 보류 중에도 목록에 보임) ===================
  try {
    let release = null;
    const held = new Promise((r) => { release = r; });
    let heldCount = 0;
    let doneCount = 0;
    await page.route(/\/rest\/v1\/tasks(\?|$)/, async (route) => {
      if (route.request().method() !== 'POST') return route.continue();
      heldCount++;
      await held;
      try {
        await route.continue();
      } catch {
        /* 이미 처리된 경로 */
      }
      doneCount++;
    });
    const t0 = await addItem(page, titles.a35); // 「추가」를 누른 때부터 잰다
    await SEL.item(page, titles.a35).waitFor({ timeout: Math.max(1, 3000 - (Date.now() - t0)) });
    const shownMs = Date.now() - t0;
    await page.waitForTimeout(1500);
    const duringHold = await tasksByTitle(tokenA, titles.a35);
    if (heldCount === 0) throw new Error('보류한 POST 가 없음 (요청이 잡히지 않음)');
    if (duringHold.json?.length !== 0) throw new Error(`보류 중인데 서버에 ${duringHold.json?.length}행`);
    release();
    const releaseDeadline = Date.now() + 5000;
    while (doneCount < heldCount && Date.now() < releaseDeadline) await page.waitForTimeout(50);
    await page.unroute(/\/rest\/v1\/tasks(\?|$)/);
    let after = null;
    const deadline = Date.now() + PULL_LIMIT;
    while (Date.now() < deadline) {
      after = await tasksByTitle(tokenA, titles.a35);
      if (after.json?.length) break;
      await page.waitForTimeout(250);
    }
    if (after.json?.length !== 1) throw new Error(`보류를 푼 뒤 서버 행 ${after.json?.length}개`);
    pass('A35', `POST 보류 중 ${shownMs}ms 에 목록에 보임(서버 0행), 보류를 풀면 서버 1행`);
  } catch (e) {
    fail('A35', `${String(e.message).split('\n')[0]} → ${await shot(page, 'a35')}`);
    await page.unroute(/\/rest\/v1\/tasks(\?|$)/).catch(() => {});
  }

  // ======================= A41 묘비: R6 로 바로 지운 할 일이 화면에서 사라진다 ===================
  try {
    await addItem(page, titles.a41);
    await SEL.item(page, titles.a41).waitFor({ timeout: STEP_LIMIT });
    let rows = null;
    const deadline = Date.now() + PULL_LIMIT;
    while (Date.now() < deadline) {
      rows = await tasksByTitle(tokenA, titles.a41);
      if (rows.json?.length) break;
      await page.waitForTimeout(250);
    }
    if (rows.json?.length !== 1) throw new Error(`서버 행 ${rows.json?.length}개`);
    const id = rows.json[0].id;
    if (rows.json[0].deleted_at) throw new Error('deleted_at 이 켜져 있음 (묘비 검사 무효)');
    const r6 = await purge(tokenA, [id]);
    if (!r6.ok) throw new Error(`R6 purge_tasks HTTP ${r6.status}`);
    const t0 = Date.now();
    await SEL.item(page, titles.a41).waitFor({ state: 'detached', timeout: SIGNAL_LIMIT });
    const goneMs = Date.now() - t0;
    await page.reload();
    await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
    await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
    await page.waitForTimeout(PULL_LIMIT / 2);
    if (await SEL.item(page, titles.a41).count()) throw new Error('새로고침 뒤 다시 나타남');
    const gone = await tasksByTitle(tokenA, titles.a41);
    if (gone.json?.length !== 0) throw new Error(`tasks 행이 ${gone.json?.length}개 남음`);
    const tomb = await rest(tokenA, `deletions?select=table_name,row_id&table_name=eq.tasks&row_id=eq.${id}`);
    if (tomb.json?.length !== 1) throw new Error(`deletions 행 ${tomb.json?.length}개`);
    pass('A41', `R6(p_skip_trash) 뒤 ${goneMs}ms 에 화면에서 사라짐, 새로고침 뒤에도 없음, tasks 0행, deletions(tasks, row_id) 1행`);
  } catch (e) {
    fail('A41', `${String(e.message).split('\n')[0]} → ${await shot(page, 'a41')}`);
  }

  // ======================= A42 정리 ===================
  try {
    const ids = [];
    for (const t of Object.values(titles)) {
      const r = await tasksByTitle(tokenA, t);
      for (const row of r.json ?? []) ids.push(row.id);
    }
    // 앞선 실행이 중간에 죽어 남긴 이 스크립트의 검사 데이터(같은 제목 모양)도 함께 지운다.
    const stale = await rest(tokenA, `tasks?select=id,title&or=${encodeURIComponent('(title.like.A34-*,title.like.A35-*,title.like.A41-*,title.like.한글 제목 * 확인)')}`);
    for (const row of stale.json ?? []) if (!ids.includes(row.id)) ids.push(row.id);
    const r6 = await purge(tokenA, ids);
    if (!r6.ok) throw new Error(`R6 purge_tasks HTTP ${r6.status}`);
    for (const t of Object.values(titles)) {
      const r = await tasksByTitle(tokenA, t);
      if (r.json?.length) throw new Error(`"${t}" 가 지워지지 않음`);
    }
    const after = await rest(tokenA, 'tasks?select=id', { headers: { Prefer: 'count=exact' } });
    if (before.json?.length !== after.json?.length) throw new Error(`tasks 행 수 ${before.json?.length} → ${after.json?.length}`);
    const err = await SEL.syncError(page).count();
    pass('A42', `검사 데이터 ${ids.length}건 R6 로 지움, tasks 행 수 ${after.json?.length}(검사 전과 같음), 동기화 오류 줄 ${err}개, 가입·재설정 메일 없음`);
  } catch (e) {
    fail('A42', `${String(e.message).split('\n')[0]}`);
  }
  await ctx.close();
} catch (e) {
  fail('A33', `준비 단계 실패: ${String(e.message).split('\n')[0]}`);
} finally {
  await browser.close();
}
writeFileSync(join(ART, 'sprint-1T-pageerrors.log'), pageErrors.join('\n\n') + '\n');
if (pageErrors.length === 0) pass('PE', '페이지 예외 0건 (검사 전체)');
else fail('PE', `페이지 예외 ${pageErrors.length}건 (검사 전체; 첫 줄: ${pageErrors[0].split('\n')[1]?.slice(0, 120) ?? ''}) → harness/checks/artifacts/sprint-1T-pageerrors.log`);
process.exit(failed ? 1 : 0);
