/// 일정(날짜·반복) 창을 열고 고른 것을 저장하는 순서. 상세 날짜 줄과 목록 행의 「날짜」가 같이 쓴다 (5A 계약 A9·A20b·A42).
///
/// 저장은 창을 **연 순간의 행**(`seen`)에 견줘 바꾼 열만 쓴다 (Q210). 그 사이 일정이 달라졌으면 엔진이 덮지 않고
/// 「다른 기기에서 바뀜」을 낸다.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/settings_route.dart';
import '../../app/sync_session.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_date/quick_date.dart';
import '../../core/rules/quick_date/quick_date_popup.dart';
import '../../core/rules/reminder_time/reminder_recent.dart';
import '../../core/rules/schedule/schedule_draft.dart';
import '../../data/remote/remote.dart';
import '../../data/schedule/schedule_columns.dart';
import '../../data/schedule/schedule_save.dart';
import '../../data/sync/sync_engine.dart';
import '../../data/sync/sync_notice.dart';
import '../task_list/sync_notice_line.dart';
import 'date_sheet.dart';
import 'quick_date_popup.dart';

/// 날짜 화면이 쓰는 설정 (`user_settings.data`, spec §7.4).
class _DateSettings {
  const _DateSettings(
    this.mode,
    this.smartTimes, {
    required this.simpleList,
    required this.recentReminders,
    required this.reminderLimits,
  });

  final QuickDateMode mode;
  final SmartTimeSettings smartTimes;

  /// 「단순 목록」: 반복 프리셋의 주중·휴일 묶음을 숨긴다 (§5.9.3).
  final bool simpleList;
  final RecentReminders recentReminders;

  /// 할 일당 알림 수 (무료·Pro).
  final ({int free, int pro}) reminderLimits;
}

List<String> _strings(Object? value) => [
  if (value is List) ...value.whereType<String>(),
];

RecentReminders _recentOf(Object? data) {
  final recent = data is Map ? data['recentReminders'] : null;
  return recent is Map
      ? RecentReminders(
          timed: _strings(recent['timed']),
          allDay: _strings(recent['allDay']),
        )
      : const RecentReminders();
}

Future<_DateSettings> _dateSettings(SyncSession session) async {
  final rows = await session.store.allRows('user_settings');
  final data = rows.isEmpty ? null : rows.first['data'];
  final map = data is Map ? data : const <Object?, Object?>{};
  final quick = map['quickDate'];
  final times = map['smartTimes'];
  int? minute(String key) {
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})$',
    ).firstMatch('${times is Map ? times[key] : null}');
    if (match == null) {
      return null;
    }
    final value = int.parse(match[1]!) * 60 + int.parse(match[2]!);
    return value < 24 * 60 ? value : null;
  }

  return _DateSettings(
    QuickDateMode.fromSetting(quick is Map ? quick['mode'] : null),
    SmartTimeSettings(
      morning: minute('morning'),
      afternoon: minute('afternoon'),
      evening: minute('evening'),
      night: minute('night'),
    ),
    simpleList: map['simpleList'] == true,
    recentReminders: _recentOf(map),
    reminderLimits: (
      free: await _limit(session, 'free') ?? reminderLimitFallback.free,
      pro: await _limit(session, 'pro') ?? reminderLimitFallback.pro,
    ),
  );
}

Future<int?> _limit(SyncSession session, String plan) async {
  final value = (await session.store.getRow(
    'plan_limits',
    plan,
  ))?['max_reminders'];
  return value is num ? value.toInt() : null;
}

/// 저장한 알림에서 새로 고른 것을 최근 사용에 남긴다. 실패해도 저장은 그대로다.
Future<void> rememberReminders(
  SyncSession session,
  ScheduleDraft draft, {
  List<String> before = const [],
}) async {
  final date = draft.date;
  if (date.start == null) {
    return;
  }
  if (draft.reminders.isNotEmpty) {
    session.noteReminderSaved(); // 권한 요청·안내 (B-flutter §4.1)
  }
  try {
    final rows = await session.store.allRows('user_settings');
    final recent = _recentOf(rows.isEmpty ? null : rows.first['data']);
    final current = date.isAllDay ? recent.allDay : recent.timed;
    final next = recentRemindersAfter(
      current,
      before: before,
      after: draft.reminders,
      isAllDay: date.isAllDay,
    );
    if (!identical(next, current)) {
      await session.engine.setRecentReminders(
        isAllDay: date.isAllDay,
        reminders: next,
      );
    }
  } on Object {
    // 최근 목록일 뿐이다.
  }
}

/// 저장할 수 없었다: 그 사이 할 일이 영구 삭제됐으면 [onGone](없으면 목록의 안내 줄, 부른 화면이 사라지는 중이어도 보인다),
/// 아니면 [onFailed].
Future<void> _reportFailure(
  SyncSession session,
  String taskId,
  VoidCallback onFailed, [
  VoidCallback? onGone,
]) async {
  var gone = false;
  try {
    gone = await session.store.getRow('tasks', taskId) == null;
  } on Object {
    // 저장소를 읽지 못해 저장이 실패한 것이다: 일반 안내로 알린다.
  }
  if (gone && onGone != null) {
    onGone();
  } else if (gone) {
    session.engine.noticeTaskGone(taskId);
  } else {
    onFailed();
  }
}

/// [draft] 를 저장한다. 저장할 수 없으면 [_reportFailure].
Future<void> _saveDraft(
  SyncSession session,
  String taskId, {
  required JsonRow seen,
  required ScheduleDraft draft,
  required VoidCallback onFailed,
  VoidCallback? onSaved,
  VoidCallback? onGone,
}) async {
  try {
    final saved = await session.engine.saveSchedule(
      taskId,
      seen: seen,
      draft: draft,
      appZoneName: await session.timeZones.timeZoneForNewSchedule(),
      deviceZone: session.timeZones.zones.deviceZone,
    );
    if (saved == ScheduleSaveResult.unavailable) {
      await _reportFailure(session, taskId, onFailed, onGone);
    } else if (saved == ScheduleSaveResult.saved) {
      onSaved?.call();
      await rememberReminders(
        session,
        draft,
        before: scheduleDraftFromRow(seen).reminders,
      );
    }
  } on Object {
    await _reportFailure(session, taskId, onFailed, onGone);
  }
}

/// 「반복 건너뛰기」를 저장한다. [seen] 은 팝업을 연 순간의 행: 그 사이 일정이 달라졌으면 엔진이 건너뛰지 않고 안내한다.
Future<void> _skipRepeat(
  SyncSession session,
  String taskId, {
  required JsonRow seen,
  required VoidCallback onFailed,
}) async {
  try {
    final result = await session.engine.skipRepeat(
      taskId,
      seen: seen,
      deviceZone: session.timeZones.zones.deviceZone,
    );
    if (result == ScheduleSaveResult.unavailable) {
      await _reportFailure(session, taskId, onFailed);
    }
  } on Object {
    await _reportFailure(session, taskId, onFailed);
  }
}

/// 달력 시트를 열고 고른 일정을 저장한다.
///
/// [stillOpen] 이 false 면 행을 읽는 사이 부른 화면이 사라진 것이라 열지 않는다. [blocked] 는 창이 닫힌 뒤 편집할 수
/// 없게 됐는지 보고, 그렇다면 안내하고 true 를 돌려준다.
Future<void> editScheduleWithSheet(
  BuildContext context,
  SyncSession session,
  String taskId, {
  required Widget banner,
  required bool Function() stillOpen,
  required Future<bool> Function() blocked,
  required VoidCallback onFailed,
  VoidCallback? onSaved,
  VoidCallback? onGone,
}) async {
  final navigator = Navigator.of(context);
  final seen = await session.store.getRow('tasks', taskId);
  if (seen == null || !context.mounted || !stillOpen()) {
    return;
  }
  final columns = ScheduleColumns.fromRow(seen);
  if (columns.unreadable) {
    onFailed(); // 읽지 못한 날짜를 빈 값으로 보이고 덮지 않는다
    return;
  }
  final settings = await _dateSettings(session);
  if (!context.mounted || !stillOpen()) {
    return;
  }
  final result = await showDateSheet(
    context,
    initial: scheduleDraftFromRow(seen),
    clock: session.clock,
    zones: session.timeZones.zones,
    pro: session.pro,
    onOpenSettings: () => unawaited(navigator.push(settingsRoute(session))),
    smartTimes: settings.smartTimes,
    exDates: columns.exDates,
    simpleList: settings.simpleList,
    banner: banner,
    reminderLimits: settings.reminderLimits,
    recentReminders: settings.recentReminders,
  );
  final draft = switch (result) {
    DateSheetSaved(:final draft) => draft,
    DateSheetDeleted() => ScheduleDraft(),
    null => null,
  };
  if (draft == null || await blocked()) {
    return;
  }
  await _saveDraft(
    session,
    taskId,
    seen: seen,
    draft: draft,
    onFailed: onFailed,
    onSaved: onSaved,
    onGone: onGone,
  );
}

/// 아직 만들지 않은 할 일의 날짜를 고른다 (빠른 추가의 날짜 단추, §5.7). 저장하지 않고 고른 일정을 돌려준다: 「삭제」면 빈 일정,
/// ✕·닫기면 null.
Future<ScheduleDraft?> pickScheduleForNewTask(
  BuildContext context,
  SyncSession session, {
  required ScheduleDraft initial,
}) async {
  final navigator = Navigator.of(context);
  final settings = await _dateSettings(session);
  if (!context.mounted) {
    return null;
  }
  final result = await showDateSheet(
    context,
    initial: initial,
    clock: session.clock,
    zones: session.timeZones.zones,
    pro: session.pro,
    onOpenSettings: () => unawaited(navigator.push(settingsRoute(session))),
    smartTimes: settings.smartTimes,
    simpleList: settings.simpleList,
    fromQuickAdd: true,
    reminderLimits: settings.reminderLimits,
    recentReminders: settings.recentReminders,
  );
  return switch (result) {
    DateSheetSaved(:final draft) => draft,
    DateSheetDeleted() => ScheduleDraft(),
    null => null,
  };
}

/// 지금 편집할 수 없는 할 일이면 그 거절 안내를, 아니면 null (휴지통·보관된 목록, §5.1).
Future<SyncNotice?> _rejectionOf(SyncSession session, String taskId) async {
  final task = await session.store.getRow('tasks', taskId);
  if (task == null) {
    return null;
  }
  final listId = task['list_id'];
  final list = listId is String
      ? await session.store.getRow('lists', listId)
      : null;
  final block = editBlock(
    inTrash: task['deleted_at'] != null,
    listClosed: list?['is_closed'] == true,
  );
  final code = switch (block) {
    EditBlock.none => null,
    EditBlock.trash => 'IN_TRASH',
    EditBlock.closedList => 'LIST_CLOSED',
  };
  return code == null
      ? null
      : SyncNotice(
          SyncNoticeKind.saveFailed,
          table: 'tasks',
          rowId: taskId,
          code: code,
        );
}

/// 목록 행의 「날짜」: 빠른 지정 팝업을 열고 누른 것을 한다. [context] 는 화면 폭이 바뀌어도 남는 것(Navigator)이어야
/// 팝업이 열린 채 목록이 다시 만들어져도 고른 값이 저장된다 (A11).
Future<void> openQuickDate(
  BuildContext context,
  SyncSession session,
  String taskId, {
  required ValueChanged<SyncNotice> onRejected,
  required VoidCallback onFailed,
}) async {
  Future<bool> blocked() async {
    final notice = await _rejectionOf(session, taskId);
    if (notice != null) {
      onRejected(notice);
    }
    return notice != null;
  }

  if (await blocked()) {
    return;
  }
  final seen = await session.store.getRow('tasks', taskId);
  if (seen == null) {
    return;
  }
  if (ScheduleColumns.fromRow(seen).unreadable) {
    onFailed();
    return;
  }
  final settings = await _dateSettings(session);
  if (!context.mounted) {
    return;
  }
  // 팝업·시트가 목록의 안내 줄을 가리므로 열려 있는 동안 온 안내를 그 위에 보인다.
  final notice = ValueNotifier<SyncNotice?>(null);
  final subscription = session.engine.notices.listen(
    (value) => notice.value = value,
  );
  final banner = ValueListenableBuilder<SyncNotice?>(
    valueListenable: notice,
    builder: (context, value, _) => value == null
        ? const SizedBox.shrink()
        : SyncNoticeLine(notice: value, store: session.store),
  );
  try {
    final draft = scheduleDraftFromRow(seen);
    final choice = await showQuickDatePopup(
      context,
      current: draft.date,
      mode: settings.mode,
      // 저장과 같은 계산으로 흐림을 정한다: 다음 발생일이 없으면 흐리다 (§5.9.3, Q171).
      canSkip:
          skipPlan(
            seen,
            const [],
            now: session.clock.now(),
            deviceZone: session.timeZones.zones.deviceZone,
          ) !=
          null,
      clock: session.clock,
      zones: session.timeZones.zones,
      onModeChanged: (mode) => unawaited(
        session.engine.setQuickDateMode(mode.name).catchError((Object _) {
          onFailed();
        }),
      ),
      smartTimes: settings.smartTimes,
      banner: banner,
    );
    final next = switch (choice) {
      QuickDateApply(:final date) => draft.withDate(date),
      QuickDateClear() => ScheduleDraft(),
      QuickDateOpenCalendar() ||
      QuickDateSkipRepeat() ||
      QuickDateCellPicked() ||
      null => null,
    };
    if (choice is QuickDateOpenCalendar && context.mounted) {
      await editScheduleWithSheet(
        context,
        session,
        taskId,
        banner: banner,
        stillOpen: () => true,
        blocked: blocked,
        onFailed: onFailed,
      );
      return;
    }
    if (choice is QuickDateSkipRepeat) {
      if (!await blocked()) {
        await _skipRepeat(session, taskId, seen: seen, onFailed: onFailed);
      }
      return;
    }
    if (next == null || await blocked()) {
      return;
    }
    await _saveDraft(
      session,
      taskId,
      seen: seen,
      draft: next,
      onFailed: onFailed,
    );
  } finally {
    unawaited(subscription.cancel());
  }
}

/// 선택 모드의 「날짜」 (§5.6, 6A 결A7·A36): 빠른 지정에서 누른 것을 고른 할 일마다 그 할 일의 일정에 적용한다. 반복 할 일도
/// 범위를 묻지 않고 모든 회차다. 「날짜 선택」은 날짜 하나만 고른다 (시각·반복·알림은 할 일마다의 것을 둔다). 「반복
/// 건너뛰기」는 누를 수 없다.
///
/// 적용했으면 true, 고르지 않고 닫았으면 false. [stillShown] 은 저장 직전에 아직 목록에 보이는 것만 남긴다.
Future<bool> openBulkQuickDate(
  BuildContext context,
  SyncSession session,
  List<String> ids, {
  required List<String> Function(List<String> ids) stillShown,
  required VoidCallback onFailed,
}) async {
  final seen = <String, JsonRow>{};
  for (final id in ids) {
    final row = await session.store.getRow('tasks', id);
    if (row != null) {
      seen[id] = row;
    }
  }
  if (seen.isEmpty) {
    return false;
  }
  final settings = await _dateSettings(session);
  if (!context.mounted) {
    return false;
  }
  final choice = await showQuickDatePopup(
    context,
    current: const DateSpec(),
    many: true,
    canClear: seen.values.any(
      (row) => scheduleDraftFromRow(row).date.start != null,
    ),
    mode: settings.mode,
    canSkip: false,
    clock: session.clock,
    zones: session.timeZones.zones,
    onModeChanged: (mode) => unawaited(
      session.engine.setQuickDateMode(mode.name).catchError((Object _) {
        onFailed();
      }),
    ),
    smartTimes: settings.smartTimes,
  );
  DateTime? day;
  if (choice is QuickDateOpenCalendar) {
    if (!context.mounted) {
      return false;
    }
    final today = session.timeZones.today;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(today.year, today.month, today.day),
      firstDate: DateTime(bulkDatePickerFirstYear),
      lastDate: DateTime(bulkDatePickerLastYear, 12, 31),
    );
    if (picked == null) {
      return false;
    }
    day = DateTime.utc(picked.year, picked.month, picked.day);
  }
  if (choice == null) {
    return false;
  }
  ScheduleDraft? next(ScheduleDraft draft) {
    switch (choice) {
      case QuickDateClear():
        return draft.date.start == null ? null : ScheduleDraft();
      case QuickDateOpenCalendar():
        return draft.pickDay(day!);
      case QuickDateCellPicked(:final cell):
        final date = quickCellDate(
          cell,
          current: draft.date,
          now: session.clock.now(),
          zones: session.timeZones.zones,
          smartTimes: settings.smartTimes,
        );
        return date == null || date == draft.date ? null : draft.withDate(date);
      case QuickDateApply() || QuickDateSkipRepeat():
        return null;
    }
  }

  // 창을 연 사이 보기에서 사라진 것도 바꾸지 못한 것이다 (결A14).
  final shown = stillShown(ids);
  final bulk = session.engine.beginBulk(shown);
  var failed = ids.length - shown.length;
  var reminding = false;
  for (final id in shown) {
    final row = seen[id];
    if (row == null) {
      failed++;
      continue;
    }
    try {
      if (ScheduleColumns.fromRow(row).unreadable ||
          await _rejectionOf(session, id) != null) {
        failed++;
        continue;
      }
      final draft = next(scheduleDraftFromRow(row));
      if (draft == null) {
        continue;
      }
      final saved = await session.engine.saveSchedule(
        id,
        seen: row,
        draft: draft,
        appZoneName: await session.timeZones.timeZoneForNewSchedule(),
        deviceZone: session.timeZones.zones.deviceZone,
        bulk: bulk,
      );
      if (saved == ScheduleSaveResult.conflict ||
          saved == ScheduleSaveResult.unavailable) {
        failed++;
      } else if (saved == ScheduleSaveResult.saved &&
          draft.date.start != null &&
          draft.reminders.isNotEmpty) {
        reminding = true;
      }
    } on Object {
      failed++;
    }
  }
  if (reminding) {
    session.noteReminderSaved(); // 권한 요청·안내는 한 번 (B-flutter §4.1)
  }
  await session.engine.endBulk(bulk, failed: failed);
  return true;
}
