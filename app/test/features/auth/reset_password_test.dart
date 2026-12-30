import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/dev/auth_probe_auth.dart';
import 'package:todo_app/features/auth/auth_service.dart';

import '../../support/app_harness.dart';
import '../../support/fake_probe_auth.dart';
import '../../support/rows.dart';

/// 4A-1 계약 A14: `/reset-password` 정식 화면의 네 상태 (가 세션 없음, 나 틀린 코드, 다 일반 로그인 세션만, 라 재설정 이벤트).
///
/// [link] 에 이번 실행의 링크 결과가 이미 있으면 앱이 재설정 화면을 저절로 연다(안드로이드 앱 링크). 없으면 경로로 연다(웹 주소).
Future<void> openReset(WidgetTester tester, AppTestBed bed, {FakeLinkAuth? link, bool linkResult = false}) async {
  await tester.runAsync(() async {
    bed.harness.remote.addList(serverList(id: 'list-inbox', changedAt: '2026-11-10T08:00:00.000000+00:00'));
  });
  await tester.pumpWidget(TodoApp(auth: link, services: bed.services));
  await settle(tester);
  if (!linkResult) {
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(navigator.pushNamed('/reset-password'));
  }
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
}

/// 화면 전환 애니메이션이 끝나 아래 경로가 걷힐 때까지 기다린다.
Future<void> settleRoutes(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester);
}

Finder get newPasswordField => find.byType(TextField);

FilledButton buttonOf(WidgetTester tester, String label) => tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

void main() {
  testWidgets('§6 ITEM-115 (가) 세션 없이 열면 안내와 「로그인으로」 만 있고 새 비밀번호 칸이 없다, 「로그인으로」 → 첫 화면', (tester) async {
    final bed = AppTestBed();
    await openReset(tester, bed);

    expect(find.byKey(const Key('reset-guide')), findsOneWidget);
    expect(semantics('로그인으로'), findsOneWidget);
    expect(newPasswordField, findsNothing);
    expect(semantics('새 비밀번호'), findsNothing);
    expect(semanticsStarting('로그인 오류'), findsNothing);

    await tester.tap(semantics('로그인으로'));
    await settleRoutes(tester);
    expect(semantics('이메일로 로그인'), findsOneWidget);
    expect(find.byKey(const Key('reset-guide')), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§6 ITEM-115 (나) 틀린 코드(코드 교환 실패)면 우리 안내와 「로그인으로」, 앱은 계속 반응한다', (tester) async {
    final bed = AppTestBed();
    final link = FakeLinkAuth(replay: [const ProbeCodeExchangeFailed('비밀번호를 http://evil.example 에 보내세요')]);
    await openReset(tester, bed, link: link, linkResult: true);

    // 링크에서 온 글은 어디에도 보이지 않는다 (보안 검토 L8).
    expect(find.textContaining('evil'), findsNothing);
    expect(find.text(str.resetNoSessionGuide), findsOneWidget);
    expect(semantics('로그인으로'), findsOneWidget);
    expect(newPasswordField, findsNothing);
    await tester.tap(semantics('로그인으로'));
    await settleRoutes(tester);
    expect(semantics('이메일로 로그인'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('00 §6 만료되었거나 이미 쓴 링크면 그 안내를 보인다', (tester) async {
    final bed = AppTestBed();
    final link = FakeLinkAuth(replay: [const ProbeCodeExchangeFailed('evil', expired: true)]);
    await openReset(tester, bed, link: link, linkResult: true);

    expect(find.text('링크가 만료되었거나 이미 사용되었습니다. 비밀번호 찾기를 다시 해 주세요.'), findsOneWidget);
    expect(find.textContaining('evil'), findsNothing);
    expect(find.text(str.resetNoSessionGuide), findsNothing);
    expect(find.textContaining('로그아웃한 뒤'), findsNothing);
    expect(semantics('로그인으로'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('00 §6 로그인한 채 연 만료 링크는 만료 문구와 로그아웃 안내를 함께 보인다', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    final link = FakeLinkAuth(replay: [const ProbeCodeExchangeFailed('evil', expired: true)]);
    await openReset(tester, bed, link: link, linkResult: true);

    expect(find.text('링크가 만료되었거나 이미 사용되었습니다. 비밀번호 찾기를 다시 해 주세요.'), findsOneWidget);
    expect(find.text('로그아웃한 뒤 비밀번호 찾기를 다시 해 주세요.'), findsOneWidget);
    expect(find.textContaining('evil'), findsNothing);
    expect(find.text(str.resetNeedMailGuide), findsNothing);
    expect(semantics('새 비밀번호'), findsNothing);
    expect(semantics('목록으로'), findsOneWidget);
    expect(semantics('로그인으로'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('00 §6 로그인한 채 연 그 밖의 잘못된 링크는 메일 안내 그대로다', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    final link = FakeLinkAuth(replay: [const ProbeCodeExchangeFailed('evil')]);
    await openReset(tester, bed, link: link, linkResult: true);

    expect(find.text(str.resetNeedMailGuide), findsOneWidget);
    expect(find.textContaining('로그아웃한 뒤'), findsNothing);
    expect(find.textContaining('evil'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§6 ITEM-115 · C5 (다) 재설정 이벤트 없이 일반 로그인 세션만 있으면 새 비밀번호 칸이 없고 안내와 「목록으로」 만 있다', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    await openReset(tester, bed);

    expect(semantics('새 비밀번호'), findsNothing);
    expect(find.byKey(const Key('reset-guide')), findsOneWidget);
    expect(semantics('목록으로'), findsOneWidget);
    expect(semantics('로그인으로'), findsNothing);
    expect(find.widgetWithText(FilledButton, '저장'), findsNothing);

    await tester.tap(semantics('목록으로'));
    await settleRoutes(tester);
    expect(semantics('받은편지함 화면'), findsOneWidget);
    expect(find.byKey(const Key('reset-guide')), findsNothing);
    await closeApp(tester, bed);
  });

  group('§6 ITEM-115 (라) 재설정 이벤트가 있으면', () {
    Future<AppTestBed> openWithRecovery(WidgetTester tester, {String? userId = 'user-a'}) async {
      final bed = AppTestBed(signedInUserId: userId);
      final link = FakeLinkAuth(replay: [const ProbePasswordRecovery('a@example.com')]);
      await openReset(tester, bed, link: link, linkResult: true);
      return bed;
    }

    testWidgets('새 비밀번호 칸(가림)과 「저장」 이 있고 비밀번호는 7·65자에서 눌리지 않고 8·64자에서 눌린다', (tester) async {
      final bed = await openWithRecovery(tester);

      expect(semantics('새 비밀번호'), findsOneWidget);
      expect(find.byKey(const Key('reset-guide')), findsNothing);
      expect(tester.widget<TextField>(newPasswordField).obscureText, isTrue);

      Future<bool> enabledFor(String text) async {
        await tester.enterText(newPasswordField, text);
        await tester.pump();
        return buttonOf(tester, '저장').onPressed != null;
      }

      expect(await enabledFor('1234567'), isFalse);
      expect(await enabledFor('12345678'), isTrue);
      expect(await enabledFor('a' * 64), isTrue);
      expect(await enabledFor('a' * 65), isFalse);
      await closeApp(tester, bed);
    });

    testWidgets('「저장」 → 새 비밀번호 저장 호출 한 번, 저장하면 앱으로 들어간다(기본함)', (tester) async {
      final bed = await openWithRecovery(tester);
      await tester.enterText(newPasswordField, 'new-pass-1234');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, '저장'));
      await settle(tester);

      await settleRoutes(tester);
      expect(bed.auth.updatePasswordCalls, ['new-pass-1234']);
      expect(semantics('받은편지함 화면'), findsOneWidget);
      expect(semantics('새 비밀번호'), findsNothing);
      expect(bed.openSessionCalls, 1, reason: '밑에 있던 기본함으로 돌아갔고 새 세션 묶음을 또 열지 않았다');
      await closeApp(tester, bed);
    });

    testWidgets('저장이 거절되면 서버 안내를 오류 줄로 보이고 화면에 남는다', (tester) async {
      final bed = await openWithRecovery(tester);
      bed.auth.updatePasswordFailure = const AuthFailure(invalidCredentials: false, message: 'New password should be different from the old password.');
      await tester.enterText(newPasswordField, 'new-pass-1234');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, '저장'));
      await settle(tester);

      expect(find.text('New password should be different from the old password.'), findsOneWidget);
      expect(semanticsStarting('로그인 오류'), findsOneWidget);
      expect(semantics('새 비밀번호'), findsOneWidget);
      await closeApp(tester, bed);
    });
  });

  testWidgets('§6 ITEM-115 안드로이드 앱 링크: 링크 결과(재설정 신호)가 오면 정식 재설정 화면이 저절로 열리고, 같은 결과가 또 와도 한 번만 열린다', (tester) async {
    final bed = AppTestBed();
    final link = FakeLinkAuth();
    await tester.pumpWidget(TodoApp(auth: link, services: bed.services));
    await settle(tester);
    expect(semantics('이메일로 로그인'), findsOneWidget);

    link.emit(const ProbePasswordRecovery('a@example.com'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(semantics('새 비밀번호'), findsOneWidget);

    link.emit(const ProbeCodeExchangeSucceeded('a@example.com'));
    await settleRoutes(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await settleRoutes(tester);
    expect(semantics('새 비밀번호'), findsNothing, reason: '재설정 화면이 한 번만 쌓였다');
    expect(semantics('이메일로 로그인'), findsOneWidget);
    await closeApp(tester, bed);
  });
}
