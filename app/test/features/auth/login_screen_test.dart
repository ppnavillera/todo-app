import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/features/auth/auth_service.dart';

import '../../support/app_harness.dart';
import '../../support/rows.dart';

void main() {
  testWidgets('§6 로그인 화면: 세션이 없으면 시작 화면이 로그인 화면이다 (받은편지함이 아니다)', (tester) async {
    final bed = AppTestBed();
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    expect(find.text('로그인'), findsOneWidget);
    expect(semantics('로그인 이메일'), findsOneWidget);
    expect(semantics('받은편지함 화면'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('00 §6 이메일·비밀번호를 넣고 로그인을 누르면 가짜 인증에 그 값이 전달되고 성공하면 받은편지함 화면이 열린다', (tester) async {
    final bed = AppTestBed();
    await tester.runAsync(() async {
      bed.harness.remote.addList(serverList(id: 'list-inbox', changedAt: '2026-11-10T08:00:00.000000+00:00'));
    });
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    await tester.enterText(find.byType(TextField).at(0), 'a@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'pass-1234');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await settle(tester);

    expect(bed.auth.signInCalls, [(email: 'a@example.com', password: 'pass-1234')]);
    expect(semantics('받은편지함 화면'), findsOneWidget);
    expect(find.text('로그인'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('00 §6 비밀번호 칸은 가려져 있다', (tester) async {
    final bed = AppTestBed();
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields[0].obscureText, isFalse);
    expect(fields[1].obscureText, isTrue);
    await closeApp(tester, bed);
  });

  testWidgets('00 §6 빈 칸이면 로그인을 호출하지 않는다', (tester) async {
    final bed = AppTestBed();
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await settle(tester);
    expect(bed.auth.signInCalls, isEmpty);

    await tester.enterText(find.byType(TextField).at(0), 'a@example.com');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await settle(tester);
    expect(bed.auth.signInCalls, isEmpty, reason: '비밀번호가 비어 있다');

    await tester.enterText(find.byType(TextField).at(0), '');
    await tester.enterText(find.byType(TextField).at(1), 'pass-1234');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await settle(tester);
    expect(bed.auth.signInCalls, isEmpty, reason: '이메일이 비어 있다');
    await closeApp(tester, bed);
  });

  testWidgets('§7.3 INVALID_CREDENTIALS 실패하면 「이메일 또는 비밀번호가 올바르지 않습니다.」 가 보이고 목록은 열리지 않는다 (Q7·Q30)', (tester) async {
    final bed = AppTestBed();
    bed.auth.failure = const AuthFailure(invalidCredentials: true, message: 'Invalid login credentials');
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    await tester.enterText(find.byType(TextField).at(0), 'a@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await settle(tester);

    expect(find.text('이메일 또는 비밀번호가 올바르지 않습니다.'), findsOneWidget);
    expect(semanticsStarting('로그인 오류'), findsOneWidget);
    expect(semantics('받은편지함 화면'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('spec §7.3 · Q30 자격 증명 말고 다른 실패(네트워크 끊김·429)는 SDK 오류 메시지를 그대로 한 줄 보인다', (tester) async {
    final bed = AppTestBed();
    bed.auth.failure = const AuthFailure(invalidCredentials: false, message: 'Request rate limit reached');
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    await tester.enterText(find.byType(TextField).at(0), 'a@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'pass-1234');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await settle(tester);

    expect(find.text('Request rate limit reached'), findsOneWidget);
    expect(find.text('이메일 또는 비밀번호가 올바르지 않습니다.'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('spec §7.3 · criteria.md 웹 테스트 준비: 로그인 화면의 접근성 이름 4종', (tester) async {
    final bed = AppTestBed();
    bed.auth.failure = const AuthFailure(invalidCredentials: true, message: 'x');
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);
    expect(semantics('로그인 이메일'), findsOneWidget);
    expect(semantics('로그인 비밀번호'), findsOneWidget);
    expect(semantics('로그인 버튼'), findsOneWidget);
    expect(semanticsStarting('로그인 오류'), findsNothing, reason: '오류가 있을 때만 보인다');

    await tester.enterText(find.byType(TextField).at(0), 'a@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await settle(tester);
    expect(semanticsStarting('로그인 오류'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('B-flutter §6 연결 값이 없는 앱(TodoApp())은 0단계 확인 화면 모음을 연다', (tester) async {
    await tester.pumpWidget(const TodoApp());
    expect(find.text('한글 입력'), findsOneWidget);
    expect(find.text('로그인'), findsNothing);
  });
}
