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

export async function openPage(browser, E, { w = 1280, h = 900, pageErrors = [], tag = '' } = {}) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h } });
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
export { D, L };

if (process.argv[1] && process.argv[1].endsWith('sprint-5A-lib.mjs')) console.log('SKIP LIB 5A 도우미 — 단독 실행은 아무것도 하지 않는다(판정 없음)');
