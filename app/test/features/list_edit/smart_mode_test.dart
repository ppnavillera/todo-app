import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/features/list_edit/smart_mode.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 「스마트 목록에 표시」 (spec §4.2·§5.11.12, 캡처 `21b`, 4A-2 계약 A34·ITEM-131).
void main() {
  group('§4.2 smartListMode 1·2·3 ↔ 창의 두 값', () {
    test('§4.2 1 → 「모든 작업」, 3 → 「표시하지 않음」, 2·모르는 값 → 「모든 작업」', () {
      expect(smartChoiceOf(1), SmartChoice.allTasks);
      expect(smartChoiceOf(3), SmartChoice.hidden);
      expect(smartChoiceOf(2), SmartChoice.allTasks);
      expect(smartChoiceOf(9), SmartChoice.allTasks);
    });

    test('§4.2 저장값 2 는 사용자가 다른 쪽을 고르기 전에는 바뀌지 않는다 (「모든 작업」을 다시 눌러도 2)', () {
      expect(smartModeAfterPick(SmartChoice.allTasks, 2), 2);
      expect(smartModeAfterPick(SmartChoice.hidden, 2), 3);
      expect(smartModeAfterPick(SmartChoice.allTasks, 3), 1);
      expect(smartModeAfterPick(SmartChoice.hidden, 1), 3);
      expect(smartModeAfterPick(SmartChoice.hidden, 3), 3);
    });
  });

  Future<void> openEdit(WidgetTester tester, String name) async {
    await tester.longPress(menuLine(name));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('편집'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  group('§5.11.12 A34 「스마트 목록에 표시」 창', () {
    testWidgets(
      '§5.11.12 A34 창에 원본 설명(큰따옴표 “모두”, “오늘”, “내일”, “최근 7일”)과 두 선택지와 「취소」가 있다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          seed: (bed) => bed.harness.remote.addList(listRow('l1', 'Work')),
        );
        await openEdit(tester, 'Work');
        await tester.tap(find.text('스마트 목록에 표시'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));

        expect(
          find.text('“모두”, “오늘”, “내일”, “최근 7일”과 같은 스마트 목록에 표시할 작업을 선택하세요.'),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('모든 작업'), findsWidgets);
        expect(find.bySemanticsLabel('표시하지 않음'), findsOneWidget);
        expect(find.text('취소'), findsOneWidget);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.12 A34 창 뒤의 가림막은 원본 캡처 21b 의 약 20% 검정이다 (기본 54% 가 아니다)',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          seed: (bed) => bed.harness.remote.addList(listRow('l1', 'Work')),
        );
        await openEdit(tester, 'Work');
        await tester.tap(find.text('스마트 목록에 표시'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));

        final barriers = tester
            .widgetList<ModalBarrier>(find.byType(ModalBarrier))
            .where((b) => b.color != null && b.color!.a > 0)
            .toList();
        expect(barriers.last.color, sortPanelScrimColor);
        expect(
          sortPanelScrimColor.a,
          closeTo(0.196, 0.005),
          reason: '캡처 바탕 (242,244,249) → (195,196,200)',
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets('§4.2 A34 「표시하지 않음」 → ✓ → 서버 smart_list_mode=3, 「모든 작업」 → 1', (
      tester,
    ) async {
      final bed = await openMenuApp(
        tester,
        seed: (bed) => bed.harness.remote.addList(listRow('l1', 'Work')),
      );
      Future<void> pick(String label) async {
        await openEdit(tester, 'Work');
        await tester.tap(find.text('스마트 목록에 표시'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text(label));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byIcon(Icons.check));
        await settle(tester);
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
      }

      Object? server() => bed.harness.remote.tables['lists']!.firstWhere(
        (r) => r['id'] == 'l1',
      )['smart_list_mode'];
      await pick('표시하지 않음');
      expect(server(), 3);
      await pick('모든 작업');
      expect(server(), 1);
      await closeApp(tester, bed);
    });

    testWidgets(
      '§4.2 A34 저장값 2 인 목록은 「모든 작업」으로 보이고 창을 열었다 취소해도, 그대로 ✓ 해도 2 다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          seed: (bed) => bed.harness.remote.addList({
            ...listRow('l1', 'Work'),
            'smart_list_mode': 2,
          }),
        );
        await openEdit(tester, 'Work');
        expect(find.text('모든 작업'), findsOneWidget, reason: '줄의 값');
        await tester.tap(find.text('스마트 목록에 표시'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('취소'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byIcon(Icons.check));
        await settle(tester);
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);

        final server = bed.harness.remote.tables['lists']!.firstWhere(
          (r) => r['id'] == 'l1',
        );
        expect(server['smart_list_mode'], 2);
        await closeApp(tester, bed);
      },
    );
  });
}
