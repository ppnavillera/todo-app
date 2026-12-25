/// 반복 종료 조건 읽기·바꾸기 — spec.md §5.9.3. 종료 창은 「날짜별로 종료」·「카운트로 종료」이고 끝 없음은 ✕ 다 [확인: 원본 화면].
library;

import 'repeat_rule.dart';
import 'repeat_task.dart';

/// 「카운트로 종료」의 고를 수 있는 횟수 [확인: 원본 화면 `40b`: 2~200, 처음 2].
const int repeatCountMin = 2;
const int repeatCountMax = 200;

/// 종료 조건. 끝 없음은 null 로 나타낸다.
sealed class RepeatEnd {
  const RepeatEnd();
}

class RepeatEndCount extends RepeatEnd {
  const RepeatEndCount(this.count);

  final int count;

  @override
  bool operator ==(Object other) =>
      other is RepeatEndCount && other.count == count;

  @override
  int get hashCode => count.hashCode;

  @override
  String toString() => 'COUNT=$count';
}

/// [date] 는 마지막 날(그 날 0시).
class RepeatEndDate extends RepeatEnd {
  const RepeatEndDate(this.date);

  final DateTime date;

  @override
  bool operator ==(Object other) =>
      other is RepeatEndDate && other.date == date;

  @override
  int get hashCode => date.hashCode;

  @override
  String toString() => 'UNTIL=${_ymd(date)}';
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

/// 규칙의 종료 조건. 횟수가 있으면 횟수, 아니면 종료일(날짜 부분), 둘 다 없으면 null. `COUNT=0` 은 횟수 없음이다 (Q50).
RepeatEnd? repeatEndOf(String? ruleText) {
  final rule = RepeatRule.tryParse(ruleText);
  if (rule == null) {
    return null;
  }
  final count = rule.count;
  if (count != null && count > 0) {
    return RepeatEndCount(count);
  }
  final match = RegExp(r'^(\d{4})(\d{2})(\d{2})').firstMatch(rule.until ?? '');
  if (match == null) {
    return null;
  }
  return RepeatEndDate(
    DateTime.utc(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    ),
  );
}

/// 목록 줄에 반복 그림을 보이는가. 남은 횟수가 1인 마지막 회차의 줄에는 없다 [확인: 원본 화면 `62`·`62b`].
bool showsRepeatMark(String? ruleText) =>
    (ruleText?.isNotEmpty ?? false) &&
    repeatEndOf(ruleText) != const RepeatEndCount(1);

/// [ruleText] 의 종료 조건을 [end] 로 바꾼 규칙. null 이면 `COUNT`·`UNTIL` 을 모두 지운다. 규칙을 읽을 수 없으면 그대로.
String withRepeatEnd(String ruleText, RepeatEnd? end) {
  final rule = RepeatRule.tryParse(ruleText);
  if (rule == null) {
    return ruleText;
  }
  var next = rule.withoutPart('COUNT').withoutPart('UNTIL');
  switch (end) {
    case RepeatEndCount(:final count):
      next = next.withPart('COUNT', '$count');
    case RepeatEndDate(:final date):
      next = next.withPart('UNTIL', _ymd(date));
    case null:
      break;
  }
  return formatLike(ruleText, next);
}
