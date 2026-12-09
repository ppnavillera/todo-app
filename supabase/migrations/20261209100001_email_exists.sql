-- 스프린트 4A-1 1-ㄱ — 가입 여부 확인 R29 (public.email_exists).
-- 출처: spec §6 (이메일 화면 「다음」), 00 §5.2 R29, Q81 (새로 정함), 2026-12-09 사람 결정 ③.
-- 이메일 화면에서 가입 여부로 회원가입 화면과 비밀번호 화면을 가른다. 로그인 전(anon)에도 부를 수 있다.
-- 이 때문에 어떤 이메일이 가입돼 있는지 알아낼 수 있다(존재 노출). 횟수 제한은 따로 두지 않기로 했고 공개 배포 전에 다시 본다 (00 §6).
--
-- 규칙: 입력의 앞뒤 공백(스페이스·탭·줄바꿈)을 지우고 소문자로 바꾼 값과 정확히 같은 이메일만 본다.
-- null·빈 값·공백만은 늘 false. 부분 일치·목록 반환은 없고 불리언 하나만 돌려준다.
-- 지운 계정(deleted_at)과 SSO 전용 행(is_sso_user)은 false. 메일 확인 전·정지·초대만 된 계정은 true.
-- strict 를 쓰지 않는다(null 입력도 null 이 아니라 false 를 돌려준다).
create or replace function public.email_exists(p_email text) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from auth.users u
    where u.email = nullif(lower(btrim(p_email, E' \t\r\n')), '')
      and u.deleted_at is null
      and u.is_sso_user = false
  )
$$;

-- 실행 권한: anon·authenticated 둘뿐. 역할 이름은 revoke 줄에 함께 적는다.
revoke all on function public.email_exists(text) from public, anon, authenticated, service_role;
grant execute on function public.email_exists(text) to anon, authenticated;

-- 그 밖에 기본 권한 설정으로 따라붙은 소유자 아닌 역할이 있으면 거둔다 (역할 이름을 적지 않고 현재 권한 목록에서 읽는다).
do $$
declare
  r record;
begin
  for r in
    select distinct a.grantee
    from pg_proc p, aclexplode(p.proacl) a
    where p.oid = 'public.email_exists(text)'::regprocedure
      and a.grantee <> p.proowner
      and a.grantee <> 0
      and a.grantee::regrole::text not in ('anon', 'authenticated')
  loop
    execute format('revoke all on function public.email_exists(text) from %s', r.grantee::regrole);
  end loop;
end
$$;

comment on function public.email_exists(text) is 'R29 가입 여부 확인 (00 §5.2, spec §6): 불리언 하나, 로그인 전 호출 가능';
