-- 체크리스트로 바꾸기(R10)는 Pro 면 항목 수 검사를 건너뛴다.
-- spec §5.4 「Pro 사용자는 검사하지 않는다」 [확인], Q21 (9) 결정 2026-11-10.
-- 이미 반영한 20261109120002·…11 은 고치지 않고 새 파일로 두 함수만 바꾼다 (create or replace, 권한은 그대로).
--
-- 방식: R10 이 Pro 일 때만 트랜잭션 로컬 표지 app.r10_pro_items 를 켜고 항목을 넣는 동안만 유지한 뒤 끝나기 전에 원래 값으로 되돌린다.
-- T6 은 표지가 켜져 있고 넣는 사람이 Pro 일 때만 항목 수 검사를 건너뛴다 (표지만으로는 건너뛰지 않는다).
-- 그래서 R10 밖의 일반 넣기와, 같은 트랜잭션에서 R10 뒤에 하는 일반 넣기는 Pro 라도 plan_limits 의 항목 한도를 지킨다 (spec §4.1).
-- 무료는 R10 본체가 「항목 수 − 1 < 한도」를 검사하고 T6 도 그대로 돈다. 한도 값은 plan_limits 열에서 읽는다.

create or replace function app_internal.t6_checklist_limit() returns trigger
language plpgsql as $$
declare
  v_lim public.plan_limits;
  v_cur integer;
  v_add integer := case when new.deleted_at is null then 1 else 0 end;
  v_plan text;
begin
  if exists (select 1 from public.checklist_items c where c.id = new.id) then
    return new;
  end if;
  v_plan := app_internal.user_plan(new.user_id);
  if coalesce(current_setting('app.r10_pro_items', true), '') = 'on' and v_plan = 'pro' then
    return new;
  end if;
  v_lim := app_internal.limits_for(v_plan);
  select count(*)::integer into v_cur
  from public.checklist_items c where c.task_id = new.task_id and c.deleted_at is null;
  if v_cur + v_add > v_lim.max_checklist_items then
    perform app_internal.fail('LIMIT_EXCEEDED',
      jsonb_build_object('limit', v_lim.max_checklist_items, 'attempted', v_cur + v_add));
  end if;
  return new;
end;
$$;

create or replace function public.switch_task_to_checklist(
  p_task_id uuid,
  p_expected_version integer,
  p_items jsonb
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  t public.tasks;
  v_item jsonb;
  v_n integer;
  v_lim public.plan_limits;
  v_plan text;
  v_prev text;
  v_ids jsonb := '[]'::jsonb;
  v_id uuid;
  v_first uuid;
begin
  if p_items is null or jsonb_typeof(p_items) <> 'array' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'items array expected'));
  end if;
  v_n := jsonb_array_length(p_items);

  if v_n > 0 and (p_items -> 0 ->> 'id') is not null then
    v_first := (p_items -> 0 ->> 'id')::uuid;
    if exists (select 1 from public.checklist_items c where c.id = v_first) then
      return jsonb_build_object(
        'task', app_internal.row_json('tasks', p_task_id),
        'items', coalesce((select jsonb_agg(to_jsonb(c) order by c.sort_order, c.id)
                           from public.checklist_items c where c.task_id = p_task_id and c.deleted_at is null), '[]'::jsonb));
    end if;
  end if;

  t := app_internal.lock_task(p_task_id, p_expected_version);

  v_plan := app_internal.user_plan(auth.uid());
  if v_plan <> 'pro' then
    v_lim := app_internal.limits_for(v_plan);
    if v_n - 1 >= v_lim.max_checklist_items then
      perform app_internal.fail('LIMIT_EXCEEDED',
        jsonb_build_object('limit', v_lim.max_checklist_items, 'attempted', v_n));
    end if;
  end if;

  update public.tasks set kind = 'checklist' where id = t.id;

  v_prev := coalesce(current_setting('app.r10_pro_items', true), 'off');
  if v_plan = 'pro' then
    perform set_config('app.r10_pro_items', 'on', true);
  end if;
  for v_item in select e from jsonb_array_elements(p_items) e loop
    v_id := app_internal.insert_row('checklist_items', v_item || jsonb_build_object('task_id', t.id));
    v_ids := v_ids || to_jsonb(v_id);
  end loop;
  perform set_config('app.r10_pro_items', v_prev, true);

  return jsonb_build_object(
    'task', app_internal.row_json('tasks', t.id),
    'items', coalesce((select jsonb_agg(to_jsonb(c) order by c.sort_order, c.id)
                       from public.checklist_items c where c.task_id = t.id and c.deleted_at is null), '[]'::jsonb));
end;
$$;
