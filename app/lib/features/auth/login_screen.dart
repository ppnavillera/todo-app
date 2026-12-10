import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../app/app_theme.dart';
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

  /// 단계마다 새 입력 칸을 만들고, 그 칸으로 포커스를 옮기는 데 쓴다 ([_focusField]).
  final _fieldFocus = FocusNode(debugLabel: 'login-field');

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
    _fieldFocus.dispose();
    super.dispose();
  }

  AuthService get _auth => ref.read(appServicesProvider).auth;

  void _go(_Step step) {
    if (step != _Step.signUp && step != _Step.password) {
      _password
          .clear(); // 칸의 글이 바뀌면 [_refresh] 가 setState 를 부르므로 setState 밖에서 지운다
    }
    setState(() {
      _step = step;
      _error = null;
      _obscure = true;
    });
    _focusField();
  }

  /// 단계를 바꾼 뒤 새 입력 칸에 포커스를 옮긴다.
  /// 웹에서는 이메일 칸이 가입 비밀번호 칸으로 바뀔 때(`obscureText` 가 바뀌어 입력 요소가 다시 만들어진다) `autofocus` 만으로는
  /// 브라우저 포커스가 [FLUTTER-VIEW] 에 남아 글자가 들어가지 않는다. 그려진 뒤 한 번 더, 입력 요소가 생긴 뒤 한 번 더 요청한다.
  void _focusField() {
    if (_step == _Step.landing || _step == _Step.resetSent) {
      return;
    }
    void request() {
      if (mounted && !_fieldFocus.hasPrimaryFocus) {
        _fieldFocus.requestFocus();
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      request();
      WidgetsBinding.instance.addPostFrameCallback((_) => request());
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
          setState(
            () => _error = e.emailTaken ? s.emailTakenMessage : e.message,
          );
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
          setState(
            () => _error = e.invalidCredentials
                ? s.invalidCredentialsMessage
                : e.message,
          );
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
    final landing = _step == _Step.landing;
    final body = switch (_step) {
      _Step.landing => _landing(textTheme),
      _Step.email => _emailStep(textTheme),
      _Step.signUp => _signUpStep(textTheme),
      _Step.password => _passwordStep(textTheme),
      _Step.resetSent => _resetSentStep(textTheme),
    };
    return PopScope(
      canPop: landing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _back();
        }
      },
      child: Scaffold(
        // 원본 캡처: 첫 화면은 회색빛 바탕, 이메일·가입 화면은 흰 바탕 (`01-login`, `s1-01-email`).
        backgroundColor: landing ? appPageBackground : Colors.white,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
              child: landing ? _landingLayout(body) : _stepLayout(body),
            ),
          ),
        ),
      ),
    );
  }

  /// 본문 최대 폭. 넓은 화면에서도 칸과 단추가 한없이 늘어나지 않는다.
  static const double _contentMaxWidth = 480;

  /// 첫 화면: 소개 영역(위·가운데)과, 화면 아래쪽에 놓인 「이메일로 로그인」 단추 (원본 `01-login`: 단추가 약 84% 높이).
  /// 단추 아래에는 원본의 Google·다른 방법 줄이 있던 자리를 비워 둔다(이번에는 만들지 않는다, 계약 「만들지 않는 것」).
  Widget _landingLayout(List<Widget> body) => Padding(
    padding: const EdgeInsets.fromLTRB(
      _landingSideMargin,
      0,
      _landingSideMargin,
      _landingBottomSpace,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: Center(child: body.first)),
        body.last,
      ],
    ),
  );

  /// 첫 화면 단추 양옆 여백·아래 빈 자리 (원본 캡처 1080×2205 에서 잰 값을 배율 2.627 로 나눔: 120px, 285px).
  static const double _landingSideMargin = 46;
  static const double _landingBottomSpace = 108;

  /// 이메일·가입·비밀번호·재설정 안내 화면: 왼쪽 위 「←」, 그 아래 위쪽 왼쪽 정렬 제목, 안내·칸·넓은 단추가 위쪽부터 쌓인다
  /// (원본 `s1-01-email`·`s1-02-signup-password`).
  Widget _stepLayout(List<Widget> body) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.only(left: 4, top: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                label: s.a11yBack,
                button: true,
                onTap: _back,
                excludeSemantics: true,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _back,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 44),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: body,
          ),
        ),
      ],
    ),
  );

  List<Widget> _landing(TextTheme textTheme) => [
    Text(
      s.appName,
      style: textTheme.headlineMedium,
      textAlign: TextAlign.center,
    ),
    _button(
      label: s.a11yEmailStart,
      text: s.landingEmailButton,
      onPressed: () => _go(_Step.email),
      large: true,
    ),
    // Google 로그인 단추가 들어갈 자리 (이번에는 만들지 않는다, 계약 「만들지 않는 것」).
  ];

  List<Widget> _emailStep(TextTheme textTheme) => [
    Text(s.emailTitle, style: _titleStyle(textTheme)),
    const SizedBox(height: 20),
    _field(
      a11y: s.a11yEmailField,
      controller: _email,
      label: s.emailLabel,
      keyboardType: TextInputType.emailAddress,
      autofocus: true,
      onSubmitted: () => unawaited(_next()),
    ),
    const SizedBox(height: 38),
    _button(
      label: s.a11yNext,
      text: s.nextButton,
      onPressed: _busy || !isEmailShape(_email.text)
          ? null
          : () => unawaited(_next()),
    ),
    ..._errorLine(),
  ];

  List<Widget> _signUpStep(TextTheme textTheme) => [
    Text(s.signUpTitle, style: _titleStyle(textTheme)),
    const SizedBox(height: 8),
    Text(s.signUpGuide(_target), style: _guideStyle),
    const SizedBox(height: 15),
    _field(
      a11y: s.a11ySignUpPasswordField,
      controller: _password,
      label: s.signUpPasswordHint,
      obscure: true,
      autofocus: true,
      onSubmitted: () => unawaited(_signUp()),
    ),
    const SizedBox(height: 38),
    _button(
      label: s.a11ySignUpButton,
      text: s.signUpTitle,
      onPressed: _busy || !isPasswordLengthValid(_password.text)
          ? null
          : () => unawaited(_signUp()),
    ),
    ..._errorLine(),
  ];

  List<Widget> _passwordStep(TextTheme textTheme) => [
    Text(s.emailTitle, style: _titleStyle(textTheme)),
    const SizedBox(height: 8),
    Text(_target, style: _guideStyle),
    const SizedBox(height: 15),
    _field(
      a11y: s.a11yPasswordField,
      controller: _password,
      label: s.passwordLabel,
      obscure: true,
      autofocus: true,
      onSubmitted: () => unawaited(_signIn()),
    ),
    const SizedBox(height: 38),
    _button(
      label: s.a11ySignInButton,
      text: s.signInButton,
      onPressed: _busy || _password.text.isEmpty
          ? null
          : () => unawaited(_signIn()),
    ),
    const SizedBox(height: 8),
    Semantics(
      label: s.a11yForgotPassword,
      button: true,
      enabled: !_busy,
      onTap: _busy ? null : () => unawaited(_forgot()),
      excludeSemantics: true,
      child: TextButton(
        onPressed: _busy ? null : () => unawaited(_forgot()),
        child: const Text(s.forgotPasswordLink),
      ),
    ),
    ..._errorLine(),
  ];

  List<Widget> _resetSentStep(TextTheme textTheme) => [
    Text(s.resetRequestTitle, style: _titleStyle(textTheme)),
    const SizedBox(height: 16),
    Semantics(
      label: s.resetRequestTitle,
      container: true,
      child: Text(
        s.resetRequestSent(_target),
        key: const Key('reset-request-sent'),
        style: _guideStyle,
      ),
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
        child: Text(
          error,
          key: const Key('login-error'),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    ];
  }

  /// 화면 제목: 위쪽 왼쪽 정렬, 큰 글자 (원본 캡처에서 글자 높이로 잰 크기).
  TextStyle _titleStyle(TextTheme textTheme) =>
      (textTheme.headlineSmall ?? const TextStyle()).copyWith(
        fontSize: 22,
        color: const Color(0xFF333333),
      );

  /// 제목 아래 안내 글 (회색).
  static const TextStyle _guideStyle = TextStyle(
    fontSize: 15,
    color: Color(0xFF666666),
  );

  /// 넓은 단추: 높이 48, 둥근 모서리, 눌릴 수 없을 때는 옅은 파랑 (원본 「다음」).
  Widget _button({
    required String label,
    required String text,
    required VoidCallback? onPressed,
    bool large = false,
  }) => Semantics(
    label: label,
    button: true,
    enabled: onPressed != null,
    onTap: onPressed,
    excludeSemantics: true,
    child: SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: appPrimaryColor,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFD6DCF0),
          disabledForegroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: TextStyle(
            fontSize: large ? 18 : 16,
            fontFamily: appFontFamily,
          ),
        ),
        // 첫 화면 단추에는 원본처럼 편지 아이콘이 있다 (`01-login`, Material 아이콘).
        child: large
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.mail, size: 22),
                  const SizedBox(width: 14),
                  Text(text),
                ],
              )
            : Text(text),
      ),
    ),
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
        key: ValueKey('login-field-${_step.name}'),
        focusNode: _fieldFocus,
        controller: controller,
        obscureText: hidden,
        autocorrect: false,
        enableSuggestions: !obscure,
        autofocus: autofocus,
        keyboardType: keyboardType,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => onSubmitted(),
        decoration: InputDecoration(
          // 원본: 연한 회색으로 채운 칸, 테두리 없음, 안내 글은 칸이 비어 있으면 포커스와 관계없이 보인다(`hintText`).
          // `hintText` 는 입력 칸의 접근성 이름이기도 해서 웹 INPUT 이 `getByRole('textbox', {name})` 으로 이름을 가진다.
          hintText: label,
          hintStyle: const TextStyle(color: Color(0xFFBDBDBD), fontSize: 16),
          filled: true,
          fillColor: const Color(0xFFF7F7F7),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          suffixIcon: obscure
              ? Semantics(
                  label: s.a11yShowPassword,
                  button: true,
                  onTap: () => setState(() => _obscure = !_obscure),
                  excludeSemantics: true,
                  child: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
