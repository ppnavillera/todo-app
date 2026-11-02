import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/dev/hangul_input_probe.dart';

void main() {
  testWidgets('0단계 첫 화면에 위험 확인 네 가지가 있고, 한글 입력 화면을 열 수 있다', (tester) async {
    await tester.pumpWidget(const TodoApp());

    for (final title in ['한글 입력', 'drift 저장', '알림·정확한 알람', '포그라운드 서비스']) {
      expect(find.text(title), findsOneWidget);
    }

    await tester.tap(find.text('한글 입력'));
    await tester.pumpAndSettle();
    expect(find.byType(HangulInputProbePage), findsOneWidget);
  });

  testWidgets('한글 입력 화면: 엔터로 저장하면 저장 기록에 남고 칸이 빈다', (tester) async {
    // 저장 기록이 화면 안에 그려지도록 세로로 길게 둔다.
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HangulInputProbePage()));

    final title = find.byType(TextField).first;
    await tester.enterText(title, '안녕하세요');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(find.text('엔터 · 제목 "안녕하세요"'), findsOneWidget);
    expect(tester.widget<TextField>(title).controller!.text, isEmpty);
  });
}
