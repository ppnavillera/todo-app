import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 새로 만들기 이름 칸의 접근성 이름 (4A-1 평가자 권장 수정 3, 4A-2 계약 A63, 3장): 감싼 노드 「이름」 말고 입력 칸 자신도 이름을 가진다
/// (웹 `getByRole('textbox', {name:'이름'})` 이 INPUT 하나를 찾는다). 로그인 칸 방식 — 눈에 보이는 안내 글(`hintText`)이 INPUT 의 이름이다.
void main() {
  testWidgets('§5.11.12 4A-2 A63 새로 만들기 → 태그 이름 칸: 입력 칸 자신의 접근성 이름이 「이름」이고 감싼 노드 「이름」도 그대로다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openMenuApp(tester);
    await tester.tap(find.bySemanticsLabel('추가'));
    await settle(tester);
    await tester.tap(find.text('새로 만들기'));
    await settle(tester);
    await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')));
    await settle(tester);

    final fieldNode = tester.getSemantics(find.descendant(of: find.byType(TextField), matching: find.byType(EditableText)));
    expect(fieldNode.label, contains('이름'), reason: '웹 INPUT 자신의 이름 (getByRole textbox)');
    expect(semantics('이름'), findsWidgets, reason: '안드로이드 content-desc 용 감싼 노드는 그대로');
    expect(find.text('이름'), findsOneWidget, reason: '빈 칸에 안내 글 「이름」이 보인다 (눈에 보이는 이름표)');
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'home');
    await tester.pump();
    final hint = tester.widget<AnimatedOpacity>(find.ancestor(of: find.text('이름'), matching: find.byType(AnimatedOpacity)).first);
    expect(hint.opacity, 0.0, reason: '글을 넣으면 안내 글이 사라진다');
    handle.dispose();
    await closeApp(tester, bed);
  });
}
