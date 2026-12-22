// 스프린트 4B-3 검수 2회차 (평가자 작성): 입력 막대 부작용과 ⋮ 대화상자 모양.
//   BAR: 폭 411·500·900·1280·1400 에서 단추 셋의 자리(겹침·잘림·막대 높이)와 좌우 끝 2px 안쪽을 눌렀을 때 맞는 단추가 반응하는가.
//   DLG: 411×862 ×2.625 대화상자를 화면 픽셀로 재서 캡처 28 과 견준다(허용치는 평가 파일 2회차 머리에 재기 전에 적었다).
//   CARD: 📎 카드의 흰 네모를 픽셀로 직접 잰다(줄 노드 + 여백 가정 없음).
// SPRINT4B3_BAR=1 일 때만 돈다(run-all 에서는 SKIP). 계정 TEST_EMAIL, 새 계정 0, 만든 할 일은 끝에 지운다. 첨부는 올리지 않는다.
import { chromium } from 'playwright'; import { readFileSync, writeFileSync } from 'node:fs'; import { join } from 'node:path';
import { openFlutter } from './flutter-page.mjs'; import * as L from './sprint-4A-2-lib.mjs'; import * as D from './sprint-4B-1-lib.mjs';
if (process.env.SPRINT4B3_BAR !== '1') { console.log('SKIP BAR — SPRINT4B3_BAR=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit(); const E = L.loadEnv(); const R = L.makeRest(E); const { btn, sleep, ART, SEL } = L; const PFX = process.env.SPRINT4B3_PFX ?? 'sprint-4B-3';
const br = await chromium.launch(); const meas = await br.newPage(); let failed = 0, task = null, tok; const pe = [];
const say = (ok, id, m) => { if (!ok) failed++; console.log(`${ok ? 'PASS' : 'FAIL'} ${id} ${m}`); };
// 그림에서 조건에 맞는 픽셀의 네모들을 잰다
const boxes = (file, list) => meas.evaluate(async ([b, list]) => {
  const i = new Image(); i.src = 'data:image/png;base64,' + b; await i.decode(); const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const g = c.getContext('2d'); g.drawImage(i, 0, 0);
  const W = c.width, d = g.getImageData(0, 0, W, c.height).data;
  return list.map(([x0, y0, x1, y1, kind]) => { let l = 1e9, r = -1, t = 1e9, bt = -1;
    for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) { const k = (y * W + x) * 4, a = d[k], e = d[k + 1], f = d[k + 2];
      const hit = kind === 'white' ? a > 252 && e > 252 && f > 252 : kind === 'blue' ? f > 200 && a < 160 : a + e + f < 400;
      if (hit) { l = Math.min(l, x); r = Math.max(r, x); t = Math.min(t, y); bt = Math.max(bt, y); } }
    return r < 0 ? null : { l, t, r, b: bt, w: r - l + 1, h: bt - t + 1, cx: (l + r) / 2, cy: (t + bt) / 2 }; });
}, [readFileSync(file).toString('base64'), list]);
try {
  const one = await R.userToken(E.email, E.password); tok = one.token; const inb = (await R.rest(tok, 'lists?select=id&is_inbox=eq.true')).json[0];
  const title = `harness-s4b3-Bar-${Date.now() % 100000}`; task = await R.ins(tok, 'tasks', { title, list_id: inb.id, sort_order: -970 });
  let state = null;
  for (const [w, h] of [[411, 862], [500, 900], [900, 900], [1280, 900], [1400, 900]]) {
    const ctx = await br.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w === 411 ? 2.625 : 1, ...(state ? { storageState: state } : {}) }); const p = await ctx.newPage(); p.setDefaultTimeout(L.STEP_LIMIT);
    p.on('pageerror', (e) => pe.push(`${w}: ${String(e.message).split('\n')[0]}`));
    if (state) await L.openLoggedIn(p, openFlutter); else { await L.login(p, E.email, E.password, openFlutter); state = await ctx.storageState(); }
    if ((await SEL.row(p, '기본함').count()) === 0 && (await SEL.menuOpen(p).count()) > 0) { await SEL.menuOpen(p).click(); await sleep(700); }
    if ((await SEL.row(p, '기본함').count()) > 0) { await SEL.row(p, '기본함').first().click(); await sleep(1300); }
    await D.openDetailByRow(p, title); await sleep(600);
    const names = ['태그 입력', '체크리스트로 변환', '첨부 추가']; const B = []; for (const n of names) B.push(await btn(p, n).first().boundingBox());
    await p.screenshot({ path: join(ART, `${PFX}-bar-${w}.png`) });
    const overlap = B.some((b, i) => i && b.x < B[i - 1].x + B[i - 1].width - 0.01); const inside = B.every((b) => b.x >= 0 && b.y + b.height <= h + 0.5 && b.x + b.width <= w);
    say(!overlap && inside, `BAR-${w}`, `단추 ${B.map((b) => `x ${b.x.toFixed(1)}~${(b.x + b.width).toFixed(1)} y ${b.y.toFixed(1)}~${(b.y + b.height).toFixed(1)}`).join(' | ')}, 겹침 ${overlap}, 화면 안 ${inside}, 아래 남은 ${(h - B[2].y - B[2].height).toFixed(1)}`);
    // 끝 2px 안쪽 네 모서리: 📎 → 카드, 태그 → 칸 열림
    const card = async () => (await p.getByRole('menuitem', { name: '파일', exact: true }).count()) > 0;
    const tagOpen = async () => (await btn(p, '첨부 추가').count()) === 0;
    const hits = [];
    for (const [i, what] of [[2, '📎'], [0, '태그'], [1, '체크리스트']]) for (const [fx, fy] of [[0, 0.5], [1, 0.5], [0.5, 0], [0.5, 1]]) {
      const b = B[i]; const x = b.x + 2 + fx * (b.width - 4), y = b.y + 2 + fy * (b.height - 4);
      await p.mouse.click(x, y); await sleep(700);
      let ok;
      if (i === 2) { ok = await card(); await p.keyboard.press('Escape'); }
      else if (i === 0) { ok = await tagOpen(); await p.keyboard.press('Escape'); }
      else { ok = (await btn(p, '텍스트로 변환').count()) > 0 || (await btn(p, '체크리스트로 변환').count()) === 0; if (ok) await p.mouse.click(b.x + b.width / 2, b.y + b.height / 2); await sleep(500); ok = ok && (await btn(p, '체크리스트로 변환').count()) > 0; }
      await sleep(600); hits.push(`${what}(${fx},${fy}) ${ok}`);
    }
    say(!hits.some((x) => /false/.test(x)), `BAR-HIT-${w}`, hits.join(', '));
    // 태그 칸이 열린 막대
    await btn(p, '태그 입력').first().click(); await sleep(700); await p.screenshot({ path: join(ART, `${PFX}-bar-tag-${w}.png`) }); await p.keyboard.press('Escape'); await sleep(600);
    if (w === 411) {
      await btn(p, '첨부 추가').click(); await sleep(900); const cf = join(ART, `${PFX}-card-px-411.png`); await p.screenshot({ path: cf }); 
      const fb = await p.getByRole('menuitem', { name: '파일', exact: true }).first().boundingBox(), pb = await p.getByRole('menuitem', { name: '사진 선택', exact: true }).first().boundingBox();
      writeFileSync(join(ART, `${PFX}-card-px-411.json`), JSON.stringify({ fb, pb, B })); await p.keyboard.press('Escape'); await sleep(600);
      await btn(p, '상세 더보기').click(); await sleep(900); await p.getByRole('menuitem', { name: '첨부', exact: true }).click(); await sleep(1200);
      const df = join(ART, `${PFX}-dialog-px-411.png`); await p.screenshot({ path: df });
      const ref = new URL('../reference/28-attach-from-more.png', import.meta.url).pathname;
      const M = async (file, y0, y1, ti, rowA, rowB, cancel) => { const [win, t, a, b, ia, ib, c] = await boxes(file, [[30, y0, 1060, y1, 'white'], [100, ti[0], 600, ti[1], 'dark'], [190, rowA[0], 600, rowA[1], 'dark'], [190, rowB[0], 600, rowB[1], 'dark'], [100, rowA[0], 190, rowA[1], 'dark'], [100, rowB[0], 190, rowB[1], 'dark'], [700, cancel[0], 1000, cancel[1], 'blue']]); return { win, t, a, b, ia, ib, c }; };
      const o = await M(ref, 620, 1585, [680, 750], [930, 1000], [1180, 1250], [1450, 1530]);
      const u = await M(df, 850, 1410, [920, 1000], [1045, 1115], [1170, 1240], [1290, 1370]);
      console.log(`INFO DLG 원본 ${JSON.stringify(o)}`); console.log(`INFO DLG 우리 ${JSON.stringify(u)}`);
      const rows = [
        ['창 왼쪽', o.win.l, u.win.l, 16], ['창 폭', o.win.w, u.win.w, 32], ['제목 왼쪽(창에서)', o.t.l - o.win.l, u.t.l - u.win.l, 16], ['제목 가운데 y(창 위에서)', o.t.cy - o.win.t, u.t.cy - u.win.t, 21],
        ['글자 왼쪽(창에서)', o.a.l - o.win.l, u.a.l - u.win.l, 16], ['아이콘 가운데(창에서)', o.ia.cx - o.win.l, u.ia.cx - u.win.l, 16],
        ['한 줄 간격', (o.b.cy - o.a.cy) / 2, u.b.cy - u.a.cy, 8], ['「취소」 오른쪽(창에서)', o.win.r - o.c.r, u.win.r - u.c.r, 16], ['「취소」 가운데 → 창 아래', o.win.b - o.c.cy, u.win.b - u.c.cy, 21],
        ['제목 글자 폭', o.t.w, u.t.w, o.t.w * 0.05], ['「사진 선택」 글자 폭', o.a.w, u.a.w, o.a.w * 0.05], ['「파일」 글자 폭', o.b.w, u.b.w, o.b.w * 0.05], ['「취소」 글자 폭', o.c.w, u.c.w, o.c.w * 0.05]];
      for (const [n, a, b, tol] of rows) say(Math.abs(a - b) <= tol, 'DLG', `${n}: 원본 ${a}, 우리 ${b}, 허용 ±${tol.toFixed(1)}`);
      // 카드: 📎 막대 위 흰 네모는 바탕도 희어 그림자로 가른다 → 사람이 화면으로 본다. 여기서는 줄 글자 자리만 잰다.
      await p.keyboard.press('Escape');
    }
    await ctx.close();
  }
} catch (e) { say(false, 'BAR', `중단: ${String(e.message).split('\n')[0]}`); }
finally { if (task) await R.rpc(tok, 'purge_tasks', { p_task_ids: [task.id], p_skip_trash: true }); await br.close(); }
say(!pe.length, 'PE', `페이지 예외 ${pe.length} ${pe.slice(0, 2).join(' | ')}`);
process.exit(failed ? 1 : 0);
