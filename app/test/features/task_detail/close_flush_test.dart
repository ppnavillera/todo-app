import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/task_detail/checklist_section.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 상세를 닫거나 벗어날 때 치던 글 (spec §5.2·§5.5, 3C 후속 S18·P3, 사람 결정 2026-12-24).
/// 모든 시험은 Enter 를 보내지 않고 친 채로 벗어난다. 기대 = 저장된다.
void main() {
  Future<void> pause(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await pause(tester);
  }

  /// `c1` 「준비물」(항목 우유·빵)과 그 하위 `c2` 「작은 것」(항목 못).
  Future<AppTestBed> open(
    WidgetTester tester, {
    Size size = const Size(500, 1400),
    String row = '준비물',
    int freeItems = 19,
  }) async {
    final bed = await openChecklistApp(
      tester,
      size: size,
      freeItems: freeItems,
      seed: (bed) {
        bed.harness.remote.installPurgeTasks();
        seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']);
        seedChecklistTask(bed, 'c2', '작은 것', ['못']);
        bed.harness.remote.serverTaskById('c2')!['parent_id'] = 'c1';
      },
    );
    await openRow(tester, row);
    return bed;
  }

  List<String> serverItems(AppTestBed bed, [String taskId = 'c1']) => [
    for (final r in bed.harness.remote.tables['checklist_items']!)
      if (r['task_id'] == taskId && r['deleted_at'] == null) '${r['title']}',
  ];

  Map<String, Object?> serverTask(AppTestBed bed, String id) =>
      bed.harness.remote.serverTaskById(id)!;

  /// 칸에 포커스를 주고 글을 친다. Enter 는 보내지 않는다.
  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
    await settle(tester);
  }

  const panel = Size(1400, 900);

  group('§5.5 S18 치던 항목 제목', () {
    testWidgets('§5.5 S18-a 패널에서 Esc 로 닫으면 저장된다', (tester) async {
      final bed = await open(tester, size: panel);
      await type(tester, itemFields.first, '두유');
      await pressEscape(tester);
      await pause(tester);
      expect(detailRoot, findsNothing);
      expect(serverItems(bed), ['두유', '빵']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 S18-b 하위 할 일 줄을 누르면(터치) 저장된다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '두유');
      await tester.ensureVisible(semantics('하위 작은 것 열기'));
      await tapAt(tester, semantics('하위 작은 것 열기'));
      expect(serverItems(bed), ['두유', '빵']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.4 S18-c 「텍스트로」를 누르면 새 제목이 본문에 들어간다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '두유');
      await tapAt(tester, semantics('텍스트로 변환'));
      expect('${serverTask(bed, 'c1')['content']}', contains('두유'));
      expect('${serverTask(bed, 'c1')['content']}', isNot(contains('우유')));
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 S18-d 하위 단계에서 ← 로 돌아가면 저장된다', (tester) async {
      final bed = await open(tester);
      await tester.ensureVisible(semantics('하위 작은 것 열기'));
      await tapAt(tester, semantics('하위 작은 것 열기'));
      await type(tester, itemFields.first, '나사');
      await tapAt(tester, semantics('상세 뒤로'));
      expect(serverItems(bed, 'c2'), ['나사']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 S18-d 하위 단계에서 시스템 뒤로가기를 누르면 저장된다', (tester) async {
      final bed = await open(tester);
      await tester.ensureVisible(semantics('하위 작은 것 열기'));
      await tapAt(tester, semantics('하위 작은 것 열기'));
      await type(tester, itemFields.first, '나사');
      await tester.binding.handlePopRoute();
      await pause(tester);
      expect(serverItems(bed, 'c2'), ['나사']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 S18-e 패널에서 다른 행을 누르면(터치) 저장된다', (tester) async {
      final bed = await open(tester, size: panel);
      await type(tester, itemFields.first, '두유');
      await tapAt(tester, semantics('책 반납 열기'));
      expect(serverItems(bed), ['두유', '빵']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 S18-e 패널의 닫기 단추를 누르면(터치) 저장된다', (tester) async {
      final bed = await open(tester, size: panel);
      await type(tester, itemFields.first, '두유');
      await tapAt(tester, semantics('상세 닫기'));
      expect(serverItems(bed), ['두유', '빵']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 S18-f 커서만 두고 다른 기기가 이름을 바꾸면 옛 이름으로 덮지 않는다', (
      tester,
    ) async {
      final bed = await open(tester);
      await tester.tap(itemFields.first);
      await tester.pump();
      final row = bed.harness.remote.serverRow('checklist_items', 'c1-i0')!;
      row
        ..['title'] = '남이 바꿈'
        ..['version'] = 2
        ..['changed_at'] = '2026-11-10T09:00:30.000000+00:00';
      await tester.runAsync(() => bed.harness.engine.pull());
      await pause(tester);
      expect(
        tester.widget<TextField>(itemFields.first).controller!.text,
        '남이 바꿈',
        reason: '고치지 않은 칸은 커서가 있어도 새 이름을 보인다',
      );
      await tester.tap(detailTitleField);
      await pause(tester);
      expect(serverItems(bed), ['남이 바꿈', '빵']);
      expect(
        bed.harness.remote.updateCalls.where(
          (c) => c.table == 'checklist_items',
        ),
        isEmpty,
      );
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 ITEM-147 Enter 없이 다른 칸으로 옮기면 저장된다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '두유');
      await tapAt(tester, detailTitleField);
      expect(serverItems(bed), ['두유', '빵']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 S18-g 뒤로 갔다 돌아와 원래 이름으로 되돌려 쳐도 저장된다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '두유');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await pause(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await type(tester, itemFields.first, '우유');
      await tapAt(tester, detailTitleField);
      expect(serverItems(bed), ['우유', '빵']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 S18-g 항목 제목을 비운 채 앱이 뒤로 가면 지우지 않고, 칸을 벗어나면 지운다', (
      tester,
    ) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵']);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tapAt(tester, detailTitleField);
      expect(serverItems(bed), ['빵']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 S18-g 치던 중 앱이 뒤로 가면(paused) 저장된다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '두유');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await pause(tester);
      expect(serverItems(bed), ['두유', '빵']);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 S18-g 치던 제목·본문도 앱이 뒤로 가면 저장된다', (tester) async {
      final bed = await open(tester);
      await type(tester, detailTitleField, '새 제목');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await pause(tester);
      expect(serverTask(bed, 'c1')['title'], '새 제목');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await closeApp(tester, bed);
    });
  });

  group('§5.2 S18-h 대조: 시트에서 닫는 길', () {
    final ways = <String, Future<void> Function(WidgetTester)>{
      'Esc': (t) => pressEscape(t),
      '가림막': (t) => t.tapAt(const Offset(250, 40)),
      '뒤로가기': (t) => t.binding.handlePopRoute(),
      '끌어 닫기': (t) => t.drag(
        find.byKey(const Key('detail-drag-strip')),
        const Offset(0, 900),
      ),
    };
    for (final MapEntry(key: name, value: close) in ways.entries) {
      testWidgets('§5.2 S18-h $name: 치던 항목·제목·본문이 저장된다', (tester) async {
        final bed = await open(tester);
        await type(tester, detailTitleField, '새 제목');
        await type(tester, detailBodyField, '새 본문');
        await type(tester, itemFields.first, '두유');
        await close(tester);
        await pause(tester);
        await pause(tester);
        expect(detailRoot, findsNothing);
        expect(serverItems(bed), ['두유', '빵']);
        expect(serverTask(bed, 'c1')['title'], '새 제목');
        expect(serverTask(bed, 'c1')['content'], '새 본문');
        await closeApp(tester, bed);
      });
    }

    testWidgets('§5.5 S18-h 비운 채 Esc 로 닫으면 항목이 지워진다 (Q110)', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '');
      await pressEscape(tester);
      await pause(tester);
      expect(serverItems(bed), ['빵']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 S18-h Enter 뒤 포커스를 옮겨도 수정은 한 번만 나간다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '두유');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await pause(tester);
      await tester.tap(detailTitleField);
      await pause(tester);
      expect(
        bed.harness.remote.updateCalls.where(
          (c) => c.table == 'checklist_items',
        ),
        hasLength(1),
      );
      await closeApp(tester, bed);
    });
  });

  group('§5.5 「항목 추가」 줄에서 더하는 동안', () {
    Widget section(String task, Future<bool> Function(String) onAdd) =>
        MaterialApp(
          home: Material(
            child: ChecklistSection(
              key: ValueKey(task),
              drafts: ChecklistDrafts(),
              items: const [],
              onToggle: (_, _) {},
              onRename: (_, _, _) {},
              onAdd: onAdd,
              formatter: FilteringTextInputFormatter.singleLineFormatter,
            ),
          ),
        );

    testWidgets('§5.5 ITEM-147 다른 할 일로 바뀌어도 오류가 나지 않는다', (tester) async {
      final done = Completer<bool>();
      await tester.pumpWidget(section('a', (_) => done.future));
      await tester.enterText(find.byType(TextField), '두부');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pumpWidget(section('b', (_) async => true));
      done.complete(true);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('§5.5 ITEM-147 그 사이에 친 다음 글은 칸에 남는다', (tester) async {
      final done = Completer<bool>();
      await tester.pumpWidget(section('a', (_) => done.future));
      await tester.enterText(find.byType(TextField), '두부');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.enterText(find.byType(TextField), '콩');
      done.complete(true);
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '콩',
      );
    });
  });

  group('§5.5 P3 「항목 추가」 줄에 치고 Enter 없이 닫기', () {
    testWidgets('§5.5 P3 닫으면 항목으로 더한다 (시트 Esc)', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.last, '두부');
      await pressEscape(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵', '두부']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 P3 하위 단계에서 ← 로 돌아가도 더한다', (tester) async {
      final bed = await open(tester);
      await tester.ensureVisible(semantics('하위 작은 것 열기'));
      await tapAt(tester, semantics('하위 작은 것 열기'));
      await type(tester, itemFields.last, '끈');
      await tapAt(tester, semantics('상세 뒤로'));
      expect(serverItems(bed, 'c2'), ['못', '끈']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.4 P3 「텍스트로」를 누르면 치던 새 항목도 본문에 들어간다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.last, '두부');
      await tapAt(tester, semantics('텍스트로 변환'));
      expect('${serverTask(bed, 'c1')['content']}', contains('두부'));
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 P3 공백만 있으면 더하지 않는다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.last, '   ');
      await pressEscape(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵']);
      expect(bed.harness.remote.insertedRows, isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.9 P3 한도에 걸리면 안내를 띄우고 글은 칸에 남는다 (다시 열어도)', (
      tester,
    ) async {
      final bed = await open(tester, size: panel, freeItems: 2);
      await type(tester, itemFields.last, '두부');
      await tapAt(tester, semantics('책 반납 열기'));
      expect(serverItems(bed), ['우유', '빵']);
      expect(
        find.textContaining('하위 할일의 개수 제한에 도달했습니다'),
        findsOneWidget,
        reason: '한도 안내',
      );
      await tapAt(tester, semantics('준비물 열기'));
      expect(tester.widget<TextField>(itemFields.last).controller!.text, '두부');
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.9 P3 한도에 걸린 채 「텍스트로」를 누르면 바꾸지 않고 글이 칸에 남는다', (
      tester,
    ) async {
      final bed = await open(tester, freeItems: 2);
      await type(tester, itemFields.last, '두부');
      await tapAt(tester, semantics('텍스트로 변환'));
      expect(serverTask(bed, 'c1')['kind'], 'checklist');
      expect(tester.widget<TextField>(itemFields.last).controller!.text, '두부');
      await closeApp(tester, bed);
    });
  });

  group('§5.5 「항목 추가」 줄과 앱이 뒤로 갈 때 (사람 결정 2026-12-24)', () {
    void life(WidgetTester tester, List<AppLifecycleState> states) {
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    /// 안드로이드가 내는 순서 그대로: 가려질 때와 돌아올 때.
    void hide(WidgetTester tester) => life(tester, const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    void show(WidgetTester tester) => life(tester, const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    String addText(WidgetTester tester) =>
        tester.widget<TextField>(itemFields.last).controller!.text;

    testWidgets('§5.5 가려지면(paused) 항목으로 더하고, 돌아오면 칸은 비고 목록에 보인다', (
      tester,
    ) async {
      final bed = await open(tester);
      await type(tester, itemFields.last, '두부');
      hide(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵', '두부']);
      show(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵', '두부']);
      expect(addText(tester), '');
      expect(
        tester.widgetList<TextField>(itemFields).map((f) => f.controller!.text),
        contains('두부'),
      );
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 hidden 만 와도 더한다 (웹의 탭 숨김)', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.last, '두부');
      life(tester, const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵', '두부']);
      expect(addText(tester), '');
      life(tester, const [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 inactive(알림창·권한 창)로는 아무것도 더하거나 저장하지 않는다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.first, '두유');
      await type(tester, detailTitleField, '새 제목');
      // 제목 칸으로 옮기며 항목 제목은 저장된다. 그 뒤에 새 항목 줄에 친다.
      await type(tester, itemFields.last, '두부');
      life(tester, const [AppLifecycleState.inactive]);
      await tester.pump(const Duration(milliseconds: 50));
      await settle(tester);
      expect(serverItems(bed), ['두유', '빵']);
      expect(addText(tester), '두부');
      life(tester, const [AppLifecycleState.resumed]);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 공백만 있으면 더하지 않는다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.last, '   ');
      hide(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵']);
      expect(bed.harness.remote.insertedRows, isEmpty);
      show(tester);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 조합 중인 한글도 빠지지 않고 한 번만 더한다', (tester) async {
      final bed = await open(tester);
      await tester.tap(itemFields.last);
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '두부',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 1, end: 2),
        ),
      );
      await tester.pump();
      hide(tester);
      await pause(tester);
      show(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵', '두부']);
      expect(addText(tester), '');
      await pressEscape(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵', '두부']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 가려진 직후 뒤로가기로 닫아도 항목은 하나다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.last, '두부');
      hide(tester);
      show(tester);
      await tester.binding.handlePopRoute();
      await pause(tester);
      await pause(tester);
      expect(detailRoot, findsNothing);
      expect(serverItems(bed), ['우유', '빵', '두부']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 뒤로가기로 닫은 직후 가려져도 항목은 하나다', (tester) async {
      final bed = await open(tester);
      await type(tester, itemFields.last, '두부');
      await tester.binding.handlePopRoute();
      hide(tester);
      await pause(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵', '두부']);
      show(tester);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.9 가려질 때 한도에 걸리면 안내를 띄우고 글은 칸에 남는다', (tester) async {
      final bed = await open(tester, freeItems: 2);
      await type(tester, itemFields.last, '두부');
      hide(tester);
      await pause(tester);
      expect(serverItems(bed), ['우유', '빵']);
      show(tester);
      await pause(tester);
      expect(addText(tester), '두부');
      expect(
        find.textContaining('하위 할일의 개수 제한에 도달했습니다'),
        findsWidgets,
        reason: '한도 안내',
      );
      await closeApp(tester, bed);
    });
  });
}
