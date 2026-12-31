// 스프린트 0 웹 검사 (평가자 작성). 4A-1 검수에서 A9 를 정식 재설정 화면 기준으로 갱신했다(계약 4A-1 10.1). 계약 harness/contracts/sprint-0.md 의 A8·A9·A16, A11(f) 실행 중 로그, A14(첫 화면 칸).
// 사용자처럼 조작한다: 첫 화면 칸을 누르고, 입력칸을 클릭한 뒤 키보드로 친다.
// - 재설정 메일을 보내지 않는다 (「재설정 메일 요청」 버튼을 누르지 않는다).
// - 비밀값·토큰을 출력하지 않는다. 서버 확인은 anon 키와 사용자 갱신 토큰만 쓴다.
// - 서버에 닿기 전에 guard.sh 를 부른다.
// 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
import { execFileSync } from 'node:child_process';
import { writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..', '..');
const ART = join(HERE, 'artifacts');
mkdirSync(ART, { recursive: true });

// --- guard ------------------------------------------------------------------
try {
  execFileSync('bash', [join(HERE, 'guard.sh')], { stdio: ['ignore', 'ignore', 'inherit'] });
} catch {
  console.log('FAIL A12 guard.sh 가 중단시킴 — 서버 검사를 하지 않음');
  process.exit(1);
}

// --- 값 읽기 (run-all.sh 가 넘긴 값, 없으면 env.sh 로 직접 읽음. 출력하지 않는다) ------------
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
const APP = process.env.APP_URL ?? 'http://localhost:8080';
const LOAD_LIMIT = Number(process.env.APP_LOAD_LIMIT_MS ?? 60000); // sync-contract.md §2
const STEP_LIMIT = 20000;

let failed = 0;
const pass = (id, msg) => console.log(`PASS ${id} ${msg}`);
const fail = (id, msg) => {
  failed++;
  console.log(`FAIL ${id} ${msg}`);
};

for (const [k, v] of Object.entries(E)) {
  if (!v) {
    fail('A8', `검사 값 ${k} 가 비어 있음 (.env.test 확인 필요)`);
    process.exit(1);
  }
}

// --- 화면 읽기 도우미 ---------------------------------------------------------
// Semantics(label: L, child: Text(v)) 는 웹에서 "L v" 한 덩어리로 나온다. 잎 노드 중 L 로 시작하는 것을 찾는다.
async function status(page, label) {
  return page.evaluate((label) => {
    const nodes = [...document.querySelectorAll('flt-semantics')];
    for (const n of nodes) {
      const t = (n.innerText || '').trim();
      if (t.startsWith(label + ' ') || t.startsWith(label + '\n')) return t.slice(label.length).trim();
    }
    return null;
  }, label);
}

async function waitFor(fn, limit = STEP_LIMIT) {
  const start = Date.now();
  let last;
  while (Date.now() - start < limit) {
    last = await fn();
    if (last.ok) return { ...last, ms: Date.now() - start };
    await new Promise((r) => setTimeout(r, 250));
  }
  return { ...last, ok: false, ms: Date.now() - start };
}

// 입력칸을 클릭하고 키보드로 친다. 칸을 옮길 때 Flutter 가 DOM 입력칸을 새로 만들므로,
// 포커스가 그 칸으로 옮겨진 것을 확인한 뒤 친다 (빨리 치면 앞 글자가 사라진다 — 검사 도구 쪽 타이밍).
async function typeInto(page, label, text) {
  const input = page.getByLabel(label, { exact: true });
  await input.click();
  const focused = await waitFor(async () => ({
    ok: (await page.evaluate(() => document.activeElement?.getAttribute('aria-label'))) === label,
  }), 5000);
  if (!focused.ok) throw new Error(`입력칸 "${label}" 에 포커스가 가지 않음`);
  await page.waitForTimeout(200);
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  if (text) await page.keyboard.type(text, { delay: 20 });
  const got = await input.inputValue();
  if (got !== text) throw new Error(`입력칸 "${label}" 값이 친 글과 다름 (길이 ${got.length}/${text.length})`);
}

const button = (page, name) => page.getByRole('button', { name, exact: true });

async function shot(page, name) {
  const p = join(ART, `sprint-0-${name}.png`);
  await page.screenshot({ path: p }).catch(() => {});
  return `harness/checks/artifacts/sprint-0-${name}.png`;
}

async function storedSession(page) {
  return page.evaluate(() => {
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (!/auth-token$/.test(k)) continue;
      let v = localStorage.getItem(k);
      for (let d = 0; d < 3 && typeof v === 'string'; d++) {
        try {
          v = JSON.parse(v);
        } catch {
          break;
        }
      }
      if (v && typeof v === 'object') {
        const s = v.currentSession ?? v;
        return { key: k, refresh: s.refresh_token ?? null, access: s.access_token ?? null };
      }
      return { key: k, refresh: null, access: null };
    }
    return null;
  });
}

const consoleLines = [];
const pageErrors = [];
const pageErrorStacks = [];
function watch(page, tag) {
  page.on('console', (m) => consoleLines.push(`[${tag}] ${m.type()}: ${m.text()}`));
  page.on('pageerror', (e) => {
    pageErrors.push(`[${tag}] ${String(e.message).split('\n')[0]}`);
    // 원인 추적용 전체 스택 (1T 검수에서 추가). artifacts 에 남긴다. 판정은 맨 아래 PE 줄.
    pageErrorStacks.push(`[${tag}] ${new Date().toISOString()} ${page.url().split('?')[0]}\n${String(e.stack ?? e.message)}`);
  });
}

// 1T 부터 연결 값이 있는 앱의 `/` 는 로그인/받은편지함이고 0단계 확인 화면 모음은 `/dev` 다 (계약 1T 「회귀 확인」 1).
const DEV_HOME = APP + '/dev';

async function openAuthFromHome(page) {
  await openFlutter(page, DEV_HOME, { limitMs: LOAD_LIMIT });
  const tile = page.getByRole('button', { name: /Supabase 로그인·재설정/ });
  await tile.waitFor({ timeout: STEP_LIMIT });
  await tile.click();
  await page.getByLabel('이메일', { exact: true }).waitFor({ timeout: STEP_LIMIT });
}

const browser = await chromium.launch();
const secrets = [];
try {
  // ======================= A14 첫 화면 칸 + A8 로그인·로그아웃 ===================
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await ctx.newPage();
  watch(page, 'main');
  const t0 = Date.now();
  await openFlutter(page, DEV_HOME, { limitMs: LOAD_LIMIT });
  // 5C 에서 옮김: 알림 확인용 화면은 계약 5C 에서 지웠다(실제 알림이 대신한다). 나머지 넷은 그대로 있어야 하고, 지운 칸은 없어야 한다.
  const tiles = ['한글 입력', 'drift 저장', '포그라운드 서비스', 'Supabase 로그인·재설정'];
  const tileRes = await waitFor(async () => {
    const missing = [];
    for (const t of tiles) {
      if ((await page.getByRole('button', { name: new RegExp('^' + t) }).count()) === 0) missing.push(t);
    }
    return { ok: missing.length === 0, missing };
  });
  const gone = await page.getByRole('button', { name: /^알림·정확한 알람/ }).count();
  if (tileRes.ok && gone !== 0) fail('A14', `5C 에서 지운 알림 확인 칸이 남아 있음 ${gone}`);
  else if (tileRes.ok) pass('A14', `첫 화면에 확인 칸 4개(기존 3 + Supabase) 있음, 지운 알림 칸 없음 (${Date.now() - t0}ms)`);
  else fail('A14', `첫 화면 칸 없음: ${tileRes.missing.join(', ')} → ${await shot(page, 'a14-home')}`);

  // 4A-1 검수에서 갱신: A8 이 예외로 끝나도 A9 (가)(나) 는 따로 판정한다(예외는 A8 FAIL 로 적고 이어 간다).
  let signed = { ok: false };
  let a9d = { ok: false, toList: '-', toLogin: '-', newPw: '-', guide: '-' };
  let a9dPath = '(A8 예외로 못 엶)';
  try {
  await page.getByRole('button', { name: /^Supabase 로그인·재설정/ }).click();
  await page.getByLabel('이메일', { exact: true }).waitFor({ timeout: STEP_LIMIT });

  // A8 실패: 틀린 비밀번호
  await typeInto(page, '이메일', E.email);
  await typeInto(page, '비밀번호', E.password + '-wrong-x');
  await button(page, '로그인').click();
  const wrong = await waitFor(async () => {
    const err = await status(page, '인증 오류');
    const cur = await status(page, '현재 사용자 이메일');
    return { ok: !!err && err !== '(오류 없음)', err, cur };
  });
  const wrongOk = wrong.ok && wrong.cur === '(로그인 안 됨)';
  const wrongErrName = wrong.err ? (wrong.err.length > 60 ? wrong.err.slice(0, 60) + '…' : wrong.err) : 'null';

  // A8 정상: 맞는 비밀번호
  await typeInto(page, '비밀번호', E.password);
  await button(page, '로그인').click();
  signed = await waitFor(async () => {
    const cur = await status(page, '현재 사용자 이메일');
    return { ok: cur === E.email, cur };
  });
  const errAfterLogin = await status(page, '인증 오류');
  const s1 = await storedSession(page);
  if (s1?.refresh) secrets.push(s1.refresh);
  if (s1?.access) secrets.push(s1.access);

  // A9 (d): 일반 로그인 세션이 저장소에 남은 상태에서 /reset-password (코드 없음)
  // 4A-1 검수에서 갱신(계약 4A-1 10.1·A14 (다)): `/reset-password` 는 정식 재설정 화면이다. 재설정 이벤트 없이 일반 세션만 있으면
  // 새 비밀번호 칸이 없고 안내와 「목록으로」만 있다(「로그인으로」가 보이면 실패, 4A-1 N2). 세션은 위 A8 의 /dev 로그인으로 만든다.
  await openFlutter(page, APP + '/reset-password', { limitMs: LOAD_LIMIT });
  a9d = await waitFor(async () => {
    const toList = await button(page, '목록으로').count();
    const toLogin = await button(page, '로그인으로').count();
    const newPw = await page.getByLabel('새 비밀번호', { exact: true }).count();
    const guide = await page.getByText('비밀번호는 재설정 메일의 링크로만 바꿀 수 있습니다.', { exact: false }).count();
    return { ok: signed.ok && toList === 1 && toLogin === 0 && newPw === 0 && guide >= 1, toList, toLogin, newPw, guide };
  });
  a9dPath = new URL(page.url()).pathname;

  // A8 로그아웃 + A16 준비: 로그아웃 직전 저장소의 갱신 토큰 (출력하지 않음)
  // 4A-1 검수 2회차: 정식 재설정 화면에는 「로그아웃」이 없다(1회차 개편 때 빠뜨림). /dev 확인 화면으로 돌아가 같은 세션이 보이는지 본 뒤 거기서 로그아웃한다.
  await openFlutter(page, DEV_HOME, { limitMs: LOAD_LIMIT });
  await page.getByRole('button', { name: /^Supabase 로그인·재설정/ }).click();
  const back = await waitFor(async () => {
    const cur = await status(page, '현재 사용자 이메일');
    return { ok: cur === E.email, cur };
  });
  if (!back.ok) signed = { ...signed, ok: false };
  const s2 = await storedSession(page);
  if (s2?.refresh) secrets.push(s2.refresh);
  if (s2?.access) secrets.push(s2.access);
  await button(page, '로그아웃').click();
  const out = await waitFor(async () => {
    const cur = await status(page, '현재 사용자 이메일');
    return { ok: cur === '(로그인 안 됨)', cur };
  });
  const s3 = await storedSession(page);
  const errAfterLogout = await status(page, '인증 오류');

  if (wrongOk && signed.ok && out.ok) {
    pass(
      'A8',
      `틀린 비밀번호 → 오류 표시·로그인 안 됨 (오류 "${wrongErrName}"), 검사용 계정 로그인 → 이메일 표시 (${signed.ms}ms), 로그아웃 → 사라짐 (${out.ms}ms)`,
    );
  } else {
    fail(
      'A8',
      `틀린비번 ok=${wrongOk} 로그인 ok=${signed.ok} 로그아웃 ok=${out.ok} (로그인 뒤 오류칸 "${(errAfterLogin ?? '').slice(0, 60)}", 로그아웃 뒤 오류칸 "${(errAfterLogout ?? '').slice(0, 60)}") → ${await shot(page, 'a8')}`,
    );
  }

  // A16: 로그아웃 뒤 그 갱신 토큰으로 갱신 → 거절되어야 함
  if (!s2?.refresh) {
    fail('A16', `로그아웃 직전 저장소에서 갱신 토큰을 찾지 못함 (키 ${s2 ? '있음' : '없음'}) — 확인 불가`);
  } else {
    const res = await fetch(`${E.url.replace(/\/$/, '')}/auth/v1/token?grant_type=refresh_token`, {
      method: 'POST',
      headers: { apikey: E.anon, 'Content-Type': 'application/json' },
      body: JSON.stringify({ refresh_token: s2.refresh }),
    });
    let code = '';
    try {
      const j = await res.json();
      code = j.error_code ?? j.code ?? j.error ?? '';
      if (j.refresh_token) secrets.push(j.refresh_token);
      if (j.access_token) secrets.push(j.access_token);
    } catch {}
    const storageCleared = !s3 || !s3.refresh;
    if (res.status >= 400 && res.status < 500 && storageCleared) {
      pass('A16', `로그아웃 뒤 이전 갱신 토큰으로 갱신 → HTTP ${res.status} ${code}, 브라우저 저장소의 세션도 지워짐`);
    } else {
      fail('A16', `로그아웃 뒤 이전 갱신 토큰으로 갱신 → HTTP ${res.status} ${code} (저장소 세션 지워짐=${storageCleared}) — 00 §6 갱신 토큰 폐기 아님`);
    }
  }
  } catch (e) {
    fail('A8', `검사 중 예외: ${String(e.message).split('\n')[0]} → ${await shot(page, 'a8')}`);
  }
  await ctx.close();

  // ======================= A9 /reset-password (로그아웃 상태) =====================
  const ctx2 = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const p2 = await ctx2.newPage();
  watch(p2, 'reset');
  const r0 = await p2.goto(APP + '/reset-password');
  const httpOk = r0 && r0.status() < 400;
  await openFlutter(p2, APP + '/reset-password', { limitMs: LOAD_LIMIT });
  // 4A-1 검수에서 갱신(계약 4A-1 10.1·A14 (가)(나)): 0단계 확인 화면(「재설정용 세션 상태」·「돌아올 주소」) 대신 정식 재설정 화면.
  // 세션이 없으면 안내와 「로그인으로」(「목록으로」·새 비밀번호 칸 없음). 돌아올 주소는 화면에 그리지 않으므로
  // 재설정 요청 본문의 redirect_to 로 sprint-4A-1.mjs A13 이 확인한다.
  const a9a = await waitFor(async () => {
    const toLogin = await button(p2, '로그인으로').count();
    const toList = await button(p2, '목록으로').count();
    const newPw = await p2.getByLabel('새 비밀번호', { exact: true }).count();
    const guide = await p2.getByText('재설정 링크가 없거나 올바르지 않습니다.', { exact: false }).count();
    const err = await status(p2, '로그인 오류');
    return { ok: toLogin === 1 && toList === 0 && newPw === 0 && guide >= 1 && err === null, toLogin, toList, newPw, guide, err };
  });
  const a9aPath = new URL(p2.url()).pathname;

  const errBefore = pageErrors.length;
  await openFlutter(p2, APP + '/reset-password?code=invalid-code-for-test', { limitMs: LOAD_LIMIT });
  const a9b = await waitFor(async () => {
    const toLogin = await button(p2, '로그인으로').count();
    const newPw = await p2.getByLabel('새 비밀번호', { exact: true }).count();
    // 6A-1 검수에서 갱신(보안 검토 L8, 사람 지시): 링크·서버의 오류 글은 화면에 나오지 않고 고정 안내 한 줄만 나온다.
    const err = await status(p2, '로그인 오류');
    const guide = await p2.getByText('재설정 링크가 없거나 올바르지 않습니다.', { exact: false }).count();
    const expired = await p2.getByText('링크가 만료되었거나 이미 사용되었습니다.', { exact: false }).count();
    return { ok: toLogin === 1 && newPw === 0 && err === null && guide + expired === 1, toLogin, newPw, err, guide, expired };
  });
  // 죽지 않았는지: 화면이 계속 입력에 반응한다 (「로그인으로」 → 첫 화면의 「이메일로 로그인」)
  await p2.waitForTimeout(1500);
  let alive = false;
  try {
    await button(p2, '로그인으로').click();
    const r = await waitFor(async () => ({ ok: (await button(p2, '이메일로 로그인').count()) === 1 }), 8000);
    alive = r.ok;
  } catch {
    alive = false;
  }
  const newPageErrors = pageErrors.slice(errBefore);
  const shownAll = await p2.evaluate(() => document.body.innerText);
  const codeShown = shownAll.includes('invalid-code-for-test');
  const a9bErr = a9b.err ? (a9b.err.length > 70 ? a9b.err.slice(0, 70) + '…' : a9b.err) : 'null';

  const a9Problems = [];
  if (!httpOk) a9Problems.push(`HTTP ${r0?.status()}`);
  if (!a9a.ok) a9Problems.push(`코드 없음: 로그인으로 ${a9a.toLogin}, 목록으로 ${a9a.toList}, 새 비밀번호 칸 ${a9a.newPw}, 안내 ${a9a.guide}, 오류="${a9a.err}"`);
  if (a9aPath !== '/reset-password') a9Problems.push(`주소가 ${a9aPath}`);
  if (!a9b.ok) a9Problems.push(`틀린 code: 로그인으로 ${a9b.toLogin}, 새 비밀번호 칸 ${a9b.newPw}, 고정 안내 ${a9b.guide}+${a9b.expired}, 오류="${a9bErr}"`);
  if (!alive) a9Problems.push('틀린 code 뒤 화면이 입력에 반응하지 않음');
  if (newPageErrors.length) a9Problems.push(`페이지 예외 ${newPageErrors.length}건 (${newPageErrors[0].slice(0, 120)}; 스택 artifacts/sprint-0-web-pageerrors.log)`);
  if (codeShown) a9Problems.push('화면에 code 값이 그려짐');
  if (!a9d.ok) a9Problems.push(`로그인 세션 남은 상태(A8 로그인 ${signed.ok ? '됨' : '안 됨 — 확인 불가'}): 목록으로 ${a9d.toList}, 로그인으로 ${a9d.toLogin}, 새 비밀번호 칸 ${a9d.newPw}, 안내 ${a9d.guide}`);
  if (a9dPath !== '/reset-password') a9Problems.push(`로그인 세션 남은 상태 주소가 ${a9dPath}`);
  if (a9Problems.length === 0) {
    pass(
      'A9',
      `/reset-password(정식 화면): 세션 없음 → 안내·「로그인으로」, 새 비밀번호 칸 없음, 오류 없음 / ?code=틀림: 「로그인으로」+고정 안내 한 줄(오류 글 없음), 「로그인으로」→첫 화면(앱 계속 반응) / 일반 세션 남은 상태: 안내·「목록으로」, 새 비밀번호 칸·「로그인으로」 없음`,
    );
  } else {
    fail('A9', `${a9Problems.join('; ')} → ${await shot(p2, 'a9')}`);
  }
  await shot(p2, 'a9-wrong-code');
  await ctx2.close();
} catch (e) {
  fail('A8', `검사 중 예외: ${String(e.message).split('\n')[0]}`);
} finally {
  await browser.close();
}

// ======================= A11 (f) 실행 중 로그에 토큰·코드가 찍히지 않는다 ===========
const leaked = consoleLines.filter((l) => secrets.some((s) => s && l.includes(s)) || /invalid-code-for-test/.test(l));
const redact = (l) => secrets.reduce((acc, s) => (s ? acc.split(s).join('[가림]') : acc), l);
writeFileSync(join(ART, 'sprint-0-web-console.log'), consoleLines.map(redact).join('\n') + '\n\n# pageerror\n' + pageErrors.join('\n') + '\n');
writeFileSync(join(ART, 'sprint-0-web-pageerrors.log'), pageErrorStacks.map(redact).join('\n\n') + '\n');
// 검사 전체에서 페이지 예외가 1건이라도 나면 실패다 (criteria.md §1 회귀 기준, Q35. 스프린트 2 검수에서 판정으로 바꿈).
if (pageErrors.length === 0) pass('PE', '페이지 예외 0건 (검사 전체)');
else fail('PE', `페이지 예외 ${pageErrors.length}건 (검사 전체; 첫 줄: ${redact(pageErrors[0]).slice(0, 120)}) → harness/checks/artifacts/sprint-0-web-pageerrors.log`);
if (secrets.length === 0) fail('A11f', '토큰을 하나도 얻지 못해 로그 검사를 할 수 없음 — 확인 불가');
else if (leaked.length === 0) pass('A11f', `웹 콘솔 ${consoleLines.length}줄에 토큰·code 값 없음 (artifacts/sprint-0-web-console.log, 토큰은 가림 처리)`);
else fail('A11f', `웹 콘솔에 토큰 또는 code 값 ${leaked.length}줄 → harness/checks/artifacts/sprint-0-web-console.log (가림 처리됨)`);

process.exit(failed ? 1 : 0);
