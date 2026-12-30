import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/swipe/swipe_judge.dart';
import 'package:todo_app/features/closed_lists/closed_strings.dart' as cs;

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 키보드·화면 읽기로 목록의 할 일 줄에 닿는 길 (spec-ext §15.5, 사람 결정 2026-12-30).
void main() {
  Future<AppTestBed> open(
    WidgetTester tester, {
    Size size = const Size(500, 900),
    void Function(AppTestBed bed)? seed,
  }) => openDetailApp(
    tester,
    size: size,
    seed: (bed) {
      bed.harness.remote.installSetTaskStatus();
      seed?.call(bed);
    },
  );

  Map<String, Object?> server(AppTestBed bed, String id) =>
      bed.harness.remote.serverTaskById(id)!;

  /// Tab 을 눌러 [matches] 인 곳까지 간다.
  Future<void> tabTo(
    WidgetTester tester,
    bool Function(FocusNode) matches,
  ) async {
    for (var i = 0; i < 40; i++) {
      final focused = FocusManager.instance.primaryFocus;
      if (focused != null && matches(focused)) {
        return;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    fail('Tab 으로 닿지 못했다');
  }

  bool isRow(FocusNode node, String title) =>
      node.debugLabel == 'row' &&
      find
          .descendant(
            of: find.byWidget(node.context!.widget),
            matching: find.text(title),
          )
          .evaluate()
          .isNotEmpty;

  Future<void> tabToRow(WidgetTester tester, String title) =>
      tabTo(tester, (node) => isRow(node, title));

  Future<void> enter(WidgetTester tester, [LogicalKeyboardKey? key]) async {
    await tester.sendKeyEvent(key ?? LogicalKeyboardKey.enter);
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  SemanticsNode openNode(WidgetTester tester, String title) =>
      tester.getSemantics(semantics('$title 열기'));

  List<String> actionsOf(WidgetTester tester, String title) => [
    for (final id
        in openNode(
              tester,
              title,
            ).getSemanticsData().customSemanticsActionIds ??
            const <int>[])
      CustomSemanticsAction.getAction(id)!.label!,
  ];

  Future<void> act(WidgetTester tester, String title, String label) async {
    final node = openNode(tester, title);
    node.owner!.performAction(
      node.id,
      SemanticsAction.customAction,
      CustomSemanticsAction.getIdentifier(CustomSemanticsAction(label: label)),
    );
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  List<SemanticsNode> allNodes(WidgetTester tester) {
    final out = <SemanticsNode>[];
    void visit(SemanticsNode node) {
      out.add(node);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    return out;
  }

  for (final size in [const Size(360, 800), const Size(1300, 900)]) {
    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
    ]) {
      testWidgets(
        '§15.5 폭 ${size.width.toInt()}: 줄이 포커스를 받고 ${key.keyLabel} 로 상세가 열린다',
        (tester) async {
          final bed = await open(tester, size: size);
          await tabToRow(tester, '책 반납');
          expect(detailRoot, findsNothing);
          await enter(tester, key);
          expect(detailRoot, findsOneWidget);
          expect(
            tester.widget<TextField>(detailTitleField).controller!.text,
            '책 반납',
          );
          await closeApp(tester, bed);
        },
      );
    }
  }

  testWidgets('§15.5 줄 안의 접기 단추에서 누른 Enter 는 접기만 한다', (tester) async {
    final bed = await open(
      tester,
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('c1', SyncHarness.inboxId, title: '우유 사기', sortOrder: 4),
        'parent_id': 't1',
      }),
    );
    expect(semantics('우유 사기 열기'), findsOneWidget);
    await tabToRow(tester, '장보기');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(isRow(FocusManager.instance.primaryFocus!, '장보기'), isFalse);
    await enter(tester);
    expect(detailRoot, findsNothing);
    expect(semantics('우유 사기 열기'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 접근성 동작 「완료」·「삭제」·「이동」이 있고 노트에는 「완료」가 없다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await open(tester);
    expect(actionsOf(tester, '장보기'), unorderedEquals(['완료', '삭제', '이동']));
    expect(actionsOf(tester, '메모'), unorderedEquals(['삭제', '이동']));
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.11.6 접근성 「완료」는 밀기와 같이 저장하고 ↶ 로 되돌린다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await open(tester);
    await act(tester, '장보기', '완료');
    expect(server(bed, 't1')['status'], 'completed');
    await tester.pump(swipeRedrawDelay);
    await settle(tester);
    await tester.tap(semantics('되돌리기'));
    await settle(tester, rounds: 12);
    await tester.pump(swipeRedrawDelay);
    expect(server(bed, 't1')['status'], 'open');
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.11.6 반복 할 일의 접근성 「완료」는 안내만 한다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await open(
      tester,
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('r1', SyncHarness.inboxId, title: '운동', sortOrder: 4),
        'start_local': '2026-11-10T00:00:00',
        'due_local': '2026-11-11T00:00:00',
        'is_all_day': true,
        'repeat_rule': 'RRULE:FREQ=DAILY',
      }),
    );
    await act(tester, '운동', '완료');
    expect(find.text('반복 할 일은 아직 완료할 수 없습니다.'), findsOneWidget);
    expect(find.text('운동').hitTestable(), findsOneWidget);
    expect(server(bed, 'r1')['status'], 'open');
    await tester.pump(const Duration(seconds: 3));
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.11.7 접근성 「삭제」는 삭제 대기이고 ↶ 로 돌아온다, 유지 시간이 지나면 휴지통', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await open(tester);
    await act(tester, '장보기', '삭제');
    expect(semantics('장보기 열기'), findsNothing);
    expect(bed.harness.remote.trashCalls, 0);
    await tester.tap(semantics('되돌리기'));
    await settle(tester, rounds: 12);
    expect(semantics('장보기 열기'), findsOneWidget);
    await act(tester, '장보기', '삭제');
    await advanceApp(tester, bed, undoNoticeDuration);
    await settle(tester, rounds: 12);
    expect(server(bed, 't1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.11.6 접근성 「이동」은 이동 창을 열고 고른 목록으로 옮긴다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await open(
      tester,
      seed: (bed) => bed.harness.remote.addList(listRow('work', '업무')),
    );
    await act(tester, '장보기', '이동');
    expect(server(bed, 't1')['list_id'], SyncHarness.inboxId);
    await tester.tap(find.text('업무').last);
    await settle(tester, rounds: 12);
    expect(server(bed, 't1')['list_id'], 'work');
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final size in [const Size(360, 800), const Size(1300, 900)]) {
    testWidgets(
      '§5.11.6 폭 ${size.width.toInt()}: 화면 읽기의 스크롤을 어느 노드에 보내도 완료·삭제가 일어나지 않는다',
      (tester) async {
        final handle = tester.ensureSemantics();
        final bed = await open(tester, size: size);
        await tabToRow(tester, '장보기');
        final versions = [
          for (final id in const ['t1', 't2', 't3']) server(bed, id)['version'],
        ];
        for (final action in const [
          SemanticsAction.scrollLeft,
          SemanticsAction.scrollRight,
          SemanticsAction.scrollUp,
          SemanticsAction.scrollDown,
        ]) {
          for (final node in allNodes(tester)) {
            if (action == SemanticsAction.scrollLeft ||
                action == SemanticsAction.scrollRight) {
              expect(
                node.getSemanticsData().hasAction(action),
                isFalse,
                reason: '${action.name} "${node.label}"',
              );
            }
            if (node.attached) {
              node.owner!.performAction(node.id, action);
            }
          }
          await settle(tester, rounds: 12);
          await tester.pump(const Duration(milliseconds: 500));
        }
        await advanceApp(tester, bed, undoNoticeDuration);
        expect([
          for (final id in const ['t1', 't2', 't3']) server(bed, id)['version'],
        ], versions);
        expect(bed.harness.remote.trashCalls, 0);
        expect(find.byType(Dialog), findsNothing);
        expect(semantics('되돌리기'), findsNothing);
        await closeApp(tester, bed);
        handle.dispose();
      },
    );
  }

  testWidgets('§4.10 선택 모드의 Enter 는 그 줄의 누름과 같다', (tester) async {
    final bed = await open(tester);
    await tester.longPress(semantics('장보기 열기'));
    await settle(tester, rounds: 12);
    expect(find.text(cs.selectedCountTitle(1)), findsOneWidget);
    await tabToRow(tester, '책 반납');
    await enter(tester);
    expect(find.text(cs.selectedCountTitle(2)), findsOneWidget);
    await enter(tester);
    expect(find.text(cs.selectedCountTitle(1)), findsOneWidget);
    expect(detailRoot, findsNothing);
    await closeApp(tester, bed);
  });
}
