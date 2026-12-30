/// 알림 「완료」·누름과 ↶·삭제 대기 — 6A·5C 병합 (§5.11.6, §5.11.7, 6A D1·D2).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/platform/notifications/reminder_notifier.dart';

import '../support/app_harness.dart';
import '../support/fake_notifier.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

const String _gone = '지워진 할 일입니다.';

SyncHarness _harness() {
  final harness = SyncHarness.create(userId: 'user-a');
  harness.remote.installSetTaskStatus();
  harness.remote.addList(
    serverList(
      id: SyncHarness.inboxId,
      changedAt: '2026-11-10T08:00:00.000000+00:00',
    ),
  );
  for (final (id, parent) in [('t1', null), ('c1', 't1')]) {
    harness.remote.addTask({
      ...serverTask(
        id: id,
        changedAt: '2026-11-10T09:00:01.000000+00:00',
        title: id == 't1' ? '알림 할 일' : '하위',
      ),
      'parent_id': parent,
    });
  }
  return harness;
}

ReminderTap _tap({bool done = true}) => ReminderTap(
  id: 7,
  done: done,
  payload: ReminderPayload(
    userId: 'user-a',
    taskId: 't1',
    occurrenceStart: DateTime.utc(2026, 11, 10, 9),
    at: DateTime.utc(2026, 11, 10, 0),
    exact: true,
    actions: true,
  ).encode(),
);

/// 떠 있는 「완료」 알림 하나가 있는 앱. 화면이 가라앉게만 하고 ↶ 유지 시간은 넘기지 않는다.
Future<(AppTestBed, FakeNotifier)> _open(WidgetTester tester) async {
  final notifier = FakeNotifier(now: () => DateTime.utc(2026, 11, 10, 0, 1))
    ..actionCancelsNotification = false;
  notifier.shown[(7, null)] = const FakeNotification(id: 7, title: 't');
  final bed = AppTestBed(
    signedInUserId: 'user-a',
    reminderNotifier: notifier,
    harness: _harness(),
  );
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester, rounds: 12);
  return (bed, notifier);
}

Future<void> _press(
  WidgetTester tester,
  FakeNotifier notifier, {
  bool done = true,
}) async {
  notifier.press(_tap(done: done));
  await settle(tester, rounds: 12);
}

Future<String> _status(WidgetTester tester, AppTestBed bed, String id) async =>
    (await tester.runAsync(
      () async => '${(await bed.harness.store.getRow('tasks', id))?['status']}',
    ))!;

Future<void> _delete(WidgetTester tester, AppTestBed bed, String id) async {
  await tester.runAsync(() => bed.session!.actions.delete([id]));
  await settle(tester);
}

void main() {
  testWidgets('§5.11.6 알림 「완료」 뒤에 ↶ 가 뜨고 누르면 미완료로 돌아온다', (tester) async {
    final (bed, notifier) = await _open(tester);
    await _press(tester, notifier);
    expect(await _status(tester, bed, 't1'), 'completed');
    expect(notifier.shown, isEmpty);
    await tester.tap(semantics('되돌리기'));
    await settle(tester, rounds: 12);
    expect(await _status(tester, bed, 't1'), 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 삭제 대기 중인 할 일의 알림 「완료」는 아무것도 바꾸지 않고 알림을 남긴다', (
    tester,
  ) async {
    final (bed, notifier) = await _open(tester);
    await _delete(tester, bed, 't1');
    await _press(tester, notifier);
    expect(await _status(tester, bed, 't1'), 'open');
    expect(bed.harness.remote.rpcCalls, isEmpty);
    expect(notifier.shown, isNotEmpty);
    // ↶ 는 삭제를 되돌린다. 남은 알림의 「완료」를 다시 누를 수 있다.
    await tester.tap(semantics('되돌리기'));
    await settle(tester, rounds: 12);
    await _press(tester, notifier);
    expect(await _status(tester, bed, 't1'), 'completed');
    expect(notifier.shown, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 삭제가 확정된 뒤에 남은 알림의 「완료」는 지워진 할 일로 안내한다', (tester) async {
    final (bed, notifier) = await _open(tester);
    await _delete(tester, bed, 't1');
    await _press(tester, notifier);
    bed.harness.scheduler.advance(const Duration(seconds: 4));
    await settle(tester, rounds: 12);
    await _press(tester, notifier);
    expect(find.text(_gone), findsOneWidget);
    expect(notifier.shown, isEmpty);
    expect(
      bed.harness.remote.serverTaskById('t1')!['status'],
      isNot('completed'),
    );
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 §5.5 삭제 대기 하위를 가진 부모의 알림 「완료」는 그 하위를 닫지 않는다', (
    tester,
  ) async {
    final (bed, notifier) = await _open(tester);
    await _delete(tester, bed, 'c1');
    await _press(tester, notifier);
    expect(await _status(tester, bed, 't1'), 'completed');
    expect(await _status(tester, bed, 'c1'), 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 삭제 대기 중인 할 일의 알림을 눌러도 상세를 열지 않는다', (tester) async {
    final (bed, notifier) = await _open(tester);
    await _delete(tester, bed, 't1');
    await _press(tester, notifier, done: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(semantics('할 일 상세'), findsNothing);
    expect(find.text(_gone), findsNothing);
    await closeApp(tester, bed);
  });
}
