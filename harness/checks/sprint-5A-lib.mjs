// 스프린트 5A 웹 검사 도우미 (평가자 작성, 계약 sprint-5A.md 4장의 접근성 이름). 내보내기만 있고 단독 실행하면 아무것도 하지 않는다.
// 서버 확인은 anon 키 + 사용자 토큰만 쓴다. 계정 값·토큰·비밀번호는 출력하지 않는다.
import * as L from './sprint-4A-2-lib.mjs';
import * as D from './sprint-4B-1-lib.mjs';
import { openFlutter } from './flutter-page.mjs';

const { btn, sleep, until, md, SEL } = L;

// 일정 묶음 (00 §8.3)과 함께 견줄 열
export const BUNDLE = ['start_local', 'due_local', 'is_all_day', 'is_floating', 'time_zone', 'repeat_rule', 'repeat_basis', 'repeat_first_date', 'ex_dates', 'next_occurrence_at'];
export const pick = (row, cols) => Object.fromEntries(cols.map((c) => [c, row?.[c] ?? null]));
export const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
// 서버의 「2026-12-28T00:00:00」 꼴로 맞춘 벽시계 시각
export const wall = (v) => (v == null ? null : String(v).replace(' ', 'T').slice(0, 19));
export const need = (o) => { const bad = Object.entries(o).filter(([, v]) => !v).map(([k]) => k); if (bad.length) throw new Error(`아님: ${bad.join(' / ')}`); };

export async function openPage(browser, E, { w = 1280, h = 900, pageErrors = [], tag = '', tz = null, clockAt = null } = {}) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h }, ...(tz ? { timezoneId: tz } : {}) });
  if (clockAt) await ctx.clock.install({ time: clockAt });
  const p = await ctx.newPage();
  p.setDefaultTimeout(L.STEP_LIMIT);
  p.on('pageerror', (e) => pageErrors.push(`[${tag}] ${new Date().toISOString()}\n${String(e.stack ?? e.message)}`));
  await L.login(p, E.email, E.password, openFlutter);
  await sleep(2500);
  return { ctx, p };
}
// 이름이 정규식에 맞는, 화면에 있는 단추의 이름들
export const buttonNames = async (p, rx) => (await L.nodes(p)).filter((n) => n.role === 'button').map((n) => (n.label || n.all).replace(/\s+/g, ' ').trim()).filter((t) => rx.test(t));
// 상세의 날짜 줄 이름: 「날짜 …」 또는 「날짜 및 주의사항」. 목록의 「{제목} 날짜」·시트의 탭 「날짜」 와 겹치지 않는다.
export const dateLine = async (p) => (await buttonNames(p, /^날짜 (?!삭제$|선택$)/))[0] ?? null;
// 시트의 줄 값: 「시간 …」·「알림 …」·「반복 …」 (「지우기」 단추와 「반복 종료」 줄은 뺀다)
export async function sheetRow(p, name) {
  const got = await buttonNames(p, new RegExp(`^${name} (?!지우기$|종료 )`));
  if (got.length > 1) throw new Error(`시트의 「${name}」 줄이 ${got.length}개: ${got.join(', ')}`);
  return got[0] ?? null;
}
export const sheetOpen = async (p) => (await btn(p, '지속 시간').count()) > 0;
const waitSheet = async (p, open) => {
  const r = await until(async () => (await sheetOpen(p)) === open, 8000, 100);
  if (!r.ok) throw new Error(`달력 시트가 ${open ? '열리지' : '닫히지'} 않음`);
  await sleep(500);
};
export async function openSheetFromDetail(p) {
  const name = await dateLine(p);
  if (!name) throw new Error('상세에 날짜 줄 단추가 없음');
  await btn(p, name).click();
  await waitSheet(p, true);
  return name;
}
export async function openSheetFromQuickAdd(p) {
  await SEL.quickAdd(p).getByRole('button', { name: '날짜', exact: true }).click();
  await waitSheet(p, true);
}
export async function saveSheet(p) { await btn(p, '저장').click(); await waitSheet(p, false); }
export async function closeSheet(p) { await btn(p, '닫기').click(); await waitSheet(p, false); }
export const dayButton = (p, day) => p.getByRole('button', { name: new RegExp(`^${md(day)}(, 반복 예정)?$`) });
// 시트의 달을 [day] 가 있는 달로 넘기고 그날을 누른다. 시트는 [from] 의 달로 열려 있다.
export async function pickDay(p, from, day) {
  const delta = (day.getFullYear() - from.getFullYear()) * 12 + day.getMonth() - from.getMonth();
  for (let k = 0; k < Math.abs(delta); k++) { await btn(p, delta > 0 ? '다음 달' : '이전 달').click(); await sleep(400); }
  await dayButton(p, day).click();
  await sleep(500);
}
export const isSelected = (n) => n.selected === 'true' || n.current === 'true' || n.checked === 'true';
export async function selectedDays(p) {
  return (await L.nodes(p)).filter((n) => n.role === 'button' && /^\d{1,2}월 \d{1,2}일(, 반복 예정)?$/.test(n.label || n.all) && isSelected(n)).map((n) => (n.label || n.all).trim());
}
// 「반복」 줄 → 프리셋 창에서 이름이 [rx] 에 맞는 줄을 고른다
export async function pickRepeat(p, rx) {
  await btn(p, await sheetRow(p, '반복')).click();
  const row = p.getByRole('button', { name: rx }).or(p.getByRole('radio', { name: rx })).or(p.getByRole('checkbox', { name: rx })).first();
  await row.waitFor({ timeout: 8000 });
  await sleep(300);
  await row.click();
  await sleep(700);
}
// 화면(뷰포트) 안에 실제로 놓인 「동기화 안내」 줄들의 글
export async function visibleNotices(p) {
  return p.evaluate(() => {
    const out = [];
    for (const n of document.querySelectorAll('flt-semantics')) {
      const a = (n.getAttribute('aria-label') || '').trim(), x = (n.innerText || '').trim();
      if (!a.startsWith('동기화 안내') && !x.startsWith('동기화 안내')) continue;
      const r = n.getBoundingClientRect();
      if (r.width < 2 || r.height < 2 || r.x < 0 || r.y < 0 || r.right > innerWidth + 1 || r.bottom > innerHeight + 1) continue;
      out.push(`${a} ${x}`.replace(/\s+/g, ' ').trim());
    }
    return out;
  });
}

// ---- 정식 판정 도우미 (2026-12-29) ------------------------------------------------------------------------
export const label = (n) => (n.label || n.all).replace(/\s+/g, ' ').trim();
export const nodeOf = async (p, name, roles = ['button', 'checkbox', 'switch', 'menuitem', 'radio']) => (await L.nodes(p)).find((n) => roles.includes(n.role) && label(n) === name) ?? null;
export const isOff = (n) => n?.disabled === 'true';
// 흐린 칸도 누른다: Playwright 의 click 은 켜질 때까지 기다리므로 자리로 누른다.
export async function rawClick(p, name) {
  const n = await nodeOf(p, name);
  if (!n) throw new Error(`「${name}」 이 화면에 없음`);
  await p.mouse.click(n.x + n.w / 2, n.y + n.h / 2);
  await sleep(500);
}
export const popupOpen = async (p) => (await btn(p, '고급 모드로 전환하기').count()) + (await btn(p, '기본 모드로 전환하기').count()) > 0;
export async function openPopup(p, title) {
  const row = D.rowLocator(p, title).first();
  await row.waitFor({ timeout: SYNC });
  const b = await row.boundingBox();
  await p.mouse.move(5, 5); await p.mouse.move(b.x + 60, b.y + b.height / 2, { steps: 3 });
  await btn(p, `${title} 날짜`).first().waitFor({ timeout: 5000 });
  await btn(p, `${title} 날짜`).first().click();
  if (!(await until(() => popupOpen(p), 6000, 100)).ok) throw new Error(`「${title}」 빠른 지정 팝업이 열리지 않음`);
  await sleep(400);
}
export async function closePopup(p) { await p.keyboard.press('Escape'); if (!(await until(async () => !(await popupOpen(p)), 4000, 100)).ok) throw new Error('팝업이 닫히지 않음'); await sleep(300); }
const SYNC = L.SYNC_WAIT;
export const popupCells = async (p) => (await L.nodes(p)).filter((n) => n.role === 'button' && label(n) && !/^(Dismiss|Scrim)$/.test(label(n))).sort((a, b) => a.y - b.y || a.x - b.x).map((n) => ({ name: label(n), off: isOff(n) }));
// 열려 있는 동안 화면에 그 글이 보였는가 (안내·토스트)
export const seen = async (p, msg, ms = 4000) => (await until(async () => (await L.nodes(p)).some((n) => (n.label || '').includes(msg) || (n.all || '').includes(msg)), ms, 60)).ok;
// 휠(input[type=range], 부모의 이름)을 [want] 로 맞춘다. 화살표 키를 쓴다.
export const wheelNow = (p, name) => p.evaluate((name) => { const i = [...document.querySelectorAll('input[type=range]')].find((x) => (x.getAttribute('aria-label') || x.parentElement?.getAttribute('aria-label')) === name); return i ? i.getAttribute('aria-valuetext') : null; }, name);
export async function setWheel(p, name, want) {
  for (const key of ['ArrowRight', 'ArrowLeft']) {
    for (let k = 0; k < 210; k++) {
      const v = await wheelNow(p, name);
      if (v === null) throw new Error(`휠 「${name}」 이 없음`);
      if (v === want) { await sleep(150); return k; }
      // Flutter 웹은 마우스로 누른 뒤 0.5초쯤 휠의 input 을 꺼 둔다. 켜진 뒤에 포커스를 준다.
      await until(() => p.evaluate((name) => { const i = [...document.querySelectorAll('input[type=range]')].find((x) => (x.getAttribute('aria-label') || x.parentElement?.getAttribute('aria-label')) === name); return !!i && !i.disabled; }, name), 3000, 50);
      await p.evaluate((name) => [...document.querySelectorAll('input[type=range]')].find((x) => (x.getAttribute('aria-label') || x.parentElement?.getAttribute('aria-label')) === name)?.focus(), name);
      await p.keyboard.press(key);
      let moved = await until(async () => (await wheelNow(p, name)) !== v, 1200, 25);
      if (!moved.ok) {
        // 마우스로 스위치 등을 누른 뒤에는 Flutter 가 화살표 키를 먼저 가져간다. 화면 읽기가 하는 것처럼 input 의 값을 한 칸 바꾸고 change 를 보낸다.
        await p.evaluate(([name, d]) => { const i = [...document.querySelectorAll('input[type=range]')].find((x) => (x.getAttribute('aria-label') || x.parentElement?.getAttribute('aria-label')) === name); if (!i) return; i.value = String(Number(i.value) + d); i.dispatchEvent(new Event('change', { bubbles: true })); }, [name, key === 'ArrowRight' ? 1 : -1]);
        moved = await until(async () => (await wheelNow(p, name)) !== v, 1200, 25);
      }
      if (!moved.ok) break;
    }
  }
  throw new Error(`휠 「${name}」 을 「${want}」 로 못 맞춤 (지금 「${await wheelNow(p, name)}」)`);
}
// 검사 묶음 틀: 할 일 만들기·서버 읽기·정리·판정 출력
export async function makeKit(E, { pre, account }) {
  const R = L.makeRest(E);
  const A = account ?? { ...(await R.signup(pre.replace(/\W/g, ''))) };
  const T = A.token;
  const st = { failed: 0, sort: -1000, made: [], pageErrors: [] };
  const inbox = (await until(async () => (await R.rest(T, 'lists?select=id&is_inbox=eq.true')).json?.[0], 15000)).value;
  if (!inbox) throw new Error('받은편지함이 없음');
  const say = (ok, id, m) => { if (!ok) st.failed++; console.log(`${ok ? 'PASS' : 'FAIL'} ${id} ${m}`); };
  const K = {
    R, A, T, inbox, st, say,
    acct: { ...E, email: A.email, password: A.password },
    title: (n) => `${pre}${n}-${Date.now().toString(36).slice(-5)}`,
    async mk(n, f = {}) { const t = await R.ins(T, 'tasks', { title: K.title(n), list_id: inbox.id, sort_order: --st.sort, ...f }); st.made.push(t.id); return t; },
    async row(id) { return (await R.rest(T, `tasks?select=*&id=eq.${id}`)).json[0]; },
    async count() { const r = await fetch(`${E.url}/rest/v1/tasks?select=id`, { headers: { apikey: E.anon, Authorization: `Bearer ${T}` } }); return (await r.json()).length; },
    // version 이 오른 뒤의 행
    async after(id, v, ms = SYNC) { const r = await until(async () => { const x = await K.row(id); return x.version > v ? x : null; }, ms, 200); if (!r.ok) throw new Error('서버 행이 바뀌지 않음'); await sleep(900); return K.row(id); },
    async still(id, v, ms = 2500) { await sleep(ms); return (await K.row(id)).version === v; },
    async clean() { if (!st.made.length) return; const r = await R.rpc(T, 'purge_tasks', { p_task_ids: st.made.splice(0), p_skip_trash: true }); if (!r.ok) console.log(`INFO 정리 HTTP ${r.status}`); await sleep(700); },
    setting: async () => (await R.rest(T, 'user_settings?select=data')).json[0]?.data ?? {},
    async patchSetting(f) { const d = await K.setting(); await R.patch(T, 'user_settings', `user_id=eq.${A.userId}`, { data: f(structuredClone(d)) }); await sleep(3000); },
    async check(id, page, only, fn) {
      if (only && !only.includes(id)) return;
      try { say(true, id, await fn()); } catch (e) {
        const f = `sprint-5A-${id}-fail.png`;
        await page?.()?.screenshot({ path: `${L.ART}/${f}` }).catch(() => {});
        say(false, id, `${L.first(e)} → harness/checks/artifacts/${f}`);
        const p = page?.();
        // 창·시트·상세를 모두 닫고 다음 검사로 간다 (사용자 설정 화면은 Escape 로 닫히지 않는다)
        for (let k = 0; p && k < 8; k++) {
          const names = (await L.nodes(p)).map(label);
          const x = ['취소', '닫기', '뒤로'].find((n) => names.includes(n));
          if (!x && !names.some((n) => /^(Dismiss|Scrim)/.test(n)) && (await D.detailOpenCount(p)) === 0) break;
          if (x) await rawClick(p, x).catch(() => {}); else await p.keyboard.press('Escape');
          await sleep(500);
        }
      } finally { await K.clean().catch((e) => console.log(`INFO ${id} 정리 실패 ${L.first(e)}`)); }
    },
  };
  return K;
}
export { D, L };

if (process.argv[1] && process.argv[1].endsWith('sprint-5A-lib.mjs')) console.log('SKIP LIB 5A 도우미 — 단독 실행은 아무것도 하지 않는다(판정 없음)');
