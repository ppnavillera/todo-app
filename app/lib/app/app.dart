import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dev/auth_probe.dart';
import '../dev/auth_probe_auth.dart';
import '../dev/probe_home.dart';
import '../platform/auth_redirect/auth_redirect.dart';
import 'app_services.dart';
import 'auth_gate.dart';

/// 앱 뿌리. 라우팅(go_router)·반응형 틀은 4단계에서 붙인다.
///
/// [services] 가 있으면(Supabase 연결 값이 있는 앱) 시작 화면은 로그인/받은편지함이고(`AuthGate`),
/// 0단계 위험 확인 화면 모음은 `/dev` 로 옮겨 남는다. [services] 가 없으면 지금처럼 확인 화면 모음을 연다.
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

  @override
  void initState() {
    super.initState();
    final auth = widget.auth;
    if (auth != null) {
      final controller = AuthProbeController(
        auth: auth,
        redirectTo: widget.redirectTo ?? resetPasswordRedirectUrl(),
      );
      _controller = controller;
      if (controller.hadLinkResult) {
        _openAuthPage();
      }
      controller.linkResults.listen((_) => _openAuthPage());
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// 재설정 링크 결과가 오면 인증 확인 화면을 연다 (안드로이드 앱 링크로 앱이 열린 경우).
  void _openAuthPage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = _controller;
      if (!mounted || controller == null || controller.pageOpen) {
        return;
      }
      _navigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => AuthProbePage(controller: controller)));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Route<void>? _onGenerateRoute(RouteSettings settings) {
    final path = Uri.tryParse(settings.name ?? '')?.path;
    if (path == resetPasswordPath) {
      return MaterialPageRoute<void>(settings: settings, builder: (_) => AuthProbePage(controller: _controller));
    }
    if (path == devPath) {
      return MaterialPageRoute<void>(settings: settings, builder: (_) => ProbeHomePage(authController: _controller));
    }
    return null;
  }

  Widget _home() => widget.services == null ? ProbeHomePage(authController: _controller) : const AuthGate();

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: '할일앱',
      navigatorKey: _navigatorKey,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: _home(),
      onGenerateRoute: _onGenerateRoute,
      onUnknownRoute: (settings) => MaterialPageRoute<void>(settings: settings, builder: (_) => _home()),
    );
    final services = widget.services;
    if (services == null) {
      return app;
    }
    return ProviderScope(overrides: [appServicesProvider.overrideWithValue(services)], child: app);
  }
}
