/// [ProbeAuth] 의 Supabase 구현 (스프린트 0). 확인이 끝나면 `lib/dev/` 째로 지운다.
///
/// 재설정 링크(웹은 `/reset-password?code=…`, 안드로이드는 앱 링크)는 SDK 가 자동으로 처리한다
/// (`detectSessionInUri`). 이 클래스는 그 결과를 "이번 실행의 신호"로 바꿔서 내보낸다.
/// 토큰·코드 값은 어디에도 기록하거나 내보내지 않는다 (CLAUDE.md §7).
library;

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/rules/policies/policies.dart';
import '../platform/auth_redirect/auth_redirect.dart';
import 'auth_probe_auth.dart';

class SupabaseProbeAuth implements ProbeAuth {
  SupabaseProbeAuth._();

  /// `--dart-define` 로 받은 URL·anon 키로 SDK 를 초기화한다. 키를 소스에 적지 않는다.
  static Future<SupabaseProbeAuth> initialize({
    required String url,
    required String anonKey,
  }) async {
    final probe = SupabaseProbeAuth._();
    await Supabase.initialize(
      url: url,
      publishableKey: anonKey,
      // SDK 디버그 로그에 링크 주소(코드 포함)가 찍히지 않게 끈다 (CLAUDE.md §7, 계약 A11 f).
      debug: false,
      authOptions: FlutterAuthClientOptions(
        detectSessionInUriPredicate: probe._isAuthLink,
      ),
    );
    probe._listen();
    return probe;
  }

  final _live = StreamController<ProbeAuthEvent>.broadcast(sync: true);
  final _linkResults = <ProbeAuthEvent>[];
  StreamSubscription<AuthState>? _sub;

  /// 이번 실행에서 인증 링크(`code` 등)를 받았고 아직 결과가 나오지 않았다.
  bool _linkPending = false;

  GoTrueClient get _auth => Supabase.instance.client.auth;

  /// SDK 가 링크를 처리하기 직전에 부른다. 처음 웹 주소는 `initialize` 안에서 처리되므로
  /// 이 시점에 이미 상태 변화를 듣기 시작해 둬야 결과를 놓치지 않는다.
  bool _isAuthLink(Uri uri) {
    final isAuth = isResetPasswordLink(uri);
    if (isAuth) {
      _linkPending = true;
      _listen();
    }
    return isAuth;
  }

  void _listen() {
    _sub ??= _auth.onAuthStateChange.listen(_onState, onError: _onError);
  }

  void _onState(AuthState state) {
    final email = state.session?.user.email;
    switch (state.event) {
      case AuthChangeEvent.passwordRecovery:
        _linkPending = false;
        _emit(ProbePasswordRecovery(email), isLinkResult: true);
      case AuthChangeEvent.signedIn:
        if (_linkPending) {
          _linkPending = false;
          _emit(ProbeCodeExchangeSucceeded(email), isLinkResult: true);
        } else {
          _emit(ProbeSignedIn(email));
        }
      case AuthChangeEvent.signedOut:
        _emit(const ProbeSignedOut());
      default:
        break;
    }
  }

  void _onError(Object error, StackTrace stackTrace) {
    if (!_linkPending) {
      return;
    }
    _linkPending = false;
    // SDK 는 링크의 `error_description` 을 오류 문구로, `error_code` 를 statusCode 로, `error` 를 code 로 옮긴다
    // (gotrue `getSessionFromUrl`). 모두 남이 고를 수 있는 글이라 내보내지 않고 아는 코드인지만 본다.
    final expired =
        error is AuthException &&
        (resetLinkExpiredErrorCodes.contains(error.statusCode) ||
            resetLinkExpiredErrorCodes.contains(error.code));
    _emit(
      ProbeCodeExchangeFailed('링크를 처리하지 못했습니다.', expired: expired),
      isLinkResult: true,
    );
  }

  void _emit(ProbeAuthEvent event, {bool isLinkResult = false}) {
    if (isLinkResult) {
      _linkResults.add(event);
    }
    _live.add(event);
  }

  @override
  String? get currentUserEmail => _auth.currentUser?.email;

  @override
  Stream<ProbeAuthEvent> get events =>
      Stream<ProbeAuthEvent>.multi((controller) {
        for (final past in _linkResults) {
          controller.add(past);
        }
        final sub = _live.stream.listen(controller.add);
        controller.onCancel = sub.cancel;
      }, isBroadcast: true);

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() => _auth.signInWithPassword(email: email, password: password));

  @override
  Future<void> signOut() => _guard(() => _auth.signOut());

  @override
  Future<void> requestPasswordReset({
    required String email,
    required String redirectTo,
  }) =>
      _guard(() => _auth.resetPasswordForEmail(email, redirectTo: redirectTo));

  Future<void> _guard(Future<void> Function() call) async {
    try {
      await call();
    } on AuthException catch (e) {
      throw ProbeAuthFailure(e.message);
    }
  }
}
