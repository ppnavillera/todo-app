/// 계산 전 규칙 보정 — spec.md §5.9.4 「계산 전 규칙 보정 (순서대로)」 1~8번 [확인].
library;

import 'package:timezone/timezone.dart' as tz;

import '../time/wall_clock.dart';
import 'repeat_rule.dart';

/// 보정을 마친 규칙. [monthDayLimit] 가 있으면 보정 7번이 −1 을 덧붙인 것이라, 그달 발생일의 일자가 이 값(원래 최대 일자)보다
/// 크면 버린다.
class NormalizedRule {
  const NormalizedRule(this.rule, {this.monthDayLimit});

  final RepeatRule rule;
  final int? monthDayLimit;

  /// 접두어 없는 규칙 문자열 (spec §5.9.6 A 표의 「계산에 쓰는 규칙」).
  String get text => rule.format(prefix: false);
}

/// 보정 2번: 기준 「지금」(벽시계). 반복 기준이 `"2"`(프리셋)이고 할 일에 시간대가 있으면 그 시간대의 현재 시각,
/// 아니면 기기 시간대의 현재 시각이다.
DateTime recurrenceNow(DateTime now, {required String? basis, tz.Location? taskZone, required tz.Location deviceZone}) {
  final zone = (basis == '2' && taskZone != null) ? taskZone : deviceZone;
  return wallOf(now, zone);
}

/// 종료일 형식: 길이 8(`yyyymmdd`)·15(`yyyymmddThhmmss`)·16(`…Z`) 이고 날짜 형식인 것.
bool isValidUntil(String until) {
  final len = until.length;
  if (len != 8 && len != 15 && len != 16) {
    return false;
  }
  final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})Z?)?$').firstMatch(until);
  if (m == null) {
    return false;
  }
  final month = int.parse(m.group(2)!);
  final day = int.parse(m.group(3)!);
  return month >= 1 && month <= 12 && day >= 1 && day <= 31;
}

/// 보정 1~8번. 규칙이 비었거나 시작일이 없거나 `FREQ=NONE` 이면 null(발생일 없음).
/// [storedBasis] 가 `"1"`(완료일 기준)이면 요일·일자 목록을 비운다.
NormalizedRule? normalizeRule(String? ruleText, {required DateTime? start, required String? storedBasis}) {
  // 1. 규칙이 비었거나, 시작일이 없거나, FREQ=NONE 이면 발생일 없음.
  var rule = RepeatRule.tryParse(ruleText);
  if (rule == null || start == null || rule.isNone) {
    return null;
  }
  if (rule.isErule) {
    return NormalizedRule(rule);
  }
  // 3. 횟수가 1이 아니면 종료일 형식을 검사한다 (COUNT=1 이면 틀린 UNTIL 도 검사하지 않는다).
  if (rule.count != 1) {
    final until = rule.until;
    if (until != null && !isValidUntil(until)) {
      rule = rule.withoutPart('UNTIL');
    }
  }
  // 4. 음력 규칙의 BYMONTHDAY 검사는 음력이 범위 밖이라(1장) 새 앱에서 쓰이지 않는다.
  // 5. 반복 기준이 "1"(완료일 기준)이면 요일 목록과 일자 목록을 비운다.
  if (storedBasis == '1') {
    rule = rule.withoutPart('BYDAY').withoutPart('BYMONTHDAY');
  }
  int? monthDayLimit;
  final freq = rule.freq;
  // 6. 매년이고 월이 2월 하나뿐이며 일자에 29가 있으면, 일자에 −1(그달 마지막 날)을 덧붙인다.
  if (freq == 'YEARLY' && rule.byMonth.length == 1 && rule.byMonth.first == 2 && rule.byMonthDay.contains(29)) {
    rule = rule.withPart('BYMONTHDAY', [...rule.byMonthDay, -1].join(','));
  }
  // 7. 매월이면 (요일 목록이 있고 일자 목록이 빈 경우, 즉 n번째 요일 규칙은 빼고). 근무일 플래그(TT_WORKDAY)가 있으면 일자를 넣지 않고
  //    발생일 계산에서 따로 처리한다 (§5.9.2).
  if (freq == 'MONTHLY' && rule.workday == null && !(rule.byDay.isNotEmpty && rule.byMonthDay.isEmpty)) {
    var days = rule.byMonthDay;
    if (days.isEmpty) {
      days = [start.day];
      rule = rule.withPart('BYMONTHDAY', days.join(','));
    }
    final max = days.reduce((a, b) => a > b ? a : b);
    if (max >= 29 && !days.any((d) => d < 0)) {
      rule = rule.withPart('BYMONTHDAY', [...days, -1].join(','));
      monthDayLimit = max;
    }
  }
  // 8. 종료일·횟수는 규칙에서 빼 두었다가 결과를 거를 때 직접 적용한다 (occurrences.dart).
  return NormalizedRule(rule, monthDayLimit: monthDayLimit);
}
