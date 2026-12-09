import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// 빠른 추가 최소판 단계 (4A-1 단계 3): 「+」 를 눌러 창을 열고, 칸에 쓰고, 보내고, 닫는다.
/// 위젯 테스트의 기본 화면은 800×600 이라 넓은 화면(가운데 대화상자)이다. 좁은 화면은 아래 시트이고 같은 단계로 쓴다.
Future<void> openQuickAdd(WidgetTester tester) async {
  await tester.tap(find.byType(FloatingActionButton));
  await settle(tester);
}

/// 빠른 추가 칸 (창이 열려 있을 때 화면의 유일한 글 칸).
Finder get quickAddField => find.byType(TextField);

/// 빠른 추가의 보내기 단추.
Finder get quickAddSend => find.byIcon(Icons.arrow_upward);

Future<void> quickAddText(WidgetTester tester, String text) async {
  await tester.enterText(quickAddField, text);
}

Future<void> sendQuickAdd(WidgetTester tester) async {
  await tester.tap(quickAddSend);
  await settle(tester);
}

/// 칸에 [text] 를 쓰고 보낸다. 창은 열려 있어야 한다.
Future<void> typeAndSend(WidgetTester tester, String text) async {
  await quickAddText(tester, text);
  await sendQuickAdd(tester);
}

/// Esc 로 창을 닫는다.
Future<void> closeQuickAddWithEsc(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await settle(tester);
}
