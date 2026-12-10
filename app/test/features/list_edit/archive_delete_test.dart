import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';

/// 길게 누르기 메뉴·보관·삭제 (spec §5.11.12, 4A-2 계약 A29·A30·ITEM-126·127).
void main() {
  Future<void> openItemMenu(WidgetTester tester, String line) async {
    await tester.longPress(menuLine(line));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400)); // 팝업 메뉴가 열리는 움직임
  }

  Future<void> tapItem(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, '확인'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
  }

  List<String> popupTexts(WidgetTester tester) => [
    for (final item in find.byWidgetPredicate((w) => w is PopupMenuItem).evaluate().map((e) => e.widget as PopupMenuItem)) ((item.child! as Text).data ?? ''),
  ];

  testWidgets('§5.11.12 길게 누르기 메뉴: 일반 목록 「고정」·「편집」·「보관」·「삭제」, 기본함 「고정」·「보관」(삭제 없음), 폴더·태그 「고정」·「이름 바꾸기」·「삭제」, 특수 목록 「고정」뿐', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.addList(listRow('l1', 'Work'));
      bed.harness.remote.tables['list_groups']!.add(tableRow('list_groups', 'g1', changedAt: '2026-11-10T08:00:05.000000+00:00', extra: {'name': 'Project', 'sort_order': 1.0}));
      bed.harness.remote.tables['tags']!.add(tableRow('tags', 'tg1', changedAt: '2026-11-10T08:00:06.000000+00:00', extra: {'name': 'home', 'color': null, 'sort_order': 1.0}));
    });
    await tester.tap(menuLine('태그'));
    await settle(tester);

    final expected = {
      'Work': ['고정', '편집', '보관', '삭제'],
      '기본함': ['고정', '보관'],
      'Project': ['고정', '이름 바꾸기', '삭제'],
      'home': ['고정', '이름 바꾸기', '삭제'],
      '오늘': ['고정'],
    };
    for (final entry in expected.entries) {
      await openItemMenu(tester, entry.key);
      expect(popupTexts(tester), entry.value, reason: entry.key);
      await tester.tapAt(const Offset(2, 2)); // 바깥을 눌러 닫는다
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
    }
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 A29 일반 목록 「보관」 → 확인 창에 spec 원본 설명 글자 그대로(곧은 작은따옴표, 끝 마침표 없음) → 확인 → 메뉴에서 사라지고 서버 is_closed', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.addList(listRow('l1', 'Work'));
      bed.harness.remote.addTask(taskIn('t1', 'l1', title: '일', start: '2026-11-10T00:00:00'));
    });
    expect(hasLine('Work'), isTrue);
    await openItemMenu(tester, 'Work');
    await tapItem(tester, '보관');

    expect(
      find.text("보관된 경우 이 목록은 왼쪽 패널에 표시되지 않는다. 이 목록에 있는 작업과 노트는 '모두' 및 기타 스마트 목록에 표시되지 않는다"),
      findsOneWidget,
    );
    await confirm(tester);

    expect(hasLine('Work'), isFalse);
    final server = bed.harness.remote.tables['lists']!.firstWhere((r) => r['id'] == 'l1');
    expect(server['is_closed'], isTrue);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 A29 보관 확인 창에서 취소하면 아무것도 바뀌지 않는다', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) => bed.harness.remote.addList(listRow('l1', 'Work')));
    await openItemMenu(tester, 'Work');
    await tapItem(tester, '보관');
    await tester.tap(find.text('취소'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(hasLine('Work'), isTrue);
    expect(bed.harness.remote.tables['lists']!.firstWhere((r) => r['id'] == 'l1')['is_closed'], isFalse);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 A29 기본함 「보관」 → 「기본 목록은 보관할 수 없습니다」 안내만, 기본함은 메뉴에 그대로', (tester) async {
    final bed = await openMenuApp(tester);
    await openItemMenu(tester, '기본함');
    await tapItem(tester, '보관');

    expect(find.text('기본 목록은 보관할 수 없습니다'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '확인'), findsNothing, reason: '확인 창 없이 안내만');
    expect(hasLine('기본함'), isTrue);
    await tester.pump(const Duration(seconds: 3));
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 R7 A30 하위 할 일이 있는 목록을 「삭제」 → 확인 → 메뉴에서 사라지고 할 일은 부모 연결이 끊긴 채 휴지통(받은편지함에 안 생김), 기본함에는 삭제가 없다', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.addList(listRow('l1', 'Work'));
      bed.harness.remote.addTask(taskIn('p', 'l1', title: '부모'));
      bed.harness.remote.addTask(taskIn('c', 'l1', title: '자식', parentId: 'p'));
      // 서버 R7: 부모 연결 끊기 → 할 일 휴지통 → 목록 지우기.
      bed.harness.remote.rpcHandlers['delete_list'] = (args) {
        final id = args['p_list_id'];
        for (final task in bed.harness.remote.tables['tasks']!.where((r) => r['list_id'] == id)) {
          task['parent_id'] = null;
          task['deleted_at'] ??= '2026-11-10T09:30:00.000000+00:00';
        }
        bed.harness.remote.tables['lists']!.removeWhere((r) => r['id'] == id);
        return {'deletedListId': id};
      };
    });
    await openItemMenu(tester, 'Work');
    await tapItem(tester, '삭제');
    expect(find.text('“Work” 목록을 삭제하시겠습니까?'), findsOneWidget);
    await confirm(tester);

    expect(hasLine('Work'), isFalse);
    final tasks = bed.harness.remote.tables['tasks']!;
    final c = tasks.firstWhere((r) => r['id'] == 'c');
    expect(c['deleted_at'], isNotNull);
    expect(c['parent_id'], isNull);
    expect(c['list_id'], 'l1', reason: '받은편지함으로 옮기지 않는다');
    expect(bed.harness.remote.tables['lists']!.where((r) => r['id'] == 'l1'), isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 보관한 목록은 메뉴에서 빠지고 그 목록의 오늘 할 일이 오늘 개수에서 빠진다 (A29 오늘·전체에서 빠짐)', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.addList(listRow('l1', 'Work'));
      bed.harness.remote.addTask(taskIn('t1', 'l1', title: '일', start: '2026-11-10T00:00:00'));
    });
    expect(countOf(tester, '오늘'), '1');
    await openItemMenu(tester, 'Work');
    await tapItem(tester, '보관');
    await confirm(tester);
    expect(countOf(tester, '오늘') == null || countOf(tester, '오늘') == '0', isTrue, reason: '보관한 목록의 할 일은 스마트 목록에서 빠진다');
    await closeApp(tester, bed);
  });
}
