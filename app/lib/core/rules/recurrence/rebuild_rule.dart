/// 날짜를 바꿀 때 규칙 다시 만들기 — spec.md §5.9.4 「날짜를 바꿀 때」 [확인].
library;

import 'preset.dart';
import 'repeat_rule.dart';
import 'repeat_task.dart';

/// 반복 기준이 `"0"` 이 아닌 반복 할 일(완료일 기준·프리셋·빈 값)의 날짜를 바꾸면 규칙을 새 날짜 [newStart] 로 다시 만든다.
/// 기준이 `"0"` 이거나(마감일 기준·날짜 직접 선택) 규칙을 읽지 못하면 원래 규칙을 그대로 돌려준다.
///
/// - 매주: 요일이 정확히 하나일 때만 새 날짜의 요일로 바꾼다 (여러 요일이면 그대로).
/// - 매월: 일자 모드면 `BYMONTHDAY` = 새 날짜의 일, n번째 요일 모드면 `BYDAY` = 새 날짜의 주차(5주차는 −1) + 요일.
/// - 매년: `BYMONTH`·`BYMONTHDAY` = 새 날짜의 월·일.
/// - 매일: 바꾸지 않는다.
String? rebuildRuleForNewDate(
  String? ruleText, {
  required String? basis,
  required DateTime newStart,
}) {
  final rule = RepeatRule.tryParse(ruleText);
  if (rule == null || rule.isErule || basis == '0') {
    return ruleText;
  }
  var next = rule;
  switch (rule.freq) {
    case 'WEEKLY':
      if (rule.byDay.length == 1) {
        next = rule.withPart('BYDAY', weekdayCode(newStart.weekday));
      }
    case 'MONTHLY':
      if (rule.byDay.isNotEmpty && rule.byMonthDay.isEmpty) {
        final week = (newStart.day - 1) ~/ 7 + 1;
        next = rule.withPart(
          'BYDAY',
          '${week == 5 ? -1 : week}${weekdayCode(newStart.weekday)}',
        );
      } else if (rule.byMonthDay.isNotEmpty) {
        next = rule.withPart('BYMONTHDAY', '${newStart.day}');
      }
    case 'YEARLY':
      next = rule
          .withPart('BYMONTH', '${newStart.month}')
          .withPart('BYMONTHDAY', '${newStart.day}');
    default:
      return ruleText;
  }
  return formatLike(ruleText, next);
}
