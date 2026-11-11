-- 스프린트 1 — R8 bulk_tasks, R9 set_checklist_item_checked, R10 switch_task_to_checklist (ITEM-029~031).
-- Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(48);

insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-bulk@test.local'),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'c-bulk@test.local');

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

create temp table res (k text, v jsonb);
grant all on res to public;

insert into public.lists (id, user_id, name) values
  ('f4000000-0000-4000-8000-0000000000a1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록 L'),
  ('f4000000-0000-4000-8000-0000000000a2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록 M'),
  ('f4000000-0000-4000-8000-0000000000a3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록 N 97개');
insert into public.tasks (id, user_id, list_id, title) values
  ('f4000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 't1'),
  ('f4000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 't2'),
  ('f4000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 't3'),
  ('f4000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 't4'),
  ('f4000000-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 't5'),
  ('f4000000-0000-4000-8000-000000000006', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 't6'),
  ('f4000000-0000-4000-8000-000000000007', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 't7');
insert into public.tasks (id, user_id, list_id, title) values
  ('f4000000-0000-4000-8000-0000000000c1', 'cccccccc-cccc-4ccc-8ccc-cccccccccccc', (select id from public.lists where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc' and is_inbox), 'C 의 할 일');
insert into public.tasks (id, user_id, list_id, title, start_local, due_local, repeat_rule, repeat_basis) values
  ('f4000000-0000-4000-8000-000000000008', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', '반복 할 일',
   '2026-10-21 09:00', '2026-10-21 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=3', 'due');

select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

-- ===========================================================================
-- R8 bulk_tasks (spec §5.11.3, §5.11.6, §7.6 일괄 작업)
-- ===========================================================================
insert into res select 'ts', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000001', 'f4000000-0000-4000-8000-000000000002']::uuid[], 'setCompletedAt', '"2026-10-20T18:00:00+09:00"'::jsonb);
select is((select jsonb_array_length(v -> 'updated')::text || '|' || jsonb_array_length(v -> 'failed')::text from res where k = 'ts'), '2|0',
  '§7.6 R8 setCompletedAt: 할 일 2개를 보내면 updated 2개, failed 0개');
select is((select count(*)::int from public.tasks where id in ('f4000000-0000-4000-8000-000000000001', 'f4000000-0000-4000-8000-000000000002') and completed_at = '2026-10-20 18:00:00+09'), 2,
  '§7.6 R8 setCompletedAt: 완료 시각이 바뀐다');
insert into res select 'mix', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000001', 'f4000000-0000-4000-8000-0000000000c1']::uuid[], 'setPriority', '3'::jsonb);
select is((select (v -> 'updated' ->> 0) || '|' || (v -> 'failed' -> 0 ->> 'id') || '|' || (v -> 'failed' -> 0 ->> 'code') from res where k = 'mix'),
  'f4000000-0000-4000-8000-000000000001|f4000000-0000-4000-8000-0000000000c1|NOT_FOUND', '§7.6 R8 다른 사용자 ID 를 섞으면 failed 에 {id, code: NOT_FOUND} 로 들어가고 나머지는 처리된다');
select is((select priority::text from public.tasks where id = 'f4000000-0000-4000-8000-000000000001'), '3', '§7.6 R8 setPriority 가 동작한다');
select is((select priority::text from public.tasks where id = 'f4000000-0000-4000-8000-0000000000c1'), null, '§7.6 R8 다른 사용자의 할 일은 보이지도 바뀌지도 않는다 (RLS)');

insert into res select 'complete', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000003']::uuid[], 'complete');
select is((select status from public.tasks where id = 'f4000000-0000-4000-8000-000000000003'), 'completed', '§7.6 R8 complete 가 동작한다');
insert into res select 'reopen', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000003']::uuid[], 'reopen');
select is((select status || '|' || coalesce(completed_at::text, 'null') from public.tasks where id = 'f4000000-0000-4000-8000-000000000003'), 'open|null', '§7.6 R8 reopen 이 동작한다');
insert into res select 'move', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000004']::uuid[], 'move', '"f4000000-0000-4000-8000-0000000000a2"'::jsonb);
select is((select list_id::text from public.tasks where id = 'f4000000-0000-4000-8000-000000000004'), 'f4000000-0000-4000-8000-0000000000a2', '§7.6 R8 move 가 동작한다 (value = 목록 ID)');
insert into res select 'tags', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000005']::uuid[], 'setTags', '["업무", "급함"]'::jsonb);
select is((select tags::text from public.tasks where id = 'f4000000-0000-4000-8000-000000000005'), '{업무,급함}', '§7.6 R8 setTags 가 동작한다 (value = 태그 배열)');
insert into res select 'delete', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000006']::uuid[], 'delete');
select is((select deleted_at is not null from public.tasks where id = 'f4000000-0000-4000-8000-000000000006'), true, '§7.6 R8 delete 가 동작한다 (휴지통으로)');

-- 반복 할 일이 섞인 complete 는 repeat_result 대로 저장된다
insert into res select 'rep', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000008', 'f4000000-0000-4000-8000-000000000007']::uuid[], 'complete', null,
  $${"f4000000-0000-4000-8000-000000000008": {"task": {"start_local": "2026-10-28T09:00:00", "due_local": "2026-10-28T10:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=2"},
        "completedInstance": {"id": "f4000000-0000-4000-8000-000000000009", "start_local": "2026-10-21T09:00:00", "due_local": "2026-10-21T10:00:00"}}}$$::jsonb);
select is((select jsonb_array_length(v -> 'updated')::text from res where k = 'rep'), '2', '§7.6 R8 반복 할 일이 섞인 complete 도 둘 다 updated');
select is((select start_local::text || '|' || status from public.tasks where id = 'f4000000-0000-4000-8000-000000000008'), '2026-10-28 09:00:00|open',
  '§5.11.6 R8 반복 할 일의 complete 는 repeat_result 대로 원본이 다음 회차로 옮겨진다');
select is((select status || '|' || repeat_origin_id::text from public.tasks where id = 'f4000000-0000-4000-8000-000000000009'),
  'completed|f4000000-0000-4000-8000-000000000008', '§5.11.6 R8 완료 사본이 저장된다');
select is((select status from public.tasks where id = 'f4000000-0000-4000-8000-000000000007'), 'completed', '§5.11.6 R8 반복이 아닌 할 일은 그대로 완료된다');
select is(left(pg_temp.err($$select public.bulk_tasks(array['f4000000-0000-4000-8000-000000000001']::uuid[], 'explode')$$), 16), 'PT400|VALIDATION', '§7.6 R8 op 가 일곱 가지 밖이면 VALIDATION');
select is(left(pg_temp.err($$select public.bulk_tasks(array['f4000000-0000-4000-8000-000000000001']::uuid[], 'move', '"not-a-uuid"'::jsonb)$$), 16), 'PT400|VALIDATION', '§7.6 R8 move 의 value 가 목록 ID 가 아니면 VALIDATION');

-- A17: 미완료 97개인 목록으로 2개를 move → ID 마다 따로 처리
reset role;
insert into public.tasks (user_id, list_id, title)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a3', 'N' || g from generate_series(1, 97) g;
insert into public.tasks (id, user_id, list_id, title) values
  ('f4000000-0000-4000-8000-000000000011', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a2', '옮길 첫째'),
  ('f4000000-0000-4000-8000-000000000012', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a2', '옮길 둘째');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'move2', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000011', 'f4000000-0000-4000-8000-000000000012']::uuid[], 'move', '"f4000000-0000-4000-8000-0000000000a3"'::jsonb);
select is((select jsonb_array_length(v -> 'updated')::text || '|' || jsonb_array_length(v -> 'failed')::text from res where k = 'move2'), '1|1',
  '§7.6 A17 R8 미완료 97개 목록으로 2개를 move 하면 updated 1개 + failed 1개 (ID 마다 따로 처리)');
select is((select v -> 'failed' -> 0 ->> 'code' from res where k = 'move2'), 'LIMIT_EXCEEDED', '§7.6 A17 R8 failed 의 code 는 LIMIT_EXCEEDED');
select is((select count(*)::int from public.tasks where list_id = 'f4000000-0000-4000-8000-0000000000a3' and status = 'open' and deleted_at is null), 98,
  '§7.6 A17 R8 목록의 미완료 수는 98 (전체 거절이 아니다)');
select is((select list_id::text from public.tasks where id = 'f4000000-0000-4000-8000-000000000012'), 'f4000000-0000-4000-8000-0000000000a2', '§7.6 A17 R8 실패한 할 일은 원래 목록에 남는다');
select is(pg_temp.err($$select public.bulk_tasks(array['f4000000-0000-4000-8000-000000000012']::uuid[], 'move', '"f4000000-0000-4000-8000-0000000000a3"'::jsonb)$$), 'OK',
  '§7.6 R8 한도 실패는 호출 전체의 오류가 아니라 failed 로만 알린다');

-- 완료 상태 이동은 통과 (A49 다): R8 move
reset role;
insert into public.tasks (id, user_id, list_id, title, status, completed_at) values
  ('f4000000-0000-4000-8000-000000000013', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a2', '완료된 할 일', 'completed', now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'move3', public.bulk_tasks(array['f4000000-0000-4000-8000-000000000013']::uuid[], 'move', '"f4000000-0000-4000-8000-0000000000a3"'::jsonb);
select is((select jsonb_array_length(v -> 'updated')::text from res where k = 'move3'), '1', '§5.3 A49 T5 R8 move 로 완료 할 일을 가득 찬 목록으로 옮기기는 통과 (더할 수 0)');

-- ===========================================================================
-- R9 set_checklist_item_checked (spec §5.5, §5.11.4, §7.7)
-- ===========================================================================
reset role;
insert into public.tasks (id, user_id, list_id, title, kind, status, completed_at, progress) values
  ('f4000000-0000-4000-8000-000000000020', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', '모두 완료된 체크리스트', 'checklist', 'completed', now(), 100),
  ('f4000000-0000-4000-8000-000000000030', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', '마지막 항목만 남음', 'checklist', 'open', null, 50);
insert into public.checklist_items (id, user_id, task_id, title, is_checked, completed_at) values
  ('f4000000-0000-4000-8000-000000000021', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-000000000020', '항목 1', true, now()),
  ('f4000000-0000-4000-8000-000000000022', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-000000000020', '항목 2', true, now()),
  ('f4000000-0000-4000-8000-000000000031', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-000000000030', '항목 3', true, now());
insert into public.checklist_items (id, user_id, task_id, title) values
  ('f4000000-0000-4000-8000-000000000032', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-000000000030', '항목 4');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

insert into res select 'u1', public.set_checklist_item_checked('f4000000-0000-4000-8000-000000000021', 1, false, 50);
select is((select is_checked::text from public.checklist_items where id = 'f4000000-0000-4000-8000-000000000021'), 'false', '§5.5 R9 항목을 미완료로 바꾼다');
select is((select status || '|' || coalesce(completed_at::text, 'null') || '|' || progress from public.tasks where id = 'f4000000-0000-4000-8000-000000000020'), 'open|null|50',
  '§5.11.5 R9 모든 항목이 완료였던 부모는 미완료로 돌아오고 진행률이 쓰인다');
select is((select v -> 'parentTask' ->> 'status' from res where k = 'u1'), 'open', '§7.7 R9 응답에 parentTask 가 온다');
select is((select v -> 'item' ->> 'is_checked' from res where k = 'u1'), 'false', '§7.7 R9 응답의 item 은 바뀐 항목');

insert into res select 'c1', public.set_checklist_item_checked('f4000000-0000-4000-8000-000000000032', 1, true, 100, 'completed');
select is((select is_checked::text from public.checklist_items where id = 'f4000000-0000-4000-8000-000000000032'), 'true', '§5.5 R9 마지막 항목 체크가 저장된다');
select is((select status || '|' || progress from public.tasks where id = 'f4000000-0000-4000-8000-000000000030'), 'completed|100',
  '§5.5 R9 마지막 항목 체크 + task_status completed + progress 100 이 한 번에 저장된다');
select is((select v -> 'task' ->> 'status' from res where k = 'c1'), 'completed', '§7.7 R9 응답에 task 가 온다');

-- 휴지통·닫힌 목록 할 일의 항목
reset role;
insert into public.tasks (id, user_id, list_id, title, kind, deleted_at) values
  ('f4000000-0000-4000-8000-000000000040', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', '휴지통 체크리스트', 'checklist', now());
insert into public.lists (id, user_id, name, is_closed) values ('f4000000-0000-4000-8000-0000000000b1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '보관 목록', true);
insert into public.tasks (id, user_id, list_id, title, kind, progress) values
  ('f4000000-0000-4000-8000-000000000050', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000b1', '보관 목록 체크리스트', 'checklist', 100);
insert into public.checklist_items (id, user_id, task_id, title, is_checked) values
  ('f4000000-0000-4000-8000-000000000041', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-000000000040', '휴지통 항목', false),
  ('f4000000-0000-4000-8000-000000000051', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-000000000050', '보관 목록 항목', false);
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$select public.set_checklist_item_checked('f4000000-0000-4000-8000-000000000041', 1, true)$$), 'PT403|IN_TRASH|{}',
  '§5.11.4 R9 휴지통 할 일의 항목은 IN_TRASH (진행률이 같아 부모 행을 고치지 않는 호출에서도)');
select is(pg_temp.err($$select public.set_checklist_item_checked('f4000000-0000-4000-8000-000000000051', 1, true, 100)$$), 'PT403|LIST_CLOSED|{}',
  '§5.11.4 R9 닫힌 목록 할 일의 항목은 LIST_CLOSED (진행률이 같아도)');
select is((select is_checked::text from public.checklist_items where id = 'f4000000-0000-4000-8000-000000000041'), 'false', '§5.11.4 R9 휴지통 할 일의 항목은 바뀌지 않았다');
select is((select is_checked::text from public.checklist_items where id = 'f4000000-0000-4000-8000-000000000051'), 'false', '§5.11.4 R9 닫힌 목록 할 일의 항목은 바뀌지 않았다');
select ok(pg_temp.err($$select public.set_checklist_item_checked('f4000000-0000-4000-8000-000000000022', 99, false)$$) like 'PT409|VERSION_CONFLICT|%', '§7.1 R9 기대 version 이 다르면 VERSION_CONFLICT');
select is(pg_temp.err($$select public.set_checklist_item_checked(gen_random_uuid(), 1, true)$$), 'PT404|NOT_FOUND|{}', '§7.1 R9 없는 항목은 NOT_FOUND');

-- ===========================================================================
-- R10 switch_task_to_checklist (spec §5.4, §7.6 수정)
-- ===========================================================================
reset role;
insert into public.tasks (id, user_id, list_id, title, kind) values
  ('f4000000-0000-4000-8000-000000000060', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', '19개로 바꾸기', 'text'),
  ('f4000000-0000-4000-8000-000000000061', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', '20개로 바꾸기', 'text'),
  ('f4000000-0000-4000-8000-000000000062', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 'Pro 20개로 바꾸기', 'text'),
  ('f4000000-0000-4000-8000-000000000063', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4000000-0000-4000-8000-0000000000a1', 'Pro 200개로 바꾸기', 'text');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'r10a', public.switch_task_to_checklist('f4000000-0000-4000-8000-000000000060', 1,
  (select jsonb_agg(jsonb_build_object('title', '항목' || g, 'sort_order', g) order by g) from generate_series(1, 19) g));
select is((select kind from public.tasks where id = 'f4000000-0000-4000-8000-000000000060'), 'checklist', '§5.4 R10 무료: 항목 19개로 바꾸기는 통과한다 (19 − 1 = 18 < 19)');
select is((select count(*)::int from public.checklist_items where task_id = 'f4000000-0000-4000-8000-000000000060'), 19, '§5.4 R10 항목 19개가 들어갔다');
select is((select jsonb_array_length(v -> 'items')::text from res where k = 'r10a'), '19', '§7.6 R10 응답의 items');
select is(pg_temp.err($$select public.switch_task_to_checklist('f4000000-0000-4000-8000-000000000061', 1,
  (select jsonb_agg(jsonb_build_object('title', '항목' || g, 'sort_order', g) order by g) from generate_series(1, 20) g))$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 19, "attempted": 20}', '§5.4 R10 무료: 항목 20개는 LIMIT_EXCEEDED (20 − 1 = 19 < 19 거짓)');
select is((select kind from public.tasks where id = 'f4000000-0000-4000-8000-000000000061'), 'text', '§5.4 R10 거절되면 모드도 바뀌지 않는다');
select is((select count(*)::int from public.checklist_items where task_id = 'f4000000-0000-4000-8000-000000000061'), 0, '§5.4 R10 거절되면 항목도 들어가지 않는다');
select is(pg_temp.err($$select public.switch_task_to_checklist('f4000000-0000-4000-8000-000000000060', 99, '[]'::jsonb)$$) like 'PT409|VERSION_CONFLICT|%', true, '§7.1 R10 기대 version 이 다르면 VERSION_CONFLICT');
reset role;
update public.entitlements set plan = 'pro' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$select public.switch_task_to_checklist('f4000000-0000-4000-8000-000000000062', 1,
  (select jsonb_agg(jsonb_build_object('title', '항목' || g, 'sort_order', g) order by g) from generate_series(1, 20) g))$$),
  'OK', '§5.4 R10 Pro: 항목 20개도 통과한다');
select is(pg_temp.err($$select public.switch_task_to_checklist('f4000000-0000-4000-8000-000000000063', 1,
  (select jsonb_agg(jsonb_build_object('title', '항목' || g, 'sort_order', g) order by g) from generate_series(1, 200) g))$$),
  'OK', '§5.4 R10 Pro 는 항목 수를 검사하지 않는다: 항목 200개도 통과한다 (Q21 (9) 결정 2026-11-10, 옛 임시 처리 「T6 한도가 막는다」 대체)');
select is((select kind || '|' || (select count(*) from public.checklist_items where task_id = 'f4000000-0000-4000-8000-000000000063') from public.tasks where id = 'f4000000-0000-4000-8000-000000000063'),
  'checklist|200', '§5.4 R10 Pro 항목 200개: 모드가 checklist 이고 항목 200개가 들어갔다 (Q21 (9))');
select is(pg_temp.err($$select public.switch_task_to_checklist('f4000000-0000-4000-8000-000000000062', 2,
  (select jsonb_agg(jsonb_build_object('id', 'f4000000-0000-4000-8000-0000000000f0', 'title', 'x') ) ))$$), 'OK', '§7.1 R10 새 항목 ID 로 처음 부르기');
select is(pg_temp.err($$select public.switch_task_to_checklist('f4000000-0000-4000-8000-000000000062', 2,
  '[{"id": "f4000000-0000-4000-8000-0000000000f0", "title": "x"}]'::jsonb)$$), 'OK', '§7.1 R10 같은 항목 ID 로 다시 부르면 오류 없이 저장된 결과를 돌려준다 (멱등)');
select is((select count(*)::int from public.checklist_items where id = 'f4000000-0000-4000-8000-0000000000f0'), 1, '§7.1 R10 다시 불러도 항목은 하나');

select * from finish();
rollback;
