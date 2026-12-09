import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/rows.dart';

/// 빠른 추가 최소판 (spec §5.7 [미확인], 4A-1 계약 A22·단계 3): 저장 뒤 창 유지, 빈 제목 거절, 지금 목록에 저장, 「+」가 있는 화면, 단축키 N.
void main() {
  group('§5.7 빠른 추가 최소판 [미확인]', () {
    testWidgets('§5.7 저장하면 창은 열린 채 칸이 비고 바로 다음 글을 쓸 수 있다 (연속 두 건), Esc 로 닫는다', (tester) async {
      final bed = await openMenuApp(tester);
      await openQuickAdd(tester);

      await typeAndSend(tester, '첫째');
      expect(tester.widget<TextField>(quickAddField).controller!.text, isEmpty);
      await typeAndSend(tester, '둘째');

      final tasks = await tester.runAsync(bed.harness.localTasks);
      expect([for (final t in tasks!) t['title']], unorderedEquals(['첫째', '둘째']));
      expect(find.text('빠른 추가'), findsNothing, reason: '창 제목이 아니라 접근성 이름이다');
      expect(semantics('빠른 추가'), findsOneWidget);

      await closeQuickAddWithEsc(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(TextField), findsNothing);
      expect(find.text('첫째'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§5.7 빈 제목·공백만이면 저장하지 않고 창과 입력 글을 그대로 둔다', (tester) async {
      final bed = await openMenuApp(tester);
      await openQuickAdd(tester);

      await sendQuickAdd(tester);
      await typeAndSend(tester, '   ');

      expect(bed.harness.remote.insertCalls, 0);
      expect(await tester.runAsync(bed.harness.localTasks), isEmpty);
      expect(tester.widget<TextField>(quickAddField).controller!.text, '   ');
      await closeApp(tester, bed);
    });

    testWidgets('§5.7 새 할 일은 지금 고른 일반 목록에 들어간다', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
      });
      await tester.tap(menuLine('Work'));
      await settle(tester);

      await openQuickAdd(tester);
      await typeAndSend(tester, '일 할 일');

      final tasks = await tester.runAsync(bed.harness.localTasks);
      expect(tasks!.single['list_id'], 'l-work');
      expect(bed.harness.remote.insertedPayloads.single['list_id'], 'l-work');
      await closeQuickAddWithEsc(tester);
      await closeApp(tester, bed);
    });

    testWidgets('§5.7 「+」는 기본함·일반 목록에만 있고 스마트 목록·태그·폴더 보기에는 없다 (4B)', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
        bed.harness.remote.tables['tags']!.add(tableRow('tags', 't1', changedAt: '2026-11-10T08:00:06.000000+00:00', extra: {'name': 'home'}));
        bed.harness.remote.tables['list_groups']!.add(tableRow('list_groups', 'g1', changedAt: '2026-11-10T08:00:05.000000+00:00', extra: {'name': '폴더', 'sort_order': 5.0}));
      });
      expect(find.byType(FloatingActionButton), findsOneWidget, reason: '기본함');

      await tester.tap(menuLine('Work'));
      await settle(tester);
      expect(find.byType(FloatingActionButton), findsOneWidget, reason: '일반 목록');

      await tester.tap(menuLine('오늘'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1)); // 「+」가 사라지는 움직임
      expect(find.byType(FloatingActionButton), findsNothing, reason: '스마트 목록');

      await tester.tap(menuLine('폴더'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1)); // 「+」가 사라지는 움직임
      expect(find.byType(FloatingActionButton), findsNothing, reason: '폴더');

      await tester.tap(menuLine('태그'));
      await settle(tester);
      await tester.tap(menuLine('home'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1)); // 「+」가 사라지는 움직임
      expect(find.byType(FloatingActionButton), findsNothing, reason: '태그');
      await closeApp(tester, bed);
    });
  });

  group('§5.7 새 할 일 단축키 N [새로 정함, Q87]', () {
    testWidgets('§5.7 글 칸에 포커스가 없고 「+」가 있는 화면에서 N 을 누르면 빠른 추가가 열린다', (tester) async {
      final bed = await openMenuApp(tester);
      expect(find.byType(TextField), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await settle(tester);

      expect(find.byType(TextField), findsOneWidget);
      expect(tester.widget<TextField>(quickAddField).focusNode?.hasFocus ?? true, isTrue);
      await closeApp(tester, bed);
    });

    testWidgets('§5.7 빠른 추가 칸이 열려 있을 때 N 은 두 번째 창을 열지 않고 글자로 다룬다', (tester) async {
      final bed = await openMenuApp(tester);
      await openQuickAdd(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await settle(tester);

      expect(find.byType(TextField), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§5.7 「+」가 없는 화면(오늘)에서는 N 이 아무 일도 하지 않는다', (tester) async {
      final bed = await openMenuApp(tester);
      await tester.tap(menuLine('오늘'));
      await settle(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await settle(tester);

      expect(find.byType(TextField), findsNothing);
      await closeApp(tester, bed);
    });
  });
}
