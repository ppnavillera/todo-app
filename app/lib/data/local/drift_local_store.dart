import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/clock/scheduler.dart';
import '../../core/rules/policies/policies.dart';
import '../remote/remote.dart';
import 'app_database.dart';
import 'local_store.dart';
import 'storage_mode.dart';
import 'table_keys.dart';

/// [LocalStore] 의 drift 구현. 행은 서버 열 이름 그대로의 맵으로 주고받고,
/// 시각은 서버 문자열 그대로(TEXT), 배열 열은 JSON 문자열로 보관한다.
class DriftLocalStore implements LocalStore {
  DriftLocalStore(
    this._db, {
    Scheduler scheduler = const SystemScheduler(),
    LocalStorageMode? mode,
  }) : _scheduler = scheduler,
       _mode = mode ?? LocalStorageMode();

  final AppDatabase _db;
  final Scheduler _scheduler;
  final LocalStorageMode _mode;

  /// JSON 문자열로 보관하는 배열·객체 열 (00 §2.3 `tags`, `ex_dates`, `reminders`, §2.2 `user_settings.data`,
  /// `plan_limits.allowed_attachment_mime`).
  static const Set<String> _jsonColumns = {
    'tags',
    'ex_dates',
    'reminders',
    'data',
    'allowed_attachment_mime',
  };

  @override
  bool get isPersistent => !_mode.inMemory;

  @override
  Stream<bool> watchPersistent() => _mode.persistentChanges;

  @override
  Future<void> ensureOpen() => _db.doWhenOpened((_) {});

  TableInfo<Table, dynamic> _info(String table) => switch (table) {
    'lists' => _db.lists,
    'tasks' => _db.tasks,
    'checklist_items' => _db.checklistItems,
    'attachments' => _db.attachments,
    'focus_records' => _db.focusRecords,
    'focus_segments' => _db.focusSegments,
    'sort_orders' => _db.sortOrders,
    'pins' => _db.pins,
    'tags' => _db.tags,
    'list_groups' => _db.listGroups,
    'user_settings' => _db.userSettings,
    'entitlements' => _db.entitlements,
    'plan_limits' => _db.planLimits,
    _ => throw ArgumentError.value(table, 'table', '로컬에 없는 테이블'),
  };

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  @override
  Future<JsonRow?> getRow(String table, String id) async {
    final info = _info(table);
    final rows = await _db
        .customSelect(
          'SELECT * FROM $table WHERE ${keyColumnOf(table)} = ?',
          variables: [Variable.withString(id)],
          readsFrom: {info},
        )
        .get();
    return rows.isEmpty ? null : _decode(info, rows.first.data);
  }

  @override
  Future<List<JsonRow>> allRows(String table) async {
    final info = _info(table);
    final rows = await _db
        .customSelect(
          'SELECT * FROM $table ORDER BY ${keyColumnOf(table)}',
          readsFrom: {info},
        )
        .get();
    return [for (final row in rows) _decode(info, row.data)];
  }

  @override
  Stream<List<JsonRow>> watchRows(String table) {
    final info = _info(table);
    return _db
        .customSelect(
          'SELECT * FROM $table ORDER BY ${keyColumnOf(table)}',
          readsFrom: {info},
        )
        .watch()
        .map((rows) => [for (final row in rows) _decode(info, row.data)]);
  }

  /// 기본 키가 같은 행은 바꾸고 없으면 넣는다. 빠진 열은 새 행이면 테이블 기본값이고 바뀌는 행이면 그대로 둔다.
  /// 기본 키가 아닌 자연 키(유일 인덱스)가 다른 행과 겹치면 조용히 지우지 않고 오류를 낸다 —
  /// 서버 행으로 바꿀 때만 엔진이 겹친 행을 먼저 지운다 (Q59).
  @override
  Future<void> putRow(String table, JsonRow row) async {
    final info = _info(table);
    final key = keyColumnOf(table);
    final names = <String>[];
    final variables = <Variable>[];
    for (final column in info.$columns) {
      if (!row.containsKey(column.$name)) {
        continue;
      }
      names.add(column.$name);
      variables.add(_variable(column, row[column.$name]));
    }
    final updates = [
      for (final n in names)
        if (n != key) '$n = excluded.$n',
    ];
    await _db.customInsert(
      'INSERT INTO $table (${names.join(', ')}) VALUES (${List.filled(names.length, '?').join(', ')}) '
      '${updates.isEmpty ? 'ON CONFLICT($key) DO NOTHING' : 'ON CONFLICT($key) DO UPDATE SET ${updates.join(', ')}'}',
      variables: variables,
      updates: {info},
    );
  }

  @override
  Future<void> deleteRow(String table, String id) async {
    final info = _info(table);
    await _db.customUpdate(
      'DELETE FROM $table WHERE ${keyColumnOf(table)} = ?',
      variables: [Variable.withString(id)],
      updates: {info},
      updateKind: UpdateKind.delete,
    );
  }

  @override
  Future<void> deleteRows(String table, List<String> ids) async {
    final info = _info(table);
    for (var start = 0; start < ids.length; start += deletionBatchSize) {
      final chunk = ids.skip(start).take(deletionBatchSize).toList();
      await _db.customUpdate(
        'DELETE FROM $table WHERE ${keyColumnOf(table)} IN (${List.filled(chunk.length, '?').join(', ')})',
        variables: [for (final id in chunk) Variable.withString(id)],
        updates: {info},
        updateKind: UpdateKind.delete,
      );
    }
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
      } else if (_jsonColumns.contains(column.$name) && value is String) {
        result[column.$name] = jsonDecode(value);
      } else {
        result[column.$name] = value;
      }
    }
    return result;
  }

  @override
  Future<JsonRow?> findByNaturalKey(String table, JsonRow row) async {
    final wanted = naturalKeyOf(table, row);
    if (wanted == null) {
      return null;
    }
    final info = _info(table);
    if (table == 'sort_orders') {
      final rows = await _db
          .customSelect(
            'SELECT * FROM sort_orders WHERE view_key = ? AND task_id = ? LIMIT 1',
            variables: [
              Variable.withString('${row['view_key']}'),
              Variable.withString('${row['task_id']}'),
            ],
            readsFrom: {info},
          )
          .get();
      return rows.isEmpty ? null : _decode(info, rows.first.data);
    }
    // tags·user_settings·entitlements 는 행이 적어 Dart 에서 비교한다 (서버 `lower()` 와 같은 소문자 규칙).
    for (final candidate in await allRows(table)) {
      if (naturalKeyOf(table, candidate) == wanted) {
        return candidate;
      }
    }
    return null;
  }

  @override
  Stream<void> watchQueue() => _db
      .customSelect(
        'SELECT seq, status FROM write_queue',
        readsFrom: {_db.writeQueue},
      )
      .watch()
      .map((_) {});

  @override
  Future<void> deleteCursor(String table) => _db.customUpdate(
    'DELETE FROM sync_cursors WHERE sync_table = ?',
    variables: [Variable.withString(table)],
    updates: {_db.syncCursors},
    updateKind: UpdateKind.delete,
  );

  @override
  Future<LocalList?> inboxList() async {
    final rows = await _inboxQuery().get();
    return rows.isEmpty ? null : _listOf(rows.first);
  }

  @override
  Stream<LocalList?> watchInbox() => _inboxQuery().watch().map(
    (rows) => rows.isEmpty ? null : _listOf(rows.first),
  );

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

  DateTime? _parseOrNull(String? text) =>
      text == null ? null : DateTime.tryParse(text);

  @override
  Future<int> enqueue({
    required String kind,
    required List<String> rowIds,
    required JsonRow payload,
  }) => _db.customInsert(
    'INSERT INTO write_queue (kind, row_ids, payload) VALUES (?, ?, ?)',
    variables: [
      Variable.withString(kind),
      Variable.withString(jsonEncode(rowIds)),
      Variable.withString(jsonEncode(payload)),
    ],
    updates: {_db.writeQueue},
  );

  Future<void> _deleteDraft(String key) async => _db.customUpdate(
    'DELETE FROM write_queue WHERE kind = ? AND row_ids = ?',
    variables: [
      Variable.withString(queueDraft),
      Variable.withString(jsonEncode([key])),
    ],
    updates: {_db.writeQueue},
    updateKind: UpdateKind.delete,
  );

  @override
  Future<void> applyDrafts({
    Map<String, JsonRow> put = const {},
    Iterable<String> remove = const [],
  }) => _db.transaction(() async {
    for (final key in [...remove, ...put.keys]) {
      await _deleteDraft(key);
    }
    for (final MapEntry(:key, :value) in put.entries) {
      await _db.customInsert(
        'INSERT INTO write_queue (kind, row_ids, payload, status) '
        'VALUES (?, ?, ?, ?)',
        variables: [
          Variable.withString(queueDraft),
          Variable.withString(jsonEncode([key])),
          Variable.withString(jsonEncode(value)),
          Variable.withString(queueDraft),
        ],
        updates: {_db.writeQueue},
      );
    }
  });

  @override
  Future<Map<String, JsonRow>> drafts() async {
    final rows = await _db
        .customSelect(
          'SELECT row_ids, payload FROM write_queue WHERE kind = ? '
          'ORDER BY seq ASC',
          variables: [Variable.withString(queueDraft)],
          readsFrom: {_db.writeQueue},
        )
        .get();
    return {
      for (final row in rows)
        (jsonDecode(row.read<String>('row_ids')) as List).single
            as String: Map<String, Object?>.from(
          jsonDecode(row.read<String>('payload')) as Map,
        ),
    };
  }

  @override
  Future<List<QueueEntry>> queueEntries() async {
    final rows = await _db
        .customSelect(
          'SELECT * FROM write_queue WHERE kind <> ? ORDER BY seq ASC',
          variables: [Variable.withString(queueDraft)],
          readsFrom: {_db.writeQueue},
        )
        .get();
    return [
      for (final row in rows)
        QueueEntry(
          seq: row.read<int>('seq'),
          kind: row.read<String>('kind'),
          rowIds: [
            for (final id in jsonDecode(row.read<String>('row_ids')) as List)
              id as String,
          ],
          payload: Map<String, Object?>.from(
            jsonDecode(row.read<String>('payload')) as Map,
          ),
          status: row.read<String>('status'),
          errorCode: row.readNullable<String>('error_code'),
          attempts: row.read<int>('attempts'),
        ),
    ];
  }

  @override
  Future<void> replaceQueueEntry(
    int seq, {
    List<String>? rowIds,
    JsonRow? payload,
  }) async {
    if (rowIds == null && payload == null) {
      return;
    }
    await _db.customUpdate(
      'UPDATE write_queue SET '
      '${[if (rowIds != null) 'row_ids = ?', if (payload != null) 'payload = ?'].join(', ')} WHERE seq = ?',
      variables: [
        if (rowIds != null) Variable.withString(jsonEncode(rowIds)),
        if (payload != null) Variable.withString(jsonEncode(payload)),
        Variable.withInt(seq),
      ],
      updates: {_db.writeQueue},
      updateKind: UpdateKind.update,
    );
  }

  @override
  Future<void> removeQueueEntry(int seq) => _db.customUpdate(
    'DELETE FROM write_queue WHERE seq = ?',
    variables: [Variable.withInt(seq)],
    updates: {_db.writeQueue},
    updateKind: UpdateKind.delete,
  );

  @override
  Future<void> markQueueEntryFailed(
    int seq,
    String errorCode,
  ) => _db.customUpdate(
    "UPDATE write_queue SET status = 'failed', error_code = ? WHERE seq = ?",
    variables: [Variable.withString(errorCode), Variable.withInt(seq)],
    updates: {_db.writeQueue},
    updateKind: UpdateKind.update,
  );

  @override
  Future<void> markQueueEntry(int seq, String status, {String? errorCode}) =>
      _db.customUpdate(
        'UPDATE write_queue SET status = ?, error_code = ? WHERE seq = ?',
        variables: [
          Variable.withString(status),
          Variable<String>(errorCode),
          Variable.withInt(seq),
        ],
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
        .customSelect(
          "SELECT row_ids FROM write_queue WHERE status = 'pending'",
          readsFrom: {_db.writeQueue},
        )
        .get();
    return {
      for (final row in rows)
        for (final id in jsonDecode(row.read<String>('row_ids')) as List)
          id as String,
    };
  }

  /// 체크 항목의 줄은 할 일·목록 상태에도 달려 있어 모든 표를 지켜본다.
  @override
  Stream<String?> watchSyncError() => _db
      .customSelect('SELECT 1', readsFrom: _db.allTables.toSet())
      .watch()
      .asyncMap((_) async {
        final entry = await visibleSyncError(this);
        return entry == null ? null : entry.errorCode ?? 'ERROR';
      });

  @override
  Future<String?> cursor(String table) async {
    final rows = await _db
        .customSelect(
          'SELECT value FROM sync_cursors WHERE sync_table = ?',
          variables: [Variable.withString(table)],
          readsFrom: {_db.syncCursors},
        )
        .get();
    return rows.isEmpty ? null : rows.first.read<String>('value');
  }

  @override
  Future<Map<String, String>> cursors() async {
    final rows = await _db
        .customSelect(
          'SELECT sync_table, value FROM sync_cursors',
          readsFrom: {_db.syncCursors},
        )
        .get();
    return {
      for (final row in rows)
        row.read<String>('sync_table'): row.read<String>('value'),
    };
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
  Future<String?> deviceValue(String key) async {
    final row = await (_db.select(
      _db.deviceValues,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> setDeviceValue(String key, String value) async {
    await _db
        .into(_db.deviceValues)
        .insertOnConflictUpdate(
          DeviceValuesCompanion.insert(key: key, value: value),
        );
  }

  @override
  Future<void> notifyExternalChanges() async {
    _db.markTablesUpdated(_db.allTables);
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

    unawaited(
      _db
          .doWhenOpened((_) {})
          .then((_) => done(), onError: (Object _) => done()),
    ); // 열기 실패도 닫기는 이어서 한다
    final limit = _scheduler.after(
      const Duration(milliseconds: localStoreCloseWaitMs),
      done,
    );
    await opened.future;
    limit.cancel();
    await _db.close();
  }
}
