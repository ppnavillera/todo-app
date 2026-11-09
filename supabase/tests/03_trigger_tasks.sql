-- 스프린트 1 — T2(휴지통·닫힌 목록), T3(줄바꿈·알림·repeat_rule), T4(깊이) (ITEM-012~014). Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(72);

insert into auth.users (id, email) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-t234@test.local');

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

-- 준비 (postgres 로): 닫힌 목록, 휴지통·닫힌 목록 할 일
insert into public.lists (id, user_id, name, is_closed) values
  ('b0000000-0000-4000-8000-0000000000c1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '보관 목록', true);
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('b0000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '휴지통', now()),
  ('b0000000-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '휴지통2', now());
insert into public.tasks (id, user_id, list_id, title) values
  ('b0000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'b0000000-0000-4000-8000-0000000000c1', '닫힌 목록'),
  ('b0000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '보통');
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('b0000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'b0000000-0000-4000-8000-0000000000c1', '둘 다', now());

-- 우회 설정 (R7 전체·R12 가 켜는 app.skip_task_guard): 켜면 휴지통 할 일도 고칠 수 있고, 끄면 다시 막힌다
select set_config('app.skip_task_guard', 'on', true);
select is(pg_temp.err($$update public.tasks set title = '우회' where id = 'b0000000-0000-4000-8000-000000000005'$$), 'OK',
  '§5.11.4 T2 app.skip_task_guard 가 켜지면 휴지통 할 일도 고칠 수 있다 (R7 전체의 우회)');
select set_config('app.skip_task_guard', 'off', true);
select is(pg_temp.err($$update public.tasks set title = '우회2' where id = 'b0000000-0000-4000-8000-000000000005'$$),
  'PT403|IN_TRASH|{}', '§5.11.4 T2 우회 설정을 끄면 다시 IN_TRASH');

select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

-- ---------------------------------------------------------------------------
-- T2 (spec §5.1, §5.11.4, §7.1): 휴지통 → IN_TRASH, 닫힌 목록 → LIST_CLOSED, 둘 다면 IN_TRASH 먼저, 복원은 통과
-- ---------------------------------------------------------------------------
select is(pg_temp.err($$update public.tasks set title = 'x' where id = 'b0000000-0000-4000-8000-000000000001'$$),
  'PT403|IN_TRASH|{}', '§5.1 T2 휴지통 할 일을 고치면 IN_TRASH (403)');
select is(pg_temp.err($$update public.tasks set title = 'x' where id = 'b0000000-0000-4000-8000-000000000002'$$),
  'PT403|LIST_CLOSED|{}', '§5.1 T2 닫힌 목록의 할 일을 고치면 LIST_CLOSED (403)');
select is(pg_temp.err($$update public.tasks set title = 'x' where id = 'b0000000-0000-4000-8000-000000000003'$$),
  'PT403|IN_TRASH|{}', '§5.1 T2 둘 다 해당하면 휴지통이 먼저 (검사 순서 휴지통 → 닫힌 목록)');
select is(pg_temp.err($$update public.tasks set title = '보통 고침' where id = 'b0000000-0000-4000-8000-000000000004'$$),
  'OK', '§5.1 T2 보통 할 일은 고칠 수 있다');
select is(pg_temp.err($$update public.tasks set is_collapsed = true where id = 'b0000000-0000-4000-8000-000000000002'$$),
  'PT403|LIST_CLOSED|{}', '§5.11.4 T2 닫힌 목록 할 일은 접힘 바꾸기도 막힌다');

select is(pg_temp.err($$update public.tasks set deleted_at = null where id = 'b0000000-0000-4000-8000-000000000001'$$),
  'OK', '§5.11.8 T2 deleted_at 만 비우는 복원은 통과한다');
select ok((select deleted_at is null from public.tasks where id = 'b0000000-0000-4000-8000-000000000001'),
  '§5.11.8 T2 복원한 할 일의 삭제 표시가 꺼졌다');
select is(pg_temp.err($$update public.tasks set deleted_at = null, list_id = (select id from public.lists where is_inbox) where id = 'b0000000-0000-4000-8000-000000000003'$$),
  'OK', '§5.11.8 T2 복원 때 list_id 를 같이 바꿀 수 있다 (원래 목록이 보관 목록이어도)');
select is((select l.is_inbox from public.tasks t join public.lists l on l.id = t.list_id where t.id = 'b0000000-0000-4000-8000-000000000003'),
  true, '§5.11.8 T2 복원 때 옮긴 목록이 반영됐다');
select is(pg_temp.err($$update public.tasks set deleted_at = null, title = '복원하며 제목 변경' where id = 'b0000000-0000-4000-8000-000000000005'$$),
  'PT403|IN_TRASH|{}', '§5.11.8 T2 복원과 다른 열을 같이 바꾸는 수정은 IN_TRASH');
select is(pg_temp.err($$update public.tasks set list_id = 'b0000000-0000-4000-8000-0000000000c1' where id = 'b0000000-0000-4000-8000-000000000004'$$),
  'PT403|LIST_CLOSED|{}', 'Q21 (8) T2 열린 목록의 할 일을 닫힌 목록으로 옮기는 수정은 LIST_CLOSED');

-- A56: 외래 키 연쇄 수정(parent_id on delete set null)은 T2 에 막히지 않는다
reset role;
insert into public.tasks (id, user_id, list_id, title) values
  ('b0000000-0000-4000-8000-0000000000e1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '부모 P'),
  ('b0000000-0000-4000-8000-0000000000e2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '부모 P2'),
  ('b0000000-0000-4000-8000-0000000000e3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '부모 P3');
insert into public.tasks (id, user_id, list_id, title, parent_id, deleted_at) values
  ('b0000000-0000-4000-8000-0000000000f1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '휴지통 하위 C', 'b0000000-0000-4000-8000-0000000000e1', now()),
  ('b0000000-0000-4000-8000-0000000000f2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'b0000000-0000-4000-8000-0000000000c1', '닫힌 목록 휴지통 하위 D', 'b0000000-0000-4000-8000-0000000000e2', now()),
  ('b0000000-0000-4000-8000-0000000000f3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '휴지통 하위 C3', 'b0000000-0000-4000-8000-0000000000e3', now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

select is(pg_temp.err($$delete from public.tasks where id = 'b0000000-0000-4000-8000-0000000000e1'$$),
  'OK', '§5.11.7 A56 T2 휴지통 하위가 남은 부모를 직접 지워도 IN_TRASH 없이 지워진다');
select is((select (parent_id is null and deleted_at is not null)::text from public.tasks where id = 'b0000000-0000-4000-8000-0000000000f1'),
  'true', '§5.11.7 A56 T2 하위의 parent_id 는 null 이 되고 휴지통에 그대로 있다');
select is(pg_temp.err($$delete from public.tasks where id = 'b0000000-0000-4000-8000-0000000000e2'$$),
  'OK', '§5.11.7 A56 T2 닫힌 목록에 있는 휴지통 하위의 부모를 지워도 막히지 않는다');
select is((select (parent_id is null and deleted_at is not null)::text from public.tasks where id = 'b0000000-0000-4000-8000-0000000000f2'),
  'true', '§5.11.7 A56 T2 닫힌 목록 하위도 parent_id 가 null, 휴지통 그대로');
select is(pg_temp.err($$update public.tasks set parent_id = null where id = 'b0000000-0000-4000-8000-0000000000f3'$$),
  'PT403|IN_TRASH|{}', '§5.11.4 A56 T2 휴지통 할 일의 parent_id 를 직접 고치는 수정은 여전히 IN_TRASH');

-- ---------------------------------------------------------------------------
-- T3 (spec §5.2, §5.10.1, §5.10.3): 줄바꿈 정리, 시작일 없으면 알림 비움, 알림 수 한도, 빈 제목 허용
-- ---------------------------------------------------------------------------
insert into public.tasks (id, list_id, title, content) values
  ('b0000000-0000-4000-8000-000000000011', (select id from public.lists where is_inbox), '줄바꿈',
   'a' || chr(13) || chr(10) || 'b' || chr(13) || 'c');
select is((select content from public.tasks where id = 'b0000000-0000-4000-8000-000000000011'),
  'a' || chr(10) || 'b' || chr(10) || 'c', '§5.2 T3 본문 a\r\nb\rc 를 a\nb\nc 로 저장한다 (넣기)');
update public.tasks set content = 'x' || chr(13) || chr(10) || 'y' where id = 'b0000000-0000-4000-8000-000000000011';
select is((select content from public.tasks where id = 'b0000000-0000-4000-8000-000000000011'),
  'x' || chr(10) || 'y', '§5.2 T3 본문 줄바꿈 정리는 고칠 때도 한다');

insert into public.tasks (id, list_id, title, start_local, reminders) values
  ('b0000000-0000-4000-8000-000000000012', (select id from public.lists where is_inbox), '알림 2개',
   '2026-10-21 09:00', array['TRIGGER:-PT5M', 'TRIGGER:-PT30M']);
select is((select cardinality(reminders)::text from public.tasks where id = 'b0000000-0000-4000-8000-000000000012'),
  '2', '§5.10.1 T3 무료도 알림 2개까지 들어간다');
update public.tasks set start_local = null where id = 'b0000000-0000-4000-8000-000000000012';
select is((select cardinality(reminders)::text from public.tasks where id = 'b0000000-0000-4000-8000-000000000012'),
  '0', '§5.10.3 T3 시작일을 null 로 바꾸면 알림이 모두 비워진다');
select is(pg_temp.err($$insert into public.tasks (list_id, start_local, reminders) values ((select id from public.lists where is_inbox), '2026-10-21 09:00', array['a', 'b', 'c'])$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 2, "attempted": 3}', '§5.10.1 T3 알림 한도: 무료는 3개째에서 LIMIT_EXCEEDED (limit 2, attempted 3)');
insert into public.tasks (id, list_id, start_local) values
  ('b0000000-0000-4000-8000-000000000013', (select id from public.lists where is_inbox), '2026-10-21 09:00');
select is(pg_temp.err($$update public.tasks set reminders = array['a', 'b', 'c'] where id = 'b0000000-0000-4000-8000-000000000013'$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 2, "attempted": 3}', '§7.6 T3 알림 한도는 수정 때도 같다');

reset role;
update public.entitlements set plan = 'pro' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$update public.tasks set reminders = array['a', 'b', 'c', 'd', 'e'] where id = 'b0000000-0000-4000-8000-000000000013'$$),
  'OK', '§5.10.1 T3 알림 한도: Pro 는 5개까지 들어간다');
select is(pg_temp.err($$update public.tasks set reminders = array['a', 'b', 'c', 'd', 'e', 'f'] where id = 'b0000000-0000-4000-8000-000000000013'$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 5, "attempted": 6}', '§5.10.1 T3 알림 한도: Pro 는 6개째에서 LIMIT_EXCEEDED');
reset role;
update public.entitlements set plan = 'free' where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

select is(pg_temp.err($$insert into public.tasks (list_id, title) values ((select id from public.lists where is_inbox), '')$$),
  'OK', '§5.2 T3 빈 제목도 들어간다 (제목은 검사하지 않는다 [추정], 앱에서 확인 필요)');

-- ---------------------------------------------------------------------------
-- T3 repeat_rule 형식 (spec §5.9.1, §5.9.2, §5.9.6 A, §7.6; Q24 임시 처리)
-- ---------------------------------------------------------------------------
select is(pg_temp.err($$insert into public.tasks (list_id, title, repeat_rule) values ((select id from public.lists where is_inbox), 't', null)$$),
  'OK', '§7.6 T3 repeat_rule null 은 반복 없음으로 통과');
select is(pg_temp.err(format('insert into public.tasks (list_id, title, repeat_rule) values ((select id from public.lists where is_inbox), ''t'', %L)', r)),
  'OK', '§5.9.1 T3 repeat_rule 통과: ' || r)
from unnest(array[
  '',
  'FREQ=WEEKLY;BYDAY=WE;COUNT=2;TK_COMPLETEDCOUNT=1',
  'RRULE:FREQ=DAILY;INTERVAL=2',
  'FREQ=DAILY;INTERVAL=2',
  'FREQ=SECONDLY', 'FREQ=MINUTELY', 'FREQ=HOURLY', 'FREQ=DAILY', 'FREQ=WEEKLY', 'FREQ=MONTHLY', 'FREQ=YEARLY',
  'FREQ=WEEKLY;TT_SKIP=HOLIDAY,WEEKEND,OFFICIAL_WORKDAY',
  'FREQ=MONTHLY;TT_WORKDAY=1',
  'FREQ=MONTHLY;TT_WORKDAY=-1',
  'FREQ=DAILY;LUNAR=1',
  'FREQ=DAILY;UNTIL=2026-12-31',
  'FREQ=WEEKLY;BYDAY=WE;COUNT=0',
  'ERULE:NAME=CUSTOM;BYDATE=20261021,20261028',
  'ERULE:NAME=CUSTOM;BYDATE=20261021,20261028;COUNT=2',
  'ERULE:NAME=CUSTOM;BYDATE=20261021,20261028;UNTIL=20261231',
  'ERULE:NAME=CUSTOM;BYDATE=20261021,20261028;TT_SKIP=HOLIDAY',
  'ERULE:NAME=FORGETTINGCURVE;CYCLE=3',
  'rrule:freq=daily;interval=2'
]) as r;
select is(pg_temp.err($$insert into public.tasks (list_id, title, repeat_rule) values ((select id from public.lists where is_inbox), 't', 'FREQ=MONTHLY;BYMONTHDAY=0')$$),
  'OK', '§5.9.6 T3 BYMONTHDAY=0 은 거절하지 않음 (앱 보정 없이 발생일 없음 [추정], 값은 보존)');
select ok(pg_temp.err(format('insert into public.tasks (list_id, title, repeat_rule) values ((select id from public.lists where is_inbox), ''t'', %L)', r)) like 'PT400|VALIDATION|%',
  '§5.9.1 T3 repeat_rule 거절 VALIDATION: ' || r)
from unnest(array[
  'FREQ=FORTNIGHTLY',
  'BYDAY=WE',
  'FREQ=DAILY;INTERVAL=x',
  'FREQ=DAILY;COUNT=-1',
  'FREQ=DAILY;TT_SKIP=NEVER',
  'FREQ=DAILY;TT_WORKDAY=2',
  'ERULE:NAME=OTHER;BYDATE=20261021',
  'ERULE:NAME=CUSTOM;BYDATE=',
  'ERULE:NAME=CUSTOM;BYDATE=2026-10-21',
  'ERULE:NAME=CUSTOM;BYDATE=20261340',
  'ERULE:NAME=FORGETTINGCURVE;CYCLE=x'
]) as r;
select is(pg_temp.err($$update public.tasks set repeat_rule = 'FREQ=NEVER' where id = 'b0000000-0000-4000-8000-000000000013'$$),
  'PT400|VALIDATION|{"value": "NEVER", "reason": "FREQ"}', '§5.9.1 T3 repeat_rule 검사는 고칠 때도 한다 (400 VALIDATION)');

-- ---------------------------------------------------------------------------
-- T4 (spec §5.5 표): 조상 수 0 가능 / 3 가능 / 4 불가. 부모를 바꿀 때는 하위 트리 전체의 깊이를 본다.
-- ---------------------------------------------------------------------------
insert into public.tasks (id, list_id, title, parent_id) values
  ('b0000000-0000-4000-8000-000000000020', (select id from public.lists where is_inbox), 'q0', null),
  ('b0000000-0000-4000-8000-000000000021', (select id from public.lists where is_inbox), 'q1', 'b0000000-0000-4000-8000-000000000020'),
  ('b0000000-0000-4000-8000-000000000022', (select id from public.lists where is_inbox), 'q2', 'b0000000-0000-4000-8000-000000000021'),
  ('b0000000-0000-4000-8000-000000000023', (select id from public.lists where is_inbox), 'q3', 'b0000000-0000-4000-8000-000000000022');
select is(pg_temp.err($$insert into public.tasks (id, list_id, parent_id) values ('b0000000-0000-4000-8000-000000000024', (select id from public.lists where is_inbox), 'b0000000-0000-4000-8000-000000000023')$$),
  'OK', '§5.5 T4 조상이 3개인 할 일 아래에는 넣을 수 있다 (5단계 사슬의 마지막)');
select is(pg_temp.err($$insert into public.tasks (list_id, parent_id) values ((select id from public.lists where is_inbox), 'b0000000-0000-4000-8000-000000000024')$$),
  'PT422|DEPTH_EXCEEDED|{"limit": 5, "attempted": 6}', '§5.5 T4 조상이 4개인 할 일 아래는 DEPTH_EXCEEDED (422)');
select is(pg_temp.err($$insert into public.tasks (list_id) values ((select id from public.lists where is_inbox))$$),
  'OK', '§5.5 T4 조상 0 (최상위) 은 가능');

insert into public.tasks (id, list_id, title) values
  ('b0000000-0000-4000-8000-000000000030', (select id from public.lists where is_inbox), 'X');
insert into public.tasks (id, list_id, title, parent_id) values
  ('b0000000-0000-4000-8000-000000000031', (select id from public.lists where is_inbox), 'Y', 'b0000000-0000-4000-8000-000000000030');
select ok(pg_temp.err($$update public.tasks set parent_id = 'b0000000-0000-4000-8000-000000000023' where id = 'b0000000-0000-4000-8000-000000000030'$$) like 'PT422|DEPTH_EXCEEDED|%',
  '§7.6 T4 부모를 깊은 할 일로 바꿔 하위 트리가 5단계를 넘으면 거절 (하위 Y 까지 센다)');
select is(pg_temp.err($$update public.tasks set parent_id = 'b0000000-0000-4000-8000-000000000022' where id = 'b0000000-0000-4000-8000-000000000030'$$),
  'OK', '§7.6 T4 하위 트리가 5단계를 넘지 않으면 부모 바꾸기 통과');
select is(pg_temp.err($$update public.tasks set parent_id = null where id = 'b0000000-0000-4000-8000-000000000030'$$),
  'OK', '§7.6 T4 부모를 비우는 수정은 통과');
select ok(pg_temp.err($$update public.tasks set parent_id = 'b0000000-0000-4000-8000-000000000023' where id = 'b0000000-0000-4000-8000-000000000020'$$) like 'PT400|VALIDATION|%',
  '§7.6 T4 자기 자손을 부모로 삼는 순환은 VALIDATION (방어)');
select ok(pg_temp.err($$update public.tasks set parent_id = id where id = 'b0000000-0000-4000-8000-000000000020'$$) like 'PT400|VALIDATION|%',
  '§7.6 T4 자기 자신을 부모로 삼으면 VALIDATION (방어)');

select * from finish();
rollback;
