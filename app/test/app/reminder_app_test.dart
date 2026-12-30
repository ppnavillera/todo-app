/// 화면에서 본 알림: 로그아웃과 다음 계정(S15·S16), 저장 뒤 안내 (5C 계약 3장).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';

import '../support/app_harness.dart';
import '../support/fake_notifier.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

Future<AppTestBed> _open(WidgetTester tester, FakeNotifier notifier) async {
  final bed = AppTestBed(
    signedInUserId: 'user-a',
    reminderNotifier: notifier,
    harness: _harness('user-a'),
  )..readTimeZoneName = () async => 'Asia/Seoul';
  await tester.pumpWidget(TodoApp(services: bed.services));
  await _run(tester, bed);
  return bed;
}

SyncHarness _harness(String userId) {
  final harness = SyncHarness.create(userId: userId);
  harness.remote.addList(
    serverList(
      id: SyncHarness.inboxId,
      changedAt: '2026-11-10T08:00:00.000000+00:00',
    ),
  );
  harness.remote.addTask({
    ...serverTask(
      id: 'task-$userId',
      userId: userId,
      changedAt: '2026-11-10T09:00:01.000000+00:00',
      title: userId,
    ),
    'start_local': '2026-11-20T10:00',
    'time_zone': 'Asia/Seoul',
    'reminders': ['TRIGGER:PT0S'],
  });
  return harness;
}

Future<void> _run(WidgetTester tester, AppTestBed bed) async {
  for (var i = 0; i < 4; i++) {
    await settle(tester, rounds: 3);
    bed.harness.scheduler.advance(const Duration(seconds: 1));
  }
  await settle(tester);
}

List<String> _titles(FakeNotifier notifier) => [
  for (final n in notifier.listed.values) n.title,
];

void main() {
  testWidgets('§1 A36 M2 S15 앞 묶음의 cancelAll 이 끝난 뒤에 다음 묶음이 건다', (tester) async {
    final notifier = FakeNotifier(now: () => DateTime.utc(2026, 11, 10, 9));
    final bed = await _open(tester, notifier);
    expect(_titles(notifier), ['user-a']);

    final gate = notifier.gate = Completer<void>();
    bed.auth.signOutRemotely();
    await settle(tester);
    // 스스로 로그아웃한 것과 끊긴 것은 다르다: 여기서는 계정을 바꾼다.
    bed.harness = _harness('user-b');
    bed.auth.signedInUserId = 'user-b';
    await bed.auth.signIn(email: 'b@example.com', password: 'x');
    await settle(tester);
    notifier.gate = null;
    gate.complete();
    await _run(tester, bed);

    expect(_titles(notifier), ['user-b']);
    final calls = notifier.calls;
    final lastClear = calls.lastIndexOf('cancelAll');
    expect(lastClear, isNonNegative);
    expect(calls.sublist(lastClear).any((c) => c.startsWith('schedule')), isTrue);
    await closeApp(tester, bed);
  });

  testWidgets('§1 M2 S16 알림 쪽이 답하지 않아도 로그인 화면에 갇히지 않는다', (tester) async {
    final notifier = FakeNotifier(now: () => DateTime.utc(2026, 11, 10, 9));
    final bed = await _open(tester, notifier);
    final first = bed.harness;

    notifier.gate = Completer<void>(); // 끝나지 않는다
    bed.auth.signOutRemotely();
    await settle(tester);
    bed.harness = _harness('user-a');
    await bed.auth.signIn(email: 'a@example.com', password: 'x');
    await settle(tester);
    first.scheduler.advance(const Duration(seconds: 30));
    await settle(tester);

    expect(bed.openSessionCalls, 2);
    expect(semantics('받은편지함 화면'), findsOneWidget);
    notifier.gate = null;
    await closeApp(tester, bed);
  });

  testWidgets('B §4.1 A33·A62 알림을 저장하면 알림 꺼짐을 안내한다', (tester) async {
    final notifier = FakeNotifier(now: () => DateTime.utc(2026, 11, 10, 9))
      ..channelBlocked = true
      ..grantPermission = false;
    final bed = await _open(tester, notifier);
    final session = notifier.calls.length;

    await _save(tester, bed);

    expect(find.text('알림이 꺼져 있습니다. 기기 설정에서 켜 주세요.'), findsOneWidget);
    expect(notifier.calls.length, greaterThan(session));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('알림이 꺼져 있습니다. 기기 설정에서 켜 주세요.'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('B §4.1 A33 정확한 알람이 없으면 창을 띄우고, 「나중에」면 늦음 안내를 한 번만', (tester) async {
    final notifier = FakeNotifier(now: () => DateTime.utc(2026, 11, 10, 9))
      ..exactAllowed = false;
    final bed = await _open(tester, notifier);

    await _save(tester, bed);
    expect(find.text('정확한 시각에 알림을 받으려면 「알람 및 리마인더」 권한이 필요합니다.'), findsOneWidget);
    await tester.tap(semantics('나중에'));
    await settle(tester);
    expect(find.text('정확한 알람이 꺼져 있어 알림이 늦게 울릴 수 있습니다.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    await _save(tester, bed);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('정확한 알람이 꺼져 있어 알림이 늦게 울릴 수 있습니다.'), findsNothing);
    await closeApp(tester, bed);
  });
}

/// 알림이 있는 일정을 저장한 것과 같은 신호 (날짜 창·빠른 추가가 저장 뒤에 낸다).
Future<void> _save(WidgetTester tester, AppTestBed bed) async {
  bed.session!.noteReminderSaved();
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 300));
  await settle(tester);
}
