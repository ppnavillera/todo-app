import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/quick_add/draft.dart';
import 'package:todo_app/features/quick_add/quick_add.dart';

import '../../support/memory_local_store.dart';

/// 하위 할 일 창 안의 안내 줄은 읽을 수 있게 본문 글자색이다 (spec §5.5, Q251). 입력 칸의 힌트 색은 그대로다.
void main() {
  testWidgets('§5.5 Q251 창 안 안내는 본문 글자색이고 칸의 힌트 색은 그대로다', (tester) async {
    final notice = ValueNotifier<String?>('안내');
    addTearDown(notice.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showQuickAdd(
                context,
                wide: true,
                store: MemoryLocalStore(),
                drafts: QuickAddDrafts(),
                draftKey: QuickAddDraftKey.subtask,
                resultMode: true,
                notice: notice,
                onSubmit: (_, _, _) async => null,
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(find.text('안내')).style!.color, popupTextColor);
    expect(
      tester.widget<Text>(find.text(str.quickAddHint)).style!.color,
      const Color(quickAddHintColor),
    );
  });
}
