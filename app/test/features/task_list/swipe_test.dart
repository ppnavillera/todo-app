import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/swipe/swipe_judge.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/swipe_steps.dart';
import '../../support/sync_harness.dart';

/// 목록 줄의 밀기와 마우스 올림 단추 (6A A1~A5, A89~A91, spec F8 2·§5.11.6·§5.11.7).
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

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(semantics(label));
    await settle(tester, rounds: 12);
  }

  Finder undoButton() => find.bySemanticsLabel('되돌리기');

  const rightPills = ['바로 완료', '상단 고정'];
  const leftPills = ['이동', '바로 삭제', '날짜'];

  testWidgets('§5.11.6 A1 짧게 밀면 단추가 남고, 누르기 전에는 아무것도 바뀌지 않는다', (tester) async {
    final bed = await open(tester);
    final version = server(bed, 't1')['version'];
    expect(semantics('장보기 삭제'), findsNothing); // 1T 임시 단추는 없다
    await swipeRow(tester, '장보기', 190);
    for (final name in rightPills) {
      expect(semantics('장보기 $name'), findsOneWidget, reason: name);
    }
    await swipeRow(tester, '장보기', -190); // 닫힘
    await swipeRow(tester, '장보기', -190);
    for (final name in leftPills) {
      expect(semantics('장보기 $name'), findsOneWidget, reason: name);
    }
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(server(bed, 't1')['version'], version);
    expect(bed.harness.remote.trashCalls, 0);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A2 밀기 「완료」: 줄이 420ms 숨고 ↶ 로 되돌린다', (tester) async {
    final bed = await open(tester);
    await swipeRow(tester, '장보기', 190);
    await tester.tap(semantics('장보기 바로 완료'));
    await tester.pump();
    expect(find.text('장보기').hitTestable(), findsNothing); // 숨김
    await settle(tester, rounds: 12);
    expect(server(bed, 't1')['status'], 'completed');
    expect(undoButton(), findsOneWidget);
    await tester.pump(swipeRedrawDelay);
    await settle(tester);
    await press(tester, '되돌리기');
    await tester.pump(swipeRedrawDelay);
    await settle(tester, rounds: 12);
    expect(server(bed, 't1')['status'], 'open');
    expect(semantics('장보기 열기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A91 오른쪽 끝까지 밀면 단추를 누르지 않아도 완료되고 ↶ 가 뜬다', (tester) async {
    final bed = await open(tester);
    await swipeRow(tester, '장보기', 420);
    await settle(tester, rounds: 12);
    expect(server(bed, 't1')['status'], 'completed');
    expect(undoButton(), findsOneWidget);
    await tester.pump(swipeRedrawDelay);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A89·A90 왼쪽 끝까지 밀면 「날짜」만 뜨고 삭제는 생기지 않는다', (tester) async {
    final bed = await open(tester);
    final version = server(bed, 't1')['version'];
    await swipeRow(tester, '장보기', -450);
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Dialog), findsOneWidget);
    await tester.tapAt(const Offset(5, 5)); // 닫기
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Dialog), findsNothing);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(undoButton(), findsNothing);
    expect(server(bed, 't1')['version'], version);
    expect(bed.harness.remote.trashCalls, 0);
    expect(semantics('장보기 열기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A90 빠르게 튕겨도 삭제 대기가 생기지 않는다', (tester) async {
    final bed = await open(tester);
    await tester.fling(semantics('장보기 열기'), const Offset(-200, 0), 3000);
    await settle(tester, rounds: 12);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(bed.harness.remote.trashCalls, 0);
    expect(undoButton(), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 ITEM-204 밀기 「삭제」는 진동하고 대기에 넣으며 ↶ 로 되돌린다', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final bed = await open(tester);
    await swipeDelete(tester, '장보기');
    expect(calls.map((c) => c.method), contains('HapticFeedback.vibrate'));
    expect(semantics('장보기 열기'), findsNothing);
    expect(server(bed, 't1')['deleted_at'], isNull);
    await press(tester, '되돌리기');
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(server(bed, 't1')['deleted_at'], isNull);
    expect(semantics('장보기 열기'), findsOneWidget);
    await swipeDelete(tester, '장보기');
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(server(bed, 't1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A3 「상단 고정」은 pinned_at 을 정하고 「상단 고정됨」을 알린다', (tester) async {
    final bed = await open(tester);
    await swipeRow(tester, '장보기', 190);
    await press(tester, '장보기 상단 고정');
    expect(server(bed, 't1')['pinned_at'], isNotNull);
    expect(semantics('상단 고정됨'), findsOneWidget);
    await swipeRow(tester, '장보기', 190);
    await press(tester, '장보기 상단 고정 해제');
    expect(server(bed, 't1')['pinned_at'], isNull);
    await tester.pump(const Duration(seconds: 4));
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A3 「이동」은 목록을 고르는 창을 열고 고른 목록으로 옮긴다', (tester) async {
    final bed = await open(
      tester,
      seed: (bed) => bed.harness.remote.addList(listRow('work', '업무')),
    );
    await swipeRow(tester, '장보기', -190);
    await press(tester, '장보기 이동');
    await tester.pump(const Duration(milliseconds: 500));
    expect(server(bed, 't1')['list_id'], SyncHarness.inboxId);
    await tester.tap(find.text('업무').last);
    await settle(tester, rounds: 12);
    expect(server(bed, 't1')['list_id'], 'work');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 V5 반복 할 일은 밀기로도 완료하지 않고 안내만 한다', (tester) async {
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
    for (final act in [
      () async {
        await swipeRow(tester, '운동', 190);
        await tester.tap(semantics('운동 바로 완료'));
      },
      () async => swipeRow(tester, '운동', 420),
    ]) {
      await act();
      await tester.pump();
      expect(find.text('운동').hitTestable(), findsOneWidget, reason: '숨기지 않는다');
      await settle(tester, rounds: 12);
      expect(find.text('반복 할 일은 아직 완료할 수 없습니다.'), findsOneWidget);
      expect(server(bed, 'r1')['status'], 'open');
      expect(undoButton(), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    }
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 노트에는 「완료」가 없고 끝까지 밀어도 바뀌지 않는다', (tester) async {
    final bed = await open(tester);
    final version = server(bed, 't3')['version'];
    await swipeRow(tester, '메모', 420);
    await settle(tester, rounds: 12);
    expect(semantics('메모 바로 완료'), findsNothing);
    expect(semantics('메모 상단 고정'), findsOneWidget);
    expect(server(bed, 't3')['version'], version);
    expect(undoButton(), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 세로 끌기와 화면 왼쪽 가장자리의 끌기는 단추를 열지 않는다', (tester) async {
    final bed = await open(tester);
    await tester.drag(semantics('장보기 열기'), const Offset(-30, -200));
    await settle(tester);
    expect(semantics('장보기 바로 삭제'), findsNothing);
    final y = tester.getCenter(semantics('장보기 열기')).dy;
    await tester.dragFrom(Offset(swipeDrawerEdgeWidth - 8, y), const Offset(300, 0));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(semantics('장보기 바로 완료'), findsNothing);
    expect(server(bed, 't1')['status'], 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§4.10 길게 눌러 끄는 중의 가로 움직임은 밀기가 아니다', (tester) async {
    final bed = await open(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(semantics('장보기 열기')),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(400, 0));
    await tester.pump();
    await gesture.up();
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(seconds: 1));
    expect(semantics('장보기 바로 완료'), findsNothing);
    expect(server(bed, 't1')['status'], 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 단추를 연 줄이 빠져도 다른 할 일의 단추가 열려 있지 않다', (tester) async {
    final bed = await open(tester);
    await swipeRow(tester, '장보기', -190);
    bed.harness.clock.advance(const Duration(seconds: 1));
    server(bed, 't1')
      ..['deleted_at'] = bed.harness.remote.nowText
      ..['version'] = (server(bed, 't1')['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester, rounds: 12);
    expect(semantics('장보기 열기'), findsNothing);
    for (final name in leftPills) {
      expect(semantics('책 반납 $name'), findsNothing, reason: name);
    }
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 열어 둔 단추는 밖을 누르면 닫히고, 한 번에 한 줄만 열린다', (tester) async {
    final bed = await open(tester);
    await swipeRow(tester, '책 반납', -190);
    await swipeRow(tester, '장보기', -190);
    expect(semantics('책 반납 바로 삭제'), findsNothing);
    expect(semantics('장보기 바로 삭제'), findsOneWidget);
    await tester.tapAt(const Offset(250, 700));
    await settle(tester);
    expect(semantics('장보기 바로 삭제'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 끝까지 미는 중에 그 줄이 빠지면 그 자리에 온 할 일에는 아무것도 하지 않는다', (tester) async {
    final bed = await open(tester);
    final version = server(bed, 't2')['version'];
    final gesture = await tester.startGesture(
      tester.getCenter(semantics('장보기 열기')),
    );
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(380, 0));
    bed.harness.clock.advance(const Duration(seconds: 1));
    server(bed, 't1')
      ..['deleted_at'] = bed.harness.remote.nowText
      ..['version'] = (server(bed, 't1')['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester, rounds: 12);
    await gesture.up();
    await settle(tester, rounds: 12);
    expect(server(bed, 't2')['status'], 'open');
    expect(server(bed, 't2')['version'], version);
    expect(undoButton(), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 두 줄을 잇달아 밀어 완료해도 둘 다 완료되고 ↶ 는 최근 것만', (tester) async {
    final bed = await open(tester);
    await swipeRow(tester, '장보기', 420);
    await settle(tester, rounds: 2);
    await tester.pump(const Duration(milliseconds: 100));
    await swipeRow(tester, '책 반납', 420);
    await settle(tester, rounds: 2);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('장보기').hitTestable(), findsNothing);
    expect(find.text('책 반납').hitTestable(), findsNothing);
    await settle(tester, rounds: 12);
    await tester.pump(swipeRedrawDelay);
    await press(tester, '되돌리기');
    expect(server(bed, 't1')['status'], 'completed');
    expect(server(bed, 't2')['status'], 'open');
    await tester.pump(swipeRedrawDelay);
    await closeApp(tester, bed);
  });

  testWidgets('§4.4 A5 마우스를 올리면 다섯 단추가 줄을 밀지 않고 겹치며 「포기」는 없다', (tester) async {
    final bed = await open(tester, size: const Size(900, 900));
    final before = tester.getRect(semantics('장보기 열기'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(semantics('장보기 완료')));
    await tester.pump();
    for (final name in [...rightPills, ...leftPills]) {
      expect(semantics('장보기 $name'), findsOneWidget, reason: name);
    }
    expect(semantics('장보기 포기'), findsNothing);
    expect(tester.getRect(semantics('장보기 열기')), before);
    await press(tester, '장보기 바로 삭제');
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(server(bed, 't1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  for (final size in [const Size(360, 800), const Size(1300, 900)]) {
    testWidgets('§5.11.6 폭 ${size.width.toInt()}: 줄에 좌우 스크롤 접근성 동작이 없다', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await open(tester, size: size);
      expect(semantics('장보기 열기'), findsOneWidget);
      final found = <String>[];
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        for (final action in [
          SemanticsAction.scrollLeft,
          SemanticsAction.scrollRight,
        ]) {
          if (data.hasAction(action)) {
            found.add('${action.name} "${data.label}"');
          }
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(
        tester.binding.renderViews.first.owner!.semanticsOwner!
            .rootSemanticsNode!,
      );
      expect(found, isEmpty);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.trackpad]) {
    testWidgets('§15.5 A1 ${kind.name} 로 끌면 밀리지 않는다', (tester) async {
      final bed = await open(tester);
      final version = server(bed, 't1')['version'];
      for (final dx in [190.0, -190.0, 420.0, -450.0]) {
        final from = tester.getCenter(semantics('장보기 열기'));
        final gesture = await tester.createGesture(kind: kind);
        if (kind == PointerDeviceKind.trackpad) {
          await gesture.panZoomStart(from);
          for (var i = 1; i <= 10; i++) {
            await gesture.panZoomUpdate(from, pan: Offset(dx * i / 10, 0));
          }
          await gesture.panZoomEnd();
        } else {
          await gesture.addPointer(location: from);
          await gesture.down(from);
          for (var i = 0; i < 10; i++) {
            await gesture.moveBy(Offset(dx / 10, 0));
          }
          await gesture.up();
          await gesture.removePointer();
        }
        await settle(tester, rounds: 12);
        await tester.pump(const Duration(milliseconds: 500));
        expect(semantics('장보기 바로 완료'), findsNothing, reason: '$dx');
        expect(semantics('장보기 바로 삭제'), findsNothing, reason: '$dx');
        expect(find.byType(Dialog), findsNothing, reason: '$dx');
      }
      expect(server(bed, 't1')['version'], version);
      expect(undoButton(), findsNothing);
      await closeApp(tester, bed);
    });
  }

  testWidgets('§5.2 상세 패널에서 제목을 치던 줄을 밀어 지워도 친 글이 휴지통의 행에 있다', (tester) async {
    final bed = await open(tester, size: const Size(1300, 900));
    await openRow(tester, '장보기');
    await tester.enterText(detailTitleField, '장보기 친 글');
    await tester.pump();
    await swipeDelete(tester, '장보기');
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(server(bed, 't1')['title'], '장보기 친 글');
    expect(server(bed, 't1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });
}
