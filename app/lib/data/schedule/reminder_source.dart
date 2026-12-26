/// `tasks` 행 → 알림 계획 규칙의 값 (`schedule_plan.dart`).
library;

import 'package:timezone/timezone.dart' as tz;

import '../../core/rules/reminder_time/schedule_plan.dart';
import '../remote/remote.dart';
import 'schedule_columns.dart';

ReminderSource reminderSourceFromRow(JsonRow row) {
  final columns = ScheduleColumns.fromRow(row);
  final reminders = row['reminders'];
  return ReminderSource(
    taskId: '${row['id']}',
    title: '${row['title'] ?? ''}',
    reminders: [
      if (reminders is List)
        for (final item in reminders)
          if (item is String) item,
    ],
    date: columns.date,
    rule: columns.repeatRule,
    basis: columns.storedBasis,
    exDates: columns.exDates,
    timeZone: columns.timeZone,
    isFloating: columns.isFloating,
    status: statusNumberOf(row['status']),
    deleted: row['deleted_at'] != null,
    isNote: row['kind'] == 'note',
  );
}

/// 이 행에 [now] 뒤에 울릴 알림이 있는가 (줄·상세의 ⏰).
bool rowHasUpcomingReminder(
  JsonRow row, {
  required DateTime now,
  required tz.Location deviceZone,
}) {
  final reminders = row['reminders'];
  if (reminders is! List || reminders.isEmpty) {
    return false;
  }
  return hasUpcomingReminder(
    reminderSourceFromRow(row),
    now: now,
    deviceZone: deviceZone,
  );
}
