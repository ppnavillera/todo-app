// 스프린트 4B-3 (평가자 작성): 「#」 후보 카드 겹침 A10~A15·A17 과 부모 연결 크기 A18 의 웹 검사 [W].
// SPRINT4B3_OVERLAY=1 일 때만 돈다(기본 SKIP·종료 0 — run-all 의 상시 시험은 sprint-4B-3.mjs 의 A9).
// 계정 TEST_EMAIL(새 계정 0). 태그 home·important 가 없으면 만들고 끝에 그것만 지운다. 만든 할 일(harness-s4b3o-*)과 저장한 빠른 추가 행은 끝에 지운다.
// 「#」 카드 눌림은 화면 좌표(page.mouse.click)로만 판정한다(V2). 출력: `PASS|FAIL|INFO <기준#> <사유>`.
import { writeFileSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';

if (process.env.SPRINT4B3_OVERLAY !== '1') { console.log('SKIP OVERLAY — SPRINT4B3_OVERLAY=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
console.log('MODE OVERLAY');
const { sleep, until, first, btn, SEL, ART, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { rest, ins, rpc } = R;
const PFX = process.env.SPRINT4B3_PFX ?? 'sprint-4B-3-ov';
const ONLY = process.env.SPRINT4B3_CHECKS ? process.env.SPRINT4B3_CHECKS.split(',') : null;
let failed = 0;
const pe = [];
const lines = [];
const out = (l) => { console.log(l); lines.push(l); };
const pass = (i, m) => out(`PASS ${i} ${m}`);
const fail = (i, m) => { failed++; out(`FAIL ${i} ${m}`); };
const info = (i, m) => out(`INFO ${i} ${m}`);
async function shot(p, n) { await p.screenshot({ path: join(ART, `${PFX}-${n}.png`) }).catch(() => {}); return `harness/checks/artifacts/${PFX}-${n}.png`; }
async function check(id, fn, p) { if (ONLY && !ONLY.includes(id)) return; try { pass(id, await fn()); } catch (e) { fail(id, `${first(e)}${p ? ' → ' + (await shot(p, 'fail-' + id.toLowerCase())) : ''}`); } }

const browser = await chromium.launch();
const inserts = [];
async function newPage(tag, w, h, state, dpr) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: dpr ?? (w < 600 ? 2.625 : 1), ...(state ? { storageState: state } : {}) });
  const p = await ctx.newPage();
  p.on('pageerror', (e) => pe.push(`[${tag}] ${String(e.message).split('\n')[0]}`));
  p.on('request', (r) => { if (r.method() === 'POST' && /\/rest\/v1\/tasks(\?|$)/.test(r.url())) { try { for (const row of [].concat(JSON.parse(r.postData() || 'null') ?? [])) if (row?.id) inserts.push({ t: Date.now(), id: row.id }); } catch { /* */ } } });
  p.setDefaultTimeout(L.STEP_LIMIT);
  return { ctx, p };
}
const tb = (p, n) => p.getByRole('textbox', { name: n, exact: true }).first();
const mi = (p, n) => p.getByRole('menuitem', { name: n, exact: true });
const byLabel = (p, l) => p.locator(`flt-semantics[aria-label="${l}"]`);
const box = async (loc) => loc.first().boundingBox();
const ctr = (b) => [b.x + (b.width ?? b.w) / 2, b.y + (b.height ?? b.h) / 2];
async function focusInput(p) { const r = await until(async () => ['INPUT', 'TEXTAREA'].includes(await p.evaluate(() => document.activeElement?.tagName)), 5000, 80); if (!r.ok) throw new Error('입력 칸 포커스 없음'); }
const val = (p) => p.evaluate(() => { const x = document.activeElement; return x && 'value' in x ? x.value : null; });
const active = (p) => p.evaluate(() => document.activeElement?.tagName);
async function goList(p, name) { if ((await SEL.row(p, name).count()) === 0 && (await SEL.menuOpen(p).count()) > 0) { await SEL.menuOpen(p).click(); await sleep(700); } await SEL.row(p, name).first().click(); await sleep(1300); }
async function openQA(p) { if (!(await byLabel(p, '빠른 추가').count())) await btn(p, '빠른 추가 열기').click(); const r = await until(async () => (await byLabel(p, '빠른 추가').count()) > 0, 5000, 80); if (!r.ok) throw new Error('빠른 추가 안 열림'); await sleep(600); }
async function setQA(p, text, delay = 20) { const f = tb(p, '새 할 일 제목'); await f.click(); await focusInput(p); await sleep(250); await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.press('Backspace'); if (text) await p.keyboard.type(text, { delay }); await sleep(500); return f.inputValue().catch(() => null); }
const cands = (p) => p.evaluate(() => { const lab = ((n) => n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim() || (n.querySelector('flt-semantics') ? '' : (n.innerText || '').trim())); return [...document.querySelectorAll('flt-semantics')].filter((n) => /^빠른 추가 태그 후보 /.test(lab(n)) && n.getBoundingClientRect().width > 0)
  .map((n) => { const r = n.getBoundingClientRect(); return { l: lab(n).replace('빠른 추가 태그 후보 ', ''), role: n.getAttribute('role'), x: r.x, y: r.y, w: r.width, h: r.height }; }).sort((a, b) => a.y - b.y); });
// 화면의 한 점 색(장치 픽셀 좌표가 아니라 CSS 좌표)
async function pixel(p, x, y) {
  const buf = await p.screenshot({ clip: { x: Math.max(0, x - 1), y: Math.max(0, y - 1), width: 2, height: 2 } });
  return p.evaluate(async (b64) => { const i = new Image(); i.src = 'data:image/png;base64,' + b64; await i.decode(); const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const g = c.getContext('2d'); g.drawImage(i, 0, 0); return [...g.getImageData(0, 0, 1, 1).data].slice(0, 3); }, buf.toString('base64'));
}
// 기준 상자: 넓은 폭은 「빠른 추가」 묶음(대화상자), 좁은 폭은 같은 묶음(흰 시트)
async function frame(p) { const g = await box(byLabel(p, '빠른 추가')); const f = await box(tb(p, '새 할 일 제목')); const h = await box(btn(p, '빠른 추가 태그')); return { top: g?.y, left: g?.x, w: g?.width, h: g?.height, fieldY: f?.y, toolY: h?.y }; }

const { token: tok } = await R.userToken(E.email, E.password);
const inb = (await rest(tok, 'lists?select=id&is_inbox=eq.true')).json[0];
const madeTags = [];
const have = ((await rest(tok, 'tags?select=name')).json ?? []).map((x) => x.name.toLowerCase());
for (const [n, so] of [['home', 1], ['important', 2]]) if (!have.includes(n)) madeTags.push((await ins(tok, 'tags', { name: n, sort_order: so })).id);
const ovt = [];
const madeTasks = [];
let state = null;
try {
  const { ctx: c0, p: p0 } = await newPage('login', 1280, 900);
  await L.login(p0, E.email, E.password, openFlutter);
  state = await c0.storageState();
  await c0.close();

  // ---- A10·A11·A12·A14·A17 (411 과 1280) ----
  for (const [w, h] of [[411, 840], [1280, 900]]) {
    const { ctx, p } = await newPage(`qa-${w}`, w, h, state);
    try {
      await L.openLoggedIn(p, openFlutter);
      await goList(p, '기본함');
      await openQA(p);
      await setQA(p, '');
      const f0 = await frame(p);
      await check(`A10-${w}`, async () => {
        const v = await setQA(p, 'New #');
        const cs = await until(async () => { const c = await cands(p); return c.length >= 2 ? c : null; }, 5000, 80);
        if (!cs.ok) throw new Error(`후보 카드 없음(칸 「${v}」)`);
        const c = cs.value;
        const f1 = await frame(p);
        await p.screenshot({ path: join(ART, `${PFX}-hash-overlay-${w}.png`) });
        const k = w < 600 ? 2.625 : 1;
        const last = c[c.length - 1];
        const m = { names: c.map((x) => x.l), cardLeftFromSheet: Math.round((c[0].x - f1.left) * k), rowW: Math.round(c[0].w * k), rowGap: Math.round((c[1].y - c[0].y) * k), lastBottomToSheetTop: Math.round((f1.top - (last.y + last.h)) * k), sheetTopDelta: Math.round(f1.top - f0.top), fieldDelta: Math.round(f1.fieldY - f0.fieldY), toolDelta: Math.round(f1.toolY - f0.toolY), dlgLeftDelta: Math.round(f1.left - f0.left), dlgWDelta: Math.round(f1.w - f0.w), dlgHDelta: Math.round(f1.h - f0.h) };
        writeFileSync(join(ART, `${PFX}-a10-${w}.json`), JSON.stringify({ before: f0, during: f1, cands: c, m }, null, 1));
        const outside = last.y + last.h <= f1.top + 2;
        const fixed = Math.abs(m.sheetTopDelta) <= 1 && Math.abs(m.fieldDelta) <= 1 && Math.abs(m.toolDelta) <= 1 && Math.abs(m.dlgLeftDelta) <= 1 && Math.abs(m.dlgWDelta) <= 1 && Math.abs(m.dlgHDelta) <= 1;
        const msg = `${w}: 후보 ${m.names.join('·')}, 카드 줄이 시트/대화상자 밖(위) ${outside}, 시트·칸·도구 줄·대화상자 위치/크기 변화 ${JSON.stringify({ top: m.sheetTopDelta, field: m.fieldDelta, tool: m.toolDelta, left: m.dlgLeftDelta, w: m.dlgWDelta, h: m.dlgHDelta })}, 줄 노드 왼쪽(시트 왼쪽부터) ${m.cardLeftFromSheet}·폭 ${m.rowW}·줄 간격 ${m.rowGap}·마지막 줄 아래 끝→시트 위 끝 ${m.lastBottomToSheetTop} (${w < 600 ? 'px ×2.625' : 'dp'}) → artifacts/${PFX}-hash-overlay-${w}.png`;
        if (!outside || !fixed || JSON.stringify(m.names.slice(0, 2)) !== '["home","important"]') throw new Error(msg);
        return msg;
      }, p);
      await check(`A11-${w}`, async () => {
        const res = [];
        for (const [idx, name] of [[0, 'home'], [1, 'important']]) {
          await setQA(p, 'New #');
          const c = (await until(async () => { const c = await cands(p); return c.length >= 2 ? c : null; }, 5000, 80)).value;
          const pt = ctr(c[idx]);
          const col = await pixel(p, Math.round(c[idx].x + 6), Math.round(pt[1])).catch((e) => `색 못 읽음(${String(e.message).slice(0, 40)})`);
          const n0 = inserts.length;
          await p.mouse.click(...pt); await sleep(600);
          const v1 = await val(p); const a1 = await active(p); const left = (await cands(p)).length;
          await p.keyboard.type('x', { delay: 30 }); await sleep(300);
          const v2 = await val(p);
          res.push({ name, pt: pt.map(Math.round), col, v1, a1, left, v2, req: inserts.length - n0 });
        }
        // (4) 카드 안 여백(첫 줄 위 4px)을 누르면 시트가 닫히지 않는다
        await setQA(p, 'New #');
        const c = (await until(async () => { const c = await cands(p); return c.length >= 2 ? c : null; }, 5000, 80)).value;
        await p.mouse.click(c[0].x + c[0].w / 2, c[0].y - 3); await sleep(600);
        const stillOpen = await byLabel(p, '빠른 추가').count();
        // (5) 보내기 → 서버 title·tags
        await setQA(p, 'New #');
        const c2 = (await until(async () => { const c = await cands(p); return c.length >= 1 ? c : null; }, 5000, 80)).value;
        await p.mouse.click(...ctr(c2[0])); await sleep(500);
        await tb(p, '새 할 일 제목').inputValue();
        const n1 = inserts.length;
        await p.keyboard.press('Enter');
        const insd = await until(async () => inserts.length > n1 ? inserts[inserts.length - 1] : null, SYNC_WAIT, 80);
        if (insd.ok) madeTasks.push(insd.value.id);
        const srv = insd.ok ? (await until(async () => (await rest(tok, `tasks?select=title,tags&id=eq.${insd.value.id}`)).json?.[0], SYNC_WAIT, 300)).value : null;
        writeFileSync(join(ART, `${PFX}-a11-${w}.json`), JSON.stringify({ res, stillOpen, srv }, null, 1));
        const bad = res.filter((r) => r.v1 !== `New #${r.name} ` || r.a1 !== 'INPUT' || r.left !== 0 || r.v2 !== `New #${r.name} x` || r.req !== 0);
        const msg = `${w}: 좌표 클릭 ${res.map((r) => `${r.name}@${r.pt}(카드 색 ${r.col}) → 「${r.v1}」 포커스 ${r.a1}·남은 카드 ${r.left}·이어 친 「${r.v2}」·요청 ${r.req}`).join(' / ')}; 카드 안 여백 클릭 뒤 시트 ${stillOpen ? '열림' : '닫힘'}; 보내기 → 서버 ${JSON.stringify(srv)}`;
        if (bad.length || !stillOpen || srv?.title !== 'New' || JSON.stringify(srv?.tags) !== '["home"]') throw new Error(msg);
        return msg;
      }, p);
      await check(`A12-${w}`, async () => {
        await setQA(p, '');
        const ok = await p.evaluate(() => { const e = document.activeElement; if (!e || !('value' in e)) return false; e.__probe = 1; window.__probeEl = e; return true; });
        await p.keyboard.type('#ho', { delay: 40 }); await sleep(600);
        const shown = (await cands(p)).length;
        const order = await p.evaluate(() => { const lab = ((n) => n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim() || (n.querySelector('flt-semantics') ? '' : (n.innerText || '').trim())); const all = [...document.querySelectorAll('flt-semantics, input, textarea')]; const ci = all.findIndex((n) => n.tagName === 'FLT-SEMANTICS' && /^빠른 추가 태그 후보 /.test(lab(n))); const fi = all.indexOf(window.__probeEl); const ti = all.findIndex((n) => n.tagName === 'FLT-SEMANTICS' && lab(n) === '빠른 추가 태그'); return { ci, fi, ti }; });
        const centerIn = await p.evaluate(() => { const lab = ((n) => n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim() || (n.querySelector('flt-semantics') ? '' : (n.innerText || '').trim())); const n = [...document.querySelectorAll('flt-semantics')].find((x) => /^빠른 추가 태그 후보 /.test(lab(x))); if (!n) return null; const r = n.getBoundingClientRect(); const e = document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2); return { role: n.getAttribute('role'), hit: !!e }; });
        await p.keyboard.type('zz', { delay: 40 }); await sleep(600);
        const gone = (await cands(p)).length;
        const same = await p.evaluate(() => document.activeElement === window.__probeEl && window.__probeEl.__probe === 1 && window.__probeEl.isConnected);
        const v = await val(p);
        const msg = `${w}: 타이핑 경로 「#ho」 카드 줄 ${shown} → 「zz」 카드 ${gone}, 같은 입력 요소·__probe·isConnected·activeElement ${same}(표지 ${ok}), 값 「${v}」, DOM 순서 칸 ${order.fi}·도구 ${order.ti} < 카드 ${order.ci}, 카드 role ${centerIn?.role}`;
        if (!shown || gone || !same || v !== '#hozz' || !(order.ci > order.fi && order.ci > order.ti) || centerIn?.role !== 'button') throw new Error(msg);
        return msg;
      }, p);
      await check(`A14-${w}`, async () => {
        const res = [];
        await setQA(p, 'a #h'); const c1 = (await cands(p)).map((x) => x.l);
        res.push(`#h → ${c1.join(',')}`);
        const fa = await frame(p);
        await setQA(p, 'a #hqq'); const c2 = (await cands(p)).length; const fb = await frame(p);
        res.push(`#hqq → 카드 ${c2}, 시트 위 끝 변화 ${Math.round(fb.top - fa.top)}`);
        if (w >= 600) {
          const dl = [];
          await setQA(p, ''); dl.push(await frame(p));
          await setQA(p, 'New #'); dl.push(await frame(p));
          const cs = await cands(p); const last = cs[cs.length - 1];
          const gap = dl[1].top - (last.y + last.h);
          await setQA(p, ''); dl.push(await frame(p));
          const same = dl.every((d) => ['top', 'left', 'w', 'h'].every((k) => Math.abs(d[k] - dl[0][k]) <= 1));
          res.push(`넓은 폭 대화상자 (없음·있음·사라진 뒤) ${dl.map((d) => `${Math.round(d.left)},${Math.round(d.top)} ${Math.round(d.w)}×${Math.round(d.h)}`).join(' / ')} 같음 ${same}, 마지막 줄 아래 끝→대화상자 위 ${Math.round(gap)}`);
          if (!same) throw new Error(res.join(' / '));
        }
        if (JSON.stringify(c1) !== '["home"]' || c2 || Math.abs(fb.top - fa.top) > 1) throw new Error(res.join(' / '));
        return `${w}: ` + res.join(' / ');
      }, p);
      await check(`A17-${w}`, async () => {
        const res = [];
        for (const way of ['transparent', 'esc']) {
          await openQA(p);
          await setQA(p, 'New #');
          const c = (await until(async () => { const c = await cands(p); return c.length ? c : null; }, 5000, 80)).value;
          const n0 = inserts.length;
          if (way === 'esc') await p.keyboard.press('Escape');
          else { const x = w < 600 ? Math.min(c[0].x + c[0].w + 40, w - 10) : 8; const y = w < 600 ? c[0].y + c[0].h / 2 : 8; await p.mouse.click(x, y); }
          const closed = await until(async () => (await byLabel(p, '빠른 추가').count()) === 0, 4000, 80);
          await sleep(500);
          await openQA(p);
          const f = tb(p, '새 할 일 제목'); await f.click(); await sleep(300);
          const kept = await f.inputValue().catch(() => null);
          const leftCard = (await cands(p)).length;
          res.push(`${way}: 닫힘 ${closed.ok}, 다시 열면 「${kept}」, 남은 카드 ${leftCard}, 저장 요청 ${inserts.length - n0}`);
          if (!closed.ok || kept !== 'New #' || inserts.length !== n0) throw new Error(res.join(' / '));
          await setQA(p, '');
        }
        return `${w}: ` + res.join(' / ');
      }, p);
      await setQA(p, '').catch(() => {});
      await p.keyboard.press('Escape'); await sleep(400);
    } finally { await ctx.close(); }
  }

  // ---- A14 (3) 많은 후보·낮은 화면, (4) 1280×500 ----
  for (let i = 0; i < 10; i++) ovt.push((await ins(tok, 'tags', { name: `ovt${String(i).padStart(2, '0')}x`, sort_order: 950 + i })).id);
  for (const [w, h] of [[411, 600], [1280, 500]]) {
    const { ctx, p } = await newPage(`low-${w}`, w, h, state);
    try {
      await check(`A14-low-${w}x${h}`, async () => {
        await L.openLoggedIn(p, openFlutter); await goList(p, '기본함'); await openQA(p);
        await setQA(p, 'x #ovt');
        await sleep(600);
        const cs = await cands(p);
        const topOk = cs.every((c) => c.y >= 0);
        const fr = await frame(p);
        // 카드 안 굴리기: 보이는 마지막 줄 이름이 바뀌는가
        let scrolled = null;
        if (cs.length) { await p.mouse.move(cs[0].x + cs[0].w / 2, cs[0].y + cs[0].h / 2); await p.mouse.wheel(0, 300); await sleep(500); const cs2 = await cands(p); scrolled = cs2.length && cs2[cs2.length - 1].l !== cs[cs.length - 1].l; }
        await p.screenshot({ path: join(ART, `${PFX}-a14-${w}x${h}.png`) });
        // 보내기는 된다
        await setQA(p, 'lowtest #ovt00x');
        const n0 = inserts.length; await p.keyboard.press('Enter');
        const insd = await until(async () => inserts.length > n0 ? inserts[inserts.length - 1] : null, SYNC_WAIT, 80);
        if (insd.ok) madeTasks.push(insd.value.id);
        const msg = `${w}×${h}: 보이는 후보 ${cs.length}개(태그 10개 중), 모두 화면 안 ${topOk}, 시트/대화상자 위 끝 ${Math.round(fr.top)}, 카드 안 굴림 ${scrolled}, 보내기 ${insd.ok} → artifacts/${PFX}-a14-${w}x${h}.png`;
        if (!topOk || !insd.ok) throw new Error(msg);  // 카드 높이 상한·안쪽 굴림은 화면으로 본다(접근성 노드는 굴려 가려진 줄도 남는다)
        return msg;
      }, p);
    } finally { await ctx.close(); }
  }

  // ---- A15 (2): 「#ho」 뒤 「me」 15·150·400ms ----
  await check('A15-type', async () => {
    const res = [];
    for (const [w, h] of [[1280, 900], [411, 840]]) {
      const { ctx, p } = await newPage(`a15-${w}`, w, h, state);
      try {
        await L.openLoggedIn(p, openFlutter); await goList(p, '기본함'); await openQA(p);
        for (const d of [15, 150, 400]) { await setQA(p, ''); await p.keyboard.type('#ho', { delay: d }); await sleep(d); await p.keyboard.type('me', { delay: d }); await sleep(400); res.push({ w, d, v: await val(p) }); }
        await setQA(p, '');
      } finally { await ctx.close(); }
    }
    const bad = res.filter((r) => r.v !== '#home');
    if (bad.length) throw new Error(JSON.stringify(bad));
    return `${res.length}건 모두 「#home」(1280·411 × 15·150·400ms)`;
  });

  // ---- A18 부모 연결 411×840 (캡처 22 와 같은 제목 꼴) ----
  await check('A18', async () => {
    const child = await ins(tok, 'tasks', { title: 'harness-s4b3o-child', list_id: inb.id, sort_order: -800 }); madeTasks.push(child.id);
    for (const [t, so] of [['Trip prep zq1', -799], ['Trip prep zq2', -798], ['Trip prep zq3', -797], ['📅 달력: 일정 zq4', -796]]) madeTasks.push((await ins(tok, 'tasks', { title: t, list_id: inb.id, sort_order: so })).id);
    const { ctx, p } = await newPage('a18', 411, 840, state, 2.625);
    try {
      await L.openLoggedIn(p, openFlutter); await goList(p, '기본함');
      await D.openDetailByRow(p, 'harness-s4b3o-child');
      await btn(p, '상세 더보기').click(); await sleep(700); await mi(p, '부모 작업 연결').click(); await sleep(1500);
      const s = tb(p, '부모 검색'); await s.click(); await sleep(300); await p.keyboard.type('zq', { delay: 40 }); await sleep(1200);
      await p.screenshot({ path: join(ART, `${PFX}-parent-link-411.png`) });
      const rows = await p.evaluate(() => { const lab = ((n) => n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim() || (n.querySelector('flt-semantics') ? '' : (n.innerText || '').trim())); return [...document.querySelectorAll('flt-semantics')].filter((n) => /^부모 후보 /.test(lab(n))).map((n) => { const r = n.getBoundingClientRect(); return { l: lab(n), y: r.y, h: r.height }; }); });
      writeFileSync(join(ART, `${PFX}-a18-rows.json`), JSON.stringify(rows, null, 1));
      await btn(p, '부모 연결 닫기').click(); await sleep(600);
      return `화면 artifacts/${PFX}-parent-link-411.png, 후보 노드 ${rows.length}개 높이 ${rows.map((r) => Math.round(r.h * 2.625)).join(',')}px (다섯 값은 평가자 픽셀 측정 스크립트로 판정)`;
    } finally { await ctx.close(); }
  });
} catch (e) { fail('RUN', first(e)); }
finally {
  if (madeTasks.length) await rpc(tok, 'purge_tasks', { p_task_ids: madeTasks, p_skip_trash: true });
  const stray = ((await rest(tok, `tasks?select=id,title&or=(title.like.lowtest*,title.like.${encodeURIComponent('Trip prep zq*')},title.like.${encodeURIComponent('*zq4')})`)).json ?? []).map((x) => x.id);
  if (stray.length) await rpc(tok, 'purge_tasks', { p_task_ids: stray, p_skip_trash: true });
  for (const id of [...ovt, ...madeTags]) await rest(tok, `tags?id=eq.${id}`, { method: 'DELETE' });
  info('CLEAN', `할 일 ${madeTasks.length + stray.length}개·태그 ${ovt.length + madeTags.length}개 지움`);
}
await browser.close();
if (pe.length) fail('PE', `페이지 예외 ${pe.length}: ${pe.slice(0, 3).join(' | ')}`); else pass('PE', '페이지 예외 0');
writeFileSync(join(ART, `${PFX}.log`), lines.join('\n') + '\n');
process.exit(failed ? 1 : 0);
