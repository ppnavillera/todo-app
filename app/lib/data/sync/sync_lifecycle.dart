import 'package:flutter/widgets.dart';

import 'sync_engine.dart';

/// Flutter 생명주기 → 구독 켜고 끄기 (00 §8.1 「탭이 보이는 동안만 / 앱이 앞에 있는 동안만」).
///
/// `hidden`·`paused`·`detached` 일 때만 숨김으로 보고 `resumed` 에서 다시 보임으로 본다.
/// `inactive`(창이 포커스를 잃음)만으로는 바꾸지 않는다 — 두 창을 나란히 놓고 쓸 때 동기화가 멈추지 않게 (Q31 (3)).
/// 바꾸지 않아야 하면 null.
bool? foregroundForLifecycle(AppLifecycleState state) => switch (state) {
      AppLifecycleState.resumed => true,
      AppLifecycleState.hidden || AppLifecycleState.paused || AppLifecycleState.detached => false,
      AppLifecycleState.inactive => null,
    };

/// 앱 생명주기를 엔진에 전달하는 관찰자.
class SyncLifecycleObserver with WidgetsBindingObserver {
  SyncLifecycleObserver(this._engine);

  final SyncEngine _engine;

  void attach() => WidgetsBinding.instance.addObserver(this);

  void detach() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = foregroundForLifecycle(state);
    if (foreground != null) {
      _engine.setForeground(foreground);
    }
  }
}
