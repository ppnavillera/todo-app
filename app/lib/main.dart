import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import 'app/app.dart';
import 'app/app_services.dart';
import 'app/production_services.dart';
import 'dev/auth_probe_auth.dart';
import 'dev/foreground_service_probe.dart';
import 'dev/supabase_probe_auth.dart';
import 'platform/browser_context_menu/browser_context_menu.dart';
import 'platform/url_strategy/url_strategy.dart';

/// Supabase 연결 값. `--dart-define-from-file=.env` 로만 받는다 (소스에 적지 않는다, CLAUDE.md §7).
const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

/// 웹 자동 검사용 (criteria.md "Flutter 웹 테스트 준비"). `./init.sh` 가 true 로 넘긴다.
const bool _enableSemantics = bool.fromEnvironment('ENABLE_SEMANTICS');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureUrlStrategy();
  // runApp 앞 await 를 늘리지 않으려고 기다리지 않는다 (3C 계약). 메시지는 바로 보내져 첫 오른쪽 클릭 전에 반영된다.
  unawaited(disableBrowserContextMenu());
  if (_enableSemantics) {
    SemanticsBinding.instance.ensureSemantics();
  }
  initForegroundServiceProbe();

  ProbeAuth? auth;
  if (_supabaseUrl.isNotEmpty && _supabaseAnonKey.isNotEmpty) {
    try {
      auth = await SupabaseProbeAuth.initialize(url: _supabaseUrl, anonKey: _supabaseAnonKey);
    } on Object catch (e) {
      // 연결 값이 틀렸어도 다른 확인 화면은 열려야 한다. 인증 칸은 "연결 값이 없다"로 보인다.
      debugPrint('Supabase 초기화 실패: ${e.runtimeType}');
    }
  }
  // Supabase 연결이 됐을 때만 로그인/받은편지함 화면을 연다. 아니면 0단계 확인 화면 모음 그대로.
  final AppServices? services =
      auth == null ? null : createProductionServices(url: _supabaseUrl, anonKey: _supabaseAnonKey);
  runApp(TodoApp(auth: auth, services: services));
}
