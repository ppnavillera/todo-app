import 'package:flutter/material.dart' show TextField;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/widgets.dart' show Key, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_messages.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/sync_harness.dart';

/// 하위 할 일 추가 (spec §5.5, F5, ITEM-156·157, 4B-2 A25·A26).
void main() {
  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  /// 빠른 추가 칸 (상세 제목·본문 칸과 같이 있을 수 있어 「빠른 추가」 노드 안에서만 찾는다).
  Finder qaField() =>
      find.descendant(of: semantics('빠른 추가'), matching: find.byType(TextField));

  /// 화면 접근성 트리에 실제로 올라간 [label] 노드 수 (가려진 경로의 노드는 세지 않는다).
  int treeCount(WidgetTester tester, String label) {
    var count = 0;
    void walk(SemanticsNode node) {
      if (node.label == label) {
        count++;
      }
      node.visitChildren((c) {
        walk(c);
        return true;
      });
    }

    walk(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    return count;
  }

  String titleText(WidgetTester tester) =>
      tester.widget<TextField>(detailTitleField).controller!.text;

  Future<List<Map<String, Object?>>> rowsOf(
    WidgetTester tester,
    AppTestBed bed,
  ) async => (await tester.runAsync(() => bed.harness.localTasks()))!;

  /// 조상 n 개인 사슬 (`c0` ← `c1` ← …). 맨 위 `c0` 만 목록에서 열고 하위 줄로 내려간다.
  void seedChain(AppTestBed bed, int length) {
    for (var i = 0; i < length; i++) {
      bed.harness.remote.addTask(
        taskIn(
          'c$i',
          SyncHarness.inboxId,
          title: '단계$i',
          sortOrder: 10.0 + i,
          parentId: i == 0 ? null : 'c${i - 1}',
        ),
      );
    }
  }

  Future<void> descendTo(WidgetTester tester, int depth) async {
    for (var i = 1; i <= depth; i++) {
      await tapAt(tester, semantics('하위 단계$i 열기'));
    }
  }

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('가운데 팝업(900)', Size(900, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    group('§5.5 A25 하위 할 일 추가 $frame', () {
      testWidgets(
        '§5.5 A25 「+ 하위 할일 추가」 → 빠른 추가 → 보내면 하위 할 일이 부모 목록에 만들어지고 그 상세가 열린다',
        (tester) async {
          final bed = await openDetailApp(tester, size: size);
          await openRow(tester, '장보기');
          expect(semantics('하위 할일 추가'), findsOneWidget);
          await tapAt(tester, semantics('하위 할일 추가'));
          expect(qaField(), findsOneWidget, reason: '빠른 추가 팝업');
          await tester.enterText(qaField(), '우유 사기');
          await sendQuickAdd(tester);
          await tester.pump(const Duration(milliseconds: 500));
          await settle(tester);
          final rows = await rowsOf(tester, bed);
          final child = rows.firstWhere((r) => r['title'] == '우유 사기');
          expect(child['parent_id'], 't1');
          expect(child['list_id'], SyncHarness.inboxId);
          expect(child['kind'], 'text');
          expect(titleText(tester), '우유 사기', reason: '하위 할 일의 상세가 열렸다');
          expect(semantics('상세 뒤로'), findsOneWidget);
          await closeApp(tester, bed);
        },
      );

      testWidgets(
        '§5.5 A25 하위 줄(하위 {제목} 열기)을 누르면 그 할 일의 상세로 들어가고 상세 뒤로는 부모로 돌아온다',
        (tester) async {
          final bed = await openDetailApp(
            tester,
            size: size,
            seed: (b) => b.harness.remote.addTask(
              taskIn('t4', SyncHarness.inboxId, title: '조사', parentId: 't1'),
            ),
          );
          await openRow(tester, '장보기');
          expect(semantics('하위 조사 열기'), findsOneWidget);
          await tapAt(tester, semantics('하위 조사 열기'));
          expect(titleText(tester), '조사');
          await tapAt(tester, semantics('상세 뒤로'));
          expect(titleText(tester), '장보기');
          await closeApp(tester, bed);
        },
      );

      testWidgets('§5.5 A26 조상이 3 이면 하위를 더할 수 있다 (빠른 추가가 열린다)', (tester) async {
        final bed = await openDetailApp(
          tester,
          size: size,
          seed: (b) => seedChain(b, 4),
        );
        await openRow(tester, '단계0');
        await descendTo(tester, 3);
        await tapAt(tester, semantics('하위 할일 추가'));
        expect(qaField(), findsOneWidget);
        await closeApp(tester, bed);
      });

      testWidgets('§5.5 A26 조상이 4 이면 막고 안내한다 (빠른 추가가 열리지 않고 할 일도 늘지 않는다)', (
        tester,
      ) async {
        final bed = await openDetailApp(
          tester,
          size: size,
          seed: (b) => seedChain(b, 5),
        );
        await openRow(tester, '단계0');
        await descendTo(tester, 4);
        final before = (await rowsOf(tester, bed)).length;
        await tapAt(tester, semantics('하위 할일 추가'));
        expect(qaField(), findsNothing);
        expect(find.text(depthRejectionText), findsOneWidget);
        expect((await rowsOf(tester, bed)).length, before);
        await closeApp(tester, bed);
      });
    });
  }

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    testWidgets(
      '§5.5 A23 $frame ⋮ 시트 바깥 줄: 「하위 할일 추가」 는 「노트로 변환」 앞에 있고 접근성 노드는 하나뿐이며 누르면 빠른 추가가 열린다',
      (tester) async {
        final handle = tester.ensureSemantics();
        final bed = await openDetailApp(tester, size: size);
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('상세 더보기'));
        expect(treeCount(tester, '하위 할일 추가'), 1);
        final sheet = find.byKey(const Key('detail-more-sheet'));
        final add = find.descendant(of: sheet, matching: find.text('하위 할일 추가'));
        final toNote = find.descendant(
          of: sheet,
          matching: find.text('노트로 변환'),
        );
        expect(
          tester.getTopLeft(add).dy,
          lessThan(tester.getTopLeft(toNote).dy),
        );
        await tapAt(tester, add);
        expect(qaField(), findsOneWidget);
        await closeApp(tester, bed);
        handle.dispose();
      },
    );
  }

  testWidgets(
    '§5.5 Q228 한 부모에서 치던 글이 다른 부모의 「하위 할일 추가」 칸에 되살아나면 어느 부모의 것인지 알린다',
    (tester) async {
      final bed = await openDetailApp(
        tester,
        size: const Size(1400, 900),
        seed: (bed) => seedChain(bed, 2),
      );
      final note = find.text('「단계0」에 추가하려던 글입니다.');
      Future<void> closePanel() async {
        await closeQuickAddWithEsc(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
      }

      await openRow(tester, '단계0');
      await tapAt(tester, semantics('하위 할일 추가'));
      await tester.enterText(qaField(), '우유 사기');
      await closePanel();
      await tapAt(tester, semantics('하위 할일 추가'));
      expect(note, findsNothing, reason: '같은 부모');
      await closePanel();
      await descendTo(tester, 1);
      await tapAt(tester, semantics('하위 할일 추가'));
      expect(tester.widget<TextField>(qaField()).controller!.text, '우유 사기');
      expect(note, findsOneWidget);
      await closePanel();
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.5 A23 노트의 ⋮ 시트에는 「하위 할일 추가」 줄이 없다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '메모');
    await tapAt(tester, semantics('상세 더보기'));
    expect(find.text('하위 할일 추가'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 Q120 (2) 노트에는 하위 할 일 칸과 「하위 할일 추가」 줄이 없다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '메모');
    expect(semantics('하위 할일 추가'), findsNothing);
    await closeApp(tester, bed);
  });
}
