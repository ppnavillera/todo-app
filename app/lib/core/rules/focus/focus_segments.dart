/// 집중 구간 — 진행 정보의 시각 기록 (spec.md §5.14.5~§5.14.7).
library;

enum SegmentKind { focus, pause, shortBreak, longBreak }

class FocusSegment {
  const FocusSegment({
    required this.kind,
    required this.start,
    this.end,
    this.targetId,
    this.targetType,
    this.count,
  });

  final SegmentKind kind;
  final DateTime start;

  /// 끝나지 않은 구간(진행 중)은 null.
  final DateTime? end;

  /// 집중 대상 ID(> 0 이면 할 일 후보)와 대상 종류 (0 이 할 일 [추정]).
  final int? targetId;
  final int? targetType;

  /// 몇 번째 집중인지 (뽀모도로 회차 세기에 쓰는 구간의 횟수).
  final int? count;

  Duration length(DateTime now) => (end ?? now).difference(start);
}
