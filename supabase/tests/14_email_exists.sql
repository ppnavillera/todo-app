-- 스프린트 4A-1 1-ㄱ — R29 가입 여부 확인 public.email_exists (spec §6, 00 §5.2 R29, Q81).
-- Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(28);

create function pg_temp.err(p_sql text) returns text language plpgsql as $$
declare v_state text; v_msg text;
begin
  execute p_sql;
  return 'OK';
exception when others then
  get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text;
  return v_state || '|' || v_msg;
end $$;

-- ===========================================================================
-- 모양: 불리언 하나, 정의자 권한, search_path 고정, 읽기 전용(stable), strict 아님
-- ===========================================================================
select is(pg_get_function_result('public.email_exists(text)'::regprocedure), 'boolean',
  '00 §5.2 R29 email_exists 는 불리언 하나만 돌려준다');
select is((select p.prosecdef from pg_proc p where p.oid = 'public.email_exists(text)'::regprocedure), true,
  '00 §3 R29 는 security definer 다 (auth.users 를 읽는다)');
select is((select p.proconfig from pg_proc p where p.oid = 'public.email_exists(text)'::regprocedure), array['search_path=""'],
  '00 §3 R29 의 search_path 는 빈 값으로 고정돼 있다');
select is((select p.provolatile::text from pg_proc p where p.oid = 'public.email_exists(text)'::regprocedure), 's',
  '00 §5.2 R29 는 읽기 전용(stable)이다');
select is((select p.proisstrict from pg_proc p where p.oid = 'public.email_exists(text)'::regprocedure), false,
  '00 §5.2 R29 는 strict 가 아니다 (null 입력도 null 이 아니라 false)');

-- ===========================================================================
-- 실행 권한: 소유자를 뺀 실행 권한 보유자 집합이 정확히 {anon, authenticated}
-- ===========================================================================
select is(
  (select string_agg(case when a.grantee = 0 then 'PUBLIC' else a.grantee::regrole::text end, ',' order by
            case when a.grantee = 0 then 'PUBLIC' else a.grantee::regrole::text end)
     from pg_proc p, aclexplode(p.proacl) a
    where p.oid = 'public.email_exists(text)'::regprocedure and a.grantee <> p.proowner and a.privilege_type = 'EXECUTE'),
  'anon,authenticated',
  '00 §3 R29 실행 권한을 받은 역할(소유자 제외)은 정확히 anon 과 authenticated 둘이다');
select is(
  (select count(*)::int from pg_proc p, aclexplode(p.proacl) a
    where p.oid = 'public.email_exists(text)'::regprocedure and a.grantee <> p.proowner and a.is_grantable),
  0, '00 §3 R29 실행 권한에 grant option 이 없다');
select is(has_function_privilege('public', 'public.email_exists(text)', 'execute'), false,
  '00 §3 R29 는 public(PUBLIC)이 실행할 수 없다 (anon·authenticated 에만 준다)');
select is(has_function_privilege('anon', 'public.email_exists(text)', 'execute'), true,
  '00 §3 R29 는 로그인 전(anon)에 부를 수 있다');
select is(has_function_privilege('authenticated', 'public.email_exists(text)', 'execute'), true,
  '00 §3 R29 는 로그인한 사용자(authenticated)도 부를 수 있다');

-- ===========================================================================
-- 동작: 입력 정리(공백·대소문자), 정확히 같은 이메일만, 빈 값은 false, 계정 상태별 판정
-- ===========================================================================
insert into auth.users (id, email, created_at) values
  ('e1000000-0000-4000-8000-000000000001', 'exists.user@test.local', '2026-11-01 00:00:00+00');
-- 빈 이메일 행(false 로 나와야 하는 입력 '' 과 겹치게 만든다)
insert into auth.users (id, email, created_at) values
  ('e1000000-0000-4000-8000-000000000002', '', '2026-11-01 00:00:00+00');
-- 지운 계정, SSO 전용 행, 메일 확인 전 계정, 정지 계정
insert into auth.users (id, email, created_at, deleted_at) values
  ('e1000000-0000-4000-8000-000000000003', 'deleted.user@test.local', '2026-11-01 00:00:00+00', '2026-11-02 00:00:00+00');
insert into auth.users (id, email, created_at, is_sso_user) values
  ('e1000000-0000-4000-8000-000000000004', 'sso.user@test.local', '2026-11-01 00:00:00+00', true);
insert into auth.users (id, email, created_at, email_confirmed_at) values
  ('e1000000-0000-4000-8000-000000000005', 'unconfirmed.user@test.local', '2026-11-01 00:00:00+00', null);
insert into auth.users (id, email, created_at, banned_until) values
  ('e1000000-0000-4000-8000-000000000006', 'banned.user@test.local', '2026-11-01 00:00:00+00', '2099-01-01 00:00:00+00');

select set_config('request.jwt.claims', '{"role":"anon"}', true);
select set_config('role', 'anon', true);

select is(public.email_exists('exists.user@test.local'), true, '§6 R29 가입한 이메일은 true');
select is(public.email_exists('  Exists.User@Test.Local '), true, '§6 R29 앞뒤 공백을 지우고 소문자로 바꾼 값으로 찾는다 (대문자·공백)');
select is(public.email_exists(E'\texists.user@test.local\r\n'), true, '§6 R29 탭·줄바꿈도 앞뒤에서 지운다');
select is(public.email_exists('nobody@test.local'), false, '§6 R29 가입하지 않은 이메일은 false');
select is(public.email_exists('%'), false, '§6 R29 `%` 는 모든 이메일에 맞는 패턴이 아니라 글자 그대로라 false');
select is(public.email_exists('_xists.user@test.local'), false, '§6 R29 `_` 도 글자 그대로라 한 글자만 다른 이메일은 false');
select is(public.email_exists('exists.user'), false, '§6 R29 이메일의 앞부분만으로는 찾지 않는다 (부분 일치 없음)');
select is(public.email_exists('exists.user@test.loca'), false, '§6 R29 끝이 모자란 이메일은 false (정확히 같은 것만)');
select is(public.email_exists(null), false, '§6 R29 null 은 null 이 아니라 false');
select is(public.email_exists(''), false, '§6 R29 빈 문자열은 빈 이메일 행이 있어도 false');
select is(public.email_exists('   '), false, '§6 R29 공백만 있는 입력은 false');
select is(public.email_exists('deleted.user@test.local'), false, '00 §5.2 R29 지운 계정(deleted_at)은 false');
select is(public.email_exists('sso.user@test.local'), false, '00 §5.2 R29 SSO 전용 행(is_sso_user)은 false');
select is(public.email_exists('unconfirmed.user@test.local'), true, '00 §5.2 R29 메일 확인 전 계정은 true');
select is(public.email_exists('banned.user@test.local'), true, '00 §5.2 R29 정지된 계정은 true');
select is(pg_typeof(public.email_exists('nobody@test.local'))::text, 'boolean', '00 §5.2 R29 응답은 불리언 하나다 (그 밖의 정보를 담지 않는다)');
select is(left(pg_temp.err($$select count(*) from auth.users$$), 5), '42501',
  '00 §3 anon 은 auth.users 를 직접 읽을 수 없다 (존재 여부는 R29 로만 알 수 있다)');

reset role;
select set_config('request.jwt.claims',
  json_build_object('sub', 'e1000000-0000-4000-8000-000000000001', 'role', 'authenticated')::text, true);
select set_config('role', 'authenticated', true);
select is(public.email_exists('exists.user@test.local'), true, '00 §3 로그인한 사용자도 R29 로 가입 여부를 확인할 수 있다');
reset role;

select * from finish();
rollback;
