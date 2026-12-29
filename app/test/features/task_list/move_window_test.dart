import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/features/closed_lists/closed_strings.dart' as cs;

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/swipe_steps.dart';
import '../../support/sync_harness.dart';

/// 6A 계약 A96: 「이동」 창 (밀기·선택·상세 공통). 메뉴와 같은 순서·폴더 접기·「+ 목록 추가」 (`18`, spec §5.11.11).
void main() {
  Future<AppTestBed> open(WidgetTester tester) => openDetailApp(
    tester,
    size: const Size(500, 900),
    seed: (bed) {
      bed.harness.remote.tables['list_groups']!.add(
        tableRow(
          'list_groups',
          'g1',
          changedAt: '2026-11-10T08:00:03.000000+00:00',
          extra: {'name': 'Project'},
        ),
      );
      bed.harness.remote
        ..addList(listRow('l1', 'Personal', sortOrder: 1))
        ..addList(listRow('l2', 'Work', groupId: 'g1', sortOrder: 2));
    },
  );

  Future<void> press(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 12);
  }

  final paths = <String, Future<void> Function(WidgetTester)>{
    '밀기': (tester) async {
      await swipeRow(tester, '장보기', -190);
      await press(tester, semantics('장보기 이동'));
    },
    '선택': (tester) async {
      await tester.longPress(semantics('장보기 열기'));
      await settle(tester, rounds: 10);
      await press(tester, semantics(cs.a11ySelectionMove));
    },
    '상세': (tester) async {
      await openRow(tester, '장보기');
      await press(tester, semantics('목록 이동'));
    },
  };

  final sheet = find.byKey(const Key('move-sheet'));
  String? listOf(AppTestBed bed) =>
      bed.harness.remote.serverTaskById('t1')!['list_id'] as String?;

  for (final MapEntry(key: path, value: openSheet) in paths.entries) {
    testWidgets('§5.11.11 A96 $path: 폴더를 접고 펴며 메뉴의 접힘 저장 값은 그대로다', (
      tester,
    ) async {
      final bed = await open(tester);
      final settings = '${bed.harness.remote.tables['user_settings']}';
      final groups = '${bed.harness.remote.tables['list_groups']}';
      await openSheet(tester);
      expect(semantics('목록 Work'), findsOneWidget);
      await press(tester, semantics('Project 접기'));
      expect(semantics('목록 Work'), findsNothing);
      // 접어 둔 폴더 안의 목록도 검색에는 나온다.
      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        'wor',
      );
      await settle(tester);
      expect(semantics('목록 Work'), findsOneWidget);
      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        '',
      );
      await settle(tester);
      await press(tester, semantics('Project 펼치기'));
      await press(tester, semantics('목록 Work'));
      expect(listOf(bed), 'l2');
      expect('${bed.harness.remote.tables['user_settings']}', settings);
      expect('${bed.harness.remote.tables['list_groups']}', groups);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.11 A96 $path: 「+ 목록 추가」로 만든 목록으로 바로 옮긴다', (
      tester,
    ) async {
      final bed = await open(tester);
      await openSheet(tester);
      await press(tester, semantics('+ 목록 추가'));
      expect(find.text('목록 추가'), findsWidgets);
      await tester.enterText(
        find
            .descendant(
              of: find.byWidgetPredicate(
                (w) => w.runtimeType.toString() == 'ListEditScreen',
              ),
              matching: find.byType(TextField),
            )
            .first,
        '새 목록',
      );
      await tester.pump();
      await press(tester, semantics(str.a11yListSave));
      expect(sheet, findsNothing);
      final created = bed.harness.remote.tables['lists']!.singleWhere(
        (l) => l['name'] == '새 목록',
      );
      expect(listOf(bed), created['id']);
      expect(listOf(bed), isNot(SyncHarness.inboxId));
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.11 A96 $path: 창을 연 사이 대상 목록이 없어지면 알린다', (tester) async {
      final bed = await open(tester);
      await openSheet(tester);
      // 화면이 다시 그려지기 전에 누른다: 그 사이의 틈.
      await tester.runAsync(() => bed.harness.store.deleteRow('lists', 'l1'));
      await tester.tap(semantics('목록 Personal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester, rounds: 12);
      expect(find.text(str.saveFailedNotice), findsOneWidget);
      expect(listOf(bed), SyncHarness.inboxId);
      await tester.pump(const Duration(seconds: 5));
      await closeApp(tester, bed);
    });
  }
}
