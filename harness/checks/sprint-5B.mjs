// 스프린트 5B 정식 판정 (평가자 작성, 계약 sprint-5B.md 4장 + 「평가자 2회차」 보충 가·나·다 + 2026-12-26 지난 알림의 ⏰ 결정).
// A24 A25 A26 A27 A28 A29(보충 가, 서버 T3) A30 A47 A47b A50 + 추가로 본 L2(서버가 알림 수로 거절한 때의 글)·L4(알림만 바꾼 저장의 마감).
// 새 계정 1개를 만들고 요금제를 바꾸므로 SPRINT5B_FULL=1 일 때만 돈다. SPRINT5B_CHECKS=A24,A30 처럼 고를 수 있다.
// 기대값은 명세 §5.10 과 계약에서 가져왔다. 앱 코드를 쓰지 않는다. APP_URL 로 다른 포트를 볼 수 있다.
import { writeFileSync } from 'node:fs';
import { chromium } from 'playwright';
import * as S from './sprint-5A-lib.mjs';
import { openFlutter } from './flutter-page.mjs';

if (process.env.SPRINT5B_FULL !== '1') { console.log('SKIP 5B 새 계정을 만드는 검사라 SPRINT5B_FULL=1 일 때만 돈다'); process.exit(0); }
const { L, D, need, wall, same } = S;
const { btn, sleep, until, dayOf, localTs } = L;
L.guardOrExit();
const E = L.loadEnv();
const ONLY = process.env.SPRINT5B_CHECKS?.split(',');
const K = await S.makeKit(E, { pre: 's5b-' });
const { R, T, mk, row, after, still } = K;
const TZ = Intl.DateTimeFormat().resolvedOptions().timeZone;
const DAY = { is_all_day: true, time_zone: TZ }, TIMED = { is_all_day: false, time_zone: TZ };
const day = (d, x = {}) => ({ start_local: `${d}T00:00:00`, ...DAY, ...x });
const at = (d, h, x = {}) => ({ start_local: `${d}T${h}:00`, ...TIMED, ...x });
const T_ = (x) => `TRIGGER:${x}`;
const END0 = 'TRIGGER;RELATED=END:PT0S';
const LIMIT = '죄송합니다. 알림의 개수 제한에 도달했습니다. 지금 업그레이드하여 할 일마다 최대 5개의 알림을 추가하세요.';
const LIMIT_HEAD = '죄송합니다. 알림의 개수 제한에 도달했습니다.';
const br = await chromium.launch();
const { p, ctx } = await S.openPage(br, K.acct, { pageErrors: K.st.pageErrors, tag: 'main' });
await L.openMenuRow(p, '기본함');
const shot = (n) => p.screenshot({ path: `${L.ART}/sprint-5B-${n}.png` });
const check = (id, fn) => K.check(id, () => p, ONLY, fn);

// ---- 알림 선택 창 -------------------------------------------------------------------------------------------
const any = (name) => p.getByRole('checkbox', { name, exact: true }).or(btn(p, name)).first();
const pickerRows = async () => (await L.nodes(p)).filter((n) => ['checkbox', 'button'].includes(n.role) && S.label(n) && !/^(Dismiss|Scrim|취소|확인|완료)$/.test(S.label(n)))
  .sort((a, b) => a.y - b.y).map((n) => ({ name: S.label(n), on: n.checked === 'true', y: n.y }));
const names = async () => (await pickerRows()).map((r) => r.name);
const checked = async () => (await pickerRows()).filter((r) => r.on).map((r) => r.name);
const alarmRow = () => S.sheetRow(p, '알림');
const pickerOpen = async () => (await any('사용자 설정').count()) > 0;
async function openPicker() {
  await btn(p, await alarmRow()).click();
  if (!(await until(pickerOpen, 8000, 100)).ok) throw new Error('알림 선택 창이 열리지 않음');
  await sleep(400);
}
async function sheetOf(t) { await D.openDetailByRow(p, t.title, { limit: L.SYNC_WAIT }); await S.openSheetFromDetail(p); }
async function pickerOf(t) { await sheetOf(t); await openPicker(); }
async function tapRow(name) { await any(name).click(); await sleep(400); }
async function ok() { await btn(p, '확인').click(); if (!(await until(async () => !(await pickerOpen()), 5000, 100)).ok) throw new Error('「확인」 뒤 선택 창이 닫히지 않음'); await sleep(400); }
async function saveClose(t, v) { await S.saveSheet(p); const r = await after(t.id, v ?? t.version); await D.closeDetail(p); return r; }
const customOpen = async () => (await btn(p, '완료').count()) > 0;
async function openCustom() { await any('사용자 설정').click(); if (!(await until(customOpen, 6000, 100)).ok) throw new Error('사용자 정의 창이 열리지 않음'); await sleep(400); }
const doneCustom = async () => { await btn(p, '완료').click(); await until(async () => !(await customOpen()), 5000, 100); await sleep(400); };
const wheels = async (o) => { for (const [k, v] of Object.entries(o)) await S.setWheel(p, k, v); await sleep(200); };
const TIMED5 = ['정각에', '5분 일찍', '30분 일찍', '1시간 일찍', '하루 일찍'];
const DAY5 = ['당일에 (09:00)', '하루 일찍', '2일 전', '3일 전', '일주일 일찍'];
const setPlan = async (x) => { const r = await R.rpc(T, 'set_plan', { p_new_plan: x }); if (!r.ok) throw new Error(`set_plan HTTP ${r.status}`); await sleep(4000); };

await check('A24', async () => {
  const t = await mk('t', at('2027-03-01', '09:00'));
  await pickerOf(t);
  const n0 = await names(), c0 = await checked(); await shot('A24');
  need({ [`줄 ${n0.join('·')}`]: same(n0, ['없음', ...TIMED5, '사용자 설정']), [`처음 체크 ${c0}`]: same(c0, ['없음']), '취소·확인': (await btn(p, '취소').count()) === 1 && (await btn(p, '확인').count()) === 1 });
  await tapRow('5분 일찍'); await btn(p, '취소').click(); await sleep(700);
  need({ [`「취소」 뒤 줄 ${await alarmRow()}`]: (await alarmRow()) === '알림 없음' });
  await S.saveSheet(p); need({ '「취소」+✓ 는 version 그대로': await still(t.id, t.version) });
  await S.openSheetFromDetail(p); await openPicker(); await tapRow('5분 일찍'); await ok();
  const line = await alarmRow();
  const r1 = await saveClose(t);
  need({ [`5분 일찍 → ${r1.reminders} (줄 ${line})`]: same(r1.reminders, [T_('-PT5M')]) && line === '알림 5분 일찍' });
  await pickerOf(t); const c1 = await checked(); await tapRow('없음'); const c2 = await checked(); await ok(); const r2 = await saveClose(t, r1.version);
  need({ [`다시 열면 ${c1}`]: same(c1, ['5분 일찍']), [`「없음」 뒤 체크 ${c2}`]: same(c2, ['없음']), [`없음 → ${JSON.stringify(r2.reminders)}`]: same(r2.reminders, []) });
  return `${n0.join('·')}, 5분 일찍 → ${r1.reminders}, 「없음」 → [], 「취소」 불변`;
});

await check('A25', async () => {
  const t = await mk('d', day('2027-03-01'));
  await pickerOf(t); const n = await names(); await shot('A25'); await tapRow('하루 일찍'); await ok(); const line = await alarmRow(); const r = await saveClose(t);
  need({ [`줄 ${n.join('·')}`]: same(n, ['없음', ...DAY5, '사용자 설정']), [`하루 일찍 → ${r.reminders}`]: same(r.reminders, [T_('-PT15H')]), [`줄 ${line}`]: line === '알림 하루 일찍' });
  // 나머지 종일 프리셋의 저장값 (두 개씩)
  const got = [];
  for (const [two, want] of [[['당일에 (09:00)', '2일 전'], ['PT9H', '-P1DT15H']], [['3일 전', '일주일 일찍'], ['-P2DT15H', '-P6DT15H']]]) {
    const x = await mk('d2', day('2027-03-01')); await pickerOf(x); for (const q of two) await tapRow(q); await ok(); const rx = await saveClose(x);
    need({ [`${two} → ${rx.reminders}`]: same([...rx.reminders].sort(), want.map(T_).sort()) }); got.push(...rx.reminders);
  }
  return `${n.join('·')}, 하루 일찍 → ${r.reminders}, 나머지 ${got.join(' ')}`;
});

await check('A26', async () => {
  const d0 = await K.setting();
  await K.patchSetting((x) => { delete x.recentReminders; return { ...x, smartTimes: { ...(x.smartTimes ?? {}), evening: '18:30' }, harnessKeep: { a: 1 } }; });
  const t = await mk('ex', at('2027-03-01', '09:00', { reminders: [T_('-PT5M'), T_('-PT1H30M')] }));
  await pickerOf(t); const n = await names(), c = await checked(); await shot('A26');
  need({ [`줄 ${n.join('·')}`]: same(n, ['없음', '정각에', '5분 일찍', '30분 일찍', '1시간 일찍', '1시간 30분 일찍', '하루 일찍', '사용자 설정']), [`체크 ${c}`]: same(c, ['5분 일찍', '1시간 30분 일찍']) });
  await tapRow('1시간 30분 일찍'); await ok(); const r = await saveClose(t);
  need({ [`체크를 풀면 ${r.reminders}`]: same(r.reminders, [T_('-PT5M')]) });
  // 최근 사용: 새로 만든 사용자 알림이 다른 할 일에 보인다. 세 번 만들면 앞의 둘만.
  for (const [h, m] of [['2', '0'], ['3', '0'], ['4', '10']]) { const x = await mk(`mk${h}`, at('2027-03-01', '09:00')); await pickerOf(x); await openCustom(); await wheels({ 시: h, 분: m }); await doneCustom(); await ok(); await saveClose(x); }
  const rs = await until(async () => { const s = await K.setting(); return s.recentReminders?.timed?.[0] === T_('-PT4H10M') ? s : null; }, L.SYNC_WAIT, 300);
  need({ [`서버 recentReminders ${JSON.stringify(rs.value?.recentReminders)}`]: rs.ok && same(rs.value.recentReminders.timed, [T_('-PT4H10M'), T_('-PT3H')]) && !(rs.value.recentReminders.allDay ?? []).length,
    [`다른 설정 키가 남음 ${JSON.stringify(rs.value?.smartTimes)} ${JSON.stringify(rs.value?.harnessKeep)}`]: rs.value?.smartTimes?.evening === '18:30' && rs.value?.harnessKeep?.a === 1 && Object.keys(d0).every((k) => k in rs.value) });
  const o = await mk('other', at('2027-03-02', '09:00', { reminders: [T_('-PT3H')] })), o2 = await mk('other2', at('2027-03-02', '09:00')), a = await mk('oall', day('2027-03-02'));
  const seen = async (x) => { await pickerOf(x); const ns = await names(), cs = await checked(), head = await S.seen(p, '최근 사용', 500); if (x === o2) await shot('A26-recent'); await btn(p, '취소').click(); await sleep(500); await S.closeSheet(p); await D.closeDetail(p); return [ns, cs, head]; };
  const [n1, , h1] = await seen(o2), [n2, c2, h2] = await seen(o), [n3, , h3] = await seen(a);
  need({ [`다른 할 일: 최근 2개 ${n1.slice(6).join('·')}`]: h1 && same(n1, ['없음', ...TIMED5, '4시간 10분 일찍', '3시간 일찍', '사용자 설정']),
    [`이미 있는 것은 최근에서 빠짐 ${n2.join('·')} (${c2})`]: h2 && same(n2, ['없음', '정각에', '5분 일찍', '30분 일찍', '1시간 일찍', '3시간 일찍', '하루 일찍', '4시간 10분 일찍', '사용자 설정']) && same(c2, ['3시간 일찍']),
    [`종일에는 시간 지정의 최근이 없음 ${n3.join('·')}`]: !h3 && n3.length === 7 });
  return `체크 ${c.join('·')} 시간 순, 풀면 빠짐, 최근 2개(세 번째는 밀림)·겹침 제외·종일 따로, 다른 설정 키 남음`;
});

await check('A27', async () => {
  const custom = async (t, w, pre) => { await pickerOf(t); await openCustom(); await pre?.(); await wheels(w); const text = (await L.nodes(p)).map((n) => n.text || n.all).find((x) => /알림$|만료/.test(x) && /\d|만료/.test(x)) ?? ''; await doneCustom(); const c = await checked(); await ok(); return [await saveClose(t), text, c]; };
  const t1 = await mk('c1', at('2027-03-01', '09:00'));
  await pickerOf(t1); await openCustom(); await shot('A27-timed');
  const init = [await S.wheelNow(p, '일'), await S.wheelNow(p, '시'), await S.wheelNow(p, '분')];
  need({ [`처음 값 ${init}`]: same(init, ['0', '0', '15']), '미리보기 「2027. 3. 1.에 오전 8:45 알림」': await S.seen(p, '2027. 3. 1.에 오전 8:45 알림', 1000), '제목 「기타 알림」': await S.seen(p, '기타 알림', 500), '기준 선택 없음(마감 없음)': !(await btn(p, '끝 기준').count()) });
  await S.setWheel(p, '일', '60'); need({ '일 60 까지': (await S.wheelNow(p, '일')) === '60' }); await S.setWheel(p, '일', '0');
  await wheels({ 시: '1', 분: '30' }); need({ '1시간 30분 전 = 오전 7:30': await S.seen(p, '2027. 3. 1.에 오전 7:30 알림', 1500) }); await doneCustom(); const c1 = await checked(); await ok(); const r1 = await saveClose(t1);
  need({ [`1시간 30분 → ${r1.reminders} (${c1})`]: same(r1.reminders, [T_('-PT1H30M')]) && same(c1, ['1시간 30분 일찍']) });
  const t2 = await mk('c2', at('2027-03-20', '09:00')); const [r2] = await custom(t2, { 일: '14', 분: '0' }); need({ [`14일 → ${r2.reminders}`]: same(r2.reminders, [T_('-P14D')]) });
  // 종일
  const t3 = await mk('c3', day('2027-03-20')); await pickerOf(t3); await openCustom(); await shot('A27-allday');
  const i3 = [await S.wheelNow(p, '며칠 전'), await S.wheelNow(p, '시'), await S.wheelNow(p, '분'), await S.wheelNow(p, '오전오후')];
  need({ [`종일 처음 ${i3}`]: same(i3, ['1일 전에', '09', '00', '오전']), '탭': (await btn(p, '데이').count()) === 1 && (await btn(p, '-위크').count()) === 1, '미리보기 전날 9시': await S.seen(p, '2027. 3. 19.에 오전 9:00 알림', 800) });
  await btn(p, '-위크').click(); await sleep(500); await wheels({ '며칠 전': '2주 전에' }); await shot('A27-weeks'); need({ '2주 전 미리보기': await S.seen(p, '2027. 3. 6.에 오전 9:00 알림', 1500) }); await doneCustom(); const c3 = await checked(); await ok(); const r3 = await saveClose(t3);
  need({ [`2주 전 → ${r3.reminders} (${c3})`]: same(r3.reminders, [T_('-P13DT15H')]) });
  const t4 = await mk('c4', day('2027-03-20')); const [r4] = await custom(t4, { 분: '30' }); need({ [`1일 전 09:30 → ${r4.reminders}`]: same(r4.reminders, [T_('-PT14H30M')]) });
  const t5 = await mk('c5', day('2027-03-20')); const [r5, , c5] = await custom(t5, { '며칠 전': '당일에', 시: '10', 분: '30' }); need({ [`당일 10:30 → ${r5.reminders}`]: same(r5.reminders, [T_('PT10H30M')]) });
  // 지난 시각
  const t6 = await mk('c6', day('2026-12-01')); await pickerOf(t6); await openCustom(); const gone = await S.seen(p, '알림이 만료되었습니다.', 1500); await shot('A27-expired'); await btn(p, '취소').click(); await sleep(500); await btn(p, '취소').click(); await sleep(500); await S.closeSheet(p); await D.closeDetail(p);
  need({ '만료 글': gone, '「취소」는 불변': (await row(t6.id)).version === t6.version });
  return `처음 15분·미리보기, 일 60 까지, 1시간 30분 ${r1.reminders}, 14일 ${r2.reminders}, 2주 ${r3.reminders}(줄 「${c3}」), 09:30 ${r4.reminders}, 당일 ${r5.reminders}(줄 「${c5}」), 만료 글`;
});

await check('A28', async () => {
  const both = { due_local: '2027-03-01T11:00:00' };
  const a = await mk('e1', at('2027-03-01', '09:00', both)), b = await mk('e2', at('2027-03-01', '09:00', both));
  await pickerOf(a); const n = await names(); await shot('A28'); await tapRow('끝날 때'); await ok(); const line = await alarmRow(); const ra = await saveClose(a);
  need({ [`줄 ${n.join('·')}`]: same(n.filter((x) => x === '끝날 때'), ['끝날 때']) && n.indexOf('끝날 때') === 6 && n.at(-1) === '사용자 설정', [`끝날 때 → ${ra.reminders} (${line})`]: same(ra.reminders, [END0]) });
  await pickerOf(b); await openCustom(); const s0 = S.isSelected((await S.nodeOf(p, '시작 기준')) ?? {}); await btn(p, '끝 기준').click(); await sleep(400); const s1 = S.isSelected((await S.nodeOf(p, '끝 기준')) ?? {}); await wheels({ 분: '30' }); const pv = await S.seen(p, '2027. 3. 1.에 오전 10:30 알림', 1500); await shot('A28-custom'); await doneCustom(); const c = await checked(); await ok(); const rb = await saveClose(b);
  need({ '처음은 시작 기준, 누르면 끝 기준': s0 && s1, '미리보기 10:30': pv, [`끝 기준 30분 전 → ${rb.reminders}`]: same(rb.reminders, ['TRIGGER;RELATED=END:-PT30M']) });
  const out = [];
  for (const [k, f] of [['마감 없음', at('2027-03-01', '09:00')], ['종일 하루', day('2027-03-01')], ['종일 여러 날', day('2027-03-01', { due_local: '2027-03-04T00:00:00' })]]) {
    const x = await mk('no', f); await pickerOf(x); const l = await names(); await openCustom(); const e = (await btn(p, '끝 기준').count()) + (await btn(p, '시작 기준').count());
    await btn(p, '취소').click(); await sleep(400); await btn(p, '취소').click(); await sleep(400); await S.closeSheet(p); await D.closeDetail(p);
    need({ [`${k}: 끝 줄 없음·기준 선택 없음(${e})`]: !l.includes('끝날 때') && e === 0 }); out.push(k);
  }
  return `「끝날 때」 는 프리셋 뒤 → ${ra.reminders}, 끝 기준 30분 전 → ${rb.reminders}(줄 「${c}」), ${out.join('·')} 에는 없음`;
});

const REP = { repeat_rule: 'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=MO', repeat_basis: 'preset', repeat_first_date: '2027-03-01', next_occurrence_at: '2027-03-01T00:00:00Z' };
await check('A30', async () => {
  const two = { reminders: [T_('PT0S'), T_('-PT5M')] };
  const t = await mk('del', at('2027-03-01', '09:00', two)), q = await mk('rep', at('2027-03-01', '09:00', REP));
  await D.openDetailByRow(p, t.title, { limit: L.SYNC_WAIT }); await shot('A30-before'); await S.openSheetFromDetail(p); const l0 = await alarmRow();
  await btn(p, '날짜 삭제').click(); const r = await after(t.id, t.version); if (await S.sheetOpen(p)) await S.closeSheet(p);
  const d1 = await S.dateLine(p); await D.closeDetail(p); await shot('A30-after');
  await L.openLoggedIn(p, openFlutter); await sleep(1500); await L.openMenuRow(p, '기본함');
  await sheetOf(t); const l1 = await alarmRow(); await S.pickDay(p, new Date(), new Date(new Date().getFullYear(), new Date().getMonth() + 1, 3)); const l2 = await alarmRow(); const r2 = await saveClose(t, r.version);
  need({ [`처음 줄 ${l0}`]: /정각에/.test(l0) && /5분 일찍/.test(l0), [`날짜 삭제 → ${r.start_local} ${JSON.stringify(r.reminders)}`]: r.start_local === null && same(r.reminders, []), [`상세 줄 ${d1}`]: d1 === '날짜 및 주의사항', [`새로고침 뒤 ${l1}, 날을 고른 뒤 ${l2}`]: l1 === '알림 없음' && l2 === '알림 없음', [`다시 종일 → ${JSON.stringify(r2.reminders)}`]: r2.is_all_day && same(r2.reminders, []) });
  // 반복 할 일에서 알림만 바꾸기 (ITEM-173 3단계)
  const n0 = await K.count();
  await pickerOf(q); await tapRow('5분 일찍'); await ok(); await btn(p, '저장').click(); await sleep(900);
  const extra = (await L.nodes(p)).map(S.label).filter((x) => /^(취소|이 회차만|모든 회차|이후|이번만)/.test(x)); const rq = await after(q.id, q.version); await D.closeDetail(p);
  need({ [`묻지 않음 ${extra}`]: !extra.length, [`알림만 ${rq.reminders}`]: same(rq.reminders, [T_('-PT5M')]) && S.same(S.pick(rq, S.BUNDLE), S.pick(q, S.BUNDLE)), '새 행 0': (await K.count()) === n0 });
  return `날짜 삭제 → [], 새로고침 뒤 「${l1}」, 종일로 다시 → [] / 반복 할 일의 알림만: 대화상자 없음·규칙·날짜 그대로·새 행 0`;
});

const wheelTime = async (half, h, m) => { await btn(p, '확인').waitFor({ timeout: 8000 }); if (await btn(p, '휠로 입력').count()) { await btn(p, '휠로 입력').click(); await sleep(400); } await S.setWheel(p, '오전 오후', half); await S.setWheel(p, '시', h); await S.setWheel(p, '분', m); await btn(p, '확인').click(); await sleep(700); };
const openTime = async () => btn(p, await S.sheetRow(p, '시간')).click();
await check('A47b', async () => {
  const t = await mk('b', day('2027-03-10'));
  await pickerOf(t); await tapRow('하루 일찍'); await ok(); const r0 = await saveClose(t);
  await sheetOf(t); const l0 = await alarmRow(); await shot('A47b-1'); await openTime(); await wheelTime('오후', '04', '00'); const l1 = await alarmRow(); await shot('A47b-2');
  const v = (await row(t.id)).version;
  need({ [`저장 뒤 다시 열면 ${l0}`]: l0 === '알림 하루 일찍', [`✓ 전에 ${l1}`]: l1 === '알림 정각에', '「하루 일찍」 글 없음': !(await S.seen(p, '하루 일찍', 300)), '아직 서버 그대로': v === r0.version });
  const r = await saveClose(t, r0.version); need({ [`✓ 뒤 ${r.reminders}`]: same(r.reminders, [T_('PT0S')]) && wall(r.start_local) === '2027-03-10T16:00:00' });
  return `「${l0}」 → ✓ 전 「${l1}」 → 서버 ${r.reminders}`;
});

await check('A47', async () => {
  const own = { reminders: [T_('-PT5M'), T_('-PT1H30M')] }, out = [];
  // ① 날짜 없음 → 시각 (시트)
  const a = await mk('n', {}); await sheetOf(a); await openTime(); await wheelTime('오전', '09', '00'); const ra = await saveClose(a); need({ [`①없음→시각 ${ra.reminders}`]: same(ra.reminders, [T_('PT0S')]) && !ra.is_all_day });
  // ② 시간 지우기 (직접 고른 것 포함), ③ 다른 시각, ⑤ ✕, ⑥, ⑦
  const b = await mk('clr', at('2027-03-10', '09:00', own)); await sheetOf(b); await btn(p, '시간 지우기').click(); await sleep(500); const lb = await alarmRow(); const rb = await saveClose(b); need({ [`②시간 지우기 ${JSON.stringify(rb.reminders)} (${lb})`]: rb.is_all_day && same(rb.reminders, []) && lb === '알림 없음' });
  const c = await mk('mv', at('2027-03-10', '09:00', own)); await sheetOf(c); await openTime(); await wheelTime('오전', '11', '00'); const rc = await saveClose(c); need({ [`③ ${wall(rc.start_local)} ${rc.reminders}`]: wall(rc.start_local) === '2027-03-10T11:00:00' && same(rc.reminders, own.reminders) });
  const d = await mk('day', {}); await sheetOf(d); await S.dayButton(p, dayOf(0)).click(); const rd = await saveClose(d); need({ [`④ 날짜만 ${JSON.stringify(rd.reminders)}`]: rd.is_all_day && same(rd.reminders, []) });
  const e = await mk('x', day('2027-03-10', { reminders: [T_('-PT15H')] })); await sheetOf(e); await openTime(); await wheelTime('오전', '09', '00'); const le = await alarmRow(); await S.closeSheet(p); const keep = await still(e.id, e.version); const re = await row(e.id); await D.closeDetail(p); need({ [`⑤ ✕ 불변 (✕ 전 ${le})`]: keep && le === '알림 정각에' && same(re.reminders, [T_('-PT15H')]) });
  const f = await mk('add', {}); await sheetOf(f); await openTime(); await wheelTime('오전', '09', '00'); await openPicker(); await tapRow('5분 일찍'); await ok(); const rf = await saveClose(f); need({ [`⑥ ${rf.reminders}`]: same([...rf.reminders].sort(), [T_('-PT5M'), T_('PT0S')]) });
  const g = await mk('zap', {}); await sheetOf(g); await openTime(); await wheelTime('오전', '09', '00'); await btn(p, '알림 지우기').click(); await sleep(500); const lg = await alarmRow(); const rg = await saveClose(g); need({ [`⑦ ${JSON.stringify(rg.reminders)} (${lg})`]: !rg.is_all_day && same(rg.reminders, []) && lg === '알림 없음' });
  out.push('시트 ①②③④⑤⑥⑦');
  // S9 (고급 모드 팝업)
  const h = await mk('s9a', day('2027-03-10', { reminders: [T_('-PT15H')] })), i = await mk('s9b', at('2027-03-10', '09:00', own)), j = await mk('s9c', at('2027-03-10', '09:00', own)), k = await mk('s9d', {});
  await S.openPopup(p, h.title); if (await btn(p, '고급 모드로 전환하기').count()) { await btn(p, '고급 모드로 전환하기').click(); await sleep(600); }
  await btn(p, '13:00').click(); const rh = await after(h.id, h.version);
  await S.openPopup(p, i.title); await btn(p, '시각 없음').click(); const ri = await after(i.id, i.version);
  await S.openPopup(p, j.title); await btn(p, '+60분').click(); const rj = await after(j.id, j.version);
  await S.openPopup(p, k.title); await btn(p, '09:00').click(); const rk = await after(k.id, k.version);
  need({ [`S9 종일→13:00 ${rh.reminders}`]: same(rh.reminders, [T_('PT0S')]), [`S9 시각 없음 ${JSON.stringify(ri.reminders)}`]: ri.is_all_day && same(ri.reminders, []), [`S9 +60분 ${rj.reminders}`]: same(rj.reminders, own.reminders), [`S9 없음→09:00 ${rk.reminders}`]: same(rk.reminders, [T_('PT0S')]) });
  await S.openPopup(p, h.title); await btn(p, '기본 모드로 전환하기').click(); await sleep(500); await S.closePopup(p); out.push('S9 ①②③');
  // 빠른 추가 「오늘 저녁」: 종일 알림을 먼저 고른 뒤
  const title = K.title('eve'); await L.SEL.quickAddOpen(p).click(); await L.SEL.quickAdd(p).waitFor(); await sleep(500); await L.typeIntoAny(p, L.SEL.newItemInput(p), title);
  await S.openSheetFromQuickAdd(p); await openPicker(); await tapRow('하루 일찍'); await ok(); const q1 = await alarmRow(); await btn(p, '오늘 저녁').click(); await sleep(600); const q2 = await alarmRow(); await S.saveSheet(p); await L.SEL.addButton(p).click();
  const ev = (await until(async () => (await R.rest(T, `tasks?select=*&title=eq.${encodeURIComponent(title)}`)).json?.[0], L.SYNC_WAIT, 300)).value; if (ev) K.st.made.push(ev.id);
  await p.keyboard.press('Escape'); await sleep(600);
  need({ [`오늘 저녁 ${q1} → ${q2} → ${ev?.reminders}`]: q1 === '알림 하루 일찍' && q2 === '알림 정각에' && ev && !ev.is_all_day && same(ev.reminders, [T_('PT0S')]) }); out.push('오늘 저녁 ①');
  // 지속 시간 탭 (Pro)
  await setPlan('pro');
  const m = await mk('du1', day('2027-03-10', { reminders: [T_('-PT15H')] })), n = await mk('du2', at('2027-03-10', '09:00', { due_local: '2027-03-10T11:00:00', ...own }));
  const sw = async () => S.rawClick(p, '하루 종일');
  await sheetOf(m); await btn(p, '지속 시간').click(); await sleep(600); const m0 = await alarmRow(); await sw(); const m1 = await alarmRow(); await shot('A47-duration'); const rm = await saveClose(m);
  await sheetOf(n); await btn(p, '지속 시간').click(); await sleep(600); await sw(); const n1 = await alarmRow(); const rn = await saveClose(n);
  need({ [`지속 시간 종일→시각 ${m0}→${m1}→${rm.reminders}`]: m0 === '알림 하루 일찍' && m1 === '알림 정각에' && !rm.is_all_day && same(rm.reminders, [T_('PT0S')]), [`지속 시간 시각→종일 ${n1} ${JSON.stringify(rn.reminders)}`]: n1 === '알림 없음' && rn.is_all_day && same(rn.reminders, []) }); out.push('지속 시간 ①②');
  return out.join(', ');
});

await check('A50', async () => {
  const t = await mk('note', { kind: 'note' }), a = await mk('task', {}), c = await mk('chk', { kind: 'checklist' });
  await D.openDetailByRow(p, t.title, { limit: L.SYNC_WAIT }); const n = await btn(p, '알림').count(); await shot('A50'); need({ [`노트의 「알림」 ${n}`]: n === 1 });
  await btn(p, '알림').click(); if (!(await until(() => S.sheetOpen(p), 6000, 100)).ok) throw new Error('노트 ⏰ 가 달력 시트를 열지 않음'); await sleep(600);
  const sel = await S.selectedDays(p); await shot('A50-sheet'); await openPicker(); const l = await names(); await tapRow('당일에 (09:00)'); await ok(); const r = await saveClose(t);
  need({ [`오늘 선택 ${sel}`]: same(sel, [L.md(dayOf(0))]), [`종일 목록 ${l[1]}`]: l[1] === '당일에 (09:00)', [`저장 ${wall(r.start_local)} ${r.is_all_day} ${r.reminders}`]: wall(r.start_local) === localTs(dayOf(0)) && r.is_all_day && same(r.reminders, [T_('PT9H')]) });
  const cnt = []; for (const x of [a, c]) { await D.openDetailByRow(p, x.title); cnt.push(await btn(p, '알림').count()); await D.closeDetail(p); }
  need({ [`할 일·체크리스트 ${cnt}`]: same(cnt, [0, 0]) });
  return `노트 하나 → 시트(오늘 선택) → ${r.start_local} ${r.reminders}, 할 일·체크리스트 0`;
});

await check('A29', async () => {
  await setPlan('free'); const out = [];
  const t = await mk('lim', at('2027-03-01', '09:00'));
  await pickerOf(t); await tapRow('정각에'); await tapRow('5분 일찍'); await any('30분 일찍').click(); const m1 = await S.seen(p, LIMIT, 2500); await shot('A29');
  const btns = (await L.nodes(p)).filter((x) => x.role === 'button').map(S.label).filter((x) => !/^(Dismiss|Scrim)/.test(x)); await btn(p, '확인').last().click(); await sleep(600);
  const c1 = await checked();
  await openCustom(); await wheels({ 시: '2' }); await btn(p, '완료').click(); const m2 = await S.seen(p, LIMIT, 2500); await btn(p, '확인').last().click(); await sleep(600); const c2 = await checked(); await ok(); const r = await saveClose(t);
  need({ '무료 3번째 안내': m1, [`결제 단추 없음 ${btns}`]: same(btns, ['확인']), [`둘 그대로 ${c1}`]: same(c1, ['정각에', '5분 일찍']), '사용자 설정으로 셋째도 안내': m2 && same(c2, c1), [`서버 ${r.reminders}`]: same([...r.reminders].sort(), [T_('-PT5M'), T_('PT0S')]) }); out.push('무료 2');
  const srv = await R.rest(T, `tasks?id=eq.${t.id}`, { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: JSON.stringify({ reminders: [T_('PT0S'), T_('-PT5M'), T_('-PT30M')] }) });
  need({ [`서버 T3 거절 HTTP ${srv.status} ${srv.json?.message}`]: !srv.ok && /LIMIT_EXCEEDED/.test(srv.text) && (await row(t.id)).reminders.length === 2 }); out.push(`REST 3개 거절 ${srv.status}`);
  // Pro (앱의 스위치)
  await btn(p, '설정').first().click(); await until(async () => S.nodeOf(p, 'Pro 사용', ['switch']), 8000); await sleep(500); await S.rawClick(p, 'Pro 사용'); const on = await until(async () => (await R.rest(T, 'entitlements?select=plan')).json[0].plan === 'pro', 8000); await btn(p, '뒤로').click(); await sleep(1200); need({ '스위치로 Pro': on.ok });
  await pickerOf(t); for (const x of ['30분 일찍', '1시간 일찍', '하루 일찍']) await tapRow(x); const c5 = await checked(); await openCustom(); await wheels({ 시: '2' }); await btn(p, '완료').click(); const m6 = await S.seen(p, LIMIT_HEAD, 2500); await shot('A29-pro'); await btn(p, '확인').last().click(); await sleep(600); const c6 = await checked(); await ok(); const r5 = await saveClose(t, r.version);
  need({ [`Pro 5개 ${c5}`]: same(c5, TIMED5), '6번째 안내': m6 && same(c6, c5), [`서버 ${r5.reminders.length}`]: r5.reminders.length === 5 }); out.push('Pro 5·6번째 안내');
  // 보충 가: 무료로 돌아간 뒤
  await setPlan('free');
  await sheetOf(t); await S.dayButton(p, new Date(2027, 2, 5)).click(); await sleep(400); const rd = await saveClose(t, r5.version); need({ [`날짜 수정은 저장 ${wall(rd.start_local)} ${rd.reminders.length}`]: wall(rd.start_local) === '2027-03-05T09:00:00' && rd.reminders.length === 5 });
  const nt = `${t.title}x`; await D.editTitleViaDetail(p, t.title, nt); const rt = await after(t.id, rd.version); await D.closeDetail(p).catch(() => {}); need({ [`제목 수정은 저장 ${rt.title === nt}`]: rt.title === nt && rt.reminders.length === 5 });
  t.title = nt; await pickerOf(t); await tapRow('하루 일찍'); await tapRow('1시간 일찍'); await btn(p, '확인').click(); const m3 = await S.seen(p, LIMIT, 2500); await shot('A29-back3'); await btn(p, '확인').last().click(); await sleep(600);
  const v3 = (await row(t.id)); need({ '3개로는 안내·서버 그대로': m3 && v3.version === rt.version && (await pickerOpen()) });
  await tapRow('30분 일찍'); await ok(); const r2 = await saveClose(t, rt.version); need({ [`2개로는 저장 ${r2.reminders}`]: same([...r2.reminders].sort(), [T_('-PT5M'), T_('PT0S')]) }); out.push('무료로 돌아가면 제목·날짜 저장, 3개 안내, 2개 저장');
  return out.join(' / ');
});

// 계약 기준이 아니다. 이미 적힌 「낮음」을 실제 웹에서 본다 (sprint-5B-wire.md 낮2·낮4). 결과는 INFO 로만 적고 점수에서 판단한다.
if (!ONLY || ONLY.includes('L')) {
  try {
    await setPlan('pro'); await L.openLoggedIn(p, openFlutter); await sleep(2500); await L.openMenuRow(p, '기본함');
    const t = await mk('l4', at('2027-03-01', '09:00'));
    await sheetOf(t); await btn(p, '지속 시간').click(); await sleep(500); await openPicker(); await tapRow('5분 일찍'); await ok(); await btn(p, '날짜').last().click(); await sleep(500); await shot('L4'); const r = await saveClose(t);
    console.log(`INFO L4 「지속 시간」 에서 알림만 고르고 「날짜」 탭으로 돌아와 ✓ → due ${wall(r.due_local)}, 알림 ${r.reminders}`);
    const u = await mk('l2', at('2027-03-01', '09:00'));
    await pickerOf(u); for (const x of ['정각에', '5분 일찍', '30분 일찍']) await tapRow(x); await ok();
    await ctx.setOffline(true); await sleep(500); await btn(p, '저장').click(); await sleep(1200); await D.closeDetail(p).catch(() => {});
    await R.rpc(T, 'set_plan', { p_new_plan: 'free' }); await ctx.setOffline(false);
    let text = []; await until(async () => { text = (await S.visibleNotices(p)).map((x) => x.match(/죄송합니다[^|]*/)?.[0] ?? x.slice(0, 80)); return text.length > 0; }, 25000, 100);
    await shot('L2'); await sleep(4000); const s = await row(u.id); await sheetOf(u); const l = await alarmRow(); await S.closeSheet(p); await D.closeDetail(p);
    console.log(`INFO L2 오프라인에서 알림 3개 저장 → 무료가 된 뒤 복구: 안내 「${text.join(' | ').slice(0, 200)}」, 서버 알림 ${s.reminders.length}개, 화면 「${l}」`);
  } catch (e) { console.log(`INFO L 보지 못함: ${L.first(e)}`); await shot('L-fail'); }
  await K.clean().catch(() => {});
}
await br.close();
writeFileSync(`${L.ART}/sprint-5B-pageerrors.log`, K.st.pageErrors.join('\n\n') + '\n');
K.say(!K.st.pageErrors.length, '5B-PE', `페이지 예외 ${K.st.pageErrors.length}건 (artifacts/sprint-5B-pageerrors.log)`);
process.exit(K.st.failed ? 1 : 0);
