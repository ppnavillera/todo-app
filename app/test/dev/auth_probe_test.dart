import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/dev/auth_probe.dart';
import 'package:todo_app/dev/auth_probe_auth.dart';

const _redirect = 'io.github.ppnavillera.halilapp://reset-password';

/// 가짜 인증. 호출을 기록하고, 이벤트는 테스트가 직접 내보낸다.
class FakeProbeAuth implements ProbeAuth {
  FakeProbeAuth({this.currentUserEmail, List<ProbeAuthEvent> replay = const []}) : _replay = replay;

  @override
  String? currentUserEmail;

  final List<ProbeAuthEvent> _replay;
  final _controller = StreamController<ProbeAuthEvent>.broadcast(sync: true);

  final signInCalls = <({String email, String password})>[];
  final resetCalls = <({String email, String redirectTo})>[];
  int signOutCalls = 0;

  ProbeAuthFailure? signInFailure;
  ProbeAuthFailure? resetFailure;

  @override
  Stream<ProbeAuthEvent> get events => Stream<ProbeAuthEvent>.multi((c) {
        _replay.forEach(c.add);
        final sub = _controller.stream.listen(c.add);
        c.onCancel = sub.cancel;
      }, isBroadcast: true);

  void emit(ProbeAuthEvent event) => _controller.add(event);

  @override
  Future<void> signIn({required String email, required String password}) async {
    signInCalls.add((email: email, password: password));
    final failure = signInFailure;
    if (failure != null) {
      throw failure;
    }
    currentUserEmail = email;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    currentUserEmail = null;
  }

  @override
  Future<void> requestPasswordReset({required String email, required String redirectTo}) async {
    resetCalls.add((email: email, redirectTo: redirectTo));
    final failure = resetFailure;
    if (failure != null) {
      throw failure;
    }
  }
}

/// 화면 아래쪽 칸까지 그려지도록 세로로 길게 둔다.
void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<AuthProbeController> _pumpPage(WidgetTester tester, FakeProbeAuth auth) async {
  _tallView(tester);
  final controller = AuthProbeController(auth: auth, redirectTo: _redirect);
  addTearDown(controller.dispose);
  await tester.pumpWidget(MaterialApp(home: AuthProbePage(controller: controller)));
  return controller;
}

Finder _field(String label) => find.widgetWithText(TextField, label);

Future<void> _signInWith(WidgetTester tester, String email, String password) async {
  await tester.enterText(_field('이메일'), email);
  await tester.enterText(_field('비밀번호'), password);
  await tester.tap(find.widgetWithText(FilledButton, '로그인'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('00 §6 이메일 로그인: 이메일·비밀번호가 인증 호출에 전달되고 현재 사용자 이메일이 보인다', (tester) async {
    final auth = FakeProbeAuth();
    await _pumpPage(tester, auth);

    await _signInWith(tester, 'test@example.com', 'pw-12345678');

    expect(auth.signInCalls, [(email: 'test@example.com', password: 'pw-12345678')]);
    expect(tester.widget<Text>(find.byKey(const Key('current-email'))).data, 'test@example.com');
  });

  testWidgets('00 §6 로그아웃: 로그아웃하면 현재 사용자 이메일이 사라진다', (tester) async {
    final auth = FakeProbeAuth(currentUserEmail: 'test@example.com');
    await _pumpPage(tester, auth);
    expect(tester.widget<Text>(find.byKey(const Key('current-email'))).data, 'test@example.com');

    await tester.tap(find.widgetWithText(FilledButton, '로그아웃'));
    await tester.pumpAndSettle();

    expect(find.text('test@example.com'), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('current-email'))).data, '(로그인 안 됨)');
  });

  testWidgets('00 §6 로그아웃은 signOut 을 부른다(갱신 토큰 폐기): 정확히 한 번, 범위 인자 없이', (tester) async {
    final auth = FakeProbeAuth(currentUserEmail: 'test@example.com');
    await _pumpPage(tester, auth);

    await tester.tap(find.widgetWithText(FilledButton, '로그아웃'));
    await tester.pumpAndSettle();

    // ProbeAuth.signOut 은 범위 인자를 받지 않는다. 호출 횟수만 확인한다.
    expect(auth.signOutCalls, 1);
  });

  testWidgets('00 §6 로그인 실패: 오류 문구가 보이고 사용자 이메일은 보이지 않는다', (tester) async {
    final auth = FakeProbeAuth()..signInFailure = const ProbeAuthFailure('Invalid login credentials');
    await _pumpPage(tester, auth);

    await _signInWith(tester, 'test@example.com', 'wrong-password');

    expect(find.text('Invalid login credentials'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('current-email'))).data, '(로그인 안 됨)');
  });

  testWidgets('00 §6 로그인 실패: 이메일 또는 비밀번호 칸이 비어 있으면 인증 호출이 일어나지 않는다', (tester) async {
    final auth = FakeProbeAuth();
    await _pumpPage(tester, auth);

    await _signInWith(tester, '', 'pw-12345678');
    await _signInWith(tester, 'test@example.com', '');
    await _signInWith(tester, '   ', '');

    expect(auth.signInCalls, isEmpty);
    expect(find.byKey(const Key('auth-error')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('auth-error'))).data, isNot('(오류 없음)'));
  });

  testWidgets('00 §6 재설정 메일 요청: 이메일과 돌아올 주소가 전달되고 성공이 보인다', (tester) async {
    final auth = FakeProbeAuth();
    await _pumpPage(tester, auth);

    await tester.enterText(_field('재설정 메일 받을 이메일'), 'mail@example.com');
    await tester.tap(find.widgetWithText(FilledButton, '재설정 메일 요청'));
    await tester.pumpAndSettle();

    expect(auth.resetCalls, [(email: 'mail@example.com', redirectTo: _redirect)]);
    expect(tester.widget<Text>(find.byKey(const Key('reset-status'))).data, contains('성공'));
    expect(tester.widget<Text>(find.byKey(const Key('auth-error'))).data, '(오류 없음)');
  });

  testWidgets('00 §6 재설정 메일 요청: 요청 오류(횟수 제한)는 오류 문구로 보인다', (tester) async {
    final auth = FakeProbeAuth()..resetFailure = const ProbeAuthFailure('email rate limit exceeded');
    await _pumpPage(tester, auth);

    await tester.enterText(_field('재설정 메일 받을 이메일'), 'mail@example.com');
    await tester.tap(find.widgetWithText(FilledButton, '재설정 메일 요청'));
    await tester.pumpAndSettle();

    expect(find.text('email rate limit exceeded'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('reset-status'))).data, contains('실패'));
  });

  testWidgets('00 §6 재설정 메일 요청: 이메일 칸이 비어 있으면 인증 호출이 일어나지 않는다', (tester) async {
    final auth = FakeProbeAuth();
    await _pumpPage(tester, auth);

    await tester.tap(find.widgetWithText(FilledButton, '재설정 메일 요청'));
    await tester.pumpAndSettle();

    expect(auth.resetCalls, isEmpty);
  });

  group('00 §6 재설정용 세션', () {
    const caught = '재설정용 세션이 잡혔다';
    const notCaught = '재설정용 세션이 잡히지 않음';

    testWidgets('00 §6 재설정용 세션 이벤트: passwordRecovery 를 받으면 "잡혔다"와 이메일이 보인다', (tester) async {
      final auth = FakeProbeAuth();
      await _pumpPage(tester, auth);
      expect(find.text(notCaught), findsOneWidget);

      auth.emit(const ProbePasswordRecovery('mail@example.com'));
      await tester.pump();

      expect(find.text(caught), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('recovery-email'))).data, 'mail@example.com');
    });

    testWidgets('00 §6 재설정용 세션 코드 교환: /reset-password 코드 교환이 성공하면 "잡혔다"와 이메일이 보인다', (tester) async {
      final auth = FakeProbeAuth();
      await _pumpPage(tester, auth);

      auth.emit(const ProbeCodeExchangeSucceeded('mail@example.com'));
      await tester.pump();

      expect(find.text(caught), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('recovery-email'))).data, 'mail@example.com');
    });

    testWidgets('00 §6 재설정용 세션 코드 교환: 교환이 실패하면 "잡히지 않음"과 오류가 보인다', (tester) async {
      final auth = FakeProbeAuth();
      await _pumpPage(tester, auth);

      auth.emit(const ProbeCodeExchangeFailed('invalid flow state'));
      await tester.pump();

      expect(find.text(notCaught), findsOneWidget);
      expect(find.text(caught), findsNothing);
      expect(find.text('invalid flow state'), findsOneWidget);
    });

    testWidgets('00 §6 재설정용 세션 기존 로그인만 있으면 잡히지 않음: 복원된 일반 세션은 현재 사용자 이메일에만 나온다', (tester) async {
      final auth = FakeProbeAuth(currentUserEmail: 'old@example.com');
      await _pumpPage(tester, auth);

      expect(find.text(notCaught), findsOneWidget);
      expect(find.text(caught), findsNothing);
      expect(find.text('old@example.com'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('current-email'))).data, 'old@example.com');
      expect(find.byKey(const Key('recovery-email')), findsNothing);
    });

    testWidgets('00 §6 재설정용 세션 기존 로그인만 있으면 잡히지 않음: 이벤트가 전혀 없으면 잡히지 않음', (tester) async {
      await _pumpPage(tester, FakeProbeAuth());

      expect(find.text(notCaught), findsOneWidget);
      expect(find.text('(오류 없음)'), findsOneWidget);
    });

    testWidgets('00 §6 재설정용 세션 이벤트: 화면을 열기 전에 받은 링크 결과도 다시 보내 줘 화면에 보인다', (tester) async {
      final auth = FakeProbeAuth(replay: [const ProbeCodeExchangeSucceeded('mail@example.com')]);
      final controller = await _pumpPage(tester, auth);

      expect(controller.hadLinkResult, isTrue);
      expect(find.text(caught), findsOneWidget);
    });

    testWidgets('00 §6 재설정용 세션 이벤트: 로그아웃하면 재설정용 세션 표시도 사라진다', (tester) async {
      final auth = FakeProbeAuth();
      await _pumpPage(tester, auth);
      auth.emit(const ProbePasswordRecovery('mail@example.com'));
      await tester.pump();
      expect(find.text(caught), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, '로그아웃'));
      await tester.pumpAndSettle();

      expect(find.text(notCaught), findsOneWidget);
    });

    testWidgets('00 §6 재설정용 세션 이벤트: 토큰·코드 값은 화면에 그려지지 않는다', (tester) async {
      // 이벤트에는 토큰·코드 필드가 없다. 가짜가 이메일·메시지만 내보내므로 화면에는 그 값만 있다.
      final auth = FakeProbeAuth();
      await _pumpPage(tester, auth);
      auth.emit(const ProbeCodeExchangeFailed('invalid flow state'));
      await tester.pump();

      final shown = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join('\n');
      expect(shown, isNot(contains('code=')));
      expect(shown, isNot(contains('access_token')));
      expect(shown, isNot(contains('refresh_token')));
    });

    testWidgets('00 §6 재설정 링크 결과가 오면 앱이 인증 확인 화면을 연다 (안드로이드 앱 링크로 열릴 때)', (tester) async {
      _tallView(tester);
      final auth = FakeProbeAuth();
      await tester.pumpWidget(TodoApp(auth: auth, redirectTo: _redirect));
      expect(find.byType(AuthProbePage), findsNothing);

      auth.emit(const ProbeCodeExchangeFailed('invalid flow state'));
      await tester.pumpAndSettle();

      expect(find.byType(AuthProbePage), findsOneWidget);
      expect(find.text(notCaught), findsOneWidget);
      expect(find.text('invalid flow state'), findsOneWidget);
    });
  });

  testWidgets('00 §6 /reset-password 경로로 열면 404 가 아니라 인증 확인 화면이 열린다 (웹 재설정 경로)', (tester) async {
    _tallView(tester);
    tester.platformDispatcher.defaultRouteNameTestValue = '/reset-password?code=invalid';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);

    await tester.pumpWidget(TodoApp(auth: FakeProbeAuth(), redirectTo: _redirect));
    await tester.pumpAndSettle();

    expect(find.byType(AuthProbePage), findsOneWidget);
    expect(find.text('재설정용 세션이 잡히지 않음'), findsOneWidget);
  });
}
