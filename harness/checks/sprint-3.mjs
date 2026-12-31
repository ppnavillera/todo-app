// 스프린트 3 웹 E2E 검사 (평가자 작성). 계약 harness/contracts/sprint-3.md 「평가자 스크립트 계획 (확정)」:
//   A31 (가)~(바) 같은 브라우저 컨텍스트의 탭 두 개 보내기 잠금, A34 메모리 DB 폴백(구현자 방법 + 평가자 방법),
//   A36 숨김 동안 구독 해제(WebSocket 프레임), A10 웹 부분(페이지 예외 0), 삭제 충돌 안내(ITEM-106 직접 확인, D2 화면),
//   전제 확인 두 건(계약 기준 아님: 다른 계정 토큰 수정 0행, R1 같은 완료 사본 ID 두 번 → 1행).
// - 사용자처럼 조작한다: 입력 칸을 클릭한 뒤 키보드로 친다. 서버 확인은 사용자 토큰 REST 로만 한다(service role 키 없음).
// - 비밀값·토큰을 출력하지 않는다. 검사 데이터는 제목에 실행 시각을 붙이고 끝에 R6(p_skip_trash)로 지운다.
// - 서버에 닿기 전에 guard.sh 를 부른다. 대기 제한은 sync-contract §2 (5000·5000·20000).
// 출력: 기준 하나당 `PASS|FAIL <기준#> <사유> (<ms>ms)`. 페이지 예외가 1건이라도 있으면 `FAIL PE`. 하나라도 FAIL 이면 종료 코드 1.

import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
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

try {
  execFileSync('bash', [join(HERE, 'guard.sh')], { stdio: ['ignore', 'ignore', 'inherit'] });
} catch {
  console.log('FAIL A31 guard.sh 가 중단시킴 — 서버 검사를 하지 않음');
  process.exit(1);
}
function envFrom(file, key) {
  return execFileSync('bash', ['-c', '. "$1"; env_value "$2" "$3"', '_', join(HERE, 'env.sh'), file, key], { encoding: 'utf8' });
}
const E = {
  url: process.env.SUPABASE_URL || envFrom(join(ROOT, 'app/.env.test'), 'SUPABASE_URL'),
  anon: process.env.SUPABASE_ANON_KEY || envFrom(join(ROOT, 'app/.env.test'), 'SUPABASE_ANON_KEY'),
  email: process.env.TEST_EMAIL || envFrom(join(ROOT, '.env.test'), 'TEST_EMAIL'),
  password: process.env.TEST_PASSWORD || envFrom(join(ROOT, '.env.test'), 'TEST_PASSWORD'),
  email2: process.env.TEST_EMAIL_2 || envFrom(join(ROOT, '.env.test'), 'TEST_EMAIL_2'),
  password2: process.env.TEST_PASSWORD_2 || envFrom(join(ROOT, '.env.test'), 'TEST_PASSWORD_2'),
};
for (const k of ['url', 'anon', 'email', 'password']) {
  if (!E[k]) {
    console.log(`FAIL A31 검사 값 ${k} 가 비어 있음 (.env.test 확인 필요)`);
    process.exit(1);
  }
}
const APP_URL = process.env.APP_URL ?? 'http://localhost:8080';
const SIGNAL_LIMIT = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000);
const PULL_LIMIT = Number(process.env.SYNC_PULL_LIMIT_MS ?? 5000);
const LOAD_LIMIT = Number(process.env.APP_LOAD_LIMIT_MS ?? 60000);
const STEP_LIMIT = 20000;
const ONLY = (process.env.SPRINT3_ONLY ?? '').split(',').filter(Boolean);
const want = (id) => !ONLY.length || ONLY.includes(id);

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
  // 6A-1 검수에서 옮김(계약 sprint-6A.md 12장): 임시 삭제 단추가 없어져, 행에 마우스를 올려 나오는 「바로 삭제」를 누른다.
  deleteButtonFor: (p, text) => p.getByRole('button', { name: `${text} 바로 삭제`, exact: true }),
  syncError: (p) => p.locator('flt-semantics', { hasText: /^동기화 오류/ }),
  storageError: (p) => p.locator('flt-semantics', { hasText: /^저장 오류/ }),
  notice: (p) => p.locator('flt-semantics', { hasText: /^동기화 안내/ }),
  holder: (p) => p.getByText('동기화 보내기 담당 탭', { exact: true }),
  waiter: (p) => p.getByText('동기화 보내기 대기 탭', { exact: true }),
  offline: (p) => p.getByText('오프라인 사용 불가', { exact: true }),
};

let failed = 0;
const pageErrors = [];
const pass = (id, msg, ms) => console.log(`PASS ${id} ${msg}${ms == null ? '' : ` (${ms}ms)`}`);
const fail = (id, msg, ms) => {
  failed++;
  console.log(`FAIL ${id} ${msg}${ms == null ? '' : ` (${ms}ms)`}`);
};
const info = (id, msg) => console.log(`INFO ${id} ${msg}`);
process.on('unhandledRejection', (e) => fail('A31', `처리되지 않은 거절: ${String(e?.message ?? e).split('\n')[0]}`));
async function shot(page, name) {
  const p = join(ART, `sprint-3-${name}.png`);
  await page.screenshot({ path: p }).catch(() => {});
  return `harness/checks/artifacts/sprint-3-${name}.png`;
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function waitUntil(fn, limit, step = 150) {
  const t0 = Date.now();
  for (;;) {
    const v = await fn();
    if (v) return { ok: true, ms: Date.now() - t0, value: v };
    if (Date.now() - t0 >= limit) return { ok: false, ms: Date.now() - t0 };
    await sleep(step);
  }
}

// --- 페이지 준비 ---------------------------------------------------------------------------------
function track(page, tag) {
  const writes = [];
  page.on('pageerror', (e) => pageErrors.push(`[${tag}] ${new Date().toISOString()} ${page.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
  page.on('request', (req) => {
    const u = req.url();
    if (!u.includes('/rest/v1/')) return;
    const m = req.method();
    if (m === 'POST' || m === 'PATCH' || m === 'DELETE' || u.includes('/rest/v1/rpc/')) writes.push({ m, u, body: req.postData() ?? '', at: Date.now() });
  });
  page.setDefaultTimeout(STEP_LIMIT);
  return writes;
}
async function typeInto(page, locator, label, text) {
  await locator.click();
  const start = Date.now();
  // 4A-1 검수 2회차: 이름이 같거나, 포커스가 바로 그 칸(로케이터의 INPUT)이면 된다.
  while ((await page.evaluate(() => document.activeElement?.getAttribute('aria-label'))) !== label &&
    !(await locator.evaluate((el) => el === document.activeElement).catch(() => false))) {
    if (Date.now() - start > 5000) throw new Error(`입력칸 "${label}" 에 포커스가 가지 않음`);
    await sleep(100);
  }
  await sleep(600);
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  await page.keyboard.type(text, { delay: 15 });
  const got = await locator.inputValue();
  if (got !== text) throw new Error(`입력칸 "${label}" 값이 친 글과 다름 (길이 ${got.length}/${text.length})`);
}
async function login(page, email, password) {
  await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
  await SEL.emailStart(page).waitFor({ timeout: LOAD_LIMIT });
  await SEL.emailStart(page).click();
  await typeInto(page, SEL.email(page), '이메일', email);
  await SEL.next(page).click();
  await SEL.password(page).waitFor({ timeout: STEP_LIMIT });
  await typeInto(page, SEL.password(page), '비밀번호', password);
  await SEL.loginButton(page).click();
  await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
}
async function openLoggedIn(page) {
  // 같은 컨텍스트의 두 번째 탭: 저장된 세션으로 바로 받은편지함이 열린다.
  await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
  await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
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
const visible = async (page, text) => (await SEL.item(page, text).count()) > 0;

// --- 사용자 토큰 REST ------------------------------------------------------------------------------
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
  return { status: res.status, ok: res.ok, json, text };
}
const byTitle = async (token, title) =>
  (await rest(token, `tasks?select=id,title,status,deleted_at,version&title=eq.${encodeURIComponent(title)}`)).json ?? [];
async function purge(token, ids) {
  if (!ids.length) return;
  await rest(token, 'rpc/purge_tasks', { method: 'POST', body: JSON.stringify({ p_task_ids: ids, p_skip_trash: true }) });
}

const stamp = Date.now();
const T = (k) => `S3-${k}-${stamp}`;
const browser = await chromium.launch();
let tok = null;
const created = new Set();
try {
  const auth = await userToken(E.email, E.password);
  tok = auth.token;
  const userId = auth.userId;
  const stale = (await rest(tok, `tasks?select=id&title=like.${encodeURIComponent('S3-*')}`)).json ?? [];
  await purge(tok, stale.map((r) => r.id));
  const inbox = (await rest(tok, 'lists?select=id&is_inbox=eq.true')).json?.[0]?.id;
  if (!inbox) throw new Error('받은편지함 행 없음');
  async function serverInsert(title) {
    const id = randomUUID();
    created.add(id);
    const r = await rest(tok, 'tasks', { method: 'POST', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ id, list_id: inbox, title }) });
    if (!r.ok) throw new Error(`REST 넣기 실패 HTTP ${r.status}`);
    return r.json[0];
  }
  const remember = async (title) => (await byTitle(tok, title)).forEach((r) => created.add(r.id));

  // ===================== A31 같은 컨텍스트 탭 두 개 ============================================
  if (want('A31')) {
    const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const P = await ctx.newPage();
    const wP = track(P, 'A31-P');
    await login(P, E.email, E.password);
    const Q = await ctx.newPage();
    const wQ = track(Q, 'A31-Q');
    await openLoggedIn(Q);
    const lockName = `todo-send-queue:${userId}`;
    let holder = null;
    let waiter = null;
    // (가)
    try {
      const r = await waitUntil(async () => {
        const q = await P.evaluate(async () => (navigator.locks ? await navigator.locks.query() : null));
        if (!q) return null;
        const held = q.held.filter((l) => l.name === lockName).length;
        const pending = q.pending.filter((l) => l.name === lockName).length;
        const hp = await SEL.holder(P).count(), hq = await SEL.holder(Q).count();
        const wp = await SEL.waiter(P).count(), wq = await SEL.waiter(Q).count();
        return held === 1 && pending === 1 && hp + hq === 1 && wp + wq === 1 && hp + wp === 1 ? { hp, hq } : null;
      }, STEP_LIMIT, 250);
      if (!r.ok) {
        const q = await P.evaluate(async () => (navigator.locks ? await navigator.locks.query() : null));
        throw new Error(`잠금 상태가 맞지 않음: ${JSON.stringify({ held: q?.held?.map((l) => l.name.split(':')[0]), pending: q?.pending?.length })} 노드 P 담당 ${await SEL.holder(P).count()}·대기 ${await SEL.waiter(P).count()}, Q 담당 ${await SEL.holder(Q).count()}·대기 ${await SEL.waiter(Q).count()} → ${await shot(P, 'a31-ga')}`);
      }
      [holder, waiter] = r.value.hp ? [P, Q] : [Q, P];
      pass('A31(가)', `navigator.locks.query(): ${'todo-send-queue:<사용자 ID>'} 보유 1·대기 1, 담당 노드 ${r.value.hp ? 'P' : 'Q'} 한 탭·대기 노드 다른 한 탭, 일반 컨텍스트에 「오프라인 사용 불가」 ${(await SEL.offline(P).count()) + (await SEL.offline(Q).count())}`, r.ms);
    } catch (e) {
      fail('A31(가)', String(e.message).split('\n')[0]);
    }
    const wH = holder === P ? wP : wQ;
    const wW = holder === P ? wQ : wP;
    if (holder) {
      // (나)
      try {
        const title = T('na');
        wH.length = 0; wW.length = 0;
        const t0 = Date.now();
        const savedAt = await addItem(waiter, title);
        const s = await waitUntil(async () => (await byTitle(tok, title)).length === 1, Math.max(1, SIGNAL_LIMIT - (Date.now() - savedAt)), 150);
        await remember(title);
        await sleep(800);
        const id = [...created].at(-1);
        const holderPosts = wH.filter((w) => w.m === 'POST' && /\/rest\/v1\/tasks(\?|$)/.test(w.u) && w.body.includes(title)).length;
        const both = (await waitUntil(async () => (await visible(P, title)) && (await visible(Q, title)), STEP_LIMIT)).ok;
        if (!s.ok) throw new Error(`대기 탭에서 추가한 할 일이 ${SIGNAL_LIMIT}ms 안에 서버에 없음`);
        if (wW.length) throw new Error(`대기 탭의 /rest/v1 쓰기 요청 ${wW.length}건: ${wW.map((w) => `${w.m} ${w.u.split('/rest/v1/')[1].split('?')[0]}`).join(', ')}`);
        if (holderPosts !== 1) throw new Error(`담당 탭이 그 항목을 ${holderPosts}번 보냄`);
        if (!both) throw new Error('두 탭 화면에 모두 보이지 않음');
        void t0;
        pass('A31(나)', `대기 탭에서 추가(클릭) → 서버에 ${s.ms}ms, 대기 탭 쓰기 요청 0건, 담당 탭 넣기 1번(id ${id ? 'ok' : '?'}), 두 탭 화면에 보임`, s.ms);
      } catch (e) {
        fail('A31(나)', `${String(e.message).split('\n')[0]} → ${await shot(waiter, 'a31-na')}`);
      }
      // (바) 다른 클라이언트(사용자 토큰 REST, 다른 기기와 같음)에서 추가 → 대기 탭 화면에 SIGNAL_LIMIT 안
      try {
        const title = T('ba');
        await serverInsert(title);
        const t0 = Date.now();
        const r = await waitUntil(() => visible(waiter, title), SIGNAL_LIMIT, 150);
        if (!r.ok) throw new Error(`다른 클라이언트가 넣은 할 일이 대기 탭에 ${SIGNAL_LIMIT}ms 안에 안 보임`);
        pass('A31(바)', `다른 클라이언트(REST)가 넣은 할 일이 대기 탭 화면에 나타남`, Date.now() - t0);
      } catch (e) {
        fail('A31(바)', `${String(e.message).split('\n')[0]} → ${await shot(waiter, 'a31-ba')}`);
      }
      // (다) 두 탭에서 거의 동시에 삭제 (3번까지)
      try {
        let done = null;
        const tries = [];
        for (let n = 1; n <= 3 && !done; n++) {
          const title = T(`da${n}`);
          await serverInsert(title);
          const v = await waitUntil(async () => (await visible(P, title)) && (await visible(Q, title)), STEP_LIMIT);
          if (!v.ok) throw new Error(`삭제할 할 일이 두 탭에 안 보임 (${n}회)`);
          const id = (await byTitle(tok, title))[0].id;
          wP.length = 0; wQ.length = 0;
          const bP = SEL.deleteButtonFor(P, title), bQ = SEL.deleteButtonFor(Q, title);
          await hoverRow(P, title); await hoverRow(Q, title);
          await bP.waitFor(); await bQ.waitFor();
          const res = await Promise.allSettled([bP.click({ timeout: 1500 }), bQ.click({ timeout: 1500 })]);
          const both = res.every((r) => r.status === 'fulfilled');
          tries.push(both ? '두 누름' : '한 누름');
          if (!both) continue;
          const s = await waitUntil(async () => (await byTitle(tok, title))[0]?.deleted_at != null, UNDO_MS + SIGNAL_LIMIT, 150);   // 확정(3초) 뒤에 나간다
          await sleep(SIGNAL_LIMIT); // 두 번째 요청이 늦게 나가는지까지 본다
          const trash = [...wP, ...wQ].filter((w) => w.u.includes('/rpc/trash_tasks') && w.body.includes(id)).length;
          const errs = (await SEL.syncError(P).count()) + (await SEL.syncError(Q).count());
          done = { s, trash, errs, n };
        }
        if (!done) {
          info('A31(다)', `3번 안에 두 누름이 모두 들어가지 않음: ${tries.join(', ')}`);
          fail('A31(다)', `확인 불가 — 3번 안에 두 탭의 누름이 모두 들어가지 않음 (${tries.join(', ')})`);
        } else if (!done.s.ok || done.trash !== 1 || done.errs !== 0) {
          fail('A31(다)', `서버 deleted_at ${done.s.ok}, trash_tasks 요청 ${done.trash}번(기대 1), 동기화 오류 줄 ${done.errs} → ${await shot(P, 'a31-da')}`);
        } else {
          pass('A31(다)', `${done.n}번째 시도에 두 탭 삭제 누름이 모두 들어감, 서버 deleted_at 켜짐(${done.s.ms}ms), 컨텍스트 전체 trash_tasks 요청 1번, 동기화 오류 줄 0`);
        }
      } catch (e) {
        fail('A31(다)', `${String(e.message).split('\n')[0]} → ${await shot(P, 'a31-da')}`);
      }
      // (라) 담당 탭 REST 를 막고 대기 탭에서 추가 → 서버에 없음(무효 검사) → 담당 탭을 닫으면 PULL_LIMIT 안에 이어받아 올림
      try {
        const title = T('ra');
        await holder.route('**/rest/v1/**', (r) => r.abort());
        await addItem(waiter, title);
        await sleep(SIGNAL_LIMIT);
        const before = (await byTitle(tok, title)).length;
        if (before !== 0) throw new Error(`담당 탭 REST 를 막았는데 서버에 이미 있음(${before}) — 대기 탭이 직접 보냈을 수 있음`);
        await holder.close();
        const t0 = Date.now();
        const r = await waitUntil(async () => (await byTitle(tok, title)).length === 1, PULL_LIMIT, 150);
        await remember(title);
        const nowHolder = (await waitUntil(async () => (await SEL.holder(waiter).count()) === 1, STEP_LIMIT)).ok;
        const errs = await SEL.syncError(waiter).count();
        if (!r.ok) throw new Error(`담당 탭을 닫은 뒤 ${PULL_LIMIT}ms 안에 서버에 안 올라감`);
        if (errs) throw new Error('남은 탭에 동기화 오류 줄');
        pass('A31(라)', `막은 동안 ${SIGNAL_LIMIT}ms 기다려도 서버에 없음(무효 검사), 담당 탭 close() 뒤 남은 탭이 이어받아 서버에 올림, 남은 탭 노드 담당 ${nowHolder}, 동기화 오류 0`, r.ms);
        void t0;
      } catch (e) {
        fail('A31(라)', `${String(e.message).split('\n')[0]} → ${await shot(waiter, 'a31-ra')}`);
      }
    }
    await ctx.close();
  }

  // ===================== A36 숨김 동안 구독 해제 ================================================
  let R = null;
  let ctxR = null;
  if (want('A36') || want('DEL')) {
    ctxR = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    R = await ctxR.newPage();
    track(R, 'A36');
    const frames = [];
    R.on('websocket', (ws) => {
      if (!ws.url().includes('/realtime/')) return;
      ws.on('framesent', (f) => {
        try {
          const m = JSON.parse(typeof f.payload === 'string' ? f.payload : f.payload.toString());
          const ev = Array.isArray(m) ? m[3] : m.event;
          const topic = Array.isArray(m) ? m[2] : m.topic;
          if (ev === 'phx_join' || ev === 'phx_leave') frames.push({ ev, topic, at: Date.now() });
        } catch { /* JSON 아님 */ }
      });
    });
    await login(R, E.email, E.password);
    if (want('A36')) {
      try {
        const joined = await waitUntil(() => frames.some((f) => f.ev === 'phx_join' && f.topic.includes('sync-signals')), STEP_LIMIT);
        if (!joined.ok) throw new Error(`로그인 뒤 phx_join(sync-signals) 프레임 없음: ${JSON.stringify(frames.map((f) => f.ev + ':' + f.topic))}`);
        const nJoin = frames.filter((f) => f.ev === 'phx_join').length;
        await R.evaluate(() => {
          Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => 'hidden' });
          Object.defineProperty(document, 'hidden', { configurable: true, get: () => true });
          document.dispatchEvent(new Event('visibilitychange'));
        });
        const left = await waitUntil(() => frames.some((f) => f.ev === 'phx_leave' && f.topic.includes('sync-signals')), STEP_LIMIT);
        if (!left.ok) throw new Error('숨긴 뒤 phx_leave(sync-signals) 프레임 없음');
        const title = T('hidden');
        await serverInsert(title);
        await sleep(SIGNAL_LIMIT);
        const shownWhileHidden = await visible(R, title);
        await R.evaluate(() => {
          Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => 'visible' });
          Object.defineProperty(document, 'hidden', { configurable: true, get: () => false });
          document.dispatchEvent(new Event('visibilitychange'));
        });
        const back = await waitUntil(() => visible(R, title), PULL_LIMIT, 150);
        const rejoin = frames.filter((f) => f.ev === 'phx_join').length > nJoin;
        if (shownWhileHidden) throw new Error('숨긴 동안 다른 클라이언트가 넣은 할 일이 화면에 나타남');
        if (!back.ok) throw new Error(`다시 보이게 한 뒤 ${PULL_LIMIT}ms 안에 안 나타남`);
        pass('A36', `로그인 뒤 phx_join, 숨김(visibilitychange) 뒤 phx_leave ${left.ms}ms, 숨긴 동안 ${SIGNAL_LIMIT}ms 지나도 화면에 없음, 다시 보이면 나타남, 다시 phx_join ${rejoin}`, back.ms);
      } catch (e) {
        fail('A36', `${String(e.message).split('\n')[0]} → ${await shot(R, 'a36')}`);
      }
    }
  }

  // ===================== 삭제 충돌 안내 (ITEM-106 직접 확인) + D2 화면 ================================
  if (want('DEL') && R) {
    try {
      const title = T('del');
      const row = await serverInsert(title);
      const v = await waitUntil(() => visible(R, title), STEP_LIMIT);
      if (!v.ok) throw new Error('삭제할 할 일이 화면에 안 보임');
      await R.route('**/rest/v1/**', (r) => r.abort());
      const changed = `${title}-changed`;
      const p = await rest(tok, `tasks?id=eq.${row.id}&version=eq.${row.version}`, { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ title: changed }) });
      if (p.json?.length !== 1) throw new Error(`REST 로 제목 고치기 실패 ${p.status}`);
      await hoverRow(R, title); await SEL.deleteButtonFor(R, title).click();
      const gone = (await waitUntil(async () => !(await visible(R, title)), 3000)).ok;
      await sleep(UNDO_MS + 1500);   // 확정된 뒤(막힌 채 대기열에)
      await R.unroute('**/rest/v1/**');
      const t0 = Date.now();
      const r = await waitUntil(async () => {
        const n = await SEL.notice(R).first().innerText().catch(() => '');
        return (await visible(R, changed)) && n.includes('다른 기기에서 바뀜') ? n : null;
      }, STEP_LIMIT, 200);
      const errs = await SEL.syncError(R).count();
      const srv = (await rest(tok, `tasks?select=deleted_at,title&id=eq.${row.id}`)).json?.[0];
      if (!gone) throw new Error('삭제를 눌렀는데 화면에서 사라지지 않음');
      if (!r.ok) throw new Error(`막은 것을 푼 뒤 ${STEP_LIMIT}ms 안에 되살아남+「다른 기기에서 바뀜」 안내가 안 보임 (되살아남 ${await visible(R, changed)}, 안내 「${await SEL.notice(R).first().innerText().catch(() => '')}」)`);
      if (errs) throw new Error('동기화 오류 줄이 보임');
      if (srv?.deleted_at != null) throw new Error('서버 행이 삭제됨 (충돌인데 지워짐)');
      pass('DEL', `REST 막고 다른 클라이언트가 version 올림 → 탭에서 삭제(사라짐) → 풀면 서버 제목으로 되살아나고 동기화 안내 「${r.value.replace(/\s+/g, ' ').trim()}」, 동기화 오류 0, 서버 deleted_at 없음`, Date.now() - t0);
      for (const [w, h] of [[390, 844], [800, 900], [1280, 900]]) {
        await R.setViewportSize({ width: w, height: h });
        await sleep(800);
        await shot(R, `d2-notice-${w}`);
      }
      info('D2', '안내 줄 화면: harness/checks/artifacts/sprint-3-d2-notice-{390,800,1280}.png');
    } catch (e) {
      fail('DEL', `${String(e.message).split('\n')[0]} → ${await shot(R, 'del')}`);
    }
  }
  if (ctxR) await ctxR.close();

  // ===================== A34 메모리 DB 폴백 =====================================================
  if (want('A34')) {
    const methods = [
      { id: 'A34(구현자: drift_worker.js 요청 차단)', setup: async (c) => c.route('**/drift_worker.js', (r) => r.abort()) },
      {
        id: 'A34(평가자: Worker·SharedWorker 생성자 + indexedDB·storage.getDirectory 가림)',
        setup: async (c) => c.addInitScript(() => {
          for (const k of ['Worker', 'SharedWorker', 'indexedDB']) {
            try { Object.defineProperty(window, k, { configurable: true, get: () => undefined }); } catch { /* 무시 */ }
          }
          try { if (navigator.storage) Object.defineProperty(navigator.storage, 'getDirectory', { configurable: true, value: undefined }); } catch { /* 무시 */ }
        }),
      },
    ];
    for (const [i, m] of methods.entries()) {
      const c = await browser.newContext({ viewport: { width: 1280, height: 900 } });
      await m.setup(c);
      const pg = await c.newPage();
      track(pg, `A34-${i}`);
      try {
        await login(pg, E.email, E.password);
        const badge = await waitUntil(async () => (await SEL.offline(pg).count()) === 1, STEP_LIMIT);
        if (!badge.ok) throw new Error('「오프라인 사용 불가」 표시가 없음 (메모리로 떨어지지 않았을 수 있음)');
        const roles = (await SEL.holder(pg).count()) + (await SEL.waiter(pg).count());
        const title = T(`mem${i}`);
        const t0 = Date.now();
        const savedAt = await addItem(pg, title);
        const s = await waitUntil(async () => (await byTitle(tok, title)).length === 1, Math.max(1, SIGNAL_LIMIT - (Date.now() - savedAt)), 150);
        await remember(title);
        if (!s.ok) throw new Error(`추가한 할 일이 ${SIGNAL_LIMIT}ms 안에 서버에 없음`);
        const addMs = Date.now() - t0;
        if (i === 0) {
          for (const w of [390, 800, 1280]) {
            await pg.setViewportSize({ width: w, height: w === 390 ? 844 : 900 });
            await sleep(800);
            await shot(pg, `d2-offline-${w}`);
          }
          await pg.setViewportSize({ width: 1280, height: 900 });
        }
        await pg.reload();
        await SEL.listLoaded(pg).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
        const back = await waitUntil(() => visible(pg, title), PULL_LIMIT, 150);
        const idb = await pg.evaluate(async () => {
          try { return (await indexedDB.databases()).map((d) => d.name).filter((n) => n?.startsWith('todo_')).length; } catch { return -1; }
        });
        const badge2 = await SEL.offline(pg).count();
        if (!back.ok) throw new Error(`새로고침 뒤 ${PULL_LIMIT}ms 안에 서버 데이터가 다시 안 보임`);
        pass(m.id, `「오프라인 사용 불가」 표시, 담당/대기 노드 ${roles}, 추가 → 서버 ${addMs}ms, 새로고침 뒤 표시 ${badge2}·서버 데이터 다시 보임 ${back.ms}ms, IndexedDB todo_* ${idb}(−1 = API 가림)`, s.ms);
      } catch (e) {
        fail(m.id, `${String(e.message).split('\n')[0]} → ${await shot(pg, `a34-${i}`)}`);
      }
      await c.close();
    }
  }

  // ===================== D2: 동기화 오류 줄 화면 (버려도 되는 컨텍스트, 서버 넣기를 400 VALIDATION 으로 응답) ==========
  if (want('D2')) {
    const c = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const pg = await c.newPage();
    track(pg, 'D2');
    try {
      await login(pg, E.email, E.password);
      await pg.route('**/rest/v1/tasks?*', (r) =>
        r.request().method() === 'POST'
          ? r.fulfill({ status: 400, contentType: 'application/json', body: JSON.stringify({ code: 'PT400', message: 'VALIDATION', details: null, hint: null }) })
          : r.continue());
      const title = T('d2err');
      await addItem(pg, title);
      const r = await waitUntil(async () => (await SEL.syncError(pg).count()) > 0, STEP_LIMIT);
      if (!r.ok) throw new Error('동기화 오류 줄이 안 나타남');
      for (const [w, h] of [[390, 844], [800, 900], [1280, 900]]) {
        await pg.setViewportSize({ width: w, height: h });
        await sleep(800);
        await shot(pg, `d2-syncerror-${w}`);
      }
      info('D2', `동기화 오류 줄 「${(await SEL.syncError(pg).first().innerText()).replace(/\s+/g, ' ')}」 화면: harness/checks/artifacts/sprint-3-d2-syncerror-{390,800,1280}.png`);
    } catch (e) {
      info('D2', `동기화 오류 줄 화면 만들기 실패: ${String(e.message).split('\n')[0]} → ${await shot(pg, 'd2-syncerror')}`);
    }
    await c.close();
  }

  // ===================== 전제 확인 (계약 기준 아님) ==================================================
  if (want('PRE')) {
    try {
      if (!E.email2 || !E.password2) throw new Error('TEST_EMAIL_2 없음');
      const other = await userToken(E.email2, E.password2);
      const row = await serverInsert(T('pre-other'));
      const r = await rest(other.token, `tasks?id=eq.${row.id}&version=eq.${row.version}`, { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ title: 'x' }) });
      const after = (await rest(tok, `tasks?select=title&id=eq.${row.id}`)).json?.[0]?.title;
      const seen = (await rest(other.token, `tasks?select=id&id=eq.${row.id}`)).json?.length;
      if (r.status === 200 && Array.isArray(r.json) && r.json.length === 0 && after === row.title && seen === 0) {
        info('PRE1', `다른 계정 토큰으로 남의 할 일을 version 조건 수정 → HTTP 200·0행, 재조회도 0행(→ NOT_FOUND), 서버 값 그대로`);
      } else {
        info('PRE1', `확인 결과 다름: HTTP ${r.status} 행 ${r.json?.length} 재조회 ${seen} 서버 제목 그대로 ${after === row.title}`);
      }
    } catch (e) {
      info('PRE1', `확인 불가: ${String(e.message).split('\n')[0]}`);
    }
    try {
      const id = randomUUID();
      created.add(id);
      const mk = await rest(tok, 'tasks', { method: 'POST', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ id, list_id: inbox, title: T('pre-r1'), repeat_rule: 'RRULE:FREQ=DAILY', repeat_basis: 'due', start_local: '2026-11-20T09:00:00', time_zone: 'Asia/Seoul', is_all_day: false }) });
      if (!mk.ok) throw new Error(`반복 할 일 만들기 실패 HTTP ${mk.status} ${mk.json?.message ?? ''}`);
      const copy = randomUUID();
      created.add(copy);
      const args = {
        p_task_id: id,
        p_expected_version: mk.json[0].version,
        p_new_status: 'completed',
        p_repeat_result: { origin: { start_local: '2026-11-21T09:00:00' }, completedInstance: { id: copy, start_local: '2026-11-20T09:00:00' } },
      };
      const a = await rest(tok, 'rpc/set_task_status', { method: 'POST', body: JSON.stringify(args) });
      const b = await rest(tok, 'rpc/set_task_status', { method: 'POST', body: JSON.stringify(args) });
      const n = (await rest(tok, `tasks?select=id&id=eq.${copy}`)).json?.length;
      if (a.ok && b.ok && n === 1) info('PRE2', `R1 을 같은 완료 사본 ID 로 두 번 → 둘 다 HTTP ${a.status}/${b.status}, 사본 1행 (두 번째 기대 version 은 낡았지만 멱등)`);
      else info('PRE2', `확인 불가 또는 다름: 첫 HTTP ${a.status} ${a.json?.message ?? ''} 둘째 HTTP ${b.status} ${b.json?.message ?? ''} 사본 ${n}행`);
    } catch (e) {
      info('PRE2', `확인 불가: ${String(e.message).split('\n')[0]}`);
    }
  }
} catch (e) {
  fail('A31', `준비 실패: ${String(e.message).split('\n')[0]}`);
} finally {
  try {
    if (tok) {
      const left = (await rest(tok, `tasks?select=id&title=like.${encodeURIComponent('S3-*')}`)).json ?? [];
      await purge(tok, [...new Set([...created, ...left.map((r) => r.id)])]);
    }
  } catch { /* 정리 실패는 다음 실행이 지운다 */ }
  await browser.close();
}

if (pageErrors.length) {
  writeFileSync(join(ART, 'sprint-3-pageerrors.log'), pageErrors.join('\n\n'));
  fail('PE', `페이지 예외 ${pageErrors.length}건 → harness/checks/artifacts/sprint-3-pageerrors.log`);
} else {
  writeFileSync(join(ART, 'sprint-3-pageerrors.log'), '');
  pass('PE', '전 구간 페이지 예외 0 (A10 웹 부분 포함)');
}
process.exit(failed ? 1 : 0);
