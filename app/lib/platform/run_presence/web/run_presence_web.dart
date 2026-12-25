import 'dart:async';
import 'dart:js_interop';
import 'dart:math';

import '../../../data/sync/id_generator.dart';
import '../../../data/sync/run_presence.dart';

@JS('navigator')
external _Navigator get _navigator;

extension type _Navigator(JSObject _) implements JSObject {
  /// 지원하지 않는 환경(구형 브라우저·비보안 주소)에서는 없다.
  external _LockManager? get locks;
}

extension type _LockManager(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(
    String name,
    JSObject options,
    JSFunction callback,
  );

  external JSPromise<_Snapshot> query();
}

extension type _Snapshot(JSObject _) implements JSObject {
  external JSArray<_LockInfo> get held;
}

extension type _LockInfo(JSObject _) implements JSObject {
  external String get name;
}

String _lockName(String runId) => 'todo-run:$runId';

/// 페이지에 하나.
_WebRunPresence? _page;

RunPresence? createRunPresence() {
  if (_page != null) {
    return _page;
  }
  final locks = _navigator.locks;
  if (locks == null) {
    return null;
  }
  return _page = _WebRunPresence(uuidV4(Random.secure()), locks);
}

/// 페이지가 살아 있는 동안 자기 이름의 잠금을 쥔다. 새로 고침·탭 닫기·창 닫기·강제 종료에는 브라우저가 놓는다.
class _WebRunPresence implements RunPresence {
  _WebRunPresence(this.runId, this._locks) {
    final hold = ((JSAny? lock) => Completer<JSAny?>().future.toJS).toJS;
    unawaited(
      _locks
          .request(_lockName(runId), JSObject(), hold)
          .toDart
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  @override
  final String runId;
  final _LockManager _locks;

  @override
  Future<bool> isAlive(String runId) async {
    if (runId == this.runId) {
      return true;
    }
    final snapshot = await _locks.query().toDart;
    final name = _lockName(runId);
    return snapshot.held.toDart.any((lock) => lock.name == name);
  }
}
