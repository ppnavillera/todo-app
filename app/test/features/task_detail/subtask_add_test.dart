import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart' show TextField;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText, Key, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' show saveFailedNotice;
import 'package:todo_app/core/errors/error_messages.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/remote/remote.dart' show RemoteException;

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/sync_harness.dart';

/// 쓰기가 늦거나([gate]) 실패하는([fail]) 저장소.
class _SlowStore extends DriftLocalStore {
  _SlowStore() : super(AppDatabase(NativeDatabase.memory()));

  Completer<void>? gate;
  bool fail = false;

  void release() {
    final held = gate;
    gate = null;
    held?.complete();
  }

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    final held = gate;
    if (held != null) {
      await held.future;
    }
    if (fail) {
      throw StateError('저장 실패');
    }
    return super.transaction(action);
  }
}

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
        '§5.5 A25 「+ 하위 할일 추가」 → 빠른 추가 → 보내기 단추: 하위 할 일이 부모 목록에 만들어지고 창이 닫혀 부모 상세에 남는다',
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
          expect(qaField(), findsNothing, reason: '창이 닫혔다');
          expect(titleText(tester), '장보기', reason: '부모 상세에 남는다');
          expect(semantics('상세 뒤로'), findsNothing);
          expect(semantics('하위 우유 사기 열기'), findsOneWidget);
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

  /// 화면 자판의 ✓ (키 사건이 아니라 입력 동작).
  Future<void> imeDone(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await settle(tester);
  }

  /// 화면 자판: 지금 칸의 글 뒤에 [more] 를 덧붙인다. 포커스가 없으면 갈 곳이 없다.
  Future<void> imeType(WidgetTester tester, String more) async {
    if (qaField().evaluate().isEmpty ||
        !tester.widget<TextField>(qaField()).focusNode!.hasFocus) {
      return;
    }
    final next = tester.widget<TextField>(qaField()).controller!.text + more;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      ),
    );
    await tester.pump();
  }

  Future<(AppTestBed, _SlowStore)> openSlow(
    WidgetTester tester, {
    Size size = const Size(500, 900),
  }) async {
    final store = (await tester.runAsync(() async => _SlowStore()))!;
    final bed = await openChecklistApp(tester, size: size, store: store);
    await openRow(tester, '장보기');
    await tapAt(tester, semantics('하위 할일 추가'));
    return (bed, store);
  }

  Future<void> closePanel(WidgetTester tester) async {
    await closeQuickAddWithEsc(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    testWidgets(
      '§5.5 Q228 $frame 저장이 3초 걸리는 동안 ✓ 로 셋: 셋 다 친 순서로 부모 아래에 생기고 순서값이 겹치지 않는다',
      (tester) async {
        final (bed, store) = await openSlow(tester, size: size);
        store.gate = Completer<void>();
        for (final title in ['첫째', '둘째', '셋째']) {
          await imeType(tester, title);
          await imeDone(tester);
          await tester.pump(const Duration(seconds: 1));
        }
        expect(tester.widget<TextField>(qaField()).controller!.text, '');
        store.release();
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        final kids =
            [
              for (final r in await rowsOf(tester, bed))
                if (r['parent_id'] == 't1') r,
            ]..sort(
              (a, b) =>
                  (a['sort_order']! as num).compareTo(b['sort_order']! as num),
            );
        expect(kids.map((r) => r['title']), ['첫째', '둘째', '셋째']);
        expect(kids.map((r) => r['sort_order']).toSet(), hasLength(3));
        expect(qaField(), findsOneWidget, reason: '창이 열려 있다');
        expect(tester.widget<TextField>(qaField()).focusNode!.hasFocus, isTrue);
        await closePanel(tester);
        expect(titleText(tester), '장보기');
        expect(semantics('상세 뒤로'), findsNothing);
        for (final title in ['첫째', '둘째', '셋째']) {
          expect(semantics('하위 $title 열기'), findsOneWidget);
        }
        await closeApp(tester, bed);
      },
    );
  }

  testWidgets('§5.5 Q228 창을 닫았다 다시 연 뒤의 ✓ 도 앞의 저장 중인 것과 순서값이 겹치지 않는다', (
    tester,
  ) async {
    final (bed, store) = await openSlow(tester);
    store.gate = Completer<void>();
    await imeType(tester, '첫째');
    await imeDone(tester);
    await closePanel(tester);
    await tapAt(tester, semantics('하위 할일 추가'));
    await imeType(tester, '둘째');
    await imeDone(tester);
    store.release();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    final orders = {
      for (final r in await rowsOf(tester, bed))
        if (r['parent_id'] == 't1') r['title']: r['sort_order']! as num,
    };
    expect(orders['둘째']!, greaterThan(orders['첫째']!));
    await closePanel(tester);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 Q228 저장에 실패하면 글이 칸에 남고 안내가 창 안에 보인다', (tester) async {
    final (bed, store) = await openSlow(tester);
    store.fail = true;
    await imeType(tester, '첫째');
    await imeDone(tester);
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
    expect(tester.widget<TextField>(qaField()).controller!.text, '첫째');
    expect(
      find.descendant(
        of: semantics('빠른 추가'),
        matching: find.text(saveFailedNotice),
      ),
      findsOneWidget,
    );
    store.fail = false;
    await imeDone(tester);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect((await rowsOf(tester, bed)).map((r) => r['title']), contains('첫째'));
    expect(find.text(saveFailedNotice), findsNothing);
    await closePanel(tester);
    await closeApp(tester, bed);
  });

  for (final (code, notice) in [
    ('DEPTH_EXCEEDED', find.text(depthRejectionText)),
    ('LIMIT_EXCEEDED', find.textContaining('개수 제한')),
  ]) {
    testWidgets(
      '§5.5 Q228 창이 열린 동안 서버가 하위 할 일을 $code 로 거절하면 안내가 창 안에 보이고 친 제목은 남는다',
      (tester) async {
        final (bed, _) = await openSlow(tester);
        bed.harness.remote.insertErrors.add(
          RemoteException(status: 422, message: code),
        );
        await imeType(tester, '첫째');
        await imeDone(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        expect(
          find.descendant(of: semantics('빠른 추가'), matching: notice),
          findsOneWidget,
        );
        expect(
          (await rowsOf(tester, bed)).map((r) => r['title']),
          contains('첫째'),
        );
        await tester.pump(const Duration(seconds: 5));
        await closePanel(tester);
        await closeApp(tester, bed);
      },
    );
  }

  testWidgets('§5.5 §5.1 창을 연 뒤 부모가 휴지통으로 가면 ✓ 는 만들지 않고 글이 남으며 안내가 창 안에 보인다', (
    tester,
  ) async {
    final (bed, _) = await openSlow(tester);
    bed.harness.remote.tables['tasks']!.firstWhere((r) => r['id'] == 't1')
      ..['deleted_at'] = bed.harness.remote.nowText
      ..['version'] = 2
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(() => bed.harness.engine.pull());
    await settle(tester);
    final before = (await rowsOf(tester, bed)).length;
    await imeType(tester, '첫째');
    await imeDone(tester);
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
    expect((await rowsOf(tester, bed)).length, before);
    expect(tester.widget<TextField>(qaField()).controller!.text, '첫째');
    expect(
      find.descendant(
        of: semantics('빠른 추가'),
        matching: find.text('휴지통의 작업은 편집할 수 없습니다.'),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await closePanel(tester);
    await closeApp(tester, bed);
  });

  Future<void> tapSend(WidgetTester tester) async {
    await tester.tap(quickAddSend);
    await tester.pump();
    await settle(tester);
  }

  /// 저장이 끝나고 창의 닫힘 움직임까지 끝난다.
  Future<void> finishClosing(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  }

  Future<List<Map<String, Object?>>> kidsOf(
    WidgetTester tester,
    AppTestBed bed,
  ) async =>
      [
        for (final r in await rowsOf(tester, bed))
          if (r['parent_id'] == 't1') r,
      ]..sort(
        (a, b) => (a['sort_order']! as num).compareTo(b['sort_order']! as num),
      );

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('가운데 팝업(900)', Size(900, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    testWidgets(
      '§5.5 Q248 $frame 저장이 늦을 때 단추: 저장 뒤 닫히고, 그 사이 친 글은 어느 제목에도 붙지 않고 다시 열면 있다',
      (tester) async {
        final (bed, store) = await openSlow(tester, size: size);
        store.gate = Completer<void>();
        await imeType(tester, '첫째');
        await tapSend(tester);
        await imeType(tester, '세탁소');
        expect(qaField(), findsOneWidget, reason: '저장 전에는 열려 있다');
        store.release();
        await finishClosing(tester);
        expect(qaField(), findsNothing);
        expect(titleText(tester), '장보기');
        expect(semantics('상세 뒤로'), findsNothing);
        expect((await kidsOf(tester, bed)).map((r) => r['title']), ['첫째']);
        expect(
          (await rowsOf(tester, bed)).map((r) => r['title']),
          isNot(contains('세탁소')),
        );
        await tapAt(tester, semantics('하위 할일 추가'));
        expect(tester.widget<TextField>(qaField()).controller!.text, '세탁소');
        await closePanel(tester);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.5 Q248 $frame 단추 저장이 실패하면 창과 글이 남고 안내가 보이며, 다시 누르면 하나만 만들고 닫힌다',
      (tester) async {
        final (bed, store) = await openSlow(tester, size: size);
        store.fail = true;
        await imeType(tester, '첫째');
        await tapSend(tester);
        await finishClosing(tester);
        expect(tester.widget<TextField>(qaField()).controller!.text, '첫째');
        expect(
          find.descendant(
            of: semantics('빠른 추가'),
            matching: find.text(saveFailedNotice),
          ),
          findsOneWidget,
        );
        store.fail = false;
        await tapSend(tester);
        await finishClosing(tester);
        expect(qaField(), findsNothing);
        expect(titleText(tester), '장보기');
        expect((await kidsOf(tester, bed)).map((r) => r['title']), ['첫째']);
        await tester.pump(const Duration(seconds: 5));
        await closeApp(tester, bed);
      },
    );
  }

  testWidgets('§5.5 Q248 저장 중에 ✓ 다음 단추: 친 순서로 하나씩 만들고 닫혀 부모 상세에 남는다', (
    tester,
  ) async {
    final (bed, store) = await openSlow(tester);
    store.gate = Completer<void>();
    await imeType(tester, '첫째');
    await imeDone(tester);
    await imeType(tester, '둘째');
    await tapSend(tester);
    await imeDone(tester);
    await tapSend(tester);
    store.release();
    await finishClosing(tester);
    expect(qaField(), findsNothing);
    final kids = await kidsOf(tester, bed);
    expect(kids.map((r) => r['title']), ['첫째', '둘째']);
    expect(kids.map((r) => r['sort_order']).toSet(), hasLength(2));
    expect(titleText(tester), '장보기');
    expect(semantics('상세 뒤로'), findsNothing);
    await closeApp(tester, bed);
  });

  for (final (name, finder) in <(String, Finder Function())>[
    ('제목', () => detailTitleField),
    ('본문', () => detailBodyField),
  ]) {
    for (final (way, fromMenu) in const [
      ('「+ 하위 할일 추가」 줄', false),
      ('⋮ 메뉴', true),
    ]) {
      for (final size in const [Size(500, 900), Size(1400, 900)]) {
        testWidgets(
          '§5.5 Q248 폭 ${size.width.toInt()}: 부모 $name 칸에 커서를 둔 채 $way 로 열어도 단추로 닫힌 뒤에는 커서가 어느 칸에도 없다',
          (tester) async {
            final bed = await openDetailApp(tester, size: size);
            await openRow(tester, '장보기');
            final field = finder();
            EditableText editable() => tester.widget<EditableText>(
              find.descendant(of: field, matching: find.byType(EditableText)),
            );
            await tapAt(tester, field);
            final before = editable().controller.text;
            expect(editable().focusNode.hasFocus, isTrue);
            if (fromMenu) {
              await tapAt(tester, semantics('상세 더보기'));
              await tapAt(
                tester,
                find.descendant(
                  of: find.byKey(const Key('detail-more-sheet')),
                  matching: find.text('하위 할일 추가'),
                ),
              );
            } else {
              await tapAt(tester, semantics('하위 할일 추가'));
            }
            await imeType(tester, '첫째');
            await tapSend(tester);
            await finishClosing(tester);
            expect(qaField(), findsNothing);
            expect(editable().focusNode.hasFocus, isFalse);
            expect(tester.testTextInput.hasAnyClients, isFalse);
            expect(editable().controller.text, before);
            await closeApp(tester, bed);
          },
        );
      }
    }
  }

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
