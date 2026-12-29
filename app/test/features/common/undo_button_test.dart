import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/undo/undo_queue.dart';
import 'package:todo_app/features/common/undo_button.dart';

/// 대기열을 붙인 화면: 연결하는 쪽이 하는 것처럼 바뀔 때마다 다시 그린다.
class _Fake {
  _Fake() {
    clock = FakeClock(DateTime.utc(2026, 12, 25, 9));
    scheduler = FakeScheduler(clock);
    queue = UndoQueue(
      clock: clock,
      scheduler: scheduler,
      confirm: confirmed.add,
      onConfirmError: (_, _, _) {},
      onChanged: () => changes.value++,
    );
  }

  late final FakeClock clock;
  late final FakeScheduler scheduler;
  late final UndoQueue queue;
  final changes = ValueNotifier(0);
  final confirmed = <PendingDelete>[];
  final undone = <UndoAction>[];
  int fabTaps = 0;

  Widget app() => MaterialApp(
    home: Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => fabTaps++,
        child: const Icon(Icons.add),
      ),
      body: ValueListenableBuilder(
        valueListenable: changes,
        builder: (context, _, _) => Stack(
          children: [
            UndoButtonLayer(
              onUndo: queue.undoTarget == null
                  ? null
                  : () => undone.add(queue.undo()!),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('§5.11.6 완료하면 왼쪽 아래 「되돌리기」 하나가 뜨고 안내 글은 없으며, 시간이 지나면 사라진다', (
    tester,
  ) async {
    final fake = _Fake();
    await tester.pumpWidget(fake.app());
    expect(find.bySemanticsLabel('되돌리기'), findsNothing);

    fake.queue.applied(
      AppliedChange(kind: AppliedKind.complete, rowIds: ['a']),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('되돌리기'), findsOneWidget);
    expect(find.byType(Text), findsNothing);
    final button = tester.getRect(find.byType(UndoButton));
    expect(button.left, 16);
    expect(button.size, const Size.square(undoButtonSize));
    // 「+」 단추와 같은 높이 (`6-03`).
    expect(
      button.center.dy,
      tester.getCenter(find.byType(FloatingActionButton)).dy,
    );

    fake.scheduler.advance(undoNoticeDuration);
    await tester.pump();
    expect(find.bySemanticsLabel('되돌리기'), findsNothing);
  });

  testWidgets('§5.11.7 삭제 대기 중 ↶ 를 누르면 확정하지 않고 단추가 사라진다', (tester) async {
    final fake = _Fake();
    await tester.pumpWidget(fake.app());
    fake.queue.delete(PendingDelete(rowIds: ['a']));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('되돌리기'));
    await tester.pump();

    expect(fake.undone.single, isA<PendingDelete>());
    expect(find.bySemanticsLabel('되돌리기'), findsNothing);
    fake.scheduler.advance(undoNoticeDuration);
    expect(fake.confirmed, isEmpty);
  });

  testWidgets('§5.11.6 ↶ 겹침은 「+」 단추의 눌림을 막지 않는다', (tester) async {
    final fake = _Fake();
    await tester.pumpWidget(fake.app());
    fake.queue.delete(PendingDelete(rowIds: ['a']));
    await tester.pump();

    await tester.tap(find.byType(FloatingActionButton));
    expect(fake.fabTaps, 1);
    fake.queue.dispose();
  });
}
