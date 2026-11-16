/// 지난 회차 정리 — spec.md §5.1 「지난 회차 정리 대화상자」 [확인].
///
/// 반복 할 일의 **첫 회차가 아닌 펼친 회차**를 편집하려 하면, 할 일 시작일부터 연 회차 날짜 전까지의 회차 수 N 을 센다(최대 1000).
/// 모두 완료 = 반복 완료 처리를 (N+1)번, 모두 건너뛰기 = 「이 회차만」 건너뛰기를 (N+1)번 되풀이한다(각각 최대 1000).
/// (N+1)번이 연 회차까지 정리한다는 뜻인지는 [추정] — 정책 `pastCyclesCleanUpThroughOpenedCycle`.
library;

import '../policies/policies.dart';
import 'complete.dart';
import 'occurrences.dart';
import 'remove_occurrence.dart';
import 'repeat_task.dart';

/// §5.1 [확인] 지난 회차 수·반복 횟수의 상한 (policies 값과 무관).
const int maxPastCycles = 1000;

/// 시작일부터 [openedStart] 전까지의 회차 수 N (최대 1000).
int pastCycleCount({
  required RepeatTask task,
  required DateTime openedStart,
  required DateTime today,
}) {
  final before = occurrences(
    ruleText: task.rule,
    start: task.start,
    basis: task.basis,
    today: today,
    exDates: task.exDates,
    limit: maxPastCycles,
    rangeEnd: openedStart.subtract(const Duration(milliseconds: 1)),
  );
  return before.length;
}

/// 되풀이할 횟수: N+1 (정책이 꺼져 있으면 N), 최대 1000.
int pastCycleRepeats(
  int n, {
  bool throughOpenedCycle = pastCyclesCleanUpThroughOpenedCycle,
}) {
  final times = throughOpenedCycle ? n + 1 : n;
  return times > maxPastCycles ? maxPastCycles : times;
}

class PastCyclesCompleteResult {
  const PastCyclesCompleteResult({
    required this.n,
    required this.original,
    required this.completedCopies,
    required this.seriesEnded,
  });

  final int n;

  /// 저장할 원본 (연 회차 다음으로 옮겨짐, 시리즈가 끝났으면 완료).
  final RepeatTask original;

  /// 만들어진 완료 사본들 (반복 완료 처리 한 번에 하나).
  final List<RepeatTask> completedCopies;
  final bool seriesEnded;
}

/// 「모두 완료」: 반복 완료 처리를 (N+1)번 되풀이한다.
PastCyclesCompleteResult completeAllPast({
  required RepeatTask task,
  required DateTime openedStart,
  required DateTime now,
  required DateTime today,
  required String Function() newId,
  int status = 2,
  bool throughOpenedCycle = pastCyclesCleanUpThroughOpenedCycle,
}) {
  final n = pastCycleCount(task: task, openedStart: openedStart, today: today);
  var current = task;
  final copies = <RepeatTask>[];
  var ended = false;
  for (
    var i = 0;
    i < pastCycleRepeats(n, throughOpenedCycle: throughOpenedCycle);
    i++
  ) {
    final r = completeRepeating(
      task: current,
      status: status,
      now: now,
      today: today,
      newId: newId,
    );
    current = r.original;
    if (r.completedCopy != null) {
      copies.add(r.completedCopy!);
    }
    if (r.seriesEnded) {
      ended = true;
      break;
    }
  }
  return PastCyclesCompleteResult(
    n: n,
    original: current,
    completedCopies: copies,
    seriesEnded: ended,
  );
}

/// 「모두 건너뛰기」: 「이 회차만」 건너뛰기(첫 회차 갈래)를 (N+1)번 되풀이한다. 횟수는 유지한다(`skipAllReducesCount`).
RemoveOccurrenceResult skipAllPast({
  required RepeatTask task,
  required DateTime openedStart,
  required DateTime today,
  bool throughOpenedCycle = pastCyclesCleanUpThroughOpenedCycle,
  bool reducesCount = skipAllReducesCount,
}) {
  final n = pastCycleCount(task: task, openedStart: openedStart, today: today);
  var current = task;
  var lastResult = RemoveOccurrenceResult(task: task);
  for (
    var i = 0;
    i < pastCycleRepeats(n, throughOpenedCycle: throughOpenedCycle);
    i++
  ) {
    final start = current.start;
    if (start == null) {
      break;
    }
    lastResult = removeOccurrence(
      task: current,
      occurrenceStart: start,
      isFirstOccurrence: true,
      today: today,
      reduceCountOnRemove: reducesCount,
    );
    current = lastResult.task;
    if (lastResult.noNextOccurrence) {
      break;
    }
  }
  return RemoveOccurrenceResult(
    task: current,
    noNextOccurrence: lastResult.noNextOccurrence,
  );
}
