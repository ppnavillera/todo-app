/// 알림과 「완료」를 누름 — 5C 계약 A46, plan-5c-check 3.5 (S20~S22·S28).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/platform/notifications/reminder_notifier.dart';

import '../support/app_harness.dart';
import '../support/fake_notifier.dart';
import '../support/memory_local_store.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

const String _signIn = '로그인한 뒤 다시 시도해 주세요.';
const String _gone = '지워진 할 일입니다.';

SyncHarness _harness([LocalStore? store]) {
  final harness = SyncHarness.create(userId: 'user-a', store: store);
  harness.remote.installSetTaskStatus();
  harness.remote.addList(
    serverList(
      id: SyncHarness.inboxId,
      changedAt: '2026-11-10T08:00:00.000000+00:00',
    ),
  );
  harness.remote.addTask(
    serverTask(
      id: 't1',
      changedAt: '2026-11-10T09:00:01.000000+00:00',
      title: '알림 할 일',
    ),
  );
  harness.remote.addTask(
    serverTask(
      id: 't2',
      changedAt: '2026-11-10T09:00:02.000000+00:00',
      title: '휴지통',
      deletedAt: '2026-11-10T09:00:02.000000+00:00',
    ),
  );
  return harness;
}

ReminderTap _tap(
  String taskId, {
  bool done = true,
  int id = 7,
  String userId = 'user-a',
}) => ReminderTap(
  id: id,
  done: done,
  payload: ReminderPayload(
    userId: userId,
    taskId: taskId,
    occurrenceStart: DateTime.utc(2026, 11, 10, 9),
    at: DateTime.utc(2026, 11, 10, 0),
    exact: true,
    actions: true,
  ).encode(),
);

AppTestBed _bed(
  FakeNotifier notifier, {
  bool signedIn = true,
  LocalStore? store,
}) => AppTestBed(
  signedInUserId: signedIn ? 'user-a' : null,
  reminderNotifier: notifier,
  harness: _harness(store),
);

Future<void> _run(WidgetTester tester, AppTestBed bed) async {
  for (var i = 0; i < 4; i++) {
    await settle(tester, rounds: 3);
    bed.harness.scheduler.advance(const Duration(seconds: 1));
  }
  await settle(tester);
}

Future<String> _status(AppTestBed bed, String id) async =>
    '${(await bed.harness.store.getRow('tasks', id))?['status']}';

/// 안드로이드 구현은 「완료」를 눌러도 알림을 저절로 지우지 않게 건다.
FakeNotifier _notifier() =>
    FakeNotifier(now: () => DateTime.utc(2026, 11, 10, 0, 1))
      ..actionCancelsNotification = false;

int _completions(AppTestBed bed) => bed.harness.remote.rpcCalls.length;

void main() {
  testWidgets('§5.11.6 A46 앱을 켠 「완료」: 완료하고 안내를 띄운 뒤에 알림을 지운다', (tester) async {
    final notifier = _notifier()..launch = _tap('t1');
    notifier.shown[(7, null)] = const FakeNotification(id: 7, title: 't');
    final bed = _bed(notifier);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester, rounds: 12);

    expect(await tester.runAsync(() => _status(bed, 't1')), 'completed');
    expect(_completions(bed), 1);
    expect(notifier.shown, isEmpty);
    expect(semantics('되돌리기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A46 ① 같은 「완료」를 두 번 받아도 완료는 한 번', (tester) async {
    final notifier = _notifier();
    final bed = _bed(notifier);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);

    notifier
      ..press(_tap('t1'))
      ..press(_tap('t1'));
    await _run(tester, bed);
    notifier.press(_tap('t1'));
    await _run(tester, bed);

    expect(_completions(bed), 1);
    expect(find.text(_gone), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A46 ⑧ S20 되돌린 뒤 끊겼다 다시 로그인해도 앱을 연 「완료」를 다시 처리하지 않는다', (
    tester,
  ) async {
    final notifier = _notifier()..launch = _tap('t1');
    // 묶음이 닫혀도 같은 계정의 로컬 데이터가 남는 저장소.
    final store = MemoryLocalStore();
    final bed = _bed(notifier, store: store);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester, rounds: 12);
    await tester.tap(semantics('되돌리기'));
    await _run(tester, bed);
    expect(await tester.runAsync(() => _status(bed, 't1')), 'open');

    bed.auth.signOutRemotely();
    await _run(tester, bed);
    // 같은 계정의 로컬 DB 를 다시 연다.
    bed.harness = _harness(store);
    await bed.auth.signIn(email: 'a@example.com', password: 'x');
    await _run(tester, bed);

    expect(_completions(bed), 0);
    expect(await tester.runAsync(() => _status(bed, 't1')), 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A46 ⑧ 화면이 다시 만들어져 같은 누름을 또 받아도(새 받는 곳) 다시 완료하지 않는다', (
    tester,
  ) async {
    final first = _notifier()..launch = _tap('t1');
    final store = MemoryLocalStore();
    final bed = _bed(first, store: store);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester, rounds: 12);
    await tester.tap(semantics('되돌리기'));
    await _run(tester, bed);
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, rounds: 8);

    // 새 프로세스: 받는 곳과 기억은 새것이고 로컬 DB 는 그대로다.
    final again = _bed(_notifier()..launch = _tap('t1'), store: store);
    await tester.pumpWidget(TodoApp(services: again.services));
    await _run(tester, again);

    expect(await tester.runAsync(() => _status(again, 't1')), 'open');
    await closeApp(tester, again);
  });

  testWidgets('§5.11.6 A46 ③⑥⑦ S21 로그인 전의 누름은 안내만 하고, 로그인해도 처리하지 않는다', (
    tester,
  ) async {
    for (final done in [true, false]) {
      final notifier = _notifier()..launch = _tap('t1', done: done);
      final bed = _bed(notifier, signedIn: false);
      await tester.pumpWidget(TodoApp(services: bed.services));
      await _run(tester, bed);
      expect(find.text(_signIn), findsOneWidget);

      await bed.auth.signIn(email: 'a@example.com', password: 'x');
      await _run(tester, bed);
      expect(_completions(bed), 0);
      expect(await tester.runAsync(() => _status(bed, 't1')), 'open');
      expect(find.byKey(const Key('detail-title')), findsNothing);
      await closeApp(tester, bed);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('§5.11.6 A46 ③ 안내만 한 「완료」는 로그인한 뒤 다시 누르면 처리한다', (tester) async {
    final notifier = _notifier();
    final bed = _bed(notifier, signedIn: false);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);
    notifier.press(_tap('t1'));
    await _run(tester, bed);
    expect(find.text(_signIn), findsOneWidget);

    await bed.auth.signIn(email: 'a@example.com', password: 'x');
    await _run(tester, bed);
    expect(_completions(bed), 0);
    notifier.press(_tap('t1'));
    await _run(tester, bed);
    expect(await tester.runAsync(() => _status(bed, 't1')), 'completed');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A46 ④⑤⑥ S28 지워진 것·없는 것·다른 사용자의 것은 안내만 한다', (
    tester,
  ) async {
    final notifier = _notifier();
    final bed = _bed(notifier);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);

    var id = 20;
    for (final tap in [
      _tap('t2'),
      _tap('t3'),
      _tap('t1', userId: 'user-b'),
      _tap('t2', done: false),
    ]) {
      final numbered = ReminderTap(
        id: id++,
        done: tap.done,
        payload: tap.payload,
      );
      notifier.press(numbered);
      await _run(tester, bed);
      expect(find.text(_gone), findsOneWidget);
      // 안내를 닫고 다음을 본다.
      ScaffoldMessenger.of(
        tester.element(find.text(_gone)),
      ).removeCurrentSnackBar();
      await tester.pump(noticeToastDuration);
    }
    expect(_completions(bed), 0);
    expect(await tester.runAsync(() => _status(bed, 't1')), 'open');
    await closeApp(tester, bed);
  });

  testWidgets('B §4.1 결14 본문을 누르면 그 할 일의 상세를 연다', (tester) async {
    final notifier = _notifier();
    final bed = _bed(notifier);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);
    expect(find.text('알림 할 일'), findsOneWidget);

    notifier.press(_tap('t1', done: false));
    await _run(tester, bed);
    expect(find.text('알림 할 일'), findsNWidgets(2)); // 목록 줄과 상세
    expect(_completions(bed), 0);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A46 ⑨ S22 당겨오기가 DB 를 잡은 동안 누른 「완료」는 저장된 뒤에 알림을 지운다', (
    tester,
  ) async {
    final notifier = _notifier();
    final bed = _bed(notifier);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);
    notifier.shown[(7, null)] = FakeNotification(
      id: 7,
      title: '알림 할 일',
      payload: _tap('t1').payload,
    );

    final release = Completer<void>();
    final held = bed.harness.store.transaction(() => release.future);
    notifier.tapAction(7);
    await settle(tester);
    bed.harness.scheduler.advance(reminderTapPullWait);
    await settle(tester);
    expect(notifier.shown, isNotEmpty);

    release.complete();
    await _run(tester, bed);
    await held;
    expect(await tester.runAsync(() => _status(bed, 't1')), 'completed');
    expect(notifier.shown, isEmpty);
    await closeApp(tester, bed);
  });

  ReminderTap bundleTap({String userId = 'user-a', int hour = 0}) =>
      ReminderTap(
        id: reminderMissedBundleId,
        payload: MissedBundlePayload(
          userId: userId,
          at: DateTime.utc(2026, 11, 10, hour),
        ).encode(),
      );

  /// 목록 화면의 제목(굵은 큰 글씨). 메뉴의 「오늘」 줄과 가른다.
  Finder todayTitle() => find.byWidgetPredicate(
    (w) =>
        w is Text && w.data == '오늘' && w.style?.fontWeight == FontWeight.w700,
  );

  testWidgets('§5.11.6 묶음 알림을 누르면 오늘 목록을 연다 (켜져 있을 때, 완료·안내 없음)', (
    tester,
  ) async {
    final notifier = _notifier();
    final bed = _bed(notifier);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);
    expect(todayTitle(), findsNothing);

    notifier.press(bundleTap());
    await _run(tester, bed);

    expect(todayTitle(), findsOneWidget);
    expect(find.text(_gone), findsNothing);
    expect(_completions(bed), 0);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 묶음 알림: 앱이 죽은 상태에서 눌러 켜도 오늘 목록, 다음 묶음의 누름도 처리한다', (
    tester,
  ) async {
    final store = MemoryLocalStore();
    final bed = _bed(_notifier()..launch = bundleTap(), store: store);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);
    expect(todayTitle(), findsOneWidget);
    await closeApp(tester, bed);
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, rounds: 8);

    final same = _bed(_notifier()..launch = bundleTap(), store: store);
    await tester.pumpWidget(TodoApp(services: same.services));
    await _run(tester, same);
    expect(todayTitle(), findsNothing); // 같은 누름을 또 받음
    await closeApp(tester, same);
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, rounds: 8);

    final next = _bed(_notifier()..launch = bundleTap(hour: 1), store: store);
    await tester.pumpWidget(TodoApp(services: next.services));
    await _run(tester, next);
    expect(todayTitle(), findsOneWidget);
    await closeApp(tester, next);
  });

  testWidgets('§5.11.6 묶음 알림: 로그인 전에는 안내만 하고 로그인해도 옮기지 않는다', (tester) async {
    final bed = _bed(_notifier()..launch = bundleTap(), signedIn: false);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);
    expect(find.text(_signIn), findsOneWidget);

    await bed.auth.signIn(email: 'a@example.com', password: 'x');
    await _run(tester, bed);
    expect(todayTitle(), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 묶음 알림: 다른 계정의 것은 목록을 옮기지 않는다', (tester) async {
    final notifier = _notifier();
    final bed = _bed(notifier);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await _run(tester, bed);

    notifier.press(bundleTap(userId: 'user-b'));
    await _run(tester, bed);
    expect(todayTitle(), findsNothing);
    await closeApp(tester, bed);
  });
}
