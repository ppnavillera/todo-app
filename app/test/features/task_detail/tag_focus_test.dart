import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 태그 단추를 누르면 태그 칸에 커서와 자판이 온다 (spec §5.11.11, 캡처 `17`; 4B-3 검수 2회차 필수 수정 5).
/// 상세 틀의 다른 `Focus` 가 이미 포커스를 가져 칸의 `autofocus` 가 듣지 않았다. 세 틀(아래 시트·가운데 팝업·오른쪽 패널)에서 본다.
void main() {
  final tagBox = find.byKey(const Key('tag-field-box'));
  final tagInput = find.descendant(
    of: tagBox,
    matching: find.byType(EditableText),
  );

  Future<void> rest(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Future<void> openTagField(WidgetTester tester) async {
    await tester.tap(semantics('태그 입력'));
    await rest(tester);
  }

  void expectTagFieldReady(WidgetTester tester) {
    expect(
      tester.widget<EditableText>(tagInput).focusNode.hasFocus,
      isTrue,
      reason: '태그 칸에 포커스가 있다',
    );
    expect(tester.testTextInput.isVisible, isTrue, reason: '자판이 올라온다');
    // 칸을 누르지 않고 친 글이 태그 칸에 들어간다.
    tester.testTextInput.enterText('ab12');
    expect(tester.widget<EditableText>(tagInput).controller.text, 'ab12');
  }

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('가운데 팝업(900)', Size(900, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    testWidgets('§5.11.11 $frame: 태그 단추를 누르면 태그 칸에 바로 칠 수 있다', (tester) async {
      final bed = await openDetailApp(tester, size: size);
      await openRow(tester, '장보기');
      await openTagField(tester);
      expectTagFieldReady(tester);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.11 $frame: 제목을 치던 중에 눌러도, 닫았다 다시 열어도 태그 칸에 온다', (
      tester,
    ) async {
      final bed = await openDetailApp(tester, size: size);
      await openRow(tester, '장보기');
      await tester.tap(detailTitleField);
      await rest(tester);
      await openTagField(tester);
      expectTagFieldReady(tester);
      await openTagField(tester); // 닫기
      expect(tagBox, findsNothing);
      await openTagField(tester);
      expectTagFieldReady(tester);
      expect(
        tester.widget<TextField>(detailTitleField).controller!.text,
        '장보기',
        reason: '태그로 친 글이 제목에 들어가지 않는다',
      );
      await closeApp(tester, bed);
    });
  }
}
