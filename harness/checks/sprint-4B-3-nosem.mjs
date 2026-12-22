// 스프린트 4B-3 (평가자 작성) [N]: 접근성을 끈 일반 웹 빌드(ENABLE_SEMANTICS 없음)에서 좌표로 누른다.
//   A9(「#」 단추 150ms 뒤 손실 0)·A11(겹친 카드 좌표 클릭)·A17(투명 영역·Esc 닫힘과 보관)·A34 (1)·A44 (6)(📎 → 카드 「파일」 → 올리기 → 줄 클릭 → 새 탭).
// 방식은 sprint-4B-2-nosem.mjs 와 같다: 8080(접근성 켬)에서 같은 폭으로 자리를 재고, 8091(NOSEM_URL)에 로그인 상태를 옮겨 같은 자리를 누른다.
// SPRINT4B3_NOSEM=1 일 때만 돈다(기본 SKIP·종료 0). 계정 TEST_EMAIL(새 계정 0). 첨부 한 번(무료 하루 첫 업로드)을 쓰므로 시작·끝에 정규화한다.
import { join } from 'node:path';
import { createHash } from 'node:crypto';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';
import { makePng } from './sprint-4B-3-png.mjs';

if (process.env.SPRINT4B3_NOSEM !== '1') { console.log('SKIP NOSEM — SPRINT4B3_NOSEM=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
console.log('MODE NOSEM');
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { sleep, until, btn } = L;
const PFX = process.env.SPRINT4B3_PFX ?? 'sprint-4B-3';
const NOSEM = process.env.NOSEM_URL ?? 'http://localhost:8091';
const browser = await chromium.launch();
let code = 0;
const pe = [];
const res = [];
const ok = (id, m) => { res.push(`PASS ${id} ${m}`); console.log(`PASS ${id} ${m}`); };
const bad = (id, m) => { code = 1; res.push(`FAIL ${id} ${m}`); console.log(`FAIL ${id} ${m}`); };
const lab = `(n) => n.getAttribute('aria-label') || [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim() || (n.querySelector('flt-semantics') ? '' : (n.innerText || '').trim())`;
async function posOf(p, rx) {
  return p.evaluate(({ src, lab }) => { const f = eval(lab); const r = new RegExp(src); const n = [...document.querySelectorAll('flt-semantics')].find((x) => r.test(f(x)) && x.getBoundingClientRect().width > 0); if (!n) return null; const b = n.getBoundingClientRect(); return [Math.round(b.x + Math.min(40, b.width / 2)), Math.round(b.y + b.height / 2)]; }, { src: rx, lab });
}
const sha = (b) => createHash('sha256').update(b).digest('hex');
const { token: tok, userId: uid } = await R.userToken(E.email, E.password);
const inb = (await R.rest(tok, 'lists?select=id&is_inbox=eq.true')).json[0];
async function wipeAttachments() {
  const rows = (await R.rest(tok, `attachments?select=id,storage_path,file_name&created_at=gt.${new Date(Date.now() - 86460000).toISOString()}`)).json ?? [];
  if (rows.length) {
    await fetch(`${E.url}/storage/v1/object/attachments`, { method: 'DELETE', headers: { apikey: E.anon, Authorization: `Bearer ${tok}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ prefixes: rows.map((r) => r.storage_path) }) });
    await R.rest(tok, `attachments?id=in.(${rows.map((r) => r.id).join(',')})`, { method: 'DELETE' });
  }
  return rows.length;
}
const startPlan = (await R.rest(tok, 'entitlements?select=plan')).json?.[0]?.plan;
console.log(`INFO NOSEM 시작 정규화: 첨부 행 ${await wipeAttachments()}개 지움, 요금제 ${startPlan} → free`);
await R.rpc(tok, 'set_plan', { p_new_plan: 'free' });
const made = [];
const tags = [];
const have = ((await R.rest(tok, 'tags?select=name')).json ?? []).map((x) => x.name.toLowerCase());
for (const [n, so] of [['home', 1], ['important', 2]]) if (!have.includes(n)) tags.push((await R.ins(tok, 'tags', { name: n, sort_order: so })).id);
const stamp = String(Date.now() % 100000);
try {
  const task = await R.ins(tok, 'tasks', { title: `harness-s4b3-N${stamp}`, list_id: inb.id, sort_order: -990 }); made.push(task.id);
  for (const [w, h] of [[1280, 900], [411, 840]]) {
    await wipeAttachments();  // 1280 의 올리기로 하루 한도가 차면 411 에서 카드·대화상자가 열리지 않는다
    const ca = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w < 600 ? 2.625 : 1 });
    const a = await ca.newPage();
    await L.login(a, E.email, E.password, openFlutter);
    await L.until(async () => (await D.rowLocator(a, task.title).count()) > 0, L.SYNC_WAIT);
    const P = {};
    P.plus = await posOf(a, '^빠른 추가 열기$'); await btn(a, '빠른 추가 열기').click(); await sleep(900);
    { const bq = await a.getByRole('textbox', { name: '새 할 일 제목', exact: true }).first().boundingBox(); P.qa = [Math.round(bq.x + 30), Math.round(bq.y + bq.height / 2)]; } P.hash = await posOf(a, '^빠른 추가 태그$');
    const f = a.getByRole('textbox', { name: '새 할 일 제목', exact: true }).first();
    await f.click(); await sleep(300); await a.keyboard.type('New #', { delay: 30 }); await sleep(800);
    P.c0 = await posOf(a, '^빠른 추가 태그 후보 home$'); P.c1 = await posOf(a, '^빠른 추가 태그 후보 important$');
    await a.keyboard.press('ControlOrMeta+A'); await a.keyboard.press('Backspace'); await a.keyboard.press('Escape'); await sleep(700);
    await D.openDetailByRow(a, task.title);
    P.clip = await posOf(a, '^첨부 추가$');
    await btn(a, '첨부 추가').click(); await sleep(800);
    P.file = await posOf(a, '^파일$');
    await a.keyboard.press('Escape'); await sleep(500);
    // 2회차: ⋮ → 첨부 → 가운데 대화상자
    P.more = await posOf(a, '^상세 더보기$'); await btn(a, '상세 더보기').click(); await sleep(1000);
    P.menuAttach = await posOf(a, '^첨부$'); await a.getByRole('menuitem', { name: '첨부', exact: true }).click(); await sleep(1000);
    P.dCancel = await posOf(a, '^취소$'); P.dFile = await posOf(a, '^파일$'); P.dPhoto = await posOf(a, '^사진 선택$');
    await btn(a, '취소').click(); await sleep(700);
    P.close = await posOf(a, '^상세 닫기$');
    await D.closeDetail(a);
    P.row = await posOf(a, `^${task.title} 열기$`);
    console.log(`INFO NOSEM ${w} 자리(접근성 켠 앱에서 잼) ${JSON.stringify(P)}`);
    const state = await ca.storageState();
    const from = new URL(L.APP_URL).origin, to = new URL(NOSEM).origin;
    const moved = { cookies: [], origins: state.origins.filter((o) => o.origin === from).map((o) => ({ ...o, origin: to })) };
    const cb = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w < 600 ? 2.625 : 1, storageState: moved });
    const b = await cb.newPage();
    b.on('pageerror', (e) => pe.push(String(e.message).split('\n')[0]));
    await openFlutter(b, NOSEM);
    await sleep(8000);
    const sem = await b.evaluate(() => document.querySelectorAll('flt-semantics').length);
    console.log(`INFO NOSEM ${w} 접근성 노드 수 ${sem} (0 이어야 접근성 끈 상태)`);
    const val = () => b.evaluate(() => { const x = document.activeElement; return x && 'value' in x ? x.value : null; });
    const clear = async () => { await b.keyboard.press('ControlOrMeta+A'); await b.keyboard.press('Backspace'); };
    // A9 [N]
    await b.mouse.click(...P.plus); await sleep(1000);
    await b.mouse.click(...P.qa); await sleep(500); await clear();
    await b.mouse.click(...P.hash); await sleep(150); await b.keyboard.type('abc', { delay: 15 }); await sleep(400);
    const v9 = await val();
    (v9 === '#abc' ? ok : bad)(`A9-N-${w}`, `「#」 단추 150ms 뒤 abc → 「${v9}」`);
    // A11 [N] 첫·둘째 후보 좌표 클릭
    for (const [k, name] of [['c0', 'home'], ['c1', 'important']]) {
      await clear(); await b.keyboard.type('New #', { delay: 30 }); await sleep(800);
      await b.mouse.click(...P[k]); await sleep(600);
      const v1 = await val(); await b.keyboard.type('x', { delay: 30 }); await sleep(300); const v2 = await val();
      (v1 === `New #${name} ` && v2 === `New #${name} x` ? ok : bad)(`A11-N-${w}-${name}`, `카드 ${name} 좌표 ${P[k]} 클릭 → 「${v1}」 → 이어 친 「${v2}」`);
    }
    // A17 [N]: 투명 영역·Esc → 닫히고 보관
    for (const way of ['transparent', 'esc']) {
      await clear(); await b.keyboard.type('New #', { delay: 30 }); await sleep(800);
      if (way === 'esc') await b.keyboard.press('Escape'); else await b.mouse.click(w < 600 ? Math.min(P.c0[0] + 260, w - 8) : 8, w < 600 ? P.c0[1] : 8);
      await sleep(900);
      await b.mouse.click(...P.plus); await sleep(1000); await b.mouse.click(...P.qa); await sleep(500);
      const kept = await val();
      (kept === 'New #' ? ok : bad)(`A17-N-${w}-${way}`, `닫은 뒤 다시 열면 「${kept}」`);
    }
    await clear(); await b.keyboard.press('Escape'); await sleep(800);
    // A44 (3) [N] 2회차: ⋮ → 첨부 → 「취소」 → 다시 → 「사진 선택」·「파일」 을 좌표로 (고르지 않음)
    {
      await b.mouse.click(...P.row); await sleep(1800);
      let fcs = 0; const onFc = () => fcs++; b.on('filechooser', onFc);
      const openDlg = async () => { await b.mouse.click(...P.more); await sleep(1000); await b.mouse.click(...P.menuAttach); await sleep(1000); };
      await openDlg(); await b.screenshot({ path: join(L.ART, `${PFX}-nosem-dialog-${w}.png`) });
      await b.mouse.click(...P.dCancel); await sleep(900); const afterCancel = fcs; b.off('filechooser', onFc);
      const got = {};
      for (const [k, at] of [['사진 선택', P.dPhoto], ['파일', P.dFile]]) {
        await openDlg();
        const [c] = await Promise.all([b.waitForEvent('filechooser', { timeout: 8000 }).catch(() => null), b.mouse.click(...at)]);
        got[k] = c ? (await c.element().getAttribute('accept')) ?? '' : null; if (c) await c.setFiles([]); await sleep(1000);
      }
      (!afterCancel && /image/.test(got['사진 선택'] ?? '') && got['파일'] !== null && !/image/.test(got['파일']) ? ok : bad)(`A44-D-N-${w}`, `⋮ → 첨부 → 「취소」 선택 창 ${afterCancel}, 다시 열어 줄 좌표 클릭 → accept ${JSON.stringify(got)}`);
      if (w !== 1280) {
        await b.mouse.click(...P.clip); await sleep(1000);
        const [c] = await Promise.all([b.waitForEvent('filechooser', { timeout: 8000 }).catch(() => null), b.mouse.click(...P.file)]);
        (c ? ok : bad)(`A44-N-${w}`, `📎 → 카드 「파일」 좌표 클릭 → filechooser ${!!c}`); if (c) await c.setFiles([]); await sleep(600);
      }
      await b.keyboard.press('Escape'); await sleep(900);
    }
    // A44 (6)·A34 (1) [N]: 1280 에서만 올리기 한 번(무료 하루 첫 업로드)
    if (w === 1280) {
      await b.mouse.click(...P.row); await sleep(1800);
      await b.mouse.click(...P.clip); await sleep(1000);
      const png = makePng(18, 18, [10, 160, 90]);
      const [fc] = await Promise.all([b.waitForEvent('filechooser', { timeout: 8000 }).catch(() => null), b.mouse.click(...P.file)]);
      if (!fc) bad('A44-N', '카드 「파일」 좌표 클릭에 filechooser 가 뜨지 않음');
      else {
        await fc.setFiles({ name: 'harness-attach-nosem.png', mimeType: 'image/png', buffer: png });
        const r = await until(async () => (await R.rest(tok, `attachments?select=id,storage_path,size&task_id=eq.${task.id}`)).json?.[0], 20000, 400);
        ok('A44-N', `📎·카드 「파일」 좌표 클릭 → filechooser → 서버 행 ${!!r.ok}(size ${r.value?.size})`);
        // 줄 자리를 켠 빌드에서 재고 끈 빌드에서 누른다 → 새 탭
        const c2 = await browser.newContext({ viewport: { width: w, height: h }, storageState: state }); const a2 = await c2.newPage();
        await L.openLoggedIn(a2, openFlutter); await D.openDetailByRow(a2, task.title);
        await until(async () => !!(await posOf(a2, '^첨부 harness-attach-nosem.png$')), L.SYNC_WAIT, 300);
        const line = await posOf(a2, '^첨부 harness-attach-nosem.png$'); await c2.close();
        await sleep(1500);
        const pp = cb.waitForEvent('page', { timeout: 10000 }).catch(() => null);
        await b.mouse.click(...line);
        const np = await pp;
        let hashOk = false;
        if (np) { await np.waitForLoadState('domcontentloaded').catch(() => {}); const g = await fetch(np.url()); hashOk = g.status === 200 && sha(Buffer.from(await g.arrayBuffer())) === sha(png); await np.close(); }
        (np && hashOk ? ok : bad)('A34-N', `끈 빌드: 줄 좌표 ${line} 클릭 → 새 탭 ${!!np}·받은 바이트 해시 같음 ${hashOk}`);
      }
      await b.keyboard.press('Escape'); await sleep(800);
    }
    await b.screenshot({ path: join(L.ART, `${PFX}-nosem-${w}.png`) });
    await cb.close(); await ca.close();
  }
} catch (e) { bad('RUN', String(e.message).split('\n')[0]); }
finally {
  console.log(`INFO NOSEM 끝 정규화: 첨부 행 ${await wipeAttachments()}개 지움`);
  const stray = ((await R.rest(tok, `tasks?select=id&or=(title.eq.New,title.like.${encodeURIComponent('harness-s4b3-N*')})&created_at=gt.${new Date(Date.now() - 3600000).toISOString()}`)).json ?? []).map((x) => x.id);
  await R.rpc(tok, 'purge_tasks', { p_task_ids: [...new Set([...made, ...stray])], p_skip_trash: true });
  for (const t of tags) await R.rest(tok, `tags?id=eq.${t}`, { method: 'DELETE' });
  await R.rpc(tok, 'set_plan', { p_new_plan: startPlan ?? 'free' });
}
await browser.close();
if (pe.length) { console.log(`FAIL PE 페이지 예외 ${pe.length}: ${pe.slice(0, 3).join(' | ')}`); code = 1; } else console.log('PASS PE 페이지 예외 0');
process.exit(code);
