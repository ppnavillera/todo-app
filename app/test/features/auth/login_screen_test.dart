import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/features/auth/auth_service.dart';

import '../../support/app_harness.dart';
import '../../support/rows.dart';

Future<AppTestBed> openLogin(WidgetTester tester, {bool seedInbox = false}) async {
  final bed = AppTestBed();
  if (seedInbox) {
    await tester.runAsync(() async {
      bed.harness.remote.addList(serverList(id: 'list-inbox', changedAt: '2026-11-10T08:00:00.000000+00:00'));
    });
  }
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return bed;
}

Finder get field => find.byType(TextField);

Future<void> tapText(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await settle(tester);
}

/// 첫 화면에서 「이메일로 로그인」 을 눌러 이메일 화면까지 간다.
Future<void> toEmailScreen(WidgetTester tester) async {
  await tester.tap(semantics('이메일로 로그인'));
  await settle(tester);
}

/// 이메일을 넣고 「다음」 까지 누른다.
Future<void> submitEmail(WidgetTester tester, String email) async {
  await tester.enterText(field, email);
  await tester.pump();
  await tapText(tester, '다음');
}

FilledButton buttonOf(WidgetTester tester, String label) => tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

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

  group('§6 Q81 · 계약 A8·A9 가입 화면', () {
    Future<AppTestBed> toSignUp(WidgetTester tester, {bool seedInbox = false}) async {
      final bed = await openLogin(tester, seedInbox: seedInbox);
      bed.auth.emailExistsResult = false;
      await toEmailScreen(tester);
      await submitEmail(tester, '  New@Example.com ');
      return bed;
    }

    testWidgets('§6 없는 이메일 → 「회원가입」 화면: 안내에 정리한 이메일, 힌트 「비밀번호 설정: 8~64자」, 표시 이름 칸 없음, 「←」', (tester) async {
      final bed = await toSignUp(tester);

      expect(find.text('회원가입'), findsNWidgets(2), reason: '제목과 단추');
      expect(find.text('new@example.com을(를) 사용하여 가입하세요.'), findsOneWidget);
      expect(find.text('비밀번호 설정: 8~64자'), findsOneWidget);
      expect(field, findsOneWidget, reason: '표시 이름 칸이 없다 — 비밀번호 칸 하나뿐');
      expect(tester.widget<TextField>(field).obscureText, isTrue);
      expect(semantics('가입 비밀번호'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '회원가입'), findsOneWidget);
      expect(semantics('비밀번호 표시'), findsOneWidget);
      expect(semantics('뒤로'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('Q81 · A8 가입 화면의 「←」 → 이메일 화면, 넣은 이메일은 그대로 남는다', (tester) async {
      final bed = await toSignUp(tester);
      await tester.tap(semantics('뒤로'));
      await settle(tester);

      expect(find.text('로그인 / 회원 가입'), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, '  New@Example.com ');
      await closeApp(tester, bed);
    });

    testWidgets('Q81 시스템 뒤로 가기도 「←」 와 같다 (가입 화면 → 이메일 화면 → 첫 화면)', (tester) async {
      final bed = await toSignUp(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('로그인 / 회원 가입'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(semantics('이메일로 로그인'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§6 경계 가입 비밀번호: 7·65자는 「회원가입」 이 눌리지 않고 8·64자는 눌린다', (tester) async {
      final bed = await toSignUp(tester);

      Future<bool> enabledFor(String text) async {
        await tester.enterText(field, text);
        await tester.pump();
        return buttonOf(tester, '회원가입').onPressed != null;
      }

      expect(await enabledFor(''), isFalse);
      expect(await enabledFor('1234567'), isFalse);
      expect(await enabledFor('12345678'), isTrue);
      expect(await enabledFor('a' * 64), isTrue);
      expect(await enabledFor('a' * 65), isFalse);
      await closeApp(tester, bed);
    });

    testWidgets('Q81 가입하면 정리한 이메일과 비밀번호로 가입 호출이 한 번 가고 메일 확인 없이 기본함이 열린다', (tester) async {
      final bed = await toSignUp(tester, seedInbox: true);
      await tester.enterText(field, 'pass-1234');
      await tester.pump();
      await tapText(tester, '회원가입');

      expect(bed.auth.signUpCalls, [(email: 'new@example.com', password: 'pass-1234')]);
      expect(semantics('받은편지함 화면'), findsOneWidget);
      expect(find.text('회원가입'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('Q81 · 계약 A10 그 사이 가입된 이메일이면 「이미 가입된 이메일입니다.」 가 보이고 로그인되지 않는다', (tester) async {
      final bed = await toSignUp(tester);
      bed.auth.signUpFailure = const AuthFailure(invalidCredentials: false, emailTaken: true, message: 'User already registered');
      await tester.enterText(field, 'pass-1234');
      await tester.pump();
      await tapText(tester, '회원가입');

      expect(find.text('이미 가입된 이메일입니다.'), findsOneWidget);
      expect(find.text('User already registered'), findsNothing);
      expect(semanticsStarting('로그인 오류'), findsOneWidget);
      expect(semantics('받은편지함 화면'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('Q81 · 계약 A11b 서버가 가입을 거절하면(72바이트 넘는 한글 등) 서버 안내가 그대로 보이고 로그인되지 않는다', (tester) async {
      final bed = await toSignUp(tester);
      bed.auth.signUpFailure = const AuthFailure(invalidCredentials: false, message: 'Password cannot be longer than 72 bytes');
      await tester.enterText(field, '가' * 25);
      await tester.pump();
      await tapText(tester, '회원가입');

      expect(find.text('Password cannot be longer than 72 bytes'), findsOneWidget);
      expect(find.text('이미 가입된 이메일입니다.'), findsNothing);
      expect(semantics('받은편지함 화면'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('Q81 눈 단추는 비밀번호를 보이고 가린다', (tester) async {
      final bed = await toSignUp(tester);
      expect(tester.widget<TextField>(field).obscureText, isTrue);
      await tester.tap(semantics('비밀번호 표시'));
      await tester.pump();
      expect(tester.widget<TextField>(field).obscureText, isFalse);
      await tester.tap(semantics('비밀번호 표시'));
      await tester.pump();
      expect(tester.widget<TextField>(field).obscureText, isTrue);
      await closeApp(tester, bed);
    });
  });

  group('§6 Q81 · 계약 A11 비밀번호 화면', () {
    Future<AppTestBed> toPassword(WidgetTester tester, {bool seedInbox = false}) async {
      final bed = await openLogin(tester, seedInbox: seedInbox);
      bed.auth.emailExistsResult = true;
      await toEmailScreen(tester);
      await submitEmail(tester, 'a@example.com');
      return bed;
    }

    testWidgets('Q81 있는 이메일 → 비밀번호 화면: 「비밀번호」 칸(가림), 「로그인」, 「비밀번호 찾기」, 「←」', (tester) async {
      final bed = await toPassword(tester);

      expect(semantics('로그인 비밀번호'), findsOneWidget);
      expect(semantics('로그인 버튼'), findsOneWidget);
      expect(semantics('비밀번호 찾기'), findsOneWidget);
      expect(semantics('뒤로'), findsOneWidget);
      expect(find.text('로그인'), findsOneWidget);
      expect(find.text('비밀번호 찾기'), findsOneWidget);
      expect(tester.widget<TextField>(field).obscureText, isTrue);
      expect(find.text('a@example.com'), findsOneWidget, reason: '어느 이메일로 로그인하는지 보인다');
      await closeApp(tester, bed);
    });

    testWidgets('Q81 비밀번호 화면의 「←」 → 이메일 화면, 넣은 이메일은 남는다', (tester) async {
      final bed = await toPassword(tester);
      await tester.tap(semantics('뒤로'));
      await settle(tester);

      expect(find.text('로그인 / 회원 가입'), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, 'a@example.com');
      await closeApp(tester, bed);
    });

    testWidgets('§6 로그인에는 길이 검사가 없다: 1자도 호출하고, 빈 칸이면 호출하지 않는다', (tester) async {
      final bed = await toPassword(tester, seedInbox: true);
      expect(buttonOf(tester, '로그인').onPressed, isNull, reason: '빈 칸');

      bed.auth.failure = const AuthFailure(invalidCredentials: true, message: 'x');
      await tester.enterText(field, 'a');
      await tester.pump();
      await tapText(tester, '로그인');
      expect(bed.auth.signInCalls, [(email: 'a@example.com', password: 'a')]);
      await closeApp(tester, bed);
    });

    testWidgets('00 §6 로그인하면 정리한 이메일과 비밀번호가 전달되고 성공하면 기본함이 열린다', (tester) async {
      final bed = await toPassword(tester, seedInbox: true);
      await tester.enterText(field, 'pass-1234');
      await tester.pump();
      await tapText(tester, '로그인');

      expect(bed.auth.signInCalls, [(email: 'a@example.com', password: 'pass-1234')]);
      expect(semantics('받은편지함 화면'), findsOneWidget);
      expect(semantics('로그인 비밀번호'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('§7.3 INVALID_CREDENTIALS 틀린 비밀번호 → 「이메일 또는 비밀번호가 올바르지 않습니다.」 (Q7), 목록은 열리지 않는다', (tester) async {
      final bed = await toPassword(tester);
      bed.auth.failure = const AuthFailure(invalidCredentials: true, message: 'Invalid login credentials');
      await tester.enterText(field, 'wrong-pass');
      await tester.pump();
      await tapText(tester, '로그인');

      expect(find.text('이메일 또는 비밀번호가 올바르지 않습니다.'), findsOneWidget);
      expect(semanticsStarting('로그인 오류'), findsOneWidget);
      expect(semantics('받은편지함 화면'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('Q30 · 계약 A11b 자격 증명 말고 다른 실패(끊김·429)는 그 문구가 아니라 SDK 오류를 그대로 한 줄 보인다', (tester) async {
      final bed = await toPassword(tester);
      bed.auth.failure = const AuthFailure(invalidCredentials: false, message: 'Request rate limit reached');
      await tester.enterText(field, 'pass-1234');
      await tester.pump();
      await tapText(tester, '로그인');

      expect(find.text('Request rate limit reached'), findsOneWidget);
      expect(find.text('이메일 또는 비밀번호가 올바르지 않습니다.'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('ITEM-115 「비밀번호 찾기」 → 재설정 요청이 한 번 나가고 안내(「←」 있음)가 보인다, 「←」 → 비밀번호 화면', (tester) async {
      final bed = await toPassword(tester);
      await tester.tap(semantics('비밀번호 찾기'));
      await settle(tester);

      expect(bed.auth.resetRequests, ['a@example.com']);
      expect(find.text('a@example.com(으)로 비밀번호 재설정 메일을 보냈습니다. 메일함을 확인하세요.'), findsOneWidget);
      expect(semantics('뒤로'), findsOneWidget);

      await tester.tap(semantics('뒤로'));
      await settle(tester);
      expect(semantics('로그인 비밀번호'), findsOneWidget);
      expect(bed.auth.resetRequests, hasLength(1));
      await closeApp(tester, bed);
    });

    testWidgets('ITEM-115 재설정 요청이 실패하면(429 등) 안내로 가지 않고 비밀번호 화면에 SDK 오류 한 줄이 보인다', (tester) async {
      final bed = await toPassword(tester);
      bed.auth.resetRequestFailure = const AuthFailure(invalidCredentials: false, message: 'email rate limit exceeded');
      await tester.tap(semantics('비밀번호 찾기'));
      await settle(tester);

      expect(find.text('email rate limit exceeded'), findsOneWidget);
      expect(semanticsStarting('로그인 오류'), findsOneWidget);
      expect(semantics('로그인 비밀번호'), findsOneWidget);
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
