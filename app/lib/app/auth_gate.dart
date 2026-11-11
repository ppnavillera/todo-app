import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/login_screen.dart';
import '../features/task_list/inbox_screen.dart';
import 'app_services.dart';
import 'sync_session.dart';

/// 시작 화면 결정 (스프린트 1T): 로그인한 세션이 없으면 로그인 화면, 있으면 받은편지함 화면.
/// 앱을 열 때 저장된 세션은 SDK 가 복원한다. 로그아웃되거나 세션이 끊기면(인증 상태 변화) 로그인 화면으로 돌아간다.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  String? _userId;
  StreamSubscription<String?>? _sub;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(appServicesProvider).auth;
    _userId = auth.currentUserId;
    _sub = auth.userIdChanges.listen((id) {
      if (mounted && id != _userId) {
        setState(() => _userId = id);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;
    if (userId == null) {
      return const LoginScreen();
    }
    return _SessionHost(key: ValueKey(userId), userId: userId);
  }
}

/// 사용자 한 명의 로컬 DB·동기화 엔진을 열고 닫는다. 사용자가 바뀌면 새로 만든다 (Q32).
class _SessionHost extends ConsumerStatefulWidget {
  const _SessionHost({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<_SessionHost> createState() => _SessionHostState();
}

class _SessionHostState extends ConsumerState<_SessionHost> {
  late final SyncSession _session;

  @override
  void initState() {
    super.initState();
    _session = ref.read(appServicesProvider).openSession(widget.userId)..start();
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
      child: const InboxScreen(),
    );
  }
}
