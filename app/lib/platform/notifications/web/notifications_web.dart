/// 웹 알림의 브라우저 연동 (B-flutter §4.1, 5C 계약 D-아): `Notification`·`localStorage`·Web Locks 를 직접 부른다.
library;

import 'dart:async';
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
  external JSPromise<JSAny?> request(
    String name,
    JSObject options,
    JSFunction callback,
  );
}

@JS('localStorage')
external _Storage get _storage;

extension type _Storage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

/// 띄운 기록. 알림마다 Web Lock 하나를 쓰고, 띄운 탭은 **놓지 않는다**: 다른 탭은 그 잠금을 못 얻어 띄우지 않는다.
/// `localStorage` 는 잠금 안에서 적어도 다른 탭에 늦게 보일 수 있어(W-D2 에서 두 번 만듦) 그것만으로는 막지 못한다. 적어 두는
/// 것은 띄운 탭이 닫힌 뒤를 위한 것이다. 잠금이 없으면(보안 주소가 아님) `localStorage` 만 본다.
class _LocalShownRecord implements WebShownRecord {
  static const String _name = 'todo-reminders-shown';

  @override
  Future<void> once(String key, DateTime now, bool Function() show) {
    bool claim() {
      final shown = _read();
      if (shown.containsKey(key) || !show()) {
        return false;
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
        // 저장소가 막혔다: 잠금과 태그만 남는다.
      }
      return true;
    }

    final locks = _locks;
    if (locks == null) {
      claim();
      return Future<void>.value();
    }
    final done = Completer<void>();
    final options = JSObject()..setProperty('ifAvailable'.toJS, true.toJS);
    final request = locks.request(
      '$_name:$key',
      options,
      ((JSAny? lock) {
        final held = lock != null && claim();
        done.complete();
        // 띄웠으면 탭이 닫힐 때까지 쥔다.
        return (held ? Completer<JSAny?>().future : Future<JSAny?>.value())
            .toJS;
      }).toJS,
    );
    unawaited(
      request.toDart.then<void>(
        (_) {},
        onError: (Object error) {
          if (!done.isCompleted) {
            done.completeError(error);
          }
        },
      ),
    );
    return done.future;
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
