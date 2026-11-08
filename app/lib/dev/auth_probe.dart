/// 0단계 위험 확인: Supabase 로그인·재설정 돌아오기 (B-flutter §6 0단계, ITEM-001~003).
///
/// - 이메일·비밀번호 로그인/로그아웃, 재설정 메일 요청, 재설정용 세션이 잡혔는지 보여 준다.
/// - 가입·새 비밀번호 저장·앱 공통 오류 코드는 만들지 않는다 (4단계 이후).
/// - 토큰·코드 값은 화면에 그리지 않는다.
/// 확인이 끝나면 `lib/dev/` 째로 지운다.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'auth_probe_auth.dart';

/// 인증 확인 화면의 상태와 동작. 화면이 닫혀 있어도 재설정 신호를 받아 둔다.
class AuthProbeController extends ChangeNotifier {
  AuthProbeController({required this.auth, required this.redirectTo}) {
    currentEmail = auth.currentUserEmail;
    _sub = auth.events.listen(_onEvent);
  }

  final ProbeAuth auth;

  /// 재설정 메일 요청에 `redirectTo` 로 넘기는 돌아올 주소.
  final String redirectTo;

  /// 현재 사용자 이메일. 복원된 세션도 여기에만 나온다.
  String? currentEmail;

  /// 이번 실행에서 재설정 신호(이벤트 또는 코드 교환 성공)를 받았다.
  bool recoveryCaught = false;
  String? recoveryEmail;

  /// 가장 최근 오류 문구 (SDK 오류 그대로).
  String? error;

  /// 재설정 메일 요청 결과 문구.
  String? resetStatus;

  bool busy = false;

  /// 인증 확인 화면이 열려 있는가 (링크 결과가 오면 열리게 하려고 쓴다).
  bool pageOpen = false;

  /// 이번 실행에서 링크 결과(재설정 신호·코드 교환 성공/실패)를 받은 적이 있다.
  bool hadLinkResult = false;

  final _linkResults = StreamController<void>.broadcast(sync: true);

  /// 링크 결과가 올 때마다 알린다.
  Stream<void> get linkResults => _linkResults.stream;

  StreamSubscription<ProbeAuthEvent>? _sub;

  void _onEvent(ProbeAuthEvent event) {
    switch (event) {
      case ProbeSignedIn(:final email):
        currentEmail = email ?? auth.currentUserEmail;
      case ProbeSignedOut():
        currentEmail = null;
        recoveryCaught = false;
        recoveryEmail = null;
      case ProbePasswordRecovery(:final email):
        _recoveryCaught(email);
      case ProbeCodeExchangeSucceeded(:final email):
        _recoveryCaught(email);
      case ProbeCodeExchangeFailed(:final message):
        recoveryCaught = false;
        recoveryEmail = null;
        error = message;
        _notifyLinkResult();
    }
    notifyListeners();
  }

  void _recoveryCaught(String? email) {
    final mail = email ?? auth.currentUserEmail;
    recoveryCaught = true;
    recoveryEmail = mail;
    currentEmail = mail;
    error = null;
    _notifyLinkResult();
  }

  void _notifyLinkResult() {
    hadLinkResult = true;
    _linkResults.add(null);
  }

  Future<void> signIn(String email, String password) async {
    if (email.trim().isEmpty || password.isEmpty) {
      error = '이메일과 비밀번호를 입력하세요';
      notifyListeners();
      return;
    }
    await _run(() async {
      await auth.signIn(email: email.trim(), password: password);
      currentEmail = auth.currentUserEmail;
    });
  }

  Future<void> signOut() => _run(() async {
        await auth.signOut();
        currentEmail = auth.currentUserEmail;
        recoveryCaught = false;
        recoveryEmail = null;
      });

  Future<void> requestPasswordReset(String email) async {
    if (email.trim().isEmpty) {
      error = '재설정 메일을 받을 이메일을 입력하세요';
      notifyListeners();
      return;
    }
    resetStatus = null;
    await _run(() async {
      try {
        await auth.requestPasswordReset(email: email.trim(), redirectTo: redirectTo);
        resetStatus = '재설정 메일 요청 성공 (메일함을 확인하세요)';
      } on Object {
        resetStatus = '재설정 메일 요청 실패';
        rethrow;
      }
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } on Object catch (e) {
      error = e is ProbeAuthFailure ? e.message : e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    unawaited(_linkResults.close());
    super.dispose();
  }
}

/// 인증 확인 화면. [controller] 가 null 이면 연결 값이 없다는 안내만 보인다.
class AuthProbePage extends StatefulWidget {
  const AuthProbePage({super.key, this.controller});

  final AuthProbeController? controller;

  @override
  State<AuthProbePage> createState() => _AuthProbePageState();
}

class _AuthProbePageState extends State<AuthProbePage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _resetEmail = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.controller?.pageOpen = true;
  }

  @override
  void dispose() {
    widget.controller?.pageOpen = false;
    _email.dispose();
    _password.dispose();
    _resetEmail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Supabase 로그인·재설정')),
      body: controller == null
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '연결 값이 없다: SUPABASE_URL·SUPABASE_ANON_KEY 가 비어 있다.\n'
                '--dart-define-from-file=.env (또는 .env.test) 로 실행하세요.',
              ),
            )
          : ListenableBuilder(listenable: controller, builder: (context, _) => _body(context, controller)),
    );
  }

  Widget _body(BuildContext context, AuthProbeController c) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('로그인', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        Semantics(
          label: '이메일',
          child: TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: _decoration('이메일'),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: '비밀번호',
          child: TextField(
            controller: _password,
            obscureText: true,
            autocorrect: false,
            decoration: _decoration('비밀번호'),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _action(
              label: '로그인',
              onPressed: c.busy ? null : () => unawaited(c.signIn(_email.text, _password.text)),
            ),
            _action(
              label: '로그아웃',
              onPressed: c.busy ? null : () => unawaited(c.signOut()),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('현재 사용자 이메일'),
        Semantics(
          label: '현재 사용자 이메일',
          child: Text(c.currentEmail ?? '(로그인 안 됨)', key: const Key('current-email')),
        ),
        const Divider(height: 32),
        Text('비밀번호 재설정 메일', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        Semantics(
          label: '재설정 메일 이메일',
          child: TextField(
            controller: _resetEmail,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: _decoration('재설정 메일 받을 이메일'),
          ),
        ),
        const SizedBox(height: 8),
        _action(
          label: '재설정 메일 요청',
          onPressed: c.busy ? null : () => unawaited(c.requestPasswordReset(_resetEmail.text)),
        ),
        const SizedBox(height: 8),
        Text('돌아올 주소: ${c.redirectTo}', key: const Key('redirect-to')),
        Semantics(
          label: '재설정 메일 요청 결과',
          child: Text(c.resetStatus ?? '(요청 안 함)', key: const Key('reset-status')),
        ),
        const Divider(height: 32),
        Text('재설정용 세션', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        Semantics(
          label: '재설정용 세션 상태',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.recoveryCaught ? '재설정용 세션이 잡혔다' : '재설정용 세션이 잡히지 않음',
                key: const Key('recovery-status'),
              ),
              if (c.recoveryCaught && c.recoveryEmail != null) Text(c.recoveryEmail!, key: const Key('recovery-email')),
            ],
          ),
        ),
        const Divider(height: 32),
        const Text('인증 오류'),
        Semantics(
          label: '인증 오류',
          child: Text(
            c.error ?? '(오류 없음)',
            key: const Key('auth-error'),
            style: TextStyle(color: c.error == null ? null : Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }

  /// 눈에 보이는 이름표만 그린다. 접근성 이름은 바깥 Semantics(label) 하나만 쓴다 (이름이 두 번 겹치지 않게).
  static InputDecoration _decoration(String label) =>
      InputDecoration(label: ExcludeSemantics(child: Text(label)), border: const OutlineInputBorder());

  Widget _action({required String label, required VoidCallback? onPressed}) {
    return Semantics(
      label: label,
      button: true,
      enabled: onPressed != null,
      onTap: onPressed,
      excludeSemantics: true,
      child: FilledButton(onPressed: onPressed, child: Text(label)),
    );
  }
}
