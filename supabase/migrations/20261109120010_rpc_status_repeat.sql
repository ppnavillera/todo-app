-- 스프린트 1 단계 4 — 서버 함수 도우미와 R1~R3 (상태 바꾸기, 지난 회차 정리, 반복 범위 처리).
-- 근거: docs/00-shared-backend.md §5.1 공통 약속, §5.2 R1~R3, spec §5.9.7, §5.9.8, §7.1, §7.6.
-- 공통 약속(ITEM-021): 모두 security invoker (RLS 그대로), 기대 version 이 다르면 VERSION_CONFLICT + 현재 행,
-- 새 행 ID 가 이미 있으면(내 행이면) version 검사보다 먼저 저장된 결과를 오류 없이 돌려준다(멱등), 남의 ID 는 NOT_FOUND.
-- 함수 이름·인자는 이 계약에서 정했다 (00 §0: 실제 이름은 구현 때 정한다). 반환은 jsonb, 최상위 키는 spec §7 의 camelCase,
-- 안의 행은 테이블 행 그대로(snake_case). 서버는 반복 발생일을 계산하지 않는다 (00 §1, §5.1) — 클라이언트가 계산한 결과를 저장만 한다.

-- ---------------------------------------------------------------------------
-- 도우미 (스키마 app_internal, 호출한 사용자 권한)
-- ---------------------------------------------------------------------------

create or replace function app_internal.row_json(p_tbl text, p_id uuid) returns jsonb
language plpgsql as $$
declare
  v_row jsonb;
begin
  execute format('select to_jsonb(t) from public.%I t where t.id = $1', p_tbl) into v_row using p_id;
  return v_row;
end;
$$;

-- 할 일 한 행을 잠그고 가져온다. 남의 ID·없는 ID 는 NOT_FOUND, 기대 version 이 다르면 VERSION_CONFLICT + 현재 행.
create or replace function app_internal.lock_task(p_id uuid, p_expected integer) returns public.tasks
language plpgsql as $$
declare
  t public.tasks;
begin
  select * into t from public.tasks x where x.id = p_id for update;
  if not found then
    perform app_internal.fail('NOT_FOUND');
  end if;
  if p_expected is not null and t.version <> p_expected then
    perform app_internal.fail('VERSION_CONFLICT', to_jsonb(t));
  end if;
  return t;
end;
$$;

-- JSON 열 이름 검사: 테이블에 있는 (계산 열이 아닌) 열이어야 한다. 시스템 열은 p_forbidden 으로 막는다.
create or replace function app_internal.check_json_columns(p_tbl text, p_json jsonb, p_forbidden text[]) returns void
language plpgsql stable as $$
declare
  k text;
begin
  if p_json is null or jsonb_typeof(p_json) <> 'object' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'object expected'));
  end if;
  for k in select jsonb_object_keys(p_json) loop
    if k = any (p_forbidden) then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'column not allowed', 'column', k));
    end if;
    if not exists (
      select 1 from pg_attribute a
      where a.attrelid = to_regclass('public.' || quote_ident(p_tbl)) and a.attname = k
        and a.attnum > 0 and not a.attisdropped and a.attgenerated = ''
    ) then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'unknown column', 'column', k));
    end if;
  end loop;
end;
$$;

-- 바뀔 열만 담은 JSON 으로 한 행을 고친다. id·user_id·version 과 시간 열(created_at·updated_at·changed_at) 변경은 VALIDATION.
create or replace function app_internal.apply_patch(p_tbl text, p_id uuid, p_patch jsonb) returns void
language plpgsql as $$
declare
  v_cols text;
  v_vals text;
  n integer;
begin
  if p_patch is null or p_patch = '{}'::jsonb then
    return;
  end if;
  perform app_internal.check_json_columns(p_tbl, p_patch,
    array['id', 'user_id', 'version', 'created_at', 'updated_at', 'changed_at']);
  select string_agg(quote_ident(k), ', '), string_agg('r.' || quote_ident(k), ', ')
    into v_cols, v_vals from jsonb_object_keys(p_patch) k;
  execute format(
    'update public.%1$I t set (%2$s) = (select %3$s from jsonb_populate_record(null::public.%1$I, $1) r) where t.id = $2',
    p_tbl, v_cols, v_vals) using p_patch, p_id;
  get diagnostics n = row_count;
  if n = 0 then
    perform app_internal.fail('NOT_FOUND', jsonb_build_object('id', p_id));
  end if;
end;
$$;

-- 새 행 하나를 넣는다 (JSON 에 있는 열만 넣고 나머지는 기본값). user_id·version·changed_at 은 보낼 수 없다.
create or replace function app_internal.insert_row(p_tbl text, p_row jsonb) returns uuid
language plpgsql as $$
declare
  v_cols text;
  v_vals text;
  v_id uuid;
begin
  perform app_internal.check_json_columns(p_tbl, p_row, array['user_id', 'version', 'changed_at']);
  select string_agg(quote_ident(k), ', '), string_agg('r.' || quote_ident(k), ', ')
    into v_cols, v_vals from jsonb_object_keys(p_row) k;
  execute format(
    'insert into public.%1$I (%2$s) select %3$s from jsonb_populate_record(null::public.%1$I, $1) r returning id',
    p_tbl, v_cols, v_vals) into v_id using p_row;
  return v_id;
end;
$$;

-- 완료 사본 행 만들기: 원본을 복제한 값 위에 반복 완료 사본의 기본값(spec §5.9.7 4번 「반복 규칙 없음」, §5.9.7 이 회차만 「반복 기준 "2"(preset),
-- 제외 날짜 비움」, 상태·완료 시각, repeat_origin_id = 원본 [새로 정함 00 §9])을 얹고 클라이언트가 보낸 값이 마지막에 이긴다.
-- 00 §9 〔바뀔 수 있음: 완료 사본이 원본을 가리키는지 §7.6〕 → repeat_origin_id 는 여기 한 곳.
create or replace function app_internal.make_instance(p_orig public.tasks, p_inst jsonb, p_status text, p_completed_at timestamptz)
returns jsonb
language plpgsql stable as $$
declare
  v_row jsonb;
begin
  if p_inst is null or jsonb_typeof(p_inst) <> 'object' or (p_inst ->> 'id') is null then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'completed instance id required'));
  end if;
  v_row := (to_jsonb(p_orig) - 'id' - 'user_id' - 'version' - 'created_at' - 'updated_at' - 'changed_at')
    || jsonb_build_object(
         'status', p_status,
         'completed_at', p_completed_at,
         'repeat_origin_id', p_orig.id,
         'repeat_rule', null,
         'repeat_basis', 'preset',
         'ex_dates', '[]'::jsonb,
         'next_occurrence_at', null,
         'deleted_at', null)
    || p_inst;
  return v_row;
end;
$$;

-- 클라이언트가 계산한 반복 결과를 한 번에 쓴다 (형식 검사만, 계산 없음).
--   task            원본에서 바뀔 열만 (p_keep_updated 면 updated_at 은 그대로: R3 future, spec §5.9.8 「수정 시각을 바꾸지 않고」)
--   completedInstance / completedInstances   완료 사본 (새 행 ID 는 클라이언트가 만든다)
--   childCopies     하위 할 일 완료 사본(새 행 전체)   childUpdates  [{"id", 바뀔 열…}] 원본 하위 할 일 되돌림
--   checklistItems  [{"id", 바뀔 열…}] 날짜를 옮기고 체크를 푼 항목   derivedTask  R3 의 새 시리즈/복제본(새 행 전체)
-- 돌려주는 값: 새로 넣은 ID 들 {instances, childCopyIds, derivedId}
create or replace function app_internal.run_repeat_result(
  p_task_id uuid, p_res jsonb, p_status text, p_completed_at timestamptz, p_keep_updated boolean
) returns jsonb
language plpgsql as $$
declare
  t public.tasks;
  v_item jsonb;
  v_inst jsonb;
  v_prev text;
  v_instances jsonb := '[]'::jsonb;
  v_children jsonb := '[]'::jsonb;
  v_derived uuid;
  v_id uuid;
begin
  if p_res is null or jsonb_typeof(p_res) <> 'object' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'repeat_result object expected'));
  end if;
  select * into t from public.tasks x where x.id = p_task_id;

  if p_res ? 'task' and jsonb_typeof(p_res -> 'task') = 'object' then
    v_prev := coalesce(current_setting('app.keep_updated_at', true), 'off');
    if p_keep_updated then
      perform set_config('app.keep_updated_at', 'on', true);
    end if;
    perform app_internal.apply_patch('tasks', t.id, p_res -> 'task');
    perform set_config('app.keep_updated_at', v_prev, true);
  end if;

  if jsonb_typeof(p_res -> 'completedInstance') = 'object' then
    v_inst := app_internal.make_instance(t, p_res -> 'completedInstance', p_status, coalesce(p_completed_at, now()));
    v_id := app_internal.insert_row('tasks', v_inst);
    v_instances := v_instances || to_jsonb(v_id);
  end if;
  if jsonb_typeof(p_res -> 'completedInstances') = 'array' then
    for v_item in select e from jsonb_array_elements(p_res -> 'completedInstances') e loop
      v_inst := app_internal.make_instance(t, v_item, p_status, coalesce(p_completed_at, now()));
      v_id := app_internal.insert_row('tasks', v_inst);
      v_instances := v_instances || to_jsonb(v_id);
    end loop;
  end if;

  if jsonb_typeof(p_res -> 'childCopies') = 'array' then
    for v_item in select e from jsonb_array_elements(p_res -> 'childCopies') e loop
      v_id := app_internal.insert_row('tasks', v_item);
      v_children := v_children || to_jsonb(v_id);
    end loop;
  end if;
  if jsonb_typeof(p_res -> 'childUpdates') = 'array' then
    for v_item in select e from jsonb_array_elements(p_res -> 'childUpdates') e loop
      perform app_internal.apply_patch('tasks', (v_item ->> 'id')::uuid, v_item - 'id');
    end loop;
  end if;
  if jsonb_typeof(p_res -> 'checklistItems') = 'array' then
    for v_item in select e from jsonb_array_elements(p_res -> 'checklistItems') e loop
      perform app_internal.apply_patch('checklist_items', (v_item ->> 'id')::uuid, v_item - 'id');
    end loop;
  end if;

  if jsonb_typeof(p_res -> 'derivedTask') = 'object' then
    v_derived := app_internal.insert_row('tasks', p_res -> 'derivedTask');
  end if;

  return jsonb_build_object('instances', v_instances, 'childCopyIds', v_children, 'derivedId', v_derived);
end;
$$;

-- 하위 할 일 ID 목록에서 미완료인 것을 p_status 로 닫는다 (spec §5.5 [추정]: 부모 완료 때 하위 할 일도 함께 완료,
-- 00 §9 〔바뀔 수 있음: 부모 완료 때 하위 할 일 §5.5〕). 닫은 ID 를 돌려준다.
create or replace function app_internal.close_children(p_ids uuid[], p_status text, p_completed_at timestamptz)
returns uuid[]
language plpgsql as $$
declare
  v_ids uuid[];
begin
  if p_ids is null or cardinality(p_ids) = 0 or p_status = 'open' then
    return '{}';
  end if;
  with upd as (
    update public.tasks c set status = p_status, completed_at = p_completed_at
    where c.id = any (p_ids) and c.status = 'open' and c.deleted_at is null
    returning c.id
  )
  select coalesce(array_agg(id order by id), '{}') into v_ids from upd;
  return v_ids;
end;
$$;

grant execute on all functions in schema app_internal to authenticated;
revoke execute on function app_internal.t8_after_user_insert() from public, anon, authenticated;
revoke execute on function app_internal.t9_record_deletion() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- R1 set_task_status — 할 일 상태 바꾸기 (완료·포기·되돌리기, 반복 포함). spec §5.9.7, §5.11.4, §7.6 상태 바꾸기.
-- 반복이 아니면 상태를 바꾸고 클라이언트가 넘긴 하위 할 일도 함께 닫는다. repeat_result 가 있으면 대상이 반복 할 일이어야 하고
-- (아니면 VALIDATION) 그 결과를 그대로 쓴다: (가) 일반 경로(원본 이동 + 완료 사본 + 하위 사본·되돌림 + 체크리스트),
-- (나) 이 회차만(원본 날짜 그대로 + ex_dates 추가 + 완료 사본 1행 — 서버는 두 경로를 구분하지 않고 받은 대로 저장),
-- (다) 다음 발생일 없음(repeat_result.task.status 로 한 번에 닫기, 사본 없음). 포기도 같은 경로 (사본 상태만 abandoned).
-- 휴지통·닫힌 목록 할 일은 IN_TRASH/LIST_CLOSED (T2 가 UPDATE 에서 판정). 체크리스트 항목(target_kind)에 abandoned 는 INVALID_STATUS_CHANGE.
-- ---------------------------------------------------------------------------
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

-- ---------------------------------------------------------------------------
-- R2 catch_up_task_repeat — 지난 회차 정리 (모두 완료 / 모두 건너뛰기). spec §5.1, §7.6.
-- 클라이언트가 N+1번 처리한 결과(완료 사본들 또는 건너뛴 결과, 옮긴 원본)를 한 번에 쓴다.
-- 「모두 건너뛰기」는 COUNT 를 유지한 결과가 온다 [추정 §5.9.3] — 클라이언트 결과 그대로 저장. 00 §9 〔바뀔 수 있음: N+1 의 뜻〕.
-- ---------------------------------------------------------------------------
create or replace function public.catch_up_task_repeat(
  p_task_id uuid,
  p_expected_version integer,
  p_action text,
  p_occurrence_date date default null,
  p_processed_count integer default null,
  p_repeat_result jsonb default null
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  t public.tasks;
  v_first uuid;
  v_run jsonb;
begin
  if p_action is null or p_action not in ('completeAll', 'skipAll') then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'action'));
  end if;
  if p_repeat_result is null or jsonb_typeof(p_repeat_result) <> 'object' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'repeat_result required'));
  end if;

  if jsonb_typeof(p_repeat_result -> 'completedInstances') = 'array'
     and jsonb_array_length(p_repeat_result -> 'completedInstances') > 0
     and (p_repeat_result -> 'completedInstances' -> 0 ->> 'id') is not null then
    v_first := (p_repeat_result -> 'completedInstances' -> 0 ->> 'id')::uuid;
    if exists (select 1 from public.tasks x where x.id = v_first) then
      return jsonb_build_object(
        'task', app_internal.row_json('tasks', p_task_id),
        'processedCount', coalesce(p_processed_count, jsonb_array_length(p_repeat_result -> 'completedInstances')));
    end if;
  end if;

  t := app_internal.lock_task(p_task_id, p_expected_version);
  if coalesce(btrim(t.repeat_rule), '') = '' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'not a repeating task'));
  end if;

  v_run := app_internal.run_repeat_result(t.id, p_repeat_result, 'completed', null, false);
  return jsonb_build_object(
    'task', app_internal.row_json('tasks', t.id),
    'processedCount', coalesce(p_processed_count, jsonb_array_length(v_run -> 'instances')));
end;
$$;

-- ---------------------------------------------------------------------------
-- R3 apply_repeat_scope — 반복 할 일 범위 처리 (spec §5.9.8, §7.6 수정 scope·삭제).
--   future 날짜 변경 = 새 시리즈 넣기(derivedTask) + 원래 시리즈 규칙 바꾸기 (원래 updated_at 은 그대로),
--   this 날짜 변경 = 복제본 넣기 + 원본 「이 회차 빼기」, all 날짜 변경 = 원본 이동·제외 날짜 비우기,
--   this 삭제 = 원본 「이 회차 빼기」만 (되돌리기 안내를 기다리지 않고 바로).
-- scope 가 this/future/all 밖이면 VALIDATION (spec §7.6). 서버는 5.9.8 표를 다시 판정하지 않고 받은 결과를 쓴다.
-- 00 §9 〔바뀔 수 있음: 시리즈 나누기 UNTIL 전날 §5.9.8 [추정] — 클라이언트 계산〕.
-- ---------------------------------------------------------------------------
create or replace function public.apply_repeat_scope(
  p_task_id uuid,
  p_expected_version integer,
  p_scope text,
  p_op text,
  p_repeat_result jsonb default null
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  t public.tasks;
  v_derived_id uuid;
  v_run jsonb;
begin
  if p_scope is null or p_scope not in ('this', 'future', 'all') then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'scope'));
  end if;
  if p_op is null or p_op not in ('date_change', 'delete') then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'op'));
  end if;
  if p_repeat_result is null or jsonb_typeof(p_repeat_result) <> 'object' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'repeat_result required'));
  end if;

  if jsonb_typeof(p_repeat_result -> 'derivedTask') = 'object' and (p_repeat_result -> 'derivedTask' ->> 'id') is not null then
    v_derived_id := (p_repeat_result -> 'derivedTask' ->> 'id')::uuid;
    if exists (select 1 from public.tasks x where x.id = v_derived_id) then
      return jsonb_build_object(
        'task', app_internal.row_json('tasks', p_task_id),
        'derivedTask', app_internal.row_json('tasks', v_derived_id));
    end if;
  end if;

  t := app_internal.lock_task(p_task_id, p_expected_version);
  if coalesce(btrim(t.repeat_rule), '') = '' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'not a repeating task'));
  end if;

  v_run := app_internal.run_repeat_result(t.id, p_repeat_result, 'open', null, p_scope = 'future');
  return jsonb_build_object('task', app_internal.row_json('tasks', t.id))
    || case when (v_run ->> 'derivedId') is null then '{}'::jsonb
            else jsonb_build_object('derivedTask', app_internal.row_json('tasks', (v_run ->> 'derivedId')::uuid)) end;
end;
$$;

do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as sig from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in ('set_task_status', 'catch_up_task_repeat', 'apply_repeat_scope')
  loop
    execute format('revoke all on function %s from public, anon', r.sig);
    execute format('grant execute on function %s to authenticated', r.sig);
  end loop;
end;
$$;
