/// 알림을 저장한 뒤의 권한 요청과 안내 — B-flutter §4.1, ITEM-181, 5C 계약 3장. 화면은 [askExact]·[notice] 로 받는다.
library;

import '../data/local/local_store.dart';
import '../features/reminder/reminder_strings.dart' as str;
import '../platform/notifications/reminder_notifier.dart';

/// 기기 전용 값의 열쇠: 정확한 알람 안내를 이미 했다. DB 가 계정마다라 계정마다 한 번이다.
const String deviceValueExactAsked = 'exactAlarmAsked';

class ReminderPermissions {
  ReminderPermissions({required this.notifier, required this.store});

  final ReminderNotifier notifier;
  final LocalStore store;

  Future<void>? _running;

  /// 알림을 저장했다. [askExact] 는 안내 창을 띄워 「설정 열기」면 true, 「나중에」면 false, 창을 띄우지 못했거나 답 없이
  /// 닫혔으면 null. [changed] 는 권한이 달라졌을 수 있어 다시 맞춰야 할 때 부른다. 도는 중에 다시 부르면 아무것도 하지 않는다.
  Future<void> onReminderSaved({
    required Future<bool?> Function() askExact,
    required void Function(String text) notice,
    required void Function() changed,
  }) => _running ??= () async {
    try {
      if (!await notifier.canNotify()) {
        await notifier.requestPermission();
        if (!await notifier.canNotify()) {
          notice(str.notificationsOffNotice);
          return;
        }
        changed();
      }
      if (await notifier.canScheduleExact() ||
          await store.deviceValue(deviceValueExactAsked) != null) {
        return;
      }
      final open = await askExact();
      if (open == null) {
        return;
      }
      if (open) {
        await notifier.requestExactAlarm();
      }
      await store.setDeviceValue(deviceValueExactAsked, '1');
      if (await notifier.canScheduleExact()) {
        changed();
      } else {
        notice(str.exactAlarmLateNotice);
      }
    } on Object {
      // 권한 쪽 실패는 저장에 영향이 없다.
    } finally {
      _running = null;
    }
  }();
}
