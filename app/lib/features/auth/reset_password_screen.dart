import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../app/screen_strings.dart' as s;
import '../../core/rules/auth/credentials.dart';
import 'auth_service.dart';
import 'reset_link.dart';

/// `/reset-password` 정식 화면 (4A-1 계약 단계 2, ITEM-115, 00 §6 비밀번호 재설정). 문구는 임시(Q84).
///
/// - 재설정 이벤트(메일 링크로 온 세션)가 있으면: 새 비밀번호(8~64자)와 「저장」 → 저장하면 앱으로 들어간다.
/// - **재설정 이벤트 없이 일반 로그인 세션만 있으면** 새 비밀번호 칸을 보이지 않는다(메일 없이 비밀번호를 바꾸게 되므로). 안내와 「목록으로」.
/// - 세션이 없거나 코드가 틀리면: 안내와 「로그인으로」(오류가 있으면 오류 줄).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  /// 앱으로 돌아간다: 이 화면 밑에 있는 첫 화면(`AuthGate`)이 로그인 상태에 맞는 화면(로그인 또는 기본함)을 보인다.
  /// 새 첫 화면을 또 쌓지 않는다 — 쌓으면 같은 사용자의 로컬 DB·동기화 엔진이 둘이 된다.
  /// 이 화면이 유일한 경로면(밑에 아무것도 없으면) 첫 화면으로 바꿔 끼운다.
  void _toApp() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
    } else {
      unawaited(navigator.pushReplacementNamed('/'));
    }
  }

  Future<void> _save() async {
    if (_busy || !isPasswordLengthValid(_password.text)) {
      return;
    }
    final link = ref.read(resetLinkProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(appServicesProvider).auth.updatePassword(_password.text);
      link.value = ResetLinkStatus.none; // 재설정 세션은 한 번 쓴 것이다
      if (mounted) {
        _toApp();
      }
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = ref.watch(resetLinkProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: ValueListenableBuilder<ResetLinkStatus>(
                valueListenable: link,
                builder: (context, status, _) =>
                    Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: _content(context, status)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, ResetLinkStatus status) {
    final textTheme = Theme.of(context).textTheme;
    final loggedIn = ref.read(appServicesProvider).auth.currentUserId != null;
    if (status.recoveryCaught) {
      return [
        Text(s.resetTitle, style: textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Semantics(
          label: s.a11yNewPasswordField,
          container: true,
          explicitChildNodes: true,
          child: TextField(
            controller: _password,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => unawaited(_save()),
            decoration: InputDecoration(
              label: ExcludeSemantics(child: Text('${s.resetNewPasswordLabel} (${s.resetPasswordHint})')),
              border: const OutlineInputBorder(),
              suffixIcon: Semantics(
                label: s.a11yShowPassword,
                button: true,
                onTap: () => setState(() => _obscure = !_obscure),
                excludeSemantics: true,
                child: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _button(label: s.a11ySave, text: s.resetSaveButton, onPressed: _busy || !isPasswordLengthValid(_password.text) ? null : () => unawaited(_save())),
        ..._errorLine(_error),
      ];
    }
    if (loggedIn) {
      // 재설정 이벤트 없이 일반 로그인 세션만 있다: 메일 없이 비밀번호를 바꾸게 되므로 칸을 보이지 않는다.
      return [
        Text(s.resetTitle, style: textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        if (status.failure == ResetLinkFailure.expired) ...[
          Text(s.resetLinkExpiredGuide, key: const Key('reset-guide'), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(s.resetLinkLogoutGuide, textAlign: TextAlign.center),
        ] else
          Text(s.resetNeedMailGuide, key: const Key('reset-guide'), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        _button(label: s.a11yToList, text: s.resetToListButton, onPressed: _toApp),
      ];
    }
    return [
      Text(s.resetTitle, style: textTheme.titleLarge, textAlign: TextAlign.center),
      const SizedBox(height: 16),
      Text(
        status.failure == ResetLinkFailure.expired ? s.resetLinkExpiredGuide : s.resetNoSessionGuide,
        key: const Key('reset-guide'),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 24),
      _button(label: s.a11yToLogin, text: s.resetToLoginButton, onPressed: _toApp),
    ];
  }

  List<Widget> _errorLine(String? error) {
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

  Widget _button({required String label, required String text, required VoidCallback? onPressed}) => Semantics(
    label: label,
    button: true,
    enabled: onPressed != null,
    onTap: onPressed,
    excludeSemantics: true,
    child: FilledButton(onPressed: onPressed, child: Text(text)),
  );
}
