/// 주기 작업의 알림 맞추기 (00 §8.1 「주기 작업」, B-flutter §4.1, 5C 계약 D-나·A58·A59) — 순수 Dart.
///
/// 로컬 DB 만 읽는다. 서버를 부르지 않고 토큰도 갱신하지 않는다. 본체와 같은 순서(`reminder_apply.dart`)로 건다.
library;

import 'package:timezone/timezone.dart' as tz;

import '../../core/clock/clock.dart';
import '../../core/clock/device_time_zones.dart';
import '../../core/clock/time_zone_database.dart';
import '../../core/rules/reminder_time/schedule_reconcile.dart';
import '../../platform/notifications/reminder_notifier.dart';
import '../local/local_store.dart';
import '../schedule/reminder_apply.dart';

export '../schedule/reminder_apply.dart'
    show deviceValueLoggedOut, deviceValueTimeZone;

/// 저장한 [name] 은 지금 시차가 [offsetNow] 와 같을 때만 쓴다. 아니면 시차만으로 계산한다 (00 §8.4: 서울 값을 넣지 않는다).
tz.Location backgroundZone(
  String? name, {
  required DateTime now,
  required Duration offsetNow,
}) {
  final known = knownTimeZoneName(name);
  if (known != null) {
    final location = tz.getLocation(known);
    if (tz.TZDateTime.from(now.toUtc(), location).timeZoneOffset == offsetNow) {
      return location;
    }
  }
  return fixedOffsetZone(offsetNow);
}

/// [userId] 의 로컬 DB([store])로 알림을 맞춘다.
///
/// 거는 동안 그 사용자가 로그아웃했거나 다른 사용자가 됐으면 자기가 건 것을 취소한다. 걸고 나서 DB 를 한 번 더 읽어
/// 그 사이 완료·삭제된 것을 지운다. [currentUserId] 는 저장된 세션의 사용자 ID(없으면 null).
Future<void> replanReminders({
  required LocalStore store,
  required String userId,
  required ReminderNotifier notifier,
  required Clock clock,
  required Future<String?> Function() currentUserId,
  required String missedBody,
  Duration? offsetNow,
}) async {
  ensureTimeZoneDatabase();
  final mine = <int>{};

  Future<bool> current() async {
    if (await store.deviceValue(deviceValueLoggedOut) == '1') {
      return false;
    }
    try {
      if (await currentUserId() != userId) {
        return false;
      }
    } on Object {
      // 읽지 못했다: 로그아웃의 표시와 아래의 다른 사용자 예약으로만 가린다.
    }
    final pending = await notifier.pending();
    return !pending.any((entry) {
      final payload = ReminderPayload.tryParse(entry.payload);
      return payload != null && payload.userId != userId;
    });
  }

  /// 한 번 맞춘다. 사용자가 더는 아니면 false.
  Future<bool> pass({required bool freshStart}) async {
    final rows = await store.allRows('tasks');
    final name = await store.deviceValue(deviceValueTimeZone);
    final input = reminderSourcesOf(rows);
    final now = clock.now();
    final pending = await notifier.pending();
    final result = reconcileReminders(
      sources: input.sources,
      pending: pending,
      now: now.toUtc(),
      deviceZone: backgroundZone(
        name,
        now: now,
        offsetNow: offsetNow ?? now.timeZoneOffset,
      ),
      userId: userId,
      exact: await notifier.canScheduleExact(),
      freshStart: freshStart,
      unreadable: input.unreadable,
    );
    if (!await current()) {
      return false;
    }
    mine.addAll([
      for (final item in result.schedule) item.id,
      for (final item in result.show) item.id,
      if (result.show.isNotEmpty) reminderMissedBundleId,
    ]);
    await applyReminders(
      result,
      notifier: notifier,
      store: store,
      missedBody: missedBody,
    );
    return current();
  }

  if (await current() &&
      await pass(freshStart: true) &&
      await pass(freshStart: false)) {
    return;
  }
  for (final id in mine) {
    await notifier.cancel(id);
  }
}
