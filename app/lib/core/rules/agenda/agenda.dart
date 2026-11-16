/// 아젠다 — spec.md §5.12 「아젠다 모드」 [확인]. B-flutter.md §2.
///
/// 고른 날짜의 하루(그 시간대 00:00 ~ 다음 날 00:00 직전)로 거른다. 날짜·시각은 벽시계 값(UTC 플래그 `DateTime`)이다 (Q38: 하루 =
/// 그 시간대 달력 날짜 00:00 ~ 다음 날 00:00, 서머타임 날도 벽시계 기준).
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';

class AgendaItem {
  const AgendaItem({
    required this.id,
    this.start,
    this.due,
    this.isAllDay = false,
    this.isNote = false,
    this.status = 0,
  });

  final String id;
  final DateTime? start;
  final DateTime? due;
  final bool isAllDay;
  final bool isNote;

  /// 0 미완료, 2 완료, −1 포기.
  final int status;
}

/// 아젠다 모드의 거름과 순서.
///
/// - 빈 항목(입력의 null 자리, Q42)은 뺀다.
/// - 날짜가 없고 완료되지 않은 항목은 뺀다. 날짜 없는 완료 항목은 남긴다.
/// - 시작이 하루의 끝보다 늦으면 뺀다.
/// - 끝 = 마감이 있으면 「마감 − 1ms」, 없으면 시작. 끝이 하루의 시작보다 이르면 뺀다.
/// - 남은 항목은 종일 할 일 → 종일 노트 → 시간 지정 항목 순서 [추정] (`agendaDisplayOrder`). 묶음 안은 입력 순서 (Q42).
List<AgendaItem> agendaFor(
  List<AgendaItem?> items,
  DateTime day, {
  List<String> order = agendaDisplayOrder,
}) {
  final dayStart = startOfDay(day);
  final dayEnd = addDays(
    dayStart,
    1,
  ).subtract(const Duration(milliseconds: 1)); // 다음 날 00:00 직전
  final kept = <AgendaItem>[];
  for (final item in items) {
    if (item == null) {
      continue;
    }
    final start = item.start;
    if (start == null) {
      if (item.status == 0) {
        continue;
      }
      kept.add(item);
      continue;
    }
    if (start.isAfter(dayEnd)) {
      continue;
    }
    final end = item.due == null
        ? start
        : item.due!.subtract(const Duration(milliseconds: 1));
    if (end.isBefore(dayStart)) {
      continue;
    }
    kept.add(item);
  }
  String bucket(AgendaItem i) {
    if (i.isAllDay && !i.isNote) return 'allDayTask';
    if (i.isAllDay && i.isNote) return 'allDayNote';
    return 'timed';
  }

  final result = <AgendaItem>[];
  for (final b in order) {
    result.addAll(kept.where((i) => bucket(i) == b));
  }
  return result;
}
