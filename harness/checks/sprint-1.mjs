// 스프린트 1 서버 검사 (평가자 작성). 계약 harness/contracts/sprint-1.md 의 REST·Realtime 부분.
// A3·A4·A5·A6·A7·A8·A9·A10·A11·A12·A13·A14·A16·A20·A23·A24·A25·A26·A29·A36·A43·A44·A45·A48·A55·A56·A57(나), (선택) A22,
// 1회차 평가 필수 수정 재현 F1(받은편지함 표시 변경)·F2(하루 업로드 서버 시각).
// - 사용자처럼 부른다: anon 키 + 사용자 토큰(계정 A = TEST_EMAIL, 계정 C = TEST_EMAIL_2)으로 REST·저장소·Realtime 을 부른다.
// - service role 키를 쓰지 않는다. 비밀값·토큰을 출력하지 않는다. 서버에 닿기 전에 guard.sh 를 부른다.
// - 만든 행·파일은 끝에 지운다. 요금제(set_plan)와 user_settings 는 원래 값으로 되돌린다. 새 가입은 SPRINT1_SIGNUP=1 일 때만.
// - SQL 테스트와 마이그레이션 반영은 이 파일에서 부르지 않는다 (run-all.sh 규칙). 평가자가 따로 부른다.
// 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1. 응답 본문은 artifacts/sprint-1-rest.json 에만 남긴다.
import { execFileSync } from 'node:child_process';
import { writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomUUID } from 'node:crypto';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..', '..');
const ART = join(HERE, 'artifacts');
mkdirSync(ART, { recursive: true });

try {
  execFileSync('bash', [join(HERE, 'guard.sh')], { stdio: ['ignore', 'ignore', 'inherit'] });
} catch {
  console.log('FAIL G0 guard.sh 가 중단시킴 — 서버 검사를 하지 않음');
  process.exit(1);
}

function envFrom(file, key) {
  return execFileSync('bash', ['-c', '. "$1"; env_value "$2" "$3"', '_', join(HERE, 'env.sh'), file, key], { encoding: 'utf8' });
}
const E = {
  url: (process.env.SUPABASE_URL || envFrom(join(ROOT, 'app/.env.test'), 'SUPABASE_URL')).replace(/\/$/, ''),
  anon: process.env.SUPABASE_ANON_KEY || envFrom(join(ROOT, 'app/.env.test'), 'SUPABASE_ANON_KEY'),
  a: [process.env.TEST_EMAIL || envFrom(join(ROOT, '.env.test'), 'TEST_EMAIL'),
      process.env.TEST_PASSWORD || envFrom(join(ROOT, '.env.test'), 'TEST_PASSWORD')],
  c: [process.env.TEST_EMAIL_2 || envFrom(join(ROOT, '.env.test'), 'TEST_EMAIL_2'),
      process.env.TEST_PASSWORD_2 || envFrom(join(ROOT, '.env.test'), 'TEST_PASSWORD_2')],
};

// --- 결과 ------------------------------------------------------------------
const results = new Map(); // id -> {ok, msgs}
const log = [];
function check(id, ok, msg) {
  const r = results.get(id) ?? { ok: true, msgs: [] };
  r.ok = r.ok && !!ok;
  if (!ok) r.msgs.push(msg);
  else if (r.msgs.length === 0) r.okmsg = r.okmsg ?? msg;
  results.set(id, r);
  return !!ok;
}
function note(id, msg) { const r = results.get(id) ?? { ok: true, msgs: [] }; r.okmsg = msg; results.set(id, r); }

// --- HTTP -------------------------------------------------------------------
const tokens = {}; // 이름 -> 접근 토큰 (출력하지 않는다)
async function req(method, path, who, body, extra = {}) {
  const tok = who ? tokens[who] : E.anon;
  const headers = { apikey: E.anon, Authorization: `Bearer ${tok}`, ...extra };
  if (body !== undefined && !headers['Content-Type']) headers['Content-Type'] = 'application/json';
  const r = await fetch(E.url + path, {
    method, headers,
    body: body === undefined ? undefined : (typeof body === 'string' || body instanceof Uint8Array ? body : JSON.stringify(body)),
  });
  const text = await r.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* 본문이 JSON 이 아님 */ }
  const out = { status: r.status, json, text: text.slice(0, 2000), range: r.headers.get('content-range') };
  log.push({ method, path: path.replace(/[0-9a-f-]{36}/g, '<id>'), who: who ?? 'anon', status: r.status, body: text.slice(0, 600) });
  return out;
}
const rep = { Prefer: 'return=representation' };
const ins = (who, tbl, rows, extra = {}) => req('POST', `/rest/v1/${tbl}`, who, rows, { ...rep, ...extra });
const sel = (who, tbl, q) => req('GET', `/rest/v1/${tbl}?${q}`, who);
const upd = (who, tbl, q, patch) => req('PATCH', `/rest/v1/${tbl}?${q}`, who, patch, rep);
const del = (who, tbl, q) => req('DELETE', `/rest/v1/${tbl}?${q}`, who, undefined, rep);
const rpc = (who, fn, args) => req('POST', `/rest/v1/rpc/${fn}`, who, args ?? {});
const isErr = (r, status, code) => r.status === status && r.json && r.json.message === code;
const details = (r) => { try { return typeof r.json?.details === 'string' ? JSON.parse(r.json.details) : r.json?.details; } catch { return null; } };
const sameDetails = (r, obj) => { const d = details(r); return !!d && Object.keys(obj).every((k) => d[k] === obj[k]); };
const sleep = (ms) => new Promise((res) => setTimeout(res, ms));
const short = (r) => `HTTP ${r.status}${r.json?.message ? ' ' + r.json.message : ''}${r.json?.code ? ' (' + r.json.code + ')' : ''}`;

async function login(name, [email, password]) {
  if (!email || !password) return null;
  const r = await fetch(E.url + '/auth/v1/token?grant_type=password', {
    method: 'POST', headers: { apikey: E.anon, 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password }),
  });
  const j = await r.json().catch(() => ({}));
  if (!j.access_token) return null;
  tokens[name] = j.access_token;
  return j.user.id;
}

// --- 정리 대상 ---------------------------------------------------------------
const made = { A: [], C: [] }; // [table, id]
const madeObjects = []; // [who, path]
const track = (who, tbl, rows) => { for (const r of rows ?? []) if (r?.id) made[who].push([tbl, r.id]); return rows; };

// 행 수 (A48). deletions 는 지울 때마다 늘어서 뺀다.
const COUNT_TABLES = ['profiles', 'entitlements', 'user_settings', 'list_groups', 'lists', 'tags', 'tasks', 'checklist_items',
  'attachments', 'focus_records', 'focus_segments', 'sort_orders', 'pins'];
async function counts(who) {
  const out = {};
  for (const t of COUNT_TABLES) {
    const r = await req('GET', `/rest/v1/${t}?select=id&limit=1`, who, undefined, { Prefer: 'count=exact' });
    out[t] = r.range ? r.range.split('/')[1] : `HTTP ${r.status}`;
  }
  return out;
}

// --- 00 §2.1~§2.3 의 열 (평가자가 docs/00-shared-backend.md 에서 옮김) ---------------------
const COMMON = ['id', 'user_id', 'created_at', 'updated_at', 'changed_at', 'version'];
const COLS = {
  profiles: ['display_name'],
  entitlements: ['plan', 'pro_expires_at', 'month_grid_trial_ends_at'],
  plan_limits: ['plan'],
  user_settings: ['data'],
  list_groups: ['name', 'sort_order'],
  lists: ['name', 'color', 'group_id', 'is_closed', 'is_inbox', 'view_mode', 'smart_list_mode', 'group_by', 'sort_by', 'sort_dir', 'sort_order'],
  tags: ['name', 'color', 'sort_order'],
  tasks: ['list_id', 'parent_id', 'repeat_origin_id', 'title', 'content', 'kind', 'tags', 'priority', 'progress', 'start_local', 'due_local',
    'time_zone', 'is_all_day', 'is_floating', 'repeat_rule', 'repeat_basis', 'repeat_first_date', 'ex_dates', 'reminders', 'next_occurrence_at',
    'status', 'completed_at', 'deleted_at', 'is_collapsed', 'pinned_at', 'sort_order'],
  checklist_items: ['task_id', 'title', 'is_checked', 'sort_order', 'is_all_day', 'start_local', 'time_zone', 'completed_at', 'deleted_at'],
  attachments: ['task_id', 'file_name', 'mime_type', 'size', 'description', 'storage_path', 'deleted_at'],
  focus_records: ['task_id', 'type', 'start_at', 'end_at', 'paused_ms', 'adjust_ms', 'note', 'pomo_state', 'state', 'duration_ms', 'deleted_at'],
  focus_segments: ['record_id', 'start_at', 'end_at', 'task_id'],
  sort_orders: ['view_key', 'task_id', 'sort_order'],
  pins: ['position', 'type', 'ref_id'],
  deletions: ['table_name', 'row_id', 'deleted_at'],
};

const T0 = Date.now();
let A = null, C = null;
let settingsBefore = null;
let before = null, beforeC = null;
let planChanged = { A: false, C: false };

async function main() {
  A = await login('A', E.a);
  C = await login('C', E.c);
  if (!A) { console.log('FAIL G1 계정 A(TEST_EMAIL) 로그인 실패 — 서버 검사를 하지 않음'); process.exit(1); }
  if (!C) check('H6', false, '계정 C(TEST_EMAIL_2) 로그인 실패 — C 가 필요한 기준은 확인 불가(사람 대기)');
  before = await counts('A');
  if (C) beforeC = await counts('C');

  const inboxA = (await sel('A', 'lists', 'select=id&is_inbox=eq.true')).json?.[0]?.id;
  const inboxC = C ? (await sel('C', 'lists', 'select=id&is_inbox=eq.true')).json?.[0]?.id : null;

  // ---------------- A3·A4: 15개 테이블 조회와 열 ----------------
  for (const [t, cols] of Object.entries(COLS)) {
    const all = (t === 'plan_limits' ? ['created_at', 'updated_at', 'changed_at', 'version'] : COMMON).concat(cols);
    const r = await sel('A', t, `select=${all.join(',')}&limit=1`);
    check('A3', r.status === 200 && Array.isArray(r.json), `${t} 조회 ${short(r)}`);
    if (t !== 'plan_limits') check('A4', r.status === 200, `${t} 공통 열 조회 ${short(r)}`);
  }
  const plId = await sel('A', 'plan_limits', 'select=id&limit=1');
  check('A4', plId.status === 400, `plan_limits 에 id 열이 없어야 함(Q22) ${short(plId)}`);
  note('A3', '15개 테이블 사용자 토큰 조회 200, 00 §2.2·§2.3 열 이름 전부 선택 가능');
  note('A4', '14개 테이블 공통 열 6개, plan_limits 는 id·user_id 없이 키 plan (Q22)');

  // ---------------- A6: plan_limits 값 ----------------
  {
    const r = await sel('A', 'plan_limits', 'select=*&order=plan');
    const want = {
      free: { max_lists: 9, max_tasks_per_list: 99, max_checklist_items: 19, max_uploads_per_day: 1, max_reminders: 2, max_attachments: 20, max_subtask_depth: 5 },
      pro: { max_lists: 299, max_tasks_per_list: 999, max_checklist_items: 199, max_uploads_per_day: 199, max_reminders: 5, max_attachments: 20, max_subtask_depth: 5 },
    };
    const rows = Object.fromEntries((r.json ?? []).map((x) => [x.plan, x]));
    const ok = r.status === 200 && r.json?.length === 2 &&
      Object.entries(want).every(([p, w]) => rows[p] && Object.entries(w).every(([k, v]) => rows[p][k] === v));
    check('A6', ok, `plan_limits 값이 spec §4.1 과 다름 → artifacts/sprint-1-rest.json`);
    note('A6', 'free 9/99/19/1/2/20/5, pro 299/999/199/199/5/20/5 (사용자 토큰으로 읽힘)');
  }

  // ---------------- A23: 기존 계정 보충 ----------------
  {
    const p = await sel('A', 'profiles', 'select=id');
    const e = await sel('A', 'entitlements', 'select=plan,user_id');
    const s = await sel('A', 'user_settings', 'select=id,data,version');
    const l = await sel('A', 'lists', 'select=id&is_inbox=eq.true');
    check('A23', p.json?.length === 1 && e.json?.length === 1 && s.json?.length === 1 && l.json?.length === 1,
      `TEST_EMAIL 의 보충 행 수 profiles ${p.json?.length} entitlements ${e.json?.length} user_settings ${s.json?.length} 받은편지함 ${l.json?.length}`);
    check('A23', e.json?.[0]?.plan === 'free', `TEST_EMAIL entitlements.plan 이 free 가 아님(${e.json?.[0]?.plan})`);
    const pa = await rpc('A', 'provision_user_defaults', { p_user: A });
    const pn = await rpc(null, 'provision_user_defaults', { p_user: A });
    check('A23', pa.status >= 400 && pn.status >= 400, `보충 함수가 REST 로 불림: 사용자 ${pa.status}, anon ${pn.status}`);
    note('A23', `기존 계정에 profiles·entitlements(free)·user_settings·받은편지함 각 1행, 보충 함수 REST 호출 거절(사용자 ${pa.status}, anon ${pn.status})`);
    settingsBefore = s.json?.[0] ?? null;
  }

  // ---------------- A5: priority ----------------
  for (const p of [0, 1, 3, 5]) {
    const r = await ins('A', 'tasks', { list_id: inboxA, title: `S1 우선순위 ${p}`, priority: p });
    track('A', 'tasks', r.json);
    check('A5', r.status === 201, `priority ${p} 넣기 ${short(r)}`);
  }
  for (const p of [2, 4, -1, 6]) {
    const r = await ins('A', 'tasks', { list_id: inboxA, title: `S1 우선순위 ${p}`, priority: p });
    if (r.status === 201) track('A', 'tasks', r.json);
    check('A5', r.status === 400 && r.json?.code === '23514', `priority ${p} 가 거절되지 않음 ${short(r)}`);
  }
  note('A5', 'priority 0·1·3·5 는 201, 2·4·−1·6 은 400 (23514 검사 제약)');

  // ---------------- A12: T1 ----------------
  {
    const r = await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T1' });
    const t = track('A', 'tasks', r.json)?.[0];
    check('A12', t?.version === 1, `넣을 때 version ${t?.version}`);
    await sleep(50);
    const u1 = (await upd('A', 'tasks', `id=eq.${t.id}`, { title: 'S1 T1 고침' })).json?.[0];
    check('A12', u1?.version === 2 && u1.changed_at !== t.changed_at && u1.updated_at !== t.updated_at,
      `제목 수정: version ${u1?.version}, changed_at 바뀜 ${u1?.changed_at !== t.changed_at}, updated_at 바뀜 ${u1?.updated_at !== t.updated_at}`);
    await sleep(50);
    const u2 = (await upd('A', 'tasks', `id=eq.${t.id}`, { is_collapsed: true })).json?.[0];
    check('A12', u2?.version === 3 && u2.changed_at !== u1.changed_at && u2.updated_at === u1.updated_at,
      `접힘만 수정: version ${u2?.version}, changed_at 바뀜 ${u2?.changed_at !== u1?.changed_at}, updated_at 그대로 ${u2?.updated_at === u1?.updated_at}`);
    const fake = await upd('A', 'tasks', `id=eq.${t.id}`, { version: 100 });
    check('A12', fake.json?.[0]?.version === 4, `클라이언트가 보낸 version 이 이김(${fake.json?.[0]?.version})`);
    note('A12', '넣기 version 1, 제목 수정 → version 2·changed_at·updated_at 갱신, is_collapsed 만 → version 3·changed_at 갱신·updated_at 그대로, 보낸 version 무시');
  }

  // ---------------- A13·A56(나): T2 ----------------
  {
    const L = track('A', 'lists', (await ins('A', 'lists', { name: 'S1 T2 목록' })).json)?.[0];
    const mk = async (title) => track('A', 'tasks', (await ins('A', 'tasks', { list_id: L.id, title })).json)?.[0];
    const t1 = await mk('S1 T2 닫힌 목록 할 일');
    const t2 = await mk('S1 T2 휴지통+닫힌');
    const t3 = await mk('S1 T2 휴지통');
    const parentX = await mk('S1 T2 다른 부모');
    await upd('A', 'tasks', `id=eq.${t3.id}`, { deleted_at: new Date().toISOString() });
    const e1 = await upd('A', 'tasks', `id=eq.${t3.id}`, { title: '고침' });
    check('A13', isErr(e1, 403, 'IN_TRASH'), `휴지통 할 일 제목 수정 → ${short(e1)} (기대 403 IN_TRASH)`);
    const e1p = await upd('A', 'tasks', `id=eq.${t3.id}`, { parent_id: parentX.id });
    check('A56', isErr(e1p, 403, 'IN_TRASH'), `휴지통 할 일 parent_id 만 수정 → ${short(e1p)} (기대 403 IN_TRASH)`);
    const rs = await upd('A', 'tasks', `id=eq.${t3.id}`, { deleted_at: null });
    check('A13', rs.status === 200 && rs.json?.[0]?.deleted_at === null, `deleted_at 만 비우는 복원 → ${short(rs)}`);
    await upd('A', 'tasks', `id=eq.${t2.id}`, { deleted_at: new Date().toISOString() });
    const cl = await upd('A', 'lists', `id=eq.${L.id}`, { is_closed: true });
    check('A13', cl.status === 200, `목록 보관 ${short(cl)}`);
    const e2 = await upd('A', 'tasks', `id=eq.${t1.id}`, { title: '고침' });
    check('A13', isErr(e2, 403, 'LIST_CLOSED'), `닫힌 목록 할 일 제목 수정 → ${short(e2)} (기대 403 LIST_CLOSED)`);
    const e3 = await upd('A', 'tasks', `id=eq.${t2.id}`, { title: '고침' });
    check('A13', isErr(e3, 403, 'IN_TRASH'), `휴지통 + 닫힌 목록 → ${short(e3)} (기대 IN_TRASH 먼저)`);
    // A57(가) 대표: 열린 목록의 할 일을 닫힌 목록으로 옮기기
    const ib = track('A', 'tasks', (await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T2 옮길 할 일' })).json)?.[0];
    const mv2 = await upd('A', 'tasks', `id=eq.${ib.id}`, { list_id: L.id });
    check('A57', isErr(mv2, 403, 'LIST_CLOSED'), `열린 목록 할 일을 닫힌 목록으로 옮기기 → ${short(mv2)} (기대 LIST_CLOSED, Q21 (8))`);
    note('A13', '휴지통 403 IN_TRASH, 닫힌 목록 403 LIST_CLOSED, 둘 다면 IN_TRASH, deleted_at 만 비우는 복원 200');
  }

  // ---------------- A14: T3 ----------------
  {
    const c = track('A', 'tasks', (await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T3 본문', content: 'a\r\nb\rc' })).json)?.[0];
    check('A14', c?.content === 'a\nb\nc', `본문 줄바꿈 정리 결과 ${JSON.stringify(c?.content)}`);
    const r2 = track('A', 'tasks', (await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T3 알림 2', start_local: '2026-11-10T09:00:00', reminders: ['-PT0S', '-PT5M'] })).json)?.[0];
    check('A14', r2?.reminders?.length === 2, `알림 2개 넣기 ${r2?.reminders?.length}`);
    const cleared = (await upd('A', 'tasks', `id=eq.${r2.id}`, { start_local: null })).json?.[0];
    check('A14', Array.isArray(cleared?.reminders) && cleared.reminders.length === 0, `시작일을 비운 뒤 알림 ${JSON.stringify(cleared?.reminders)}`);
    const three = await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T3 알림 3', start_local: '2026-11-10T09:00:00', reminders: ['-PT0S', '-PT5M', '-PT10M'] });
    if (three.status === 201) track('A', 'tasks', three.json);
    check('A14', isErr(three, 422, 'LIMIT_EXCEEDED') && sameDetails(three, { limit: 2, attempted: 3 }), `무료 알림 3개 → ${short(three)} ${three.json?.details ?? ''}`);
    const sp = await rpc('A', 'set_plan', { p_new_plan: 'pro' });
    planChanged.A = true;
    check('A43', sp.status === 200 && sp.json?.plan === 'pro', `set_plan(pro) ${short(sp)}`);
    const ent = await sel('A', 'entitlements', 'select=plan');
    check('A43', ent.json?.[0]?.plan === 'pro', `set_plan 뒤 entitlements.plan ${ent.json?.[0]?.plan}`);
    const five = await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T3 Pro 알림 5', start_local: '2026-11-10T09:00:00', reminders: ['-PT0S', '-PT5M', '-PT10M', '-PT15M', '-PT30M'] });
    track('A', 'tasks', five.status === 201 ? five.json : []);
    check('A14', five.status === 201, `Pro 알림 5개 → ${short(five)}`);
    check('A43', five.status === 201, `Pro 로 바꾼 뒤 알림 5개 넣기 ${short(five)}`);
    const six = await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T3 Pro 알림 6', start_local: '2026-11-10T09:00:00', reminders: ['-PT0S', '-PT5M', '-PT10M', '-PT15M', '-PT30M', '-PT1H'] });
    if (six.status === 201) track('A', 'tasks', six.json);
    check('A14', isErr(six, 422, 'LIMIT_EXCEEDED') && sameDetails(six, { limit: 5, attempted: 6 }), `Pro 알림 6개 → ${short(six)}`);
    const back = await rpc('A', 'set_plan', { p_new_plan: 'free' });
    if (back.status === 200) planChanged.A = false;
    check('A43', back.status === 200 && (await sel('A', 'entitlements', 'select=plan')).json?.[0]?.plan === 'free', `set_plan(free) 로 되돌리기 ${short(back)}`);
    const gold = await rpc('A', 'set_plan', { p_new_plan: 'gold' });
    check('A43', isErr(gold, 400, 'VALIDATION'), `set_plan(gold) → ${short(gold)} (기대 400 VALIDATION)`);
    note('A43', 'set_plan(pro) → entitlements.plan pro·알림 5개 통과, set_plan(free) 로 되돌림, gold → 400 VALIDATION (남의 행 변경 불가는 A9·SQL)');
    const empty = await ins('A', 'tasks', { list_id: inboxA, title: '' });
    track('A', 'tasks', empty.status === 201 ? empty.json : []);
    check('A14', empty.status === 201, `빈 제목 넣기 ${short(empty)}`);
    const badRule = await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T3 규칙', repeat_rule: 'FREQ=FORTNIGHTLY' });
    if (badRule.status === 201) track('A', 'tasks', badRule.json);
    check('A14', isErr(badRule, 400, 'VALIDATION'), `잘못된 repeat_rule → ${short(badRule)} (기대 400 VALIDATION)`);
    const okRule = await ins('A', 'tasks', { list_id: inboxA, title: 'S1 T3 규칙 2', repeat_rule: 'ERULE:NAME=CUSTOM;BYDATE=20261021,20261028' });
    track('A', 'tasks', okRule.status === 201 ? okRule.json : []);
    check('A14', okRule.status === 201, `ERULE CUSTOM 규칙 넣기 ${short(okRule)}`);
    note('A14', '\\r\\n·\\r → \\n, 시작일 비우면 알림 빈 배열, 무료 3개째 422 (limit 2, attempted 3), Pro 5개 통과·6개째 422, 빈 제목 201, 틀린 규칙 400 VALIDATION');
  }

  // ---------------- A16·A55·A49(대표): T5 ----------------
  let L5 = null;
  {
    L5 = track('A', 'lists', (await ins('A', 'lists', { name: 'S1 T5 목록' })).json)?.[0];
    if (!L5) { check('A16', false, '목록을 만들지 못함 (T21 한도?)'); }
    else {
      const rows = Array.from({ length: 97 }, (_, i) => ({ list_id: L5.id, title: `S1 T5 ${i + 1}` }));
      const bulk = await ins('A', 'tasks', rows);
      track('A', 'tasks', bulk.json);
      check('A16', bulk.status === 201 && bulk.json?.length === 97, `미완료 97개 만들기 ${short(bulk)}`);
      const done = await ins('A', 'tasks', { list_id: L5.id, title: 'S1 T5 완료', status: 'completed', completed_at: new Date().toISOString() });
      track('A', 'tasks', done.json);
      const n98 = await ins('A', 'tasks', { list_id: L5.id, title: 'S1 T5 98번째' });
      track('A', 'tasks', n98.json);
      check('A16', n98.status === 201, `97 + 1 넣기 → ${short(n98)} (기대 201, 98 < 99)`);
      const n99 = await ins('A', 'tasks', { list_id: L5.id, title: 'S1 T5 99번째' });
      if (n99.status === 201) track('A', 'tasks', n99.json);
      check('A16', isErr(n99, 422, 'LIMIT_EXCEEDED') && sameDetails(n99, { limit: 99, attempted: 99 }) && n99.json?.code === 'PT422',
        `98 + 1 넣기 → ${short(n99)} details ${n99.json?.details ?? ''} (기대 422, message LIMIT_EXCEEDED, details limit 99 attempted 99)`);
      const done2 = await ins('A', 'tasks', { list_id: L5.id, title: 'S1 T5 완료 2', status: 'completed', completed_at: new Date().toISOString() });
      track('A', 'tasks', done2.json);
      check('A49', done2.status === 201, `미완료 98개 목록에 완료 상태 넣기 → ${short(done2)} (기대 201)`);
      // A55: 같은 ID 재전송은 무시, 새 ID 는 거절
      const existing = bulk.json?.[0]?.id;
      const again = await req('POST', '/rest/v1/tasks?on_conflict=id', 'A', { id: existing, list_id: L5.id, title: '재전송' },
        { Prefer: 'resolution=ignore-duplicates,return=representation' });
      check('A55', again.status === 201 && Array.isArray(again.json) && again.json.length === 0, `같은 ID 재전송 → ${short(again)} 행 ${again.json?.length}`);
      const cnt = await req('GET', `/rest/v1/tasks?select=id&list_id=eq.${L5.id}&status=eq.open&deleted_at=is.null`, 'A', undefined, { Prefer: 'count=exact' });
      check('A55', cnt.range?.endsWith('/98'), `재전송 뒤 미완료 수 ${cnt.range}`);
      const keep = await sel('A', 'tasks', `select=title&id=eq.${existing}`);
      check('A55', keep.json?.[0]?.title === 'S1 T5 1', `재전송이 기존 행을 바꿈 (${keep.json?.[0]?.title})`);
      const fresh = await req('POST', '/rest/v1/tasks?on_conflict=id', 'A', { id: randomUUID(), list_id: L5.id, title: '새 ID' },
        { Prefer: 'resolution=ignore-duplicates,return=representation' });
      if (fresh.status === 201) track('A', 'tasks', fresh.json);
      check('A55', isErr(fresh, 422, 'LIMIT_EXCEEDED'), `같은 상황에서 새 ID → ${short(fresh)} (기대 422)`);
      note('A16', '무료 일반 목록 97 + 1 → 201, 98 + 1 → 422 {code PT422, message LIMIT_EXCEEDED, details {"limit":99,"attempted":99}}, 완료 할 일은 세지 않음');
      note('A55', '한도에 이른 목록에서 같은 ID 재전송(on_conflict=id, ignore-duplicates) → 201 [] 이고 행 수 98 그대로, 새 ID 는 422');
      note('A49', '(대표) 미완료 98개 목록에 완료 상태 할 일 넣기 201');
    }
  }

  // ---------------- A20: T7 ----------------
  if (settingsBefore) {
    const base = settingsBefore.data ?? {};
    const put = async (m) => (await upd('A', 'user_settings', `id=eq.${settingsBefore.id}`, { data: { ...base, focus: { ...(base.focus ?? {}), focusMinutes: m } } })).json?.[0]?.data?.focus?.focusMinutes;
    const v3 = await put(3), v5 = await put(5), v600 = await put(600);
    check('A20', v3 === 5 && v5 === 5 && v600 === 600, `focusMinutes 3→${v3}, 5→${v5}, 600→${v600}`);
    const restore = await upd('A', 'user_settings', `id=eq.${settingsBefore.id}`, { data: base });
    check('A20', restore.status === 200 && JSON.stringify(restore.json?.[0]?.data) === JSON.stringify(base), `user_settings 되돌리기 ${short(restore)}`);
    note('A20', 'focusMinutes 3 → 응답 5, 5 → 5, 600 → 600 (원래 data 로 되돌림)');
  } else check('A20', false, 'user_settings 행을 읽지 못함');

  // ---------------- A25·A36(대표): T10, R7 ----------------
  {
    const d1 = await del('A', 'lists', `id=eq.${inboxA}`);
    check('A25', isErr(d1, 409, 'CANNOT_DELETE_INBOX'), `받은편지함 직접 삭제 → ${short(d1)} (기대 409 CANNOT_DELETE_INBOX)`);
    const d2 = await rpc('A', 'delete_list', { p_list_id: inboxA });
    check('A25', isErr(d2, 409, 'CANNOT_DELETE_INBOX'), `받은편지함 delete_list → ${short(d2)}`);
    const still = await sel('A', 'lists', `select=id&id=eq.${inboxA}`);
    check('A25', still.json?.length === 1, '받은편지함이 남아 있지 않음');
    const L = track('A', 'lists', (await ins('A', 'lists', { name: 'S1 R7 목록' })).json)?.[0];
    const p = track('A', 'tasks', (await ins('A', 'tasks', { list_id: L.id, title: 'S1 R7 부모' })).json)?.[0];
    const ch = track('A', 'tasks', (await ins('A', 'tasks', { list_id: L.id, title: 'S1 R7 하위', parent_id: p.id })).json)?.[0];
    const d3 = await rpc('A', 'delete_list', { p_list_id: L.id, p_expected_version: L.version });
    const gone = await sel('A', 'lists', `select=id&id=eq.${L.id}`);
    const tt = await sel('A', 'tasks', `select=id,deleted_at,parent_id,list_id&id=in.(${p.id},${ch.id})`);
    check('A25', d3.status === 200 && gone.json?.length === 0, `일반 목록 delete_list → ${short(d3)}, 남은 행 ${gone.json?.length}`);
    check('A36', tt.json?.length === 2 && tt.json.every((x) => x.deleted_at && x.parent_id === null && x.list_id === L.id),
      `R7 뒤 할 일: ${JSON.stringify(tt.json?.map((x) => [!!x.deleted_at, x.parent_id === null, x.list_id === L.id]))}`);
    note('A25', '받은편지함 직접 삭제·delete_list 모두 409 CANNOT_DELETE_INBOX 이고 남음, 일반 목록은 지워짐');
    note('A36', '(대표) delete_list 뒤 안의 할 일 2개 모두 휴지통, parent_id null, list_id 그대로');
  }

  // ---------------- A26·A57(나): T21 ----------------
  {
    const cur = await req('GET', '/rest/v1/lists?select=id&is_closed=eq.false&is_inbox=eq.false', 'A', undefined, { Prefer: 'count=exact' });
    const n = Number(cur.range?.split('/')[1] ?? NaN);
    if (!(n <= 9)) check('A26', false, `TEST_EMAIL 의 보관 안 한 일반 목록 수를 알 수 없음 (${cur.range})`);
    else {
      const need = 9 - n;
      if (need > 0) {
        const r = await ins('A', 'lists', Array.from({ length: need }, (_, i) => ({ name: `S1 T21 ${i + 1}` })));
        track('A', 'lists', r.json);
        check('A26', r.status === 201 && r.json?.length === need, `일반 목록 ${n} → 9 채우기 ${short(r)}`);
      }
      const tenth = await ins('A', 'lists', { name: 'S1 T21 10번째' });
      if (tenth.status === 201) track('A', 'lists', tenth.json);
      check('A26', isErr(tenth, 422, 'LIMIT_EXCEEDED') && sameDetails(tenth, { limit: 9, attempted: 10 }), `10번째 목록 → ${short(tenth)} ${tenth.json?.details ?? ''}`);
      const none = await sel('A', 'lists', 'select=id&name=eq.S1 T21 10번째');
      check('A26', none.json?.length === 0, '거절된 10번째 목록 행이 생김');
      const closed = await ins('A', 'lists', { name: 'S1 T21 보관으로 넣기', is_closed: true });
      track('A', 'lists', closed.json);
      check('A57', closed.status === 201, `일반 9개에서 is_closed=true 로 넣기 → ${short(closed)} (기대 201)`);
      note('A26', `(대표) 받은편지함 + 일반 ${n}개였던 TEST_EMAIL 을 9개로 채운 뒤 10번째 422 {"limit":9,"attempted":10}, 행 없음`);
      // F1 (1회차 평가 필수 수정): 받은편지함 표시를 일반 쓰기로 끄거나 켜서 T10·T21 을 우회하지 못한다 (00 §8.4, Q27 (9))
      const off = await upd('A', 'lists', `id=eq.${inboxA}`, { is_inbox: false });
      check('F1', isErr(off, 400, 'VALIDATION'), `받은편지함 is_inbox 끄기 → ${short(off)} (기대 400 VALIDATION)`);
      const fake = await ins('A', 'lists', { name: 'S1 F1 가짜 받은편지함', is_inbox: true });
      if (fake.status === 201) track('A', 'lists', fake.json);
      check('F1', isErr(fake, 400, 'VALIDATION'), `일반 9개에서 is_inbox=true 로 넣기 → ${short(fake)} (기대 400 VALIDATION)`);
      const anyReg = made.A.filter(([t]) => t === 'lists').map(([, x]) => x).at(-1);
      const on = await upd('A', 'lists', `id=eq.${anyReg}`, { is_inbox: true });
      check('F1', isErr(on, 400, 'VALIDATION'), `일반 목록 is_inbox 켜기 → ${short(on)} (기대 400 VALIDATION)`);
      const ups = await req('POST', '/rest/v1/lists?on_conflict=id', 'A', { id: inboxA, name: '받은편지함', is_inbox: false },
        { Prefer: 'resolution=merge-duplicates,return=representation' });
      check('F1', ups.status >= 400, `upsert(merge) 로 받은편지함 is_inbox 끄기 → ${short(ups)} (기대 거절)`);
      const inb = await sel('A', 'lists', 'select=id,is_inbox&is_inbox=eq.true');
      const reg = await req('GET', '/rest/v1/lists?select=id&is_closed=eq.false&is_inbox=eq.false', 'A', undefined, { Prefer: 'count=exact' });
      check('F1', inb.json?.length === 1 && inb.json[0].id === inboxA, `시도 뒤 받은편지함(is_inbox true) ${inb.json?.length}개, 원래 행인지 ${inb.json?.[0]?.id === inboxA}`);
      check('F1', reg.range?.endsWith('/9'), `시도 뒤 보관 안 한 일반 목록 수 ${reg.range} (기대 9)`);
      const d10 = await del('A', 'lists', `id=eq.${inboxA}`);
      check('F1', isErr(d10, 409, 'CANNOT_DELETE_INBOX'), `시도 뒤 받은편지함 지우기 → ${short(d10)}`);
      note('F1', '받은편지함 is_inbox 끄기·is_inbox=true 넣기·일반 목록 켜기·upsert 로 끄기 모두 거절, 받은편지함 true 1개 그대로, 일반 9개 그대로, 지우기 409');
      // 뒤의 검사가 목록을 더 만들 수 있게 바로 지운다
      const mine = made.A.filter(([t]) => t === 'lists').map(([, x]) => x);
      const s21 = (await sel('A', 'lists', `select=id,name&id=in.(${mine.join(',')})`)).json ?? [];
      const ids = s21.filter((x) => x.name.startsWith('S1 T21')).map((x) => x.id);
      if (ids.length) await del('A', 'lists', `id=in.(${ids.join(',')})`);
    }
    note('A57', '(대표) 닫힌 목록으로 옮기기 403 LIST_CLOSED, 일반 9개에서 is_closed=true 넣기 201');
  }

  // ---------------- A29: RPC 공통 ----------------
  {
    const t = track('A', 'tasks', (await ins('A', 'tasks', { list_id: inboxA, title: 'S1 RPC' })).json)?.[0];
    const vc = await rpc('A', 'set_task_status', { p_task_id: t.id, p_expected_version: t.version + 5, p_new_status: 'completed' });
    const d = details(vc);
    check('A29', isErr(vc, 409, 'VERSION_CONFLICT') && d?.id === t.id && d?.version === t.version, `옛 version 으로 R1 → ${short(vc)}, detail 현재 행 ${d?.id === t.id}`);
    const an = await rpc(null, 'set_task_status', { p_task_id: t.id, p_expected_version: t.version, p_new_status: 'completed' });
    check('A29', an.status === 401 || an.status === 403 || an.status === 404, `비로그인 R1 → ${short(an)}`);
    const unchanged = await sel('A', 'tasks', `select=status&id=eq.${t.id}`);
    check('A29', unchanged.json?.[0]?.status === 'open', '거절된 호출이 상태를 바꿈');
    if (C) {
      const nf = await rpc('C', 'set_task_status', { p_task_id: t.id, p_expected_version: t.version, p_new_status: 'completed' });
      check('A29', isErr(nf, 404, 'NOT_FOUND'), `C 가 A 의 할 일로 R1 → ${short(nf)} (기대 404 NOT_FOUND)`);
      const nf2 = await rpc('C', 'trash_tasks', { p_task_ids: [t.id] });
      check('A29', isErr(nf2, 404, 'NOT_FOUND'), `C 가 A 의 할 일로 R4 → ${short(nf2)}`);
    }
    const ok = await rpc('A', 'set_task_status', { p_task_id: t.id, p_expected_version: t.version, p_new_status: 'completed' });
    check('A29', ok.status === 200 && ok.json?.task?.status === 'completed', `맞는 version 으로 R1 → ${short(ok)}`);
    note('A29', '옛 version → 409 VERSION_CONFLICT + detail 현재 행, 다른 사용자 → 404 NOT_FOUND, 비로그인 거절, 맞는 version 200');
  }

  // ---------------- A9: entitlements·plan_limits·deletions 직접 쓰기 ----------------
  {
    const e = await upd('A', 'entitlements', `user_id=eq.${A}`, { plan: 'pro' });
    check('A9', e.status === 401 || e.status === 403, `entitlements plan 직접 수정 → ${short(e)}`);
    check('A9', (await sel('A', 'entitlements', 'select=plan')).json?.[0]?.plan === 'free', 'entitlements.plan 이 바뀜');
    const eIns = await ins('A', 'entitlements', { plan: 'pro' });
    check('A9', eIns.status === 401 || eIns.status === 403, `entitlements 직접 넣기 → ${short(eIns)}`);
    const plI = await ins('A', 'plan_limits', { plan: 'free', max_lists: 1000 });
    const plU = await upd('A', 'plan_limits', 'plan=eq.free', { max_lists: 1000 });
    const plD = await del('A', 'plan_limits', 'plan=eq.free');
    check('A9', [plI, plU, plD].every((r) => r.status === 401 || r.status === 403),
      `plan_limits 직접 쓰기 → 넣기 ${plI.status}, 고치기 ${plU.status}, 지우기 ${plD.status}`);
    const plAfter = (await sel('A', 'plan_limits', 'select=max_lists&plan=eq.free')).json?.[0]?.max_lists;
    check('A9', plAfter === 9, `plan_limits free max_lists 가 바뀜 (${plAfter})`);
    const dI = await ins('A', 'deletions', { table_name: 'tasks', row_id: randomUUID() });
    const dU = await upd('A', 'deletions', `user_id=eq.${A}`, { table_name: 'x' });
    const dD = await del('A', 'deletions', `user_id=eq.${A}`);
    check('A9', [dI, dU, dD].every((r) => r.status === 401 || r.status === 403), `deletions 직접 쓰기 → 넣기 ${dI.status}, 고치기 ${dU.status}, 지우기 ${dD.status}`);
    const myEnt = await sel('A', 'entitlements', 'select=user_id');
    check('A9', myEnt.json?.length === 1 && myEnt.json[0].user_id === A, '내 entitlements 읽기가 내 행 1개가 아님');
    const myDel = await sel('A', 'deletions', `select=user_id&user_id=neq.${A}&limit=5`);
    check('A9', myDel.status === 200 && myDel.json?.length === 0, `deletions 에 남의 행이 보임 ${short(myDel)}`);
    note('A9', `entitlements 수정 ${e.status}·넣기 ${eIns.status}, plan_limits 쓰기 ${plI.status}/${plU.status}/${plD.status}, deletions 쓰기 ${dI.status}/${dU.status}/${dD.status} 거절, 읽기는 내 행만`);
  }

  // ---------------- A7·A8·A10·A24·A45: 두 계정 ----------------
  if (C) {
    // A 의 행들
    const L = track('A', 'lists', (await ins('A', 'lists', { name: 'S1 RLS 목록' })).json)?.[0];
    const T = track('A', 'tasks', (await ins('A', 'tasks', { list_id: L.id, title: 'S1 RLS 할 일' })).json)?.[0];
    const CI = track('A', 'checklist_items', (await ins('A', 'checklist_items', { task_id: T.id, title: 'S1 항목' })).json)?.[0];
    const LG = track('A', 'list_groups', (await ins('A', 'list_groups', { name: 'S1 그룹' })).json)?.[0];
    const TG = track('A', 'tags', (await ins('A', 'tags', { name: `S1태그${Date.now()}` })).json)?.[0];
    const PN = track('A', 'pins', (await ins('A', 'pins', { type: 'list', ref_id: L.id, position: 99 })).json)?.[0];
    const SO = track('A', 'sort_orders', (await ins('A', 'sort_orders', { view_key: `list:${L.id}`, task_id: T.id, sort_order: 1 })).json)?.[0];
    const FR = track('A', 'focus_records', (await ins('A', 'focus_records', { task_id: T.id, type: 'pomodoro', start_at: '2026-11-01T00:00:00Z', end_at: '2026-11-01T00:25:00Z' })).json)?.[0];
    const FS = track('A', 'focus_segments', (await ins('A', 'focus_segments', { record_id: FR.id, start_at: '2026-11-01T00:00:00Z', end_at: '2026-11-01T00:25:00Z', task_id: T.id })).json)?.[0];
    let AT = null;
    {
      let r = await ins('A', 'attachments', { task_id: T.id, file_name: 's1.txt' });
      if (isErr(r, 422, 'LIMIT_EXCEEDED')) { // 오늘 이미 올린 첨부가 있으면 잠시 Pro 로
        await rpc('A', 'set_plan', { p_new_plan: 'pro' }); planChanged.A = true;
        r = await ins('A', 'attachments', { task_id: T.id, file_name: 's1.txt' });
        if ((await rpc('A', 'set_plan', { p_new_plan: 'free' })).status === 200) planChanged.A = false;
      }
      AT = track('A', 'attachments', r.json)?.[0];
    }
    const made7 = { lists: L, tasks: T, checklist_items: CI, list_groups: LG, tags: TG, pins: PN, sort_orders: SO, focus_records: FR, focus_segments: FS, attachments: AT };
    for (const [t, row] of Object.entries(made7)) {
      if (!row) { check('A7', false, `A 의 ${t} 행을 만들지 못함`); continue; }
      const g = await sel('C', t, `select=id&id=eq.${row.id}`);
      check('A7', g.status === 200 && g.json?.length === 0, `C 가 A 의 ${t} 를 읽음 ${short(g)} ${g.json?.length}`);
      const patch = t === 'focus_segments' ? { end_at: '2026-11-01T00:30:00Z' } : t === 'sort_orders' ? { sort_order: 7 } : t === 'pins' ? { position: 7 }
        : t === 'focus_records' ? { note: 'C' } : t === 'checklist_items' || t === 'tasks' ? { title: 'C 가 고침' } : t === 'attachments' ? { file_name: 'c.txt' } : { name: 'C 가 고침' };
      const u = await upd('C', t, `id=eq.${row.id}`, patch);
      check('A7', u.status === 200 && u.json?.length === 0, `C 가 A 의 ${t} 를 고침 ${short(u)} ${u.json?.length}`);
      const d = await del('C', t, `id=eq.${row.id}`);
      check('A7', (d.status === 200 && d.json?.length === 0), `C 가 A 의 ${t} 를 지움 ${short(d)} ${d.json?.length}`);
      const still = await sel('A', t, `select=*&id=eq.${row.id}`);
      check('A7', still.json?.length === 1 && still.json[0].version === row.version, `C 의 시도 뒤 A 의 ${t} 행이 바뀌거나 사라짐`);
    }
    for (const t of ['profiles', 'user_settings', 'entitlements', 'deletions']) {
      const g = await sel('C', t, `select=user_id&user_id=eq.${A}`);
      check('A7', g.status === 200 && g.json?.length === 0, `C 가 A 의 ${t} 를 읽음 ${g.json?.length}`);
    }
    for (const t of ['profiles', 'user_settings']) {
      const u = await upd('C', t, `user_id=eq.${A}`, t === 'profiles' ? { display_name: 'C' } : { data: {} });
      check('A7', u.status === 200 && u.json?.length === 0, `C 가 A 의 ${t} 를 고침 ${u.json?.length}`);
      const d = await del('C', t, `user_id=eq.${A}`);
      check('A7', d.status === 200 && d.json?.length === 0, `C 가 A 의 ${t} 를 지움 ${d.json?.length}`);
    }
    note('A7', '(대표) A 의 10개 테이블 행과 profiles·user_settings·entitlements·deletions 를 C 토큰으로 읽기 0행, 고치기·지우기 0행, A 의 행 그대로');

    // A8: C 가 A 의 행을 가리키기
    const rls = (r) => r.status === 403 && r.json?.code === '42501';
    const c1 = await ins('C', 'tasks', { list_id: L.id, title: 'C→A 목록' });
    if (c1.status === 201) track('C', 'tasks', c1.json);
    check('A8', rls(c1), `C 가 A 의 list_id 로 할 일 넣기 → ${short(c1)}`);
    const own = track('C', 'tasks', (await ins('C', 'tasks', { list_id: inboxC, title: 'C 자기 할 일' })).json)?.[0];
    check('A8', !!own, 'C 가 자기 받은편지함에 할 일을 넣지 못함');
    const c2 = await ins('C', 'tasks', { list_id: inboxC, title: 'C→A 부모', parent_id: T.id });
    if (c2.status === 201) track('C', 'tasks', c2.json);
    check('A8', rls(c2), `C 가 A 의 할 일을 parent_id 로 → ${short(c2)}`);
    const c2b = await ins('C', 'tasks', { list_id: inboxC, title: 'C→A 원본', repeat_origin_id: T.id });
    if (c2b.status === 201) track('C', 'tasks', c2b.json);
    check('A8', rls(c2b), `C 가 A 의 할 일을 repeat_origin_id 로 → ${short(c2b)}`);
    const c3 = await upd('C', 'tasks', `id=eq.${own.id}`, { list_id: L.id });
    check('A8', rls(c3), `C 가 자기 할 일의 list_id 를 A 의 목록으로 → ${short(c3)}`);
    const c3b = await upd('C', 'tasks', `id=eq.${own.id}`, { parent_id: T.id });
    check('A8', rls(c3b), `C 가 자기 할 일의 parent_id 를 A 의 할 일로 → ${short(c3b)}`);
    const c4 = await ins('C', 'checklist_items', { task_id: T.id, title: 'C→A' });
    if (c4.status === 201) track('C', 'checklist_items', c4.json);
    check('A8', rls(c4), `C 가 A 의 할 일에 체크리스트 항목 → ${short(c4)}`);
    const c4ok = await ins('C', 'checklist_items', { task_id: own.id, title: 'C 자기' });
    track('C', 'checklist_items', c4ok.json);
    check('A8', c4ok.status === 201, `C 가 자기 할 일에 항목 → ${short(c4ok)}`);
    const c5 = await ins('C', 'attachments', { task_id: T.id, file_name: 'c.txt' });
    if (c5.status === 201) track('C', 'attachments', c5.json);
    check('A8', rls(c5), `C 가 A 의 할 일에 첨부 행 → ${short(c5)}`);
    const c6 = await ins('C', 'focus_records', { task_id: T.id, type: 'pomodoro', start_at: '2026-11-01T00:00:00Z', end_at: '2026-11-01T00:25:00Z' });
    if (c6.status === 201) track('C', 'focus_records', c6.json);
    check('A8', rls(c6), `C 가 A 의 할 일로 집중 기록 → ${short(c6)}`);
    const cfr = track('C', 'focus_records', (await ins('C', 'focus_records', { task_id: own.id, type: 'pomodoro', start_at: '2026-11-01T00:00:00Z', end_at: '2026-11-01T00:25:00Z' })).json)?.[0];
    check('A8', !!cfr, 'C 가 자기 할 일로 집중 기록을 넣지 못함');
    const c7 = await ins('C', 'focus_segments', { record_id: FR.id, start_at: '2026-11-01T00:00:00Z', end_at: '2026-11-01T00:10:00Z' });
    if (c7.status === 201) track('C', 'focus_segments', c7.json);
    check('A8', rls(c7), `C 가 A 의 집중 기록에 구간 → ${short(c7)}`);
    const c7ok = await ins('C', 'focus_segments', { record_id: cfr?.id, start_at: '2026-11-01T00:00:00Z', end_at: '2026-11-01T00:10:00Z' });
    track('C', 'focus_segments', c7ok.json);
    check('A8', c7ok.status === 201, `C 가 자기 집중 기록에 구간 → ${short(c7ok)}`);
    note('A8', '(대표) C 가 A 의 행을 가리키는 tasks.list_id·parent_id·repeat_origin_id, checklist_items.task_id, attachments.task_id, focus_records.task_id, focus_segments.record_id 넣기·바꾸기는 403 (42501), 자기 행은 201');

    // A10: 저장소
    {
      const path = `${A}/${T.id}/${randomUUID()}`;
      const up = await req('POST', `/storage/v1/object/attachments/${path}`, 'A', 'sprint-1 첨부 검사', { 'Content-Type': 'text/plain' });
      if (up.status === 200) madeObjects.push(['A', path]);
      check('A10', up.status === 200, `A 가 자기 경로에 올리기 → HTTP ${up.status}`);
      const rd = await req('GET', `/storage/v1/object/authenticated/attachments/${path}`, 'A');
      check('A10', rd.status === 200 && rd.text === 'sprint-1 첨부 검사', `A 가 읽기 → HTTP ${rd.status}`);
      const pub = await req('GET', `/storage/v1/object/public/attachments/${path}`, null);
      check('A10', pub.status >= 400, `공개 주소로 읽힘 → HTTP ${pub.status} (버킷이 공개?)`);
      const cr = await req('GET', `/storage/v1/object/authenticated/attachments/${path}`, 'C');
      check('A10', cr.status >= 400, `C 가 A 의 파일 읽기 → HTTP ${cr.status}`);
      const cd = await req('DELETE', '/storage/v1/object/attachments', 'C', { prefixes: [path] });
      const after = await req('GET', `/storage/v1/object/authenticated/attachments/${path}`, 'A');
      check('A10', after.status === 200 && (cd.status >= 400 || (Array.isArray(cd.json) && cd.json.length === 0)), `C 가 A 의 파일 지우기 → HTTP ${cd.status} ${cd.json?.length ?? ''}, 뒤에 A 읽기 ${after.status}`);
      const otherPath = `${C}/${T.id}/${randomUUID()}`;
      const up2 = await req('POST', `/storage/v1/object/attachments/${otherPath}`, 'A', 'x', { 'Content-Type': 'text/plain' });
      if (up2.status === 200) madeObjects.push(['C', otherPath]);
      check('A10', up2.status >= 400, `A 가 다른 사람 ID 경로에 올리기 → HTTP ${up2.status}`);
      const ad = await req('DELETE', '/storage/v1/object/attachments', 'A', { prefixes: [path] });
      // 읽기 응답이 앞단 캐시에 남을 수 있어(2026-11-10 한 번 관찰) 캐시를 피하는 쿼리로 3초까지 다시 본다
      let gone = null;
      for (let i = 0; i < 4; i++) {
        gone = await req('GET', `/storage/v1/object/authenticated/attachments/${path}?nocache=${Date.now()}`, 'A');
        if (gone.status >= 400) break;
        await sleep(1000);
      }
      check('A10', ad.status === 200 && Array.isArray(ad.json) && ad.json.length === 1 && gone.status >= 400,
        `A 가 자기 파일 지우기 → HTTP ${ad.status} 지운 수 ${ad.json?.length}, 뒤에 읽기 ${gone.status}`);
      if (gone.status >= 400) madeObjects.splice(madeObjects.findIndex((x) => x[1] === path), 1);
      note('A10', `A 자기 경로 올리기 200·읽기 200·지우기 200, 공개 주소 ${pub.status}, C 읽기 ${cr.status}, C 지우기는 지우지 못함, 남의 ID 경로 올리기 ${up2.status}`);
    }

    // A24: 묘비 (R4 → R6)
    {
      const v = track('A', 'tasks', (await ins('A', 'tasks', { list_id: inboxA, title: 'S1 묘비' })).json)?.[0];
      const tr = await rpc('A', 'trash_tasks', { p_task_ids: [v.id] });
      const pg = await rpc('A', 'purge_tasks', { p_task_ids: [v.id] });
      check('A24', tr.status === 200 && pg.status === 200 && pg.json?.purgedCount === 1, `R4 ${short(tr)}, R6 ${short(pg)} purgedCount ${pg.json?.purgedCount}`);
      const mine = await sel('A', 'deletions', `select=table_name,row_id,deleted_at&row_id=eq.${v.id}`);
      check('A24', mine.json?.length === 1 && mine.json[0].table_name === 'tasks' && !!mine.json[0].deleted_at, `A 의 묘비 ${JSON.stringify(mine.json)}`);
      const theirs = await sel('C', 'deletions', `select=row_id&row_id=eq.${v.id}`);
      check('A24', theirs.status === 200 && theirs.json?.length === 0, `C 가 A 의 묘비를 읽음 ${theirs.json?.length}`);
      note('A24', '(대표) R4 → R6 영구 삭제 뒤 A 에게 묘비 (tasks, row_id, deleted_at) 1행, C 는 0행');
    }

    // F2 (1회차 평가 필수 수정): 하루 업로드는 서버 시각으로 센다 — created_at 을 과거로 보내도 무료 1개를 넘지 못한다 (Q21 (2), Q27 (10))
    {
      const old = new Date(Date.now() - 48 * 3600e3).toISOString();
      const t0 = Date.now();
      const a1 = await ins('C', 'attachments', { task_id: own.id, file_name: 's1-f2-0', created_at: old });
      track('C', 'attachments', a1.status === 201 ? a1.json : []);
      const ca = Date.parse(a1.json?.[0]?.created_at);
      check('F2', a1.status === 201 && Math.abs(ca - t0) < 120000, `과거 created_at 으로 첫 첨부 → ${short(a1)}, 저장된 created_at 이 서버 시각인지 ${Math.abs(ca - t0) < 120000}`);
      const a2 = await ins('C', 'attachments', { task_id: own.id, file_name: 's1-f2-1', created_at: old });
      if (a2.status === 201) track('C', 'attachments', a2.json);
      check('F2', isErr(a2, 422, 'LIMIT_EXCEEDED') && sameDetails(a2, { limit: 1, attempted: 2 }), `과거 created_at 으로 둘째 첨부 → ${short(a2)} ${a2.json?.details ?? ''} (기대 422 limit 1 attempted 2)`);
      const p = await upd('C', 'attachments', `id=eq.${a1.json?.[0]?.id}`, { created_at: old });
      check('F2', p.status === 200 && p.json?.[0]?.created_at === a1.json?.[0]?.created_at, `created_at 고치기 → ${short(p)}, 값 그대로 ${p.json?.[0]?.created_at === a1.json?.[0]?.created_at}`);
      const a3 = await ins('C', 'attachments', { task_id: own.id, file_name: 's1-f2-2' });
      if (a3.status === 201) track('C', 'attachments', a3.json);
      check('F2', isErr(a3, 422, 'LIMIT_EXCEEDED'), `고치기 시도 뒤 셋째 첨부 → ${short(a3)} (기대 422)`);
      note('F2', '무료 C: 48시간 전 created_at 을 보내도 서버 시각으로 저장, 둘째는 422 {"limit":1,"attempted":2}, created_at 고치기는 값 그대로, 셋째도 422');
    }

    // A45: 실시간
    await realtimeCheck(inboxA, inboxC);
  } else {
    for (const id of ['A7', 'A8', 'A10', 'A24', 'A45']) check(id, false, '확인 불가(사람 대기): 계정 C 로그인 실패 (H6)');
  }

  // ---------------- A11: 비로그인 ----------------
  {
    const bad = [];
    for (const t of Object.keys(COLS)) {
      const r = await sel(null, t, 'select=*&limit=1');
      if (!(r.status === 401 || r.status === 403 || (r.status === 200 && r.json?.length === 0))) bad.push(`${t} ${r.status}`);
      if (t === 'plan_limits' && r.status === 200 && r.json?.length) bad.push('plan_limits 읽힘');
    }
    check('A11', bad.length === 0, `비로그인 조회: ${bad.join(', ')}`);
    const w = await ins(null, 'tasks', { list_id: inboxA, title: 'anon' });
    check('A11', w.status === 401 || w.status === 403, `비로그인 넣기 → ${short(w)}`);
    const pl = await sel(null, 'plan_limits', 'select=plan');
    check('A11', pl.status === 401 || pl.status === 403 || (pl.json?.length === 0), `비로그인 plan_limits 조회 → ${short(pl)} ${pl.json?.length ?? ''}`);
    const id = randomUUID();
    const fns = {
      set_task_status: { p_task_id: id, p_expected_version: 1, p_new_status: 'completed' },
      catch_up_task_repeat: { p_task_id: id, p_expected_version: 1, p_action: 'skipAll' },
      apply_repeat_scope: { p_task_id: id, p_expected_version: 1, p_scope: 'all', p_op: 'delete' },
      trash_tasks: { p_task_ids: [id] }, restore_tasks: { p_task_ids: [id] }, purge_tasks: { p_empty_trash: true },
      delete_list: { p_list_id: id }, bulk_tasks: { p_task_ids: [id], p_op: 'complete' },
      set_checklist_item_checked: { p_item_id: id, p_expected_version: 1, p_is_checked: true },
      switch_task_to_checklist: { p_task_id: id, p_expected_version: 1, p_items: [] },
      save_focus_record: { p_id: id, p_type: 'stopwatch', p_start_at: '2026-11-01T00:00:00Z', p_end_at: '2026-11-01T00:10:00Z' },
      rename_tag: { p_name: 'a', p_new_name: 'b' }, delete_tag: { p_name: 'a' }, put_pins: { p_items: [] },
      search_parent_candidates: { p_q: '' }, set_plan: { p_new_plan: 'pro' },
    };
    const ok = [], st = [];
    for (const [f, args] of Object.entries(fns)) {
      const r = await rpc(null, f, args);
      st.push(r.status);
      if (!(r.status === 401 || r.status === 403)) ok.push(`${f} ${short(r)}`);
    }
    check('A11', ok.length === 0, `비로그인 RPC 가 권한 거절(401/403)이 아님: ${ok.join(', ')}`);
    note('A11', `비로그인: 15개 테이블 조회 거절, 넣기 거절, plan_limits 거절, RPC 16개 모두 ${[...new Set(st)].join('/')}`);
  }

  // ---------------- A56(다): set_config ----------------
  {
    const s1 = await rpc('A', 'set_config', { setting_name: 'app.skip_task_guard', new_value: 'on', is_local: true });
    const s2 = await rpc('A', 'current_setting', { setting_name: 'app.skip_task_guard' });
    check('A56', s1.status === 404 && s2.status === 404, `rpc/set_config ${s1.status}, rpc/current_setting ${s2.status} (기대 404)`);
    note('A56', '(REST 부분) 휴지통 할 일 parent_id 직접 수정 403 IN_TRASH, rpc/set_config·current_setting 404');
  }

  // ---------------- A44·A22: 인증 설정 ----------------
  {
    const s = await req('GET', '/auth/v1/settings', null);
    const auto = s.json?.mailer_autoconfirm === true, signupOpen = s.json?.disable_signup === false;
    check('A44', s.status === 200 && auto, `GET /auth/v1/settings: mailer_autoconfirm ${s.json?.mailer_autoconfirm} (기대 true, 이메일 확인 꺼짐 — H5)`);
    check('A44', signupOpen, `disable_signup ${s.json?.disable_signup} (기대 false)`);
    if (process.env.SPRINT1_SIGNUP === '1') {
      if (!(auto && signupOpen)) {
        check('A22', false, '가입 검사 선행 조건 실패(확인 메일이 나갈 수 있음) — 가입하지 않음');
        check('A44', false, '가입 검사 선행 조건 실패 — 7자·8자 가입을 하지 않음');
      } else {
        await signupCheck();
      }
    }
    note('A44', 'mailer_autoconfirm true, disable_signup false');
  }
}

async function signupCheck() {
  const email = `harness-s1-${Date.now()}@example.com`;
  const weak = await fetch(E.url + '/auth/v1/signup', { method: 'POST', headers: { apikey: E.anon, 'Content-Type': 'application/json' }, body: JSON.stringify({ email: `w-${email}`, password: 'Abc123!' }) });
  const wj = await weak.json().catch(() => ({}));
  check('A44', weak.status === 422 && (wj.error_code === 'weak_password' || /password/i.test(wj.msg ?? '')), `7자 비밀번호 가입 → HTTP ${weak.status} ${wj.error_code ?? ''}`);
  const pw = `S1-${randomUUID()}`;
  const ok = await fetch(E.url + '/auth/v1/signup', { method: 'POST', headers: { apikey: E.anon, 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password: pw }) });
  const oj = await ok.json().catch(() => ({}));
  check('A44', ok.status === 200 && !!oj.access_token, `8자 이상 가입 → HTTP ${ok.status}, 세션 ${!!oj.access_token}`);
  if (!oj.access_token) { check('A22', false, '새 가입에 세션이 없음'); return; }
  tokens.N = oj.access_token;
  const created = Date.parse(oj.user?.created_at);
  const p = await sel('N', 'profiles', 'select=id'), e = await sel('N', 'entitlements', 'select=plan,month_grid_trial_ends_at');
  const s = await sel('N', 'user_settings', 'select=data'), l = await sel('N', 'lists', 'select=id,is_inbox');
  const trial = Date.parse(e.json?.[0]?.month_grid_trial_ends_at) - created;
  const want = { smartTimes: { morning: '09:00', afternoon: '13:00', evening: '17:00', night: '20:00' },
    focus: { focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15, longBreakEvery: 4, autoStartBreak: false, autoStartNextFocus: false, maxAutoRounds: 4, dailyGoal: 4, keepScreenOn: false } };
  const norm = (o) => JSON.stringify(o, Object.keys(o ?? {}).sort());
  check('A22', p.json?.length === 1 && e.json?.[0]?.plan === 'free' && Math.abs(trial - 7 * 86400000) < 60000 && s.json?.length === 1
    // 4A-1 검수에서 갱신(계약 4A-1 10.1, 1-ㄴ): 새 가입 설정에 smartListVisibility(all·tomorrow·week = hide)가 더해졌다.
    && JSON.stringify(Object.keys(s.json[0].data).sort()) === '["focus","smartListVisibility","smartTimes"]' && norm(s.json[0].data.focus) === norm(want.focus)
    && norm(s.json[0].data.smartListVisibility) === norm({ all: 'hide', tomorrow: 'hide', week: 'hide' })
    && norm(s.json[0].data.smartTimes) === norm(want.smartTimes) && l.json?.length === 1 && l.json[0].is_inbox === true,
  `새 가입 사용자 행: profiles ${p.json?.length}, plan ${e.json?.[0]?.plan}, 체험 ${trial}ms, settings ${s.json?.length}, 목록 ${l.json?.length}`);
  note('A22', '새 가입 토큰으로 profiles 1, entitlements free·체험 +7일, user_settings 기본값 JSON, 받은편지함 1 조회');
}

async function realtimeCheck(inboxA, inboxC) {
  const wsUrl = E.url.replace(/^http/, 'ws') + `/realtime/v1/websocket?apikey=${encodeURIComponent(E.anon)}&vsn=1.0.0`;
  const msgs = [];
  let ws;
  try {
    ws = new WebSocket(wsUrl);
    await new Promise((res, rej) => { ws.onopen = res; ws.onerror = () => rej(new Error('ws error')); setTimeout(() => rej(new Error('ws open timeout')), 15000); });
  } catch (e) { check('A45', false, `Realtime 소켓을 열지 못함 (${e.message})`); return; }
  ws.onmessage = (ev) => { try { msgs.push(JSON.parse(ev.data)); } catch { /* 무시 */ } };
  const topic = `realtime:sprint1-${Date.now()}`;
  ws.send(JSON.stringify({ topic, event: 'phx_join', ref: '1', join_ref: '1',
    payload: { config: { broadcast: { self: false }, presence: { key: '' }, postgres_changes: [{ event: '*', schema: 'public', table: 'tasks' }], private: false },
      access_token: tokens.C } }));
  const hb = setInterval(() => { try { ws.send(JSON.stringify({ topic: 'phoenix', event: 'heartbeat', payload: {}, ref: String(Date.now()) })); } catch { /* 무시 */ } }, 20000);
  const waitFor = async (pred, ms) => { const end = Date.now() + ms; while (Date.now() < end) { if (msgs.some(pred)) return true; await sleep(200); } return false; };
  const joined = await waitFor((m) => m.event === 'phx_reply' && m.ref === '1' && m.payload?.status === 'ok', 15000);
  const subscribed = await waitFor((m) => m.event === 'system' && m.payload?.status === 'ok' && /postgres/i.test(m.payload?.extension ?? m.payload?.message ?? ''), 20000);
  check('A45', joined && subscribed, `C 의 tasks 구독: 가입 응답 ${joined}, 구독 확인 ${subscribed}`);
  // A 가 넣고 고친다
  const a = track('A', 'tasks', (await ins('A', 'tasks', { list_id: inboxA, title: 'S1 실시간 A' })).json)?.[0];
  await upd('A', 'tasks', `id=eq.${a.id}`, { title: 'S1 실시간 A 고침' });
  // C 자신의 행 (구독이 실제로 동작함을 확인)
  const c = track('C', 'tasks', (await ins('C', 'tasks', { list_id: inboxC, title: 'S1 실시간 C' })).json)?.[0];
  const gotC = await waitFor((m) => m.event === 'postgres_changes' && JSON.stringify(m.payload ?? {}).includes(c.id), 20000);
  await sleep(3000); // A 의 신호가 늦게 올 수 있는 시간
  const gotA = msgs.some((m) => JSON.stringify(m.payload ?? {}).includes(a.id) || JSON.stringify(m.payload ?? {}).includes(A));
  clearInterval(hb);
  try { ws.close(); } catch { /* 무시 */ }
  writeFileSync(join(ART, 'sprint-1-realtime.json'), JSON.stringify(msgs.map((m) => ({ event: m.event, status: m.payload?.status, ext: m.payload?.extension,
    hasA: JSON.stringify(m.payload ?? {}).includes(a.id), hasC: JSON.stringify(m.payload ?? {}).includes(c.id) })), null, 1));
  check('A45', gotC, `C 자신의 할 일 변경 신호가 오지 않음 → artifacts/sprint-1-realtime.json`);
  check('A45', !gotA, `C 에게 A 의 행 신호가 옴 → artifacts/sprint-1-realtime.json`);
  note('A45', 'C 의 tasks 구독에 C 자신의 넣기 신호는 오고, A 의 넣기·고치기 신호는 오지 않음');
}

async function cleanup() {
  // 요금제 되돌리기
  for (const w of ['A', 'C']) if (planChanged[w] && tokens[w]) await rpc(w, 'set_plan', { p_new_plan: 'free' });
  for (const [w, p] of madeObjects) await req('DELETE', '/storage/v1/object/attachments', w === 'C' ? 'A' : w, { prefixes: [p] });
  const order = ['pins', 'sort_orders', 'focus_segments', 'focus_records', 'attachments', 'checklist_items', 'tasks', 'tags', 'lists', 'list_groups'];
  for (const w of ['A', 'C']) {
    if (!tokens[w]) continue;
    // 지운 목록에 남은 휴지통 할 일, 만든 목록 안의 할 일도 같이 지운다
    const listIds = made[w].filter(([t]) => t === 'lists').map(([, id]) => id);
    for (const lid of listIds) await del(w, 'tasks', `list_id=eq.${lid}`);
    for (const t of order) {
      const ids = [...new Set(made[w].filter(([x]) => x === t).map(([, id]) => id))];
      for (let i = 0; i < ids.length; i += 50) await del(w, t, `id=in.(${ids.slice(i, i + 50).join(',')})`);
    }
  }
}

let crashed = null;
try { await main(); } catch (e) { crashed = e; }
try { await cleanup(); } catch (e) { crashed = crashed ?? e; }
if (crashed) check('X', false, `스크립트 오류: ${crashed.message} → artifacts/sprint-1-rest.json`);

// A48(이 스크립트 몫): 실행 전후 행 수
if (before) {
  const after = await counts('A');
  const diff = COUNT_TABLES.filter((t) => before[t] !== after[t]).map((t) => `${t} ${before[t]}→${after[t]}`);
  check('A48', diff.length === 0, `TEST_EMAIL 행 수가 달라짐: ${diff.join(', ')}`);
  if (beforeC) {
    const afterC = await counts('C');
    const diffC = COUNT_TABLES.filter((t) => beforeC[t] !== afterC[t]).map((t) => `${t} ${beforeC[t]}→${afterC[t]}`);
    check('A48', diffC.length === 0, `TEST_EMAIL_2 행 수가 달라짐: ${diffC.join(', ')}`);
  }
  const plan = (await sel('A', 'entitlements', 'select=plan')).json?.[0]?.plan;
  check('A48', plan === 'free', `TEST_EMAIL 요금제가 free 로 돌아오지 않음 (${plan})`);
  note('A48', '(이 스크립트) TEST_EMAIL·TEST_EMAIL_2 의 deletions 를 뺀 13개 테이블 행 수가 실행 전후 같음, 요금제 free');
}

writeFileSync(join(ART, 'sprint-1-rest.json'), JSON.stringify({ seconds: (Date.now() - T0) / 1000, log }, null, 1));
let anyFail = false;
const order = ['H6', 'X', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8', 'A9', 'A10', 'A11', 'A12', 'A13', 'A14', 'A16', 'A20', 'A22', 'A23', 'A24', 'A25',
  'A26', 'A29', 'A36', 'A43', 'A44', 'A45', 'A48', 'A49', 'A55', 'A56', 'A57', 'F1', 'F2'];
for (const id of [...order.filter((k) => results.has(k)), ...[...results.keys()].filter((k) => !order.includes(k))]) {
  const r = results.get(id);
  if (r.ok) console.log(`PASS ${id} ${r.okmsg ?? ''}`);
  else { anyFail = true; console.log(`FAIL ${id} ${r.msgs.slice(0, 3).join(' / ')}`); }
}
process.exit(anyFail ? 1 : 0);
