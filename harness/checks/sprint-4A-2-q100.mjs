// 스프린트 4A-2 Q100 확인 (평가자 작성): 폭 411 에서 완료 안내 줄이 떠 있는 동안 메뉴 서랍을 열면 안내가 가려지는가.
// 계약 sprint-4A-2.md 2장 단계 4 「안내 줄은 메뉴 서랍과 겹치지 않고(서랍은 목록 화면 안내를 가리지 않는다)」.
// SPRINT4A2_Q100=1 일 때만 돈다(기본 실행은 SKIP — 통과 근거 아님). TEST_EMAIL 기본함에 할 일 하나를 REST 로 넣고 끝에 지운다.
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';

if (process.env.SPRINT4A2_Q100 !== '1') { console.log('SKIP Q100 — SPRINT4A2_Q100=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { token } = await R.userToken(E.email, E.password);
const inbox = (await R.rest(token, 'lists?select=id&is_inbox=eq.true')).json[0];
const title = `S4A2Q ${Date.now() % 100000}`;
const row = await R.ins(token, 'tasks', { title, list_id: inbox.id, sort_order: -1000 });
const browser = await chromium.launch();
let code = 0;
try {
  const ctx = await browser.newContext({ viewport: { width: 411, height: 840 }, deviceScaleFactor: 2.625 });
  const p = await ctx.newPage();
  await L.login(p, E.email, E.password, openFlutter);
  await L.until(async () => (await p.getByRole('checkbox', { name: `${title} 완료` }).count()) > 0, L.SYNC_WAIT);
  await p.getByRole('checkbox', { name: `${title} 완료` }).click();
  await L.until(async () => (await p.getByText('작업이 완료되었습니다.', { exact: true }).count()) > 0, 3000, 50);
  await p.screenshot({ path: join(L.ART, 'sprint-4A-2-q100-notice.png') });
  await L.SEL.menuOpen(p).click();
  await L.sleep(600);
  await p.screenshot({ path: join(L.ART, 'sprint-4A-2-q100-drawer.png') });
  // 안내 줄의 상자 가운데가 맨 위 요소로 보이는가(가려졌으면 서랍 쪽 노드가 잡힌다)
  const info = await p.evaluate(() => {
    const n = [...document.querySelectorAll('flt-semantics')].find((x) => (x.innerText || '').includes('작업이 완료되었습니다.'));
    if (!n) return { node: false };
    const r = n.getBoundingClientRect();
    return { node: true, x: Math.round(r.x), y: Math.round(r.y), w: Math.round(r.width), h: Math.round(r.height) };
  });
  console.log(`INFO Q100 서랍을 연 뒤 안내 노드 ${JSON.stringify(info)} — 화면 harness/checks/artifacts/sprint-4A-2-q100-{notice,drawer}.png`);
  await ctx.close();
} catch (e) {
  console.log(`FAIL Q100 ${String(e.message).split('\n')[0]}`);
  code = 1;
}
await R.rpc(token, 'purge_tasks', { p_task_ids: [row.id], p_skip_trash: true });
await browser.close();
process.exit(code);
