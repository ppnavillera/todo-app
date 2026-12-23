@TestOn('vm')
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 로컬 DB 에 실제로 간 DELETE 문장을 모은다.
class _DeleteRecorder extends QueryInterceptor {
  final List<String> deletes = [];

  void _record(String statement) {
    if (statement.startsWith('DELETE FROM')) {
      deletes.add(statement);
    }
  }

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _record(statement);
    return executor.runDelete(statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _record(statement);
    return executor.runUpdate(statement, args);
  }

  int countFor(String table) =>
      deletes.where((s) => s.startsWith('DELETE FROM $table ')).length;
}

void main() {
  late _DeleteRecorder recorder;
  late SyncHarness h;

  setUp(() async {
    recorder = _DeleteRecorder();
    h = SyncHarness.create(
      store: DriftLocalStore(
        AppDatabase(NativeDatabase.memory().interceptWith(recorder)),
      ),
    );
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<void> pull() async {
    await h.engine.pull();
    await h.engine.idle();
  }

  test('00 §8.2-3 묘비는 한 행씩이 아니라 표마다 묶어서 지운다 (이미 쓰던 기기)', () async {
    const stamp = '2026-11-10T09:00:01.000000+00:00';
    for (var i = 0; i < 40; i++) {
      h.remote.addTask(serverTask(id: 'gone-$i', changedAt: stamp));
    }
    h.remote.addTask(serverTask(id: 'kept', changedAt: stamp));
    for (var i = 0; i < 3; i++) {
      h.remote.addList(
        serverList(
          id: 'gone-list-$i',
          changedAt: stamp,
          name: '지울 목록 $i',
          isInbox: false,
        ),
      );
    }
    await pull();
    expect((await h.localTasks()).length, 41);

    // 두 표의 묘비가 changed_at 순서로 섞여 온다.
    const later = '2026-11-10T09:00:10.000000+00:00';
    for (var i = 0; i < 40; i++) {
      h.remote.addDeletion(
        serverDeletion(
          id: 'dt-${'$i'.padLeft(2, '0')}',
          changedAt: later,
          tableName: 'tasks',
          rowId: 'gone-$i',
        ),
      );
    }
    for (var i = 0; i < 3; i++) {
      h.remote.addDeletion(
        serverDeletion(
          id: 'dt-${'$i'.padLeft(2, '0')}-l',
          changedAt: later,
          tableName: 'lists',
          rowId: 'gone-list-$i',
        ),
      );
    }
    recorder.deletes.clear();
    await pull();

    expect((await h.localTasks()).map((r) => r['id']), ['kept']);
    expect((await h.store.allRows('lists')).map((r) => r['id']), [
      SyncHarness.inboxId,
    ]);
    expect(recorder.countFor('tasks'), 1, reason: 'tasks 묘비 40건은 DELETE 한 문장');
    expect(recorder.countFor('lists'), 1, reason: 'lists 묘비 3건은 DELETE 한 문장');
  });

  test('00 §8.2-3 묶음 상한을 넘는 묘비는 나눠 지우고 하나도 남지 않는다', () async {
    const stamp = '2026-11-10T09:00:01.000000+00:00';
    final count = deletionBatchSize * 2 + 1;
    for (var i = 0; i < count; i++) {
      h.remote.addTask(serverTask(id: 'gone-$i', changedAt: stamp));
    }
    h.remote.addTask(serverTask(id: 'kept', changedAt: stamp));
    await pull();
    expect((await h.localTasks()).length, count + 1);

    const later = '2026-11-10T09:00:10.000000+00:00';
    for (var i = 0; i < count; i++) {
      h.remote.addDeletion(
        serverDeletion(
          id: 'dt-${'$i'.padLeft(5, '0')}',
          changedAt: later,
          tableName: 'tasks',
          rowId: 'gone-$i',
        ),
      );
    }
    recorder.deletes.clear();
    await pull();

    expect((await h.localTasks()).map((r) => r['id']), ['kept']);
    expect(recorder.countFor('tasks'), 3, reason: '상한 2개 분량 + 1건');
  });

  test('00 §8.2-3 묶어 지워도 그 표의 관찰 스트림이 새 목록을 낸다 (빈 목록·없는 ID 는 문제없다)', () async {
    h.remote.addTask(
      serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00'),
    );
    await pull();
    final seen = <int>[];
    final sub = h.store
        .watchRows('tasks')
        .listen((rows) => seen.add(rows.length));
    await pumpEventQueue();

    recorder.deletes.clear();
    await h.store.deleteRows('tasks', const []);
    expect(recorder.deletes, isEmpty);
    await h.store.deleteRows('tasks', ['never-had', 'x']);
    await pumpEventQueue();

    expect(seen, [1, 0]);
    await sub.cancel();
  });
}
