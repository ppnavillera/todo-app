import '../../app/sync_session.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_add/hash_tags.dart';
import '../../core/rules/quick_add/initial_values.dart';
import '../../core/rules/quick_date/quick_date.dart' show DateSpec;
import '../../core/rules/schedule/schedule_draft.dart';
import '../../core/rules/time/wall_clock.dart';
import '../../data/schedule/schedule_save.dart';
import '../quick_date/schedule_actions.dart';
import '../task_detail/tag_widgets.dart' show liveTagNames;
import 'quick_add.dart' show QuickAddDate;

/// 빠른 추가의 날짜 단추가 여는 달력 시트. 처음 값은 이미 고른 일정, 없으면 보기의 초기 날짜([startDay], 종일)다.
QuickAddDate quickAddDate(
  SyncSession session, {
  required DateTime? Function() startDay,
}) => QuickAddDate((context, chosen) {
  final day = startDay();
  return pickScheduleForNewTask(
    context,
    session,
    initial:
        chosen ??
        ScheduleDraft(
          date: day == null
              ? const DateSpec()
              : DateSpec(start: day, isAllDay: true),
        ),
  );
});

/// 빠른 추가에서 한 건 만든다 (spec §5.7, F2·F5 3, 4B-2 계약 단계 3·4). 만든 할 일의 ID, 거절하면 null (빈 제목·공백만이면 만들지 않는다, Q34).
///
/// - [initial]: 호출한 보기가 채운 목록·날짜·태그. 날짜가 있으면 종일 일정(`start_local` = 그 날 00:00, 마감 없음)과 기기 시간대 이름을 같이 넣는다 (00 §8.4, `AppTimeZones.timeZoneForNewSchedule`).
/// - 제목 속 `#이름` 은 **기존 태그와 같을 때만** 떼어 `tags` 로 옮긴다 (`extractHashTags`, A18). 호출 화면의 태그와는 중복 없이 합친다.
/// - [parentId] 가 있으면 하위 할 일이다 (같은 목록·노트 아님은 호출하는 쪽이 [initial]·종류로 정한다). 서버 T4·T5 가 나중에 거절하면 로컬 행을 되돌린다 (`revertOnReject`).
/// - [schedule] 은 날짜 시트에서 고른 일정이다. 있으면 [initial] 의 날짜 대신 그것을 넣는다 (빈 일정이면 날짜 없음, A23).
/// - [taskId] 를 주면 그 ID 로 만든다 (`QuickAddSubmit`).
/// - [sortOrder] 를 주면 그 값, 아니면 [atTop] 이 목록 맨 위 (Q83 4).
///
/// 연달아 부르면 부른 순서로 만든다: 앞의 것이 일정의 시간대를 기다리는 사이 뒤의 것이 앞지르지 않는다. 인자는 부른 순간의 값이다.
Future<String?> createFromQuickAdd(
  SyncSession session,
  String text, {
  required QuickAddInitial initial,
  String? parentId,
  double? sortOrder,
  bool atTop = true,
  ScheduleDraft? schedule,
  String? taskId,
}) {
  final before = _last[session] ?? Future<void>.value();
  final result = before.then(
    (_) => _create(
      session,
      text,
      initial: initial,
      parentId: parentId,
      sortOrder: sortOrder,
      atTop: atTop,
      schedule: schedule,
      taskId: taskId,
    ),
  );
  _last[session] = result.then<void>((_) {}, onError: (Object _) {});
  session.trackClosing(_last[session]!); // 만드는 중에 세션이 끝나면 끝난 뒤에 DB 를 닫는다
  return result;
}

/// 세션마다 마지막으로 만들고 있는 것.
final Expando<Future<void>> _last = Expando('quickAddLast');

Future<String?> _create(
  SyncSession session,
  String text, {
  required QuickAddInitial initial,
  required String? parentId,
  required double? sortOrder,
  required bool atTop,
  required ScheduleDraft? schedule,
  required String? taskId,
}) async {
  if (quickInputBlockBlankTitle && text.trim().isEmpty) {
    return null;
  }
  final existing = liveTagNames(await session.store.allRows('tags'));
  final parsed = extractHashTags(
    text,
    existingTags: existing,
    baseTags: initial.tags,
  );
  final startDay = schedule == null ? initial.startDay : null;
  final picked = schedule == null || schedule.date.start == null
      ? const <String, Object?>{}
      : newScheduleColumns(
          schedule,
          appZoneName: await session.timeZones.timeZoneForNewSchedule(),
          now: session.clock.now(),
          deviceZone: session.timeZones.zones.deviceZone,
        );
  final created = await session.engine.createTask(
    parsed.title,
    id: taskId,
    listId: initial.listId,
    atTop: sortOrder == null && atTop,
    sortOrder: sortOrder,
    parentId: parentId,
    tags: parsed.tags,
    startLocal: startDay == null ? null : formatWall(startDay),
    isAllDay: startDay == null ? null : true,
    timeZone: startDay == null
        ? null
        : await session.timeZones.timeZoneForNewSchedule(),
    schedule: picked,
    revertOnReject: parentId != null,
  );
  if (created != null && schedule != null) {
    await rememberReminders(session, schedule);
  }
  return created;
}
