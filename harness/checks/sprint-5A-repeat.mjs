// 스프린트 5A 정식 판정 (평가자 작성, 계약 sprint-5A.md 5장 + 보충 가~마). 반복: A12 A13 A14 A14b A15 A16 A17 A18 A18b A18c A20, ITEM-521 의 steps(A18가).
// 새 계정 1개를 만들어 설정까지 바꾸므로 SPRINT5A_FULL=1 일 때만 돈다. SPRINT5A_CHECKS 로 고를 수 있다. 앱 코드를 쓰지 않는다.
// A18b 는 계약의 가짜 시계 대신 오늘에 견준 시작일(오늘−9)을 쓴다: 시계를 앞날로 돌리면 로그인 표가 만료된 것으로 보인다. 계약의 날짜 그대로는 단위 시험이 본다.
import { chromium } from 'playwright';
import * as S from './sprint-5A-lib.mjs';

if (process.env.SPRINT5A_FULL !== '1') { console.log('SKIP 5A-repeat 새 계정을 만드는 검사라 SPRINT5A_FULL=1 일 때만 돈다'); process.exit(0); }
const { L, D, need, wall, same } = S;
const { btn, sleep, until, dayOf, localTs, md } = L;
L.guardOrExit();
const E = L.loadEnv();
const ONLY = process.env.SPRINT5A_CHECKS?.split(',');
const K = await S.makeKit(E, { pre: 's5ar-' });
const { R, T, mk, row, after, still } = K;
const TZ = Intl.DateTimeFormat().resolvedOptions().timeZone;
const br = await chromium.launch();
const DAY = { is_all_day: true, time_zone: TZ };
const at = (d, f = {}) => ({ start_local: `${d}T00:00:00`, ...DAY, ...f });
const { p, ctx } = await S.openPage(br, K.acct, { pageErrors: K.st.pageErrors, tag: 'main' });
await L.openMenuRow(p, '기본함');
const check = (id, fn) => K.check(id, () => p, ONLY, fn);
const shot = (n) => p.screenshot({ path: `${L.ART}/sprint-5A-${n}.png` });
const cur = (r) => ({ ...r, rule: (r.repeat_rule ?? '').replace(/^RRULE:/, '') });
const sheet = async (t) => { await S.openPopup(p, t.title); await btn(p, '날짜 선택').click(); await sleep(900); };
const presets = async () => (await L.nodes(p)).filter((n) => n.role === 'checkbox').sort((a, b) => a.y - b.y).map((n) => ({ name: S.label(n), on: n.checked === 'true' }));
const openPresets = async () => { await btn(p, await S.sheetRow(p, '반복')).click(); await until(async () => (await presets()).some((x) => x.name === '없음'), 6000); await sleep(400); return presets(); };
const choose = async (t, name) => { await sheet(t); await S.pickRepeat(p, new RegExp(`^${name.replace(/[()]/g, '\\$&')}$`)); await S.saveSheet(p); return cur(await after(t.id, t.version)); };
const skip = async (t, v) => { await S.openPopup(p, t.title); const n = await S.nodeOf(p, '반복 건너뛰기'); if (S.isOff(n)) throw new Error('「반복 건너뛰기」 가 흐림'); await btn(p, '반복 건너뛰기').click(); return after(t.id, v); };
const skipOff = async (t) => { await S.openPopup(p, t.title); const n = S.isOff(await S.nodeOf(p, '반복 건너뛰기')); if (n) await S.rawClick(p, '반복 건너뛰기'); const same_ = await still(t.id, t.version, 1200); if (await S.popupOpen(p)) await S.closePopup(p); return n && same_; };
const day10 = (r) => wall(r.start_local).slice(0, 10);

const FULL = ['없음', '매일', '매주 (월)', '매월 (1일)', '매년 (3월 1일)', '매주 평일 (월요일 - 금요일)', '공식 근무일', '매주 주말', '공식 휴일', '사용자 설정'];
await check('A12', async () => {
  const t = await mk('w', at('2027-03-01'));
  await sheet(t); const l = await openPresets(); await shot('A12');
  need({ [`순서 ${l.map((x) => x.name)}`]: same(l.map((x) => x.name), FULL), '처음은 「없음」 체크': same(l.filter((x) => x.on).map((x) => x.name), ['없음']) });
  await p.getByRole('checkbox', { name: '매주 (월)', exact: true }).click(); await sleep(700); await S.saveSheet(p);
  const r = cur(await after(t.id, t.version));
  await sheet(t); const l2 = await openPresets(); await p.keyboard.press('Escape'); await sleep(500); await S.closeSheet(p);
  need({ [`규칙 ${r.rule} ${r.repeat_basis}`]: /FREQ=WEEKLY/.test(r.rule) && /BYDAY=MO/.test(r.rule) && r.repeat_basis === 'preset', next: !!r.next_occurrence_at, '다시 열면 「매주」': same(l2.filter((x) => x.on).map((x) => x.name), ['매주 (월)']) });
  return `10줄 순서 같음, 매주 → ${r.rule}·preset·next ${r.next_occurrence_at}, 다시 열면 「매주 (월)」 체크`;
});
await check('A13', async () => {
  const t = await mk('s', at('2027-03-01'));
  await K.patchSetting((x) => ({ ...x, simpleList: true })); await sheet(t); const l = (await openPresets()).map((x) => x.name); await p.keyboard.press('Escape'); await sleep(500); await S.closeSheet(p);
  await K.patchSetting((x) => { delete x.simpleList; return x; });
  need({ [`남은 줄 ${l}`]: same(l, FULL.filter((x) => !/평일|근무일|주말|휴일/.test(x))) });
  return `simpleList=true → ${l.join('·')}`;
});
await check('A14', async () => {
  const a = await mk('wd', at('2027-02-05')), b = await mk('hd', at('2027-02-05')), got = [];
  const ra = await choose(a, '공식 근무일'); const r1 = await skip(a, ra.version);
  let r = await choose(b, '공식 휴일'); const start = day10(r); const rule = r.rule;
  if (!ONLY || ONLY.includes('A14b')) {
    await sheet(b); if (!(await btn(p, '이전 달').count())) throw new Error('달력 없음');
    const names = await S.buttonNames(p, /^2월 \d+일, 반복 예정$/); await shot('A14b'); await S.closeSheet(p);
    const days = names.map((x) => Number(x.match(/2월 (\d+)일/)[1]));
    K.say([6, 7, 8, 9, 13, 14].every((x) => days.includes(x)) && ![10, 11, 12].some((x) => days.includes(x)), 'A14b', `2027년 2월 「반복 예정」 칸 ${days.join(',')}`);
  }
  for (let k = 0; k < 4; k++) { r = await skip(b, r.version); got.push(day10(r)); }
  need({ [`근무일 ${day10(r1)} (${ra.rule})`]: day10(r1) === '2027-02-10', [`휴일 ${got} (시작 ${start}, ${rule})`]: same(got, ['2027-02-06', '2027-02-07', '2027-02-08', '2027-02-09']) });
  return `근무일 → ${day10(r1)} / 휴일 → ${got.join('·')}`;
});

const custom = async (t) => { await sheet(t); await openPresets(); await p.getByRole('checkbox', { name: '사용자 설정', exact: true }).click(); await until(async () => (await S.buttonNames(p, /^반복 유형 /)).length > 0, 6000); await sleep(600); };
const toggleTo = async (universe, want) => { for (const n of universe) { const x = await S.nodeOf(p, n); if (!x) throw new Error(`「${n}」 없음`); if (S.isSelected(x) !== want.includes(n)) { await p.mouse.click(x.x + x.w / 2, x.y + x.h / 2); await sleep(150); } } await sleep(200); };
// 켤 것을 먼저 켜고 나머지를 끈다 (마지막 하나는 끌 수 없을 수 있다)
const setDays = async (universe, want) => { await toggleTo(want, want); await toggleTo(universe.filter((x) => !want.includes(x)), []); };
const type = async (name) => { await btn(p, (await S.buttonNames(p, /^반복 유형 /))[0]).click(); await sleep(600); await p.getByRole('menuitem', { name }).or(p.getByRole('menuitemcheckbox', { name })).or(p.getByRole('menuitemradio', { name })).first().click(); await sleep(700); };
const saveCustom = async (t) => { await btn(p, '저장').last().click(); await until(async () => !(await S.buttonNames(p, /^반복 유형 /)).length, 6000); await sleep(500); await S.saveSheet(p); return cur(await after(t.id, t.version)); };
const checkedCustom = async (t) => { await sheet(t); const l = await openPresets(); await p.keyboard.press('Escape'); await sleep(500); await S.closeSheet(p); return same(l.filter((x) => x.on).map((x) => x.name), ['사용자 설정']); };
const tab = async (n) => { await btn(p, n).click(); await sleep(400); };
const wheels = (o) => (async () => { for (const [k, v] of Object.entries(o)) await S.setWheel(p, k, v); await sleep(300); })();
const DAYS = ['일요일', '월요일', '화요일', '수요일', '목요일', '금요일', '토요일'];
const D31 = Array.from({ length: 31 }, (_, i) => `${i + 1}일`);
const sorted = (rule) => rule.split(';').map((x) => { const [k, v] = x.split('='); return `${k}=${v.split(',').sort().join(',')}`; }).sort().join(';');
const okRule = (got, want) => sorted(got.replace(/;INTERVAL=1(?=;|$)/, '')) === sorted(want.replace(/;INTERVAL=1(?=;|$)/, ''));

for (const [id, name, want, fn] of [
  ['A15①', '2주 월·수', 'FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE', async () => { await wheels({ 단위: '주', 간격: '2' }); await setDays(DAYS, ['월요일', '수요일']); }],
  ['A15②', '매월 1·15·마지막 날', 'FREQ=MONTHLY;INTERVAL=1;BYMONTHDAY=1,15,-1', async () => { await wheels({ 단위: '개월' }); await tab('Each'); await setDays([...D31, '마지막 날'], ['1일', '15일', '마지막 날']); }],
  ['A15③', '둘째 화요일', 'FREQ=MONTHLY;INTERVAL=1;BYDAY=2TU', async () => { await wheels({ 단위: '개월' }); await tab('On the ...'); await wheels({ 순서: '두번째', 요일: '화요일' }); }],
  ['A15③다섯', '다섯번째 화요일 → −1', 'FREQ=MONTHLY;INTERVAL=1;BYDAY=-1TU', async () => { await wheels({ 단위: '개월' }); await tab('On the ...'); await wheels({ 순서: '다섯번째', 요일: '화요일' }); }],
  ['A15④첫', '첫번째 평일', 'FREQ=MONTHLY;INTERVAL=1;TT_WORKDAY=1', async () => { await wheels({ 단위: '개월' }); await tab('Workday'); await wheels({ Workday: '첫번째 평일' }); }],
  ['A15④끝', '마지막 평일', 'FREQ=MONTHLY;INTERVAL=1;TT_WORKDAY=-1', async () => { await wheels({ 단위: '개월' }); await tab('Workday'); await wheels({ Workday: '마지막 평일' }); }],
  ['A15⑤', '3일마다', 'FREQ=DAILY;INTERVAL=3', async () => { await wheels({ 단위: '일', 간격: '3' }); }],
  ['A15⑥', 'Year 3월 14일', 'FREQ=YEARLY;INTERVAL=1;BYMONTH=3;BYMONTHDAY=14', async () => { await wheels({ 단위: 'Year', 월: '3월' }); await tab('Each'); await btn(p, '14일').click(); await sleep(300); }],
  ['A15⑦', '주말 건너뛰기', 'FREQ=DAILY;INTERVAL=2;TT_SKIP=WEEKEND', async () => { await wheels({ 단위: '일', 간격: '2' }); const n = await S.nodeOf(p, '주말 건너뛰기', ['switch', 'checkbox', 'button']); if (!n) throw new Error('「주말 건너뛰기」 없음'); if (n.checked !== 'true') await S.rawClick(p, '주말 건너뛰기'); }],
]) await check(id, async () => {
  const t = await mk('c', at('2027-03-01'));
  await custom(t); await fn(); await sleep(300); await shot(id.replace(/[^A-Za-z0-9]/g, (c) => c.codePointAt(0).toString(16)));
  const r = await saveCustom(t);
  need({ [`${r.rule} (기대 ${want})`]: okRule(r.rule, want), [`basis ${r.repeat_basis}`]: r.repeat_basis === 'due', '다시 열면 「사용자 설정」 체크': await checkedCustom({ ...t }) });
  return `${name} → ${r.rule}·due, 다시 열면 「사용자 설정」 체크 (무료 계정)`;
});

await check('A16', async () => {
  const a = await mk('co', at('2027-03-01')), b = await mk('dt', { start_local: localTs(dayOf(0)), ...DAY }), w = await mk('cw', at('2027-03-01')), out = [];
  await custom(a); await type(/완료 날짜별로/); await wheels({ 단위: '일', 간격: '3' }); await shot('A16-completion'); const ra = await saveCustom(a);
  need({ [`완료 3일 ${ra.rule} ${ra.repeat_basis}`]: okRule(ra.rule, 'FREQ=DAILY;INTERVAL=3') && ra.repeat_basis === 'completion' }); out.push(`${ra.rule}·completion`);
  // 단위는 일·주·개월뿐
  await custom(w); await type(/완료 날짜별로/); await wheels({ 단위: '일' }); const units = ['일'];
  for (;;) { const v = await S.wheelNow(p, '단위'); await p.evaluate(() => [...document.querySelectorAll('input[type=range]')].find((x) => (x.getAttribute('aria-label') || x.parentElement?.getAttribute('aria-label')) === '단위')?.focus()); await p.keyboard.press('ArrowRight'); await sleep(300); const n = await S.wheelNow(p, '단위'); if (n === v || units.includes(n)) break; units.push(n); }
  // 보충 마: 일에서 켠 뒤 주로 바꾸면 규칙에 TT_SKIP 이 없다
  await wheels({ 단위: '일' }); if (await S.nodeOf(p, '주말 건너뛰기')) { if ((await S.nodeOf(p, '주말 건너뛰기')).checked !== 'true') await S.rawClick(p, '주말 건너뛰기'); }
  await wheels({ 단위: '주', 간격: '2' }); const sk = await S.nodeOf(p, '주말 건너뛰기'); const rw = await saveCustom(w);
  need({ [`단위 ${units}`]: same(units, ['일', '주', '개월']), [`주 단위의 주말 건너뛰기 ${sk ? `보임 off=${S.isOff(sk)} checked=${sk.checked}` : '없음'}`]: !sk || S.isOff(sk) || sk.checked !== 'true', [`주 규칙 ${rw.rule}`]: okRule(rw.rule, 'FREQ=WEEKLY;INTERVAL=2') && !/TT_SKIP/.test(rw.rule) }); out.push(`완료 주 ${rw.rule}`);
  // 날짜 목록
  await custom(b); await type(/특정 날짜별로/); await shot('A16-dates');
  const yest = await S.nodeOf(p, md(dayOf(-1))); const yv = yest && S.isOff(yest); if (yest) await S.rawClick(p, md(dayOf(-1)));
  need({ [`어제 ${yest ? '흐림' : '칸 없음'}·안 골라짐`]: (!yest || yv) && !(await S.selectedDays(p)).includes(md(dayOf(-1))) });
  const today = dayOf(0), m1 = new Date(today.getFullYear(), today.getMonth() + 1, 1), pickD = [5, 9, 12].map((d) => new Date(m1.getFullYear(), m1.getMonth(), d));
  const pre = await S.selectedDays(p);
  await btn(p, '다음 달').click(); await sleep(500); for (const d of pickD) { await btn(p, md(d)).click(); await sleep(250); }
  const rb = await saveCustom(b); const f = (d) => localTs(d).slice(0, 10).replace(/-/g, '');
  const got = (rb.rule.match(/BYDATE=([\d,]+)/)?.[1] ?? '').split(',').sort();
  const wantD = [...pickD.map(f), ...(pre.includes(md(today)) ? [f(today)] : [])].sort();
  need({ [`${rb.rule} ${rb.repeat_basis} (처음 고른 날 ${pre}, 기대 ${wantD})`]: /ERULE:NAME=CUSTOM;BYDATE=/.test(rb.repeat_rule) && rb.repeat_basis === 'dates' && same(got, wantD) }); out.push(`${rb.repeat_rule}·dates`);
  // 모두 지우고 닫기
  await custom({ ...b }); for (let k = 0; k < 3; k++) { for (const n of await S.selectedDays(p)) { await btn(p, n).last().click(); await sleep(250); } await btn(p, k === 0 ? '다음 달' : '이전 달').last().click(); await sleep(400); if (k === 0) continue; }
  for (const n of await S.selectedDays(p)) { await btn(p, n).last().click(); await sleep(250); }
  const zero = await S.seen(p, '0일이 선택되었습니다.', 1500); await shot('A16-zero'); const v = (await row(b.id)).version;
  await btn(p, '저장').last().click(); await sleep(900); await S.saveSheet(p); const r0 = await after(b.id, v);
  need({ '0일 글': zero, [`모두 지움 → ${r0.repeat_rule}`]: r0.repeat_rule === null });
  return `${out.join(' / ')} / 지난 날 못 고름 / 모두 지우면 규칙 null`;
});

await check('A17', async () => {
  const t = await mk('end', at('2027-03-05')); let r = await choose(t, '매일');
  const open = async () => { await sheet(t); const n = (await S.buttonNames(p, /^반복 종료 (?!지우기)/))[0]; if (!n) throw new Error('「반복 종료」 줄 없음'); await btn(p, n).click(); await sleep(700); };
  await open(); await shot('A17-date');
  const names = (await L.nodes(p)).filter((n) => n.role === 'button' || n.role === 'tab').map(S.label);
  const sel = await S.selectedDays(p); const early = S.isOff(await S.nodeOf(p, '3월 4일')), same5 = S.isOff(await S.nodeOf(p, '3월 5일'));
  await S.rawClick(p, '3월 4일'); const sel2 = await S.selectedDays(p);
  need({ '두 탭·취소·확인': ['날짜별로 종료', '카운트로 종료', '취소', '확인'].every((x) => names.includes(x)), [`제안 ${sel}`]: same(sel, ['3월 12일']), '이른 날 흐림·안 눌림': early && !same5 && same(sel2, sel) });
  await btn(p, '카운트로 종료').click(); await sleep(500); await shot('A17-count'); const c0 = await S.wheelNow(p, '횟수');
  await p.evaluate(() => [...document.querySelectorAll('input[type=range]')][0].focus()); await p.keyboard.press('ArrowLeft'); await sleep(400); const c1 = await S.wheelNow(p, '횟수'); await p.keyboard.press('ArrowRight'); await sleep(400); const c2 = await S.wheelNow(p, '횟수');
  need({ [`횟수 처음 ${c0}, 아래로 ${c1}(200 에서 이어짐), 위로 ${c2}`]: c0 === '2' && ['200', '2'].includes(c1) && (c1 === '200' ? c2 === '2' : true) });
  await S.setWheel(p, '횟수', '5'); await btn(p, '확인').click(); await sleep(600); const line = (await S.buttonNames(p, /^반복 종료 (?!지우기)/))[0]; await shot('A17-row'); await S.saveSheet(p); r = cur(await after(t.id, r.version));
  need({ [`${r.rule}`]: /COUNT=5\b/.test(r.rule), [`줄 「${line}」`]: line === '반복 종료 5회 후 종료' });
  await D.openDetailByRow(p, t.title); const dl = await S.dateLine(p); await shot('A17-detail'); await D.closeDetail(p); need({ [`상세 「${dl}」`]: /매일,5회 후/.test(dl) });
  await open(); await btn(p, '날짜별로 종료').click(); await sleep(500); await btn(p, '3월 20일').last().click(); await sleep(300); await btn(p, '확인').click(); await sleep(600); await S.saveSheet(p); r = cur(await after(t.id, r.version)); const u = r.rule;
  need({ [`날짜 ${u}`]: /UNTIL=20270320\b/.test(u) && !/COUNT/.test(u) });
  await sheet(t); await btn(p, '반복 종료 지우기').click(); await sleep(500); await S.saveSheet(p); r = cur(await after(t.id, r.version)); need({ [`✕ ${r.rule}`]: !/COUNT|UNTIL/.test(r.rule) && /FREQ=DAILY/.test(r.rule) });
  return `제안 3월 12일, 3월 4일 흐림, 횟수 2(←${c1}) → COUNT=5·「${line}」·상세 「${dl}」, ${u}, ✕ → ${r.rule}`;
});

const DLY = (extra = '', d = '2027-03-08') => ({ repeat_rule: `RRULE:FREQ=DAILY;INTERVAL=1${extra}`, repeat_basis: 'preset', repeat_first_date: d, next_occurrence_at: '2027-03-08T00:00:00Z' });
await check('A18', async () => {
  const timed = { start_local: '2027-03-08T09:00:00', due_local: '2027-03-08T11:00:00', is_all_day: false, time_zone: TZ };
  const a = await mk('c3', { ...timed, ...DLY(';COUNT=3') }), b = await mk('inf', { ...at('2027-03-08'), ...DLY() }), x = await mk('nor', at('2027-03-08')), c1 = await mk('c1', { ...at('2027-03-08'), ...DLY(';COUNT=1') }), un = await mk('unt', { ...at('2027-03-08'), ...DLY(';UNTIL=20270308') }), dl = await mk('dls', { ...at('2027-03-08'), repeat_rule: 'ERULE:NAME=CUSTOM;BYDATE=20270301,20270308', repeat_basis: 'dates', repeat_first_date: '2027-03-01' });
  await until(async () => (await D.rowLocator(p, dl.title).count()) > 0, L.SYNC_WAIT); const n0 = await K.count();
  const ra = await skip(a, a.version), rb = await skip(b, b.version);
  need({ [`COUNT=3 → ${wall(ra.start_local)}~${wall(ra.due_local)} ${ra.repeat_rule}`]: wall(ra.start_local) === '2027-03-09T09:00:00' && wall(ra.due_local) === '2027-03-09T11:00:00' && ra.repeat_rule === a.repeat_rule, [`COUNT 없음 → ${wall(rb.start_local)} ${rb.repeat_rule}`]: wall(rb.start_local) === '2027-03-09T00:00:00' && rb.repeat_rule === b.repeat_rule });
  for (const [k, t] of [['반복 아님', x], ['COUNT=1', c1], ['UNTIL 도달', un], ['날짜 목록 마지막', dl]]) need({ [`${k} 흐림·불변`]: await skipOff(t) });
  need({ '새 행 0': (await K.count()) === n0, 'TK_COMPLETEDCOUNT 안 생김': !/TK_COMPLETEDCOUNT/.test(ra.repeat_rule + rb.repeat_rule) });
  return `COUNT=3 규칙 그대로 03-09 09~11, COUNT 없음 03-09, 흐림 4가지(반복 아님·COUNT=1·UNTIL 도달·날짜 목록 마지막), 새 행 0, 완료 회차 수 없음`;
});
await check('A18b', async () => {
  const s = dayOf(-9), t = await mk('late', { start_local: localTs(s), ...DAY, ...DLY('', localTs(s).slice(0, 10)), next_occurrence_at: null }), c = await mk('latec', { start_local: localTs(s), ...DAY, ...DLY(';COUNT=3', localTs(s).slice(0, 10)), next_occurrence_at: null });
  const r = await skip(t, t.version); const off = await skipOff(c);
  need({ [`${day10({ start_local: localTs(s) })} → ${day10(r)}`]: day10(r) === localTs(dayOf(0)).slice(0, 10) });
  return `시작 오늘−9(${localTs(s).slice(0, 10)}) 매일 preset → ${day10(r)}(오늘). 같은 할 일에 COUNT=3 이면 흐림 ${off} (보충 다)`;
});
await check('A18가', async () => {
  // ITEM-521 의 날짜(10-21) 그대로: 시계를 2026-10-21 로
  const o = await S.openPage(br, K.acct, { pageErrors: K.st.pageErrors, tag: 'clock', clockAt: new Date('2026-10-21T10:00:00+09:00') });
  try {
    await L.openMenuRow(o.p, '기본함');
    const t = await mk('oct', { ...at('2026-10-21'), ...DLY(';COUNT=3', '2026-10-21'), next_occurrence_at: null });
    await S.openPopup(o.p, t.title); await btn(o.p, '반복 건너뛰기').click(); const r = await after(t.id, t.version);
    need({ [`${day10(r)} ${r.repeat_rule}`]: day10(r) === '2026-10-22' && r.repeat_rule === t.repeat_rule });
    return `시계 2026-10-21, 매일 COUNT=3 → ${day10(r)}, 규칙 그대로`;
  } finally { await o.ctx.close(); }
});
await check('A18c', async () => {
  const mkc = async (n) => { const t = await mk(n, { ...at('2027-03-08'), ...DLY(), kind: 'checklist', progress: 50 }); const it = await R.ins(T, 'checklist_items', [{ task_id: t.id, title: 'i1', sort_order: 1, is_checked: true, is_all_day: true, start_local: '2027-03-08T00:00:00', time_zone: TZ }, { task_id: t.id, title: 'i2', sort_order: 2, is_checked: false, is_all_day: true, start_local: '2027-03-10T00:00:00', time_zone: TZ }]); return { t, it }; };
  const items = async (id) => (await R.rest(T, `checklist_items?select=title,is_checked,start_local&task_id=eq.${id}&order=sort_order`)).json;
  const a = await mkc('ck'), b = await mkc('off'); await sleep(5000);
  const calls = []; const f = (q) => { if (/rpc\/apply_repeat_scope/.test(q.url())) calls.push(q.postDataJSON()); }; p.on('request', f);
  const va = (await row(a.t.id)).version; const ra = await skip(a.t, va); const ia = await items(a.t.id); const c1 = calls.length;
  need({ [`한 번 호출 ${c1} ${calls[0]?.p_scope}/${calls[0]?.p_op}`]: c1 === 1 && calls[0].p_scope === 'this' && calls[0].p_op === 'delete', [`항목 ${JSON.stringify(ia)}`]: ia.every((x) => !x.is_checked) && wall(ia[0].start_local) === '2027-03-09T00:00:00' && wall(ia[1].start_local) === '2027-03-11T00:00:00', [`할 일 ${day10(ra)} progress ${ra.progress}`]: day10(ra) === '2027-03-09' && ra.progress === 0 });
  calls.length = 0; const vb = (await row(b.t.id)).version;
  await ctx.setOffline(true); await sleep(1000);
  for (let k = 0; k < 2; k++) { await S.openPopup(p, b.t.title); await btn(p, '반복 건너뛰기').click(); await sleep(1500); }
  const offV = (await row(b.t.id)).version; const n0 = calls.length; await ctx.setOffline(false);
  const got = await until(async () => { const r = await row(b.t.id); return day10(r) === '2027-03-10' ? r : null; }, L.SYNC_WAIT + 5000, 300); await sleep(2500);
  const rb = await row(b.t.id), ib = await items(b.t.id); p.off('request', f);
  const note = await S.visibleNotices(p);
  need({ '끊긴 동안 서버 그대로': offV === vb, [`복구 뒤 ${day10(rb)}`]: got.ok && day10(rb) === '2027-03-10' && rb.progress === 0, [`항목 ${JSON.stringify(ib)}`]: ib.every((x) => !x.is_checked) && wall(ib[0].start_local) === '2027-03-10T00:00:00' && wall(ib[1].start_local) === '2027-03-12T00:00:00', [`안내 ${note}`]: !note.some((x) => x.includes('다른 기기')) });
  return `한 번의 this/delete 로 항목 해제·+1일·progress 0, 오프라인 두 번 → 복구 뒤 03-10 (R3 보내기 ${calls.length - n0}번)`;
});
await check('A20', async () => {
  const t = await mk('off', at('2027-03-01')); const o = await S.openPage(br, K.acct, { pageErrors: K.st.pageErrors, tag: '2' });
  try {
    await L.openMenuRow(o.p, '기본함'); await D.openDetailByRow(o.p, t.title, { limit: L.SYNC_WAIT });
    await D.openDetailByRow(p, t.title, { limit: L.SYNC_WAIT }); await ctx.setOffline(true); await sleep(1000);
    await S.openSheetFromDetail(p); await btn(p, '3월 4일').click(); await sleep(300); await S.pickRepeat(p, /^매일$/); await S.saveSheet(p);
    const l = await until(async () => { const x = await S.dateLine(p); return /3월 4일/.test(x) && /매일/.test(x) ? x : null; }, 3000, 100); const v = (await row(t.id)).version;
    need({ '끊긴 채 바로 보임': l.ok, '서버는 아직': v === t.version }); await ctx.setOffline(false);
    const r = await after(t.id, t.version, L.SYNC_WAIT + 5000); const two = await until(async () => (await S.dateLine(o.p)) === l.value, L.SYNC_WAIT, 100);
    need({ [`서버 ${day10(r)} ${r.repeat_rule}`]: day10(r) === '2027-03-04' && /FREQ=DAILY/.test(r.repeat_rule), [`다른 브라우저 「${await S.dateLine(o.p)}」`]: two.ok }); await D.closeDetail(p);
    return `오프라인에서 바로 「${l.value}」, 복구 뒤 서버 ${day10(r)}·${r.repeat_rule}, 다른 브라우저 같은 줄`;
  } finally { await ctx.setOffline(false).catch(() => {}); await o.ctx.close(); }
});

await br.close();
const { writeFileSync } = await import('node:fs');
writeFileSync(`${L.ART}/sprint-5A-repeat-pageerrors.log`, K.st.pageErrors.join('\n\n') + '\n');
K.say(!K.st.pageErrors.length, '5A-repeat-PE', `페이지 예외 ${K.st.pageErrors.length}건 (artifacts/sprint-5A-repeat-pageerrors.log)`);
process.exit(K.st.failed ? 1 : 0);
