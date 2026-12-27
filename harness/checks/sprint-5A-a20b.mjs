// 스프린트 5A A20b (평가자 작성, 계약 sprint-5A.md 5장 A20b, 00 §8.3): 저장소가 서로 다른 브라우저 두 개에서
// 일정 묶음이 서버 값으로 돌아갈 때 「다른 기기에서 바뀜」 이 1번 **화면에** 실제로 보이는가.
//   ① 같은 할 일의 상세를 양쪽에 띄운다 ② 1번을 오프라인으로 하고 날짜를 바꾼다(화면은 내 값, 서버는 그대로)
//   ③ 2번 화면에서 **반복만** 바꿔 서버에 반영한다(시각·날짜는 그대로) ④ 1번을 복구한다.
//   판정: 서버의 일정 묶음 전체와 version 이 ③의 값 그대로 + 1번 날짜 줄이 2번과 같음 + 안내가 뷰포트 안에 보임(스크린샷).
// 할 일은 종일·반복 없음으로 만든다: 시각이 있으면 5B 의 알림이 섞이고 필드 단위 충돌로도 안내가 뜰 수 있다.
// 기존 검사 계정(TEST_EMAIL)을 쓴다. 새 가입 없음. 만든 할 일은 끝에 R6(p_skip_trash)로 지운다.
// 출력: `PASS|FAIL|INFO <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
import { randomUUID } from 'node:crypto';
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { chromium } from 'playwright';
import * as S from './sprint-5A-lib.mjs';

const { L, D, BUNDLE, need, pick, same, wall } = S;
const { sleep, until, first, dayOf, localTs, md, ART, SYNC_WAIT } = L;
L.guardOrExit();
const E = L.loadEnv();
const { rest, ins, rpc, userToken } = L.makeRest(E);
const SIGNAL = Number(process.env.SYNC_SIGNAL_LIMIT_MS ?? 5000);
const PRE = 's5a20b-';
let failed = 0;
const pageErrors = [];
const say = (ok, id, m) => { if (!ok) failed++; console.log(`${ok ? 'PASS' : 'FAIL'} ${id} ${m}`); };
const shot = async (p, n) => { await p?.screenshot({ path: join(ART, `sprint-5A-a20b-${n}.png`) }).catch(() => {}); return `harness/checks/artifacts/sprint-5A-a20b-${n}.png`; };

const { token: T } = await userToken(E.email, E.password);
async function purgeMine() {
  const r = await rest(T, `tasks?select=id&title=like.${PRE}*`);
  if (!r.ok) throw new Error(`정리할 행 읽기 HTTP ${r.status}`);
  if (!r.json.length) return 0;
  const x = await rpc(T, 'purge_tasks', { p_task_ids: r.json.map((y) => y.id), p_skip_trash: true });
  if (!x.ok) throw new Error(`R6 HTTP ${x.status}`);
  return r.json.length;
}

const browser = await chromium.launch();
let p1, p2, ctx1;
try {
  await purgeMine();
  const inbox = (await rest(T, 'lists?select=id&is_inbox=eq.true')).json[0];
  const title = `${PRE}${Date.now().toString(36)}`;
  const base = dayOf(1), mine = dayOf(3);
  const id = randomUUID();
  await ins(T, 'tasks', { id, list_id: inbox.id, title, sort_order: -(Date.now() % 1e9), start_local: localTs(base), is_all_day: true, time_zone: Intl.DateTimeFormat().resolvedOptions().timeZone });
  const row = async () => (await rest(T, `tasks?select=*&id=eq.${id}`)).json[0];
  const COLS = [...BUNDLE, 'reminders', 'title', 'status', 'version'];
  const r0 = pick(await row(), COLS);

  ({ ctx: ctx1, p: p1 } = await S.openPage(browser, E, { pageErrors, tag: '1' }));
  ({ p: p2 } = await S.openPage(browser, E, { pageErrors, tag: '2' }));
  const sent = [];
  p1.on('request', (r) => { if (r.url().startsWith(`${E.url}/rest/v1/`) && r.method() !== 'GET') sent.push({ m: r.method(), mine: (r.url() + (r.postData() ?? '')).includes(id) }); });

  // ① 양쪽에 띄운다
  for (const p of [p1, p2]) {
    await L.openMenuRow(p, '기본함');
    await D.openDetailByRow(p, title, { limit: SYNC_WAIT });
  }
  const line0 = await S.dateLine(p1);
  need({ [`① 두 화면의 날짜 줄이 처음 날(${md(base)}): 「${line0}」·「${await S.dateLine(p2)}」`]: line0?.includes(md(base)) && line0 === (await S.dateLine(p2)), '① 1번에 안내가 아직 없음': !(await S.visibleNotices(p1)).length });

  // ② 1번 오프라인, 날짜만 바꾼다
  await ctx1.setOffline(true);
  await sleep(1000);
  await S.openSheetFromDetail(p1);
  await S.pickDay(p1, base, mine);
  await S.saveSheet(p1);
  const local = await until(async () => { const t = await S.dateLine(p1); return t?.includes(md(mine)) ? t : null; }, 3000, 100);
  await shot(p1, '1-offline');
  await sleep(SIGNAL);
  const r1 = pick(await row(), COLS);
  need({ [`② 1번 화면에 내 날짜(${md(mine)})`]: local.ok, '② 끊긴 동안 서버 행이 그대로(아니면 끊기가 듣지 않아 무효)': same(r0, r1) });

  // ③ 2번 화면에서 반복만
  await S.openSheetFromDetail(p2);
  await S.pickRepeat(p2, /^매일$/);
  await S.saveSheet(p2);
  await until(async () => (await row()).repeat_rule, SYNC_WAIT, 200);
  await sleep(1500);
  const r2 = pick(await row(), COLS);
  const line2 = await S.dateLine(p2);
  need({
    [`③ 서버에 「매일」 규칙이 저장됨 ${r2.repeat_rule}`]: /FREQ=DAILY/.test(r2.repeat_rule ?? ''),
    [`③ 날짜·종일·알림은 그대로 ${wall(r2.start_local)}`]: wall(r2.start_local) === localTs(base) && r2.due_local === null && r2.is_all_day === true && same(r2.reminders, r0.reminders),
    '③ version 이 오름': r2.version > r0.version,
    [`③ 2번 날짜 줄에 처음 날과 「매일」: 「${line2}」`]: line2?.includes(md(base)) && line2.includes('매일'),
    '③ 1번은 아직 내 날짜, 안내 없음': (await S.dateLine(p1))?.includes(md(mine)) && !(await S.visibleNotices(p1)).length,
  });

  // ④ 복구. 안내는 1번 화면(상세가 열린 채)에 보여야 한다
  const n0 = sent.length;
  await ctx1.setOffline(false);
  const notice = await until(async () => (await S.visibleNotices(p1)).find((x) => x.includes('다른 기기에서 바뀜')) ?? null, SYNC_WAIT + 5000, 80);
  const pic = await shot(p1, '1-notice');
  const back = await until(async () => (await S.dateLine(p1)) === line2, SYNC_WAIT, 100);
  // 늦게 나가는 내 쓰기가 서버 값을 덮지 않는지 신호 제한만큼 더 본다
  await sleep(SIGNAL);
  const r3 = pick(await row(), COLS);
  const line1 = await S.dateLine(p1);
  const syncErr = (await L.nodes(p1)).filter((n) => /^동기화 오류/.test(n.label || n.all)).length;
  const diff = COLS.filter((c) => !same(r2[c], r3[c]));
  console.log(`INFO A20b 복구 뒤 1번이 이 할 일로 보낸 쓰기 ${sent.slice(n0).filter((x) => x.mine).length}번, 스크린샷 ${pic}`);
  need({
    [`④ 1번 화면에 안내 「다른 기기에서 바뀜」 이 보임(지금 보이는 안내 ${JSON.stringify(await S.visibleNotices(p1))})`]: notice.ok,
    [`④ 서버의 일정 묶음·알림·version 이 ③ 그대로(다른 열 ${diff.join(',')})`]: !diff.length,
    [`④ 1번 날짜 줄이 서버 값: 「${line1}」 (기대 「${line2}」)`]: back.ok && line1 === line2,
    '④ 동기화 오류 줄 없음': !syncErr,
  });
  say(true, 'A20b', `1번 오프라인 ${md(base)}→${md(mine)}, 2번 반복만 「매일」(version ${r0.version}→${r2.version}) → 복구 뒤 ${notice.ms}ms 에 1번 상세에 「${notice.value}」, 묶음 ${BUNDLE.length}열·알림·version 이 서버 값, 1번 날짜 줄 「${line1}」 → ${pic}`);
} catch (e) {
  say(false, 'A20b', `${first(e)} → ${await shot(p1, 'fail-1')}, ${await shot(p2, 'fail-2')}`);
} finally {
  await ctx1?.setOffline(false).catch(() => {});
  await browser.close();
  try { console.log(`INFO A20b 정리한 검사 할 일 ${await purgeMine()}개`); } catch (e) { say(false, 'A20b-CLEAN', `검사 할 일을 지우지 못함: ${first(e)}`); }
}
writeFileSync(join(ART, 'sprint-5A-a20b-pageerrors.log'), pageErrors.join('\n\n') + '\n');
say(!pageErrors.length, 'A20b-PE', `페이지 예외 ${pageErrors.length}건 (artifacts/sprint-5A-a20b-pageerrors.log)`);
process.exit(failed ? 1 : 0);
