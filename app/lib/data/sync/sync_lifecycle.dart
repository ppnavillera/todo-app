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
  SyncLifecycleObserver(this._engine, {this.onResumed, this.onForeground});

  /// 앞·뒤가 바뀔 때 (위 규칙으로) 부른다.
  final void Function(bool foreground)? onForeground;

  final SyncEngine _engine;

  /// 앱이 앞으로 올 때(`resumed`) 부른다. 안드로이드 백그라운드 주기 작업이 같은 DB 파일에 쓴 행을 관찰 스트림이 다시 읽게 한다
  /// (다른 엔진의 쓰기는 이 연결의 `watch` 에 알림이 오지 않는다, Q71 (2)). `inactive`·`paused` 에서는 부르지 않는다.
  final void Function()? onResumed;

  void attach() => WidgetsBinding.instance.addObserver(this);

  void detach() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = foregroundForLifecycle(state);
    if (foreground != null) {
      _engine.setForeground(foreground);
      onForeground?.call(foreground);
    }
    if (state == AppLifecycleState.resumed) {
      onResumed?.call();
    }
  }
}
