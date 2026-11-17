import 'dart:async';

/// 로컬 저장이 영속인지 메모리뿐인지 (B-flutter §4.3). 웹에서 브라우저가 저장소를 막으면 drift 가 메모리 DB 로 내려가고,
/// 그 사실은 DB 가 열릴 때 알게 된다. 감지는 `lib/platform/local_db/` 가 하고 이 객체에 불리언만 넘긴다.
class LocalStorageMode {
  LocalStorageMode({bool inMemory = false}) : _inMemory = inMemory;

  bool _inMemory;
  final _changes = StreamController<bool>.broadcast();

  bool get inMemory => _inMemory;

  /// 영속 여부가 바뀔 때의 새 값 (`true` = 영속).
  Stream<bool> get persistentChanges => _changes.stream;

  /// 메모리 DB 로 떨어졌다고 알린다.
  void markInMemory() {
    if (_inMemory) {
      return;
    }
    _inMemory = true;
    _changes.add(false);
  }
}
