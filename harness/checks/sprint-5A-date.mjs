// 스프린트 5A 정식 판정 (평가자 작성, 계약 sprint-5A.md 5장 + 「평가자 2회차」 보충 + 2026-12-25·26 사람 결정 + 5B 의 알림 줄).
// 날짜·지속 시간·완료 막기·Pro 스위치: A2(웹) A3 A4 A5 A6 A7 A9 A11(웹) A19 보충바 A21 A40 A41 A44 A48 A49.
// 새 계정 1개를 만들어 설정·요금제까지 바꾸므로 SPRINT5A_FULL=1 일 때만 돈다. SPRINT5A_CHECKS=A2,A3 처럼 고를 수 있다.
// 기대 시간대·날짜는 Intl 로 따로 셈한다. 앱 코드를 쓰지 않는다. APP_URL 로 다른 포트를 볼 수 있다.
import { chromium } from 'playwright';
import * as S from './sprint-5A-lib.mjs';
import { openFlutter } from './flutter-page.mjs';

if (process.env.SPRINT5A_FULL !== '1') { console.log('SKIP 5A-date 새 계정을 만드는 검사라 SPRINT5A_FULL=1 일 때만 돈다'); process.exit(0); }
const { L, D, need, wall, same } = S;
const { btn, sleep, until, md, dayOf, localTs } = L;
L.guardOrExit();
const E = L.loadEnv();
const ONLY = process.env.SPRINT5A_CHECKS?.split(',');
const K = await S.makeKit(E, { pre: 's5ad-' });
const { R, T, mk, row, after, still } = K;
const TZ = Intl.DateTimeFormat().resolvedOptions().timeZone;
const br = await chromium.launch();
const dateIn = (tz, add = 0) => { const [y, m, d] = new Intl.DateTimeFormat('en-CA', { timeZone: tz }).format(new Date()).split('-').map(Number); return new Date(Date.UTC(y, m - 1, d + add)).toISOString().slice(0, 10); };
const t0 = (d) => `${d}T00:00:00`;
const DAY = { is_all_day: true, time_zone: TZ };
const TIMED = { is_all_day: false, time_zone: TZ };
const NOTICE = '반복 할 일은 아직 완료할 수 없습니다.';
let p, ctx;
({ p, ctx } = await S.openPage(br, K.acct, { pageErrors: K.st.pageErrors, tag: 'main' }));
await L.openMenuRow(p, '기본함');
const check = (id, fn) => K.check(id, () => p, ONLY, fn);
const pop = (t) => S.openPopup(p, t.title);
const tap = async (t, name) => { await pop(t); await btn(p, name).click(); };
const shotTo = (n) => p.screenshot({ path: `${L.ART}/sprint-5A-${n}.png` });

await check('A2', async () => {
  const out = [];
  const nyT = dateIn('America/New_York', 1), seT = dateIn('Asia/Seoul', 1);
  need({ [`뉴욕과 서울의 내일이 다른 시각에 돌려야 함(${nyT}/${seT}, 14시 KST 전)`]: nyT !== seT });
  const a = await mk('ny'), b = await mk('keep', { start_local: '2027-03-01T00:00:00', is_all_day: true, time_zone: 'Asia/Seoul' }), c = await mk('se');
  for (const [tz, list] of [['America/New_York', [[a, 'America/New_York', nyT], [b, 'Asia/Seoul', null]]], ['Asia/Seoul', [[c, 'Asia/Seoul', seT]]]]) {
    const o = await S.openPage(br, K.acct, { pageErrors: K.st.pageErrors, tag: tz, tz });
    try {
      need({ [`브라우저 시간대가 ${tz}`]: (await o.p.evaluate(() => Intl.DateTimeFormat().resolvedOptions().timeZone)) === tz });
      await L.openMenuRow(o.p, '기본함');
      for (const [t, wantTz, wantDay] of list) {
        await S.openPopup(o.p, t.title); await btn(o.p, '내일').click();
        const r = await after(t.id, t.version);
        out.push(`${tz} 브라우저 → ${r.time_zone} ${wall(r.start_local)}`);
        need({ [`time_zone ${r.time_zone} = ${wantTz}`]: r.time_zone === wantTz, [`날짜 ${wall(r.start_local)}`]: wantDay ? wall(r.start_local) === t0(wantDay) : [nyT, seT].map(t0).includes(wall(r.start_local)), 종일: r.is_all_day });
      }
    } finally { await o.ctx.close(); }
  }
  return out.join(' / ');
});

await check('A3', async () => {
  const a = await mk('dated', { start_local: '2027-03-01T00:00:00', ...DAY }), b = await mk('none');
  const want = ['오늘', '내일', '다음 월요일', '날짜 선택', '반복 건너뛰기', '삭제', '고급 모드로 전환하기'];
  const out = [];
  for (const [t, off] of [[a, ['반복 건너뛰기']], [b, ['반복 건너뛰기', '삭제']]]) {
    await pop(t);
    const cells = await S.popupCells(p);
    await shotTo(`A3-${off.length}`);
    need({ [`칸 ${cells.map((c) => c.name)}`]: same(cells.map((c) => c.name).sort(), [...want].sort()) && cells.at(-1).name === '고급 모드로 전환하기',
      [`흐린 칸 ${cells.filter((c) => c.off).map((c) => c.name)}`]: same(cells.filter((c) => c.off).map((c) => c.name).sort(), [...off].sort()),
      '길게 누르십시오 글 없음': !(await S.seen(p, '길게 누르', 300)) });
    for (const n of off) { await S.rawClick(p, n); if (!(await S.popupOpen(p))) await pop(t); }
    need({ '흐린 칸을 눌러도 version 그대로': await still(t.id, t.version, 1500) });
    await S.closePopup(p);
    out.push(`${t === a ? '날짜 있음' : '날짜 없음'}: 흐림 ${off.join('·')}`);
  }
  return `6칸 + 전환 단추, ${out.join(' / ')}, 눌러도 서버 불변`;
});

await check('A4', async () => {
  const t = await mk('sig');
  const o = await S.openPage(br, K.acct, { pageErrors: K.st.pageErrors, tag: '2' });
  try {
    await L.openMenuRow(o.p, '기본함'); await D.openDetailByRow(o.p, t.title, { limit: L.SYNC_WAIT });
    const before = await S.dateLine(o.p);
    await pop(t); const s0 = Date.now(); await btn(p, '내일').click();
    const closed = await until(async () => !(await S.popupOpen(p)), 3000, 50);
    const got = await until(async () => { const x = await S.dateLine(o.p); return x !== before ? x : null; }, 15000, 50);
    const ms = Date.now() - s0, limit = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000);
    const r = await row(t.id);
    need({ '창이 닫힘': closed.ok, [`서버 ${wall(r.start_local)} ${r.is_all_day} ${r.due_local} ${r.time_zone}`]: wall(r.start_local) === localTs(dayOf(1)) && r.is_all_day && r.due_local === null && r.time_zone === TZ,
      [`다른 브라우저 ${ms}ms ≤ ${limit}ms 「${got.value}」`]: got.ok && ms <= limit && /내일/.test(got.value) });
    return `내일 종일·마감 없음·${r.time_zone}, 다른 브라우저 상세 「${before}」→「${got.value}」 ${ms}ms`;
  } finally { await o.ctx.close(); }
});

await check('A5', async () => {
  const today = new Date().getDay();
  if (today === 0) throw new Error('일요일에는 다음 월요일의 기대가 주 시작에 따라 달라 이 검사를 쓰지 않음(확인 불가)');
  const mon = dayOf(((8 - today) % 7) || 7);
  const a = await mk('t911', { start_local: localTs(dayOf(0, 9)), due_local: localTs(dayOf(0, 11)), ...TIMED });
  const b = await mk('d2', { start_local: '2027-03-01T00:00:00', due_local: '2027-03-03T00:00:00', ...DAY });
  await tap(a, '다음 월요일'); const ra = await after(a.id, a.version);
  await tap(b, '내일'); const rb = await after(b.id, b.version);
  const at = (d, h) => { const x = new Date(d); x.setHours(h); return localTs(x); };
  need({ [`09~11 → ${wall(ra.start_local)}~${wall(ra.due_local)}`]: wall(ra.start_local) === at(mon, 9) && wall(ra.due_local) === at(mon, 11) && ra.is_all_day === false,
    [`종일 2일 → ${wall(rb.start_local)}~${wall(rb.due_local)}`]: wall(rb.start_local) === localTs(dayOf(1)) && wall(rb.due_local) === localTs(dayOf(3)) && rb.is_all_day });
  return `${wall(ra.start_local)}~${wall(ra.due_local)} / ${wall(rb.start_local)}~${wall(rb.due_local)} 종일`;
});

const ADV = ['시각 없음', '09:00', '13:00', '17:00', '+10분', '+60분', '+180분', '+1440분', '−10분', '−60분', '−180분', '−1440분'];
const mode = async () => (await K.setting()).quickDate?.mode ?? null;
await check('A6', async () => {
  const t = await mk('mode', { start_local: '2027-03-01T00:00:00', ...DAY });
  await pop(t); await btn(p, '고급 모드로 전환하기').click(); await sleep(700);
  const names = (await S.popupCells(p)).map((c) => c.name);
  need({ '팝업이 닫히지 않음': await S.popupOpen(p), [`12칸 ${names}`]: same([...names].sort(), [...ADV, '기본 모드로 전환하기'].sort()) });
  const m1 = await until(async () => (await mode()) === 'advanced', L.SYNC_WAIT);
  // 길게 누르기(흐린 칸)와 오른쪽 클릭
  const c = await S.nodeOf(p, '+10분'); await p.mouse.move(c.x + c.w / 2, c.y + c.h / 2); await p.mouse.down(); await sleep(1300); await p.mouse.up(); await sleep(500);
  const l1 = (await S.popupCells(p)).map((x) => x.name);
  const d = await S.nodeOf(p, '09:00'); await p.mouse.click(d.x + d.w / 2, d.y + d.h / 2, { button: 'right' }); await sleep(700);
  const l2 = (await S.popupCells(p)).map((x) => x.name);
  need({ '서버 mode=advanced': m1.ok, '길게 눌러도 다른 화면 없음': same(l1, names), '오른쪽 클릭에도 다른 화면 없음': same(l2, names), '값 불변': await still(t.id, t.version, 1200) });
  await S.closePopup(p);
  await L.openLoggedIn(p, openFlutter); await sleep(1500); await L.openMenuRow(p, '기본함');
  await pop(t);
  const n3 = (await S.popupCells(p)).map((x) => x.name);
  need({ '새로고침 뒤 12칸': same(n3, names) });
  await btn(p, '기본 모드로 전환하기').click(); await sleep(700);
  const n4 = (await S.popupCells(p)).length;
  const m2 = await until(async () => (await mode()) === 'basic', L.SYNC_WAIT);
  need({ [`기본 6칸+단추 (${n4})`]: n4 === 7 && (await S.popupOpen(p)), '서버 mode=basic': m2.ok });
  await S.closePopup(p);
  return 'advanced 12칸(닫히지 않음, 새로고침 뒤에도) → basic 6칸, 길게 누르기·오른쪽 클릭에 다른 화면 없음';
});

await check('A7', async () => {
  const at = (hh, extra = {}) => ({ start_local: `2027-03-01T${hh}:00`, ...TIMED, ...extra });
  const a = await mk('p60', at('09:00', { due_local: '2027-03-01T11:00:00' })), b = await mk('m10', at('09:00')), c = await mk('pm', at('09:00')), d = await mk('nt', at('09:00')), n = await mk('none'), al = await mk('all', { start_local: '2027-03-01T00:00:00', ...DAY }), e = await mk('pm2', at('09:00')), g = await mk('none9');
  await pop(a); if (await btn(p, '고급 모드로 전환하기').count()) { await btn(p, '고급 모드로 전환하기').click(); await sleep(600); }
  await btn(p, '+60분').click(); const ra = await after(a.id, a.version);
  await tap(b, '−10분'); const rb = await after(b.id, b.version);
  await tap(c, '13:00'); const rc = await after(c.id, c.version);
  await tap(d, '시각 없음'); const rd = await after(d.id, d.version);
  const w = (r) => `${wall(r.start_local).slice(5, 16)}`;
  need({ [`+60 ${w(ra)}`]: wall(ra.start_local) === '2027-03-01T10:00:00' && wall(ra.due_local) === '2027-03-01T12:00:00', [`−10 ${w(rb)}`]: wall(rb.start_local) === '2027-03-01T08:50:00', [`13:00 ${w(rc)}`]: wall(rc.start_local) === '2027-03-01T13:00:00' && !rc.is_all_day, [`시각 없음 ${w(rd)}`]: wall(rd.start_local) === '2027-03-01T00:00:00' && rd.is_all_day });
  for (const t of [n, al]) {
    await pop(t);
    const cells = await S.popupCells(p);
    const off = cells.filter((x) => x.off).map((x) => x.name);
    need({ [`흐린 칸 ${off}`]: same([...off].sort(), ADV.slice(4).sort()) });
    for (const x of ADV.slice(4)) { await S.rawClick(p, x); if (!(await S.popupOpen(p))) throw new Error(`흐린 「${x}」 을 누르니 팝업이 닫힘`); }
    need({ '±분을 눌러도 불변': await still(t.id, t.version, 1200) });
    await S.closePopup(p);
  }
  await tap(g, '시각 없음'); const rg = await after(g.id, g.version); await tap(n, '09:00'); const rn = await after(n.id, n.version);
  need({ [`날짜 없음+시각 없음 ${wall(rg.start_local)}`]: wall(rg.start_local) === localTs(dayOf(0)) && rg.is_all_day, [`날짜 없음+09:00 ${wall(rn.start_local)}`]: wall(rn.start_local) === localTs(dayOf(0, 9)) && !rn.is_all_day });
  await K.patchSetting((x) => ({ ...x, smartTimes: { ...(x.smartTimes ?? {}), afternoon: '14:30' } }));
  await pop(e); const cell = (await S.popupCells(p)).map((x) => x.name)[2];
  await btn(p, '14:30').click(); const re = await after(e.id, e.version);
  await K.patchSetting((x) => { delete x.smartTimes; x.quickDate = { ...(x.quickDate ?? {}), mode: 'basic' }; return x; });
  need({ [`REST 14:30 → 셋째 칸 「${cell}」 ${w(re)}`]: wall(re.start_local) === '2027-03-01T14:30:00' && cell === '14:30' });
  return `+60→${w(ra)}(길이 유지), −10→${w(rb)}, 13:00→${w(rc)}, 시각 없음→종일, 14:30 설정→${w(re)}, 날짜 없음·종일에서 ±분 8칸 흐림·불변`;
});

const RPT = { repeat_rule: 'RRULE:FREQ=DAILY;INTERVAL=1', repeat_basis: 'preset', repeat_first_date: '2027-03-01', ex_dates: ['2027-03-05'], next_occurrence_at: '2027-03-01T15:00:00Z', reminders: ['TRIGGER:PT0S'] };
await check('A9', async () => {
  const a = await mk('dated', { start_local: '2027-03-01T00:00:00', ...DAY }), n = await mk('none'), x = await mk('del1', { start_local: '2027-03-01T09:00:00', due_local: '2027-03-01T11:00:00', ...TIMED, ...RPT }), y = await mk('del2', { start_local: '2027-03-01T09:00:00', ...TIMED, ...RPT }), z = await mk('rep');
  await tap(a, '날짜 선택'); await sleep(900); const s1 = await S.selectedDays(p); await S.closeSheet(p);
  await tap(n, '날짜 선택'); await sleep(900); const s2 = await S.selectedDays(p); await S.closeSheet(p);
  need({ [`날짜 있음 선택 ${s1}`]: same(s1, ['3월 1일']), [`날짜 없음 선택 ${s2}`]: same(s2, [md(dayOf(0))]), '열고 닫아도 불변': (await row(a.id)).version === a.version && (await row(n.id)).version === n.version });
  await tap(x, '삭제'); const rx = await after(x.id, x.version);
  await tap(y, '날짜 선택'); await sleep(900); await btn(p, '날짜 삭제').click(); const ry = await after(y.id, y.version);
  for (const [k, r] of [['팝업 삭제', rx], ['날짜 삭제', ry]]) need({ [`${k} ${JSON.stringify(S.pick(r, ['start_local', 'due_local', 'repeat_rule', 'next_occurrence_at', 'reminders', 'ex_dates']))}`]: ['start_local', 'due_local', 'repeat_rule', 'next_occurrence_at'].every((c) => r[c] === null) && !r.reminders.length && !r.ex_dates.length });
  if (await S.sheetOpen(p)) await S.closeSheet(p);
  await tap(z, '날짜 선택'); await sleep(900); await S.pickRepeat(p, /^매일$/); await S.saveSheet(p); const rz = await after(z.id, z.version);
  need({ [`매일 → ${wall(rz.start_local)} ${rz.repeat_rule}`]: wall(rz.start_local) === localTs(dayOf(0)) && rz.is_all_day && /FREQ=DAILY/.test(rz.repeat_rule) });
  return `선택 ${s1}·${s2}, 삭제 두 길 모두 6열 빔, 날짜 없음+매일 → ${wall(rz.start_local)} 종일 ${rz.repeat_rule}`;
});

await check('A11', async () => {
  const t = await mk('w'), o = await mk('other'), s = await mk('sheet', { start_local: '2027-03-10T00:00:00', ...DAY });
  await pop(t);
  for (const w of [1000, 700, 420, 1280]) { await p.setViewportSize({ width: w, height: 900 }); await sleep(900); if (w === 420) await shotTo('A11-popup-420'); need({ [`폭 ${w} 에서 팝업이 열려 있음`]: await S.popupOpen(p) }); }
  await p.setViewportSize({ width: 420, height: 900 }); await sleep(900);
  await btn(p, '내일').click(); const r = await after(t.id, t.version);
  await p.setViewportSize({ width: 1280, height: 900 }); await sleep(1000);
  need({ '연 할 일만 바뀜': wall(r.start_local) === localTs(dayOf(1)) && (await row(o.id)).version === o.version });
  for (const from of ['팝업', '상세']) {
    if (from === '팝업') { await tap(s, '날짜 선택'); await sleep(900); } else { await D.openDetailByRow(p, s.title); await S.openSheetFromDetail(p); }
    await btn(p, '3월 18일').click(); await sleep(400);
    for (const w of [1000, 700, 420, 1280]) { await p.setViewportSize({ width: w, height: 900 }); await sleep(900); if (w === 420) await shotTo(`A11-sheet-420-${from === '팝업' ? 'p' : 'd'}`); need({ [`${from}: 폭 ${w} 에서 시트가 열린 채 고른 18일 (${await S.selectedDays(p)})`]: (await S.sheetOpen(p)) && same(await S.selectedDays(p), ['3월 18일']) }); }
    await S.closeSheet(p);
    if (from === '팝업') { await tap(s, '날짜 선택'); await sleep(900); } else await S.openSheetFromDetail(p);
    const back = await S.selectedDays(p);
    need({ [`${from}: 다시 열면 저장된 10일 (${back})`]: same(back, ['3월 10일']), '불변': (await row(s.id)).version === s.version });
    await S.closeSheet(p);
    if (from === '상세') await D.closeDetail(p);
  }
  return '팝업·시트(팝업/상세 두 길) 모두 폭 1000·700·420·1280 에서 열린 채·고른 값 유지, 다시 열면 저장된 값, 연 할 일만 저장 (체크리스트 항목·묶음 대상의 단위 시험은 이 검사 밖)';
});

await check('A19', async () => {
  const wk = { start_local: '2027-03-10T00:00:00', ...DAY, repeat_rule: 'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=WE', repeat_first_date: '2027-03-10', next_occurrence_at: '2027-03-09T15:00:00Z' };
  const a = await mk('pre', { ...wk, due_local: '2027-03-12T00:00:00', repeat_basis: 'preset', ex_dates: ['2027-03-17'] }), b = await mk('due', { ...wk, repeat_basis: 'due' }), c = await mk('same', { ...wk, repeat_basis: 'preset' });
  await until(async () => (await D.rowLocator(p, c.title).count()) > 0, L.SYNC_WAIT);
  const n0 = await K.count(); const out = [];
  for (const t of [a, b]) {
    await tap(t, '날짜 선택'); await sleep(900); await btn(p, /^3월 12일/).click().catch(() => S.dayButton(p, new Date(2027, 2, 12)).click()); await sleep(400); await btn(p, '저장').click(); await sleep(900);
    const left = (await L.nodes(p)).some((n) => /^(Dismiss|Scrim|취소)$/.test(S.label(n)));
    const r = await after(t.id, t.version);
    need({ '대화상자 없음': !left, [`3/12 (${wall(r.start_local)})`]: wall(r.start_local) === '2027-03-12T00:00:00', '제외 날짜 빔': !r.ex_dates.length });
    out.push(`${t === a ? 'preset' : 'due'} ${r.repeat_rule}`);
    if (t === a) need({ [`BYDAY=FR ${r.repeat_rule}`]: /BYDAY=FR\b/.test(r.repeat_rule), [`마감 ${wall(r.due_local)}`]: wall(r.due_local) === '2027-03-14T00:00:00' });
    else need({ [`due 규칙 그대로 ${r.repeat_rule}`]: r.repeat_rule === wk.repeat_rule });
  }
  await tap(c, '날짜 선택'); await sleep(900); await S.saveSheet(p);
  need({ '같은 결과면 version 그대로': await still(c.id, c.version), '새 행 0': (await K.count()) === n0 });
  return `${out.join(' / ')}, ex_dates 빔, 마감 +2일 유지, 같은 값 저장은 version 불변, 행 수 ${n0} 그대로`;
});

await check('A3바', async () => {
  const out = [];
  const lst = await R.ins(T, 'lists', { name: 'S5A 보관', sort_order: 9 });
  const a = await mk('arc', { list_id: lst.id, start_local: '2027-03-01T00:00:00', ...DAY }), b = await mk('trash', { start_local: '2027-03-01T00:00:00', ...DAY });
  await SELrow('S5A 보관'); await L.openMenuRow(p, 'S5A 보관'); await D.openDetailByRow(p, a.title, { limit: L.SYNC_WAIT });
  await R.patch(T, 'lists', `id=eq.${lst.id}`, { is_closed: true });
  await until(async () => (await L.SEL.row(p, 'S5A 보관').count()) === 0, L.SYNC_WAIT); await sleep(1200);
  await btn(p, await S.dateLine(p)).click();
  const m1 = await S.seen(p, '보관된 목록의 작업은 편집할 수 없습니다.'); need({ '보관: 안내': m1, '보관: 시트 안 열림': !(await S.sheetOpen(p)) });
  await D.closeDetail(p).catch(() => {}); await L.openMenuRow(p, '기본함');
  await D.openDetailByRow(p, b.title); const v = (await R.patch(T, 'tasks', `id=eq.${b.id}`, { deleted_at: new Date().toISOString() }))[0].version;
  await sleep(6000);
  if ((await D.detailOpenCount(p)) === 0) throw new Error('휴지통으로 옮기니 상세가 닫힘(안내를 볼 수 없음)');
  await btn(p, await S.dateLine(p)).click();
  need({ '휴지통: 안내': await S.seen(p, '휴지통의 작업은 편집할 수 없습니다.'), '휴지통: 시트 안 열림': !(await S.sheetOpen(p)), 불변: (await still(b.id, v, 1000)) && (await row(a.id)).version === a.version });
  await D.closeDetail(p).catch(() => {}); await R.patch(T, 'lists', `id=eq.${lst.id}`, { is_closed: false }); await L.openMenuRow(p, '기본함');
  return '상세 날짜 줄: 보관 목록·휴지통 모두 편집 거절 안내, 시트 안 열림, version 불변';
});
async function SELrow(n) { const r = await until(async () => (await L.SEL.row(p, n).count()) > 0, L.SYNC_WAIT); if (!r.ok) throw new Error(`메뉴 ${n} 없음`); }

const REP = { start_local: '2027-03-01T00:00:00', ...DAY, repeat_rule: 'RRULE:FREQ=DAILY;INTERVAL=1', repeat_basis: 'preset', repeat_first_date: '2027-03-01', next_occurrence_at: '2027-02-28T15:00:00Z' };
const box = (t) => p.getByRole('checkbox', { name: `${t.title} 완료`, exact: true });
await check('A21', async () => {
  const par = await mk('par'), r1 = await mk('row', REP), sub = await mk('sub', { ...REP, parent_id: par.id }), nor = await mk('nor'), done = await mk('done', { ...REP, status: 'completed', completed_at: new Date().toISOString() });
  await box(r1).waitFor({ timeout: L.SYNC_WAIT }); await box(sub).first().waitFor({ timeout: 10000 }).catch(() => {});
  const n0 = await K.count(); const out = [];
  for (const [k, t] of [['목록', r1], ['하위 줄', sub]]) {
    if (!(await box(t).count())) throw new Error(`${k}: 체크 상자가 목록에 없음`);
    await box(t).first().click(); need({ [`${k}: 안내`]: await S.seen(p, NOTICE) }); out.push(k); await sleep(4500);
  }
  for (const t of [r1, sub]) {
    await D.openDetailByRow(p, t.title);
    const inner = p.locator('flt-semantics[aria-label="할 일 상세"]').getByRole('checkbox');
    await inner.first().click(); need({ '상세: 안내': await S.seen(p, NOTICE) }); await sleep(3500);
    await D.closeDetail(p);
  }
  out.push('상세');
  need({ 'version·상태 그대로, 새 행 0': (await row(r1.id)).version === r1.version && (await row(sub.id)).version === sub.version && (await K.count()) === n0 });
  await box(nor).click(); const bad = await S.seen(p, NOTICE, 1500); const rn = await after(nor.id, nor.version);
  need({ '보통 할 일은 안내 없이 완료': !bad && rn.status === 'completed' });
  const undo = p.getByRole('checkbox', { name: `${done.title} 완료 해제`, exact: true });
  for (let k = 0; k < 2 && !(await undo.count()); k++) { const h = (await S.buttonNames(p, /^완료됨/))[0]; if (h) { await S.rawClick(p, h); await sleep(900); } }
  await undo.first().click({ timeout: 8000 }); const rd = await after(done.id, done.version);
  need({ [`완료된 반복 할 일의 해제 ${rd.status}`]: rd.status === 'open' });
  return `${out.join('·')}에서 안내, 서버 불변·새 행 0, 보통 할 일은 안내 없음, 완료된 반복 할 일은 해제됨`;
});

await check('A40', async () => {
  const par = await mk('p40'), rc = await mk('r40', { ...REP, parent_id: par.id }), g = await mk('g40', { parent_id: rc.id }), n = await mk('n40', { parent_id: par.id });
  const calls = []; const f = (q) => { if (/rpc\/set_task_status/.test(q.url())) calls.push(q.postDataJSON()); }; p.on('request', f);
  await box(rc).first().waitFor({ timeout: L.SYNC_WAIT }); await sleep(800);
  await box(par).click(); const rp = await after(par.id, par.version); p.off('request', f);
  const [a, b, c] = [await row(rc.id), await row(g.id), await row(n.id)];
  const ids = calls.flatMap((x) => x.p_completed_child_ids ?? []);
  need({ 부모: rp.status === 'completed', '반복 하위·그 아래 그대로': a.status === 'open' && a.version === rc.version && b.status === 'open' && b.version === g.version, '보통 하위는 닫힘': c.status === 'completed', [`요청의 자손 ${ids.length}개에 반복 없음`]: calls.length > 0 && ids.includes(n.id) && !ids.includes(rc.id) && !ids.includes(g.id) });
  await sleep(6000);
  const cb = (await L.nodes(p)).find((x) => x.role === 'checkbox' && S.label(x) === `${rc.title} 완료`);
  need({ '목록에 보통 미완료 줄로 남음': cb && cb.checked === 'false' }); await shotTo('A40');
  return `p_completed_child_ids 에 보통 하위만(${ids.length}), 반복 하위와 그 아래 open·version 그대로, 목록에 미완료 줄로 보임`;
});

await check('A41', async () => {
  const t = await mk('chk', { ...REP, kind: 'checklist' });
  const it = await R.ins(T, 'checklist_items', [{ task_id: t.id, title: 'c1', sort_order: 1, is_checked: true }, { task_id: t.id, title: 'c2', sort_order: 2, is_checked: false }]);
  await sleep(2500); const v = (await row(t.id));
  await D.openDetailByRow(p, t.title, { limit: L.SYNC_WAIT });
  await btn(p, 'c2 체크').or(p.getByRole('checkbox', { name: 'c2 체크', exact: true })).first().click();
  const n = await S.seen(p, NOTICE);
  const ok = await until(async () => (await R.rest(T, `checklist_items?select=is_checked&id=eq.${it[1].id}`)).json[0].is_checked, L.SYNC_WAIT);
  await sleep(1500); const r = await row(t.id); await D.closeDetail(p);
  need({ 안내: n, '항목 저장': ok.ok, [`할 일 ${r.status}`]: r.status === 'open' && wall(r.start_local) === wall(v.start_local) });
  return `항목 is_checked=true 저장, 할 일 open 그대로, 안내 보임`;
});

const pro = () => S.nodeOf(p, 'Pro 사용', ['switch']);
const plan = async () => (await R.rest(T, 'entitlements?select=plan')).json[0].plan;
await check('A49', async () => {
  const t = await mk('lock', { start_local: '2027-03-01T00:00:00', ...DAY });
  need({ '무료 계정': (await plan()) === 'free' });
  await tap(t, '날짜 선택'); await sleep(900); await btn(p, '지속 시간').click(); await sleep(700);
  const st = await S.nodeOf(p, '시작 날짜 2027년 3월 1일 (월)'), sw = await S.nodeOf(p, '하루 종일', ['switch']);
  need({ '값 흐림': S.isOff(st), '스위치 흐림': S.isOff(sw), '안내 글': await S.seen(p, 'Pro 기능입니다. 설정의 「Pro 사용」을 켜면 쓸 수 있습니다.', 500), '설정 열기': (await btn(p, '설정 열기').count()) === 1 });
  await shotTo('A49-locked');
  await S.rawClick(p, '시작 날짜 2027년 3월 1일 (월)'); await S.rawClick(p, '하루 종일');
  need({ '눌러도 그대로': (await S.nodeOf(p, '하루 종일', ['switch'])).checked === sw.checked && (await still(t.id, t.version, 1000)) });
  await btn(p, '설정 열기').click(); await sleep(1200); need({ '설정에 스위치': !!(await pro()), 설명: await S.seen(p, '시험용 전환입니다. 실제 결제는 일어나지 않습니다.', 500) });
  await S.rawClick(p, 'Pro 사용'); const on = await until(async () => (await plan()) === 'pro', 8000);
  await btn(p, '뒤로').click(); await sleep(1200);
  need({ '서버 plan=pro': on.ok, '시트가 열린 채': await S.sheetOpen(p), '잠금 풀림': !S.isOff(await S.nodeOf(p, '시작 날짜 2027년 3월 1일 (월)')) && !(await btn(p, '설정 열기').count()) });
  await S.closeSheet(p);
  return '무료: 값·스위치 흐림·불변·안내·「설정 열기」 → Pro 켜고 돌아오니 시트가 열린 채 풀림';
});

const setTime = async (which, hhmm, half) => {
  await btn(p, (await S.buttonNames(p, new RegExp(`^${which} `)))[0]).click(); await sleep(700);
  if (await btn(p, '휠로 입력').count()) { await btn(p, '휠로 입력').click(); await sleep(400); }
  await S.setWheel(p, '오전 오후', half);
  const [h, m] = hhmm.split(':'); await S.setWheel(p, '시', h); await S.setWheel(p, '분', m); await btn(p, '확인').click(); await sleep(600);
};
const setDay = async (which, day) => { await btn(p, (await S.buttonNames(p, new RegExp(`^${which} 날짜 `)))[0]).click(); await sleep(500); await S.dayButton(p, day).last().click(); await sleep(600); };
await check('A44', async () => {
  if ((await plan()) !== 'pro') { await R.rpc(T, 'set_plan', { p_new_plan: 'pro' }); await sleep(3500); }
  const a = await mk('d1', { start_local: '2027-03-08T00:00:00', ...DAY });
  const dur = async () => { await tap(a, '날짜 선택'); await sleep(900); await btn(p, '지속 시간').click(); await sleep(600); };
  const sw = () => S.nodeOf(p, '하루 종일', ['switch']);
  await dur(); if ((await sw()).checked === 'true') await S.rawClick(p, '하루 종일');
  await setTime('시작 시간', '09:00', '오전'); await setTime('끝 시간', '11:00', '오전'); await shotTo('A44-1'); await S.saveSheet(p);
  const r1 = await after(a.id, a.version);
  need({ [`① ${wall(r1.start_local)}~${wall(r1.due_local)} ${r1.is_all_day} ${r1.reminders}`]: wall(r1.start_local) === '2027-03-08T09:00:00' && wall(r1.due_local) === '2027-03-08T11:00:00' && r1.is_all_day === false && same(r1.reminders, ['TRIGGER:PT0S']) });
  // 끝 < 시작
  await dur(); await setTime('끝 시간', '08:00', '오전'); const save = await S.nodeOf(p, '저장'); await shotTo('A44-bad');
  need({ '끝이 이르면 글': await S.seen(p, '끝이 시작보다 빠릅니다.', 800), '저장 흐림': S.isOff(save) }); await S.rawClick(p, '저장');
  need({ '눌러도 불변': await still(a.id, r1.version, 1500), '시트 그대로': await S.sheetOpen(p) }); await S.closeSheet(p);
  await dur(); await S.rawClick(p, '하루 종일'); await S.saveSheet(p); const r2 = await after(a.id, r1.version);
  need({ [`② ${wall(r2.start_local)}~${r2.due_local} ${r2.is_all_day}`]: wall(r2.start_local) === '2027-03-08T00:00:00' && r2.due_local === null && r2.is_all_day });
  await dur(); await setDay('끝', new Date(2027, 2, 10)); await S.saveSheet(p); const r3 = await after(a.id, r2.version);
  await dur(); const names = await S.buttonNames(p, /^(시작|끝) 날짜 /); await shotTo('A44-3'); await S.closeSheet(p);
  need({ [`③ ${wall(r3.start_local)}~${wall(r3.due_local)}`]: wall(r3.start_local) === '2027-03-08T00:00:00' && wall(r3.due_local) === '2027-03-11T00:00:00' && r3.is_all_day, [`다시 열면 ${names}`]: /3월 8일/.test(names[0]) && /3월 10일/.test(names[1]) });
  return `① 09~11(정각에 알림 하나, 5B) ② 종일 하루 due=null ③ 03-08~due 03-11, 다시 열면 「${names.join('」「')}」, 끝<시작은 글+흐린 저장+불변`;
});

await check('A48', async () => {
  await R.rpc(T, 'set_plan', { p_new_plan: 'free' }); await sleep(4000);
  const t = await mk('pro', { start_local: '2027-03-01T00:00:00', ...DAY }), out = [];
  const o = await S.openPage(br, K.acct, { pageErrors: K.st.pageErrors, tag: '2' });
  try {
    const openSet = async (q) => { await btn(q, '설정').first().click(); await until(async () => (await S.nodeOf(q, 'Pro 사용', ['switch'])), 8000); await sleep(500); };
    const locked = async () => { await tap(t, '날짜 선택'); await sleep(900); await btn(p, '지속 시간').click(); await sleep(600); const v = S.isOff(await S.nodeOf(p, '시작 날짜 2027년 3월 1일 (월)')); await S.closeSheet(p); return v; };
    need({ '처음은 잠김': await locked() });
    await openSet(p); need({ '설명 글': await S.seen(p, '시험용 전환입니다. 실제 결제는 일어나지 않습니다.', 500), '처음 꺼짐': (await pro()).checked === 'false' });
    await S.rawClick(p, 'Pro 사용'); need({ 'plan=pro': (await until(async () => (await plan()) === 'pro', 8000)).ok }); await sleep(700); need({ '스위치 켜짐': (await pro()).checked === 'true' });
    await btn(p, '뒤로').click(); await sleep(900); need({ '새로고침 없이 풀림': !(await locked()) });
    await openSet(o.p); const two = await until(async () => (await S.nodeOf(o.p, 'Pro 사용', ['switch'])).checked === 'true', L.SYNC_WAIT); need({ '다른 브라우저도 켜짐': two.ok }); out.push(`다른 브라우저 ${two.ms}ms`);
    await openSet(p); await ctx.setOffline(true); await sleep(1000); await S.rawClick(p, 'Pro 사용');
    need({ '오프라인 안내': await S.seen(p, '연결되어 있을 때 바꿀 수 있습니다.', 12000), '스위치 그대로': (await pro()).checked === 'true' });
    await ctx.setOffline(false); await sleep(L.SYNC_WAIT); need({ '복구 뒤 서버 불변': (await plan()) === 'pro' && (await pro()).checked === 'true' });
    await S.rawClick(p, 'Pro 사용'); need({ '끄면 free': (await until(async () => (await plan()) === 'free', 8000)).ok }); await sleep(700); await btn(p, '뒤로').click(); await sleep(900); need({ '다시 잠김': await locked() });
    return `켜면 pro·새로고침 없이 풀림, ${out}, 오프라인은 스위치·서버 불변 + 안내, 끄면 free·잠김`;
  } finally { await ctx.setOffline(false).catch(() => {}); await o.ctx.close(); }
});

await br.close();
const { writeFileSync } = await import('node:fs');
writeFileSync(`${L.ART}/sprint-5A-date-pageerrors.log`, K.st.pageErrors.join('\n\n') + '\n');
K.say(!K.st.pageErrors.length, '5A-date-PE', `페이지 예외 ${K.st.pageErrors.length}건 (artifacts/sprint-5A-date-pageerrors.log)`);
process.exit(K.st.failed ? 1 : 0);
