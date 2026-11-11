-- 스프린트 1T — R10 switch_task_to_checklist 는 Pro 면 T6 항목 수 검사를 건너뛴다 (spec §5.4 [확인], Q21 (9) 결정 2026-11-10).
-- Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(26);

insert into auth.users (id, email) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-r10pro@test.local');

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

create function pg_temp.items(p_n integer) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_object('title', '항목' || g, 'sort_order', g) order by g) from generate_series(1, p_n) g
$$;

create temp table res (k text, v jsonb);
grant all on res to public;
grant execute on function pg_temp.err(text), pg_temp.items(integer) to public;

insert into public.lists (id, user_id, name) values
  ('f5000000-0000-4000-8000-0000000000a1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록 R10');
insert into public.tasks (id, user_id, list_id, title, kind)
select ('f5000000-0000-4000-8000-0000000000' || lpad(g::text, 2, '0'))::uuid, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
       'f5000000-0000-4000-8000-0000000000a1', '할 일 ' || g, 'text'
from generate_series(1, 20) g;

-- ===========================================================================
-- 무료 (A3·A6): 건너뛰지 않는다
-- ===========================================================================
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'free19', public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000001', 1, pg_temp.items(19));
select is((select kind from public.tasks where id = 'f5000000-0000-4000-8000-000000000001'), 'checklist', '§5.4 R10 무료: 항목 19개로 바꾸기는 통과한다 (Q21 (9) 회귀)');
select is((select count(*)::int from public.checklist_items where task_id = 'f5000000-0000-4000-8000-000000000001'), 19, '§5.4 R10 무료: 항목 19개가 들어갔다');
select is(pg_temp.err($$select public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000002', 1, pg_temp.items(20))$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 19, "attempted": 20}', '§5.4 R10 무료: 항목 20개는 LIMIT_EXCEEDED (limit 19, attempted 20)');
select is((select kind || '|' || (select count(*) from public.checklist_items where task_id = 'f5000000-0000-4000-8000-000000000002') from public.tasks where id = 'f5000000-0000-4000-8000-000000000002'),
  'text|0', '§5.4 R10 무료: 거절되면 모드도 항목도 그대로다');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('f5000000-0000-4000-8000-000000000001', '무료 20번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 19, "attempted": 20}', '§5.4 Q21 (9) 무료가 R10 으로 19개를 만든 뒤 일반 넣기 1개는 LIMIT_EXCEEDED (건너뛰지 않는다)');
-- 표지만 켠 무료: 표지만으로는 건너뛰지 않는다.
select set_config('app.r10_pro_items', 'on', true);
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('f5000000-0000-4000-8000-000000000001', '표지만 켠 무료')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 19, "attempted": 20}', '§5.4 Q21 (9) 표지가 켜져 있어도 무료는 T6 가 막는다 (Pro 인지도 확인)');
select set_config('app.r10_pro_items', 'off', true);

-- ===========================================================================
-- Pro (A4·A5): R10 은 항목 수를 검사하지 않고, 일반 넣기는 한도를 지킨다
-- ===========================================================================
reset role;
update public.entitlements set plan = 'pro' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'pro200', public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000003', 1, pg_temp.items(200));
select is((select kind from public.tasks where id = 'f5000000-0000-4000-8000-000000000003'), 'checklist', '§5.4 R10 Pro: 항목 200개(Pro 항목 한도 초과)로 바꾸기가 통과한다 (Q21 (9))');
select is((select count(*)::int from public.checklist_items where task_id = 'f5000000-0000-4000-8000-000000000003' and deleted_at is null), 200, '§5.4 R10 Pro: 살아 있는 항목이 보낸 개수(200)와 같다');
select is((select jsonb_array_length(v -> 'items') from res where k = 'pro200'), 200, '§7.6 R10 Pro: 응답 items 길이도 200');
insert into res select 'pro250', public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000004', 1, pg_temp.items(250));
select is((select kind || '|' || (select count(*) from public.checklist_items where task_id = 'f5000000-0000-4000-8000-000000000004' and deleted_at is null) from public.tasks where id = 'f5000000-0000-4000-8000-000000000004'),
  'checklist|250', '§5.4 R10 Pro: 항목 250개도 통과한다');
select is((select jsonb_array_length(v -> 'items') from res where k = 'pro250'), 250, '§7.6 R10 Pro: 응답 items 길이도 250');
-- 표지가 새지 않는다: 같은 트랜잭션의 R10 뒤 일반 넣기는 Pro 한도를 지킨다.
select is(current_setting('app.r10_pro_items', true) in ('off', ''), true, '§5.4 Q21 (9) R10 이 끝나면 표지가 꺼져 있다');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('f5000000-0000-4000-8000-000000000003', 'Pro R10 뒤 일반 넣기')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 199, "attempted": 201}', '§5.4 T6 R10 으로 200개가 된 할 일에 같은 트랜잭션에서 일반 넣기 1개는 LIMIT_EXCEEDED (limit 199)');

-- Pro 일반 넣기 경계: 198개 + 1개는 통과, 199개 + 1개는 거절
reset role;
insert into public.tasks (id, user_id, list_id, title, kind) values
  ('f5000000-0000-4000-8000-000000000b01', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', 'Pro 일반 198', 'checklist');
insert into public.checklist_items (user_id, task_id, title)
select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-000000000b01', '항목' || g from generate_series(1, 198) g;
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('f5000000-0000-4000-8000-000000000b01', 'Pro 199번째')$$),
  'OK', '§4.1 T6 Pro 일반 넣기: 항목 198개 + 1개는 통과한다 (새 총수 199 ≤ 한도)');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('f5000000-0000-4000-8000-000000000b01', 'Pro 200번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 199, "attempted": 200}', '§4.1 T6 Pro 일반 넣기: 항목 199개 + 1개는 LIMIT_EXCEEDED (limit 199, attempted 200)');

-- ===========================================================================
-- Pro → 무료로 되돌리면 다시 거절 (A6)
-- ===========================================================================
select public.set_plan('free');
select is(pg_temp.err($$select public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000005', 1, pg_temp.items(20))$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 19, "attempted": 20}', '§5.4 Q21 (9) Pro 로 R10 을 한 뒤 set_plan 으로 free 로 되돌리면 새 할 일의 R10 20개는 다시 거절된다');
select is((select kind from public.tasks where id = 'f5000000-0000-4000-8000-000000000005'), 'text', '§5.4 R10 free 로 되돌린 뒤 거절되면 모드가 그대로다');
select is((select kind from public.tasks where id = 'f5000000-0000-4000-8000-000000000003'), 'checklist', '§5.4 R10 free 로 되돌려도 Pro 때 만든 항목 200개 할 일은 그대로다');
select public.set_plan('pro');

-- ===========================================================================
-- R10 나머지 약속 (A7): Pro 에서도 version 충돌·멱등·한 트랜잭션
-- ===========================================================================
select is(pg_temp.err($$select public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000006', 99, pg_temp.items(3))$$) like 'PT409|VERSION_CONFLICT|%',
  true, '§7.1 R10 Pro: 기대 version 이 다르면 VERSION_CONFLICT');
select is(pg_temp.err($$select public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000007', 1,
  '[{"id": "f5000000-0000-4000-8000-0000000000f1", "title": "x"}]'::jsonb)$$), 'OK', '§7.1 R10 Pro: 새 항목 ID 로 처음 부르기');
select is(pg_temp.err($$select public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000007', 2,
  '[{"id": "f5000000-0000-4000-8000-0000000000f1", "title": "x"}]'::jsonb)$$), 'OK', '§7.1 R10 Pro: 같은 첫 항목 ID 로 다시 부르면 오류 없이 저장된 결과를 돌려준다 (멱등)');
select is((select count(*)::int from public.checklist_items where task_id = 'f5000000-0000-4000-8000-000000000007'), 1, '§7.1 R10 Pro: 다시 불러도 항목은 하나');
select is(left(pg_temp.err($$select public.switch_task_to_checklist('f5000000-0000-4000-8000-000000000008', 1,
  '[{"title": "정상"}, {"title": "정상 2"}, {"no_such_column": 1}]'::jsonb)$$), 16),
  'PT400|VALIDATION', '§7.1 R10 Pro: 항목 한 행이 잘못되면(알 수 없는 열) VALIDATION');
select is((select kind || '|' || (select count(*) from public.checklist_items where task_id = 'f5000000-0000-4000-8000-000000000008') from public.tasks where id = 'f5000000-0000-4000-8000-000000000008'),
  'text|0', '§7.1 R10 Pro: 그때 모드도 항목도 그대로다 (한 트랜잭션)');
select is(current_setting('app.r10_pro_items', true) in ('off', ''), true, '§5.4 Q21 (9) 거절된 R10 뒤에도 표지가 꺼져 있다');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('f5000000-0000-4000-8000-000000000003', '거절 뒤 일반 넣기')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 199, "attempted": 201}', '§4.1 T6 거절된 R10 뒤에도 Pro 일반 넣기는 한도를 지킨다');

select * from finish();
rollback;
