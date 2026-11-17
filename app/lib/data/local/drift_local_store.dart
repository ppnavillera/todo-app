import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/clock/scheduler.dart';
import '../../core/rules/policies/policies.dart';
import '../remote/remote.dart';
import 'app_database.dart';
import 'local_store.dart';

/// [LocalStore] 의 drift 구현. 행은 서버 열 이름 그대로의 맵으로 주고받고,
/// 시각은 서버 문자열 그대로(TEXT), 배열 열은 JSON 문자열로 보관한다.
class DriftLocalStore implements LocalStore {
  DriftLocalStore(this._db, {Scheduler scheduler = const SystemScheduler()}) : _scheduler = scheduler;

  final AppDatabase _db;
  final Scheduler _scheduler;

  /// JSON 문자열로 보관하는 배열 열 (00 §2.3 `tags`, `ex_dates`, `reminders`).
  static const Set<String> _arrayColumns = {'tags', 'ex_dates', 'reminders'};

  TableInfo<Table, dynamic> _info(String table) => switch (table) {
        'lists' => _db.lists,
        'tasks' => _db.tasks,
        _ => throw ArgumentError.value(table, 'table', '로컬에 없는 테이블'),
      };

  @override
  Future<T> transaction<T>(Future<T> Function() action) => _db.transaction(action);

  @override
  Future<JsonRow?> getRow(String table, String id) async {
    final info = _info(table);
    final rows = await _db
        .customSelect('SELECT * FROM $table WHERE id = ?', variables: [Variable.withString(id)], readsFrom: {info})
        .get();
    return rows.isEmpty ? null : _decode(info, rows.first.data);
  }

  @override
  Future<List<JsonRow>> allRows(String table) async {
    final info = _info(table);
    final rows = await _db.customSelect('SELECT * FROM $table ORDER BY id', readsFrom: {info}).get();
    return [for (final row in rows) _decode(info, row.data)];
  }

  @override
  Future<void> putRow(String table, JsonRow row) async {
    final info = _info(table);
    final names = <String>[];
    final variables = <Variable>[];
    for (final column in info.$columns) {
      if (!row.containsKey(column.$name)) {
        continue; // 빠진 열은 테이블 기본값
      }
      names.add(column.$name);
      variables.add(_variable(column, row[column.$name]));
    }
    await _db.customInsert(
      'INSERT OR REPLACE INTO $table (${names.join(', ')}) VALUES (${List.filled(names.length, '?').join(', ')})',
      variables: variables,
      updates: {info},
    );
  }

  @override
  Future<void> deleteRow(String table, String id) async {
    final info = _info(table);
    await _db.customUpdate(
      'DELETE FROM $table WHERE id = ?',
      variables: [Variable.withString(id)],
      updates: {info},
      updateKind: UpdateKind.delete,
    );
  }

  Variable _variable(GeneratedColumn column, Object? value) {
    if (value == null) {
      return const Variable<Object>(null);
    }
    if (column.type == DriftSqlType.bool) {
      return Variable.withBool(value is bool ? value : (value as num) != 0);
    }
    if (column.type == DriftSqlType.int) {
      return Variable.withInt((value as num).toInt());
    }
    if (column.type == DriftSqlType.double) {
      return Variable.withReal((value as num).toDouble());
    }
    if (value is List || value is Map) {
      return Variable.withString(jsonEncode(value));
    }
    return Variable.withString(value.toString());
  }

  JsonRow _decode(TableInfo<Table, dynamic> info, Map<String, dynamic> data) {
    final result = <String, Object?>{};
    for (final column in info.$columns) {
      final value = data[column.$name];
      if (value == null) {
        result[column.$name] = null;
      } else if (column.type == DriftSqlType.bool) {
        result[column.$name] = value is bool ? value : (value as num) != 0;
      } else if (_arrayColumns.contains(column.$name) && value is String) {
        result[column.$name] = jsonDecode(value);
      } else {
        result[column.$name] = value;
      }
    }
    return result;
  }

  @override
  Future<LocalList?> inboxList() async {
    final rows = await _inboxQuery().get();
    return rows.isEmpty ? null : _listOf(rows.first);
  }

  @override
  Stream<LocalList?> watchInbox() => _inboxQuery().watch().map((rows) => rows.isEmpty ? null : _listOf(rows.first));

  Selectable<QueryRow> _inboxQuery() => _db.customSelect(
        'SELECT id, name, is_inbox FROM lists WHERE is_inbox = 1 ORDER BY id LIMIT 1',
        readsFrom: {_db.lists},
      );

  LocalList _listOf(QueryRow row) => LocalList(
        id: row.read<String>('id'),
        name: row.read<String>('name'),
        isInbox: row.read<bool>('is_inbox'),
      );

  @override
  Stream<List<LocalTask>> watchTasks(String listId) => _db
      .customSelect(
        'SELECT id, list_id, title, status, version, deleted_at, sort_order, created_at '
        'FROM tasks WHERE list_id = ? ORDER BY sort_order ASC, created_at ASC, id ASC',
        variables: [Variable.withString(listId)],
        readsFrom: {_db.tasks},
      )
      .watch()
      .map(
        (rows) => [
          for (final row in rows)
            LocalTask(
              id: row.read<String>('id'),
              listId: row.read<String>('list_id'),
              title: row.read<String>('title'),
              status: row.read<String>('status'),
              version: row.read<int>('version'),
              deletedAt: _parseOrNull(row.readNullable<String>('deleted_at')),
              sortOrder: row.read<double>('sort_order'),
              createdAt: row.read<String>('created_at'),
            ),
        ],
      );

  DateTime? _parseOrNull(String? text) => text == null ? null : DateTime.tryParse(text);

  @override
  Future<int> enqueue({required String kind, required List<String> rowIds, required JsonRow payload}) =>
      _db.customInsert(
        'INSERT INTO write_queue (kind, row_ids, payload) VALUES (?, ?, ?)',
        variables: [
          Variable.withString(kind),
          Variable.withString(jsonEncode(rowIds)),
          Variable.withString(jsonEncode(payload)),
        ],
        updates: {_db.writeQueue},
      );

  @override
  Future<List<QueueEntry>> queueEntries() async {
    final rows = await _db.customSelect('SELECT * FROM write_queue ORDER BY seq ASC', readsFrom: {_db.writeQueue}).get();
    return [
      for (final row in rows)
        QueueEntry(
          seq: row.read<int>('seq'),
          kind: row.read<String>('kind'),
          rowIds: [for (final id in jsonDecode(row.read<String>('row_ids')) as List) id as String],
          payload: Map<String, Object?>.from(jsonDecode(row.read<String>('payload')) as Map),
          status: row.read<String>('status'),
          errorCode: row.readNullable<String>('error_code'),
          attempts: row.read<int>('attempts'),
        ),
    ];
  }

  @override
  Future<void> removeQueueEntry(int seq) => _db.customUpdate(
        'DELETE FROM write_queue WHERE seq = ?',
        variables: [Variable.withInt(seq)],
        updates: {_db.writeQueue},
        updateKind: UpdateKind.delete,
      );

  @override
  Future<void> markQueueEntryFailed(int seq, String errorCode) => _db.customUpdate(
        "UPDATE write_queue SET status = 'failed', error_code = ? WHERE seq = ?",
        variables: [Variable.withString(errorCode), Variable.withInt(seq)],
        updates: {_db.writeQueue},
        updateKind: UpdateKind.update,
      );

  @override
  Future<void> bumpQueueAttempts(int seq) => _db.customUpdate(
        'UPDATE write_queue SET attempts = attempts + 1 WHERE seq = ?',
        variables: [Variable.withInt(seq)],
        updates: {_db.writeQueue},
        updateKind: UpdateKind.update,
      );

  @override
  Future<Set<String>> pendingRowIds() async {
    final rows = await _db
        .customSelect("SELECT row_ids FROM write_queue WHERE status = 'pending'", readsFrom: {_db.writeQueue})
        .get();
    return {
      for (final row in rows)
        for (final id in jsonDecode(row.read<String>('row_ids')) as List) id as String,
    };
  }

  @override
  Stream<String?> watchSyncError() => _db
      .customSelect(
        "SELECT error_code FROM write_queue WHERE status = 'failed' ORDER BY seq ASC LIMIT 1",
        readsFrom: {_db.writeQueue},
      )
      .watch()
      .map((rows) => rows.isEmpty ? null : rows.first.readNullable<String>('error_code') ?? 'ERROR');

  @override
  Future<String?> cursor(String table) async {
    final rows = await _db
        .customSelect('SELECT value FROM sync_cursors WHERE sync_table = ?',
            variables: [Variable.withString(table)], readsFrom: {_db.syncCursors})
        .get();
    return rows.isEmpty ? null : rows.first.read<String>('value');
  }

  @override
  Future<void> setCursor(String table, String value) async {
    await _db.customInsert(
      'INSERT OR REPLACE INTO sync_cursors (sync_table, value) VALUES (?, ?)',
      variables: [Variable.withString(table), Variable.withString(value)],
      updates: {_db.syncCursors},
    );
  }

  @override
  Future<void> close() async {
    // 열리는 중에 닫으면 열기를 기다리던 요청이 `Channel was closed before receiving a response` 로 실패한다
    // (웹: 작업자에게 보낸 열기 요청이 연결이 닫히며 끊김). 열기가 끝난 뒤에 닫는다.
    // 열기가 영영 끝나지 않으면 [localStoreCloseWaitMs] 뒤에 기다리기를 멈추고 닫기를 이어 한다 (닫는 쪽 오류는 삼키지 않는다).
    final opened = Completer<void>();
    void done() {
      if (!opened.isCompleted) {
        opened.complete();
      }
    }

    unawaited(_db.doWhenOpened((_) {}).then((_) => done(), onError: (Object _) => done())); // 열기 실패도 닫기는 이어서 한다
    final limit = _scheduler.after(const Duration(milliseconds: localStoreCloseWaitMs), done);
    await opened.future;
    limit.cancel();
    await _db.close();
  }
}
