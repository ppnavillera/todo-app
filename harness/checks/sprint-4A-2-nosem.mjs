// 스프린트 4A-2 검수 3회차 (평가자 작성): 접근성을 끈 일반 웹(ENABLE_SEMANTICS 없음)에서 빈 이름 칸에 글이 들어가는가.
// 2회차 필수 수정 1 은 검사 모드(ENABLE_SEMANTICS=true)에서만 재현했다. 일반 사용자 경로를 한 번 확인한다(사람 결정 2026-12-12).
// 준비(평가자가 따로): `flutter build web --no-web-resources-cdn --dart-define-from-file=.env.test`(ENABLE_SEMANTICS 없음)를
//   다른 포트(NOSEM_URL, 기본 http://localhost:8091)로 띄우고, `./init.sh --test`(8080, 접근성 켬)도 떠 있어야 한다.
// 방법: 8080(접근성 켬)에서 로그인해 저장소 상태와 단추 자리를 얻고, 8091(접근성 끔)에 같은 로그인 상태를 옮겨 같은 자리를 눌러
//   「목록 추가」·「새로 만들기 → 태그」의 빈 이름 칸에 `ab12` 를 150ms 간격으로 친 뒤 입력 요소 값과 화면을 본다. 저장하지 않는다.
// SPRINT4A2_NOSEM=1 일 때만 돈다(기본 SKIP — 통과 근거 아님). 계정 TEST_EMAIL.
import { join } from 'node:path';
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';

if (process.env.SPRINT4A2_NOSEM !== '1') { console.log('SKIP NOSEM — SPRINT4A2_NOSEM=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv();
const NOSEM = process.env.NOSEM_URL ?? 'http://localhost:8091';
const browser = await chromium.launch();
let code = 0;
const pe = [];
const center = async (loc) => { const b = await loc.first().boundingBox(); return b ? [b.x + b.width / 2, b.y + b.height / 2] : null; };
try {
  // 1) 접근성 켠 앱에서 로그인·자리 얻기
  const ca = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const a = await ca.newPage();
  await L.login(a, E.email, E.password, openFlutter);
  const pos = {};
  for (const kind of ['목록', '태그']) {
    pos[kind] = {};
    pos[kind].add = await center(L.SEL.menuAdd(a)); await L.SEL.menuAdd(a).click(); await L.sleep(500);
    pos[kind].new = await center(L.btn(a, '새로 만들기')); await L.btn(a, '새로 만들기').click(); await L.sleep(500);
    pos[kind].kind = await center(L.btn(a, kind).last()); await L.btn(a, kind).last().click(); await L.sleep(1500);
    pos[kind].field = await center(a.getByRole('textbox').first());
    if (kind === '목록') { pos[kind].close = await center(L.btn(a, '닫기')); await L.btn(a, '닫기').click(); } else await a.keyboard.press('Escape');
    await L.sleep(1000);
  }
  console.log(`INFO NOSEM 자리(접근성 켠 앱에서 잼) ${JSON.stringify(pos)}`);
  const state = await ca.storageState();
  await ca.close();
  // 2) 접근성 끈 앱에 로그인 상태를 옮긴다(같은 저장소 값, 출처만 바꿈)
  const from = new URL(L.APP_URL).origin, to = new URL(NOSEM).origin;
  const moved = { cookies: [], origins: state.origins.filter((o) => o.origin === from).map((o) => ({ ...o, origin: to })) };
  const cb = await browser.newContext({ viewport: { width: 1280, height: 900 }, storageState: moved });
  const b = await cb.newPage();
  b.on('pageerror', (e) => pe.push(String(e.message).split('\n')[0]));
  await openFlutter(b, NOSEM);
  await L.sleep(8000);
  const sem = await b.evaluate(() => document.querySelectorAll('flt-semantics').length);
  await b.screenshot({ path: join(L.ART, 'sprint-4A-2-r3-nosem-home.png') });
  console.log(`INFO NOSEM 접근성 노드 수 ${sem} (0 이어야 접근성 끈 상태)`);
  for (const kind of ['목록', '태그']) {
    const P = pos[kind];
    await b.mouse.click(...P.add); await L.sleep(600);
    await b.mouse.click(...P.new); await L.sleep(600);
    await b.mouse.click(...P.kind); await L.sleep(1500);
    await b.mouse.click(...P.field); await L.sleep(600);
    await b.keyboard.type('ab12', { delay: 150 }); await L.sleep(500);
    const v = await b.evaluate(() => { const x = document.activeElement; return x && 'value' in x ? x.value : null; });
    const file = `sprint-4A-2-r3-nosem-${kind === '목록' ? 'list' : 'tag'}.png`;
    await b.screenshot({ path: join(L.ART, file) });
    const ok = v === 'ab12';
    if (!ok) code = 1;
    console.log(`${ok ? 'PASS' : 'FAIL'} NOSEM 1280 ${kind} 빈 칸 150ms: 친 「ab12」 → 입력 요소 값 「${v}」 (화면 artifacts/${file})`);
    if (kind === '목록') await b.mouse.click(...P.close); else await b.keyboard.press('Escape');
    await L.sleep(1000);
  }
  await cb.close();
} catch (e) {
  console.log(`FAIL NOSEM 진행 실패: ${String(e.message).split('\n')[0]}`); code = 1;
}
if (pe.length) { console.log(`FAIL PE 페이지 예외 ${pe.length}건: ${pe.slice(0, 3).join(' | ')}`); code = 1; } else console.log('PASS PE 페이지 예외 0');
await browser.close();
process.exit(code);
