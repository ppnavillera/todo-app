import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/features/common/labeled_text_field.dart';
import 'package:todo_app/features/common/name_text_field.dart';

/// 입력 칸 안내 글 색 (4B-1 단계 6, 계약 A34·권장 8): 원본 캡처 `20-list-new` 의 안내 글 가장 진한 픽셀 (193,195,199) 에 맞춘다.
/// 색만 바꾸고 접근성 구조(안쪽 `Semantics(label)` 늘 있음, 안내 글은 `ExcludeSemantics`)는 그대로다.
void main() {
  Color hintColorOf(WidgetTester tester, String hint) =>
      tester.widget<Text>(find.text(hint)).style!.color!;

  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  test(
    '§5.11.12 A34 inputHintColor 는 원본 캡처의 안내 글 가장 진한 픽셀 (193,195,199) 이다 [추정]',
    () {
      const color = Color(inputHintColor);
      expect(
        [
          (color.r * 255).round(),
          (color.g * 255).round(),
          (color.b * 255).round(),
        ],
        [193, 195, 199],
      );
      expect((color.a * 255).round(), 255);
    },
  );

  testWidgets(
    '§5.11.12 A34 빈 이름 칸의 안내 글 「이름」 색은 inputHintColor 이고 접근성 이름 구조는 그대로다',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          NameTextField(
            controller: TextEditingController(),
            onSubmitted: () {},
            autofocus: false,
          ),
        ),
      );
      await tester.pump();
      expect(hintColorOf(tester, '이름'), const Color(inputHintColor));
      final field = tester.getSemantics(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(EditableText),
        ),
      );
      expect(field.label, '이름', reason: '웹 INPUT 의 이름은 안내 글이 아니라 안쪽 Semantics');
      expect(find.bySemanticsLabel('이름 이름'), findsNothing);
      handle.dispose();
    },
  );

  testWidgets(
    '§5.11.12 A34 상세의 글 칸(LabeledTextField) 안내 글도 같은 회색이다: 「설명」·「항목 추가」·「태그를 입력하세요」 꼴',
    (tester) async {
      await tester.pumpWidget(
        host(
          Column(
            children: [
              LabeledTextField(
                label: '상세 본문',
                hint: '설명',
                controller: TextEditingController(),
              ),
              LabeledTextField(
                label: '항목 추가',
                hint: '항목 추가 안내',
                controller: TextEditingController(),
                style: const TextStyle(color: Color(0xFF000000)),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(hintColorOf(tester, '설명'), const Color(inputHintColor));
      expect(hintColorOf(tester, '항목 추가 안내'), const Color(inputHintColor));
    },
  );

  testWidgets(
    '§5.11.12 A34 글자를 하나씩 쳐도 이름 칸의 접근성 노드 번호가 바뀌지 않는다 (색만 바꾸고 구조는 그대로)',
    (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TextEditingController();
      await tester.pumpWidget(
        host(
          NameTextField(
            controller: controller,
            onSubmitted: () {},
            autofocus: false,
          ),
        ),
      );
      await tester.pump();
      final editable = find.descendant(
        of: find.byType(TextField),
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
        await tester.enterText(find.byType(TextField), text);
        await tester.pump();
        expect(shape(), before, reason: '「$text」를 친 뒤에도 같은 노드');
      }
      handle.dispose();
    },
  );
}
