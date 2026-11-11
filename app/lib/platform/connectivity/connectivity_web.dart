import 'dart:async';
import 'dart:js_interop';

@JS('window')
external _Window get _window;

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
