/// 화면이 반복 규칙에 묻는 것 — 달력의 옅은 회차 표시(§5.9.3, 원본 캡처 `30b`·`30c`)와 「반복 건너뛰기」를 누를 수 있는지(§5.9.3).
/// 읽기만 한다. 건너뛰기의 저장은 여기서 하지 않는다.
library;

import 'package:timezone/timezone.dart' as tz;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'normalize.dart';
import 'occurrences.dart';
import 'remove_occurrence.dart';
import 'repeat_end.dart';
import 'repeat_rule.dart';
import 'repeat_task.dart';

/// [from]~[to](날짜, 양 끝 포함) 안의 남은 회차 날짜. 선택한 날(시작일) 자신과 오늘보다 이른 날은 뺀다 (원본 `63`: 옅은 표시는 오늘부터).
///
/// 회차는 시작일부터 펼친다(하한을 두면 밀린 횟수 반복의 횟수가 하나 줄어든다). 완료일 기준(`"1"`)은 다음 날짜를 미리 알 수 없어 비어 있다.
/// 횟수 반복에서 규칙에 없는 시작일도 1회로 센다 (Q214, 알림 계획과 같다).
Set<DateTime> upcomingRepeatDays({
  required String? rule,
  required String? basis,
  required DateTime? start,
  required DateTime today,
  required DateTime from,
  required DateTime to,
  List<DateTime> exDates = const [],
}) {
  if (rule == null || start == null || basis == '1') {
    return const {};
  }
  final startDay = startOfDay(start);
  // 빈 기준은 occurrences 에서 오늘이 하한이 되므로, 펼치기에는 하한 없는 프리셋 기준을 쓴다.
  final expandBasis = (basis == null || basis.isEmpty) ? '2' : basis;
  var counted = rule;
  final end = repeatEndOf(rule);
  if (end is RepeatEndCount) {
    final first = occurrences(
      ruleText: rule,
      start: start,
      basis: expandBasis,
      today: today,
    );
    if (first.isNotEmpty && startOfDay(first.first) != startDay) {
      // `COUNT=0` 은 「횟수 없음」이라 남는 회차가 없으면 펼치지 않는다.
      if (end.count <= 1) {
        return const {};
      }
      counted = withRepeatEnd(rule, RepeatEndCount(end.count - 1));
    }
  }
  final list = occurrences(
    ruleText: counted,
    start: start,
    basis: expandBasis,
    today: today,
    exDates: exDates,
    limit: maxOccurrenceIterations,
    rangeEnd: addDays(startOfDay(to), 1).subtract(const Duration(seconds: 1)),
  );
  final first = startOfDay(from);
  final now = startOfDay(today);
  return {
    for (final c in list)
      if (startOfDay(c).isAfter(startDay) &&
          !startOfDay(c).isBefore(now) &&
          !startOfDay(c).isBefore(first))
        startOfDay(c),
  };
}

/// 「반복 건너뛰기」를 누를 수 있는가: 다음 발생일이 있어야 한다 (마지막 회차·종료일 도달·날짜 목록의 마지막 날이면 흐림, Q171).
/// 저장과 같은 계산(`removeOccurrence` 첫 회차 갈래, 횟수 갈래는 빠른 지정의 값)을 쓴다. [now] 는 시점이다.
///
/// `COUNT=1` 은 지금 회차가 마지막이다. 시작일이 규칙에 없으면 발생일 계산은 다음 날을 내지만, 시작일도 1회로 세므로(Q214)
/// 흐림이다 (5A 계약 A18). 완료 계산은 이 함수를 거치지 않는다.
bool canSkipOccurrence({
  required RepeatTask task,
  required DateTime now,
  tz.Location? taskZone,
  required tz.Location deviceZone,
}) {
  final rule = RepeatRule.tryParse(task.rule);
  final start = task.start;
  if (rule == null || rule.isNone || start == null || rule.count == 1) {
    return false;
  }
  final today = recurrenceNow(
    now,
    basis: task.basis,
    taskZone: taskZone,
    deviceZone: deviceZone,
  );
  return !removeOccurrence(
    task: task,
    occurrenceStart: start,
    isFirstOccurrence: true,
    today: today,
    reduceCountOnRemove: quickSkipReducesCount,
    raiseCompletedCount: quickSkipRaisesCompletedCount,
  ).noNextOccurrence;
}
