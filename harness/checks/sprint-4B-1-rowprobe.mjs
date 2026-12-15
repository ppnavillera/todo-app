// 스프린트 4B-1 검수 2회차 (평가자 작성, 판정 보조 — passes 근거 아님): 「행 … 열기 없음」(1회차 수정 뒤 생성자 이견)의 근거.
// Flutter 웹은 화면(과 그 밖 여분) 밖의 행을 만들지 않아 접근성 트리에 `{제목} 열기` 가 없다는 가설을 직접 본다.
// TEST_EMAIL 기본함에 할 일 40개(RP-<시각>-01~40)를 REST 로 넣고 1280×900 에서: (1) 맨 아래 행의 `열기` 노드 수(굴리기 전)
// (2) sprint-4B-1-lib.mjs 의 openDetailByRow(굴려 찾기 + verify) 결과와 rowScrollLog 를 낸다. 넣은 할 일은 끝에 R6 로 지운다.
// SPRINT4B1_ROWPROBE=1 일 때만 돈다(기본 SKIP·종료 0).
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';

if (process.env.SPRINT4B1_ROWPROBE !== '1') { console.log('SKIP ROWPROBE — SPRINT4B1_ROWPROBE=1 일 때만 돈다(판정 없음)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const { token } = await R.userToken(E.email, E.password);
const inbox = (await R.rest(token, 'lists?select=id&is_inbox=eq.true')).json[0];
const S = String(Date.now()).slice(-6);
const titles = Array.from({ length: 40 }, (_, k) => `RP${S}-${String(k + 1).padStart(2, '0')}`);
const made = [];
for (const [k, title] of titles.entries()) made.push(await R.ins(token, 'tasks', { title, list_id: inbox.id, sort_order: -1000 + k }));
const browser = await chromium.launch();
let code = 0;
const pe = [];
try {
  const c0 = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const lp = await c0.newPage();
  await L.login(lp, E.email, E.password, openFlutter);
  const state = await c0.storageState(); await c0.close();
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, storageState: state });
  const p = await ctx.newPage();
  p.on('pageerror', (e) => pe.push(String(e.message)));
  await L.openLoggedIn(p, openFlutter);
  await L.until(async () => (await D.rowLocator(p, titles[0]).count()) > 0, L.SYNC_WAIT);
  await L.sleep(1500);
  const last = titles.at(-1);
  const before = await D.rowLocator(p, last).count();
  const visible = (await D.rowTitles(p)).filter((r) => r.title.startsWith(`RP${S}`));
  console.log(`INFO ROWPROBE 1280×900, 굴리기 전: 「${last} 열기」 노드 ${before}개, 트리에 있는 RP 행 ${visible.length}개(마지막 ${visible.at(-1)?.title}@y${visible.at(-1)?.y})`);
  await D.openDetailByRow(p, last, { verify: true });
  console.log(`INFO ROWPROBE openDetailByRow(verify) 성공, rowScrollLog ${JSON.stringify(D.rowScrollLog)}`);
  await D.closeDetail(p);
  if (before !== 0) console.log('INFO ROWPROBE 맨 아래 행이 굴리기 전에도 트리에 있었다(가설 반증)');
} catch (e) {
  code = 1; console.log(`FAIL ROWPROBE ${String(e.message).split('\n')[0]}`);
} finally {
  await R.rpc(token, 'purge_tasks', { p_task_ids: made.map((t) => t.id), p_skip_trash: true }).catch(() => {});
  await browser.close();
}
console.log(pe.length ? `FAIL PE 페이지 예외 ${pe.length}건` : 'PASS PE 페이지 예외 0');
process.exit(code || (pe.length ? 1 : 0));
