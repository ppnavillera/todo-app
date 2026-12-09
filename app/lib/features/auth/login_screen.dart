import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../app/screen_strings.dart' as s;
import '../../core/rules/auth/credentials.dart';
import 'auth_service.dart';

/// 로그인·가입 흐름 (스프린트 4A-1 계약 단계 2, Q81, spec §2 S1·§6). 한 화면 안에서 단계를 바꾼다:
/// 첫 화면 「이메일로 로그인」 → 이메일(「로그인 / 회원 가입」·「다음」) → `email_exists` → 가입 또는 비밀번호 → (「비밀번호 찾기」) 안내.
/// 왼쪽 위 「←」 는 첫 화면에만 없다. 성공하면 인증 상태가 바뀌어 앱 뿌리(AuthGate)가 기본함 화면으로 바꾼다.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  /// Q7 결정 문구 (spec §7.3 `INVALID_CREDENTIALS`).
  static const String invalidCredentialsMessage = s.invalidCredentialsMessage;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

enum _Step { landing, email, signUp, password, resetSent }

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  _Step _step = _Step.landing;

  /// 「다음」을 눌렀을 때의 정리한 이메일 (가입·비밀번호·재설정 화면이 이것을 쓴다).
  String _target = '';
  String? _error;
  bool _busy = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _email.addListener(_refresh);
    _password.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  AuthService get _auth => ref.read(appServicesProvider).auth;

  void _go(_Step step) {
    if (step != _Step.signUp && step != _Step.password) {
      _password.clear(); // 칸의 글이 바뀌면 [_refresh] 가 setState 를 부르므로 setState 밖에서 지운다
    }
    setState(() {
      _step = step;
      _error = null;
      _obscure = true;
    });
  }

  /// 「←」: 가입·비밀번호 → 이메일(넣은 이메일은 남는다), 이메일 → 첫 화면, 재설정 안내 → 비밀번호.
  void _back() {
    if (_busy) {
      return;
    }
    switch (_step) {
      case _Step.landing:
        break;
      case _Step.email:
        _go(_Step.landing);
      case _Step.signUp || _Step.password:
        _password.clear();
        _go(_Step.email);
      case _Step.resetSent:
        _go(_Step.password);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _next() async {
    if (_busy || !isEmailShape(_email.text)) {
      return;
    }
    final email = normalizeEmail(_email.text);
    await _run(() async {
      try {
        final exists = await _auth.emailExists(email);
        if (!mounted) {
          return;
        }
        _target = email;
        _password.clear();
        _go(exists ? _Step.password : _Step.signUp);
      } on AuthFailure catch (e) {
        // 호출이 실패하면 「없다」로 보지 않는다: 이메일 화면에 남고 SDK 오류를 한 줄 보인다 (Q30 방식).
        if (mounted) {
          setState(() => _error = e.message);
        }
      }
    });
  }

  Future<void> _signUp() async {
    if (_busy || !isPasswordLengthValid(_password.text)) {
      return;
    }
    await _run(() async {
      try {
        await _auth.signUp(email: _target, password: _password.text);
      } on AuthFailure catch (e) {
        if (mounted) {
          setState(() => _error = e.emailTaken ? s.emailTakenMessage : e.message);
        }
      }
    });
  }

  Future<void> _signIn() async {
    if (_busy || _password.text.isEmpty) {
      return; // 빈 칸이면 호출하지 않는다. 길이는 검사하지 않는다 (spec §6).
    }
    await _run(() async {
      try {
        await _auth.signIn(email: _target, password: _password.text);
      } on AuthFailure catch (e) {
        if (mounted) {
          setState(() => _error = e.invalidCredentials ? s.invalidCredentialsMessage : e.message);
        }
      }
    });
  }

  Future<void> _forgot() async {
    if (_busy) {
      return;
    }
    await _run(() async {
      try {
        await _auth.requestPasswordReset(_target);
        if (mounted) {
          _go(_Step.resetSent); // 요청이 성공하면 이메일이 있든 없든 같은 안내 (spec §6)
        }
      } on AuthFailure catch (e) {
        if (mounted) {
          setState(() => _error = e.message);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final body = switch (_step) {
      _Step.landing => _landing(textTheme),
      _Step.email => _emailStep(textTheme),
      _Step.signUp => _signUpStep(textTheme),
      _Step.password => _passwordStep(textTheme),
      _Step.resetSent => _resetSentStep(textTheme),
    };
    return PopScope(
      canPop: _step == _Step.landing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _back();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
                  ),
                ),
              ),
              if (_step != _Step.landing)
                Positioned(
                  left: 4,
                  top: 4,
                  child: Semantics(
                    label: s.a11yBack,
                    button: true,
                    onTap: _back,
                    excludeSemantics: true,
                    child: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _back),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _landing(TextTheme textTheme) => [
        Text(s.appName, style: textTheme.headlineMedium, textAlign: TextAlign.center),
        const SizedBox(height: 32),
        _button(label: s.a11yEmailStart, text: s.landingEmailButton, onPressed: () => _go(_Step.email)),
        // Google 로그인 단추가 들어갈 자리 (이번에는 만들지 않는다, 계약 「만들지 않는 것」).
      ];

  List<Widget> _emailStep(TextTheme textTheme) => [
        Text(s.emailTitle, style: textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        _field(
          a11y: s.a11yEmailField,
          controller: _email,
          label: s.emailLabel,
          keyboardType: TextInputType.emailAddress,
          autofocus: true,
          onSubmitted: () => unawaited(_next()),
        ),
        const SizedBox(height: 16),
        _button(
          label: s.a11yNext,
          text: s.nextButton,
          onPressed: _busy || !isEmailShape(_email.text) ? null : () => unawaited(_next()),
        ),
        ..._errorLine(),
      ];

  List<Widget> _signUpStep(TextTheme textTheme) => [
        Text(s.signUpTitle, style: textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(s.signUpGuide(_target), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        _field(
          a11y: s.a11ySignUpPasswordField,
          controller: _password,
          label: s.signUpPasswordHint,
          obscure: true,
          autofocus: true,
          onSubmitted: () => unawaited(_signUp()),
        ),
        const SizedBox(height: 16),
        _button(
          label: s.a11ySignUpButton,
          text: s.signUpTitle,
          onPressed: _busy || !isPasswordLengthValid(_password.text) ? null : () => unawaited(_signUp()),
        ),
        ..._errorLine(),
      ];

  List<Widget> _passwordStep(TextTheme textTheme) => [
        Text(s.emailTitle, style: textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(_target, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        _field(
          a11y: s.a11yPasswordField,
          controller: _password,
          label: s.passwordLabel,
          obscure: true,
          autofocus: true,
          onSubmitted: () => unawaited(_signIn()),
        ),
        const SizedBox(height: 16),
        _button(
          label: s.a11ySignInButton,
          text: s.signInButton,
          onPressed: _busy || _password.text.isEmpty ? null : () => unawaited(_signIn()),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: s.a11yForgotPassword,
          button: true,
          enabled: !_busy,
          onTap: _busy ? null : () => unawaited(_forgot()),
          excludeSemantics: true,
          child: TextButton(onPressed: _busy ? null : () => unawaited(_forgot()), child: const Text(s.forgotPasswordLink)),
        ),
        ..._errorLine(),
      ];

  List<Widget> _resetSentStep(TextTheme textTheme) => [
        Text(s.resetRequestTitle, style: textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Semantics(
          label: s.resetRequestTitle,
          container: true,
          child: Text(s.resetRequestSent(_target), key: const Key('reset-request-sent'), textAlign: TextAlign.center),
        ),
      ];

  List<Widget> _errorLine() {
    final error = _error;
    if (error == null) {
      return const [];
    }
    return [
      const SizedBox(height: 16),
      Semantics(
        label: s.a11yAuthError,
        child: Text(error, key: const Key('login-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ),
    ];
  }

  Widget _button({required String label, required String text, required VoidCallback? onPressed}) => Semantics(
        label: label,
        button: true,
        enabled: onPressed != null,
        onTap: onPressed,
        excludeSemantics: true,
        child: FilledButton(onPressed: onPressed, child: Text(text)),
      );

  /// 입력 칸. 안드로이드에서 접근성 이름이 `content-desc` 로 나오도록 칸을 감싼 노드를 경계로 둔다(수정 대화상자의 `제목 수정` 과 같은 방식, 계약 3장).
  /// 눈에 보이는 이름표는 접근성 이름에서 뺀다 (이름이 두 번 겹치지 않게).
  Widget _field({
    required String a11y,
    required TextEditingController controller,
    required String label,
    bool obscure = false,
    bool autofocus = false,
    TextInputType? keyboardType,
    required VoidCallback onSubmitted,
  }) {
    final hidden = obscure && _obscure;
    return Semantics(
      label: a11y,
      container: true,
      explicitChildNodes: true,
      child: TextField(
        controller: controller,
        obscureText: hidden,
        autocorrect: false,
        enableSuggestions: !obscure,
        autofocus: autofocus,
        keyboardType: keyboardType,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => onSubmitted(),
        decoration: InputDecoration(
          label: ExcludeSemantics(child: Text(label)),
          border: const OutlineInputBorder(),
          suffixIcon: obscure
              ? Semantics(
                  label: s.a11yShowPassword,
                  button: true,
                  toggled: !_obscure,
                  onTap: () => setState(() => _obscure = !_obscure),
                  excludeSemantics: true,
                  child: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
