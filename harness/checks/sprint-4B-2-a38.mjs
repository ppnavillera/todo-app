// 스프린트 4B-2 검수 2회차 (평가자 작성): A38 직접 확인용 화면 찍기 — 세 폭(500·900·1400)에서 긴 제목(100자)·하위 20개 상세의 위·스크롤 끝,
// 「더 보기」 안쪽 시트, 부모 연결 화면, 빠른 추가. 판정은 평가자가 그림을 보고 한다(이 스크립트는 PASS 를 내지 않는다, 페이지 예외만 FAIL).
// SPRINT4B2_A38=1 일 때만 돈다(기본 SKIP). 계정 TEST_EMAIL, 만든 행은 끝에 지운다.
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';

if (process.env.SPRINT4B2_A38 !== '1') { console.log('SKIP A38 — SPRINT4B2_A38=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { sleep, until, btn } = L;
const PFX = 'sprint-4B-2-r2-a38';
const { token } = await R.userToken(E.email, E.password);
const inb = (await R.rest(token, 'lists?select=id&is_inbox=eq.true')).json[0];
const stamp = String(Date.now() % 100000);
const long = `A38긴제목${stamp}-` + '가나다라마바사아자차카타파하'.repeat(10);
const title = long.slice(0, 100);
const parent = await R.ins(token, 'tasks', { title, list_id: inb.id, sort_order: -995 });
const ids = [parent.id];
for (let i = 1; i <= 20; i++) ids.push((await R.ins(token, 'tasks', { title: `A38하위${String(i).padStart(2, '0')}`, list_id: inb.id, parent_id: parent.id, sort_order: i })).id);
const pe = [];
const shots = [];
const browser = await chromium.launch();
const shot = async (p, name) => { const f = `${PFX}-${name}.png`; await p.screenshot({ path: join(L.ART, f) }); shots.push(f); };
try {
  for (const [w, h] of [[500, 900], [900, 900], [1400, 900]]) {
    const ctx = await browser.newContext({ viewport: { width: w, height: h } });
    const p = await ctx.newPage();
    p.on('pageerror', (e) => pe.push(`[${w}] ${String(e.stack ?? e.message)}`));
    p.setDefaultTimeout(L.STEP_LIMIT);
    try {
      await L.login(p, E.email, E.password, openFlutter);
      await D.openDetailByRow(p, title);
      await sleep(1200);
      await shot(p, `${w}-detail-top`);
      const box = await p.locator('flt-semantics[aria-label="할 일 상세"]').first().boundingBox();
      if (box) { await p.mouse.move(box.x + box.width / 2, box.y + box.height * 0.6); for (let k = 0; k < 15; k++) { await p.mouse.wheel(0, 400); await sleep(120); } }
      await sleep(800);
      const lastSub = await p.getByRole('button', { name: 'A38하위20 열기', exact: true }).count();
      const addRow = await p.getByRole('button', { name: '하위 할일 추가', exact: true }).count();
      console.log(`INFO A38 ${w} 스크롤 끝: 「하위 A38하위20 열기」 아님 확인용 — 「A38하위20 열기」 ${lastSub}, 「하위 할일 추가」 ${addRow}, 하위 20 열기 ${await p.getByRole('button', { name: '하위 A38하위20 열기', exact: true }).count()}`);
      await shot(p, `${w}-detail-scrolled`);
      await btn(p, '상세 더보기').click(); await sleep(900);
      await shot(p, `${w}-more-sheet`);
      await p.getByRole('menuitem', { name: '더 보기', exact: true }).first().click(); await sleep(900);
      await shot(p, `${w}-more-inner`);
      await p.keyboard.press('Escape'); await sleep(700);
      await btn(p, '상세 더보기').click(); await sleep(900);
      await p.getByRole('menuitem', { name: '부모 작업 연결', exact: true }).first().click(); await sleep(1300);
      await shot(p, `${w}-parent-link`);
      await p.keyboard.press('Escape'); await sleep(700);
      await p.keyboard.press('Escape'); await sleep(900);
      await btn(p, '빠른 추가 열기').click(); await sleep(900);
      await btn(p, '빠른 추가 태그').click(); await sleep(700);
      await shot(p, `${w}-quickadd-hash`);
      const f = p.getByRole('textbox', { name: '새 할 일 제목', exact: true }).first();
      await f.click(); await sleep(200); await p.keyboard.press('ControlOrMeta+A'); await p.keyboard.press('Backspace');
      await p.keyboard.press('Escape'); await sleep(600);
    } catch (e) {
      console.log(`INFO A38 ${w} 중단: ${L.first(e)}`);
      await shot(p, `${w}-stopped`).catch(() => {});
    } finally { await ctx.close(); }
  }
} finally {
  await R.rpc(token, 'purge_tasks', { p_task_ids: ids, p_skip_trash: true });
  await browser.close();
}
console.log(`INFO A38 그림 ${shots.length}장: artifacts/${PFX}-*.png`);
if (pe.length) { console.log(`FAIL PE 페이지 예외 ${pe.length}건 → artifacts/${PFX}-pe.log`); writeFileSync(join(L.ART, `${PFX}-pe.log`), pe.join('\n\n')); process.exit(1); }
console.log('PASS PE 페이지 예외 0');
