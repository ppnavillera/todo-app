import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';

/// 빠른 추가 안내 글 색 (spec §5.7·Q115 [추정], 4B-2 A21): 원본 캡처 `10-quickadd-empty` 의 안내 글 (209,209,209) 에 맞추고,
/// 이름 칸 등의 안내 글 색(`inputHintColor`)과 합치지 않는다. 색만 바꾸고 접근성 구조는 그대로다.
void main() {
  test(
    '§5.7 Q115 [추정] quickAddHintColor 는 원본 캡처 10 의 안내 글 가장 진한 픽셀 (209,209,209) 이다',
    () {
      const color = Color(quickAddHintColor);
      expect(
        [
          (color.r * 255).round(),
          (color.g * 255).round(),
          (color.b * 255).round(),
        ],
        [209, 209, 209],
      );
      expect((color.a * 255).round(), 255);
    },
  );

  test(
    '§5.7 Q115 H-p quickAddHintColor 는 inputHintColor 와 다른 값이다 (합치지 않는다)',
    () {
      expect(quickAddHintColor, isNot(inputHintColor));
    },
  );

  testWidgets(
    '§5.7 Q115 빈 빠른 추가 칸의 안내 글 「무엇을 하고 싶으신가요?」 색이 상수이고, 글자를 하나씩 쳐도 접근성 노드 번호가 같다',
    (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openMenuApp(tester);
      await openQuickAdd(tester);

      final hint = tester.widget<Text>(find.text('무엇을 하고 싶으신가요?'));
      expect(hint.style!.color, const Color(quickAddHintColor));

      final editable = find.descendant(
        of: quickAddField,
        matching: find.byType(EditableText),
      );
      List<int> shape() {
        final ids = <int>[];
        SemanticsNode? node = tester.getSemantics(editable);
        while (node != null) {
          ids.add(node.id);
          node = node.parent;
        }
        return ids;
      }

      final before = shape();
      var text = '';
      for (final ch in ['a', 'b', '1', '2']) {
        text += ch;
        await tester.enterText(quickAddField, text);
        await tester.pump();
        expect(shape(), before, reason: '「$text」를 친 뒤에도 같은 노드');
      }
      handle.dispose();
      await closeQuickAddWithEsc(tester);
      await closeApp(tester, bed);
    },
  );
}
