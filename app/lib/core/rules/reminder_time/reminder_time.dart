/// 알림 시각 계산 — spec.md §5.10.3~§5.10.5 [확인]. B-flutter.md §2.
///
/// 날짜·시각은 벽시계 값(UTC 플래그 `DateTime`)이다. 오프셋은 **달력 기준**으로 더하고 뺀다 (3월 31일의 1개월 전 = 2월 28일,
/// 서머타임 날에도 벽시계 기준 — Q38).
library;

import '../recurrence/occurrences.dart';
import '../recurrence/repeat_rule.dart';
import '../time/wall_clock.dart';
import 'trigger.dart';

export 'reminder_custom.dart';
export 'reminder_options.dart';
export 'reminder_selection.dart';
export 'trigger.dart';

/// 기준 시각 [base] 에 [trigger] 의 오프셋을 달력 기준으로 더하거나 빼고 초·밀리초를 0으로 자른다.
DateTime applyReminderOffset(ReminderTrigger trigger, DateTime base) {
  final sign = trigger.before ? -1 : 1;
  var t = addMonths(
    base,
    sign * ((trigger.years ?? 0) * 12 + (trigger.months ?? 0)),
  );
  t = addDays(t, sign * ((trigger.weeks ?? 0) * 7 + (trigger.days ?? 0)));
  t = t.add(
    Duration(
      hours: sign * (trigger.hours ?? 0),
      minutes: sign * (trigger.minutes ?? 0),
      seconds: sign * (trigger.seconds ?? 0),
    ),
  );
  return DateTime.utc(t.year, t.month, t.day, t.hour, t.minute);
}

/// 알림 시각 (§5.10.3). 시작일이 없으면 알림이 없다. 종일 할 일이면 끝 시각 = 마감 − 24시간. 기준이 없으면(끝 기준인데 마감이 없음) 알림이 없다.
DateTime? reminderAt(
  ReminderTrigger trigger, {
  required DateTime? start,
  DateTime? due,
  bool isAllDay = false,
}) {
  if (start == null) {
    return null;
  }
  DateTime? end;
  if (due != null) {
    end = isAllDay ? addDays(due, -1) : due;
  }
  final base = trigger.relatedEnd ? end : start;
  if (base == null) {
    return null;
  }
  return applyReminderOffset(trigger, base);
}

/// 끝 기준 알림을 허용하는 조건 (§5.10.4): 시작과 마감이 둘 다 있고, 서로 다르고, 종일이 아닐 때만.
bool endAnchorAllowed({
  required DateTime? start,
  required DateTime? due,
  required bool isAllDay,
}) => start != null && due != null && start != due && !isAllDay;

/// 반복 할 일의 알림 한 건 (§5.10.5).
class RecurringReminder {
  const RecurringReminder(this.trigger, this.occurrenceStart, this.at);

  final ReminderTrigger trigger;
  final DateTime occurrenceStart;
  final DateTime at;
}

/// 반복 할 일의 알림 (§5.10.5): 알림이 없으면 빈 목록, 오늘부터 발생일 3개(끝 기준 알림용 발생일은 따로 구해 합침),
/// 할 일 길이 = 끝 시각 − 시작 (끝 시각은 마감, 종일이면 마감 − 24시간, 마감이 없으면 길이 0), (알림 × 발생일) 조합마다 알림 시각.
///
/// [isPending] 을 주면 「3개」를 발생일이 아니라 **아직 지나지 않은 알림**으로 센다 (Q180): 알림마다 [isPending] 인 것 3개다.
/// 발생일이 오늘부터 3개뿐이면 매일 반복의 「3일 전」은 한 번도 남지 않는다. [currentStart] 는 지금 회차의 시작으로, 규칙에 맞지
/// 않는 날이어도 회차로 친다 (Q181). [rangeEnd] 뒤에 시작하는 회차는 구하지 않는다.
List<RecurringReminder> recurringReminders({
  required List<String> reminders,
  required String? ruleText,
  required DateTime? start,
  DateTime? due,
  bool isAllDay = false,
  String? basis,
  required DateTime today,
  List<DateTime> exDates = const [],
  bool Function(DateTime at)? isPending,
  DateTime? currentStart,
  DateTime? rangeEnd,
}) {
  if (reminders.isEmpty || start == null) {
    return const [];
  }
  final end = due == null ? null : (isAllDay ? addDays(due, -1) : due);
  final length = end == null ? Duration.zero : end.difference(start);
  var all = occurrences(
    ruleText: ruleText,
    start: start,
    basis: basis == null || basis.isEmpty ? '0' : basis,
    today: today,
    exDates: exDates,
    limit: maxOccurrenceIterations,
    rangeEnd: rangeEnd,
  );
  if (currentStart != null) {
    all = _withCurrent(all, currentStart, ruleText, exDates);
  }
  final todayStart = startOfDay(today);
  // Q51 임시 처리 — 시작 기준 알림용: 시작이 오늘 이후인 발생일 3개. 끝 기준 알림용: 끝(시작 + 길이)이 오늘 이후인 발생일 3개.
  final forStart = isPending != null
      ? all
      : all.where((o) => !o.isBefore(todayStart)).take(3).toList();
  final forEnd = isPending != null
      ? all
      : all
            .where((o) => !o.add(length).isBefore(todayStart))
            .take(3)
            .toList();
  final result = <RecurringReminder>[];
  for (final text in reminders) {
    final trigger = ReminderTrigger.parse(text);
    var taken = 0;
    for (final o in trigger.relatedEnd ? forEnd : forStart) {
      final base = trigger.relatedEnd ? o.add(length) : o;
      final at = applyReminderOffset(trigger, base);
      if (isPending != null && !isPending(at)) {
        continue;
      }
      result.add(RecurringReminder(trigger, o, at));
      if (++taken == 3 && isPending != null) {
        break;
      }
    }
  }
  result.sort((a, b) {
    final c = a.occurrenceStart.compareTo(b.occurrenceStart);
    return c != 0 ? c : a.at.compareTo(b.at);
  });
  return result;
}

/// [all] 에 지금 회차 [current] 를 넣는다. 이미 있거나 제외 날짜면 그대로. 횟수 규칙은 지금 회차까지가 그 횟수라
/// 뒤의 회차를 하나 덜 쓴다.
List<DateTime> _withCurrent(
  List<DateTime> all,
  DateTime current,
  String? ruleText,
  List<DateTime> exDates,
) {
  final day = ymdOf(current);
  if (exDates.any((d) => ymdOf(d) == day) || all.any((o) => ymdOf(o) == day)) {
    return all;
  }
  final rule = RepeatRule.tryParse(ruleText);
  final count = rule?.count;
  final later = [
    for (final o in all)
      if (o.isAfter(current)) o,
  ];
  return [
    current,
    ...count != null && count > 0 ? later.take(count - 1) : later,
  ];
}
