/// 뽀모도로 상태 전이와 끝내기 — spec.md §5.14.2·§5.14.3 [확인]. 1초 타이머는 만들지 않고, 시각 기록으로 계산하는 순수 판정이다.
library;

import '../policies/policies.dart';
import 'focus_segments.dart';

/// §5.14.2 [확인] 뽀모도로 상태 값.
enum PomoState {
  idle(0),
  focusing(1),
  paused(2),
  focusEndWait(3),
  longBreak(4),
  shortBreak(5),
  breakEnded(6);

  const PomoState(this.value);

  final int value;
}

enum PomoEvent {
  start,
  pause,
  resume,
  timeUp,
  startBreak,
  autoLimit,
  breakEnd,
  end,
  earlyComplete,
}

/// 사건에 따른 다음 상태. 그 상태에서 일어날 수 없는 사건이면 null. [longBreak] 는 휴식 시작 때 긴 휴식인지.
PomoState? nextPomoState(
  PomoState from,
  PomoEvent event, {
  bool longBreak = false,
}) {
  switch (event) {
    case PomoEvent.start:
      return from == PomoState.idle ? PomoState.focusing : null;
    case PomoEvent.pause:
      return from == PomoState.focusing ? PomoState.paused : null;
    case PomoEvent.resume:
      return from == PomoState.paused ? PomoState.focusing : null;
    case PomoEvent.timeUp:
      return from == PomoState.focusing ? PomoState.focusEndWait : null;
    case PomoEvent.startBreak:
      return from == PomoState.focusEndWait
          ? (longBreak ? PomoState.longBreak : PomoState.shortBreak)
          : null;
    case PomoEvent.autoLimit:
      return from == PomoState.focusEndWait ? PomoState.idle : null;
    case PomoEvent.breakEnd:
      if (from != PomoState.longBreak && from != PomoState.shortBreak) {
        return null;
      }
      // 휴식 끝 → 휴식 종료는 [추정] (`breakEndToBreakFinishedAsGuessed`). 꺼져 있으면 바로 대기.
      return breakEndToBreakFinishedAsGuessed
          ? PomoState.breakEnded
          : PomoState.idle;
    case PomoEvent.end:
      return PomoState.idle;
    case PomoEvent.earlyComplete:
      return from == PomoState.paused ? PomoState.focusEndWait : null;
  }
}

/// 긴 휴식인지: (회차 mod 긴 휴식 주기) = 0. 주기 4 → 4·8·12번째 집중 뒤 긴 휴식.
bool isLongBreak(int round, int period) => period > 0 && round % period == 0;

/// 몇 번째 집중인지: (마지막 구간의 횟수, 없으면 1) + 누적 횟수 [확인].
int roundNumber({int? lastSegmentCount, required int accumulated}) =>
    (lastSegmentCount ?? 1) + accumulated;

enum EndWaitOutcome { stayWaiting, startBreak, backToIdle }

class EndWaitDecision {
  const EndWaitDecision(this.outcome, {this.longBreak = false});

  final EndWaitOutcome outcome;
  final bool longBreak;
}

/// 집중 종료 대기에 들어갈 때의 자동 전환 [확인]: 자동 휴식 시작이 꺼져 있거나 복원 중이면 상태를 유지하고 사용자를 기다린다.
/// 켜져 있고 복원 중이 아니면 (자동 다음 집중이 꺼져 있거나 회차 < 자동 연속 최대 횟수)면 휴식(긴·짧은), 아니면 휴식 없이 대기로 돌아간다.
EndWaitDecision decideOnFocusEndWait({
  required int round,
  required bool autoBreak,
  required bool autoNextFocus,
  required bool restoring,
  required int autoMaxRounds,
  required int longBreakPeriod,
}) {
  if (!autoBreak || restoring) {
    return const EndWaitDecision(EndWaitOutcome.stayWaiting);
  }
  if (!autoNextFocus || round < autoMaxRounds) {
    return EndWaitDecision(
      EndWaitOutcome.startBreak,
      longBreak: isLongBreak(round, longBreakPeriod),
    );
  }
  return const EndWaitDecision(EndWaitOutcome.backToIdle);
}

// §5.14.2 [확인] 집중 종료 대기를 떠날 때 누적 회차를 초기화하는 기준: 마지막 휴식 구간 시작과 지금이 1시간 넘게 차이 (policies 값과 무관).
const Duration resetAccumulatedAfter = Duration(hours: 1);

/// 집중 종료 대기를 떠날 때 누적 회차를 초기화하는가. 기준 시각(마지막 휴식 구간 시작)이 없으면 초기화하지 않는다 (Q40 (4)).
/// 정확히 1시간은 초기화하지 않고, 1시간 넘게 차이 나야 초기화한다.
bool shouldResetAccumulated({
  required DateTime? lastBreakStart,
  required DateTime now,
}) {
  if (lastBreakStart == null) {
    return false;
  }
  return now.difference(lastBreakStart) > resetAccumulatedAfter;
}

/// 마지막 휴식 구간(짧은·긴)의 시작: 구간 목록을 뒤에서부터 보아 처음 나오는 휴식 구간 [추정: smali 단서].
DateTime? lastBreakStartOf(List<FocusSegment> segments) {
  for (var i = segments.length - 1; i >= 0; i--) {
    final k = segments[i].kind;
    if (k == SegmentKind.shortBreak || k == SegmentKind.longBreak) {
      return segments[i].start;
    }
  }
  return null;
}

// ── 끝내거나 포기할 때 (§5.14.2) ──────────────────────────────────────

// §5.14.2 [확인] 집중 합 30초 (정각은 유형 8 에서는 버림, 유형 0·5 에서는 확인을 묻는 쪽) — policies 의 일수 30 과 무관.
const Duration endThreshold = Duration(seconds: 30);

enum EndAction {
  /// 대기로 간다.
  toIdle,

  /// 상태를 바꾸지 않고 「확인 필요」를 돌려준다 (유형 0, 30초 이상).
  needConfirm,

  /// 상태를 바꾸지 않고 다른 값(2)을 돌려준다 (유형 5, 30초 이상).
  returnOther,

  /// 집중 종료 대기로 간다 (유형 6, 미리 완료).
  toFocusEndWait,

  /// 규칙이 정하지 않은 입력 (Q40 (1)) — 상태를 바꾸지 않는다.
  undecided,
}

class EndResult {
  const EndResult(
    this.action, {
    this.recordedType,
    this.returnValue,
    this.trySave = false,
  });

  final EndAction action;

  /// 진행 정보에 남기는 종료 유형 (바꾸지 않으면 null).
  final int? recordedType;

  /// [EndAction.returnOther] 가 돌려주는 값.
  final int? returnValue;

  /// 대기로 간 뒤 기록 저장을 시도하는가 (§5.14.6 「저장하는 때」).
  final bool trySave;
}

/// 집중 합 = 일시정지를 뺀 집중 구간 길이의 합 (진행 중인 구간은 [now] 까지). 조정 값이 있으면 구간 합 대신 조정 값, 시작 전이면 0 [확인].
Duration focusSum(
  List<FocusSegment> segments,
  DateTime now, {
  Duration? adjust,
}) {
  if (adjust != null) {
    return adjust;
  }
  var total = Duration.zero;
  for (final s in segments) {
    if (s.kind == SegmentKind.focus) {
      total += (s.end ?? now).difference(s.start);
    }
  }
  return total;
}

/// 끝내거나 포기할 때의 결과 (§5.14.2). [from] 은 끝내기를 요청한 상태, [endType] 은 종료 유형, [sum] 은 집중 합.
EndResult resolveEnd({
  required PomoState from,
  required int endType,
  required Duration sum,
}) {
  switch (from) {
    case PomoState.paused:
      final atLeast30 = sum >= endThreshold;
      switch (endType) {
        case 0:
          return atLeast30
              ? const EndResult(EndAction.needConfirm)
              : const EndResult(EndAction.toIdle, trySave: true);
        case 1:
          return const EndResult(
            EndAction.toIdle,
            recordedType: 1,
            trySave: true,
          );
        case 2:
          return const EndResult(
            EndAction.toIdle,
            recordedType: 2,
            trySave: true,
          );
        case 5:
          return atLeast30
              ? const EndResult(EndAction.returnOther, returnValue: 2)
              : const EndResult(EndAction.toIdle, trySave: true);
        case 6:
          return const EndResult(EndAction.toFocusEndWait, recordedType: 6);
        case 8:
          // 30초 이하는 버림(유형 2), 30초 초과는 확정(유형 1).
          return sum <= endThreshold
              ? const EndResult(
                  EndAction.toIdle,
                  recordedType: 2,
                  trySave: true,
                )
              : const EndResult(
                  EndAction.toIdle,
                  recordedType: 1,
                  trySave: true,
                );
        default:
          return const EndResult(EndAction.undecided);
      }
    case PomoState.focusing:
      // 집중 진행 중에 일시정지를 거치지 않고 끝내면 (저장은 종료 유형이 1 일 때만).
      switch (endType) {
        case 8:
          return sum > endThreshold
              ? const EndResult(
                  EndAction.toIdle,
                  recordedType: 1,
                  trySave: true,
                )
              : const EndResult(EndAction.toIdle, recordedType: 2);
        case -1:
          return const EndResult(EndAction.toIdle, recordedType: -1);
        case 2:
          return const EndResult(EndAction.toIdle, recordedType: 2);
        case 5:
          // Q13 결정: 언제나 대기, 기록은 남지 않는다.
          return const EndResult(EndAction.toIdle);
        default:
          // Q40 (1): 표에 없는 진행 중 유형은 규칙이 정하지 않은 입력.
          return const EndResult(EndAction.undecided);
      }
    case PomoState.idle:
    case PomoState.focusEndWait:
    case PomoState.longBreak:
    case PomoState.shortBreak:
    case PomoState.breakEnded:
      // 집중 종료 대기·휴식 종료·그 밖의 상태에서 끝내면 그냥 끝낸다.
      return const EndResult(EndAction.toIdle);
  }
}

/// 기록 저장 시점 판정 (§5.14.6 「저장하는 때」): 상태가 실제로 바뀔 때만 처리한다. 집중 종료 대기로 바뀔 때는 늘 저장한다.
/// 대기로 바뀔 때 직전 상태가 일시정지면 저장하고, 집중 진행이면 종료 유형이 1(확정)일 때만 저장한다.
bool shouldSavePomodoro({
  required PomoState from,
  required PomoState to,
  int? endType,
}) {
  if (from == to) {
    return false;
  }
  if (to == PomoState.focusEndWait) {
    return true;
  }
  if (to == PomoState.idle) {
    if (from == PomoState.paused) {
      return true;
    }
    if (from == PomoState.focusing) {
      return endType == 1;
    }
  }
  return false;
}
