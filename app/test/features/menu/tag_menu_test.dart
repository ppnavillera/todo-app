import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';

/// 태그 만들기·중복 막기·이름 바꾸기·지우기 (spec §4.4, 00 §5.2 R12, Q88, 4A-2 계약 A32·A33·ITEM-129·130).
void main() {
  Future<void> pump400(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
  }


  /// 서버 R12 의 요지를 가짜 서버에 옮긴다: 태그 행 이름과 할 일의 태그 배열을 바꾸고 행을 바뀐 것으로 올린다.
  void serverTagRpcs(AppTestBed bed) {
    final remote = bed.harness.remote;
    void touch(Map<String, Object?> row) => row
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = '2026-11-10T09:40:00.000000+00:00';
    remote.rpcHandlers['rename_tag'] = (args) {
      final from = args['p_name']! as String;
      final to = args['p_new_name']! as String;
      for (final row in remote.tables['tags']!.where((r) => r['name'] == from)) {
        row['name'] = to;
        touch(row);
      }
      for (final row in remote.tables['tasks']!.where((r) => (r['tags']! as List).contains(from))) {
        row['tags'] = [for (final t in row['tags']! as List) t == from ? to : t];
        touch(row);
      }
      return null;
    };
    remote.rpcHandlers['delete_tag'] = (args) {
      final name = args['p_name']! as String;
      remote.tables['tags']!.removeWhere((r) => r['name'] == name);
      for (final row in remote.tables['tasks']!.where((r) => (r['tags']! as List).contains(name))) {
        row['tags'] = [for (final t in row['tags']! as List) if (t != name) t];
        touch(row);
      }
      return null;
    };
  }

  Future<void> openNewTag(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('추가'));
    await settle(tester);
    await tester.tap(find.text('새로 만들기'));
    await settle(tester);
    await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')));
    await pump400(tester);
  }

  testWidgets('§4.4 A32 태그 「 Work 」 → 「Work」 로 저장되고(앞뒤 공백 제거) 태그 줄 아래에 보인다', (tester) async {
    final bed = await openMenuApp(tester);
    await openNewTag(tester);
    await tester.enterText(find.byType(TextField), ' Work ');
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await pump400(tester);

    await tester.tap(menuLine('태그'));
    await settle(tester);
    expect(hasLine('Work'), isTrue);
    expect(bed.harness.remote.insertedRows.where((e) => e.table == 'tags').single.row['name'], 'Work');
    await closeApp(tester, bed);
  });

  testWidgets('§4.4 A32 「work」 는 이미 있는 「Work」 와 같은 태그라 막히고 안내가 보인다 (창은 그대로, 서버 행 1개, 메뉴에 1개)', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.tables['tags']!.add(tableRow('tags', 'tg1', changedAt: '2026-11-10T08:00:06.000000+00:00', extra: {'name': 'Work', 'color': null, 'sort_order': 1.0}));
    });
    await openNewTag(tester);
    await tester.enterText(find.byType(TextField), 'work');
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await pump400(tester);

    expect(find.text('이미 있는 태그 이름입니다.'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget, reason: '창이 그대로다');
    expect(bed.harness.remote.insertedRows.where((e) => e.table == 'tags'), isEmpty);
    expect(bed.harness.remote.tables['tags'], hasLength(1));
    await tester.tap(find.text('취소'));
    await pump400(tester);
    await tester.tap(menuLine('태그'));
    await settle(tester);
    expect(menuLine('Work'), findsOneWidget);
    expect(menuLine('work'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§4.4 A32 INPUT 이 접근성 이름 「이름」을 가진다 (감싼 노드 + 입력 칸 자신)', (tester) async {
    final bed = await openMenuApp(tester);
    await openNewTag(tester);
    final field = tester.getSemantics(find.descendant(of: find.byType(TextField), matching: find.byType(EditableText)));
    expect(field.label, contains('이름'));
    expect(find.bySemanticsLabel('이름'), findsWidgets);
    await closeApp(tester, bed);
  });

  testWidgets('§4.4 Q88 A33 태그 이름 바꾸기: 길게 누르기 → 「이름 바꾸기」 → 현재 이름이 채워진 창 → 새 이름 저장, 같은 이름(대소문자 무시)은 막는다', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.tables['tags']!.addAll([
        tableRow('tags', 'tg1', changedAt: '2026-11-10T08:00:06.000000+00:00', extra: {'name': 'Work', 'color': null, 'sort_order': 1.0}),
        tableRow('tags', 'tg2', changedAt: '2026-11-10T08:00:07.000000+00:00', extra: {'name': 'home', 'color': null, 'sort_order': 2.0}),
      ]);
      bed.harness.remote.addTask(taskIn('t1', 'list-inbox', title: '일', tags: ['Work']));
      serverTagRpcs(bed);
    });
    await tester.tap(menuLine('태그'));
    await settle(tester);
    await tester.longPress(menuLine('Work'));
    await pump400(tester);
    await tester.tap(find.text('이름 바꾸기'));
    await pump400(tester);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Work');

    await tester.enterText(find.byType(TextField), 'HOME');
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await pump400(tester);
    expect(find.text('이미 있는 태그 이름입니다.'), findsOneWidget, reason: '다른 태그 home 과 대소문자만 다르다');

    await tester.enterText(find.byType(TextField), ' Job ');
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await pump400(tester);

    expect(hasLine('Job'), isTrue);
    expect(hasLine('Work'), isFalse);
    expect(bed.harness.remote.rpcCalls.singleWhere((c) => c.name == 'rename_tag').args, {'p_name': 'Work', 'p_new_name': 'Job'});
    final task = await tester.runAsync(() => bed.harness.store.getRow('tasks', 't1'));
    expect(task!['tags'], ['Job']);
    await closeApp(tester, bed);
  });

  testWidgets('§4.4 R12 A33 태그 「삭제」 → 확인 → 줄이 사라지고 할 일에서 태그가 빠진다', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.tables['tags']!.add(tableRow('tags', 'tg1', changedAt: '2026-11-10T08:00:06.000000+00:00', extra: {'name': 'Work', 'color': null, 'sort_order': 1.0}));
      bed.harness.remote.addTask(taskIn('t1', 'list-inbox', title: '일', tags: ['Work']));
      serverTagRpcs(bed);
    });
    await tester.tap(menuLine('태그'));
    await settle(tester);
    await tester.longPress(menuLine('Work'));
    await pump400(tester);
    await tester.tap(find.text('삭제').last);
    await pump400(tester);
    expect(find.text('“Work” 태그를 삭제하시겠습니까?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '확인'));
    await pump400(tester);

    expect(hasLine('Work'), isFalse);
    expect(bed.harness.remote.rpcCalls.singleWhere((c) => c.name == 'delete_tag').args, {'p_name': 'Work'});
    final task = await tester.runAsync(() => bed.harness.store.getRow('tasks', 't1'));
    expect(task!['tags'], isEmpty);
    await closeApp(tester, bed);
  });
}
