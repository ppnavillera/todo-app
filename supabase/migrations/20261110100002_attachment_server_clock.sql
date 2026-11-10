-- 평가 F2 보완 (이미 반영한 20261109120004 는 고치지 않고 새 파일로 고친다) + 권장 수정 1·2.
--
-- F2: 하루 업로드를 세는 created_at 은 클라이언트가 값을 정할 수 있는 열이라 한도가 뚫린다.
-- Q21 (2) 임시 처리는 「서버 시각 기준 지난 24시간」이다. 00 §2 에 없는 열을 만들지 않고, 첨부의 created_at 을
-- 서버 시각으로 정한다: 넣을 때 보낸 값을 무시하고 서버 시각을 쓰고, 고칠 때는 바꾸지 못하게 원래 값을 유지한다.
-- (첨부는 행을 먼저 넣고 파일을 올리므로 온라인에서만 만들어진다, 00 §5.3. 00 §2.1 의 created_at 「사용자에게 보이는 생성 시각」이 첨부에서는
-- 서버 시각이다 — open-questions Q27 (10).)
create or replace function app_internal.t6_attachment_clock() returns trigger
language plpgsql as $$
begin
  if tg_op = 'INSERT' then
    new.created_at := clock_timestamp();
  else
    new.created_at := old.created_at;
  end if;
  return new;
end;
$$;

create trigger t6_attachment_clock before insert or update on public.attachments
  for each row execute function app_internal.t6_attachment_clock();

-- T6 첨부 한도 (본문은 20261109120004 와 같다). 00 §9 무료 하루 업로드 검사 위치 [미확인] spec §5.8 — 지금은 첨부 넣을 때 T6 〔바뀔 수 있음: T6〕.
-- 할 일당 첨부 수는 유효 첨부(deleted_at null)만, 하루 업로드는 지난 24시간(서버가 정한 created_at)에 만든 행을 삭제 표시 여부와 상관없이 센다 (Q21 (2) 임시).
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

  if new.deleted_at is null then
    select count(*)::integer into v_cur
    from public.attachments a where a.task_id = new.task_id and a.deleted_at is null;
    if v_cur + 1 > v_lim.max_attachments then
      perform app_internal.fail('LIMIT_EXCEEDED',
        jsonb_build_object('limit', v_lim.max_attachments, 'attempted', v_cur + 1));
    end if;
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
grant execute on function app_internal.t6_attachment_clock() to authenticated;

-- ---------------------------------------------------------------------------
-- 권장 2 — 서버 정책 상수 한곳 (계약 J2). 정책 상수 함수는 app_internal.policy_* 이고 정의는 20261109120001(월 격자 체험·집중 최소 시간·5분 관문·
-- 스톱워치 12시간·업로드 구간·받은편지함 이름·설정 기본값)과 20261109120012(부모 후보 검색 개수)에 나뉘어 있다. 반영한 파일을 고치지 못해
-- 여기서 부모 후보 검색 개수를 같은 값으로 다시 정의하고, 모든 policy_* 에 §·표시를 함수 주석(comment on function)으로 모은다.
-- ---------------------------------------------------------------------------
create or replace function app_internal.policy_search_default_limit() returns integer
language sql immutable as $$ select 20 $$;
create or replace function app_internal.policy_search_max_limit() returns integer
language sql immutable as $$ select 100 $$;

comment on function app_internal.policy_month_grid_trial() is '00 §9 월 격자 체험 기간 7일 [미확인] spec §5.13.4 〔바뀔 수 있음〕';
comment on function app_internal.policy_min_focus_minutes() is '00 §9 집중 시간 5분 미만 보정 [확인] spec §5.14.4 (상한 없음 [미확인] 〔바뀔 수 있음〕)';
comment on function app_internal.policy_focus_gate_ms() is 'spec §5.14.6 5분 관문 [확인]';
comment on function app_internal.policy_stopwatch_cap_ms() is 'spec §5.14.7 스톱워치 구간 합 12시간 상한 [확인]';
comment on function app_internal.policy_upload_window() is '하루 업로드의 「하루」= 서버 시각 기준 지난 24시간, Q21 (2) 임시 [미확인] spec §5.8 〔바뀔 수 있음: T6〕';
comment on function app_internal.policy_inbox_name() is '받은편지함 이름, spec §5.11.12·§6 (가입 때 만든다, T8)';
comment on function app_internal.policy_default_settings() is 'T8 user_settings 기본값 spec §4.12·§5.14.4·§7.4 [확인], 값이 없는 키는 넣지 않는다';
comment on function app_internal.policy_search_default_limit() is '부모 후보 검색 기본 개수 20: spec §7.6 GET /tasks/search 예시 limit=20 [미확인] 〔바뀔 수 있음〕';
comment on function app_internal.policy_search_max_limit() is '부모 후보 검색 상한 100: 명세에 없는 새 값 (Q27 (11)) [미확인] 〔바뀔 수 있음〕';
