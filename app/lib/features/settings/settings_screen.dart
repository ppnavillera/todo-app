import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../app/screen_strings.dart' as s;
import '../../platform/background_sync/background_sync_api.dart';
import '../auth/auth_service.dart';
import 'logout.dart';

/// 설정 화면 (4A-1 계약 단계 2, ITEM-116): 「로그아웃」 하나. 문구는 임시(Q84).
/// 메뉴 머리의 톱니에서 연다(메뉴는 단계 3 — 그 전에는 기본함 화면 머리의 임시 아이콘). 이 화면은 기본함 화면 밖의 경로에 열리므로
/// 주기 동기화 핸들은 연 쪽이 넘겨 준다.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.backgroundSync,
    this.onUserLogout,
    this.onLogoutFailed,
  });

  final BackgroundSync? backgroundSync;

  /// 로그아웃을 눌렀다 (`logOut`).
  final void Function()? onUserLogout;

  /// 로그아웃이 실패했다.
  final void Function()? onLogoutFailed;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _logout() async {
    if (_busy) {
      return;
    }
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await logOut(auth: ref.read(appServicesProvider).auth, backgroundSync: widget.backgroundSync, onUserLogout: widget.onUserLogout, onLogoutFailed: widget.onLogoutFailed);
      // 인증 상태 변화로 첫 화면(로그인)이 바뀌어 있다. 이 화면 위에 쌓인 경로를 걷어 낸다.
      navigator.popUntil((route) => route.isFirst);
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
    return Scaffold(
      appBar: AppBar(
        leading: Semantics(
          label: s.a11yBack,
          button: true,
          onTap: () => Navigator.of(context).maybePop(),
          excludeSemantics: true,
          child: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => unawaited(Navigator.of(context).maybePop())),
        ),
        title: Semantics(header: true, label: s.settingsTitle, excludeSemantics: true, child: const Text(s.settingsTitle)),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              children: [
                Semantics(
                  label: s.a11yLogout,
                  button: true,
                  enabled: !_busy,
                  onTap: _busy ? null : () => unawaited(_logout()),
                  excludeSemantics: true,
                  child: ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text(s.logoutButton),
                    enabled: !_busy,
                    onTap: _busy ? null : () => unawaited(_logout()),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Semantics(
                      label: s.a11yAuthError,
                      child: Text(_error!, key: const Key('logout-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
