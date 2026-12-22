// 스프린트 4B-3 A44 (5) (평가자 작성): 첨부 카드 자리를 411×862 ×2.625 화면 픽셀로 재서 캡처 23 과 나란히 적는다. 데스크톱 UA 와 안드로이드 크롬 UA 둘 다.
// 재는 것은 캡처와 같은 방법(보이는 카드 가장자리·보이는 📎 그림)이다. SPRINT4B3_CARDSHAPE=1 일 때만 돈다(run-all 에서는 SKIP).
import { chromium } from 'playwright'; import { readFileSync } from 'node:fs'; import { join } from 'node:path';
import { openFlutter } from './flutter-page.mjs'; import * as L from './sprint-4A-2-lib.mjs'; import * as D from './sprint-4B-1-lib.mjs';
if (process.env.SPRINT4B3_CARDSHAPE !== '1') { console.log('SKIP A44 (5) — SPRINT4B3_CARDSHAPE=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit(); const E = L.loadEnv(); const R = L.makeRest(E); const { btn, sleep, ART, SEL } = L; const PFX = process.env.SPRINT4B3_PFX ?? 'sprint-4B-3';
const UA = 'Mozilla/5.0 (Linux; Android 14; Pixel 6a) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';
const br = await chromium.launch(); const meas = await br.newPage(); let failed = 0; let task = null; let tok;
const clip = (file, x0, x1, y0) => meas.evaluate(async ([b, x0, x1, y0]) => { const i = new Image(); i.src = 'data:image/png;base64,' + b; await i.decode(); const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const g = c.getContext('2d'); g.drawImage(i, 0, 0); const W = c.width, d = g.getImageData(0, 0, W, c.height).data; let l = 1e9, r = -1, t = 1e9, bt = -1; for (let y = y0; y < c.height; y++) for (let x = x0; x < x1; x++) { const k = (y * W + x) * 4; if (d[k] + d[k + 1] + d[k + 2] < 400) { l = Math.min(l, x); r = Math.max(r, x); t = Math.min(t, y); bt = Math.max(bt, y); } } return { l, r, t, b: bt }; }, [readFileSync(file).toString('base64'), x0, x1, y0]);
const ref = await clip(new URL('../reference/23-attach-menu.png', import.meta.url).pathname, 270, 360, 2160);
console.log(`INFO 캡처 23: 카드 왼쪽 254·폭 525·아래 끝 2131(눈금), 📎 그림 ${JSON.stringify(ref)} → 카드 아래 끝→📎 위 ${ref.t - 2131}, 카드 왼쪽→📎 왼쪽 ${ref.l - 254}`);
try {
  const one = await R.userToken(E.email, E.password); tok = one.token; const inb = (await R.rest(tok, 'lists?select=id&is_inbox=eq.true')).json[0];
  const title = `harness-s4b3-Card-${Date.now() % 100000}`; task = await R.ins(tok, 'tasks', { title, list_id: inb.id, sort_order: -960 });
  for (const [name, ua] of [['desktop', null], ['mobile', UA]]) {
    const ctx = await br.newContext({ viewport: { width: 411, height: 862 }, deviceScaleFactor: 2.625, ...(ua ? { userAgent: ua } : {}) }); const p = await ctx.newPage(); p.setDefaultTimeout(L.STEP_LIMIT);
    await L.login(p, E.email, E.password, openFlutter);
    if ((await SEL.row(p, '기본함').count()) === 0 && (await SEL.menuOpen(p).count()) > 0) { await SEL.menuOpen(p).click(); await sleep(700); await SEL.row(p, '기본함').first().click(); await sleep(1300); }
    await D.openDetailByRow(p, title); await btn(p, '첨부 추가').click(); await sleep(900);
    const f = await p.getByRole('menuitem', { name: '파일', exact: true }).first().boundingBox(); const file = join(ART, `${PFX}-card-${name}-411.png`); await p.screenshot({ path: file });
    const k = 2.625, left = Math.round(f.x * k), bottom = Math.round((f.y + f.height + 8) * k), c = await clip(file, 240, 380, Math.round((862 - 48) * k) + 6);
    const gap = c.t - bottom, ok = Math.abs(left - 255) <= 16 && Math.abs(gap - 50) <= 21; if (!ok) failed++;
    console.log(`${ok ? 'PASS' : 'FAIL'} A44(5)-${name} 카드 왼쪽 ${left}(255±16), 폭 ${Math.round(f.width * k)}, 카드 아래 끝 ${bottom}, 📎 그림 ${JSON.stringify(c)} → 간격 ${gap}(50±21), 카드 왼쪽→📎 왼쪽 ${c.l - left} → ${file.split('/').pop()}`);
    await ctx.close();
  }
} catch (e) { failed++; console.log(`FAIL A44(5) 중단: ${String(e.message).split('\n')[0]}`); }
finally { if (task) await R.rpc(tok, 'purge_tasks', { p_task_ids: [task.id], p_skip_trash: true }); await br.close(); }
process.exit(failed ? 1 : 0);
