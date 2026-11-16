/// 반복 종료 조건 — spec.md §5.9.3 [확인].
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'repeat_rule.dart';

/// 기본 종료일 제안. 이미 정한 종료일 [existing] 이 있으면 그 값, 없으면 할 일 날짜 [taskDate] 에 아래 기간을 더한다:
/// 매일 +7일, 매주·매월 +1개월, 매년 +5년, 그 밖(초·분·시) +7일. 공식 근무일 반복이거나 「공식 근무일 건너뛰기」 플래그가
/// 켜져 있으면 주기와 상관없이 +1개월.
DateTime suggestEndDate(String? ruleText, DateTime taskDate, {DateTime? existing}) {
  if (existing != null) {
    return existing;
  }
  final rule = RepeatRule.tryParse(ruleText);
  final day = startOfDay(taskDate);
  if (rule != null && _isOfficialWorkdayRepeat(rule)) {
    return addMonths(day, 1);
  }
  switch (rule?.freq) {
    case 'WEEKLY':
    case 'MONTHLY':
      return addMonths(day, 1);
    case 'YEARLY':
      return addYears(day, 5);
    default:
      return addDays(day, 7);
  }
}

bool _isOfficialWorkdayRepeat(RepeatRule rule) {
  if (rule.skip.contains('OFFICIAL_WORKDAY')) {
    return true;
  }
  return rule.freq == 'DAILY' && rule.skip.contains('HOLIDAY') && rule.skip.contains('WEEKEND');
}

/// 횟수 줄이기: `COUNT` 가 2 이상일 때만 1 줄인다 (1이거나 없으면 그대로). 입력 문자열의 접두어·키 순서는 그대로 둔다.
/// `TK_COMPLETEDCOUNT` 는 건드리지 않는다.
String reduceCount(String ruleText) {
  final match = RegExp(r'(^|[;:])(COUNT=)(\d+)', caseSensitive: false).firstMatch(ruleText);
  if (match == null) {
    return ruleText;
  }
  final n = int.parse(match.group(3)!);
  if (n < 2) {
    return ruleText;
  }
  final start = match.start + match.group(1)!.length + match.group(2)!.length;
  return '${ruleText.substring(0, start)}${n - 1}${ruleText.substring(start + match.group(3)!.length)}';
}

/// 건너뛰기 뒤의 규칙. 한 회차 건너뛰기는 횟수를 줄이고(`skipOneReducesCount`), 지난 회차 「모두 건너뛰기」는 유지한다
/// (`skipAllReducesCount`). 갈래는 인자로도 바꿀 수 있다.
String ruleAfterSkip(String ruleText, {required bool all, bool? reducesOne, bool? reducesAll}) {
  final reduce = all ? (reducesAll ?? skipAllReducesCount) : (reducesOne ?? skipOneReducesCount);
  return reduce ? reduceCount(ruleText) : ruleText;
}

/// `COUNT=n` 시리즈가 완료로 끝나는지: 줄이기는 2 이상에서만 하므로 정확히 n번 완료하면 끝난다. [completedTimes] 번 완료한 뒤
/// 남은 횟수 (0 이면 다음 발생일 없음).
int? remainingCountAfter(int? count, int completedTimes) {
  if (count == null) {
    return null;
  }
  final left = count - completedTimes;
  return left < 0 ? 0 : left;
}
