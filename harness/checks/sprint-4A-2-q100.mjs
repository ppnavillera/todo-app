// 6A-1 검수에서 옮김(계약 sprint-6A.md 결A1·A7): 안내 줄 대신 글 없는 ↶ 단추. 자리·겹침·누름의 기대는 그대로이고 보는 대상만 ↶ 단추다.
// 스프린트 4A-2 Q100 확인 (평가자 작성): 완료 안내 줄이 메뉴 서랍에 가려지지 않고, 서랍을 연 채 「되돌리기」를 누를 수 있는가.
// 계약 sprint-4A-2.md 2장 단계 4 「안내 줄은 메뉴 서랍과 겹치지 않고(서랍은 목록 화면 안내를 가리지 않는다)」, 1회차 필수 수정 2.
// 검수 2회차: 정보 출력에서 PASS/FAIL 판정으로 바꿨다.
//  (가) 411: 체크 → 안내 → ☰ 서랍 열기 → 안내 노드가 있고, 그 가운데 점의 맨 위 요소가 안내 쪽(서랍이 아님), 서랍 「추가」 줄과 겹치지 않음,
//       force 없이 「되돌리기」 클릭 → 서버 open, 안내 닫힘.
//  (나) 1280: 체크 → 안내가 목록 칸 아래 왼쪽(메뉴 칸 밖)에 있고 「되돌리기」 → 서버 open.
// SPRINT4A2_Q100=1 일 때만 돈다(기본 실행은 SKIP — 통과 근거 아님). TEST_EMAIL 기본함에 할 일 하나를 REST 로 넣고 끝에 지운다.
// 페이지 예외는 FAIL PE 로 찍는다(criteria §1).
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
const browser = await chromium.launch();
let code = 0;
const pe = [];
// 권장 6(CanvasKit 동봉): 앱 서버·Supabase 밖으로 나간 요청 호스트를 센다.
const ext = new Map();
const extUrls = new Set();
const okHosts = new Set(['localhost', '127.0.0.1', new URL(E.url ?? E.supabaseUrl ?? 'http://x').hostname]);
const made = [];
const out = (ok, id, msg) => { console.log(`${ok ? 'PASS' : 'FAIL'} ${id} ${msg}`); if (!ok) code = 1; };

async function box(p, pred) {
  return p.evaluate((src) => {
    const f = new Function('n', `return (${src})(n)`);
    // 조건에 맞는 노드 가운데 가장 작은 것(감싼 큰 노드 말고 그 줄 자신)
    const all = [...document.querySelectorAll('flt-semantics')].filter((x) => f(x));
    const area = (x) => { const q = x.getBoundingClientRect(); return q.width * q.height || Infinity; };
    const n = all.sort((a, b) => area(a) - area(b))[0];
    if (!n) return null;
    const r = n.getBoundingClientRect();
    const cx = r.x + r.width / 2, cy = r.y + r.height / 2;
    const top = document.elementFromPoint(cx, cy);
    const topSem = top?.closest?.('flt-semantics');
    return { x: Math.round(r.x), y: Math.round(r.y), w: Math.round(r.width), h: Math.round(r.height),
      topIsSelfOrInside: !!topSem && (topSem === n || n.contains(topSem) || topSem.contains(n)),
      topLabel: (topSem?.getAttribute('aria-label') || topSem?.innerText || top?.tagName || '').slice(0, 40) };
  }, pred.toString());
}
const status = async (title) => (await R.rest(token, `tasks?select=status&title=eq.${encodeURIComponent(title)}`)).json[0]?.status;

async function run(width, height, label) {
  const title = `S4A2Q-${label}-${Date.now() % 100000}`;
  const row = await R.ins(token, 'tasks', { title, list_id: inbox.id, sort_order: -1000 });
  made.push(row.id);
  const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: width < 600 ? 2.625 : 1 });
  const p = await ctx.newPage();
  p.on('pageerror', (e) => pe.push(`${label}: ${String(e.message).split('\n')[0]}`));
  p.on('request', (r) => { const h = new URL(r.url()).hostname; if (h && !okHosts.has(h) && !r.url().startsWith('data:') && !r.url().startsWith('blob:')) { ext.set(h, (ext.get(h) ?? 0) + 1); extUrls.add(r.url().split('?')[0].slice(0, 120)); } });
  await L.login(p, E.email, E.password, openFlutter);
  await L.until(async () => (await p.getByRole('checkbox', { name: `${title} 완료` }).count()) > 0, L.SYNC_WAIT);
  await p.getByRole('checkbox', { name: `${title} 완료` }).click();
  await L.until(async () => (await p.getByRole('button', { name: '되돌리기', exact: true }).count()) > 0, 3000, 50);
  await p.screenshot({ path: join(L.ART, `sprint-4A-2-r2-q100-${label}-notice.png`) });
  return { p, ctx, title };
}

try {
  // (가) 411, 서랍을 연 채
  {
    const { p, ctx, title } = await run(411, 840, '411');
    await L.SEL.menuOpen(p).click();
    await L.sleep(500);
    await p.screenshot({ path: join(L.ART, 'sprint-4A-2-r2-q100-411-drawer.png') });
    const nb = await box(p, (n) => n.getAttribute('role') === 'button' && ((n.getAttribute('aria-label') || n.innerText || '').trim() === '되돌리기'));
    const ub = await box(p, (n) => n.getAttribute('role') === 'button' && ((n.getAttribute('aria-label') || n.innerText || '').trim() === '되돌리기'));
    const ab = await box(p, (n) => n.getAttribute('role') === 'button' && ((n.getAttribute('aria-label') || n.innerText || '').trim() === '추가'));
    const drawerOpen = (await L.SEL.menuOpen(p).count()) === 0 || (await p.getByRole('button', { name: '추가', exact: true }).count()) > 0;
    const overlap = (a, b) => a && b && a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
    const t0 = Date.now();
    let clicked = false;
    try { await p.getByRole('button', { name: '되돌리기', exact: true }).click({ timeout: 2000 }); clicked = true; } catch { /* 가려짐·없음 */ }
    const open = clicked && (await L.until(async () => (await status(title)) === 'open', L.SYNC_WAIT)).ok;
    await L.sleep(300);
    const gone = (await p.getByRole('button', { name: '되돌리기', exact: true }).count()) === 0;
    await p.screenshot({ path: join(L.ART, 'sprint-4A-2-r2-q100-411-after.png') });
    const ok = drawerOpen && nb && ub && ub.topIsSelfOrInside && !overlap(nb, ab) && clicked && open && gone;
    out(ok, 'Q100(411)', `서랍 열림 ${drawerOpen}, 안내 상자 ${JSON.stringify(nb)}, 「되돌리기」 상자 ${JSON.stringify(ub)}, 서랍 「추가」 상자 ${JSON.stringify(ab)} 겹침 ${!!overlap(nb, ab)}, force 없이 클릭 ${clicked}(${Date.now() - t0}ms) → 서버 open ${open}, 안내 닫힘 ${gone} (화면 artifacts/sprint-4A-2-r2-q100-411-{notice,drawer,after}.png)`);
    await ctx.close();
  }
  // (나) 1280
  {
    const { p, ctx, title } = await run(1280, 900, '1280');
    const nb = await box(p, (n) => n.getAttribute('role') === 'button' && ((n.getAttribute('aria-label') || n.innerText || '').trim() === '되돌리기'));
    const mb = await box(p, (n) => (n.getAttribute('aria-label') || n.innerText || '').trim().startsWith('메뉴 기본함'));
    let clicked = false;
    try { await p.getByRole('button', { name: '되돌리기', exact: true }).click({ timeout: 2000 }); clicked = true; } catch { /* */ }
    const open = clicked && (await L.until(async () => (await status(title)) === 'open', L.SYNC_WAIT)).ok;
    const leftOfMenu = nb && mb ? nb.x >= mb.x + mb.w : null;
    const ok = nb && leftOfMenu && nb.y + nb.h > 900 - 140 && clicked && open;
    out(ok, 'Q100(1280)', `안내 상자 ${JSON.stringify(nb)}, 메뉴 줄 오른쪽 끝 ${mb ? mb.x + mb.w : '-'} → 목록 칸 안 ${leftOfMenu}, 화면 아래쪽 ${nb ? nb.y + nb.h : '-'}/900, 클릭 ${clicked} → 서버 open ${open}`);
    await ctx.close();
  }
} catch (e) {
  out(false, 'Q100', `진행 실패: ${String(e.message).split('\n')[0]}`);
}
const ck = [...extUrls].filter((u) => /canvaskit/i.test(u));
out(ck.length === 0, 'CDN', `(권장 6) CanvasKit 외부 요청 ${ck.length}; 앱 서버·Supabase 밖 요청 전체 ${ext.size ? JSON.stringify([...ext]) : '0'}`);
if (extUrls.size) console.log(`INFO CDN 외부 주소 ${[...extUrls].join(' , ')}`);
if (pe.length) out(false, 'PE', `페이지 예외 ${pe.length}건: ${pe.slice(0, 3).join(' | ')}`);
else console.log('PASS PE 페이지 예외 0');
if (made.length) await R.rpc(token, 'purge_tasks', { p_task_ids: made, p_skip_trash: true });
await browser.close();
process.exit(code);
