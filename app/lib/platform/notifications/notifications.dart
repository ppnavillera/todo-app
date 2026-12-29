/// 기기 알림 (B-flutter §4.1). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// - 안드로이드: `flutter_local_notifications` 를 감싼 [ReminderNotifier] (`android/`).
/// - 웹: 아직 없다(null).
library;

export 'notifications_stub.dart'
    if (dart.library.io) 'android/notifications_android.dart';
export 'reminder_notifier.dart';
