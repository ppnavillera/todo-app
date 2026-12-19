// 스프린트 4B-2 (평가자 작성): A19 접근성을 끈 일반 웹(ENABLE_SEMANTICS 없음)에서 새 입력 칸 둘(빠른 추가 `새 할 일 제목`·`부모 검색`)에
// 글자가 빠지지 않는가. 방식은 sprint-4B-1-nosem.mjs 와 같다:
//   준비(평가자가 따로): `flutter build web --no-web-resources-cdn --dart-define-from-file=.env.test`(ENABLE_SEMANTICS 없음)를
//   다른 포트(NOSEM_URL, 기본 http://localhost:8091)로 띄우고, `./init.sh --test`(8080, 접근성 켬)도 떠 있어야 한다.
//   8080 에서 같은 폭으로 칸·단추 자리를 재고, 8091 에 같은 로그인 상태를 옮겨 같은 자리를 눌러 친 뒤 입력 요소 값(document.activeElement.value)을 읽는다.
// SPRINT4B2_NOSEM=1 일 때만 돈다(기본 SKIP — 통과 근거 아님). 계정 TEST_EMAIL, 만든 할 일은 끝에 지운다(빠른 추가는 저장하지 않는다).
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';

if (process.env.SPRINT4B2_NOSEM !== '1') { console.log('SKIP NOSEM — SPRINT4B2_NOSEM=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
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
const stale = ((await R.rest(token, `tasks?select=id&title=like.${encodeURIComponent('NS2*')}`)).json ?? []).map((x) => x.id);
if (stale.length) await R.rpc(token, 'purge_tasks', { p_task_ids: stale, p_skip_trash: true });
try {
  for (const [w, h] of [[1280, 900], [411, 840]]) {
    const tT = await R.ins(token, 'tasks', { title: `NS2T${stamp}${w}`, list_id: inb.id, sort_order: -30 }); ids.push(tT.id);
    const ca = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w < 600 ? 2.625 : 1 });
    const a = await ca.newPage();
    await L.login(a, E.email, E.password, openFlutter);
    await L.until(async () => (await D.rowLocator(a, tT.title).count()) > 0, L.SYNC_WAIT);
    const P = {};
    P.plus = await center(L.btn(a, '빠른 추가 열기')); await L.btn(a, '빠른 추가 열기').click(); await L.sleep(900);
    P.qa = await center(tb(a, '새 할 일 제목')); P.hash = await center(L.btn(a, '빠른 추가 태그'));
    await a.keyboard.press('Escape'); await L.sleep(700);
    P.rowT = await center(D.rowLocator(a, tT.title)); await D.openDetailByRow(a, tT.title);
    P.more = await center(L.btn(a, '상세 더보기')); await L.btn(a, '상세 더보기').click(); await L.sleep(900);
    P.link = await center(a.getByRole('menuitem', { name: '부모 작업 연결', exact: true })); await a.getByRole('menuitem', { name: '부모 작업 연결', exact: true }).click(); await L.sleep(1300);
    P.search = await center(tb(a, '부모 검색')); P.linkClose = await center(L.btn(a, '부모 연결 닫기'));
    await L.btn(a, '부모 연결 닫기').click(); await L.sleep(700);
    await a.keyboard.press('Escape'); await L.sleep(500);
    if (await D.detailOpenCount(a)) await D.closeDetail(a);
    console.log(`INFO NOSEM ${w} 자리(접근성 켠 앱에서 잼) ${JSON.stringify(P)}`);
    const state = await ca.storageState();
    await ca.close();
    const from = new URL(L.APP_URL).origin, to = new URL(NOSEM).origin;
    const moved = { cookies: [], origins: state.origins.filter((o) => o.origin === from).map((o) => ({ ...o, origin: to })) };
    const cb = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: w < 600 ? 2.625 : 1, storageState: moved });
    const b = await cb.newPage();
    b.on('pageerror', (e) => pe.push(String(e.message).split('\n')[0]));
    await openFlutter(b, NOSEM);
    await L.sleep(8000);
    const sem = await b.evaluate(() => document.querySelectorAll('flt-semantics').length);
    console.log(`INFO NOSEM ${w} 접근성 노드 수 ${sem} (0 이어야 접근성 끈 상태)`);
    const val = () => b.evaluate(() => { const x = document.activeElement; return x && 'value' in x ? x.value : null; });
    const typeAt = async (pos, field, text, want, { delay, before } = {}) => {
      const focused = await b.evaluate(() => { const x = document.activeElement; return !!x && 'value' in x; });
      if (!focused) { await b.mouse.click(...pos); await L.sleep(600); }
      await b.keyboard.press('ControlOrMeta+A'); await b.keyboard.press('Backspace');
      if (before) await before();
      for (const part of [].concat(text)) { await b.keyboard.type(part, { delay }); await L.sleep(300); }
      const v = await val();
      res.push({ w, field, delay, v, want });
      if (v !== want) { code = 1; await b.screenshot({ path: join(L.ART, `sprint-4B-2-nosem-fail-${w}-${delay}.png`) }); }
    };
    await b.mouse.click(...P.plus); await L.sleep(1000);
    for (const delay of [15, 150, 400]) {
      await typeAt(P.qa, '새 할 일 제목', 'ab12', 'ab12', { delay });
      await typeAt(P.qa, '새 할 일 제목 #ho+me', ['#ho', 'me'], '#home', { delay });
      await typeAt(P.qa, '새 할 일 제목 「#」 단추 뒤', 'ab12', '#ab12', { delay, before: async () => { await b.mouse.click(...P.hash); await L.sleep(400); } });
    }
    // 2회차 INFO(판정 아님): 「#」 단추를 누르자마자(0ms) 치면 접근성 끈 경로에서도 글자가 빠지는가 — 접근성 켠 경로의 60ms 창과 비교용
    {
      await b.keyboard.press('ControlOrMeta+A'); await b.keyboard.press('Backspace');
      await b.mouse.click(...P.hash);
      await b.keyboard.type('ab12', { delay: 15 }); await L.sleep(400);
      console.log(`INFO NOSEM ${w} 「#」 단추 뒤 0ms 「ab12」: 「${await val()}」`);
    }
    await b.screenshot({ path: join(L.ART, `sprint-4B-2-nosem-${w}-quickadd.png`) });
    await b.keyboard.press('ControlOrMeta+A'); await b.keyboard.press('Backspace');
    await b.keyboard.press('Escape'); await L.sleep(800);
    await b.mouse.click(...P.rowT); await L.sleep(1500);
    await b.mouse.click(...P.more); await L.sleep(900); await b.mouse.click(...P.link); await L.sleep(1300);
    for (const delay of [15, 150, 400]) await typeAt(P.search, '부모 검색', 'ab12', 'ab12', { delay });
    await b.screenshot({ path: join(L.ART, `sprint-4B-2-nosem-${w}-parent.png`) });
    await b.mouse.click(...P.linkClose); await L.sleep(700);
    await b.keyboard.press('Escape'); await L.sleep(1000);
    await cb.close();
  }
} catch (e) {
  console.log(`FAIL NOSEM 진행 실패: ${String(e.message).split('\n')[0]}`); code = 1;
}
for (const r of res) console.log(`${r.v === r.want ? 'PASS' : 'FAIL'} NOSEM ${r.w} ${r.field} ${r.delay}ms: 「${r.v}」`);
if (ids.length) await R.rpc(token, 'purge_tasks', { p_task_ids: ids, p_skip_trash: true });
if (pe.length) { console.log(`FAIL PE 페이지 예외 ${pe.length}건: ${pe.slice(0, 3).join(' | ')}`); code = 1; } else console.log('PASS PE 페이지 예외 0');
await browser.close();
process.exit(code);
