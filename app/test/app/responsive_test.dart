import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/layout.dart';
import 'package:todo_app/features/menu/menu_panel.dart';

import '../support/app_harness.dart';
import '../support/menu_steps.dart';
import '../support/quick_add_steps.dart';

/// 반응형 틀 (B-flutter §4.4, 4A-1 계약 A21): 폭 600 미만은 1단(서랍 메뉴 + 아래 시트), 600 이상은 왼쪽 고정 메뉴 + 목록(가운데 대화상자).
/// 1200 이상도 같은 2단이다 (상세 패널은 4B, 1199/1200 경계는 4B 에서 본다).
void main() {
  group('B-flutter §4.4 폭 기준 600 [확인]', () {
    testWidgets('B §4.4 기준값: 600 이상이 2단이고 599 는 1단이다', (tester) async {
      expect(wideLayoutMinWidth, 600);
      expect(isWideLayout(599), isFalse);
      expect(isWideLayout(600), isTrue);
    });

    for (final width in [500.0, 599.0]) {
      testWidgets('B §4.4 폭 ${width.toInt()}: 메뉴는 서랍이고 ☰ 로 열며, 줄을 고르면 서랍이 닫히고, 빠른 추가는 아래 시트다', (tester) async {
        final bed = await openMenuApp(tester, size: Size(width, 900), seed: (bed) {
          bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
        });

        expect(find.byType(MenuPanel), findsNothing, reason: '서랍이 닫혀 있으면 메뉴가 없다');
        expect(semantics('메뉴 열기'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.menu));
        await settle(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(MenuPanel), findsOneWidget);
        expect(tester.getSize(find.byType(MenuPanel)).width, lessThan(width), reason: '서랍은 화면보다 좁다');

        await tester.tap(menuLine('Work'));
        await settle(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(MenuPanel), findsNothing, reason: '줄을 고르면 서랍이 닫힌다');
        expect(find.text('Work'), findsOneWidget, reason: '화면 제목');

        await openQuickAdd(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull);
        await closeQuickAddWithEsc(tester);
        await tester.pump(const Duration(seconds: 1));
        await closeApp(tester, bed);
      });
    }

    for (final width in [600.0, 900.0, 1400.0]) {
      testWidgets('B §4.4 폭 ${width.toInt()}: 왼쪽 고정 메뉴 + 목록 2단이고 ☰ 가 없으며, 빠른 추가는 가운데 대화상자다', (tester) async {
        final bed = await openMenuApp(tester, size: Size(width, 900));

        expect(find.byType(MenuPanel), findsOneWidget);
        expect(tester.getSize(find.byType(MenuPanel)).width, menuPanelWidth);
        expect(tester.getTopLeft(find.byType(MenuPanel)).dx, 0);
        expect(semantics('메뉴 열기'), findsNothing);
        expect(find.byType(Drawer), findsNothing);

        await openQuickAdd(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        final dialog = tester.getRect(find.byType(Dialog));
        expect((dialog.center.dx - width / 2).abs(), lessThan(1), reason: '가운데 대화상자');
        expect(tester.takeException(), isNull, reason: '겹침·잘림 오류가 없다');
        await closeQuickAddWithEsc(tester);
        await tester.pump(const Duration(seconds: 1));
        await closeApp(tester, bed);
      });
    }

    testWidgets('B §4.4 창 폭이 599 에서 600 으로 바뀌면 서랍 메뉴가 고정 메뉴로 바뀐다 (고른 줄은 그대로)', (tester) async {
      final bed = await openMenuApp(tester, size: const Size(599, 900), seed: (bed) {
        bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
      });
      await tester.tap(find.byIcon(Icons.menu));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(menuLine('Work'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));

      tester.view.physicalSize = const Size(600, 900);
      await settle(tester);

      expect(find.byType(MenuPanel), findsOneWidget);
      expect(find.text('Work'), findsNWidgets(2), reason: '고정 메뉴의 줄과 화면 제목');
      await closeApp(tester, bed);
    });
  });
}
