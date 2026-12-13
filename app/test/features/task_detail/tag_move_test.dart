import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 태그 붙이기·떼기와 목록 이동 (spec §4.4, §5.11.11, 4B-1 계약 ITEM-151·152, A24·A25).
void main() {
  Finder inDetail(String text) => find.descendant(
    of: find.byType(TaskDetailView),
    matching: find.text(text),
  );

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
  }

  Finder tagField() =>
      find.descendant(of: semantics('태그'), matching: find.byType(TextField));

  Future<void> typeAndEnter(
    WidgetTester tester,
    Finder field,
    String text,
  ) async {
    await tester.enterText(field, text);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await settle(tester);
  }

  void seedTag(AppTestBed bed, String id, String name) {
    bed.harness.remote.tables['tags']!.add(
      tableRow(
        'tags',
        id,
        changedAt: '2026-11-10T08:00:03.000000+00:00',
        extra: {'name': name},
      ),
    );
  }

  List<Object?> serverTags(AppTestBed bed, String id) =>
      bed.harness.remote.serverTaskById(id)!['tags']! as List<Object?>;

  List<int> shape(WidgetTester tester, Finder editable) {
    final ids = <int>[];
    SemanticsNode? node = tester.getSemantics(editable);
    while (node != null) {
      ids.add(node.id);
      node = node.parent;
    }
    return ids;
  }

  group('§4.4 태그 입력 줄 (ITEM-151)', () {
    testWidgets(
      '입력 막대의 태그 아이콘을 누르면 입력 칸(힌트 「태그를 입력하세요」)이 열리고 이름을 넣고 Enter 하면 붙는다',
      (tester) async {
        final bed = await openChecklistApp(tester);
        await openRow(tester, '장보기');
        expect(semantics('태그'), findsNothing);
        await tapAt(tester, semantics('태그 입력'));
        expect(find.text('태그를 입력하세요'), findsOneWidget);
        await typeAndEnter(tester, tagField(), '  식품 ');
        expect(serverTags(bed, 't1'), ['식품']);
        expect(
          [for (final r in bed.harness.remote.tables['tags']!) r['name']],
          ['식품'],
          reason: '없는 이름은 태그를 만든다 (앞뒤 공백 제거)',
        );
        expect(semantics('태그 식품'), findsOneWidget);
        expect(inDetail('식품'), findsOneWidget);
        expect(tester.widget<TextField>(tagField()).controller!.text, '');
        await closeApp(tester, bed);
      },
    );

    testWidgets('기존 태그는 후보로 나오고 누르면 붙는다 (붙은 태그는 후보에서 빠진다)', (tester) async {
      final bed = await openChecklistApp(
        tester,
        seed: (bed) {
          seedTag(bed, 'g1', '장보기');
          seedTag(bed, 'g2', '집안일');
        },
      );
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('태그 입력'));
      expect(semantics('태그 후보 장보기'), findsOneWidget);
      expect(semantics('태그 후보 집안일'), findsOneWidget);
      await tapAt(tester, semantics('태그 후보 집안일'));
      expect(serverTags(bed, 't1'), ['집안일']);
      expect(semantics('태그 후보 집안일'), findsNothing);
      expect(semantics('태그 집안일'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('대소문자만 다른 이름은 같은 태그다: 「work」를 넣으면 기존 「Work」가 붙고 새 태그는 안 생긴다', (
      tester,
    ) async {
      final bed = await openChecklistApp(
        tester,
        seed: (bed) => seedTag(bed, 'g1', 'Work'),
      );
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('태그 입력'));
      await typeAndEnter(tester, tagField(), 'work');
      expect(serverTags(bed, 't1'), ['Work']);
      expect(bed.harness.remote.tables['tags']!.length, 1);
      await closeApp(tester, bed);
    });

    testWidgets('같은 이름을 다시 넣어도 두 번 붙지 않고, 빈 글자는 아무 일도 없다', (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('태그 입력'));
      await typeAndEnter(tester, tagField(), '식품');
      await typeAndEnter(tester, tagField(), '식품');
      await typeAndEnter(tester, tagField(), '   ');
      expect(serverTags(bed, 't1'), ['식품']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.1 A11 보관된 목록이면 태그 붙이기는 막히고 토스트가 뜬다', (tester) async {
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
      await tapAt(tester, semantics('태그 입력'));
      await typeAndEnter(tester, tagField(), '식품');
      expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsOneWidget);
      expect(serverTags(bed, 't1'), isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 A16 태그 칸에 글자를 하나씩 쳐도 입력 칸의 접근성 구조가 바뀌지 않는다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openChecklistApp(
        tester,
        seed: (bed) => seedTag(bed, 'g1', '장보기'),
      );
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('태그 입력'));
      final editable = find.descendant(
        of: tagField(),
        matching: find.byType(EditableText),
      );
      final before = shape(tester, editable);
      var text = '';
      for (final ch in ['가', '나', '다', '라']) {
        text += ch;
        await tester.enterText(tagField(), text);
        await tester.pump();
        expect(shape(tester, editable), before, reason: '「$text」를 친 뒤에도 같은 노드');
      }
      await tester.enterText(tagField(), '');
      await tester.pump();
      expect(shape(tester, editable), before, reason: '다 지워도 같은 노드');
      handle.dispose();
      await closeApp(tester, bed);
    });
  });

  group('§4.4 「태그 추가」 창 (ITEM-151)', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tapAt(tester, semantics('상세 더보기'));
      await tapAt(tester, find.text('태그'));
    }

    testWidgets('⋮ → 「태그」 → 창에 새 이름 칸·기존 태그 목록·취소·확인이 있고, 체크하고 확인하면 붙는다', (
      tester,
    ) async {
      final bed = await openChecklistApp(
        tester,
        seed: (bed) {
          seedTag(bed, 'g1', '장보기');
          seedTag(bed, 'g2', '집안일');
        },
      );
      await openRow(tester, '장보기');
      await openDialog(tester);
      expect(find.text('태그 추가'), findsOneWidget);
      expect(semantics('새 태그 이름'), findsWidgets);
      expect(semantics('태그 선택 장보기'), findsOneWidget);
      expect(find.text('취소'), findsOneWidget);
      expect(find.text('확인'), findsOneWidget);
      await tapAt(tester, semantics('태그 선택 집안일'));
      await tapAt(tester, find.text('확인'));
      expect(serverTags(bed, 't1'), ['집안일']);
      expect(find.text('태그 추가'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('붙은 태그는 창에서 체크가 되어 있고, 체크를 풀고 확인하면 떨어진다', (tester) async {
      final bed = await openChecklistApp(
        tester,
        seed: (bed) {
          seedTag(bed, 'g1', '장보기');
          bed.harness.remote.tables['tasks']!.firstWhere(
            (r) => r['id'] == 't1',
          )['tags'] = [
            '장보기',
          ];
        },
      );
      await openRow(tester, '장보기');
      expect(semantics('태그 장보기'), findsOneWidget);
      await openDialog(tester);
      final node = tester.getSemantics(semantics('태그 선택 장보기'));
      expect(node.flagsCollection.isChecked, CheckedState.isTrue);
      await tapAt(tester, semantics('태그 선택 장보기'));
      await tapAt(tester, find.text('확인'));
      expect(serverTags(bed, 't1'), isEmpty);
      expect(semantics('태그 장보기'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('새 이름을 쓰고 Enter 하면 새 태그가 만들어져 체크되고, 확인하면 붙는다', (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await openDialog(tester);
      final field = find.descendant(
        of: semantics('새 태그 이름'),
        matching: find.byType(TextField),
      );
      await typeAndEnter(tester, field, '급함');
      expect(semantics('태그 선택 급함'), findsOneWidget);
      await tapAt(tester, find.text('확인'));
      expect(serverTags(bed, 't1'), ['급함']);
      expect(
        [for (final r in bed.harness.remote.tables['tags']!) r['name']],
        ['급함'],
      );
      await closeApp(tester, bed);
    });

    testWidgets('취소하면 아무것도 바뀌지 않는다', (tester) async {
      final bed = await openChecklistApp(
        tester,
        seed: (bed) => seedTag(bed, 'g1', '장보기'),
      );
      await openRow(tester, '장보기');
      await openDialog(tester);
      await tapAt(tester, semantics('태그 선택 장보기'));
      await tapAt(tester, find.text('취소'));
      expect(serverTags(bed, 't1'), isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 A16 「새 태그 이름」 칸에 글자를 하나씩 쳐도 입력 칸의 접근성 구조가 바뀌지 않는다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await openDialog(tester);
      final field = find.descendant(
        of: semantics('새 태그 이름'),
        matching: find.byType(TextField),
      );
      final editable = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      final before = shape(tester, editable);
      var text = '';
      for (final ch in ['가', '나', '다']) {
        text += ch;
        await tester.enterText(field, text);
        await tester.pump();
        expect(shape(tester, editable), before, reason: '「$text」를 친 뒤에도 같은 노드');
      }
      await tester.enterText(field, '');
      await tester.pump();
      expect(shape(tester, editable), before);
      handle.dispose();
      await closeApp(tester, bed);
    });
  });

  group('§5.11.11 목록 이동 (ITEM-152)', () {
    Future<AppTestBed> openWithLists(
      WidgetTester tester, {
      int freeTasks = 99,
      void Function(AppTestBed bed)? more,
    }) => openChecklistApp(
      tester,
      freeTasks: freeTasks,
      seed: (bed) {
        bed.harness.remote
          ..addList(listRow('l1', '집', sortOrder: 1))
          ..addList(listRow('l2', '회사', sortOrder: 2))
          ..addList(listRow('lc', '지난 일', closed: true, sortOrder: 3));
        more?.call(bed);
      },
    );

    testWidgets('도구 막대의 목록 이름은 「목록 이동」 단추(값 = 지금 목록)이고, 누르면 「이동」 창이 열린다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openWithLists(tester);
      await openRow(tester, '장보기');
      expect(tester.getSemantics(semantics('목록 이동')).value, '기본함');
      await tapAt(tester, semantics('목록 이동'));
      expect(find.text('이동'), findsOneWidget);
      expect(semantics('이동 닫기'), findsOneWidget);
      expect(semantics('목록 검색'), findsWidgets);
      expect(semantics('목록 기본함'), findsOneWidget);
      expect(semantics('목록 집'), findsOneWidget);
      expect(semantics('목록 회사'), findsOneWidget);
      expect(semantics('목록 지난 일'), findsNothing, reason: '보관 목록은 목록에 없다');
      handle.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('지금 목록은 ✓ 로 표시되고 고를 수 없다 (눌러도 창이 안 닫힌다)', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openWithLists(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('목록 이동'));
      expect(find.byIcon(Icons.check), findsOneWidget);
      final node = tester.getSemantics(semantics('목록 기본함'));
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
      expect(node.flagsCollection.isEnabled, Tristate.isFalse);
      await tester.tap(semantics('목록 기본함'), warnIfMissed: false);
      await settle(tester);
      expect(find.text('이동'), findsOneWidget);
      expect(bed.harness.remote.updateCalls, isEmpty);
      handle.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('다른 목록을 고르면 옮겨지고(서버 list_id) 도구 막대의 이름이 바뀐다', (tester) async {
      final bed = await openWithLists(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('목록 이동'));
      await tapAt(tester, semantics('목록 집'));
      expect(find.text('이동'), findsNothing);
      expect(bed.harness.remote.serverTaskById('t1')!['list_id'], 'l1');
      expect(inDetail('집'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('검색 칸에 글자를 넣으면 이름에 들어 있는 목록만 남는다', (tester) async {
      final bed = await openWithLists(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('목록 이동'));
      final field = find.descendant(
        of: semantics('목록 검색'),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, '회');
      await tester.pump();
      await settle(tester);
      expect(semantics('목록 회사'), findsOneWidget);
      expect(semantics('목록 집'), findsNothing);
      expect(semantics('목록 기본함'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('폴더 아래 목록도 나오고 고를 수 있다', (tester) async {
      final bed = await openWithLists(
        tester,
        more: (bed) {
          bed.harness.remote.tables['list_groups']!.add(
            tableRow(
              'list_groups',
              'g1',
              changedAt: '2026-11-10T08:00:04.000000+00:00',
              extra: {'name': '업무'},
            ),
          );
          bed.harness.remote.addList({
            ...listRow('l3', '프로젝트', sortOrder: 4),
            'group_id': 'g1',
          });
        },
      );
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('목록 이동'));
      expect(find.text('업무'), findsOneWidget);
      await tapAt(tester, semantics('목록 프로젝트'));
      expect(bed.harness.remote.serverTaskById('t1')!['list_id'], 'l3');
      await closeApp(tester, bed);
    });

    testWidgets('「이동 닫기」는 아무것도 옮기지 않고 창을 닫는다', (tester) async {
      final bed = await openWithLists(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('목록 이동'));
      await tapAt(tester, semantics('이동 닫기'));
      expect(find.text('이동'), findsNothing);
      expect(bed.harness.remote.updateCalls, isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets(
      '§4.1 대상 목록이 무료 한도(99)에 닿아 있으면 안내 토스트 「…최대 999개의 할 일…」이고 옮기지 않는다',
      (tester) async {
        final bed = await openWithLists(
          tester,
          freeTasks: 3,
          more: (bed) {
            for (var i = 0; i < 3; i++) {
              bed.harness.remote.addTask(
                taskIn('f$i', 'l1', title: '채움$i', sortOrder: i + 10.0),
              );
            }
          },
        );
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('목록 이동'));
        await tapAt(tester, semantics('목록 집'));
        expect(
          inDetail('죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 999개의 할 일을 추가하세요.'),
          findsOneWidget,
        );
        expect(
          bed.harness.remote.serverTaskById('t1')!['list_id'],
          SyncHarness.inboxId,
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets('하위 할 일이 있으면 함께 옮겨진다 (Q105)', (tester) async {
      final bed = await openWithLists(
        tester,
        more: (bed) => bed.harness.remote.addTask(
          taskIn('t4', SyncHarness.inboxId, title: '하위', parentId: 't1'),
        ),
      );
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('목록 이동'));
      await tapAt(tester, semantics('목록 집'));
      expect(bed.harness.remote.serverTaskById('t1')!['list_id'], 'l1');
      expect(bed.harness.remote.serverTaskById('t4')!['list_id'], 'l1');
      await closeApp(tester, bed);
    });

    testWidgets('§5.1 A11 휴지통의 할 일은 이동도 막힌다 (창이 열리지 않는다)', (tester) async {
      final bed = await openWithLists(tester);
      await openRow(tester, '장보기');
      final row = bed.harness.remote.tables['tasks']!.firstWhere(
        (JsonRow r) => r['id'] == 't1',
      );
      row
        ..['deleted_at'] = bed.harness.remote.nowText
        ..['version'] = (row['version']! as int) + 1
        ..['changed_at'] = bed.harness.remote.nowText;
      await tester.runAsync(() => bed.harness.engine.pull());
      await settle(tester);
      await tapAt(tester, semantics('목록 이동'));
      expect(find.text('이동'), findsNothing);
      expect(inDetail('휴지통의 작업은 편집할 수 없습니다.'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 A16 「목록 검색」 칸에 글자를 하나씩 쳐도 입력 칸의 접근성 구조가 바뀌지 않는다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openWithLists(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('목록 이동'));
      final field = find.descendant(
        of: semantics('목록 검색'),
        matching: find.byType(TextField),
      );
      final editable = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      final before = shape(tester, editable);
      var text = '';
      for (final ch in ['집', '회', '사']) {
        text += ch;
        await tester.enterText(field, text);
        await tester.pump();
        expect(shape(tester, editable), before, reason: '「$text」를 친 뒤에도 같은 노드');
      }
      await tester.enterText(field, '');
      await tester.pump();
      expect(shape(tester, editable), before);
      handle.dispose();
      await closeApp(tester, bed);
    });
  });
}
