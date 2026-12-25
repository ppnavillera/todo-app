/// 날짜 화면에서 고르는 중인 일정(시작·마감·반복) — spec.md §5.6·§5.9.4. 저장하지 않고 값만 바꾼다.
library;

import '../../clock/time_zones.dart';
import '../quick_date/quick_date.dart';
import '../recurrence/rebuild_rule.dart';
import '../recurrence/repeat_end.dart';
import '../time/wall_clock.dart';

class ScheduleDraft {
  /// [rule]·[basis] 는 저장 값(`"0"`·`"1"`·`"2"`) 모양이다.
  ScheduleDraft({DateSpec date = const DateSpec(), String? rule, String? basis})
    : this._(date, rule, basis, rule, date.start);

  const ScheduleDraft._(
    this.date,
    this.rule,
    this.basis,
    this._anchorRule,
    this._anchorStart,
  );

  final DateSpec date;
  final String? rule;
  final String? basis;

  /// 규칙을 정했을 때의 규칙과 시작. 날짜를 옮기면 여기서 다시 만들어, 원래 날로 돌아오면 원래 규칙이 된다.
  final String? _anchorRule;
  final DateTime? _anchorStart;

  /// 날짜를 [next] 로 바꾼다. 시작한 날이 달라지면 규칙을 새 날짜에 맞춘다 (§5.9.4 날짜를 바꿀 때).
  ScheduleDraft withDate(DateSpec next) {
    final start = next.start;
    final anchor = _anchorStart;
    final nextRule =
        start == null ||
            anchor == null ||
            startOfDay(start) == startOfDay(anchor)
        ? _anchorRule
        : rebuildRuleForNewDate(_anchorRule, basis: basis, newStart: start);
    return ScheduleDraft._(next, nextRule, basis, _anchorRule, _anchorStart);
  }

  /// 달력에서 날을 고른다. 시각과 길이는 유지한다 (§5.6 시각 유지 규칙).
  ScheduleDraft pickDay(DateTime day) => withDate(applyDate(date, day));

  /// 시각을 정한다. 날짜가 없으면 오늘.
  ScheduleDraft withTime(
    int minuteOfDay, {
    required DateTime now,
    required TimeZones zones,
  }) => withDate(applyTimeOfDay(date, minuteOfDay, now: now, zones: zones));

  /// 「시간 지우기」: 같은 날 종일.
  ScheduleDraft withoutTime({
    required DateTime now,
    required TimeZones zones,
  }) => date.isAllDay || date.start == null
      ? this
      : withDate(applyNoTime(date, now: now, zones: zones));

  /// 날짜가 없으면 [today] 종일.
  ScheduleDraft dated(DateTime today) => date.start != null
      ? this
      : withDate(DateSpec(start: startOfDay(today), isAllDay: true));

  /// 반복을 정한다. [rule] 이 null 이면 반복 없음. 날짜 없는 할 일에 반복을 정하면 [today] 종일이 된다 (§5.6 [확인: 원본 화면]).
  ScheduleDraft withRepeat(
    String? rule,
    String? basis, {
    required DateTime today,
  }) {
    if (rule == null) {
      return ScheduleDraft._(date, null, null, null, date.start);
    }
    final dated_ = date.start == null
        ? DateSpec(start: startOfDay(today), isAllDay: true)
        : date;
    return ScheduleDraft._(dated_, rule, basis, rule, dated_.start);
  }

  /// 종료 조건을 바꾼다. 반복이 없으면 그대로.
  ScheduleDraft withEnd(RepeatEnd? end) {
    final current = rule;
    final anchor = _anchorRule;
    if (current == null || anchor == null) {
      return this;
    }
    return ScheduleDraft._(
      date,
      withRepeatEnd(current, end),
      basis,
      withRepeatEnd(anchor, end),
      _anchorStart,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduleDraft &&
      other.date == date &&
      other.rule == rule &&
      other.basis == basis;

  @override
  int get hashCode => Object.hash(date, rule, basis);

  @override
  String toString() => 'ScheduleDraft($date, $rule, $basis)';
}
