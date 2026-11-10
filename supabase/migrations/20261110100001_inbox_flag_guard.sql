-- 평가 F1 보완 (이미 반영한 20261109120002·…03 은 고치지 않고 새 파일로 고친다).
-- lists.is_inbox 를 일반 쓰기로 켜거나 끄면 T10(받은편지함 지우기 막기)과 T21(목록 수 한도)이 우회된다.
-- 받은편지함은 가입 때 만들고 지울 수 없다 (00 §8.4, T8·T10). 그래서 is_inbox 는 가입 트리거 T8 과 보충 함수만 바꿀 수 있다.
-- 방식: 보충 함수가 트랜잭션 로컬 설정 app.provisioning 을 켠 동안에만 is_inbox 를 켜거나 끌 수 있고, 일반 쓰기의 변경은 VALIDATION.
-- 명세에 「바꿀 수 없다」는 문장이 직접 없어 임시로 정했다 (open-questions Q27 (9)).

create or replace function app_internal.t10_inbox_flag() returns trigger
language plpgsql as $$
begin
  if coalesce(current_setting('app.provisioning', true), '') = 'on' then
    return new;
  end if;
  if tg_op = 'INSERT' then
    if new.is_inbox then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'is_inbox is set by sign-up only'));
    end if;
  elsif new.is_inbox is distinct from old.is_inbox then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'is_inbox cannot be changed'));
  end if;
  return new;
end;
$$;

create trigger t10_inbox_flag before insert or update on public.lists
  for each row execute function app_internal.t10_inbox_flag();

-- 보충 함수: 기존과 같고 받은편지함을 만드는 동안 app.provisioning 을 켠다 (끝나면 원래 값으로 되돌린다).
create or replace function public.provision_user_defaults(p_user uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_created timestamptz;
  v_prev text;
begin
  select u.created_at into v_created from auth.users u where u.id = p_user;
  if not found then
    return;
  end if;

  insert into public.profiles (user_id) values (p_user) on conflict (user_id) do nothing;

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
grant execute on function app_internal.t10_inbox_flag() to authenticated;
