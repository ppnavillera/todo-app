import 'package:flutter/widgets.dart';

/// 로그인한 화면에서 연 창·화면(이름 없는 경로)을 센다. 세션이 끝나면 [closeAll] 로 한 번에 닫는다: 그대로 두면 로그인 화면이나
/// 다음 사람의 화면 위에 앞 사람의 것이 남는다 (§1, 사람 결정 2026-12-26).
///
/// 이름이 있는 경로(`/`, 재설정 화면, `/dev`)는 앱의 것이라 두고, [keepAbove] 경로 위에 쌓인 것(확인 화면의 하위 화면)도 둔다.
class SessionRoutes extends NavigatorObserver {
  SessionRoutes({required this.keepAbove});

  final String keepAbove;

  /// 아래에서 위 순서.
  final List<Route<dynamic>> _stack = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (newRoute == null) {
      _stack.remove(oldRoute);
    } else if (at < 0) {
      _stack.add(newRoute);
    } else {
      _stack[at] = newRoute;
    }
  }

  /// 위에서부터 애니메이션 없이 없앤다. 기다리던 `show…` 는 null 로 끝난다.
  void closeAll() {
    final navigator = this.navigator;
    if (navigator == null) {
      return;
    }
    final doomed = <Route<dynamic>>[];
    for (final route in _stack) {
      if (route.settings.name == keepAbove) {
        break;
      }
      if (route.settings.name == null) {
        doomed.add(route);
      }
    }
    for (final route in doomed.reversed) {
      if (route.isActive) {
        navigator.removeRoute(route);
      }
    }
  }
}
