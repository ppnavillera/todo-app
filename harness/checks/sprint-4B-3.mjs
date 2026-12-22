// 스프린트 4B-3 웹 E2E 검사 (평가자 작성). 계약 harness/contracts/sprint-4B-3.md 4장의 [W]·[R] 기준.
//
// 기본 실행(run-all.sh): 새 계정 0, TEST_EMAIL. A9(접근성 켠 웹 「#」 포커스 상시 시험, 411·1280)만 돈다.
//   후보를 만들려고 임시 태그 하나를 REST 로 만들고 끝에 지운다(「읽기 전용」의 유일한 예외, 계약 R6). 첨부·요금제는 건드리지 않는다.
// SPRINT4B3_FULL=1: 계약 5장 순서로 A10~A34·A43·A44 (TEST_EMAIL ① 첨부, TEST_EMAIL_2 ② 는 A33 에서 읽기·거절만).
//   SPRINT4B3_CHECKS=A10,A11 처럼 주면 그 기준만. SPRINT4B3_PFX 로 로그·화면 이름 앞부분을 바꾼다.
// - 서버 확인은 anon 키 + 사용자 토큰만(service role 금지). 계정 값·토큰·서명 주소의 token= 값은 출력·저장하지 않는다(가림).
// - 시작·끝(끝은 finally)에 ① 의 24시간 안 첨부 행·객체를 지우고 요금제를 시작 때 값으로 되돌린다(A43).
// 출력: 기준 하나당 `PASS|FAIL|INFO <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.

import { writeFileSync, readFileSync, mkdtempSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { deflateSync } from 'node:zlib';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';

const FULL = process.env.SPRINT4B3_FULL === '1';
console.log(`MODE ${FULL ? 'FULL' : 'BASIC'}`);
const { sleep, until, first, btn, SEL, ART, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { rest, ins, patch, rpc } = R;
const PFX = process.env.SPRINT4B3_PFX ?? 'sprint-4B-3';
const ONLY_CHECKS = process.env.SPRINT4B3_CHECKS ? process.env.SPRINT4B3_CHECKS.split(',') : null;
const DAILY_TEXT = (n, l) => `죄송합니다, 오늘은 ${n}개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: ${l}개)`;
const PER_TASK_TEXT = '죄송합니다. 해당 할 일의 첨부파일의 개수가 이미 초과되었습니다.';
const T = { offline: '연결이 없어 첨부할 수 없습니다.', failed: '첨부하지 못했습니다.', open: '파일을 열 수 없습니다.', big: '파일이 너무 큽니다. 최대 10MB 까지 첨부할 수 있습니다.' };

let failed = 0;
const pageErrors = [];
const consoleLines = [];
const logLines = [];
const redact = (s) => String(s).replace(/token=[^&\s"']+/g, 'token=<가림>').replace(/eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]+/g, '<JWT 가림>');
const out = (line) => { const l = redact(line); console.log(l); logLines.push(l); };
const pass = (id, m) => out(`PASS ${id} ${m}`);
const fail = (id, m) => { failed++; out(`FAIL ${id} ${m}`); };
const info = (id, m) => out(`INFO ${id} ${m}`);
process.on('unhandledRejection', (e) => fail('A4', `처리되지 않은 거절: ${first(e)}`));
async function shot(page, name) { await page.screenshot({ path: join(ART, `${PFX}-${name}.png`) }).catch(() => {}); return `harness/checks/artifacts/${PFX}-${name}.png`; }
async function check(id, fn, page) {
  if (ONLY_CHECKS && !ONLY_CHECKS.includes(id)) return;
  try { pass(id, await fn()); } catch (e) { fail(id, `${first(e)}${page ? ' → ' + (await shot(page, 'fail-' + id.toLowerCase().replace(/[^a-z0-9]+/g, '-'))) : ''}`); }
}

// ---- 네트워크 기록 ----
const net = { att: [], sign: [], upload: [], purge: [], tasksIns: [] };
function track(page, tag) {
  page.on('pageerror', (e) => pageErrors.push(redact(`[${tag}] ${new Date().toISOString()}\n${String(e.stack ?? e.message)}`)));
  page.on('console', (m) => consoleLines.push(`[${tag}] ${m.type()} ${m.text()}`));
  page.on('request', (r) => {
    const u = r.url();
    if (!u.startsWith(E.url)) return;
    const rec = { t: Date.now(), tag, m: r.method() };
    if (/\/rest\/v1\/attachments/.test(u)) { if (r.method() === 'GET') (net.attGet ??= []).push(rec); else net.att.push(rec); }  // GET 은 동기화 당겨오기라 첨부 흐름 요청에서 뺀다
    if (/\/storage\/v1\/object\/sign\//.test(u)) net.sign.push(rec);
    if (/\/storage\/v1\/object\/attachments\//.test(u) && r.method() === 'POST') net.upload.push(rec);
    if (/\/rest\/v1\/rpc\/purge_tasks/.test(u)) net.purge.push(rec);
    if (r.method() === 'POST' && /\/rest\/v1\/tasks(\?|$)/.test(u)) { try { for (const row of [].concat(JSON.parse(r.postData() || 'null') ?? [])) if (row?.id) net.tasksIns.push({ ...rec, id: row.id }); } catch { /* 본문 아님 */ } }
  });
  page.setDefaultTimeout(L.STEP_LIMIT);
}
const storageReqs = () => net.att.length + net.sign.length + net.upload.length;

let browser = await chromium.launch();
async function newPage(tag, { w = 1280, h = 900, state, dpr, br } = {}) {
  const ctx = await (br ?? browser).newContext({ viewport: { width: w, height: h }, deviceScaleFactor: dpr ?? (w < 600 ? 2.625 : 1), ...(state ? { storageState: state } : {}) });
  const p = await ctx.newPage();
  track(p, tag);
  return { ctx, p };
}

// ---- 화면 도우미 ----
const tb = (p, name) => p.getByRole('textbox', { name, exact: true }).first();
const mi = (p, name) => p.getByRole('menuitem', { name, exact: true });
// 2회차(2026-12-22 사람 결정): ⋮ 「첨부」는 카드(menuitem)가 아니라 가운데 대화상자(button). 「열리지 않았다」는 두 모양을 다 센다.
const dlgCount = async (p) => (await btn(p, '사진 선택').count()) + (await btn(p, '파일').count()) + (await btn(p, '취소').count());
const chooserUi = async (p) => (await mi(p, '사진 선택').count()) + (await mi(p, '파일').count()) + (await dlgCount(p));
async function openAttachDialog(p) {
  await openMoreSheet(p); await mi(p, '첨부').click();
  const r = await until(async () => (await dlgCount(p)) === 3, 6000, 80);
  if (!r.ok) throw new Error(`⋮ → 첨부 뒤 대화상자 단추 ${await dlgCount(p)}개(3 이어야 함)`);
  await sleep(500);
}
const byLabel = (p, label) => p.locator(`flt-semantics[aria-label="${label}"]`);
async function focusInput(p) { const r = await until(async () => ['INPUT', 'TEXTAREA'].includes(await p.evaluate(() => document.activeElement?.tagName)), 5000, 80); if (!r.ok) throw new Error('입력 칸에 포커스가 가지 않음'); }
async function typeField(p, loc, text, { delay = 15, clear = true } = {}) {
  await loc.click(); await focusInput(p); await sleep(300);
  if (clear) { await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.press('Backspace'); }
  if (text) await p.keyboard.type(text, { delay });
  return loc.inputValue().catch(() => null);
}
async function toastNow(p) {
  return p.evaluate(() => [...document.querySelectorAll('flt-semantics')].filter((x) => x.getAttribute('aria-label') === '상세 안내' || /^상세 안내\s/.test((x.innerText || '').trim()))
    .map((n) => (n.innerText || '').trim()).filter(Boolean).join(' | ') || null);
}
async function waitToast(p, text, limit = 6000) { const r = await until(async () => { const t = await toastNow(p); return t && t.includes(text) ? t : null; }, limit, 60); return r.ok; }
async function menuOrder(p) {
  return p.getByRole('menuitem').evaluateAll((ns) => ns.map((n) => { const r = n.getBoundingClientRect(); return { l: n.getAttribute('aria-label') || (n.innerText || '').trim(), y: r.y, x: r.x, w: r.width }; })
    .filter((x) => x.w > 0).sort((a, b) => a.y - b.y || a.x - b.x).map((x) => x.l));
}
async function openMoreSheet(p) {
  await btn(p, '상세 더보기').click();
  const r = await until(async () => (await mi(p, '태그').count()) > 0, 5000, 80);
  if (!r.ok) throw new Error('⋮ 시트가 열리지 않음');
  await sleep(400);
}
async function box(loc) { return loc.first().boundingBox(); }
const center = (b) => [Math.round(b.x + b.width / 2), Math.round(b.y + b.height / 2)];
async function goList(p, name) {
  if ((await SEL.row(p, name).count()) === 0 && (await SEL.menuOpen(p).count()) > 0) { await SEL.menuOpen(p).click(); await sleep(700); }
  await SEL.row(p, name).first().click(); await sleep(1300);
}
// 첨부 줄: `첨부 {이름}`(열 수 있음)·`첨부 {이름} 올리는 중`
async function attachLines(p) {
  return p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((n) => ({ l: n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim() || (n.querySelector('flt-semantics') ? '' : (n.innerText || '').trim()), role: n.getAttribute('role') || '', r: n.getBoundingClientRect() }))
    .filter((x) => /^첨부 /.test(x.l) && x.l !== '첨부 추가' && x.l !== '첨부 목록').map((x) => ({ l: x.l, role: x.role, x: x.r.x, y: x.r.y, w: x.r.width, h: x.r.height, width: x.r.width, height: x.r.height })));
}
const fileLines = async (p, name) => (await attachLines(p)).filter((x) => x.l === `첨부 ${name}` || x.l === `첨부 ${name} 올리는 중`);

// ---- 시험 파일 (평가자가 코드로 만든 단색 PNG) ----
function crc32(buf) { let c, crc = 0xffffffff; for (let n = 0; n < buf.length; n++) { c = (crc ^ buf[n]) & 0xff; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crc = (crc >>> 8) ^ c; } return (crc ^ 0xffffffff) >>> 0; }
function chunk(type, data) { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); const td = Buffer.concat([Buffer.from(type), data]); const c = Buffer.alloc(4); c.writeUInt32BE(crc32(td)); return Buffer.concat([len, td, c]); }
export function makePng(w = 24, h = 24, rgb = [40, 120, 200]) {
  const raw = Buffer.alloc((w * 3 + 1) * h);
  for (let y = 0; y < h; y++) { raw[y * (w * 3 + 1)] = 0; for (let x = 0; x < w; x++) raw.set(rgb, y * (w * 3 + 1) + 1 + x * 3); }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
const sha = (b) => createHash('sha256').update(b).digest('hex');

// ---- 저장소 REST (사용자 토큰) ----
const SH = (tok) => ({ apikey: E.anon, Authorization: `Bearer ${tok}` });
async function stSign(tok, path, seconds = 60) {
  const r = await fetch(`${E.url}/storage/v1/object/sign/attachments/${path}`, { method: 'POST', headers: { ...SH(tok), 'Content-Type': 'application/json' }, body: JSON.stringify({ expiresIn: seconds }) });
  const j = await r.json().catch(() => null);
  return { status: r.status, url: j?.signedURL ? `${E.url}/storage/v1${j.signedURL.startsWith('/') ? '' : '/'}${j.signedURL}` : null };
}
async function getBytes(url, headers = {}) { const r = await fetch(url, { headers }); return { status: r.status, buf: Buffer.from(await r.arrayBuffer()) }; }
async function stList(tok, prefix) {
  const r = await fetch(`${E.url}/storage/v1/object/list/attachments`, { method: 'POST', headers: { ...SH(tok), 'Content-Type': 'application/json' }, body: JSON.stringify({ prefix, limit: 1000 }) });
  return { status: r.status, json: await r.json().catch(() => null) };
}
async function stRemove(tok, paths) {
  const r = await fetch(`${E.url}/storage/v1/object/attachments`, { method: 'DELETE', headers: { ...SH(tok), 'Content-Type': 'application/json' }, body: JSON.stringify({ prefixes: paths }) });
  return { status: r.status, json: await r.json().catch(() => null) };
}
async function stUpload(tok, path, buf, ct = 'image/png') {
  const r = await fetch(`${E.url}/storage/v1/object/attachments/${path}`, { method: 'POST', headers: { ...SH(tok), 'Content-Type': ct, 'x-upsert': 'false' }, body: buf });
  return { status: r.status, text: (await r.text()).slice(0, 120) };
}
async function objectHash(tok, path) { const s = await stSign(tok, path); if (!s.url) return { status: s.status, hash: null }; const g = await getBytes(s.url); return { status: g.status, hash: g.status === 200 ? sha(g.buf) : null }; }

// ---- 정규화 (A43) ----
async function plan(tok) { return (await rest(tok, 'entitlements?select=plan')).json?.[0]?.plan ?? null; }
async function attRows(tok, extra = '') { return (await rest(tok, `attachments?select=id,task_id,file_name,mime_type,size,storage_path,deleted_at,created_at${extra}`)).json ?? []; }
async function normalize(tok, uid, why) {
  const since = new Date(Date.now() - 24 * 3600 * 1000 - 60000).toISOString();
  const rows = await attRows(tok, `&created_at=gt.${since}`);
  const foreign = rows.filter((r) => !/^harness-|^att20-|^att19-|^s4b3/.test(r.file_name));
  const paths = rows.map((r) => r.storage_path).filter(Boolean);
  if (paths.length) await stRemove(tok, paths);
  if (rows.length) await rest(tok, `attachments?id=in.(${rows.map((r) => r.id).join(',')})`, { method: 'DELETE' });
  // 행 없이 남은 평가자 객체(고아): {uid}/ 아래를 훑어 행이 없는 객체를 지운다(첨부 기능은 이번이 처음이라 모두 평가자·생성자 시험 몫)
  const left = [];
  const top = await stList(tok, `${uid}/`);
  for (const f of top.json ?? []) {
    const sub = await stList(tok, `${uid}/${f.name}/`);
    for (const o of sub.json ?? []) left.push(`${uid}/${f.name}/${o.name}`);
  }
  const live = new Set((await attRows(tok)).map((r) => r.storage_path));
  const orphan = left.filter((x) => !live.has(x));
  if (orphan.length) await stRemove(tok, orphan);
  const after = (await attRows(tok, `&created_at=gt.${since}`)).length;
  info('A43', `${why}: 24시간 안 첨부 행 ${rows.length}개(평가자 접두사 밖 ${foreign.length}개 ${foreign.map((r) => r.file_name).slice(0, 3).join(',')}) 지움, 행 없는 객체 ${orphan.length}개 지움, 남은 24시간 행 ${after}`);
  return { rows: rows.length, foreign: foreign.length, orphan: orphan.length, after };
}

// ================================================================================================
// 기본 실행: A9
async function quickAddFocus(id, tok, { widths = [[1280, 900], [411, 840]], br, url } = {}) {
  const stamp = String(Date.now() % 100000);
  const tagName = `abc${stamp}`;
  const tag = await ins(tok, 'tags', { name: tagName, sort_order: 900 });
  const res = [];
  try {
    for (const [w, h] of widths) {
      const { ctx, p } = await newPage(`${id}-${w}`, { w, h, br });
      try {
        await L.login(p, E.email, E.password, openFlutter);
        await goList(p, '기본함');
        await btn(p, '빠른 추가 열기').click();
        await until(async () => (await byLabel(p, '빠른 추가').count()) > 0, 5000, 80); await sleep(600);
        const qa = tb(p, '새 할 일 제목');
        await typeField(p, qa, '');
        // 단추 뒤 0·20·40·60ms 는 측정만(Q128)
        for (const gap of [0, 20, 40, 60, 150]) {
          await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.press('Backspace');
          await btn(p, '빠른 추가 태그').click();
          await sleep(gap);
          await p.keyboard.type('abc', { delay: 15 }); await sleep(400);
          const v = await p.evaluate(() => document.activeElement && 'value' in document.activeElement ? document.activeElement.value : null);
          const tagName0 = await p.evaluate(() => document.activeElement?.tagName);
          res.push({ w, step: `「#」 단추 뒤 ${gap}ms abc`, v, active: tagName0, judged: gap >= 150 });
        }
        // 후보(임시 태그)를 좌표로 누르고 이어 친다
        const cand = btn(p, `빠른 추가 태그 후보 ${tagName}`);
        const ok = await until(async () => (await cand.count()) > 0, 4000, 80);
        if (ok.ok) {
          const b = await box(cand);
          await p.mouse.click(...center(b)); await sleep(500);
          await p.keyboard.type('xy', { delay: 30 }); await sleep(400);
          const v = await p.evaluate(() => document.activeElement && 'value' in document.activeElement ? document.activeElement.value : null);
          res.push({ w, step: '후보 좌표 클릭 뒤 xy', v, active: await p.evaluate(() => document.activeElement?.tagName), judged: true, want: `#${tagName} xy` });
        } else res.push({ w, step: '후보 카드 없음', v: null, judged: true, want: 'card' });
        await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.press('Backspace');
        await p.keyboard.press('Escape'); await sleep(500);
      } finally { await ctx.close(); }
    }
  } finally {
    await rest(tok, `tags?id=eq.${tag.id}`, { method: 'DELETE' });
  }
  writeFileSync(join(ART, `${PFX}-${id.toLowerCase()}.json`), JSON.stringify(res, null, 1));
  const bad = res.filter((x) => x.judged && (x.want ? x.v !== x.want : !(x.v ?? '').endsWith('#abc')) || (x.judged && x.active !== 'INPUT'));
  const measured = res.filter((x) => !x.judged).map((x) => `${x.w} ${x.step}「${x.v}」`).join(' ; ');
  if (bad.length) throw new Error(`손실·포커스 이탈 ${bad.map((x) => `${x.w} ${x.step} 「${x.v}」 ${x.active}`).join(' ; ')} (측정만: ${measured})`);
  return `판정 ${res.filter((x) => x.judged).length}건 손실 0·activeElement INPUT(150ms 뒤 「#abc」, 후보 좌표 클릭 뒤 「#${'abc…'} xy」), 측정만(Q128): ${measured} → artifacts/${PFX}-${id.toLowerCase()}.json`;
}

async function basic() {
  const { token } = await R.userToken(E.email, E.password);
  await check('A9', () => quickAddFocus('A9', token));
}

// ================================================================================================
// 풀 실행
async function full() {
  const one = await R.userToken(E.email, E.password);
  const tok = one.token, uid = one.userId;
  const startPlan = await plan(tok);
  const start24 = (await attRows(tok, `&created_at=gt.${new Date(Date.now() - 86400000).toISOString()}`)).length;
  info('A43', `시작: 요금제 ${startPlan}, 24시간 안 첨부 행 ${start24}`);
  const created = { tasks: [], tags: [] };
  const inb = (await rest(tok, 'lists?select=id&is_inbox=eq.true')).json[0];
  const stamp = String(Date.now() % 100000);
  const mk = async (title, extra = {}) => { const t = await ins(tok, 'tasks', { title, list_id: inb.id, sort_order: -900 - created.tasks.length, ...extra }); created.tasks.push(t.id); return t; };
  // 태그 home·important (없으면 만들고 끝에 그것만 지움)
  const tagsNow = ((await rest(tok, 'tags?select=id,name')).json ?? []).map((x) => x.name.toLowerCase());
  for (const [n, so] of [['home', 1], ['important', 2]]) if (!tagsNow.includes(n)) { const t = await ins(tok, 'tags', { name: n, sort_order: so }); created.tags.push(t.id); }
  const tmp = mkdtempSync(join(tmpdir(), 's4b3-'));
  const PNG = makePng(24, 24, [40, 120, 200]);
  const PNG2 = makePng(20, 20, [200, 80, 40]);
  writeFileSync(join(tmp, 'harness-attach-web.png'), PNG);
  const fileSpec = (name, buf, mimeType = 'image/png') => ({ name, mimeType, buffer: buf });
  let state = null;
  const P = { ctx: null, p: null };
  try {
    await check('A43-start', async () => { const r = await normalize(tok, uid, '시작 정규화'); await rpc(tok, 'set_plan', { p_new_plan: 'free' }); const pl = await plan(tok); if (pl !== 'free' || r.after !== 0) throw new Error(`요금제 ${pl}, 남은 24시간 행 ${r.after}`); return `시작 요금제 ${startPlan} 기록 → free, 24시간 첨부 행 0`; });
    // A5 (2) 버킷 실재(probe)
    await check('A5-probe', async () => {
      const path = `${uid}/probe/${stamp}`;
      const up = await stUpload(tok, path, PNG);
      const h = await objectHash(tok, path);
      const pub = await fetch(`${E.url}/storage/v1/object/public/attachments/${path}`);
      const rm = await stRemove(tok, [path]);
      if (up.status !== 200 || h.hash !== sha(PNG) || pub.status < 400 || rm.status !== 200) throw new Error(`올리기 ${up.status} ${up.text}, 서명 받기 ${h.status}·해시 같음 ${h.hash === sha(PNG)}, 공개 주소 ${pub.status}, 지우기 ${rm.status}`);
      return `비공개 버킷 attachments: 내 {uid}/probe 올리기 200 → 서명 받기 해시 같음 → 공개 주소 ${pub.status} → 지우기 200`;
    });
    const AttA = await mk(`harness-s4b3-AttA-${stamp}`);
    const AttB = await mk(`harness-s4b3-AttB-${stamp}`);
    const AttF = await mk(`harness-s4b3-AttF-${stamp}`);
    ({ ctx: P.ctx, p: P.p } = await newPage('main', { w: 1280, h: 900 }));
    const p = P.p;
    await L.login(p, E.email, E.password, openFlutter);
    state = await P.ctx.storageState();
    await goList(p, '기본함');

    // ---- V15: 카드 시험은 A22 전(무료·하루 0) — A44 (1)(3)(4 일부)·A34 카드 이름 ----
    await check('A44-card', async () => {
      await D.openDetailByRow(p, AttF.title);
      const n0 = storageReqs();
      let fc = 0; const onFc = () => fc++; p.on('filechooser', onFc);
      // (1) 📎 → 카드
      const clip = btn(p, '첨부 추가');
      const cb = await box(clip);
      await clip.click(); await sleep(700);
      const order = await menuOrder(p);
      const fileB = await box(mi(p, '파일')); const photoB = await box(mi(p, '사진 선택'));
      const above = fileB && photoB && fileB.y + fileB.height <= cb.y + 2 && photoB.y < fileB.y;
      await p.keyboard.press('Escape'); await sleep(600);
      const afterEsc = { card: await mi(p, '파일').count(), detail: await D.detailOpenCount(p) };
      await clip.click(); await sleep(700);
      await p.mouse.click(640, 60); await sleep(700);
      const afterOut = { card: await mi(p, '파일').count(), detail: await D.detailOpenCount(p) };
      p.off('filechooser', onFc);
      const bad = JSON.stringify(order) !== '["사진 선택","파일"]' || !above || afterEsc.card || afterEsc.detail !== 1 || afterOut.card || afterOut.detail !== 1 || fc || storageReqs() !== n0;
      const msg = `📎 → 카드 줄 ${order.join('·')}(위→아래), 📎 위 ${!!above}(📎 y ${Math.round(cb.y)}, 파일 아래 끝 ${fileB && Math.round(fileB.y + fileB.height)}), Esc 뒤 카드 ${afterEsc.card}·상세 ${afterEsc.detail}, 밖 클릭 뒤 카드 ${afterOut.card}·상세 ${afterOut.detail}, filechooser ${fc}, 첨부·저장소 요청 ${storageReqs() - n0}`;
      if (bad) throw new Error(msg);
      return msg;
    }, p);
    await check('A44-dialog', async () => {
      // (3) ⋮ → 첨부 → 가운데 대화상자. 폭 1280(패널)·500·411(시트). 취소·바깥·Esc 는 대화상자만 닫는다. 줄은 닫고 선택 창.
      const res = [];
      for (const [w, h] of [[1280, 900], [500, 900], [411, 862]]) {
        const { ctx: cd, p: q } = await newPage(`dlg-${w}`, { w, h, state });
        try {
          await L.openLoggedIn(q, openFlutter); await goList(q, '기본함'); await D.openDetailByRow(q, AttF.title);
          let fc = 0; const onFc = () => fc++; q.on('filechooser', onFc); const n0 = storageReqs();
          const how = {};
          for (const way of ['취소', '바깥', 'Esc']) {
            await openAttachDialog(q);
            if (way === '취소') {
              const b = {}; for (const k of ['사진 선택', '파일', '취소']) b[k] = await box(btn(q, k));
              const sheetGone = (await mi(q, '태그').count()) === 0, card = await mi(q, '파일').count();
              const titleNodes = await q.evaluate(() => [...document.querySelectorAll('flt-semantics')].filter((n) => !n.querySelector('flt-semantics') && (n.getAttribute('aria-label') || n.innerText || n.textContent || '').trim() === '첨부' && n.getBoundingClientRect().width > 0).map((n) => n.outerHTML.slice(0, 200)));
              const dlgDom = await q.evaluate(() => { const b = [...document.querySelectorAll('flt-semantics[role="button"]')].find((n) => (n.getAttribute('aria-label') || n.innerText || '').trim() === '취소'); let x = b; for (let i = 0; i < 6 && x?.parentElement; i++) x = x.parentElement.closest('flt-semantics') ?? x; return x ? x.outerHTML.replace(/style="[^"]*"/g, '').slice(0, 2500) : null; });
              writeFileSync(join(ART, `${PFX}-dialog-dom-${w}.html`), String(dlgDom));
              const title = titleNodes.length > 0;
              const noName = await q.evaluate(() => [...document.querySelectorAll('flt-semantics[role="button"]')].filter((n) => n.getBoundingClientRect().width > 0 && !(n.getAttribute('aria-label') || n.innerText || '').trim()).length);
              const cx = b['파일'].x + b['파일'].width / 2;
              const vert = b['사진 선택'].y < b['파일'].y && b['파일'].y < b['취소'].y;
              const right = b['취소'].x > cx;
              const f = await shot(q, `dialog-${w}`);
              if (!sheetGone || card || !title || noName || Math.abs(cx - w / 2) > 1.5 || !vert || !right) throw new Error(`${w}: 시트 닫힘 ${sheetGone}, 카드 ${card}, 제목 노드 ${title}, 이름 없는 단추 ${noName}, 줄 가운데 x ${cx}(화면 ${w / 2}), 순서 ${vert}, 취소 오른쪽 ${right} → ${f}`);
              res.push(`${w}: 단추 셋·제목·가운데 x ${cx}·취소 오른쪽 아래`);
              await btn(q, '취소').click();
            } else if (way === '바깥') await q.mouse.click(w / 2, 20); else await q.keyboard.press('Escape');
            await sleep(900);
            how[way] = { ui: await chooserUi(q), detail: await D.detailOpenCount(q), toast: await toastNow(q) };
          }
          const badWay = Object.entries(how).filter(([, v]) => v.ui || v.detail !== 1 || v.toast);
          if (badWay.length || fc || storageReqs() !== n0) throw new Error(`${w}: ${JSON.stringify(how)}, filechooser ${fc}, 요청 ${storageReqs() - n0}`);
          q.off('filechooser', onFc);
          const acc = {};
          for (const k of ['사진 선택', '파일']) {
            await openAttachDialog(q);
            const [c] = await Promise.all([q.waitForEvent('filechooser', { timeout: 8000 }), btn(q, k).click()]);
            acc[k] = (await c.element().getAttribute('accept')) ?? ''; await sleep(500);
            const ui = await chooserUi(q); await c.setFiles([]); await sleep(1000);
            if (ui || await toastNow(q) || (await attachLines(q)).length) throw new Error(`${w} ${k}: 선택 창 뒤 남은 창 ${ui}, 안내 ${await toastNow(q)}`);
          }
          if (!/image\/\*/.test(acc['사진 선택']) || /image/.test(acc['파일'])) throw new Error(`${w} accept ${JSON.stringify(acc)}`);
          // 태그 칸이 열린 채 ⋮ → 첨부: 치던 글이 남는가 (Q140)
          await btn(q, '태그 입력').first().click(); await sleep(600); await typeField(q, tb(q, '태그'), 'zz', { delay: 40, clear: false }); await sleep(300);
          const val = () => q.evaluate(() => [...document.querySelectorAll('input,textarea')].map((x) => x.value).includes('zz'));
          const v0 = await val(); await openAttachDialog(q); await btn(q, '취소').click(); await sleep(900); const v1 = await val(); await shot(q, `dialog-tagtext-${w}`);
          res.push(`${w}: 세 닫기 무해, accept ${JSON.stringify(acc)}, 태그 글 앞 ${v0}·뒤 ${v1}`);
          if (storageReqs() !== n0) throw new Error(`${w} 요청 ${storageReqs() - n0}`);
        } finally { await cd.close(); }
      }
      return res.join(' / ');
    });
    await check('A44-accept', async () => {
      // (2) 사진 선택 → filechooser accept 에 image/* (고르지 않고 취소), 파일 → accept 비었음 (취소)
      const clip = btn(p, '첨부 추가');
      await clip.click(); await sleep(700);
      const [fc1] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), mi(p, '사진 선택').click()]);
      const acc1 = await fc1.element().getAttribute('accept');
      await fc1.setFiles([]); await sleep(1500);
      await clip.click(); await sleep(700);
      const [fc2] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), mi(p, '파일').click()]);
      const acc2 = await fc2.element().getAttribute('accept');
      const multi = await fc2.isMultiple();
      const n0 = storageReqs();
      await fc2.setFiles([]); await sleep(2000);
      const t = await toastNow(p);
      const lines = await attachLines(p);
      if (!/image\/\*/.test(acc1 ?? '') || (acc2 && acc2 !== '*' && acc2 !== '') || multi || storageReqs() !== n0 || lines.length || (t && /첨부|파일/.test(t))) throw new Error(`사진 선택 accept 「${acc1}」, 파일 accept 「${acc2}」, 여럿 ${multi}, 취소 뒤 요청 ${storageReqs() - n0}·줄 ${lines.length}·안내 ${t}`);
      return `사진 선택 → filechooser accept 「${acc1}」, 파일 → accept 「${acc2 ?? '(없음)'}」·여럿 ${multi}, 둘 다 취소(setFiles([])) → 안내·줄·첨부 요청 0 (A27 (2) 취소 겸함)`;
    }, p);
    await check('A34-names', async () => {
      const clip = btn(p, '첨부 추가');
      const clipNode = await p.evaluate(() => [...document.querySelectorAll('flt-semantics[role="button"]')].some((n) => (n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim()) === '첨부 추가'));
      await clip.click(); await sleep(700);
      const r = await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].filter((n) => n.getBoundingClientRect().width > 0).map((n) => ({ role: n.getAttribute('role') || '', l: (n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim()), t: (n.innerText || '').trim() })));
      await p.keyboard.press('Escape'); await sleep(500);
      const has = (role, l) => r.some((x) => x.role === role && (x.l === l || x.t === l));
      const noName = r.filter((x) => x.role === 'button' && !x.l && !x.t).length;
      const ok = clipNode && has('menuitem', '사진 선택') && has('menuitem', '파일');
      if (!ok || noName) throw new Error(`첨부 추가 단추 ${clipNode}, 카드 menuitem 사진 선택 ${has('menuitem', '사진 선택')}·파일 ${has('menuitem', '파일')}, 이름 없는 단추 ${noName}`);
      return `켠 빌드: button 「첨부 추가」, 카드 menuitem 「사진 선택」·「파일」, 화면의 이름 없는 role=button 0`;
    }, p);
    await D.closeDetail(p).catch(() => {});

    // ---- A26 실패 두 갈래(하루 미소진) ----
    await check('A26', async () => {
      await D.openDetailByRow(p, AttA.title);
      const res = [];
      // (1) 저장소 올리기만 abort
      await p.route('**/storage/v1/object/attachments/**', (route) => route.request().method() === 'POST' ? route.abort() : route.continue());
      await btn(p, '첨부 추가').click(); await sleep(700);
      let [fc] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), mi(p, '파일').click()]);
      await fc.setFiles(fileSpec('harness-attach-fail1.png', PNG));
      const t1 = await waitToast(p, T.failed, 15000);
      await p.unroute('**/storage/v1/object/attachments/**');
      const l1 = await fileLines(p, 'harness-attach-fail1.png');
      const s1 = await until(async () => (await attRows(tok, `&task_id=eq.${AttA.id}`)).length === 0, SYNC_WAIT, 400);
      res.push(`(1) 올리기 abort → 안내 ${t1}, 줄 ${l1.length}, 서버 행 0 ${s1.ok}`);
      // (2) 올리기 중 오프라인 → 복구 뒤 서버 0
      await sleep(1500);
      await p.route('**/storage/v1/object/attachments/**', async (route) => { if (route.request().method() !== 'POST') return route.continue(); await sleep(2500); await P.ctx.setOffline(true); await route.abort('internetdisconnected').catch(() => {}); });
      await btn(p, '첨부 추가').click(); await sleep(700);
      [fc] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), mi(p, '파일').click()]);
      await fc.setFiles(fileSpec('harness-attach-fail2.png', PNG));
      const uploading = await until(async () => (await fileLines(p, 'harness-attach-fail2.png')).some((x) => /올리는 중$/.test(x.l)), 4000, 60);
      const t2 = await waitToast(p, T.failed, 20000);
      const l2 = await fileLines(p, 'harness-attach-fail2.png');
      const rowsOffline = (await attRows(tok, `&task_id=eq.${AttA.id}`)).length;
      await p.unroute('**/storage/v1/object/attachments/**');
      await P.ctx.setOffline(false);
      const s2 = await until(async () => (await attRows(tok, `&task_id=eq.${AttA.id}`)).length === 0, SYNC_WAIT + 15000, 500);
      await sleep(3000);
      const s2b = (await attRows(tok, `&task_id=eq.${AttA.id}`)).length;
      res.push(`(2) 올리는 중 줄 보임 ${uploading.ok} → 오프라인 → 안내 ${t2}, 줄 ${l2.length}, 오프라인 동안 서버 행 ${rowsOffline}, 복구 뒤 서버 행 0 ${s2.ok}(${s2.ms}ms, 3초 뒤 다시 ${s2b})`);
      const lst = await stList(tok, `${uid}/${AttA.id}/`);
      res.push(`(3) 남은 객체 ${(lst.json ?? []).length}개(있으면 고아 객체 — 알려진 한계)`);
      if (!t1 || l1.length || !s1.ok || !t2 || l2.length || !s2.ok || s2b) throw new Error(res.join(' / '));
      return res.join(' / ');
    }, p);

    // ---- A27 오프라인·크기 (하루 미소진) ----
    await check('A27', async () => {
      const res = [];
      let fc = 0; const onFc = () => fc++; p.on('filechooser', onFc);
      await P.ctx.setOffline(true); await sleep(800);
      const n0 = storageReqs();
      await openMoreSheet(p); await mi(p, '첨부').click();
      const to1 = await waitToast(p, T.offline, 5000);
      await sleep(1500);
      const card1 = await chooserUi(p);
      await btn(p, '첨부 추가').click();
      const to2 = await waitToast(p, T.offline, 5000);
      await sleep(2000);
      const card2 = await chooserUi(p);
      await P.ctx.setOffline(false); await sleep(1500);
      res.push(`(1) 오프라인 ⋮→첨부 안내 ${to1}·카드 ${card1}, 📎 안내 ${to2}·카드 ${card2}, filechooser ${fc}, 첨부·저장소 요청 ${storageReqs() - n0}`);
      p.off('filechooser', onFc);
      // (3) 10 MiB + 1
      const big = Buffer.alloc(10 * 1024 * 1024 + 1, 7);
      const n1 = storageReqs();
      await btn(p, '첨부 추가').click(); await sleep(700);
      const [c] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), mi(p, '파일').click()]);
      await c.setFiles(fileSpec('harness-attach-big.bin', big, 'application/octet-stream'));
      const to3 = await waitToast(p, T.big, 8000);
      await sleep(1500);
      const l3 = await fileLines(p, 'harness-attach-big.bin');
      res.push(`(3) 10 MiB+1 → 안내 「${T.big}」 ${to3}, 줄 ${l3.length}, 첨부·저장소 요청 ${storageReqs() - n1}`);
      if (!to1 || card1 || !to2 || card2 || fc || storageReqs() - n0 - (storageReqs() - n1) !== 0 || !to3 || l3.length || storageReqs() !== n1) throw new Error(res.join(' / '));
      return res.join(' / ') + ' / (2) 취소는 A44-accept 에서 봄. 첨부는 온라인 전용(Q122 (1), 「로컬 먼저」의 예외)';
    }, p);

    // ---- A22 하루 첫 업로드 (⋮ 경로, 1280 패널) ----
    let attA = null;
    await check('A22', async () => {
      if (!(await D.detailOpenCount(p))) await D.openDetailByRow(p, AttA.title);
      const n0 = storageReqs();
      // 올리는 중 줄을 보려고 올리기를 1.5초 늦춘다
      await p.route('**/storage/v1/object/attachments/**', async (route) => { if (route.request().method() === 'POST') await sleep(3000); await route.continue(); });
      await openAttachDialog(p);
      const [fc] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), btn(p, '파일').click()]);
      await fc.setFiles(join(tmp, 'harness-attach-web.png'));
      await sleep(500);
      await shot(p, 'attach-uploading');
      const upDom = await p.evaluate(() => [...document.querySelectorAll('flt-semantics')].filter((n) => /올리는|harness-attach-web/.test((n.getAttribute('aria-label') || '') + ' ' + (n.innerText || ''))).map((n) => `${n.getAttribute('role')}|${n.getAttribute('aria-label')}|${(n.innerText || '').trim().slice(0, 60)}`));
      info('A22', `올리는 중(0.5초) DOM: ${JSON.stringify(upDom)} → harness/checks/artifacts/${PFX}-attach-uploading.png`);
      let maxSame = 0, sawUp = false, sawOpenWhileUp = false;
      const r = await until(async () => {
        const ls = await fileLines(p, 'harness-attach-web.png');
        maxSame = Math.max(maxSame, ls.length);
        if (ls.some((x) => /올리는 중$/.test(x.l))) { sawUp = true; if (ls.some((x) => !/올리는 중$/.test(x.l))) sawOpenWhileUp = true; }
        return ls.length === 1 && ls[0].l === '첨부 harness-attach-web.png' ? ls[0] : null;
      }, 20000, 50);
      await p.unroute('**/storage/v1/object/attachments/**');
      const up = sawUp && maxSame === 1 && !sawOpenWhileUp;
      const rows = await attRows(tok, `&task_id=eq.${AttA.id}`);
      const row = rows[0];
      const okRow = rows.length === 1 && row.file_name === 'harness-attach-web.png' && row.mime_type === 'image/png' && Number(row.size) === PNG.length && row.storage_path === `${uid}/${AttA.id}/${row.id}` && !row.deleted_at;
      const skew = row ? Math.abs(Date.parse(row.created_at) - Date.now()) : null;
      const h = row ? await objectHash(tok, row.storage_path) : {};
      const day = (await attRows(tok, `&created_at=gt.${new Date(Date.now() - 86400000).toISOString()}`)).length;
      attA = row;
      await shot(p, 'attach-ok');
      const msg = `⋮→첨부→대화상자 파일→filechooser → 줄 「첨부 harness-attach-web.png」 ${r.ok}(${r.ms}ms), 올리는 중 줄 먼저 ${sawUp}·같은 이름 줄 최대 ${maxSame}·올리는 중에 열 수 있는 줄 ${sawOpenWhileUp}, 서버 행 ${JSON.stringify(row ? { ...row, id: 'x', task_id: 'x', storage_path: row.storage_path === `${uid}/${AttA.id}/${row.id}` ? '{uid}/{task}/{id}' : 'DIFF' } : null)}, created_at 과 지금 차 ${skew}ms, 객체 해시 같음 ${h.hash === sha(PNG)}, 하루 업로드 수 ${day}, 요청 ${storageReqs() - n0}`;
      if (!r.ok || !up || !okRow || h.hash !== sha(PNG) || day !== 1) throw new Error(msg);
      return msg + ' → ' + `harness/checks/artifacts/${PFX}-attach-ok.png`;
    }, p);

    // ---- A23·A24 다른 기기에서 보임·열기 (팝업 차단 켠 브라우저) ----
    const br2 = await chromium.launch({ ignoreDefaultArgs: ['--disable-popup-blocking'] });
    try {
      await check('A23-A24', async () => {
        if (!attA) throw new Error('A22 행 없음');
        const { ctx: c2, p: q } = await newPage('dev2', { w: 1280, h: 900, state, br: br2 });
        const res = [];
        try {
          await L.openLoggedIn(q, openFlutter);
          await goList(q, '기본함');
          await D.openDetailByRow(q, AttA.title);
          const seen = await until(async () => (await fileLines(q, 'harness-attach-web.png')).length === 1, SYNC_WAIT, 200);
          res.push(`A23 두 번째 브라우저 줄 보임 ${seen.ok}(${seen.ms}ms)`);
          const line = (await fileLines(q, 'harness-attach-web.png'))[0];
          const [lx, ly] = center(line);
          // (4) 미리 받기: pointerdown 만
          const s0 = net.sign.filter((x) => x.tag === 'dev2').length;
          await q.mouse.move(lx, ly); await q.mouse.down(); await sleep(1200);
          const sPre = net.sign.filter((x) => x.tag === 'dev2').length - s0;
          const pagePromise = c2.waitForEvent('page', { timeout: 8000 }).catch(() => null);
          await q.mouse.up();
          const np = await pagePromise;
          let u = null, bytesOk = false;
          if (np) { await np.waitForLoadState('domcontentloaded').catch(() => {}); u = np.url(); const g = await getBytes(u); bytesOk = g.status === 200 && sha(g.buf) === sha(PNG); await np.close(); }
          const sAll = net.sign.filter((x) => x.tag === 'dev2').length - s0;
          const shapeOk = !!u && new RegExp(`^${E.url.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}/storage/v1/object/sign/attachments/${uid}/${AttA.id}/${attA.id}\\?token=`).test(u);
          res.push(`A24(1)(2)(4) pointerdown 뒤 서명 요청 ${sPre}, 클릭 → 새 탭 ${!!np}·주소 꼴 ${shapeOk}(${redact(u ?? '').replace(E.url, '{프로젝트}').replace(uid, '{uid}').replace(AttA.id, '{task}').replace(attA.id, '{id}')})·받은 바이트 해시 같음 ${bytesOk}, 서명 요청 합계 ${sAll}`);
          // (5) 만료: 그 주소를 61+5초 뒤 다시
          let expired = null;
          if (u) { await sleep(66000); expired = (await getBytes(u)).status; }
          res.push(`A24(5) ${66}초 뒤 같은 주소 ${expired}`);
          // (3) 미리 받은 주소 없이(새 컨텍스트) 서명 1.5초 지연 → 새 탭
          await c2.close();
          const { ctx: c3, p: q3 } = await newPage('dev3', { w: 1280, h: 900, state, br: br2 });
          await L.openLoggedIn(q3, openFlutter);
          await goList(q3, '기본함');
          await D.openDetailByRow(q3, AttA.title);
          await until(async () => (await fileLines(q3, 'harness-attach-web.png')).length === 1, SYNC_WAIT, 200);
          await q3.route('**/storage/v1/object/sign/**', async (route) => { await sleep(1500); await route.continue(); });
          const l3 = (await fileLines(q3, 'harness-attach-web.png'))[0];
          const pp = c3.waitForEvent('page', { timeout: 10000 }).catch(() => null);
          await q3.mouse.click(...center(l3));
          const np3 = await pp;
          res.push(`A24(3) 서명 1.5초 지연(미리 받은 주소 없음) → 새 탭 ${!!np3}`);
          if (np3) await np3.close();
          await c3.close();
          const tokenLogs = consoleLines.filter((x) => /token=/.test(x)).length + pageErrors.filter((x) => /token=/.test(x)).length;
          res.push(`A24(6) 콘솔·페이지 예외의 token= ${tokenLogs}`);
          if (!seen.ok || sPre !== 1 || !np || !shapeOk || !bytesOk || sAll !== 1 || !(expired >= 400) || !np3 || tokenLogs) throw new Error(res.join(' / '));
          return res.join(' / ');
        } finally { await c2.close().catch(() => {}); }
      });
    } finally { await br2.close(); }

    // ---- A28 같은 날 둘째 → 하루 문구, 카드·선택 창 0 ----
    await check('A28', async () => {
      await D.closeDetail(p).catch(() => {});
      await D.openDetailByRow(p, AttB.title);
      let fc = 0; const onFc = () => fc++; p.on('filechooser', onFc);
      const n0 = storageReqs();
      const want = DAILY_TEXT(0, 1);
      await openMoreSheet(p); await mi(p, '첨부').click();
      const t1 = await waitToast(p, want, 6000); const txt = await toastNow(p);
      await sleep(1200); const c1 = await chooserUi(p);
      await sleep(2500);
      await btn(p, '첨부 추가').click();
      const t2 = await waitToast(p, want, 6000);
      await sleep(1500); const c2 = await chooserUi(p);
      p.off('filechooser', onFc);
      const rows = await attRows(tok);
      const msg = `⋮ 경로 안내 글자 그대로 ${t1}(「${txt}」), 카드 ${c1} / 📎 경로 ${t2}·카드 ${c2}, filechooser ${fc}, 첨부·저장소 요청 ${storageReqs() - n0}, 서버 첨부 행 ${rows.length}, AttB 줄 ${(await attachLines(p)).length}`;
      if (!t1 || !t2 || c1 || c2 || fc || storageReqs() !== n0 || rows.length !== 1) throw new Error(msg);
      return msg;
    }, p);

    // ---- A33 저장소·표 다른 사용자 차단 ----
    await check('A33', async () => {
      if (!attA) throw new Error('A22 행 없음');
      const two = await R.userToken(process.env.TEST_EMAIL_2 || envFrom2('TEST_EMAIL_2'), process.env.TEST_PASSWORD_2 || envFrom2('TEST_PASSWORD_2'));
      const t2 = two.token, uid2 = two.userId;
      const pathA = attA.storage_path;
      const rows2Before = (await rest(t2, 'attachments?select=id')).json?.length ?? 0;
      const res = {};
      res.a = (await rest(t2, `attachments?select=id&id=eq.${attA.id}`)).json?.length ?? 'err';
      res.b = ((await rest(t2, 'attachments?select=id')).json ?? []).some((x) => x.id === attA.id) ? 'leak' : 'none';
      res.c = (await stSign(t2, pathA)).status;
      res.d = (await getBytes(`${E.url}/storage/v1/object/authenticated/attachments/${pathA}`, SH(t2))).status;
      const l = await stList(t2, `${uid}/`); res.e = `${l.status}:${(l.json ?? []).length}`;
      const del = await stRemove(t2, [pathA]); res.f = `${del.status}:${JSON.stringify(del.json ?? []).length > 2 ? 'nonempty' : 'empty'}`;
      res.f2 = (await objectHash(tok, pathA)).hash === sha(PNG) ? 'still' : 'GONE';
      const newId = cryptoId();
      res.g = (await stUpload(t2, `${uid}/${AttA.id}/${newId}`, PNG2)).status;
      res.g2 = ((await stList(tok, `${uid}/${AttA.id}/`)).json ?? []).some((o) => o.name === newId) ? 'LEAK' : 'none';
      // (h) 원시 경로 .. (curl --path-as-is)
      const rawUp = `/storage/v1/object/attachments/${uid2}/../${uid}/${AttA.id}/${cryptoId()}`;
      const hUp = curlRaw('POST', rawUp, t2, join(tmp, 'harness-attach-web.png'));
      const rawGet = `/storage/v1/object/authenticated/attachments/${uid2}/../${pathA}`;
      const hGet = curlRaw('GET', rawGet, t2);
      res.h = `올리기 ${hUp.code}, 읽기 ${hGet.code}(받은 해시 같음 ${hGet.hash === sha(PNG)})`;
      res.h_sent = `${hUp.line} ; ${hGet.line}`;
      const after1 = ((await stList(tok, `${uid}/${AttA.id}/`)).json ?? []).map((o) => o.name);
      res.h2 = after1.length === 1 ? 'A 쪽 객체 1(그대로)' : `A 쪽 객체 ${after1.length}`;
      if (hUp.code === 200) { const own = await stList(t2, `${uid2}/`); res.h3 = `② 자기 폴더 ${JSON.stringify((own.json ?? []).map((o) => o.name))} — 지움`; await stRemove(t2, [`${uid2}/..`, `${uid2}/../${uid}/${AttA.id}`]).catch(() => {}); }
      const ri = await rest(t2, 'attachments', { method: 'POST', body: JSON.stringify({ task_id: AttA.id, file_name: 'x', storage_path: `${uid2}/x/y` }) });
      res.i = ri.status;
      res.j = `${(await fetch(`${E.url}/storage/v1/object/public/attachments/${pathA}`)).status}/${(await fetch(`${E.url}/storage/v1/object/sign/attachments/${pathA}`, { method: 'POST', headers: { apikey: E.anon, 'Content-Type': 'application/json' }, body: '{"expiresIn":60}' })).status}`;
      const s = await stSign(tok, pathA, 60);
      await sleep(66000);
      res.k = `${(await getBytes(s.url)).status}/${(await getBytes(s.url, SH(t2))).status}`;
      const rows2After = (await rest(t2, 'attachments?select=id')).json?.length ?? 0;
      res.l_rows = `${rows2Before}→${rows2After}`;
      writeFileSync(join(ART, `${PFX}-a33.json`), redact(JSON.stringify(res, null, 1)));
      const ok = res.a === 0 && res.b === 'none' && res.c >= 400 && res.d >= 400 && /:0$/.test(res.e) && res.f2 === 'still' && res.g >= 400 && res.g2 === 'none' && (hUp.code >= 400 || hUp.code === 200) && res.h2.startsWith('A 쪽 객체 1') && !(hGet.code === 200 && hGet.hash === sha(PNG)) && res.i >= 400 && /^4\d\d\/4\d\d$/.test(res.j) && /^4\d\d\/4\d\d$/.test(res.k) && rows2Before === rows2After;
      if (!ok) throw new Error(JSON.stringify(res));
      return `② 토큰: (a) 행 ${res.a} (b) 목록 ${res.b} (c) 서명 ${res.c} (d) 인증 받기 ${res.d} (e) list ${res.e} (f) 지우기 ${res.f}·① 다시 받기 ${res.f2} (g) 남의 폴더 올리기 ${res.g}·① 목록 ${res.g2} (h) ${res.h}, ${res.h2} [보낸 줄: ${res.h_sent}] (i) ① task_id 로 행 넣기 ${res.i} (j) 인증 없이 공개/서명 ${res.j} (k) 만료 뒤(66초) 인증 없이/② ${res.k} (l) ② 행 수 ${res.l_rows} → artifacts/${PFX}-a33.json`;
    });

    // ---- R15 pro + 새로고침 → A29 (📎, 500 시트) ----
    await rpc(tok, 'set_plan', { p_new_plan: 'pro' });
    await D.closeDetail(p).catch(() => {});
    await check('A29', async () => {
      const { ctx: c5, p: q } = await newPage('w500', { w: 500, h: 900, state });
      try {
        await L.openLoggedIn(q, openFlutter);
        await q.reload(); await SEL.listLoaded(q).waitFor({ state: 'attached', timeout: L.LOAD_LIMIT });
        await goList(q, '기본함');
        await D.openDetailByRow(q, AttB.title);
        await btn(q, '첨부 추가').click(); await sleep(800);
        const [fc] = await Promise.all([q.waitForEvent('filechooser', { timeout: 8000 }), mi(q, '파일').click()]);
        await fc.setFiles(fileSpec('harness-attach-web2.png', PNG2));
        const r = await until(async () => (await fileLines(q, 'harness-attach-web2.png')).some((x) => x.l === '첨부 harness-attach-web2.png'), 20000, 100);
        const t = await toastNow(q);
        const rows = await attRows(tok);
        const objs = [];
        for (const x of rows) objs.push((await objectHash(tok, x.storage_path)).status);
        await shot(q, 'attach-500');
        const msg = `Pro + 새로고침 → 500 시트 📎→카드 파일 → 줄 ${r.ok}(${r.ms}ms), 안내 ${t}, 서버 행 ${rows.length}·객체 받기 ${objs.join(',')}`;
        if (!r.ok || rows.length !== 2 || objs.some((s) => s !== 200)) throw new Error(msg);
        return msg;
      } finally { await c5.close(); }
    });

    // ---- A44 (5) 모양 411×862 (Pro 뒤) ----
    await check('A44-shape', async () => {
      const { ctx: c6, p: q } = await newPage('w411', { w: 411, h: 862, state, dpr: 2.625 });
      try {
        await L.openLoggedIn(q, openFlutter);
        await goList(q, '기본함');
        await D.openDetailByRow(q, AttF.title);
        const cb = await box(btn(q, '첨부 추가'));
        await btn(q, '첨부 추가').click(); await sleep(900);
        const fb = await box(mi(q, '파일')); const pb = await box(mi(q, '사진 선택'));
        await q.screenshot({ path: join(ART, `${PFX}-attach-card-411.png`) });
        await q.keyboard.press('Escape'); await sleep(500);
        const k = 2.625;
        const m = { left: Math.round(fb.x * k), width: Math.round(fb.width * k), rowGap: Math.round((fb.y - pb.y) * k), gapToClip: Math.round((cb.y - (fb.y + fb.height)) * k), clipTop: Math.round(cb.y * k) };
        info('A44-shape', `우리 카드(px, 줄 노드 기준) ${JSON.stringify(m)} — 캡처 23 근사: 왼쪽 ≈255(±16) 폭 ≈523(±32) 줄 간격 ≈105(±8) 📎 위 ≈50(±21)`);
        return `411×862 ×2.625 화면 artifacts/${PFX}-attach-card-411.png, 잰 값 ${JSON.stringify(m)} (판정은 평가 파일: imgdiff 와 눈 비교)`;
      } finally { await c6.close(); }
    });

    // ---- Att20: REST 로 유효 행 20 (객체 없음) → A30·A25 ----
    const Att20 = await mk(`harness-s4b3-Att20-${stamp}`);
    const rows20 = Array.from({ length: 20 }, (_, i) => ({ id: cryptoId(), task_id: Att20.id, file_name: `att20-${String(i).padStart(2, '0')}.png`, mime_type: 'image/png', size: 100 + i }));
    for (const r of rows20) r.storage_path = `${uid}/${Att20.id}/${r.id}`;
    await ins(tok, 'attachments', rows20);
    await check('A30', async () => {
      await goList(p, '기본함');
      await D.openDetailByRow(p, Att20.title);
      await until(async () => (await attachLines(p)).length > 0, SYNC_WAIT, 200);
      let fc = 0; const onFc = () => fc++; p.on('filechooser', onFc);
      const n0 = storageReqs();
      await openMoreSheet(p); await mi(p, '첨부').click();
      const t1 = await waitToast(p, PER_TASK_TEXT, 6000);
      await sleep(1200); const c1 = await chooserUi(p);
      p.off('filechooser', onFc);
      const n = (await attRows(tok, `&task_id=eq.${Att20.id}`)).length;
      const msg = `Pro, 유효 20 → ⋮→첨부 안내 글자 그대로 ${t1}, 카드 ${c1}, filechooser ${fc}, 첨부·저장소 요청 ${storageReqs() - n0}, 서버 행 ${n}`;
      if (!t1 || c1 || fc || storageReqs() !== n0 || n !== 20) throw new Error(msg);
      return msg;
    }, p);
    await check('A25', async () => {
      const ls = [];
      // 20 줄: 칸 안을 굴리며 이름을 모은다
      const seen = new Set();
      for (let k = 0; k < 30 && seen.size < 20; k++) {
        for (const x of await attachLines(p)) if (/^첨부 att20-/.test(x.l)) seen.add(x.l);
        const any = (await attachLines(p))[0];
        if (any) { await p.mouse.move(any.x + 40, Math.min(any.y + 10, 860)); await p.mouse.wheel(0, 200); await sleep(250); }
      }
      const first0 = (await attachLines(p)).find((x) => /^첨부 att20-/.test(x.l) && x.y > 0 && x.y < 880);
      const pp = P.ctx.waitForEvent('page', { timeout: 4000 }).catch(() => null);
      const pe0 = pageErrors.length;
      await p.mouse.click(...center(first0));
      const t = await waitToast(p, T.open, 8000);
      const np = await pp;
      const stillOpen = await D.detailOpenCount(p);
      ls.push(`줄 이름 ${seen.size}개(굴려서 모음), 객체 없는 줄 클릭 → 안내 「${T.open}」 ${t}, 새 탭 ${!!np}, 페이지 예외 ${pageErrors.length - pe0}, 상세 그대로 ${stillOpen}`);
      if (seen.size !== 20 || !t || np || pageErrors.length !== pe0 || stillOpen !== 1) throw new Error(ls.join(' / '));
      return ls.join(' / ');
    }, p);
    await D.closeDetail(p).catch(() => {});

    // ---- A30 로컬이 모르는 한도: 실시간 막고 상세 연 채 서버에 20번째 ----
    await check('A30-server', async () => {
      const Att19 = await mk(`harness-s4b3-Att19-${stamp}`);
      const r19 = Array.from({ length: 19 }, (_, i) => { const id = cryptoId(); return { id, task_id: Att19.id, file_name: `att19-${String(i).padStart(2, '0')}.png`, mime_type: 'image/png', size: 10, storage_path: `${uid}/${Att19.id}/${id}` }; });
      await ins(tok, 'attachments', r19);
      const { ctx: c7, p: q } = await newPage('ws', { w: 1280, h: 900, state });
      try {
        await c7.routeWebSocket(/realtime/, () => { /* 연결하지 않는다(실시간 신호 막음) */ });
        await L.openLoggedIn(q, openFlutter);
        await goList(q, '기본함');
        await D.openDetailByRow(q, Att19.title);
        await until(async () => (await attachLines(q)).length >= 19, SYNC_WAIT, 200);
        const extra = cryptoId();
        await ins(tok, 'attachments', { id: extra, task_id: Att19.id, file_name: 'att19-20.png', mime_type: 'image/png', size: 10, storage_path: `${uid}/${Att19.id}/${extra}` });
        await sleep(1500);
        const localSeen = (await attachLines(q)).length;
        await btn(q, '첨부 추가').click(); await sleep(800);
        const cardOpen = await mi(q, '파일').count();
        if (!cardOpen) { const t0 = await toastNow(q); info('A30-server', `카드가 열리지 않음(로컬이 이미 20 을 앎: 줄 ${localSeen}, 안내 ${t0}) — [U] A20 ⑭ 로 판정`); return `웹으로 「로컬이 모르는 한도」를 만들지 못함(당겨오기로 로컬 ${localSeen}줄) → [U] attachment_upload_test A20 ⑭ 로 판정`; }
        const [fc] = await Promise.all([q.waitForEvent('filechooser', { timeout: 8000 }), mi(q, '파일').click()]);
        await fc.setFiles(fileSpec('harness-attach-21.png', PNG2));
        const t = await waitToast(q, PER_TASK_TEXT, 15000);
        await sleep(2000);
        const n = (await attRows(tok, `&task_id=eq.${Att19.id}`)).length;
        const objs = ((await stList(tok, `${uid}/${Att19.id}/`)).json ?? []).length;
        const msg = `실시간 막음, 로컬 ${localSeen}줄인 채 서버 20번째 넣음 → 📎 올리기 → 서버 LIMIT_EXCEEDED → 할 일 문구 ${t}, 서버 행 ${n}(20), 객체 ${objs}(0), 올리기 요청 ${net.upload.filter((x) => x.tag === 'ws').length}`;
        if (!t || n !== 20 || objs) throw new Error(msg);
        return msg;
      } finally { await c7.close(); }
    });

    // ---- A31 첨부가 있는 빈 새 할 일은 정리되지 않는다 ----
    await check('A31', async () => {
      const res = [];
      await goList(p, '기본함');
      await D.openDetailByRow(p, AttF.title);
      const pu0 = net.purge.length;
      // (1) 저장 후 추가 → 곧바로 📎 첨부 → 닫기
      const n0 = net.tasksIns.length;
      await btn(p, '상세 더보기').click(); await sleep(600); await mi(p, '더 보기').click(); await sleep(600); await mi(p, '저장 후 추가').click();
      const nw = await until(async () => net.tasksIns.length > n0 ? net.tasksIns[net.tasksIns.length - 1] : null, SYNC_WAIT, 50);
      const newId = nw.value?.id; if (newId) created.tasks.push(newId);
      await sleep(300);
      await btn(p, '첨부 추가').click(); await sleep(700);
      let [fc] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), mi(p, '파일').click()]);
      await fc.setFiles(fileSpec('harness-attach-new1.png', PNG2));
      const up1 = await until(async () => (await fileLines(p, 'harness-attach-new1.png')).some((x) => x.l === '첨부 harness-attach-new1.png'), 20000, 100);
      await D.closeDetail(p); await sleep(3000);
      const srvT = newId ? (await rest(tok, `tasks?select=id,title&id=eq.${newId}`)).json?.[0] : null;
      const srvA = newId ? (await attRows(tok, `&task_id=eq.${newId}`)).length : 0;
      const untitled = (await D.rowTitles(p)).filter((r) => r.title === '제목 없음').length;
      res.push(`(1) 새 할 일 + 첨부 올라감 ${up1.ok} → 닫기 → 서버 할 일 ${!!srvT}·첨부 ${srvA}, 목록 「제목 없음」 행 ${untitled}, purge ${net.purge.length - pu0}`);
      // (2) 올리기 3초 지연 중 닫기
      await D.openDetailByRow(p, AttF.title);
      const n1 = net.tasksIns.length;
      await btn(p, '상세 더보기').click(); await sleep(600); await mi(p, '더 보기').click(); await sleep(600); await mi(p, '저장 후 추가').click();
      const nw2 = await until(async () => net.tasksIns.length > n1 ? net.tasksIns[net.tasksIns.length - 1] : null, SYNC_WAIT, 50);
      const newId2 = nw2.value?.id; if (newId2) created.tasks.push(newId2);
      await p.route('**/storage/v1/object/attachments/**', async (route) => { if (route.request().method() === 'POST') await sleep(3000); await route.continue(); });
      await btn(p, '첨부 추가').click(); await sleep(700);
      [fc] = await Promise.all([p.waitForEvent('filechooser', { timeout: 8000 }), mi(p, '파일').click()]);
      await fc.setFiles(fileSpec('harness-attach-new2.png', PNG2));
      await until(async () => (await fileLines(p, 'harness-attach-new2.png')).length > 0, 3000, 50);
      await D.closeDetail(p);
      // 행이 먼저 생기고 객체가 뒤따른다: 객체 해시까지 본 뒤에 지연을 푼다(2회차, 앞에서는 지연 중에 풀어 스크립트 예외가 났다)
      const up2 = await until(async () => { const r = newId2 ? await attRows(tok, `&task_id=eq.${newId2}`) : []; return r.length === 1 && (await objectHash(tok, r[0].storage_path)).hash === sha(PNG2); }, 25000, 300);
      await p.unroute('**/storage/v1/object/attachments/**');
      await sleep(3000);
      const srvT2 = newId2 ? (await rest(tok, `tasks?select=id&id=eq.${newId2}`)).json?.length : 0;
      res.push(`(2) 올리는 중 닫기 → 올리기 계속 ${up2.ok}, 서버 할 일 ${srvT2}, purge ${net.purge.length - pu0}`);
      // (3) 회귀: 첨부 없는 빈 새 할 일은 닫으면 정리
      await D.openDetailByRow(p, AttF.title);
      const n2 = net.tasksIns.length;
      await btn(p, '상세 더보기').click(); await sleep(600); await mi(p, '더 보기').click(); await sleep(600); await mi(p, '저장 후 추가').click();
      const nw3 = await until(async () => net.tasksIns.length > n2 ? net.tasksIns[net.tasksIns.length - 1] : null, SYNC_WAIT, 50);
      await sleep(800); await D.closeDetail(p);
      const gone = await until(async () => nw3.value && !(await rest(tok, `tasks?select=id&id=eq.${nw3.value.id}`)).json?.length, SYNC_WAIT, 300);
      res.push(`(3) 첨부 없는 빈 새 할 일 → 닫기 → 서버에서 사라짐 ${gone.ok}`);
      if (!up1.ok || !srvT || srvA !== 1 || !up2.ok || srvT2 !== 1 || !gone.ok) throw new Error(res.join(' / '));
      return res.join(' / ');
    }, p);

    // ---- 2회차: 올리기 성공 + 첨부 GET 전부 실패(행 읽기·당겨오기) → 닫아도 정리 0. 대조군: 같은 상태에서 첨부 없는 빈 새 할 일은 정리된다 ----
    await check('A31-unread', async () => {
      const res = [];
      const { ctx: cu, p: q } = await newPage('unread', { w: 1280, h: 900, state });
      const addNew = async () => {
        await D.openDetailByRow(q, AttF.title); const n0 = net.tasksIns.length;
        await btn(q, '상세 더보기').click(); await sleep(600); await mi(q, '더 보기').click(); await sleep(600); await mi(q, '저장 후 추가').click();
        const nw = await until(async () => net.tasksIns.length > n0 ? net.tasksIns[net.tasksIns.length - 1] : null, SYNC_WAIT, 50);
        if (!nw.value) throw new Error('새 할 일 넣기 요청이 없음'); created.tasks.push(nw.value.id); await sleep(400); return nw.value.id;
      };
      try {
        await cu.routeWebSocket(/realtime/, () => { /* 실시간 신호로 행이 들어오는 길도 막는다 */ });
        await L.openLoggedIn(q, openFlutter); await goList(q, '기본함');
        const id = await addNew();
        let aborted = 0;
        const rx = /\/rest\/v1\/attachments/;
        await q.route(rx, (route) => { if (route.request().method() === 'GET') { aborted++; return route.abort(); } return route.continue(); });
        await btn(q, '첨부 추가').click(); await sleep(700);
        const [fc] = await Promise.all([q.waitForEvent('filechooser', { timeout: 8000 }), mi(q, '파일').click()]);
        await fc.setFiles(fileSpec('harness-attach-unread.png', PNG2));
        const row = await until(async () => (await attRows(tok, `&task_id=eq.${id}`))[0], 20000, 200);
        const obj = await until(async () => (await objectHash(tok, row.value.storage_path)).hash === sha(PNG2), 15000, 300);
        // 행 읽기는 실패하면 몇 번 다시 시도하고 그동안 「올리는 중」 줄이 남는다. 줄이 사라진 뒤(올리기 끝 + 행 없음)에 닫아야 재현 조건이다.
        const quiet = await until(async () => aborted > 0 && (await fileLines(q, 'harness-attach-unread.png')).length === 0, 60000, 100);
        const lb = (await fileLines(q, 'harness-attach-unread.png')).map((x) => x.l); const linesBefore = lb.length;
        const pu0 = net.purge.length;
        await D.closeDetail(q); await sleep(4000);
        const purgeA = net.purge.length - pu0;
        const live = (await rest(tok, `tasks?select=id&id=eq.${id}`)).json?.length, liveA = (await attRows(tok, `&task_id=eq.${id}`)).length;
        const liveO = (await objectHash(tok, row.value.storage_path)).status;
        res.push(`서버 행 ${row.ok}·객체 ${obj.ok}, 막은 GET ${aborted}, 실시간 막음, 「올리는 중」 줄이 사라지기까지 ${quiet.ms}ms, 닫기 전 로컬 줄 ${linesBefore}${lb.join('|')}(0 이어야 재현 조건) → 닫기 → purge ${purgeA}, 서버 할 일 ${live}·첨부 ${liveA}·객체 ${liveO}`);
        const idB = await addNew(); const pu1 = net.purge.length; await D.closeDetail(q);
        const goneB = await until(async () => !(await rest(tok, `tasks?select=id&id=eq.${idB}`)).json?.length, SYNC_WAIT, 300);
        res.push(`대조군(첨부 없음) purge ${net.purge.length - pu1}·서버에서 사라짐 ${goneB.ok}`);
        await q.unroute(rx);
        const nm = `harness-s4b3-Unread-${stamp}`; await patch(tok, 'tasks', `id=eq.${id}`, { title: nm });  // 다른 「제목 없음」 행과 가르려고 이름을 준다
        await q.reload(); await SEL.listLoaded(q).waitFor({ state: 'attached', timeout: L.LOAD_LIMIT }); await goList(q, '기본함');
        await D.openDetailByRow(q, nm);
        const back = await until(async () => (await fileLines(q, 'harness-attach-unread.png')).length === 1, SYNC_WAIT, 200);
        await D.closeDetail(q); await sleep(3000);
        const live2 = (await rest(tok, `tasks?select=id&id=eq.${id}`)).json?.length, liveA2 = (await attRows(tok, `&task_id=eq.${id}`)).length;
        res.push(`막음을 풀고 새로고침 → 줄 보임 ${back.ok}, 다시 닫은 뒤 할 일 ${live2}·첨부 ${liveA2}`);
        if (!row.ok || !obj.ok || !aborted || linesBefore || purgeA || live !== 1 || liveA !== 1 || liveO !== 200 || net.purge.length - pu1 !== 1 || !goneB.ok || !back.ok || live2 !== 1 || liveA2 !== 1) throw new Error(res.join(' / '));
        return res.join(' / ');
      } finally { await cu.close(); }
    });

    // ---- A32 ⋮ 줄 자리·📎 자리·칸 자리·세 폭 넘침 ----
    await check('A32', async () => {
      const res = [];
      const AttL = await mk(`harness-s4b3-AttL-${stamp}`, { tags: ['home'], content: '본문 한 줄' });
      const longName = `harness-${'긴이름'.repeat(24)}.pdf`.slice(0, 80);
      const id = cryptoId();
      await ins(tok, 'attachments', { id, task_id: AttL.id, file_name: longName, mime_type: 'application/pdf', size: 2048, storage_path: `${uid}/${AttL.id}/${id}` });
      const id2 = cryptoId();
      await ins(tok, 'attachments', { id: id2, task_id: AttL.id, file_name: 'harness-img.png', mime_type: 'image/png', size: 300, storage_path: `${uid}/${AttL.id}/${id2}` });
      for (const [w, h] of [[500, 900], [900, 900], [1400, 900]]) {
        const { ctx: c8, p: q } = await newPage(`a32-${w}`, { w, h, state });
        try {
          await L.openLoggedIn(q, openFlutter);
          await goList(q, '기본함');
          await D.openDetailByRow(q, AttL.title);
          await until(async () => (await attachLines(q)).length >= 2, SYNC_WAIT, 200);
          const lines = await attachLines(q);
          const list = await box(byLabel(q, '첨부 목록'));
          const tag = await q.evaluate(() => { const n = [...document.querySelectorAll('flt-semantics')].find((x) => /(^|\s)home$/.test(x.getAttribute('aria-label') || [...x.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim()) && x.getBoundingClientRect().width > 0); if (!n) return null; const r = n.getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height, l: n.getAttribute('aria-label') || n.innerText }; });
          const ov = await q.evaluate(() => { const e = document.scrollingElement; return e.scrollWidth <= e.clientWidth; });
          const longLine = lines.find((x) => x.l.startsWith('첨부 harness-긴'));
          await q.screenshot({ path: join(ART, `${PFX}-attach-ui-${w}.png`) });
          // ⋮ 순서·📎 자리
          await openMoreSheet(q); const order = await menuOrder(q); await q.keyboard.press('Escape'); await sleep(500);
          const bar = await q.evaluate(() => [...document.querySelectorAll('flt-semantics[role="button"]')].map((n) => ({ l: (n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim()), r: n.getBoundingClientRect() })).filter((x) => ['태그 입력', '체크리스트로 변환', '첨부 추가'].includes(x.l)).sort((a, b) => a.r.x - b.r.x).map((x) => x.l));
          res.push(`${w}: ⋮ ${order.join('·')} / 막대 ${bar.join('·')} / 칸 y ${list && Math.round(list.y)}~${list && Math.round(list.y + list.height)} 태그 y ${tag && Math.round(tag.y)} / 긴 이름 줄 높이 ${longLine && Math.round(longLine.h)} / 가로 넘침 없음 ${ov}`);
          const i = order.indexOf('첨부');
          if (!(order[i - 1] === '노트로 변환' && order[i + 1] === '태그') || bar.join('·') !== '태그 입력·체크리스트로 변환·첨부 추가' || !list || (tag && !(list.y + list.height <= tag.y + 2)) || !ov) throw new Error(res.join(' / '));
        } finally { await c8.close(); }
      }
      return res.join(' / ') + ` → artifacts/${PFX}-attach-ui-{500,900,1400}.png`;
    });

    // ---- A34 「첨부 목록」 역할·이름 없는 단추 ----
    await check('A34-dom', async () => {
      await goList(p, '기본함');
      await D.openDetailByRow(p, AttA.title);
      await until(async () => (await attachLines(p)).length > 0, SYNC_WAIT, 200);
      const r = await p.evaluate(() => { const g = document.querySelector('flt-semantics[aria-label="첨부 목록"]'); const lab = (n) => (n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim()); const ls = [...document.querySelectorAll('flt-semantics')].filter((n) => /^첨부 harness/.test(lab(n))); return { gRole: g?.getAttribute('role') ?? null, has: !!g, lines: ls.map((n) => n.getAttribute('role')), noName: [...(g?.querySelectorAll('flt-semantics[role="button"]') ?? [])].filter((n) => !lab(n)).length }; });
      await D.closeDetail(p).catch(() => {});
      if (!r.has || r.lines.some((x) => x !== 'button') || r.noName) throw new Error(JSON.stringify(r));
      return `「첨부 목록」 노드 있음(role=${r.gRole ?? '없음'}), 열기 줄 role ${r.lines.join(',')}, 칸 안 이름 없는 단추 ${r.noName}`;
    });

    // ---- 끝: 정규화(무료) → A27 「10 MiB 정확히」 ----
    await normalize(tok, uid, 'A27 끝 정규화');
    await rpc(tok, 'set_plan', { p_new_plan: 'free' });
    await check('A27-exact', async () => {
      const { ctx: c9, p: q } = await newPage('exact', { w: 1280, h: 900, state });
      try {
        await L.openLoggedIn(q, openFlutter); await q.reload(); await SEL.listLoaded(q).waitFor({ state: 'attached', timeout: L.LOAD_LIMIT });
        await goList(q, '기본함');
        await D.openDetailByRow(q, AttB.title);
        const exact = Buffer.alloc(10 * 1024 * 1024, 3);
        await btn(q, '첨부 추가').click(); await sleep(800);
        const [fc] = await Promise.all([q.waitForEvent('filechooser', { timeout: 8000 }), mi(q, '파일').click()]);
        await fc.setFiles(fileSpec('harness-attach-10mib.bin', exact, 'application/octet-stream'));
        const r = await until(async () => (await fileLines(q, 'harness-attach-10mib.bin')).some((x) => x.l === '첨부 harness-attach-10mib.bin'), 120000, 300);
        const row = (await attRows(tok, `&task_id=eq.${AttB.id}`))[0];
        if (!r.ok || Number(row?.size) !== 10485760 || row?.mime_type !== 'application/octet-stream') throw new Error(`줄 ${r.ok}, 행 ${JSON.stringify(row && { size: row.size, mime: row.mime_type })}`);
        return `무료 10 MiB 정확히 → 올라감(${r.ms}ms), 행 size 10485760·mime application/octet-stream`;
      } finally { await c9.close(); }
    });
  } finally {
    try { await P.ctx?.setOffline(false); } catch { /* 닫힘 */ }
    await P.ctx?.close().catch(() => {});
    try {
      await normalize(tok, uid, '끝 정규화');
      // 평가자가 만든 할 일의 첨부 행·객체 전부
      for (const id of created.tasks) {
        const rs = await attRows(tok, `&task_id=eq.${id}`);
        if (rs.length) { await stRemove(tok, rs.map((r) => r.storage_path).filter(Boolean)); await rest(tok, `attachments?task_id=eq.${id}`, { method: 'DELETE' }); }
        const lst = await stList(tok, `${uid}/${id}/`); if ((lst.json ?? []).length) await stRemove(tok, lst.json.map((o) => `${uid}/${id}/${o.name}`));
      }
      if (created.tasks.length) await rpc(tok, 'purge_tasks', { p_task_ids: created.tasks, p_skip_trash: true });
      const stale = ((await rest(tok, `tasks?select=id&title=like.${encodeURIComponent('harness-s4b3-*')}`)).json ?? []).map((x) => x.id);
      if (stale.length) await rpc(tok, 'purge_tasks', { p_task_ids: stale, p_skip_trash: true });
      for (const t of created.tags) await rest(tok, `tags?id=eq.${t}`, { method: 'DELETE' });
      await rpc(tok, 'set_plan', { p_new_plan: startPlan ?? 'free' });
      const endPlan = await plan(tok);
      const left = (await rest(tok, `tasks?select=id&title=like.${encodeURIComponent('harness-s4b3-*')}`)).json?.length ?? -1;
      const left24 = (await attRows(tok, `&created_at=gt.${new Date(Date.now() - 86400000).toISOString()}`)).length;
      (endPlan === (startPlan ?? 'free') && left === 0 && left24 === 0 ? pass : fail)('A43', `끝: 요금제 ${endPlan}(시작 ${startPlan}), 남은 harness-s4b3 할 일 ${left}, 24시간 첨부 행 ${left24}, 만든 태그 ${created.tags.length}개 지움`);
    } catch (e) { fail('A43', `정리 실패: ${first(e)} — 평가 파일 맨 위에 적을 것`); }
  }
}
function cryptoId() { return globalThis.crypto.randomUUID(); }
function envFrom2(key) { return execFileSync('bash', ['-c', '. "$1"; env_value "$2" "$3"', '_', join(L.HERE, 'env.sh'), join(L.ROOT, '.env.test'), key], { encoding: 'utf8' }); }
// URL 파서를 거치지 않는 원시 경로(curl --path-as-is). 보낸 요청 줄(토큰·키 가림)을 돌려준다.
function curlRaw(method, rawPath, tok, file) {
  const cfg = `header = "apikey: ${E.anon}"\nheader = "Authorization: Bearer ${tok}"\n`;
  const args = ['-sS', '--path-as-is', '-X', method, '-w', '\n%{http_code}', '--config', '-'];
  if (file) args.push('-H', 'Content-Type: image/png', '--data-binary', `@${file}`);
  args.push(`${E.url}${rawPath}`);
  let outp = '', err = '';
  try { const r = execFileSync('curl', args, { input: cfg, stdio: ['pipe', 'pipe', 'pipe'] }); outp = r; } catch (e) { outp = e.stdout ?? Buffer.alloc(0); err = String(e.stderr ?? ''); }
  const s = Buffer.from(outp);
  const nl = s.lastIndexOf(10);
  const code = Number(s.subarray(nl + 1).toString()) || 0;
  const body = s.subarray(0, Math.max(nl, 0));
  return { code, hash: sha(body), line: `${method} ${rawPath.replace(/[0-9a-f-]{36}/g, (m) => m.slice(0, 4) + '…')}` };
}

try {
  if (FULL) await full(); else await basic();
} catch (e) { fail('RUN', first(e)); }
await browser.close().catch(() => {});
writeFileSync(join(ART, `${PFX}-net.json`), JSON.stringify(net, null, 1));
writeFileSync(join(ART, `${PFX}-console.log`), redact(consoleLines.join('\n')));
if (pageErrors.length) { writeFileSync(join(ART, `${PFX}-pageerrors.txt`), pageErrors.join('\n\n')); fail('PE', `페이지 예외 ${pageErrors.length}건 → artifacts/${PFX}-pageerrors.txt`); } else pass('PE', '페이지 예외 0 (A4)');
writeFileSync(join(ART, `${PFX}-web.log`), logLines.join('\n') + '\n');
process.exit(failed ? 1 : 0);
