// 스프린트 4B-2 웹 E2E 검사 (평가자 작성). 계약 harness/contracts/sprint-4B-2.md 4장의 자동 기준 가운데 웹 화면·REST 로 판정하는 것.
//
// 기본 실행(run-all.sh): 새 계정 없이 TEST_EMAIL 로 한 할 일을 REST 로 만들어 ⋮(하위·부모·더 보기 줄)·「더 보기」 안쪽 시트 열고 닫기,
//   「+」 와 빠른 추가 「#」 단추 있음만 보고 지운다(새 행을 만들지 않는다). A4 도.
// SPRINT4B2_FULL=1: 계약 5장의 새 계정 ①·②(한 번에 최대 2개, V8)로 A8~A33 의 웹 줄과 6장 원본 비교용 화면.
//   SPRINT4B2_ONLY=1,2 처럼 주면 그 계정 묶음만 돈다. SPRINT4B2_PFX 로 로그·화면 이름 앞부분을 바꾼다.
// - 서버 확인은 anon 키 + 사용자 토큰만. service role 키를 쓰지 않는다. 계정 값·토큰·비밀번호는 출력·저장하지 않는다(5장).
// - 입력 칸은 클릭 뒤 포커스가 INPUT/TEXTAREA 로 간 것을 확인하고 키보드로 친다(`fill` 은 Flutter 컨트롤러에 반영되지 않는다).
// - 새 행의 ID 는 앱이 보내는 `POST /rest/v1/tasks` 요청 본문에서 읽는다(열자마자 정리돼 서버에 없는 행도 묘비로 확인하려고).
//   `rpc/purge_tasks` 요청 수도 센다(A12: 기존 할 일에서 0).
// 출력: 기준 하나당 `PASS|FAIL|INFO <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.

import { writeFileSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';

const { sleep, until, first, btn, SEL, nodes, dayOf, localTs, ART, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { rest, ins, patch, rpc } = R;
const FULL = process.env.SPRINT4B2_FULL === '1';
const ONLY = (process.env.SPRINT4B2_ONLY ?? '1,2').split(',');
const PFX = process.env.SPRINT4B2_PFX ?? 'sprint-4B-2';
const LIMIT_TEXT = '죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 999개의 할 일을 추가하세요.';
const DEPTH_TEXT = '하위 할일은 더 이상 추가할 수 없습니다.';
const ARCHIVED_TEXT = '보관된 목록의 작업은 편집할 수 없습니다.';

let failed = 0;
const pageErrors = [];
const log = [];
const pass = (id, msg) => { console.log(`PASS ${id} ${msg}`); log.push(`PASS ${id} ${msg}`); };
const fail = (id, msg) => { failed++; console.log(`FAIL ${id} ${msg}`); log.push(`FAIL ${id} ${msg}`); };
const info = (id, msg) => { console.log(`INFO ${id} ${msg}`); log.push(`INFO ${id} ${msg}`); };
process.on('unhandledRejection', (e) => fail('A4', `처리되지 않은 거절: ${first(e)}`));
async function shot(page, name) {
  await page.screenshot({ path: join(ART, `${PFX}-${name}.png`) }).catch(() => {});
  return `harness/checks/artifacts/${PFX}-${name}.png`;
}
// 앞 기준이 실패하며 남긴 창(빠른 추가·부모 연결·상세)을 닫고 시작한다(연쇄 실패 막기). 닫은 것은 INFO 로 남긴다.
async function reset(page) {
  for (let k = 0; k < 5; k++) {
    const qa = await page.locator('flt-semantics[aria-label="빠른 추가"]').count().catch(() => 0);
    const pl = await page.locator('flt-semantics[aria-label="부모 연결 화면"]').count().catch(() => 0);
    const dt = await D.detailOpenCount(page).catch(() => 0);
    if (!qa && !pl && !dt) return k;
    await page.keyboard.press('Escape'); await sleep(600);
  }
  return -1;
}
// SPRINT4B2_CHECKS=A17,A18 처럼 주면 그 기준만 돈다(같은 회차 안에서 평가자 스크립트 결함으로 못 본 기준만 다시 잴 때).
const ONLY_CHECKS = process.env.SPRINT4B2_CHECKS ? process.env.SPRINT4B2_CHECKS.split(',') : null;
async function check(id, fn, page) {
  if (ONLY_CHECKS && !ONLY_CHECKS.includes(id)) return;
  if (page) { const k = await reset(page); if (k) console.log(`INFO RESET ${id} 앞에서 남은 창을 Esc ${k}번으로 닫음`); }
  try {
    pass(id, await fn());
  } catch (e) {
    fail(id, `${first(e)}${page ? ' → ' + (await shot(page, 'fail-' + id.toLowerCase().replace(/[^a-z0-9]+/g, '-'))) : ''}`);
  }
}
// 네트워크 기록: 새 행 넣기(POST tasks)와 purge_tasks 요청
const net = { inserts: [], purges: [] };
function track(page, tag) {
  page.on('pageerror', (e) => pageErrors.push(`[${tag}] ${new Date().toISOString()} ${page.url().split('?')[0]}\n${String(e.stack ?? e.message)}`));
  page.on('request', (r) => {
    const u = r.url();
    if (!u.startsWith(E.url)) return;
    if (r.method() === 'POST' && /\/rest\/v1\/tasks(\?|$)/.test(u)) {
      try { const b = JSON.parse(r.postData() || 'null'); for (const row of [].concat(b ?? [])) if (row?.id) net.inserts.push({ t: Date.now(), tag, id: row.id, title: row.title, kind: row.kind, list_id: row.list_id, parent_id: row.parent_id ?? null }); } catch { /* 본문 아님 */ }
    }
    if (r.method() === 'POST' && /\/rest\/v1\/rpc\/purge_tasks/.test(u)) {
      try { const b = JSON.parse(r.postData() || 'null'); net.purges.push({ t: Date.now(), tag, ids: b?.p_task_ids ?? [], emptyOnly: b?.p_empty_task_only ?? null }); } catch { net.purges.push({ t: Date.now(), tag, ids: [], emptyOnly: null }); }
    }
  });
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
const mi = (p, name) => p.getByRole('menuitem', { name, exact: true }).first();
const byLabel = (p, label) => p.locator(`flt-semantics[aria-label="${label}"]`);
const detailCount = (p) => D.detailOpenCount(p);
const detailBox = (p) => p.locator('flt-semantics[aria-label="할 일 상세"]').first().boundingBox();
async function visTexts(p) {
  return p.evaluate(() => [...document.querySelectorAll('flt-semantics')].filter((n) => { const r = n.getBoundingClientRect(); return r.width && r.height; })
    .map((n) => ({ label: n.getAttribute('aria-label') || '', all: (n.innerText || '').trim(), role: n.getAttribute('role') || '' })));
}
const hasText = async (p, t) => (await visTexts(p)).some((n) => n.all === t || n.label === t || n.all.split('\n').includes(t));
// 안내(토스트): 이름이 `상세 안내` 인 노드. 부모 연결 화면의 안내는 이름 없이 글자 「상세 안내 …」 로만 있어(1회차 발견, A32) 그 꼴도 따로 센다.
const toastKinds = { labeled: 0, textOnly: 0 };
async function toastNow(p) {
  const r = await p.evaluate(() => {
    const all = [...document.querySelectorAll('flt-semantics')];
    const ns = all.filter((x) => x.getAttribute('aria-label') === '상세 안내').map((n) => (n.innerText || '').trim()).filter(Boolean);
    const t = all.filter((x) => !x.getAttribute('aria-label') && /^상세 안내\s/.test((x.innerText || '').trim()) && ![...x.querySelectorAll('flt-semantics')].some((c) => /^상세 안내\s/.test((c.innerText || '').trim())))
      .map((n) => (n.innerText || '').trim());
    if (!ns.length && !t.length) return null;
    return { labeled: ns.join(' | '), textOnly: t.join(' | ') };
  });
  if (!r) return null;
  if (r.labeled) toastKinds.labeled++;
  if (r.textOnly) toastKinds.textOnly++;
  return [r.labeled, r.textOnly].filter(Boolean).join(' | ');
}
async function waitToast(p, text, limit = 6000) {
  const r = await until(async () => { const t = await toastNow(p); return t && t.includes(text) ? t : null; }, limit, 60);
  return r.ok;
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
async function fieldValue(p, name) {
  const loc = tb(p, name);
  await loc.click();
  await focusInput(p);
  await sleep(200);
  return loc.inputValue().catch(() => null);
}
// 지금 포커스가 있는 입력 요소의 접근성 이름(INPUT 자신의 aria-label, 없으면 가장 가까운 이름 있는 flt-semantics)
async function activeName(p) {
  return p.evaluate(() => {
    let n = document.activeElement;
    if (!n || !['INPUT', 'TEXTAREA'].includes(n.tagName)) return n ? `(${n.tagName})` : null;
    if (n.getAttribute('aria-label')) return n.getAttribute('aria-label');
    while (n && n !== document.body) { if (n.tagName === 'FLT-SEMANTICS' && n.getAttribute('aria-label')) return n.getAttribute('aria-label'); n = n.parentElement; }
    return '(이름 없음)';
  });
}
// 「업무」는 태그 이름과 목록 이름이 같다(A18 표). 태그 줄이 메뉴에서 먼저 오므로 목록 「업무」는 마지막 줄을 누른다.
async function goList(p, name) {
  const menuVisible = (await SEL.row(p, name).count()) > 0;
  if (!menuVisible && (await SEL.menuOpen(p).count()) > 0) { await SEL.menuOpen(p).click(); await sleep(700); }
  await (name === '업무' ? SEL.row(p, name).last() : SEL.row(p, name).first()).click();
  await sleep(1300);
}
// 태그 보기: 메뉴의 「태그」 줄은 펼침/접힘 토글이다. 이미 펼쳐져 있으면(앞 기준이 펼침) 다시 누르면 접혀 태그 줄이 사라진다
// (2회차: 1회차·생성자 실행의 A18 「태그 보기 이동」 20초 시간 초과 원인). 태그 줄이 안 보일 때만 「태그」 를 누른다.
async function goTag(p, name) {
  if ((await SEL.row(p, '태그').count()) === 0 && (await SEL.menuOpen(p).count()) > 0) { await SEL.menuOpen(p).click(); await sleep(700); }
  if ((await SEL.row(p, name).count()) === 0) { await SEL.row(p, '태그').first().click(); await sleep(700); }
  await goList(p, name);
}
async function openMoreSheet(p) {
  await btn(p, '상세 더보기').click();
  const r = await until(async () => (await mi(p, '더 보기').count()) > 0, 5000, 80);
  if (!r.ok) throw new Error('⋮ 시트에 「더 보기」 없음');
  await sleep(350);
}
async function menuOrder(p) {
  return p.getByRole('menuitem').evaluateAll((ns) => ns.map((n) => { const r = n.getBoundingClientRect(); return { l: n.getAttribute('aria-label') || (n.innerText || '').trim(), y: r.y, x: r.x, w: r.width }; })
    .filter((x) => x.w > 0).sort((a, b) => a.y - b.y || a.x - b.x).map((x) => x.l));
}
async function openInner(p) {
  await openMoreSheet(p);
  await mi(p, '더 보기').click();
  const r = await until(async () => (await mi(p, '저장 후 추가').count()) > 0, 5000, 80);
  if (!r.ok) throw new Error('「더 보기」 안쪽 시트에 「저장 후 추가」 없음');
  await sleep(350);
}
// 「저장 후 새로 만들기」: ⋮ → 더 보기 → 저장 후 추가. 새 상세가 열리고 제목 칸이 비고 포커스가 가기를 기다린다. 반환 {id, focus, ms}
async function saveAndNew(p, { expectNew = true } = {}) {
  const n0 = net.inserts.length;
  await openInner(p);
  const t0 = Date.now();
  await mi(p, '저장 후 추가').click();
  if (!expectNew) return { t0 };
  const ready = await until(async () => {
    if ((await detailCount(p)) !== 1) return null;
    const nm = await activeName(p);
    const v = await tb(p, '상세 제목').inputValue().catch(() => null);
    return nm === '상세 제목' && v === '' ? nm : null;
  }, 8000, 60);
  const ins = await until(async () => net.inserts.length > n0 ? net.inserts[net.inserts.length - 1] : null, SYNC_WAIT, 100);
  return { id: ins.value?.id ?? null, row: ins.value, focus: ready.ok, ms: ready.ms, t0 };
}
async function escape(p, n = 1) { for (let i = 0; i < n; i++) { await p.keyboard.press('Escape'); await sleep(550); } }
async function dragDetail(p, toY) {
  const b = await detailBox(p);
  if (!b) throw new Error('끌 상세가 없음');
  const x = b.x + b.width / 2, fromY = b.y + 12;
  await p.mouse.move(x, fromY); await p.mouse.down();
  for (let k = 1; k <= 14; k++) { await p.mouse.move(x, fromY + ((toY - fromY) * k) / 14); await sleep(16); }
  await p.mouse.up(); await sleep(800);
}
// 닫는 길: 'back'(← 상세 닫기) · 'esc' · 'scrim'(가림막, 폭 <1200) · 'drag'(폭 <600 시트를 아래로 끌기)
async function closeBy(p, way) {
  const vp = p.viewportSize();
  if (way === 'back') await btn(p, '상세 닫기').click();
  else if (way === 'esc') await p.keyboard.press('Escape');
  else if (way === 'scrim') await p.mouse.click(8, 8);
  else if (way === 'drag') {
    for (let k = 0; k < 3 && (await detailCount(p)); k++) await dragDetail(p, vp.height - 4);
  }
  const r = await until(async () => (await detailCount(p)) === 0, 6000, 80);
  if (!r.ok) throw new Error(`${way} 로 상세가 닫히지 않음`);
  await sleep(300);
}
async function settings(token) { return (await rest(token, 'user_settings?select=id,data,version')).json[0]; }
async function setVisible(token) {
  const st = await settings(token);
  await patch(token, 'user_settings', `id=eq.${st.id}`, { data: { ...st.data, smartListVisibility: { all: 'show', today: 'show', tomorrow: 'show', week: 'show' } } });
}
const taskById = async (t, id, sel = '*') => (await rest(t, `tasks?select=${sel}&id=eq.${id}`)).json?.[0];
const taskBy = async (t, title, sel = '*') => (await rest(t, `tasks?select=${sel}&title=eq.${encodeURIComponent(title)}`)).json?.[0];
const tombstone = async (t, id) => ((await rest(t, `deletions?select=row_id,table_name&table_name=eq.tasks&row_id=eq.${id}`)).json ?? []).length;
const openCount = async (t, listId) => ((await rest(t, `tasks?select=id&list_id=eq.${listId}&status=eq.open&deleted_at=is.null`)).json ?? []).length;
const untitledIn = async (t, listId) => ((await rest(t, `tasks?select=id,title,content,deleted_at&list_id=eq.${listId}&title=eq.`)).json ?? []);
async function waitSrv(fn, limit = SYNC_WAIT) { return until(fn, limit, 300); }
// 새 행이 정리됐다: (대기열이 빌 만큼 기다린 뒤 다시 조회 — V17) 서버 tasks 에 없음 + deletions 묘비 있음
async function purgedOnServer(t, id) {
  const r = await waitSrv(async () => !(await taskById(t, id, 'id')) && (await tombstone(t, id)) > 0);
  if (!r.ok) return { ok: false, row: await taskById(t, id, 'id,title,content,deleted_at'), tomb: await tombstone(t, id) };
  await sleep(4000);
  const again = await taskById(t, id, 'id');
  return { ok: !again && (await tombstone(t, id)) > 0, ms: r.ms, row: again };
}
const pol = readFileSync(join(L.ROOT, 'app/lib/core/rules/policies/policies.dart'), 'utf8');
// 화면 사각형 안에서 가장 진한(밝기 합이 가장 작은) 픽셀
async function darkest(p, box) {
  const buf = await p.screenshot({ clip: box });
  return p.evaluate(async ({ b64 }) => {
    const img = new Image(); img.src = 'data:image/png;base64,' + b64; await img.decode();
    const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
    const x = c.getContext('2d'); x.drawImage(img, 0, 0); const d = x.getImageData(0, 0, c.width, c.height).data;
    let best = null, bs = 1e9;
    for (let i = 0; i < d.length; i += 4) { const s = d[i] + d[i + 1] + d[i + 2]; if (s < bs) { bs = s; best = [d[i], d[i + 1], d[i + 2]]; } }
    return best;
  }, { b64: buf.toString('base64') });
}
async function signup(tag) {
  const email = `harness-s4b2-${Date.now()}-${tag}@example.com`;
  const password = `S4b2!${Math.random().toString(36).slice(2)}${Date.now() % 100000}`;
  const r = await R.authPost('signup', { email, password });
  if (r.status === 429) throw new Error('가입 429 — 환경 확인 불가(인증 횟수 제한)');
  if (r.status !== 200 || !r.json?.access_token) throw new Error(`가입 HTTP ${r.status}`);
  return { email, password, token: r.json.access_token };
}
// 빠른 추가
const qaOpen = (p) => btn(p, '빠른 추가 열기');
const qaField = (p) => tb(p, '새 할 일 제목');
const qaGroup = (p) => byLabel(p, '빠른 추가');
async function openQuickAdd(p) {
  if (!(await qaGroup(p).count())) { await qaOpen(p).click(); }
  const r = await until(async () => (await qaGroup(p).count()) > 0, 5000, 80);
  if (!r.ok) throw new Error('빠른 추가가 열리지 않음');
  await sleep(500);
}
async function closeQuickAdd(p, way = 'esc') {
  if (way === 'esc') await p.keyboard.press('Escape'); else await p.mouse.click(8, 8);
  const r = await until(async () => (await qaGroup(p).count()) === 0, 5000, 80);
  if (!r.ok) throw new Error('빠른 추가가 닫히지 않음');
  await sleep(300);
}
async function qaValue(p) { await qaField(p).click(); await focusInput(p); await sleep(150); return qaField(p).inputValue().catch(() => null); }
// 빠른 추가로 하나 저장하고 그 넣기 요청 행을 돌려준다
async function qaSubmit(p, text, { delay = 15 } = {}) {
  const n0 = net.inserts.length;
  const v = await typeField(p, qaField(p), text, { delay });
  if (v !== text) throw new Error(`빠른 추가 칸 값 「${v}」 ≠ 「${text}」`);
  await p.keyboard.press('Enter');
  const r = await until(async () => net.inserts.length > n0 ? net.inserts[net.inserts.length - 1] : null, SYNC_WAIT, 80);
  if (!r.ok) throw new Error(`「${text}」 저장 요청이 안 나감`);
  return r.value;
}

// ---------------------------------------------------------------------------------------------------
// 하위 할 일 창의 두 길 (spec §5.5, Q248·Q228. 2026-12-28·29 사람 결정으로 옛 기대 「저장하면 하위 상세로 들어감」을 바꿨다)
// Enter: 창이 열린 채 칸이 비고 커서가 그 칸에 남는다. 칸을 다시 누르지 않고 본다(누르면 잃은 커서가 가려진다).
// cursor: false 는 커서를 보지 않는다: A13·A33 은 정리·오프라인을 보는 기준이라 커서 결함(A27 이 봄)에 가려지지 않게 한다.
async function subEnterStays(p, { cursor = true } = {}) {
  const r = await until(async () => (await qaGroup(p).count()) > 0 && (!cursor || (await activeName(p)) === '새 할 일 제목') && (await qaField(p).inputValue().catch(() => null)) === '', 3000, 60);
  await sleep(700);
  const st = { open: await qaGroup(p).count(), focus: await activeName(p), value: await qaField(p).inputValue().catch(() => null) };
  if (!r.ok || !st.open || (cursor && st.focus !== '새 할 일 제목') || st.value !== '') throw new Error(`Enter 뒤 하위 창: 열림 ${st.open}, 커서 「${st.focus}」, 칸 「${st.value}」 (열린 채 빈 칸에 커서여야)`);
}
// 보내기 단추: 하나 만들고 창이 닫히며, 있던 상세에 남고 새 하위로 넘어가지 않고, 어느 글 칸에도 커서가 없다.
// 커서 없는 칸의 글은 DOM 에서 빈 값으로 읽혀, 남았는지는 새 하위의 줄 「하위 … 열기」(부모 상세에만 있다)로 본다. 제목은 부른 쪽이 나중에 칸을 눌러 읽는다.
async function subSendButton(p, text) {
  const n0 = net.inserts.length;
  const v = await typeField(p, qaField(p), text);
  if (v !== text) throw new Error(`빠른 추가 칸 값 「${v}」 ≠ 「${text}」`);
  await btn(p, '할 일 추가').click();
  const closed = await until(async () => (await qaGroup(p).count()) === 0, 5000, 60);
  const r = await until(async () => net.inserts.length > n0 ? net.inserts[net.inserts.length - 1] : null, SYNC_WAIT, 80);
  const seen = [];
  for (let i = 0; i < 6; i++) { seen.push([await activeName(p), await btn(p, `하위 ${text} 열기`).count()]); await sleep(200); }
  const n = new Set(net.inserts.slice(n0).map((x) => x.id)).size;
  const stay = seen.slice(1).every(([, c]) => c === 1);
  const noCursor = seen.every(([a]) => a === null || /^\((?!이름 없음)/.test(a));
  const row = await btn(p, `하위 ${text} 열기`).count();
  if (!closed.ok || !r.ok || n !== 1 || !stay || !noCursor || row !== 1 || (await detailCount(p)) !== 1) throw new Error(`단추 뒤: 창 닫힘 ${closed.ok}, 넣기 ${n}번, 커서·하위 줄 수 ${JSON.stringify(seen)}(커서 없음·줄 1이어야), 「하위 ${text} 열기」 ${row}, 상세 ${await detailCount(p)}`);
  return r.value;
}

// 기본 실행: 새 계정 없이 TEST_EMAIL 로 ⋮·더 보기 안쪽 시트 열고 닫기, 「+」·「#」 단추 있음 (새 행 0)
async function basic() {
  const { token } = await R.userToken(E.email, E.password);
  const inb = (await rest(token, 'lists?select=id&is_inbox=eq.true')).json[0];
  const title = `s4b2basic${Date.now() % 100000}`;
  const t = await ins(token, 'tasks', { title, list_id: inb.id, sort_order: -990 });
  const { ctx, p } = await newPage('basic');
  try {
    await check('A23-basic', async () => {
      await L.login(p, E.email, E.password, openFlutter);
      await D.openDetailByRow(p, title);
      await openMoreSheet(p);
      const order = await menuOrder(p);
      await mi(p, '더 보기').click();
      const inner = await until(async () => (await mi(p, '저장 후 추가').count()) > 0, 5000, 80);
      const kinds = await menuOrder(p);
      await p.keyboard.press('Escape'); await sleep(700);
      const stillDetail = await detailCount(p);
      const innerGone = (await mi(p, '저장 후 추가').count()) === 0;
      await D.closeDetail(p);
      const n0 = net.inserts.length;
      await openQuickAdd(p);
      const hash = await btn(p, '빠른 추가 태그').count();
      await closeQuickAdd(p);
// 6A-1 검수에서 갱신(계약 6A A8·A9, 캡처 6-17): 「상단 고정」 다음에 「계획 취소」·「삭제」.
// 4B-3 검수에서 갱신(계약 10.1, 캡처 19): ⋮ 에 「첨부」 줄이 「노트로 변환」과 「태그」 사이에 더해졌다. 노트에도 있다(attachmentAllowedOnNotes, [임시, Q129]).
      const want = ['상단 고정', '계획 취소', '삭제', '하위 할일 추가', '부모 작업 연결', '노트로 변환', '첨부', '태그', '더 보기'];
      if (JSON.stringify(order) !== JSON.stringify(want) || !inner.ok || JSON.stringify(kinds) !== '["저장 후 추가"]' || stillDetail !== 1 || !innerGone || !hash || net.inserts.length !== n0)
        throw new Error(`⋮ ${order.join('·')}, 안쪽 ${kinds.join('·')}, Esc 뒤 상세 ${stillDetail}·안쪽 사라짐 ${innerGone}, 「#」 ${hash}, 새 넣기 ${net.inserts.length - n0}`);
      return `TEST_EMAIL: ⋮ = ${order.join('·')} → 더 보기 → 안쪽 「저장 후 추가」 한 줄 → Esc → 안쪽만 닫힘·상세 남음 → 닫기, 빠른 추가 「빠른 추가 태그」 있음, 새 행 0`;
    }, p);
  } finally {
    await rpc(token, 'purge_tasks', { p_task_ids: [t.id], p_skip_trash: true });
    await ctx.close();
  }
}

// ---------------------------------------------------------------------------------------------------
// 계정 ①
async function account1() {
  const acc = await signup('a1');
  const t = acc.token;
  await setVisible(t);
  const inb = (await rest(t, 'lists?select=id&is_inbox=eq.true')).json[0];
  const mkList = (name, so, extra = {}) => ins(t, 'lists', { name, sort_order: so, ...extra });
  const per = await mkList('Personal', 1);
  const g = await ins(t, 'list_groups', { name: 'Project', sort_order: 2 });
  const work = await mkList('Work', 3, { group_id: g.id });
  const biz = await mkList('업무', 4);
  const edge = await mkList('Edge', 5);
  const memo = await mkList('Memo', 6);
  const keepL = await mkList('보호', 7);
  // 무료 계정은 보관 아닌 목록이 9개까지다(서버 T: max_lists). Old 는 보호에, Race 는 Off 에 합쳤다.
  const dep = await mkList('Depth', 10);
  const off = await mkList('Off', 11);
  const arc = await mkList('S4B2 보관', 12);
  const colorOf = (n) => (pol.match(new RegExp(`'${n}':\\s*'(#[0-9A-Fa-f]{6,8})'`)) ?? [])[1];
  await patch(t, 'lists', `id=eq.${work.id}`, { color: colorOf('빨강') ?? null });
  await patch(t, 'lists', `id=eq.${per.id}`, { color: colorOf('파랑') ?? null });
  const T = (title, list, extra = {}) => ins(t, 'tasks', { title, list_id: list.id, ...extra });
  const gro = await T('Groceries', inb, { priority: 5, start_local: localTs(dayOf(0)), is_all_day: true, content: 'milk, eggs', sort_order: 3 });
  await T('Return book', inb, { start_local: localTs(dayOf(1)), is_all_day: true, sort_order: 2 });
  const wko = await T('Workout', inb, { tags: ['home'], sort_order: 1 });
  const wr = await T('Write report', work, { priority: 3, start_local: localTs(dayOf(0)), is_all_day: true, sort_order: 1 });
  await T('Research', work, { parent_id: wr.id, sort_order: 2 });
  const trip = await T('Trip prep', per, { kind: 'checklist', tags: ['important'], progress: 33, sort_order: 1 });
  await ins(t, 'checklist_items', [{ task_id: trip.id, title: 'Charger', sort_order: 1, is_checked: false }, { task_id: trip.id, title: 'Passport', sort_order: 2, is_checked: true }, { task_id: trip.id, title: 'Cash', sort_order: 3, is_checked: false }]);
  const mtg = await T('Meeting notes', per, { kind: 'note', content: 'agenda 1\nagenda 2', sort_order: 2 });
  for (const [n, so] of [['important', 1], ['home', 2], ['work', 3], ['업무', 4]]) await ins(t, 'tags', { name: n, sort_order: so }).catch(() => {});
  // 깊이·부모 연결
  const chain = async (names) => { let parent = null; const out = []; for (const [i, n] of names.entries()) { const r = await T(n, dep, { parent_id: parent, sort_order: 10 + out.length + i }); out.push(r); parent = r.id; } return out; };
  const Ls = await chain(['L1', 'L2', 'L3', 'L4', 'L5']);
  const Ms = await chain(['M1', 'M2', 'M3', 'M4']);
  const Ds = await chain(['D1', 'D2', 'D3', 'Deep']);
  const pcand = await T('P-cand', biz, { sort_order: 1, start_local: localTs(dayOf(1)), is_all_day: true });
  const pcand2 = await T('P-cand2', biz, { sort_order: 2 });
  const self = await T('Self', dep, { sort_order: 40 });
  const selfChild = await T('Self-child', dep, { parent_id: self.id, sort_order: 41 });
  const selfLeaf = await T('Self-leaf', dep, { sort_order: 42 });
  const rx = await T('Rx', dep, { sort_order: 43 });
  const doneT = await T('DoneCand', dep, { sort_order: 44 });
  await rpc(t, 'set_task_status', { p_task_id: doneT.id, p_expected_version: doneT.version, p_new_status: 'completed', p_completed_at: new Date().toISOString() });
  const trashT = await T('TrashCand', dep, { sort_order: 45 });
  await patch(t, 'tasks', `id=eq.${trashT.id}`, { deleted_at: new Date().toISOString() });
  const noteCand = await T('NoteCand', dep, { kind: 'note', sort_order: 46 });
  const arcT = await T('ArcCand', arc, { sort_order: 1 });
  const stackP = await T('StackP', inb, { sort_order: 0.5 });
  // 기존 할 일 보호(A12)
  const K = {};
  for (const [k, title, content, so] of [['b1', '지울 글 1', '본문 1', 1], ['b2', '지울 글 2', '본문 2', 2], ['b3', '지울 글 3', '본문 3', 3], ['b4', '지울 글 4', '본문 4', 4], ['b5', '지울 글 5', '본문 5', 5],
    ['b6', '지울 글 6', '본문 6', 6], ['b7', '지울 글 7', '본문 7', 7], ['b8', '지울 글 8', '본문 8', 8], ['b9', '지울 글 9', '본문 9', 9]]) K[k] = await T(title, keepL, { content, sort_order: so });
  K.titleOnly = await T('TitleOnly', keepL, { sort_order: 20 });
  const anchor = await T('KeepAnchor', keepL, { sort_order: 30 }); // 아무도 고치지 않는 행: ⑤ 의 출발점·⑥ 의 갈아 끼울 대상
  K.contentOnly = await T('', keepL, { content: 'ContentOnly 본문', sort_order: 21 });
  K.hasItems = await T('HasItems', keepL, { kind: 'checklist', content: '', sort_order: 22 });
  await ins(t, 'checklist_items', [{ task_id: K.hasItems.id, title: 'hi1', sort_order: 1, is_checked: false }]);
  K.hasChild = await T('HasChild', keepL, { sort_order: 23 });
  await T('HasChild-kid', keepL, { parent_id: K.hasChild.id, sort_order: 24 });
  K.emptyOld = await T('', keepL, { content: '', start_local: localTs(dayOf(2)), is_all_day: true, sort_order: 1 });
  const edgeSrc = await T('EdgeSrc', edge, { sort_order: 1 });
  const memoSrc = await T('MemoSrc', memo, { sort_order: 1 });
  const raceSrc = await T('RaceSrc', off, { sort_order: 9 });
  const offSrc = await T('OffSrc', off, { sort_order: 1 });
  const offParent = await T('OffParent', off, { sort_order: 2 });
  const offLink = await T('OffLink', off, { sort_order: 3 });
  const keepIds = [...Object.values(K).map((x) => x.id)];

  // ---- 로그인 상태 만들기 ----------------------------------------------------------------------------
  const { ctx: c0, p: login } = await newPage('a1-login');
  await L.login(login, acc.email, acc.password, openFlutter);
  await sleep(1500);
  const state = await c0.storageState();
  await c0.close();

  // ---- 6장 원본 비교 화면 (411×840 ×2.625) + A21 안내 글 색 ------------------------------------------------
  if (!ONLY_CHECKS || ONLY_CHECKS.includes('SHOT')) {
    const { ctx: cs, p: s } = await newPage('a1-shot', { w: 411, h: 840, dpr: 2.625, state });
    try {
      await L.openLoggedIn(s, openFlutter);
      await goList(s, '기본함');
      await until(async () => (await D.rowLocator(s, 'Groceries').count()) > 0, SYNC_WAIT);
      await sleep(1500);
      await openQuickAdd(s); await sleep(900); await shot(s, 'shot-10-quickadd-empty');
      await check('A21', async () => {  // page 인자를 넘기지 않는다: 열어 둔 빠른 추가를 reset 이 닫지 않게
        const f = await qaField(s).boundingBox();
        const box = { x: f.x + 8, y: f.y + 4, width: Math.min(200, f.width * 0.7), height: Math.max(8, f.height - 8) };
        const ours = await darkest(s, box);
        const want = [209, 209, 209];
        const d = Math.max(...ours.map((v, i) => Math.abs(v - want[i])));
        const lits = readFileSync(join(L.ROOT, 'app/lib/features/quick_add/quick_add.dart'), 'utf8').split('\n').map((l, i) => [i + 1, l.split('//')[0]]).filter(([, l]) => /Color\(0x[0-9A-Fa-f]{8}\)/.test(l)).map(([i, l]) => `quick_add.dart:${i} ${l.trim()}`);
        const lit = lits.length > 0;
        writeFileSync(join(ART, `${PFX}-hint-color.log`), JSON.stringify({ box, ours, want, d, lits }) + '\n');
        if (d > 10 || lit) throw new Error(`안내 글 가장 진한 픽셀 ${ours} (원본 209,209,209 과 채널 차 ${d}), quick_add.dart 의 Color(0x…) 리터럴 ${lits.join(' ; ') || '없음'} (계약 A21: 리터럴이 없다)`);
        return `411×840×2.625 기본함 빠른 추가 빈 칸: 안내 글 가장 진한 픽셀 (${ours}) — 원본 (209,209,209) 과 채널 차 ${d} ≤ 10, quickAddHintColor 상수 사용 → artifacts/${PFX}-hint-color.log`;
      });
      await s.keyboard.type('New task', { delay: 20 }); await sleep(700); await shot(s, 'shot-11-quickadd-title');
      await s.keyboard.press('ControlOrMeta+A'); await s.keyboard.press('Backspace');
      await closeQuickAdd(s, 'scrim');
      await goList(s, '오늘'); await sleep(1200); await shot(s, 'shot-04-today');
      await goList(s, 'Project'); await sleep(1200);
      await D.rowLocator(s, 'Write report').click(); await sleep(1400); await shot(s, 'shot-14-detail-subtask');
      await dragDetail(s, 60); await sleep(800); await shot(s, 'shot-14b-detail-subtask-full');
      await escape(s); if (await detailCount(s)) await escape(s);
      await goList(s, '기본함'); await sleep(1000);
      await D.rowLocator(s, 'Groceries').click(); await sleep(1400);
      await openMoreSheet(s); await sleep(500); await shot(s, 'shot-19-detail-more');
      await mi(s, '더 보기').click(); await sleep(1100); await shot(s, 'shot-19b-detail-more-inner');
      await escape(s);
      await openMoreSheet(s); await mi(s, '부모 작업 연결').click(); await sleep(1500); await shot(s, 'shot-22-parent-search');
      await escape(s); if (await detailCount(s)) await escape(s);
    } catch (e) {
      info('SHOT', `화면 찍기 중단: ${first(e)} → ${await shot(s, 'shot-error')}`);
    }
    await cs.close();
    info('SHOT', `artifacts/${PFX}-shot-{10,11,04,14,14b,19,19b,22}*.png`);
  }

  const { ctx, p } = await newPage('a1', { state, h: 900 });
  await L.openLoggedIn(p, openFlutter);
  await until(async () => (await D.rowLocator(p, 'Groceries').count()) > 0, SYNC_WAIT);
  await sleep(1000);
  // 두 번째 브라우저(기본함 목록을 계속 본다)
  const { ctx: c2, p: q } = await newPage('a1-second', { state, h: 900 });
  await L.openLoggedIn(q, openFlutter);
  const untitledRows = async (page) => page.getByRole('button', { name: '제목 없음 열기', exact: true }).count();

  // ---- A23 ⋮ 메뉴 줄 순서·노트·체크리스트 / A24 안쪽 시트 --------------------------------------------------------
  await check('A23', async () => {
    const out = [];
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'Groceries');
    await openMoreSheet(p);
    const o1 = await menuOrder(p);
    await escape(p);
    await D.closeDetail(p);
    await goList(p, 'Personal');
    await D.openDetailByRow(p, 'Trip prep');
    await openMoreSheet(p); const o2 = await menuOrder(p); await escape(p); await D.closeDetail(p);
    await D.openDetailByRow(p, 'Meeting notes');
    await openMoreSheet(p); const o3 = await menuOrder(p); await escape(p); await D.closeDetail(p);
// 6A-1 검수에서 갱신(계약 6A A8·A9, 캡처 6-17): 「상단 고정」 다음에 「계획 취소」·「삭제」.
// 4B-3 검수에서 갱신(계약 10.1, 캡처 19): ⋮ 에 「첨부」 줄이 「노트로 변환」과 「태그」 사이에 더해졌다. 노트에도 있다(attachmentAllowedOnNotes, [임시, Q129]).
    const w1 = ['상단 고정', '계획 취소', '삭제', '하위 할일 추가', '부모 작업 연결', '노트로 변환', '첨부', '태그', '더 보기'];
    const w2 = ['상단 고정', '계획 취소', '삭제', '하위 할일 추가', '부모 작업 연결', '첨부', '태그', '더 보기'];
    const okNote = !o3.includes('하위 할일 추가') && !o3.includes('부모 작업 연결') && o3.includes('더 보기') && o3.includes('작업으로 변환') && o3.includes('첨부');
    out.push(`할 일 ⋮ = ${o1.join('·')}`, `체크리스트 ⋮ = ${o2.join('·')}`, `노트 ⋮ = ${o3.join('·')}`);
    if (JSON.stringify(o1) !== JSON.stringify(w1) || JSON.stringify(o2) !== JSON.stringify(w2) || !okNote) throw new Error(out.join(' / '));
    // 보관 목록의 할 일: 연 채 목록을 보관(REST) → 「하위 할일 추가」·「부모 작업 연결」 → 편집 막기 토스트
    await goList(p, 'S4B2 보관');
    await D.openDetailByRow(p, 'ArcCand');
    await patch(t, 'lists', `id=eq.${arc.id}`, { is_closed: true });
    await until(async () => (await SEL.row(p, 'S4B2 보관').count()) === 0, SYNC_WAIT);
    await sleep(1200);
    await openMoreSheet(p); await mi(p, '하위 할일 추가').click();
    const ta = await waitToast(p, ARCHIVED_TEXT, 4000);
    const qaOpened = await qaGroup(p).count();
    await sleep(2200);
    await openMoreSheet(p); await mi(p, '부모 작업 연결').click();
    const tb2 = await waitToast(p, ARCHIVED_TEXT, 4000);
    const scr = await byLabel(p, '부모 연결 화면').count();
    await D.closeDetail(p).catch(() => {});
    out.push(`보관 목록 할 일: 하위 할일 추가 → 토스트 ${ta}·빠른 추가 ${qaOpened}, 부모 작업 연결 → 토스트 ${tb2}·화면 ${scr}`);
    if (!ta || qaOpened || !tb2 || scr) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);

  await check('A24', async () => {
    const out = [];
    for (const [w, h] of [[500, 900], [900, 900], [1400, 900]]) {
      const { ctx: cw, p: r } = await newPage(`a24-${w}`, { w, h, state });
      try {
        await L.openLoggedIn(r, openFlutter);
        await goList(r, 'Project');
        await D.openDetailByRow(r, 'Write report');
        const under0 = await r.getByRole('button', { name: '하위 할일 추가', exact: true }).count();
        const res = [];
        for (const way of ['✕', 'esc', 'scrim']) {
          await openMoreSheet(r);
          await mi(r, '더 보기').click();
          await until(async () => (await mi(r, '저장 후 추가').count()) > 0, 5000, 80);
          await sleep(500);
          const items = await menuOrder(r);
          const root = await byLabel(r, '더 보기 메뉴').count();
          const xbtn = await btn(r, '더 보기 닫기').count();
          const under = await r.getByRole('button', { name: '하위 할일 추가', exact: true }).count();
          const oldSheet = await mi(r, '노트로 변환').count();
          if (way === '✕') await btn(r, '더 보기 닫기').click();
          else if (way === 'esc') await r.keyboard.press('Escape');
          else await r.mouse.click(Math.round(w / 2), 20);
          await sleep(900);
          const gone = (await mi(r, '저장 후 추가').count()) === 0;
          const det = await detailCount(r);
          const v = await fieldValue(r, '상세 제목');
          res.push(`${way}: 줄 [${items.join('·')}]·루트 ${root}·✕ ${xbtn}·⋮ 시트 줄 남음 ${oldSheet}·아래 상세 「하위 할일 추가」 ${under}/${under0} → 닫힘 ${gone}·상세 ${det}(${v})`);
          if (JSON.stringify(items) !== '["저장 후 추가"]' || root !== 1 || xbtn !== 1 || oldSheet || under || !gone || det !== 1 || v !== 'Write report') throw new Error(`${w}: ${res.join(' / ')}`);
        }
        await shot(r, `a24-${w}`);
        out.push(`${w}: ${res.join(' / ')}`);
      } finally { await cw.close(); }
    }
    return out.join(' || ');
  }, p);

  // ---- A8 Esc 단계 표: 태그 입력 칸·더 보기 안쪽 + 4B-1 줄 ----------------------------------------------------
  await check('A8', async () => {
    const out = [];
    for (const [w, h] of [[1280, 900], [900, 900], [500, 900]]) {
      const { ctx: cw, p: r } = await newPage(`a8-${w}`, { w, h, state });
      try {
        await L.openLoggedIn(r, openFlutter);
        await goList(r, '기본함');
        await D.openDetailByRow(r, 'Groceries');
        const res = [];
        const cases = [
          ['태그 입력 칸', async () => { await btn(r, '태그 입력').click(); }, async () => r.getByRole('textbox', { name: '태그', exact: true }).count()],
          ['더 보기 안쪽', async () => { await openMoreSheet(r); await mi(r, '더 보기').click(); }, async () => mi(r, '저장 후 추가').count()],
          ['우선순위 팝업', async () => btnRx(r, /^우선순위/).click(), async () => mi(r, '우선순위 중간').count()],
          ['⋮ 시트', async () => openMoreSheet(r), async () => mi(r, '더 보기').count()],
          ['이동 시트', async () => btnRx(r, /^목록 이동/).click(), async () => btn(r, '이동 닫기').count()],
          ['부모 연결 화면', async () => { await openMoreSheet(r); await mi(r, '부모 작업 연결').click(); }, async () => byLabel(r, '부모 연결 화면').count()],
        ];
        for (const [nm, open, present] of cases) {
          await open(); await sleep(1000);
          const was = await present();
          await r.keyboard.press('Escape'); await sleep(900);
          const after = await present(); const det = await detailCount(r);
          res.push(`${nm}: 열림 ${was > 0} → Esc 뒤 ${after > 0 ? '남음' : '닫힘'}·상세 ${det}`);
          if (!was || after || det !== 1) throw new Error(`${w}: ${res.join(' / ')}`);
        }
        await r.keyboard.press('Escape');
        const closed = await until(async () => (await detailCount(r)) === 0, 4000);
        res.push(`마지막 Esc → 상세 ${closed.ok ? '닫힘' : '남음'}`);
        if (!closed.ok) throw new Error(`${w}: ${res.join(' / ')}`);
        out.push(`${w}: ${res.join(' / ')}`);
      } finally { await cw.close(); }
    }
    return out.join(' || ');
  }, p);

  // ---- A9 저장 후 새로 만들기 -------------------------------------------------------------------------------
  const a9ids = [];
  await check('A9', async () => {
    const out = [];
    // (1)(2)(3) 체크리스트 Trip prep → 새 체크리스트, 제목 포커스, 서버 행, 바로 뒤
    await goList(p, 'Personal');
    await D.openDetailByRow(p, 'Trip prep');
    const s1 = await saveAndNew(p);
    if (!s1.id) throw new Error('새 행 넣기 요청 없음');
    a9ids.push(s1.id);
    const srv1 = await waitSrv(async () => { const r = await taskById(t, s1.id, 'title,kind,list_id,parent_id,tags,priority,start_local'); return r ? r : null; });
    const items1 = ((await rest(t, `checklist_items?select=id&task_id=eq.${s1.id}`)).json ?? []).length;
    const addItem = await tb(p, '항목 추가').count();
    out.push(`Trip prep → 새 상세 제목 포커스 ${s1.focus}(${s1.ms}ms), 서버 ${JSON.stringify(srv1.value)}·항목 ${items1}, 화면 「항목 추가」 ${addItem}`);
    await typeField(p, tb(p, '상세 제목'), 'TripNext');
    // 자동 저장은 계속 치면 간격이 늘어난다(§5.2 150·300·…·2500). 서버에 TripNext 가 닿은 뒤 화면 순서를 읽는다.
    const so = await waitSrv(async () => { const r = await taskById(t, s1.id, 'sort_order,title'); return r?.title === 'TripNext' ? r : null; });
    await until(async () => (await D.rowLocator(p, 'TripNext').count()) > 0, 5000);
    const titles = (await D.rowTitles(p)).map((x) => x.title);
    const i0 = titles.indexOf('Trip prep'), i1 = titles.indexOf('TripNext'), i2 = titles.indexOf('Meeting notes');
    const order = so.value ? `${(await taskById(t, trip.id, 'sort_order')).sort_order} < ${so.value.sort_order} < ${(await taskById(t, mtg.id, 'sort_order')).sort_order}` : '?';
    await D.closeDetail(p);
    out.push(`제목 TripNext 뒤 화면 순서 ${titles.join('·')}, 서버 ${order}`);
    const v1 = srv1.value;
    if (!s1.focus || !v1 || v1.title !== '' || v1.kind !== 'checklist' || v1.list_id !== per.id || v1.parent_id || (v1.tags ?? []).length || v1.priority || items1 || !addItem || !(i0 >= 0 && i1 === i0 + 1 && i2 === i1 + 1) || !so.ok) throw new Error(out.join(' / '));
    // 노트 → 노트
    await D.openDetailByRow(p, 'Meeting notes');
    const s2 = await saveAndNew(p);
    const v2 = (await waitSrv(async () => taskById(t, s2.id, 'kind,list_id'))).value;
    await closeBy(p, 'back');
    out.push(`Meeting notes → kind ${v2?.kind}`);
    // 텍스트 Groceries(우선순위 5·날짜) → 텍스트, 우선순위·날짜·태그 물려받지 않음. Workout(태그 home) → 태그 없음
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'Groceries');
    const s3 = await saveAndNew(p);
    const v3 = (await waitSrv(async () => taskById(t, s3.id, 'kind,list_id,priority,start_local,tags,sort_order'))).value;
    await closeBy(p, 'esc');
    await D.openDetailByRow(p, 'Workout');
    const s4 = await saveAndNew(p);
    const v4 = (await waitSrv(async () => taskById(t, s4.id, 'kind,tags'))).value;
    await closeBy(p, 'back');
    out.push(`Groceries → ${JSON.stringify(v3)}, Workout → ${JSON.stringify(v4)}`);
    if (v2?.kind !== 'note' || v2.list_id !== per.id || v3?.kind !== 'text' || v3.list_id !== inb.id || v3.priority || v3.start_local || (v3.tags ?? []).length || v4?.kind !== 'text' || (v4.tags ?? []).length) throw new Error(out.join(' / '));
    // (4) 오늘 보기·전체 보기에서 연 Groceries → list_id = 기본함, 날짜 없음
    for (const view of ['오늘', '전체']) {
      await goList(p, view);
      await D.openDetailByRow(p, 'Groceries');
      const s = await saveAndNew(p);
      const v = (await waitSrv(async () => taskById(t, s.id, 'list_id,start_local,kind'))).value;
      await closeBy(p, 'esc');
      out.push(`${view} 보기 Groceries → list ${v?.list_id === inb.id ? '기본함' : v?.list_id}·start ${v?.start_local}`);
      if (!v || v.list_id !== inb.id || v.start_local) throw new Error(out.join(' / '));
      a9ids.push(s.id);
    }
    a9ids.push(s2.id, s3.id, s4.id);
    return out.join(' / ');
  }, p);

  // ---- A11 빈 새 행 정리: 닫는 길마다 (1280 ←·Esc, 500 가림막·끌기·Esc, 900 ←·가림막) + 한 글자 쳤다 지움 + 두 번째 브라우저 --------------
  await check('A11', async () => {
    const out = [];
    const runs = [];
    const one = async (r, way, label, { typeThenClear = false } = {}) => {
      await goList(r, '기본함');
      await D.openDetailByRow(r, 'Groceries');
      const s = await saveAndNew(r);
      if (typeThenClear) { await r.keyboard.type('z', { delay: 30 }); await sleep(900); await r.keyboard.press('Backspace'); await sleep(200); }
      await closeBy(r, way);
      const gone = await until(async () => (await untitledRows(r)) === 0, 6000);
      runs.push({ label, id: s.id, listGone: gone.ok });
    };
    await one(p, 'back', '1280 ←');
    await one(p, 'esc', '1280 Esc');
    await one(p, 'back', '1280 한 글자 쳤다 지우고 ←', { typeThenClear: true });
    for (const [w, ways] of [[500, ['scrim', 'drag', 'esc']], [900, ['back', 'scrim']]]) {
      const { ctx: cw, p: r } = await newPage(`a11-${w}`, { w, h: 900, state });
      try {
        await L.openLoggedIn(r, openFlutter);
        for (const way of ways) await one(r, way, `${w} ${way}`);
      } finally { await cw.close(); }
    }
    // V17 열자마자 닫기: 「저장 후 추가」를 누른 직후 기다리지 않고 Esc
    for (const delay of [0, 40, 120]) {
      await goList(p, '기본함');
      await D.openDetailByRow(p, 'Groceries');
      const n0 = net.inserts.length;
      await openInner(p);
      await mi(p, '저장 후 추가').click();
      if (delay) await sleep(delay);
      await p.keyboard.press('Escape'); await sleep(400);
      if (await detailCount(p)) { await p.keyboard.press('Escape'); await sleep(400); }
      const ins1 = await until(async () => net.inserts.length > n0 ? net.inserts[net.inserts.length - 1] : null, SYNC_WAIT, 100);
      runs.push({ label: `V17 열자마자 Esc(${delay}ms)`, id: ins1.value?.id ?? null, listGone: (await untitledRows(p)) === 0, noInsert: !ins1.ok });
    }
    for (const run of runs) {
      if (run.noInsert) { run.ok = true; run.note = '넣기 요청 없음(만들기 전에 닫힘)'; continue; }
      const pr = await purgedOnServer(t, run.id);
      run.ok = pr.ok && run.listGone;
      run.note = `서버 없음+묘비 ${pr.ok}${pr.ms != null ? `(${pr.ms}ms)` : ''}`;
    }
    // 서버 기본함에 빈 제목 행이 남지 않음 + 두 번째 브라우저 목록에도 없음
    await sleep(3000);
    const leftover = await untitledIn(t, inb.id);
    await goList(q, '기본함');
    const second = await until(async () => (await untitledRows(q)) === 0, SYNC_WAIT);
    const purgeArgs = net.purges.filter((x) => runs.some((r) => x.ids.includes(r.id)));
    const allEmptyOnly = purgeArgs.length > 0 && purgeArgs.every((x) => x.emptyOnly === true);
    out.push(runs.map((r) => `${r.label}: 목록에서 사라짐 ${r.listGone}·${r.note}`).join(' / '));
    out.push(`서버 기본함 빈 제목 행 ${leftover.length}, 두 번째 브라우저 「제목 없음 열기」 0 ${second.ok}, purge_tasks 요청 ${purgeArgs.length}건 모두 p_empty_task_only=true ${allEmptyOnly}`);
    writeFileSync(join(ART, `${PFX}-a11.json`), JSON.stringify({ runs, leftover, purgeArgs }, null, 1));
    if (runs.some((r) => !r.ok) || leftover.length || !second.ok || !allEmptyOnly) throw new Error(out.join(' || '));
    return out.join(' || ') + ` → artifacts/${PFX}-a11.json`;
  }, p);

  // ---- A12 기존 할 일은 정리로 지워지지 않음 ------------------------------------------------------------------
  await check('A12', async () => {
    const out = [];
    const purge0 = net.purges.length;
    const clearBoth = async (r) => {
      await typeField(r, tb(r, '상세 제목'), '');
      await typeField(r, tb(r, '상세 본문'), '');
    };
    // ① (a) 지운 직후 닫음 (b) 지우고 1초 뒤 닫음 × 닫는 길
    const plan = [
      [1280, 'b1', 'back', 0], [1280, 'b2', 'esc', 1000], [500, 'b3', 'scrim', 0], [500, 'b4', 'drag', 1000], [500, 'b5', 'esc', 0], [900, 'b6', 'back', 1000], [900, 'b7', 'scrim', 0],
    ];
    // ④ EmptyOld 를 열었다 닫음 (먼저: 보호 목록의 「제목 없음」 행은 지금 ContentOnly 와 EmptyOld 둘뿐, 본문이 빈 쪽)
    {
      await goList(p, '보호');
      const rows0 = await p.getByRole('button', { name: '제목 없음 열기', exact: true }).all();
      let hit = false;
      for (const row of rows0) {
        await row.click(); await sleep(1000);
        const body = await fieldValue(p, '상세 본문');
        await closeBy(p, 'esc');
        if (body === '') { hit = true; break; }
      }
      if (!hit) throw new Error('EmptyOld 를 못 찾음');
      out.push('④ EmptyOld 열고 닫음');
    }
    const pages = {};
    const pageFor = async (w) => {
      if (w === 1280) return p;
      if (!pages[w]) { const x = await newPage(`a12-${w}`, { w, h: 900, state }); await L.openLoggedIn(x.p, openFlutter); pages[w] = x; }
      return pages[w].p;
    };
    for (const [w, k, way, waitMs] of plan) {
      const r = await pageFor(w);
      await goList(r, '보호');
      const title = (await taskById(t, K[k].id, 'title')).title;
      await D.openDetailByRow(r, title, { verify: true });
      await clearBoth(r);
      if (waitMs) await sleep(waitMs);
      await closeBy(r, way);
      out.push(`①${waitMs ? '(b)' : '(a)'} ${w} ${way} ${title}`);
    }
    // ② TitleOnly·ContentOnly ③ HasItems·HasChild
    await goList(p, '보호');
    for (const [k, title] of [['titleOnly', 'TitleOnly'], ['hasItems', 'HasItems'], ['hasChild', 'HasChild']]) {
      await D.openDetailByRow(p, title, { verify: true });
      await clearBoth(p);
      await closeBy(p, 'back');
      out.push(`②③ ${title}`);
    }
    // ContentOnly: 제목 없음 행(보호 목록에 있는 「제목 없음」은 지금 b1~b7 도 있으므로 서버 ID 로 본문을 확인하며 연다)
    {
      const rows = await p.getByRole('button', { name: '제목 없음 열기', exact: true }).all();
      let opened = false;
      for (const row of rows) {
        await row.click(); await sleep(1000);
        if ((await fieldValue(p, '상세 본문')) === 'ContentOnly 본문') { opened = true; break; }
        await closeBy(p, 'esc');
      }
      if (!opened) throw new Error('ContentOnly 를 못 찾음');
      await typeField(p, tb(p, '상세 본문'), '');
      await closeBy(p, 'back');
      out.push('② ContentOnly');
    }
    // ⑤ 저장 후 추가로 만들고 한 글자 넣어 남긴 행을 다시 열어 지우고 닫음
    await goList(p, '보호');
    await D.openDetailByRow(p, 'KeepAnchor');
    const s5 = await saveAndNew(p);
    await p.keyboard.type('Keep5', { delay: 30 });
    await closeBy(p, 'back');
    const kept5 = await waitSrv(async () => (await taskById(t, s5.id, 'title'))?.title === 'Keep5');
    await D.openDetailByRow(p, 'Keep5', { verify: true });
    await clearBoth(p);
    await closeBy(p, 'esc');
    out.push(`⑤ 새로 만들어 Keep5 로 남김(서버 ${kept5.ok}) → 다시 열어 비우고 닫음`);
    // ⑥ 1400 패널에서 비운 뒤 다른 행을 눌러 갈아 끼움
    {
      const { ctx: cw, p: r } = await newPage('a12-1400', { w: 1400, h: 900, state });
      try {
        await L.openLoggedIn(r, openFlutter);
        await goList(r, '보호');
        await D.openDetailByRow(r, '지울 글 8', { verify: true });
        await clearBoth(r);
        await D.rowLocator(r, 'KeepAnchor').click();
        await sleep(1500);
        const swapped = await fieldValue(r, '상세 제목');
        if (swapped !== 'KeepAnchor') throw new Error(`⑥ 갈아 끼운 뒤 상세 제목 「${swapped}」`);
        await D.closeDetail(r).catch(() => {});
      } finally { await cw.close(); }
      out.push('⑥ 1400 지울 글 8 비우고 다른 행으로 갈아 끼움');
    }
    for (const x of Object.values(pages)) await x.ctx.close();
    await sleep(4000);
    // 판정: 모든 대상 행이 서버에 남고(deleted_at 없음) 묘비 0, 이 구간 purge_tasks 요청 0
    const ids = [...keepIds, s5.id];
    const rows = (await rest(t, `tasks?select=id,title,content,deleted_at&id=in.(${ids.join(',')})`)).json ?? [];
    const missing = ids.filter((id) => !rows.some((r) => r.id === id && !r.deleted_at));
    let tombs = 0; for (const id of ids) tombs += await tombstone(t, id);
    const purges = net.purges.slice(purge0);
    const cleared = rows.filter((r) => keepIds.slice(0, 7).includes(r.id)).map((r) => `${JSON.stringify(r.title)}/${JSON.stringify(r.content)}`);
    await goList(p, '보호');
    const shown = await untitledRows(p);
    out.push(`서버 대상 ${ids.length}개 중 없음 ${missing.length}, 묘비 ${tombs}, 이 구간 purge_tasks 요청 ${purges.length}, ①의 서버 값 ${cleared.join(' ')}, 보호 목록 「제목 없음 열기」 ${shown}`);
    writeFileSync(join(ART, `${PFX}-a12.json`), JSON.stringify({ rows, purges }, null, 1));
    if (missing.length || tombs || purges.length || cleared.some((c) => c !== '""/""') || shown < 7) throw new Error(out.join(' / '));
    return out.join(' / ') + ` → artifacts/${PFX}-a12.json`;
  }, p);

  // ---- A13 새로 만든 행의 정리 경계 ----------------------------------------------------------------------------
  await check('A13', async () => {
    const out = [];
    const res = {};
    await goList(p, 'Edge');
    const newFrom = async () => { await D.openDetailByRow(p, 'EdgeSrc'); return saveAndNew(p); };
    // ① 한 글자 → 남음
    let s = await newFrom(); await p.keyboard.type('E1', { delay: 30 }); await closeBy(p, 'back'); res['① 한 글자'] = { id: s.id, keep: true };
    // ② 쳤다 모두 지움 → 정리
    s = await newFrom(); await p.keyboard.type('E2', { delay: 30 }); await sleep(800); await p.keyboard.press('Backspace'); await p.keyboard.press('Backspace'); await sleep(200); await closeBy(p, 'esc'); res['② 쳤다 지움'] = { id: s.id, keep: false };
    // ③ 공백만 → 남음
    s = await newFrom(); await p.keyboard.type('   ', { delay: 30 }); await closeBy(p, 'back'); res['③ 공백만'] = { id: s.id, keep: true };
    // ④ 체크리스트 새 행에 항목 하나 → 남음
    await goList(p, 'Personal');
    await D.openDetailByRow(p, 'Trip prep');
    s = await saveAndNew(p);
    await typeField(p, tb(p, '항목 추가'), 'it4'); await p.keyboard.press('Enter'); await sleep(1200);
    await closeBy(p, 'back'); res['④ 새 체크리스트에 항목'] = { id: s.id, keep: true };
    // ④ 새 행에서 하위 추가(팝업에서 Enter 저장 → 창이 열린 채) → 창 닫기 → 부모를 제목 없이 닫음 → 남음
    await goList(p, 'Edge');
    s = await newFrom();
    await btn(p, '하위 할일 추가').click(); await sleep(900);
    const child = await qaSubmit(p, 'EdgeKid');
    await subEnterStays(p, { cursor: false });
    await closeQuickAdd(p, 'esc');
    const under4 = await fieldValue(p, '상세 제목'); const kidRow = await btn(p, '하위 EdgeKid 열기').count();
    if (under4 !== '' || kidRow !== 1) throw new Error(`④ 창을 닫은 뒤 부모 상세가 아님: 제목 「${under4}」(빈 제목이어야), 「하위 EdgeKid 열기」 ${kidRow}`);
    await closeBy(p, 'back'); res['④ 새 행에 하위(⑥ 하위가 있으면 남음)'] = { id: s.id, keep: true, child: child.id };
    // ⑥ 새 빈 행 → 하위 팝업을 저장 없이 닫음 → 부모 닫기 → 정리
    s = await newFrom();
    await btn(p, '하위 할일 추가').click(); await sleep(900);
    const parentStill = await detailCount(p);
    await closeQuickAdd(p, 'esc');
    await closeBy(p, 'back'); res['⑥ 하위 팝업 저장 없이 닫음'] = { id: s.id, keep: false, note: `팝업 동안 상세 ${parentStill}` };
    // ⑦ 새 빈 행에서 저장 후 추가 다시 → 이전 빈 행 정리, 새 행은 그 뒤
    s = await newFrom();
    const s7 = await saveAndNew(p);
    await p.keyboard.type('E7', { delay: 30 });
    await closeBy(p, 'back');
    res['⑦ 연타: 첫 빈 행'] = { id: s.id, keep: false }; res['⑦ 연타: 둘째(E7)'] = { id: s7.id, keep: true };
    // ⑤ 1400 패널: 새 빈 행을 연 채 다른 행 누르기 → 이전 정리, 새로 누른 행 열림
    {
      const { ctx: cw, p: r } = await newPage('a13-1400', { w: 1400, h: 900, state });
      try {
        await L.openLoggedIn(r, openFlutter);
        await goList(r, 'Edge');
        await D.openDetailByRow(r, 'EdgeSrc');
        const s5 = await saveAndNew(r);
        await D.rowLocator(r, 'E1').click(); await sleep(1500);
        const v = await fieldValue(r, '상세 제목');
        res['⑤ 1400 다른 행으로 갈아 끼움'] = { id: s5.id, keep: false, note: `열린 상세 「${v}」` };
        if (v !== 'E1') throw new Error(`1400 갈아 끼운 뒤 상세 제목 「${v}」`);
        await D.closeDetail(r);
      } finally { await cw.close(); }
    }
    for (const [k, v] of Object.entries(res)) {
      if (v.keep) { const row = await waitSrv(async () => taskById(t, v.id, 'id,title,deleted_at')); v.ok = !!row.value && !row.value.deleted_at && (await tombstone(t, v.id)) === 0; v.got = row.value?.title; }
      else { const pr = await purgedOnServer(t, v.id); v.ok = pr.ok; }
      out.push(`${k}: ${v.keep ? '남음' : '정리'} 기대 → ${v.ok ? '맞음' : '다름'}${v.got != null ? `(${JSON.stringify(v.got)})` : ''}${v.note ? ` ${v.note}` : ''}`);
    }
    const e7 = await taskById(t, res['⑦ 연타: 둘째(E7)'].id, 'sort_order');
    const src = await taskById(t, edgeSrc.id, 'sort_order');
    out.push(`E7 sort ${e7?.sort_order} > EdgeSrc ${src?.sort_order}`);
    writeFileSync(join(ART, `${PFX}-a13.json`), JSON.stringify(res, null, 1));
    if (Object.values(res).some((v) => !v.ok)) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);

  // ---- A14 제목 없이 본문만 ----------------------------------------------------------------------------------
  await check('A14', async () => {
    await goList(p, 'Memo');
    await D.openDetailByRow(p, 'MemoSrc');
    const s = await saveAndNew(p);
    await typeField(p, tb(p, '상세 본문'), '메모만');
    await closeBy(p, 'back');
    const srv = await waitSrv(async () => { const r = await taskById(t, s.id, 'title,content,deleted_at'); return r && r.content === '메모만' ? r : null; });
    const row = await until(async () => (await untitledRows(p)) === 1, 6000);
    await p.reload(); await L.openLoggedIn(p, openFlutter).catch(() => {}); await goList(p, 'Memo');
    await until(async () => (await untitledRows(p)) === 1, SYNC_WAIT);
    await p.getByRole('button', { name: '제목 없음 열기', exact: true }).first().click(); await sleep(1200);
    const body = await fieldValue(p, '상세 본문');
    // 1000자 제목
    const long = 'T'.repeat(1000);
    await typeField(p, tb(p, '상세 제목'), long, { delay: 0 });
    await closeBy(p, 'back');
    const srvLong = await waitSrv(async () => (await taskById(t, s.id, 'title'))?.title?.length === 1000);
    const tomb = await tombstone(t, s.id);
    if (!srv.ok || srv.value.title !== '' || srv.value.deleted_at || !row.ok || body !== '메모만' || !srvLong.ok || tomb) throw new Error(`서버 ${JSON.stringify(srv.value)}, 목록 「제목 없음 열기」 ${row.ok}, 새로고침 뒤 본문 「${body}」, 1000자 ${srvLong.ok}, 묘비 ${tomb}`);
    return `새 상세 → 본문 「메모만」 → 닫음 → 서버 title='' content='메모만'(남음·묘비 0), 목록 「제목 없음 열기」, 새로고침 뒤 본문 그대로, 제목 1000자 그대로 저장`;
  }, p);

  // ---- 5(2) 1400 패널에서 새 빈 행을 연 채 메뉴로 다른 보기 → 패널 동작 기록, 닫으면 정리 -----------------------------------
  await check('V15-view', async () => {
    const { ctx: cw, p: r } = await newPage('v15-1400', { w: 1400, h: 900, state });
    try {
      await L.openLoggedIn(r, openFlutter);
      await goList(r, '기본함');
      await D.openDetailByRow(r, 'Groceries');
      const s = await saveAndNew(r);
      await SEL.row(r, '오늘').first().click(); await sleep(1500);
      const stillOpen = await detailCount(r);
      const v = stillOpen ? await tb(r, '상세 제목').inputValue().catch(() => null) : null;
      if (stillOpen) await closeBy(r, 'back');
      const pr = await purgedOnServer(t, s.id);
      if (!pr.ok) throw new Error(`보기 이동 뒤 패널 ${stillOpen ? `열림(제목 「${v}」)` : '닫힘'}, 그 뒤 정리 ${pr.ok}`);
      return `1400 새 빈 행 패널을 연 채 메뉴 「오늘」 → 패널 ${stillOpen ? '그대로 열림(상세를 닫지 않음)' : '닫힘'} → 닫으면 서버에서 정리·묘비(${pr.ms}ms)`;
    } finally { await cw.close(); }
  }, p);

  // ---- A16 「+」 범위 / A17 초기값 ------------------------------------------------------------------------------
  await check('A16', async () => {
    const res = [];
    for (const [w, h] of [[1280, 900], [411, 840]]) {
      const { ctx: cw, p: r } = await newPage(`a16-${w}`, { w, h, state });
      try {
        await L.openLoggedIn(r, openFlutter);
        for (const v of ['기본함', '업무', '오늘', '내일', '다음 7일', '전체', 'home', 'Project']) {
          if (v === 'home') await goTag(r, v); else await goList(r, v);
          const plus = await qaOpen(r).count();
          let opened = false, shape = '';
          if (plus) {
            await qaOpen(r).click(); await sleep(800);
            opened = (await qaGroup(r).count()) > 0;
            const b = await qaGroup(r).first().boundingBox();
            shape = b ? (w < 600 ? (Math.abs(b.y + b.height - h) < 60 ? '아래 시트' : `y${Math.round(b.y)}`) : (Math.abs(b.x + b.width / 2 - w / 2) < 6 ? '가운데' : `x${Math.round(b.x)}`)) : '';
            await closeQuickAdd(r);
            // 단축키 n
            // 글 칸이 아닌 빈 곳(머리 글줄의 빈 자리)을 누른 뒤 n (4A-1 A22 방식; 행·🗑 자리는 누르지 않는다)
            await r.mouse.click(w < 600 ? Math.round(w * 0.6) : 800, 24); await sleep(300);
            await r.keyboard.press('n'); await sleep(800);
            const byKey = (await qaGroup(r).count()) > 0;
            if (byKey) await closeQuickAdd(r);
            res.push(`${w} ${v}: + ${plus}·열림 ${opened}(${shape})·n ${byKey}`);
            if (!opened || !byKey || (w < 600 && shape !== '아래 시트') || (w >= 600 && shape !== '가운데')) throw new Error(res.join(' / '));
          } else { res.push(`${w} ${v}: + 없음`); throw new Error(res.join(' / ')); }
        }
      } finally { await cw.close(); }
    }
    return res.join(' / ');
  }, p);

  await check('A17', async () => {
    const out = [];
    const want = {
      '업무': (x) => x.list_id === biz.id && !x.start_local && !(x.tags ?? []).length,
      'home': (x) => x.list_id === inb.id && JSON.stringify(x.tags) === '["home"]' && !x.start_local,
      '오늘': (x) => x.list_id === inb.id && x.start_local === localTs(dayOf(0)) && x.is_all_day === true && !x.due_local && !!x.time_zone,
      '내일': (x) => x.list_id === inb.id && x.start_local === localTs(dayOf(1)) && x.is_all_day === true && !x.due_local && !!x.time_zone,
      '다음 7일': (x) => x.list_id === inb.id && x.start_local === localTs(dayOf(0)) && x.is_all_day === true && !!x.time_zone,
      '전체': (x) => x.list_id === inb.id && !x.start_local,
      'Project': (x) => x.list_id === inb.id && !x.start_local,
    };
    const made = [];
    for (const v of Object.keys(want)) {
      if (v === 'home') await goTag(p, v); else await goList(p, v);
      await openQuickAdd(p);
      const title = `QA17 ${v}`;
      const r = await qaSubmit(p, title);
      await closeQuickAdd(p);
      const srv = (await waitSrv(async () => taskById(t, r.id, 'list_id,tags,start_local,due_local,is_all_day,time_zone,sort_order'))).value;
      const shown = await until(async () => (await D.rowLocator(p, title).count()) > 0, 6000);
      const ok = srv && want[v](srv);
      made.push({ v, id: r.id, title });
      out.push(`${v}: ${ok ? '맞음' : '다름'} ${JSON.stringify(srv)} 목록에 보임 ${shown.ok}`);
      if (!ok || (v !== 'Project' && v !== '전체' && v !== 'home' && !shown.ok)) throw new Error(out.join(' / '));
    }
    // 업무 목록에서 맨 위
    await goList(p, '업무');
    const top = (await D.rowTitles(p))[0]?.title;
    // 두 번째 브라우저: 업무 목록에 보임
    await goList(q, '업무');
    const seen = await until(async () => (await D.rowLocator(q, 'QA17 업무').count()) > 0, SYNC_WAIT);
    const tagChip = await p.getByText('home', { exact: true }).count();
    out.push(`업무 목록 맨 위 「${top}」, 두 번째 브라우저 ${seen.ok}(${seen.ms}ms)`);
    if (top !== 'QA17 업무' || !seen.ok) throw new Error(out.join(' / '));
    return out.join(' / ') + ` (태그 글자 노드 ${tagChip})`;
  }, p);

  // ---- A18 「#」 단추와 기대값 표 ------------------------------------------------------------------------------
  await check('A18', async () => {
    const out = [];
    await goList(p, '기본함');
    await openQuickAdd(p);
    // 단추 → 후보 → 고르기 (단추 흐름이 실패해도 아래 표는 계속 본다)
    const bad = [];
    try {
      await typeField(p, qaField(p), '장보기', { delay: 30 });
      await btn(p, '빠른 추가 태그').click(); await sleep(600);
      const v1 = await qaField(p).inputValue();
      const cands = await p.getByRole('button', { name: /^빠른 추가 태그 후보 / }).evaluateAll((ns) => ns.filter((n) => n.getBoundingClientRect().width > 0).map((n) => n.getAttribute('aria-label') || (n.innerText || '').trim()));
      await p.keyboard.type('ho', { delay: 60 }); await sleep(500);
      const vHo = await qaField(p).inputValue().catch(() => null);
      const focusAfterHash = await activeName(p);
      info('A18', `「#」 단추 뒤 포커스 ${focusAfterHash}, ho 친 뒤 칸 「${vHo}」`);
      const cands2 = await p.getByRole('button', { name: /^빠른 추가 태그 후보 / }).evaluateAll((ns) => ns.filter((n) => n.getBoundingClientRect().width > 0).map((n) => n.getAttribute('aria-label') || (n.innerText || '').trim()));
      await btn(p, '빠른 추가 태그 후보 home').click(); await sleep(500);
      const v2 = await qaField(p).inputValue();
      const n0 = net.inserts.length;
      await p.keyboard.press('Enter');
      const ins1 = await until(async () => net.inserts.length > n0 ? net.inserts[net.inserts.length - 1] : null, SYNC_WAIT, 80);
      const r1 = (await waitSrv(async () => taskById(t, ins1.value.id, 'title,tags'))).value;
      out.push(`「장보기」 + # → 「${v1}」 후보 ${cands.length}개 → ho → ${cands2.join(',')} → 고름 「${v2}」 → 서버 ${JSON.stringify(r1)}`);
      if (v1 !== '장보기 #' || !cands.includes('빠른 추가 태그 후보 home') || JSON.stringify(cands2) !== '["빠른 추가 태그 후보 home"]' || v2 !== '장보기 #home ' || r1?.title !== '장보기' || JSON.stringify(r1?.tags) !== '["home"]') bad.push(`단추 흐름: ${out[0]}`);
    } catch (e) {
      bad.push(`단추 흐름 중단: ${first(e)}`);
      await shot(p, 'a18-button-flow');
      if (!(await qaGroup(p).count())) await openQuickAdd(p);
    }
    // 단추 흐름 B: 「#」 단추 뒤 칸을 다시 눌러 포커스를 준 뒤 「ho」 → 후보가 걸러지고 고르면 채워지는가(포커스 문제와 따로 본다)
    try {
      await typeField(p, qaField(p), '우유', { delay: 30 });
      await btn(p, '빠른 추가 태그').click(); await sleep(500);
      await qaField(p).click(); await sleep(300); await p.keyboard.press('End');
      await p.keyboard.type('ho', { delay: 60 }); await sleep(600);
      const c2 = await p.getByRole('button', { name: /^빠른 추가 태그 후보 / }).evaluateAll((ns) => ns.filter((n) => n.getBoundingClientRect().width > 0).map((n) => n.getAttribute('aria-label') || (n.innerText || '').trim()));
      await btn(p, '빠른 추가 태그 후보 home').click(); await sleep(500);
      const vb = await qaField(p).inputValue();
      const n0 = net.inserts.length;
      await p.keyboard.press('Enter');
      const ib = await until(async () => net.inserts.length > n0 ? net.inserts[net.inserts.length - 1] : null, SYNC_WAIT, 80);
      const rb = (await waitSrv(async () => taskById(t, ib.value.id, 'title,tags'))).value;
      out.push(`흐름 B(칸 다시 누름): 후보 ${c2.join(',')} → 「${vb}」 → 서버 ${JSON.stringify(rb)}`);
      if (JSON.stringify(c2) !== '["빠른 추가 태그 후보 home"]' || vb !== '우유 #home ' || rb?.title !== '우유' || JSON.stringify(rb?.tags) !== '["home"]') bad.push(`흐름 B: ${out[out.length - 1]}`);
    } catch (e) {
      bad.push(`흐름 B 중단: ${first(e)}`);
      if (!(await qaGroup(p).count())) await openQuickAdd(p);
    }
    // 기대값 표 (손으로 친 경우)
    const table = [['a #home b', 'a b', ['home']], ['#home 장보기', '장보기', ['home']], ['장보기 #home', '장보기', ['home']], ['#Home 장보기', '장보기', ['home']], ['#업무 보고', '보고', ['업무']],
      ['C# 공부', 'C# 공부', []], ['a#home', 'a#home', []], ['#home#work x', '#home#work x', []], ['a #zzz b', 'a #zzz b', []], ['#home #work x', 'x', ['home', 'work']], ['#home #home x', 'x', ['home']],
      ['#home', '#home', []], ['a  #home   b', 'a b', ['home']]];
    for (const [input, title, tags] of table) {
      const rr = await qaSubmit(p, input, { delay: 10 });
      const srv = (await waitSrv(async () => taskById(t, rr.id, 'title,tags'))).value;
      if (srv?.title !== title || JSON.stringify(srv?.tags ?? []) !== JSON.stringify(tags)) bad.push(`${JSON.stringify(input)} → ${JSON.stringify(srv)}`);
    }
    await closeQuickAdd(p);
    // 태그 보기(home)에서 「x #work」
    await goTag(p, 'home');
    await openQuickAdd(p);
    const rt = await qaSubmit(p, 'x #work');
    await closeQuickAdd(p);
    const st = (await waitSrv(async () => taskById(t, rt.id, 'title,tags'))).value;
    if (st?.title !== 'x' || JSON.stringify(st?.tags) !== '["home","work"]') bad.push(`home 보기 「x #work」 → ${JSON.stringify(st)}`);
    out.push(`표 ${table.length + 1}줄(손으로 친 경우) 확인, 다름 ${bad.length} ${bad.join(' ; ')}`);
    if (bad.length) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);

  // ---- A19 웹 입력 안정성 (접근성 켠 검사 모드) -----------------------------------------------------------------
  await check('A19', async () => {
    const res = [];
    for (const [w, h] of [[1280, 900], [411, 840]]) {
      const { ctx: cw, p: r } = await newPage(`a19-${w}`, { w, h, state });
      try {
        await L.openLoggedIn(r, openFlutter);
        await goList(r, '기본함');
        await openQuickAdd(r);
        for (const delay of [15, 150, 400]) {
          const v = await typeField(r, qaField(r), 'ab12', { delay });
          res.push({ w, field: '새 할 일 제목', delay, v, want: 'ab12' });
          await r.keyboard.press('ControlOrMeta+A'); await r.keyboard.press('Backspace');
          await r.keyboard.type('#ho', { delay }); await sleep(300); await r.keyboard.type('me', { delay }); await sleep(300);
          const v2 = await qaField(r).inputValue();
          res.push({ w, field: '새 할 일 제목 #ho+me', delay, v: v2, want: '#home' });
          await r.keyboard.press('ControlOrMeta+A'); await r.keyboard.press('Backspace');
          await btn(r, '빠른 추가 태그').click(); await sleep(300);
          await r.keyboard.type('ab12', { delay }); await sleep(300);
          res.push({ w, field: '새 할 일 제목 「#」 단추 뒤', delay, v: await qaField(r).inputValue(), want: '#ab12' });
          await r.keyboard.press('ControlOrMeta+A'); await r.keyboard.press('Backspace');
        }
        await closeQuickAdd(r);
        await goList(r, 'Depth');
        await D.openDetailByRow(r, 'Rx');
        await openMoreSheet(r); await mi(r, '부모 작업 연결').click(); await sleep(1200);
        for (const delay of [15, 150, 400]) {
          const v = await typeField(r, tb(r, '부모 검색'), 'ab12', { delay });
          res.push({ w, field: '부모 검색', delay, v, want: 'ab12' });
        }
        await r.keyboard.press('Escape'); await sleep(600);
        if (await detailCount(r)) await closeBy(r, 'esc').catch(() => {});
      } finally { await cw.close(); }
    }
    writeFileSync(join(ART, `${PFX}-a19.json`), JSON.stringify(res, null, 1));
    const bad = res.filter((x) => x.v !== x.want);
    if (bad.length) throw new Error(`글자 빠짐 ${bad.length}건: ${bad.map((x) => `${x.w} ${x.field} ${x.delay}ms 「${x.v}」`).join(' ; ')}`);
    return `${res.length}건 모두 친 그대로(1280·411 × 15·150·400ms × 빠른 추가 「ab12」·「#ho」+「me」·「#」 단추 뒤 「ab12」·부모 검색 「ab12」) → artifacts/${PFX}-a19.json`;
  }, p);

  // ---- A20 입력 보관 -----------------------------------------------------------------------------------------
  await check('A20', async () => {
    const out = [];
    await goList(p, '기본함');
    await openQuickAdd(p);
    await typeField(p, qaField(p), '장보', { delay: 30 });
    await closeQuickAdd(p, 'esc');
    await openQuickAdd(p);
    const back1 = await qaValue(p);
    await closeQuickAdd(p, 'esc');
    // 빈 칸·공백만으로 닫으면 보관 안 함은 저장 뒤 확인
    await openQuickAdd(p);
    await typeField(p, qaField(p), '장보기A20', { delay: 15 });
    await p.keyboard.press('Enter'); await sleep(1200);
    await closeQuickAdd(p);
    await openQuickAdd(p);
    const back2 = await qaValue(p);
    await typeField(p, qaField(p), '   ', { delay: 30 });
    await closeQuickAdd(p);
    await openQuickAdd(p);
    const back3 = await qaValue(p);
    await closeQuickAdd(p);
    out.push(`「장보」 Esc → 다시 열면 「${back1}」, 저장 뒤 「${back2}」, 공백만 닫은 뒤 「${back3}」`);
    // 하위 할 일 팝업 보관은 따로
    await D.openDetailByRow(p, 'Groceries');
    await btn(p, '하위 할일 추가').click(); await sleep(900);
    await typeField(p, qaField(p), 'subdraft', { delay: 20 });
    await closeQuickAdd(p, 'esc');
    await closeBy(p, 'back');
    await openQuickAdd(p);
    const gen = await qaValue(p);
    await typeField(p, qaField(p), 'gendraft', { delay: 20 });
    await closeQuickAdd(p);
    await D.openDetailByRow(p, 'Groceries');
    await btn(p, '하위 할일 추가').click(); await sleep(900);
    const sub = await qaValue(p);
    await typeField(p, qaField(p), '', { delay: 20 });
    await closeQuickAdd(p, 'esc');
    await closeBy(p, 'back');
    out.push(`하위 팝업 「subdraft」 보관 뒤 일반 빠른 추가 「${gen}」, 일반 「gendraft」 보관 뒤 하위 팝업 「${sub}」`);
    // 411 가림막으로 닫아도 보관, 새로고침하면 사라짐
    const { ctx: cw, p: r } = await newPage('a20-411', { w: 411, h: 840, state });
    let s411 = '', after = '';
    try {
      await L.openLoggedIn(r, openFlutter);
      await openQuickAdd(r);
      await typeField(r, qaField(r), '가림막', { delay: 30 });
      await closeQuickAdd(r, 'scrim');
      await openQuickAdd(r); s411 = await qaValue(r); await closeQuickAdd(r, 'scrim');
      await r.reload(); await L.openLoggedIn(r, openFlutter).catch(() => {});
      await openQuickAdd(r); after = await qaValue(r); await closeQuickAdd(r, 'scrim');
    } finally { await cw.close(); }
    out.push(`411 가림막으로 닫은 뒤 「${s411}」, 새로고침 뒤 「${after}」`);
    if (back1 !== '장보' || back2 !== '' || back3 !== '' || gen !== '' || sub !== 'subdraft' || s411 !== '가림막' || after !== '') throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);

  // ---- A25 하위 할 일 추가(새 부모) ---------------------------------------------------------------------------
  await check('A25', async () => {
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'Groceries');
    const s = await saveAndNew(p);
    await openMoreSheet(p); await mi(p, '하위 할일 추가').click(); await sleep(900);
    const c = await subSendButton(p, '하위A25');
    const backName = await btn(p, '상세 뒤로').count();
    await closeBy(p, 'back');
    await sleep(2500);
    const par = await taskById(t, s.id, 'id,title,list_id,deleted_at');
    const kid = (await waitSrv(async () => taskById(t, c.id, 'parent_id,list_id,kind,status,sort_order'))).value;
    const tomb = await tombstone(t, s.id);
    if (!par || par.deleted_at || tomb || kid?.parent_id !== s.id || kid.list_id !== inb.id || kid.kind === 'note' || kid.status !== 'open' || backName) throw new Error(`부모 ${JSON.stringify(par)} 묘비 ${tomb}, 하위 ${JSON.stringify(kid)}, 부모 상세에 「상세 뒤로」 ${backName}(0 이어야)`);
    return `새 빈 할 일 → ⋮ 하위 할일 추가 → 「하위A25」 단추로 저장 → 창 닫힘·부모 상세(제목 '')에 남음·커서 없음 → 닫음: 부모 서버에 남음(묘비 0), 하위 parent_id=부모·list=기본함·kind ${kid.kind}·status open`;
  }, p);

  // ---- A26 깊이 5 에서 막힘 + 서버 T4 ---------------------------------------------------------------------------
  await check('A26', async () => {
    await goList(p, 'Depth');
    const before = ((await rest(t, `tasks?select=id&list_id=eq.${dep.id}`)).json ?? []).length;
    await D.openDetailByRow(p, 'L5');
    await openMoreSheet(p); await mi(p, '하위 할일 추가').click();
    const t1 = await waitToast(p, DEPTH_TEXT, 4000);
    const qa1 = await qaGroup(p).count();
    await sleep(2200);
    await btn(p, '하위 할일 추가').click();
    const t2 = await waitToast(p, DEPTH_TEXT, 4000);
    const qa2 = await qaGroup(p).count();
    await closeBy(p, 'back');
    await D.openDetailByRow(p, 'M4');
    await btn(p, '하위 할일 추가').click(); await sleep(900);
    const qa3 = await qaGroup(p).count();
    if (qa3) await closeQuickAdd(p);
    await closeBy(p, 'back');
    await sleep(1500);
    const after = ((await rest(t, `tasks?select=id&list_id=eq.${dep.id}`)).json ?? []).length;
    const r = await rest(t, 'tasks', { method: 'POST', body: JSON.stringify({ title: 'L6', list_id: dep.id, parent_id: Ls[4].id }) });
    if (!t1 || qa1 || !t2 || qa2 || !qa3 || after !== before || r.status !== 422 || !/DEPTH_EXCEEDED/.test(r.text)) throw new Error(`L5 ⋮ 토스트 ${t1}·팝업 ${qa1}, 칸 줄 토스트 ${t2}·팝업 ${qa2}, M4 팝업 ${qa3}, 행 수 ${before}→${after}, REST L5 하위 ${r.status} ${r.text.slice(0, 80)}`);
    return `L5(조상 4): ⋮·칸 줄 모두 「${DEPTH_TEXT}」·팝업 안 열림·행 수 그대로, M4(조상 3): 팝업 열림, REST L5 하위 넣기 422 DEPTH_EXCEEDED`;
  }, p);

  // ---- A27 화면 기록 (500·900·1400) -----------------------------------------------------------------------------
  await check('A27', async () => {
    const out = [], curLost = [];
    let k = 0;
    for (const [w, h] of [[1400, 900], [900, 900], [500, 900]]) {
      k++;
      const { ctx: cw, p: r } = await newPage(`a27-${w}`, { w, h, state });
      try {
        await L.openLoggedIn(r, openFlutter);
        await goList(r, '기본함');
        const pTitle = k === 1 ? 'StackP' : `StackP${k - 1}`;
        await D.openDetailByRow(r, pTitle, { verify: true });
        // P 제목을 치고 지연(150ms) 안에 하위로 들어감 → 서버 P 제목 = 친 값
        await typeField(r, tb(r, '상세 제목'), `StackP${k}`, { delay: 10 });
        await btn(r, '하위 할일 추가').click(); await sleep(800);
        const c1 = await qaSubmit(r, `C1-${w}`);
        // 커서 결함은 적어 두고 나머지도 본다. 하나라도 있으면 끝에서 FAIL 이다. 다음 글은 창을 새로 열어 친다.
        const lost = [];
        const stays = async () => { try { await subEnterStays(r); return true; } catch (e) { lost.push(first(e)); return false; } };
        if (!(await stays())) { await closeQuickAdd(r, 'esc'); await btn(r, '하위 할일 추가').click(); await sleep(800); }
        const pSrv = await waitSrv(async () => (await taskById(t, stackP.id, 'title'))?.title === `StackP${k}`, 6000);
        // 칸을 다시 누르지 않고 이어 친다 → 다음 하위 할 일
        const nb = net.inserts.length;
        await r.keyboard.type(`C1b-${w}`, { delay: 15 });
        const typed = await qaField(r).inputValue().catch(() => null);
        await r.keyboard.press('Enter');
        const c1b = (await until(async () => net.inserts[nb] ?? null, SYNC_WAIT, 80)).value;
        await stays();
        await closeQuickAdd(r, 'esc');
        const f1 = await activeName(r);
        const p1 = await fieldValue(r, '상세 제목');
        const rows = [await btn(r, `하위 C1-${w} 열기`).count(), await btn(r, `하위 C1b-${w} 열기`).count()];
        // 하위로 들어가는 길은 부모 상세의 하위 줄이다 (화면 기록에 쌓임)
        const enter = async (name) => {
          await btn(r, `하위 ${name} 열기`).click();
          await sleep(700); const x = await until(async () => (await fieldValue(r, '상세 제목')) === name, 6000, 80);
          await sleep(700);
          if (!x.ok) throw new Error(`「하위 ${name} 열기」를 눌러도 그 상세로 가지 않음`);
        };
        await enter(`C1-${w}`);
        const back1 = await btn(r, '상세 뒤로').count();
        await btn(r, '하위 할일 추가').click(); await sleep(800);
        const c2 = await subSendButton(r, `C2-${w}`);
        // 단추로 닫힌 뒤 커서가 없는 채로 Esc 한 번 = 한 단계 (C1 → P)
        await r.keyboard.press('Escape'); await sleep(900);
        const escAfterSend = (await detailCount(r)) ? await fieldValue(r, '상세 제목') : '(상세가 닫힘)';
        if (escAfterSend !== `StackP${k}`) throw new Error(`${w}: 단추로 창이 닫힌 뒤 Esc 한 번 → 상세 제목 「${escAfterSend}」(「StackP${k}」 여야)`);
        await enter(`C1-${w}`);
        await btn(r, '하위 할일 추가').click(); await sleep(800);
        const c3 = await subSendButton(r, `C3-${w}`);
        // 닫힌 뒤 이어 친 글은 부모의 제목·본문에 붙지 않는다
        await r.keyboard.type('zqzq', { delay: 30 }); await sleep(2500);
        const c1Row = await taskById(t, c1.id, 'title,content');
        const c1Title = await fieldValue(r, '상세 제목');
        await enter(`C2-${w}`);
        await btn(r, '상세 뒤로').click(); await sleep(900);
        const at1 = await fieldValue(r, '상세 제목');
        await r.keyboard.press('Escape'); await sleep(900);
        const at0 = await fieldValue(r, '상세 제목');
        const closeName = await btn(r, '상세 닫기').count();
        const backName = await btn(r, '상세 뒤로').count();
        if (w >= 900) await btn(r, '상세 닫기').click(); else await r.keyboard.press('Escape');
        const closed = await until(async () => (await detailCount(r)) === 0, 5000);
        const s1 = (await waitSrv(async () => taskById(t, c1.id, 'parent_id'))).value;
        const s2 = (await waitSrv(async () => taskById(t, c2.id, 'parent_id'))).value;
        const s1b = (await waitSrv(async () => taskById(t, c1b?.id, 'title,parent_id'))).value;
        const s3 = (await waitSrv(async () => taskById(t, c3.id, 'parent_id'))).value;
        const enterOk = typed === `C1b-${w}` && s1b?.title === `C1b-${w}` && s1b.parent_id === stackP.id && p1 === `StackP${k}` && !/^상세/.test(f1 ?? '') && rows[0] === 1 && rows[1] === 1;
        const strayOk = c1Title === `C1-${w}` && c1Row?.title === `C1-${w}` && !(c1Row?.content ?? '').includes('zq');
        out.push(`${w}: P 제목 서버 ${pSrv.ok} → Enter 로 C1, 창 그대로 이어 친 「${typed}」 Enter → Esc 로 닫음 → 「${p1}」(커서 ${f1}, 하위 줄 ${rows}) → 하위 줄로 C1(상세 뒤로 ${back1}) → 단추로 C2, C1 에 남음 → Esc 한 번 → P → C1 → 단추로 C3, 이어 친 글이 C1 에 안 붙음 ${strayOk} → C2 → 뒤로 「${at1}」 → Esc 「${at0}」(상세 닫기 ${closeName}·뒤로 ${backName}) → 닫힘 ${closed.ok}, C1.parent=P ${s1?.parent_id === stackP.id}, C1b ${enterOk}, C2·C3.parent=C1 ${s2?.parent_id === c1.id}·${s3?.parent_id === c1.id}`);
        if (lost.length) curLost.push(`${w}: ${lost.join(' ; ')}`);
        if (!pSrv.ok || !enterOk || !strayOk || back1 !== 1 || at1 !== `C1-${w}` || at0 !== `StackP${k}` || (w >= 600 ? !closeName : closeName) || backName || !closed.ok || s1?.parent_id !== stackP.id || s2?.parent_id !== c1.id || s3?.parent_id !== c1.id) throw new Error(out.join(' / '));
      } finally { await cw.close(); }
    }
    if (curLost.length) throw new Error(`Enter 뒤 이어 칠 수 없음(커서) ${curLost.join(' / ')} — 나머지는 기대대로: ${out.join(' / ')}`);
    return out.join(' / ');
  }, p);

  // ---- A29 하위 줄 눌러 들어가기 / 칸 모양 -----------------------------------------------------------------------
  await check('A29', async () => {
    await goList(p, 'Project');
    await D.openDetailByRow(p, 'Write report');
    const db = await detailBox(p);
    const inDetail = (await nodes(p)).filter((n) => db && n.x >= db.x - 1 && n.y >= db.y - 1);
    const rowBtn = inDetail.filter((n) => n.role === 'button' && n.label === '하위 Research 열기');
    const addRow = { length: await p.getByRole('button', { name: '하위 할일 추가', exact: true }).count() };
    await btn(p, '하위 Research 열기').click(); await sleep(1000);
    const v = await fieldValue(p, '상세 제목');
    await btn(p, '상세 뒤로').click(); await sleep(800);
    const v2 = await fieldValue(p, '상세 제목');
    await closeBy(p, 'back');
    await goList(p, 'Personal');
    await D.openDetailByRow(p, 'Meeting notes');
    const noteAdd = await p.getByRole('button', { name: '하위 할일 추가', exact: true }).count();
    await closeBy(p, 'back');
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'Return book');
    const emptyAdd = await p.getByRole('button', { name: '하위 할일 추가', exact: true }).count();
    await closeBy(p, 'back');
    if (rowBtn.length !== 1 || addRow.length !== 1 || v !== 'Research' || v2 !== 'Write report' || noteAdd || emptyAdd !== 1) throw new Error(`「하위 Research 열기」 ${rowBtn.length}, 「하위 할일 추가」 ${addRow.length}, 누름 → 「${v}」 → 뒤로 「${v2}」, 노트 줄 ${noteAdd}, 하위 없는 할 일 줄 ${emptyAdd}`);
    return '하위 줄 = 「하위 Research 열기」 단추 하나 → Research 상세 → 상세 뒤로 → Write report, 「+ 하위 할일 추가」 단추, 노트에는 없음, 하위 없는 할 일에도 있음';
  }, p);

  // ---- A30·A31 부모 연결 -----------------------------------------------------------------------------------------
  const cands = async (r) => r.getByRole('button', { name: /^부모 후보 / }).evaluateAll((ns) => ns.map((n) => ({ l: n.getAttribute('aria-label').replace(/^부모 후보 /, ''), sel: n.getAttribute('aria-selected') ?? n.getAttribute('aria-current') ?? n.getAttribute('aria-checked') })));  // Flutter 웹은 고른 단추를 aria-current 로 낸다(1회차 확인)
  const confirmOn = async (r) => (await btn(r, '부모 연결 확인').getAttribute('aria-disabled').catch(() => 'x')) !== 'true';
  async function openLink(r, title) {
    await goList(r, title.list);
    await D.openDetailByRow(r, title.title, { verify: true });
    await openMoreSheet(r); await mi(r, '부모 작업 연결').click();
    const ok = await until(async () => (await byLabel(r, '부모 연결 화면').count()) > 0, 5000, 80);
    if (!ok.ok) throw new Error('부모 연결 화면이 안 열림');
    await sleep(800);
  }
  async function scrollCands(r) {
    // 후보가 길면 화면 밖에 있을 수 있어 굴리며 모은다
    const seen = new Map();
    const box = await byLabel(r, '부모 연결 화면').first().boundingBox();
    let still = 0;
    for (let k = 0; k < 60 && still < 4; k++) {
      const before = seen.size;
      for (const c of await cands(r)) seen.set(c.l, c.sel);
      still = seen.size === before ? still + 1 : 0;
      await r.mouse.move(box.x + box.width / 2, box.y + box.height * 0.7); await r.mouse.wheel(0, 300); await sleep(300);
    }
    for (let k = 0; k < 60; k++) { await r.mouse.wheel(0, -600); await sleep(60); }
    return [...seen.keys()];
  }
  await check('A30', async () => {
    const out = [];
    await openLink(p, { list: 'Depth', title: 'Self' });
    const head = await hasText(p, '다른 상위 작업 연결');
    const title = await hasText(p, '부모 작업 연결');
    const off0 = !(await confirmOn(p));
    const all = await scrollCands(p);
    const mustHave = ['P-cand', 'Groceries', 'L1', 'D1', 'Deep', 'Self-leaf'];
    const mustNot = ['Self', 'Self-child', 'NoteCand', 'DoneCand', 'TrashCand', 'ArcCand', 'Meeting notes'];
    out.push(`머리 「부모 작업 연결」 ${title}·「다른 상위 작업 연결」 ${head}, ✓ 처음 꺼짐 ${off0}, 후보 ${all.length}개`);
    const miss = mustHave.filter((x) => !all.includes(x)), extra = mustNot.filter((x) => all.includes(x));
    if (!head || !title || !off0 || miss.length || extra.length) throw new Error(`${out.join(' / ')}, 빠진 후보 ${miss}, 있으면 안 되는 후보 ${extra}`);
    // 검색(대소문자 무시)
    await typeField(p, tb(p, '부모 검색'), 'CAND', { delay: 40 }); await sleep(800);
    const s1 = (await cands(p)).map((c) => c.l).sort();
    out.push(`「CAND」 → ${s1.join(',')}`);
    if (JSON.stringify(s1) !== JSON.stringify(['P-cand', 'P-cand2'])) throw new Error(out.join(' / '));
    // 고르기·해제·바꾸기, 연결되지 않음
    await btn(p, '부모 후보 P-cand').click(); await sleep(500);
    const sel1 = await cands(p); const on1 = await confirmOn(p);
    const srv1 = (await taskById(t, self.id, 'parent_id')).parent_id;
    await btn(p, '부모 후보 P-cand').click(); await sleep(500);
    const on2 = await confirmOn(p); const sel2 = await cands(p);
    await btn(p, '부모 후보 P-cand').click(); await sleep(300);
    await btn(p, '부모 후보 P-cand2').click(); await sleep(500);
    const sel3 = await cands(p); const on3 = await confirmOn(p);
    out.push(`P-cand 누름 → 고름 ${JSON.stringify(sel1)}·✓ ${on1}·서버 parent ${srv1}, 다시 누름 → ✓ ${on2} ${JSON.stringify(sel2)}, P-cand2 → ${JSON.stringify(sel3)}·✓ ${on3}`);
    const selOf = (arr, l) => arr.find((c) => c.l === l)?.sel;
    if (selOf(sel1, 'P-cand') !== 'true' || !on1 || srv1 || on2 || selOf(sel2, 'P-cand') === 'true' || selOf(sel3, 'P-cand2') !== 'true' || selOf(sel3, 'P-cand') === 'true' || !on3) throw new Error(out.join(' / '));
    await p.keyboard.press('Escape'); await sleep(900);
    const closedEsc = (await byLabel(p, '부모 연결 화면').count()) === 0 && (await detailCount(p)) === 1;
    await openMoreSheet(p); await mi(p, '부모 작업 연결').click(); await sleep(1000);
    // 후보가 길면 P-cand 가 화면 밖(접근성 노드 없음)이라 검색으로 좁힌 뒤 누른다(2회차: 생성자 실행의 A30 시간 초과 원인)
    await typeField(p, tb(p, '부모 검색'), 'P-cand', { delay: 20 }); await sleep(600);
    await btn(p, '부모 후보 P-cand').click(); await sleep(300);
    await btn(p, '부모 연결 닫기').click(); await sleep(900);
    const closedX = (await byLabel(p, '부모 연결 화면').count()) === 0;
    await sleep(1500);
    const srv2 = (await taskById(t, self.id, 'parent_id')).parent_id;
    await closeBy(p, 'back');
    out.push(`Esc 닫힘·상세 남음 ${closedEsc}, ✕ 닫힘 ${closedX}, 서버 parent 그대로 ${srv2 === null}`);
    if (!closedEsc || !closedX || srv2) throw new Error(out.join(' / '));
    // 손자: Deep 의 후보에 D1..D3(조상) 있음, 자기 Deep 없음
    await openLink(p, { list: 'Depth', title: 'D1' });
    const dAll = await scrollCands(p);
    await p.keyboard.press('Escape'); await sleep(600); await closeBy(p, 'back');
    out.push(`D1 의 후보에 자손 D2·D3·Deep ${['D2', 'D3', 'Deep'].filter((x) => dAll.includes(x)).length}개(0 이어야)`);
    if (['D1', 'D2', 'D3', 'Deep'].some((x) => dAll.includes(x))) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);

  await check('A31', async () => {
    const out = [];
    // 깊이 넘는 후보: Self(하위 있음) → Deep  ✗
    await openLink(p, { list: 'Depth', title: 'Self' });
    await typeField(p, tb(p, '부모 검색'), 'Deep', { delay: 30 }); await sleep(600);
    await btn(p, '부모 후보 Deep').click(); await sleep(300);
    await btn(p, '부모 연결 확인').click();
    const tD = await waitToast(p, DEPTH_TEXT, 4000);
    const stillOpen = await byLabel(p, '부모 연결 화면').count();
    const onD = await confirmOn(p);
    await sleep(1500);
    const sD = (await taskById(t, self.id, 'parent_id')).parent_id;
    await p.keyboard.press('Escape'); await sleep(700);
    await closeBy(p, 'back');
    out.push(`Self → Deep: 안내 ${tD}·화면 열린 채 ${stillOpen}·✓ ${onD}·서버 parent 그대로 ${sD === null}`);
    if (!tD || !stillOpen || !onD || sD) throw new Error(out.join(' / '));
    // 경계: Self-leaf → Deep ✓
    await openLink(p, { list: 'Depth', title: 'Self-leaf' });
    await typeField(p, tb(p, '부모 검색'), 'Deep', { delay: 30 }); await sleep(600);
    await btn(p, '부모 후보 Deep').click(); await sleep(300);
    await btn(p, '부모 연결 확인').click();
    const closedLeaf = await until(async () => (await byLabel(p, '부모 연결 화면').count()) === 0, 5000);
    const sLeaf = await waitSrv(async () => (await taskById(t, selfLeaf.id, 'parent_id'))?.parent_id === Ds[3].id);
    await closeBy(p, 'back');
    out.push(`Self-leaf → Deep: 닫힘 ${closedLeaf.ok}·서버 ${sLeaf.ok}`);
    // Self(+Self-child) → P-cand(업무): 먼저 제목 저장, parent, 둘 다 업무로
    await goList(p, 'Depth');
    await D.openDetailByRow(p, 'Self', { verify: true });
    await typeField(p, tb(p, '상세 제목'), 'Self2', { delay: 10 });
    await openMoreSheet(p); await mi(p, '부모 작업 연결').click(); await sleep(1000);
    await typeField(p, tb(p, '부모 검색'), 'P-cand', { delay: 20 }); await sleep(600);
    await btn(p, '부모 후보 P-cand').click(); await sleep(300);
    await btn(p, '부모 연결 확인').click();
    const closed = await until(async () => (await byLabel(p, '부모 연결 화면').count()) === 0, 5000);
    const sv = await waitSrv(async () => { const a = await taskById(t, self.id, 'title,parent_id,list_id'); const b = await taskById(t, selfChild.id, 'list_id,parent_id'); return a?.parent_id === pcand.id && a.list_id === biz.id && b?.list_id === biz.id ? { a, b } : null; });
    const detailStill = await detailCount(p);
    await closeBy(p, 'back').catch(() => {});
    out.push(`Self(「Self2」 친 직후) → P-cand: 닫힘 ${closed.ok}·서버 ${JSON.stringify(sv.value)}·상세 남음 ${detailStill}`);
    if (!closedLeaf.ok || !sLeaf.ok || !closed.ok || !sv.ok || sv.value.a.title !== 'Self2' || sv.value.b.parent_id !== self.id) throw new Error(out.join(' / '));
    // 서버 T4: 깊이 넘는 parent_id 수정 422
    const r = await rest(t, `tasks?id=eq.${rx.id}`, { method: 'PATCH', body: JSON.stringify({ parent_id: Ls[4].id }) });
    out.push(`REST Rx.parent=L5 → ${r.status}`);
    if (r.status !== 422 || !/DEPTH_EXCEEDED/.test(r.text)) throw new Error(out.join(' / '));
    return out.join(' / ') + ' (한도 줄은 계정 ② A31-limit)';
  }, p);

  // ---- A15·A33 오프라인 -----------------------------------------------------------------------------------------
  await check('A15', async () => {
    await goList(p, 'Off');
    const t0 = new Date(Date.now() - 2000).toISOString();
    await ctx.setOffline(true);
    await D.openDetailByRow(p, 'OffSrc');
    await openInner(p); await mi(p, '저장 후 추가').click();
    await until(async () => (await activeName(p)) === '상세 제목', 6000);
    await closeBy(p, 'back');
    await D.openDetailByRow(p, 'OffSrc');
    await openInner(p); await mi(p, '저장 후 추가').click();
    await until(async () => (await activeName(p)) === '상세 제목', 6000);
    await typeField(p, tb(p, '상세 본문'), '오프라인 본문');
    await closeBy(p, 'back');
    await sleep(1500);
    await ctx.setOffline(false);
    const kept = await waitSrv(async () => ((await rest(t, `tasks?select=id,title,content&list_id=eq.${off.id}&content=eq.${encodeURIComponent('오프라인 본문')}`)).json ?? [])[0]);
    await sleep(6000);
    const offRows = (await rest(t, `tasks?select=id,title,content&list_id=eq.${off.id}&title=eq.`)).json ?? [];
    const tombs = (await rest(t, `deletions?select=row_id&table_name=eq.tasks&created_at=gte.${encodeURIComponent(t0)}`)).json ?? [];
    const purgedId = net.inserts.filter((x) => x.list_id === off.id && x.title === '').map((x) => x.id).find((id) => !offRows.some((r) => r.id === id));
    const okTomb = purgedId && tombs.some((x) => x.row_id === purgedId);
    if (!kept.ok || offRows.length !== 1 || !okTomb) throw new Error(`복구 뒤 본문 행 ${kept.ok}, Off 목록 빈 제목 행 ${offRows.length}(1 이어야: 본문만 있는 행), 정리된 행 묘비 ${okTomb}`);
    return `오프라인: 새 빈 행 → 닫음, 새 행 → 본문만 → 닫음 → 복구 뒤 서버: 본문 행 있음, 빈 행은 없고 묘비 있음(insert 가 먼저 닿고 purge)`;
  }, p);

  await check('A33', async () => {
    await goList(p, 'Off');
    await ctx.setOffline(true);
    await D.openDetailByRow(p, 'OffParent');
    await btn(p, '하위 할일 추가').click(); await sleep(800);
    const c = await qaSubmit(p, 'OffChild');
    await subEnterStays(p, { cursor: false });
    await closeQuickAdd(p, 'esc');
    const offRow = await btn(p, '하위 OffChild 열기').count();
    if (offRow !== 1) throw new Error(`오프라인 하위 추가: 부모 상세의 「하위 OffChild 열기」 ${offRow}`);
    await closeBy(p, 'back');
    await openLink(p, { list: 'Off', title: 'OffLink' });
    await typeField(p, tb(p, '부모 검색'), 'P-cand2', { delay: 20 }); await sleep(600);
    await btn(p, '부모 후보 P-cand2').click(); await sleep(300);
    await btn(p, '부모 연결 확인').click();
    await until(async () => (await byLabel(p, '부모 연결 화면').count()) === 0, 5000);
    await closeBy(p, 'back').catch(() => {});
    await sleep(1500);
    const mid = await taskById(t, offLink.id, 'parent_id');
    await ctx.setOffline(false);
    const a = await waitSrv(async () => (await taskById(t, c.id, 'parent_id'))?.parent_id === offParent.id);
    const b = await waitSrv(async () => { const r = await taskById(t, offLink.id, 'parent_id,list_id'); return r?.parent_id === pcand2.id && r.list_id === biz.id; });
    if (mid?.parent_id || !a.ok || !b.ok) throw new Error(`오프라인 동안 서버 OffLink parent ${mid?.parent_id}, 복구 뒤 OffChild ${a.ok}, OffLink ${b.ok}`);
    return `오프라인: OffParent 에 하위 OffChild 추가, OffLink → P-cand2(업무) 연결 → 복구 뒤 서버 OffChild.parent=OffParent(${a.ms}ms), OffLink.parent=P-cand2·list=업무(${b.ms}ms)`;
  }, p);

  // ---- 5(1) 경쟁: 「저장 후 추가」 직후 상세를 닫는 좁은 틈 (Race 목록, 시도 여러 번) ----------------------------------------
  await check('RACE', async () => {
    const res = [];
    await goList(p, 'Off');
    const base = (await untitledIn(t, off.id)).map((x) => x.id).sort();
    await sleep(1500);
    const baseUi = await untitledRows(p);
    await goList(q, 'Off'); await sleep(2500);
    const baseQ = await untitledRows(q);
    for (const delay of [0, 0, 10, 25, 50, 80, 150]) {
      await D.openDetailByRow(p, 'RaceSrc');
      await openInner(p);
      const n0 = net.inserts.length;
      await mi(p, '저장 후 추가').click();
      if (delay) await sleep(delay);
      await p.keyboard.press('Escape');
      await sleep(500);
      if (await detailCount(p)) { await p.keyboard.press('Escape'); await sleep(500); }
      await sleep(800);
      res.push({ delay, inserted: net.inserts.slice(n0).map((x) => x.id) });
    }
    await sleep(6000);
    const left = (await untitledIn(t, off.id)).map((x) => x.id).sort().filter((id) => !base.includes(id));
    const ids = res.flatMap((r) => r.inserted);
    let tomb = 0; for (const id of ids) tomb += (await tombstone(t, id)) ? 1 : 0;
    await sleep(3000);
    const second = await untitledRows(q);
    const shown = await untitledRows(p);
    writeFileSync(join(ART, `${PFX}-race.json`), JSON.stringify({ res, left, base, baseUi, baseQ }, null, 1));
    if (left.length || second !== baseQ || shown !== baseUi || tomb !== ids.length) throw new Error(`시도 ${res.length}번, 넣기 ${ids.length}건, 묘비 ${tomb}, 서버에 새로 남은 빈 행 ${left.length}, 목록 「제목 없음」 ${baseUi}→${shown}·두 번째 브라우저 ${baseQ}→${second}`);
    return `Esc 지연 ${res.map((r) => r.delay).join('·')}ms: 넣기 ${ids.length}건 모두 묘비, 서버·목록·두 번째 브라우저에 남은 빈 행 0 → artifacts/${PFX}-race.json`;
  }, p);

  // ---- A32 접근성 이름 ------------------------------------------------------------------------------------------
  await check('A32', async () => {
    const miss = [];
    await goList(p, 'Project');
    await D.openDetailByRow(p, 'Write report');
    for (const [role, name] of [['button', '하위 Research 열기'], ['button', '하위 할일 추가'], ['button', '상세 닫기']]) if (!(await p.getByRole(role, { name, exact: true }).count())) miss.push(name);
    const rowAndSub = [await p.getByRole('button', { name: 'Write report 열기', exact: true }).count(), await p.getByRole('button', { name: '하위 Research 열기', exact: true }).count()];
    await btn(p, '하위 Research 열기').click(); await sleep(900);
    if (!(await btn(p, '상세 뒤로').count())) miss.push('상세 뒤로');
    await btn(p, '상세 뒤로').click(); await sleep(700);
    await openMoreSheet(p);
    for (const name of ['하위 할일 추가', '부모 작업 연결', '더 보기']) if (!(await mi(p, name).count())) miss.push(`menuitem ${name}`);
    await mi(p, '더 보기').click(); await sleep(800);
    for (const sel of ['더 보기 메뉴']) if (!(await byLabel(p, sel).count())) miss.push(sel);
    if (!(await btn(p, '더 보기 닫기').count())) miss.push('더 보기 닫기');
    await btn(p, '더 보기 닫기').click(); await sleep(700);
    await openMoreSheet(p); await mi(p, '부모 작업 연결').click(); await sleep(1000);
    for (const sel of ['부모 연결 화면']) if (!(await byLabel(p, sel).count())) miss.push(sel);
    for (const name of ['부모 연결 닫기', '부모 연결 확인']) if (!(await btn(p, name).count())) miss.push(name);
    const searchInputLabel = await p.evaluate(() => [...document.querySelectorAll('input,textarea')].map((n) => n.getAttribute('aria-label')).filter(Boolean));
    if (!(await tb(p, '부모 검색').count())) miss.push('부모 검색');
    await p.keyboard.press('Escape'); await sleep(600); await closeBy(p, 'back');
    await openQuickAdd(p);
    if (!(await btn(p, '빠른 추가 태그').count())) miss.push('빠른 추가 태그');
    const qaInputs = await p.evaluate(() => [...document.querySelectorAll('input,textarea')].map((n) => n.getAttribute('aria-label')).filter(Boolean));
    await closeQuickAdd(p);
    if (miss.length || rowAndSub.join() !== '1,1' || !qaInputs.includes('새 할 일 제목')) throw new Error(`없음 ${miss}, 행·하위 줄 노드 ${rowAndSub}, INPUT 이름 ${qaInputs}`);
    return `3장 새 이름 모두 있음(역할·정확 일치), 「Write report 열기」·「하위 Research 열기」 한 노드씩, INPUT aria-label: 부모 검색 화면 ${searchInputLabel.join(',')} / 빠른 추가 ${qaInputs.join(',')}`;
  }, p);

  await c2.close();
  await ctx.close();
}

// ---------------------------------------------------------------------------------------------------
// 계정 ②: A10 한도(B98·B97·전체 보기 서버 거절), A31 한도 연결
async function account2() {
  const acc = await signup('a2');
  const t = acc.token;
  await setVisible(t);
  const inb = (await rest(t, 'lists?select=id&is_inbox=eq.true')).json[0];
  const b98 = await ins(t, 'lists', { name: 'B98', sort_order: 1 });
  const b97 = await ins(t, 'lists', { name: 'B97', sort_order: 2 });
  const done = await ins(t, 'tasks', { title: 'b98완료', list_id: b98.id, sort_order: 0 });
  const r1 = await rpc(t, 'set_task_status', { p_task_id: done.id, p_expected_version: done.version, p_new_status: 'completed', p_completed_at: new Date().toISOString() });
  if (!r1.ok) info('A10', `준비 R1 HTTP ${r1.status} ${r1.text.slice(0, 120)}`);
  await ins(t, 'tasks', Array.from({ length: 98 }, (_, i) => ({ title: `b98-${String(i).padStart(2, '0')}`, list_id: b98.id, sort_order: i + 1 })));
  await ins(t, 'tasks', Array.from({ length: 97 }, (_, i) => ({ title: `b97-${String(i).padStart(2, '0')}`, list_id: b97.id, sort_order: i + 1 })));
  const mover = await ins(t, 'tasks', { title: 'Mover', list_id: inb.id, sort_order: 1 });
  const { ctx: c0, p: login } = await newPage('a2-login');
  await L.login(login, acc.email, acc.password, openFlutter);
  await sleep(1500);
  const state = await c0.storageState();
  await c0.close();
  const { ctx, p } = await newPage('a2', { state, h: 900 });
  await L.openLoggedIn(p, openFlutter);
  await sleep(2000);
  await check('A10', async () => {
    const out = [];
    // (1) B98: 막힘
    await goList(p, 'B98');
    await D.openDetailByRow(p, 'b98-00', { verify: true });
    const n0 = net.inserts.length;
    await saveAndNew(p, { expectNew: false });
    const toast1 = await waitToast(p, LIMIT_TEXT, 5000);
    await sleep(2000);
    const still = await fieldValue(p, '상세 제목');
    const c1 = await openCount(t, b98.id);
    const newIns1 = net.inserts.length - n0;
    await closeBy(p, 'back');
    out.push(`(1) B98: 안내 「${toast1 ? LIMIT_TEXT : await toastNow(p)}」 ${toast1}, 상세 그대로 「${still}」, 서버 미완료 ${c1}, 새 넣기 ${newIns1}`);
    if (!toast1 || still !== 'b98-00' || c1 !== 98 || newIns1) throw new Error(out.join(' / '));
    // (2) B97: 만들어짐(경계)
    await goList(p, 'B97');
    await D.openDetailByRow(p, 'b97-00', { verify: true });
    const s2 = await saveAndNew(p);
    const c2 = await waitSrv(async () => (await openCount(t, b97.id)) === 98);
    await closeBy(p, 'back');
    const pr2 = await purgedOnServer(t, s2.id);
    out.push(`(2) B97: 새 상세(포커스 ${s2.focus})·서버 미완료 98 ${c2.ok} → 닫으면 정리 ${pr2.ok}`);
    if (!s2.focus || !c2.ok || !pr2.ok) throw new Error(out.join(' / '));
    // (3) 전체 보기에서 연 b98-00: 로컬 통과 → 서버 T5 거절 → 로컬 행 지움·안내·상세 닫힘
    await goList(p, '전체');
    await D.openDetailByRow(p, 'b98-00', { verify: true });
    const n3 = net.inserts.length;
    await openInner(p);
    await mi(p, '저장 후 추가').click();
    const opened = await until(async () => (await activeName(p)) === '상세 제목' && (await tb(p, '상세 제목').inputValue()) === '', 6000, 60);
    const toast3 = await waitToast(p, LIMIT_TEXT, SYNC_WAIT);
    const closed3 = await until(async () => (await detailCount(p)) === 0, 8000, 100);
    const id3 = net.inserts.slice(n3).map((x) => x.id)[0];
    await sleep(3000);
    const c3 = await openCount(t, b98.id);
    const srv3 = id3 ? await taskById(t, id3, 'id') : null;
    await goList(p, 'B98');
    const localGone = await until(async () => (await p.getByRole('button', { name: '제목 없음 열기', exact: true }).count()) === 0, 6000);
    out.push(`(3) 전체 보기: 새 상세 열림 ${opened.ok}, 넣기 ${id3 ? 1 : 0}건 → 「상세 안내」 한도 문구 ${toast3} → 상세 닫힘 ${closed3.ok}, 서버 미완료 ${c3}·그 행 ${srv3 ? '있음' : '없음'}, B98 목록 빈 행 없음 ${localGone.ok}`);
    if (!opened.ok || !id3 || !toast3 || !closed3.ok || c3 !== 98 || srv3 || !localGone.ok) throw new Error(out.join(' / '));
    return out.join(' / ');
  }, p);
  await check('A31-limit', async () => {
    await goList(p, '기본함');
    await D.openDetailByRow(p, 'Mover', { verify: true });
    await openMoreSheet(p); await mi(p, '부모 작업 연결').click(); await sleep(1000);
    await typeField(p, tb(p, '부모 검색'), 'b98-01', { delay: 20 }); await sleep(700);
    const listed = await p.getByRole('button', { name: /^부모 후보 / }).evaluateAll((ns) => ns.map((n) => `${n.getAttribute('aria-label')}:${n.getAttribute('aria-selected')}`));
    await btn(p, '부모 후보 b98-01').click(); await sleep(400);
    const selNow = await btn(p, '부모 후보 b98-01').getAttribute('aria-current').catch(() => null);
    const confirmDisabled = await btn(p, '부모 연결 확인').getAttribute('aria-disabled').catch(() => null);
    await btn(p, '부모 연결 확인').click();
    const seenToasts = new Set();
    const tl = (await until(async () => { const x = await toastNow(p); if (x) seenToasts.add(x); return x && x.includes(LIMIT_TEXT); }, 5000, 50)).ok;
    await shot(p, 'a31-limit-after-confirm');
    const stillOpen = await byLabel(p, '부모 연결 화면').count();
    info('A31-limit', `후보 ${listed.join(',')}, 고른 뒤 선택 ${selNow}·✓ aria-disabled ${confirmDisabled}, 본 안내 ${[...seenToasts].join(' | ') || '없음'}`);
    await sleep(2500);
    const sv = await taskById(t, mover.id, 'parent_id,list_id');
    const c = await openCount(t, b98.id);
    await p.keyboard.press('Escape'); await sleep(600);
    await closeBy(p, 'back').catch(() => {});
    if (!tl || !stillOpen || sv.parent_id || sv.list_id !== inb.id || c !== 98) throw new Error(`안내 ${tl}, 화면 열림 ${stillOpen}, 서버 ${JSON.stringify(sv)}, B98 미완료 ${c}`);
    return `Mover(기본함) → b98-01(B98, 미완료 98) 연결: 한도 문구, 화면 열린 채, 서버 parent·list 그대로, B98 미완료 98`;
  }, p);
  await ctx.close();
}

// ---------------------------------------------------------------------------------------------------
try {
  if (!FULL) {
    await basic();
  } else {
    for (const [k, fn] of [['1', account1], ['2', account2]]) {
      if (!ONLY.includes(k)) continue;
      try { await fn(); } catch (e) { fail(`ACC${k}`, `계정 ${k} 진행 중단: ${first(e)}`); }
    }
  }
} catch (e) {
  fail('RUN', `진행 실패: ${first(e)}`);
}
if (D.rowScrollLog.length) {
  writeFileSync(join(ART, `${PFX}-rowscroll.json`), JSON.stringify(D.rowScrollLog, null, 1));
  info('ROWSCROLL', `화면 밖이라 굴려 찾은 행 ${D.rowScrollLog.length}건 → artifacts/${PFX}-rowscroll.json`);
}
writeFileSync(join(ART, `${PFX}-net.json`), JSON.stringify(net, null, 1));
if (pageErrors.length) {
  writeFileSync(join(ART, `${PFX}-pageerrors.txt`), pageErrors.join('\n\n'));
  fail('PE', `페이지 예외 ${pageErrors.length}건 → artifacts/${PFX}-pageerrors.txt`);
} else pass('A4', '페이지 예외 0');
info('TOAST', `안내를 찾은 방식: 이름 「상세 안내」 ${toastKinds.labeled}번, 이름 없이 글자 「상세 안내 …」 ${toastKinds.textOnly}번`);
await browser.close();
process.exit(failed ? 1 : 0);
