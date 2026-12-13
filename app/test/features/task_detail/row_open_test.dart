import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 목록 행에서 상세를 여는 길 (spec §2 S7, 4B-1 계약 A8, Q113): 할 일 행만 열고 체크리스트 항목 행은 열지 않는다.
void main() {
  testWidgets('§2 S7 Q113 오늘 보기의 체크리스트 항목 행은 눌러도 상세가 열리지 않고 「열기」 이름도 없다', (
    tester,
  ) async {
    final bed = await openMenuApp(
      tester,
      size: const Size(900, 1600),
      seed: (bed) {
        bed.harness.remote.addTask({
          ...taskIn(
            'd2',
            SyncHarness.inboxId,
            title: 'd2',
            start: '2026-11-10T00:00:00',
          ),
          'is_all_day': true,
        });
        bed.harness.remote.tables['checklist_items']!.add(
          tableRow(
            'checklist_items',
            'c1',
            changedAt: '2026-11-10T09:30:00.000000+00:00',
            extra: {
              'task_id': 'd2',
              'title': '오늘 항목',
              'is_checked': false,
              'start_local': '2026-11-10T00:00:00',
              'is_all_day': true,
            },
          ),
        );
      },
    );
    await tester.tap(menuLine('오늘'));
    await settle(tester);
    expect(find.text('오늘 항목'), findsWidgets);
    expect(semantics('오늘 항목 열기'), findsNothing);
    expect(semantics('d2 열기'), findsOneWidget, reason: '할 일 행은 열기 이름이 있다');
    await tester.tap(find.text('오늘 항목').first, warnIfMissed: false);
    await settle(tester);
    expect(detailRoot, findsNothing);
    await closeApp(tester, bed);
  });
}
