-- 스프린트 4A-1 1-ㄴ — 가입 때 기본값 (T8, 00 §4).
-- 출처: spec §6·F1(표시 이름은 이메일 @ 앞부분), spec §5.11.12·§7.4 (새 계정은 전체·내일·다음 7일을 숨기기로) [확인: 원본 화면],
--       Q81·Q83 (3), 2026-12-09 사람 결정. 이미 반영한 20261109120001·…02·20261110100001 은 고치지 않고 새 파일로 두 함수만 바꾼다.
-- 이미 있는 계정의 행은 건드리지 않는다: 보충 함수의 insert 는 모두 on conflict do nothing 이고 이 파일은 데이터를 고치지 않는다.

-- T8 이 넣는 user_settings.data 기본값 — 기존 키에 smartListVisibility 를 더한다.
-- smartListVisibility: 전체(all)·내일(tomorrow)·다음 7일(week)을 hide. 오늘·예정·태그 키는 넣지 않는다(키 없음 = 보이기, spec §7.4).
-- 키 이름은 spec §5.11.2 의 특수 목록 문자열 ID(all·today·tomorrow·week).
create or replace function app_internal.policy_default_settings() returns jsonb
language sql immutable as $$
  select jsonb_build_object(
    'smartTimes', jsonb_build_object(
      'morning', '09:00', 'afternoon', '13:00', 'evening', '17:00', 'night', '20:00'),
    'focus', jsonb_build_object(
      'focusMinutes', 25, 'shortBreakMinutes', 5, 'longBreakMinutes', 15, 'longBreakEvery', 4,
      'autoStartBreak', false, 'autoStartNextFocus', false, 'maxAutoRounds', 4, 'dailyGoal', 4,
      'keepScreenOn', false),
    'smartListVisibility', jsonb_build_object('all', 'hide', 'tomorrow', 'hide', 'week', 'hide')
  )
$$;

comment on function app_internal.policy_default_settings() is 'T8 user_settings 기본값 spec §4.12·§5.14.4·§7.4 [확인], smartListVisibility 는 새 계정의 숨기기 [확인: 원본 화면]';

-- 가입·보충 함수: 20261110100001 과 같고, 새 profiles 행의 display_name 을 이메일의 @ 앞부분으로 채운다.
-- 이메일이 없거나 @ 앞이 비면 비워 둔다(null). 이미 있는 profiles 행은 on conflict do nothing 이라 바뀌지 않는다.
create or replace function public.provision_user_defaults(p_user uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_created timestamptz;
  v_email text;
  v_prev text;
begin
  select u.created_at, u.email into v_created, v_email from auth.users u where u.id = p_user;
  if not found then
    return;
  end if;

  insert into public.profiles (user_id, display_name)
  values (p_user, nullif(split_part(coalesce(v_email, ''), '@', 1), ''))
  on conflict (user_id) do nothing;

  insert into public.entitlements (user_id, plan, month_grid_trial_ends_at)
  values (p_user, 'free', coalesce(v_created, now()) + app_internal.policy_month_grid_trial())
  on conflict (user_id) do nothing;

  insert into public.user_settings (user_id, data)
  values (p_user, app_internal.policy_default_settings())
  on conflict (user_id) do nothing;

  v_prev := coalesce(current_setting('app.provisioning', true), 'off');
  perform set_config('app.provisioning', 'on', true);
  insert into public.lists (user_id, name, is_inbox)
  values (p_user, app_internal.policy_inbox_name(), true)
  on conflict do nothing;
  perform set_config('app.provisioning', v_prev, true);
end;
$$;

revoke execute on function public.provision_user_defaults(uuid) from public, anon, authenticated;
