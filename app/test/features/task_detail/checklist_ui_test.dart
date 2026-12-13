import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 체크리스트 항목: 더하기·체크·진행률·체크한 항목 아래로·420ms 갱신 지연·마지막 항목 → 부모 완료·한도
/// (spec §5.5, §5.11.5, §5.11.9, 4B-1 계약 ITEM-147~149, A20·A21).
void main() {
  Finder inDetail(String text) => find.descendant(
    of: find.byType(TaskDetailView),
    matching: find.text(text),
  );

  Duration d(int milliseconds) => Duration(milliseconds: milliseconds);

  Future<void> tapName(WidgetTester tester, String name) async {
    await tester.tap(semantics(name).first);
    await settle(tester);
  }

  Future<void> openChecklist(
    WidgetTester tester,
    AppTestBed bed, {
    String title = '준비물',
  }) async {
    await openRow(tester, title);
  }

  Future<AppTestBed> open(
    WidgetTester tester, {
    List<String> items = const ['우유', '빵', '달걀'],
    Set<int> done = const {},
    int freeItems = 19,
    bool pro = false,
    void Function(AppTestBed bed)? more,
  }) async {
    final bed = await openChecklistApp(
      tester,
      freeItems: freeItems,
      pro: pro,
      size: const Size(500, 1400),
      seed: (bed) {
        seedChecklistTask(bed, 'c1', '준비물', items, done: done);
        more?.call(bed);
      },
    );
    await openChecklist(tester, bed);
    return bed;
  }

  List<String> serverItems(AppTestBed bed) => [
    for (final r in bed.harness.remote.tables['checklist_items']!)
      if (r['task_id'] == 'c1' && r['deleted_at'] == null) '${r['title']}',
  ];

  Future<void> typeAndEnter(
    WidgetTester tester,
    Finder field,
    String text,
  ) async {
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await settle(tester);
  }

  testWidgets(
    '§5.5 ITEM-147 항목 추가 칸에 쓰고 Enter 를 치면 맨 아래 항목이 더해지고 칸은 비며 서버에 간다',
    (tester) async {
      final bed = await open(tester);
      expect(itemTitles(tester), ['우유', '빵', '달걀']);
      await typeAndEnter(tester, itemFields.last, '두부');
      expect(itemTitles(tester), ['우유', '빵', '달걀', '두부']);
      expect(tester.widget<TextField>(itemFields.last).controller!.text, '');
      expect(serverItems(bed), ['우유', '빵', '달걀', '두부']);
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.5 ITEM-147 빈 글자(공백뿐)는 항목이 되지 않는다', (tester) async {
    final bed = await open(tester);
    await typeAndEnter(tester, itemFields.last, '   ');
    expect(itemTitles(tester), ['우유', '빵', '달걀']);
    expect(serverItems(bed), ['우유', '빵', '달걀']);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 ITEM-147 항목 제목을 고치고 칸을 벗어나면 저장되고, 다 지우면 항목이 사라진다 (Q110)', (
    tester,
  ) async {
    final bed = await open(tester);
    await tester.tap(itemFields.first);
    await tester.pump();
    await tester.enterText(itemFields.first, '두유');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await settle(tester);
    expect(serverItems(bed), ['두유', '빵', '달걀']);

    await tester.tap(itemFields.at(1));
    await tester.pump();
    await tester.enterText(itemFields.at(1), '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await settle(tester);
    expect(itemTitles(tester), ['두유', '달걀']);
    expect(serverItems(bed), ['두유', '달걀']);
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.5 ITEM-147 항목을 체크하면 진행률이 33% 가 되고 체크한 항목은 아래로 연한 글자로 간다 (저장 순서는 그대로)',
    (tester) async {
      final bed = await open(tester);
      expect(inDetail('0%'), findsOneWidget);
      await tapName(tester, '우유 체크');
      expect(inDetail('33%'), findsOneWidget);
      expect(itemTitles(tester), ['빵', '달걀', '우유']);
      expect(semantics('우유 체크 해제'), findsWidgets);
      final stored = bed.harness.remote.serverRow('checklist_items', 'c1-i0')!;
      expect(stored['is_checked'], true);
      expect(
        bed.harness.remote.serverRow('checklist_items', 'c1-i0')!['sort_order'],
        1.0,
        reason: '저장 순서는 그대로',
      );
      expect(bed.harness.remote.serverTaskById('c1')!['progress'], 33);
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    '§5.11.5 ITEM-148 체크를 풀면 420ms 뒤에야 목록·진행률이 갱신된다 (419ms 는 아직 이전 모습)',
    (tester) async {
      final bed = await open(tester, done: {0});
      expect(itemTitles(tester), ['빵', '달걀', '우유']);
      expect(inDetail('33%'), findsOneWidget);
      await tapName(tester, '우유 체크 해제');
      expect(itemTitles(tester), ['빵', '달걀', '우유'], reason: '바로는 이전 순서');
      expect(inDetail('33%'), findsOneWidget, reason: '바로는 이전 진행률');
      await advanceApp(tester, bed, d(419));
      expect(itemTitles(tester), ['빵', '달걀', '우유']);
      expect(inDetail('33%'), findsOneWidget);
      await advanceApp(tester, bed, d(1));
      expect(itemTitles(tester), ['우유', '빵', '달걀']);
      expect(inDetail('0%'), findsOneWidget);
      expect(
        bed.harness.remote.serverRow('checklist_items', 'c1-i0')!['is_checked'],
        false,
        reason: '서버 쓰기는 420ms 를 기다리지 않는다',
      );
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.5 ITEM-148 마지막 항목을 체크하면 부모 할 일이 완료된다', (tester) async {
    final bed = await open(tester, items: ['우유', '빵'], done: {0});
    await tapName(tester, '빵 체크');
    expect(bed.harness.remote.serverTaskById('c1')!['status'], isNot('open'));
    expect(bed.harness.remote.serverTaskById('c1')!['progress'], 100);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 ITEM-148 완료된 부모의 항목을 풀면 부모가 먼저 미완료로 돌아온다', (tester) async {
    final bed = await open(tester, items: ['우유', '빵'], done: {0});
    await tapName(tester, '빵 체크');
    expect(bed.harness.remote.serverTaskById('c1')!['status'], isNot('open'));
    await tapName(tester, '빵 체크 해제');
    await advanceApp(tester, bed, d(500));
    expect(bed.harness.remote.serverTaskById('c1')!['status'], 'open');
    expect(
      bed.harness.remote.serverRow('checklist_items', 'c1-i1')!['is_checked'],
      false,
    );
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.9 ITEM-149 무료 한도에 닿은 체크리스트에 항목을 더하면 안내 토스트, 칸의 글은 그대로', (
    tester,
  ) async {
    final bed = await open(tester, items: ['우유', '빵'], freeItems: 2);
    await typeAndEnter(tester, itemFields.last, '두부');
    expect(
      inDetail(
        '죄송합니다. 하위 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 할일마다 최대 199개의 하위 할일을 추가하세요.',
      ),
      findsOneWidget,
    );
    expect(itemTitles(tester), ['우유', '빵']);
    expect(tester.widget<TextField>(itemFields.last).controller!.text, '두부');
    expect(serverItems(bed), ['우유', '빵']);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.9 ITEM-149 Pro 는 같은 개수에서도 더해진다', (tester) async {
    final bed = await open(tester, items: ['우유', '빵'], freeItems: 2, pro: true);
    await typeAndEnter(tester, itemFields.last, '두부');
    expect(itemTitles(tester), ['우유', '빵', '두부']);
    await closeApp(tester, bed);
  });

  testWidgets('§5.1 A11 보관된 목록에서는 항목 체크·추가 시도가 막힌다', (tester) async {
    final bed = await open(tester);
    final row = bed.harness.remote.tables['lists']!.firstWhere(
      (r) => r['id'] == 'list-inbox',
    );
    row
      ..['is_closed'] = true
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(() => bed.harness.engine.pull());
    await settle(tester);
    await tapName(tester, '우유 체크');
    expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsOneWidget);
    expect(
      bed.harness.remote.serverRow('checklist_items', 'c1-i0')!['is_checked'],
      false,
    );
    await closeApp(tester, bed);
  });

  testWidgets(
    '§7.1 A11 당겨오기 전에 서버가 보관한 목록이면 체크는 거절되어 되돌아오고 같은 토스트가 뜬다 (R9 LIST_CLOSED)',
    (tester) async {
      final bed = await open(tester);
      final row = bed.harness.remote.tables['lists']!.firstWhere(
        (r) => r['id'] == 'list-inbox',
      );
      row
        ..['is_closed'] = true
        ..['version'] = (row['version']! as int) + 1
        ..['changed_at'] = bed.harness.remote.nowText;
      await tapName(tester, '우유 체크');
      await advanceApp(tester, bed, d(300));
      expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsOneWidget);
      expect(itemTitles(tester), ['우유', '빵', '달걀'], reason: '되돌아온 순서');
      expect(inDetail('0%'), findsOneWidget);
      await closeApp(tester, bed);
    },
  );

  List<int> shape(WidgetTester tester, Finder editable) {
    final ids = <int>[];
    SemanticsNode? node = tester.getSemantics(editable);
    while (node != null) {
      ids.add(node.id);
      node = node.parent;
    }
    return ids;
  }

  testWidgets(
    '§5.2 A16 항목 제목·항목 추가 칸에 글자를 하나씩 쳐도 입력 칸의 접근성 구조(노드 번호·부모 줄)가 바뀌지 않는다',
    (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await open(tester);
      Finder editableOf(int index) => find.descendant(
        of: itemFields.at(index),
        matching: find.byType(EditableText),
      );
      // 항목 추가 칸(3)을 먼저, 그다음 첫 항목 제목(0). 빈 항목은 칸을 벗어나면 삭제되므로(Q110) 마지막에 지우지 않는다.
      for (final (index, base, clear) in [(3, '', true), (0, '우유', false)]) {
        final before = shape(tester, editableOf(index));
        var text = base;
        for (final ch in ['가', '나', '다', '라']) {
          text += ch;
          await tester.enterText(itemFields.at(index), text);
          await tester.pump();
          expect(
            shape(tester, editableOf(index)),
            before,
            reason: '$index 번 칸에 「$text」를 친 뒤에도 같은 노드',
          );
        }
        if (clear) {
          await tester.enterText(itemFields.at(index), '');
          await tester.pump();
          expect(
            shape(tester, editableOf(index)),
            before,
            reason: '$index 번 칸을 다 지워도 같은 노드',
          );
        }
      }
      handle.dispose();
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    '§5.5 접근성 이름: 항목 체크는 「{제목} 체크」·「{제목} 체크 해제」, 칸은 「항목 제목」·「항목 추가」',
    (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await open(tester, done: {1});
      expect(semantics('우유 체크'), findsWidgets);
      expect(semantics('빵 체크 해제'), findsWidgets);
      expect(semantics('항목 제목'), findsWidgets);
      expect(semantics('항목 추가'), findsWidgets);
      handle.dispose();
      await closeApp(tester, bed);
    },
  );
}
