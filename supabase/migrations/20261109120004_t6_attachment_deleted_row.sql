-- T6 보완 (이미 반영한 20261109120002 는 고치지 않고 새 파일로 고친다).
-- 이미 삭제 표시가 켜진 첨부 행을 넣을 때는 할 일당 「유효 첨부 수」(spec §5.8 [확인])에 더하지 않는다.
-- 하루 업로드는 올린 사실이 있으므로 삭제 표시 행도 센다 (Q21 (2) 임시 처리, 바뀌지 않음).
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
