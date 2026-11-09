-- 스프린트 1 단계 4 — 서버 함수 R4~R10 (휴지통, 영구 삭제, 목록 지우기, 일괄 작업, 체크리스트).
-- 근거: docs/00-shared-backend.md §5.2 R4~R10, spec §5.2, §5.4, §5.5, §5.11.4~§5.11.8, §5.11.12, §7.5~§7.8.
-- 모두 security invoker. 여러 개를 받는 RPC(R4·R5·R6·R8)는 task_ids uuid[] 와 선택 인자 expected_versions jsonb(id → version).

-- ---------------------------------------------------------------------------
-- R4 trash_tasks — 휴지통으로 보내기 확정 (여러 개). 클라이언트가 되돌리기 안내가 닫힐 때만 부른다 (00 §8.5, 서버에는 대기 개념이 없다).
-- 삭제 표시를 켜고 정렬 값·완료 상태는 그대로 둔다 (spec §5.11.7 표). 하위 할 일을 자동 포함한다 (새로 정함 〔바뀔 수 있음: 하위 할 일도 휴지통으로 R4·R5〕).
-- 지우는 할 일 행만 고친다: 지우지 않는 부모 행은 읽지도 고치지도 않아 updated_at·version·changed_at 이 모두 그대로다
-- (spec §5.11.7 표 「부모 … 수정 시각을 바꾸지 않고」). 지운 할 일 자신의 updated_at 은 갱신한다
-- (00 §9 〔바뀔 수 있음: 삭제 때 수정 시각 갱신, 휴지통 정렬 §5.11.8 [미확인]〕). 반복 할 일은 제외 날짜를 비운다 (§5.9.8 모든 회차 삭제).
-- ---------------------------------------------------------------------------
create or replace function public.trash_tasks(
  p_task_ids uuid[],
  p_expected_versions jsonb default null
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  t public.tasks;
  v_trashed uuid[];
begin
  if p_task_ids is null then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task_ids'));
  end if;
  foreach v_id in array p_task_ids loop
    select * into t from public.tasks x where x.id = v_id for update;
    if not found then
      perform app_internal.fail('NOT_FOUND', jsonb_build_object('id', v_id));
    end if;
    if p_expected_versions is not null and p_expected_versions ? v_id::text
       and t.version <> (p_expected_versions ->> v_id::text)::integer then
      perform app_internal.fail('VERSION_CONFLICT', to_jsonb(t));
    end if;
  end loop;

  with recursive tree as (
    select x.id from public.tasks x where x.id = any (p_task_ids)
    union
    select c.id from public.tasks c join tree on c.parent_id = tree.id
  ), upd as (
    update public.tasks u
    set deleted_at = now(),
        ex_dates = case when coalesce(btrim(u.repeat_rule), '') <> '' then '{}' else u.ex_dates end
    where u.id in (select id from tree) and u.deleted_at is null
    returning u.id
  )
  select coalesce(array_agg(id order by id), '{}') into v_trashed from upd;

  return jsonb_build_object('trashed', to_jsonb(v_trashed));
end;
$$;

-- ---------------------------------------------------------------------------
-- R5 restore_tasks — 휴지통 복원. 원래 목록으로 복원하고 목록이 없으면 받은편지함으로 보낸다 (spec §5.11.8 [추정], §7.8 [미확인];
-- 00 §9 〔바뀔 수 있음: 원래 목록으로 복원, 목록이 없을 때〕). 정렬 값은 그대로. 휴지통에 남은 하위 할 일도 같이 복원한다
-- (R4 와 짝, 00 §9). 복원은 T5 대상이 아니다 (Q21 (6) 임시). 목록별로 묶어 돌려준다.
-- ---------------------------------------------------------------------------
create or replace function public.restore_tasks(
  p_task_ids uuid[],
  p_expected_versions jsonb default null
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  t public.tasks;
  v_inbox uuid;
  v_restored jsonb;
begin
  if p_task_ids is null then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task_ids'));
  end if;
  foreach v_id in array p_task_ids loop
    select * into t from public.tasks x where x.id = v_id for update;
    if not found then
      perform app_internal.fail('NOT_FOUND', jsonb_build_object('id', v_id));
    end if;
    if p_expected_versions is not null and p_expected_versions ? v_id::text
       and t.version <> (p_expected_versions ->> v_id::text)::integer then
      perform app_internal.fail('VERSION_CONFLICT', to_jsonb(t));
    end if;
  end loop;

  select l.id into v_inbox from public.lists l where l.is_inbox and l.user_id = auth.uid();

  with recursive tree as (
    select x.id from public.tasks x where x.id = any (p_task_ids)
    union
    select c.id from public.tasks c join tree on c.parent_id = tree.id
  ), cand as (
    select x.id, coalesce(l.id, v_inbox) as target,
           coalesce(array_position(p_task_ids, x.id), cardinality(p_task_ids) + 1) as pos
    from public.tasks x
    join tree on tree.id = x.id
    left join public.lists l on l.id = x.list_id
    where x.deleted_at is not null
  ), upd as (
    update public.tasks u set deleted_at = null, list_id = c.target
    from cand c where u.id = c.id
    returning u.id, u.list_id
  ), grouped as (
    select upd.list_id, array_agg(upd.id order by cand.pos, upd.id) as ids, min(cand.pos) as first_pos
    from upd join cand on cand.id = upd.id
    group by upd.list_id
  )
  select coalesce(jsonb_agg(jsonb_build_object('listId', g.list_id, 'listName', l.name, 'taskIds', to_jsonb(g.ids))
                            order by g.first_pos), '[]'::jsonb)
    into v_restored
  from grouped g left join public.lists l on l.id = g.list_id;

  return jsonb_build_object('restored', v_restored);
end;
$$;

-- ---------------------------------------------------------------------------
-- R6 purge_tasks — 영구 삭제 (골라서 / 비우기 / 빈 할 일 정리 / 안내 없는 삭제). spec §5.2, §5.11.7, §5.11.8, §7.6 삭제, §7.8.
-- 할 일과 딸린 체크리스트·첨부 행을 지우고 지운 첨부의 저장소 경로를 돌려준다 (클라이언트가 파일을 지운다). 비우기만 emptiedAt 을 준다.
-- 「골라서」에 휴지통에 없는 할 일이 섞이면 아무것도 지우지 않고 VALIDATION (Q21 (11) 임시). 빈 할 일 정리는 제목·본문이 모두 빌 때만 받는다.
-- 휴지통에 남은 하위 할 일의 부모를 지워도 하위의 parent_id 가 null 이 되는 연쇄 수정은 T2 에 막히지 않는다.
-- ---------------------------------------------------------------------------
create or replace function public.purge_tasks(
  p_task_ids uuid[] default null,
  p_empty_trash boolean default false,
  p_empty_task_only boolean default false,
  p_skip_trash boolean default false
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_modes integer := (case when coalesce(p_empty_trash, false) then 1 else 0 end)
                   + (case when coalesce(p_empty_task_only, false) then 1 else 0 end)
                   + (case when coalesce(p_skip_trash, false) then 1 else 0 end);
  v_target uuid[];
  v_paths text[];
  v_count integer;
begin
  if v_modes > 1 then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'one mode only'));
  end if;

  if coalesce(p_empty_trash, false) then
    select coalesce(array_agg(x.id), '{}') into v_target from public.tasks x where x.deleted_at is not null;
  else
    if p_task_ids is null or cardinality(p_task_ids) = 0 then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task_ids required'));
    end if;
    select coalesce(array_agg(x.id), '{}') into v_target from public.tasks x where x.id = any (p_task_ids);

    if coalesce(p_empty_task_only, false) then
      if exists (
        select 1 from public.tasks x
        where x.id = any (v_target) and (coalesce(btrim(x.title), '') <> '' or coalesce(btrim(x.content), '') <> '')
      ) then
        perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task is not empty'));
      end if;
    elsif not coalesce(p_skip_trash, false) then
      if exists (select 1 from public.tasks x where x.id = any (v_target) and x.deleted_at is null) then
        perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task is not in trash'));
      end if;
    end if;
  end if;

  select coalesce(array_agg(a.storage_path), '{}') into v_paths
  from public.attachments a where a.task_id = any (v_target) and a.storage_path is not null;

  delete from public.tasks d where d.id = any (v_target);
  get diagnostics v_count = row_count;

  return jsonb_build_object('purgedCount', v_count, 'storagePaths', to_jsonb(v_paths))
    || case when coalesce(p_empty_trash, false) then jsonb_build_object('emptiedAt', clock_timestamp()) else '{}'::jsonb end;
end;
$$;

-- ---------------------------------------------------------------------------
-- R7 delete_list — 목록 지우기. 안의 할 일 부모 연결 끊기 → 할 일을 휴지통으로 → 목록 지우기. 받은편지함은 막는다 (CANNOT_DELETE_INBOX).
-- 다른 목록으로 옮기지 않는다 (spec §5.11.12, §7.5). 전체가 app.skip_task_guard 아래에서 돈다 (보관 목록, 이미 휴지통 할 일이 든 일반 목록도 지워진다).
-- ---------------------------------------------------------------------------
create or replace function public.delete_list(
  p_list_id uuid,
  p_expected_version integer default null
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  l public.lists;
  v_prev text;
  v_trashed uuid[];
begin
  select * into l from public.lists x where x.id = p_list_id for update;
  if not found then
    perform app_internal.fail('NOT_FOUND');
  end if;
  if p_expected_version is not null and l.version <> p_expected_version then
    perform app_internal.fail('VERSION_CONFLICT', to_jsonb(l));
  end if;
  if l.is_inbox then
    perform app_internal.fail('CANNOT_DELETE_INBOX');
  end if;

  v_prev := coalesce(current_setting('app.skip_task_guard', true), 'off');
  perform set_config('app.skip_task_guard', 'on', true);

  update public.tasks set parent_id = null where list_id = p_list_id and parent_id is not null;
  with upd as (
    update public.tasks set deleted_at = now() where list_id = p_list_id and deleted_at is null returning id
  )
  select coalesce(array_agg(id order by id), '{}') into v_trashed from upd;
  delete from public.lists where id = p_list_id;

  perform set_config('app.skip_task_guard', v_prev, true);
  return jsonb_build_object('deletedListId', p_list_id, 'trashedTaskIds', to_jsonb(v_trashed));
end;
$$;

-- ---------------------------------------------------------------------------
-- R8 bulk_tasks — 일괄 작업. op: complete / reopen / delete / move(value = 목록 ID) / setTags(value = 태그 배열) / setPriority / setCompletedAt.
-- ID 마다 따로 처리한다 (한 ID 의 실패가 다른 ID 를 되돌리지 않는다). failed 의 모양 {id, code} 는 spec 예시가 [] 뿐이라 이 계약에서 정했다 (Q23).
-- 반복 할 일의 complete 는 repeat_results(id → repeat_result)를 R1 과 같이 쓴다.
-- ---------------------------------------------------------------------------
create or replace function public.bulk_tasks(
  p_task_ids uuid[],
  p_op text,
  p_value jsonb default null,
  p_repeat_results jsonb default null
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  t public.tasks;
  v_updated jsonb := '[]'::jsonb;
  v_failed jsonb := '[]'::jsonb;
  v_list uuid;
  v_tags text[];
  v_rr jsonb;
  v_code text;
begin
  if p_op is null or p_op not in ('complete', 'reopen', 'delete', 'move', 'setTags', 'setPriority', 'setCompletedAt') then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'op'));
  end if;
  if p_task_ids is null then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task_ids'));
  end if;

  begin
    if p_op in ('move', 'setTags', 'setPriority') and (p_value is null or p_value = 'null'::jsonb) then
      raise exception 'value required';
    end if;
    if p_op = 'move' then
      v_list := (p_value #>> '{}')::uuid;
    elsif p_op = 'setTags' then
      if jsonb_typeof(p_value) <> 'array' then
        raise exception 'tags array expected';
      end if;
      select coalesce(array_agg(e), '{}') into v_tags from jsonb_array_elements_text(p_value) e;
    elsif p_op = 'setPriority' then
      perform (p_value #>> '{}')::integer;
    elsif p_op = 'setCompletedAt' then
      perform (p_value #>> '{}')::timestamptz;
    end if;
  exception when others then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'value'));
  end;

  foreach v_id in array p_task_ids loop
    begin
      select * into t from public.tasks x where x.id = v_id;
      if not found then
        perform app_internal.fail('NOT_FOUND', jsonb_build_object('id', v_id));
      end if;

      v_rr := case when jsonb_typeof(p_repeat_results -> v_id::text) = 'object' then p_repeat_results -> v_id::text else null end;
      if p_op = 'complete' then
        perform public.set_task_status(v_id, null, 'completed', null, null, v_rr);
      elsif p_op = 'reopen' then
        perform public.set_task_status(v_id, null, 'open', null, null, null);
      elsif p_op = 'delete' then
        perform public.trash_tasks(array[v_id], null);
      elsif p_op = 'move' then
        update public.tasks set list_id = v_list where id = v_id;
      elsif p_op = 'setTags' then
        update public.tasks set tags = v_tags where id = v_id;
      elsif p_op = 'setPriority' then
        update public.tasks set priority = (p_value #>> '{}')::integer where id = v_id;
      else
        update public.tasks set completed_at = (p_value #>> '{}')::timestamptz where id = v_id;
      end if;
      v_updated := v_updated || to_jsonb(v_id);
    exception when others then
      get stacked diagnostics v_code = message_text;
      v_failed := v_failed || jsonb_build_object('id', v_id, 'code', v_code);
    end;
  end loop;

  return jsonb_build_object('updated', v_updated, 'failed', v_failed);
end;
$$;

-- ---------------------------------------------------------------------------
-- R9 set_checklist_item_checked — 체크리스트 항목 체크 바꾸기. spec §5.5, §5.11.5, §7.7.
-- 항목을 미완료로 되돌릴 때 부모의 항목이 모두 완료였으면 부모 할 일도 함께 미완료로 되돌린다(parentTask). 마지막 항목을 체크해
-- 클라이언트가 할 일 완료로 판정했으면(task_status, 반복이면 repeat_result) 그 완료도 함께 쓴다(task). 진행률은 받은 값으로 쓴다.
-- 부모 할 일 행을 고치지 않는 경우(진행률이 같을 때)에도 휴지통은 IN_TRASH, 닫힌 목록은 LIST_CLOSED 를 올리도록 부모를 직접 읽어 판정한다
-- (spec §7.1 「수정·체크」, §5.11.4). 항목은 바뀌지 않는다.
-- ---------------------------------------------------------------------------
create or replace function public.set_checklist_item_checked(
  p_item_id uuid,
  p_expected_version integer,
  p_is_checked boolean,
  p_progress integer default null,
  p_task_status text default null,
  p_repeat_result jsonb default null
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  i public.checklist_items;
  t public.tasks;
  v_closed boolean;
  v_all_before boolean;
  v_parent_changed boolean := false;
  v_result jsonb;
  v_task jsonb := null;
begin
  if p_is_checked is null then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'is_checked'));
  end if;
  select * into i from public.checklist_items x where x.id = p_item_id for update;
  if not found then
    perform app_internal.fail('NOT_FOUND');
  end if;
  if p_expected_version is not null and i.version <> p_expected_version then
    perform app_internal.fail('VERSION_CONFLICT', to_jsonb(i));
  end if;

  select * into t from public.tasks x where x.id = i.task_id for update;
  if not found then
    perform app_internal.fail('NOT_FOUND');
  end if;
  if t.deleted_at is not null then
    perform app_internal.fail('IN_TRASH');
  end if;
  select l.is_closed into v_closed from public.lists l where l.id = t.list_id;
  if coalesce(v_closed, false) then
    perform app_internal.fail('LIST_CLOSED');
  end if;

  v_all_before := exists (select 1 from public.checklist_items c where c.task_id = t.id and c.deleted_at is null)
    and not exists (select 1 from public.checklist_items c where c.task_id = t.id and c.deleted_at is null and not c.is_checked);

  update public.checklist_items
  set is_checked = p_is_checked, completed_at = case when p_is_checked then now() else null end
  where id = i.id;

  if not p_is_checked and v_all_before and t.status <> 'open' then
    update public.tasks set status = 'open', completed_at = null where id = t.id;
    v_parent_changed := true;
  end if;
  if p_progress is not null and t.progress is distinct from p_progress then
    update public.tasks set progress = p_progress where id = t.id;
    v_parent_changed := true;
  end if;

  if p_task_status is not null then
    if p_task_status not in ('completed', 'abandoned') then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task_status'));
    end if;
    v_task := (public.set_task_status(t.id, null, p_task_status, null, null, p_repeat_result)) -> 'task';
  end if;

  v_result := jsonb_build_object('item', app_internal.row_json('checklist_items', i.id));
  if v_task is not null then
    v_result := v_result || jsonb_build_object('task', v_task);
  elsif v_parent_changed then
    v_result := v_result || jsonb_build_object('parentTask', app_internal.row_json('tasks', t.id));
  end if;
  return v_result;
end;
$$;

-- ---------------------------------------------------------------------------
-- R10 switch_task_to_checklist — 체크리스트 모드로 바꾸기. 할 일 모드 변경과 항목 넣기를 같이 한다. spec §5.4, §7.6 수정.
-- 무료면 「항목 수 − 1 < 하위 항목 한도」(무료 19에서 항목 19개까지)를 검사하고 한도를 넘으면 바꾸지 않는다. Pro 는 이 검사를 하지 않는다
-- (그래도 T6 이 항목을 넣을 때 Pro 한도를 막는다 — Q21 (9) 임시). 첫 항목 ID 가 이미 있으면 저장된 결과를 돌려준다(멱등).
-- ---------------------------------------------------------------------------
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
  for v_item in select e from jsonb_array_elements(p_items) e loop
    v_id := app_internal.insert_row('checklist_items', v_item || jsonb_build_object('task_id', t.id));
    v_ids := v_ids || to_jsonb(v_id);
  end loop;

  return jsonb_build_object(
    'task', app_internal.row_json('tasks', t.id),
    'items', coalesce((select jsonb_agg(to_jsonb(c) order by c.sort_order, c.id)
                       from public.checklist_items c where c.task_id = t.id and c.deleted_at is null), '[]'::jsonb));
end;
$$;

do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as sig from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in ('trash_tasks', 'restore_tasks', 'purge_tasks', 'delete_list', 'bulk_tasks',
                        'set_checklist_item_checked', 'switch_task_to_checklist')
  loop
    execute format('revoke all on function %s from public, anon', r.sig);
    execute format('grant execute on function %s to authenticated', r.sig);
  end loop;
end;
$$;
