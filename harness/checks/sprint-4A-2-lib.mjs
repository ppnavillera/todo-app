// 스프린트 4A-2 웹 검사 도우미 (평가자 작성). 내보내기만 있고 단독 실행하면 아무것도 하지 않고 0 으로 끝난다
// (run-all.sh 가 sprint-* 를 모두 실행하므로, 계약 sprint-4A-2.md 5장 「도우미 파일은 단독 실행 때 아무것도 바꾸지 않는다」).
// 서버 확인은 anon 키 + 사용자 토큰만 쓴다. service role 키를 쓰지 않는다. 계정 값·토큰·비밀번호는 출력하지 않는다.

import { execFileSync } from 'node:child_process';
import { mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

export const HERE = dirname(fileURLToPath(import.meta.url));
export const ROOT = join(HERE, '..', '..');
export const ART = join(HERE, 'artifacts');

export function guardOrExit() {
  mkdirSync(ART, { recursive: true });
  try {
    execFileSync('bash', [join(HERE, 'guard.sh')], { stdio: ['ignore', 'ignore', 'inherit'] });
  } catch {
    console.log('FAIL A0 guard.sh 가 중단시킴 — 서버 검사를 하지 않음');
    process.exit(1);
  }
}
function envFrom(file, key) {
  return execFileSync('bash', ['-c', '. "$1"; env_value "$2" "$3"', '_', join(HERE, 'env.sh'), file, key], { encoding: 'utf8' });
}
export function loadEnv() {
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
  return E;
}

export const APP_URL = process.env.APP_URL ?? 'http://localhost:8080';
export const LOAD_LIMIT = Number(process.env.APP_LOAD_LIMIT_MS ?? 60000);
export const STEP_LIMIT = 20000;
export const SYNC_WAIT = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000) + Number(process.env.SYNC_PULL_LIMIT_MS ?? 5000) + 5000;
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
export const first = (e) => String(e?.message ?? e).split('\n')[0];

export async function until(fn, limit = STEP_LIMIT, step = 150) {
  const t0 = Date.now();
  let last;
  for (;;) {
    last = await fn().catch(() => null);
    if (last) return { ok: true, ms: Date.now() - t0, value: last };
    if (Date.now() - t0 >= limit) return { ok: false, ms: Date.now() - t0, value: last };
    await sleep(step);
  }
}

// ---- REST ------------------------------------------------------------------------------------------
export function makeRest(E) {
  async function authPost(path, body) {
    const res = await fetch(`${E.url}/auth/v1/${path}`, { method: 'POST', headers: { apikey: E.anon, 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
    const text = await res.text();
    let json = null;
    try { json = text ? JSON.parse(text) : null; } catch { /* JSON 아님 */ }
    return { status: res.status, json, text };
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
    if (!r.ok) throw new Error(`${table} 넣기 HTTP ${r.status} ${r.text.slice(0, 160)}`);
    return Array.isArray(row) ? r.json : r.json[0];
  };
  const patch = async (token, table, filter, row) => {
    const r = await rest(token, `${table}?${filter}`, { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: JSON.stringify(row) });
    if (!r.ok) throw new Error(`${table} 고치기 HTTP ${r.status} ${r.text.slice(0, 160)}`);
    return r.json;
  };
  const rpc = (token, fn, args) => rest(token, `rpc/${fn}`, { method: 'POST', body: JSON.stringify(args) });
  async function signup(tag) {
    const email = `harness-s4a2-${Date.now()}-${tag}@example.com`;
    const password = `S4a2!${Math.random().toString(36).slice(2)}${Date.now() % 100000}`;
    const r = await authPost('signup', { email, password });
    if (r.status === 429) throw new Error('가입 429 — 환경 확인 불가(인증 횟수 제한)');
    if (r.status !== 200 || !r.json?.access_token) throw new Error(`가입 HTTP ${r.status}`);
    return { email, password, token: r.json.access_token, userId: r.json.user?.id };
  }
  async function userToken(email, password) {
    const r = await authPost('token?grant_type=password', { email, password });
    if (r.status !== 200) throw new Error(`사용자 토큰 로그인 실패 HTTP ${r.status}`);
    return { token: r.json.access_token, userId: r.json.user?.id };
  }
  return { authPost, rest, ins, patch, rpc, signup, userToken };
}

// ---- 날짜 (기기 날짜 = 이 컴퓨터의 날짜, 계약 5장 Q92) -------------------------------------------------------
const pad = (n) => String(n).padStart(2, '0');
export function dayOf(offset, hh = 0, mm = 0) {
  const d = new Date();
  d.setHours(0, 0, 0, 0);
  d.setDate(d.getDate() + offset);
  d.setHours(hh, mm, 0, 0);
  return d;
}
export const localTs = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}:00`;
export const md = (d) => `${d.getMonth() + 1}월 ${d.getDate()}일`;
export const WEEK = ['일', '월', '화', '수', '목', '금', '토'];

// ---- 화면 ------------------------------------------------------------------------------------------
export const btn = (p, name) => p.getByRole('button', { name, exact: true });
export const SEL = {
  emailStart: (p) => btn(p, '이메일로 로그인'),
  email: (p) => p.getByRole('group', { name: '로그인 이메일', exact: true }).getByRole('textbox'),
  next: (p) => btn(p, '다음'),
  password: (p) => p.getByRole('group', { name: '로그인 비밀번호', exact: true }).getByRole('textbox'),
  loginButton: (p) => btn(p, '로그인 버튼'),
  listLoaded: (p) => p.getByText('목록 불러옴', { exact: true }),
  quickAddOpen: (p) => btn(p, '빠른 추가 열기'),
  quickAdd: (p) => p.getByRole('group', { name: '빠른 추가', exact: true }),
  newItemInput: (p) => p.getByRole('textbox', { name: '새 할 일 제목', exact: true }),
  addButton: (p) => btn(p, '할 일 추가'),
  menuOpen: (p) => btn(p, '메뉴 열기'),
  menu: (p) => p.getByRole('group', { name: '메뉴', exact: true }),
  row: (p, name) => btn(p, `메뉴 ${name}`),
  menuAdd: (p) => btn(p, '추가'),
  nameInput: (p) => p.getByRole('textbox', { name: '이름', exact: true }),
};

export async function typeIntoAny(page, locator, text) {
  await locator.click();
  const r = await until(async () => (await page.evaluate(() => document.activeElement?.tagName)) === 'INPUT', 5000, 100);
  if (!r.ok) throw new Error('입력칸에 포커스가 가지 않음');
  await sleep(400);
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  if (text) await page.keyboard.type(text, { delay: 15 });
  const got = await locator.inputValue();
  if (got !== text) throw new Error(`입력칸 값이 친 글과 다름 (길이 ${got.length}/${text.length})`);
}
export async function login(page, email, password, openFlutter) {
  await openFlutter(page, APP_URL, { limitMs: LOAD_LIMIT });
  await SEL.emailStart(page).waitFor({ timeout: LOAD_LIMIT });
  await SEL.emailStart(page).click();
  await typeIntoAny(page, SEL.email(page), email);
  await SEL.next(page).click();
  await SEL.password(page).waitFor({ timeout: STEP_LIMIT });
  await typeIntoAny(page, SEL.password(page), password);
  await SEL.loginButton(page).click();
  await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
}
export async function openLoggedIn(page, openFlutter, path = '') {
  await openFlutter(page, APP_URL + path, { limitMs: LOAD_LIMIT });
  await SEL.listLoaded(page).waitFor({ state: 'attached', timeout: LOAD_LIMIT });
}
// 6A-1 검수에서 더함(계약 sprint-6A.md 12장): 1T 의 `{제목} 삭제` 단추가 없어졌다. 행에 마우스를 올리면 나오는 `{제목} 바로 삭제` 를 누른다.
// 확정(R4)은 유지 시간(UNDO_MS)이 지난 뒤다: 서버를 보는 쪽은 그만큼 뒤부터 잰다.
export const UNDO_MS = 3000;
export async function hoverRow(page, title) {
  const row = btn(page, `${title} 열기`).first();
  await row.waitFor({ timeout: STEP_LIMIT });
  await row.scrollIntoViewIfNeeded().catch(() => {});
  const b = await row.boundingBox();
  if (!b) throw new Error(`행 「${title}」 의 자리를 못 잡음`);
  await page.mouse.move(5, 5);
  await page.mouse.move(b.x + 60, b.y + b.height / 2, { steps: 3 });
}
export async function deleteRow(page, title) {
  await hoverRow(page, title);
  const d = btn(page, `${title} 바로 삭제`).first();
  await d.waitFor({ timeout: 5000 });
  await d.click({ timeout: 5000 });
}
// 보이는 flt-semantics 노드의 (역할, 이름/글자, 상자). 위에서 아래 순.
export async function nodes(page) {
  return page.evaluate(() => {
    const out = [];
    for (const n of document.querySelectorAll('flt-semantics')) {
      const r = n.getBoundingClientRect();
      if (!r.width || !r.height) continue;
      const own = [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim();
      const label = n.getAttribute('aria-label') || '';
      out.push({ role: n.getAttribute('role') || '', label, text: own, all: (n.innerText || '').trim().slice(0, 120), x: Math.round(r.x), y: Math.round(r.y), w: Math.round(r.width), h: Math.round(r.height),
        selected: n.getAttribute('aria-selected'), checked: n.getAttribute('aria-checked'), disabled: n.getAttribute('aria-disabled'), current: n.getAttribute('aria-current') });
    }
    return out;
  });
}
export async function menuRows(page) {
  return (await nodes(page)).filter((n) => n.role === 'button' && n.all.startsWith('메뉴 ')).map((n) => ({ name: n.all.slice(3).split('\n')[0], ...n }));
}
export async function openMenuRow(page, name) {
  if ((await SEL.menuOpen(page).count()) > 0 && (await SEL.row(page, name).count()) === 0) {
    await SEL.menuOpen(page).click();
    await sleep(700);
  }
  await SEL.row(page, name).first().click();
  await sleep(1200);
}
