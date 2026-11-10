-- 스프린트 1 — 테이블·열·제약·기본 행 (ITEM-004~006). Q4: begin … finish … rollback 형태의 pgTAP.
begin;
select plan(71);

-- ---------------------------------------------------------------------------
-- 00 §2.2 테이블 15개
-- ---------------------------------------------------------------------------
select has_table('public', t, '00 §2.2 테이블 ' || t || ' 가 있다')
from unnest(array[
  'profiles', 'entitlements', 'plan_limits', 'user_settings', 'list_groups', 'lists', 'tags', 'tasks',
  'checklist_items', 'attachments', 'focus_records', 'focus_segments', 'sort_orders', 'pins', 'deletions'
]) as t;

-- 00 §2.1 공통 열 6개. plan_limits 는 id·user_id 가 없고 키가 plan (Q22 임시 처리)
select is(
  (select count(*)::int from information_schema.columns c
    where c.table_schema = 'public' and c.table_name = t
      and c.column_name in ('id', 'user_id', 'created_at', 'updated_at', 'changed_at', 'version')),
  6,
  '00 §2.1 공통 열 6개가 ' || t || ' 에 있다'
)
from unnest(array[
  'profiles', 'entitlements', 'user_settings', 'list_groups', 'lists', 'tags', 'tasks',
  'checklist_items', 'attachments', 'focus_records', 'focus_segments', 'sort_orders', 'pins', 'deletions'
]) as t;

select is(
  (select count(*)::int from information_schema.columns c
    where c.table_schema = 'public' and c.table_name = 'plan_limits'
      and c.column_name in ('plan', 'created_at', 'updated_at', 'changed_at', 'version')),
  5,
  '00 §2.1 Q22 plan_limits 는 키 plan 과 시각·버전 열만 둔다 (id·user_id 없음)'
);

-- 00 §2.2·§2.3 열 이름이 00 과 같고 00 에 없는 열이 없다
select columns_are('public', 'profiles', array['id','user_id','created_at','updated_at','changed_at','version','display_name'],
  '00 §2.2 profiles 열');
select columns_are('public', 'entitlements', array['id','user_id','created_at','updated_at','changed_at','version','plan','pro_expires_at','month_grid_trial_ends_at'],
  '00 §2.2 entitlements 열');
select columns_are('public', 'plan_limits', array['plan','created_at','updated_at','changed_at','version','max_lists','max_tasks_per_list','max_checklist_items','max_uploads_per_day','max_reminders','max_attachments','max_subtask_depth','max_attachment_bytes','allowed_attachment_mime'],
  '00 §2.2 plan_limits 열 (첨부 크기·형식은 Q20)');
select columns_are('public', 'user_settings', array['id','user_id','created_at','updated_at','changed_at','version','data'],
  '00 §2.2 user_settings 열');
select columns_are('public', 'list_groups', array['id','user_id','created_at','updated_at','changed_at','version','name','sort_order'],
  '00 §2.2 list_groups 열');
select columns_are('public', 'lists', array['id','user_id','created_at','updated_at','changed_at','version','name','color','group_id','is_closed','is_inbox','view_mode','smart_list_mode','group_by','sort_by','sort_dir','sort_order'],
  '00 §2.2 lists 열');
select columns_are('public', 'tags', array['id','user_id','created_at','updated_at','changed_at','version','name','color','sort_order'],
  '00 §2.2 tags 열');
select columns_are('public', 'tasks', array['id','user_id','created_at','updated_at','changed_at','version',
  'list_id','parent_id','repeat_origin_id','title','content','kind','tags','priority','progress',
  'start_local','due_local','time_zone','is_all_day','is_floating','repeat_rule','repeat_basis','repeat_first_date','ex_dates','reminders','next_occurrence_at',
  'status','completed_at','deleted_at','is_collapsed','pinned_at','sort_order'],
  '00 §2.3 tasks 열');
select columns_are('public', 'checklist_items', array['id','user_id','created_at','updated_at','changed_at','version','task_id','title','is_checked','sort_order','is_all_day','start_local','time_zone','completed_at','deleted_at'],
  '00 §2.2 checklist_items 열');
select columns_are('public', 'attachments', array['id','user_id','created_at','updated_at','changed_at','version','task_id','file_name','mime_type','size','description','storage_path','deleted_at'],
  '00 §2.2 attachments 열');
select columns_are('public', 'focus_records', array['id','user_id','created_at','updated_at','changed_at','version','task_id','type','start_at','end_at','paused_ms','adjust_ms','note','pomo_state','state','duration_ms','deleted_at'],
  '00 §2.2 focus_records 열');
select columns_are('public', 'focus_segments', array['id','user_id','created_at','updated_at','changed_at','version','record_id','start_at','end_at','task_id'],
  '00 §2.2 focus_segments 열');
select columns_are('public', 'sort_orders', array['id','user_id','created_at','updated_at','changed_at','version','view_key','task_id','sort_order'],
  '00 §2.2 sort_orders 열');
select columns_are('public', 'pins', array['id','user_id','created_at','updated_at','changed_at','version','position','type','ref_id'],
  '00 §2.2 pins 열');
select columns_are('public', 'deletions', array['id','user_id','created_at','updated_at','changed_at','version','table_name','row_id','deleted_at'],
  '00 §2.2 deletions 열');

-- ---------------------------------------------------------------------------
-- 사용자 한 명 (T8 이 받은편지함을 만든다)
-- ---------------------------------------------------------------------------
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-schema@test.local');

create function pg_temp.err(p_sql text) returns text language plpgsql as $$
declare v_state text; v_msg text; v_detail text;
begin
  execute p_sql;
  return 'OK';
exception when others then
  get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text, v_detail = pg_exception_detail;
  return v_state || '|' || v_msg || '|' || coalesce(v_detail, '');
end $$;

-- ---------------------------------------------------------------------------
-- spec §4.5 priority [확인]: 0·1·3·5 허용, 2 거절 (4, −1, 6 도)
-- ---------------------------------------------------------------------------
select is(
  pg_temp.err(format(
    'insert into public.tasks (user_id, list_id, priority) values (%L, (select id from public.lists where user_id = %L and is_inbox), %s)',
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', p)),
  'OK',
  '§4.5 priority 0·1·3·5 허용: ' || p)
from unnest(array[0, 1, 3, 5]) as p;

select is(
  left(pg_temp.err(format(
    'insert into public.tasks (user_id, list_id, priority) values (%L, (select id from public.lists where user_id = %L and is_inbox), %s)',
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', p)), 5),
  '23514',
  '§4.5 priority 2 거절 (4, −1, 6 도): ' || p)
from unnest(array[2, 4, -1, 6]) as p;

-- ---------------------------------------------------------------------------
-- 열 제약 (00 §2.3, §2.2)
-- ---------------------------------------------------------------------------
select is(left(pg_temp.err($$insert into public.tasks (user_id, list_id, status) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', gen_random_uuid(), 'done')$$), 5),
  '23514', '00 §2.3 tasks.status 는 open/completed/abandoned 만');
select is(left(pg_temp.err($$insert into public.tasks (user_id, list_id, kind) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', gen_random_uuid(), 'memo')$$), 5),
  '23514', '00 §2.3 tasks.kind 는 text/checklist/note 만');
select is(left(pg_temp.err($$insert into public.tasks (user_id, list_id, repeat_basis) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', gen_random_uuid(), 'x')$$), 5),
  '23514', '00 §2.3 tasks.repeat_basis 는 due/completion/dates/preset 또는 null');
select is(pg_temp.err($$insert into public.tasks (user_id, list_id, repeat_basis) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox), 'preset')$$),
  'OK', '00 §2.3 tasks.repeat_basis preset 허용');
select is(left(pg_temp.err($$insert into public.lists (user_id, name, smart_list_mode) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'x', 4)$$), 5),
  '23514', '00 §2.2 lists.smart_list_mode 는 1~3 만');
select is(left(pg_temp.err($$insert into public.pins (user_id, type, ref_id) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'filter', 'x')$$), 5),
  '23514', '00 §2.2 pins.type 은 list/listGroup/tag/smartList 네 가지만 (Q11 의 8·9 는 E1)');
select is(pg_temp.err($$insert into public.pins (user_id, type, ref_id) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'smartList', 'today')$$),
  'OK', '00 §2.2 pins.ref_id 는 text 라 특수 목록 문자열 ID(today)를 담는다');

-- lists 기본값 〔바뀔 수 있음: §5.11.9, §7.5〕 sort_by custom, group_by none, smart_list_mode 1, view_mode list
select is(
  (select sort_by || ',' || group_by || ',' || smart_list_mode || ',' || view_mode || ',' || sort_dir
     from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox),
  'custom,none,1,list,asc',
  '00 §9 새 목록 기본값: 정렬 사용자 지정, 그룹 없음, 스마트 목록 표시 1, 보기 list');

-- 사용자당 is_inbox 하나 (부분 유일 인덱스), tags 키, sort_orders 키
select set_config('app.provisioning', 'on', true);
select is(left(pg_temp.err($$insert into public.lists (user_id, name, is_inbox) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'x', true)$$), 5),
  '23505', '00 §2.2 사용자당 is_inbox 는 하나');
select set_config('app.provisioning', 'off', true);
insert into public.tags (user_id, name) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'Work');
select is(left(pg_temp.err($$insert into public.tags (user_id, name) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'work')$$), 5),
  '23505', '00 §2.2 tags 키 = (user_id, 소문자 이름)');
insert into public.tasks (id, user_id, list_id) values
  ('11111111-1111-4111-8111-111111111111', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.lists where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and is_inbox));
insert into public.sort_orders (user_id, view_key, task_id) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'pinned', '11111111-1111-4111-8111-111111111111');
select is(left(pg_temp.err($$insert into public.sort_orders (user_id, view_key, task_id) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'pinned', '11111111-1111-4111-8111-111111111111')$$), 5),
  '23505', '00 §2.2 sort_orders 키 = (user_id, view_key, task_id)');

-- tasks.list_id 에는 외래 키가 없다 (R7 이 목록을 지워도 휴지통 할 일은 list_id 를 남김)
select is(
  (select count(*)::int from pg_constraint
    where conrelid = 'public.tasks'::regclass and contype = 'f' and confrelid = 'public.lists'::regclass),
  0, '00 §2.3 tasks.list_id 에는 외래 키를 걸지 않는다 (R5 가 원래 목록이 없는 경우를 판정)');

-- focus_records.duration_ms 계산 열 = end_at − start_at − paused_ms (§5.14.6 4번 예: 14:27:10 종료, 2분 10초 일시정지 → 25분)
insert into public.focus_records (id, user_id, type, start_at, end_at, paused_ms)
values ('22222222-2222-4222-8222-222222222222', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'pomodoro',
  '2026-10-21 14:00:00+09', '2026-10-21 14:27:10+09', 130000);
select is((select duration_ms::text from public.focus_records where id = '22222222-2222-4222-8222-222222222222'),
  '1500000', '§5.14.6 duration_ms 계산 열: 14:00~14:27:10, 일시정지 2분 10초 → 1500000');

-- 00 §2.3 인덱스
select is(
  (select count(*)::int from pg_indexes where schemaname = 'public' and indexname in (
    'tasks_list_status', 'tasks_trash', 'tasks_updated', 'tasks_completed', 'tasks_start', 'tasks_changed', 'tasks_tags')),
  7, '00 §2.3 tasks 인덱스 일곱 개 (목록·상태, 휴지통, 수정 시각, 완료, 시작, 변경, 태그 GIN)');

-- ---------------------------------------------------------------------------
-- spec §4.1 한도 [확인] — plan_limits 기본 행 (Q5: 마이그레이션에서 insert … on conflict)
-- 무료 / Pro: 목록 수 9/299, 목록당 할 일 99/999, 체크리스트 19/199, 하루 업로드 1/199, 알림 2/5, 첨부 20/20, 깊이 5/5
-- ---------------------------------------------------------------------------
select is(
  (select max_lists || ',' || max_tasks_per_list || ',' || max_checklist_items || ',' || max_uploads_per_day || ',' ||
          max_reminders || ',' || max_attachments || ',' || max_subtask_depth
     from public.plan_limits where plan = 'free'),
  '9,99,19,1,2,20,5',
  '§4.1 plan_limits free: 목록 9, 할 일 99, 체크리스트 19, 하루 업로드 1, 알림 2, 첨부 20, 깊이 5');
select is(
  (select max_lists || ',' || max_tasks_per_list || ',' || max_checklist_items || ',' || max_uploads_per_day || ',' ||
          max_reminders || ',' || max_attachments || ',' || max_subtask_depth
     from public.plan_limits where plan = 'pro'),
  '299,999,199,199,5,20,5',
  '§4.1 plan_limits pro: 목록 299, 할 일 999, 체크리스트 199, 하루 업로드 199, 알림 5, 첨부 20, 깊이 5');
select is((select count(*)::int from public.plan_limits), 2, '§4.1 plan_limits 는 free·pro 두 행');
select ok(
  (select max_attachment_bytes is null and allowed_attachment_mime is null from public.plan_limits where plan = 'free'),
  'Q20 첨부 크기·형식 열은 값을 정하지 않아 null');

select * from finish();
rollback;
