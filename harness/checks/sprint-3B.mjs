// 스프린트 3B 웹 E2E 검사 (평가자 작성). 계약 harness/contracts/sprint-3B.md 「평가자 스크립트 계획 (확정)」:
//   B16 웹 U1 (00 §8.3): 한 탭의 REST 를 막은 채 다른 클라이언트(사용자 토큰 REST)가 같은 할 일의 제목을 고쳐 version 을 올리고,
//       탭에서 `{제목} 수정` → 다른 값 `저장` → 막은 것을 푼다 → 서버 값이 남고 「다른 기기에서 바뀜」 안내, 동기화 오류 없음.
//       같은 값이면 안내가 없다(Q60 임시).
//   EDIT 수정 대화상자가 웹에서 보이고 저장이 로컬 먼저 보이며 서버에 오른다(계약 「평가자 확인 절차」 sprint-3B.mjs 줄).
//   D1 웹 화면: 수정 대화상자를 폭 390·800·1280 에서 찍어 artifacts 에 남긴다(판정은 평가자가 눈으로).
//   SAVE-A11Y 대화상자 버튼 `저장` 이 웹 접근성 트리에 있다(계약 단계 3 의 8번 「접근성 이름만으로 조작」, criteria 「Flutter 웹 테스트 준비」).
// 4B-1 이전(Q101, 평가자 2026-12-13): 행의 `{제목} 수정` 대화상자 대신 「`{제목} 열기` → 상세 `상세 제목` → 닫기」로 고친다(sprint-4B-1-lib.mjs).
//   저장 시점은 닫을 때(4B-1 H-g). SAVE-A11Y 는 같은 취지(접근성 이름만으로 저장까지)를 상세의 `상세 닫기` 단추로 본다.
//   B16(다른 값, U1)은 상세 제목이 자동 저장 경로라 00 §8.3 의 예외(U2, 내 값이 남음)가 되므로 자동 저장이 아닌 같은 필드(우선순위)로 옮겼다.
//   PE 전 구간 페이지 예외 0 (criteria.md §1).
//   SUB-READY (2회차, 검수 1회차 필수 수정 1) 구독 확인(system 「Subscribed to PostgreSQL」) 뒤에 당겨오기가 한 번 더 나가고,
//       가입 응답 뒤 첫 당겨오기의 tasks 읽기가 끝난 직후 다른 기기(REST)가 넣은 행이 SYNC_SIGNAL_LIMIT_MS 안에 화면에 보인다.
//       처음 구독(로그인 직후, 새로고침으로 다시 켠 앱)과 재구독(숨김 → 보임) 둘 다. 틈에 걸렸는지(확인 프레임이 넣은 뒤에 왔는지)는 기록한다.
// - 사용자처럼 조작한다: 버튼을 누르고 키보드로 친다. 서버 확인은 사용자 토큰 REST 로만 한다(service role 키 없음).
// - 비밀값·토큰을 출력하지 않는다. 검사 데이터는 제목에 실행 시각을 붙이고 시작·끝에 R6(p_skip_trash)로 지운다.
// - 서버에 닿기 전에 guard.sh 를 부른다. 대기 제한은 sync-contract §2 (5000·5000·20000, 로컬 먼저 3000).
// 출력: 기준 하나당 `PASS|FAIL <기준#> <사유> (<ms>ms)`. 하나라도 FAIL 이면 종료 코드 1.

import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as D from './sprint-4B-1-lib.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..', '..');
const ART = join(HERE, 'artifacts');
mkdirSync(ART, { recursive: true });

try {
  execFileSync('bash', [join(HERE, 'guard.sh')], { stdio: ['ignore', 'ignore', 'inherit'] });
} catch {
  console.log('FAIL B16 guard.sh 가 중단시킴 — 서버 검사를 하지 않음');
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
};
for (const k of Object.keys(E)) {
  if (!E[k]) {
    console.log(`FAIL B16 검사 값 ${k} 가 비어 있음 (.env.test 확인 필요)`);
    process.exit(1);
  }
}
const APP_URL = process.env.APP_URL ?? 'http://localhost:8080';
const SIGNAL_LIMIT = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000);
const LOAD_LIMIT = Number(process.env.APP_LOAD_LIMIT_MS ?? 60000);
const STEP_LIMIT = 20000;
const LOCAL_LIMIT = 3000;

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
  item: (p, text) => p.getByText(text, { exact: true }),
  editButtonFor: (p, text) => p.getByRole('button', { name: `${text} 수정`, exact: true }),
  editField: (p) => p.getByLabel('제목 수정', { exact: true }),
  save: (p) => p.getByRole('button', { name: '저장', exact: true }),
  syncError: (p) => p.locator('flt-semantics', { hasText: /^동기화 오류/ }),
  notice: (p) => p.locator('flt-semantics', { hasText: /^동기화 안내/ }),
};

let failed = 0;
const pageErrors = [];
const pass = (id, msg, ms) => console.log(`PASS ${id} ${msg}${ms == null ? '' : ` (${ms}ms)`}`);
const fail = (id, msg, ms) => {
  failed++;
  console.log(`FAIL ${id} ${msg}${ms == null ? '' : ` (${ms}ms)`}`);
};
const info = (id, msg) => console.log(`INFO ${id} ${msg}`);
process.on('unhandledRejection', (e) => fail('B16', `처리되지 않은 거절: ${String(e?.message ?? e).split('\n')[0]}`));
async function shot(page, name) {
  const p = join(ART, `sprint-3B-${name}.png`);
  await page.screenshot({ path: p }).catch(() => {});
  return `harness/checks/artifacts/sprint-3B-${name}.png`;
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
async function login(page) {
  await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
  await SEL.emailStart(page).waitFor({ timeout: LOAD_LIMIT });
  await SEL.emailStart(page).click();
  await typeInto(page, SEL.email(page), '이메일', E.email);
  await SEL.next(page).click();
  await SEL.password(page).waitFor({ timeout: STEP_LIMIT });
  await typeInto(page, SEL.password(page), '비밀번호', E.password);
  await SEL.loginButton(page).click();
  await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
}
const visible = async (page, text) => (await SEL.item(page, text).count()) > 0;
// 수정 대화상자: `{제목} 수정` 을 누르면 대화상자가 열리고 칸에 자판 포커스가 간다(Q73 메모). 칸에 그대로 치고 `저장` 을 누른다.
async function openEditor(page, current) {
  // 4B-1 이전: 행 `{current} 열기` → 상세 → `상세 제목` 칸에 포커스, 글을 모두 골라 둔다(이어 치면 바뀐다).
  await D.openDetailByRow(page, current, { verify: true });
  await page.keyboard.press('ControlOrMeta+A');
  await sleep(200);
}
async function editTo(page, current, next) {
  await openEditor(page, current);
  // 한 번에 넣는다(붙여 넣기): 한 글자씩 치면 자동 저장이 중간 값을 보내 version 이 여러 번 오른다(§5.2). 저장은 닫을 때 한 번.
  await page.keyboard.insertText(next);
  const got = await page.evaluate(() => document.activeElement?.value ?? null);
  if (got !== next) throw new Error(`상세 제목 칸 값이 친 글과 다름 (길이 ${got?.length}/${next.length})`);
  // 4B-1 이전: 저장은 닫을 때(H-g). `상세 닫기`(1280 패널의 ←)를 접근성 이름으로 누르고, 없으면 Escape.
  const close = page.getByRole('button', { name: '상세 닫기', exact: true });
  const n = await close.count();
  saveA11y.push(n);
  const t0 = Date.now();
  if (n > 0) await close.first().click();
  else await page.keyboard.press('Escape');
  await waitUntil(async () => (await D.detailOpenCount(page)) === 0, 5000, 100);
  return t0;
}
const saveA11y = [];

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
const byId = async (token, id) => (await rest(token, `tasks?select=id,title,version,deleted_at&id=eq.${id}`)).json?.[0] ?? null;
async function purge(token, ids) {
  if (!ids.length) return;
  await rest(token, 'rpc/purge_tasks', { method: 'POST', body: JSON.stringify({ p_task_ids: ids, p_skip_trash: true }) });
}

const stamp = Date.now();
const T = (k) => `S3B-${k}-${stamp}`;
const browser = await chromium.launch();
let tok = null;
const created = new Set();
try {
  tok = (await userToken(E.email, E.password)).token;
  const stale = (await rest(tok, `tasks?select=id&title=like.${encodeURIComponent('S3B-*')}`)).json ?? [];
  await purge(tok, stale.map((r) => r.id));
  const inbox = (await rest(tok, 'lists?select=id&is_inbox=eq.true')).json?.[0]?.id;
  if (!inbox) throw new Error('받은편지함 행 없음');
  const live = (await rest(tok, `tasks?select=id&list_id=eq.${inbox}&deleted_at=is.null`)).json ?? [];
  info('ENV', `시작 때 받은편지함의 삭제 표시 없는 할 일 ${live.length}개(이전 S3B 행 ${stale.length}개 지움) — 화면 밖 행 때문에 못 찾는 경우를 가리기 위한 기록`);
  async function serverInsert(title) {
    const id = randomUUID();
    created.add(id);
    const r = await rest(tok, 'tasks', { method: 'POST', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ id, list_id: inbox, title }) });
    if (!r.ok) throw new Error(`REST 넣기 실패 HTTP ${r.status}`);
    return r.json[0];
  }
  async function serverPatchTitle(row, title) {
    const p = await rest(tok, `tasks?id=eq.${row.id}&version=eq.${row.version}`, { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ title }) });
    if (p.json?.length !== 1) throw new Error(`REST 로 제목 고치기 실패 ${p.status}`);
    return p.json[0];
  }

  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const P = await ctx.newPage();
  const writes = track(P, 'B16');
  await login(P);

  // ===================== EDIT: 수정 대화상자 → 로컬 먼저 → 서버 =====================================
  try {
    const title = T('edit');
    const row = await serverInsert(title);
    if (!(await waitUntil(() => visible(P, title), STEP_LIMIT)).ok) throw new Error('REST 로 넣은 할 일이 화면에 안 보임');
    const next = `${title}-v2`;
    // D1: 대화상자를 연 화면을 세 폭에서 찍는다(넣지 않고 닫는다 — 빈 칸 저장은 아무것도 하지 않음, Q73).
    for (const [w, h] of [[390, 844], [800, 900], [1280, 900]]) {
      await P.setViewportSize({ width: w, height: h });
      await sleep(600);
      await D.openDetailByRow(P, title);
      await shot(P, `d1-dialog-${w}`);
      await P.keyboard.press('Escape');
      await waitUntil(async () => (await D.detailOpenCount(P)) === 0, STEP_LIMIT);
    }
    await P.setViewportSize({ width: 1280, height: 900 });
    await sleep(600);
    info('D1', '상세 화면(4B-1 이전): harness/checks/artifacts/sprint-3B-d1-dialog-{390,800,1280}.png (열고 바로 Escape → 저장 없음)');
    const afterEsc = await byId(tok, row.id);
    if (afterEsc.title !== title || afterEsc.version !== row.version) throw new Error('Escape 로 닫았는데 서버 값이 바뀜');
    const t0 = await editTo(P, title, next);
    const local = await waitUntil(async () => (await visible(P, next)) && !(await visible(P, title)), LOCAL_LIMIT, 50);
    const srv = await waitUntil(async () => {
      const r = await byId(tok, row.id);
      return r?.title === next ? r : null;
    }, SIGNAL_LIMIT, 150);
    if (!local.ok) throw new Error(`저장 뒤 ${LOCAL_LIMIT}ms 안에 새 제목이 화면에 안 보임`);
    if (!srv.ok) throw new Error(`저장 뒤 ${SIGNAL_LIMIT}ms 안에 서버 제목이 안 바뀜`);
    if (srv.value.version !== row.version + 1) throw new Error(`서버 version ${row.version} → ${srv.value.version} (+1 이어야 함)`);
    if (await SEL.syncError(P).count()) throw new Error('동기화 오류 줄이 보임');
    pass('EDIT', `{제목} 열기 → 상세 제목 칸 → 닫기(저장): 화면에 ${local.ms}ms(로컬 먼저 ${LOCAL_LIMIT} 안), 서버 제목 바뀜·version +1, 동기화 오류 0`, Date.now() - t0);
  } catch (e) {
    fail('EDIT', `${String(e.message).split('\n')[0]} → ${await shot(P, 'edit')}`);
  }

  // ===================== B16 (같은 값): 안내 없음 (Q60) ============================================
  try {
    const title = T('same');
    const row = await serverInsert(title);
    if (!(await waitUntil(() => visible(P, title), STEP_LIMIT)).ok) throw new Error('REST 로 넣은 할 일이 화면에 안 보임');
    const noticeBefore = await SEL.notice(P).count();
    await P.route('**/rest/v1/**', (r) => r.abort());
    const same = `${title}-같음`;
    const srvRow = await serverPatchTitle(row, same);
    writes.length = 0;
    await editTo(P, title, same);
    const local = await waitUntil(() => visible(P, same), LOCAL_LIMIT, 50);
    await sleep(500);
    await P.unroute('**/rest/v1/**');
    // 보내기 재시도가 돌고(막힌 동안 실패한 쓰기) 결과가 정해질 때까지: 이 할 일에 대한 쓰기 요청이 풀린 뒤 나가고, 그 뒤 신호 경로만큼 더 본다.
    const sent = await waitUntil(() => writes.some((w) => w.at > 0 && w.u.includes(row.id)), STEP_LIMIT, 150);
    const quiet = await waitUntil(async () => (await SEL.notice(P).count()) > noticeBefore, SIGNAL_LIMIT, 150);
    const srv = await byId(tok, row.id);
    const errs = await SEL.syncError(P).count();
    if (!local.ok) throw new Error(`막힌 동안 저장한 값이 ${LOCAL_LIMIT}ms 안에 화면에 안 보임`);
    if (quiet.ok) throw new Error(`같은 값인데 동기화 안내가 보임: 「${(await SEL.notice(P).first().innerText().catch(() => '')).replace(/\s+/g, ' ')}」`);
    if (errs) throw new Error('동기화 오류 줄이 보임');
    if (srv.title !== same) throw new Error('서버 제목이 REST 로 고친 값이 아님');
    if (!(await visible(P, same))) throw new Error('화면에 같은 값이 남아 있지 않음');
    pass('B16(같은 값)', `막은 채 REST 가 같은 값으로 고침(version ${row.version}→${srvRow.version}) → 탭에서 같은 값 저장 → 풀기 → 쓰기 재시도 ${sent.ok ? '나감' : '안 나감(대기열이 같은 값으로 정리)'}, ${SIGNAL_LIMIT}ms 동안 동기화 안내 없음, 동기화 오류 0, 서버 version ${srv.version}`);
  } catch (e) {
    await P.unroute('**/rest/v1/**').catch(() => {});
    fail('B16(같은 값)', `${String(e.message).split('\n')[0]} → ${await shot(P, 'b16-same')}`);
  }

  // ===================== B16 (다른 값): 서버 값 + 「다른 기기에서 바뀜」 (00 §8.3 U1) ========================
  // 4B-1 이전: 상세 제목은 자동 저장 경로(00 §8.3 예외 → U2)라 U1 은 자동 저장이 아닌 같은 필드(우선순위)로 본다.
  try {
    const title = T('u1');
    const row = await serverInsert(title);
    if (!(await waitUntil(() => visible(P, title), STEP_LIMIT)).ok) throw new Error('REST 로 넣은 할 일이 화면에 안 보임');
    await P.route('**/rest/v1/**', (r) => r.abort());
    const p0 = await rest(tok, `tasks?id=eq.${row.id}&version=eq.${row.version}`, { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ priority: 1 }) });
    if (p0.json?.length !== 1) throw new Error(`REST 로 우선순위 고치기 실패 ${p0.status}`);
    const srvRow = p0.json[0];
    await D.openDetailByRow(P, title, { verify: true });
    await P.getByRole('button', { name: /^우선순위/ }).first().click();
    await sleep(700);
    await P.getByRole('menuitem', { name: '우선순위 중간', exact: true }).click();
    const local = await waitUntil(async () => (await P.getByRole('button', { name: /^우선순위 중간$/ }).count()) > 0, LOCAL_LIMIT, 50);
    await sleep(500);
    await P.unroute('**/rest/v1/**');
    const t0 = Date.now();
    const r = await waitUntil(async () => {
      const n = await SEL.notice(P).first().innerText().catch(() => '');
      return (await P.getByRole('button', { name: /^우선순위 낮음$/ }).count()) > 0 && n.includes('다른 기기에서 바뀜') ? n : null;
    }, STEP_LIMIT, 200);
    const errs = await SEL.syncError(P).count();
    const srv = (await rest(tok, `tasks?select=id,priority,version&id=eq.${row.id}`)).json?.[0];
    await P.keyboard.press('Escape');
    if (!local.ok) throw new Error(`막힌 동안 고른 우선순위가 ${LOCAL_LIMIT}ms 안에 상세에 안 보임`);
    if (!r.ok) throw new Error(`풀고 ${STEP_LIMIT}ms 안에 서버 값(낮음) + 「다른 기기에서 바뀜」 이 안 보임 (안내 「${(await SEL.notice(P).first().innerText().catch(() => '')).replace(/\s+/g, ' ')}」)`);
    if (errs) throw new Error('동기화 오류 줄이 보임');
    if (srv.priority !== 1 || srv.version !== srvRow.version) throw new Error(`서버 값이 바뀜: version ${srvRow.version} → ${srv.version}, priority ${srv.priority}`);
    pass('B16', `막은 채 REST 가 우선순위를 1 로 고침(version ${row.version}→${srvRow.version}) → 탭 상세에서 중간(3) 고름(화면 ${local.ms}ms) → 풀면 서버 값(1)이 남고(서버 version 그대로 ${srv.version}) 상세도 「우선순위 낮음」, 동기화 안내 「${r.value.replace(/\s+/g, ' ').trim()}」, 동기화 오류 0`, Date.now() - t0);
    for (const [w, h] of [[390, 844], [800, 900], [1280, 900]]) {
      await P.setViewportSize({ width: w, height: h });
      await sleep(600);
      await shot(P, `d1-notice-${w}`);
    }
    info('D1', '안내 줄 화면: harness/checks/artifacts/sprint-3B-d1-notice-{390,800,1280}.png');
  } catch (e) {
    await P.unroute('**/rest/v1/**').catch(() => {});
    fail('B16', `${String(e.message).split('\n')[0]} → ${await shot(P, 'b16')}`);
  }
  await ctx.close();

  // ===================== SUB-READY: 구독 확인 뒤 다시 당겨오기 (00 §8.1 구독 신호, 2회차) ======================
  {
    const ctx2 = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const Q = await ctx2.newPage();
    track(Q, 'SUB-READY');
    const frames = []; // {at, ev, topic, ok}
    const taskGets = []; // {start, end}
    Q.on('websocket', (ws) => {
      if (!ws.url().includes('/realtime/')) return;
      ws.on('framereceived', (f) => {
        try {
          const m = JSON.parse(String(f.payload));
          const [topic, ev, pl] = Array.isArray(m) ? [m[2], m[3], m[4]] : [m.topic, m.event, m.payload];
          if (!String(topic).includes('sync-signals')) return;
          frames.push({ at: Date.now(), ev, ok: ev === 'system' && pl?.status === 'ok' && pl?.extension === 'postgres_changes' });
        } catch {}
      });
    });
    Q.on('request', (r) => { if (r.method() === 'GET' && /\/rest\/v1\/tasks\?/.test(r.url())) taskGets.push({ req: r, start: Date.now(), end: 0 }); });
    Q.on('requestfinished', (r) => { const g = taskGets.find((x) => x.req === r); if (g) g.end = Date.now(); });
    const vis = (h) => Q.evaluate((hid) => {
      Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => (hid ? 'hidden' : 'visible') });
      Object.defineProperty(document, 'hidden', { configurable: true, get: () => hid });
      document.dispatchEvent(new Event('visibilitychange'));
    }, h);
    const rounds = [];
    // 한 회차: since 뒤의 가입 응답 → 그 뒤 tasks 읽기가 끝나자마자 REST 로 넣는다 → 화면·확인 프레임·확인 뒤 tasks 읽기를 본다.
    async function round(kind, since) {
      const reply = await waitUntil(() => frames.find((f) => f.ev === 'phx_reply' && f.at > since) ?? null, STEP_LIMIT, 5);
      if (!reply.ok) return { kind, err: '가입 응답(phx_reply)이 오지 않음' };
      const got = await waitUntil(() => taskGets.find((g) => g.start > reply.value.at && g.end > 0) ?? null, STEP_LIMIT, 5);
      if (!got.ok) return { kind, err: '가입 응답 뒤 tasks 읽기가 없음' };
      const title = T(`sub-${kind}-${rounds.length}`);
      await serverInsert(title);
      const tIns = Date.now();
      const shown = await waitUntil(() => visible(Q, title), SIGNAL_LIMIT, 100);
      await sleep(1500); // 확인 프레임·뒤따르는 읽기가 다 들어오게
      const sys = frames.filter((f) => f.ok && f.at > reply.value.at);
      const sysAt = sys[0]?.at ?? 0;
      const getsAfterSys = sysAt ? taskGets.filter((g) => g.start >= sysAt).length : 0;
      const getsAfterReply = taskGets.filter((g) => g.start > reply.value.at && g.start < reply.value.at + 4000).length;
      return { kind, shownMs: shown.ok ? shown.ms : null, sysOk: sys.length, gap: sysAt > tIns, sysRel: sysAt ? sysAt - tIns : null, getsAfterSys, getsAfterReply };
    }
    try {
      let since = Date.now();
      await login(Q);
      rounds.push(await round('첫구독-로그인', since));
      for (let i = 0; i < 2; i++) {
        since = Date.now();
        await Q.reload();
        await SEL.listLoaded(Q).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
        rounds.push(await round('첫구독-새로고침', since));
      }
      await sleep(2000);
      for (let i = 0; i < 3; i++) {
        await vis(true); await sleep(1500);
        since = Date.now();
        await vis(false);
        rounds.push(await round('재구독', since));
      }
      writeFileSync(join(ART, 'sprint-3B-sub-ready.json'), JSON.stringify(rounds, null, 1));
      const bad = rounds.filter((r) => r.err || r.shownMs == null || r.sysOk < 1 || r.getsAfterSys < 1);
      const desc = rounds.map((r) => r.err ? `${r.kind}: ${r.err}` : `${r.kind}: 보임 ${r.shownMs ?? '없음'}ms·확인 ${r.sysOk}번(넣은 뒤 ${r.sysRel}ms${r.gap ? ', 틈' : ''})·확인 뒤 tasks 읽기 ${r.getsAfterSys}·가입 뒤 4초 tasks 읽기 ${r.getsAfterReply}`).join(' / ');
      if (bad.length) fail('SUB-READY', `${desc} → ${await shot(Q, 'sub-ready')}`);
      else pass('SUB-READY', `처음 구독·재구독 ${rounds.length}회 모두: 넣은 행이 ${SIGNAL_LIMIT}ms 안에 보이고 구독 확인 뒤 tasks 읽기가 나감, 틈에 걸린 회차 ${rounds.filter((r) => r.gap).length} — ${desc}`);
    } catch (e) {
      fail('SUB-READY', `${String(e.message).split('\n')[0]} → ${await shot(Q, 'sub-ready')}`);
    }
    await ctx2.close();
  }
} catch (e) {
  fail('B16', `준비 실패: ${String(e.message).split('\n')[0]}`);
} finally {
  if (tok) {
    const left = (await rest(tok, `tasks?select=id&title=like.${encodeURIComponent('S3B-*')}`)).json ?? [];
    await purge(tok, [...new Set([...created, ...left.map((r) => r.id)])]);
  }
  await browser.close();
}

if (saveA11y.length === 0) fail('SAVE-A11Y', '상세를 한 번도 닫아 저장하지 못해 확인 불가');
else if (saveA11y.every((n) => n === 1)) pass('SAVE-A11Y', `(4B-1 이전) 상세의 단추 「상세 닫기」(닫으면 저장)가 웹 접근성 트리에 있음(${saveA11y.length}번 모두)`);
else fail('SAVE-A11Y', `수정 대화상자의 버튼 「저장」 이 웹 접근성 트리(flt-semantics)에 없음 — getByRole('button', {name: '저장'}) 개수 ${JSON.stringify(saveA11y)}, 저장은 Enter 로 대신함 (계약 단계 3 의 8번·criteria 「Flutter 웹 테스트 준비」)`);
if (pageErrors.length) {
  writeFileSync(join(ART, 'sprint-3B-pageerrors.log'), pageErrors.join('\n\n'));
  fail('PE', `페이지 예외 ${pageErrors.length}건 → harness/checks/artifacts/sprint-3B-pageerrors.log`);
} else {
  pass('PE', '전 구간 페이지 예외 0');
}
process.exit(failed ? 1 : 0);
