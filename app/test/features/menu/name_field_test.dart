import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/common/name_text_field.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 새로 만들기 이름 칸의 접근성 이름 (4A-1 평가자 권장 수정 3, 4A-2 계약 A63, 3장): 감싼 노드 「이름」 말고 입력 칸 자신도 이름을 가진다
/// (웹 `getByRole('textbox', {name:'이름'})` 이 INPUT 하나를 찾는다). 로그인 칸 방식 — 눈에 보이는 안내 글(`hintText`)이 INPUT 의 이름이다.
void main() {
  testWidgets(
    '§5.11.12 4A-2 A63 새로 만들기 → 태그 이름 칸: 입력 칸 자신의 접근성 이름이 「이름」이고 감싼 노드 「이름」도 그대로다',
    (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openMenuApp(tester);
      await tester.tap(find.bySemanticsLabel('추가'));
      await settle(tester);
      await tester.tap(find.text('새로 만들기'));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('태그'),
        ),
      );
      await settle(tester);

      final fieldNode = tester.getSemantics(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(EditableText),
        ),
      );
      expect(
        fieldNode.label,
        contains('이름'),
        reason: '웹 INPUT 자신의 이름 (getByRole textbox)',
      );
      expect(
        semantics('이름'),
        findsWidgets,
        reason: '안드로이드 content-desc 용 감싼 노드는 그대로',
      );
      expect(
        find.text('이름'),
        findsOneWidget,
        reason: '빈 칸에 안내 글 「이름」이 보인다 (눈에 보이는 이름표)',
      );
      expect(find.byType(TextField), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'home');
      await tester.pump();
      final hint = tester.widget<AnimatedOpacity>(
        find
            .ancestor(
              of: find.text('이름'),
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      );
      expect(hint.opacity, 0.0, reason: '글을 넣으면 안내 글이 사라진다');
      handle.dispose();
      await closeApp(tester, bed);
    },
  );
  testWidgets(
    '§5.11.12 4A-2 A63 미리 채운 이름 칸(목록 편집·폴더·태그 이름 바꾸기): 글이 있어도 입력 칸 자신과 감싼 노드가 모두 「이름」이다',
    (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TextEditingController(text: '기존 이름');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NameTextField(
              controller: controller,
              onSubmitted: () {},
              autofocus: false,
            ),
          ),
        ),
      );
      await tester.pump();

      final fieldNode = tester.getSemantics(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(EditableText),
        ),
      );
      expect(
        fieldNode.label,
        '이름',
        reason: '웹 INPUT 자신의 이름 (aria-label), 안내 글이 사라져도 유지',
      );
      expect(fieldNode.value, '기존 이름');
      expect(
        find.bySemanticsLabel('이름'),
        findsWidgets,
        reason: '안드로이드 content-desc 용 감싼 노드도 그대로',
      );

      // 비우면 안내 글이 이름이 되어 「이름」이 두 번 겹치지 않는다 (안내 글이 다시 나타나는 시간 뒤).
      controller.text = '';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final emptyNode = tester.getSemantics(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(EditableText),
        ),
      );
      expect(emptyNode.label, '이름');
      handle.dispose();
    },
  );

  testWidgets(
    '§5.11.12 4A-2 검수 2회차 필수 수정 1: 빈 이름 칸에 글자를 하나씩 칠 때 입력 칸의 접근성 구조(노드 번호·부모 줄)가 바뀌지 않고 이름은 늘 「이름」이다',
    (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NameTextField(
              controller: controller,
              onSubmitted: () {},
              autofocus: false,
            ),
          ),
        ),
      );
      await tester.pump();

      SemanticsNode fieldNode() => tester.getSemantics(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(EditableText),
        ),
      );
      List<int> shape() {
        final out = <int>[];
        SemanticsNode? n = fieldNode();
        while (n != null) {
          out.add(n.id);
          n = n.parent;
        }
        return out;
      }

      final before = shape();
      expect(fieldNode().label, '이름', reason: '빈 칸에서도 이름은 「이름」 하나');
      var typed = '';
      for (final ch in 'ab12'.split('')) {
        typed += ch;
        controller.value = TextEditingValue(
          text: typed,
          selection: TextSelection.collapsed(offset: typed.length),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          shape(),
          before,
          reason:
              '「$typed」: 글자를 칠 때 접근성 노드가 새로 생기거나 부모가 바뀌면 웹 입력 칸이 새로 만들어져 글이 사라진다',
        );
        expect(fieldNode().label, '이름', reason: '「$typed」 이름 유지');
        expect(fieldNode().value, typed);
      }
      handle.dispose();
    },
  );
}
