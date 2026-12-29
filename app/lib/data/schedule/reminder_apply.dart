/// 맞추기 결과를 알림 쪽에 적용한다 (B-flutter §4.1). 본체(`ReminderScheduler`)와 주기 작업이 같은 순서를 쓴다:
/// 취소 → 예약 → 띄우기 직전에 대기 목록을 다시 보고 띄우기.
library;

import '../../core/rules/reminder_time/schedule_plan.dart';
import '../../core/rules/reminder_time/schedule_reconcile.dart';
import '../../platform/notifications/reminder_notifier.dart';
import '../remote/remote.dart';
import 'reminder_source.dart';
import 'schedule_columns.dart';

/// 기기 전용 값의 열쇠: 본체가 읽은 기기 시간대 이름. 이름을 읽지 못하는 주기 작업이 쓴다 (00 §8.4).
const String deviceValueTimeZone = 'timeZoneName';

/// 기기 전용 값의 열쇠: 이 계정이 로그아웃했으면 `1`. 도는 중이던 주기 작업이 건 것을 취소하게 한다 (B §4.1).
const String deviceValueLoggedOut = 'loggedOut';

/// 바로 띄우기 전에 예약만 지울 때 주는 태그: 우리 알림에는 태그가 없어, 방금 뜬 것은 남는다.
const String _pendingOnlyTag = 'pending-only';

/// `tasks` 행 전부 → 맞추기의 입력. 읽지 못한 할 일은 [unreadable] 에 넣는다(있던 예약을 지우지 않는다).
({List<ReminderSource> sources, Set<String> unreadable}) reminderSourcesOf(
  List<JsonRow> rows,
) {
  final sources = <ReminderSource>[];
  final unreadable = <String>{};
  for (final row in rows) {
    try {
      if (ScheduleColumns.fromRow(row).unreadable) {
        unreadable.add('${row['id']}');
      }
      sources.add(reminderSourceFromRow(row));
    } on Object {
      unreadable.add('${row['id']}');
    }
  }
  return (sources: sources, unreadable: unreadable);
}

/// [result] 를 적용한다. [stopped] 가 true 면 다음 것을 하지 않고 돌아온다. [missedBody] 는 「놓친 할일」 본문.
/// 하나라도 실패했으면 true: 다음에도 모두 다시 건다.
Future<bool> applyReminders(
  ReminderReconciliation result, {
  required ReminderNotifier notifier,
  required String missedBody,
  bool Function()? stopped,
}) async {
  bool halt() => stopped?.call() ?? false;
  var failed = false;
  final shown = {for (final item in result.show) item.id};
  for (final id in result.cancel) {
    if (halt()) {
      return failed;
    }
    if (!shown.contains(id)) {
      try {
        await notifier.cancel(id);
      } on Object {
        failed = true;
      }
    }
  }
  for (final item in result.schedule) {
    if (halt()) {
      return failed;
    }
    try {
      await _schedule(notifier, item, item.payload);
    } on ExactAlarmDenied {
      try {
        await _schedule(notifier, item, item.payload.copyWith(exact: false));
      } on Object {
        failed = true;
      }
    } on Object {
      failed = true; // 방금 지난 시각 등. 나머지는 건다.
    }
  }
  for (final item in result.show) {
    if (halt()) {
      return failed;
    }
    try {
      // 그사이 시스템 알람이 울렸으면 목록에 없다.
      final still = await notifier.pending();
      if (!still.any((entry) => entry.id == item.id)) {
        continue;
      }
      await notifier.cancel(item.id, tag: _pendingOnlyTag);
      await notifier.show(
        id: item.id,
        title: item.title,
        body: item.kind == ImmediateReminderKind.missed ? missedBody : null,
        payload: item.payload.encode(),
        actions: item.payload.actions,
        onlyAlertOnce: true,
      );
    } on Object {
      failed = true;
    }
  }
  return failed;
}

Future<void> _schedule(
  ReminderNotifier notifier,
  ScheduledReminder item,
  ReminderPayload payload,
) => notifier.schedule(
  id: item.id,
  title: item.title,
  at: payload.at,
  payload: payload.encode(),
  exact: payload.exact,
  actions: payload.actions,
);
