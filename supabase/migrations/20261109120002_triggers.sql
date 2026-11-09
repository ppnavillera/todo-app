-- 스프린트 1 단계 2 — 트리거 T2~T10, T21, 가입 보충(Q19).
-- 근거: docs/00-shared-backend.md §4. 모든 검사 함수는 security invoker 이고 (T8·T9 와 행 만들기 함수 제외)
-- 호출한 사용자의 RLS 아래에서 자기 행만 본다. 한도 값은 숫자로 적지 않고 plan_limits 행에서 읽는다 (ITEM-522).
-- 함수 안의 객체 이름은 모두 스키마를 붙인다 (T8 이 search_path 를 비운 채 불러도 돈다).

-- ---------------------------------------------------------------------------
-- 도우미
-- ---------------------------------------------------------------------------

-- 내 요금제. entitlements 행이 없으면 free 로 본다 (Q19 방어).
create or replace function app_internal.user_plan(p_user uuid) returns text
language sql stable as $$
  select coalesce((select e.plan from public.entitlements e where e.user_id = p_user), 'free')
$$;

create or replace function app_internal.limits_for(p_plan text) returns public.plan_limits
language sql stable as $$
  select * from public.plan_limits pl where pl.plan = p_plan limit 1
$$;

-- p_task 의 조상 수 (자기 자신 제외). 순환 데이터가 있어도 끝나도록 깊이를 자른다.
create or replace function app_internal.ancestor_count(p_task uuid) returns integer
language sql stable as $$
  with recursive up as (
    select t.parent_id as pid, 1 as d from public.tasks t where t.id = p_task
    union all
    select t.parent_id, up.d + 1 from public.tasks t join up on t.id = up.pid
    where up.pid is not null and up.d < 50
  )
  select count(*)::integer from up where pid is not null
$$;

-- p_task 아래 하위 트리의 높이 (하위가 없으면 0).
create or replace function app_internal.subtree_height(p_task uuid) returns integer
language sql stable as $$
  with recursive down as (
    select t.id, 0 as d from public.tasks t where t.id = p_task
    union all
    select t.id, down.d + 1 from public.tasks t join down on t.parent_id = down.id where down.d < 50
  )
  select coalesce(max(d), 0)::integer from down
$$;

-- p_candidate 가 p_task 의 자손(또는 자신)인가.
create or replace function app_internal.is_in_subtree(p_task uuid, p_candidate uuid) returns boolean
language sql stable as $$
  with recursive down as (
    select t.id, 0 as d from public.tasks t where t.id = p_task
    union all
    select t.id, down.d + 1 from public.tasks t join down on t.parent_id = down.id where down.d < 50
  )
  select exists (select 1 from down where id = p_candidate)
$$;

-- ---------------------------------------------------------------------------
-- repeat_rule 형식 검사 (Q24 임시 처리, spec §5.9.1·§5.9.2·§5.9.6 A·§7.6). 서버는 명세가 형식이 틀렸다고 한 것만 거절하고
-- 나머지는 그대로 저장한다 (해석·보정은 클라이언트, 00 §5.1). 키·FREQ 값의 대소문자는 가리지 않는다 (Q24 [미확인]).
-- ---------------------------------------------------------------------------
create or replace function app_internal.check_tt_skip(p_value text) returns void
language plpgsql as $$
declare
  v_item text;
  v_bad boolean := false;
begin
  if p_value is null or btrim(p_value) = '' then
    v_bad := true;
  else
    foreach v_item in array string_to_array(p_value, ',') loop
      if upper(btrim(v_item)) not in ('HOLIDAY', 'WEEKEND', 'OFFICIAL_WORKDAY') then
        v_bad := true;
      end if;
    end loop;
  end if;
  if v_bad then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'TT_SKIP', 'value', p_value));
  end if;
end;
$$;

create or replace function app_internal.validate_repeat_rule(p_rule text) returns void
language plpgsql as $$
declare
  v_rule text;
  v_part text;
  v_key text;
  v_val text;
  v_item text;
  v_has_freq boolean := false;
  v_name text;
  v_has_bydate boolean := false;
  v_has_cycle boolean := false;
begin
  -- 빈 값·null 은 반복 없음 (§7.6 [추정])
  if p_rule is null or btrim(p_rule) = '' then
    return;
  end if;
  v_rule := btrim(p_rule);

  if upper(left(v_rule, 6)) = 'ERULE:' then
    -- 날짜 직접 선택 ERULE:NAME=CUSTOM;BYDATE=yyyymmdd,… (+ COUNT, UNTIL, TT_SKIP) 와 망각 곡선 (§5.9.1 [확인])
    foreach v_part in array string_to_array(substr(v_rule, 7), ';') loop
      v_part := btrim(v_part);
      if v_part = '' then
        continue;
      end if;
      v_key := upper(btrim(split_part(v_part, '=', 1)));
      v_val := case when strpos(v_part, '=') = 0 then '' else btrim(substr(v_part, strpos(v_part, '=') + 1)) end;
      if v_key = 'NAME' then
        v_name := upper(v_val);
      elsif v_key = 'BYDATE' then
        v_has_bydate := true;
        if v_val = '' then
          perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'BYDATE empty'));
        end if;
        foreach v_item in array string_to_array(v_val, ',') loop
          v_item := btrim(v_item);
          if v_item !~ '^[0-9]{8}$' then
            perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'BYDATE format', 'value', v_item));
          end if;
          begin
            perform make_date(substr(v_item, 1, 4)::integer, substr(v_item, 5, 2)::integer, substr(v_item, 7, 2)::integer);
          exception when others then
            perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'BYDATE date', 'value', v_item));
          end;
        end loop;
      elsif v_key = 'COUNT' then
        if v_val !~ '^[0-9]+$' then
          perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'COUNT', 'value', v_val));
        end if;
      elsif v_key = 'CYCLE' then
        v_has_cycle := true;
        if v_val !~ '^[0-9]+$' then
          perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'CYCLE', 'value', v_val));
        end if;
      elsif v_key = 'TT_SKIP' then
        perform app_internal.check_tt_skip(v_val);
      end if;
      -- UNTIL 과 그 밖의 키는 값을 검사하지 않고 보존한다.
    end loop;
    if v_name is null or v_name not in ('CUSTOM', 'FORGETTINGCURVE') then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'ERULE NAME'));
    end if;
    if v_name = 'CUSTOM' and not v_has_bydate then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'BYDATE missing'));
    end if;
    if v_name = 'FORGETTINGCURVE' and not v_has_cycle then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'CYCLE missing'));
    end if;
    return;
  end if;

  -- 표준 규칙: 앞의 RRULE: 이 없으면 붙여서 읽는다 (§5.9.1 [확인])
  if upper(left(v_rule, 6)) = 'RRULE:' then
    v_rule := substr(v_rule, 7);
  end if;
  foreach v_part in array string_to_array(v_rule, ';') loop
    v_part := btrim(v_part);
    if v_part = '' then
      continue;
    end if;
    v_key := upper(btrim(split_part(v_part, '=', 1)));
    v_val := case when strpos(v_part, '=') = 0 then '' else btrim(substr(v_part, strpos(v_part, '=') + 1)) end;
    if v_key = 'FREQ' then
      if upper(v_val) not in ('SECONDLY', 'MINUTELY', 'HOURLY', 'DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY') then
        perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'FREQ', 'value', v_val));
      end if;
      v_has_freq := true;
    elsif v_key in ('INTERVAL', 'COUNT', 'TK_COMPLETEDCOUNT') then
      -- COUNT 0 도 받는다: R3 이 원래 시리즈의 COUNT 를 0 으로 쓴다 (§5.9.8)
      if v_val !~ '^[0-9]+$' then
        perform app_internal.fail('VALIDATION', jsonb_build_object('reason', v_key, 'value', v_val));
      end if;
    elsif v_key = 'TT_SKIP' then
      perform app_internal.check_tt_skip(v_val);
    elsif v_key = 'TT_WORKDAY' then
      if v_val not in ('1', '-1') then
        perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'TT_WORKDAY', 'value', v_val));
      end if;
    end if;
    -- BYDAY·BYMONTHDAY·BYMONTH·UNTIL 과 LUNAR·KOREAN 같은 다른 달력 표지는 값을 검사하지 않고 보존한다.
  end loop;
  if not v_has_freq then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'FREQ missing'));
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- T2 — tasks UPDATE: 휴지통·닫힌 목록 할 일 수정 막기 (§5.1, §5.11.4, §7.1). 검사 순서는 휴지통 → 닫힌 목록.
-- 복원 = deleted_at 이 켜짐 → 꺼짐으로 바뀌는 수정이며 통과 (list_id 는 같이 바뀔 수 있고 그 밖의 열은 그대로).
-- 우회는 둘: (가) app.skip_task_guard (R7 전체, R12), (나) 다른 트리거가 일으킨 수정(pg_trigger_depth() > 1,
-- parent_id on delete set null 같은 외래 키 연쇄). 열린 목록의 할 일을 닫힌 목록으로 옮기는 수정은 LIST_CLOSED (Q21 (8) 임시).
-- ---------------------------------------------------------------------------
create or replace function app_internal.t2_guard() returns trigger
language plpgsql as $$
declare
  v_closed boolean;
begin
  if coalesce(current_setting('app.skip_task_guard', true), '') = 'on' or pg_trigger_depth() > 1 then
    return new;
  end if;

  if old.deleted_at is not null then
    if new.deleted_at is null
       and (to_jsonb(new) - 'list_id' - 'deleted_at' - 'updated_at' - 'changed_at' - 'version')
         = (to_jsonb(old) - 'list_id' - 'deleted_at' - 'updated_at' - 'changed_at' - 'version') then
      return new;
    end if;
    perform app_internal.fail('IN_TRASH');
  end if;

  select l.is_closed into v_closed from public.lists l where l.id = old.list_id;
  if coalesce(v_closed, false) then
    perform app_internal.fail('LIST_CLOSED');
  end if;

  if new.list_id is distinct from old.list_id then
    select l.is_closed into v_closed from public.lists l where l.id = new.list_id;
    if coalesce(v_closed, false) then
      perform app_internal.fail('LIST_CLOSED');
    end if;
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- T3 — tasks 넣기·고치기: 본문 줄바꿈 정리, 시작일 없으면 알림 비우기, 알림 수 한도, repeat_rule 형식.
-- 제목은 검사하지 않는다 (빈 제목도 받는다): 00 §9 빈 제목·제목 길이 검사 없음, spec §5.2 [추정] 앱에서 확인 필요 〔바뀔 수 있음: T3〕.
-- 넣기 시점 멱등 (계약 10-1): 같은 id 의 내 행이 이미 있으면 검사하지 않고 통과시킨다 (on conflict do nothing 이 버린다).
-- ---------------------------------------------------------------------------
create or replace function app_internal.t3_normalize() returns trigger
language plpgsql as $$
declare
  v_lim public.plan_limits;
begin
  if tg_op = 'INSERT' and exists (select 1 from public.tasks t where t.id = new.id) then
    return new;
  end if;

  if tg_op = 'INSERT' or new.content is distinct from old.content then
    new.content := replace(replace(new.content, E'\r\n', E'\n'), E'\r', E'\n');
  end if;

  if new.start_local is null and cardinality(new.reminders) > 0 then
    new.reminders := '{}';
  end if;

  -- 알림 수 한도: 무료 2 / Pro 5 (plan_limits), 3개째(한도 + 1)부터 거절 — Q21 (4) 임시
  if tg_op = 'INSERT' or new.reminders is distinct from old.reminders then
    v_lim := app_internal.limits_for(app_internal.user_plan(new.user_id));
    if cardinality(new.reminders) > v_lim.max_reminders then
      perform app_internal.fail('LIMIT_EXCEEDED',
        jsonb_build_object('limit', v_lim.max_reminders, 'attempted', cardinality(new.reminders)));
    end if;
  end if;

  if tg_op = 'INSERT' or new.repeat_rule is distinct from old.repeat_rule then
    perform app_internal.validate_repeat_rule(new.repeat_rule);
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- T4 — tasks 넣기·부모 바꾸기: 하위 깊이 검사 (§5.5 표: 조상 수 4 인 할 일 아래는 못 넣는다). 한도는 plan_limits 의 깊이.
-- 부모를 바꿀 때는 하위 트리 전체의 깊이를 본다 (§7.6). 자기 자신·자손을 부모로 삼는 순환은 VALIDATION (00 에 없는 방어).
-- ---------------------------------------------------------------------------
create or replace function app_internal.t4_depth() returns trigger
language plpgsql as $$
declare
  v_max integer;
  v_anc integer;
  v_height integer := 0;
begin
  if new.parent_id is null then
    return new;
  end if;
  if tg_op = 'INSERT' then
    if exists (select 1 from public.tasks t where t.id = new.id) then
      return new;
    end if;
  elsif new.parent_id is not distinct from old.parent_id then
    return new;
  end if;

  if new.parent_id = new.id then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'parent cycle'));
  end if;
  if tg_op = 'UPDATE' then
    if app_internal.is_in_subtree(new.id, new.parent_id) then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'parent cycle'));
    end if;
    v_height := app_internal.subtree_height(new.id);
  end if;

  v_max := (app_internal.limits_for(app_internal.user_plan(new.user_id))).max_subtask_depth;
  v_anc := app_internal.ancestor_count(new.parent_id) + 1;
  if v_anc + v_height > v_max - 1 then
    perform app_internal.fail('DEPTH_EXCEEDED',
      jsonb_build_object('limit', v_max, 'attempted', v_anc + v_height + 1));
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- T5 — tasks 넣기·목록 이동·미완료로 되돌리기: 목록당 미완료 할 일 수 한도 (§5.3, §5.11.5, §7.6).
-- 「미완료」= status = 'open' 이고 deleted_at 이 null (Q21 (3) 임시). 「이번에 더할 수」= 넣거나 옮겨 오거나 되돌리는 행 가운데
-- 미완료에 드는 행의 수: 완료·포기 상태나 삭제 표시가 켜진 행은 0 이라 검사하지 않는다. 현재 수 + 더할 수가 한도보다 작지 않으면 거절.
-- 받은편지함은 Pro 면 검사하지 않고 무료면 Pro 한도값으로 검사. 복원(deleted_at 끔)은 T5 대상이 아니다 (Q21 (6) 임시).
-- ---------------------------------------------------------------------------
create or replace function app_internal.t5_list_limit() returns trigger
language plpgsql as $$
declare
  v_add integer := 0;
  v_cur integer;
  v_inbox boolean;
  v_plan text;
  v_lim public.plan_limits;
begin
  if tg_op = 'INSERT' then
    if exists (select 1 from public.tasks t where t.id = new.id) then
      return new;
    end if;
    if new.status = 'open' and new.deleted_at is null then
      v_add := 1;
    end if;
  else
    if old.deleted_at is not null and new.deleted_at is null then
      return new;
    end if;
    if new.status = 'open' and new.deleted_at is null
       and (new.list_id is distinct from old.list_id or old.status <> 'open') then
      v_add := 1;
    end if;
  end if;
  if v_add = 0 then
    return new;
  end if;

  select coalesce(l.is_inbox, false) into v_inbox from public.lists l where l.id = new.list_id;
  v_inbox := coalesce(v_inbox, false);
  v_plan := app_internal.user_plan(new.user_id);
  if v_inbox and v_plan = 'pro' then
    return new;
  end if;
  v_lim := app_internal.limits_for(case when v_inbox then 'pro' else v_plan end);

  select count(*)::integer into v_cur
  from public.tasks t
  where t.user_id = new.user_id and t.list_id = new.list_id
    and t.status = 'open' and t.deleted_at is null and t.id <> new.id;

  if v_cur + v_add >= v_lim.max_tasks_per_list then
    perform app_internal.fail('LIMIT_EXCEEDED',
      jsonb_build_object('limit', v_lim.max_tasks_per_list, 'attempted', v_cur + v_add));
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- T6 — checklist_items 넣기: 항목 수 한도 (Q21 (1) 임시: 새 총수 ≤ 한도, 무료는 19개까지 들어가고 20번째가 거절).
-- 세는 대상 = 그 할 일의 deleted_at 이 null 인 항목 (Q21 (7) 임시, 첨부의 「유효」 기준과 같게).
-- ---------------------------------------------------------------------------
create or replace function app_internal.t6_checklist_limit() returns trigger
language plpgsql as $$
declare
  v_lim public.plan_limits;
  v_cur integer;
  v_add integer := case when new.deleted_at is null then 1 else 0 end;
begin
  if exists (select 1 from public.checklist_items c where c.id = new.id) then
    return new;
  end if;
  v_lim := app_internal.limits_for(app_internal.user_plan(new.user_id));
  select count(*)::integer into v_cur
  from public.checklist_items c where c.task_id = new.task_id and c.deleted_at is null;
  if v_cur + v_add > v_lim.max_checklist_items then
    perform app_internal.fail('LIMIT_EXCEEDED',
      jsonb_build_object('limit', v_lim.max_checklist_items, 'attempted', v_cur + v_add));
  end if;
  return new;
end;
$$;

-- T6 — attachments 넣기: 할 일당 첨부 수(유효 첨부 = deleted_at null, spec §5.8 [확인]), 무료 하루 업로드 (spec §5.8 [미확인] 검사 위치는
-- 첨부 넣을 때 〔바뀔 수 있음: 00 §9 무료 하루 업로드 검사 위치〕). 하루 = 지난 24시간, 삭제 표시 행도 센다 (Q21 (2) 임시).
-- 거절 모양은 spec §7.7 (limit 1, attempted 2).
create or replace function app_internal.t6_attachment_limit() returns trigger
language plpgsql as $$
declare
  v_lim public.plan_limits;
  v_cur integer;
begin
  if exists (select 1 from public.attachments a where a.id = new.id) then
    return new;
  end if;
  v_lim := app_internal.limits_for(app_internal.user_plan(new.user_id));

  select count(*)::integer into v_cur
  from public.attachments a where a.task_id = new.task_id and a.deleted_at is null;
  if v_cur + 1 > v_lim.max_attachments then
    perform app_internal.fail('LIMIT_EXCEEDED',
      jsonb_build_object('limit', v_lim.max_attachments, 'attempted', v_cur + 1));
  end if;

  select count(*)::integer into v_cur
  from public.attachments a
  where a.user_id = new.user_id and a.created_at > clock_timestamp() - app_internal.policy_upload_window();
  if v_cur + 1 > v_lim.max_uploads_per_day then
    perform app_internal.fail('LIMIT_EXCEEDED',
      jsonb_build_object('limit', v_lim.max_uploads_per_day, 'attempted', v_cur + 1));
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- T7 — user_settings 쓰기: 집중 시간이 5분 미만이면 5분으로 보정 (spec §5.14.4 [확인]). 상한은 두지 않는다 [미확인] 〔바뀔 수 있음: T7〕.
-- ---------------------------------------------------------------------------
create or replace function app_internal.t7_settings() returns trigger
language plpgsql as $$
declare
  v_min integer := app_internal.policy_min_focus_minutes();
begin
  if jsonb_typeof(new.data #> '{focus,focusMinutes}') = 'number'
     and (new.data #>> '{focus,focusMinutes}')::numeric < v_min then
    new.data := jsonb_set(new.data, '{focus,focusMinutes}', to_jsonb(v_min));
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- T10 — lists 지우기: 받은편지함이면 막는다 (CANNOT_DELETE_INBOX, 409). spec §7.5 [추정] 〔바뀔 수 있음: 00 §9 받은편지함 지우기 막기〕.
-- 계정 삭제의 외래 키 연쇄(pg_trigger_depth() > 1)는 막지 않는다.
-- ---------------------------------------------------------------------------
create or replace function app_internal.t10_inbox_guard() returns trigger
language plpgsql as $$
begin
  if old.is_inbox and pg_trigger_depth() = 1 then
    perform app_internal.fail('CANNOT_DELETE_INBOX');
  end if;
  return old;
end;
$$;

-- ---------------------------------------------------------------------------
-- T21 — lists 넣기·보관 해제(is_closed true → false): 목록 수 한도 (ITEM-522, Q6·Q15).
-- 세는 대상 = 내가 소유한 보관하지 않은 일반 목록만 (보관 목록·받은편지함은 세지 않는다). 공유받은 목록·팀 목록은 세지 않는다 (E8 계약 때).
-- 00 §9 목록 수 세는 범위 (새로 정함) 〔바뀔 수 있음: T21〕. 센 개수가 한도보다 작을 때만 통과.
-- ---------------------------------------------------------------------------
create or replace function app_internal.t21_list_limit() returns trigger
language plpgsql as $$
declare
  v_lim public.plan_limits;
  v_cur integer;
begin
  if tg_op = 'INSERT' then
    if exists (select 1 from public.lists l where l.id = new.id) then
      return new;
    end if;
    if new.is_closed or new.is_inbox then
      return new;
    end if;
  else
    if not (old.is_closed and not new.is_closed) or new.is_inbox then
      return new;
    end if;
  end if;

  v_lim := app_internal.limits_for(app_internal.user_plan(new.user_id));
  select count(*)::integer into v_cur
  from public.lists l
  where l.user_id = new.user_id and not l.is_closed and not l.is_inbox and l.id <> new.id;
  if v_cur >= v_lim.max_lists then
    perform app_internal.fail('LIMIT_EXCEEDED',
      jsonb_build_object('limit', v_lim.max_lists, 'attempted', v_cur + 1));
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- T9 — 행이 실제로 지워질 때(연쇄 삭제 포함) deletions 에 묘비를 남긴다 (security definer: 클라이언트는 deletions 에 쓰지 못한다).
-- 계정 삭제로 사용자 행이 이미 없으면 묘비를 남기지 않는다.
-- ---------------------------------------------------------------------------
create or replace function app_internal.t9_record_deletion() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from auth.users u where u.id = old.user_id) then
    insert into public.deletions (user_id, table_name, row_id, deleted_at)
    values (old.user_id, tg_table_name, old.id, clock_timestamp());
  end if;
  return old;
end;
$$;

-- ---------------------------------------------------------------------------
-- T8 + 기존 계정 보충 (Q19 임시 처리): profiles, entitlements(free, 체험 종료 = 가입 + 7일), user_settings 기본값, 받은편지함.
-- 보충 함수는 여러 번 불러도 같은 결과(멱등). security definer + 고정 search_path. 아무에게도 실행 권한을 주지 않는다
-- (Postgres 는 새 함수의 실행 권한을 public 에 기본으로 주므로 public·anon·authenticated 모두 거둔다, R1~R15 와 같은 방식).
-- ---------------------------------------------------------------------------
create or replace function public.provision_user_defaults(p_user uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_created timestamptz;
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

  insert into public.lists (user_id, name, is_inbox)
  values (p_user, app_internal.policy_inbox_name(), true)
  on conflict do nothing;
end;
$$;

create or replace function app_internal.t8_after_user_insert() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.provision_user_defaults(new.id);
  return new;
end;
$$;

revoke execute on function public.provision_user_defaults(uuid) from public, anon, authenticated;
revoke execute on function app_internal.t8_after_user_insert() from public, anon, authenticated;
revoke execute on function app_internal.t9_record_deletion() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 트리거 연결. 같은 테이블의 BEFORE 트리거는 이름 순서로 돈다 (t2 < t3 < t4 < t5 < zz_t1_touch).
-- ---------------------------------------------------------------------------
create trigger t2_guard before update on public.tasks
  for each row execute function app_internal.t2_guard();
create trigger t3_normalize before insert or update on public.tasks
  for each row execute function app_internal.t3_normalize();
create trigger t4_depth before insert or update of parent_id on public.tasks
  for each row execute function app_internal.t4_depth();
create trigger t5_list_limit before insert or update of list_id, status, deleted_at on public.tasks
  for each row execute function app_internal.t5_list_limit();

create trigger t6_checklist_limit before insert on public.checklist_items
  for each row execute function app_internal.t6_checklist_limit();
create trigger t6_attachment_limit before insert on public.attachments
  for each row execute function app_internal.t6_attachment_limit();

create trigger t7_settings before insert or update on public.user_settings
  for each row execute function app_internal.t7_settings();

create trigger t10_inbox_guard before delete on public.lists
  for each row execute function app_internal.t10_inbox_guard();
create trigger t21_list_limit before insert or update on public.lists
  for each row execute function app_internal.t21_list_limit();

do $$
declare
  t text;
begin
  foreach t in array array[
    'lists', 'list_groups', 'tags', 'tasks', 'checklist_items', 'attachments', 'focus_records',
    'focus_segments', 'sort_orders', 'pins'
  ] loop
    execute format(
      'create trigger t9_record_deletion after delete on public.%I for each row execute function app_internal.t9_record_deletion()',
      t);
  end loop;
end;
$$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function app_internal.t8_after_user_insert();

-- 검사 도우미 함수의 실행 권한 (정의자 권한 함수 셋은 위에서 거뒀다).
grant execute on all functions in schema app_internal to authenticated;
revoke execute on function app_internal.t8_after_user_insert() from authenticated;
revoke execute on function app_internal.t9_record_deletion() from authenticated;

-- 이미 있는 계정(T8 이 생기기 전 가입)의 보충 — 여러 번 돌려도 같은 결과 (Q19).
select public.provision_user_defaults(u.id) from auth.users u;
