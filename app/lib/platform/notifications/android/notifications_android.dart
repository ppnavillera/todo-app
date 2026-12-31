/// 안드로이드 알림: `flutter_local_notifications` 를 감싼다. 규칙은 여기 없다.
///
/// 본체와 주기 작업의 별도 엔진이 저마다 만든다. 플러그인 초기화와 알림 채널 만들기는 처음 쓸 때 한 번 한다.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/rules/policies/policies.dart';
import '../../../core/rules/reminder_time/schedule_reconcile.dart';
import '../../../features/reminder/reminder_strings.dart' as str;
import '../reminder_notifier.dart';

/// 상태 표시줄 그림 (`res/drawable/ic_stat_reminder.xml`, `res/raw/keep.xml`).
const String _icon = 'ic_stat_reminder';
const String _channelId = 'task_reminder';

/// 「놓친 할일 n개 더 있음」의 묶음 키. 낱개와 같은 안드로이드 자동 묶음에 들면 펼쳐도 8개까지만 보여 가려진다.
const String _missedBundleGroup = 'task_reminder_missed';

/// 「완료」 단추의 식별자.
const String _doneAction = 'done';

/// 누름은 앱 전체에 하나다: 플러그인은 마지막 초기화의 콜백만 갖는다.
final StreamController<ReminderTap> _taps =
    StreamController<ReminderTap>.broadcast();

ReminderTap? _tapOf(NotificationResponse? response) {
  final id = response?.id;
  if (response == null || id == null) {
    return null;
  }
  return ReminderTap(
    id: id,
    payload: response.payload,
    done: response.actionId == _doneAction,
  );
}

void _onResponse(NotificationResponse response) {
  final tap = _tapOf(response);
  if (tap != null) {
    _taps.add(tap);
  }
}

/// 정확한 알람 권한이 없을 때 플러그인이 주는 오류 코드.
const String _exactDenied = 'exact_alarms_not_permitted';

const bool remindersNeedOpenTab = false;

ReminderNotifier? createReminderNotifier() =>
    Platform.isAndroid ? AndroidReminderNotifier() : null;

class AndroidReminderNotifier implements ReminderNotifier {
  AndroidReminderNotifier();

  @override
  Duration get window => reminderScheduleWindow;

  @override
  Stream<void> get replanTicks => const Stream<void>.empty();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  AndroidFlutterLocalNotificationsPlugin get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  Future<void> _init() => _ready ??= () async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_icon),
        ),
        onDidReceiveNotificationResponse: _onResponse,
      );
      // 첫 알림이 뜨기 전에도 기기 설정에 채널이 보이고, 꺼짐을 알 수 있게 먼저 만든다.
      await _android.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          str.reminderChannelName,
          importance: reminderHighImportance
              ? Importance.high
              : Importance.defaultImportance,
        ),
      );
    } on Object {
      _ready = null;
      rethrow;
    }
  }();

  @override
  Stream<ReminderTap> get taps => _taps.stream;

  @override
  Future<ReminderTap?> launchTap() async {
    await _init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp == true
        ? _tapOf(details!.notificationResponse)
        : null;
  }

  NotificationDetails _details({
    bool onlyAlertOnce = false,
    bool actions = false,
    String? groupKey,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      str.reminderChannelName,
      importance: reminderHighImportance
          ? Importance.high
          : Importance.defaultImportance,
      priority: reminderHighImportance
          ? Priority.high
          : Priority.defaultPriority,
      category: AndroidNotificationCategory.reminder,
      onlyAlertOnce: onlyAlertOnce,
      groupKey: groupKey,
      actions: actions
          ? const [
              AndroidNotificationAction(
                _doneAction,
                str.done,
                showsUserInterface: true,
                // 완료가 저장된 뒤에 앱이 지운다: 저장 전에 앱이 닫혀도 알림이 남게.
                cancelNotification: false,
              ),
            ]
          : null,
    ),
  );

  @override
  Future<List<PendingReminder>> pending() async {
    await _init();
    return [
      for (final request in await _plugin.pendingNotificationRequests())
        PendingReminder(
          id: request.id,
          title: request.title ?? '',
          payload: request.payload,
        ),
    ];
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
    await _init();
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        // 시점을 UTC 로 넘긴다: 기기가 모르는 시간대 이름이 생기지 않는다.
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: _details(actions: actions),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    } on PlatformException catch (error) {
      if (error.code == _exactDenied) {
        throw ExactAlarmDenied();
      }
      rethrow;
    }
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
    await _init();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _details(
        onlyAlertOnce: onlyAlertOnce,
        actions: actions,
        groupKey: id == reminderMissedBundleId ? _missedBundleGroup : null,
      ),
      payload: payload,
    );
  }

  @override
  Future<List<int>?> active() async {
    await _init();
    return [
      // 플러그인 밖에서 띄운 것은 ID 가 없을 수 있다: 수에는 든다.
      for (final n in await _plugin.getActiveNotifications()) n.id ?? 0,
    ];
  }

  @override
  Future<void> cancel(int id, {String? tag}) async {
    await _init();
    await _plugin.cancel(id: id, tag: tag);
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }

  @override
  Future<bool> canScheduleExact() async {
    await _init();
    return await _android.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<bool> canNotify() async {
    await _init();
    if (!(await _android.areNotificationsEnabled() ?? false)) {
      return false;
    }
    final channels = await _android.getNotificationChannels() ?? const [];
    return !channels.any(
      (c) => c.id == _channelId && c.importance == Importance.none,
    );
  }

  @override
  Future<void> requestPermission() async {
    await _init();
    await _android.requestNotificationsPermission();
  }

  @override
  Future<void> requestExactAlarm() async {
    await _init();
    await _android.requestExactAlarmsPermission();
  }
}
