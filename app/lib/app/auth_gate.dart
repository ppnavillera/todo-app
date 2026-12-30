import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/login_screen.dart';
import '../features/reminder/reminder_strings.dart' as reminder_str;
import 'app_services.dart';
import 'home_shell.dart';
import 'reminder_tap.dart';
import 'session_routes.dart';
import 'sync_session.dart';
import 'unsaved_texts.dart';

/// 시작 화면 결정 (스프린트 1T): 로그인한 세션이 없으면 로그인 화면, 있으면 받은편지함 화면.
/// 앱을 열 때 저장된 세션은 SDK 가 복원한다. 로그아웃되거나 세션이 끊기면(인증 상태 변화) 로그인 화면으로 돌아간다.
///
/// 그때의 순서 (§1, 사람 결정 2026-12-26): 치던 글을 로컬에 내리고([SyncSession.end]) → 로그인한 화면에서 연 창·화면을 닫고
/// ([SessionRoutes.closeAll]) → 묶음을 닫는다. 저장하지 않은 글은 같은 계정이 다시 들어오면 넘겨준다.
///
/// 새 묶음은 앞 묶음의 저장이 끝난 뒤에 연다. 화면이 다시 그려지기 전에 같은 계정이 다시 들어와도 멈춘 묶음을 이어 쓰지 않는다.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key, this.routes});

  /// 로그인한 화면 위에 쌓인 창·화면. 앱이 내비게이터를 지켜보는 것을 넘긴다.
  final SessionRoutes? routes;

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  /// 화면이 보여 주는 사용자.
  String? _userId;

  /// 인증이 마지막으로 알린 사용자.
  String? _target;

  /// 앞 묶음이 저장을 끝내기를 기다린다. 그동안은 로그인 화면이다.
  bool _waiting = false;
  StreamSubscription<String?>? _sub;

  /// 지금 열린 묶음.
  SyncSession? _session;

  /// 마지막으로 끝난 묶음의 저장 전 글. 다음에 여는 묶음이 같은 계정이면 넘기고, 아니면 버린다.
  ({String userId, UnsavedTexts texts})? _kept;

  /// 그 뒤에 다른 계정이 들어온 계정. 다시 열 때 로컬 DB 에 적어 둔 저장 전 글을 버린다. 앱을 다시 켜면 잊는다: 그때는 그
  /// 계정의 DB 에 남은 글이 그 계정에게 되살아난다.
  final Set<String> _passed = {};

  @override
  void initState() {
    super.initState();
    final auth = ref.read(appServicesProvider).auth;
    // Q72 임시(새로 정함): 저장된 세션의 사용자 ID 가 있으면 서버에 닿지 않아도(끊긴 채 콜드 스타트) 받은편지함을 연다 (B-flutter §4.3 로컬 DB 우선).
    _userId = _target = auth.currentUserId;
    _sub = auth.userIdChanges.listen(
      _onUser,
      // SDK 는 재설정 링크 코드 교환 실패·자동 토큰 갱신 실패 같은 오류도 이 스트림에 넣는다 (00 §6).
      // 오류만으로는 로그인 상태가 바뀌지 않는다: 세션이 실제로 끊기면 SDK 가 로그아웃(null) 이벤트를 따로 보낸다.
      // 그래서 현재 화면을 그대로 두고 잡히지 않는 예외로 번지지 않게만 한다. 오류 표시는 재설정 화면(lib/dev)이 따로 듣는다.
      // Q72 임시: 갱신이 네트워크로 실패한 오류도 여기로 온다 — 받은편지함을 그대로 두고, 로그아웃(null) 이벤트만 로그인 화면으로 보낸다.
      onError: (Object _) {},
    );
    _taps = ref.read(appServicesProvider).reminderTaps
      ?..addListener(_refuseTaps);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refuseTaps());
  }

  ReminderTapCenter? _taps;

  /// 로그인이 풀린 상태의 누름은 안내로 끝낸다. 로그인한 뒤에 완료하거나 상세를 열지 않는다 (§5.11.6, 5C 계약 A46 ③⑥⑦).
  void _refuseTaps() {
    final taps = _taps;
    if (!mounted || taps == null || _target != null) {
      return;
    }
    var refused = false;
    while (taps.take() != null) {
      refused = true;
    }
    if (!refused) {
      return;
    }
    // 로그인 화면이 그려진 뒤에 띄운다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(reminder_str.tapSignInNotice)),
        );
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _onUser(String? id) {
    if (!mounted || id == _target) {
      return;
    }
    _target = id;
    if (_session case final session?) {
      _endSession(session);
    }
    // 다른 계정이 들어왔다: 앞 사람의 저장 전 글을 버린다.
    if (id != null && _kept != null && _kept!.userId != id) {
      _passed.add(_kept!.userId);
      _kept = null;
    }
    if (!_waiting) {
      _showTarget();
    }
  }

  void _showTarget() => setState(() => _userId = _target);

  void _endSession(SyncSession session) {
    _session = null;
    final texts = session.end();
    _kept = texts == null ? null : (userId: session.userId, texts: texts);
    widget.routes?.closeAll();
    _waiting = true;
    setState(() => _userId = null);
    unawaited(
      session.written.whenComplete(() {
        _waiting = false;
        if (mounted) {
          _showTarget();
        }
      }),
    );
  }

  /// 이번 실행에서 마지막으로 연 계정.
  String? _lastUserId;

  void _opened(SyncSession session) {
    _session = session;
    session.clearReminders =
        _lastUserId != null && _lastUserId != session.userId;
    _lastUserId = session.userId;
    final kept = _kept;
    _kept = null;
    if (kept != null && kept.userId == session.userId) {
      session.unsaved = kept.texts;
    }
    session.discardSavedDrafts = _passed.remove(session.userId);
  }

  @override
  void dispose() {
    _taps?.removeListener(_refuseTaps);
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;
    if (userId == null) {
      return const LoginScreen();
    }
    return _SessionHost(
      key: ValueKey(userId),
      userId: userId,
      onOpened: _opened,
    );
  }
}

/// 사용자 한 명의 로컬 DB·동기화 엔진을 열고 닫는다. 사용자가 바뀌면 새로 만든다 (Q32).
class _SessionHost extends ConsumerStatefulWidget {
  const _SessionHost({super.key, required this.userId, required this.onOpened});

  final String userId;

  /// 묶음을 만들었다 (시작하기 전).
  final void Function(SyncSession session) onOpened;

  @override
  ConsumerState<_SessionHost> createState() => _SessionHostState();
}

class _SessionHostState extends ConsumerState<_SessionHost> {
  late final SyncSession _session;

  @override
  void initState() {
    super.initState();
    _session = ref.read(appServicesProvider).openSession(widget.userId);
    widget.onOpened(_session);
    _session.start();
  }

  @override
  void dispose() {
    unawaited(_session.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [syncSessionProvider.overrideWithValue(_session)],
      child: const HomeShell(),
    );
  }
}
