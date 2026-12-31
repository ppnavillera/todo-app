@TestOn('vm')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/platform/notifications/android/notifications_android.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      calls.add(call);
      return call.method == 'initialize' ? true : null;
    });
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  Map<Object?, Object?> argumentsOf(String method) =>
      calls.singleWhere((c) => c.method == method).arguments as Map;

  Map<Object?, Object?> detailsOf(String method) =>
      argumentsOf(method)['platformSpecifics'] as Map;

  test('§5.10 놓친 알림 묶음은 따로 묶음 키를 갖고 요약 알림이 아니다 (A57)', () async {
    await AndroidReminderNotifier().show(
      id: reminderMissedBundleId,
      title: '묶음',
      payload: 'p',
      onlyAlertOnce: true,
    );
    final details = detailsOf('show');
    expect(details['groupKey'], isNotEmpty);
    expect(details['setAsGroupSummary'], isFalse);
    expect(details['onlyAlertOnce'], isTrue);
    final shown = argumentsOf('show');
    expect([shown['id'], shown['payload']], [reminderMissedBundleId, 'p']);
  });

  test('§5.10 낱개 알림은 묶음 키가 없다', () async {
    await AndroidReminderNotifier().show(id: 7, title: '낱개', actions: true);
    expect(detailsOf('show')['groupKey'], isNull);
  });

  test('§5.10 예약 알림은 묶음 키가 없다', () async {
    await AndroidReminderNotifier().schedule(
      id: 7,
      title: '예약',
      at: DateTime.utc(2100),
    );
    expect(detailsOf('zonedSchedule')['groupKey'], isNull);
  });
}
