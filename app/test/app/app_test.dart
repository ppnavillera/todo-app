import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/dev/auth_probe.dart';
import 'package:todo_app/dev/hangul_input_probe.dart';

void main() {
  testWidgets('B-flutter §6 0단계 첫 화면에 위험 확인 다섯 가지가 있고, 한글 입력 화면을 열 수 있다', (tester) async {
    await tester.pumpWidget(const TodoApp());

    for (final title in ['한글 입력', 'drift 저장', '알림·정확한 알람', '포그라운드 서비스', 'Supabase 로그인·재설정']) {
      expect(find.text(title), findsOneWidget);
    }

    await tester.tap(find.text('한글 입력'));
    await tester.pumpAndSettle();
    expect(find.byType(HangulInputProbePage), findsOneWidget);
  });

  testWidgets('B-flutter §6 0단계: 연결 값이 없으면 인증 확인 화면이 "연결 값이 없다"고 안내하고 다른 칸은 열린다', (tester) async {
    await tester.pumpWidget(const TodoApp());

    await tester.tap(find.text('Supabase 로그인·재설정'));
    await tester.pumpAndSettle();
    expect(find.byType(AuthProbePage), findsOneWidget);
    expect(find.textContaining('연결 값이 없다'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    Navigator.of(tester.element(find.byType(AuthProbePage))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('한글 입력'));
    await tester.pumpAndSettle();
    expect(find.byType(HangulInputProbePage), findsOneWidget);
  });

  testWidgets('B-flutter §6 0단계 · spec §5.2 한글 입력 화면: 엔터로 저장하면 저장 기록에 남고 칸이 빈다', (tester) async {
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
