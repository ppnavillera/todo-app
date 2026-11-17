@TestOn('vm')
library;

import 'dart:io';

import 'package:drift/drift.dart' show OpeningDetails, QueryExecutor, QueryExecutorUser, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/table_keys.dart';

import '../../support/v1_schema.dart';

void main() {
  setUp(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('B-flutter §4.3 · 00 §8.2 스키마 이어받기: 버전 1 파일의 행·대기열·커서가 그대로 있고 새 테이블이 생긴다', () async {
    final dir = Directory.systemTemp.createTempSync('schema_v1_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/todo.sqlite');

    // 버전 1 파일을 원시 SQL 로 만든다 (스프린트 1T 의 테이블 정의).
    final old = NativeDatabase(file, setup: (raw) {
      for (final statement in schemaV1Statements) {
        raw.execute(statement);
      }
      raw.execute(
        'INSERT INTO lists (id, user_id, created_at, updated_at, changed_at, version, name, is_inbox) '
        "VALUES ('l1', 'u', '2026-11-10T08:00:00.000000Z', '2026-11-10T08:00:00.000000Z', '2026-11-10T08:00:00.000000Z', 4, '받은편지함', 1)",
      );
      raw.execute(
        'INSERT INTO tasks (id, user_id, created_at, updated_at, changed_at, version, list_id, title) '
        "VALUES ('t1', 'u', '2026-11-10T09:00:00.000000Z', '2026-11-10T09:00:00.000000Z', '2026-11-10T09:00:00.000000Z', 2, 'l1', '옛 할 일')",
      );
      raw.execute("INSERT INTO write_queue (kind, row_ids, payload, attempts) VALUES ('insert_task', '[\"t1\"]', '{\"id\":\"t1\"}', 2)");
      raw.execute("INSERT INTO sync_cursors (sync_table, value) VALUES ('tasks', '2026-11-10T09:00:00.000000Z')");
      raw.execute('PRAGMA user_version = 1');
    });
    await old.ensureOpen(_NoUser());
    await old.close();

    final db = AppDatabase(NativeDatabase(file));
    final store = DriftLocalStore(db);
    addTearDown(db.close);

    expect((await store.getRow('lists', 'l1'))!['version'], 4);
    expect((await store.getRow('tasks', 't1'))!['title'], '옛 할 일');
    final entry = (await store.queueEntries()).single;
    expect([entry.kind, entry.rowIds, entry.attempts], ['insert_task', ['t1'], 2]);
    expect(await store.cursor('tasks'), '2026-11-10T09:00:00.000000Z');
    for (final table in localTables) {
      expect(await store.allRows(table), anything, reason: '새 테이블 $table 을 읽을 수 있다');
    }
    expect(await store.allRows('tags'), isEmpty);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 2);
    // tags 의 자연 키 인덱스도 이어받기에서 만들어진다.
    final tagIndexes = await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'tags_lower_name'").get();
    expect(tagIndexes, hasLength(1));
    // 새 테이블에 쓸 수 있다.
    await store.putRow('pins', {'id': 'p1', 'user_id': 'u', 'created_at': 't', 'updated_at': 't', 'changed_at': 't', 'version': 1, 'position': 0, 'type': 'list', 'ref_id': 'l1'});
    expect((await store.allRows('pins')).length, 1);
  });
}

class _NoUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}
