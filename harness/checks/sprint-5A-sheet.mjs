// 스프린트 5A A23·A42·A43 (평가자 작성, 계약 sprint-5A.md 5장). 5A 를 5B 뒤에 평가하므로 기대는 처음부터 5B 의 것이다(5B 계약 9장·A47, plan-merge-5b 8장):
//   - 시트에 「알림」 줄이 있다 (5A A42 의 「알림」 줄 없음 대신)
//   - 시각이 생기면 알림이 「정각에」(TRIGGER:PT0S) 정확히 하나, 종일로 돌리면 빈다 (5A A43 의 `reminders` 불변 대신)
//   - 빠른 추가의 「오늘 저녁」 에도 「정각에」 하나. 날짜만 정한 셋에는 알림이 없다 (5A A23)
// 기존 검사 계정(TEST_EMAIL)을 쓴다. 새 가입 없음. 만든 할 일은 끝에 R6(p_skip_trash)로 지운다.
import { randomUUID } from 'node:crypto';
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { chromium } from 'playwright';
import * as S from './sprint-5A-lib.mjs';

const { L, D, need, same, wall } = S;
const { btn, SEL, sleep, until, first, dayOf, localTs, md, WEEK, ART, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const { rest, ins, rpc, userToken } = L.makeRest(E);
const PRE = 's5asheet-';
const ON_TIME = ['TRIGGER:PT0S'];
let failed = 0;
const pageErrors = [];
const say = (ok, id, m) => { if (!ok) failed++; console.log(`${ok ? 'PASS' : 'FAIL'} ${id} ${m}`); };
const { token: T } = await userToken(E.email, E.password);
const zone = Intl.DateTimeFormat().resolvedOptions().timeZone;
const byId = async (id) => (await rest(T, `tasks?select=*&id=eq.${id}`)).json[0];
const byTitle = async (t) => (await rest(T, `tasks?select=*&title=eq.${encodeURIComponent(t)}`)).json?.[0] ?? null;
async function purgeMine() {
  const r = await rest(T, `tasks?select=id&title=like.${PRE}*`);
  if (!r.ok) throw new Error(`정리할 행 읽기 HTTP ${r.status}`);
  if (!r.json.length) return 0;
  const x = await rpc(T, 'purge_tasks', { p_task_ids: r.json.map((y) => y.id), p_skip_trash: true });
  if (!x.ok) throw new Error(`R6 HTTP ${x.status}`);
  return r.json.length;
}
const browser = await chromium.launch();
let p;
const shot = async (n) => { await p?.screenshot({ path: join(ART, `sprint-5A-sheet-${n}.png`) }).catch(() => {}); return `harness/checks/artifacts/sprint-5A-sheet-${n}.png`; };
async function check(id, fn) {
  try { say(true, id, await fn()); } catch (e) {
    say(false, id, `${first(e)} → ${await shot(`fail-${id.toLowerCase()}`)}`);
    for (let k = 0; k < 5; k++) { await p.keyboard.press('Escape'); await sleep(400); }
  }
}
const QUICK = ['오늘', '내일', '다음 월요일', '오늘 저녁'];
// 시트가 가리는 목록·메뉴의 이름과 섞이지 않게 시트가 열린 동안의 정확한 이름만 센다
const quickCount = async () => Promise.all(QUICK.map((n) => btn(p, n).count()));
// 시계판에서 「오후 4:00」 을 고른다: 시계판의 4시 방향을 누르고(분 00 그대로) 「오후」 를 고른다
async function pickFourPm() {
  // 시계판 「시계」 는 웹의 접근성 트리에 노드가 없다(2026-12-27 실제 확인, 앱 결함으로 따로 적음. 계약 4장의 이름 표에는 없는 이름이라
  // 이 기준의 판정으로 쓰지 않는다). 자리는 시각 창에서 보이는 단추 사이의 가운데로 잡고, 맞게 눌렸는지는 아래에서 「시 04」 로 확인한다.
  const box = async (rx) => (await p.getByRole('button', { name: rx }).first().boundingBox({ timeout: 5000 }).catch(() => null));
  const [hh, wheel, ok] = [await box(/^시 \d\d$/), await box(/^휠로 입력$/), await box(/^확인$/)];
  if (!hh || !wheel || !ok) throw new Error(`시각 창의 단추가 없음: 시 ${!!hh}, 휠로 입력 ${!!wheel}, 확인 ${!!ok}`);
  const top = hh.y + hh.height;
  const dial = { x: (wheel.x + ok.x + ok.width) / 2, y: (top + wheel.y) / 2, r: ((wheel.y - top) / 2) * 0.85 };
  await p.mouse.click(dial.x + dial.r * 0.72 * Math.sin((2 * Math.PI) / 3), dial.y - dial.r * 0.72 * Math.cos((2 * Math.PI) / 3));
  await sleep(500);
  await btn(p, '오후').click();
  await sleep(400);
  need({ [`시각 창이 04:00 (${(await S.buttonNames(p, /^(시|분) \d\d$/)).join(' ')})`]: (await btn(p, '시 04').count()) === 1 && (await btn(p, '분 00').count()) === 1 });
  await btn(p, '확인').click();
  await sleep(700);
}
const nextHour = () => { const h = (new Date().getHours() + 1) % 24; return { digits: String(h % 12 || 12).padStart(2, '0'), half: h < 12 ? '오전' : '오후' }; };

try {
  await purgeMine();
  const inbox = (await rest(T, 'lists?select=id&is_inbox=eq.true')).json[0];
  const stamp = Date.now().toString(36);
  const mk = async (n, o) => { const id = randomUUID(), title = `${PRE}${n}-${stamp}`; await ins(T, 'tasks', { id, title, list_id: inbox.id, sort_order: -(Date.now() % 1e9), ...o }); return { id, title }; };
  const tomorrow = dayOf(1);
  const allDay = { start_local: localTs(tomorrow), is_all_day: true, time_zone: zone };
  const a = await mk('dated', allDay), b = await mk('plain', {}), c = await mk('time', allDay);
  ({ p } = await S.openPage(browser, E, { pageErrors, tag: 'sheet' }));
  await L.openMenuRow(p, '기본함');

  await check('A42', async () => {
    // 날짜 있는 할 일: 모양, ✕ 는 저장하지 않음
    const v0 = await byId(a.id);
    await D.openDetailByRow(p, a.title, { limit: SYNC_WAIT });
    await S.openSheetFromDetail(p);
    await shot('a42-dated');
    const ns = await L.nodes(p);
    const tab = (n) => ns.find((x) => x.role === 'button' && (x.label || x.all).trim() === n);
    const cells = ns.filter((x) => x.role === 'button' && /^\d{1,2}월 \d{1,2}일(, 반복 예정)?$/.test((x.label || x.all).trim()));
    // 일요일 시작: 그 달 모든 날의 가로 자리가 요일 순(일=가장 왼쪽)과 같다
    const xs = [...new Set(cells.map((x) => x.x))].sort((m, n) => m - n);
    const col = (x) => xs.findIndex((v) => Math.abs(v - x) <= 2);
    const wrong = cells.filter((x) => { const [, m, d] = (x.label || x.all).match(/(\d+)월 (\d+)일/).map(Number); return m !== tomorrow.getMonth() + 1 || col(x.x) !== new Date(tomorrow.getFullYear(), m - 1, d).getDay(); });
    const sel = await S.selectedDays(p);
    const rows = [await S.sheetRow(p, '시간'), await S.sheetRow(p, '알림'), await S.sheetRow(p, '반복')];
    const last = new Date(tomorrow.getFullYear(), tomorrow.getMonth() + 1, 0).getDate();
    need({
      '탭 「날짜」(고름)·「지속 시간」': tab('날짜') && S.isSelected(tab('날짜')) && tab('지속 시간') && !S.isSelected(tab('지속 시간')),
      [`그 달의 날 ${cells.length}/${last}칸이 일요일 시작 자리(어긋남 ${wrong.length})`]: cells.length === last && xs.length === 7 && !wrong.length,
      [`선택 = 기존 날짜 ${md(tomorrow)} (${sel.join()})`]: same(sel, [md(tomorrow)]),
      [`줄 「시간」·「알림」·「반복」 이 모두 없음 값 (${rows.join(' / ')})`]: same(rows, ['시간 없음', '알림 없음', '반복 없음']),
      '「날짜 삭제」 하나': (await btn(p, '날짜 삭제').count()) === 1,
      '상세에서 연 시트에는 빠른 단추(「다음 월요일」·「오늘 저녁」) 없음': (await btn(p, '다음 월요일').count()) === 0 && (await btn(p, '오늘 저녁').count()) === 0,
    });
    await S.pickDay(p, tomorrow, dayOf(2));   // 고친 뒤 ✕ 로 버린다
    await S.closeSheet(p);
    await sleep(3000);
    const v1 = await byId(a.id);
    need({ [`✕ 뒤 서버 행 그대로(version ${v0.version}→${v1.version})`]: same(v0, v1), '✕ 뒤 화면도 처음 날': (await S.dateLine(p))?.includes(md(tomorrow)) });
    await D.closeDetail(p);
    // 날짜 없는 할 일: 오늘이 선택돼 있고 아무것도 고르지 않은 ✓ 는 오늘 종일
    await D.openDetailByRow(p, b.title, { limit: SYNC_WAIT });
    const line = await S.openSheetFromDetail(p);
    const sel2 = await S.selectedDays(p), del2 = await btn(p, '날짜 삭제').count();
    await shot('a42-plain');
    await S.saveSheet(p);
    const got = (await until(async () => { const r = await byId(b.id); return r.start_local ? r : null; }, SYNC_WAIT, 200)).value;
    need({
      [`날짜 없는 할 일의 줄 「${line}」`]: line === '날짜 및 주의사항', [`선택 = 오늘 (${sel2.join()})`]: same(sel2, [md(dayOf(0))]), '「날짜 삭제」 없음': del2 === 0,
      [`✓ → 오늘 종일 (${got?.start_local}, 종일 ${got?.is_all_day})`]: wall(got?.start_local) === localTs(dayOf(0)) && got.is_all_day === true && got.due_local === null,
      '종일이므로 알림·반복 없음': same(got?.reminders, []) && got.repeat_rule === null,
    });
    await D.closeDetail(p);
    return `탭 둘, 일요일 시작 ${cells.length}칸, 선택 ${sel[0]}, 줄 시간·알림·반복, 「날짜 삭제」 하나, 고친 뒤 ✕ → version ${v1.version} 그대로 / 날짜 없음: 선택 오늘·삭제 없음 → ✓ 오늘 종일`;
  });

  await check('A43', async () => {
    await D.openDetailByRow(p, c.title, { limit: SYNC_WAIT });
    await S.openSheetFromDetail(p);
    const w0 = nextHour();
    await btn(p, '시간 없음').click();
    await btn(p, '확인').waitFor({ timeout: 8000 });
    const w1 = nextHour();
    const digits = await S.buttonNames(p, /^(시|분) \d\d$/);
    const half = (await L.nodes(p)).filter((n) => n.role === 'button' && ['오전', '오후'].includes((n.label || n.all).trim()) && S.isSelected(n)).map((n) => (n.label || n.all).trim());
    await shot('a43-dialog');
    need({ [`처음 값 = 다음 정시 (${digits.join(' ')} ${half.join()}, 기대 ${w0.half} ${w0.digits}:00)`]: [w0, w1].some((w) => same(digits, [`시 ${w.digits}`, '분 00']) && same(half, [w.half])) });
    await pickFourPm();
    const rows = [await S.sheetRow(p, '시간'), await S.sheetRow(p, '알림')];
    await shot('a43-timed');
    need({ [`✓ 전에 시트 줄이 「시간 오후 4:00」·「알림 정각에」 (${rows.join(' / ')})`]: same(rows, ['시간 오후 4:00', '알림 정각에']) });
    await S.saveSheet(p);
    const at = localTs(dayOf(1, 16));
    const r1 = (await until(async () => { const r = await byId(c.id); return r.is_all_day === false ? r : null; }, SYNC_WAIT, 200)).value;
    need({ [`서버 ${r1?.start_local}·종일 ${r1?.is_all_day}`]: wall(r1?.start_local) === at && r1.is_all_day === false, [`5B: 알림이 「정각에」 하나 ${JSON.stringify(r1?.reminders)}`]: same(r1?.reminders, ON_TIME) });
    // 「시간 지우기」 → 종일, 알림도 빈다 (5B A47 ②)
    await S.openSheetFromDetail(p);
    await btn(p, '시간 지우기').click(); await sleep(500);
    const rows2 = [await S.sheetRow(p, '시간'), await S.sheetRow(p, '알림')];
    await S.saveSheet(p);
    const r2 = (await until(async () => { const r = await byId(c.id); return r.is_all_day === true ? r : null; }, SYNC_WAIT, 200)).value;
    need({ [`「시간 지우기」 뒤 시트 줄 (${rows2.join(' / ')})`]: same(rows2, ['시간 없음', '알림 없음']), [`서버 종일·같은 날 (${r2?.start_local})`]: wall(r2?.start_local) === localTs(tomorrow), [`알림 빔 ${JSON.stringify(r2?.reminders)}`]: same(r2?.reminders, []) });
    await D.closeDetail(p);
    return `시각 창 처음 값 ${half[0]} ${digits.join(' ')} → 오후 4:00 → 서버 ${wall(r1.start_local)}·종일 아님·알림 ${JSON.stringify(r1.reminders)} → 「시간 지우기」 → 종일·알림 []`;
  });

  await check('A23', async () => {
    // spec §5.6: 「다음 월요일」 = 오늘 + 7일이 속한 주의 월요일. 주 시작은 일요일(설정 화면이 없어 기본값, 00 §10) → 오늘이 일요일이면 8일 뒤다.
    const plus7 = dayOf(7);
    const monday = dayOf(7 - plus7.getDay() + 1);
    const out = [];
    const add = async (name, inSheet) => {
      const title = `${PRE}${name}-${stamp}`;
      if (!(await SEL.quickAdd(p).count())) { await SEL.quickAddOpen(p).click(); await SEL.quickAdd(p).waitFor(); await sleep(500); }
      await L.typeIntoAny(p, SEL.newItemInput(p), title);
      await S.openSheetFromQuickAdd(p);
      const counts = await quickCount();
      need({ [`${name}: 빠른 단추 넷이 하나씩 (${QUICK.map((q, i) => `${q} ${counts[i]}`).join(', ')})`]: counts.every((x) => x === 1) });
      if (name === 'q0') await shot('a23-sheet');
      await inSheet();
      await S.saveSheet(p);
      await SEL.addButton(p).click();
      const r = await until(async () => byTitle(title), SYNC_WAIT, 200);
      if (!r.ok) throw new Error(`${name}: 새 할 일이 서버에 없음`);
      return r.value;
    };
    const wants = [['오늘', localTs(dayOf(0)), true, []], ['내일', localTs(tomorrow), true, []], ['다음 월요일', localTs(monday), true, []], ['오늘 저녁', localTs(dayOf(0, 17)), false, ON_TIME]];
    for (const [i, [name, start, all, rem]] of wants.entries()) {
      const r = await add(`q${i}`, async () => { await btn(p, name).click(); await sleep(500); });
      need({ [`「${name}」 → ${start}·종일 ${all}·알림 ${JSON.stringify(rem)} (서버 ${r.start_local}·${r.is_all_day}·${JSON.stringify(r.reminders)})`]: wall(r.start_local) === start && r.is_all_day === all && same(r.reminders, rem) && r.due_local === null && r.repeat_rule === null });
      out.push(`${name} ${wall(r.start_local)}`);
    }
    // 시각과 반복(「매주」)도 정한다
    const code = ['SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA'][tomorrow.getDay()];
    const r = await add('qrep', async () => {
      await btn(p, '내일').click(); await sleep(500);
      await btn(p, await S.sheetRow(p, '시간')).click();
      await btn(p, '확인').waitFor({ timeout: 8000 });
      await pickFourPm();
      await S.pickRepeat(p, new RegExp(`^매주 \\(${WEEK[tomorrow.getDay()]}\\)$`));
      await shot('a23-repeat');
    });
    const rule = String(r.repeat_rule ?? '').replace(/^RRULE:/, '').split(';').filter((x) => x !== 'INTERVAL=1').sort().join(';');
    need({
      [`내일 오후 4:00 (${r.start_local})`]: wall(r.start_local) === localTs(dayOf(1, 16)) && r.is_all_day === false,
      [`매주 ${code} 규칙·기준 preset (${r.repeat_rule}·${r.repeat_basis})`]: rule === `BYDAY=${code};FREQ=WEEKLY` && r.repeat_basis === 'preset',
      [`next_occurrence_at 있음 (${r.next_occurrence_at})`]: !Number.isNaN(Date.parse(r.next_occurrence_at ?? '')),
      [`알림 「정각에」 하나 ${JSON.stringify(r.reminders)}`]: same(r.reminders, ON_TIME),
    });
    return `${out.join(', ')}(알림 「정각에」 하나, 나머지는 없음); 내일 오후 4:00 + 매주 → ${r.repeat_rule}·preset·next ${r.next_occurrence_at}`;
  });
} catch (e) {
  say(false, 'A0', `준비 실패: ${first(e)} → ${await shot('fail-setup')}`);
} finally {
  await browser.close();
  try { console.log(`INFO A42 정리한 검사 할 일 ${await purgeMine()}개`); } catch (e) { say(false, 'CLEAN', `검사 할 일을 지우지 못함: ${first(e)}`); }
}
writeFileSync(join(ART, 'sprint-5A-sheet-pageerrors.log'), pageErrors.join('\n\n') + '\n');
say(!pageErrors.length, 'PE', `페이지 예외 ${pageErrors.length}건 (artifacts/sprint-5A-sheet-pageerrors.log)`);
process.exit(failed ? 1 : 0);
