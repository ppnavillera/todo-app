-- 스프린트 1 — R11 save_focus_record, R12 rename_tag·delete_tag, R13 put_pins, R14 search_parent_candidates (ITEM-032~035).
-- Q4: begin … finish … rollback 형태의 pgTAP. 시각은 모두 명시한다 (시계를 읽지 않는다).
begin;
select plan(58);

insert into auth.users (id, email) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a-focus@test.local');

create function pg_temp.err(p_sql text) returns text language plpgsql as $$
declare v_state text; v_msg text; v_detail text;
begin
  execute p_sql;
  return 'OK';
exception when others then
  get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text, v_detail = pg_exception_detail;
  return v_state || '|' || v_msg || '|' || coalesce(v_detail, '');
end $$;

create function pg_temp.login(p_uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', p_uid::text, true);
  perform set_config('role', 'authenticated', true);
end $$;

create temp table res (k text, v jsonb);
grant all on res to public;

insert into public.lists (id, user_id, name) values ('f5000000-0000-4000-8000-0000000000a1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '목록');
insert into public.tasks (id, user_id, list_id, title) values
  ('f5000000-0000-4000-8000-0000000000b1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '할 일 A'),
  ('f5000000-0000-4000-8000-0000000000b2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '할 일 B');
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

-- ===========================================================================
-- R11 — spec §5.14.6 예 (14:00 시작, 14:27:10 종료, 일시정지 2분 10초 → 기록 길이 25분)
-- ===========================================================================
insert into res select 'ex', public.save_focus_record('f5000000-0000-4000-8000-000000000001', 'pomodoro', '2026-10-21 14:00:00+09', '2026-10-21 14:27:10+09', 130000, 0, '',
  '[{"startAt": "2026-10-21T14:00:00+09:00", "endAt": "2026-10-21T14:10:00+09:00", "taskId": "f5000000-0000-4000-8000-0000000000b1"},
    {"startAt": "2026-10-21T14:12:10+09:00", "endAt": "2026-10-21T14:27:10+09:00", "taskId": null}]'::jsonb, false, 'Asia/Seoul');
select is((select (v ->> 'valid') || '|' || (v ->> 'durationMs') || '|' || (v ->> 'taskId') from res where k = 'ex'),
  'true|1500000|f5000000-0000-4000-8000-0000000000b1', '§7.10 R11 예: valid true, durationMs 1500000, taskId 는 구간에서 정한 할 일');
select is((select pomo_state || '|' || state || '|' || type from public.focus_records where id = 'f5000000-0000-4000-8000-000000000001'), '1|0|pomodoro',
  '§5.14.6 R11 유효한 뽀모도로는 pomo_state 1, state 0');
select is((select count(*)::int from public.focus_segments where record_id = 'f5000000-0000-4000-8000-000000000001'), 2, '§5.14.6 R11 구간 2개가 저장된다');
select is((select v ->> 'todayTotalMs' from res where k = 'ex'), '1500000', '§7.10 R11 첫 기록의 todayTotalMs 는 그 기록의 길이');

-- 5분 관문: 4분 59초는 저장하지 않고, 정확히 5분은 저장한다
select is(left(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000002', 'pomodoro', '2026-10-21 15:00:00+09', '2026-10-21 15:05:00+09', 0, 0, '',
  '[{"startAt": "2026-10-21T15:00:00+09:00", "endAt": "2026-10-21T15:04:59+09:00", "taskId": null}]'::jsonb, false, null)$$), 21),
  'PT422|FOCUS_TOO_SHORT', '§5.14.6 R11 집중 합 4분 59초는 FOCUS_TOO_SHORT');
select is((select count(*)::int from public.focus_records where id = 'f5000000-0000-4000-8000-000000000002'), 0, '§5.14.6 R11 4분 59초는 저장하지 않는다 (행 없음)');
select is(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000003', 'pomodoro', '2026-10-21 15:00:00+09', '2026-10-21 15:05:00+09', 0, 0, '',
  '[{"startAt": "2026-10-21T15:00:00+09:00", "endAt": "2026-10-21T15:05:00+09:00", "taskId": null}]'::jsonb, false, null)$$),
  'OK', '§5.14.6 R11 집중 합 정확히 5분은 저장된다');
select is((select pomo_state || '|' || state from public.focus_records where id = 'f5000000-0000-4000-8000-000000000003'), '1|0', '§5.14.6 R11 정확히 5분은 유효');

-- discarded 는 행이 생기고 pomo_state 0, state -1, 구간도 저장
insert into res select 'disc', public.save_focus_record('f5000000-0000-4000-8000-000000000004', 'pomodoro', '2026-10-21 16:00:00+09', '2026-10-21 16:25:00+09', 0, 0, '',
  '[{"startAt": "2026-10-21T16:00:00+09:00", "endAt": "2026-10-21T16:25:00+09:00", "taskId": null}]'::jsonb, true, 'Asia/Seoul');
select is((select pomo_state || '|' || state from public.focus_records where id = 'f5000000-0000-4000-8000-000000000004'), '0|-1', '§5.14.6 R11 discarded 는 무효로 저장: pomo_state 0, state −1');
select is((select v ->> 'valid' from res where k = 'disc'), 'false', '§7.10 R11 discarded 응답은 valid false');
select is((select count(*)::int from public.focus_segments where record_id = 'f5000000-0000-4000-8000-000000000004'), 1, '§5.14.6 R11 무효여도 구간은 저장된다 (11번)');

-- 같은 ID: 시작·종료·일시정지·조정만 바뀌고 note·type 은 그대로, 구간은 지우고 다시 넣는다
insert into res select 'x', public.save_focus_record('f5000000-0000-4000-8000-000000000005', 'pomodoro', '2026-10-21 17:00:00+09', '2026-10-21 17:30:00+09', 0, null, '원래 메모',
  '[{"startAt": "2026-10-21T17:00:00+09:00", "endAt": "2026-10-21T17:30:00+09:00", "taskId": null}]'::jsonb, false, null);
insert into res select 'again', public.save_focus_record('f5000000-0000-4000-8000-000000000005', 'stopwatch', '2026-10-21 17:00:00+09', '2026-10-21 17:40:00+09', 60000, 0, '바뀐 메모',
  '[{"startAt": "2026-10-21T17:00:00+09:00", "endAt": "2026-10-21T17:20:00+09:00", "taskId": null},
    {"startAt": "2026-10-21T17:21:00+09:00", "endAt": "2026-10-21T17:40:00+09:00", "taskId": null}]'::jsonb, false, null);
select is((select start_at || '|' || end_at || '|' || paused_ms from public.focus_records where id = 'f5000000-0000-4000-8000-000000000005'),
  '2026-10-21 08:00:00+00|2026-10-21 08:40:00+00|60000', '§5.14.6 R11 같은 ID 로 다시 보내면 시작·종료·일시정지가 덮어써진다');
select is((select note || '|' || type from public.focus_records where id = 'f5000000-0000-4000-8000-000000000005'), '원래 메모|pomodoro', '§5.14.6 R11 note·type 은 그대로다');
select is((select count(*)::int from public.focus_segments where record_id = 'f5000000-0000-4000-8000-000000000005'), 2, '§5.14.6 R11 구간은 모두 지우고 새로 넣는다 (1개 → 2개)');
select is((select v ->> 'note' from res where k = 'again'), '원래 메모', '§7.10 R11 응답의 note 도 저장된 값');

-- A52 (가) 연결 할 일: [A, 없음, B, 없음] → B
insert into res select 'link', public.save_focus_record('f5000000-0000-4000-8000-000000000006', 'pomodoro', '2026-10-21 18:00:00+09', '2026-10-21 18:40:00+09', 0, 0, '',
  '[{"startAt": "2026-10-21T18:00:00+09:00", "endAt": "2026-10-21T18:10:00+09:00", "taskId": "f5000000-0000-4000-8000-0000000000b1"},
    {"startAt": "2026-10-21T18:10:00+09:00", "endAt": "2026-10-21T18:20:00+09:00", "taskId": null},
    {"startAt": "2026-10-21T18:20:00+09:00", "endAt": "2026-10-21T18:30:00+09:00", "taskId": "f5000000-0000-4000-8000-0000000000b2"},
    {"startAt": "2026-10-21T18:30:00+09:00", "endAt": "2026-10-21T18:40:00+09:00", "taskId": null}]'::jsonb, false, null);
select is((select v ->> 'taskId' from res where k = 'link'), 'f5000000-0000-4000-8000-0000000000b2', '§5.14.6 R11 연결 할 일 예 [A, 없음, B, 없음] → 뒤에서부터 보아 B');
insert into res select 'nolink', public.save_focus_record('f5000000-0000-4000-8000-000000000007', 'pomodoro', '2026-10-21 19:00:00+09', '2026-10-21 19:10:00+09', 0, 0, '',
  '[{"startAt": "2026-10-21T19:00:00+09:00", "endAt": "2026-10-21T19:10:00+09:00", "taskId": null}]'::jsonb, false, null);
select is((select v ->> 'taskId' from res where k = 'nolink'), null, '§5.14.6 R11 구간이 모두 대상 없음이면 taskId 는 null');

-- (나) 조정 값이 있으면 구간 합 대신 조정 값으로 5분 관문
select is(left(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000008', 'pomodoro', '2026-10-21 20:00:00+09', '2026-10-21 20:30:00+09', 0, 299000, '',
  '[{"startAt": "2026-10-21T20:00:00+09:00", "endAt": "2026-10-21T20:10:00+09:00", "taskId": null}]'::jsonb, false, null)$$), 21),
  'PT422|FOCUS_TOO_SHORT', '§5.14.6 R11 조정 값 4분 59초 + 구간 합 10분 → FOCUS_TOO_SHORT (조정 값이 구간 합 대신 쓰인다)');
select is(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000009', 'pomodoro', '2026-10-21 20:00:00+09', '2026-10-21 20:30:00+09', 0, 300000, '',
  '[{"startAt": "2026-10-21T20:00:00+09:00", "endAt": "2026-10-21T20:02:00+09:00", "taskId": null}]'::jsonb, false, null)$$),
  'OK', '§5.14.6 R11 조정 값 정확히 5분 + 구간 합 2분 + 기록 길이 30분 → 저장');
select is((select pomo_state || '|' || state from public.focus_records where id = 'f5000000-0000-4000-8000-000000000009'), '1|0', '§5.14.6 R11 그 기록은 유효');
select is(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-00000000000a', 'pomodoro', '2026-10-21 21:00:00+09', '2026-10-21 21:30:00+09', 0, 0, '',
  '[{"startAt": "2026-10-21T21:00:00+09:00", "endAt": "2026-10-21T21:10:00+09:00", "taskId": null}]'::jsonb, false, null)$$),
  'OK', '§5.14.6 R11 adjust_ms 0 은 조정 값 없음으로 보고 구간 합(10분)으로 판정');

-- (다) 관문은 통과했지만 기록 길이(종료 − 시작 − 일시정지)가 5분 미만 → 무효로 저장
insert into res select 'short', public.save_focus_record('f5000000-0000-4000-8000-00000000000b', 'pomodoro', '2026-10-21 22:00:00+09', '2026-10-21 22:05:00+09', 1000, 0, '',
  '[{"startAt": "2026-10-21T22:00:00+09:00", "endAt": "2026-10-21T22:06:00+09:00", "taskId": null}]'::jsonb, false, null);
select is((select pomo_state || '|' || state from public.focus_records where id = 'f5000000-0000-4000-8000-00000000000b'), '0|-1',
  '§5.14.6 R11 구간 합 6분, 기록 길이 4분 59초 → 행이 생기고 pomo_state 0, state −1');
select is((select v ->> 'valid' from res where k = 'short'), 'false', '§5.14.6 R11 기록 길이 5분 미만은 valid false');

-- 스톱워치 (spec §5.14.7)
select is(left(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000020', 'stopwatch', '2026-10-22 10:10:00+09', '2026-10-22 10:00:00+09', 0, 0, '',
  '[{"startAt": "2026-10-22T10:00:00+09:00", "endAt": "2026-10-22T10:10:00+09:00", "taskId": null}]'::jsonb, false, null)$$), 16),
  'PT400|VALIDATION', '§5.14.7 R11 스톱워치 end_at < start_at 은 VALIDATION');
select is(left(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000021', 'stopwatch', '2026-10-22 10:00:00+09', '2026-10-22 10:05:00+09', 0, 0, '',
  '[{"startAt": "2026-10-22T10:00:00+09:00", "endAt": "2026-10-22T10:04:59+09:00", "taskId": null}]'::jsonb, false, null)$$), 21),
  'PT422|FOCUS_TOO_SHORT', '§5.14.7 R11 스톱워치 구간 합 4분 59초는 FOCUS_TOO_SHORT');
insert into res select 'sw', public.save_focus_record('f5000000-0000-4000-8000-000000000022', 'stopwatch', '2026-10-22 10:00:00+09', '2026-10-22 10:05:00+09', 0, 0, '',
  '[{"startAt": "2026-10-22T10:00:00+09:00", "endAt": "2026-10-22T10:05:00+09:00", "taskId": null}]'::jsonb, false, null);
select is((select state || '|' || coalesce(pomo_state::text, 'null') from public.focus_records where id = 'f5000000-0000-4000-8000-000000000022'), '0|null',
  '§5.14.7 R11 스톱워치 정확히 5분은 저장: state 0 고정, pomo_state 는 넣지 않는다');
select is((select v ->> 'valid' from res where k = 'sw'), 'true', '§5.14.7 R11 저장된 스톱워치는 늘 valid true');
select is(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000023', 'stopwatch', '2026-10-23 00:00:00+09', '2026-10-23 13:00:00+09', 0, 0, '',
  '[{"startAt": "2026-10-23T00:00:00+09:00", "endAt": "2026-10-23T13:00:00+09:00", "taskId": null}]'::jsonb, false, null)$$),
  'OK', '§5.14.7 R11 스톱워치 구간 합 13시간도 오류 없이 저장된다 (판정 값은 12시간으로 자름)');
select is((select state::text from public.focus_records where id = 'f5000000-0000-4000-8000-000000000023'), '0', '§5.14.7 R11 13시간 스톱워치도 state 0');
select is(left(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000024', 'weekly', '2026-10-23 00:00:00+09', '2026-10-23 13:00:00+09', 0, 0, '', '[]'::jsonb, false, null)$$), 16),
  'PT400|VALIDATION', '§7.10 R11 type 이 pomodoro/stopwatch 밖이면 VALIDATION');
select is(left(pg_temp.err($$select public.save_focus_record('f5000000-0000-4000-8000-000000000025', 'pomodoro', '2026-10-23 00:00:00+09', '2026-10-23 01:00:00+09', 0, 0, '', '[]'::jsonb, false, 'Mars/Phobos')$$), 16),
  'PT400|VALIDATION', 'Q25 R11 tz 가 IANA 이름이 아니면 VALIDATION');

-- A53 todayTotalMs (Q25 임시 처리)
insert into res select 'd1', public.save_focus_record('f5000000-0000-4000-8000-000000000030', 'pomodoro', '2026-11-01 10:00:00+09', '2026-11-01 10:25:00+09', 0, 0, '',
  '[{"startAt": "2026-11-01T10:00:00+09:00", "endAt": "2026-11-01T10:25:00+09:00", "taskId": null}]'::jsonb, false, 'Asia/Seoul');
insert into res select 'd2', public.save_focus_record('f5000000-0000-4000-8000-000000000031', 'pomodoro', '2026-11-01 11:00:00+09', '2026-11-01 11:06:00+09', 0, 0, '',
  '[{"startAt": "2026-11-01T11:00:00+09:00", "endAt": "2026-11-01T11:06:00+09:00", "taskId": null}]'::jsonb, true, 'Asia/Seoul');
select is((select v ->> 'todayTotalMs' from res where k = 'd2'), '1860000',
  '§7.10 R11 같은 날 끝난 기록 2개(25분 유효 + 6분 무효)의 todayTotalMs 는 두 duration_ms 의 합');
-- 한국 시각 23:30 에 끝난 기록과 다음날 00:10 에 끝난 기록은 tz=Asia/Seoul 에서 서로의 합에 들지 않는다
insert into res select 'k1', public.save_focus_record('f5000000-0000-4000-8000-000000000032', 'pomodoro', '2026-11-05 23:00:00+09', '2026-11-05 23:30:00+09', 0, 0, '',
  '[{"startAt": "2026-11-05T23:00:00+09:00", "endAt": "2026-11-05T23:30:00+09:00", "taskId": null}]'::jsonb, false, 'Asia/Seoul');
insert into res select 'k2', public.save_focus_record('f5000000-0000-4000-8000-000000000033', 'pomodoro', '2026-11-06 00:00:00+09', '2026-11-06 00:10:00+09', 0, 0, '',
  '[{"startAt": "2026-11-06T00:00:00+09:00", "endAt": "2026-11-06T00:10:00+09:00", "taskId": null}]'::jsonb, false, 'Asia/Seoul');
select is((select v ->> 'todayTotalMs' from res where k = 'k1'), '1800000', '§7.10 R11 tz=Asia/Seoul: 23:30 에 끝난 기록의 합은 그날 것만 (30분)');
select is((select v ->> 'todayTotalMs' from res where k = 'k2'), '600000', '§7.10 R11 tz=Asia/Seoul: 다음날 00:10 에 끝난 기록은 앞날 기록과 합쳐지지 않는다 (10분)');
insert into res select 'k3', public.save_focus_record('f5000000-0000-4000-8000-000000000034', 'pomodoro', '2026-11-06 00:20:00+09', '2026-11-06 00:30:00+09', 0, 0, '',
  '[{"startAt": "2026-11-06T00:20:00+09:00", "endAt": "2026-11-06T00:30:00+09:00", "taskId": null}]'::jsonb, false, null);
select is((select v ->> 'todayTotalMs' from res where k = 'k3'), '3000000',
  'Q25 R11 tz 를 주지 않으면 UTC 기준: 11-05 14:30Z·15:10Z·15:30Z 세 기록이 같은 날로 합쳐진다 (30분 + 10분 + 10분)');
update public.focus_records set deleted_at = '2026-11-07 00:00:00+09' where id = 'f5000000-0000-4000-8000-000000000032';
insert into res select 'k4', public.save_focus_record('f5000000-0000-4000-8000-000000000035', 'pomodoro', '2026-11-06 00:40:00+09', '2026-11-06 00:50:00+09', 0, 0, '',
  '[{"startAt": "2026-11-06T00:40:00+09:00", "endAt": "2026-11-06T00:50:00+09:00", "taskId": null}]'::jsonb, false, null);
select is((select v ->> 'todayTotalMs' from res where k = 'k4'), '1800000', 'Q25 R11 삭제 표시된 기록은 합에 들지 않는다 (삭제한 30분을 빼고 10 + 10 + 10분)');
select is((select count(*)::int from public.focus_segments where record_id = 'f5000000-0000-4000-8000-000000000031'), 1,
  '§5.14.6 A52 (마) 무효(discarded)로 저장돼도 구간 행이 들어가고 todayTotalMs 에 반영됐다');

-- ===========================================================================
-- R12 rename_tag / delete_tag (spec §4.4, §7.5)
-- ===========================================================================
reset role;
insert into public.tags (id, user_id, name) values
  ('f5000000-0000-4000-8000-0000000000c1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '업무'),
  ('f5000000-0000-4000-8000-0000000000c2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'Work');
insert into public.tasks (id, user_id, list_id, title, tags) values
  ('f5000000-0000-4000-8000-0000000000d1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '태그 할 일 1', array['업무', '중요']),
  ('f5000000-0000-4000-8000-0000000000d2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '태그 할 일 2', array['업무']);
insert into public.tasks (id, user_id, list_id, title, tags, deleted_at) values
  ('f5000000-0000-4000-8000-0000000000d3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '휴지통의 태그 할 일', array['업무'], now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

select is(left(pg_temp.err($$select public.rename_tag('업무', 'work')$$), 16), 'PT400|VALIDATION', 'Q21 (10) R12 이미 있는 이름(대소문자만 다른 것 포함)으로 바꾸면 VALIDATION');
select is((select name from public.tags where id = 'f5000000-0000-4000-8000-0000000000c1') || '|' || (select tags::text from public.tasks where id = 'f5000000-0000-4000-8000-0000000000d1'),
  '업무|{업무,중요}', 'Q21 (10) R12 그때 아무 행도 바뀌지 않았다');
insert into res select 'rn', public.rename_tag('업무', '회사');
select is((select name from public.tags where id = 'f5000000-0000-4000-8000-0000000000c1'), '회사', '§7.5 R12 tags 행의 이름이 바뀐다');
select is((select tags::text from public.tasks where id = 'f5000000-0000-4000-8000-0000000000d1') || '|' || (select tags::text from public.tasks where id = 'f5000000-0000-4000-8000-0000000000d2'),
  '{회사,중요}|{회사}', '§7.5 R12 모든 할 일의 tags 배열이 같이 바뀐다');
select is((select tags::text from public.tasks where id = 'f5000000-0000-4000-8000-0000000000d3'), '{회사}', '§7.5 R12 휴지통 할 일의 배열도 바뀐다');
select is((select (v ->> 'updatedTaskCount') || '|' || (v -> 'tag' ->> 'name') from res where k = 'rn'), '3|회사', '§7.5 R12 응답: updatedTaskCount 3, tag');
select is(pg_temp.err($$select public.rename_tag('없는태그', '새이름')$$), 'PT404|NOT_FOUND|{}', '§7.5 R12 없는 태그는 NOT_FOUND');
insert into res select 'dl', public.delete_tag('회사');
select is((select count(*)::int from public.tags where id = 'f5000000-0000-4000-8000-0000000000c1'), 0, '§7.5 R12 delete_tag: tags 행이 지워진다');
select is((select tags::text from public.tasks where id = 'f5000000-0000-4000-8000-0000000000d1') || '|' || (select tags::text from public.tasks where id = 'f5000000-0000-4000-8000-0000000000d2'),
  '{중요}|{}', '§7.5 R12 delete_tag: 할 일의 배열에서도 빠진다');
select is((select (v ->> 'updatedTaskCount') from res where k = 'dl'), '3', '§7.5 R12 delete_tag 응답의 updatedTaskCount');

-- ===========================================================================
-- R13 put_pins / R14 search_parent_candidates (spec §4.11, §7.5, F5)
-- ===========================================================================
insert into res select 'pins', public.put_pins('[{"type": "smartList", "id": "today"}, {"type": "list", "id": "f5000000-0000-4000-8000-0000000000a1"}, {"type": "tag", "id": "급함"}]'::jsonb);
select is((select string_agg((e ->> 'type') || ':' || (e ->> 'id'), ',') from res, jsonb_array_elements(v -> 'items') e where k = 'pins'),
  'smartList:today,list:f5000000-0000-4000-8000-0000000000a1,tag:급함', '§4.11 R13 세 항목을 저장하면 같은 순서로 돌아온다');
select is((select string_agg(type || ':' || ref_id, ',' order by "position") from public.pins), 'smartList:today,list:f5000000-0000-4000-8000-0000000000a1,tag:급함',
  '§4.11 R13 pins 테이블에 순서(position)대로 저장된다');
insert into res select 'x', public.put_pins('[{"type": "listGroup", "id": "g1"}]'::jsonb);
select is((select count(*)::int from public.pins), 1, '§4.11 R13 이전 목록은 통째로 바뀐다');
select is(left(pg_temp.err($$select public.put_pins('[{"type": "unknown", "id": "x"}]'::jsonb)$$), 16), 'PT400|VALIDATION', '§7.5 R13 type 이 네 값 밖이면 VALIDATION');
select is((select type from public.pins), 'listGroup', '§7.5 R13 거절되면 이전 고정은 그대로다');
select is(left(pg_temp.err($$select public.put_pins('{"not": "array"}'::jsonb)$$), 16), 'PT400|VALIDATION', '§7.5 R13 배열이 아니면 VALIDATION');

reset role;
insert into public.tasks (id, user_id, list_id, title) values
  ('f5000000-0000-4000-8000-0000000000e1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '보고서 부모'),
  ('f5000000-0000-4000-8000-0000000000e4', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '보고서 다른 할 일');
insert into public.tasks (id, user_id, list_id, title, parent_id) values
  ('f5000000-0000-4000-8000-0000000000e2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '보고서 하위', 'f5000000-0000-4000-8000-0000000000e1');
insert into public.tasks (id, user_id, list_id, title, parent_id) values
  ('f5000000-0000-4000-8000-0000000000e3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '보고서 손자', 'f5000000-0000-4000-8000-0000000000e2');
insert into public.tasks (id, user_id, list_id, title, deleted_at) values
  ('f5000000-0000-4000-8000-0000000000e5', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5000000-0000-4000-8000-0000000000a1', '보고서 휴지통', now());
select pg_temp.login('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into res select 'all', public.search_parent_candidates('보고서');
select is((select count(*)::int from res, jsonb_array_elements(v -> 'items') e where k = 'all'), 4, 'F5 R14 「보고서」로 찾으면 휴지통을 뺀 4개가 나온다');
insert into res select 'ex', public.search_parent_candidates('보고서', 'f5000000-0000-4000-8000-0000000000e1');
select is((select string_agg(e ->> 'title', ',') from res, jsonb_array_elements(v -> 'items') e where k = 'ex' and v is not null and e is not null),
  '보고서 다른 할 일', 'F5 R14 부모를 exclude_id 로 검색하면 자기 자신과 자손(하위·손자)이 결과에 없다');
select is((select count(*)::int from res, jsonb_array_elements(public.search_parent_candidates('보고서', null, 2) -> 'items') e where k = 'all' and e is not null limit 1) > 0, true,
  '§7.6 R14 limit 인자를 받는다');
select is(jsonb_array_length(public.search_parent_candidates('보고서', null, 2) -> 'items'), 2, '§7.6 R14 limit 2 이면 2개만');
select is(jsonb_array_length(public.search_parent_candidates('존재하지 않는 제목') -> 'items'), 0, '§7.6 R14 없는 제목은 빈 배열');

select * from finish();
rollback;
