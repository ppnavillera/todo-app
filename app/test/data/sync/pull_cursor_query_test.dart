@TestOn('vm')
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 로컬 DB 에 나간 `sync_cursors` 읽기 문장을 센다.
class CursorReads extends QueryInterceptor {
  int count = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (statement.contains('sync_cursors')) {
      count++;
    }
    return executor.runSelect(statement, args);
  }
}

void main() {
  /// 00 §8.2 (Q150): 커서는 첫 요청 전에 읽는다. 표마다 따로 읽으면 켜자마자 목록을 그리는 동안 한 번마다 밀려 첫 요청이 늦는다.
  group('§8.2 당겨오기의 커서 읽기', () {
    late CursorReads reads;
    late SyncHarness h;

    setUp(() async {
      reads = CursorReads();
      h = SyncHarness.create(
        store: DriftLocalStore(
          AppDatabase(NativeDatabase.memory().interceptWith(reads)),
        ),
      );
      h.remote.addList(
        serverList(
          id: SyncHarness.inboxId,
          changedAt: '2026-11-10T08:00:00.000000+00:00',
        ),
      );
      await h.engine.pull();
      await h.engine.idle();
    });
    tearDown(() => h.dispose());

    test('§8.2 첫 요청 전의 커서 읽기는 조회 한 번이다', () async {
      int? beforeFirstRequest;
      h.remote.onFetch = (_) => beforeFirstRequest ??= reads.count;
      reads.count = 0;
      await h.engine.pull();
      await h.engine.idle();
      expect(beforeFirstRequest, 1);
    });

    test('§8.2 당겨오기 한 번의 커서 읽기는 두 번이다 (요청 전 · 반영하는 트랜잭션)', () async {
      reads.count = 0;
      await h.engine.pull();
      await h.engine.idle();
      expect(reads.count, 2);
    });
  });
}
