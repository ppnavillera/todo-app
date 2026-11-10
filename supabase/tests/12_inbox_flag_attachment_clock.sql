-- 스프린트 1 평가 수정 — F1 받은편지함 표시(is_inbox) 변경 막기(ITEM-020, 522), F2 하루 업로드를 서버 시각으로 세기(ITEM-016).
-- Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(21);

insert into auth.users (id, email) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-fix@test.local');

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

select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

-- ===========================================================================
-- F1 — is_inbox 는 가입 트리거 T8 과 보충 함수만 바꾼다 (00 §8.4, T10, T21)
-- ===========================================================================
select ok(pg_temp.err($$update public.lists set is_inbox = false where is_inbox$$) like 'PT400|VALIDATION|%',
  '§7.5 T10 받은편지함의 is_inbox 를 끄는 일반 수정은 VALIDATION');
select is((select count(*)::int from public.lists where is_inbox), 1, '§7.5 T10 그 뒤에도 받은편지함의 is_inbox 는 켜져 있다');
select ok(pg_temp.err($$insert into public.lists (name, is_inbox) values ('가짜 받은편지함', true)$$) like 'PT400|VALIDATION|%',
  '§4.1 T21 is_inbox = true 로 목록을 넣는 일반 쓰기는 VALIDATION');
insert into public.lists (id, name) values ('f6000000-0000-4000-8000-0000000000a1', '일반 목록');
select ok(pg_temp.err($$update public.lists set is_inbox = true where id = 'f6000000-0000-4000-8000-0000000000a1'$$) like 'PT400|VALIDATION|%',
  '§4.1 T21 일반 목록의 is_inbox 를 켜는 일반 수정은 VALIDATION');
select is(pg_temp.err($$update public.lists set name = '받은편지함 이름 변경' where is_inbox$$), 'OK',
  '§7.5 T10 is_inbox 를 그대로 두는 받은편지함 수정(이름 변경)은 통과');
select is(pg_temp.err($$delete from public.lists where is_inbox$$), 'PT409|CANNOT_DELETE_INBOX|{}', '§7.5 T10 받은편지함 지우기는 여전히 CANNOT_DELETE_INBOX');

-- 평가자 재현 (나): 일반 목록 9개인 무료 계정이 is_inbox 를 껐다 켜서 한도를 넘으려는 시도
insert into public.lists (name) select '일반' || g from generate_series(2, 9) g;
select is((select count(*)::int from public.lists where not is_inbox and not is_closed), 9, '§4.1 T21 일반 목록 9개');
select ok(pg_temp.err($$insert into public.lists (name) values ('열 번째')$$) like 'PT422|LIMIT_EXCEEDED|%', '§4.1 T21 10번째 목록은 LIMIT_EXCEEDED');
select ok(pg_temp.err($$update public.lists set is_inbox = false where is_inbox$$) like 'PT400|VALIDATION|%', '§4.1 T21 우회 1단계(받은편지함 표시 끄기)가 막힌다');
select ok(pg_temp.err($$insert into public.lists (name, is_inbox) values ('우회', true)$$) like 'PT400|VALIDATION|%', '§4.1 T21 우회 2단계(is_inbox 로 넣기)가 막힌다');
select is((select count(*)::int from public.lists where not is_inbox and not is_closed), 9, '§4.1 T21 시도 뒤에도 보관하지 않은 일반 목록은 9개 그대로');
reset role;

-- 보충 함수는 여전히 받은편지함을 만들 수 있다 (app.provisioning 을 켜고 끝나면 되돌린다)
insert into auth.users (id, email) values ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'b-fix@test.local');
alter table public.lists disable trigger t10_inbox_guard;
delete from public.lists where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
alter table public.lists enable trigger t10_inbox_guard;
select public.provision_user_defaults('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
select is((select count(*)::int from public.lists where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' and is_inbox), 1,
  'Q19 T8 보충 함수가 받은편지함(is_inbox)을 다시 만든다');
select ok(coalesce(current_setting('app.provisioning', true), '') <> 'on', 'Q27 보충 함수가 끝나면 app.provisioning 은 꺼져 있다');
select is((select count(*)::int from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), 1, '00 §8.4 가입 트리거가 만든 받은편지함은 계정당 하나');

-- ===========================================================================
-- F2 — 하루 업로드는 서버가 정한 시각으로 센다 (Q21 (2): 서버 시각 기준 지난 24시간)
-- ===========================================================================
insert into public.tasks (id, user_id, list_id, title) values
  ('f6000000-0000-4000-8000-0000000000b1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), '첨부 할 일');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select is(pg_temp.err($$insert into public.attachments (id, task_id, file_name, created_at) values ('f6000000-0000-4000-8000-0000000000c1', 'f6000000-0000-4000-8000-0000000000b1', 'o0', now() - interval '48 hours')$$), 'OK',
  '§7.7 T6 무료 하루 업로드 첫 번째는 통과');
select ok((select created_at > now() - interval '1 minute' from public.attachments where id = 'f6000000-0000-4000-8000-0000000000c1'),
  'Q21 (2) T6 클라이언트가 보낸 created_at(48시간 전)은 무시되고 서버 시각이 쓰인다');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name, created_at) values ('f6000000-0000-4000-8000-0000000000b1', 'o1', now() - interval '48 hours')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 1, "attempted": 2}', '§7.7 T6 created_at 을 48시간 전으로 보내도 2번째 업로드는 LIMIT_EXCEEDED (limit 1, attempted 2)');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name, created_at) values ('f6000000-0000-4000-8000-0000000000b1', 'o2', now() - interval '48 hours')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 1, "attempted": 2}', '§7.7 T6 3번째도 같다');
update public.attachments set created_at = now() - interval '72 hours' where id = 'f6000000-0000-4000-8000-0000000000c1';
select ok((select created_at > now() - interval '1 minute' from public.attachments where id = 'f6000000-0000-4000-8000-0000000000c1'),
  'Q21 (2) T6 첨부의 created_at 은 고칠 수 없다 (고쳐도 원래 서버 시각 그대로)');
select is(pg_temp.err($$insert into public.attachments (task_id, file_name) values ('f6000000-0000-4000-8000-0000000000b1', 'o3')$$),
  'PT422|LIMIT_EXCEEDED|{"limit": 1, "attempted": 2}', '§7.7 T6 created_at 을 과거로 고쳐 보내도 하루 업로드 한도는 그대로');
select is((select count(*)::int from public.attachments), 1, '§7.7 T6 같은 날 첨부는 1개뿐');
reset role;

select * from finish();
rollback;
