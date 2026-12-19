// 스프린트 4B-1 (평가자 작성): A16 접근성을 끈 일반 웹(ENABLE_SEMANTICS 없음)에서 상세의 입력 칸 일곱에 글자가 빠지지 않는가.
// 방식은 sprint-4A-2-nosem.mjs 와 같다(계약 A16·C6):
//   준비(평가자가 따로): `flutter build web --no-web-resources-cdn --dart-define-from-file=.env.test`(ENABLE_SEMANTICS 없음)를
//   다른 포트(NOSEM_URL, 기본 http://localhost:8091)로 띄우고, `./init.sh --test`(8080, 접근성 켬)도 떠 있어야 한다.
//   8080(접근성 켬)에서 같은 폭으로 칸·단추 자리를 재고, 8091(접근성 끔)에 같은 로그인 상태를 옮겨 같은 자리를 눌러 「ab12」 를
//   15·150·400ms 간격으로 친 뒤 입력 요소 값(document.activeElement.value)을 읽는다. 제목·본문은 서버 값도 본다.
// SPRINT4B1_NOSEM=1 일 때만 돈다(기본 SKIP — 통과 근거 아님). 계정 TEST_EMAIL, 만든 할 일·태그는 끝에 지운다.
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';

if (process.env.SPRINT4B1_NOSEM !== '1') { console.log('SKIP NOSEM — SPRINT4B1_NOSEM=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const NOSEM = process.env.NOSEM_URL ?? 'http://localhost:8091';
const browser = await chromium.launch();
let code = 0;
const pe = [];
const res = [];
const center = async (loc) => { const b = await loc.first().boundingBox(); return b ? [Math.round(b.x + Math.min(40, b.width / 2)), Math.round(b.y + b.height / 2)] : null; };
const tb = (p, name) => p.getByRole('textbox', { name, exact: true }).first();
const { token } = await R.userToken(E.email, E.password);
const inb = (await R.rest(token, 'lists?select=id&is_inbox=eq.true')).json[0];
const stamp = String(Date.now() % 100000);
const ids = [];
const stale = ((await R.rest(token, `tasks?select=id&title=like.${encodeURIComponent('NS*')}`)).json ?? []).map((x) => x.id);
if (stale.length) await R.rpc(token, 'purge_tasks', { p_task_ids: stale, p_skip_trash: true });
try {
  for (const [w, h] of [[1280, 900], [411, 840]]) {
    const tT = await R.ins(token, 'tasks', { title: `NST${stamp}${w}`, list_id: inb.id, sort_order: -20 }); ids.push(tT.id);
    const tC = await R.ins(token, 'tasks', { title: `NSC${stamp}${w}`, list_id: inb.id, kind: 'checklist', sort_order: -19 }); ids.push(tC.id);
    await R.ins(token, 'checklist_items', [{ task_id: tC.id, title: 'nsi', sort_order: 1, is_checked: false }]);
    // 1) 접근성 켠 앱에서 자리 재기
    const ca = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w < 600 ? 2.625 : 1 });
    const a = await ca.newPage();
    await L.login(a, E.email, E.password, openFlutter);
    await L.until(async () => (await D.rowLocator(a, tT.title).count()) > 0, L.SYNC_WAIT);
    const P = {};
    P.rowT = await center(D.rowLocator(a, tT.title)); await D.openDetailByRow(a, tT.title);
    P.title = await center(tb(a, '상세 제목')); P.body = await center(tb(a, '상세 본문'));
    P.tagIcon = await center(L.btn(a, '태그 입력')); await L.btn(a, '태그 입력').click(); await L.sleep(700);
    P.tag = await center(tb(a, '태그')); await L.btn(a, '태그 입력').click(); await L.sleep(500);
    P.more = await center(L.btn(a, '상세 더보기')); await L.btn(a, '상세 더보기').click(); await L.sleep(800);
    P.moreTag = await center(a.getByRole('menuitem', { name: '태그', exact: true })); await a.getByRole('menuitem', { name: '태그', exact: true }).click(); await L.sleep(900);
    P.newTag = await center(tb(a, '새 태그 이름')); P.cancel = await center(L.btn(a, '취소')); await L.btn(a, '취소').click(); await L.sleep(600);
    P.move = await center(a.getByRole('button', { name: /^목록 이동/ })); await a.getByRole('button', { name: /^목록 이동/ }).click(); await L.sleep(900);
    P.search = await center(tb(a, '목록 검색')); P.moveClose = await center(L.btn(a, '이동 닫기')); await L.btn(a, '이동 닫기').click(); await L.sleep(600);
    await a.keyboard.press('Escape'); await L.sleep(300);
    if (await D.detailOpenCount(a)) await D.closeDetail(a);
    P.rowC = await center(D.rowLocator(a, tC.title)); await D.openDetailByRow(a, tC.title);
    await a.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-${w}-sem-checklist-open.png`) }); // 4B-2 2회차: 두 빌드의 체크리스트 상세 자리 비교용
    P.item = await center(tb(a, '항목 제목')); P.itemAdd = await center(tb(a, '항목 추가'));
    await a.keyboard.press('Escape'); await L.sleep(300);
    if (await D.detailOpenCount(a)) await D.closeDetail(a);
    console.log(`INFO NOSEM ${w} 자리(접근성 켠 앱에서 잼) ${JSON.stringify(P)}`);
    const state = await ca.storageState();
    await ca.close();
    // 2) 접근성 끈 앱
    const from = new URL(L.APP_URL).origin, to = new URL(NOSEM).origin;
    const moved = { cookies: [], origins: state.origins.filter((o) => o.origin === from).map((o) => ({ ...o, origin: to })) };
    const cb = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w < 600 ? 2.625 : 1, storageState: moved });
    const b = await cb.newPage();
    b.on('pageerror', (e) => pe.push(String(e.message).split('\n')[0]));
    await openFlutter(b, NOSEM);
    await L.sleep(8000);
    const sem = await b.evaluate(() => document.querySelectorAll('flt-semantics').length);
    console.log(`INFO NOSEM ${w} 접근성 노드 수 ${sem} (0 이어야 접근성 끈 상태)`);
    const typeAt = async (pos, field, opts = {}) => {
      for (const delay of [15, 150, 400]) {
        // 첫 번째만 누른다: 칸에 포커스가 가면 시트가 굴러가거나(411) 검색 결과로 창 크기가 바뀌어(이동 창) 잰 자리가 달라진다.
        // 포커스가 이미 입력 요소에 있으면 다시 누르지 않고 그 칸에 친다.
        const focused = await b.evaluate(() => { const x = document.activeElement; return !!x && 'value' in x; });
        if (!focused || delay === 15) { await b.mouse.click(...pos); await L.sleep(600); }
        await b.keyboard.press('ControlOrMeta+A'); await b.keyboard.press('Backspace');
        await b.keyboard.type('ab12', { delay }); await L.sleep(400);
        const v = await b.evaluate(() => { const x = document.activeElement; return x && 'value' in x ? x.value : null; });
        res.push({ w, field, delay, v });
        if (v !== 'ab12') { code = 1; await b.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-fail-${w}-${field}-${delay}.png`) }); }
        if (opts.clear) { await b.keyboard.press('ControlOrMeta+A'); await b.keyboard.press('Backspace'); }
      }
    };
    await b.mouse.click(...P.rowT); await L.sleep(1500);
    await typeAt(P.title, '상세 제목');
    await typeAt(P.body, '상세 본문');
    await b.mouse.click(...P.tagIcon); await L.sleep(700);
    await typeAt(P.tag, '태그', { clear: true });
    await b.mouse.click(...P.tagIcon); await L.sleep(500);
    await b.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-${w}-after-tagicon2.png`) }); // 4B-2 2회차 조사
    await b.mouse.click(...P.more); await L.sleep(800); await b.mouse.click(...P.moreTag); await L.sleep(900);
    await typeAt(P.newTag, '새 태그 이름', { clear: true });
    await b.mouse.click(...P.cancel); await L.sleep(600);
    await b.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-${w}-after-cancel.png`) }); // 4B-2 2회차 조사
    await b.mouse.click(...P.move); await L.sleep(900);
    await typeAt(P.search, '목록 검색', { clear: true });
    await b.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-${w}-search.png`) });
    await b.mouse.click(...P.moveClose); await L.sleep(600);
    await b.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-${w}-after-move-close.png`) }); // 4B-2 2회차 조사
    await b.mouse.click(...P.title); await L.sleep(300); await b.keyboard.press('Escape'); await L.sleep(1500);
    // 4B-2 2회차(V4 의도된 변경): 폭 600 미만 시트에서 태그 입력 칸이 떠 있으면 Esc 는 칸만 닫는다(4B-2 A8·사람 결정 5).
    // 위 태그 아이콘 두 번째 누름은 칸이 열린 배치에서 아이콘 자리가 옮겨져 칸을 닫지 못하므로, 상세를 닫으려면 Esc 가 한 번 더 필요하다(목록에서는 Esc 가 아무 일도 안 함).
    await b.keyboard.press('Escape'); await L.sleep(1200);
    await b.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-${w}-after-title-esc.png`) }); // 4B-2 2회차 조사
    await b.mouse.click(...P.rowC); await L.sleep(1500);
    await b.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-${w}-nosem-checklist-open.png`) }); // 4B-2 2회차: 두 빌드의 체크리스트 상세 자리 비교용
    await typeAt(P.item, '항목 제목');
    await typeAt(P.itemAdd, '항목 추가', { clear: true });
    await b.screenshot({ path: join(L.ART, `sprint-4B-1-nosem-${w}-checklist.png`) });
    await b.mouse.click(...P.itemAdd); await L.sleep(300); await b.keyboard.press('Escape'); await L.sleep(1500);
    await cb.close();
    const srv = await L.until(async () => { const r = (await R.rest(token, `tasks?select=title,content&id=eq.${tT.id}`)).json[0]; return r.title === 'ab12' && r.content === 'ab12' ? r : null; }, L.SYNC_WAIT);
    const it = await L.until(async () => ((await R.rest(token, `checklist_items?select=title&task_id=eq.${tC.id}&deleted_at=is.null`)).json ?? []).some((x) => x.title === 'ab12'), L.SYNC_WAIT);
    res.push({ w, field: '서버 제목·본문 ab12', delay: 0, v: srv.ok ? 'ab12' : 'x' }, { w, field: '서버 항목 제목 ab12', delay: 0, v: it.ok ? 'ab12' : 'x' });
    if (!srv.ok || !it.ok) code = 1;
  }
} catch (e) {
  console.log(`FAIL NOSEM 진행 실패: ${String(e.message).split('\n')[0]}`); code = 1;
}
for (const r of res) console.log(`${r.v === 'ab12' ? 'PASS' : 'FAIL'} NOSEM ${r.w} ${r.field} ${r.delay ? r.delay + 'ms' : ''}: 「${r.v}」`);
if (ids.length) await R.rpc(token, 'purge_tasks', { p_task_ids: ids, p_skip_trash: true });
for (const n of ['ab12']) await R.rpc(token, 'delete_tag', { p_name: n }).catch(() => {});
if (pe.length) { console.log(`FAIL PE 페이지 예외 ${pe.length}건: ${pe.slice(0, 3).join(' | ')}`); code = 1; } else console.log('PASS PE 페이지 예외 0');
await browser.close();
process.exit(code);
