// 동기화 인수 검사 S1~S5 (브라우저 두 개) — 템플릿. harness/sync-contract.md §1.1 의 대표 흐름만 다룬다.
//
// 앱 코드 한 벌이므로 Flutter 웹을 독립 브라우저 컨텍스트로 띄워 "기기 A/B"를 흉내 낸다.
// 충돌·확정 시점·오프라인 편집은 여기서 다루지 않는다 (sync-contract.md §1.2, §1.3).
//
// 사용법: 평가자가 sync-acceptance.mjs 로 복사하고 SELECTORS 와 동작 함수를 앱에 맞게 채운다.
//         라벨 문구는 spec 원본 문구와 앱의 Semantics 라벨을 확인해서 넣는다. 아래 라벨은 자리표시다.
// 실행:   harness/checks/run-all.sh 가 부른다 (guard·연결 확인 후 SUPABASE_*·TEST_* 를 넘긴다).
//         앱은 먼저 ./init.sh --test 로 띄운다.
// 필요:   Playwright (harness/checks/package.json). run-all.sh 가 PLAYWRIGHT_BROWSERS_PATH=0 을 넘긴다.
// 출력:   시나리오 하나당 한 줄 "PASS <id> ..." / "FAIL <id> ...". 하나라도 FAIL 이면 종료 코드 1.

import { writeFileSync } from 'node:fs';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';

const APP_URL = process.env.APP_URL ?? 'http://localhost:8080';
// 제한값의 근거는 sync-contract.md §2. 명세 값이 아니라 검사의 제한값이다.
const SIGNAL_LIMIT = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000);
const PULL_LIMIT = Number(process.env.SYNC_PULL_LIMIT_MS ?? 5000);
const LOAD_LIMIT = Number(process.env.APP_LOAD_LIMIT_MS ?? 60000);
const ARTIFACTS = new URL('./artifacts/', import.meta.url).pathname;

// ---- 앱에 맞게 채울 부분 -------------------------------------------------
const SELECTORS = {
  email: (p) => p.getByLabel('TODO 이메일 라벨'),
  password: (p) => p.getByLabel('TODO 비밀번호 라벨'),
  loginButton: (p) => p.getByRole('button', { name: 'TODO 로그인 버튼' }),
  newItemInput: (p) => p.getByLabel('TODO 새 할 일 입력'),
  addButton: (p) => p.getByRole('button', { name: 'TODO 추가 버튼' }),
  item: (p, text) => p.getByText(text, { exact: true }),
  deleteButtonFor: (p, text) => p.getByRole('button', { name: `TODO ${text} 삭제` }),
};

async function login(page, email, password) {
  page.setDefaultTimeout(LOAD_LIMIT);
  await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
  await SELECTORS.email(page).fill(email);
  await SELECTORS.password(page).fill(password);
  await SELECTORS.loginButton(page).click();
}

async function addItem(page, text) {
  await SELECTORS.newItemInput(page).fill(text);
  await SELECTORS.addButton(page).click();
}

// 1T: 버튼이 바로 R4 를 보낸다. 6단계부터는 안내가 사라질 때까지 기다리는 줄을 더하고,
//     S2 의 시간은 그 뒤부터 잰다 (sync-contract.md §2).
async function deleteAndConfirm(page, text) {
  await SELECTORS.deleteButtonFor(page, text).click();
}

// 사용자 토큰으로 서버 행을 직접 읽는다. service role 키를 쓰지 않는다.
async function restTitles(email, password, title) {
  const { SUPABASE_URL: url, SUPABASE_ANON_KEY: key } = process.env;
  const auth = await fetch(`${url}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: key, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  if (!auth.ok) throw new Error(`로그인 실패 HTTP ${auth.status}`);
  const { access_token: token } = await auth.json();
  const res = await fetch(`${url}/rest/v1/tasks?select=title&title=eq.${encodeURIComponent(title)}`, {
    headers: { apikey: key, Authorization: `Bearer ${token}` },
  });
  if (!res.ok) throw new Error(`조회 실패 HTTP ${res.status}`);
  return res.json();
}
// -------------------------------------------------------------------------

let failed = false;
async function check(id, desc, fn, pageForShot) {
  const started = Date.now();
  try {
    await fn();
    console.log(`PASS ${id} ${desc} (${Date.now() - started}ms)`);
  } catch (e) {
    failed = true;
    const shot = `${ARTIFACTS}sync-${id}.png`;
    if (pageForShot) await pageForShot.screenshot({ path: shot }).catch(() => {});
    console.log(`FAIL ${id} ${desc} → ${shot} (${String(e.message).split('\n')[0]})`);
  }
}

// 없음을 확인할 때만 제한값까지 기다린다 (sync-contract.md §2).
async function assertStaysAbsent(page, text, ms) {
  await page.waitForTimeout(ms);
  if (await SELECTORS.item(page, text).count()) throw new Error(`"${text}" 가 보이면 안 되는데 보임`);
}

// 페이지 예외는 검사 전체에서 1건이라도 나면 실패다 (criteria.md §1 회귀 기준). 새 페이지를 만들면 반드시 watch 를 건다.
const pageErrors = [];
function watch(page, tag) {
  page.on('pageerror', (e) => pageErrors.push(`[${tag}] ${new Date().toISOString()} ${page.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
  return page;
}

const browser = await chromium.launch();
const ctxA = await browser.newContext(); // 기기 A
const ctxB = await browser.newContext(); // 기기 B (같은 계정)
const ctxC = await browser.newContext(); // 다른 계정
const a = watch(await ctxA.newPage(), 'A');
const b = watch(await ctxB.newPage(), 'B');
const c = watch(await ctxC.newPage(), 'C');
const stamp = Date.now();
const { TEST_EMAIL, TEST_PASSWORD, TEST_EMAIL_2, TEST_PASSWORD_2 } = process.env;

try {
  await login(a, TEST_EMAIL, TEST_PASSWORD);
  await login(b, TEST_EMAIL, TEST_PASSWORD);

  const t1 = `sync-add-${stamp}`;
  await check('S1', 'A 에서 추가 → B 에 나타남 (신호 경로)', async () => {
    await addItem(a, t1);
    await SELECTORS.item(b, t1).waitFor({ timeout: SIGNAL_LIMIT });
  }, b);

  await check('S2', 'B 에서 삭제 확정 → A 에서 사라짐 (신호 경로)', async () => {
    await deleteAndConfirm(b, t1);
    await SELECTORS.item(a, t1).waitFor({ state: 'detached', timeout: SIGNAL_LIMIT });
  }, a);

  const t2 = `sync-reconnect-${stamp}`;
  await check('S3', 'B 연결 끊고 A 에서 추가 → 끊긴 동안 안 보임 → 복구 뒤 나타남', async () => {
    await ctxB.setOffline(true);
    await addItem(a, t2);
    // 나타나면 끊기가 듣지 않은 것이다. 이 검사는 무효이므로 FAIL 로 친다.
    await assertStaysAbsent(b, t2, SIGNAL_LIMIT);
    await ctxB.setOffline(false);
    await SELECTORS.item(b, t2).waitFor({ timeout: PULL_LIMIT });
  }, b);

  await check('S4', '다른 계정 화면과 REST 모두에 A 의 데이터가 없음 (00 §3)', async () => {
    await login(c, TEST_EMAIL_2, TEST_PASSWORD_2);
    await assertStaysAbsent(c, t2, SIGNAL_LIMIT);
    const rows = await restTitles(TEST_EMAIL_2, TEST_PASSWORD_2, t2);
    if (rows.length !== 0) throw new Error(`다른 계정 토큰으로 ${rows.length}행이 읽힘`);
    const own = await restTitles(TEST_EMAIL, TEST_PASSWORD, t2);
    if (own.length !== 1) throw new Error(`본인 토큰으로 ${own.length}행. 위 0행 결과를 믿을 수 없음`);
  }, c);

  await check('S5', '새로고침 후 유지 + 새 컨텍스트에서도 보임 (서버 저장 확인)', async () => {
    await a.reload();
    await SELECTORS.item(a, t2).waitFor({ timeout: PULL_LIMIT });
    const ctxD = await browser.newContext();
    const d = watch(await ctxD.newPage(), 'D');
    await login(d, TEST_EMAIL, TEST_PASSWORD);
    await SELECTORS.item(d, t2).waitFor({ timeout: PULL_LIMIT });
    await ctxD.close();
  }, a);

  // 정리: 검사 데이터 지우기
  await deleteAndConfirm(a, t2).catch(() => {});
} finally {
  await browser.close();
}

writeFileSync(`${ARTIFACTS}sync-pageerrors.log`, pageErrors.join('\n\n') + '\n');
if (pageErrors.length === 0) {
  console.log('PASS PE 페이지 예외 0건 (검사 전체)');
} else {
  failed = true;
  console.log(`FAIL PE 페이지 예외 ${pageErrors.length}건 (검사 전체) → ${ARTIFACTS}sync-pageerrors.log`);
}

process.exit(failed ? 1 : 0);
