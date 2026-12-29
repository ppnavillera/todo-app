import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../app/screen_strings.dart' as s;
import '../../platform/background_sync/background_sync_api.dart';
import '../auth/auth_service.dart';
import 'logout.dart';

/// 설정 화면: 「Pro 사용」(5A 계약 4.6, ITEM-271 최소판)과 「로그아웃」(4A-1 계약 단계 2, ITEM-116). 문구는 임시(Q84).
/// 메뉴 머리의 톱니에서 연다(메뉴는 단계 3 — 그 전에는 기본함 화면 머리의 임시 아이콘). 이 화면은 기본함 화면 밖의 경로에 열리므로
/// 주기 동기화 핸들은 연 쪽이 넘겨 준다.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.backgroundSync,
    required this.pro,
    required this.onSetPro,
    this.onSaveTyped,
    this.onBeforeSignOut,
    this.onUserLogout,
    this.onLogoutFailed,
  });

  final BackgroundSync? backgroundSync;

  /// Pro 사용 중인가. 스위치는 이 값을 보인다.
  final ValueListenable<bool> pro;

  /// 서버의 plan 을 바꾼다. 오프라인·실패면 false.
  final Future<bool> Function(bool pro) onSetPro;

  /// 로그아웃 전에 치던 글을 저장한다. 저장하지 못하고 글이 남은 곳의 이름을 돌려준다.
  final Future<List<String>> Function()? onSaveTyped;

  /// 로그아웃하기로 정했다. 끊기 전에 기다린다 (대기 중인 삭제의 확정, 6A D5).
  final Future<void> Function()? onBeforeSignOut;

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
  bool _changingPlan = false;
  bool _planFailed = false;

  Future<void> _setPro(bool pro) async {
    if (_changingPlan) {
      return;
    }
    setState(() {
      _changingPlan = true;
      _planFailed = false;
    });
    var changed = false;
    try {
      changed = await widget.onSetPro(pro);
    } finally {
      if (mounted) {
        setState(() {
          _changingPlan = false;
          _planFailed = !changed;
        });
      }
    }
  }

  Widget _proSwitch() => ValueListenableBuilder<bool>(
    valueListenable: widget.pro,
    builder: (context, pro, _) => Semantics(
      label: s.proSwitchTitle,
      toggled: pro,
      enabled: !_changingPlan,
      onTap: _changingPlan ? null : () => unawaited(_setPro(!pro)),
      excludeSemantics: true,
      child: SwitchListTile(
        title: const Text(s.proSwitchTitle),
        value: pro,
        onChanged: _changingPlan ? null : (value) => unawaited(_setPro(value)),
      ),
    ),
  );

  /// 저장하지 못한 글이 있다: 로그아웃할지 사용자가 정한다. 「취소」·바깥을 눌러 닫기면 false 이고 아무것도 지우지 않는다.
  Future<bool> _confirmUnsaved(List<String> places) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        void cancel() => Navigator.of(context).pop(false);
        void confirm() => Navigator.of(context).pop(true);
        return AlertDialog(
          title: const Text(s.logoutUnsavedTitle),
          content: Text(s.logoutUnsavedBody(places)),
          actions: [
            Semantics(
              label: s.a11yLogoutUnsavedCancel,
              container: true,
              button: true,
              onTap: cancel,
              excludeSemantics: true,
              child: TextButton(
                onPressed: cancel,
                child: const Text(s.dialogCancel),
              ),
            ),
            Semantics(
              label: s.a11yLogoutUnsavedConfirm,
              container: true,
              button: true,
              onTap: confirm,
              excludeSemantics: true,
              child: TextButton(
                onPressed: confirm,
                child: const Text(s.logoutButton),
              ),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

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
      final left = await widget.onSaveTyped?.call() ?? const <String>[];
      if (!mounted || (left.isNotEmpty && !await _confirmUnsaved(left))) {
        return;
      }
      await widget.onBeforeSignOut?.call();
      if (!mounted) {
        return;
      }
      await logOut(
        auth: ref.read(appServicesProvider).auth,
        backgroundSync: widget.backgroundSync,
        onUserLogout: widget.onUserLogout,
        onLogoutFailed: widget.onLogoutFailed,
      );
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
          child: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => unawaited(Navigator.of(context).maybePop()),
          ),
        ),
        title: Semantics(
          header: true,
          label: s.settingsTitle,
          excludeSemantics: true,
          child: const Text(s.settingsTitle),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              children: [
                _proSwitch(),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text(s.proSwitchDescription),
                ),
                if (_planFailed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        s.proSwitchOffline,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                const Divider(),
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
                      child: Text(
                        _error!,
                        key: const Key('logout-error'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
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
