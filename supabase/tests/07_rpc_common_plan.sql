-- 스프린트 1 — 서버 함수 공통 약속(ITEM-021)과 R15 요금제 바꾸기(ITEM-036). Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(34);

insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-rpc@test.local'),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'c-rpc@test.local');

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

-- ---------------------------------------------------------------------------
-- 00 §5.1·§3 RPC 공통: 로그인 사용자가 실행할 수 있는 public 함수는 R1~R15 와 R29(가입 여부 확인 email_exists)뿐이고,
-- 모두 호출한 사용자 권한(security invoker)이다 (R15 set_plan 과 R29 email_exists 만 예외). anon 이 실행할 수 있는 함수는 R29 하나뿐이고
-- public(PUBLIC)의 실행 권한은 거뒀다.
-- ---------------------------------------------------------------------------
select is(
  (select string_agg(p.proname, ',' order by p.proname) from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind = 'f' and has_function_privilege('authenticated', p.oid, 'execute')),
  'apply_repeat_scope,bulk_tasks,catch_up_task_repeat,delete_list,delete_tag,email_exists,purge_tasks,put_pins,rename_tag,restore_tasks,save_focus_record,search_parent_candidates,set_checklist_item_checked,set_plan,set_task_status,switch_task_to_checklist,trash_tasks',
  '00 §5.2 로그인 사용자가 실행할 수 있는 public 함수는 R1~R15 (R12 는 둘)와 R29 email_exists 뿐이다');
select is(
  (select string_agg(p.proname, ',' order by p.proname) from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind = 'f' and p.prosecdef and has_function_privilege('authenticated', p.oid, 'execute')),
  'email_exists,set_plan', '00 §3 RPC 는 모두 security invoker 이고 예외는 R15 set_plan 과 R29 email_exists 둘');
select is(
  (select string_agg(p.proname, ',' order by p.proname) from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind = 'f' and has_function_privilege('anon', p.oid, 'execute')),
  'email_exists', '00 §3 anon 이 실행할 수 있는 public 함수는 R29 email_exists 하나뿐이다');
select is(
  (select count(*)::int from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind = 'f' and has_function_privilege('public', p.oid, 'execute')),
  0, '00 §3 public(PUBLIC)은 public 스키마의 어떤 함수도 실행할 수 없다');
select is(
  (select string_agg(n.nspname || '.' || p.proname, ',' order by n.nspname, p.proname) from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where p.prosecdef and n.nspname in ('public', 'app_internal')),
  'app_internal.t8_after_user_insert,app_internal.t9_record_deletion,public.email_exists,public.provision_user_defaults,public.set_plan',
  '00 §3 security definer 는 T8·T9·R15·R29 와 T8 이 부르는 행 만들기 함수뿐');
select is(
  (select count(*)::int from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where p.prosecdef and n.nspname in ('public', 'app_internal')
      and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')),
  0, '00 §3 security definer 함수는 모두 search_path 가 고정돼 있다');

-- ---------------------------------------------------------------------------
-- 00 §5.1·spec §7.1: VERSION_CONFLICT(409)+현재 행, NOT_FOUND(404), 비로그인 거절
-- ---------------------------------------------------------------------------
insert into public.tasks (id, user_id, list_id, title) values
  ('f1000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '내 할 일');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select ok(pg_temp.err($$select public.set_task_status('f1000000-0000-4000-8000-000000000001', 99, 'completed')$$)
  like 'PT409|VERSION_CONFLICT|%"version": 1%', '§7.1 VERSION_CONFLICT 기대 version 이 다르면 409 와 현재 행(version 1)이 detail 로 온다 (R1)');
select is((select status from public.tasks where id = 'f1000000-0000-4000-8000-000000000001'), 'open', '§7.1 VERSION_CONFLICT 뒤에도 할 일은 바뀌지 않았다');
select ok(pg_temp.err($$select public.set_task_status('f1000000-0000-4000-8000-000000000001', 1, 'completed')$$) = 'OK', '00 §5.1 기대 version 이 맞으면 R1 이 통과한다');

reset role;
select pg_temp.login('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
select is(pg_temp.err($$select public.set_task_status('f1000000-0000-4000-8000-000000000001', 2, 'open')$$),
  'PT404|NOT_FOUND|{}', '§7.1 NOT_FOUND 다른 사용자의 할 일 ID 로 R1 을 부르면 404');
select is(pg_temp.err($$select public.set_task_status(gen_random_uuid(), 1, 'open')$$),
  'PT404|NOT_FOUND|{}', '§7.1 NOT_FOUND 없는 ID 로 R1 을 부르면 404');
select is(pg_temp.err($$select public.trash_tasks(array['f1000000-0000-4000-8000-000000000001'::uuid])$$),
  'PT404|NOT_FOUND|{"id": "f1000000-0000-4000-8000-000000000001"}', '§7.1 NOT_FOUND 다른 사용자의 할 일 ID 로 R4 를 부르면 404');
select is((select status from public.tasks where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' limit 1), null, '00 §3 C 는 A 의 할 일을 볼 수 없다 (RPC 안에서도 RLS 가 그대로 걸린다)');
reset role;
select is((select status from public.tasks where id = 'f1000000-0000-4000-8000-000000000001'), 'completed', '00 §3 C 의 시도 뒤에도 A 의 할 일 상태는 그대로다');

select set_config('request.jwt.claims', '{"role":"anon"}', true);
select set_config('role', 'anon', true);
select is(left(pg_temp.err($$select public.set_task_status('f1000000-0000-4000-8000-000000000001', 1, 'open')$$), 5), '42501',
  '00 §3 비로그인(anon)은 RPC 를 호출할 수 없다 (R1)');
select is(left(pg_temp.err($$select public.set_plan('pro')$$), 5), '42501', '00 §3 비로그인(anon)은 set_plan 도 호출할 수 없다');
select is(left(pg_temp.err($$select public.provision_user_defaults('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')$$), 5), '42501',
  'Q19 비로그인(anon)은 보충 함수를 호출할 수 없다');
reset role;
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(left(pg_temp.err($$select public.provision_user_defaults('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')$$), 5), '42501',
  'Q19 로그인 사용자(authenticated)도 보충 함수를 호출할 수 없다');
reset role;

-- ===========================================================================
-- R15 set_plan (spec §1, §4.1, §7.4 PATCH /me)
-- ===========================================================================
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is((select plan from public.entitlements), 'free', '§4.1 R15 가입한 계정의 plan 은 free');
select is((public.set_plan('pro')) ->> 'plan', 'pro', '§7.4 R15 set_plan(pro) 는 {plan: pro} 를 돌려준다');
select is((select plan from public.entitlements), 'pro', '§7.4 R15 entitlements.plan 이 pro 로 바뀐다');
insert into public.tasks (id, list_id, title, start_local, reminders) values
  ('f1000000-0000-4000-8000-000000000002', (select id from public.lists where is_inbox), '알림 5개', '2026-10-21 09:00', array['a', 'b', 'c', 'd', 'e']);
select is((select cardinality(reminders)::text from public.tasks where id = 'f1000000-0000-4000-8000-000000000002'), '5',
  '§5.10.1 R15 pro 로 바꾸면 알림 5개 넣기가 통과한다');
select is((public.set_plan('free')) ->> 'plan', 'free', '§7.4 R15 set_plan(free) 로 되돌아간다');
select is((select plan from public.entitlements), 'free', '§7.4 R15 plan 이 free 로 되돌아갔다');
select is(left(pg_temp.err($$select public.set_plan('gold')$$), 16), 'PT400|VALIDATION', '§7.4 R15 free/pro 밖의 값은 VALIDATION');
select is(left(pg_temp.err($$select public.set_plan(null)$$), 16), 'PT400|VALIDATION', '§7.4 R15 null 은 VALIDATION');
reset role;

select pg_temp.login('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
select public.set_plan('pro');
reset role;
select is((select plan from public.entitlements where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), 'free',
  '§7.4 R15 다른 사용자의 entitlements 는 바꿀 수 없다 (C 가 호출해도 A 는 free)');
select is((select plan from public.entitlements where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'), 'pro', '§7.4 R15 호출한 사용자(C)의 행만 바뀐다');

-- A28: set_plan 으로 pro 가 되면 10번째 목록이 들어가고, 299개 Pro 에서 300번째는 거절된다. free 로 되돌린다.
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into public.lists (name) select '일반' || g from generate_series(1, 9) g;
select is(pg_temp.err($$insert into public.lists (name) values ('열 번째')$$), 'PT422|LIMIT_EXCEEDED|{"limit": 9, "attempted": 10}',
  '§4.1 T21 무료 일반 목록 9개에서 10번째는 LIMIT_EXCEEDED');
select public.set_plan('pro');
select is(pg_temp.err($$insert into public.lists (name) values ('열 번째')$$), 'OK', '§4.1 T21 set_plan(pro) 뒤에는 10번째 목록이 들어간다');
insert into public.lists (name) select '일반' || g from generate_series(11, 299) g;
select is((select count(*)::text from public.lists where not is_inbox), '299', '§4.1 T21 Pro 일반 목록 299개');
select is(pg_temp.err($$insert into public.lists (name) values ('300번째')$$), 'PT422|LIMIT_EXCEEDED|{"limit": 299, "attempted": 300}',
  '§4.1 T21 보관하지 않은 일반 목록이 299개가 된 Pro 에서 300번째는 LIMIT_EXCEEDED');
select public.set_plan('free');
select is((select plan from public.entitlements), 'free', '§4.1 T21 set_plan(free) 로 되돌린다');
reset role;

-- 한도 숫자는 plan_limits 열을 읽는다: 트리거·함수 본문에 한도 숫자 리터럴이 없다 (한도 값 9·99·19·199·299·999)
-- validate_repeat_rule 의 정규식 문자 클래스 [0-9] 는 한도 숫자가 아니라서 제외한다.
select is(
  (select string_agg(p.proname, ',') from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'app_internal') and p.prokind = 'f'
      and p.proname not like 'policy_%' and p.proname <> 'validate_repeat_rule'
      and p.prosrc ~ '(^|[^0-9.])(9|99|19|199|299|999)([^0-9]|$)'),
  null::text, 'ITEM-522 한도 값(9·99·19·199·299·999)이 트리거·함수 본문에 숫자로 적혀 있지 않다 (plan_limits 열에서 읽는다)');

select * from finish();
rollback;
