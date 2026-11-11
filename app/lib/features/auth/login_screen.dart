import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import 'auth_service.dart';

/// 로그인 화면 (스프린트 1T 최소 화면, 문구는 Q30 임시). 가입·재설정·로그아웃 화면은 4단계.
///
/// 성공하면 인증 상태가 바뀌어 앱 뿌리(AuthGate)가 받은편지함 화면으로 바꾼다.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  /// Q7 결정 문구 (spec §7.3 `INVALID_CREDENTIALS`).
  static const String invalidCredentialsMessage = '이메일 또는 비밀번호가 올바르지 않습니다.';

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (_busy || email.isEmpty || password.isEmpty) {
      return; // 빈 칸이면 호출하지 않는다
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(appServicesProvider).auth.signIn(email: email, password: password);
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.invalidCredentials ? LoginScreen.invalidCredentialsMessage : e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('할일앱', style: textTheme.headlineMedium, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  Semantics(
                    label: '로그인 이메일',
                    child: TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: _decoration('이메일'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label: '로그인 비밀번호',
                    child: TextField(
                      controller: _password,
                      obscureText: true,
                      autocorrect: false,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => unawaited(_submit()),
                      decoration: _decoration('비밀번호'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    label: '로그인 버튼',
                    button: true,
                    enabled: !_busy,
                    onTap: _busy ? null : () => unawaited(_submit()),
                    excludeSemantics: true,
                    child: FilledButton(
                      onPressed: _busy ? null : () => unawaited(_submit()),
                      child: const Text('로그인'),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      label: '로그인 오류',
                      child: Text(
                        _error!,
                        key: const Key('login-error'),
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 눈에 보이는 이름표만 그린다. 접근성 이름은 바깥 Semantics(label) 하나만 쓴다 (이름이 두 번 겹치지 않게).
  static InputDecoration _decoration(String label) =>
      InputDecoration(label: ExcludeSemantics(child: Text(label)), border: const OutlineInputBorder());
}
