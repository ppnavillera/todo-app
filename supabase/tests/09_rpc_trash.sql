-- 스프린트 1 — R4 trash_tasks, R5 restore_tasks, R6 purge_tasks, R7 delete_list (ITEM-025~028).
-- Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(58);

insert into auth.users (id, email) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-trash@test.local');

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

insert into public.lists (id, user_id, name) values
  ('f3000000-0000-4000-8000-0000000000a1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록 L1'),
  ('f3000000-0000-4000-8000-0000000000a2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록 L2');
insert into public.lists (id, user_id, name, is_closed) values
  ('f3000000-0000-4000-8000-0000000000a3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '보관 목록', true);

-- ===========================================================================
-- R4 trash_tasks (spec §5.11.7 표, 00 §9)
-- ===========================================================================
insert into public.tasks (id, user_id, list_id, title, status, completed_at, sort_order) values
  ('f3000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '완료된 X', 'completed', now(), 5),
  ('f3000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '하위가 있는 Y', 'open', null, 7),
  ('f3000000-0000-4000-8000-000000000010', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '지우지 않는 부모 P', 'open', null, 9);
insert into public.tasks (id, user_id, list_id, title, parent_id, sort_order) values
  ('f3000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', 'Y 의 하위', 'f3000000-0000-4000-8000-000000000002', 8),
  ('f3000000-0000-4000-8000-000000000011', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', 'P 의 하위 C', 'f3000000-0000-4000-8000-000000000010', 10);
insert into public.tasks (id, user_id, list_id, title, repeat_rule, repeat_basis, start_local, ex_dates) values
  ('f3000000-0000-4000-8000-000000000020', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '반복 할 일', 'FREQ=WEEKLY;BYDAY=WE', 'due', '2026-10-21 09:00', array['2026-10-28'::date]);
insert into public.tasks (id, user_id, list_id, title) values
  ('f3000000-0000-4000-8000-000000000030', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a3', '보관 목록 할 일'),
  ('f3000000-0000-4000-8000-000000000031', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '버전 충돌 대상');
insert into snap select 'x', version, changed_at, updated_at from public.tasks where id = 'f3000000-0000-4000-8000-000000000001';
insert into snap select 'y', version, changed_at, updated_at from public.tasks where id = 'f3000000-0000-4000-8000-000000000002';
insert into snap select 'yc', version, changed_at, updated_at from public.tasks where id = 'f3000000-0000-4000-8000-000000000003';
insert into snap select 'p', version, changed_at, updated_at from public.tasks where id = 'f3000000-0000-4000-8000-000000000010';
insert into snap select 'c', version, changed_at, updated_at from public.tasks where id = 'f3000000-0000-4000-8000-000000000011';

select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'r4a', public.trash_tasks(array['f3000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000002']::uuid[]);
select is((select count(*)::int from public.tasks where id in ('f3000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000003') and deleted_at is not null), 3,
  '§5.11.7 R4 보낸 두 할 일과 Y 의 하위 할 일이 모두 deleted_at 이 켜진다 (하위 할 일 자동 포함)');
select is((select status || '|' || sort_order::text from public.tasks where id = 'f3000000-0000-4000-8000-000000000001'), 'completed|5',
  '§5.11.7 R4 완료 상태와 정렬 값은 그대로다');
select is((select sort_order::text from public.tasks where id = 'f3000000-0000-4000-8000-000000000003'), '8', '§5.11.7 R4 하위 할 일의 정렬 값도 그대로다');
select ok((select t.updated_at > s.updated_at from public.tasks t join snap s on s.k = 'x' where t.id = 'f3000000-0000-4000-8000-000000000001')
  and (select t.updated_at > s.updated_at from public.tasks t join snap s on s.k = 'y' where t.id = 'f3000000-0000-4000-8000-000000000002')
  and (select t.updated_at > s.updated_at from public.tasks t join snap s on s.k = 'yc' where t.id = 'f3000000-0000-4000-8000-000000000003'),
  '00 §9 R4 지운 할 일(X·Y·하위)의 updated_at 은 갱신된다 〔바뀔 수 있음: 삭제 때 수정 시각 §5.11.8 [미확인]〕');
select is((select jsonb_array_length(v -> 'trashed')::text from res where k = 'r4a'), '3', '§5.11.7 R4 응답 trashed 에 하위 포함 3개');

-- (나) 지워지지 않는 부모 P 의 하위 C 만 보내면 P 행은 그대로
insert into res select 'r4b', public.trash_tasks(array['f3000000-0000-4000-8000-000000000011']::uuid[]);
select ok((select t.updated_at > s.updated_at from public.tasks t join snap s on s.k = 'c' where t.id = 'f3000000-0000-4000-8000-000000000011'),
  '§5.11.7 R4 지운 하위 C 의 updated_at 은 갱신된다');
select ok((select t.updated_at = s.updated_at and t.version = s.version and t.changed_at = s.changed_at
             from public.tasks t join snap s on s.k = 'p' where t.id = 'f3000000-0000-4000-8000-000000000010'),
  '§5.11.7 R4 지우지 않는 부모 P 는 updated_at·version·changed_at 이 모두 그대로다 (부모 행을 읽지도 고치지도 않는다)');
-- (다) 반복 할 일은 제외 날짜가 빈다
insert into res select 'x', public.trash_tasks(array['f3000000-0000-4000-8000-000000000020']::uuid[]);
select is((select ex_dates::text from public.tasks where id = 'f3000000-0000-4000-8000-000000000020'), '{}', '§5.9.8 R4 반복 할 일은 제외 날짜를 비운다 (모든 회차 삭제)');
-- 이미 휴지통인 것은 다시 보내도 오류 없이 빈 결과
select is(pg_temp.err($$select public.trash_tasks(array['f3000000-0000-4000-8000-000000000001']::uuid[])$$), 'OK', '§5.11.7 R4 이미 휴지통인 할 일을 다시 보내도 오류 없다 (재시도 안전)');
select is(pg_temp.err($$select public.trash_tasks(array['f3000000-0000-4000-8000-000000000031']::uuid[], '{"f3000000-0000-4000-8000-000000000031": 99}'::jsonb)$$) like 'PT409|VERSION_CONFLICT|%',
  true, '§7.1 R4 expected_versions 의 version 이 다르면 VERSION_CONFLICT');
select is((select deleted_at is null from public.tasks where id = 'f3000000-0000-4000-8000-000000000031'), true, '§7.1 R4 충돌이면 아무것도 지우지 않는다');
select is(pg_temp.err($$select public.trash_tasks(array['f3000000-0000-4000-8000-000000000030']::uuid[])$$), 'PT403|LIST_CLOSED|{}',
  '§5.11.4 R4 닫힌 목록 할 일은 LIST_CLOSED');

-- ===========================================================================
-- R5 restore_tasks (spec §5.11.8, §7.8)
-- ===========================================================================
reset role;
insert into public.tasks (id, user_id, list_id, title, deleted_at, sort_order) values
  ('f3000000-0000-4000-8000-000000000041', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', 'L1 의 할 일 1', now(), 101),
  ('f3000000-0000-4000-8000-000000000042', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', 'L1 의 할 일 2', now(), 102),
  ('f3000000-0000-4000-8000-000000000043', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a2', 'L2 의 할 일', now(), 103),
  ('f3000000-0000-4000-8000-000000000044', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', gen_random_uuid(), '지워진 목록의 할 일', now(), 104);
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'r5', public.restore_tasks(array['f3000000-0000-4000-8000-000000000041', 'f3000000-0000-4000-8000-000000000042', 'f3000000-0000-4000-8000-000000000043']::uuid[]);
select is((select jsonb_array_length(v -> 'restored')::text from res where k = 'r5'), '2', '§7.8 R5 두 목록의 할 일 3개를 복원하면 restored 에 목록 2개가 온다');
select is((select (v -> 'restored' -> 0 ->> 'listName') || '|' || jsonb_array_length(v -> 'restored' -> 0 -> 'taskIds') from res where k = 'r5'), '목록 L1|2',
  '§7.8 R5 restored 항목에 listName 과 taskIds');
select is((select v -> 'restored' -> 1 ->> 'listId' from res where k = 'r5'), 'f3000000-0000-4000-8000-0000000000a2', '§7.8 R5 restored 항목의 listId');
select is((select count(*)::int from public.tasks where id in ('f3000000-0000-4000-8000-000000000041', 'f3000000-0000-4000-8000-000000000042', 'f3000000-0000-4000-8000-000000000043') and deleted_at is null), 3,
  '§5.11.8 R5 복원한 할 일의 삭제 표시가 꺼진다');
select is((select string_agg(sort_order::text, ',' order by sort_order) from public.tasks where id in ('f3000000-0000-4000-8000-000000000041', 'f3000000-0000-4000-8000-000000000042', 'f3000000-0000-4000-8000-000000000043')),
  '101,102,103', '§5.11.8 R5 원래 정렬 값은 그대로다');
select is((select list_id::text from public.tasks where id = 'f3000000-0000-4000-8000-000000000041'), 'f3000000-0000-4000-8000-0000000000a1', '§5.11.8 R5 원래 목록으로 복원된다');
insert into res select 'r5b', public.restore_tasks(array['f3000000-0000-4000-8000-000000000044']::uuid[]);
select is((select l.is_inbox::text from public.tasks t join public.lists l on l.id = t.list_id where t.id = 'f3000000-0000-4000-8000-000000000044'), 'true',
  '§7.8 R5 원래 목록이 없으면 받은편지함으로 복원된다 [미확인]');
select is((select v -> 'restored' -> 0 ->> 'listName' from res where k = 'r5b'), '받은편지함', '§7.8 R5 받은편지함으로 갔다고 listName 이 알려 준다');
reset role;
-- 휴지통에 남은 하위 할 일도 같이 복원한다
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('f3000000-0000-4000-8000-000000000050', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '부모', now());
insert into public.tasks (id, user_id, list_id, title, parent_id, deleted_at) values
  ('f3000000-0000-4000-8000-000000000051', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '하위', 'f3000000-0000-4000-8000-000000000050', now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'x', public.restore_tasks(array['f3000000-0000-4000-8000-000000000050']::uuid[]);
select is((select deleted_at is null from public.tasks where id = 'f3000000-0000-4000-8000-000000000051'), true,
  '00 §9 R5 휴지통에 남은 하위 할 일도 함께 복원한다 (R4 와 짝)');

-- ===========================================================================
-- R6 purge_tasks (spec §5.2, §5.11.7, §7.6 삭제, §7.8)
-- ===========================================================================
reset role;
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('f3000000-0000-4000-8000-000000000060', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '첨부가 있는 휴지통 할 일', now());
insert into public.checklist_items (id, user_id, task_id, title) values
  ('f3000000-0000-4000-8000-000000000061', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-000000000060', '항목');
insert into public.attachments (id, user_id, task_id, file_name, storage_path, created_at) values
  ('f3000000-0000-4000-8000-000000000062', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-000000000060', 'a.jpg',
   'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f3000000-0000-4000-8000-000000000060/f3000000-0000-4000-8000-000000000062', now() - interval '2 days');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'r6a', public.purge_tasks(array['f3000000-0000-4000-8000-000000000060']::uuid[]);
select is((select count(*)::int from public.tasks where id = 'f3000000-0000-4000-8000-000000000060'), 0, '§7.8 R6 골라서 지우면 할 일 행이 사라진다');
select is((select count(*)::int from public.checklist_items where task_id = 'f3000000-0000-4000-8000-000000000060')
        + (select count(*)::int from public.attachments where task_id = 'f3000000-0000-4000-8000-000000000060'), 0, '§7.8 R6 딸린 체크리스트·첨부 행도 사라진다');
select is((select v -> 'storagePaths' ->> 0 from res where k = 'r6a'),
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f3000000-0000-4000-8000-000000000060/f3000000-0000-4000-8000-000000000062', '§7.8 R6 지운 첨부의 저장소 경로가 온다');
select is((select (v ->> 'purgedCount') || '|' || (v ? 'emptiedAt')::text from res where k = 'r6a'), '1|false', '§7.8 R6 골라서 지우기 응답: purgedCount 1, emptiedAt 없음');

-- 비우기
reset role;
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('f3000000-0000-4000-8000-000000000070', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '휴지통 1', now()),
  ('f3000000-0000-4000-8000-000000000071', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a2', '휴지통 2', now());
insert into public.tasks (id, user_id, list_id, title) values
  ('f3000000-0000-4000-8000-000000000072', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '살아 있는 할 일');
-- 관리자 상태에서 세므로 테스트 사용자(A)의 행만 센다. 검사용 DB 에 남은 다른 계정의 휴지통 할 일이 섞이면 안 된다.
select (select count(*) from public.tasks where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and deleted_at is not null) as trashed_before \gset
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'r6b', public.purge_tasks(p_empty_trash => true);
select is((select count(*)::int from public.tasks where deleted_at is not null), 0, '§7.8 R6 비우기는 휴지통 할 일을 모두 지운다');
select is((select (v ->> 'purgedCount')::int from res where k = 'r6b'), :trashed_before::int, '§7.8 R6 비우기 응답 purgedCount 는 지운 개수와 같다');
select ok((select (v ->> 'emptiedAt') is not null from res where k = 'r6b'), '§7.8 R6 비우기 응답에 emptiedAt 이 있다 (DELETE /trash)');
select is((select count(*)::int from public.tasks where id = 'f3000000-0000-4000-8000-000000000072'), 1, '§7.8 R6 비우기는 살아 있는 할 일을 건드리지 않는다');

-- 빈 할 일 정리, 안내 없는 삭제
reset role;
insert into public.tasks (id, user_id, list_id, title, content) values
  ('f3000000-0000-4000-8000-000000000080', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '', ''),
  ('f3000000-0000-4000-8000-000000000081', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '제목이 있는 할 일', ''),
  ('f3000000-0000-4000-8000-000000000082', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '안내 없는 삭제 대상', '');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'r6c', public.purge_tasks(array['f3000000-0000-4000-8000-000000000080']::uuid[], p_empty_task_only => true);
select is((select count(*)::int from public.tasks where id = 'f3000000-0000-4000-8000-000000000080'), 0, '§5.2 R6 빈 할 일 정리: 제목·본문이 빈 할 일은 지워진다');
select is((select v ? 'emptiedAt' from res where k = 'r6c'), false, '§7.8 R6 빈 할 일 정리 응답에는 emptiedAt 이 없다');
select is(left(pg_temp.err($$select public.purge_tasks(array['f3000000-0000-4000-8000-000000000081']::uuid[], p_empty_task_only => true)$$), 16),
  'PT400|VALIDATION', '§5.2 R6 제목이 있는 할 일을 빈 할 일 정리로 보내면 거절');
select is((select count(*)::int from public.tasks where id = 'f3000000-0000-4000-8000-000000000081'), 1, '§5.2 R6 거절되면 그 할 일은 남는다');
insert into res select 'r6d', public.purge_tasks(array['f3000000-0000-4000-8000-000000000082']::uuid[], p_skip_trash => true);
select is((select count(*)::int from public.tasks where id = 'f3000000-0000-4000-8000-000000000082'), 0, '§5.11.7 R6 안내 없는 삭제는 휴지통을 거치지 않고 지운다');
select is((select v ? 'emptiedAt' from res where k = 'r6d'), false, '§7.8 R6 안내 없는 삭제 응답에도 emptiedAt 이 없다');

-- A57 (라): 「골라서」에 휴지통에 없는 할 일이 섞이면 아무것도 지우지 않고 VALIDATION
reset role;
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('f3000000-0000-4000-8000-000000000090', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '휴지통에 있음', now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(left(pg_temp.err($$select public.purge_tasks(array['f3000000-0000-4000-8000-000000000090', 'f3000000-0000-4000-8000-000000000072']::uuid[])$$), 16),
  'PT400|VALIDATION', 'Q21 (11) R6 골라서에 휴지통에 없는 할 일이 섞이면 VALIDATION');
select is((select count(*)::int from public.tasks where id in ('f3000000-0000-4000-8000-000000000090', 'f3000000-0000-4000-8000-000000000072')), 2,
  'Q21 (11) R6 그때 아무것도 지우지 않는다');
select is(left(pg_temp.err($$select public.purge_tasks()$$), 16), 'PT400|VALIDATION', '§7.8 R6 아무 모드도 인자도 없으면 VALIDATION');

-- 휴지통에 남은 하위 할 일의 부모만 골라 지우기 (T2 가 연쇄 수정을 막지 않는다)
reset role;
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('f3000000-0000-4000-8000-0000000000a0', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '부모 P', now()),
  ('f3000000-0000-4000-8000-0000000000b0', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '부모 P2', now());
insert into public.tasks (id, user_id, list_id, title, parent_id, deleted_at) values
  ('f3000000-0000-4000-8000-0000000000a1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a1', '휴지통 하위 C', 'f3000000-0000-4000-8000-0000000000a0', now()),
  ('f3000000-0000-4000-8000-0000000000b1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000a3', '닫힌 목록 휴지통 하위 C2', 'f3000000-0000-4000-8000-0000000000b0', now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$select public.purge_tasks(array['f3000000-0000-4000-8000-0000000000a0']::uuid[])$$), 'OK',
  '§5.11.7 A35 R6 휴지통에 남은 하위 C 가 있는 부모 P 만 골라 지우면 오류 없이 지워진다');
select is((select (parent_id is null)::text || '|' || (deleted_at is not null)::text from public.tasks where id = 'f3000000-0000-4000-8000-0000000000a1'),
  'true|true', '§5.11.7 A35 R6 C 는 휴지통에 그대로 있고 parent_id 가 null 이다');
select is(pg_temp.err($$select public.purge_tasks(array['f3000000-0000-4000-8000-0000000000b0']::uuid[])$$), 'OK',
  '§5.11.7 A35 R6 C 가 닫힌 목록에 있어도 부모 P 만 지우기가 막히지 않는다');
select is((select (parent_id is null)::text || '|' || (deleted_at is not null)::text from public.tasks where id = 'f3000000-0000-4000-8000-0000000000b1'),
  'true|true', '§5.11.7 A35 R6 닫힌 목록의 C 도 parent_id 가 null, 휴지통 그대로');
select is((select count(*)::int from public.deletions where table_name = 'tasks' and row_id = 'f3000000-0000-4000-8000-0000000000a0'), 1,
  '§7.11 R6 지운 할 일의 묘비가 남는다');

-- ===========================================================================
-- R7 delete_list (spec §5.11.12, §7.5)
-- ===========================================================================
reset role;
insert into public.lists (id, user_id, name) values ('f3000000-0000-4000-8000-0000000000d1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '지울 목록 D');
insert into public.tasks (id, user_id, list_id, title) values
  ('f3000000-0000-4000-8000-0000000000d2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000d1', '부모 Pd'),
  ('f3000000-0000-4000-8000-0000000000d5', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000d1', '그냥 Td');
insert into public.tasks (id, user_id, list_id, title, parent_id) values
  ('f3000000-0000-4000-8000-0000000000d3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000d1', '하위 Cd', 'f3000000-0000-4000-8000-0000000000d2');
-- 이미 휴지통 할 일이 들어 있는 일반 목록 (부모 연결 끊기가 IN_TRASH 에 걸리지 않아야 한다)
insert into public.tasks (id, user_id, list_id, title, parent_id, deleted_at) values
  ('f3000000-0000-4000-8000-0000000000d4', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000d1', '이미 휴지통 Ct', 'f3000000-0000-4000-8000-0000000000d2', now());
insert into public.lists (id, user_id, name, is_closed) values ('f3000000-0000-4000-8000-0000000000e1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '지울 보관 목록', true);
insert into public.tasks (id, user_id, list_id, title) values
  ('f3000000-0000-4000-8000-0000000000e2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3000000-0000-4000-8000-0000000000e1', '보관 목록의 할 일');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'r7', public.delete_list('f3000000-0000-4000-8000-0000000000d1', 1);
select is((select count(*)::int from public.lists where id = 'f3000000-0000-4000-8000-0000000000d1'), 0, '§5.11.12 R7 목록이 사라진다');
select is((select count(*)::int from public.tasks where id in ('f3000000-0000-4000-8000-0000000000d2', 'f3000000-0000-4000-8000-0000000000d3', 'f3000000-0000-4000-8000-0000000000d4', 'f3000000-0000-4000-8000-0000000000d5') and deleted_at is not null), 4,
  '§5.11.12 R7 안의 할 일은 모두 휴지통에 있다');
select is((select count(*)::int from public.tasks where id in ('f3000000-0000-4000-8000-0000000000d2', 'f3000000-0000-4000-8000-0000000000d3', 'f3000000-0000-4000-8000-0000000000d4', 'f3000000-0000-4000-8000-0000000000d5') and parent_id is not null), 0,
  '§5.11.12 R7 안의 할 일의 parent_id 가 모두 비어 있다 (부모 연결 끊기)');
select is((select count(*)::int from public.tasks where id in ('f3000000-0000-4000-8000-0000000000d2', 'f3000000-0000-4000-8000-0000000000d3', 'f3000000-0000-4000-8000-0000000000d4', 'f3000000-0000-4000-8000-0000000000d5')
             and list_id = 'f3000000-0000-4000-8000-0000000000d1'), 4, '§5.11.12 R7 안의 할 일을 다른 목록으로 옮기지 않는다');
select is((select jsonb_array_length(v -> 'trashedTaskIds')::text from res where k = 'r7'), '3', '§5.11.12 R7 응답 trashedTaskIds 는 새로 휴지통에 간 3개 (이미 휴지통이던 Ct 제외)');
select is((select v ->> 'deletedListId' from res where k = 'r7'), 'f3000000-0000-4000-8000-0000000000d1', '§7.5 R7 응답 deletedListId');
select is(pg_temp.err($$select public.delete_list('f3000000-0000-4000-8000-0000000000e1')$$), 'OK', '§5.11.12 R7 보관(닫힌) 목록도 지워진다');
select is((select deleted_at is not null from public.tasks where id = 'f3000000-0000-4000-8000-0000000000e2'), true, '§5.11.12 R7 보관 목록의 할 일도 휴지통으로 간다');
select is(pg_temp.err($$select public.delete_list((select id from public.lists where is_inbox))$$), 'PT409|CANNOT_DELETE_INBOX|{}', '§7.5 R7 받은편지함은 CANNOT_DELETE_INBOX (409)');
select is((select count(*)::int from public.lists where is_inbox), 1, '§7.5 R7 거절된 뒤에도 받은편지함은 남아 있다');
select is(pg_temp.err($$select public.delete_list(gen_random_uuid())$$), 'PT404|NOT_FOUND|{}', '§7.1 R7 없는 목록은 NOT_FOUND');
select ok(pg_temp.err($$select public.delete_list('f3000000-0000-4000-8000-0000000000a2', 99)$$) like 'PT409|VERSION_CONFLICT|%', '§7.1 R7 기대 version 이 다르면 VERSION_CONFLICT');
select is((select count(*)::int from public.lists where id = 'f3000000-0000-4000-8000-0000000000a2'), 1, '§7.1 R7 충돌이면 목록은 그대로다');
-- 지운 목록의 휴지통 할 일을 복원하면 받은편지함으로 간다 (A34)
insert into res select 'r5c', public.restore_tasks(array['f3000000-0000-4000-8000-0000000000d5']::uuid[]);
select is((select l.is_inbox::text from public.tasks t join public.lists l on l.id = t.list_id where t.id = 'f3000000-0000-4000-8000-0000000000d5'), 'true',
  '§5.11.8 A34 R5 원래 목록을 지운 뒤 복원하면 받은편지함으로 간다');
select is(pg_temp.err($$select public.set_plan('free')$$), 'OK', '§7.4 R15 (보조) 같은 세션에서 set_plan 이 계속 동작한다');

select * from finish();
rollback;
