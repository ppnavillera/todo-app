/// 반복 할 일의 편집·삭제 범위 — spec.md §5.9.8 [확인]. B-flutter.md §2.
///
/// 범위 판정(두 표를 위에서부터 순서대로)과 범위별 결과 계산. 화면·대화상자 문구는 이후 단계 (선택지 문구는 policies 의
/// `editScopeChoiceLabels`).
library;

import '../policies/policies.dart';
import '../recurrence/past_cycles.dart';
import '../recurrence/rebuild_rule.dart';
import '../recurrence/remove_occurrence.dart';
import '../recurrence/repeat_basis.dart';
import '../recurrence/repeat_rule.dart';
import '../recurrence/repeat_task.dart';
import '../time/wall_clock.dart';

export '../recurrence/remove_occurrence.dart';

/// 범위: 이 회차만 / 이 회차와 이후 / 모든 회차 (취소는 규칙이 판정하지 않는다 — 사용자가 대화상자를 닫은 것).
enum EditScope { thisOnly, thisAndFuture, all }

/// 범위 판정 결과. [scope] 가 정해졌고 [ask] 가 false 면 묻지 않고 그 범위. [ask] 가 true 면 [choices] 를 순서대로 묻는다.
/// [applies] 가 false 면 반복 할 일이 아니라 범위가 없다.
class ScopeDecision {
  const ScopeDecision.none()
    : applies = false,
      ask = false,
      scope = null,
      choices = const [];
  const ScopeDecision.decided(EditScope this.scope)
    : applies = true,
      ask = false,
      choices = const [];
  const ScopeDecision.ask(this.choices)
    : applies = true,
      ask = true,
      scope = null;

  final bool applies;
  final bool ask;
  final EditScope? scope;
  final List<EditScope> choices;

  @override
  bool operator ==(Object other) =>
      other is ScopeDecision &&
      other.applies == applies &&
      other.ask == ask &&
      other.scope == scope &&
      other.choices.length == choices.length &&
      List.generate(
        choices.length,
        (i) => choices[i] == other.choices[i],
      ).every((e) => e);

  @override
  int get hashCode => Object.hash(applies, ask, scope, choices.length);

  @override
  String toString() => !applies
      ? 'none'
      : ask
      ? 'ask($choices)'
      : 'decided($scope)';
}

/// 「날짜를 바꿀 때」 표 8줄 (위에서부터 순서대로) [확인].
///
/// [web] 이면 범위를 묻지 않고 시리즈 전체에 적용한다 [확인: 웹 기준] (호출하는 쪽이 플랫폼을 넘긴다).
ScopeDecision decideDateChangeScope({
  required bool isRepeating,
  bool repeatRemoved = false,
  bool onlyReminderChanged = false,
  String? basis,
  bool ruleChangedDirectly = false,
  bool isFirstOccurrence = true,
  bool fromCalendar = false,
  bool onlyTimeChanged = false,
  bool web = false,
}) {
  if (!isRepeating) {
    return const ScopeDecision.none();
  }
  if (web) {
    return const ScopeDecision.decided(EditScope.all);
  }
  if (repeatRemoved || onlyReminderChanged) {
    return const ScopeDecision.decided(EditScope.all);
  }
  if (basis == '1') {
    return const ScopeDecision.decided(EditScope.all);
  }
  if (ruleChangedDirectly) {
    return const ScopeDecision.decided(EditScope.thisAndFuture);
  }
  if (isFirstOccurrence) {
    return fromCalendar
        ? const ScopeDecision.ask([EditScope.thisOnly, EditScope.all])
        : const ScopeDecision.decided(EditScope.all);
  }
  return onlyTimeChanged
      ? const ScopeDecision.ask([
          EditScope.thisOnly,
          EditScope.thisAndFuture,
          EditScope.all,
        ])
      : const ScopeDecision.ask([EditScope.thisOnly, EditScope.thisAndFuture]);
}

/// 「지울 때」 표 6줄 (위에서부터 순서대로) [확인]. [deleteTypeDay] 는 삭제 유형 「하루」 (어느 화면이 쓰는지 [미확인]).
ScopeDecision decideDeleteScope({
  required bool isRepeating,
  String? basis,
  bool deleteTypeDay = false,
  bool isFirstOccurrence = true,
  bool fromCalendar = false,
  bool web = false,
}) {
  if (!isRepeating) {
    return const ScopeDecision.none();
  }
  if (web) {
    return const ScopeDecision.decided(EditScope.all);
  }
  if (basis == '1') {
    return const ScopeDecision.decided(EditScope.all);
  }
  if (deleteTypeDay) {
    return const ScopeDecision.decided(EditScope.all);
  }
  if (!isFirstOccurrence) {
    return const ScopeDecision.ask([
      EditScope.thisOnly,
      EditScope.thisAndFuture,
      EditScope.all,
    ]);
  }
  return fromCalendar
      ? const ScopeDecision.ask([EditScope.thisOnly, EditScope.all])
      : const ScopeDecision.decided(EditScope.all);
}

enum DeleteAction { none, trash, permanent }

/// 범위별 결과.
class ScopeEditResult {
  const ScopeEditResult({
    this.original,
    this.created,
    this.keepModifiedAt = false,
    this.deleteAction = DeleteAction.none,
    this.alsoPendingDelete = false,
    this.originalCountCleared = false,
  });

  /// 저장할 원본 (고치지 않으면 null).
  final RepeatTask? original;

  /// 새로 만들 할 일 (시리즈 나누기의 새 시리즈, 「이 회차만」 + 날짜 변경의 복제본).
  final RepeatTask? created;

  /// 원본의 수정 시각을 바꾸지 않고 저장한다 (시리즈 나누기의 원래 시리즈).
  final bool keepModifiedAt;

  /// 원본(시리즈 전체)에 대한 삭제 처리: 휴지통 또는 영구 삭제.
  final DeleteAction deleteAction;

  /// 「이 회차와 이후」 삭제: 규칙에 끝 날짜를 넣어 바로 저장한 뒤 그 할 일도 삭제 대기에 넣는다 (확정 때 휴지통, 정책 [deleteFromThisAndFutureAlsoTrashesTask]).
  final bool alsoPendingDelete;

  /// 시리즈 나누기에서 원래 시리즈의 `COUNT` 를 0 으로 지웠는가.
  final bool originalCountCleared;
}

/// 시리즈 나누기 (Q50 임시 처리: `COUNT` 는 `COUNT=0` 으로 지우고 새 시리즈 남은 횟수 = 원래 `COUNT` − 그 회차 앞 회차 수): 원래 시리즈의 규칙에 그 회차를 기준으로 한 `UNTIL` 을 넣고(`COUNT` 는 0 으로 지움) 새 규칙은 새 시작 기준.
RepeatRule _truncated(
  RepeatRule rule,
  DateTime occurrenceStart, {
  bool dayBefore = seriesSplitUntilIsDayBefore,
}) {
  final until = dayBefore
      ? addDays(startOfDay(occurrenceStart), -1)
      : startOfDay(occurrenceStart);
  final text =
      '${until.year.toString().padLeft(4, '0')}${until.month.toString().padLeft(2, '0')}${until.day.toString().padLeft(2, '0')}';
  var next = rule;
  if (rule.hasPart('COUNT')) {
    next = next.withPart('COUNT', '0');
  }
  return next.withPart('UNTIL', text);
}

/// 날짜를 바꾼 뒤의 범위별 결과.
///
/// - [scope] = thisAndFuture & 첫 회차가 아님: 시리즈 나누기.
/// - [scope] = thisAndFuture & 첫 회차: 모든 회차를 고친 것과 같이 원본 자체를 고친다.
/// - [scope] = thisOnly: 복제본 + 원본 「이 회차 빼기」.
/// - [scope] = all: 새 할 일 없이 원본을 고친다.
ScopeEditResult applyDateChange({
  required EditScope scope,
  required RepeatTask task,
  required DateTime occurrenceStart,
  required bool isFirstOccurrence,
  required DateTime newStart,
  DateTime? newDue,
  required DateTime today,
  required String Function() newId,
  bool onlyReminderChanged = false,
  bool repeatChanged = false,
  String? newRule,
  String? newBasis,
  bool? dayBeforeUntil,
}) {
  final start = task.start;
  if (scope == EditScope.thisAndFuture && !isFirstOccurrence) {
    final rule = RepeatRule.tryParse(task.rule);
    if (rule == null || start == null) {
      return ScopeEditResult(original: task);
    }
    // 1~2. 원본을 본떠 새 할 일을 만들고 바뀐 날짜를 넣는다. 새 규칙을 새 시작일 기준으로 다시 만들고 남은 횟수를 다시 센다.
    final basis = repeatChanged ? (newBasis ?? task.basis) : task.basis;
    final baseRule = repeatChanged ? (newRule ?? task.rule) : task.rule;
    var created = task.copyWith(
      id: newId(),
      start: newStart,
      due: newDue,
      rule: rebuildRuleForNewDate(baseRule, basis: basis, newStart: newStart),
      basis: basis,
      repeatFirstDate: newStart,
      exDates: [
        for (final e in task.exDates)
          if (!e.isBefore(occurrenceStart)) e,
      ],
    );
    final count = rule.count;
    if (count != null && count > 0 && !repeatChanged) {
      final n = pastCycleCount(
        task: task,
        openedStart: occurrenceStart,
        today: today,
      );
      final remaining = count - n;
      final createdRule = RepeatRule.tryParse(created.rule);
      if (createdRule != null) {
        created = created.copyWith(
          rule: formatLike(
            created.rule,
            createdRule.withPart('COUNT', '${remaining < 1 ? 1 : remaining}'),
          ),
        );
      }
    }
    // 3~4. 원래 시리즈의 규칙에 그 회차를 기준으로 한 UNTIL 을 넣고 수정 시각을 바꾸지 않고 저장한다.
    final truncated = _truncated(
      rule,
      occurrenceStart,
      dayBefore: dayBeforeUntil ?? seriesSplitUntilIsDayBefore,
    );
    return ScopeEditResult(
      original: task.copyWith(
        rule: formatLike(task.rule, truncated),
        exDates: [
          for (final e in task.exDates)
            if (e.isBefore(occurrenceStart)) e,
        ],
      ),
      created: created,
      keepModifiedAt: true,
      originalCountCleared: rule.hasPart('COUNT'),
    );
  }

  if (scope == EditScope.thisOnly) {
    // 그 회차를 새 할 일로 복제해 새 날짜를 넣는다. 반복 설정을 직접 바꿨다면 그 규칙과 기준을 복제본에 넣고, 아니면 반복을 모두 지운다.
    final cloneBasis = repeatChanged
        ? (newBasis ?? task.basis)
        : completedCopyBasis;
    final cloneRule = repeatChanged ? (newRule ?? task.rule) : null;
    final clone = task.copyWith(
      id: newId(),
      start: newStart,
      due: newDue,
      rule: cloneRule == null
          ? null
          : rebuildRuleForNewDate(
              cloneRule,
              basis: cloneBasis,
              newStart: newStart,
            ),
      basis: cloneBasis,
      exDates: const [],
      repeatId: null,
      repeatReminderAt: null,
      repeatFirstDate: null,
    );
    final removed = removeOccurrence(
      task: task,
      occurrenceStart: occurrenceStart,
      isFirstOccurrence: isFirstOccurrence,
      today: today,
    );
    return ScopeEditResult(original: removed.task, created: clone);
  }

  // all, 또는 첫 회차에서 고른 thisAndFuture: 원본 자체를 고친다.
  if (start == null) {
    return ScopeEditResult(
      original: task.copyWith(start: newStart, due: newDue),
    );
  }
  final originalNewStart = isFirstOccurrence
      ? newStart
      : start.add(newStart.difference(occurrenceStart));
  final length = task.due?.difference(start);
  final moved = task.copyWith(
    start: originalNewStart,
    due: isFirstOccurrence
        ? newDue
        : (length == null ? null : originalNewStart.add(length)),
    // 알림만 바꾼 경우가 아니면 제외 날짜를 모두 비운다.
    exDates: onlyReminderChanged ? task.exDates : const [],
  );
  return ScopeEditResult(
    original: moved.copyWith(
      rule: rebuildRuleForNewDate(
        moved.rule,
        basis: moved.basis,
        newStart: originalNewStart,
      ),
    ),
  );
}

/// 지운 뒤의 범위별 결과. [permanent] 는 호출하는 쪽이 넘기는 영구 삭제 표시.
ScopeEditResult applyDelete({
  required EditScope scope,
  required RepeatTask task,
  required DateTime occurrenceStart,
  required bool isFirstOccurrence,
  required DateTime today,
  bool permanent = false,
}) {
  switch (scope) {
    case EditScope.thisOnly:
      // 「이 회차 빼기」만 한다. 복제본을 만들지 않고 영구 삭제 표시도 쓰지 않는다.
      return ScopeEditResult(
        original: removeOccurrence(
          task: task,
          occurrenceStart: occurrenceStart,
          isFirstOccurrence: isFirstOccurrence,
          today: today,
        ).task,
      );
    case EditScope.thisAndFuture:
      if (isFirstOccurrence) {
        // 첫 회차: 모든 회차 삭제와 같음 (§5.9.8 「이 회차와 이후, 첫 회차에서 고름」 에서 끌어온 해석).
        return applyDelete(
          scope: EditScope.all,
          task: task,
          occurrenceStart: occurrenceStart,
          isFirstOccurrence: true,
          today: today,
          permanent: permanent,
        );
      }
      final rule = RepeatRule.tryParse(task.rule);
      return ScopeEditResult(
        original: rule == null
            ? task
            : task.copyWith(
                rule: formatLike(task.rule, _truncated(rule, occurrenceStart)),
              ),
        alsoPendingDelete: deleteFromThisAndFutureAlsoTrashesTask,
      );
    case EditScope.all:
      return ScopeEditResult(
        original: task.copyWith(exDates: const []),
        deleteAction: permanent ? DeleteAction.permanent : DeleteAction.trash,
      );
  }
}

/// 범위 선택지 문구 (policies `editScopeChoiceLabels` 순서: 현재 반복 / 지금부터 모든 반복 / 모든 반복).
String editScopeLabel(EditScope scope) => switch (scope) {
  EditScope.thisOnly => editScopeChoiceLabels[0],
  EditScope.thisAndFuture => editScopeChoiceLabels[1],
  EditScope.all => editScopeChoiceLabels[2],
};
