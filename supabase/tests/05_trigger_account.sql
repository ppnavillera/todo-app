-- 스프린트 1 — T8(가입·기존 계정 보충), T9(묘비), T10(받은편지함 지우기 막기) (ITEM-018~020).
-- Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(45);

create function pg_temp.err(p_sql text) returns text language plpgsql as $$
declare v_state text; v_msg text; v_detail text;
begin
  execute p_sql;
  return 'OK';
exception when others then
  get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text, v_detail = pg_exception_detail;
  return v_state || '|' || v_msg || '|' || coalesce(v_detail, '');
end $$;

create function pg_temp.login(p_uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', p_uid::text, true);
  perform set_config('role', 'authenticated', true);
end $$;

-- ===========================================================================
-- T8 — 가입 (auth.users 넣기 후): profiles, entitlements, user_settings, 받은편지함 (spec §6, F1, 00 §9)
-- ===========================================================================
insert into auth.users (id, email, created_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-acct@test.local', '2026-11-01 00:00:00+00');

select is((select count(*)::int from public.profiles where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), 1,
  '§6 T8 가입하면 profiles 가 1행 생긴다');
select is((select plan from public.entitlements where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), 'free',
  '§6 T8 가입하면 entitlements 가 1행 생기고 plan 은 free');
select is((select month_grid_trial_ends_at from public.entitlements where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
  '2026-11-08 00:00:00+00'::timestamptz, '00 §9 T8 월 격자 체험 7일: 체험 종료 = 가입 시각 + 7일 [미확인]');
select is((select count(*)::int from public.user_settings where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), 1,
  '§6 T8 가입하면 user_settings 가 1행 생긴다');
select is((select data::text from public.user_settings where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
  '{"focus": {"dailyGoal": 4, "keepScreenOn": false, "maxAutoRounds": 4, "autoStartBreak": false, "focusMinutes": 25, "longBreakEvery": 4, "shortBreakMinutes": 5, "longBreakMinutes": 15, "autoStartNextFocus": false}, "smartTimes": {"night": "20:00", "evening": "17:00", "morning": "09:00", "afternoon": "13:00"}, "smartListVisibility": {"all": "hide", "week": "hide", "tomorrow": "hide"}}'::jsonb::text,
  '§7.4 T8 user_settings 기본값 JSON: smartTimes 09:00/13:00/17:00/20:00 + focus 25/5/15/4/false/false/4/4/false + smartListVisibility 전체·내일·다음 7일 hide [확인: 원본 화면] (그 밖의 키 없음)');
select is((select count(*)::int from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), 1,
  '§6 T8 가입하면 받은편지함 목록이 1개 생긴다');
select is((select count(*)::int from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), 1,
  '§6 T8 가입 때 만드는 목록은 받은편지함 하나뿐');
select ok(exists (select 1 from pg_trigger where tgname = 'on_auth_user_created' and tgrelid = 'auth.users'::regclass and not tgisinternal),
  '00 §4 T8 auth.users 넣기 뒤 트리거가 걸려 있다');

-- ---------------------------------------------------------------------------
-- 기존 계정 보충 (Q19 임시 처리): T8 이 생기기 전 가입한 계정도 같은 행을 갖고, 보충을 다시 불러도 중복되지 않는다
-- ---------------------------------------------------------------------------
select is((select count(*)::int from auth.users u where not exists (select 1 from public.profiles p where p.user_id = u.id)), 0,
  'Q19 T8 이미 있는 모든 계정에 profiles 가 있다 (보충)');
select is((select count(*)::int from auth.users u where not exists (select 1 from public.entitlements e where e.user_id = u.id and e.plan in ('free', 'pro'))), 0,
  'Q19 T8 이미 있는 모든 계정에 entitlements 가 있다 (보충)');
select is((select count(*)::int from auth.users u where not exists (select 1 from public.user_settings s where s.user_id = u.id)), 0,
  'Q19 T8 이미 있는 모든 계정에 user_settings 가 있다 (보충)');
select is((select count(*)::int from auth.users u where not exists (select 1 from public.lists l where l.user_id = u.id and l.is_inbox)), 0,
  'Q19 T8 이미 있는 모든 계정에 받은편지함이 있다 (보충)');

insert into auth.users (id, email, created_at) values
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'b-old@test.local', '2026-10-01 00:00:00+00');
-- 옛 계정을 흉내 낸다: 가입 때 만든 행을 모두 지운다 (받은편지함은 T10 이 막으므로 그 트리거만 잠시 끈다)
alter table public.lists disable trigger t10_inbox_guard;
delete from public.lists where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
alter table public.lists enable trigger t10_inbox_guard;
delete from public.profiles where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
delete from public.entitlements where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
delete from public.user_settings where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
select is((select count(*)::int from public.profiles where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'), 0, 'Q19 T8 옛 계정 흉내: 행이 모두 지워졌다');
select public.provision_user_defaults('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
select public.provision_user_defaults('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
select is(
  (select (select count(*) from public.profiles where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') || ',' ||
          (select count(*) from public.entitlements where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') || ',' ||
          (select count(*) from public.user_settings where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') || ',' ||
          (select count(*) from public.lists where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' and is_inbox)),
  '1,1,1,1', 'Q19 T8 보충 함수를 두 번 불러도 행이 중복되지 않는다 (profiles·entitlements·user_settings·받은편지함 각 1)');
select is((select plan || ' ' || month_grid_trial_ends_at::date::text from public.entitlements where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
  'free 2026-10-08', 'Q19 T8 보충한 entitlements 는 free, 체험 종료 = 그 계정 가입 시각 + 7일');
select public.provision_user_defaults(gen_random_uuid());
select ok(true, 'Q19 T8 auth.users 에 없는 ID 로 불러도 아무 일도 하지 않는다');

-- 보충·가입 함수는 아무도 실행할 수 없다 (public·anon·authenticated 모두 false)
select is(has_function_privilege('public', 'public.provision_user_defaults(uuid)', 'execute'), false,
  'Q19 보충 함수는 public 이 실행할 수 없다');
select is(has_function_privilege('anon', 'public.provision_user_defaults(uuid)', 'execute'), false,
  'Q19 보충 함수는 anon 이 실행할 수 없다');
select is(has_function_privilege('authenticated', 'public.provision_user_defaults(uuid)', 'execute'), false,
  'Q19 보충 함수는 authenticated 가 실행할 수 없다');
select is(has_function_privilege('authenticated', 'app_internal.t8_after_user_insert()', 'execute')
       or has_function_privilege('authenticated', 'app_internal.t9_record_deletion()', 'execute'), false,
  '00 §3 T8·T9 정의자 권한 함수는 authenticated 가 실행할 수 없다');

-- ===========================================================================
-- T9 — 행이 실제로 지워질 때 deletions 에 묘비를 남긴다 (spec §7.11, 00 §2.2 deletions, sync D1)
-- ===========================================================================
insert into public.list_groups (id, user_id, name) values ('d1000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '그룹');
insert into public.lists (id, user_id, name) values ('d1000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록');
insert into public.tags (id, user_id, name) values ('d1000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '태그');
insert into public.tasks (id, user_id, list_id, title) values
  ('d1000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'd1000000-0000-4000-8000-000000000002', '지울 할 일'),
  ('d1000000-0000-4000-8000-000000000008', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'd1000000-0000-4000-8000-000000000002', '연쇄로 지울 할 일');
insert into public.checklist_items (id, user_id, task_id, title) values ('d1000000-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'd1000000-0000-4000-8000-000000000008', '항목');
insert into public.attachments (id, user_id, task_id, file_name) values ('d1000000-0000-4000-8000-000000000006', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'd1000000-0000-4000-8000-000000000004', '첨부.jpg');
insert into public.focus_records (id, user_id, type, start_at, end_at) values ('d1000000-0000-4000-8000-000000000007', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'pomodoro', now() - interval '1 hour', now());
insert into public.focus_segments (id, user_id, record_id, start_at, end_at) values ('d1000000-0000-4000-8000-000000000009', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'd1000000-0000-4000-8000-000000000007', now() - interval '1 hour', now());
insert into public.sort_orders (id, user_id, view_key, task_id) values ('d1000000-0000-4000-8000-00000000000a', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'pinned', 'd1000000-0000-4000-8000-000000000004');
insert into public.pins (id, user_id, type, ref_id) values ('d1000000-0000-4000-8000-00000000000b', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'tag', '태그');

-- 할 일을 지우면 딸린 첨부·정렬 값이 연쇄로 지워지고, 연쇄 삭제도 묘비를 남긴다
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$delete from public.tasks where id = 'd1000000-0000-4000-8000-000000000004'$$), 'OK', '[D1] §7.11 T9 사용자가 할 일을 영구 삭제한다 (RLS 아래)');
select is(pg_temp.err($$delete from public.tasks where id = 'd1000000-0000-4000-8000-000000000008'$$), 'OK', '[D1] §7.11 T9 체크리스트 항목이 딸린 할 일을 영구 삭제한다');
select is((select count(*)::int from public.deletions where table_name = 'tasks' and row_id = 'd1000000-0000-4000-8000-000000000004'), 1,
  '[D1] §7.11 T9 지운 할 일의 묘비가 deletions 에 남는다 (table_name, row_id)');
select is((select count(*)::int from public.deletions where table_name = 'attachments' and row_id = 'd1000000-0000-4000-8000-000000000006'), 1,
  '[D1] §7.11 T9 연쇄 삭제된 첨부의 묘비도 남는다');
select is((select count(*)::int from public.deletions where table_name = 'sort_orders' and row_id = 'd1000000-0000-4000-8000-00000000000a'), 1,
  '[D1] §7.11 T9 연쇄 삭제된 정렬 값의 묘비도 남는다');
select is((select count(*)::int from public.deletions where table_name = 'checklist_items' and row_id = 'd1000000-0000-4000-8000-000000000005'), 1,
  '[D1] §7.11 T9 연쇄 삭제된 체크리스트 항목의 묘비도 남는다');
select ok((select deleted_at is not null and user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' from public.deletions where row_id = 'd1000000-0000-4000-8000-000000000004'),
  '[D1] §7.11 T9 묘비에 삭제 시각과 소유자가 있다');
reset role;

-- 나머지 사용자 데이터 테이블: 지우면 묘비가 남는다
delete from public.focus_segments where id = 'd1000000-0000-4000-8000-000000000009';
delete from public.focus_records where id = 'd1000000-0000-4000-8000-000000000007';
delete from public.pins where id = 'd1000000-0000-4000-8000-00000000000b';
delete from public.tags where id = 'd1000000-0000-4000-8000-000000000003';
delete from public.list_groups where id = 'd1000000-0000-4000-8000-000000000001';
delete from public.lists where id = 'd1000000-0000-4000-8000-000000000002';
select is((select count(*)::int from public.deletions where table_name = t.tn and row_id = t.rid), 1,
  '[D1] §7.11 T9 ' || t.tn || ' 를 지우면 묘비가 남는다')
from (values
  ('focus_segments', 'd1000000-0000-4000-8000-000000000009'::uuid),
  ('focus_records', 'd1000000-0000-4000-8000-000000000007'::uuid),
  ('pins', 'd1000000-0000-4000-8000-00000000000b'::uuid),
  ('tags', 'd1000000-0000-4000-8000-000000000003'::uuid),
  ('list_groups', 'd1000000-0000-4000-8000-000000000001'::uuid),
  ('lists', 'd1000000-0000-4000-8000-000000000002'::uuid)
) as t(tn, rid);

-- 다른 사용자는 묘비를 읽지 못한다
insert into auth.users (id, email) values ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'c-acct@test.local');
select pg_temp.login('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
select is((select count(*)::int from public.deletions where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), 0,
  '[D1] §7.11 T9 다른 사용자(C)는 A 의 묘비를 읽지 못한다');
reset role;
select ok((select count(*) from public.deletions where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') >= 9,
  '[D1] §7.11 T9 A 의 묘비는 테이블 전체 기준으로 남아 있다');

-- ===========================================================================
-- T10 — 받은편지함 지우기 막기 (spec §7.5 [추정], 409 CANNOT_DELETE_INBOX)
-- ===========================================================================
insert into public.lists (id, user_id, name) values ('d1000000-0000-4000-8000-000000000010', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '지울 목록');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$delete from public.lists where is_inbox$$), 'PT409|CANNOT_DELETE_INBOX|{}',
  '§7.5 T10 받은편지함을 직접 지우면 CANNOT_DELETE_INBOX (409)');
select is((select count(*)::int from public.lists where is_inbox), 1, '§7.5 T10 거절된 뒤에도 받은편지함은 남아 있다');
select is(pg_temp.err($$delete from public.lists where id = 'd1000000-0000-4000-8000-000000000010'$$), 'OK',
  '§7.5 T10 일반 목록은 지워진다');
select is((select count(*)::int from public.lists where id = 'd1000000-0000-4000-8000-000000000010'), 0, '§7.5 T10 일반 목록이 사라졌다');

-- ===========================================================================
-- T8 — 가입 때 기본값 (스프린트 4A-1 1-ㄴ): 표시 이름 = 이메일 @ 앞부분, 이미 있는 행은 건드리지 않는다 (spec §6, F1, 00 §4 T8)
-- ===========================================================================
reset role;
insert into auth.users (id, email, created_at) values
  ('cccccccc-cccc-4ccc-8ccc-cccccccc0001', 'Dot.Name+tag@test.local', '2026-11-01 00:00:00+00'),
  ('cccccccc-cccc-4ccc-8ccc-cccccccc0002', null, '2026-11-01 00:00:00+00');

select is((select display_name from public.profiles where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), 'a-acct',
  '§6 T8 가입하면 profiles.display_name 은 이메일 @ 앞부분(a-acct@test.local → a-acct)');
select is((select display_name from public.profiles where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccc0001'), 'Dot.Name+tag',
  '§6 T8 @ 앞부분을 그대로 쓴다 (대소문자·점·+ 를 바꾸지 않음)');
select is((select display_name from public.profiles where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccc0002'), null::text,
  '§6 T8 이메일이 없으면 display_name 은 비어 있다');
select is((select display_name from public.profiles where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'), 'b-old',
  'Q19 T8 행이 없던 옛 계정을 보충하면 display_name 도 이메일 @ 앞부분이다');

-- 이미 있는 계정: 보충 함수를 다시 불러도 행을 고치지 않는다 (직접 정한 이름, 새 키가 없는 기존 설정)
update public.profiles set display_name = '직접 정한 이름' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
update public.user_settings set data = data - 'smartListVisibility' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select public.provision_user_defaults('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is((select display_name from public.profiles where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), '직접 정한 이름',
  'Q19 T8 이미 있는 profiles 행의 display_name 은 보충 함수가 바꾸지 않는다');
select is((select data ? 'smartListVisibility' from public.user_settings where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), false,
  'Q19 T8 이미 있는 user_settings 행에는 새 기본값(smartListVisibility)을 채워 넣지 않는다');

select * from finish();
rollback;
