// 스프린트 3C 동기화 수정 묶음 — 웹에서 치던 글이 새로 고침·탭 닫기 뒤에 남는지 재기 (평가자 작성, 결과만 적는다: 판정 기준 없음).
// SPRINT3CFIX_RELOAD=1 일 때만 돈다. 계정은 SPRINT3CFIX_ACC(저장소 밖 JSON). 사용자 토큰만.
import { readFileSync } from 'node:fs';
import { randomUUID as uid } from 'node:crypto';
if (process.env.SPRINT3CFIX_RELOAD !== '1' || !process.env.SPRINT3CFIX_ACC) { console.log('SKIP RELOAD SPRINT3CFIX_RELOAD=1 과 SPRINT3CFIX_ACC 가 있을 때만 돈다 (판정 없음)'); process.exit(0); }
const { chromium } = await import('playwright');
const { openFlutter } = await import('./flutter-page.mjs');
const L = await import('./sprint-4A-2-lib.mjs');
const D = await import('./sprint-4B-1-lib.mjs');
const { sleep, until, first } = L;
L.guardOrExit();
const R = L.makeRest(L.loadEnv());
const acc = JSON.parse(readFileSync(process.env.SPRINT3CFIX_ACC, 'utf8'));
const T = (await R.userToken(acc.email, acc.password)).token;
const inbox = (await R.rest(T, 'lists?select=id&is_inbox=eq.true')).json[0];
const st = Date.now().toString(36).slice(-4);
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
let p = await ctx.newPage(); const errs = []; const hook = (q) => q.on('pageerror', (e) => errs.push(first(e))); hook(p);
await L.login(p, acc.email, acc.password, openFlutter);
const fields = [['제목', '상세 제목', 'text'], ['본문', '상세 본문', 'text'], ['항목 제목', '항목 제목', 'checklist'], ['항목 추가', '항목 추가', 'checklist']];
const TYPED = 'abcdefghij';
let k = 0;
for (const how of ['새로 고침', '탭 닫기']) for (const [name, label, kind] of fields) for (const wait of [0, 100, 500, 3000]) {
  k++; const title = `r${k}x${st}`;
  try {
    const t = await R.ins(T, 'tasks', { id: uid(), list_id: inbox.id, title, kind, sort_order: -(Date.now() % 1e9) });
    if (kind === 'checklist') await R.ins(T, 'checklist_items', { id: uid(), task_id: t.id, title: 'orig', sort_order: 0 });
    await until(async () => (await D.rowLocator(p, title).count()) > 0, L.SYNC_WAIT); await sleep(1500);
    await D.openDetailByRow(p, title); await p.getByRole('textbox', { name: label, exact: true }).first().click(); await sleep(400); await p.keyboard.press('End');
    await p.keyboard.type(TYPED, { delay: 60 }); if (wait) await sleep(wait);
    if (how === '새로 고침') await p.reload(); else { await p.close(); p = await ctx.newPage(); hook(p); }
    if (how === '새로 고침') await L.SEL.listLoaded(p).waitFor({ state: 'attached', timeout: L.LOAD_LIMIT }); else await L.openLoggedIn(p, openFlutter);
    await sleep(6000);
    const row = (await R.rest(T, `tasks?select=title,content&id=eq.${t.id}`)).json[0]; const its = (await R.rest(T, `checklist_items?select=title&task_id=eq.${t.id}&order=sort_order`)).json.map((x) => x.title);
    const got = name === '제목' ? row.title.slice(title.length) : name === '본문' ? row.content : name === '항목 제목' ? its[0].slice(4) : its[1] ?? '';
    console.log(`INFO RELOAD ${how} | ${name} | 마지막 글자 뒤 ${wait}ms | 서버에 남은 글 「${got}」 (${got.length}/${TYPED.length}자)`);
    await R.rpc(T, 'purge_tasks', { p_task_ids: [t.id], p_skip_trash: true });
  } catch (e) { console.log(`INFO RELOAD ${how} | ${name} | ${wait}ms | 재지 못함: ${first(e)}`); await p.reload().catch(() => {}); await sleep(5000); }
}
console.log(`INFO RELOAD pageerror ${errs.length}${errs.length ? ' ' + errs[0] : ''}`);
await browser.close();
