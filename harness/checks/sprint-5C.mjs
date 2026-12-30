// 스프린트 5C 웹 판정 (평가자 작성). 계약 sprint-5C.md A37·A63, ITEM-183, 보충 다. ./init.sh --test 로 띄운 웹을 연다.
// 알림은 브라우저의 `Notification` 을 감싸 생성·닫기·누름을 본다. 기대값은 계약과 B-flutter §4.1 에서 가져왔다. 시각은 분 단위다.
// 못 보는 것: OS 알림 창의 모양과 실제 누름, 다른 창에 가린 탭의 타이머 제한(가시성만 바꾼다).
// SPRINT5C_CHECKS=W1,W3 처럼 고를 수 있다.
import { writeFileSync } from 'node:fs';
import { chromium } from 'playwright';
import * as S from './sprint-5A-lib.mjs';
import { openFlutter } from './flutter-page.mjs';
const { L, D } = S;
const { btn, sleep, until } = L;
L.guardOrExit();
const E = L.loadEnv();
const R = L.makeRest(E);
const u = await R.userToken(E.email, E.password);
const K = await S.makeKit(E, { pre: 'e5cw-', account: { email: E.email, password: E.password, ...u } });
const { T, mk, row, st, say } = K;
const ONLY = process.env.SPRINT5C_CHECKS?.split(',');
const TZ = Intl.DateTimeFormat().resolvedOptions().timeZone;
const pad = (x) => String(x).padStart(2, '0');
const wallAt = (ms) => { const d = new Date(ms); return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}:00`; };
const minute = (sec) => (Math.floor((Date.now() + sec * 1000) / 60000) + 1) * 60000;
const at = (ms, x = {}) => ({ start_local: wallAt(ms), is_all_day: false, time_zone: TZ, reminders: ['TRIGGER:PT0S'], ...x });

const spy = ([perm, answer]) => {
  const Real = window.Notification;
  window.__log = []; window.__asked = 0; window.__focused = 0; window.__objs = [];
  if (perm && !sessionStorage.getItem('e5c')) sessionStorage.setItem('e5c', perm);
  const now = () => (perm ? sessionStorage.getItem('e5c') : Real.permission);
  window.Notification = class extends Real {
    constructor(title, options) { super(title, options); window.__objs.push(this); this.__i = window.__log.push({ title, tag: options?.tag ?? null, keys: Object.keys(options ?? {}), at: Date.now(), closed: false }) - 1; }
    close() { window.__log[this.__i].closed = true; super.close(); }
    static get permission() { return now(); }
    static requestPermission() { window.__asked++; if (perm) sessionStorage.setItem('e5c', answer); return Promise.resolve(now()); }
  };
  const f = window.focus.bind(window); window.focus = () => { window.__focused++; f(); };
};
const br = await chromium.launch({ channel: 'chromium' });
const errors = [];
async function context(perm, answer) {
  const ctx = await br.newContext({ viewport: { width: 1280, height: 900 } });
  if (!perm) await ctx.grantPermissions(['notifications'], { origin: new URL(L.APP_URL).origin });
  await ctx.addInitScript(spy, [perm ?? null, answer ?? null]);
  return ctx;
}
async function open(ctx, tag, first = true) {
  const p = await ctx.newPage(); p.setDefaultTimeout(L.STEP_LIMIT);
  p.on('pageerror', (e) => errors.push(`[${tag}] ${e.stack ?? e.message}`));
  if (first) await L.login(p, E.email, E.password, openFlutter); else await L.openLoggedIn(p, openFlutter);
  await sleep(2500); await L.openMenuRow(p, '기본함'); return p;
}
const log = (p, title) => p.evaluate((t) => window.__log.filter((n) => n.title === t), title);
const has = async (p, t) => { if (!(await until(async () => (await D.rowLocator(p, t.title).count()) > 0, L.SYNC_WAIT, 200)).ok) throw new Error(`${t.title} 이 목록에 안 보임`); };
const visibility = (p, hidden) => p.evaluate((h) => {
  for (const [k, v] of [['visibilityState', 'hidden'], ['hidden', true]]) { if (h) Object.defineProperty(document, k, { configurable: true, get: () => v }); else delete document[k]; }
  document.dispatchEvent(new Event('visibilitychange'));
}, hidden);
async function check(id, fn) {
  if (ONLY && !ONLY.includes(id)) return;
  try { await fn(); } catch (e) { say(false, id, `검사 멈춤: ${L.first(e)}`); } finally { await K.clean().catch(() => {}); }
}

// 권한: 로그인·목록에서는 묻지 않고, 알림을 저장한 뒤에만. 알림 화면의 안내 글.
async function saveByUi(p, t) {
  await D.openDetailByRow(p, t.title, { limit: L.SYNC_WAIT }); await S.openSheetFromDetail(p);
  await btn(p, await S.sheetRow(p, '알림')).click(); await sleep(900);
  const notice = await S.seen(p, '웹은 탭이 열려 있을 때만 알림', 4000);
  await p.screenshot({ path: `${L.ART}/5C-eval/web-picker.png` });
  const asked0 = await p.evaluate(() => window.__asked);
  await p.getByRole('checkbox', { name: '5분 일찍', exact: true }).or(btn(p, '5분 일찍')).first().click(); await sleep(300);
  await btn(p, '확인').click(); await sleep(700);
  const asked1 = await p.evaluate(() => window.__asked);
  await S.saveSheet(p);
  return { notice, asked0, asked1 };
}
await check('W1', async () => {
  const ctx = await context('default', 'granted'); const p = await open(ctx, 'w1');
  const due = minute(400); const t = await mk('ask', at(due, { reminders: [] })); await has(p, t);
  const r = await saveByUi(p, t); const n = (await until(async () => (await p.evaluate(() => window.__asked)) || null, 6000, 100)).value ?? 0;
  const saved = await until(async () => (await row(t.id)).reminders?.length, L.SYNC_WAIT, 300);
  say(r.asked0 === 0 && r.asked1 === 0 && n === 1 && saved.ok, 'A37', `권한: 저장 앞 ${r.asked0}·${r.asked1}회, 저장 뒤 ${n}회, 서버에 저장 ${saved.ok}`);
  say(r.notice, 'A37', '알림 화면에 「웹은 탭이 열려 있을 때만 알림」');
  await ctx.close();
});
await check('W2', async () => {
  const ctx = await context('default', 'denied'); const p = await open(ctx, 'w2');
  const t = await mk('deny', at(minute(4000), { reminders: [] })); await has(p, t); await saveByUi(p, t);
  const n = await S.seen(p, '알림이 꺼져 있습니다. 기기 설정에서 켜 주세요.', 6000); await p.screenshot({ path: `${L.ART}/5C-eval/web-deny.png` });
  const saved = await until(async () => (await row(t.id)).reminders?.length, L.SYNC_WAIT, 300);
  say(n && saved.ok, 'A37', `권한 거부: 안내 ${n}, 서버에 저장 ${saved.ok}`); await ctx.close();
});
// 뒤의 탭: 60초(+오차 10초) 안에 하나, 단추·본문 없음, 누르면 창 앞으로 + 그 할 일 상세
await check('W3', async () => {
  const ctx = await context(); const p = await open(ctx, 'w3'); const due = minute(35);
  const t = await mk('due', at(due)); const d = await mk('done', at(due)); const rp = await mk('daily', at(due, { repeat_rule: 'RRULE:FREQ=DAILY;INTERVAL=1', repeat_basis: 'due' })); await has(p, t); await has(p, d); await has(p, rp);
  await R.patch(T, 'tasks', `id=eq.${d.id}`, { status: 'completed' }); await sleep(6000); await visibility(p, true);  // 보이는 동안 당겨온 뒤 숨긴다 (숨은 탭은 당겨오지 않음: 00 §8.1)
  const front = await ctx.newPage(); await front.goto('about:blank'); await front.bringToFront();
  const got = await until(async () => (await log(p, t.title))[0], due - Date.now() + 75000, 250); const lag = (got.value?.at ?? NaN) - due;
  say(got.ok && lag >= 0 && lag <= 70000, 'A37', `뒤의 탭: 시각 뒤 ${lag}ms 에 생성, 태그 ${!!got.value?.tag}, 옵션 ${got.value?.keys} (단추·본문 없음)`);
  say(got.ok && got.value.keys.join() === 'tag', 'A37', '웹 알림에 단추·본문을 두지 않음');
  await sleep(65000);
  say((await log(p, t.title)).length === 1 && (await log(p, rp.title)).length === 1 && (await log(p, d.title)).length === 0, 'A37', `1분 확인이 지나도 하나씩, 완료해 당겨온 것은 0 (${(await log(p, d.title)).length})`);
  const f0 = await p.evaluate(() => window.__focused);
  await p.evaluate((title) => { const i = window.__log.findIndex((n) => n.title === title); window.__objs[i].dispatchEvent(new Event('click')); }, t.title);
  await visibility(p, false); await p.bringToFront();
  const op = await until(async () => (await D.detailOpenCount(p)) > 0, 8000, 100); await sleep(700);
  const box = p.getByRole('textbox', { name: '상세 제목', exact: true }).first(); await box.click(); await sleep(400); const v = await box.inputValue().catch(() => '');
  await p.screenshot({ path: `${L.ART}/5C-eval/web-tap.png` });
  say(op.ok && v.includes(t.title) && (await p.evaluate(() => window.__focused)) > f0, 'A37', `누름(click 이벤트): window.focus 부름, 그 할 일 상세 ${v.includes(t.title)}`);
  await ctx.close();
});
// 탭 둘: 같은 시각 다섯 건 — 합이 하나씩. 닫고 70초 뒤에도 다시 안 뜸. 띄운 탭을 닫아도 다른 탭이 다시 띄우지 않음
await check('W4', async () => {
  const ctx = await context(); const a = await open(ctx, 'w4a'); const b = await open(ctx, 'w4b', false); const due = minute(30);
  const ts = []; for (let k = 0; k < 5; k++) ts.push(await mk(`two${k}`, at(due))); for (const t of ts) { await has(a, t); await has(b, t); }
  await sleep(Math.max(0, due - Date.now()) + 12000);
  const count = async () => Promise.all(ts.map(async (t) => [(await log(a, t.title)).length, (await log(b, t.title)).length]));
  const c1 = await count(); say(c1.every(([x, y]) => x + y === 1), 'A37', `탭 둘에서 다섯 알림의 생성 수(탭1, 탭2) ${JSON.stringify(c1)}`);
  for (const p of [a, b]) await p.evaluate(() => window.__objs.forEach((o) => o.close()));
  await sleep(72000); const c2 = await count(); say(JSON.stringify(c1) === JSON.stringify(c2), 'A37', `닫고 72초 뒤에도 그대로 ${JSON.stringify(c2)}`);
  const own = c1.filter(([x]) => x).length ? a : b, other = own === a ? b : a; const mine = c1.findIndex(([x, y]) => (own === a ? x : y)); await own.close(); await sleep(66000);
  say((await log(other, ts[mine].title)).length === 0, 'A37', '띄운 탭을 닫은 뒤 1분이 지나도 남은 탭이 다시 띄우지 않음'); await ctx.close();
});
// A63: 멈췄다 깨어난 탭은 그 사이 것을, 새로 연 탭은 앞의 것을 띄우지 않음
await check('W5', async () => {
  const past = await mk('past', at(Math.floor(Date.now() / 60000) * 60000 - 60000)); const ctx = await context();
  // 시계는 화면이 뜬 뒤에 바꾼다: 처음부터 바꾸면 디버그 빌드의 모듈 적재가 깨진다(검사 도구 탓).
  const p = await open(ctx, 'w5'); await p.clock.install({ time: Date.now() }); const due = minute(90); const t = await mk('sleep', at(due)); const t2 = await mk('sleep2', at(due + 600000)); await has(p, past); await has(p, t); await has(p, t2); await sleep(2500);
  const n0 = (await log(p, t.title)).length; await p.clock.fastForward(due - Date.now() + 25 * 60000); await p.clock.resume();
  const r = await until(async () => (await log(p, t.title)).length && (await log(p, t2.title)).length, 20000, 300);
  say(n0 === 0 && r.ok, 'A63', `시계가 한 번에 25분 넘게 감(깨어난 탭): 사이의 둘 ${(await log(p, t.title)).length}·${(await log(p, t2.title)).length}건`);
  say((await log(p, past.title)).length === 0, 'A63', '연 때보다 앞의 것은 안 뜸'); await ctx.close();
});
await br.close();
writeFileSync(`${L.ART}/5C-eval/web-pageerrors.log`, errors.join('\n\n') + '\n');
say(errors.length === 0, 'PE', `페이지 예외 ${errors.length}건`);
process.exit(st.failed ? 1 : 0);
