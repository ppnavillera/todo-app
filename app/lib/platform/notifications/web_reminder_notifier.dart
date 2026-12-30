/// 웹 알림: 탭이 열린 동안만, 탭 안 타이머로 띄운다 — B-flutter §4.1, 5C 계약 A37·A63.
///
/// 순수 Dart 다. 브라우저의 것([WebNotificationPort]·[WebShownRecord])은 `web/notifications_web.dart` 가 만든다.
/// 예약 목록은 메모리에만 있다: 새로 연 탭은 연 때보다 앞의 것을 띄우지 않고, 멈췄다 깨어난 탭은 그 사이 것을 띄운다.
/// 누를 단추는 두지 않는다(누르면 상세). 본문도 두지 않는다(「놓친 할일」은 안드로이드만).
library;

import 'dart:async';

import '../../core/clock/clock.dart';
import '../../core/clock/scheduler.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/reminder_time/schedule_reconcile.dart';
import 'reminder_notifier.dart';

/// 화면에 뜬 알림.
abstract interface class WebNotificationHandle {
  void close();
}

/// 브라우저의 알림.
abstract interface class WebNotificationPort {
  bool get granted;

  Future<void> request();

  /// 만들 수 없는 브라우저면 null.
  WebNotificationHandle? create(
    String title, {
    required String tag,
    required void Function() onClick,
  });
}

/// 탭들이 같이 쓰는 「띄운 기록」. 첫 알림을 닫은 뒤 다른 탭이 다시 띄우지 않게 한다(태그는 떠 있는 동안만 합쳐진다).
abstract interface class WebShownRecord {
  /// [key] 를 아직 띄운 적이 없으면 [show] 를 부르고, true 를 돌려주면 적는다. 탭 사이에 한 번에 하나만 들어온다.
  Future<void> once(String key, DateTime now, bool Function() show);
}

typedef _Booking = ({String title, DateTime at, String? payload});

class WebReminderNotifier implements ReminderNotifier {
  WebReminderNotifier({
    required this.port,
    required this.record,
    required this.clock,
    required this.scheduler,
  }) {
    _keepChecking();
  }

  final WebNotificationPort port;
  final WebShownRecord record;
  final Clock clock;
  final Scheduler scheduler;

  final Map<int, _Booking> _pending = {};
  final Map<int, WebNotificationHandle> _shown = {};

  /// 기다리는 동안 취소된 것은 띄우지 않는다.
  final Map<int, int> _cancelled = {};
  int _clearedCount = 0;

  final StreamController<ReminderTap> _taps =
      StreamController<ReminderTap>.broadcast();
  final StreamController<void> _ticks = StreamController<void>.broadcast();
  ScheduledTask? _next;

  @override
  Duration get window => reminderWebWindow;

  @override
  Stream<void> get replanTicks => _ticks.stream;

  @override
  Stream<ReminderTap> get taps => _taps.stream;

  /// 탭 안에서 만든 알림을 누른 것뿐이라, 앱을 켠 누름은 없다.
  @override
  Future<ReminderTap?> launchTap() async => null;

  @override
  Future<List<PendingReminder>> pending() async => [
    for (final MapEntry(key: id, value: b) in _pending.entries)
      PendingReminder(id: id, title: b.title, payload: b.payload),
  ];

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required DateTime at,
    String? payload,
    bool exact = true,
    bool actions = false,
  }) async {
    if (!at.isAfter(clock.now())) {
      throw ArgumentError.value(at, 'at', '지난 시각');
    }
    _pending[id] = (title: title, at: at, payload: payload);
    _armNext();
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    String? body,
    String? payload,
    bool actions = false,
    bool onlyAlertOnce = false,
  }) async {
    if (!port.granted) {
      return;
    }
    final cleared = _clearedCount;
    final cancelled = _cancelled[id];
    final known = ReminderPayload.tryParse(payload);
    bool create() {
      if (cleared != _clearedCount || cancelled != _cancelled[id]) {
        return false;
      }
      WebNotificationHandle? handle;
      handle = port.create(
        title,
        tag: 'todo-reminder-${known?.userId ?? ''}-$id',
        onClick: () {
          handle?.close();
          _taps.add(ReminderTap(id: id, payload: payload));
        },
      );
      if (handle == null) {
        return false;
      }
      _shown[id] = handle;
      return true;
    }

    if (known == null) {
      create();
      return;
    }
    await record.once(
      '${known.userId}|$id|${known.at.millisecondsSinceEpoch}',
      clock.now(),
      create,
    );
  }

  /// 브라우저에는 앱이 지켜야 할 상한이 없다: 놓친 알림을 묶지 않는다.
  @override
  Future<List<int>?> active() async => null;

  @override
  Future<void> cancel(int id, {String? tag}) async {
    _pending.remove(id);
    _armNext();
    // 태그를 주면 예약만 지운다(우리 알림은 태그로 골라 지우지 않는다).
    if (tag == null) {
      _cancelled[id] = (_cancelled[id] ?? 0) + 1;
      _shown.remove(id)?.close();
    }
  }

  @override
  Future<void> cancelAll() async {
    _clearedCount++;
    _pending.clear();
    _armNext();
    for (final handle in _shown.values) {
      handle.close();
    }
    _shown.clear();
  }

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> canNotify() async => port.granted;

  @override
  Future<void> requestPermission() => port.request();

  @override
  Future<void> requestExactAlarm() async {}

  /// 1분마다 지난 것을 띄우고 다시 맞추라고 알린다(24시간 구간이 앞으로 가게).
  void _keepChecking() {
    scheduler.after(reminderWebCheckInterval, () {
      _keepChecking();
      _check();
      _ticks.add(null);
    });
  }

  /// 가장 가까운 것의 시각에 한 번 더 본다. 뒤에 있는 탭의 타이머는 늦을 수 있고, 1분 확인이 받친다.
  void _armNext() {
    _next?.cancel();
    _next = null;
    DateTime? nearest;
    for (final b in _pending.values) {
      if (nearest == null || b.at.isBefore(nearest)) {
        nearest = b.at;
      }
    }
    if (nearest != null) {
      final wait = nearest.difference(clock.now());
      _next = scheduler.after(wait.isNegative ? Duration.zero : wait, () {
        _check();
        _armNext();
      });
    }
  }

  /// (마지막 확인, 지금] 의 것을 띄운다. 먼저 목록에서 뺀다.
  void _check() {
    final now = clock.now();
    final due = [
      for (final entry in _pending.entries)
        if (!entry.value.at.isAfter(now)) entry,
    ]..sort((a, b) => a.value.at.compareTo(b.value.at));
    for (final entry in due) {
      _pending.remove(entry.key);
    }
    for (final MapEntry(key: id, value: b) in due) {
      unawaited(
        show(
          id: id,
          title: b.title,
          payload: b.payload,
        ).catchError((Object _) {}),
      );
    }
  }
}
