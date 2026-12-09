import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/menu/menu_data.dart';
import '../features/menu/menu_panel.dart';
import '../features/settings/settings_screen.dart';
import '../features/task_list/inbox_screen.dart';
import 'app_services.dart';
import 'app_theme.dart';
import 'layout.dart';
import 'sync_session.dart';

/// 로그인한 뒤의 반응형 틀 (B-flutter §4.4, 4A-1 단계 3). 폭 600 미만은 1단(☰ 로 여는 서랍 메뉴 + 목록, 빠른 추가는 아래 시트),
/// 600 이상은 왼쪽 고정 메뉴 + 목록(빠른 추가는 가운데 대화상자). 1200 이상도 같은 2단이다 (상세 패널은 4B).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final MenuModel _model;
  late final SyncSession _session;

  @override
  void initState() {
    super.initState();
    _session = ref.read(syncSessionProvider);
    _model = MenuModel(store: _session.store, clock: _session.clock, me: _session.userId)..start();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  void _openSettings({required bool closeDrawer}) {
    if (closeDrawer) {
      _scaffoldKey.currentState?.closeDrawer();
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(backgroundSync: _session.backgroundSync)));
  }

  Widget _panel({required bool wide}) {
    return MenuPanel(
      model: _model,
      engine: _session.engine,
      email: ref.read(appServicesProvider).auth.currentUserEmail,
      toastSaveFailedNotice: !wide,
      onSelect: (target) {
        _model.select(target);
        if (!wide) {
          _scaffoldKey.currentState?.closeDrawer();
        }
      },
      onOpenSettings: () => _openSettings(closeDrawer: !wide),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = isWideLayout(constraints.maxWidth);
        if (wide) {
          return Row(
            children: [
              SizedBox(width: menuPanelWidth, child: _panel(wide: true)),
              Expanded(child: InboxScreen(model: _model, wide: true)),
            ],
          );
        }
        return Scaffold(
          key: _scaffoldKey,
          drawer: Drawer(
            width: math.min(constraints.maxWidth * menuDrawerWidthFraction, menuDrawerMaxWidth),
            backgroundColor: menuBackground,
            shape: const RoundedRectangleBorder(),
            child: _panel(wide: false),
          ),
          body: InboxScreen(model: _model, wide: false, onOpenMenu: () => _scaffoldKey.currentState?.openDrawer()),
        );
      },
    );
  }
}
