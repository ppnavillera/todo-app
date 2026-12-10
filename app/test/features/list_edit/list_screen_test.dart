import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/features/list_edit/list_edit_screen.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';

/// 「목록 추가」·「목록 편집」 화면 (spec §5.11.12, 캡처 `20-list-new`·`21-list-edit`, 4A-2 계약 A27·A27b·ITEM-124).
/// 폴더 서버 행.
Map<String, Object?> groupRow(String id, String name) =>
    tableRow('list_groups', id, changedAt: '2026-11-10T08:00:05.000000+00:00', extra: {'name': name, 'sort_order': 1.0});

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

  Future<void> openEdit(WidgetTester tester, String name) async {
    await tester.longPress(menuLine(name));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400)); // 팝업 메뉴가 열리는 움직임
    await tester.tap(find.text('편집'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  for (final size in [const Size(500, 900), const Size(900, 900)]) {
    testWidgets('§5.11.12 A27 폭 ${size.width.toInt()}: 「목록 추가」는 ×·제목·✓·이름 칸·목록 색상 일곱 칩·「더 보기」이고 보기 유형·멤버 초대·목록 유형이 없다', (tester) async {
      final bed = await openMenuApp(tester, size: size);
      if (size.width < 600) {
        await tester.tap(find.byIcon(Icons.menu));
        await settle(tester);
        await tester.pump(const Duration(seconds: 1));
      }
      await openAddList(tester);

      expect(find.text('목록 추가'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      // 뒤의 목록 화면에도 ⋮(목록 옵션)가 있어 편집 화면 안에서만 센다.
      expect(find.descendant(of: find.byType(ListEditScreen), matching: find.byIcon(Icons.more_vert)), findsNothing, reason: '⋮ 는 편집 화면에만');
      expect(find.text('목록 색상'), findsOneWidget);
      expect(find.text('더 보기'), findsOneWidget);
      expect(find.text('폴더'), findsNothing, reason: '「더 보기」를 누르기 전에는 접혀 있다');
      for (final gone in ['보기 유형', '새로운 멤버 초대하기', '목록 유형', '칸반', '시간표']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      for (final name in ['없음', '빨강', '주황', '노랑', '연두', '초록', '파랑']) {
        expect(find.bySemanticsLabel('색상 $name'), findsOneWidget, reason: name);
      }
      expect(find.bySemanticsLabel(RegExp('^색상 ')), findsNWidgets(7));
      expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.check)).onPressed, isNull, reason: '빈 이름은 ✓ 가 눌리지 않는다');

      await tester.tap(find.text('더 보기'));
      await settle(tester);
      expect(find.text('폴더'), findsOneWidget);
      expect(find.text('스마트 목록에 표시'), findsOneWidget);
      expect(find.text('모든 작업'), findsOneWidget);
      await closeApp(tester, bed);
    }, semanticsEnabled: true);
  }

  testWidgets('§5.11.12 A27 이름·색(빨강)·폴더를 정해 ✓ → 메뉴에 보이고 서버 행의 color 는 listColorChoices 의 빨강 값, group_id 는 고른 폴더, smart_list_mode 1, 정렬 열은 서버 기본', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.tables['list_groups']!.add(groupRow('g1', 'Project'));
    });
    await openAddList(tester);
    await tester.enterText(find.byType(TextField), '  Work ');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('색상 빨강'));
    await tester.pump();
    await tester.tap(find.text('더 보기'));
    await settle(tester);
    await tester.tap(find.text('폴더'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('폴더 Project'));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    final sent = bed.harness.remote.insertedRows.lastWhere((e) => e.table == 'lists').row;
    expect(sent['name'], 'Work');
    expect(sent['color'], listColorChoices['빨강']);
    expect(sent['group_id'], 'g1');
    expect(sent['smart_list_mode'], 1);
    expect([sent.containsKey('sort_by'), sent.containsKey('group_by')], [false, false]);
    expect(hasLine('Work'), isTrue);
    await closeApp(tester, bed);
  }, semanticsEnabled: true);

  testWidgets('§5.11.12 A27 ×로 닫으면 아무것도 만들지 않는다', (tester) async {
    final bed = await openMenuApp(tester);
    await openAddList(tester);
    await tester.enterText(find.byType(TextField), '버릴 목록');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.close));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('목록 추가'), findsNothing);
    expect(hasLine('버릴 목록'), isFalse);
    expect(bed.harness.remote.insertedRows, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 A27b 「목록 편집」: ×·✓·⋮, 이름·색·「폴더」 값·「스마트 목록에 표시」 값 「모든 작업」이 처음부터 보이고 「보기 유형」 등이 없다', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.tables['list_groups']!.add(groupRow('g1', 'Project'));
      bed.harness.remote.addList({...listRow('l1', 'Work', groupId: 'g1'), 'color': listColorChoices['빨강']});
    });
    await openEdit(tester, 'Work');

    expect(find.text('목록 편집'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.descendant(of: find.byType(ListEditScreen), matching: find.byIcon(Icons.more_vert)), findsOneWidget);
    expect(find.text('Work'), findsWidgets);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Work');
    expect(find.text('폴더'), findsOneWidget);
    expect(find.text('Project'), findsWidgets);
    expect(find.text('스마트 목록에 표시'), findsOneWidget);
    expect(find.text('모든 작업'), findsOneWidget);
    expect(find.text('더 보기'), findsNothing, reason: '이미 펼쳐져 있다');
    for (final gone in ['보기 유형', '새로운 멤버 초대하기', '목록 유형']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 A27 이름·색을 바꿔 ✓ 하면 로컬과 서버 행이 바뀐다 (메뉴에 새 이름)', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.addList({...listRow('l1', 'Work'), 'color': listColorChoices['빨강']});
    });
    await openEdit(tester, 'Work');
    await tester.enterText(find.byType(TextField), '일');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('색상 파랑'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    expect(hasLine('일'), isTrue);
    final server = bed.harness.remote.tables['lists']!.firstWhere((r) => r['id'] == 'l1');
    expect(server['name'], '일');
    expect(server['color'], listColorChoices['파랑']);
    await closeApp(tester, bed);
  }, semanticsEnabled: true);
  /// 접근성 트리(실제로 화면 읽기 도구·웹 DOM 이 받는 트리)에서 이름이 [label] 인 노드 수.
  int semanticNodesNamed(WidgetTester tester, String label) {
    var count = 0;
    void visit(SemanticsNode node) {
      if (node.label == label || node.label.startsWith('$label\n')) {
        count++;
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    return count;
  }

  testWidgets('§5.11.12 A63 접근성 이름 「이름」: 「목록 추가」 위에 「새 폴더」 이름 창이 떠도 접근성 트리의 입력 칸 이름 「이름」은 한 화면에 하나다 (INPUT 이 둘이 되지 않는다)', (tester) async {
    final bed = await openMenuApp(tester);
    await openAddList(tester);
    expect(semanticNodesNamed(tester, '이름'), 2, reason: '이름 칸 하나 = 감싼 노드(안드로이드 content-desc) + 입력 칸 자신(웹 INPUT)');

    await tester.tap(find.text('더 보기'));
    await settle(tester);
    await tester.tap(find.text('폴더'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('폴더 추가'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(TextField), findsNWidgets(2), reason: '위젯 트리에는 두 칸(뒤의 화면 포함)');
    expect(semanticNodesNamed(tester, '이름'), 2, reason: '접근성 트리에는 맨 위 창의 이름 칸 하나(= 두 겹)뿐이고 뒤의 화면 칸은 가려진다');
    await closeApp(tester, bed);
  });
}
