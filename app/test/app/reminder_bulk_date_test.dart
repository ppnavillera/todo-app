/// 선택 모드의 일괄 「날짜」(6A)와 알림 권한 안내(5C) — 6A·5C 병합 (B-flutter §4.1, §5.6).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/features/closed_lists/closed_strings.dart' as cs;

import '../support/app_harness.dart';
import '../support/fake_notifier.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

void main() {
  testWidgets('B §4.1 §5.6 일괄 「날짜」로 알림 있는 할 일을 저장해도 알림 꺼짐을 안내한다', (
    tester,
  ) async {
    final harness = SyncHarness.create(userId: 'user-a');
    harness.remote.addList(
      serverList(
        id: SyncHarness.inboxId,
        changedAt: '2026-11-10T08:00:00.000000+00:00',
      ),
    );
    harness.remote.addTask({
      ...serverTask(
        id: 't1',
        changedAt: '2026-11-10T09:00:01.000000+00:00',
        title: '장보기',
      ),
      'start_local': '2026-11-20T10:00',
      'time_zone': 'Asia/Seoul',
      'reminders': ['TRIGGER:PT0S'],
    });
    final notifier = FakeNotifier(now: () => DateTime.utc(2026, 11, 10, 9))
      ..channelBlocked = true
      ..grantPermission = false;
    final bed = AppTestBed(
      signedInUserId: 'user-a',
      reminderNotifier: notifier,
      harness: harness,
    )..readTimeZoneName = () async => 'Asia/Seoul';
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester, rounds: 12);
    expect(notifier.calls, isNot(contains('requestPermission')));

    await tester.longPress(semantics('장보기 열기'));
    await settle(tester, rounds: 10);
    await tester.tap(semantics(cs.a11ySelectionDate));
    await tester.pumpAndSettle();
    await tester.tap(semantics('내일'));
    await tester.pumpAndSettle();
    await settle(tester, rounds: 12);

    expect(
      '${harness.remote.serverTaskById('t1')!['start_local']}',
      startsWith('2026-11-11'),
    );
    expect(notifier.calls, contains('requestPermission'));
    expect(find.text('알림이 꺼져 있습니다. 기기 설정에서 켜 주세요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await closeApp(tester, bed);
  });
}
