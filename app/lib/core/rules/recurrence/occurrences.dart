/// 발생일 계산 — spec.md §5.9.4 「발생일 계산」 [확인]. 표준 반복기(RRULE 의미) 위에 보정(`normalize.dart`)을 얹는다.
///
/// 모든 날짜·시각은 벽시계 값(UTC 플래그 `DateTime`)이다. 「오늘」은 벽시계 값으로 받는다 (시계를 직접 읽지 않음).
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'holidays.dart';
import 'normalize.dart';
import 'repeat_rule.dart';

/// §5.9.4 [확인] 반복기는 최대 3000번까지만 돈다 (policies 의 동기화 값과 무관).
const int maxOccurrenceIterations = 3000;

/// §5.9.4 [확인] 날짜형 종료일은 그날 0시 + 1일 − 1초를 상한으로 바꾼다 (policies 값과 무관).
const Duration _dateUntilMargin = Duration(seconds: 1);

/// 반복기가 한 규칙에서 발생일 없이 도는 최대 주기 수 (BYMONTHDAY=0 처럼 영원히 비는 규칙을 끊는다). 동작 한도가 아니라 안전 장치다.
const int _maxPeriods = 50000;

/// 계산 시작점과 하한 기준일 (§5.9.4 표).
class OccurrenceBase {
  const OccurrenceBase(this.startPoint, this.lowerBound);

  final DateTime startPoint;

  /// 이 시각보다 이른 발생일은 건너뛴다. null 이면 하한 없음.
  final DateTime? lowerBound;
}

/// §5.9.4 「계산 시작점과 하한 기준일」 표 [확인].
///
/// | 기준 | 계산 시작점 | 하한 |
/// |---|---|---|
/// | `"0"` | 할 일 시작일 | 없음 |
/// | `"1"` | 완료 시각으로 만든 날짜(+ 원래 시작 시각 [추정]). 완료 시각이 없으면 계산하지 않는다(null) | 완료 처리에서는 없음 |
/// | `"2"` | 할 일 시작일 | 완료 처리에서는 오늘 0시 [추정], 다른 경로에서는 [callerLowerBound] |
/// | 빈 값 | 할 일 시작일 | 오늘 0시 [추정] |
OccurrenceBase? resolveOccurrenceBase({
  required String? basis,
  required DateTime start,
  required DateTime today,
  DateTime? completedAt,
  bool forCompletion = false,
  DateTime? callerLowerBound,
}) {
  final todayStart = startOfDay(today);
  switch (basis) {
    case '1':
      if (completedAt == null) {
        return null;
      }
      final point = completionBasisStartIsCompletedDayPlusOriginalTime
          ? DateTime.utc(completedAt.year, completedAt.month, completedAt.day, start.hour, start.minute, start.second)
          : completedAt;
      return OccurrenceBase(point, null);
    case '2':
      return OccurrenceBase(start, forCompletion ? (lowerBoundIsTodayMidnight ? todayStart : null) : callerLowerBound);
    case null:
    case '':
      return OccurrenceBase(start, lowerBoundIsTodayMidnight ? todayStart : null);
    default:
      return OccurrenceBase(start, null);
  }
}

/// 발생일 목록 (최대 [limit] 개). [forCompletion] 이면 계산 시작점보다 **늦은** 발생일만 센다 (시작일 자신은 빠진다).
///
/// - [rangeEnd]: 이 시각(포함)을 넘으면 멈춘다 (회차 펼치기용).
/// - [exDates]: 제외 날짜 (날짜로 비교). 제외 날짜는 넣지 않고, 횟수를 쓰는지는 [exDatesConsumeCountOverride] (기본 `exDatesConsumeCount`).
/// - 횟수가 있고 시작일(날짜만)이 기준일(하한이 있으면 하한, 없으면 계산 시작점)보다 이르면 남은 횟수를 하나 줄여서 센다.
List<DateTime> occurrences({
  required String? ruleText,
  required DateTime? start,
  required String? basis,
  required DateTime today,
  DateTime? completedAt,
  bool forCompletion = false,
  DateTime? callerLowerBound,
  List<DateTime> exDates = const [],
  int limit = 1,
  DateTime? rangeEnd,
  bool? exDatesConsumeCountOverride,
  int maxIterations = maxOccurrenceIterations,
}) {
  if (start == null || limit < 1) {
    return const [];
  }
  final base = resolveOccurrenceBase(
    basis: basis,
    start: start,
    today: today,
    completedAt: completedAt,
    forCompletion: forCompletion,
    callerLowerBound: callerLowerBound,
  );
  if (base == null) {
    return const [];
  }
  // §5.9.6 B 표준 의미 + §5.9.4 보정 [미확인] (`occurrencesStandardPlusNormalize`): 꺼져 있으면 보정 없이 표준 의미만.
  final normalized = occurrencesStandardPlusNormalize
      ? normalizeRule(ruleText, start: base.startPoint, storedBasis: basis)
      : _standardOnly(ruleText);
  if (normalized == null) {
    return const [];
  }
  final rule = normalized.rule;
  final consumeCount = exDatesConsumeCountOverride ?? exDatesConsumeCount;
  final excluded = {for (final d in exDates) ymdOf(d)};

  // COUNT=0 은 「지운 횟수」(원래 시리즈를 나눌 때, §5.9.8)라 횟수 없음으로 읽는다 (Q50).
  // 횟수가 있고 시작일(날짜만)이 기준일보다 이르면 남은 횟수를 1 줄여서 센다 [확인] — 「기준일」의 뜻은 Q48 임시 처리.
  var count = (rule.count != null && rule.count! > 0) ? rule.count : null;
  if (count != null) {
    final reference = base.lowerBound ?? base.startPoint;
    if (startOfDay(start).isBefore(startOfDay(reference))) {
      count -= 1;
    }
  }
  final upper = _untilUpper(rule.until);

  final result = <DateTime>[];
  var accepted = 0;
  var iterations = 0;
  for (final candidate in _candidates(rule, base.startPoint, normalized.monthDayLimit)) {
    iterations++;
    if (iterations > maxIterations) {
      break;
    }
    if (upper != null && candidate.isAfter(upper)) {
      break;
    }
    if (rangeEnd != null && candidate.isAfter(rangeEnd)) {
      break;
    }
    final isExcluded = excluded.contains(ymdOf(candidate));
    if (isExcluded && !consumeCount) {
      continue;
    }
    accepted++;
    if (count != null && accepted > count) {
      break;
    }
    if (isExcluded) {
      continue;
    }
    if (forCompletion && !candidate.isAfter(base.startPoint)) {
      continue;
    }
    final lower = base.lowerBound;
    if (lower != null && candidate.isBefore(lower)) {
      continue;
    }
    result.add(candidate);
    if (result.length >= limit) {
      break;
    }
  }
  return result;
}

NormalizedRule? _standardOnly(String? ruleText) {
  final rule = RepeatRule.tryParse(ruleText);
  return rule == null || rule.isNone ? null : NormalizedRule(rule);
}

/// 다음 발생일 (완료 처리용): 발생일 목록을 1개만 구했을 때의 첫 항목. 비면 null. 반복 할 일이 아니면(규칙 없음) null.
DateTime? nextOccurrence({
  required String? ruleText,
  required DateTime? start,
  required String? basis,
  required DateTime today,
  DateTime? completedAt,
  List<DateTime> exDates = const [],
}) {
  final list = occurrences(
    ruleText: ruleText,
    start: start,
    basis: basis,
    today: today,
    completedAt: completedAt,
    forCompletion: true,
    exDates: exDates,
  );
  return list.isEmpty ? null : list.first;
}

/// 종료일의 상한 (`Z` 붙은 UTC 표기도 시간대 변환 없이 벽시계로 읽는다 — Q49 임시 처리). 날짜형(`yyyymmdd`)은 그날 0시 + 1일 − 1초 (당일 발생일 포함), 날짜·시각형은 그 시각 − 1초 [추정].
DateTime? _untilUpper(String? until) {
  if (until == null || !isValidUntil(until)) {
    return null;
  }
  final y = int.parse(until.substring(0, 4));
  final mo = int.parse(until.substring(4, 6));
  final d = int.parse(until.substring(6, 8));
  if (until.length == 8) {
    return DateTime.utc(y, mo, d + 1).subtract(_dateUntilMargin);
  }
  final h = int.parse(until.substring(9, 11));
  final mi = int.parse(until.substring(11, 13));
  final s = int.parse(until.substring(13, 15));
  return DateTime.utc(y, mo, d, h, mi, s).subtract(dateTimeUntilMargin);
}

bool _skipped(RepeatRule rule, DateTime c) {
  for (final k in rule.skip) {
    switch (k) {
      case 'HOLIDAY':
        if (isHoliday(c)) return true;
      case 'WEEKEND':
        if (isWeekend(c)) return true;
      case 'OFFICIAL_WORKDAY':
        if (isOfficialWorkday(c)) return true;
    }
  }
  return false;
}

const Map<String, int> _weekdayByCode = {'MO': 1, 'TU': 2, 'WE': 3, 'TH': 4, 'FR': 5, 'SA': 6, 'SU': 7};

/// `BYDAY` 토큰 → (주차 또는 null, 요일). `2TU` → (2, 2), `-1FR` → (-1, 5), `MO` → (null, 1).
(int?, int)? _parseByDay(String token) {
  final m = RegExp(r'^([+-]?\d+)?([A-Za-z]{2})$').firstMatch(token.trim());
  if (m == null) {
    return null;
  }
  final weekday = _weekdayByCode[m.group(2)!.toUpperCase()];
  if (weekday == null) {
    return null;
  }
  return (m.group(1) == null ? null : int.parse(m.group(1)!), weekday);
}

Iterable<DateTime> _candidates(RepeatRule rule, DateTime s, int? monthDayLimit) sync*  {
  if (rule.isErule) {
    if (!rule.isDatesMode) {
      return;
    }
    final dates = <DateTime>[
      for (final t in rule.byDate)
        if (RegExp(r'^\d{8}$').hasMatch(t))
          DateTime.utc(int.parse(t.substring(0, 4)), int.parse(t.substring(4, 6)), int.parse(t.substring(6, 8)),
              s.hour, s.minute, s.second),
    ]..sort();
    DateTime? last;
    for (final c in dates) {
      if (c.isBefore(s) || c == last) {
        continue;
      }
      last = c;
      if (rule.skip.contains('HOLIDAY') && isHoliday(c)) {
        continue;
      }
      yield c;
    }
    return;
  }
  final interval = rule.interval;
  final time = Duration(hours: s.hour, minutes: s.minute, seconds: s.second, milliseconds: s.millisecond);
  DateTime atTime(DateTime day) => startOfDay(day).add(time);
  final byDayParsed = [for (final t in rule.byDay) ?_parseByDay(t)];
  final byMonth = rule.byMonth;
  final byMonthDay = rule.byMonthDay;

  switch (rule.freq) {
    case 'SECONDLY':
    case 'MINUTELY':
    case 'HOURLY':
      final unit = rule.freq == 'SECONDLY'
          ? const Duration(seconds: 1)
          : rule.freq == 'MINUTELY'
              ? const Duration(minutes: 1)
              : const Duration(hours: 1);
      for (var k = 0; k < _maxPeriods; k++) {
        final c = s.add(unit * (k * interval));
        if (!_skipped(rule, c)) yield c;
      }
    case 'DAILY':
      for (var k = 0; k < _maxPeriods; k++) {
        final c = atTime(addDays(startOfDay(s), k * interval));
        if (byDayParsed.isNotEmpty && !byDayParsed.any((b) => b.$2 == c.weekday)) continue;
        if (byMonth.isNotEmpty && !byMonth.contains(c.month)) continue;
        if (byMonthDay.isNotEmpty && !_monthDayMatches(byMonthDay, c)) continue;
        if (!_skipped(rule, c)) yield c;
      }
    case 'WEEKLY':
      final weekdays = byDayParsed.isEmpty ? [s.weekday] : ({for (final b in byDayParsed) b.$2}.toList()..sort());
      final firstWeek = addDays(startOfDay(s), -(s.weekday - 1)); // 주의 첫 요일은 월요일 (WKST 기본)
      for (var k = 0; k < _maxPeriods; k++) {
        final weekStart = addDays(firstWeek, 7 * interval * k);
        for (final wd in weekdays) {
          final c = atTime(addDays(weekStart, wd - 1));
          if (c.isBefore(s)) continue;
          if (byMonth.isNotEmpty && !byMonth.contains(c.month)) continue;
          if (!_skipped(rule, c)) yield c;
        }
      }
    case 'MONTHLY':
      for (var k = 0; k < _maxPeriods; k++) {
        final idx = s.year * 12 + (s.month - 1) + k * interval;
        final year = idx ~/ 12;
        final month = idx % 12 + 1;
        for (final day in _monthDays(rule, year, month, s, byDayParsed, byMonthDay, monthDayLimit)) {
          final c = atTime(day);
          if (c.isBefore(s)) continue;
          if (!_skipped(rule, c)) yield c;
        }
      }
    case 'YEARLY':
      final months = byMonth.isEmpty ? [s.month] : ([...byMonth]..sort());
      for (var k = 0; k < _maxPeriods; k++) {
        final year = s.year + k * interval;
        for (final month in months) {
          for (final day in _monthDays(rule, year, month, s, byDayParsed, byMonthDay, null, yearly: true)) {
            final c = atTime(day);
            if (c.isBefore(s)) continue;
            if (!_skipped(rule, c)) yield c;
          }
        }
      }
    default:
      return;
  }
}

bool _monthDayMatches(List<int> days, DateTime c) {
  final last = daysInMonth(c.year, c.month);
  for (final v in days) {
    if (v == c.day || (v < 0 && last + 1 + v == c.day)) return true;
  }
  return false;
}

/// 한 달 안의 후보 날짜(그 날 0시). 표준 의미: BYMONTHDAY(음수는 말일부터), 없으면 BYDAY(주차 있으면 n번째, 없으면 모든 그 요일),
/// 둘 다 없으면 시작일의 일자(그 달에 없으면 건너뜀). 같은 날이 두 번 나오면 한 번만 [추정] (`dedupeSameDayMonthDays`).
List<DateTime> _monthDays(
  RepeatRule rule,
  int year,
  int month,
  DateTime s,
  List<(int?, int)> byDay,
  List<int> byMonthDay,
  int? monthDayLimit, {
  bool yearly = false,
}) {
  final last = daysInMonth(year, month);
  final days = <int>[];
  if (!yearly && workdayFlagFirstLastOfMonth && rule.workday != null && byMonthDay.isEmpty && byDay.isEmpty) {
    // 근무일 플래그: 그달 첫(1)·마지막(−1) 근무일 [추정] (`workdayFlagFirstLastOfMonth`).
    final d = rule.workday! > 0 ? firstWorkdayOfMonth(year, month) : lastWorkdayOfMonth(year, month);
    return [d];
  }
  if (byMonthDay.isNotEmpty) {
    for (final v in byMonthDay) {
      // 0 은 표준에서 잘못된 값이라 발생일이 없다 [추정] (`solarMonthDayZeroMeansNoOccurrence`). 반대 갈래의 뜻은 명세에 없어
      // 0 을 그달 말일 뒤(범위 밖) 날로 읽는 아래 범위 검사에서 걸러진다.
      if (v == 0 && solarMonthDayZeroMeansNoOccurrence) continue;
      final day = v > 0 ? v : last + 1 + v;
      if (day >= 1 && day <= last) days.add(day);
    }
    if (byDay.isNotEmpty) {
      days.removeWhere((d) => !byDay.any((b) => b.$2 == DateTime.utc(year, month, d).weekday));
    }
  } else if (byDay.isNotEmpty) {
    for (final b in byDay) {
      days.addAll(_weekdayDays(year, month, b.$2, b.$1));
    }
  } else if (s.day <= last) {
    days.add(s.day);
  }
  var out = dedupeSameDayMonthDays ? days.toSet().toList() : [...days];
  out.sort();
  if (monthDayLimit != null) {
    out = [for (final d in out) if (d <= monthDayLimit) d];
  }
  return [for (final d in out) DateTime.utc(year, month, d)];
}

List<int> _weekdayDays(int year, int month, int weekday, int? nth) {
  final last = daysInMonth(year, month);
  final all = [
    for (var d = 1; d <= last; d++)
      if (DateTime.utc(year, month, d).weekday == weekday) d,
  ];
  if (nth == null) {
    return all;
  }
  final idx = nth > 0 ? nth - 1 : all.length + nth;
  return idx >= 0 && idx < all.length ? [all[idx]] : const [];
}
