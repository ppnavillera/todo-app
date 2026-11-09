-- R1 보완 (이미 반영한 20261109120010 은 고치지 않고 새 파일로 고친다).
-- 다음 발생일이 없는 결과(repeat_result.task 가 상태만 정함)일 때 원본 자체를 닫으면서 완료 시각도 넣는다 (spec §5.9.7 일반 경로 1·3번).
-- 나머지 동작은 그대로다.
create or replace function public.set_task_status(
  p_task_id uuid,
  p_expected_version integer,
  p_new_status text,
  p_completed_at timestamptz default null,
  p_completed_child_ids uuid[] default null,
  p_repeat_result jsonb default null,
  p_target_kind text default 'task'
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  t public.tasks;
  v_inst_id uuid;
  v_completed timestamptz;
  v_run jsonb;
  v_children uuid[];
  v_result jsonb;
begin
  if p_new_status is null or p_new_status not in ('open', 'completed', 'abandoned') then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'status'));
  end if;
  if p_target_kind is null or p_target_kind not in ('task', 'checklistItem') then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'target_kind'));
  end if;

  if p_target_kind = 'checklistItem' then
    if p_new_status = 'abandoned' then
      perform app_internal.fail('INVALID_STATUS_CHANGE');
    end if;
    return public.set_checklist_item_checked(p_task_id, p_expected_version, p_new_status = 'completed', null, null, null);
  end if;

  -- 멱등: 완료 사본 ID 가 이미 내 행이면 저장된 결과를 돌려준다 (version 검사보다 먼저)
  if p_repeat_result is not null and jsonb_typeof(p_repeat_result -> 'completedInstance') = 'object'
     and (p_repeat_result -> 'completedInstance' ->> 'id') is not null then
    v_inst_id := (p_repeat_result -> 'completedInstance' ->> 'id')::uuid;
    if exists (select 1 from public.tasks x where x.id = v_inst_id) then
      return jsonb_build_object(
        'task', app_internal.row_json('tasks', p_task_id),
        'completedInstance', app_internal.row_json('tasks', v_inst_id),
        'completedChildIds', coalesce((
          select jsonb_agg(c ->> 'id') from jsonb_array_elements(coalesce(p_repeat_result -> 'childCopies', '[]'::jsonb)) c), '[]'::jsonb));
    end if;
  end if;

  t := app_internal.lock_task(p_task_id, p_expected_version);
  v_completed := case when p_new_status = 'open' then null else coalesce(p_completed_at, now()) end;

  if p_repeat_result is null then
    update public.tasks set status = p_new_status, completed_at = v_completed where id = t.id;
    v_children := app_internal.close_children(p_completed_child_ids, p_new_status, v_completed);
    return jsonb_build_object(
      'task', app_internal.row_json('tasks', t.id),
      'completedChildIds', to_jsonb(v_children));
  end if;

  if coalesce(btrim(t.repeat_rule), '') = '' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'not a repeating task'));
  end if;

  v_run := app_internal.run_repeat_result(t.id, p_repeat_result, p_new_status, v_completed, false);

  if jsonb_array_length(v_run -> 'instances') = 0 then
    -- (다) 다음 발생일이 없는 결과: 원본 자체를 닫는다 (결과에 상태가 없으면 요청한 상태로)
    if not (coalesce(p_repeat_result -> 'task', '{}'::jsonb) ? 'status') then
      update public.tasks set status = p_new_status, completed_at = v_completed where id = t.id;
    else
      -- 결과가 상태만 정했으면 완료 시각은 요청한 값으로 채운다 (spec §5.9.7 1번: 원본에 완료 시각을 넣는다)
      update public.tasks set completed_at = v_completed
      where id = t.id and status <> 'open' and completed_at is null;
    end if;
    v_children := app_internal.close_children(p_completed_child_ids, p_new_status, v_completed);
    v_result := jsonb_build_object('task', app_internal.row_json('tasks', t.id), 'completedChildIds', to_jsonb(v_children));
  else
    v_result := jsonb_build_object(
      'task', app_internal.row_json('tasks', t.id),
      'completedInstance', app_internal.row_json('tasks', ((v_run -> 'instances') ->> 0)::uuid),
      'completedChildIds', v_run -> 'childCopyIds');
  end if;
  return v_result;
end;
$$;


do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as sig from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.proname = 'set_task_status'
  loop
    execute format('revoke all on function %s from public, anon', r.sig);
    execute format('grant execute on function %s to authenticated', r.sig);
  end loop;
end;
$$;
