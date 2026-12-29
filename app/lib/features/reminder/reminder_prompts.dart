/// 알림 권한 안내의 화면 — 5C 계약 3장. 언제 띄울지는 `app/reminder_permissions.dart` 가 정한다.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/rules/policies/policies.dart';
import 'reminder_strings.dart' as str;

/// 정확한 알람 권한을 묻기 전의 창. 「설정 열기」 true, 「나중에」 false, 답 없이 닫히면 null.
Future<bool?> askExactAlarm(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    content: const Text(str.exactAlarmAsk),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text(str.exactAlarmLater),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text(str.exactAlarmOpenSettings),
      ),
    ],
  ),
);

/// 잠깐 보이는 안내. 빠른 추가 창 같은 것이 열려 있어도 그 위에 보이게 맨 위 겹에 띄운다.
class ReminderNotices {
  OverlayEntry? _entry;
  Timer? _timer;

  void show(BuildContext context, String text) {
    dispose();
    final entry = OverlayEntry(
      builder: (context) => Positioned(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 80,
        child: IgnorePointer(
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: Material(
                color: Theme.of(context).colorScheme.inverseSurface,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onInverseSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
    _entry = entry;
    _timer = Timer(noticeToastDuration, dispose);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
  }
}
