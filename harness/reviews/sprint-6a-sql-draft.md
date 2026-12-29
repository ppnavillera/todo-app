# 6A 서버 변경 초안 (반영하지 않음)

2026-12-29. **돌려 보지 않았다.** `supabase/migrations/` 에 넣지 않았다. 반영은 사람이 승인한 뒤 `db-push-test.sh` 로만 한다. 방향은 `decisions-6.md` 에서 승인됐고, SQL 과 되돌리는 방법을 보인 뒤 DB 반영을 다시 묻기로 했다.

앱의 6A-1 저장 경로는 이 변경 없이 돈다.

## 1. 외래 키 인덱스 3개 (서버1, 2026-12-24 사람 결정)

```sql
create index tasks_repeat_origin on public.tasks (repeat_origin_id) where repeat_origin_id is not null;
create index focus_segments_task on public.focus_segments (task_id) where task_id is not null;
create index sort_orders_task on public.sort_orders (task_id) where task_id is not null;
```

되돌리기 (자료는 바뀌지 않는다)

```sql
drop index public.tasks_repeat_origin;
drop index public.focus_segments_task;
drop index public.sort_orders_task;
```

시험 (`supabase/tests/15_fk_indexes.sql` 안)

```sql
begin;
select plan(3);
select has_index('public', 'tasks', 'tasks_repeat_origin', '서버1 repeat_origin_id 인덱스');
select has_index('public', 'focus_segments', 'focus_segments_task', '서버1 focus_segments.task_id 인덱스');
select has_index('public', 'sort_orders', 'sort_orders_task', '서버1 sort_orders.task_id 인덱스');
select * from finish();
rollback;
```

## 2. 서버2 `purge_tasks` 에 기대 version

SQL, 되돌리는 방법, 시험 목록, 남는 한계는 `harness/reviews/decisions-6.md` 5장의 것을 그대로 쓴다. 바꾼 것이 없다. 처음 쓰는 곳은 6A-2 의 되돌리기(D12-5)라 6A-1 은 기다리지 않는다.

6A-1 에서 새로 생긴 점: `deleteWithoutUndo`(「안내 끔」 삭제, 부르는 화면 없음)는 version 없이 `p_skip_trash` 를 보낸다. 서버2 를 반영하면 `p_expected_versions` 를 함께 보내게 고친다.

## 3. 남은 SQL

- D12(`open` + 원래 값 → `completed_at` 이 비고 `p_skip_trash` 로 사본 삭제, 옮긴 부모 되돌림) 확인 시험은 6A-2 에서 쓴다.
- 반복 닫기 거절(`decisions-6.md` 4.1·4.2)은 6A-2 전.
