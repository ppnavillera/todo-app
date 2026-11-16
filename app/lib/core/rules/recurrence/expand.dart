/// 회차 펼치기 — spec.md §5.13.1 [추정: smali 단서], Q12 결정.
///
/// 기준일 −30일 ~ +60일을 §5.9.4 규칙(보정 → 3000번 상한 → 종료일·횟수 → 제외 날짜)으로 펼친다. 구간 값은 policies 만 쓴다
/// (`occurrenceExpandDaysBefore`/`After`), 양 끝 날짜 포함은 `occurrenceExpandIncludesBothEnds` (새로 정함).
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'occurrences.dart';

/// [baseDate] 기준 구간의 발생일. [includeBothEnds] 가 true 면 −30일과 +60일 날짜를 모두 넣는다 (매일 반복 91개),
/// false 면 양 끝을 뺀다 (89개).
List<DateTime> expandOccurrences({
  required String? ruleText,
  required DateTime? start,
  required String? basis,
  required DateTime baseDate,
  DateTime? completedAt,
  List<DateTime> exDates = const [],
  int daysBefore = occurrenceExpandDaysBefore,
  int daysAfter = occurrenceExpandDaysAfter,
  bool includeBothEnds = occurrenceExpandIncludesBothEnds,
}) {
  final base = startOfDay(baseDate);
  final from = addDays(base, -daysBefore);
  final to = addDays(base, daysAfter);
  final fromDay = includeBothEnds ? from : addDays(from, 1);
  final toDay = includeBothEnds ? to : addDays(to, -1);
  final list = occurrences(
    ruleText: ruleText,
    start: start,
    basis: (basis == null || basis.isEmpty) ? '0' : basis,
    today: base,
    completedAt: completedAt,
    exDates: exDates,
    limit: maxOccurrenceIterations,
    rangeEnd: addDays(toDay, 1).subtract(const Duration(milliseconds: 1)),
    callerLowerBound: fromDay,
  );
  return [
    for (final d in list)
      if (!d.isBefore(fromDay) && d.isBefore(addDays(toDay, 1))) d,
  ];
}
