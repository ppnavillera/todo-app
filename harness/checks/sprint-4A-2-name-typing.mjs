// 스프린트 4A-2 검수 2회차 (평가자 작성): 빈 이름 칸에 글을 칠 때 글자가 빠지는가 (A63 수정 뒤 회귀 의심).
// 1회차에는 같은 typeIntoAny(15ms 간격)로 A27·A28·A28b 가 통과했고, 2회차 FULL 에서 세 곳 모두 한 글자씩 빠졌다.
// 폭 1280·411 에서 「목록 추가」(빈 칸)와 「새로 만들기 → 태그」(빈 칸)에 글자 간격 15·150·400ms 로 쳐서 칸 값을 읽는다. 저장하지 않고 닫는다.
// 계정 TEST_EMAIL, 서버에 아무것도 만들지 않는다. SPRINT4A2_NAMETYPE=1 일 때만 돈다(기본 SKIP — 통과 근거 아님).
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';

if (process.env.SPRINT4A2_NAMETYPE !== '1') { console.log('SKIP NAMETYPE — SPRINT4A2_NAMETYPE=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv();
const browser = await chromium.launch();
const rows = [];
let code = 0;
const pe = [];
const name = (p) => p.getByRole('textbox', { name: '이름', exact: true }).or(p.getByRole('textbox')).first();
async function openDialog(p, kind) {
  if ((await L.SEL.menuAdd(p).count()) === 0) { await L.SEL.menuOpen(p).click(); await L.sleep(600); }
  await L.SEL.menuAdd(p).click(); await L.sleep(300);
  await L.btn(p, '새로 만들기').click(); await L.sleep(400);
  await L.btn(p, kind).last().click(); await L.sleep(1200);
}
async function closeDialog(p, kind) {
  if (kind === '목록' && (await L.btn(p, '닫기').count())) await L.btn(p, '닫기').click();
  else await p.keyboard.press('Escape');
  await L.sleep(800);
}
try {
  for (const [w, h] of [[1280, 900], [411, 840]]) {
    const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w < 600 ? 2.625 : 1 });
    const p = await ctx.newPage();
    p.on('pageerror', (e) => pe.push(String(e.message).split('\n')[0]));
    await L.login(p, E.email, E.password, openFlutter);
    for (const kind of ['목록', '태그']) {
      for (const delay of [15, 150, 400]) {
        const text = 'ab12';
        await openDialog(p, kind);
        const f = name(p);
        await f.click();
        await L.until(async () => (await p.evaluate(() => document.activeElement?.tagName)) === 'INPUT', 5000, 100);
        await L.sleep(400);
        const focusBefore = await p.evaluate(() => document.activeElement?.tagName);
        await p.keyboard.type(text, { delay });
        await L.sleep(300);
        const got = await f.inputValue().catch(() => '(읽기 실패)');
        const focusAfter = await p.evaluate(() => document.activeElement?.tagName);
        const ok = got === text;
        rows.push(ok);
        console.log(`${ok ? 'PASS' : 'FAIL'} NAMETYPE ${w} ${kind} 간격 ${delay}ms: 친 「${text}」 → 칸 「${got}」 (포커스 전 ${focusBefore} 뒤 ${focusAfter})`);
        if (!ok) { code = 1; await p.screenshot({ path: join(L.ART, `sprint-4A-2-r2-nametype-${w}-${kind === '목록' ? 'list' : 'tag'}-${delay}.png`) }); }
        await closeDialog(p, kind);
      }
    }
    // A63 미리 채운 칸 (1회차 필수 수정 1) + 미리 채운 칸에 덧붙여 치기 — 1280 에서만, REST 로 만든 목록·폴더·태그
    if (w === 1280) {
      const R = L.makeRest(E); const { token } = await R.userToken(E.email, E.password);
      const st = String(Date.now() % 100000);
      const g = await R.ins(token, 'list_groups', { name: `S4A2N폴더${st}`, sort_order: 950 });
      const l = await R.ins(token, 'lists', { name: `S4A2N목록${st}`, sort_order: 951, group_id: g.id });
      await R.ins(token, 'tags', { name: `s4a2ntag${st}`, sort_order: 952 });
      await L.openLoggedIn(p, openFlutter);
      await L.until(async () => (await L.btn(p, `메뉴 S4A2N폴더${st}`).count()) > 0, L.SYNC_WAIT);
      const tbInfo = async () => { const tb = p.getByRole('textbox', { name: '이름', exact: true }); const n = await tb.count(); const aria = n ? await tb.first().getAttribute('aria-label') : null; return { n, aria }; };
      const appendCheck = async (where, before) => {
        // 정보만: 칸 오른쪽 끝을 눌러 커서를 글 끝에 두고 덧붙인다(가운데를 누르면 커서가 글 가운데에 가고 End 가 듣지 않는 경우가 있어 판정에 쓰지 않는다).
        const tb = p.getByRole('textbox').first(); const bb = await tb.boundingBox();
        if (bb) await p.mouse.click(bb.x + bb.width - 4, bb.y + bb.height / 2); else await tb.click();
        await L.sleep(400);
        await p.keyboard.press('End'); await p.keyboard.type('Z9', { delay: 150 }); await L.sleep(400);
        const v = await tb.inputValue().catch(() => '(읽기 실패)');
        console.log(`INFO NAMETYPE 미리 채운 칸 ${where}: 「${before}」 끝에 Z9 (150ms) → 「${v}」 (${v === before + 'Z9' ? '같음' : '다름'}, 판정 아님)`);
      };
      const rename = async (rowName, item, where, before) => {
        if ((await L.btn(p, `메뉴 ${rowName}`).count()) === 0 && (await L.btn(p, `메뉴 S4A2N폴더${st}`).count())) { await L.btn(p, `메뉴 S4A2N폴더${st}`).click(); await L.sleep(600); }
        if ((await L.btn(p, `메뉴 ${rowName}`).count()) === 0 && (await L.btn(p, '메뉴 태그').count())) { await L.btn(p, '메뉴 태그').click(); await L.sleep(600); }
        await L.btn(p, `메뉴 ${rowName}`).first().click({ button: 'right' }); await L.sleep(700);
        await p.getByRole('menuitem', { name: item, exact: true }).or(L.btn(p, item)).first().click(); await L.sleep(1200);
        const r = await tbInfo(); const ok = r.n === 1 && !!r.aria; if (!ok) code = 1;
        console.log(`${ok ? 'PASS' : 'FAIL'} A63(웹) ${where}: textbox 「이름」 ${r.n}개, aria-label ${JSON.stringify(r.aria)}`);
        await appendCheck(where, before);
        if (await L.btn(p, '닫기').count()) await L.btn(p, '닫기').click(); else await p.keyboard.press('Escape');
        await L.sleep(800); if (await L.btn(p, '취소').count()) { await L.btn(p, '취소').click(); await L.sleep(500); }
      };
      await rename(`S4A2N목록${st}`, '편집', '목록 편집', `S4A2N목록${st}`);
      await rename(`S4A2N폴더${st}`, '이름 바꾸기', '폴더 이름 바꾸기', `S4A2N폴더${st}`);
      await rename(`s4a2ntag${st}`, '이름 바꾸기', '태그 이름 바꾸기', `s4a2ntag${st}`);
      await R.rpc(token, 'delete_list', { p_list_id: l.id });
      await R.rest(token, `list_groups?id=eq.${g.id}`, { method: 'DELETE' });
      await R.rpc(token, 'delete_tag', { p_name: `s4a2ntag${st}` });
    }
    await ctx.close();
  }
} catch (e) {
  console.log(`FAIL NAMETYPE 진행 실패: ${String(e.message).split('\n')[0]}`); code = 1;
}
if (pe.length) { console.log(`FAIL PE 페이지 예외 ${pe.length}건: ${pe.slice(0, 3).join(' | ')}`); code = 1; } else console.log('PASS PE 페이지 예외 0');
await browser.close();
process.exit(code);
