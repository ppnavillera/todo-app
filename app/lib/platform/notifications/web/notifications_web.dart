/// 웹 알림의 브라우저 연동 (B-flutter §4.1, 5C 계약 D-아): `Notification`·`localStorage`·Web Locks 를 직접 부른다.
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import '../../../core/clock/clock.dart';
import '../../../core/clock/scheduler.dart';
import '../../../core/rules/policies/policies.dart';
import '../reminder_notifier.dart';
import '../web_reminder_notifier.dart';

/// 웹은 탭이 열려 있을 때만 알림이 온다.
const bool remindersNeedOpenTab = true;

/// 앱에 하나: 세션이 바뀌어도 같은 예약 목록을 지운다(안드로이드의 플러그인처럼).
final WebReminderNotifier _notifier = WebReminderNotifier(
  port: _BrowserNotifications(),
  record: _LocalShownRecord(),
  clock: const SystemClock(),
  scheduler: const SystemScheduler(),
);

/// 브라우저에 `Notification` 이 없으면 null.
ReminderNotifier? createReminderNotifier() =>
    globalContext.has('Notification') ? _notifier : null;

@JS('Notification')
extension type _Notification._(JSObject _) implements JSObject {
  external _Notification(String title, JSObject options);
  external static String get permission;
  external static JSPromise<JSString> requestPermission();
  external set onclick(JSFunction handler);
  external void close();
}

@JS('window.focus')
external void _focusWindow();

class _BrowserNotifications implements WebNotificationPort {
  @override
  bool get granted => _Notification.permission == 'granted';

  @override
  Future<void> request() async {
    await _Notification.requestPermission().toDart;
  }

  @override
  WebNotificationHandle? create(
    String title, {
    required String tag,
    required void Function() onClick,
  }) {
    try {
      final notification = _Notification(
        title,
        JSObject()..setProperty('tag'.toJS, tag.toJS),
      );
      notification.onclick = (() {
        _focusWindow();
        onClick();
      }).toJS;
      return _Handle(notification);
    } on Object {
      return null; // 이 생성자를 쓸 수 없는 브라우저(휴대폰 크롬 등).
    }
  }
}

class _Handle implements WebNotificationHandle {
  _Handle(this.notification);

  final _Notification notification;

  @override
  void close() => notification.close();
}

@JS('navigator.locks')
external _LockManager? get _locks;

extension type _LockManager(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(String name, JSFunction callback);
}

@JS('localStorage')
external _Storage get _storage;

extension type _Storage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

/// 띄운 기록을 `localStorage` 에 두고 Web Lock 안에서 확인하고 적는다. 잠금이 없으면(보안 주소가 아님) 그냥 한다.
class _LocalShownRecord implements WebShownRecord {
  static const String _name = 'todo-reminders-shown';

  @override
  Future<void> once(String key, DateTime now, bool Function() show) async {
    void run() {
      final shown = _read();
      if (shown.containsKey(key) || !show()) {
        return;
      }
      final oldest = now
          .subtract(reminderWebShownMemory)
          .millisecondsSinceEpoch;
      shown
        ..removeWhere((_, at) => at is! int || at < oldest)
        ..[key] = now.millisecondsSinceEpoch;
      try {
        _storage.setItem(_name, jsonEncode(shown));
      } on Object {
        // 저장소가 막혔다: 태그로 합쳐지는 것만 남는다.
      }
    }

    final locks = _locks;
    if (locks == null) {
      run();
      return;
    }
    await locks
        .request(
          _name,
          ((JSAny? _) {
            run();
          }).toJS,
        )
        .toDart;
  }

  Map<String, dynamic> _read() {
    try {
      final text = _storage.getItem(_name);
      return text == null ? {} : jsonDecode(text) as Map<String, dynamic>;
    } on Object {
      return {};
    }
  }
}
