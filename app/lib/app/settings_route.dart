import 'package:flutter/material.dart';

import '../data/sync/sync_engine.dart';
import '../features/settings/settings_screen.dart';
import 'sync_session.dart';

/// 설정 화면으로 가는 경로. 메뉴의 톱니와 잠긴 「지속 시간」 탭의 「설정 열기」가 같이 쓴다 (5A 계약 4.6).
Route<void> settingsRoute(SyncSession session) => MaterialPageRoute<void>(
  builder: (_) => SettingsScreen(
    backgroundSync: session.backgroundSync,
    pro: session.pro,
    onSetPro: (pro) => session.engine.setPlan(pro: pro),
    onSaveTyped: () async => [
      for (final place in await session.saveTypedText()) place.label,
    ],
    onBeforeSignOut: session.confirmDeletesForLogout,
    onUserLogout: session.eraseTypedText,
    onLogoutFailed: session.logoutFailed,
  ),
);
