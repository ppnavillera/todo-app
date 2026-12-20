import 'dart:async';
import 'dart:js_interop';

@JS('window')
external _Window get _window;

@JS('navigator')
external _Navigator get _navigator;

extension type _Navigator(JSObject _) implements JSObject {
  external bool get onLine;
}

extension type _Window(JSObject _) implements JSObject {
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}

/// 웹: 브라우저가 다시 온라인이 될 때마다 하나씩 내보낸다 (`online` 이벤트).
Stream<void> networkRecoveryEvents() {
  late final StreamController<void> controller;
  late final JSFunction listener;
  controller = StreamController<void>.broadcast(
    onListen: () => _window.addEventListener('online', listener),
    onCancel: () => _window.removeEventListener('online', listener),
  );
  listener = ((JSAny? _) => controller.add(null)).toJS;
  return controller.stream;
}

/// 웹: 브라우저가 연결돼 있다고 보는가 (`navigator.onLine`). 첨부는 온라인에서만 되므로(Q122 (1)) 선택 창을 열기 전에 본다.
Future<bool> networkIsOnline() async => _navigator.onLine;
