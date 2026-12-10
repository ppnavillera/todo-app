import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 폴더(목록 그룹) 만들기·넣기·빼기·이름 바꾸기·삭제 (spec §4.3, 00 §8.4, 4A-2 계약 A31·ITEM-128).
void main() {
  Future<void> openAddList(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('추가'));
    await settle(tester);
    await tester.tap(find.text('새로 만들기'));
    await settle(tester);
    await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('목록')));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> pump400(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
  }

  /// 새 목록을 만들며 「폴더」 고르는 창에서 폴더를 새로 만들거나 있는 폴더를 고른다.
  Future<void> createListIn(WidgetTester tester, String listName, {String? newFolder, String? existingFolder}) async {
    await openAddList(tester);
    await tester.enterText(find.byType(TextField), listName);
    await tester.pump();
    await tester.tap(find.text('더 보기'));
    await settle(tester);
    await tester.tap(find.text('폴더'));
    await pump400(tester);
    if (newFolder != null) {
      await tester.tap(find.text('폴더 추가'));
      await pump400(tester);
      await tester.enterText(find.byType(TextField).last, newFolder);
      await tester.tap(find.widgetWithText(FilledButton, '저장'));
      await pump400(tester);
    } else if (existingFolder != null) {
      await tester.tap(find.bySemanticsLabel('폴더 $existingFolder'));
      await pump400(tester);
    }
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  }

  testWidgets('§4.3 A31 폴더 고르는 창: 「폴더 없음」·있는 폴더·「폴더 추가」만 있고 폴더를 폴더 안에 넣는 길이 없다 (폴더 안 폴더 없음)', (tester) async {
    final bed = await openMenuApp(tester);
    await openAddList(tester);
    await tester.tap(find.text('더 보기'));
    await settle(tester);
    await tester.tap(find.text('폴더'));
    await pump400(tester);

    expect(find.bySemanticsLabel('폴더 선택'), findsOneWidget, reason: '편집 화면의 줄 하나뿐이다 (고르는 창은 같은 이름을 쓰지 않는다)');
    expect(find.bySemanticsLabel('폴더 없음'), findsOneWidget);
    expect(find.bySemanticsLabel('폴더 추가'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^폴더 ')), findsNWidgets(3), reason: '편집 화면의 「폴더 선택」 줄 + 「폴더 없음」·「폴더 추가」 (있는 폴더가 없다)');
    await closeApp(tester, bed);
  });

  testWidgets('§4.3 00 §8.4 A31 폴더를 만들어 목록 둘을 넣으면 메뉴에서 폴더 아래에 보이고 서버 group_id 가 그 폴더다', (tester) async {
    final bed = await openMenuApp(tester);
    await createListIn(tester, 'Work', newFolder: 'Project');
    await createListIn(tester, 'Personal', existingFolder: 'Project');

    expect(hasLine('Project'), isTrue);
    expect(hasLine('Work'), isTrue);
    expect(hasLine('Personal'), isTrue);
    final folder = bed.harness.remote.tables['list_groups']!.single;
    expect(folder['name'], 'Project');
    final lists = bed.harness.remote.tables['lists']!.where((r) => r['is_inbox'] != true);
    expect(lists.map((r) => (r['name'], r['group_id'])), unorderedEquals([('Work', folder['id']), ('Personal', folder['id'])]));
    final indentOf = tester.getTopLeft(menuLine('Work')).dx - tester.getTopLeft(menuLine('Project')).dx;
    expect(indentOf, greaterThan(0), reason: '폴더 안 목록은 들여쓴다');
    await closeApp(tester, bed);
  });

  testWidgets('§4.3 A31 폴더 길게 누르기 → 이름 바꾸기, 삭제 → 두 목록은 폴더 밖에 남고 로컬 group_id 가 비며 폴더 삭제가 서버로 간다', (tester) async {
    final bed = await openMenuApp(tester);
    await createListIn(tester, 'Work', newFolder: 'Project');
    await createListIn(tester, 'Personal', existingFolder: 'Project');

    await tester.longPress(menuLine('Project'));
    await pump400(tester);
    await tester.tap(find.text('이름 바꾸기'));
    await pump400(tester);
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, 'Project', reason: '현재 이름이 채워져 있다');
    await tester.enterText(find.byType(TextField).last, '프로젝트');
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await pump400(tester);
    expect(hasLine('프로젝트'), isTrue);
    expect(bed.harness.remote.tables['list_groups']!.single['name'], '프로젝트');

    await tester.longPress(menuLine('프로젝트'));
    await pump400(tester);
    await tester.tap(find.text('삭제').last);
    await pump400(tester);
    await tester.tap(find.widgetWithText(FilledButton, '확인'));
    await pump400(tester);

    expect(hasLine('프로젝트'), isFalse);
    expect(hasLine('Work'), isTrue);
    expect(hasLine('Personal'), isTrue);
    final local = await tester.runAsync(() => bed.harness.store.allRows('lists'));
    expect(local!.where((r) => r['is_inbox'] != true).map((r) => r['group_id']), everyElement(isNull));
    expect(bed.harness.remote.tables['list_groups'], isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§4.3 A31 목록 편집에서 「폴더 없음」을 골라 ✓ 하면 폴더에서 빠진다', (tester) async {
    final bed = await openMenuApp(tester);
    await createListIn(tester, 'Work', newFolder: 'Project');
    await tester.longPress(menuLine('Work'));
    await pump400(tester);
    await tester.tap(find.text('편집'));
    await pump400(tester);
    await tester.tap(find.text('폴더'));
    await pump400(tester);
    await tester.tap(find.bySemanticsLabel('폴더 없음'));
    await pump400(tester);
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    final work = bed.harness.remote.tables['lists']!.firstWhere((r) => r['name'] == 'Work');
    expect(work['group_id'], isNull);
    await closeApp(tester, bed);
  });
}
