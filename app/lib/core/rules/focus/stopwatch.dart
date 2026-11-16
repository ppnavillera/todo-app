/// 스톱워치 — spec.md §5.14.7 [확인].
library;

import 'focus_segments.dart';
import 'pomodoro.dart';
import 'pomodoro_save.dart';

/// §5.14.7 [확인] 스톱워치 상태 값.
enum StopwatchState {
  idle(0),
  running(1),
  paused(2),
  adjusting(3);

  const StopwatchState(this.value);

  final int value;
}

// §5.14.7 [확인] 길이 기준 (policies 값과 무관).
const Duration stopwatchGateUpper = Duration(minutes: 5); // 30초 이상 5분 이하
const Duration stopwatchAdjustFrom = Duration(hours: 1); // 1시간 이상이면 조정 상태
const Duration stopwatchMax = Duration(hours: 12); // 12시간을 넘으면 12시간으로 자름

enum StopwatchEvent {
  start,
  pause,
  resume,
  endFromPaused,
  endFromAdjusting,
  endFromRunning,
}

/// 전환 표 6줄 (§5.14.7) 의 결과.
class StopwatchTransition {
  const StopwatchTransition({
    required this.next,
    this.valid = true,
    this.ignored = false,
    this.clearSegmentsAndMemo = false,
    this.openFocusSegment = false,
    this.openPauseSegment = false,
    this.discard = false,
    this.saveAttempt = false,
  });

  final StopwatchState next;

  /// 그 상태에서 일어날 수 없는 사건인가.
  final bool valid;

  /// 이미 일시정지에서 또 일시정지 같은 무시되는 사건.
  final bool ignored;
  final bool clearSegmentsAndMemo;
  final bool openFocusSegment;
  final bool openPauseSegment;

  /// 「버림」(종료 유형 2 이거나 집중 합이 30초 미만) vs 「끝냄」.
  final bool discard;

  /// 기록 저장을 시도하는가 (5분 미만은 저장 단계에서 건너뜀).
  final bool saveAttempt;
}

/// 전환 표 6줄:
/// - 대기 → 진행: 시작. 구간·메모를 비우고 집중 구간을 연다.
/// - 진행 → 일시정지: 일시정지 구간을 연다. 이미 일시정지면 무시.
/// - 일시정지 → 진행: 재개. 집중 구간을 연다.
/// - 일시정지 → 대기: 종료 유형이 2 이거나 집중 합이 30초 미만이면 버림, 아니면 끝냄. 저장 시도 (5분 미만은 저장 안 함).
/// - 조정 → 대기: 끝냄. 저장 시도.
/// - 진행 → 대기: 일시정지와 (같은 규칙의) 버림/끝냄을 함께 남긴다. 집중 합이 5분 이상일 때만 저장.
StopwatchTransition stopwatchTransition(
  StopwatchState from,
  StopwatchEvent event, {
  int endType = 0,
  Duration sum = Duration.zero,
}) {
  const invalid = StopwatchTransition(next: StopwatchState.idle, valid: false);
  bool discardRule() => endType == 2 || sum < endThreshold;
  switch (event) {
    case StopwatchEvent.start:
      return from == StopwatchState.idle
          ? const StopwatchTransition(
              next: StopwatchState.running,
              clearSegmentsAndMemo: true,
              openFocusSegment: true,
            )
          : invalid;
    case StopwatchEvent.pause:
      if (from == StopwatchState.paused) {
        return const StopwatchTransition(
          next: StopwatchState.paused,
          ignored: true,
        );
      }
      return from == StopwatchState.running
          ? const StopwatchTransition(
              next: StopwatchState.paused,
              openPauseSegment: true,
            )
          : invalid;
    case StopwatchEvent.resume:
      return from == StopwatchState.paused
          ? const StopwatchTransition(
              next: StopwatchState.running,
              openFocusSegment: true,
            )
          : invalid;
    case StopwatchEvent.endFromPaused:
      return from == StopwatchState.paused
          ? StopwatchTransition(
              next: StopwatchState.idle,
              discard: discardRule(),
              saveAttempt: true,
            )
          : invalid;
    case StopwatchEvent.endFromAdjusting:
      return from == StopwatchState.adjusting
          ? const StopwatchTransition(
              next: StopwatchState.idle,
              saveAttempt: true,
            )
          : invalid;
    case StopwatchEvent.endFromRunning:
      return from == StopwatchState.running
          ? StopwatchTransition(
              next: StopwatchState.idle,
              discard: discardRule(),
              saveAttempt: sum >= minRecordLength, // 집중 합이 5분 이상일 때만 저장
            )
          : invalid;
  }
}

enum EndRequestAction {
  /// 바로 대기로 간다 (버림 또는 1시간 미만의 일반 끝내기).
  idle,

  /// 진행 중이면 일시정지한 뒤 일반 끝내기로 다시 처리한다 (유형 4).
  pauseThenGeneralEnd,

  /// 상태를 바꾸지 않고 「포기할지」 확인을 묻는다.
  confirmAbandon,

  /// 조정 상태로 가서 길이를 확인받는다 (1시간 이상).
  adjust,
}

class EndRequestResult {
  const EndRequestResult(this.action, {this.discard = false});

  final EndRequestAction action;

  /// 버림인가 (유형 2·5 등). 일반 끝내기는 false.
  final bool discard;
}

/// 끝내기 요청 1~4 (§5.14.7). [state] 가 진행 중일 때만 유형 4 가 일시정지를 거친다.
///
/// 1. 종료 유형 2 면 바로 대기로 간다(버림). 2. 종료 유형 4 면 진행 중일 때 일시정지한 뒤 일반 끝내기로 다시 처리한다.
/// 3. 집중 합이 30초 이상 5분 이하이고 종료 유형 5 면 버린다. 종료 유형 0 이면 상태를 바꾸지 않고 「포기할지」 확인을 묻는다.
/// 4. 그 밖: 종료 유형이 2·5 이거나 집중 합이 1시간 미만이면 대기로 간다. 1시간 이상이면 조정 상태로 간다.
EndRequestResult requestStopwatchEnd({
  required StopwatchState state,
  required int endType,
  required Duration sum,
}) {
  if (endType == 2) {
    return const EndRequestResult(EndRequestAction.idle, discard: true);
  }
  if (endType == 4 && state == StopwatchState.running) {
    return const EndRequestResult(EndRequestAction.pauseThenGeneralEnd);
  }
  if (sum >= endThreshold && sum <= stopwatchGateUpper) {
    if (endType == 5) {
      return const EndRequestResult(EndRequestAction.idle, discard: true);
    }
    if (endType == 0) {
      return const EndRequestResult(EndRequestAction.confirmAbandon);
    }
  }
  if (endType == 5 || sum < stopwatchAdjustFrom) {
    // 버림: 종료 유형 2·5 이거나 집중 합이 30초 미만 (전환 표 「버림/끝냄」 규칙과 같다).
    return EndRequestResult(EndRequestAction.idle, discard: endType == 5 || sum < endThreshold);
  }
  return const EndRequestResult(EndRequestAction.adjust);
}

/// 길이가 12시간 이상이 되면 스스로 끝내기를 요청한다 (→ 1시간 이상이므로 조정 상태로 간다).
bool shouldAutoEnd(Duration sum) => sum >= stopwatchMax;

/// 스톱워치 길이: 집중 구간 길이의 합(진행 중이면 지금까지), 12시간을 넘으면 12시간으로 자른다.
Duration stopwatchLength(List<FocusSegment> segments, DateTime now) {
  final sum = focusSum(segments, now);
  return sum > stopwatchMax ? stopwatchMax : sum;
}

/// 조정 상태에서 목표 길이를 받으면 집중 구간을 앞에서부터 더해 목표 길이에서 자르고(넘치는 만큼 마지막 구간 끝을 당김) 대기로 간다.
/// 목표가 지금 길이 이상이거나 0 이하면 자르지 않는다 (Q40 (2) — 같고 12시간이 아니면 자르지 않는 경우를 포함).
List<FocusSegment> adjustSegments(
  List<FocusSegment> segments,
  Duration target,
  DateTime now,
) {
  final total = focusSum(segments, now);
  if (target <= Duration.zero || target >= total) {
    return segments;
  }
  final result = <FocusSegment>[];
  var used = Duration.zero;
  for (final s in segments) {
    if (s.kind != SegmentKind.focus) {
      continue; // 자른 뒤에는 집중 구간만 남긴다
    }
    final len = s.length(now);
    if (used + len <= target) {
      result.add(s);
      used += len;
      if (used == target) break;
    } else {
      result.add(
        FocusSegment(
          kind: s.kind,
          start: s.start,
          end: s.start.add(target - used),
          targetId: s.targetId,
          targetType: s.targetType,
          count: s.count,
        ),
      );
      break;
    }
  }
  return result;
}

class StopwatchSaveDecision {
  const StopwatchSaveDecision.skip(SaveSkip this.skipped)
    : length = Duration.zero,
      type = null,
      state = null;

  const StopwatchSaveDecision.save(this.length)
    : skipped = null,
      type = 'stopwatch',
      state = 0;

  final SaveSkip? skipped;

  /// 12시간으로 자른 길이.
  final Duration length;

  /// 유형 = 스톱워치, 상태 = 0 고정, 뽀모 상태는 넣지 않는다.
  final String? type;
  final int? state;

  bool get saves => skipped == null;
}

/// 스톱워치 저장 (§5.14.7): 60초 중복 방지는 뽀모도로와 같지만 **기존 ID 여부는 보지 않는다**. 저장 조건: 길이가 5분 이상이고
/// 종료 ≥ 시작. 5분 미만은 무효 표시 없이 저장을 건너뛴다. 길이는 12시간으로 자른다.
StopwatchSaveDecision decideStopwatchSave({
  required DateTime now,
  DateTime? lastSavedAt,
  required List<FocusSegment> segments,
  required DateTime start,
  required DateTime end,
}) {
  if (lastSavedAt != null && now.difference(lastSavedAt) < duplicateGuard) {
    return const StopwatchSaveDecision.skip(SaveSkip.duplicate);
  }
  final length = stopwatchLength(segments, end);
  if (length < minRecordLength || end.isBefore(start)) {
    return const StopwatchSaveDecision.skip(SaveSkip.tooShort);
  }
  return StopwatchSaveDecision.save(length);
}
