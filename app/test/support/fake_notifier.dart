/// 알림 플러그인의 가짜 — plan-5c-check 3.1. 아직 플러그인을 감싼 인터페이스가 없다. 만들 때 이 클래스가 그것을 구현하게 한다.
///
/// 대기 목록([listed])과 시스템 알람([alarms])을 따로 둔다: 강제 종료·권한 회수는 알람만 없앤다.
library;

import 'dart:async';

import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/platform/notifications/reminder_notifier.dart';

export 'package:todo_app/platform/notifications/reminder_notifier.dart'
    show ExactAlarmDenied;

/// 건 알림 또는 떠 있는 알림.
class FakeNotification {
  const FakeNotification({
    required this.id,
    required this.title,
    this.body,
    this.payload,
    this.tag,
    this.at,
    this.exact = false,
    this.actions = false,
  });

  final int id;
  final String title;
  final String? body;
  final String? payload;
  final String? tag;
  final DateTime? at;
  final bool exact;
  final bool actions;
}

class FakeNotifier implements ReminderNotifier {
  FakeNotifier({required this.now});

  DateTime Function() now;
  bool exactAllowed = true;

  @override
  Duration window = reminderScheduleWindow;

  final StreamController<void> _ticks = StreamController<void>.broadcast();

  @override
  Stream<void> get replanTicks => _ticks.stream;

  /// 웹의 1분 확인.
  void tick() => _ticks.add(null);

  /// 앱의 알림 권한과 알림 채널.
  bool notificationsAllowed = true;
  bool channelBlocked = false;

  /// 권한을 물으면(설정 화면을 열면) 허용되는가.
  bool grantPermission = true;
  bool grantExact = true;

  /// 있으면 [canScheduleExact] 가 이 값을 답한다(확인한 뒤 권한이 꺼지는 틈).
  bool? reportExact;

  final Set<String> _failingTitles = {};

  void failTitle(String title) => _failingTitles.add(title);

  /// 「완료」 단추를 누르면 알림이 저절로 지워지는가 (플러그인 기본값).
  bool actionCancelsNotification = true;

  final Map<int, FakeNotification> listed = {};
  final Set<int> alarms = {};

  /// 떠 있는 알림. 열쇠는 (ID, 태그).
  final Map<(int, String?), FakeNotification> shown = {};

  /// 안드로이드의 앱당 상한. 자동 묶음 머리가 한 자리를 쓴다. 넘는 새 알림은 오류 없이 버려진다 (5C A57).
  static const int osLimit = 50;

  /// false 면 웹처럼 상한이 없다.
  bool limited = true;

  /// 상한 때문에 버려진 ID.
  final List<int> dropped = [];

  @override
  Future<List<int>?> active() async {
    // 부른 때의 목록을 뜬 뒤에 [after] 에 선다(읽은 뒤 다른 쪽이 띄우는 틈을 만들 수 있게).
    final snapshot = [for (final key in shown.keys) key.$1];
    await _enter('active');
    if (failActive) {
      throw StateError('active');
    }
    await after?.call('active');
    return limited ? snapshot : null;
  }

  /// 있으면 `active` 가 목록을 뜬 뒤, 태그를 준 취소(예약 지우기)를 한 뒤에 부른다.
  Future<void> Function(String call)? after;

  /// 부른 순서.
  final List<String> calls = [];

  /// 소리가 난 띄우기의 ID.
  final List<int> alerts = [];

  final Set<int> _failing = {};

  /// 띄우기가 실패할 ID, 예약만 지우기(태그를 준 취소)·떠 있는 것 읽기의 실패.
  final Set<int> failOnShow = {};
  bool failPendingCancel = false;
  bool failActive = false;

  /// 띄우기가 끝나지 않는 ID.
  final Set<int> hangOnShow = {};

  /// 있으면 모든 호출이 이것이 끝날 때까지 선다.
  Completer<void>? gate;

  void failOn(int id) => _failing.add(id);

  /// 예약이 끝난 직후에 부른다(그 사이에 상태가 바뀌는 틈을 만든다).
  Future<void> Function()? onSchedule;

  Future<void> _enter(String call) async {
    calls.add(call);
    await gate?.future;
  }

  /// 플러그인처럼 ID·제목·payload 를 준다(시각·방식·단추는 없다). 목록을 뜬 **뒤에** [gate] 에 선다(읽은 뒤 울리는 틈을 만들 수 있게).
  @override
  Future<List<PendingReminder>> pending() async {
    final snapshot = [
      for (final n in listed.values)
        PendingReminder(id: n.id, title: n.title, payload: n.payload),
    ];
    await _enter('pending');
    return snapshot;
  }

  final StreamController<ReminderTap> _taps =
      StreamController<ReminderTap>.broadcast();

  /// 앱을 켠 누름. 실제처럼 물을 때마다 같은 값을 준다.
  ReminderTap? launch;

  @override
  Stream<ReminderTap> get taps => _taps.stream;

  @override
  Future<ReminderTap?> launchTap() async => launch;

  /// 앱이 켜져 있을 때의 누름.
  void press(ReminderTap tap) => _taps.add(tap);

  @override
  Future<bool> canScheduleExact() async => reportExact ?? exactAllowed;

  @override
  Future<bool> canNotify() async => notificationsAllowed && !channelBlocked;

  @override
  Future<void> requestPermission() async {
    calls.add('requestPermission');
    if (grantPermission) {
      notificationsAllowed = true;
    }
  }

  @override
  Future<void> requestExactAlarm() async {
    calls.add('requestExactAlarm');
    if (grantExact) {
      exactAllowed = true;
    }
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required DateTime at,
    String? payload,
    bool exact = true,
    bool actions = false,
  }) async {
    await _enter('schedule $id');
    if (_failing.contains(id) || _failingTitles.contains(title)) {
      throw StateError('schedule $id');
    }
    if (!at.isAfter(now())) {
      throw ArgumentError.value(at, 'at', '지난 시각');
    }
    if (exact && !exactAllowed) {
      throw ExactAlarmDenied();
    }
    listed[id] = FakeNotification(
      id: id,
      title: title,
      payload: payload,
      at: at,
      exact: exact,
      actions: actions,
    );
    alarms.add(id);
    await onSchedule?.call();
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
    await _enter('show $id');
    if (hangOnShow.contains(id)) {
      await Completer<void>().future;
    }
    if (failOnShow.contains(id)) {
      throw StateError('show $id');
    }
    _put(
      FakeNotification(
        id: id,
        title: title,
        body: body,
        payload: payload,
        actions: actions,
      ),
      onlyAlertOnce: onlyAlertOnce,
    );
  }

  /// 태그가 없으면 목록·알람·떠 있는 것을 모두 지운다. 태그를 주면 플러그인처럼 그 태그의 떠 있는 것만 지우고(태그 없는
  /// 것은 남는다) 알람과 목록은 지운다.
  @override
  Future<void> cancel(int id, {String? tag}) async {
    await _enter(tag == null ? 'cancel $id' : 'cancel $id $tag');
    if (tag != null && failPendingCancel) {
      throw StateError('cancel $id');
    }
    listed.remove(id);
    alarms.remove(id);
    shown.remove((id, tag));
    if (tag != null) {
      await after?.call('cancel');
    }
  }

  @override
  Future<void> cancelAll() async {
    await _enter('cancelAll');
    listed.clear();
    alarms.clear();
    shown.clear();
  }

  /// 강제 종료·권한 회수: 알람만 없어지고 목록은 남는다.
  void dropAlarms() => alarms.clear();

  /// 시스템 알람이 울림: 떠 있는 것에 넣고 목록에서 지운다. 알람이 없으면 아무 일도 없다.
  void fire(int id) {
    if (!alarms.remove(id)) {
      return;
    }
    _put(listed.remove(id)!);
  }

  /// 떠 있는 알림의 「완료」 단추를 누른다.
  ReminderTap tapAction(int id) {
    final entry = shown[(id, null)]!;
    if (actionCancelsNotification) {
      shown.remove((id, null));
    }
    final tap = ReminderTap(id: id, payload: entry.payload, done: true);
    press(tap);
    return tap;
  }

  void _put(FakeNotification n, {bool onlyAlertOnce = false}) {
    final key = (n.id, n.tag);
    if (limited && !shown.containsKey(key) && shown.length >= osLimit - 1) {
      dropped.add(n.id);
      return;
    }
    if (!(onlyAlertOnce && shown.containsKey(key))) {
      alerts.add(n.id);
    }
    shown[key] = n;
  }
}
