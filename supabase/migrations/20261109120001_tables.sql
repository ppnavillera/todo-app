-- 스프린트 1 단계 1 — 테이블, 공통 열, T1(변경 시각·버전), 정책 상수, plan_limits 기본 행.
-- 근거: docs/00-shared-backend.md §2.1~§2.3, §4 T1, §9. 열 이름은 00 의 이름을 snake_case 로 그대로 쓴다.
-- 서버 내부 함수(검사 도우미·정책 상수)는 PostgREST 에 노출되지 않는 스키마 app_internal 에 둔다.

create schema if not exists app_internal;
grant usage on schema app_internal to authenticated;

-- ---------------------------------------------------------------------------
-- 오류 올리기 (Q23 임시 처리): 메시지 = 오류 코드 문자열, detail = JSON 문자열,
-- SQLSTATE = PostgREST 가 HTTP 상태로 바꾸는 PTnnn (spec §7.1 표의 HTTP 번호).
-- ---------------------------------------------------------------------------
create or replace function app_internal.fail(p_code text, p_detail jsonb default null)
returns void
language plpgsql
as $$
begin
  raise exception using
    message = p_code,
    errcode = case p_code
      when 'VALIDATION' then 'PT400'
      when 'LIST_CLOSED' then 'PT403'
      when 'IN_TRASH' then 'PT403'
      when 'NOT_FOUND' then 'PT404'
      when 'VERSION_CONFLICT' then 'PT409'
      when 'CANNOT_DELETE_INBOX' then 'PT409'
      when 'LIMIT_EXCEEDED' then 'PT422'
      when 'DEPTH_EXCEEDED' then 'PT422'
      when 'INVALID_STATUS_CHANGE' then 'PT422'
      when 'FOCUS_TOO_SHORT' then 'PT422'
      else 'PT400'
    end,
    detail = coalesce(p_detail, '{}'::jsonb)::text;
end;
$$;

-- ---------------------------------------------------------------------------
-- 서버 정책 상수 한곳 (계약 J2). 한도 값(목록 수·할 일 수 등)은 여기에 적지 않고 plan_limits 행에서 읽는다.
-- 아래 각 줄의 §와 표시는 docs/00 §9 〔바뀔 수 있음〕 줄과 같다.
-- ---------------------------------------------------------------------------

-- 00 §9 월 격자 체험 기간 7일 [미확인] — spec §5.13.4 앱에서 확인 필요. 가입 때 값, 클라이언트 판정. 〔바뀔 수 있음〕
create or replace function app_internal.policy_month_grid_trial() returns interval
language sql immutable as $$ select interval '7 days' $$;

-- 00 §9 집중 시간 보정 5분 [확인] spec §5.14.4 (5분 미만이면 5분). 상한은 두지 않는다 [미확인] 〔바뀔 수 있음: T7〕
create or replace function app_internal.policy_min_focus_minutes() returns integer
language sql immutable as $$ select 5 $$;

-- spec §5.14.6 3·6번 5분 관문 [확인] (밀리초). 정확히 5분은 통과.
create or replace function app_internal.policy_focus_gate_ms() returns bigint
language sql immutable as $$ select 300000::bigint $$;

-- spec §5.14.7 스톱워치 구간 합 12시간 상한 [확인] (밀리초). 5분 판정 값에만 쓴다.
create or replace function app_internal.policy_stopwatch_cap_ms() returns bigint
language sql immutable as $$ select 43200000::bigint $$;

-- 하루 업로드의 「하루」= 서버 시각 기준 지난 24시간, 삭제 표시 행도 센다 — Q21 (2) 임시 처리 [미확인] spec §5.8 〔바뀔 수 있음: T6〕
create or replace function app_internal.policy_upload_window() returns interval
language sql immutable as $$ select interval '24 hours' $$;

-- 받은편지함 이름. 가입 때 만든다 (T8, spec §6·F1). 문구는 spec §5.11.12 용어 「받은편지함」.
create or replace function app_internal.policy_inbox_name() returns text
language sql immutable as $$ select '받은편지함'::text $$;

-- T8 이 넣는 user_settings.data 기본값 — 명세에 값이 있는 키만 (계약 단계 2 의 12번).
-- smartTimes: spec §4.12·§7.4 「기본값은 09:00 / 13:00 / 17:00 / 20:00」 [확인: 보조 도구(dexdump)].
-- focus: spec §5.14.4 표 [확인] (집중 25·짧은 휴식 5·긴 휴식 15·긴 휴식 주기 4·자동 연속 최대 4·하루 목표 4, 자동 휴식/다음 집중/화면 켜 두기 꺼짐).
-- 넣지 않는 키: flipToStart(기본값 없음), showCompleted·calendar·quickDate·quickAddBar(00 §10 클라이언트 정책), smartListVisibility(키 없음 = 보이기, §7.4).
create or replace function app_internal.policy_default_settings() returns jsonb
language sql immutable as $$
  select jsonb_build_object(
    'smartTimes', jsonb_build_object(
      'morning', '09:00', 'afternoon', '13:00', 'evening', '17:00', 'night', '20:00'),
    'focus', jsonb_build_object(
      'focusMinutes', 25, 'shortBreakMinutes', 5, 'longBreakMinutes', 15, 'longBreakEvery', 4,
      'autoStartBreak', false, 'autoStartNextFocus', false, 'maxAutoRounds', 4, 'dailyGoal', 4,
      'keepScreenOn', false)
  )
$$;

-- ---------------------------------------------------------------------------
-- T1 — 모든 테이블 (00 §4 T1). 넣을 때 version = 1, 고칠 때마다 changed_at 갱신 + version + 1 + updated_at 갱신.
-- updated_at 을 그대로 두는 경우: (가) tasks 에서 is_collapsed 만 바뀜, (나) RPC 가 app.keep_updated_at = 'on' 을 켬.
-- changed_at 은 clock_timestamp() (같은 트랜잭션 안에서도 앞서가게 한다).
-- 트리거 이름 zz_t1_touch: 같은 테이블의 다른 BEFORE 트리거 뒤에 돈다.
-- ---------------------------------------------------------------------------
create or replace function app_internal.t1_touch() returns trigger
language plpgsql
as $$
declare
  v_keep boolean;
begin
  if tg_op = 'INSERT' then
    new.version := 1;
    new.changed_at := clock_timestamp();
    return new;
  end if;

  new.version := old.version + 1;
  new.changed_at := clock_timestamp();
  v_keep := coalesce(current_setting('app.keep_updated_at', true), '') = 'on';

  if not v_keep and tg_table_name = 'tasks' then
    if new.is_collapsed is distinct from old.is_collapsed
       and (to_jsonb(new) - 'is_collapsed' - 'updated_at' - 'changed_at' - 'version')
         = (to_jsonb(old) - 'is_collapsed' - 'updated_at' - 'changed_at' - 'version') then
      v_keep := true;
    end if;
  end if;

  if v_keep then
    new.updated_at := old.updated_at;
  else
    new.updated_at := clock_timestamp();
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 테이블 (00 §2.2). 공통 열: id, user_id, created_at, updated_at, changed_at, version (Q22 의 예외는 plan_limits).
-- ---------------------------------------------------------------------------

-- §4.1 사용자 프로필. 사용자당 한 행 (Q22: id 와 user_id 를 둘 다 두고 user_id 는 유일).
create table public.profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  display_name text,
  constraint profiles_user_id_key unique (user_id)
);

-- §4.1 권한. 클라이언트는 직접 쓰지 못한다 (R15 로만, 단계 3 의 권한). pro_expires_at 은 비워 둔다 (00 §2.2).
create table public.entitlements (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  plan text not null default 'free' check (plan in ('free', 'pro')),
  pro_expires_at timestamptz,
  month_grid_trial_ends_at timestamptz,
  constraint entitlements_user_id_key unique (user_id)
);

-- §4.1 한도. 키 = plan, id·user_id 는 없다 (Q22 임시 처리). 첨부 크기·형식은 값을 정하지 않아 null (Q20).
create table public.plan_limits (
  plan text primary key check (plan in ('free', 'pro')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  max_lists integer not null,
  max_tasks_per_list integer not null,
  max_checklist_items integer not null,
  max_uploads_per_day integer not null,
  max_reminders integer not null,
  max_attachments integer not null,
  max_subtask_depth integer not null,
  max_attachment_bytes bigint,
  allowed_attachment_mime text[]
);

-- §4.12 설정. 사용자당 한 행.
create table public.user_settings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  data jsonb not null default '{}'::jsonb,
  constraint user_settings_user_id_key unique (user_id)
);

-- §4.3 목록 그룹 (그룹 안에 그룹은 없다).
create table public.list_groups (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  name text not null,
  sort_order double precision not null default 0
);

-- §4.2 목록. 새 목록 기본값 sort_by = custom, group_by = none, smart_list_mode = 1 〔바뀔 수 있음: §5.11.9, §7.5 앱에서 확인 필요〕 (00 §9).
create table public.lists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  name text not null,
  color text,
  group_id uuid references public.list_groups (id) on delete set null,
  is_closed boolean not null default false,
  is_inbox boolean not null default false,
  view_mode text not null default 'list',
  smart_list_mode integer not null default 1 check (smart_list_mode between 1 and 3),
  group_by text not null default 'none',
  sort_by text not null default 'custom',
  sort_dir text not null default 'asc',
  sort_order double precision not null default 0
);
-- 사용자당 is_inbox 는 하나 (부분 유일 인덱스, 00 §2.2).
create unique index lists_one_inbox_per_user on public.lists (user_id) where is_inbox;

-- §4.4 태그. 키 = (user_id, 이름을 소문자로 바꾼 값). 앞뒤 공백 제거, 중첩 없음.
create table public.tags (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  name text not null check (name = btrim(name) and name <> ''),
  color text,
  sort_order double precision not null default 0
);
create unique index tags_user_lower_name on public.tags (user_id, lower(name));

-- §4.5 할 일 (00 §2.3). tasks.list_id 에는 외래 키를 걸지 않는다: R7 이 목록을 지워도 휴지통 할 일은
-- list_id 를 남기고 R5 가 「원래 목록이 없으면 받은편지함」을 판정해야 해서다. 내 행을 가리키는지는 RLS/트리거가 판정한다.
create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  -- 식별·연결
  list_id uuid not null,
  parent_id uuid references public.tasks (id) on delete set null,
  repeat_origin_id uuid references public.tasks (id) on delete set null,
  -- 내용
  title text not null default '',
  content text not null default '',
  kind text not null default 'text' check (kind in ('text', 'checklist', 'note')),
  tags text[] not null default '{}',
  priority integer not null default 0 check (priority in (0, 1, 3, 5)),
  progress integer not null default 0 check (progress between 0 and 100),
  -- 일정: 시작·마감은 「벽시계 시각 + time_zone」 한 쌍 (00 §2.3 시각 저장)
  start_local timestamp,
  due_local timestamp,
  time_zone text,
  is_all_day boolean not null default false,
  is_floating boolean not null default false,
  repeat_rule text,
  repeat_basis text check (repeat_basis in ('due', 'completion', 'dates', 'preset')),
  repeat_first_date timestamp,
  ex_dates date[] not null default '{}',
  reminders text[] not null default '{}',
  next_occurrence_at timestamptz,
  -- 상태
  status text not null default 'open' check (status in ('open', 'completed', 'abandoned')),
  completed_at timestamptz,
  deleted_at timestamptz,
  is_collapsed boolean not null default false,
  pinned_at timestamptz,
  sort_order double precision not null default 0
);
-- 00 §2.3 인덱스
create index tasks_list_status on public.tasks (user_id, list_id, status) where deleted_at is null;
create index tasks_trash on public.tasks (user_id, deleted_at) where deleted_at is not null;
create index tasks_updated on public.tasks (user_id, updated_at);
create index tasks_completed on public.tasks (user_id, completed_at) where completed_at is not null;
create index tasks_start on public.tasks (user_id, start_local);
create index tasks_changed on public.tasks (user_id, changed_at);
create index tasks_tags on public.tasks using gin (tags);
create index tasks_parent on public.tasks (parent_id) where parent_id is not null;

-- §4.6 체크리스트 항목
create table public.checklist_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  task_id uuid not null references public.tasks (id) on delete cascade,
  title text not null default '',
  is_checked boolean not null default false,
  sort_order double precision not null default 0,
  is_all_day boolean not null default false,
  start_local timestamp,
  time_zone text,
  completed_at timestamptz,
  deleted_at timestamptz
);
create index checklist_items_task on public.checklist_items (task_id);

-- §4.7 첨부. 다운로드 주소는 저장하지 않는다 (읽을 때 짧은 서명 주소).
create table public.attachments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  task_id uuid not null references public.tasks (id) on delete cascade,
  file_name text not null,
  mime_type text,
  size bigint,
  description text,
  storage_path text,
  deleted_at timestamptz
);
create index attachments_task on public.attachments (task_id);
create index attachments_user_created on public.attachments (user_id, created_at);

-- §4.8 집중 기록. type 은 API 이름 pomodoro/stopwatch. pomo_state·state 는 spec 처럼 둘 다 둔다.
-- duration_ms 는 계산 열 = end_at − start_at − paused_ms (§5.14.6 4번, 조정 시간은 쓰지 않는다).
create table public.focus_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  task_id uuid references public.tasks (id) on delete set null,
  type text not null check (type in ('pomodoro', 'stopwatch')),
  start_at timestamptz not null,
  end_at timestamptz not null,
  paused_ms bigint not null default 0,
  adjust_ms bigint,
  note text not null default '',
  pomo_state integer,
  state integer not null default 0,
  duration_ms bigint generated always as (
    ((extract(epoch from (end_at - start_at)) * 1000)::bigint - paused_ms)
  ) stored,
  deleted_at timestamptz
);
create index focus_records_end on public.focus_records (user_id, end_at);
create index focus_records_task on public.focus_records (task_id) where task_id is not null;

-- §4.9 집중 구간. 기록을 지우면 같이 지운다.
create table public.focus_segments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  record_id uuid not null references public.focus_records (id) on delete cascade,
  start_at timestamptz not null,
  end_at timestamptz not null,
  task_id uuid references public.tasks (id) on delete set null
);
create index focus_segments_record on public.focus_segments (record_id);

-- §4.10 수동 정렬. 키 = (user_id, view_key, task_id).
create table public.sort_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  view_key text not null,
  task_id uuid not null references public.tasks (id) on delete cascade,
  sort_order double precision not null default 0,
  constraint sort_orders_key unique (user_id, view_key, task_id)
);

-- §4.11 고정. type 은 §7.5 의 네 가지만 (Q11 의 8·9 는 E1). ref_id 는 특수 목록 문자열 ID(today)·태그 이름·uuid 를 모두 담는다.
create table public.pins (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  position integer not null default 0,
  type text not null check (type in ('list', 'listGroup', 'tag', 'smartList')),
  ref_id text not null
);

-- §7.11 영구 삭제 기록(묘비). 행을 실제로 지울 때 T9 가 남긴다. 클라이언트는 읽기만.
create table public.deletions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  version integer not null default 1,
  table_name text not null,
  row_id uuid not null,
  deleted_at timestamptz not null default now()
);
create index deletions_user_changed on public.deletions (user_id, changed_at);

-- 동기화 당겨오기용 (user_id, changed_at) 인덱스 (00 §8.2). tasks 는 위에서 만들었다.
create index list_groups_changed on public.list_groups (user_id, changed_at);
create index lists_changed on public.lists (user_id, changed_at);
create index tags_changed on public.tags (user_id, changed_at);
create index checklist_items_changed on public.checklist_items (user_id, changed_at);
create index attachments_changed on public.attachments (user_id, changed_at);
create index focus_records_changed on public.focus_records (user_id, changed_at);
create index focus_segments_changed on public.focus_segments (user_id, changed_at);
create index sort_orders_changed on public.sort_orders (user_id, changed_at);
create index pins_changed on public.pins (user_id, changed_at);

-- T1 을 15개 테이블에 건다.
do $$
declare
  t text;
begin
  foreach t in array array[
    'profiles', 'entitlements', 'plan_limits', 'user_settings', 'list_groups', 'lists', 'tags', 'tasks',
    'checklist_items', 'attachments', 'focus_records', 'focus_segments', 'sort_orders', 'pins', 'deletions'
  ] loop
    execute format(
      'create trigger zz_t1_touch before insert or update on public.%I for each row execute function app_internal.t1_touch()',
      t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- plan_limits 기본 행 (Q5: seed.sql 대신 마이그레이션에서, 여러 번 돌려도 같은 결과).
-- 한도 운영 값 [확인]: spec §4.1 앱 기본값 (무료 / Pro) 〔바뀔 수 있음: 원본 운영 값 [미확인], 00 §9 한도 운영 값〕.
-- 목록 수 9/299, 목록당 미완료 할 일 99/999, 체크리스트 항목 19/199, 하루 업로드 1/199, 알림 2/5, 첨부 20/20, 하위 깊이 5/5 (§7.4).
-- 첨부 크기·형식은 값이 없어 null (Q20).
-- ---------------------------------------------------------------------------
insert into public.plan_limits as pl (
  plan, max_lists, max_tasks_per_list, max_checklist_items, max_uploads_per_day,
  max_reminders, max_attachments, max_subtask_depth
) values
  ('free', 9, 99, 19, 1, 2, 20, 5),
  ('pro', 299, 999, 199, 199, 5, 20, 5)
on conflict (plan) do update set
  max_lists = excluded.max_lists,
  max_tasks_per_list = excluded.max_tasks_per_list,
  max_checklist_items = excluded.max_checklist_items,
  max_uploads_per_day = excluded.max_uploads_per_day,
  max_reminders = excluded.max_reminders,
  max_attachments = excluded.max_attachments,
  max_subtask_depth = excluded.max_subtask_depth;
