-- 스프린트 1 단계 4 — 서버 함수 R11~R15 (집중 기록, 태그, 고정, 부모 후보 검색, 요금제 바꾸기).
-- 근거: docs/00-shared-backend.md §5.2 R11~R15, spec §4.4, §4.11, §5.14.6, §5.14.7, §7.5, §7.10, §1, §4.1, §7.4.
-- R15 만 security definer (고정 search_path, auth.uid() 의 entitlements 행 하나만 바꾼다). 나머지는 security invoker.

-- 부모 후보 검색 개수: 명세 예시 limit=20 (spec §7.6 GET /tasks/search), 상한은 명세에 없다 [미확인] 〔바뀔 수 있음〕. 서버 정책 상수 한곳.
create or replace function app_internal.policy_search_default_limit() returns integer
language sql immutable as $$ select 20 $$;
create or replace function app_internal.policy_search_max_limit() returns integer
language sql immutable as $$ select 100 $$;

-- ---------------------------------------------------------------------------
-- R11 save_focus_record — 집중 기록 저장. spec §5.14.6 (뽀모도로), §5.14.7 (스톱워치), §7.10.
--  - 5분 관문: 뽀모도로는 일시정지를 뺀 집중 구간 길이의 합(조정 값이 있으면 구간 합 대신 조정 값), 스톱워치는 구간 합(12시간 상한).
--    판정 값이 5분 미만이면 저장하지 않고 FOCUS_TOO_SHORT. 정확히 5분은 통과.
--  - 관문 통과 뒤 discarded 이거나 기록 길이(종료 − 시작 − 일시정지)가 5분 미만이면 무효(pomo_state 0, state −1)로 저장한다.
--    스톱워치는 늘 state 0, pomo_state 없음.
--  - 연결 할 일은 구간을 뒤에서부터 보며 처음 나오는 할 일. 같은 ID 가 이미 있으면 시작·종료·일시정지·조정만 덮어쓰고 구간은 지우고 다시 넣는다
--    (note·type 은 그대로). 무효여도 구간과 오늘 합계는 반영한다.
--  - todayTotalMs: 저장한 기록의 end_at 이 tz(IANA 이름, 없으면 UTC)로 속하는 날짜에 끝난 내 기록(삭제 표시 없음, 유효·무효 모두)의 duration_ms 합
--    (Q25 임시 처리 [미확인]: 서버는 사용자 시간대를 모른다).
--  - 집중 기록 직접 추가·수정 기간(최근 30일, 00 §9 / spec §5.14.8 [미확인])은 이번에 검사하지 않는다 — Q26: 타이머 저장과 직접 추가를 구분하는
--    방법이 명세에 없다. 스프린트 8 계약에서 정한다.
-- 구간 JSON 은 {start_at, end_at, task_id} (spec §7.10 의 startAt/endAt/taskId 도 받는다).
-- ---------------------------------------------------------------------------
create or replace function public.save_focus_record(
  p_id uuid,
  p_type text,
  p_start_at timestamptz,
  p_end_at timestamptz,
  p_paused_ms bigint default 0,
  p_adjust_ms bigint default null,
  p_note text default null,
  p_segments jsonb default '[]'::jsonb,
  p_discarded boolean default false,
  p_tz text default null
) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_tz text := coalesce(nullif(btrim(p_tz), ''), 'UTC');
  v_sum bigint := 0;
  v_gate bigint;
  v_len bigint;
  v_valid boolean;
  v_task uuid;
  v_seg jsonb;
  v_s timestamptz;
  v_e timestamptz;
  v_t uuid;
  v_rec public.focus_records;
  v_existing public.focus_records;
  v_paused bigint := coalesce(p_paused_ms, 0);
  v_today bigint;
begin
  if p_id is null or p_type is null or p_type not in ('pomodoro', 'stopwatch') or p_start_at is null or p_end_at is null then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'id, type, start_at, end_at'));
  end if;
  if p_segments is null or jsonb_typeof(p_segments) <> 'array' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'segments array expected'));
  end if;
  if p_type = 'stopwatch' and p_end_at < p_start_at then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'end_at before start_at'));
  end if;
  begin
    perform now() at time zone v_tz;
  exception when others then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'tz', 'value', v_tz));
  end;

  -- 구간 합과 연결 할 일 (뒤에서부터 처음 나오는 대상)
  for v_seg in select e from jsonb_array_elements(p_segments) e loop
    v_s := coalesce(v_seg ->> 'start_at', v_seg ->> 'startAt')::timestamptz;
    v_e := coalesce(v_seg ->> 'end_at', v_seg ->> 'endAt')::timestamptz;
    if v_s is null or v_e is null or v_e < v_s then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'segment'));
    end if;
    v_sum := v_sum + (extract(epoch from (v_e - v_s)) * 1000)::bigint;
  end loop;
  select (coalesce(e ->> 'task_id', e ->> 'taskId'))::uuid into v_task
  from jsonb_array_elements(p_segments) with ordinality as x(e, ord)
  where coalesce(e ->> 'task_id', e ->> 'taskId') is not null
  order by ord desc limit 1;

  v_gate := case
    when p_type = 'pomodoro' and coalesce(p_adjust_ms, 0) <> 0 then p_adjust_ms
    when p_type = 'pomodoro' then v_sum
    else least(v_sum, app_internal.policy_stopwatch_cap_ms())
  end;
  if v_gate < app_internal.policy_focus_gate_ms() then
    perform app_internal.fail('FOCUS_TOO_SHORT',
      jsonb_build_object('minimumMs', app_internal.policy_focus_gate_ms(), 'focusMs', v_gate));
  end if;

  v_len := (extract(epoch from (p_end_at - p_start_at)) * 1000)::bigint - v_paused;
  v_valid := p_type = 'stopwatch'
    or (not coalesce(p_discarded, false) and v_len >= app_internal.policy_focus_gate_ms());

  select * into v_existing from public.focus_records x where x.id = p_id for update;
  if found then
    update public.focus_records
    set start_at = p_start_at, end_at = p_end_at, paused_ms = v_paused, adjust_ms = p_adjust_ms
    where id = p_id;
  else
    insert into public.focus_records (id, task_id, type, start_at, end_at, paused_ms, adjust_ms, note, pomo_state, state)
    values (p_id, v_task, p_type, p_start_at, p_end_at, v_paused, p_adjust_ms, coalesce(p_note, ''),
            case when p_type = 'pomodoro' then (case when v_valid then 1 else 0 end) end,
            case when p_type = 'pomodoro' and not v_valid then -1 else 0 end);
  end if;

  delete from public.focus_segments where record_id = p_id;
  for v_seg in select e from jsonb_array_elements(p_segments) e loop
    v_s := coalesce(v_seg ->> 'start_at', v_seg ->> 'startAt')::timestamptz;
    v_e := coalesce(v_seg ->> 'end_at', v_seg ->> 'endAt')::timestamptz;
    v_t := (coalesce(v_seg ->> 'task_id', v_seg ->> 'taskId'))::uuid;
    insert into public.focus_segments (record_id, start_at, end_at, task_id) values (p_id, v_s, v_e, v_t);
  end loop;

  select * into v_rec from public.focus_records x where x.id = p_id;
  select coalesce(sum(r.duration_ms), 0)::bigint into v_today
  from public.focus_records r
  where r.deleted_at is null
    and (r.end_at at time zone v_tz)::date = (v_rec.end_at at time zone v_tz)::date;

  return jsonb_build_object(
    'id', v_rec.id,
    'type', v_rec.type,
    'valid', (v_rec.type = 'stopwatch' or v_rec.state = 0),
    'durationMs', v_rec.duration_ms,
    'taskId', v_rec.task_id,
    'startAt', v_rec.start_at,
    'endAt', v_rec.end_at,
    'pausedMs', v_rec.paused_ms,
    'adjustMs', v_rec.adjust_ms,
    'note', v_rec.note,
    'segments', coalesce((select jsonb_agg(to_jsonb(s) order by s.start_at, s.id)
                          from public.focus_segments s where s.record_id = p_id), '[]'::jsonb),
    'todayTotalMs', v_today);
end;
$$;

-- ---------------------------------------------------------------------------
-- R12 rename_tag / delete_tag — 태그 이름 바꾸기·지우기. tags 행과 모든 할 일의 tags 배열을 같이 고친다 (spec §4.4, §7.5).
-- 이미 있는 이름(대소문자만 다른 것 포함)으로 바꾸면 VALIDATION 이고 아무것도 바꾸지 않는다 (Q21 (10) 임시).
-- 휴지통·닫힌 목록 할 일의 배열도 고쳐야 하므로 app.skip_task_guard 를 켠다 (사용자 수정이 아니다).
-- ---------------------------------------------------------------------------
create or replace function public.rename_tag(p_name text, p_new_name text) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_old text := btrim(p_name);
  v_new text := btrim(p_new_name);
  tg public.tags;
  v_prev text;
  v_count integer;
begin
  if v_old is null or v_old = '' or v_new is null or v_new = '' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'name'));
  end if;
  select * into tg from public.tags x where lower(x.name) = lower(v_old) for update;
  if not found then
    perform app_internal.fail('NOT_FOUND');
  end if;
  if exists (select 1 from public.tags x where lower(x.name) = lower(v_new) and x.id <> tg.id) then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'tag exists', 'name', v_new));
  end if;

  v_prev := coalesce(current_setting('app.skip_task_guard', true), 'off');
  perform set_config('app.skip_task_guard', 'on', true);

  update public.tags set name = v_new where id = tg.id;
  with upd as (
    update public.tasks t
    set tags = array(
      select case when lower(e.tag) = lower(tg.name) then v_new else e.tag end
      from unnest(t.tags) with ordinality as e(tag, ord) order by e.ord)
    where exists (select 1 from unnest(t.tags) u where lower(u) = lower(tg.name))
    returning t.id
  )
  select count(*)::integer into v_count from upd;

  perform set_config('app.skip_task_guard', v_prev, true);
  return jsonb_build_object('tag', app_internal.row_json('tags', tg.id), 'updatedTaskCount', v_count);
end;
$$;

create or replace function public.delete_tag(p_name text) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_old text := btrim(p_name);
  tg public.tags;
  v_prev text;
  v_count integer;
begin
  if v_old is null or v_old = '' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'name'));
  end if;
  select * into tg from public.tags x where lower(x.name) = lower(v_old) for update;
  if not found then
    perform app_internal.fail('NOT_FOUND');
  end if;

  v_prev := coalesce(current_setting('app.skip_task_guard', true), 'off');
  perform set_config('app.skip_task_guard', 'on', true);

  delete from public.tags where id = tg.id;
  with upd as (
    update public.tasks t
    set tags = array(select e.tag from unnest(t.tags) with ordinality as e(tag, ord)
                     where lower(e.tag) <> lower(tg.name) order by e.ord)
    where exists (select 1 from unnest(t.tags) u where lower(u) = lower(tg.name))
    returning t.id
  )
  select count(*)::integer into v_count from upd;

  perform set_config('app.skip_task_guard', v_prev, true);
  return jsonb_build_object('updatedTaskCount', v_count);
end;
$$;

-- ---------------------------------------------------------------------------
-- R13 put_pins — 고정 항목 저장: 고정 목록을 통째로 바꾼다 (spec §4.11, §7.5). type 은 list/listGroup/tag/smartList 만 (밖이면 VALIDATION).
-- ---------------------------------------------------------------------------
create or replace function public.put_pins(p_items jsonb) returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_item jsonb;
begin
  if p_items is null or jsonb_typeof(p_items) <> 'array' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'items array expected'));
  end if;
  for v_item in select e from jsonb_array_elements(p_items) e loop
    if jsonb_typeof(v_item) <> 'object'
       or (v_item ->> 'type') is null or (v_item ->> 'type') not in ('list', 'listGroup', 'tag', 'smartList')
       or (v_item ->> 'id') is null or btrim(v_item ->> 'id') = '' then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'pin item', 'item', v_item));
    end if;
  end loop;

  delete from public.pins where user_id = auth.uid();
  insert into public.pins ("position", type, ref_id)
  select x.ord::integer, x.e ->> 'type', x.e ->> 'id'
  from jsonb_array_elements(p_items) with ordinality as x(e, ord);

  return jsonb_build_object('items', coalesce((
    select jsonb_agg(jsonb_build_object('type', p.type, 'id', p.ref_id) order by p."position")
    from public.pins p where p.user_id = auth.uid()), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- R14 search_parent_candidates — 부모 후보 검색 (읽기 전용). 제목으로 찾고 자기 자신과 자손을 뺀다 (재귀 조회). 휴지통 할 일은 뺀다. F5, spec §7.6.
-- ---------------------------------------------------------------------------
create or replace function public.search_parent_candidates(
  p_q text default '',
  p_exclude_id uuid default null,
  p_limit integer default null
) returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  with recursive ex as (
    select t.id from public.tasks t where t.id = p_exclude_id
    union
    select c.id from public.tasks c join ex on c.parent_id = ex.id
  )
  select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.updated_at desc, x.id), '[]'::jsonb))
  from (
    select t.* from public.tasks t
    where t.deleted_at is null
      and (p_exclude_id is null or t.id not in (select id from ex))
      and position(lower(coalesce(p_q, '')) in lower(t.title)) > 0
    order by t.updated_at desc, t.id
    limit least(greatest(coalesce(p_limit, app_internal.policy_search_default_limit()), 1), app_internal.policy_search_max_limit())
  ) x
$$;

-- ---------------------------------------------------------------------------
-- R15 set_plan — Pro 사용 바꾸기 (설정의 「Pro 사용」 스위치). 내 entitlements.plan 을 free/pro 로 바꾼다 (spec §1, §4.1, §7.4 PATCH /me).
-- 새로 정함(이유: 실제 결제 불가). security definer: 클라이언트는 entitlements 를 직접 쓰지 못한다. 고정 search_path.
-- ---------------------------------------------------------------------------
create or replace function public.set_plan(p_new_plan text) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    perform app_internal.fail('NOT_FOUND');
  end if;
  if p_new_plan is null or p_new_plan not in ('free', 'pro') then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'plan'));
  end if;
  update public.entitlements set plan = p_new_plan where user_id = v_uid;
  if not found then
    perform public.provision_user_defaults(v_uid);
    update public.entitlements set plan = p_new_plan where user_id = v_uid;
  end if;
  return jsonb_build_object('plan', p_new_plan);
end;
$$;

grant execute on all functions in schema app_internal to authenticated;
revoke execute on function app_internal.t8_after_user_insert() from public, anon, authenticated;
revoke execute on function app_internal.t9_record_deletion() from public, anon, authenticated;

do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as sig from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in ('save_focus_record', 'rename_tag', 'delete_tag', 'put_pins', 'search_parent_candidates', 'set_plan')
  loop
    execute format('revoke all on function %s from public, anon', r.sig);
    execute format('grant execute on function %s to authenticated', r.sig);
  end loop;
end;
$$;
