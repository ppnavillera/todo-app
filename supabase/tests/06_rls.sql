-- 스프린트 1 — 행 단위 보안(RLS)·저장소·실시간 (ITEM-007~010, 038). sync D2·D3·D4.
-- Q4: begin … finish … rollback 형태의 pgTAP. 사용자 흉내는 auth.users 에 가짜 사용자를 넣고
-- set role authenticated + request.jwt.claims 로 한다 (service role 키를 쓰지 않는다).
begin;
select plan(95);

insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-rls@test.local'),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'c-rls@test.local');

create function pg_temp.err(p_sql text) returns text language plpgsql as $$
declare v_state text; v_msg text; v_detail text;
begin
  execute p_sql;
  return 'OK';
exception when others then
  get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text, v_detail = pg_exception_detail;
  return v_state || '|' || v_msg || '|' || coalesce(v_detail, '');
end $$;

create function pg_temp.rows(p_sql text) returns integer language plpgsql as $$
declare n integer;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;

create function pg_temp.login(p_uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', p_uid::text, true);
  perform set_config('role', 'authenticated', true);
end $$;

-- 계정 A 의 데이터 (postgres 로 준비)
insert into public.list_groups (id, user_id, name) values ('e1000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'A 그룹');
insert into public.lists (id, user_id, name) values ('e1000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'A 목록');
insert into public.tags (id, user_id, name) values ('e1000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'A태그');
insert into public.tasks (id, user_id, list_id, title) values ('e1000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'e1000000-0000-4000-8000-000000000002', 'A 할 일');
insert into public.checklist_items (id, user_id, task_id, title) values ('e1000000-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'e1000000-0000-4000-8000-000000000004', 'A 항목');
insert into public.attachments (id, user_id, task_id, file_name) values ('e1000000-0000-4000-8000-000000000006', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'e1000000-0000-4000-8000-000000000004', 'a.jpg');
insert into public.focus_records (id, user_id, type, start_at, end_at) values ('e1000000-0000-4000-8000-000000000007', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'pomodoro', now() - interval '1 hour', now());
insert into public.focus_segments (id, user_id, record_id, start_at, end_at) values ('e1000000-0000-4000-8000-000000000008', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'e1000000-0000-4000-8000-000000000007', now() - interval '1 hour', now());
insert into public.sort_orders (id, user_id, view_key, task_id) values ('e1000000-0000-4000-8000-000000000009', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'pinned', 'e1000000-0000-4000-8000-000000000004');
insert into public.pins (id, user_id, type, ref_id) values ('e1000000-0000-4000-8000-00000000000a', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'tag', 'A태그');
-- A 의 묘비 하나
insert into public.tasks (id, user_id, list_id, title) values ('e1000000-0000-4000-8000-00000000000b', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'e1000000-0000-4000-8000-000000000002', '지울 할 일');
delete from public.tasks where id = 'e1000000-0000-4000-8000-00000000000b';

select is((select count(*)::int from pg_class where relnamespace = 'public'::regnamespace and relrowsecurity
            and relname = any(array['profiles','entitlements','plan_limits','user_settings','list_groups','lists','tags','tasks','checklist_items','attachments','focus_records','focus_segments','sort_orders','pins','deletions'])),
  15, '00 §3 RLS 가 15개 테이블 모두에 켜져 있다');

-- ===========================================================================
-- sync D2 — 다른 사용자가 내 행을 읽기·쓰기·지우기: 막힌다 (사용자 데이터 12개 테이블 반복)
-- ===========================================================================
select pg_temp.login('cccccccc-cccc-4ccc-8ccc-cccccccccccc');

select is(pg_temp.rows(format('select * from public.%I where user_id = %L', t, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')), 0,
  '[D2] 00 §3 C 가 A 의 ' || t || ' 행을 조회하면 0행')
from unnest(array['profiles','user_settings','list_groups','lists','tags','tasks','checklist_items','attachments','focus_records','focus_segments','sort_orders','pins']) as t;
select is(pg_temp.rows(format('update public.%I set id = id where user_id = %L', t, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')), 0,
  '[D2] 00 §3 C 가 A 의 ' || t || ' 행을 수정하면 바뀐 행 0')
from unnest(array['profiles','user_settings','list_groups','lists','tags','tasks','checklist_items','attachments','focus_records','focus_segments','sort_orders','pins']) as t;
select is(pg_temp.rows(format('delete from public.%I where user_id = %L', t, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')), 0,
  '[D2] 00 §3 C 가 A 의 ' || t || ' 행을 지우면 지운 행 0')
from unnest(array['profiles','user_settings','list_groups','lists','tags','tasks','checklist_items','attachments','focus_records','focus_segments','sort_orders','pins']) as t;
reset role;
select is((select count(*)::int from public.tasks where id = 'e1000000-0000-4000-8000-000000000004' and title = 'A 할 일'), 1,
  '[D2] 00 §3 C 의 시도 뒤에도 A 의 할 일은 그대로다');

select pg_temp.login('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
select is(pg_temp.rows(format('select * from public.%I where user_id = %L', t, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')), 0,
  '[D2] 00 §3 C 가 A 의 ' || t || ' 를 조회하면 0행 (내 행 읽기만)')
from unnest(array['entitlements', 'deletions']) as t;
select is((select count(*)::int from public.profiles), 1, '[D2] 00 §3 C 는 자기 profiles 한 행만 본다');
select is((select count(*)::int from public.plan_limits), 2, '00 §3 plan_limits 는 로그인 사용자가 읽는다 (free·pro)');

-- 비로그인(anon)은 아무것도 못 한다
reset role;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
select set_config('role', 'anon', true);
select is(left(pg_temp.err(format('select * from public.%I', t)), 5), '42501',
  '00 §3 비로그인(anon)은 ' || t || ' 를 조회할 수 없다 (권한 없음)')
from unnest(array['profiles','entitlements','plan_limits','user_settings','list_groups','lists','tags','tasks','checklist_items','attachments','focus_records','focus_segments','sort_orders','pins','deletions']) as t;
select is(left(pg_temp.err($$insert into public.tasks (user_id, list_id, title) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', gen_random_uuid(), 'x')$$), 5), '42501',
  '00 §3 비로그인(anon)은 쓰기도 할 수 없다');
reset role;

-- ===========================================================================
-- sync D3 — 다른 사용자의 행을 가리키는 자식 넣기·고치기: 막힌다 (사용자 C), 자기 행을 가리키면 들어간다
-- ===========================================================================
select pg_temp.login('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
insert into public.lists (id, name) values ('e2000000-0000-4000-8000-000000000001', 'C 목록');
insert into public.list_groups (id, name) values ('e2000000-0000-4000-8000-000000000002', 'C 그룹');
insert into public.tasks (id, list_id, title) values ('e2000000-0000-4000-8000-000000000003', 'e2000000-0000-4000-8000-000000000001', 'C 할 일');
insert into public.focus_records (id, type, start_at, end_at) values ('e2000000-0000-4000-8000-000000000004', 'pomodoro', now() - interval '1 hour', now());

select is(left(pg_temp.err($$insert into public.tasks (list_id, title) values ('e1000000-0000-4000-8000-000000000002', 'x')$$), 5), '42501',
  '[D3] 00 §3 tasks.list_id 가 남의 목록이면 넣기 거절');
select is(left(pg_temp.err($$insert into public.tasks (list_id, title, parent_id) values ('e2000000-0000-4000-8000-000000000001', 'x', 'e1000000-0000-4000-8000-000000000004')$$), 5), '42501',
  '[D3] 00 §3 tasks.parent_id 가 남의 할 일이면 넣기 거절');
select is(left(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('e1000000-0000-4000-8000-000000000004', 'x')$$), 5), '42501',
  '[D3] 00 §3 checklist_items.task_id 가 남의 할 일이면 넣기 거절');
select is(left(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('e1000000-0000-4000-8000-000000000004', 'x.jpg')$$), 5), '42501',
  '[D3] 00 §3 attachments.task_id 가 남의 할 일이면 넣기 거절');
select is(left(pg_temp.err($$insert into public.focus_records (task_id, type, start_at, end_at) values ('e1000000-0000-4000-8000-000000000004', 'pomodoro', now() - interval '1 hour', now())$$), 5), '42501',
  '[D3] 00 §3 focus_records.task_id 가 남의 할 일이면 넣기 거절');
select is(left(pg_temp.err($$insert into public.focus_segments (record_id, start_at, end_at) values ('e1000000-0000-4000-8000-000000000007', now() - interval '1 hour', now())$$), 5), '42501',
  '[D3] 00 §3 focus_segments.record_id 가 남의 기록이면 넣기 거절');
select is(left(pg_temp.err($$update public.tasks set list_id = 'e1000000-0000-4000-8000-000000000002' where id = 'e2000000-0000-4000-8000-000000000003'$$), 5), '42501',
  '[D3] 00 §3 내 할 일의 list_id 를 남의 목록으로 고치기 거절');
select is(left(pg_temp.err($$update public.tasks set parent_id = 'e1000000-0000-4000-8000-000000000004' where id = 'e2000000-0000-4000-8000-000000000003'$$), 5), '42501',
  '[D3] 00 §3 내 할 일의 parent_id 를 남의 할 일로 고치기 거절');
select is(left(pg_temp.err($$insert into public.lists (name, group_id) values ('x', 'e1000000-0000-4000-8000-000000000001')$$), 5), '42501',
  '[D3] 00 §3 lists.group_id 가 남의 그룹이면 넣기 거절 (계약 밖 같은 약속)');
select is(left(pg_temp.err($$insert into public.focus_segments (record_id, task_id, start_at, end_at) values ('e2000000-0000-4000-8000-000000000004', 'e1000000-0000-4000-8000-000000000004', now() - interval '1 hour', now())$$), 5), '42501',
  '[D3] 00 §3 focus_segments.task_id 가 남의 할 일이면 넣기 거절 (계약 밖 같은 약속)');

select is(pg_temp.err($$insert into public.tasks (list_id, title) values ('e2000000-0000-4000-8000-000000000001', '내 목록에 넣기')$$), 'OK',
  '[D3] 00 §3 tasks.list_id 가 내 목록이면 넣기 통과');
select is(pg_temp.err($$insert into public.tasks (list_id, title, parent_id) values ('e2000000-0000-4000-8000-000000000001', '하위', 'e2000000-0000-4000-8000-000000000003')$$), 'OK',
  '[D3] 00 §3 tasks.parent_id 가 내 할 일이면 넣기 통과');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('e2000000-0000-4000-8000-000000000003', '내 항목')$$), 'OK',
  '[D3] 00 §3 checklist_items.task_id 가 내 할 일이면 통과');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('e2000000-0000-4000-8000-000000000003', 'c.jpg')$$), 'OK',
  '[D3] 00 §3 attachments.task_id 가 내 할 일이면 통과');
select is(pg_temp.err($$insert into public.focus_records (task_id, type, start_at, end_at) values ('e2000000-0000-4000-8000-000000000003', 'pomodoro', now() - interval '1 hour', now())$$), 'OK',
  '[D3] 00 §3 focus_records.task_id 가 내 할 일이면 통과');
select is(pg_temp.err($$insert into public.focus_segments (record_id, task_id, start_at, end_at) values ('e2000000-0000-4000-8000-000000000004', 'e2000000-0000-4000-8000-000000000003', now() - interval '1 hour', now())$$), 'OK',
  '[D3] 00 §3 focus_segments.record_id·task_id 가 내 것이면 통과');
select is(pg_temp.err($$update public.tasks set list_id = 'e2000000-0000-4000-8000-000000000001', parent_id = null where id = 'e2000000-0000-4000-8000-000000000003'$$), 'OK',
  '[D3] 00 §3 내 목록으로 고치기 통과');
select is(pg_temp.err($$insert into public.lists (name, group_id) values ('그룹 소속', 'e2000000-0000-4000-8000-000000000002')$$), 'OK',
  '[D3] 00 §3 lists.group_id 가 내 그룹이면 통과');
reset role;

-- ===========================================================================
-- sync D4 — entitlements·plan_limits·deletions 직접 쓰기: 막힌다 (읽기는 된다)
-- ===========================================================================
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(left(pg_temp.err($$update public.entitlements set plan = 'pro' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$$), 5), '42501',
  '[D4] 00 §3 entitlements.plan 을 직접 고치면 거절 (R15 로만)');
select is(left(pg_temp.err($$insert into public.entitlements (user_id, plan) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'pro')$$), 5), '42501',
  '[D4] 00 §3 entitlements 직접 넣기 거절');
select is(left(pg_temp.err($$delete from public.entitlements where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$$), 5), '42501',
  '[D4] 00 §3 entitlements 직접 지우기 거절');
select is(left(pg_temp.err($$update public.plan_limits set max_lists = 99999 where plan = 'free'$$), 5), '42501',
  '[D4] 00 §3 plan_limits 직접 고치기 거절');
select is(left(pg_temp.err($$insert into public.plan_limits (plan, max_lists, max_tasks_per_list, max_checklist_items, max_uploads_per_day, max_reminders, max_attachments, max_subtask_depth) values ('free', 1, 1, 1, 1, 1, 1, 1)$$), 5), '42501',
  '[D4] 00 §3 plan_limits 직접 넣기 거절');
select is(left(pg_temp.err($$delete from public.plan_limits$$), 5), '42501',
  '[D4] 00 §3 plan_limits 직접 지우기 거절');
select is(left(pg_temp.err($$insert into public.deletions (user_id, table_name, row_id) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'tasks', gen_random_uuid())$$), 5), '42501',
  '[D4] 00 §3 deletions 직접 넣기 거절 (묘비는 T9 만 쓴다)');
select is(left(pg_temp.err($$update public.deletions set table_name = 'x'$$), 5), '42501',
  '[D4] 00 §3 deletions 직접 고치기 거절');
select is(left(pg_temp.err($$delete from public.deletions$$), 5), '42501',
  '[D4] 00 §3 deletions 직접 지우기 거절');
select is((select plan from public.entitlements), 'free', '[D4] 00 §3 entitlements 는 내 행을 읽을 수 있고 plan 은 그대로 free');
select ok((select count(*) from public.deletions) >= 1, '[D4] 00 §3 deletions 는 내 묘비를 읽을 수 있다');
reset role;

-- ===========================================================================
-- 저장소 버킷 (00 §3): 비공개, 경로 {user_id}/{task_id}/{attachment_id}, 첫 폴더가 내 ID 일 때만
-- ===========================================================================
select is((select public from storage.buckets where id = 'attachments'), false, '00 §3 저장소 버킷 attachments 는 비공개');
select is((select count(*)::int from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname like 'attachments_objects_%'), 3,
  '00 §3 저장소 정책이 올리기·읽기·지우기 셋 있다');

select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into storage.objects (bucket_id, name) values ('attachments', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/e1000000-0000-4000-8000-000000000004/e1000000-0000-4000-8000-000000000006')$$), 'OK',
  '00 §3 저장소 A 가 {A의 ID}/{할 일}/{첨부} 경로에 올리면 성공');
select is((select count(*)::int from storage.objects where bucket_id = 'attachments'), 1, '00 §3 저장소 A 는 자기 파일을 읽는다');
select is(left(pg_temp.err($$insert into storage.objects (bucket_id, name) values ('attachments', 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/x/y')$$), 5), '42501',
  '00 §3 저장소 A 가 다른 사람 ID 로 시작하는 경로에 올리기는 거절');
reset role;
select pg_temp.login('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
select is((select count(*)::int from storage.objects where bucket_id = 'attachments'), 0, '00 §3 저장소 C 는 A 의 파일을 읽지 못한다 (지우기는 저장소 API 로만 되고 정책은 위 셋 중 하나다)');
reset role;

-- ===========================================================================
-- 실시간 (00 §8.1): plan_limits 를 뺀 14개 테이블이 publication 에 있다
-- ===========================================================================
select is((select count(*)::int from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public'
            and tablename = any(array['profiles','entitlements','user_settings','list_groups','lists','tags','tasks','checklist_items','attachments','focus_records','focus_segments','sort_orders','pins','deletions'])),
  14, '00 §8.1 publication supabase_realtime 에 14개 테이블이 있다');
select is((select count(*)::int from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'plan_limits'), 0,
  '00 §8.1 plan_limits 는 publication 에 없다');

select * from finish();
rollback;
