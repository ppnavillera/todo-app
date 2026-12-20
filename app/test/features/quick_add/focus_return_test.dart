import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/quick_add_host.dart';
import '../../support/quick_add_steps.dart';

/// 「#」 단추·후보 줄을 누른 뒤 칸으로 포커스를 되돌린다 (spec §5.7, 4B-3 R-a 평가자 권장 (a): 주입한 가짜로 호출 시점·인자를 본다).
/// 웹 접근성 모드의 실제 포커스 이탈은 위젯 시험으로 만들 수 없어 `platform/input_focus` 쪽 주입 시험(`input_focus_test.dart`)과 평가자의 실제 브라우저 조작이 맡는다.
void main() {
  late List<({FocusNode node, String text, int cursor})> calls;

  Timer? fake({
    required FocusNode focusNode,
    required TextEditingController controller,
    required int cursor,
  }) {
    calls.add((node: focusNode, text: controller.text, cursor: cursor));
    return null;
  }

  setUp(() => calls = []);

  Future<void> typeText(WidgetTester tester, String text) async {
    await tester.enterText(quickAddField, text);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await settle(tester);
  }

  for (final (name, size) in const [
    ('아래 시트(411)', Size(411, 840)),
    ('가운데 대화상자(1280)', Size(1280, 900)),
  ]) {
    group('§5.7 A18 포커스 되돌리기 $name', () {
      testWidgets('§5.7 A18 「#」 단추를 누르면 글이 바뀐 뒤 칸·글·커서(끝)로 한 번 부른다', (
        tester,
      ) async {
        await openQuickAddHost(tester, size: size, focusReturner: fake);
        await typeText(tester, '장보기');
        expect(calls, isEmpty, reason: '그냥 치기만 하면 부르지 않는다');

        await tester.tap(semantics('빠른 추가 태그'));
        await settle(tester);

        expect(calls, hasLength(1));
        expect(calls.single.text, '장보기 #', reason: '글을 바꾼 뒤에 부른다');
        expect(calls.single.cursor, '장보기 #'.length);
        final field = tester.widget<TextField>(quickAddField);
        expect(
          calls.single.node,
          same(field.focusNode),
          reason: '칸의 포커스 노드를 넘긴다',
        );
        await closeQuickAddHost(tester);
      });

      testWidgets('§5.7 A18 후보를 고르면 채운 글과 커서(공백 뒤)로 한 번 부른다', (tester) async {
        await openQuickAddHost(tester, size: size, focusReturner: fake);
        await typeText(tester, '장보기 #ho');
        expect(calls, isEmpty);

        await tester.tapAt(tester.getCenter(find.text('#home')));
        await settle(tester);

        expect(calls, hasLength(1));
        expect(calls.single.text, '장보기 #home ');
        expect(calls.single.cursor, '장보기 #home '.length);
        await closeQuickAddHost(tester);
      });

      testWidgets('§5.7 A18 일반 입력·후보가 뜨고 지는 것만으로는 부르지 않는다', (tester) async {
        await openQuickAddHost(tester, size: size, focusReturner: fake);
        await typeText(tester, '장보기 #');
        await typeText(tester, '장보기 #w');
        await typeText(tester, '장보기');

        expect(calls, isEmpty);
        await closeQuickAddHost(tester);
      });
    });
  }
}
