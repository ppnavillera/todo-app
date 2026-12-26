import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import '../../../data/sync/id_generator.dart';
import '../../../data/sync/typed_journal.dart';

@JS('navigator')
external _Navigator get _navigator;

extension type _Navigator(JSObject _) implements JSObject {
  external _LockManager? get locks;
}

extension type _LockManager(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(
    String name,
    JSObject options,
    JSFunction callback,
  );
}

@JS('localStorage')
external _Storage? get _localStorage;

extension type _Storage(JSObject _) implements JSObject {
  external int get length;
  external String? key(int index);
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

String _lockName(String pageId) => 'todo-typed-page:$pageId';

/// 부를 때마다 새 기록 장치다 (로그인한 묶음마다 하나). 장치는 살아 있는 동안 자기 이름의 잠금을 쥔다: 묶음이 닫으면
/// ([JournalStorage.release]) 놓고, 새로 고침·탭 닫기·창 닫기·강제 종료에는 브라우저가 놓는다.
JournalStorage? createTypedJournalStorage() {
  try {
    final locks = _navigator.locks;
    final storage = _localStorage;
    if (locks == null || storage == null) {
      return null;
    }
    storage.length; // 막혀 있으면 여기서 던진다
    final pageId = uuidV4(Random.secure());
    final gate = Completer<JSAny?>();
    final hold = ((JSAny? lock) => gate.future.toJS).toJS;
    unawaited(
      locks
          .request(_lockName(pageId), JSObject(), hold)
          .toDart
          .then<void>((_) {}, onError: (Object _) {}),
    );
    return _WebJournalStorage(pageId, storage, locks, gate);
  } on Object {
    return null;
  }
}

class _WebJournalStorage implements JournalStorage {
  _WebJournalStorage(this.pageId, this._storage, this._locks, this._gate);

  @override
  final String pageId;
  final _Storage _storage;
  final _LockManager _locks;

  /// 끝내면 잠금을 놓는다.
  final Completer<JSAny?> _gate;

  @override
  void release() {
    if (!_gate.isCompleted) {
      _gate.complete(null);
    }
  }

  @override
  List<String> keys() => [
    for (var i = 0; i < _storage.length; i++) ?_storage.key(i),
  ];

  @override
  String? read(String key) => _storage.getItem(key);

  @override
  void write(String key, String value) => _storage.setItem(key, value);

  @override
  void remove(String key) => _storage.removeItem(key);

  @override
  Future<void> whenGone(String pageId, Future<void> Function() action) async {
    final options = JSObject()..setProperty('ifAvailable'.toJS, true.toJS);
    final callback = ((JSAny? lock) {
      // 못 얻었으면(null) 그 페이지가 살아 있다.
      return (lock == null ? Future<void>.value() : action())
          .then<JSAny?>((_) => null)
          .toJS;
    }).toJS;
    await _locks.request(_lockName(pageId), options, callback).toDart;
  }
}
