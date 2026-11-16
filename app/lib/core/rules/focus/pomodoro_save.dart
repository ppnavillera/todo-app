/// 뽀모도로 기록 저장 판정 — spec.md §5.14.6 「저장 순서」 [확인].
library;

import 'focus_segments.dart';

// §5.14.6 [확인] 중복 방지 60초 (정확히 60초는 통과 — Q46 임시 처리). policies 값과 무관.
const Duration duplicateGuard = Duration(seconds: 60);

// §5.14.6 [확인] 5분 관문 (정확히 5분은 통과)·유효 판정의 5분.
const Duration minRecordLength = Duration(minutes: 5);

enum SaveSkip { duplicate, tooShort }

/// 저장 판정 결과. [skipped] 가 있으면 저장하지 않는다 (아무것도 돌려주지 않는다).
class PomodoroSaveDecision {
  const PomodoroSaveDecision.skip(SaveSkip this.skipped)
    : valid = false,
      pomoState = null,
      state = null,
      overwriteExisting = false,
      recordLength = Duration.zero,
      pauseTotal = Duration.zero,
      linkedTaskId = null,
      returnsId = false;

  const PomodoroSaveDecision.save({
    required this.valid,
    required this.recordLength,
    required this.pauseTotal,
    required this.linkedTaskId,
    required this.overwriteExisting,
  }) : skipped = null,
       pomoState = valid ? 1 : 0,
       state = valid ? 0 : -1,
       returnsId = valid;

  final SaveSkip? skipped;

  /// 유효 기록인가 (종료 유형이 2(버림)이거나 기록 길이가 5분 미만이면 무효).
  final bool valid;

  /// 뽀모 상태 (유효 1, 무효 0)와 상태 (유효 0, 무효 −1). 무효도 기록은 만들어진다.
  final int? pomoState;
  final int? state;

  /// 기록 길이 = (종료 − 시작) − 일시정지 합계.
  final Duration recordLength;

  /// 일시정지 합계 = 일시정지 구간 길이의 합. 단 구간 목록의 마지막 구간은 일시정지 구간이어도 더하지 않는다.
  final Duration pauseTotal;

  /// 연결 할 일: 구간 목록을 뒤에서부터 보다가 처음 나오는 「대상 ID > 0 이고 대상 종류 0」 구간의 대상.
  final int? linkedTaskId;

  /// 같은 ID 가 이미 있으면 시작·종료·일시정지·조정 시간만 덮어쓴다.
  final bool overwriteExisting;

  /// 유효하면 ID 를 돌려주고, 무효하면 아무것도 돌려주지 않는다.
  final bool returnsId;

  bool get saves => skipped == null;
}

/// 일시정지 합계: 일시정지 구간 길이의 합, 단 마지막 구간은 더하지 않는다.
Duration pauseTotalOf(List<FocusSegment> segments, DateTime now) {
  var total = Duration.zero;
  for (var i = 0; i < segments.length - 1; i++) {
    if (segments[i].kind == SegmentKind.pause) {
      total += segments[i].length(now);
    }
  }
  return total;
}

/// 연결 할 일 ID. 없으면 null.
int? linkedTaskOf(List<FocusSegment> segments) {
  for (var i = segments.length - 1; i >= 0; i--) {
    final s = segments[i];
    if ((s.targetId ?? 0) > 0 && s.targetType == 0) {
      return s.targetId;
    }
  }
  return null;
}

/// 저장 순서 1~7 (§5.14.6).
///
/// 1. 중복 방지: 마지막 저장 뒤 60초 안이고 기록에 기존 ID 가 없으면 저장하지 않는다 (59초는 막힘, 60초 정각부터 통과 — Q46).
/// 3. 5분 관문: 일시정지를 뺀 집중 구간 길이의 합이 5분 미만이면 저장하지 않는다. 정확히 5분은 통과. 조정 값이 있으면 구간 합 대신 조정 값.
/// 6. 유효 판정, 7. 같은 ID 가 이미 있으면 덮어쓴다.
PomodoroSaveDecision decidePomodoroSave({
  required DateTime now,
  DateTime? lastSavedAt,
  String? existingId,
  required List<FocusSegment> segments,
  required DateTime start,
  required DateTime end,
  required int endType,
  Duration? adjust,
}) {
  if (lastSavedAt != null &&
      existingId == null &&
      now.difference(lastSavedAt) < duplicateGuard) {
    return const PomodoroSaveDecision.skip(SaveSkip.duplicate);
  }
  var focusTotal = Duration.zero;
  for (final s in segments) {
    if (s.kind == SegmentKind.focus) {
      focusTotal += s.length(end);
    }
  }
  if ((adjust ?? focusTotal) < minRecordLength) {
    return const PomodoroSaveDecision.skip(SaveSkip.tooShort);
  }
  final pause = pauseTotalOf(segments, end);
  final length = end.difference(start) - pause;
  final valid = endType != 2 && length >= minRecordLength;
  return PomodoroSaveDecision.save(
    valid: valid,
    recordLength: length,
    pauseTotal: pause,
    linkedTaskId: linkedTaskOf(segments),
    overwriteExisting: existingId != null,
  );
}
