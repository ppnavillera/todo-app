@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/sync/timestamps.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<void> pull() async {
    await h.engine.pull();
    await h.engine.idle();
  }

  group('00 §8.2-3 묘비 받기 (U7) — deletions 를 당겨 로컬에서 그 행을 지운다', () {
    test('§8.2-3 U7 deletions 가 tasks 행 X 를 가리키면 로컬 X 가 지워진다', () async {
      h.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00'));
      h.remote.addTask(serverTask(id: 'y', changedAt: '2026-11-10T09:00:01.000000+00:00'));
      await pull();
      expect(await h.localTask('x'), isNotNull);

      h.remote.addDeletion(
        serverDeletion(id: 'd1', changedAt: '2026-11-10T09:00:05.000000+00:00', tableName: 'tasks', rowId: 'x'),
      );
      await pull();
      expect(await h.localTask('x'), isNull);
      expect(await h.localTask('y'), isNotNull, reason: '다른 행은 그대로');
    });

    test('§8.2-3 U7 lists 행도 같다', () async {
      h.remote.addList(serverList(id: 'l2', changedAt: '2026-11-10T09:00:01.000000+00:00', name: '지울 목록', isInbox: false));
      await pull();
      expect(await h.store.getRow('lists', 'l2'), isNotNull);
      h.remote.addDeletion(
        serverDeletion(id: 'd1', changedAt: '2026-11-10T09:00:05.000000+00:00', tableName: 'lists', rowId: 'l2'),
      );
      await pull();
      expect(await h.store.getRow('lists', 'l2'), isNull);
      expect(await h.store.getRow('lists', 'list-inbox'), isNotNull);
    });

    test('§8.2-3 U7 로컬에 없는 행의 묘비는 오류 없이 넘기고 묘비 커서는 앞으로 간다', () async {
      h.remote.addDeletion(
        serverDeletion(id: 'd1', changedAt: '2026-11-10T09:00:05.000000+00:00', tableName: 'tasks', rowId: 'never-had'),
      );
      await pull();
      expect(await h.store.cursor('deletions'), '2026-11-10T09:00:05.000000+00:00');
    });

    test('§8.2-3 U7 1T 에 로컬 테이블이 없는 table_name(checklist_items)은 오류 없이 넘기고 커서는 앞으로 간다', () async {
      h.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00'));
      h.remote.addDeletion(
        serverDeletion(id: 'd1', changedAt: '2026-11-10T09:00:06.000000+00:00', tableName: 'checklist_items', rowId: 'x'),
      );
      await pull();
      expect(await h.localTask('x'), isNotNull, reason: '같은 row_id 라도 다른 테이블의 묘비는 tasks 를 지우지 않는다');
      expect(await h.store.cursor('deletions'), '2026-11-10T09:00:06.000000+00:00');
    });

    test('§8.2-3 U7 묘비 읽기도 커서 − 겹침 시간(5초)을 하한으로 쓴다', () async {
      h.remote.addDeletion(
        serverDeletion(id: 'd1', changedAt: '2026-11-10T09:00:20.000000+00:00', tableName: 'tasks', rowId: 'a'),
      );
      await pull();
      h.remote.fetches.clear();
      await pull();
      final request = h.remote.fetches.firstWhere((f) => f.table == 'deletions');
      expect(request.changedAfter, pullLowerBound('2026-11-10T09:00:20.000000+00:00', overlapMs: pullOverlapMs));
      expect(request.changedAfter, '2026-11-10T09:00:15.000000Z');
    });

    test('§8.2-3 U7 겹쳐 읽어 묘비를 두 번 받아도 문제없다', () async {
      h.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00'));
      await pull();
      h.remote.addDeletion(
        serverDeletion(id: 'd1', changedAt: '2026-11-10T09:00:05.000000+00:00', tableName: 'tasks', rowId: 'x'),
      );
      await pull();
      await pull();
      expect(await h.localTask('x'), isNull);
    });
  });

  group('00 §8.2-4 삭제 표시는 따로 처리하지 않는다', () {
    test('§8.2-4 U7 삭제 표시(deleted_at)가 켜진 tasks 행은 정상 행으로 받아 deleted_at 이 켜진 채 남는다', () async {
      h.remote.addTask(
        serverTask(id: 'trashed', changedAt: '2026-11-10T09:00:01.000000+00:00', deletedAt: '2026-11-10T09:00:00.500000+00:00'),
      );
      await pull();
      final row = (await h.localTask('trashed'))!;
      expect(row['deleted_at'], '2026-11-10T09:00:00.500000+00:00');
      expect(parseTimestampMicros(row['changed_at']! as String), isPositive);
    });
  });
}
