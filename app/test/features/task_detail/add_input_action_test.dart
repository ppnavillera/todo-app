import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/task_detail/checklist_section.dart';
import 'package:todo_app/platform/input_focus/web/input_focus_web.dart' as web;

/// 접근성 켠 웹의 「항목 추가」 Enter (spec §5.5, Q255). 입력 연결을 닫았다 다시 열면 브라우저의 입력 요소가 떨어져 나가
/// 이어 친 글이 앱에 닿지 않는다. 브라우저 포커스는 위젯 시험에서 볼 수 없어, 연결을 다시 열지 않는지를 본다.
void main() {
  testWidgets('§5.5 Q255 접근성 켠 웹: 「항목 추가」의 Enter 가 입력 연결을 다시 열지 않는다', (
    tester,
  ) async {
    final added = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChecklistSection(
            drafts: ChecklistDrafts(),
            items: const [],
            onToggle: (_, _) {},
            onRename: (_, _, _) {},
            onAdd: (title) async {
              added.add(title);
              return true;
            },
            formatter: FilteringTextInputFormatter.singleLineFormatter,
            inputAction: web.keepTypingInputAction,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '우유');
    final configured = tester.testTextInput.setClientArgs!['inputAction'];
    tester.testTextInput.log.clear();

    await tester.testTextInput.receiveAction(
      TextInputAction.values.firstWhere((a) => '$a' == configured),
    );
    await tester.pump();

    final methods = [for (final c in tester.testTextInput.log) c.method];
    expect(methods, isNot(contains('TextInput.clearClient')));
    expect(methods, isNot(contains('TextInput.setClient')));
    expect(added, ['우유']);
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
      isTrue,
    );
  });
}
