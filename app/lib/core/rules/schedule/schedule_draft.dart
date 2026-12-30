/// 날짜 화면에서 고르는 중인 일정(시작·마감·반복) — spec.md §5.6·§5.9.4. 저장하지 않고 값만 바꾼다.
library;

import 'dart:convert';

import '../../clock/time_zones.dart';
import '../policies/policies.dart';
import '../quick_date/quick_date.dart';
import '../recurrence/rebuild_rule.dart';
import '../recurrence/repeat_end.dart';
import '../recurrence/repeat_rule.dart';
import '../time/wall_clock.dart';

/// 날짜가 [from] 에서 [to] 로 바뀌는 **그 순간**의 알림 (5B 계약 A47): 시각이 생기면 기본 알림, 없어지면 종일 기본(없음),
/// 날짜가 없어지면 없음. 그 밖에는 그대로다. 저장할 때 다시 적용하지 않는다(그 뒤 고른 값을 덮지 않게).
List<String> _remindersFor(DateSpec from, DateSpec to, List<String> reminders) {
  bool timed(DateSpec d) => d.start != null && !d.isAllDay;
  if (to.start == null) {
    return const [];
  }
  if (timed(from) == timed(to)) {
    return reminders;
  }
  return timed(to) ? timedDefaultReminders : allDayDefaultReminders;
}

class ScheduleDraft {
  /// [rule]·[basis] 는 저장 값(`"0"`·`"1"`·`"2"`) 모양이다.
  ScheduleDraft({
    DateSpec date = const DateSpec(),
    String? rule,
    String? basis,
    List<String> reminders = const [],
  }) : this._(date, rule, basis, rule, date.start, rule, date.start, reminders);

  const ScheduleDraft._(
    this.date,
    this.rule,
    this.basis,
    this._anchorRule,
    this._anchorStart,
    this._savedRule,
    this._savedStart,
    this.reminders,
  );

  /// 앱이 꺼져도 남길 저장 전 일정을 글자로 (§5.7, D-차). [tryParse] 가 되읽는다.
  String encode() => jsonEncode({
    'start': ?_wall(date.start),
    'due': ?_wall(date.due),
    'allDay': date.isAllDay,
    'rule': ?rule,
    'basis': ?basis,
    'reminders': reminders,
  });

  static String? _wall(DateTime? wall) =>
      wall == null ? null : formatWall(wall);

  /// [encode] 의 반대. 없거나 읽을 수 없으면 null.
  static ScheduleDraft? tryParse(String? text) {
    if (text == null) {
      return null;
    }
    try {
      final map = jsonDecode(text) as Map<String, Object?>;
      DateTime? wall(String key) {
        final value = map[key] as String?;
        return value == null ? null : parseWall(value);
      }

      return ScheduleDraft(
        date: DateSpec(
          start: wall('start'),
          due: wall('due'),
          isAllDay: map['allDay']! as bool,
        ),
        rule: map['rule'] as String?,
        basis: map['basis'] as String?,
        reminders: List.unmodifiable(
          (map['reminders']! as List).cast<String>(),
        ),
      );
    } on Object {
      return null; // 글은 되살리고 일정만 버린다
    }
  }

  final DateSpec date;
  final String? rule;
  final String? basis;

  /// 알림(`TRIGGER` 문자열, §5.10.1).
  final List<String> reminders;

  /// 규칙을 정했을 때의 규칙과 시작. 날짜를 옮기면 여기서 다시 만들어, 원래 날로 돌아오면 원래 규칙이 된다.
  final String? _anchorRule;
  final DateTime? _anchorStart;

  /// 창을 열 때 저장돼 있던 규칙과 시작. 창에서 몇 번을 고쳐도 바뀌지 않는다.
  final String? _savedRule;
  final DateTime? _savedStart;

  /// 날짜를 [next] 로 바꾼다. 시작한 날이 달라지면 규칙을 새 날짜에 맞춘다 (§5.9.4 날짜를 바꿀 때). 새 날이 종료일보다
  /// 늦으면 종료일을 옮긴다 ([_keepingFirst]). 원래 날로 돌아오면 원래 종료일이다.
  ScheduleDraft withDate(DateSpec next) {
    final start = next.start;
    final anchor = _anchorStart;
    final nextRule =
        start == null ||
            anchor == null ||
            startOfDay(start) == startOfDay(anchor)
        ? _anchorRule
        : rebuildRuleForNewDate(_anchorRule, basis: basis, newStart: start);
    return ScheduleDraft._(
      next,
      _keepingFirst(nextRule, start),
      basis,
      _anchorRule,
      _anchorStart,
      _savedRule,
      _savedStart,
      _remindersFor(date, next, reminders),
    );
  }

  /// 알림만 바꾼다. 날짜가 없으면 그대로 둔다(부르는 쪽이 먼저 [dated] 한다).
  ScheduleDraft withReminders(List<String> next) => ScheduleDraft._(
    date,
    rule,
    basis,
    _anchorRule,
    _anchorStart,
    _savedRule,
    _savedStart,
    List.unmodifiable(next),
  );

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
      return ScheduleDraft._(
        date,
        null,
        null,
        null,
        date.start,
        _savedRule,
        _savedStart,
        reminders,
      );
    }
    var dated_ = date.start == null
        ? DateSpec(start: startOfDay(today), isAllDay: true)
        : date;
    final first = _firstListedDay(rule, dated_.start!, today);
    if (first != null && first != startOfDay(dated_.start!)) {
      dated_ = applyDate(dated_, first);
    }
    return ScheduleDraft._(
      dated_,
      _keepingFirst(rule, dated_.start),
      basis,
      rule,
      dated_.start,
      _savedRule,
      _savedStart,
      reminders,
    );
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
      _keepingFirst(withRepeatEnd(current, end), date.start),
      basis,
      withRepeatEnd(anchor, end),
      _anchorStart,
      _savedRule,
      _savedStart,
      reminders,
    );
  }

  /// 「특정 날짜」 규칙에서 시작일이 될 날: 고른 날 가운데 가장 이른 날 (Q182). 지난 회차로 돌아가지 않게, 오늘과
  /// 지금 시작일 중 이른 쪽부터 본다. 저장된 규칙도 「특정 날짜」였으면 그 목록에 있던 날은 저장된 시작일과 지금 시작일
  /// 이후만 본다 — 앞선 것은 완료했거나 건너뛴 회차다. 그보다 이른 날은 이번에 새로 고른 날만 된다. 다른 규칙이면 null.
  DateTime? _firstListedDay(String rule, DateTime start, DateTime today) {
    final chosen = _listedDays(rule);
    if (chosen.isEmpty) {
      return null;
    }
    final from = startOfDay(start.isBefore(today) ? start : today);
    final saved = _listedDays(_savedRule).toSet();
    final savedStart = _savedStart;
    final kept = savedStart != null && savedStart.isAfter(start)
        ? startOfDay(savedStart)
        : startOfDay(start);
    DateTime? first;
    for (final day in chosen) {
      if (!day.isBefore(saved.contains(day) ? kept : from) &&
          (first == null || day.isBefore(first))) {
        first = day;
      }
    }
    return first;
  }

  /// 「특정 날짜」 규칙의 날들. 다른 규칙이면 비어 있다.
  static List<DateTime> _listedDays(String? rule) {
    final parsed = RepeatRule.tryParse(rule);
    if (parsed == null || !parsed.isDatesMode) {
      return const [];
    }
    return [
      for (final text in parsed.byDate)
        if (RegExp(r'^\d{8}$').hasMatch(text))
          DateTime.utc(
            int.parse(text.substring(0, 4)),
            int.parse(text.substring(4, 6)),
            int.parse(text.substring(6, 8)),
          ),
    ];
  }

  /// 종료일이 시작일보다 이르면 회차가 하나도 없으므로(§5.9.3) 종료일을 옮긴다. 「특정 날짜」는 고른 날이 모두 남게
  /// 가장 늦은 날로, 그 밖에는 시작일로.
  static String? _keepingFirst(String? rule, DateTime? start) {
    final end = repeatEndOf(rule);
    if (rule == null ||
        start == null ||
        end is! RepeatEndDate ||
        !end.date.isBefore(startOfDay(start))) {
      return rule;
    }
    var last = startOfDay(start);
    for (final day in _listedDays(rule)) {
      if (day.isAfter(last)) {
        last = day;
      }
    }
    return withRepeatEnd(rule, RepeatEndDate(last));
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduleDraft &&
      other.date == date &&
      other.rule == rule &&
      other.basis == basis &&
      _sameList(other.reminders, reminders);

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(date, rule, basis, Object.hashAll(reminders));

  @override
  String toString() => 'ScheduleDraft($date, $rule, $basis, $reminders)';
}
