import '../../app/sync_session.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_add/hash_tags.dart';
import '../../core/rules/quick_add/initial_values.dart';
import '../../core/rules/time/wall_clock.dart';
import '../task_detail/tag_widgets.dart' show liveTagNames;

/// 빠른 추가에서 한 건 만든다 (spec §5.7, F2·F5 3, 4B-2 계약 단계 3·4). 만든 할 일의 ID, 거절하면 null (빈 제목·공백만이면 만들지 않는다, Q34).
///
/// - [initial]: 호출한 보기가 채운 목록·날짜·태그. 날짜가 있으면 종일 일정(`start_local` = 그 날 00:00, 마감 없음)과 기기 시간대 이름을 같이 넣는다 (00 §8.4, `AppTimeZones.timeZoneForNewSchedule`).
/// - 제목 속 `#이름` 은 **기존 태그와 같을 때만** 떼어 `tags` 로 옮긴다 (`extractHashTags`, A18). 호출 화면의 태그와는 중복 없이 합친다.
/// - [parentId] 가 있으면 하위 할 일이다 (같은 목록·노트 아님은 호출하는 쪽이 [initial]·종류로 정한다). 서버 T4·T5 가 나중에 거절하면 로컬 행을 되돌린다 (`revertOnReject`).
/// - [sortOrder] 를 주면 그 값, 아니면 [atTop] 이 목록 맨 위 (Q83 4).
Future<String?> createFromQuickAdd(
  SyncSession session,
  String text, {
  required QuickAddInitial initial,
  String? parentId,
  double? sortOrder,
  bool atTop = true,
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
  final startDay = initial.startDay;
  return session.engine.createTask(
    parsed.title,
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
    revertOnReject: parentId != null,
  );
}
