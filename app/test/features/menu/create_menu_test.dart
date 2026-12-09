import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 「추가」 → 「새로 만들기」 → 목록·태그, 이름 한 칸 창 (spec §5.11.12, 4A-1 계약 A26, ITEM-123, Q-a (가)).
void main() {
  Future<void> openCreate(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('추가'));
    await settle(tester);
    await tester.tap(find.text('새로 만들기'));
    await settle(tester);
  }

  Future<void> nameAndSave(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(TextField), name);
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1)); // 창이 닫히는 움직임
  }

  group('§5.11.12 새로 만들기 [확인]', () {
    testWidgets('§5.11.12 「추가」 → 「새로 만들기」에는 목록과 태그가 있고, 목록을 고르면 이름 한 칸 창이 열려 이름을 넣으면 메뉴에 생긴다', (tester) async {
      final semantics = tester.ensureSemantics();
      final bed = await openMenuApp(tester);
      expect(hasLine('새 목록'), isFalse);

      await tester.tap(find.bySemanticsLabel('추가'));
      await settle(tester);
      expect(find.text('새로 만들기'), findsOneWidget);
      expect(find.text('목록'), findsNothing, reason: '「새로 만들기」를 누르기 전에는 한 줄만 있다');
      await tester.tap(find.text('새로 만들기'));
      await settle(tester);
      expect(find.text('목록'), findsOneWidget);
      expect(find.text('태그'), findsWidgets, reason: '메뉴의 태그 줄과 이 창의 태그 줄');
      await tester.tap(find.text('목록'));
      await settle(tester);

      expect(find.byType(TextField), findsOneWidget, reason: '이름 한 칸만 받는다');
      await nameAndSave(tester, '새 목록');

      expect(hasLine('새 목록'), isTrue);
      expect(find.byType(TextField), findsNothing);
      final lists = await tester.runAsync(() => bed.harness.store.allRows('lists'));
      expect(lists!.where((l) => l['name'] == '새 목록'), hasLength(1));
      expect(bed.harness.remote.insertedRows.where((e) => e.table == 'lists').single.row['name'], '새 목록');
      semantics.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 태그를 고르면 이름 한 칸 창이 열리고 만든 태그는 태그 줄을 펼치면 보인다', (tester) async {
      final bed = await openMenuApp(tester);
      await openCreate(tester);
      await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')));
      await settle(tester);
      await nameAndSave(tester, 'home');

      await tester.tap(menuLine('태그'));
      await settle(tester);
      expect(hasLine('home'), isTrue);
      expect(bed.harness.remote.insertedRows.where((e) => e.table == 'tags').single.row['name'], 'home');
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 태그 목록이 숨기기면 새로 만들기에 목록만 있고 태그 줄도 없다, 키가 없으면 둘 다 있다', (tester) async {
      final hidden = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['user_settings']!.add(settingsRow({'tags': 'hide'}));
      });
      expect(hasLine('태그'), isFalse);
      await openCreate(tester);
      expect(find.descendant(of: find.byType(SimpleDialog), matching: find.text('목록')), findsOneWidget);
      expect(find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')), findsNothing);
      await closeApp(tester, hidden);

      final shown = await openMenuApp(tester);
      expect(hasLine('태그'), isTrue);
      await openCreate(tester);
      expect(find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')), findsOneWidget);
      await closeApp(tester, shown);
    });

    testWidgets('§5.11.12 이름이 비어 있으면 저장하지 않고 창을 둔다, 취소하면 아무것도 만들지 않는다', (tester) async {
      final bed = await openMenuApp(tester);
      await openCreate(tester);
      await tester.tap(find.text('목록'));
      await settle(tester);

      await nameAndSave(tester, '   ');
      expect(find.byType(TextField), findsOneWidget, reason: '공백뿐이면 창이 그대로다');
      await tester.tap(find.text('취소'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(TextField), findsNothing);
      expect(bed.harness.remote.insertedRows, isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 로컬 먼저: 서버가 응답하지 않아도 만든 목록이 바로 메뉴에 보이고 대기열에 넣기가 남는다', (tester) async {
      final bed = await openMenuApp(tester);
      bed.harness.remote.insertRowErrors.add(const RemoteException.network());
      await openCreate(tester);
      await tester.tap(find.text('목록'));
      await settle(tester);
      await nameAndSave(tester, '남는 목록');

      expect(hasLine('남는 목록'), isTrue, reason: '서버 응답을 기다리지 않고 바로 보인다');
      final entries = await tester.runAsync(bed.harness.store.queueEntries);
      expect(entries!.single.kind, queueInsertRow);
      await closeApp(tester, bed);
    });
  });
}
