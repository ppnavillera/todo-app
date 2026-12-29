import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/features/task_detail/anchored_menu.dart';
import 'package:todo_app/features/task_detail/detail_status_entries.dart';
import 'package:todo_app/features/task_detail/more_sheet.dart';

Future<List<String>> _open(
  WidgetTester tester, {
  bool abandon = true,
  bool delete = true,
}) async {
  tester.view.physicalSize = const Size(393, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final log = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showDetailMoreSheet(context, [
              DetailMenuEntry(
                id: 'pin',
                label: '상단 고정',
                icon: Icons.vertical_align_top,
                tile: true,
                onSelected: () => log.add('pin'),
              ),
              ...detailStatusEntries(
                onAbandon: abandon ? () => log.add('abandon') : null,
                onDelete: delete ? () => log.add('delete') : null,
              ),
            ]),
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
  return log;
}

void main() {
  testWidgets('§5.11.6 상세 ⋮ 윗줄은 「상단 고정」·「계획 취소」·「삭제」 순서이고 「공유」는 없다 (`6-17`)', (
    tester,
  ) async {
    await _open(tester);
    final xs = [
      for (final label in ['상단 고정', '계획 취소', '삭제'])
        tester.getCenter(find.text(label)).dx,
    ];
    expect(xs, [...xs]..sort());
    expect(find.text('공유'), findsNothing);
  });

  for (final (label, id) in [('계획 취소', 'abandon'), ('삭제', 'delete')]) {
    testWidgets('§5.11.6·§5.11.7 「$label」를 누르면 시트가 닫히고 그 동작을 부른다', (
      tester,
    ) async {
      final log = await _open(tester);
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      expect(log, [id]);
      expect(find.text(label), findsNothing);
    });
  }

  testWidgets('§5.11.6 동작이 없으면 그 타일도 없다', (tester) async {
    await _open(tester, abandon: false, delete: false);
    expect(find.text('계획 취소'), findsNothing);
    expect(find.text('삭제'), findsNothing);
  });
}
