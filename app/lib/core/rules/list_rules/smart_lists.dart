/// 특수 목록에 들어가는 할 일 — spec.md §5.11.2 [확인], 00 §8.4. 오늘·내일·최근 7일 공통 조건과 각 목록 조건.
///
/// 날짜·시각은 벽시계 값(UTC 플래그 `DateTime`)이다. 「오늘 0시」는 호출하는 쪽이 앱 시간대로 구해 넘긴다 (`SmartDay`).
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';

/// 스마트 목록 판정에 쓰는 할 일의 값.
class SmartTask {
  const SmartTask({
    required this.id,
    this.start,
    this.due,
    this.isNote = false,
    this.status = 0,
    this.deletedAt,
    this.ownerId = '',
    this.listClosed = false,
    this.smartListMode,
    this.showInAllWhenUnset = true,
    this.assignedToMe = false,
    this.hasAssignee = false,
  });

  final String id;
  final DateTime? start;
  final DateTime? due;
  final bool isNote;

  /// 0 미완료, 2 완료, −1 포기.
  final int status;
  final DateTime? deletedAt;
  final String ownerId;

  /// 속한 목록이 보관(닫힌) 목록인가.
  final bool listClosed;

  /// 목록의 「스마트 목록에 표시」 설정 (4.2 `smartListMode`, 1~3). 값이 없는 옛 데이터는 null.
  final int? smartListMode;

  /// 값이 없는 옛 데이터의 「전체에 표시」 켬/끔. 끔이면 나에게 할당된 것만.
  final bool showInAllWhenUnset;
  final bool assignedToMe;
  final bool hasAssignee;
}

/// 「오늘」을 가르는 경계 (앱 시간대의 오늘 0시).
class SmartDay {
  SmartDay(DateTime today)
    : today = startOfDay(today),
      tomorrow = addDays(startOfDay(today), 1),
      dayAfterTomorrow = addDays(startOfDay(today), 2),
      weekEnd = addDays(startOfDay(today), 7);

  final DateTime today;
  final DateTime tomorrow;
  final DateTime dayAfterTomorrow;

  /// 오늘 0시 + 7일.
  final DateTime weekEnd;
}

/// `smartListMode` 가 이 할 일을 스마트 목록에 내보내는가.
/// - 1·2 는 모두 표시. 값이 없는 옛 데이터는 「전체에 표시」 켬/끔으로 판단 (끔이면 나에게 할당된 것만) [확인].
/// - 3 은 나에게 할당된 것만. 담당자가 없는 1인 사용에서는 아무것도 안 보인다 [추정] (`smartListMode3HiddenForSoloUse`).
/// - 그 밖의 값은 스마트 목록에 안 나온다 [추정] (`smartListUnknownModeShown`).
bool smartListModeAllows(
  SmartTask t, {
  bool unknownShown = smartListUnknownModeShown,
  bool mode3HiddenForSolo = smartListMode3HiddenForSoloUse,
}) {
  final mode = t.smartListMode;
  if (mode == null) {
    return t.showInAllWhenUnset || t.assignedToMe;
  }
  switch (mode) {
    case 1:
    case 2:
      return true;
    case 3:
      if (mode3HiddenForSolo && !t.hasAssignee) {
        return false;
      }
      return t.assignedToMe;
    default:
      return unknownShown;
  }
}

/// 공통(오늘·내일·최근 7일·전체): 삭제 표시가 없고, 사용자 본인 것이고, 보관(닫힌) 목록에 있지 않고, `smartListMode` 를 만족하고,
/// 삭제 대기 중이 아닌 할 일.
bool smartCommon(
  SmartTask t, {
  required String me,
  Set<String> pendingDeleteIds = const {},
  bool excludePendingDelete = hidePendingDeleteInLists,
  bool unknownShown = smartListUnknownModeShown,
  bool mode3HiddenForSolo = smartListMode3HiddenForSoloUse,
}) {
  if (t.deletedAt != null || t.ownerId != me || t.listClosed) {
    return false;
  }
  if (excludePendingDelete && pendingDeleteIds.contains(t.id)) {
    return false;
  }
  return smartListModeAllows(
    t,
    unknownShown: unknownShown,
    mode3HiddenForSolo: mode3HiddenForSolo,
  );
}

/// 노트는 오늘·내일·최근 7일 모두 시작이 오늘 0시 이후인 것만 넣는다 (지난 노트는 빠진다).
bool _noteStartOk(SmartTask t, SmartDay day) =>
    !t.isNote || (t.start != null && !t.start!.isBefore(day.today));

/// 오늘: 미완료이고 날짜가 있으며 **시작이 내일 0시 전**. 지난 할 일도, 여러 날에 걸친 할 일도 시작이 내일 전이면 들어간다.
bool inToday(
  SmartTask t,
  SmartDay day, {
  required String me,
  Set<String> pendingDeleteIds = const {},
}) =>
    smartCommon(t, me: me, pendingDeleteIds: pendingDeleteIds) &&
    _noteStartOk(t, day) &&
    t.status == 0 &&
    t.start != null &&
    t.start!.isBefore(day.tomorrow);

/// 내일: 미완료이고, (마감 없음이고 내일 0시 ≤ 시작 < 모레 0시) 또는 (마감 > 내일 0시이고 시작 < 모레 0시).
bool inTomorrow(
  SmartTask t,
  SmartDay day, {
  required String me,
  Set<String> pendingDeleteIds = const {},
}) {
  if (!smartCommon(t, me: me, pendingDeleteIds: pendingDeleteIds) ||
      !_noteStartOk(t, day) ||
      t.status != 0) {
    return false;
  }
  final start = t.start;
  if (start == null || !start.isBefore(day.dayAfterTomorrow)) {
    return false;
  }
  final due = t.due;
  if (due == null) {
    return !start.isBefore(day.tomorrow);
  }
  return due.isAfter(day.tomorrow);
}

/// 최근 7일: 미완료이고 시작이 있으며 **시작 < 오늘 0시 + 7일**. 마감은 보지 않는다. 지난 미완료 할 일도 들어간다.
bool inWeek(
  SmartTask t,
  SmartDay day, {
  required String me,
  Set<String> pendingDeleteIds = const {},
}) =>
    smartCommon(t, me: me, pendingDeleteIds: pendingDeleteIds) &&
    _noteStartOk(t, day) &&
    t.status == 0 &&
    t.start != null &&
    t.start!.isBefore(day.weekEnd);

/// 전체: 공통 조건만 (미완료). 전체·노트 목록의 세부 조건은 명세에 없다 (Q55 임시 처리).
bool inAll(
  SmartTask t, {
  required String me,
  Set<String> pendingDeleteIds = const {},
}) =>
    smartCommon(t, me: me, pendingDeleteIds: pendingDeleteIds) && t.status == 0;

/// 「하위 할 일 보이기」가 켜진 오늘 목록에 오늘 날짜의 체크리스트 항목도 함께 넣는다.
bool checklistItemInToday({
  required DateTime? itemDate,
  required bool checked,
  required bool showSubtasks,
  required SmartDay day,
}) =>
    showSubtasks &&
    !checked &&
    itemDate != null &&
    !itemDate.isBefore(day.today) &&
    itemDate.isBefore(day.tomorrow);
