/// 삭제 확정의 동기 기록 (6A D21, spec §5.11.7, 00 §8.5). 순수 Dart.
///
/// 웹은 탭이 닫힐 때 비동기 저장이 끝난다는 보장이 없다. 확정하기 **전에 바로(동기)** 적고 대기열에 넣은 뒤 지운다. 남은 줄은
/// 다음 실행이 닫힌 페이지의 것만([JournalStorage.whenGone]) 같은 version 으로 대기열에 넣는다.
///
/// 열쇠 `todo.delete.v1|사용자|페이지|번호`. 치던 글 기록과 앞머리가 달라 로그아웃의 글 지우기에 함께 없어지지 않는다
/// (로그아웃은 삭제를 확정한다, 결A12). 다른 사용자의 줄은 읽지 않는다.
library;

import 'dart:convert';

import 'typed_journal.dart' show JournalStorage;

const String _prefix = 'todo.delete.v1';

/// 남은 기록 한 줄.
typedef DeleteRecord = ({
  String key,
  String pageId,
  Map<String, Object?> value,
});

class DeleteJournal {
  DeleteJournal(this._storage, this.userId);

  final JournalStorage _storage;
  final String userId;
  int _next = 0;

  /// 이 페이지.
  String get pageId => _storage.pageId;

  /// 적고 그 열쇠를 돌려준다. 적지 못하면 null (확정은 그대로 한다).
  String? write(Map<String, Object?> value) {
    try {
      // 같은 페이지의 앞 묶음(다시 로그인)이 남긴 줄을 덮지 않는다.
      var key = '$_prefix|$userId|${_storage.pageId}|${_next++}';
      while (_storage.read(key) != null) {
        key = '$_prefix|$userId|${_storage.pageId}|${_next++}';
      }
      _storage.write(key, jsonEncode(value));
      return key;
    } on Object {
      return null;
    }
  }

  void remove(String key) {
    try {
      _storage.remove(key);
    } on Object {
      // 남은 줄은 다음 실행이 다시 본다. 이미 지운 행은 건너뛴다.
    }
  }

  /// 다른 페이지가 남긴 이 사용자의 줄. 읽을 수 없는 줄은 지운다.
  List<DeleteRecord> leftovers() {
    final result = <DeleteRecord>[];
    for (final key in _storage.keys()) {
      final parts = key.split('|');
      if (parts.length != 4 ||
          parts[0] != _prefix ||
          parts[1] != userId ||
          parts[2] == _storage.pageId) {
        continue;
      }
      try {
        result.add((
          key: key,
          pageId: parts[2],
          value: Map<String, Object?>.from(
            jsonDecode(_storage.read(key)!) as Map,
          ),
        ));
      } on Object {
        remove(key);
      }
    }
    return result;
  }

  Future<void> whenGone(String pageId, Future<void> Function() action) =>
      _storage.whenGone(pageId, action);
}
