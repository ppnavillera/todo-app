import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/swipe/swipe_judge.dart';
import 'package:todo_app/features/common/swipe_row.dart';

class _Fake {
  final log = <String>[];
  final group = SwipeRowGroup();

  /// 「날짜」 팝업이 떠 있는 것처럼 끝내지 않는 Future.
  Completer<void>? date;
  int opened = 0;
  int selections = 0;
}

Future<_Fake> _pump(
  WidgetTester tester, {
  bool pinned = false,
  double width = 393,
  List<String> titles = const ['장보기'],
}) async {
  tester.view.physicalSize = Size(width, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _Fake();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              for (final title in titles)
                SwipeRow(
                  key: ValueKey(title),
                  taskId: title,
                  title: title,
                  pinned: pinned,
                  group: fake.group,
                  onVibrate: () => fake.log.add('vibrate'),
                  onEnterSelection: () => fake.selections++,
                  onAction: (button) {
                    fake.log.add('${button.name}:$title');
                    return button == SwipeButton.date
                        ? fake.date?.future
                        : null;
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => fake.opened++,
                    child: SizedBox(height: 44, child: Text(title)),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  return fake;
}

/// 천천히 끈다 (튕김이 아니게). [dx] 는 손가락이 간 거리.
Future<void> _drag(
  WidgetTester tester,
  double dx, {
  String title = '장보기',
}) async {
  await tester.timedDrag(
    find.text(title),
    Offset(dx, 0),
    const Duration(seconds: 1),
  );
  await tester.pumpAndSettle();
}

Finder _named(String label) => find.bySemanticsLabel(label);

void main() {
  testWidgets('§5.11.6 짧게 오른쪽으로 밀면 「완료」·「상단 고정」이 남고 누르기 전에는 아무것도 하지 않는다', (
    tester,
  ) async {
    final fake = await _pump(tester);
    expect(_named('장보기 바로 완료'), findsNothing);
    await _drag(tester, 140);

    expect(_named('장보기 바로 완료'), findsOneWidget);
    expect(_named('장보기 상단 고정'), findsOneWidget);
    expect(_named('장보기 이동'), findsNothing);
    expect(find.text('완료'), findsOneWidget);
    expect(find.text('상단 고정'), findsOneWidget);
    expect(fake.log, isEmpty);
    // 단추 묶음 폭 177dp (`6-01b`).
    expect(tester.getTopLeft(find.text('장보기')).dx, 16 + 177);
  });

  testWidgets('§5.11.6 짧게 왼쪽으로 밀면 「이동」·「삭제」·「날짜」가 남고 누르면 실행한다', (tester) async {
    final fake = await _pump(tester);
    await _drag(tester, -160);

    expect(_named('장보기 이동'), findsOneWidget);
    expect(_named('장보기 바로 삭제'), findsOneWidget);
    expect(_named('장보기 날짜'), findsOneWidget);
    expect(_named('장보기 바로 완료'), findsNothing);
    expect(find.textContaining('포기'), findsNothing);
    expect(fake.log, isEmpty);

    await tester.tap(_named('장보기 이동'));
    await tester.pumpAndSettle();
    expect(fake.log, ['move:장보기']);
    expect(_named('장보기 이동'), findsNothing);
  });

  testWidgets('§5.11.7 ITEM-204 밀기 「삭제」는 진동을 삭제보다 먼저 부른다', (tester) async {
    final fake = await _pump(tester);
    await _drag(tester, -160);
    await tester.tap(_named('장보기 바로 삭제'));
    await tester.pumpAndSettle();
    expect(fake.log, ['vibrate', 'delete:장보기']);
  });

  testWidgets('§5.11.6 고정된 할 일은 「상단 고정 해제」', (tester) async {
    final fake = await _pump(tester, pinned: true);
    await _drag(tester, 140);
    await tester.tap(_named('장보기 상단 고정 해제'));
    expect(fake.log, ['pin:장보기']);
  });

  testWidgets('§5.11.6 F8 2 「완료」를 누르면 바로 처리하고 420ms 동안 줄을 숨긴다', (tester) async {
    final fake = await _pump(tester);
    await _drag(tester, 140);
    await tester.tap(_named('장보기 바로 완료'));
    await tester.pump();

    expect(fake.log, ['complete:장보기']);
    expect(find.text('장보기').hitTestable(), findsNothing);
    await tester.pump(const Duration(milliseconds: 419));
    expect(find.text('장보기').hitTestable(), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('장보기').hitTestable(), findsOneWidget);
  });

  testWidgets('§5.11.6 F8 2 왼쪽 끝까지 밀면 「날짜」가 바로 실행되고, 닫힐 때까지 줄을 덮었다가 돌아온다', (
    tester,
  ) async {
    final fake = await _pump(tester);
    fake.date = Completer<void>();
    await tester.timedDrag(
      find.text('장보기'),
      const Offset(-320, 0),
      const Duration(seconds: 1),
    );
    await tester.pump();

    expect(fake.log, ['date:장보기']);
    final pill = find.byKey(const ValueKey('swipe-pill:date'));
    expect(tester.getSize(pill).width, 393 - 32 - 16); // `61`
    expect(find.text('날짜'), findsNothing); // 그림만
    expect(find.text('장보기').hitTestable(), findsNothing);

    fake.date!.complete();
    await tester.pumpAndSettle();
    expect(pill, findsNothing);
    expect(tester.getTopLeft(find.text('장보기')).dx, 16);
  });

  testWidgets('§5.11.7 A90 왼쪽으로 끝까지·빠르게 튕겨도 「삭제」는 실행하지 않는다', (tester) async {
    final fake = await _pump(tester);
    await _drag(tester, -360);
    await tester.fling(find.text('장보기'), const Offset(-360, 0), 4000);
    await tester.pumpAndSettle();
    await tester.fling(find.text('장보기'), const Offset(-120, 0), 4000);
    await tester.pumpAndSettle();
    expect(fake.log.where((l) => l.startsWith('delete')), isEmpty);
    expect(fake.log, isNot(contains('vibrate')));
  });

  testWidgets('§5.11.6 F8 2 오른쪽 끝까지 밀면 단추를 누르지 않아도 완료한다 [추정]', (tester) async {
    final fake = await _pump(tester);
    await tester.timedDrag(
      find.text('장보기'),
      const Offset(320, 0),
      const Duration(seconds: 1),
    );
    await tester.pump();
    expect(fake.log, ['complete:장보기']);
    await tester.pump(const Duration(milliseconds: 420));
  });

  testWidgets('§5.11.6 끝까지 미는 중에는 실행될 알약 하나가 넓어진다 (`6-01`)', (tester) async {
    await _pump(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('장보기')),
    );
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(20, 0));
    }
    await tester.pump();
    expect(_named('장보기 바로 완료'), findsOneWidget);
    expect(_named('장보기 상단 고정'), findsNothing);
    // 되돌아오면 다시 둘.
    await gesture.moveBy(const Offset(-160, 0));
    await tester.pump();
    expect(_named('장보기 상단 고정'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('§5.11.6 A4 화면 왼쪽 가장자리에서 시작한 끌기는 단추를 열지 않는다', (tester) async {
    await _pump(tester);
    final y = tester.getCenter(find.text('장보기')).dy;
    await tester.timedDragFrom(
      Offset(26, y),
      const Offset(160, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(_named('장보기 바로 완료'), findsOneWidget);
    // 가장자리(24dp) 안에서 시작하면 열리지 않는다.
    await tester.tap(find.text('장보기'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      Offset(23, y),
      const Offset(160, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(_named('장보기 바로 완료'), findsNothing);
  });

  testWidgets('§5.11.6 열린 줄을 누르면 닫기만 하고, 다른 줄을 밀면 앞 줄이 닫힌다', (tester) async {
    final fake = await _pump(tester, titles: ['장보기', '청소']);
    await _drag(tester, 140);
    await _drag(tester, -160, title: '청소');
    expect(_named('장보기 바로 완료'), findsNothing);
    expect(_named('청소 이동'), findsOneWidget);

    // 왼쪽으로 열린 줄의 남은 부분을 누른다.
    await tester.tapAt(Offset(60, tester.getCenter(find.text('청소')).dy));
    await tester.pumpAndSettle();
    expect(_named('청소 이동'), findsNothing);
    expect(fake.opened, 0);
  });

  testWidgets('§5.11.6 ITEM-187 마우스를 올리면 다섯 단추가 보이고 「포기」는 없다', (tester) async {
    final fake = await _pump(tester, width: 900);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('장보기')));
    await tester.pumpAndSettle();

    for (final name in ['바로 완료', '상단 고정', '이동', '바로 삭제', '날짜']) {
      expect(_named('장보기 $name'), findsOneWidget);
    }
    expect(find.bySemanticsLabel(RegExp('포기|계획 취소')), findsNothing);
    await tester.tap(_named('장보기 바로 삭제'));
    expect(fake.log, ['delete:장보기']);

    await mouse.moveTo(const Offset(5, 500));
    await tester.pumpAndSettle();
    expect(_named('장보기 바로 완료'), findsNothing);
  });

  testWidgets('§4.10 ITEM-193 길게 눌렀다 떼면 선택, 누른 채 움직이면 선택이 아니다', (tester) async {
    final fake = await _pump(tester);
    await tester.longPress(find.text('장보기'));
    expect(fake.selections, 1);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('장보기')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(0, 40));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(fake.selections, 1);
  });

  testWidgets('§4.10 ITEM-193 PC 오른쪽 클릭도 선택 모드로', (tester) async {
    final fake = await _pump(tester);
    await tester.tap(find.text('장보기'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(fake.selections, 1);
    expect(fake.opened, 0);
  });

  testWidgets('§5.11.7 6A A1 「삭제」를 잇달아 눌러도 동작이 끝나기 전에는 한 번만 부른다', (
    tester,
  ) async {
    final gate = Completer<void>();
    final log = <SwipeButton>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SwipeRow(
            taskId: '장보기',
            title: '장보기',
            onAction: (button) {
              log.add(button);
              return gate.future;
            },
            child: const SizedBox(height: 44, child: Text('장보기')),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('장보기')));
    await tester.pumpAndSettle();
    await tester.tap(_named('장보기 바로 삭제'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(_named('장보기 바로 삭제'));
    await tester.pump();
    expect(log, [SwipeButton.delete]);
    // 끝나면 다시 받는다.
    gate.complete();
    await tester.pump();
    await tester.tap(_named('장보기 바로 삭제'));
    await tester.pump();
    expect(log, [SwipeButton.delete, SwipeButton.delete]);
  });

  for (final dx in [700.0, -700.0]) {
    testWidgets(
      '§5.11.6 6A A1 앞 동작이 끝나기 전에 ${dx > 0 ? '오른쪽' : '왼쪽'} 끝까지 밀면 아무것도 하지 않고 줄이 닫힌다',
      (tester) async {
        tester.view.physicalSize = const Size(600, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final gate = Completer<void>();
        final log = <SwipeButton>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SwipeRow(
                taskId: '장보기',
                title: '장보기',
                onAction: (button) {
                  log.add(button);
                  return gate.future;
                },
                child: const SizedBox(height: 44, child: Text('장보기')),
              ),
            ),
          ),
        );
        await _drag(tester, -200);
        await tester.tap(_named('장보기 이동'));
        await tester.pumpAndSettle();
        await _drag(tester, dx);
        expect(log, [SwipeButton.move]);
        expect(tester.getTopLeft(find.text('장보기')).dx, 0);
        expect(_named('장보기 바로 완료'), findsNothing);
        expect(_named('장보기 날짜'), findsNothing);
        gate.complete();
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('장보기')).dx, 0);
      },
    );
  }

  group('§5.11.6 6A A1·A9 key 없는 줄의 할 일이 바뀌면 상태를 닫는다', () {
    Widget app(
      List<String> titles,
      List<String> log, {
      Future<void> Function()? date,
      Future<void> Function()? move,
      VoidCallback? onSelect,
      VoidCallback? onVibrate,
      double top = 0,
    }) => MaterialApp(
      home: Scaffold(
        body: ListView(
          padding: EdgeInsets.only(top: top),
          children: [
            for (final t in titles)
              SwipeRow(
                taskId: t,
                title: t,
                onEnterSelection: onSelect,
                onVibrate: onVibrate,
                onAction: (b) {
                  log.add('${b.name}:$t');
                  return switch (b) {
                    SwipeButton.date => date?.call(),
                    SwipeButton.move => move?.call(),
                    _ => null,
                  };
                },
                child: SizedBox(height: 44, child: Text(t)),
              ),
          ],
        ),
      ),
    );

    testWidgets('§5.11.6 열어 둔 「삭제」 단추', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(app(['장보기', '여권'], log));
      await _drag(tester, -200);
      expect(_named('장보기 바로 삭제'), findsOneWidget);
      await tester.pumpWidget(app(['여권'], log));
      await tester.pumpAndSettle();
      expect(_named('여권 바로 삭제'), findsNothing);
      expect(log, isEmpty);
    });

    testWidgets('§5.11.6 「완료」 뒤의 420ms 숨김', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(app(['장보기', '여권'], log));
      await _drag(tester, 140);
      await tester.tap(_named('장보기 바로 완료'));
      await tester.pump();
      await tester.pumpWidget(app(['여권'], log));
      await tester.pump();
      expect(find.text('여권').hitTestable(), findsOneWidget);
      await tester.pump(swipeRedrawDelay);
    });

    testWidgets('§5.11.6 끝까지 밀어 뜬 날짜 알약', (tester) async {
      final log = <String>[];
      final gate = Completer<void>();
      Future<void> date() => gate.future;
      await tester.pumpWidget(app(['장보기', '여권'], log, date: date));
      await _drag(tester, -700);
      expect(_named('장보기 날짜'), findsOneWidget);
      await tester.pumpWidget(app(['여권'], log, date: date));
      await tester.pump();
      expect(_named('여권 날짜'), findsNothing);
      // 새 줄은 앞 줄의 창을 기다리지 않고 밀 수 있다.
      await _drag(tester, -200, title: '여권');
      await tester.tap(_named('여권 바로 삭제'));
      expect(log, ['date:장보기', 'delete:여권']);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('§5.11.7 마우스 「삭제」를 누른 채 줄의 할 일이 바뀌면 떼어도 지우지 않고, 손을 멈춘 뒤 다시 누르면 지운다', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(app(['장보기', '여권'], log));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('장보기')));
      await tester.pumpAndSettle();
      final at = tester.getCenter(_named('장보기 바로 삭제'));
      await mouse.moveTo(at);
      await mouse.down(at);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(app(['여권'], log));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      // 마우스는 그 자리에 있으므로 새 할 일의 단추가 보인다. 곧바로 누른 것은 두 번 누르기의 뒤 누름일 수 있어 받지 않고,
      // 손을 멈춘 뒤에 누른 것은 받는다.
      await mouse.down(at);
      await mouse.up();
      await tester.pump();
      expect(log, isEmpty);
      await tester.pump(swipeHoverRepressGuard);
      await mouse.down(at);
      await mouse.up();
      await tester.pump();
      expect(log, ['delete:여권']);
      await tester.pump(swipeHoverRepressGuard);
    });

    testWidgets('§5.11.6 할 일이 바뀌며 줄이 마우스 밑에서 벗어나면 단추가 남지 않는다', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(app(['장보기'], log));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('장보기')));
      await tester.pumpAndSettle();
      expect(_named('장보기 바로 삭제'), findsOneWidget);
      await tester.pumpWidget(app(['여권'], log, top: 200));
      await tester.pumpAndSettle();
      expect(_named('여권 바로 삭제'), findsNothing);
    });

    for (final held in [
      (name: '길게 누르기로 인정되기 전', first: const Duration(milliseconds: 100)),
      (name: '길게 누르기로 인정된 뒤', first: kLongPressTimeout * 2),
    ]) {
      testWidgets('§4.10 ITEM-193 ${held.name}에 줄의 할 일이 바뀌면 새 할 일을 고르지 않는다', (
        tester,
      ) async {
        final log = <String>[];
        var selections = 0;
        void select() => selections++;
        await tester.pumpWidget(app(['장보기'], log, onSelect: select));
        final finger = await tester.startGesture(
          tester.getCenter(find.text('장보기')),
        );
        await tester.pump(held.first);
        await tester.pumpWidget(app(['여권'], log, onSelect: select));
        await tester.pump(kLongPressTimeout * 2);
        await finger.up();
        await tester.pumpAndSettle();
        expect(selections, 0);
        // 새로 누른 것은 받는다.
        await tester.longPress(find.text('여권'));
        expect(selections, 1);
      });
    }

    testWidgets('§5.11.7 앞 할 일의 동작이 늦게 끝나도 새 할 일의 동작은 끝날 때까지 한 번만 부른다', (
      tester,
    ) async {
      final log = <String>[];
      final gates = [Completer<void>(), Completer<void>()];
      var calls = 0;
      Future<void> move() => gates[calls++].future;
      await tester.pumpWidget(app(['장보기'], log, move: move));
      await _drag(tester, -200);
      await tester.tap(_named('장보기 이동'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(['여권'], log, move: move));
      await _drag(tester, -200, title: '여권');
      await tester.tap(_named('여권 이동'));
      await tester.pumpAndSettle();
      gates[0].complete();
      await tester.pumpAndSettle();
      await _drag(tester, -200, title: '여권');
      await tester.tap(_named('여권 바로 삭제'));
      await tester.pumpAndSettle();
      expect(log, ['move:장보기', 'move:여권']);
      gates[1].complete();
      await tester.pumpAndSettle();
    });

    testWidgets('§5.11.6 앞 할 일의 날짜 창이 늦게 닫혀도 새 할 일의 날짜 알약은 남는다', (
      tester,
    ) async {
      final log = <String>[];
      final gates = [Completer<void>(), Completer<void>()];
      var calls = 0;
      Future<void> date() => gates[calls++].future;
      await tester.pumpWidget(app(['장보기'], log, date: date));
      await _drag(tester, -700);
      await tester.pumpWidget(app(['여권'], log, date: date));
      await tester.pump();
      await _drag(tester, -700, title: '여권');
      expect(_named('여권 날짜'), findsOneWidget);
      gates[0].complete();
      await tester.pumpAndSettle();
      expect(_named('여권 날짜'), findsOneWidget);
      gates[1].complete();
      await tester.pumpAndSettle();
      expect(_named('여권 날짜'), findsNothing);
    });

    testWidgets('§5.11.7 ITEM-204 앞 동작 중에 받지 않는 「삭제」 알약은 진동도 없다', (
      tester,
    ) async {
      final log = <String>[];
      var vibrations = 0;
      final gate = Completer<void>();
      await tester.pumpWidget(
        app(
          ['장보기'],
          log,
          move: () => gate.future,
          onVibrate: () => vibrations++,
        ),
      );
      await _drag(tester, -200);
      await tester.tap(_named('장보기 이동'));
      await tester.pumpAndSettle();
      await _drag(tester, -200);
      await tester.tap(_named('장보기 바로 삭제'));
      await tester.pumpAndSettle();
      expect(vibrations, 0);
      expect(log, ['move:장보기']);
      gate.complete();
      await tester.pumpAndSettle();
    });
  });

  group('§5.11.6 §5.11.7 6A A5 마우스 올림 단추를 잇달아 눌러도 올라온 다음 할 일은 건드리지 않는다', () {
    late List<String> log;

    /// 「삭제」를 누르면 줄이 바로 빠지고 아래 줄이 같은 자리로 올라온다.
    Future<void> pumpList(WidgetTester tester, {bool keyed = true}) async {
      tester.view.physicalSize = const Size(900, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      log = [];
      final titles = ['장보기', '청소', '여권'];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  for (final t in titles)
                    SwipeRow(
                      key: keyed ? ValueKey(t) : null,
                      taskId: t,
                      title: t,
                      onAction: (b) {
                        log.add('${b.name}:$t');
                        setState(() => titles.remove(t));
                      },
                      child: SizedBox(height: 44, child: Text(t)),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Future<TestGesture> hover(WidgetTester tester, String title) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text(title)));
      await tester.pumpAndSettle();
      return mouse;
    }

    /// 마우스를 [at] 에 둔 채 누른다.
    Future<void> click(
      WidgetTester tester,
      TestGesture mouse,
      Offset at,
    ) async {
      await mouse.moveTo(at);
      await tester.pump();
      await mouse.down(at);
      await mouse.up();
      // 시간을 흘리지 않고, 올라온 줄에 단추가 나타날 만큼만 그린다.
      await tester.pump();
      await tester.pump();
    }

    for (final keyed in [true, false]) {
      testWidgets('§5.11.7 「삭제」를 200ms 간격으로 두 번 (key ${keyed ? '있음' : '없음'})', (
        tester,
      ) async {
        await pumpList(tester, keyed: keyed);
        final mouse = await hover(tester, '장보기');
        final at = tester.getCenter(_named('장보기 바로 삭제'));
        await click(tester, mouse, at);
        expect(tester.getCenter(_named('청소 바로 삭제')), at);
        await tester.pump(const Duration(milliseconds: 200));
        await click(tester, mouse, at + const Offset(2, 1));
        expect(log, ['delete:장보기']);
      });
    }

    testWidgets('§5.11.7 빠르게 여러 번 눌러도 손을 멈출 때까지 지우지 않고, 멈춘 뒤에는 지운다', (
      tester,
    ) async {
      await pumpList(tester);
      final mouse = await hover(tester, '장보기');
      final at = tester.getCenter(_named('장보기 바로 삭제'));
      await click(tester, mouse, at);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        await click(tester, mouse, at);
      }
      expect(log, ['delete:장보기']);
      await tester.pump(swipeHoverRepressGuard);
      await click(tester, mouse, at);
      expect(log, ['delete:장보기', 'delete:청소']);
      await tester.pump(swipeHoverRepressGuard);
    });

    testWidgets('§5.11.7 첫 누름의 누르기와 떼기 사이에 줄이 바뀌어도 두 번째 누름이 새 할 일을 지우지 않는다', (
      tester,
    ) async {
      await pumpList(tester);
      final mouse = await hover(tester, '장보기');
      final at = tester.getCenter(_named('장보기 바로 삭제'));
      await mouse.moveTo(at);
      await mouse.down(at);
      await tester.pump(const Duration(milliseconds: 50));
      // 동기화 등으로 「장보기」가 빠지고 「청소」가 올라온다.
      tester.widget<SwipeRow>(find.byType(SwipeRow).first).onAction(
        SwipeButton.pin,
      );
      log.clear();
      await tester.pump();
      await mouse.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await click(tester, mouse, at);
      expect(log, isEmpty);
      // 손을 멈춘 뒤에는 받는다.
      await tester.pump(swipeHoverRepressGuard);
      await click(tester, mouse, at);
      expect(log, ['delete:청소']);
      await tester.pump(swipeHoverRepressGuard);
    });

    testWidgets('§5.11.6 마우스를 옮겨 다른 줄의 「삭제」를 누르면 곧바로 지운다', (tester) async {
      await pumpList(tester);
      final mouse = await hover(tester, '장보기');
      await click(tester, mouse, tester.getCenter(_named('장보기 바로 삭제')));
      await mouse.moveTo(tester.getCenter(find.text('여권')));
      await tester.pumpAndSettle();
      await click(tester, mouse, tester.getCenter(_named('여권 바로 삭제')));
      expect(log, ['delete:장보기', 'delete:여권']);
      await tester.pump(swipeHoverRepressGuard);
    });
  });

  testWidgets('§4.10 선택 모드에 들어가는 줄에도 좌우 스크롤 접근성 동작은 없다', (tester) async {
    final handle = tester.ensureSemantics();
    final fake = await _pump(tester);
    final found = <SemanticsAction>{};
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      for (final action in [
        SemanticsAction.scrollLeft,
        SemanticsAction.scrollRight,
      ]) {
        if (data.hasAction(action)) {
          found.add(action);
        }
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(
      tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
    );
    expect(found, isEmpty);
    expect(fake.log, isEmpty);
    handle.dispose();
  });
}
