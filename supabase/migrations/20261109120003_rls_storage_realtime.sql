-- 스프린트 1 단계 3 — 행 단위 보안(RLS), 테이블 권한, 첨부 저장소 정책, 실시간 publication.
-- 근거: docs/00-shared-backend.md §3, §8.1. 보안 경계는 RLS 하나뿐이다 (트리거·RPC 검사는 일관성용).

-- ---------------------------------------------------------------------------
-- 테이블 권한: anon 은 아무것도 못 한다. 로그인 사용자는 사용자 데이터 12개 테이블에 읽기·쓰기·지우기,
-- entitlements·plan_limits·deletions 는 읽기만 (쓰기는 R15·T9 만, 00 §3).
-- ---------------------------------------------------------------------------
revoke all on all tables in schema public from anon;
revoke all on all tables in schema public from authenticated;

grant select, insert, update, delete on
  public.profiles, public.user_settings, public.list_groups, public.lists, public.tags, public.tasks,
  public.checklist_items, public.attachments, public.focus_records, public.focus_segments,
  public.sort_orders, public.pins
  to authenticated;
grant select on public.entitlements, public.plan_limits, public.deletions to authenticated;

-- ---------------------------------------------------------------------------
-- RLS 켬 (15개 테이블 전부)
-- ---------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.entitlements enable row level security;
alter table public.plan_limits enable row level security;
alter table public.user_settings enable row level security;
alter table public.list_groups enable row level security;
alter table public.lists enable row level security;
alter table public.tags enable row level security;
alter table public.tasks enable row level security;
alter table public.checklist_items enable row level security;
alter table public.attachments enable row level security;
alter table public.focus_records enable row level security;
alter table public.focus_segments enable row level security;
alter table public.sort_orders enable row level security;
alter table public.pins enable row level security;
alter table public.deletions enable row level security;

-- entitlements·deletions: 내 행 읽기만 (쓰기 정책 없음). plan_limits: 로그인 사용자 읽기만.
create policy entitlements_select on public.entitlements for select to authenticated
  using (user_id = (select auth.uid()));
create policy deletions_select on public.deletions for select to authenticated
  using (user_id = (select auth.uid()));
create policy plan_limits_select on public.plan_limits for select to authenticated
  using (true);

-- ---------------------------------------------------------------------------
-- 사용자 데이터 테이블: 읽기·쓰기·지우기 모두 user_id = 로그인 사용자.
-- 자식·참조 쓰기 검사 (넣기·고치기의 WITH CHECK, 00 §3): 가리키는 행도 내 것이어야 한다.
--   tasks.list_id·parent_id, checklist_items.task_id, attachments.task_id, focus_records.task_id, focus_segments.record_id
--   (계약 밖이지만 같은 약속으로 lists.group_id, tasks.repeat_origin_id, focus_segments.task_id, sort_orders.task_id 도 본다).
-- tasks.parent_id·repeat_origin_id 는 같은 테이블을 가리켜서 정책 안에서 tasks 를 다시 조회하면 Postgres 가
-- "infinite recursion detected in policy" 로 거절한다. 그래서 아래 트리거 t0_refs 가 같은 검사를 한다 (호출자의 RLS 아래에서
-- 내 행만 보이므로 남의 행이면 못 찾고, RLS 위반과 같은 오류 42501 을 올린다).
-- tasks.list_id 는 휴지통 할 일(deleted_at 있음)이 지워진 목록을 가리킬 수 있어(R7, 외래 키 없음) 삭제 표시가 켜진 행은 목록 존재를 보지 않는다.
-- ---------------------------------------------------------------------------
do $$
declare
  r record;
begin
  for r in
    select * from (values
      ('profiles', 'true'),
      ('user_settings', 'true'),
      ('list_groups', 'true'),
      ('tags', 'true'),
      ('pins', 'true'),
      ('lists',
        '(lists.group_id is null or exists (select 1 from public.list_groups g where g.id = lists.group_id and g.user_id = (select auth.uid())))'),
      ('tasks',
        '(tasks.deleted_at is not null or exists (select 1 from public.lists l where l.id = tasks.list_id and l.user_id = (select auth.uid())))'),
      ('checklist_items',
        'exists (select 1 from public.tasks t where t.id = checklist_items.task_id and t.user_id = (select auth.uid()))'),
      ('attachments',
        'exists (select 1 from public.tasks t where t.id = attachments.task_id and t.user_id = (select auth.uid()))'),
      ('focus_records',
        '(focus_records.task_id is null or exists (select 1 from public.tasks t where t.id = focus_records.task_id and t.user_id = (select auth.uid())))'),
      ('focus_segments',
        'exists (select 1 from public.focus_records fr where fr.id = focus_segments.record_id and fr.user_id = (select auth.uid()))'
        || ' and (focus_segments.task_id is null or exists (select 1 from public.tasks t where t.id = focus_segments.task_id and t.user_id = (select auth.uid())))'),
      ('sort_orders',
        'exists (select 1 from public.tasks t where t.id = sort_orders.task_id and t.user_id = (select auth.uid()))')
    ) as v(tbl, refs)
  loop
    execute format(
      'create policy %I on public.%I for select to authenticated using (user_id = (select auth.uid()))',
      r.tbl || '_select', r.tbl);
    execute format(
      'create policy %I on public.%I for insert to authenticated with check (user_id = (select auth.uid()) and %s)',
      r.tbl || '_insert', r.tbl, r.refs);
    execute format(
      'create policy %I on public.%I for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()) and %s)',
      r.tbl || '_update', r.tbl, r.refs);
    execute format(
      'create policy %I on public.%I for delete to authenticated using (user_id = (select auth.uid()))',
      r.tbl || '_delete', r.tbl);
  end loop;
end;
$$;

create or replace function app_internal.t0_refs() returns trigger
language plpgsql as $$
begin
  if new.parent_id is not null
     and (tg_op = 'INSERT' or new.parent_id is distinct from old.parent_id)
     and not exists (select 1 from public.tasks p where p.id = new.parent_id) then
    raise exception 'new row violates row-level security policy for table "tasks"' using errcode = '42501';
  end if;
  if new.repeat_origin_id is not null
     and (tg_op = 'INSERT' or new.repeat_origin_id is distinct from old.repeat_origin_id)
     and not exists (select 1 from public.tasks o where o.id = new.repeat_origin_id) then
    raise exception 'new row violates row-level security policy for table "tasks"' using errcode = '42501';
  end if;
  return new;
end;
$$;
grant execute on function app_internal.t0_refs() to authenticated;

create trigger t0_refs before insert or update of parent_id, repeat_origin_id on public.tasks
  for each row execute function app_internal.t0_refs();

-- ---------------------------------------------------------------------------
-- 저장소: 비공개 버킷 하나, 경로 {user_id}/{task_id}/{attachment_id}. 첫 폴더가 내 ID 일 때만 올리기·읽기·지우기.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('attachments', 'attachments', false)
on conflict (id) do update set public = false;

create policy attachments_objects_select on storage.objects for select to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy attachments_objects_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy attachments_objects_delete on storage.objects for delete to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- ---------------------------------------------------------------------------
-- 실시간 (00 §8.1 「다시 당겨오라」 신호용): plan_limits 를 뺀 14개 테이블. 변경 신호는 RLS 로 걸러진다.
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  foreach t in array array[
    'profiles', 'entitlements', 'user_settings', 'list_groups', 'lists', 'tags', 'tasks', 'checklist_items',
    'attachments', 'focus_records', 'focus_segments', 'sort_orders', 'pins', 'deletions'
  ] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;
