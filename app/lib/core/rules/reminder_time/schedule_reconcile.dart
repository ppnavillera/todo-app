/// 계획한 알림과 기기의 대기 목록을 견줘 취소·예약·바로 띄울 것을 정한다 — spec.md §5.10.3, B-flutter.md §4.1.
///
/// 순수 규칙이다. 플러그인을 모르고 아무것도 예약하지 않는다. 부르는 쪽은 결과를 **취소 → 예약 → 띄우기** 순서로 한다.
/// `cancelAll` 은 떠 있는 알림까지 지우므로 여기서 쓰지 않는다(로그아웃·다른 계정에서만).
///
/// 대기 목록은 시스템 알람이 아니라 플러그인이 적어 둔 목록이다. 시각이 지난 항목이 남아 있으면 아직 안 울린 것이다.
library;

import 'dart:convert';

import 'package:timezone/timezone.dart' as tz;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'schedule_plan.dart';

/// 대기 목록의 payload 에 적는 값. 제목은 대기 목록에 있고, 할 일 본문은 넣지 않는다.
class ReminderPayload {
  const ReminderPayload({
    required this.userId,
    required this.taskId,
    required this.occurrenceStart,
    this.wall,
    required this.at,
    required this.exact,
    required this.actions,
    this.followsDevice = true,
  });

  /// 판 번호. 올릴 때 앞 판을 계속 읽어야 업데이트 직전에 지난 알림을 놓치지 않는다.
  static const int version = 1;

  final String userId;
  final String taskId;

  /// 회차 시작 (벽시계).
  final DateTime occurrenceStart;

  /// 울릴 벽시계 값. 앞 판에는 없다.
  final DateTime? wall;

  /// 걸 때의 울릴 시점 (UTC). 시스템 알람의 시각이다.
  final DateTime at;

  /// 정확한 알람으로 걸었는가.
  final bool exact;

  /// 「완료」 단추를 달았는가.
  final bool actions;

  /// 걸 때 [wall] 을 기기 시간대로 읽었는가.
  final bool followsDevice;

  ReminderPayload copyWith({DateTime? at, bool? exact, bool? actions}) =>
      ReminderPayload(
        userId: userId,
        taskId: taskId,
        occurrenceStart: occurrenceStart,
        wall: wall,
        at: at ?? this.at,
        exact: exact ?? this.exact,
        actions: actions ?? this.actions,
        followsDevice: followsDevice,
      );

  String encode() => jsonEncode({
    'v': version,
    'u': userId,
    't': taskId,
    'o': formatWall(occurrenceStart),
    if (wall case final DateTime w) 'w': formatWall(w),
    'at': at.millisecondsSinceEpoch,
    'x': exact,
    'a': actions,
    'f': followsDevice,
  });

  /// 읽지 못하면 null. 판 번호와 방식·단추가 없는 앞 판은 부정확·단추 없음으로 읽는다.
  static ReminderPayload? tryParse(String? text) {
    if (text == null) {
      return null;
    }
    try {
      final map = jsonDecode(text) as Map<String, dynamic>;
      if ((map['v'] as int? ?? 0) > version) {
        return null;
      }
      return ReminderPayload(
        userId: map['u'] as String,
        taskId: map['t'] as String,
        occurrenceStart: parseWall(map['o'] as String),
        wall: map['w'] == null ? null : parseWall(map['w'] as String),
        at: DateTime.fromMillisecondsSinceEpoch(map['at'] as int, isUtc: true),
        exact: map['x'] as bool? ?? false,
        actions: map['a'] as bool? ?? false,
        followsDevice: map['f'] as bool? ?? true,
      );
    } on Object {
      // 남이 쓴 값이거나 깨진 값이다. 취소 대상이 된다.
      return null;
    }
  }
}

/// 묶음 알림의 ID. 계획의 ID 는 0 이상이라 겹치지 않는다.
const int reminderMissedBundleId = -1;

/// 묶음 알림의 payload. [ReminderPayload] 로는 읽히지 않는다. [at] 은 띄운 시점: 누름을 서로 가린다.
class MissedBundlePayload {
  const MissedBundlePayload({required this.userId, required this.at});

  final String userId;
  final DateTime at;

  String encode() => jsonEncode({
    'v': ReminderPayload.version,
    'u': userId,
    'm': true,
    'at': at.millisecondsSinceEpoch,
  });

  static MissedBundlePayload? tryParse(String? text) {
    if (text == null) {
      return null;
    }
    try {
      final map = jsonDecode(text) as Map<String, dynamic>;
      if (map['m'] != true || (map['v'] as int) > ReminderPayload.version) {
        return null;
      }
      return MissedBundlePayload(
        userId: map['u'] as String,
        at: DateTime.fromMillisecondsSinceEpoch(map['at'] as int, isUtc: true),
      );
    } on Object {
      return null;
    }
  }
}

/// 대기 목록의 한 줄.
class PendingReminder {
  const PendingReminder({required this.id, required this.title, this.payload});

  final int id;
  final String title;
  final String? payload;
}

/// 예약(같은 ID 면 덮어씀)할 알림. 울릴 시점은 `payload.at`.
class ScheduledReminder {
  const ScheduledReminder(this.id, this.title, this.payload);

  final int id;
  final String title;
  final ReminderPayload payload;
}

/// 바로 띄우는 알림의 글: 보통(제목만) 또는 「놓친 할일」.
enum ImmediateReminderKind { normal, missed }

class ImmediateReminder {
  const ImmediateReminder(this.id, this.title, this.payload, this.kind);

  final int id;
  final String title;
  final ReminderPayload payload;
  final ImmediateReminderKind kind;
}

class ReminderReconciliation {
  const ReminderReconciliation({
    this.cancel = const [],
    this.schedule = const [],
    this.show = const [],
    this.userId = '',
    this.now,
  });

  /// 맞춘 사용자와 시점 (묶음 알림의 payload·기록).
  final String userId;
  final DateTime? now;

  /// 지울 ID. [show] 의 것도 들어 있다(지난 예약을 지우고 띄운다).
  final List<int> cancel;

  /// 가까운 것부터.
  final List<ScheduledReminder> schedule;

  /// 지난 시각 순서.
  final List<ImmediateReminder> show;
}

/// [sources] 는 지금 DB 의 알림 있는 할 일·노트 **전부**다(없는 할 일의 예약은 지운다). [now] 는 시점.
///
/// [exact] 는 지금 정확한 알람을 걸 수 있는가. [freshStart] 는 프로세스가 새로 시작했거나 주기 작업인가: 강제 종료나 권한
/// 회수로 시스템 알람이 없을 수 있어, 계획의 것은 모두 다시 걸고 막 지난 것은 바로 띄운다.
///
/// 옛 알람이 아직 앞이어도 지금 시간대로 지난 벽시계면 「놓친 할일」로 띄우고 옛 알람은 지운다 (2026-12-29 결정).
/// 계획에 같은 ID 가 있으면 대기 목록의 시점이 지났어도 다시 건다(시간대가 바뀌면 같은 ID 가 앞에 있다).
ReminderReconciliation reconcileReminders({
  required Iterable<ReminderSource> sources,
  required Iterable<PendingReminder> pending,
  required DateTime now,
  required tz.Location deviceZone,
  required String userId,
  required bool exact,
  required bool freshStart,
  Duration window = reminderScheduleWindow,
  int maxCount = reminderScheduleMaxCount,
  void Function(String taskId, Object error)? onSourceError,
  Set<String> unreadable = const {},
}) {
  final byTask = {for (final s in sources) s.taskId: s};
  // 읽지 못한 할 일은 계산에 실패한 것과 같이 다룬다: 있던 예약을 지우지 않는다.
  final failed = <String>{...unreadable};
  void fail(String taskId, Object error) {
    if (failed.add(taskId)) {
      onSourceError?.call(taskId, error);
    }
  }

  final booked = <int, PendingReminder>{for (final e in pending) e.id: e};
  final payloads = <int, ReminderPayload>{};
  // 이미 건 알림은 같은 ID 를 지키고, 시각이 지났는데 남은 알림의 ID 는 새 알림이 덮지 않는다.
  final keepIds = <ReminderKey, int>{};
  for (final entry in booked.values) {
    final payload = ReminderPayload.tryParse(entry.payload);
    if (payload != null && payload.userId == userId) {
      payloads[entry.id] = payload;
      if (payload.wall case final DateTime wall) {
        keepIds[(payload.taskId, payload.occurrenceStart, wall)] = entry.id;
      }
    }
  }
  // 옛 알람은 아직 앞인데 지금 시간대로는 벽시계가 지난 것 (기기를 동쪽으로 옮김). 그 지금 시간대의 시점을 적는다.
  // 걸 때나 지금 시간대를 고정한 할 일은 넣지 않는다: 시간대를 고친 것(고정 ↔ 기기 따름 포함)은 일정을 바꾼 것이다.
  final passedHere = <int, DateTime>{};
  for (final MapEntry(key: id, value: p) in payloads.entries) {
    final source = byTask[p.taskId];
    final wall = p.wall;
    if (source == null ||
        wall == null ||
        !p.at.isAfter(now) ||
        !p.followsDevice ||
        !_followsDevice(source)) {
      continue;
    }
    final here = instantOf(wall, deviceZone).toUtc();
    if (!here.isAfter(now)) {
      passedHere[id] = here;
    }
  }
  final late = {
    for (final MapEntry(key: id, value: p) in payloads.entries)
      if (!p.at.isAfter(now) || passedHere.containsKey(id)) id,
  };
  List<PlannedReminder> plan(Set<int> reserved) => planReminders(
    sources: byTask.values,
    now: now,
    deviceZone: deviceZone,
    window: window,
    maxCount: maxCount,
    onSourceError: fail,
    keepIds: keepIds,
    reservedIds: reserved,
  );
  // 지난 시각의 열쇠가 계획에 다시 나오면(시간대가 바뀜) 그 ID 는 비워 두지 않는다.
  final first = plan(const {});
  final again = {for (final p in first) (p.taskId, p.occurrenceStart, p.wall)};
  final planned = late.isEmpty
      ? first
      : plan({
          for (final id in late)
            if (!again.contains((
              payloads[id]!.taskId,
              payloads[id]!.occurrenceStart,
              payloads[id]!.wall,
            )))
              id,
        });
  final plannedIds = {for (final p in planned) p.id};

  final cancel = <int>[];
  final show = <ImmediateReminder>[];
  for (final entry in booked.values) {
    if (plannedIds.contains(entry.id)) {
      continue;
    }
    final payload = payloads[entry.id];
    if (payload == null) {
      cancel.add(entry.id);
      continue;
    }
    if (failed.contains(payload.taskId)) {
      continue;
    }
    final source = byTask[payload.taskId];
    final lateBy = now.difference(payload.at);
    final current = source == null || !late.contains(entry.id)
        ? null
        : _stillValid(source, entry.id, payload, deviceZone, fail);
    if (current == null) {
      // 다시 계산하다 실패한 것은 지우지 않는다.
      if (!failed.contains(payload.taskId)) {
        cancel.add(entry.id);
      }
      continue;
    }
    final allowed = payload.exact ? reminderLateExact : reminderLateInexact;
    final ImmediateReminderKind kind;
    final here = passedHere[entry.id];
    if (here != null || lateBy > allowed) {
      kind = ImmediateReminderKind.missed;
    } else if (freshStart) {
      kind = ImmediateReminderKind.normal;
    } else {
      continue; // 시스템 알람이 곧 울린다.
    }
    cancel.add(entry.id);
    show.add(
      ImmediateReminder(
        entry.id,
        current.title,
        payload.copyWith(at: here, actions: _hasDoneAction(current)),
        kind,
      ),
    );
  }
  show.sort((a, b) {
    final byTime = a.payload.at.compareTo(b.payload.at);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });

  final schedule = <ScheduledReminder>[];
  for (final p in planned) {
    final wanted = ReminderPayload(
      userId: userId,
      taskId: p.taskId,
      occurrenceStart: p.occurrenceStart,
      wall: p.wall,
      at: p.at,
      exact: exact,
      actions: _hasDoneAction(p),
      followsDevice: _followsDevice(byTask[p.taskId]!),
    );
    final entry = booked[p.id];
    final same =
        entry != null &&
        entry.title == p.title &&
        entry.payload == wanted.encode();
    if (!same || freshStart) {
      schedule.add(ScheduledReminder(p.id, p.title, wanted));
    }
  }
  return ReminderReconciliation(
    cancel: cancel,
    schedule: schedule,
    show: show,
    userId: userId,
    now: now,
  );
}

/// 바로 띄울 것을 따로 띄울 [show] 와 하나로 묶을 [bundle] 로 나눈다. 둘 다 지난 시각 순서다. 어느 쪽에도 없는 것은 이번에
/// 띄우지 않는다: 예약(대기 목록)에 남겨 다음 맞추기가 다시 본다.
///
/// [items] 는 지난 시각 순서. [active] 는 지금 떠 있는 알림의 ID 전부. 따로 띄우는 것·묶음·떠 있는 것·자동 묶음 머리(1)를
/// 합쳐 [limit] 을 넘지 않는다. 놓친 것이 [separateMax] 를 넘으면 늦은 것만 따로 띄우고 나머지를 묶는다. 다른 알림이
/// 이미 [separateMax] 건 떠 있고 묶음이 없으면(켠 직후 부팅 수신기가 띄운 뒤) 놓친 것을 모두 묶는다. 자리는 묶음, 보통 알림,
/// 늦은 놓친 것 순서로 준다. 이미 떠 있는 ID 를 다시 띄우는 것은 자리를 쓰지 않는다.
({List<ImmediateReminder> show, List<ImmediateReminder> bundle}) splitImmediate(
  List<ImmediateReminder> items, {
  required List<int> active,
  int limit = reminderActiveMax,
  int separateMax = reminderMissedSeparateMax,
}) {
  final missed = [
    for (final i in items)
      if (i.kind == ImmediateReminderKind.missed) i,
  ];
  final ids = {for (final i in items) i.id};
  final others = active
      .where((id) => id != reminderMissedBundleId && !ids.contains(id))
      .length;
  final bundleUp = active.contains(reminderMissedBundleId);
  // 묶음이 이미 떠 있으면 아니다: 자리가 없어 남긴 것을 다음 맞추기가 묶음으로 옮기지 않는다.
  final separate = !bundleUp && others >= separateMax ? 0 : separateMax;
  final over = missed.length > separate ? missed.length - separate : 0;
  var room = limit - 1 - active.length;
  var bundle = missed.sublist(0, over);
  if (bundle.isNotEmpty && !bundleUp) {
    if (room < 1) {
      bundle = const [];
    } else {
      room--;
    }
  }
  final chosen = <ImmediateReminder>{};
  // 늦은 것부터 자리를 준다.
  for (final item in [
    ...items.reversed.where((i) => i.kind == ImmediateReminderKind.normal),
    ...missed.sublist(over).reversed,
  ]) {
    if (active.contains(item.id)) {
      chosen.add(item);
    } else if (room > 0) {
      room--;
      chosen.add(item);
    }
  }
  return (
    show: [
      for (final i in items)
        if (chosen.contains(i)) i,
    ],
    bundle: bundle,
  );
}

/// 울릴 벽시계를 기기 시간대로 읽는 할 일인가 ([reminderZoneOf] 와 같은 갈래).
bool _followsDevice(ReminderSource source) =>
    source.isFloating ||
    !tz.timeZoneDatabase.locations.containsKey(source.timeZone);

/// 「완료」 단추는 반복이 아닌 할 일에만 (§5.11.6, 계약 결13).
bool _hasDoneAction(PlannedReminder p) => !p.isNote && !p.repeating;

/// 시각이 지난 예약이 아직 그 할 일의 알림이면 지금 계획의 그 알림, 아니면 null. 그 벽시계를 **지금의 시간대**로 읽은 시점
/// 1분 전으로 다시 계획해 같은 알림이 나오는지 본다(기기 시간대가 바뀌어도 할 일이 그대로면 유효하다). 새 규칙을 두지 않는다.
/// ID 가 겹쳐 다시 만든 알림은 혼자 계획하면 원래 ID 로 나오므로 회차와 시점으로도 견준다.
PlannedReminder? _stillValid(
  ReminderSource source,
  int id,
  ReminderPayload payload,
  tz.Location deviceZone,
  void Function(String taskId, Object error) onError,
) {
  final wall = payload.wall;
  final at = wall == null
      ? payload.at
      : instantOf(wall, reminderZoneOf(source, deviceZone)).toUtc();
  for (final p in planReminders(
    sources: [source],
    now: at.subtract(const Duration(minutes: 1)),
    deviceZone: deviceZone,
    window: const Duration(minutes: 1),
    onSourceError: onError,
  )) {
    if (p.id == id ||
        (p.occurrenceStart == payload.occurrenceStart &&
            p.at.isAtSameMomentAs(at))) {
      return p;
    }
  }
  return null;
}
