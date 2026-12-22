// 스프린트 4B-3 A33 (l) (평가자 작성, sync-contract S4 의 첨부 판): ② 가 로그인해 실시간 구독 중인 동안 ① 이 할 일·첨부를 만든다.
//   대조군: ① 로 로그인한 화면에는 같은 할 일이 새로고침 없이 나타나야 한다(신호가 실제로 나갔다는 증거).
//   ②: 화면 글·받은 웹소켓 프레임·REST 응답 본문 어디에도 ① 의 할 일 id·첨부 id·제목이 없어야 한다. ② 쓰기 0.
// SPRINT4B3_S4LIVE=1 일 때만 돈다(run-all 에서는 SKIP). 토큰·계정 값은 출력하지 않는다.
import { chromium } from 'playwright';
import { randomUUID } from 'node:crypto';
import { openFlutter } from './flutter-page.mjs';
import * as L from './sprint-4A-2-lib.mjs';
import { makePng } from './sprint-4B-3-png.mjs';
if (process.env.SPRINT4B3_S4LIVE !== '1') { console.log('SKIP A33 (l) — SPRINT4B3_S4LIVE=1 일 때만 돈다(통과 근거 아님)'); process.exit(0); }
L.guardOrExit();
const E = L.loadEnv(); const R = L.makeRest(E); const { rest, ins, rpc } = R;
const { sleep, until } = L;
const fromEnv = (await import('node:fs')).readFileSync(new URL('../../.env.test', import.meta.url), 'utf8');
const ev = (k) => process.env[k] || (fromEnv.match(new RegExp(`^${k}=(.*)$`, 'm')) ?? [])[1]?.trim().replace(/^["']|["']$/g, '');
const one = await R.userToken(E.email, E.password); const tok = one.token, uid = one.userId;
const browser = await chromium.launch(); let failed = 0; let task = null, path = null, attId = null;
const errs = [];
async function login(tag, email, pw) {
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } }); const p = await ctx.newPage();
  const seen = { ws: [], rest: [], writes: 0 };
  p.on('pageerror', (e) => errs.push(`${tag}: ${e.message}`));
  p.on('websocket', (ws) => { if (/realtime/.test(ws.url())) ws.on('framereceived', (f) => seen.ws.push(String(f.payload))); });
  p.on('response', async (r) => { if (r.url().startsWith(`${E.url}/rest/v1/`)) seen.rest.push(await r.text().catch(() => '')); });
  p.on('request', (r) => { if (seen.on && r.url().startsWith(E.url) && /\/(rest|storage)\//.test(r.url()) && ['POST', 'PATCH', 'DELETE', 'PUT'].includes(r.method()) && !/\/rpc\//.test(r.url())) seen.writes++; });
  await L.login(p, email, pw, openFlutter);
  return { p, seen };
}
const text = (p) => p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((n) => (n.getAttribute('aria-label') || '') + ' ' + (n.textContent || '')).join('\n'));
try {
  const A = await login('one', E.email, E.password);
  const B = await login('two', ev('TEST_EMAIL_2'), ev('TEST_PASSWORD_2'));
  await sleep(6000);
  const joined = B.seen.ws.some((f) => /phx_reply/.test(f) && /"status":"ok"/.test(f));
  B.seen.on = true;
  const inb = (await rest(tok, 'lists?select=id&is_inbox=eq.true')).json[0];
  const title = `harness-s4b3-Live-${Date.now() % 100000}`;
  const t0 = Date.now();
  task = await ins(tok, 'tasks', { title, list_id: inb.id, sort_order: -950 });
  attId = randomUUID(); path = `${uid}/${task.id}/${attId}`;
  const up = await fetch(`${E.url}/storage/v1/object/attachments/${path}`, { method: 'POST', headers: { apikey: E.anon, Authorization: `Bearer ${tok}`, 'Content-Type': 'image/png' }, body: makePng() });
  await ins(tok, 'attachments', { id: attId, task_id: task.id, file_name: 'harness-live.png', mime_type: 'image/png', size: makePng().length, storage_path: path });
  const ctl = await until(async () => (await text(A.p)).includes(title), 15000, 300); const ctlMs = Date.now() - t0;
  await sleep(8000);
  const ids = [task.id, attId, title, 'harness-live.png'];
  const ui = await text(B.p);
  const leak = { ui: ids.filter((x) => ui.includes(x)).length, ws: B.seen.ws.filter((f) => ids.some((x) => f.includes(x))).length, rest: B.seen.rest.filter((f) => ids.some((x) => f.includes(x))).length };
  const ctlWs = A.seen.ws.filter((f) => ids.some((x) => f.includes(x))).length;
  const ok = joined && up.status === 200 && ctl.ok && !leak.ui && !leak.ws && !leak.rest && B.seen.writes === 0;
  if (!ok) failed++;
  console.log(`${ok ? 'PASS' : 'FAIL'} A33(l) ② 구독 연결 ${joined}, 받은 프레임 ${B.seen.ws.length}; ① 이 할 일+첨부 만듦(올리기 ${up.status}) → 대조군 ① 화면에 나타남 ${ctl.ok}(${ctlMs}ms, ① 프레임에 id ${ctlWs}건); ② 화면·웹소켓·REST 에 샌 것 ${JSON.stringify(leak)}, ② 쓰기 ${B.seen.writes}`);
  console.log(`${errs.length ? 'FAIL' : 'PASS'} PE 페이지 예외 ${errs.length} ${errs.slice(0, 2).join(' / ')}`); if (errs.length) failed++;
} catch (e) { failed++; console.log(`FAIL A33(l) 중단: ${String(e.message).split('\n')[0]}`); }
finally {
  if (path) await fetch(`${E.url}/storage/v1/object/attachments`, { method: 'DELETE', headers: { apikey: E.anon, Authorization: `Bearer ${tok}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ prefixes: [path] }) });
  if (attId) await rest(tok, `attachments?id=eq.${attId}`, { method: 'DELETE' });
  if (task) await rpc(tok, 'purge_tasks', { p_task_ids: [task.id], p_skip_trash: true });
  await browser.close();
}
process.exit(failed ? 1 : 0);
