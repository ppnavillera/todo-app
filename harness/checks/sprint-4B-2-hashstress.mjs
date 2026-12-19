// 스프린트 4B-2 검수 2회차 (평가자 작성): 필수 수정 1(「#」 단추 뒤 글자 손실) 고침의 약점 시험.
// 고침은 웹 + 접근성 켠 때만 `unfocus` → 60ms 타이머 → `requestFocus` → 커서 복원(`app/lib/platform/input_focus/`, 60ms 는 [임시]).
// 이 스크립트는 계약 A19 의 「단추 뒤 300ms 쉬고 친다」보다 거친 조건을 잰다(판정 근거는 평가 파일에서 따로 정한다):
//   S1 단추를 누른 뒤 0·20·40·80·150ms 만 쉬고 바로 「ab12」(15ms 간격)
//   S2 CPU 를 느리게(CDP Emulation.setCPUThrottlingRate 6배·20배) 한 뒤 단추 → 300·600ms → 「ab12」
//   S3 「#」 단추 연속 두 번(50ms 간격) → 300ms → 「ab」
//   S4 「#」 → 「ho」 → 후보 home 누름 → 0ms·300ms 뒤 「x」
//   S5 키보드로 단추 누르기: 칸에 「ab」 → Tab → Enter → 0ms·300ms 뒤 「cd」 (INFO)
// SPRINT4B2_STRESS=1 일 때만 돈다(기본 SKIP). APP_URL 로 대상 빌드를 고른다(8080 디버그 접근성 켬, 다른 포트 릴리스 등).
// 계정 TEST_EMAIL. 할 일을 저장하지 않는다(칸을 비우고 Esc 로 닫는다). 후보용 태그 하나를 만들고 끝에 지운다.
// 출력: `PASS|FAIL|INFO <줄> <사유>`. FAIL 이 있으면 종료 코드 1. 결과 JSON 은 artifacts/<PFX>-hashstress.json.
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';

if (process.env.SPRINT4B2_STRESS !== '1') { console.log('SKIP STRESS — SPRINT4B2_STRESS=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { sleep, until, btn } = L;
const PFX = process.env.SPRINT4B2_PFX ?? 'sprint-4B-2-r2';
// SPRINT4B2_STRESS_ONLY=S2 처럼 주면 그 줄만(S1·S2 만 고를 수 있다. S3~S5 는 ONLY 가 있으면 건너뜀)
const ONLY = process.env.SPRINT4B2_STRESS_ONLY ? process.env.SPRINT4B2_STRESS_ONLY.split(',') : null;
const TAG = `hs${Date.now() % 100000}`;
const pe = [];
const out = [];
let failed = 0;
const rec = (kind, id, msg, data) => { out.push({ kind, id, msg, ...data }); console.log(`${kind} ${id} ${msg}`); if (kind === 'FAIL') failed++; };

const { token } = await R.userToken(E.email, E.password);
const made = await R.rest(token, 'tags', { method: 'POST', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ name: TAG, sort_order: 990 }) });
const tagId = made.json?.[0]?.id;
const browser = await chromium.launch();
const tb = (p, name) => p.getByRole('textbox', { name, exact: true }).first();
const field = (p) => tb(p, '새 할 일 제목');
const val = async (p) => field(p).inputValue().catch(() => null);
const active = (p) => p.evaluate(() => document.activeElement?.tagName ?? null);
async function clearField(p) {
  await field(p).click();
  await until(async () => ['INPUT', 'TEXTAREA'].includes(await active(p)), 5000, 60);
  await sleep(200);
  await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.press('Backspace'); await sleep(150);
}
async function openQA(p) {
  await btn(p, '빠른 추가 열기').click();
  const r = await until(async () => (await p.locator('flt-semantics[aria-label="빠른 추가"]').count()) > 0, 6000, 60);
  if (!r.ok) throw new Error('빠른 추가가 안 열림');
  await sleep(500);
}
try {
  for (const [w, h] of [[1280, 900], [411, 840]]) {
    const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w < 600 ? 2.625 : 1 });
    const p = await ctx.newPage();
    p.on('pageerror', (e) => pe.push(`[${w}] ${String(e.stack ?? e.message)}`));
    p.setDefaultTimeout(L.STEP_LIMIT);
    const cdp = await ctx.newCDPSession(p);
    try {
      await L.login(p, E.email, E.password, openFlutter);
      await openQA(p);
      // S1 단추 직후 바로 치기
      for (const gap of (ONLY && !ONLY.includes('S1')) ? [] : [0, 20, 40, 80, 150]) {
        await clearField(p);
        await btn(p, '빠른 추가 태그').click();
        if (gap) await sleep(gap);
        await p.keyboard.type('ab12', { delay: 15 });
        await sleep(400);
        const v = await val(p);
        rec(v === '#ab12' ? 'PASS' : 'FAIL', `S1-${w}-${gap}ms`, `단추 뒤 ${gap}ms 뒤 「ab12」 → 칸 「${v}」(기대 「#ab12」), 포커스 ${await active(p)}`, { w, gap, v });
      }
      // S2 CPU 느리게 (2회차 추가: 80·150ms — 손실 구간이 CPU 속도에 따라 늘어나는지)
      if (!ONLY || ONLY.includes('S2')) for (const [rate, gaps] of [[6, [80, 150, 300, 600]], [20, [80, 150, 300, 600]]]) {
        await cdp.send('Emulation.setCPUThrottlingRate', { rate });
        for (const gap of gaps) {
          await clearField(p);
          await btn(p, '빠른 추가 태그').click();
          await sleep(gap);
          await p.keyboard.type('ab12', { delay: 15 });
          await sleep(1500);
          const v = await val(p);
          rec(v === '#ab12' ? 'PASS' : 'FAIL', `S2-${w}-x${rate}-${gap}ms`, `CPU ${rate}배 느림, 단추 뒤 ${gap}ms → 「ab12」 → 칸 「${v}」`, { w, rate, gap, v });
        }
        await cdp.send('Emulation.setCPUThrottlingRate', { rate: 1 });
        await sleep(500);
      }
      if (!ONLY) {
      // S3 연속 「#」
      await clearField(p);
      await btn(p, '빠른 추가 태그').click(); await sleep(50); await btn(p, '빠른 추가 태그').click();
      await sleep(300); await p.keyboard.type('ab', { delay: 15 }); await sleep(400);
      { const v = await val(p); rec(v === '# #ab' ? 'PASS' : 'FAIL', `S3-${w}`, `「#」 연속 두 번(50ms) → 300ms → 「ab」 → 칸 「${v}」(기대 「# #ab」)`, { w, v }); }
      // S4 후보 고른 뒤
      for (const gap of [0, 300]) {
        await clearField(p);
        await btn(p, '빠른 추가 태그').click(); await sleep(300);
        await p.keyboard.type(TAG.slice(0, 3), { delay: 40 }); await sleep(500);
        const cand = btn(p, `빠른 추가 태그 후보 ${TAG}`);
        if (!(await cand.count())) { rec('FAIL', `S4-${w}-${gap}ms`, `후보 ${TAG} 가 안 보임, 칸 「${await val(p)}」`, { w, gap }); continue; }
        await cand.click();
        if (gap) await sleep(gap);
        await p.keyboard.type('x', { delay: 15 }); await sleep(400);
        const v = await val(p);
        rec(v === `#${TAG} x` ? 'PASS' : 'FAIL', `S4-${w}-${gap}ms`, `후보 고른 뒤 ${gap}ms → 「x」 → 칸 「${v}」(기대 「#${TAG} x」)`, { w, gap, v });
      }
      // S5 키보드로 단추
      for (const gap of [0, 300]) {
        await clearField(p);
        await p.keyboard.type('ab', { delay: 15 }); await sleep(200);
        await p.keyboard.press('Tab'); await sleep(200);
        const focusedName = await p.evaluate(() => document.activeElement?.getAttribute('aria-label') ?? document.activeElement?.tagName);
        await p.keyboard.press('Enter');
        if (gap) await sleep(gap);
        await p.keyboard.type('cd', { delay: 15 }); await sleep(400);
        const v = await val(p);
        rec('INFO', `S5-${w}-${gap}ms`, `칸 「ab」 → Tab(포커스 「${focusedName}」) → Enter → ${gap}ms → 「cd」 → 칸 「${v}」`, { w, gap, v, focusedName });
      }
      }
      await clearField(p);
      await p.keyboard.press('Escape'); await sleep(500);
    } catch (e) {
      rec('FAIL', `RUN-${w}`, `중단: ${L.first(e)}`, { w });
      await p.screenshot({ path: join(L.ART, `${PFX}-hashstress-fail-${w}.png`) }).catch(() => {});
    } finally { await ctx.close(); }
  }
} finally {
  if (tagId) await R.rest(token, `tags?id=eq.${tagId}`, { method: 'DELETE' });
  await browser.close();
}
if (pe.length) { failed++; console.log(`FAIL PE 페이지 예외 ${pe.length}건 → harness/checks/artifacts/${PFX}-hashstress-pe.log`); writeFileSync(join(L.ART, `${PFX}-hashstress-pe.log`), pe.join('\n\n')); }
writeFileSync(join(L.ART, `${PFX}-hashstress.json`), JSON.stringify({ app: L.APP_URL, out }, null, 1));
process.exit(failed ? 1 : 0);
