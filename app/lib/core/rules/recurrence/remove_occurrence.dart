/// 이 회차 빼기 — spec.md §5.9.8 「범위별 처리」 [확인].
///
/// - 펼친 가상 회차이면: 원본의 횟수를 줄이고(5.9.3), 그 회차 시작일을 원본의 제외 날짜에 더해 저장한다.
/// - 첫 회차(원본 자체)이면: 원본을 다음 발생일로 옮긴다. 횟수를 줄이고, 횟수 규칙이 아니면 회차 카운터(완료 회차 수)를 올린다.
///   체크리스트 모드면 항목 날짜를 같이 옮기고 체크를 푼다. 진행률은 0 으로 만든다.
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'end_date.dart';
import 'occurrences.dart';
import 'repeat_rule.dart';
import 'repeat_task.dart';

class RemoveOccurrenceResult {
  const RemoveOccurrenceResult({
    required this.task,
    this.noNextOccurrence = false,
  });

  /// 저장할 원본.
  final RepeatTask task;

  /// 첫 회차를 빼려는데 다음 발생일이 없어 옮기지 못했는가 (원본은 그대로, Q54 임시 처리).
  final bool noNextOccurrence;
}

/// [occurrenceStart] 회차를 뺀다. [isFirstOccurrence] 가 true 면 원본 자체(첫 회차) 갈래.
///
/// [reduceCountOnRemove]: 횟수를 줄이는지. 기본은 한 회차 건너뛰기 갈래(`skipOneReducesCount`). 지난 회차 「모두 건너뛰기」는
/// `skipAllReducesCount` 를 넘긴다.
///
/// [raiseCompletedCount]: 횟수 규칙이 아닐 때 완료 회차 수를 올리는지. 빠른 지정의 「반복 건너뛰기」는 올리지 않는다
/// (`quickSkipRaisesCompletedCount`).
RemoveOccurrenceResult removeOccurrence({
  required RepeatTask task,
  required DateTime occurrenceStart,
  required bool isFirstOccurrence,
  required DateTime today,
  bool reduceCountOnRemove = skipOneReducesCount,
  bool raiseCompletedCount = true,
}) {
  final text = task.rule;
  final countBased = (RepeatRule.tryParse(text)?.count ?? 0) > 0;
  String? reduced(String? t) =>
      t == null ? null : (reduceCountOnRemove ? reduceCount(t) : t);

  if (!isFirstOccurrence) {
    return RemoveOccurrenceResult(
      task: task.copyWith(
        rule: reduced(text),
        exDates: [...task.exDates, occurrenceStart],
      ),
    );
  }
  final start = task.start;
  final next = nextOccurrence(
    ruleText: text,
    start: start,
    basis: task.basis,
    today: today,
    completedAt: start,
    exDates: task.exDates,
  );
  if (start == null || next == null) {
    return RemoveOccurrenceResult(task: task, noNextOccurrence: true);
  }
  final delta = next.difference(start);
  final due = task.due;
  final newStart = task.isAllDay ? startOfDay(next) : next;
  final newDue = due == null
      ? null
      : (task.isAllDay
            ? addDays(startOfDay(next), daysBetween(start, due))
            : next.add(due.difference(start)));
  var rule = RepeatRule.tryParse(reduced(text));
  if (rule != null && !countBased && raiseCompletedCount) {
    // 횟수 규칙이 아니면 회차 카운터를 올린다 (완료 회차 수로 보인다 [추정]).
    rule = rule.copyWith(completedCount: (rule.completedCount ?? 0) + 1);
  }
  return RemoveOccurrenceResult(
    task: task.copyWith(
      start: newStart,
      due: newDue,
      rule: rule == null ? text : formatLike(text, rule),
      progress: 0,
      repeatFirstDate: newStart,
      items: task.isChecklist
          ? [
              for (final i in task.items)
                i.copyWith(date: i.date?.add(delta), checked: false),
            ]
          : task.items,
    ),
  );
}
