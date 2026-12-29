/// 기기에 예약할 알림의 계획 — spec.md §5.10.3·§5.10.5, B-flutter.md §4.1.
///
/// 예약하지 않고 목록만 만든다. 지난 시각은 빼고, 앞으로의 구간 안에서 가까운 것부터 정한 수까지다. 앱 본체와 주기 작업이
/// 같은 입력으로 부르면 같은 알림 ID 가 나와 겹쳐 예약해도 덮어쓴다.
library;

import 'package:timezone/timezone.dart' as tz;

import '../policies/policies.dart';
import '../quick_date/quick_date.dart';
import '../recurrence/repeat_rule.dart';
import '../time/wall_clock.dart';
import 'reminder_time.dart';

/// 알림이 있을 수 있는 할 일·노트 한 건.
class ReminderSource {
  const ReminderSource({
    required this.taskId,
    required this.title,
    required this.reminders,
    this.date = const DateSpec(),
    this.rule,
    this.basis,
    this.exDates = const [],
    this.timeZone,
    this.isFloating = false,
    this.status = 0,
    this.deleted = false,
    this.isNote = false,
  });

  final String taskId;
  final String title;

  /// TRIGGER 문자열.
  final List<String> reminders;

  /// 시작·마감·종일 (벽시계).
  final DateSpec date;
  final String? rule;

  /// 반복 기준의 저장 값 `"0"`·`"1"`·`"2"` 또는 null.
  final String? basis;
  final List<DateTime> exDates;

  /// 할 일의 시간대 이름. 비었거나 모르는 이름이거나 [isFloating] 이면 기기 시간대 (00 §8.4).
  final String? timeZone;
  final bool isFloating;

  /// 0 미완료, 2 완료, −1 포기 (§4.5).
  final int status;

  /// `deleted_at` 이 있는가.
  final bool deleted;
  final bool isNote;
}

/// 예약할 알림 하나.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.taskId,
    required this.title,
    required this.trigger,
    required this.occurrenceStart,
    required this.wall,
    required this.at,
    required this.repeating,
    required this.isNote,
  });

  /// 기기 알림 ID (0 이상 2^31 미만).
  final int id;
  final String taskId;
  final String title;
  final String trigger;

  /// 이 알림의 회차 시작 (벽시계). 반복이 아니면 할 일의 시작.
  final DateTime occurrenceStart;

  /// 울릴 벽시계 값(할 일 시간대)과 그 시점(UTC).
  final DateTime wall;
  final DateTime at;
  final bool repeating;
  final bool isNote;

  @override
  String toString() => 'PlannedReminder($id, $taskId, ${formatWall(wall)})';
}

/// 할 일·회차·알림 시각으로 정하는 ID. 실행·플랫폼이 달라도 같아야 해서 `hashCode` 를 쓰지 않고 FNV-1a(32비트)를 쓴다.
/// 곱셈은 웹(53비트 정수)에서도 값이 같도록 나눠서 한다. 알림은 오프셋의 근사값이 아니라 계산한 벽시계 [wall] 로 구별한다:
/// 같은 알림의 다른 표기(`-PT1H`·`-PT60M`)는 같은 ID 이고, 「1개월 전」과 「30일 전」은 다른 날이면 다른 ID 다.
int reminderNotificationId({
  required String taskId,
  required DateTime occurrenceStart,
  required ReminderTrigger trigger,
  required DateTime wall,
}) {
  return _hashId(_idKey(taskId, occurrenceStart, trigger, wall));
}

String _idKey(
  String taskId,
  DateTime occurrenceStart,
  ReminderTrigger trigger,
  DateTime wall,
) =>
    'task:$taskId:${formatWall(occurrenceStart)}:'
    '${trigger.relatedEnd ? 'E' : 'S'}:${formatWall(wall)}';

int _hashId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    final mixed = hash ^ unit;
    final low = (mixed % 0x10000) * 0x01000193;
    final high = ((mixed ~/ 0x10000) * 0x01000193) % 0x10000;
    hash = (low + high * 0x10000) % 0x100000000;
  }
  return hash % 0x80000000;
}

/// 알림을 가리키는 열쇠: 할 일, 회차 시작, 울릴 벽시계. 시간대가 바뀌어도 같다.
typedef ReminderKey = (String taskId, DateTime occurrenceStart, DateTime wall);

/// [now](시점)부터 [window] 안에 울릴 알림을 가까운 순으로 최대 [maxCount] 건.
///
/// - 완료·포기·삭제된 것은 없다. 미완료 노트는 할 일과 같다.
/// - 지금이거나 지난 시각은 넣지 않는다. 구간의 끝은 넣는다.
/// - 반복(마감일·프리셋·날짜 기준)은 §5.10.5 대로이되 알림마다 **아직 지나지 않은 것** 3개다 (Q180). 「오늘」은 할 일의 시간대로
///   구한다 (Q183, 알림 계획에서만). 지금 회차의 시작일은 규칙에 맞지 않아도 울린다 (Q181). 완료일 기준은 지금 회차에만 건다.
/// - 같은 할 일·회차의 같은 시점 알림은 한 건이다(시작 기준과 끝 기준이 겹쳐도). 회차가 다르면 둘이다.
/// - 아래 28비트가 겹치는 ID 는 뒤의 것을 다시 만든다 (B-flutter §4.1: 알림 단추의 요청 번호가 겹치지 않게).
/// - 한 건의 계산이 실패해도 나머지는 계획한다. 실패한 것은 [onSourceError] 로 알린다. 부르는 쪽은 「결과에 없는 예약은 지운다」를
///   실패한 할 일에는 적용하지 않는다.
List<PlannedReminder> planReminders({
  required Iterable<ReminderSource> sources,
  required DateTime now,
  required tz.Location deviceZone,
  Duration window = reminderScheduleWindow,
  int maxCount = reminderScheduleMaxCount,
  void Function(String taskId, Object error)? onSourceError,
  Map<ReminderKey, int> keepIds = const {},
  Set<int> reservedIds = const {},
}) {
  final until = now.add(window);
  // 열쇠는 (할 일, 회차, 시점).
  final planned = <(String, DateTime, DateTime), PlannedReminder>{};
  for (final source in sources) {
    try {
      _planSource(source, planned, now, until, deviceZone);
    } catch (error) {
      onSourceError?.call(source.taskId, error);
    }
  }
  final sorted = planned.values.toList()
    ..sort((a, b) {
      final byTime = a.at.compareTo(b.at);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  return _separateLowBits(
    sorted.length > maxCount ? sorted.sublist(0, maxCount) : sorted,
    keepIds,
    reservedIds,
  );
}

/// 플러그인은 알림 단추의 요청 번호를 `id * 16` 으로 만들어 아래 28비트만 남는다. 겹치면 다른 할 일의 「완료」가 간다.
/// 이미 건 것([keepIds])은 그 ID 를 지키고, [reserved](늦게 대기 중인 알림의 ID)는 쓰지 않는다. 새것은 가까운 것이
/// 원래 ID 를 갖고, 뒤의 것은 열쇠에 번호를 붙여 다시 만든다. 앞의 것이 울려도 뒤의 것의 ID 가 되돌아가지 않는다.
List<PlannedReminder> _separateLowBits(
  List<PlannedReminder> sorted,
  Map<ReminderKey, int> keepIds,
  Set<int> reserved,
) {
  const low = 0x10000000;
  final used = {for (final id in reserved) id % low};
  final kept = <PlannedReminder, int>{};
  for (final p in sorted) {
    final id = keepIds[(p.taskId, p.occurrenceStart, p.wall)];
    if (id != null && used.add(id % low)) {
      kept[p] = id;
    }
  }
  return [
    for (final p in sorted)
      if (kept[p] case final int id)
        _withId(p, id)
      else if (used.add(p.id % low))
        p
      else
        _withFreeId(p, used, low),
  ];
}

PlannedReminder _withFreeId(PlannedReminder p, Set<int> used, int low) {
  final key = _idKey(
    p.taskId,
    p.occurrenceStart,
    ReminderTrigger.parse(p.trigger),
    p.wall,
  );
  var salt = 1;
  var id = _hashId('$key:$salt');
  while (!used.add(id % low)) {
    id = _hashId('$key:${++salt}');
  }
  return _withId(p, id);
}

PlannedReminder _withId(PlannedReminder p, int id) => PlannedReminder(
  id: id,
  taskId: p.taskId,
  title: p.title,
  trigger: p.trigger,
  occurrenceStart: p.occurrenceStart,
  wall: p.wall,
  at: p.at,
  repeating: p.repeating,
  isNote: p.isNote,
);

/// [now] 뒤에 울릴 알림이 하나라도 있는가 (줄·상세의 ⏰). 판정은 [planReminders] 와 같다: 완료·포기·삭제된 것, 지금이거나
/// 지난 시각, 기준이 없는 알림(마감 없는 끝 기준)은 울리지 않는다. 계산하지 못한 것도 없음으로 친다.
bool hasUpcomingReminder(
  ReminderSource source, {
  required DateTime now,
  required tz.Location deviceZone,
}) => reminderMarkSearchWindows.any(
  (window) => planReminders(
    sources: [source],
    now: now,
    deviceZone: deviceZone,
    window: window,
    maxCount: 1,
  ).isNotEmpty,
);

/// 할 일 한 건의 알림을 [planned] 에 더한다.
void _planSource(
  ReminderSource source,
  Map<(String, DateTime, DateTime), PlannedReminder> planned,
  DateTime now,
  DateTime until,
  tz.Location deviceZone,
) {
  final start = source.date.start;
  if (source.status != 0 ||
      source.deleted ||
      source.reminders.isEmpty ||
      start == null) {
    return;
  }
  final zone = _zoneOf(source, deviceZone);
  final rule = RepeatRule.tryParse(source.rule);
  final repeating = rule != null && !rule.isNone;
  bool isPending(DateTime wall) => instantOf(wall, zone).isAfter(now);

  void add(ReminderTrigger trigger, DateTime occurrence, DateTime wall) {
    final at = instantOf(wall, zone).toUtc();
    if (!at.isAfter(now) || at.isAfter(until)) {
      return;
    }
    final id = reminderNotificationId(
      taskId: source.taskId,
      occurrenceStart: occurrence,
      trigger: trigger,
      wall: wall,
    );
    final key = (source.taskId, occurrence, at);
    final other = planned[key];
    // 겹치면 시작 기준, 그다음 글자 순서가 앞인 것을 남긴다. 알림을 넣은 순서와 무관해야 한다.
    if (other != null &&
        _compareTriggers(ReminderTrigger.parse(other.trigger), trigger) <= 0) {
      return;
    }
    planned[key] = PlannedReminder(
      id: id,
      taskId: source.taskId,
      title: source.title,
      trigger: trigger.format(),
      occurrenceStart: occurrence,
      wall: wall,
      at: at,
      repeating: repeating,
      isNote: source.isNote,
    );
  }

  if (!repeating || source.basis == '1') {
    for (final text in source.reminders) {
      final trigger = ReminderTrigger.parse(text);
      final wall = reminderAt(
        trigger,
        start: start,
        due: source.date.due,
        isAllDay: source.date.isAllDay,
      );
      if (wall != null) {
        add(trigger, start, wall);
      }
    }
    return;
  }
  final today = startOfDay(wallOf(now, zone));
  // 구간 끝에 울리는 알림의 회차는 「구간 끝 + 가장 먼 앞선 알림」까지다. 월말·서머타임을 위해 며칠 더 둔다.
  var lead = Duration.zero;
  var lag = Duration.zero;
  for (final text in source.reminders) {
    final offset = Duration(
      milliseconds: ReminderTrigger.parse(text).approxMillis,
    );
    if (-offset > lead) lead = -offset;
    if (offset > lag) lag = offset;
  }
  final rangeEnd = wallOf(until, zone).add(lead + const Duration(days: 7));
  final from = _advanced(source.date, rule, today.subtract(lag));
  for (final r in recurringReminders(
    reminders: source.reminders,
    ruleText: source.rule,
    start: from.start,
    due: from.due,
    isAllDay: from.isAllDay,
    basis: source.basis,
    today: today,
    exDates: source.exDates,
    isPending: isPending,
    currentStart: start,
    rangeEnd: rangeEnd,
  )) {
    add(r.trigger, r.occurrenceStart, r.at);
  }
}

int _compareTriggers(ReminderTrigger a, ReminderTrigger b) {
  if (a.relatedEnd != b.relatedEnd) {
    return a.relatedEnd ? 1 : -1;
  }
  return a.format().compareTo(b.format());
}

/// [source] 의 벽시계 값을 읽는 시간대 (00 §8.4).
tz.Location reminderZoneOf(ReminderSource source, tz.Location deviceZone) =>
    _zoneOf(source, deviceZone);

tz.Location _zoneOf(ReminderSource source, tz.Location deviceZone) {
  if (source.isFloating) {
    return deviceZone;
  }
  return tz.timeZoneDatabase.locations[source.timeZone] ?? deviceZone;
}

/// 오래된 반복의 시작을 오늘 가까이로 당긴다 (Q51). 반복기는 [maxOccurrenceIterations] 번까지만 돌아, 그대로면 몇 해 전에 시작한
/// 매일 반복이 오늘에 닿지 못한다. 횟수(`COUNT`)가 없는 초·분·시·일·주 규칙만, **주기의 정수 배만큼** 옮겨 발생일이 같게 한다.
/// 월·년은 3000번이 250년이라 그대로 둔다.
DateSpec _advanced(DateSpec date, RepeatRule rule, DateTime today) {
  final start = date.start!;
  final unit = switch (rule.freq) {
    'SECONDLY' => const Duration(seconds: 1),
    'MINUTELY' => const Duration(minutes: 1),
    'HOURLY' => const Duration(hours: 1),
    'DAILY' => const Duration(days: 1),
    'WEEKLY' => const Duration(days: 7),
    _ => null,
  };
  if (unit == null || rule.isErule || rule.count != null) {
    return date;
  }
  final period = unit * rule.interval;
  // 끝 기준 알림은 끝이 오늘 이후인 회차부터라, 길이만큼 앞에서 시작해야 한다.
  final due = date.due;
  final length = due == null ? Duration.zero : due.difference(start);
  final gap = today.subtract(length).difference(start);
  final periods = gap.inSeconds ~/ period.inSeconds;
  if (periods <= 0) {
    return date;
  }
  final shift = period * periods;
  return DateSpec(
    start: start.add(shift),
    due: due?.add(shift),
    isAllDay: date.isAllDay,
  );
}
