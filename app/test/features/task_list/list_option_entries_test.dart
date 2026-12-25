import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/common/overflow_menu.dart';
import 'package:todo_app/features/task_list/list_option_entries.dart';

void main() {
  testWidgets(
    '§4.10 A92 ⋮ 은 「완료된 할일 숨기기」, 구분선, 「그룹 및 정렬」, 「선택」 (`09-sort-menu`)',
    (tester) async {
      final log = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: [
                OverflowMenuButton(
                  label: '목록 옵션',
                  entries: listOptionEntries(
                    showCompleted: true,
                    onToggleCompleted: () => log.add('completed'),
                    onGroupAndSort: () => log.add('sort'),
                    onSelect: () => log.add('select'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('목록 옵션'));
      await tester.pumpAndSettle();
      double y(Finder f) => tester.getCenter(f).dy;
      final ys = [
        y(find.text('완료된 할일 숨기기')),
        y(find.byType(PopupMenuDivider)),
        y(find.text('그룹 및 정렬')),
        y(find.text('선택')),
      ];
      expect(ys, [...ys]..sort());
      await tester.tap(find.text('선택'));
      await tester.pumpAndSettle();
      expect(log, ['select']);
    },
  );
}
