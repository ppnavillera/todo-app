import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dev/auth_probe.dart';
import '../dev/auth_probe_auth.dart';
import '../dev/probe_home.dart';
import '../features/auth/auth_link_events.dart';
import '../features/auth/reset_link.dart';
import '../features/auth/reset_password_screen.dart';
import '../platform/auth_redirect/auth_redirect.dart';
import 'app_services.dart';
import 'app_theme.dart';
import 'auth_gate.dart';
import 'auth_link_state.dart';
import 'session_routes.dart';

/// 앱 뿌리. 라우팅(go_router)·반응형 틀은 4단계에서 붙인다.
///
/// [services] 가 있으면(Supabase 연결 값이 있는 앱) 시작 화면은 로그인/기본함이고(`AuthGate`), `/reset-password` 는
/// 정식 재설정 화면이다(4A-1). 0단계 위험 확인 화면 모음은 `/dev` 로 옮겨 남는다.
/// [services] 가 없으면 지금처럼 확인 화면 모음을 열고 `/reset-password` 는 0단계 인증 확인 화면이다.
/// [auth] 가 null 이면 Supabase 연결 값이 없는 것이다 (0단계 인증 확인 화면용).
class TodoApp extends StatefulWidget {
  const TodoApp({super.key, this.auth, this.redirectTo, this.services});

  final ProbeAuth? auth;

  /// 로그인·받은편지함·동기화에 쓰는 서비스 묶음. 테스트는 가짜를 넣는다.
  final AppServices? services;

  /// 재설정 메일의 돌아올 주소. 기본은 플랫폼에 맞는 값이다.
  final String? redirectTo;

  @override
  State<TodoApp> createState() => _TodoAppState();
}

/// 0단계 위험 확인 화면 모음 경로 (스프린트 1T 부터 `/` 는 로그인/받은편지함).
const String devPath = '/dev';

class _TodoAppState extends State<TodoApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  AuthProbeController? _controller;

  /// 정식 앱(`services` 있음)의 재설정 링크 결과. 0단계 확인 화면 컨트롤러([_controller])는 `/dev` 용으로 따로 둔다.
  AuthLinkState? _link;
  final _resetRoutes = _ResetRouteTracker();
  final _sessionRoutes = SessionRoutes(keepAbove: devPath);

  @override
  void initState() {
    super.initState();
    final auth = widget.auth;
    if (auth == null) {
      return;
    }
    // /dev 의 0단계 확인 화면(「Supabase 로그인·재설정」)은 services 가 있어도 늘 컨트롤러를 받는다 (0단계 동작 그대로).
    final controller = AuthProbeController(
      auth: auth,
      redirectTo: widget.redirectTo ?? resetPasswordRedirectUrl(),
    );
    _controller = controller;
    if (widget.services != null) {
      // 정식 앱: 재설정 링크 결과는 정식 재설정 화면이 받는다. 확인 화면 컨트롤러는 화면을 열지 않는다.
      final link = AuthLinkState(_ProbeAuthLinkEvents(auth));
      _link = link;
      if (link.hadLinkResult) {
        _openResetPage();
      }
      link.linkResults.listen((_) => _openResetPage());
      return;
    }
    if (controller.hadLinkResult) {
      _openAuthPage();
    }
    controller.linkResults.listen((_) => _openAuthPage());
  }

  @override
  void dispose() {
    _controller?.dispose();
    _link?.dispose();
    super.dispose();
  }

  /// 재설정 링크 결과가 오면 인증 확인 화면을 연다 (안드로이드 앱 링크로 앱이 열린 경우, 0단계 확인 화면 모음 앱).
  void _openAuthPage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = _controller;
      if (!mounted || controller == null || controller.pageOpen) {
        return;
      }
      _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => AuthProbePage(controller: controller),
        ),
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// 재설정 링크 결과가 오면 정식 재설정 화면을 연다 (안드로이드 앱 링크로 앱이 열린 경우). 이미 열려 있으면 다시 열지 않는다.
  void _openResetPage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _resetRoutes.isOpen) {
        return;
      }
      unawaited(_navigatorKey.currentState?.pushNamed<void>(resetPasswordPath));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Route<void>? _onGenerateRoute(RouteSettings settings) {
    final path = Uri.tryParse(settings.name ?? '')?.path;
    if (path == resetPasswordPath) {
      final formal = widget.services != null;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => formal
            ? const ResetPasswordScreen()
            : AuthProbePage(controller: _controller),
      );
    }
    if (path == devPath) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => ProbeHomePage(authController: _controller),
      );
    }
    return null;
  }

  Widget _home() => widget.services == null
      ? ProbeHomePage(authController: _controller)
      : AuthGate(routes: _sessionRoutes);

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: '할일앱',
      debugShowCheckedModeBanner: false, // 4A-1 단계 0: 디버그 띠 끔
      navigatorKey: _navigatorKey,
      navigatorObservers: [_resetRoutes, _sessionRoutes],
      theme: buildAppTheme(),
      home: _home(),
      onGenerateRoute: _onGenerateRoute,
      onUnknownRoute: (settings) =>
          MaterialPageRoute<void>(settings: settings, builder: (_) => _home()),
    );
    final services = widget.services;
    if (services == null) {
      return app;
    }
    final link = _link;
    return ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(services),
        if (link != null) resetLinkProvider.overrideWithValue(link),
      ],
      child: app,
    );
  }
}

/// 0단계 확인용 인증 호출(`ProbeAuth.events`)을 정식 쪽의 링크 결과 이벤트(`AuthLinkEvents`)로 바꾸는 얇은 어댑터 (4A-2 K7 (가)).
/// 이 이벤트 변환이 `lib/dev` 와 정식 화면 사이의 유일한 이음매다. `events` 를 부를 때마다 원본 스트림을 그대로 이어 붙여(느긋한 `expand`),
/// 처음 듣는 쪽에게 이번 실행의 링크 결과를 다시 보내 주는 원본 성질을 그대로 이어받는다. 일반 로그인(`ProbeSignedIn`)은 링크 결과가 아니라 걸러 낸다.
class _ProbeAuthLinkEvents implements AuthLinkEvents {
  _ProbeAuthLinkEvents(this._auth);

  final ProbeAuth _auth;

  @override
  Stream<AuthLinkEvent> get events => _auth.events.expand(_convert);

  static Iterable<AuthLinkEvent> _convert(ProbeAuthEvent event) =>
      switch (event) {
        ProbeSignedIn() => const <AuthLinkEvent>[],
        ProbeSignedOut() => const [AuthLinkSignedOut()],
        ProbePasswordRecovery() ||
        ProbeCodeExchangeSucceeded() => const [AuthLinkRecoveryCaught()],
        ProbeCodeExchangeFailed(:final expired) => [
          AuthLinkCodeFailed(expired: expired),
        ],
      };
}

/// `/reset-password` 경로가 열려 있는지 센다 (웹은 처음 주소로 이미 열려 있을 수 있어, 링크 결과가 와도 또 열지 않으려고).
class _ResetRouteTracker extends NavigatorObserver {
  int _open = 0;

  bool get isOpen => _open > 0;

  static bool _isReset(Route<dynamic>? route) =>
      Uri.tryParse(route?.settings.name ?? '')?.path == resetPasswordPath;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isReset(route)) {
      _open++;
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isReset(route) && _open > 0) {
      _open--;
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isReset(route) && _open > 0) {
      _open--;
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (_isReset(oldRoute) && _open > 0) {
      _open--;
    }
    if (_isReset(newRoute)) {
      _open++;
    }
  }
}
