/// 기기 알림의 인터페이스 (B-flutter §4.1, §2 `lib/platform/`). 화면과 규칙은 플러그인을 모르고 이것만 본다.
///
/// 순수 Dart: 안드로이드 구현은 `android/`, 웹은 `web_reminder_notifier.dart`, 시험의 가짜는 `test/support/fake_notifier.dart`.
library;

import '../../core/rules/reminder_time/schedule_reconcile.dart';

/// 정확한 알람 권한이 없는데 정확으로 걸었다.
class ExactAlarmDenied implements Exception {}

/// 알림을 눌렀다. [done] 이면 「완료」 단추, 아니면 본문.
class ReminderTap {
  const ReminderTap({required this.id, this.payload, this.done = false});

  final int id;
  final String? payload;
  final bool done;
}

abstract interface class ReminderNotifier {
  /// 예약해 두는 구간 (안드로이드 14일, 웹 24시간 — B-flutter §4.1).
  Duration get window;

  /// 다시 맞춰야 할 때 (웹의 1분 확인). 안드로이드는 주기 작업이 따로 있어 없다.
  Stream<void> get replanTicks;

  /// 앱이 켜져 있는 동안 누른 것. 앱을 켠 누름은 [launchTap] 이 준다.
  Stream<ReminderTap> get taps;

  /// 이 앱(화면)을 켠 누름. 알림으로 켠 것이 아니면 null. 화면이 다시 만들어지면 같은 값을 또 준다.
  Future<ReminderTap?> launchTap();

  /// 예약해 둔 목록. 시스템 알람이 아니라 플러그인이 적어 둔 것이다.
  Future<List<PendingReminder>> pending();

  /// [at] 시점에 예약한다(같은 ID 면 덮어씀). 지난 시각은 [ArgumentError], 권한 없는 정확 알람은 [ExactAlarmDenied].
  Future<void> schedule({
    required int id,
    required String title,
    required DateTime at,
    String? payload,
    bool exact,
    bool actions,
  });

  /// 바로 띄운다. [onlyAlertOnce] 면 같은 알림이 떠 있을 때 소리 없이 바꾼다.
  Future<void> show({
    required int id,
    required String title,
    String? body,
    String? payload,
    bool actions,
    bool onlyAlertOnce,
  });

  /// 지금 떠 있는 이 앱의 알림 ID (태그만 다른 것도 하나씩, 집중 타이머의 것도 든다). 떠 있는 수의 상한이 없는 곳(웹)은 null.
  Future<List<int>?> active();

  /// 예약·알람·떠 있는 알림을 지운다. [tag] 를 주면 떠 있는 것은 그 태그의 것만 지운다(태그 없는 알림은 남고, 예약과 알람은 지운다).
  Future<void> cancel(int id, {String? tag});

  /// 예약과 떠 있는 알림을 모두 지운다.
  Future<void> cancelAll();

  Future<bool> canScheduleExact();

  /// 앱의 알림 권한이 있고 알림 채널이 꺼지지 않았는가.
  Future<bool> canNotify();

  /// 알림 권한을 묻는다(시스템 창). 결과는 [canNotify] 로 본다.
  Future<void> requestPermission();

  /// 시스템 「알람 및 리마인더」 화면을 연다. 결과는 [canScheduleExact] 로 본다.
  Future<void> requestExactAlarm();
}
