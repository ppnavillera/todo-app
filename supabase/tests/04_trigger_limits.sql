-- 스프린트 1 — T5(목록당 미완료 수), T6(체크리스트·첨부), T7(집중 시간 보정), T21(목록 수) (ITEM-015~017, 522).
-- Q4: begin … finish … rollback 형태의 pgTAP. 한도 값은 plan_limits 행이다 (무료 99 / Pro 999 …).
begin;
select plan(47);

insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-lim@test.local'),
  ('dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'd-lim@test.local'),
  ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee', 'e-lim@test.local'),
  ('ffffffff-ffff-4fff-8fff-ffffffffffff', 'f-lim@test.local'),
  ('99999999-9999-4999-8999-999999999999', 'h-lim@test.local'),
  ('77777777-7777-4777-8777-777777777777', 'j-lim@test.local');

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
-- T5 — 목록당 미완료 할 일 수 (spec §5.3, §5.11.5, §7.6). 사용자 A (무료)
-- ===========================================================================
insert into public.lists (id, user_id, name) values
  ('c0000000-0000-4000-8000-0000000000a1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'L 가득'),
  ('c0000000-0000-4000-8000-0000000000a2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'M 다른 목록'),
  ('c0000000-0000-4000-8000-0000000000a3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'N 97개');

-- L: 미완료 97개 + 완료 5개 + 휴지통 3개 (완료·휴지통은 세지 않는다)
insert into public.tasks (user_id, list_id, title)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a1', 'L' || g from generate_series(1, 97) g;
insert into public.tasks (user_id, list_id, title, status, completed_at)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a1', 'LC' || g, 'completed', now() from generate_series(1, 5) g;
insert into public.tasks (user_id, list_id, title, deleted_at)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a1', 'LT' || g, now() from generate_series(1, 3) g;
insert into public.tasks (id, user_id, list_id, title, status, completed_at) values
  ('c0000000-0000-4000-8000-0000000000b1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a1', '되돌릴 완료', 'completed', now());
insert into public.tasks (user_id, list_id, title)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a3', 'N' || g from generate_series(1, 97) g;
insert into public.tasks (id, user_id, list_id, title, status, completed_at) values
  ('c0000000-0000-4000-8000-0000000000b2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a2', 'M 미완료 1', 'open', null),
  ('c0000000-0000-4000-8000-0000000000b3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a2', 'M 미완료 2', 'open', null),
  ('c0000000-0000-4000-8000-0000000000b4', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a2', 'M 완료', 'completed', now()),
  ('c0000000-0000-4000-8000-0000000000b5', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a1', 'L 기존', 'open', null);
-- L 은 이제 미완료 98개 (97 + L 기존). 97개로 시작하는 경계를 먼저 본다 위해 L 기존을 잠시 휴지통에 둔다
update public.tasks set deleted_at = now() where id = 'c0000000-0000-4000-8000-0000000000b5';

select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

select is(pg_temp.err($$insert into public.tasks (list_id, title) values ('c0000000-0000-4000-8000-0000000000a1', '98번째')$$),
  'OK', '§5.3 T5 무료 일반 목록: 미완료 97개 + 1개 넣기는 통과 (98 < 99), 완료·휴지통은 세지 않는다');
select is(pg_temp.err($$insert into public.tasks (list_id, title) values ('c0000000-0000-4000-8000-0000000000a1', '99번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 99, "attempted": 99}', '§5.3 T5 미완료 98개 + 1개는 LIMIT_EXCEEDED (limit 99, attempted 99)');

-- A49: 이번에 더할 수 (미완료 98개인 목록에서)
select is(pg_temp.err($$insert into public.tasks (list_id, title, status, completed_at) values ('c0000000-0000-4000-8000-0000000000a1', '완료 넣기', 'completed', now())$$),
  'OK', '§5.3 T5 더할 수: 완료 상태 할 일 넣기는 세지 않아 통과');
select is(pg_temp.err($$insert into public.tasks (list_id, title, deleted_at) values ('c0000000-0000-4000-8000-0000000000a1', '삭제 표시 넣기', now())$$),
  'OK', '§5.3 T5 더할 수: 삭제 표시가 켜진 할 일 넣기는 통과');
select is(pg_temp.err($$update public.tasks set list_id = 'c0000000-0000-4000-8000-0000000000a1' where id = 'c0000000-0000-4000-8000-0000000000b4'$$),
  'OK', '§5.11.5 T5 더할 수: 완료된 할 일을 가득 찬 목록으로 옮기기는 통과');
select is(pg_temp.err($$update public.tasks set status = 'open', completed_at = null where id = 'c0000000-0000-4000-8000-0000000000b1'$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 99, "attempted": 99}', '§5.11.5 T5 완료 할 일을 미완료로 되돌리면 LIMIT_EXCEEDED');
select is(pg_temp.err($$update public.tasks set list_id = 'c0000000-0000-4000-8000-0000000000a1' where id = 'c0000000-0000-4000-8000-0000000000b2'$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 99, "attempted": 99}', '§5.11.5 T5 미완료 98개인 목록으로 미완료 할 일을 옮기면 LIMIT_EXCEEDED');
select is(pg_temp.err($$update public.tasks set list_id = 'c0000000-0000-4000-8000-0000000000a3' where id = 'c0000000-0000-4000-8000-0000000000b2'$$),
  'OK', '§5.11.5 T5 미완료 97개인 목록으로 1개 옮기기는 통과');
select is((select count(*)::text from public.tasks where list_id = 'c0000000-0000-4000-8000-0000000000a1' and status = 'open' and deleted_at is null),
  '98', '§5.3 T5 L 의 미완료 수는 98 그대로 (완료·삭제 표시는 세지 않는다)');

-- A55: 같은 ID 재전송은 한도 검사 없이 무시, 새 ID 는 거절
select is(pg_temp.err($$insert into public.tasks (id, list_id, title) values ('c0000000-0000-4000-8000-0000000000b3', 'c0000000-0000-4000-8000-0000000000a1', '재전송') on conflict (id) do nothing$$),
  'OK', '§7.1 멱등: 한도에서도 같은 ID 재전송은 무시 (on conflict do nothing, LIMIT_EXCEEDED 없음)');
select is((select list_id::text from public.tasks where id = 'c0000000-0000-4000-8000-0000000000b3'),
  'c0000000-0000-4000-8000-0000000000a2', '§7.1 멱등: 재전송이 기존 행을 바꾸지 않았다');
select is(pg_temp.err($$insert into public.tasks (list_id, title) values ('c0000000-0000-4000-8000-0000000000a1', '새 ID')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 99, "attempted": 99}', '§7.1 멱등: 같은 상황에서 새 ID 는 LIMIT_EXCEEDED');

-- A18: 받은편지함은 무료여도 Pro 한도값(999)으로 검사
reset role;
insert into public.tasks (user_id, list_id, title)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), 'I' || g
  from generate_series(1, 997) g;
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.tasks (list_id, title) values ((select id from public.lists where is_inbox), '998번째')$$),
  'OK', '§5.3 T5 무료 받은편지함은 Pro 한도값으로 검사: 미완료 997 + 1 통과');
select is(pg_temp.err($$insert into public.tasks (list_id, title) values ((select id from public.lists where is_inbox), '999번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 999, "attempted": 999}', '§5.3 T5 무료 받은편지함 998 + 1 은 LIMIT_EXCEEDED (limit 999)');

reset role;
update public.entitlements set plan = 'pro' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.tasks (list_id, title) values ((select id from public.lists where is_inbox), 'Pro 받은편지함 999번째')$$),
  'OK', '§5.3 T5 Pro 받은편지함은 검사하지 않아 미완료 998개에서도 넣기가 통과한다');
reset role;
insert into public.lists (id, user_id, name) values ('c0000000-0000-4000-8000-0000000000a4', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'P Pro 997개');
insert into public.tasks (user_id, list_id, title)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a4', 'P' || g from generate_series(1, 997) g;
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.tasks (list_id, title) values ('c0000000-0000-4000-8000-0000000000a4', 'Pro 998번째')$$),
  'OK', '§5.3 T5 Pro 일반 목록: 미완료 997 + 1 통과 (식에서 파생)');
select is(pg_temp.err($$insert into public.tasks (list_id, title) values ('c0000000-0000-4000-8000-0000000000a4', 'Pro 999번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 999, "attempted": 999}', '§5.3 T5 Pro 일반 목록 998 + 1 은 LIMIT_EXCEEDED (limit 999)');
reset role;
update public.entitlements set plan = 'free' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

-- ===========================================================================
-- T6 — 체크리스트 항목 수, 할 일당 첨부 수, 하루 업로드 (spec §5.4, §5.8, §7.7). 사용자 A (무료)
-- ===========================================================================
insert into public.lists (id, user_id, name) values ('c0000000-0000-4000-8000-0000000000a5', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'Q 빈 목록');
insert into public.tasks (id, user_id, list_id, title, kind) values
  ('c0000000-0000-4000-8000-0000000000d1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a5', '체크리스트', 'checklist'),
  ('c0000000-0000-4000-8000-0000000000d2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a5', '첨부 많음', 'text'),
  ('c0000000-0000-4000-8000-0000000000d3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000a5', '첨부 하루', 'text');
insert into public.checklist_items (user_id, task_id, title)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000d1', 'i' || g from generate_series(1, 18) g;
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('c0000000-0000-4000-8000-0000000000d1', '19번째')$$),
  'OK', '§5.4 T6 무료 체크리스트 항목은 19개까지 들어간다');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('c0000000-0000-4000-8000-0000000000d1', '20번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 19, "attempted": 20}', '§5.4 T6 무료 체크리스트 20번째는 LIMIT_EXCEEDED');
reset role;
update public.entitlements set plan = 'pro' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('c0000000-0000-4000-8000-0000000000d1', 'Pro 20번째')$$),
  'OK', '§5.4 T6 Pro 는 같은 동작(20번째 항목)이 통과한다');
reset role;
update public.entitlements set plan = 'free' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

-- 첨부: 이미 24시간 넘게 지난 19개 (하루 업로드에 세지 않음) + 지금 올리는 것
-- 「어제 것」을 흉내 내려고 서버 시각 고정 트리거(t6_attachment_clock)만 이 준비 동안 끈다 (소유자 권한)
alter table public.attachments disable trigger t6_attachment_clock;
insert into public.attachments (user_id, task_id, file_name, created_at)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'c0000000-0000-4000-8000-0000000000d2', 'f' || g, now() - interval '25 hours'
  from generate_series(1, 19) g;
alter table public.attachments enable trigger t6_attachment_clock;
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('c0000000-0000-4000-8000-0000000000d2', '20번째.jpg')$$),
  'OK', '§5.8 T6 할 일당 첨부는 20개까지 들어간다 (하루 업로드 첫 번째)');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('c0000000-0000-4000-8000-0000000000d2', '21번째.jpg')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 20, "attempted": 21}', '§5.8 T6 할 일당 첨부 21번째는 LIMIT_EXCEEDED');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('c0000000-0000-4000-8000-0000000000d3', '둘째.jpg')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 1, "attempted": 2}', '§7.7 T6 하루 업로드: 무료는 2개째에서 LIMIT_EXCEEDED (limit 1, attempted 2)');
reset role;
update public.entitlements set plan = 'pro' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('c0000000-0000-4000-8000-0000000000d3', 'Pro 둘째.jpg')$$),
  'OK', '§7.7 T6 하루 업로드: Pro 는 같은 동작(하루 2개째)이 통과한다');
reset role;
update public.entitlements set plan = 'free' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

-- A54: 세는 대상이 셋이 다르다. 사용자 D (무료), 어제 것(25시간 전)은 하루 업로드에 세지 않는다.
insert into public.tasks (id, user_id, list_id, title)
  select ('c0000000-0000-4000-8000-0000000000e' || g)::uuid, 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
         (select id from public.lists where user_id = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd' and is_inbox), 't' || g
  from generate_series(1, 6) g;
-- e1: 유효 첨부 20 + 삭제 1, e2: 유효 19 + 삭제 1, e3: 체크리스트 유효 19 + 삭제 1, e4: 체크리스트 유효 18 + 삭제 1, e5: 빈 할 일
alter table public.attachments disable trigger t6_attachment_clock;
insert into public.attachments (user_id, task_id, file_name, created_at)
  select 'dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'c0000000-0000-4000-8000-0000000000e1', 'v' || g, now() - interval '25 hours' from generate_series(1, 20) g;
insert into public.attachments (user_id, task_id, file_name, created_at, deleted_at)
  values ('dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'c0000000-0000-4000-8000-0000000000e1', 'del', now() - interval '25 hours', now());
insert into public.attachments (user_id, task_id, file_name, created_at)
  select 'dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'c0000000-0000-4000-8000-0000000000e2', 'v' || g, now() - interval '25 hours' from generate_series(1, 19) g;
insert into public.attachments (user_id, task_id, file_name, created_at, deleted_at)
  values ('dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'c0000000-0000-4000-8000-0000000000e2', 'del', now() - interval '25 hours', now());
alter table public.attachments enable trigger t6_attachment_clock;
insert into public.checklist_items (user_id, task_id, title)
  select 'dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'c0000000-0000-4000-8000-0000000000e3', 'c' || g from generate_series(1, 19) g;
insert into public.checklist_items (user_id, task_id, title, deleted_at)
  values ('dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'c0000000-0000-4000-8000-0000000000e3', 'del', now());
insert into public.checklist_items (user_id, task_id, title)
  select 'dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'c0000000-0000-4000-8000-0000000000e4', 'c' || g from generate_series(1, 18) g;
insert into public.checklist_items (user_id, task_id, title, deleted_at)
  values ('dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'c0000000-0000-4000-8000-0000000000e4', 'del', now());
select pg_temp.login('dddddddd-dddd-4ddd-8ddd-dddddddddddd');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('c0000000-0000-4000-8000-0000000000e1', '21번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 20, "attempted": 21}', '§5.8 T6 유효 첨부만 센다: 유효 20 + 삭제 1 에서 21번째는 LIMIT_EXCEEDED');
select is(pg_temp.err($$insert into public.attachments (id, task_id, file_name) values ('c0000000-0000-4000-8000-0000000000f1', 'c0000000-0000-4000-8000-0000000000e2', '넣기')$$),
  'OK', '§5.8 T6 유효 첨부만 센다: 유효 19 + 삭제 1 에서 넣기는 통과 (25시간 전 첨부는 하루 업로드에 세지 않는다)');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('c0000000-0000-4000-8000-0000000000e3', '20번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 19, "attempted": 20}', '§5.4 T6 유효 항목만 센다: 유효 19 + 삭제 1 에서 20번째는 LIMIT_EXCEEDED');
select is(pg_temp.err($$insert into public.checklist_items (task_id, title) values ('c0000000-0000-4000-8000-0000000000e4', '19번째')$$),
  'OK', '§5.4 T6 유효 항목만 센다: 유효 18 + 삭제 1 에서 넣기는 통과');
update public.attachments set deleted_at = now() where id = 'c0000000-0000-4000-8000-0000000000f1';
select is(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('c0000000-0000-4000-8000-0000000000e5', '삭제 표시 뒤')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 1, "attempted": 2}', '§5.8 T6 하루 업로드는 삭제 표시도 센다: 오늘 올린 첨부를 삭제 표시해도 하나 더 넣으면 LIMIT_EXCEEDED');

-- ===========================================================================
-- T7 — 집중 시간 5분 보정 (spec §5.14.4, §7.4). 사용자 E
-- ===========================================================================
select pg_temp.login('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee');
update public.user_settings set data = jsonb_set(data, '{focus,focusMinutes}', '3');
select is((select data #>> '{focus,focusMinutes}' from public.user_settings), '5', '§5.14.4 T7 집중 시간 3 을 쓰면 5 로 보정된다');
update public.user_settings set data = jsonb_set(data, '{focus,focusMinutes}', '5');
select is((select data #>> '{focus,focusMinutes}' from public.user_settings), '5', '§5.14.4 T7 집중 시간 5 는 5');
update public.user_settings set data = jsonb_set(data, '{focus,focusMinutes}', '600');
select is((select data #>> '{focus,focusMinutes}' from public.user_settings), '600', '§5.14.4 T7 상한은 두지 않는다: 600 은 그대로');
update public.user_settings set data = data - 'focus';
select is((select (data ? 'focus')::text from public.user_settings), 'false', '§5.14.4 T7 집중 설정이 없는 문서는 건드리지 않는다');

-- ===========================================================================
-- T21 — 목록 수 한도 (ITEM-522, spec §4.1·§7.4 maxLists, Q6·Q15). 사용자 F (무료)
-- ===========================================================================
select pg_temp.login('ffffffff-ffff-4fff-8fff-ffffffffffff');
insert into public.lists (name) select '일반' || g from generate_series(1, 9) g;
select is((select count(*)::text from public.lists), '10', '§4.1 T21 받은편지함 하나 + 일반 목록 9개가 들어갔다 (받은편지함은 세지 않는다)');
select is(pg_temp.err($$insert into public.lists (name) values ('열 번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 9, "attempted": 10}', '§4.1 T21 무료 일반 목록 10번째는 LIMIT_EXCEEDED (행 없음)');
select is((select count(*)::text from public.lists where name = '열 번째'), '0', '§4.1 T21 거절된 목록은 만들어지지 않았다');
select is(pg_temp.err($$insert into public.lists (name, is_closed) values ('보관으로 넣기', true)$$),
  'OK', 'Q15 T21 보관(is_closed)으로 넣는 목록은 세지 않아 일반 9개가 찬 무료 계정에서도 통과');
update public.lists set is_closed = true where name = '일반1';
select is(pg_temp.err($$insert into public.lists (name) values ('보관 뒤 하나 더')$$),
  'OK', '§4.1 T21 일반 목록 하나를 보관하면 하나 더 넣을 수 있다 (보관 목록은 세지 않음)');
select is(pg_temp.err($$insert into public.lists (name) values ('그다음')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 9, "attempted": 10}', '§4.1 T21 그다음은 LIMIT_EXCEEDED');
select is(pg_temp.err($$update public.lists set is_closed = false where name = '일반1'$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 9, "attempted": 10}', 'Q15 T21 보관하지 않은 일반 9개 + 보관 1개에서 보관 해제는 LIMIT_EXCEEDED');
select is((select is_closed::text from public.lists where name = '일반1'), 'true', 'Q15 T21 거절된 보관 해제 뒤에도 그 목록은 보관 상태 그대로');
delete from public.lists where name = '일반2';
select is(pg_temp.err($$update public.lists set is_closed = false where name = '일반1'$$),
  'OK', 'Q15 T21 보관하지 않은 일반 목록을 8개로 만든 뒤에는 보관 해제가 통과한다');
select is(pg_temp.err($$insert into public.lists (id, name) values ((select id from public.lists where name = '일반3'), '재전송') on conflict (id) do nothing$$),
  'OK', '§7.1 멱등: 일반 9개인 무료 계정에서도 같은 목록 ID 재전송은 무시');
select is(pg_temp.err($$insert into public.lists (name) values ('새 목록 ID')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 9, "attempted": 10}', '§7.1 멱등: 같은 상황에서 새 목록 ID 는 LIMIT_EXCEEDED');

-- Pro: 299개까지, 300번째 거절 (사용자 H)
reset role;
update public.entitlements set plan = 'pro' where user_id = '99999999-9999-4999-8999-999999999999';
insert into public.lists (user_id, name)
  select '99999999-9999-4999-8999-999999999999', 'p' || g from generate_series(1, 299) g;
select pg_temp.login('99999999-9999-4999-8999-999999999999');
select is((select count(*)::text from public.lists where not is_inbox), '299', '§4.1 T21 Pro 는 일반 목록 299개까지 들어간다');
select is(pg_temp.err($$insert into public.lists (name) values ('300번째')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 299, "attempted": 300}', '§4.1 T21 Pro 300번째 목록은 LIMIT_EXCEEDED');

-- 한도 값은 트리거 본문의 숫자가 아니라 plan_limits 열이다 (사용자 J: 열 값을 바꾸면 거절 경계가 따라 움직인다)
reset role;
update public.plan_limits set max_lists = 2 where plan = 'free';
select pg_temp.login('77777777-7777-4777-8777-777777777777');
insert into public.lists (name) values ('J1'), ('J2');
select is(pg_temp.err($$insert into public.lists (name) values ('J3')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 2, "attempted": 3}', 'ITEM-522 T21 한도는 plan_limits 열에서 읽는다 (열을 2 로 바꾸면 3번째가 거절된다)');

select * from finish();
rollback;
