import 'package:todo_app/data/sync/send_lock.dart';

/// 가짜 잠금 중재자: 이름마다 한 번에 한 엔진만 권한을 가지고, 놓으면 기다리던 다음 엔진이 이어받는다 (Web Locks 흉내).
class FakeLockArbiter {
  final Map<String, List<FakeSendLock>> _queues = {};
  final List<String> requestedNames = [];

  FakeSendLock lockFor(String name) => FakeSendLock._(this, name);

  /// 지금 [name] 의 권한을 가진 잠금.
  FakeSendLock? holder(String name) => _queues[name]?.where((l) => l._granted).firstOrNull;

  void _request(FakeSendLock lock) {
    requestedNames.add(lock.name);
    final queue = _queues.putIfAbsent(lock.name, () => []);
    queue.add(lock);
    _grantNext(lock.name);
  }

  void _release(FakeSendLock lock) {
    final queue = _queues[lock.name];
    if (queue == null) {
      return;
    }
    queue.remove(lock);
    lock._granted = false;
    _grantNext(lock.name);
  }

  void _grantNext(String name) {
    final queue = _queues[name];
    if (queue == null || queue.isEmpty || queue.any((l) => l._granted)) {
      return;
    }
    final next = queue.first;
    next._granted = true;
    next._onGranted?.call();
  }
}

class FakeSendLock implements SendLock {
  FakeSendLock._(this._arbiter, this.name);

  final FakeLockArbiter _arbiter;
  final String name;
  bool _granted = false;
  void Function()? _onGranted;
  int releaseCount = 0;

  bool get isGranted => _granted;

  @override
  bool get isCoordinated => true;

  @override
  void acquire({required void Function() onGranted, required void Function() onRevoked}) {
    if (_onGranted != null) {
      return;
    }
    _onGranted = onGranted;
    _arbiter._request(this);
  }

  @override
  Future<void> release() async {
    releaseCount++;
    _arbiter._release(this);
  }
}
