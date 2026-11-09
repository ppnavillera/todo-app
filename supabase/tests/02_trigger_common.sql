-- 스프린트 1 — T1 (모든 테이블 변경 시각·버전) (ITEM-011). Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(17);

insert into auth.users (id, email) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-t1@test.local');

create function pg_temp.err(p_sql text) returns text language plpgsql as $$
declare v_state text; v_msg text; v_detail text;
begin
  execute p_sql;
  return 'OK';
exception when others then
  get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text, v_detail = pg_exception_detail;
  return v_state || '|' || v_msg || '|' || coalesce(v_detail, '');
end $$;

-- 00 §4 T1: 15개 테이블 모두에 걸려 있다
select is(
  (select count(*)::int from pg_trigger tg
    join pg_class c on c.oid = tg.tgrelid
    where tg.tgname = 'zz_t1_touch' and not tg.tgisinternal and c.relnamespace = 'public'::regnamespace),
  15,
  '§7.1 T1 변경 트리거가 15개 테이블 모두에 걸려 있다');
select is(
  (select string_agg(c.relname, ',' order by c.relname) from pg_trigger tg
    join pg_class c on c.oid = tg.tgrelid
    where tg.tgname = 'zz_t1_touch' and not tg.tgisinternal and c.relnamespace = 'public'::regnamespace),
  'attachments,checklist_items,deletions,entitlements,focus_records,focus_segments,list_groups,lists,pins,plan_limits,profiles,sort_orders,tags,tasks,user_settings',
  '§7.1 T1 이 걸린 테이블 이름이 00 §2.2 의 15개와 같다');

-- 넣을 때 version = 1 (클라이언트가 보낸 값은 무시)
insert into public.tasks (id, user_id, list_id, title, version, changed_at)
values ('b0000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '처음', 9, '2000-01-01');
select is((select version::text from public.tasks where id = 'b0000000-0000-4000-8000-000000000001'),
  '1', '§7.1 T1 넣을 때 version 은 1 (보낸 값 9 는 무시)');
select ok((select changed_at > '2020-01-01' from public.tasks where id = 'b0000000-0000-4000-8000-000000000001'),
  '§7.1 T1 넣을 때 changed_at 은 서버가 정한다');

create temp table snap1 as
  select version, changed_at, updated_at from public.tasks where id = 'b0000000-0000-4000-8000-000000000001';

-- 제목 수정: version 정확히 +1, changed_at·updated_at 갱신 (보낸 version 은 무시)
update public.tasks set title = '고침', version = 100 where id = 'b0000000-0000-4000-8000-000000000001';
select is((select version::text from public.tasks where id = 'b0000000-0000-4000-8000-000000000001'),
  '2', '§7.1 T1 제목을 고치면 version 이 정확히 1 오른다');
select ok((select t.changed_at > s.changed_at from public.tasks t, snap1 s where t.id = 'b0000000-0000-4000-8000-000000000001'),
  '§7.1 T1 제목을 고치면 changed_at 이 바뀐다');
select ok((select t.updated_at > s.updated_at from public.tasks t, snap1 s where t.id = 'b0000000-0000-4000-8000-000000000001'),
  '§7.1 T1 제목을 고치면 updated_at 이 바뀐다');

create temp table snap2 as
  select version, changed_at, updated_at from public.tasks where id = 'b0000000-0000-4000-8000-000000000001';

-- is_collapsed 만 바꾸면 changed_at·version 은 바뀌고 updated_at 은 그대로 (spec §4.5 isCollapsed)
update public.tasks set is_collapsed = true where id = 'b0000000-0000-4000-8000-000000000001';
select is((select t.version - s.version from public.tasks t, snap2 s where t.id = 'b0000000-0000-4000-8000-000000000001'),
  1, '§4.5 T1 접힘만 바꿔도 version 은 1 오른다');
select ok((select t.changed_at > s.changed_at from public.tasks t, snap2 s where t.id = 'b0000000-0000-4000-8000-000000000001'),
  '§4.5 T1 접힘만 바꿔도 changed_at 은 바뀐다 (다른 기기가 변경을 받아야 한다)');
select ok((select t.updated_at = s.updated_at from public.tasks t, snap2 s where t.id = 'b0000000-0000-4000-8000-000000000001'),
  '§4.5 T1 접힘만 바꾸면 updated_at 그대로');

-- 접힘과 제목을 같이 바꾸면 updated_at 이 갱신된다
update public.tasks set is_collapsed = false, title = '또 고침' where id = 'b0000000-0000-4000-8000-000000000001';
select ok((select t.updated_at > s.updated_at from public.tasks t, snap2 s where t.id = 'b0000000-0000-4000-8000-000000000001'),
  '§4.5 T1 접힘과 다른 열을 같이 바꾸면 updated_at 이 갱신된다');

create temp table snap3 as
  select version, changed_at, updated_at from public.tasks where id = 'b0000000-0000-4000-8000-000000000001';

-- app.keep_updated_at = 'on' (RPC 가 켜는 트랜잭션 로컬 설정): updated_at 그대로, changed_at·version 은 올라간다
select set_config('app.keep_updated_at', 'on', true);
update public.tasks set title = '수정 시각 유지' where id = 'b0000000-0000-4000-8000-000000000001';
select ok((select t.updated_at = s.updated_at from public.tasks t, snap3 s where t.id = 'b0000000-0000-4000-8000-000000000001'),
  '§5.9.8 T1 app.keep_updated_at 이 켜지면 updated_at 그대로');
select ok((select t.changed_at > s.changed_at and t.version = s.version + 1
             from public.tasks t, snap3 s where t.id = 'b0000000-0000-4000-8000-000000000001'),
  '§5.9.8 T1 app.keep_updated_at 이어도 changed_at·version 은 올라간다');
select set_config('app.keep_updated_at', 'off', true);

-- 다른 테이블에도 같은 동작 (lists)
insert into public.lists (id, user_id, name) values ('b0000000-0000-4000-8000-0000000000a1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록');
update public.lists set name = '목록 고침' where id = 'b0000000-0000-4000-8000-0000000000a1';
select is((select version::text from public.lists where id = 'b0000000-0000-4000-8000-0000000000a1'),
  '2', '§7.1 T1 다른 테이블(lists)도 고칠 때 version 이 오른다');

-- plan_limits 처럼 id 가 없는 테이블에도 걸려 있다
create temp table snap4 as select version from public.plan_limits where plan = 'pro';
update public.plan_limits set max_lists = max_lists where plan = 'pro';
select is((select p.version - s.version from public.plan_limits p, snap4 s where p.plan = 'pro'), 1,
  '§7.1 T1 plan_limits 에도 걸려 있다 (고치면 version 이 1 오른다)');

-- 일반 로그인 사용자의 트랜잭션에는 서버 내부 설정이 켜져 있지 않다
select ok(coalesce(current_setting('app.skip_task_guard', true), '') <> 'on', '§4 T2 app.skip_task_guard 는 켜지지 않았다');
select ok(coalesce(current_setting('app.keep_updated_at', true), '') <> 'on', '§4 T1 app.keep_updated_at 은 앱 테이블 수정으로 켜지지 않는다');

select * from finish();
rollback;
