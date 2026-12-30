import 'dart:async';

import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/local/table_keys.dart';
import 'package:todo_app/data/remote/remote.dart';

/// drift 없이 도는 메모리 [LocalStore] (VM 과 Chrome 둘 다). 당겨오기·세션 백그라운드 단위 테스트용이다.
/// 트랜잭션은 되돌리지 않는다(오류가 나면 그때까지 쓴 것이 남는다) — 그것을 보는 테스트에는 쓰지 않는다.
class MemoryLocalStore implements LocalStore {
  final Map<String, Map<String, JsonRow>> _rows = {};
  final Map<String, String> _cursors = {};
  final List<QueueEntry> _queue = [];
  int _seq = 0;
  bool closed = false;
  int openCount = 0;
  int externalChangeNotices = 0;
  final StreamController<void> _queueChanges =
      StreamController<void>.broadcast();
  final StreamController<String> _rowChanges =
      StreamController<String>.broadcast();

  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  @override
  Future<JsonRow?> getRow(String table, String id) async {
    final row = _rows[table]?[id];
    return row == null ? null : Map<String, Object?>.from(row);
  }

  @override
  Future<void> putRow(String table, JsonRow row) async {
    (_rows[table] ??= {})[keyOf(table, row)] = Map<String, Object?>.from(row);
    _rowChanges.add(table);
  }

  @override
  Future<void> deleteRow(String table, String id) async {
    _rows[table]?.remove(id);
    _rowChanges.add(table);
  }

  @override
  Future<void> deleteRows(String table, List<String> ids) async {
    if (ids.isEmpty) {
      return;
    }
    ids.forEach((_rows[table] ?? {}).remove);
    _rowChanges.add(table);
  }

  @override
  Stream<List<JsonRow>> watchRows(String table) async* {
    yield await allRows(table);
    await for (final changed in _rowChanges.stream) {
      if (changed == table) {
        yield await allRows(table);
      }
    }
  }

  @override
  Future<List<JsonRow>> allRows(String table) async => [
    for (final row in (_rows[table] ?? {}).values)
      Map<String, Object?>.from(row),
  ];

  @override
  Future<JsonRow?> findByNaturalKey(String table, JsonRow row) async {
    final natural = naturalKeyOf(table, row);
    if (natural == null) {
      return null;
    }
    for (final other in (_rows[table] ?? {}).values) {
      if (naturalKeyOf(table, other) == natural) {
        return Map<String, Object?>.from(other);
      }
    }
    return null;
  }

  @override
  bool get isPersistent => true;

  @override
  Stream<bool> watchPersistent() => const Stream<bool>.empty();

  @override
  Future<void> ensureOpen() async {
    openCount++;
  }

  @override
  Stream<void> watchQueue() => _queueChanges.stream;

  @override
  Future<void> deleteCursor(String table) async {
    _cursors.remove(table);
  }

  @override
  Future<LocalList?> inboxList() async => null;

  @override
  Stream<LocalList?> watchInbox() => const Stream<LocalList?>.empty();

  @override
  Stream<List<LocalTask>> watchTasks(String listId) =>
      const Stream<List<LocalTask>>.empty();

  @override
  Future<int> enqueue({
    required String kind,
    required List<String> rowIds,
    required JsonRow payload,
  }) async {
    final seq = ++_seq;
    _queue.add(
      QueueEntry(
        seq: seq,
        kind: kind,
        rowIds: rowIds,
        payload: payload,
        status: queuePending,
        errorCode: null,
        attempts: 0,
      ),
    );
    _queueChanges.add(null);
    return seq;
  }

  @override
  Future<List<QueueEntry>> queueEntries() async => List.of(_queue);

  final Map<String, JsonRow> _drafts = {};

  @override
  Future<void> applyDrafts({
    Map<String, JsonRow> put = const {},
    Iterable<String> remove = const [],
  }) async {
    for (final key in [...remove, ...put.keys]) {
      _drafts.remove(key);
    }
    _drafts.addAll({
      for (final entry in put.entries) entry.key: Map.of(entry.value),
    });
  }

  @override
  Future<Map<String, JsonRow>> drafts() async => Map.of(_drafts);

  @override
  Future<void> replaceQueueEntry(
    int seq, {
    List<String>? rowIds,
    JsonRow? payload,
  }) async {
    final index = _queue.indexWhere((e) => e.seq == seq);
    if (index < 0) {
      return;
    }
    final old = _queue[index];
    _queue[index] = QueueEntry(
      seq: seq,
      kind: old.kind,
      rowIds: rowIds ?? old.rowIds,
      payload: payload ?? old.payload,
      status: old.status,
      errorCode: old.errorCode,
      attempts: old.attempts,
    );
  }

  @override
  Future<void> removeQueueEntry(int seq) async {
    _queue.removeWhere((e) => e.seq == seq);
  }

  @override
  Future<void> markQueueEntryFailed(int seq, String errorCode) async {
    final index = _queue.indexWhere((e) => e.seq == seq);
    if (index < 0) {
      return;
    }
    final old = _queue[index];
    _queue[index] = QueueEntry(
      seq: seq,
      kind: old.kind,
      rowIds: old.rowIds,
      payload: old.payload,
      status: queueFailed,
      errorCode: errorCode,
      attempts: old.attempts,
    );
  }

  @override
  Future<void> markQueueEntry(
    int seq,
    String status, {
    String? errorCode,
  }) async {
    final index = _queue.indexWhere((e) => e.seq == seq);
    if (index < 0) {
      return;
    }
    final old = _queue[index];
    _queue[index] = QueueEntry(
      seq: seq,
      kind: old.kind,
      rowIds: old.rowIds,
      payload: old.payload,
      status: status,
      errorCode: errorCode,
      attempts: old.attempts,
    );
  }

  @override
  Future<void> bumpQueueAttempts(int seq) async {
    final index = _queue.indexWhere((e) => e.seq == seq);
    if (index < 0) {
      return;
    }
    final old = _queue[index];
    _queue[index] = QueueEntry(
      seq: seq,
      kind: old.kind,
      rowIds: old.rowIds,
      payload: old.payload,
      status: old.status,
      errorCode: old.errorCode,
      attempts: old.attempts + 1,
    );
  }

  @override
  Future<Set<String>> pendingRowIds() async => {
    for (final entry in _queue)
      if (entry.isPending) ...entry.rowIds,
  };

  @override
  Stream<String?> watchSyncError() => const Stream<String?>.empty();

  @override
  Future<String?> cursor(String table) async => _cursors[table];

  @override
  Future<Map<String, String>> cursors() async => Map.of(_cursors);

  @override
  Future<void> setCursor(String table, String value) async {
    _cursors[table] = value;
  }

  final Map<String, String> _deviceValues = {};

  @override
  Future<String?> deviceValue(String key) async => _deviceValues[key];

  @override
  Future<void> setDeviceValue(String key, String value) async {
    _deviceValues[key] = value;
  }

  @override
  Future<void> notifyExternalChanges() async {
    externalChangeNotices++;
  }

  @override
  Future<void> close() async {
    closed = true;
    await _queueChanges.close();
  }
}
