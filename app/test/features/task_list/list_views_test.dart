import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_list/list_body.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 전체·태그·폴더 보기와 오늘의 체크리스트 항목 행 (spec §5.11.2·§5.11.12, 4A-2 계약 단계 2·A36b·A38). 위젯 테스트 시계는 2026-11-10.
void main() {
  Finder body() => find.byType(TaskListBody);
  Finder inBody(Finder f) => find.descendant(of: body(), matching: f);
  bool onScreen(String title) => inBody(find.text(title)).evaluate().isNotEmpty;

  Future<void> open(WidgetTester tester, String line) async {
    await tester.tap(menuLine(line));
    await settle(tester);
  }

  List<String> headers(WidgetTester tester) => [
    for (final t in tester.widgetList<SectionHeaderTile>(
      find.byType(SectionHeaderTile),
    ))
      t.text,
  ];

  JsonRow checklist(
    String id,
    String taskId,
    String title, {
    required String start,
    bool checked = false,
  }) => tableRow(
    'checklist_items',
    id,
    changedAt: '2026-11-10T09:30:00.000000+00:00',
    extra: {
      'task_id': taskId,
      'title': title,
      'is_checked': checked,
      'start_local': start,
      'is_all_day': true,
    },
  );

  group('§5.11.2 A36b 오늘 목록의 체크리스트 항목 행 (Q87, R9 는 4B)', () {
    void seed(AppTestBed bed) {
      bed.harness.remote.addTask({
        ...taskIn(
          'd2',
          SyncHarness.inboxId,
          title: 'd2',
          start: '2026-11-10T00:00:00',
        ),
        'is_all_day': true,
      });
      bed.harness.remote.tables['checklist_items']!
        ..add(checklist('c1', 'd2', '오늘 항목', start: '2026-11-10T00:00:00'))
        ..add(checklist('c2', 'd2', '내일 항목', start: '2026-11-11T00:00:00'));
    }

    testWidgets(
      '§5.11.2 A36b 오늘 날짜의 항목이 d2 아래 행으로 보이고 내일 날짜 항목은 없다, 그 행의 체크 상자는 비활성이고 눌러도 서버가 바뀌지 않는다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          size: const Size(900, 1600),
          seed: seed,
        );
        await open(tester, '오늘');

        expect(onScreen('오늘 항목'), isTrue);
        expect(onScreen('내일 항목'), isFalse);
        expect(
          tester.getTopLeft(inBody(find.text('오늘 항목'))).dy,
          greaterThan(tester.getTopLeft(inBody(find.text('d2'))).dy),
        );
        final node = tester.getSemantics(find.bySemanticsLabel('오늘 항목 완료'));
        expect(
          node.flagsCollection.isEnabled,
          Tristate.isFalse,
          reason: '체크 상자는 비활성',
        );

        final calls = bed.harness.remote.updateCalls.length;
        await tester.tap(
          find.bySemanticsLabel('오늘 항목 완료'),
          warnIfMissed: false,
        );
        await settle(tester);
        expect(bed.harness.remote.updateCalls.length, calls);
        expect(
          bed.harness.remote.tables['checklist_items']!.firstWhere(
            (r) => r['id'] == 'c1',
          )['is_checked'],
          isFalse,
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.11.2 항목 행에는 수정·삭제 단추가 없다 (할 일이 아니다)', (tester) async {
      final bed = await openMenuApp(
        tester,
        size: const Size(900, 1600),
        seed: seed,
      );
      await open(tester, '오늘');
      expect(find.bySemanticsLabel('오늘 항목 수정'), findsNothing);
      expect(find.bySemanticsLabel('오늘 항목 삭제'), findsNothing);
      await closeApp(tester, bed);
    });
  });

  group('§5.11.2 A38 전체·태그·폴더 보기 (ITEM-135)', () {
    void seed(AppTestBed bed) {
      bed.harness.remote.tables['lists']!
        ..add({
          ...listRow('l-work', 'Work', groupId: 'g1', sortOrder: 1),
          'color': '#FF6161',
        })
        ..add(listRow('l-old', 'Old', sortOrder: 2, closed: true));
      bed.harness.remote.tables['list_groups']!.add(
        tableRow(
          'list_groups',
          'g1',
          changedAt: '2026-11-10T08:00:05.000000+00:00',
          extra: {'name': 'Project', 'sort_order': 1.0},
        ),
      );
      bed.harness.remote.tables['tags']!.add(
        tableRow(
          'tags',
          'tg1',
          changedAt: '2026-11-10T08:00:06.000000+00:00',
          extra: {'name': 'important', 'color': null, 'sort_order': 1.0},
        ),
      );
      bed.harness.remote
        ..addTask(
          taskIn(
            'i1',
            SyncHarness.inboxId,
            title: '기본함 일',
            tags: ['important'],
          ),
        )
        ..addTask(taskIn('w1', 'l-work', title: 'Work 일', tags: ['important']))
        ..addTask(taskIn('w2', 'l-work', title: 'Work 둘'))
        ..addTask(taskIn('o1', 'l-old', title: '보관된 일'));
      bed.harness.remote.tables['user_settings']!.add(
        settingsRow({'all': 'show'}),
      );
    }

    testWidgets('§5.11.2 A38 전체에는 여러 목록의 미완료가 다 있고 보관한 목록의 것은 없다', (
      tester,
    ) async {
      final bed = await openMenuApp(
        tester,
        size: const Size(900, 1600),
        seed: seed,
      );
      await open(tester, '전체');
      expect(onScreen('기본함 일'), isTrue);
      expect(onScreen('Work 일'), isTrue);
      expect(onScreen('Work 둘'), isTrue);
      expect(onScreen('보관된 일'), isFalse);
      await closeApp(tester, bed);
    });

    testWidgets(
      '§5.11.2 A38 태그 보기는 그 태그가 붙은 것만 소속 목록별 머리글(기본함·Work)로 보인다 (07-tag)',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          size: const Size(900, 1600),
          seed: seed,
        );
        await tester.tap(menuLine('태그'));
        await settle(tester);
        await tester.tap(menuLine('important'));
        await settle(tester);
        expect(onScreen('기본함 일'), isTrue);
        expect(onScreen('Work 일'), isTrue);
        expect(onScreen('Work 둘'), isFalse);
        expect(headers(tester), ['기본함', 'Work']);
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.11.2 A38 폴더 보기는 그 폴더 안 목록의 할 일만 목록별 머리글로 보인다 (08-group)', (
      tester,
    ) async {
      final bed = await openMenuApp(
        tester,
        size: const Size(900, 1600),
        seed: seed,
      );
      await open(tester, 'Project');
      expect(onScreen('Work 일'), isTrue);
      expect(onScreen('Work 둘'), isTrue);
      expect(onScreen('기본함 일'), isFalse);
      expect(headers(tester), ['Work']);
      await closeApp(tester, bed);
    });
  });
}
