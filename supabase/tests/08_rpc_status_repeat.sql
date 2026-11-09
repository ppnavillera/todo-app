-- 스프린트 1 — R1 set_task_status, R2 catch_up_task_repeat, R3 apply_repeat_scope (ITEM-022~024).
-- Q4: begin … finish … rollback 형태의 pgTAP. 서버는 반복 발생일을 계산하지 않는다: 아래 repeat_result 는 클라이언트가 계산했다고 보고 보낸다.
begin;
select plan(66);

insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-r1@test.local');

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
create temp table snap (k text primary key, version integer, changed_at timestamptz, updated_at timestamptz);
grant all on snap to public;

-- 준비 (postgres 로)
insert into public.lists (id, user_id, name) values
  ('f2000000-0000-4000-8000-0000000000a1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록 L'),
  ('f2000000-0000-4000-8000-0000000000a2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '가득 찬 목록');
insert into public.lists (id, user_id, name, is_closed) values
  ('f2000000-0000-4000-8000-0000000000a3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '보관 목록', true);

-- 반복 아닌 할 일 P 와 하위 C
insert into public.tasks (id, user_id, list_id, title) values
  ('f2000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '부모 P');
insert into public.tasks (id, user_id, list_id, title, parent_id) values
  ('f2000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '하위 C', 'f2000000-0000-4000-8000-000000000001');
-- §5.9.7 예: 매주 수요일 09:00~10:00, COUNT=3
insert into public.tasks (id, user_id, list_id, title, start_local, due_local, time_zone, repeat_rule, repeat_basis) values
  ('f2000000-0000-4000-8000-000000000010', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '주간 W',
   '2026-10-21 09:00', '2026-10-21 10:00', 'Asia/Seoul', 'FREQ=WEEKLY;BYDAY=WE;COUNT=3', 'due');
-- 휴지통, 보관 목록 할 일
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('f2000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '휴지통', now());
insert into public.tasks (id, user_id, list_id, title) values
  ('f2000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a3', '보관 목록 할 일');

select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

-- ===========================================================================
-- R1 (spec §5.9.7, §5.11.4, §7.6 상태 바꾸기)
-- ===========================================================================
insert into res select 'p1', public.set_task_status('f2000000-0000-4000-8000-000000000001', 1, 'completed', null,
  array['f2000000-0000-4000-8000-000000000002']::uuid[]);
select is((select status from public.tasks where id = 'f2000000-0000-4000-8000-000000000001'), 'completed',
  '§7.6 R1 반복 아닌 할 일을 completed 로 보내면 닫힌다');
select is((select status from public.tasks where id = 'f2000000-0000-4000-8000-000000000002'), 'completed',
  '§5.5 R1 함께 보낸 하위 할 일 ID 도 닫힌다 (부모 완료 때 하위 함께 완료 [추정], 00 §9)');
select is((select v -> 'completedChildIds' ->> 0 from res where k = 'p1'), 'f2000000-0000-4000-8000-000000000002',
  '§7.6 R1 응답 completedChildIds 에 닫은 하위 할 일 ID 가 담긴다');
select ok((select completed_at is not null from public.tasks where id = 'f2000000-0000-4000-8000-000000000001'), '§4.5 R1 완료 시각이 들어간다');

-- §5.9.7 예: 10-21 완료 → 원본 10-28 09:00~10:00 미완료 COUNT=2, 완료 사본 10-21 09:00~10:00 완료 규칙 없음
insert into res select 'w1', public.set_task_status('f2000000-0000-4000-8000-000000000010', 1, 'completed', '2026-10-21 09:40:12+09', null,
  $${"task": {"start_local": "2026-10-28T09:00:00", "due_local": "2026-10-28T10:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=2",
              "next_occurrence_at": "2026-11-04T09:00:00+09:00", "progress": 0, "ex_dates": []},
     "completedInstance": {"id": "f2000000-0000-4000-8000-000000000011", "start_local": "2026-10-21T09:00:00", "due_local": "2026-10-21T10:00:00"}}$$::jsonb);
select is((select start_local::text || '|' || due_local::text || '|' || status || '|' || repeat_rule from public.tasks where id = 'f2000000-0000-4000-8000-000000000010'),
  '2026-10-28 09:00:00|2026-10-28 10:00:00|open|FREQ=WEEKLY;BYDAY=WE;COUNT=2',
  '§5.9.7 R1 예: 원본은 시작 10-28 09:00 / 마감 10-28 10:00 / 미완료 / 규칙 FREQ=WEEKLY;BYDAY=WE;COUNT=2');
select is((select start_local::text || '|' || due_local::text || '|' || status || '|' || coalesce(repeat_rule, 'null') || '|' || repeat_origin_id::text
             from public.tasks where id = 'f2000000-0000-4000-8000-000000000011'),
  '2026-10-21 09:00:00|2026-10-21 10:00:00|completed|null|f2000000-0000-4000-8000-000000000010',
  '§5.9.7 R1 예: 완료 사본은 10-21 09:00 / 10:00 / 완료 / 규칙 없음 / repeat_origin_id = 원본');
select is((select completed_at from public.tasks where id = 'f2000000-0000-4000-8000-000000000011'), '2026-10-21 09:40:12+09'::timestamptz,
  '§5.9.7 R1 완료 사본의 완료 시각은 요청한 값');
select is((select v -> 'completedInstance' ->> 'id' from res where k = 'w1'), 'f2000000-0000-4000-8000-000000000011',
  '§7.6 R1 응답에 completedInstance 가 온다');
select is((select v -> 'task' ->> 'version' from res where k = 'w1'), '2', '§7.1 R1 응답의 task 는 옮겨진 원본(version 2)');

-- 멱등: 같은 완료 사본 ID 로 다시 보내면 (오래된 version 으로도) 오류 없이 같은 결과, 사본은 하나
select is(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000010', 1, 'completed', '2026-10-21 09:40:12+09', null,
  '{"task": {"start_local": "2026-10-28T09:00:00"}, "completedInstance": {"id": "f2000000-0000-4000-8000-000000000011"}}'::jsonb)$$),
  'OK', '§7.1 R1 같은 완료 사본 ID 로 두 번 부르면 두 번째도 오류 없이 돌려준다 (version 검사보다 먼저)');
select is((select count(*)::int from public.tasks where repeat_origin_id = 'f2000000-0000-4000-8000-000000000010'), 1,
  '§7.1 R1 두 번 불러도 완료 사본은 하나');

-- 체크리스트 항목은 포기할 수 없다
select is(pg_temp.err($$select public.set_task_status(gen_random_uuid(), 1, 'abandoned', null, null, null, 'checklistItem')$$),
  'PT422|INVALID_STATUS_CHANGE|{}', '§5.11.4 R1 체크리스트 항목에 abandoned 는 INVALID_STATUS_CHANGE');

-- 휴지통·닫힌 목록 할 일
select is(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000003', 1, 'completed')$$),
  'PT403|IN_TRASH|{}', '§7.1 R1 휴지통 할 일은 IN_TRASH');
select is(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000004', 1, 'completed')$$),
  'PT403|LIST_CLOSED|{}', '§5.11.4 R1 닫힌 목록 할 일은 LIST_CLOSED');
select is((select status || '|' || version from public.tasks where id = 'f2000000-0000-4000-8000-000000000003'), 'open|1', '§7.1 R1 휴지통 할 일 행은 바뀌지 않았다');
select is((select status || '|' || version from public.tasks where id = 'f2000000-0000-4000-8000-000000000004'), 'open|1', '§5.11.4 R1 닫힌 목록 할 일 행은 바뀌지 않았다');

-- (라) 반복 아닌 할 일에 repeat_result → VALIDATION, 아무것도 바뀌지 않음
reset role;
insert into public.tasks (id, user_id, list_id, title) values
  ('f2000000-0000-4000-8000-000000000020', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '반복 아님');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(left(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000020', 1, 'completed', null, null,
  '{"task": {"title": "x"}, "completedInstance": {"id": "f2000000-0000-4000-8000-000000000021"}}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§5.1 R1 반복 할 일이 아닌데 반복 결과가 오면 VALIDATION');
select is((select status || '|' || title || '|' || version from public.tasks where id = 'f2000000-0000-4000-8000-000000000020'), 'open|반복 아님|1',
  '§5.1 R1 그때 아무것도 바뀌지 않았다');
select is((select count(*)::int from public.tasks where id = 'f2000000-0000-4000-8000-000000000021'), 0, '§5.1 R1 그때 사본도 만들어지지 않았다');
select is(left(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000010', 2, 'completed', null, null,
  '{"task": {"id": "f2000000-0000-4000-8000-000000000099"}}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§7.6 R1 id 열을 바꾸려는 결과는 VALIDATION');
select is(left(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000010', 2, 'completed', null, null,
  '{"task": {"no_such_column": 1}}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§7.6 R1 알 수 없는 열은 VALIDATION');
select is(left(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000010', 2, 'completed', null, null,
  '{"task": {"version": 50}}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§7.6 R1 version 을 바꾸려는 결과는 VALIDATION');

-- A51 (가) 이 회차만: 원본 날짜 그대로 + ex_dates 에 회차 날짜 + COUNT 감소 + 완료 사본 1행
reset role;
insert into public.tasks (id, user_id, list_id, title, start_local, due_local, repeat_rule, repeat_basis) values
  ('f2000000-0000-4000-8000-000000000030', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '이 회차만',
   '2026-10-21 09:00', '2026-10-21 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=3', 'due');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select '_', public.set_task_status('f2000000-0000-4000-8000-000000000030', 1, 'completed', '2026-10-28 09:30:00+09', null,
  $${"task": {"ex_dates": ["2026-10-28"], "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=2"},
     "completedInstance": {"id": "f2000000-0000-4000-8000-000000000031", "start_local": "2026-10-28T09:00:00", "due_local": "2026-10-28T10:00:00"}}$$::jsonb);
select is((select start_local::text || '|' || due_local::text || '|' || ex_dates::text || '|' || repeat_rule || '|' || status from public.tasks where id = 'f2000000-0000-4000-8000-000000000030'),
  '2026-10-21 09:00:00|2026-10-21 10:00:00|{2026-10-28}|FREQ=WEEKLY;BYDAY=WE;COUNT=2|open',
  '§5.9.7 R1 이 회차만: 원본 시작·마감 그대로, ex_dates 에 회차 날짜, COUNT 감소, 미완료');
select is((select coalesce(repeat_rule, 'null') || '|' || repeat_basis || '|' || ex_dates::text || '|' || start_local::text || '|' || status
             from public.tasks where id = 'f2000000-0000-4000-8000-000000000031'),
  'null|preset|{}|2026-10-28 09:00:00|completed',
  '§5.9.7 R1 이 회차만 사본: 규칙 없음, 반복 기준 preset, 제외 날짜 비움, 시작 = 그 회차, 완료');

-- (나) 포기: 사본 상태 abandoned, 원본은 다음 회차로
reset role;
insert into public.tasks (id, user_id, list_id, title, start_local, due_local, repeat_rule, repeat_basis) values
  ('f2000000-0000-4000-8000-000000000040', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '반복 포기',
   '2026-10-21 09:00', '2026-10-21 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=3', 'due');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select '_', public.set_task_status('f2000000-0000-4000-8000-000000000040', 1, 'abandoned', null, null,
  $${"task": {"start_local": "2026-10-28T09:00:00", "due_local": "2026-10-28T10:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=2"},
     "completedInstance": {"id": "f2000000-0000-4000-8000-000000000041", "start_local": "2026-10-21T09:00:00", "due_local": "2026-10-21T10:00:00"}}$$::jsonb);
select is((select status from public.tasks where id = 'f2000000-0000-4000-8000-000000000041'), 'abandoned', '§5.9.7 R1 반복 포기: 사본의 상태는 abandoned');
select is((select start_local::text || '|' || status from public.tasks where id = 'f2000000-0000-4000-8000-000000000040'), '2026-10-28 09:00:00|open',
  '§5.9.7 R1 반복 포기: 원본은 다음 회차로 옮겨지고 미완료');

-- (다) 다음 발생일 없음: 원본 자체가 completed (규칙 그대로), 사본 없음, 미완료 하위 할 일도 닫힘
reset role;
insert into public.tasks (id, user_id, list_id, title, start_local, repeat_rule, repeat_basis) values
  ('f2000000-0000-4000-8000-000000000050', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '마지막 회차',
   '2026-10-21 09:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=1', 'due');
insert into public.tasks (id, user_id, list_id, title, parent_id) values
  ('f2000000-0000-4000-8000-000000000051', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '마지막 회차의 하위', 'f2000000-0000-4000-8000-000000000050');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'last', public.set_task_status('f2000000-0000-4000-8000-000000000050', 1, 'completed', null,
  array['f2000000-0000-4000-8000-000000000051']::uuid[],
  $${"task": {"status": "completed"}}$$::jsonb);
select is((select status || '|' || repeat_rule from public.tasks where id = 'f2000000-0000-4000-8000-000000000050'), 'completed|FREQ=WEEKLY;BYDAY=WE;COUNT=1',
  '§5.9.7 R1 다음 발생일 없음: 원본 자체가 completed, 반복 규칙은 지우지 않는다');
select is((select count(*)::int from public.tasks where repeat_origin_id = 'f2000000-0000-4000-8000-000000000050'), 0, '§5.9.7 R1 다음 발생일 없음: 완료 사본은 없다');
select is((select status from public.tasks where id = 'f2000000-0000-4000-8000-000000000051'), 'completed', '§5.9.7 R1 다음 발생일 없음: 미완료 하위 할 일도 함께 닫힌다');
select ok(not ((select v from res where k = 'last') ? 'completedInstance'), '§7.6 R1 다음 발생일 없음: 응답에 completedInstance 가 없다');
select ok((select completed_at is not null from public.tasks where id = 'f2000000-0000-4000-8000-000000000050'), '§5.9.7 R1 다음 발생일 없음: 완료 시각이 들어간다');

-- (마) 하위 할 일 완료 사본: 응답 completedChildIds, 원본 하위 할 일 되돌림
reset role;
insert into public.tasks (id, user_id, list_id, title, start_local, repeat_rule, repeat_basis) values
  ('f2000000-0000-4000-8000-000000000060', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '하위가 있는 반복',
   '2026-10-21 09:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=3', 'due');
insert into public.tasks (id, user_id, list_id, title, parent_id, status, completed_at) values
  ('f2000000-0000-4000-8000-000000000061', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '하위 원본',
   'f2000000-0000-4000-8000-000000000060', 'completed', now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'kids', public.set_task_status('f2000000-0000-4000-8000-000000000060', 1, 'completed', null, null,
  $${"task": {"start_local": "2026-10-28T09:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=2"},
     "completedInstance": {"id": "f2000000-0000-4000-8000-000000000062"},
     "childCopies": [{"id": "f2000000-0000-4000-8000-000000000063", "list_id": "f2000000-0000-4000-8000-0000000000a1", "title": "하위 완료 사본",
                      "status": "completed", "parent_id": "f2000000-0000-4000-8000-000000000062"}],
     "childUpdates": [{"id": "f2000000-0000-4000-8000-000000000061", "status": "open", "completed_at": null, "progress": 0}]}$$::jsonb);
select is((select v -> 'completedChildIds' ->> 0 from res where k = 'kids'), 'f2000000-0000-4000-8000-000000000063',
  '§7.6 R1 반복 완료 응답의 completedChildIds 에 하위 할 일 완료 사본의 ID 가 담긴다');
select is((select status || '|' || parent_id::text from public.tasks where id = 'f2000000-0000-4000-8000-000000000063'),
  'completed|f2000000-0000-4000-8000-000000000062', '§5.9.7 R1 하위 완료 사본이 원본의 완료 사본 밑에 붙는다');
select is((select status || '|' || coalesce(completed_at::text, 'null') from public.tasks where id = 'f2000000-0000-4000-8000-000000000061'),
  'open|null', '§5.9.7 R1 원본의 하위 할 일은 미완료로 되돌아간다');

-- ===========================================================================
-- A49 — T5 「이번에 더할 수」와 R1·R3 (미완료 98개인 무료 일반 목록)
-- ===========================================================================
reset role;
insert into public.tasks (user_id, list_id, title)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a2', 'F' || g from generate_series(1, 97) g;
insert into public.tasks (id, user_id, list_id, title, start_local, due_local, repeat_rule, repeat_basis) values
  ('f2000000-0000-4000-8000-000000000070', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a2', '가득 찬 목록의 반복',
   '2026-10-21 09:00', '2026-10-21 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=3', 'due');
insert into public.tasks (id, user_id, list_id, title, status, completed_at) values
  ('f2000000-0000-4000-8000-000000000071', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a2', '완료됨', 'completed', now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000070', 1, 'completed', null, null,
  '{"task": {"start_local": "2026-10-28T09:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=2"},
    "completedInstance": {"id": "f2000000-0000-4000-8000-000000000072"}}'::jsonb)$$),
  'OK', '§7.6 T5 R1 반복 완료(원본 이동 + 같은 목록에 완료 사본 넣기)는 미완료 98개 목록에서도 통과한다');
select is((select count(*)::int from public.tasks where list_id = 'f2000000-0000-4000-8000-0000000000a2' and status = 'open' and deleted_at is null), 98,
  '§5.3 T5 그 뒤에도 미완료는 98개 (완료 사본은 세지 않는다)');
select is(pg_temp.err($$select public.set_task_status('f2000000-0000-4000-8000-000000000071', 1, 'open')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 99, "attempted": 99}', '§5.11.5 T5 R1 완료 할 일을 open 으로 되돌리면 LIMIT_EXCEEDED');
select is((select status from public.tasks where id = 'f2000000-0000-4000-8000-000000000071'), 'completed', '§5.11.5 T5 거절된 되돌리기는 상태를 바꾸지 않는다');
select is(left(pg_temp.err($$select public.apply_repeat_scope('f2000000-0000-4000-8000-000000000070', 2, 'future', 'date_change',
  '{"task": {"repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=0;UNTIL=20261027"},
    "derivedTask": {"id": "f2000000-0000-4000-8000-000000000073", "list_id": "f2000000-0000-4000-8000-0000000000a2", "title": "새 시리즈",
                    "start_local": "2026-10-29T09:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=TH;COUNT=3", "repeat_basis": "due"}}'::jsonb)$$), 51),
  'PT422|LIMIT_EXCEEDED|{"limit": 99, "attempted": 99}', '§5.9.8 T5 R3 future 의 새 시리즈 넣기(미완료 +1)는 목록이 가득 차면 LIMIT_EXCEEDED');
select is((select repeat_rule from public.tasks where id = 'f2000000-0000-4000-8000-000000000070'), 'FREQ=WEEKLY;BYDAY=WE;COUNT=2',
  '§5.9.8 T5 거절된 R3 는 원래 시리즈 규칙도 바꾸지 않는다 (한 트랜잭션)');

-- ===========================================================================
-- R2 catch_up_task_repeat (spec §5.1, §7.6 지난 회차 정리)
-- ===========================================================================
reset role;
insert into public.tasks (id, user_id, list_id, title, start_local, due_local, repeat_rule, repeat_basis) values
  ('f2000000-0000-4000-8000-000000000080', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '지난 회차 모두 완료',
   '2026-10-07 09:00', '2026-10-07 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=6', 'due'),
  ('f2000000-0000-4000-8000-000000000090', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', '지난 회차 모두 건너뛰기',
   '2026-10-07 09:00', '2026-10-07 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=6', 'due');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'catch', public.catch_up_task_repeat('f2000000-0000-4000-8000-000000000080', 1, 'completeAll', '2026-10-28', 3,
  $${"task": {"start_local": "2026-10-28T09:00:00", "due_local": "2026-10-28T10:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=3"},
     "completedInstances": [
       {"id": "f2000000-0000-4000-8000-000000000081", "start_local": "2026-10-07T09:00:00", "due_local": "2026-10-07T10:00:00"},
       {"id": "f2000000-0000-4000-8000-000000000082", "start_local": "2026-10-14T09:00:00", "due_local": "2026-10-14T10:00:00"},
       {"id": "f2000000-0000-4000-8000-000000000083", "start_local": "2026-10-21T09:00:00", "due_local": "2026-10-21T10:00:00"}]}$$::jsonb);
select is((select count(*)::int from public.tasks where repeat_origin_id = 'f2000000-0000-4000-8000-000000000080' and status = 'completed'), 3,
  '§5.1 R2 completeAll: 완료 사본 3개가 한 번에 저장된다');
select is((select start_local::text || '|' || repeat_rule from public.tasks where id = 'f2000000-0000-4000-8000-000000000080'),
  '2026-10-28 09:00:00|FREQ=WEEKLY;BYDAY=WE;COUNT=3', '§5.1 R2 completeAll: 옮긴 원본이 함께 저장된다');
select is((select v ->> 'processedCount' from res where k = 'catch'), '3', '§7.6 R2 completeAll 응답의 processedCount 는 3');
select is(pg_temp.err($$select public.catch_up_task_repeat('f2000000-0000-4000-8000-000000000080', 1, 'completeAll', '2026-10-28', 3,
  '{"completedInstances": [{"id": "f2000000-0000-4000-8000-000000000081"}]}'::jsonb)$$),
  'OK', '§7.1 R2 같은 사본 ID 로 다시 보내면 오류 없이 저장된 결과를 돌려준다');
select is((select count(*)::int from public.tasks where repeat_origin_id = 'f2000000-0000-4000-8000-000000000080'), 3, '§7.1 R2 다시 보내도 사본은 3개');
insert into res select '_', public.catch_up_task_repeat('f2000000-0000-4000-8000-000000000090', 1, 'skipAll', '2026-10-28', 4,
  $${"task": {"start_local": "2026-10-28T09:00:00", "due_local": "2026-10-28T10:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=6"}}$$::jsonb);
select is((select start_local::text || '|' || repeat_rule from public.tasks where id = 'f2000000-0000-4000-8000-000000000090'),
  '2026-10-28 09:00:00|FREQ=WEEKLY;BYDAY=WE;COUNT=6', '§5.9.3 R2 skipAll: COUNT 를 유지한 채 저장된다');
select is((select count(*)::int from public.tasks where repeat_origin_id = 'f2000000-0000-4000-8000-000000000090'), 0, '§5.1 R2 skipAll: 완료 사본은 만들지 않는다');
select is(left(pg_temp.err($$select public.catch_up_task_repeat('f2000000-0000-4000-8000-000000000090', 2, 'maybe', null, null, '{}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§7.6 R2 action 이 completeAll/skipAll 밖이면 VALIDATION');
select is(left(pg_temp.err($$select public.catch_up_task_repeat('f2000000-0000-4000-8000-000000000020', 1, 'skipAll', null, 1, '{"task": {"title": "x"}}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§5.1 R2 반복 할 일이 아니면 VALIDATION');
select is(left(pg_temp.err($$select public.catch_up_task_repeat('f2000000-0000-4000-8000-000000000090', 99, 'skipAll', null, 1, '{"task": {"title": "x"}}'::jsonb)$$), 22),
  'PT409|VERSION_CONFLICT', '§7.1 R2 기대 version 이 다르면 VERSION_CONFLICT');

-- ===========================================================================
-- R3 apply_repeat_scope (spec §5.9.8, §7.6 수정 scope·삭제)
-- ===========================================================================
reset role;
insert into public.tasks (id, user_id, list_id, title, start_local, due_local, repeat_rule, repeat_basis) values
  ('f2000000-0000-4000-8000-0000000000b0', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', 'future 대상',
   '2026-10-07 09:00', '2026-10-07 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=5', 'due'),
  ('f2000000-0000-4000-8000-0000000000c0', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', 'this 대상',
   '2026-10-07 09:00', '2026-10-07 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=5', 'due'),
  ('f2000000-0000-4000-8000-0000000000d0', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', 'all 대상',
   '2026-10-07 09:00', '2026-10-07 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=5', 'due'),
  ('f2000000-0000-4000-8000-0000000000e0', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f2000000-0000-4000-8000-0000000000a1', 'this 삭제 대상',
   '2026-10-07 09:00', '2026-10-07 10:00', 'FREQ=WEEKLY;BYDAY=WE;COUNT=5', 'due');
update public.tasks set ex_dates = array['2026-10-14'::date] where id = 'f2000000-0000-4000-8000-0000000000d0';
-- 수정 시각을 눈에 띄게 과거로 (updated_at 이 그대로인지 보려고)
update public.tasks set updated_at = '2020-01-01' where id in ('f2000000-0000-4000-8000-0000000000b0');
select set_config('app.keep_updated_at', 'on', true);
update public.tasks set updated_at = updated_at where id = 'f2000000-0000-4000-8000-0000000000b0';
select set_config('app.keep_updated_at', 'off', true);
insert into snap select 'b0', version, changed_at, updated_at from public.tasks where id = 'f2000000-0000-4000-8000-0000000000b0';

select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'future', public.apply_repeat_scope('f2000000-0000-4000-8000-0000000000b0', (select version from snap where k = 'b0'), 'future', 'date_change',
  $${"task": {"repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=0;UNTIL=20261013"},
     "derivedTask": {"id": "f2000000-0000-4000-8000-0000000000b1", "list_id": "f2000000-0000-4000-8000-0000000000a1", "title": "future 대상",
                     "start_local": "2026-10-15T09:00:00", "due_local": "2026-10-15T10:00:00", "repeat_rule": "FREQ=WEEKLY;BYDAY=TH;COUNT=3", "repeat_basis": "due"}}$$::jsonb);
select is((select repeat_rule from public.tasks where id = 'f2000000-0000-4000-8000-0000000000b0'), 'FREQ=WEEKLY;BYDAY=WE;COUNT=0;UNTIL=20261013',
  '§5.9.8 R3 future: 원래 시리즈의 규칙에 UNTIL 과 COUNT 0 이 저장된다');
select is((select start_local::text || '|' || repeat_rule from public.tasks where id = 'f2000000-0000-4000-8000-0000000000b1'),
  '2026-10-15 09:00:00|FREQ=WEEKLY;BYDAY=TH;COUNT=3', '§5.9.8 R3 future: 새 시리즈 행이 저장된다');
select ok((select t.updated_at = s.updated_at from public.tasks t, snap s where t.id = 'f2000000-0000-4000-8000-0000000000b0' and s.k = 'b0'),
  '§5.9.8 R3 future: 원래 시리즈의 updated_at 은 그대로다 (수정 시각을 바꾸지 않고 저장)');
select ok((select t.version = s.version + 1 and t.changed_at > s.changed_at from public.tasks t, snap s where t.id = 'f2000000-0000-4000-8000-0000000000b0' and s.k = 'b0'),
  '§5.9.8 R3 future: 그래도 changed_at·version 은 올라간다 (다른 기기가 받아야 한다)');
select is((select v -> 'derivedTask' ->> 'id' from res where k = 'future'), 'f2000000-0000-4000-8000-0000000000b1', '§7.6 R3 응답에 derivedTask 가 온다');
select is(pg_temp.err($$select public.apply_repeat_scope('f2000000-0000-4000-8000-0000000000b0', 1, 'future', 'date_change',
  '{"derivedTask": {"id": "f2000000-0000-4000-8000-0000000000b1"}}'::jsonb)$$),
  'OK', '§7.1 R3 새 시리즈 ID 가 이미 있으면 저장된 결과를 돌려준다 (멱등)');

insert into res select '_', public.apply_repeat_scope('f2000000-0000-4000-8000-0000000000c0', 1, 'this', 'date_change',
  $${"task": {"ex_dates": ["2026-10-14"], "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=4"},
     "derivedTask": {"id": "f2000000-0000-4000-8000-0000000000c1", "list_id": "f2000000-0000-4000-8000-0000000000a1", "title": "this 대상",
                     "start_local": "2026-10-15T11:00:00", "repeat_basis": "preset"}}$$::jsonb);
select is((select ex_dates::text || '|' || repeat_rule from public.tasks where id = 'f2000000-0000-4000-8000-0000000000c0'), '{2026-10-14}|FREQ=WEEKLY;BYDAY=WE;COUNT=4',
  '§5.9.8 R3 this 날짜 변경: 원본에 이 회차 빼기(ex_dates, COUNT 감소)가 저장된다');
select is((select start_local::text || '|' || coalesce(repeat_rule, 'null') from public.tasks where id = 'f2000000-0000-4000-8000-0000000000c1'), '2026-10-15 11:00:00|null',
  '§5.9.8 R3 this 날짜 변경: 복제본이 저장된다');

insert into res select '_', public.apply_repeat_scope('f2000000-0000-4000-8000-0000000000d0', 2, 'all', 'date_change',
  $${"task": {"start_local": "2026-10-08T09:00:00", "due_local": "2026-10-08T10:00:00", "ex_dates": []}}$$::jsonb);
select is((select start_local::text || '|' || ex_dates::text from public.tasks where id = 'f2000000-0000-4000-8000-0000000000d0'), '2026-10-08 09:00:00|{}',
  '§5.9.8 R3 all 날짜 변경: 원본이 이동하고 제외 날짜가 비워진다');
select is((select count(*)::int from public.tasks where title = 'all 대상'), 1, '§5.9.8 R3 all: 새 할 일을 만들지 않는다');

insert into res select 'del', public.apply_repeat_scope('f2000000-0000-4000-8000-0000000000e0', 1, 'this', 'delete',
  $${"task": {"ex_dates": ["2026-10-07"], "repeat_rule": "FREQ=WEEKLY;BYDAY=WE;COUNT=4"}}$$::jsonb);
select is((select ex_dates::text || '|' || start_local::text || '|' || coalesce(deleted_at::text, '') from public.tasks where id = 'f2000000-0000-4000-8000-0000000000e0'),
  '{2026-10-07}|2026-10-07 09:00:00|', '§5.9.8 R3 this 삭제: 원본의 ex_dates 만 바뀌고 할 일은 휴지통으로 가지 않는다');
select ok(not ((select v from res where k = 'del') ? 'derivedTask'), '§7.6 R3 this 삭제: 응답에 derivedTask 가 없다');

select is(left(pg_temp.err($$select public.apply_repeat_scope('f2000000-0000-4000-8000-0000000000e0', 2, 'everything', 'delete', '{}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§7.6 R3 scope 가 this/future/all 밖이면 VALIDATION');
select is(left(pg_temp.err($$select public.apply_repeat_scope('f2000000-0000-4000-8000-0000000000e0', 2, 'this', 'rename', '{}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§7.6 R3 op 가 date_change/delete 밖이면 VALIDATION');
select is(left(pg_temp.err($$select public.apply_repeat_scope('f2000000-0000-4000-8000-000000000020', 1, 'all', 'date_change', '{"task": {"title": "x"}}'::jsonb)$$), 16),
  'PT400|VALIDATION', '§5.1 R3 반복 할 일이 아니면 VALIDATION');
select is(left(pg_temp.err($$select public.apply_repeat_scope('f2000000-0000-4000-8000-0000000000e0', 99, 'this', 'delete', '{"task": {"ex_dates": []}}'::jsonb)$$), 22),
  'PT409|VERSION_CONFLICT', '§7.1 R3 기대 version 이 다르면 VERSION_CONFLICT');

select * from finish();
rollback;
