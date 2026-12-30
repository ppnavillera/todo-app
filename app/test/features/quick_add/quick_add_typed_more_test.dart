import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_add/draft.dart';
import 'package:todo_app/features/quick_add/quick_add.dart';

import '../../support/app_harness.dart';
import '../../support/memory_local_store.dart';
import '../../support/quick_add_steps.dart';

/// 저장하는 사이 칸에 이어 친 글 (spec §5.7). 저장이 끝나 칸을 비울 때 그 글까지 지우지 않는다.
void main() {
  Future<QuickAddDrafts> open(
    WidgetTester tester,
    Future<String?> Function() submit,
  ) async {
    final drafts = QuickAddDrafts();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => unawaited(
                showQuickAdd(
                  context,
                  wide: true,
                  store: MemoryLocalStore(),
                  drafts: drafts,
                  onSubmit: (_, _, _) => submit(),
                ),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await settle(tester);
    return drafts;
  }

  /// 「장보기」를 보낸다. 저장은 아직 끝나지 않았다.
  Future<void> send(WidgetTester tester) async {
    await quickAddText(tester, '장보기');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, rounds: 8);
  }

  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(quickAddField).controller!.text;

  for (final typedMore in [true, false]) {
    testWidgets(
      '§5.7 저장하는 사이 ${typedMore ? '다음 글을 치면 남는다' : '아무것도 치지 않으면 칸을 비운다'}',
      (tester) async {
        final done = Completer<String?>();
        await open(tester, () => done.future);
        await send(tester);
        if (typedMore) {
          await quickAddText(tester, '세탁소');
        }
        done.complete('id');
        await settle(tester);
        expect(fieldText(tester), typedMore ? '세탁소' : '');
        await close(tester);
      },
    );

    testWidgets(
      '§5.7 저장이 끝나기 전에 닫으면 ${typedMore ? '이어 친 글은 다시 열 때 있다' : '보낸 글은 남지 않는다'}',
      (tester) async {
        final done = Completer<String?>();
        final drafts = await open(tester, () => done.future);
        await send(tester);
        if (typedMore) {
          await quickAddText(tester, '세탁소');
        }
        await closeQuickAddWithEsc(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(quickAddField, findsNothing);
        done.complete('id');
        await settle(tester);
        expect(
          drafts.restore(QuickAddDraftKey.general),
          typedMore ? '세탁소' : '',
        );
        await close(tester);
      },
    );
  }
}
