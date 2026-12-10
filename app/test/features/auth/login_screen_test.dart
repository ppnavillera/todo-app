import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/features/auth/auth_service.dart';

import '../../support/app_harness.dart';
import '../../support/login_steps.dart';

void main() {
  group('§2 S1 · Q81 첫 화면과 이메일 화면', () {
    testWidgets('§6 세션이 없으면 시작 화면이 첫 화면이다: 「이메일로 로그인」 단추만, 「←」·입력 칸 없음, 기본함이 아니다', (tester) async {
      final bed = await openLogin(tester);

      expect(find.text('이메일로 로그인'), findsOneWidget);
      expect(semantics('이메일로 로그인'), findsOneWidget);
      expect(semantics('뒤로'), findsNothing, reason: '첫 화면에는 「←」 가 없다 (spec §6)');
      expect(field, findsNothing);
      expect(semantics('받은편지함 화면'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('§2 S1 「이메일로 로그인」 → 이메일 화면: 제목 「로그인 / 회원 가입」, 이메일 칸, 「다음」, 「←」', (tester) async {
      final bed = await openLogin(tester);
      await toEmailScreen(tester);

      expect(find.text('로그인 / 회원 가입'), findsOneWidget);
      expect(semantics('로그인 이메일'), findsOneWidget);
      expect(semantics('다음'), findsOneWidget);
      expect(semantics('뒤로'), findsOneWidget);
      expect(find.text('다음'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§2 S1 웹 입력 칸 이름: 감싼 노드 `로그인 이메일` 외에 입력 칸 자체도 눈에 보이는 이름 「이메일」 을 가진다 (getByRole textbox)', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openLogin(tester);
      await toEmailScreen(tester);

      final fieldNode = tester.getSemantics(find.descendant(of: find.byType(TextField), matching: find.byType(EditableText)));
      expect(fieldNode.label, contains('이메일'));
      expect(semantics('로그인 이메일'), findsOneWidget, reason: '안드로이드 content-desc 용 감싼 노드는 그대로');
      handle.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('§2 S1 단계가 바뀌면 새 입력 칸이 포커스를 받는다: 이메일 → 가입 비밀번호 → 「←」 → 이메일 (웹 DOM 확인은 artifacts 의 focus-probe 로그)', (tester) async {
      final bed = await openLogin(tester);
      await toEmailScreen(tester);
      EditableTextState editable() => tester.state<EditableTextState>(find.byType(EditableText));

      expect(editable().widget.focusNode.hasPrimaryFocus, isTrue, reason: '이메일 화면');
      await submitEmail(tester, 'new@example.com');
      expect(find.byKey(const ValueKey('login-field-signUp')), findsOneWidget, reason: '단계마다 새 입력 칸');
      expect(editable().widget.focusNode.hasPrimaryFocus, isTrue, reason: '가입 비밀번호 칸');
      await tester.tap(semantics('뒤로'));
      await settle(tester);
      expect(find.byKey(const ValueKey('login-field-email')), findsOneWidget);
      expect(editable().widget.focusNode.hasPrimaryFocus, isTrue, reason: '「←」 뒤 이메일 칸');
      await closeApp(tester, bed);
    });

    testWidgets('§2 S1 이메일 화면의 「←」 → 첫 화면', (tester) async {
      final bed = await openLogin(tester);
      await toEmailScreen(tester);
      await tester.tap(semantics('뒤로'));
      await settle(tester);

      expect(semantics('이메일로 로그인'), findsOneWidget);
      expect(field, findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('Q81 경계 「다음」: a@ 와 @b 는 눌리지 않고 a@b 는 눌린다', (tester) async {
      final bed = await openLogin(tester);
      await toEmailScreen(tester);

      expect(buttonOf(tester, '다음').onPressed, isNull, reason: '빈 칸');
      for (final bad in ['a@', '@b', 'a b@c', 'a@b@c']) {
        await tester.enterText(field, bad);
        await tester.pump();
        expect(buttonOf(tester, '다음').onPressed, isNull, reason: bad);
      }
      await tester.enterText(field, 'a@b');
      await tester.pump();
      expect(buttonOf(tester, '다음').onPressed, isNotNull);
      expect(bed.auth.emailExistsCalls, isEmpty, reason: '누르기 전에는 서버를 부르지 않는다');
      await closeApp(tester, bed);
    });

    testWidgets('Q81 예: " A@B.com " 은 앞뒤 공백을 지우고 소문자로 바꿔 보낸다', (tester) async {
      final bed = await openLogin(tester);
      await toEmailScreen(tester);
      await submitEmail(tester, '  A@B.com ');

      expect(bed.auth.emailExistsCalls, ['a@b.com']);
      await closeApp(tester, bed);
    });

    testWidgets('Q81 · 계약 A12 가입 여부 확인 호출이 실패하면(끊김·429) 이메일 화면에 남고 오류 줄만 보인다 (「없다」로 보지 않는다)', (tester) async {
      final bed = await openLogin(tester);
      bed.auth.emailExistsFailure = const AuthFailure(invalidCredentials: false, message: 'Request rate limit reached');
      await toEmailScreen(tester);
      await submitEmail(tester, 'a@b.com');

      expect(find.text('Request rate limit reached'), findsOneWidget);
      expect(semanticsStarting('로그인 오류'), findsOneWidget);
      expect(find.text('로그인 / 회원 가입'), findsOneWidget, reason: '이메일 화면에 남는다');
      expect(find.text('회원가입'), findsNothing, reason: '가입 화면으로 가지 않는다');
      expect(find.text('비밀번호'), findsNothing);
      expect(field, findsOneWidget);
      expect((tester.widget<TextField>(field).controller!.text), 'a@b.com', reason: '넣은 이메일은 남는다');

      // 다시 눌러 성공하면 오류 줄이 사라지고 다음 화면으로 간다.
      bed.auth
        ..emailExistsFailure = null
        ..emailExistsResult = true;
      await tapText(tester, '다음');
      expect(semanticsStarting('로그인 오류'), findsNothing);
      expect(semantics('로그인 비밀번호'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('Q81 호출 중에는 「다음」 이 다시 눌리지 않아 서버를 한 번만 부른다', (tester) async {
      final bed = await openLogin(tester);
      final gate = bed.auth.emailExistsGate = Completer<void>();
      await toEmailScreen(tester);
      await tester.enterText(field, 'a@b.com');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, '다음'));
      await tester.pump();
      expect(buttonOf(tester, '다음').onPressed, isNull);
      await tester.tap(find.widgetWithText(FilledButton, '다음'), warnIfMissed: false);
      gate.complete();
      await settle(tester);
      expect(bed.auth.emailExistsCalls, hasLength(1));
      await closeApp(tester, bed);
    });
  });

  group('§6 계약 3장 접근성 이름', () {
    testWidgets('이메일 화면의 접근성 이름: 로그인 이메일·다음·뒤로, 오류가 있을 때만 로그인 오류', (tester) async {
      final bed = await openLogin(tester);
      await toEmailScreen(tester);
      expect(semantics('로그인 이메일'), findsOneWidget);
      expect(semantics('다음'), findsOneWidget);
      expect(semantics('뒤로'), findsOneWidget);
      expect(semanticsStarting('로그인 오류'), findsNothing);
      await closeApp(tester, bed);
    });
  });

  testWidgets('B-flutter §6 연결 값이 없는 앱(TodoApp())은 0단계 확인 화면 모음을 연다', (tester) async {
    await tester.pumpWidget(const TodoApp());
    expect(find.text('한글 입력'), findsOneWidget);
    expect(find.text('이메일로 로그인'), findsNothing);
  });
}
