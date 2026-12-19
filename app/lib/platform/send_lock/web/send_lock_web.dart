import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import '../../../data/sync/send_lock.dart';

@JS('navigator')
external _Navigator get _navigator;

extension type _Navigator(JSObject _) implements JSObject {
  /// 지원하지 않는 환경(구형 브라우저·비보안 주소)에서는 없다(undefined → null).
  external _LockManager? get locks;
}

extension type _LockManager(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(
    String name,
    JSObject options,
    JSFunction callback,
  );
}

@JS('AbortController')
extension type _AbortController._(JSObject _) implements JSObject {
  external _AbortController();
  external JSObject get signal;
  external void abort();
}

/// 웹: 브라우저 Web Locks 로 보내기 권한을 한 탭에만 준다 (Q33). `navigator.locks` 가 없으면 늘 권한 있음 (Q63 (2)).
SendLock createSendLock(String userId) {
  final locks = _navigator.locks;
  return locks == null
      ? const AlwaysSendLock()
      : WebLocksSendLock(locks: locks, name: sendLockName(userId));
}

/// 요청은 엔진 시작 때 한 번 걸어 둔다. 얻으면 끝나지 않는 약속을 쥐고 있다가 [release] 에서 놓는다.
/// 탭이 닫히면 브라우저가 잠금을 놓고 기다리던 다른 탭이 이어받는다. 컨텍스트를 나눠 연 브라우저는 잠금 관리자도 따로다.
class WebLocksSendLock implements SendLock {
  WebLocksSendLock({required Object locks, required this.name})
    : _locks = locks as _LockManager;

  final _LockManager _locks;
  final String name;

  _AbortController? _abort;
  Completer<JSAny?>? _held;
  bool _requested = false;

  @override
  bool get isCoordinated => true;

  @override
  void acquire({
    required void Function() onGranted,
    required void Function() onRevoked,
  }) {
    if (_requested) {
      return;
    }
    _requested = true;
    final abort = _abort = _AbortController();
    final options = JSObject()..setProperty('signal'.toJS, abort.signal);
    final callback = ((JSAny? lock) {
      final held = Completer<JSAny?>();
      _held = held;
      onGranted();
      return held.future.toJS;
    }).toJS;
    // 기다리다 취소(AbortError)돼도 처리되지 않은 오류로 번지지 않게 한다.
    unawaited(
      _locks
          .request(name, options, callback)
          .toDart
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  @override
  Future<void> release() async {
    final held = _held;
    _held = null;
    if (held != null && !held.isCompleted) {
      held.complete(null); // 잠금을 놓는다: 기다리던 다른 탭이 이어받는다
    }
    _abort?.abort(); // 아직 기다리는 요청이면 취소한다 (이미 얻은 뒤에는 아무 일도 없다)
    _abort = null;
  }
}
