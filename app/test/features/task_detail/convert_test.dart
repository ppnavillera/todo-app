import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// ⋮ 메뉴의 노트 ↔ 작업 변환 (spec §5.1, Q8·Q113, 4B-1 계약 ITEM-146, A22).
void main() {
  Finder inDetail(String text) => find.descendant(
    of: find.byType(TaskDetailView),
    matching: find.text(text),
  );

  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(semantics('상세 더보기'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> pick(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
  }

  testWidgets(
    '§5.1 ITEM-146 할 일의 ⋮ 에 「노트로 변환」이 있고, 누르면 노트가 되어 토스트 「노트로 변환되었습니다.」',
    (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await openMore(tester);
      expect(find.text('노트로 변환'), findsOneWidget);
      expect(find.text('작업으로 변환'), findsNothing);
      await pick(tester, '노트로 변환');
      expect(inDetail('노트로 변환되었습니다.'), findsOneWidget);
      expect(bed.harness.remote.serverTaskById('t1')!['kind'], 'note');
      // 노트가 되면 날짜 줄과 모드 단추가 없어진다
      expect(find.text('날짜 및 주의사항'), findsNothing);
      expect(semantics('체크리스트로 변환'), findsNothing);
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    '§5.1 ITEM-146 노트의 ⋮ 에는 「작업으로 변환」이 있고, 누르면 작업이 되어 토스트 「작업으로 변환되었습니다.」',
    (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '메모');
      await openMore(tester);
      expect(find.text('작업으로 변환'), findsOneWidget);
      expect(find.text('노트로 변환'), findsNothing);
      await pick(tester, '작업으로 변환');
      expect(inDetail('작업으로 변환되었습니다.'), findsOneWidget);
      expect(bed.harness.remote.serverTaskById('t3')!['kind'], 'text');
      expect(find.text('날짜 및 주의사항'), findsOneWidget);
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.5 Q113 체크리스트 할 일의 ⋮ 에는 「노트로 변환」이 없다 (항목이 있는 노트는 spec 에 없다)', (
    tester,
  ) async {
    final bed = await openChecklistApp(
      tester,
      seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['우유']),
    );
    await openRow(tester, '준비물');
    await openMore(tester);
    expect(find.text('노트로 변환'), findsNothing);
    expect(find.text('작업으로 변환'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§4.1 ITEM-146 하위 할 일이 있는 작업은 노트로 바뀌지 않고 안내 토스트가 뜬다', (
    tester,
  ) async {
    final bed = await openChecklistApp(
      tester,
      seed: (bed) => bed.harness.remote.addTask(
        taskIn('t4', SyncHarness.inboxId, title: '조사', parentId: 't1'),
      ),
    );
    await openRow(tester, '장보기');
    await openMore(tester);
    await pick(tester, '노트로 변환');
    expect(inDetail('하위 작업이 있는 작업은 노트로 변환할 수 없습니다.'), findsOneWidget);
    expect(bed.harness.remote.serverTaskById('t1')!['kind'], 'text');
    await closeApp(tester, bed);
  });

  testWidgets('§5.1 A11 보관된 목록이면 변환 시도는 편집 막기 토스트이고 종류는 그대로', (tester) async {
    final bed = await openChecklistApp(tester);
    await openRow(tester, '장보기');
    final row = bed.harness.remote.tables['lists']!.firstWhere(
      (JsonRow r) => r['id'] == 'list-inbox',
    );
    row
      ..['is_closed'] = true
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(() => bed.harness.engine.pull());
    await settle(tester);
    await openMore(tester);
    await pick(tester, '노트로 변환');
    expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsOneWidget);
    expect(bed.harness.remote.serverTaskById('t1')!['kind'], 'text');
    await closeApp(tester, bed);
  });
}
