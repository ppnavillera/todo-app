/// 반복 할 일 완료 — spec.md §5.9.7 [확인], 지난 회차 정리 §5.1.
///
/// 규칙은 **쓸 값만 담은 불변 값**을 돌려준다. 새 ID 가 필요하면 ID 를 만드는 함수를 인자로 받는다 (`lib/data` 를 가져오지 않는다).
library;

import '../time/wall_clock.dart';
import 'end_date.dart';
import 'occurrences.dart';
import 'repeat_basis.dart';
import 'repeat_rule.dart';
import 'repeat_task.dart';

/// 일반 경로(목록에서 완료·포기)의 결과.
class RepeatCompleteResult {
  const RepeatCompleteResult({
    required this.seriesEnded,
    required this.original,
    this.completedCopy,
    this.childCopies = const [],
    this.childrenReset = const [],
    this.movedCopies = const [],
    this.undoTargetIds = const [],
    this.resetFocus = false,
    this.rescheduleReminders = false,
  });

  /// 다음 발생일이 없거나 닫힌 할 일이라 시리즈가 끝났는가 (원본 자체를 완료로 저장, 반복 규칙은 지우지 않음).
  final bool seriesEnded;

  /// 저장할 원본 (끝났으면 완료 상태, 아니면 다음 회차로 옮겨진 미완료).
  final RepeatTask original;

  /// 새 완료 사본 (반복 규칙 없음). 시리즈가 끝났으면 null.
  final RepeatTask? completedCopy;

  /// 하위 할 일마다 만든 완료 사본 (부모 = [completedCopy]).
  final List<RepeatTask> childCopies;

  /// 원본의 하위 할 일: 시리즈가 끝나면 완료로, 아니면 미완료로 되돌림 (진행률 0, 체크 해제, 집중 수치 초기화, 날짜는 그대로).
  final List<RepeatTask> childrenReset;

  /// 예전 회차의 완료 사본 하위 항목 중 새 완료 사본 밑으로 옮긴 것 (부모만 바뀜).
  final List<RepeatTask> movedCopies;

  /// 되돌리기 대상 ID — 원본을 뺀 완료 사본·하위 할 일 사본.
  final List<String> undoTargetIds;

  /// 원본의 집중 수치를 초기화했는가.
  final bool resetFocus;

  /// 알림을 다시 저장해야 하는가.
  final bool rescheduleReminders;
}

/// 일반 경로: 반복이 아니거나 **첫 회차**일 때. [status] 는 2(완료) 또는 −1(포기, 같은 경로).
RepeatCompleteResult completeRepeating({
  required RepeatTask task,
  required int status,
  required DateTime now,
  required DateTime today,
  required String Function() newId,
  List<RepeatTask> children = const [],
  bool isClosed = false,
}) {
  final start = task.start;
  // 1. 원본에 완료 시각(지금)을 넣는다. 다시 알림 시각을 지우고 미뤄 둔 알림을 지운다.
  final completedOriginal = task.copyWith(
    completedAt: now,
    remindAt: null,
    snoozedAt: null,
  );
  // 2. 다음 발생일.
  final next = isClosed ? null : _nextForCompletion(task, now, today);
  // 3. 다음 발생일이 없거나 닫힌 할 일이면 원본 자체를 완료(포기)로 저장하고 하위 할 일도 완료한다. 반복 규칙은 지우지 않는다.
  // 반복 하위(와 그 아래)는 남기고, 이미 끝난 하위의 완료 시각은 덮지 않는다 (6A 결A6·A13).
  if (next == null || start == null) {
    final kept = _repeatingSubtrees(children);
    return RepeatCompleteResult(
      seriesEnded: true,
      original: completedOriginal.copyWith(status: status),
      childrenReset: [
        for (final c in children)
          if (!c.isCompletedCopy && c.status == 0 && !kept.contains(c.id))
            c.copyWith(status: status, completedAt: now),
      ],
    );
  }
  // 4. 다음 발생일이 있으면: 완료한 회차를 새 할 일 행으로 남기고(반복 규칙 없음), 원본을 다음 회차로 옮긴다.
  final copy = completedOriginal.copyWith(
    id: newId(),
    status: status,
    rule: null,
    isCompletedCopy: true,
  );
  final delta = next.difference(start);
  DateTime? newDue;
  final due = task.due;
  if (due != null) {
    newDue = task.isAllDay
        ? addDays(
            startOfDay(next),
            daysBetween(start, due),
          ) // 종일: 새 시작을 그날 0시로, 원래 날짜 차이만큼 뒤가 마감
        : next.add(due.difference(start)); // 시간 지정: 마감 = 새 시작 + 원래 (마감 − 시작)
  }
  final newStart = task.isAllDay ? startOfDay(next) : next;

  // 규칙: COUNT 가 2 이상이면 1 줄이고, 완료 회차 수 확장 키를 1 올린 뒤 옛 시작일과 새 시작일 사이의 제외 날짜 수만큼 더 올린다.
  final oldDay = startOfDay(start);
  final newDay = startOfDay(next);
  final skippedBetween = task.exDates.where((e) {
    final d = startOfDay(e);
    return d.isAfter(oldDay) && d.isBefore(newDay);
  }).length;
  var rule = RepeatRule.tryParse(reduceCount(task.rule ?? ''));
  if (rule != null) {
    rule = rule.copyWith(
      completedCount: (rule.completedCount ?? 0) + 1 + skippedBetween,
    );
  }

  final movedOriginal = completedOriginal.copyWith(
    start: newStart,
    due: newDue,
    rule: rule == null ? task.rule : formatLike(task.rule, rule),
    status: 0,
    completedAt: null,
    progress: 0,
    focusMs: 0,
    repeatFirstDate: newStart,
    remindAt: null,
    snoozedAt: null,
    // 체크리스트 항목의 날짜 이동과 체크 해제는 체크리스트 모드일 때만 한다.
    items: task.isChecklist
        ? [
            for (final i in task.items)
              i.copyWith(date: i.date?.add(delta), checked: false),
          ]
        : task.items,
  );

  // 하위 할 일 처리 (다음 발생일이 있을 때). 하위 할 일의 날짜는 바꾸지 않는다.
  final childCopies = <RepeatTask>[];
  final reset = <RepeatTask>[];
  final moved = <RepeatTask>[];
  for (final c in children) {
    if (c.isCompletedCopy) {
      moved.add(c.copyWith(parentId: copy.id));
      continue;
    }
    childCopies.add(
      c.copyWith(
        id: newId(),
        parentId: copy.id,
        status: status,
        completedAt: now,
        rule: null,
        isCompletedCopy: true,
      ),
    );
    reset.add(
      c.copyWith(
        status: 0,
        completedAt: null,
        progress: 0,
        focusMs: 0,
        items: [for (final i in c.items) i.copyWith(checked: false)],
      ),
    );
  }
  return RepeatCompleteResult(
    seriesEnded: false,
    original: movedOriginal,
    completedCopy: copy,
    childCopies: childCopies,
    childrenReset: reset,
    movedCopies: moved,
    undoTargetIds: [copy.id, for (final c in childCopies) c.id],
    resetFocus: true,
    rescheduleReminders: true,
  );
}

/// §5.9.4 완료 처리의 다음 발생일. 밀려서 횟수가 하나 줄어 셈해지는 바람에 다음이 없어졌고 남은 `COUNT` 가 2 이상이면
/// 오늘 이후의 첫 발생일이다 (6A 결A5, Q171). `COUNT` 를 1 줄이는 것은 부르는 쪽이 한다. 종료일이 지났으면 없다.
DateTime? _nextForCompletion(RepeatTask task, DateTime now, DateTime today) {
  DateTime? of(String? rule) => nextOccurrence(
    ruleText: rule,
    start: task.start,
    basis: task.basis,
    today: today,
    completedAt: now,
    exDates: task.exDates,
  );
  final next = of(task.rule);
  final rule = task.parsedRule;
  if (next != null || rule == null || (rule.count ?? 0) < 2) {
    return next;
  }
  return of(formatLike(task.rule, rule.withoutPart('COUNT')));
}

/// 반복 규칙이 있는 하위와 그 아래의 ID.
Set<String> _repeatingSubtrees(List<RepeatTask> children) {
  final ids = {
    for (final c in children)
      if ((c.rule ?? '').isNotEmpty) c.id,
  };
  var grew = ids.isNotEmpty;
  while (grew) {
    grew = false;
    for (final c in children) {
      if (ids.contains(c.parentId) && ids.add(c.id)) {
        grew = true;
      }
    }
  }
  return ids;
}

/// 「이 회차만」 경로 (캘린더에서 뒷 회차를 완료) 결과.
class RepeatThisOnlyResult {
  const RepeatThisOnlyResult({required this.original, this.completedCopy});

  /// 저장할 원본. 날짜를 옮기지 않고 `COUNT` 를 줄이고 그 회차 시작일을 제외 날짜에 넣는다 (다음 발생일이 없으면 원본 완료).
  final RepeatTask original;
  final RepeatTask? completedCopy;
}

/// 「이 회차만」 경로: [occurrenceStart] 는 완료하는 회차(가상 회차)의 시작.
RepeatThisOnlyResult completeThisOccurrenceOnly({
  required RepeatTask task,
  required DateTime occurrenceStart,
  required int status,
  required DateTime now,
  required DateTime today,
  required String Function() newId,
}) {
  final start = task.start;
  // 1. 완료 시각을 넣는다. 다음 발생일(이 회차 뒤)이 없으면 원본을 완료로 저장하고 끝낸다.
  final later = occurrences(
    ruleText: task.rule,
    start: start,
    basis: task.basis,
    today: today,
    exDates: task.exDates,
    limit: 2000,
    callerLowerBound: occurrenceStart,
  ).where((d) => d.isAfter(occurrenceStart));
  if (start == null || later.isEmpty) {
    return RepeatThisOnlyResult(
      original: task.copyWith(completedAt: now, status: status),
    );
  }
  // 2. 완료 사본: 완료 시각 = 지금, 반복 규칙 없음, 기준 "2", 제외 날짜 비움, 시작·마감 = 그 회차의 날짜.
  final due = task.due;
  final copy = task.copyWith(
    id: newId(),
    status: status,
    completedAt: now,
    rule: null,
    basis: completedCopyBasis,
    exDates: const [],
    start: occurrenceStart,
    due: due == null ? null : occurrenceStart.add(due.difference(start)),
    isCompletedCopy: true,
  );
  // 3. 원본은 미완료로 두고 날짜를 옮기지 않는다. COUNT 를 줄이고 그 회차 시작일을 원본의 제외 날짜에 넣는다.
  final rule = task.rule == null ? null : reduceCount(task.rule!);
  return RepeatThisOnlyResult(
    original: task.copyWith(
      rule: rule,
      exDates: [...task.exDates, occurrenceStart],
    ),
    completedCopy: copy,
  );
}
