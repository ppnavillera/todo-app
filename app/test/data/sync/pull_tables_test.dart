@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/table_keys.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.2 당겨오기를 새 테이블 11개 + 묘비로 넓힌 것 (ITEM-100·111, A13·A14·A16).
void main() {
  late SyncHarness h;

  setUp(() => h = SyncHarness.create());
  tearDown(() => h.dispose());

  final newTables = [for (final t in localTables) if (t != 'lists' && t != 'tasks') t];

  String keyFor(String table) => table == 'plan_limits' ? 'free' : 'row-$table';

  group('00 §8.2-1 당겨오기 14개 테이블 (A13)', () {
    test('00 §8.2-1 당겨오는 테이블은 lists·tasks·새 11개·deletions 로 14개이고 읽는 순서가 그대로다', () async {
      await h.engine.pull();
      await h.engine.idle();
      expect(h.remote.fetches.map((f) => f.table).toList(), pulledTables);
      expect(pulledTables.length, 14);
    });

    for (final table in newTables) {
      test('00 §8.2-1 $table: 서버 행이 로컬에 같은 값으로 생기고 이 테이블의 커서만 움직인다', () async {
        final row = tableRow(table, keyFor(table), changedAt: '2026-11-10T09:00:01.123456+00:00', version: 3);
        h.remote.tables[table]!.add(row);
        await h.engine.pull();
        await h.engine.idle();

        final local = (await h.store.getRow(table, keyFor(table)))!;
        for (final entry in row.entries) {
          expect(local[entry.key], entry.value, reason: '$table.${entry.key}');
        }
        expect(await h.store.cursor(table), '2026-11-10T09:00:01.123456+00:00');
        for (final other in pulledTables.where((t) => t != table)) {
          expect(await h.store.cursor(other), isNull, reason: '$other 커서는 그대로');
        }
      });
    }

    test('00 §8.2-1 테이블마다 커서가 따로 저장되고(14개 키) 서로 영향이 없다', () async {
      var i = 0;
      for (final table in newTables) {
        h.remote.tables[table]!.add(tableRow(table, keyFor(table), changedAt: '2026-11-10T09:00:${(10 + i++).toString().padLeft(2, '0')}.000000+00:00'));
      }
      h.remote.addDeletion(serverDeletion(id: 'd1', changedAt: '2026-11-10T09:01:00.000000+00:00', tableName: 'tags', rowId: 'zzz'));
      await h.engine.pull();
      await h.engine.idle();
      final cursors = {for (final t in pulledTables) t: await h.store.cursor(t)};
      expect(cursors['lists'], isNull);
      expect(cursors['tasks'], isNull);
      expect(cursors['deletions'], '2026-11-10T09:01:00.000000+00:00');
      expect({for (final t in newTables) cursors[t]}.length, newTables.length, reason: '값이 서로 다르게 따로 저장');
    });

    test('00 §8.2-1 한 테이블의 읽기가 실패하면 어느 테이블도 로컬·커서가 바뀌지 않는다 (기존 규칙)', () async {
      h.remote.tables['pins']!.add(tableRow('pins', 'p1', changedAt: '2026-11-10T09:00:01.000000+00:00'));
      h.remote.tables['tags']!.add(tableRow('tags', 'g1', changedAt: '2026-11-10T09:00:02.000000+00:00'));
      h.remote.fetchErrorsByTable['tags'] = [const RemoteException.network()];
      await h.engine.pull();
      await h.engine.idle();
      expect(await h.store.allRows('pins'), isEmpty);
      expect(await h.store.allRows('tags'), isEmpty);
      expect(await h.store.cursor('pins'), isNull);
    });

    test('00 §8.2-2 쪽 크기 경계: plan_limits 도 키 plan 으로 이어 읽어 pullPageSize+1 행을 모두 받는다', () async {
      for (var i = 0; i < pullPageSize + 1; i++) {
        h.remote.tables['plan_limits']!.add(
          tableRow('plan_limits', 'p${i.toString().padLeft(4, '0')}', changedAt: '2026-11-10T09:00:00.000000+00:00'),
        );
      }
      await h.engine.pull();
      await h.engine.idle();
      expect((await h.store.allRows('plan_limits')).length, pullPageSize + 1);
      final pages = h.remote.fetches.where((f) => f.table == 'plan_limits').toList();
      expect(pages.length, 2);
      expect(pages[1].afterId, 'p${(pullPageSize - 1).toString().padLeft(4, '0')}', reason: '이어 읽기 키가 plan 값');
    });
  });

  group('00 §8.2-2 같은 행 두 번 받기·겹침 (A16, U5·U6 새 테이블)', () {
    test('00 §8.2-2 U5 새 테이블에서도 version 큰 쪽만 남는다 (낮은 version 이 늦게 와도 덮지 않는다)', () async {
      h.remote.tables['pins']!.add(tableRow('pins', 'p1', changedAt: '2026-11-10T09:00:05.000000+00:00', version: 4, extra: {'position': 7}));
      await h.engine.pull();
      await h.engine.idle();
      h.remote.tables['pins']![0] = tableRow('pins', 'p1', changedAt: '2026-11-10T09:00:06.000000+00:00', version: 3, extra: {'position': 2});
      await h.engine.pull();
      await h.engine.idle();
      expect((await h.store.getRow('pins', 'p1'))!['position'], 7);
      expect((await h.store.getRow('pins', 'p1'))!['version'], 4);
    });

    test('00 §8.2-2 U6 커밋 순서와 changed_at 순서가 달라도 겹침 시간 안의 행을 놓치지 않는다', () async {
      h.remote.tables['pins']!.add(tableRow('pins', 'p1', changedAt: '2026-11-10T09:00:10.000000+00:00'));
      await h.engine.pull();
      await h.engine.idle();
      // 늦게 커밋됐지만 changed_at 이 커서보다 2초 이르다 (겹침 5초 안).
      h.remote.tables['pins']!.add(tableRow('pins', 'late', changedAt: '2026-11-10T09:00:08.000000+00:00'));
      await h.engine.pull();
      await h.engine.idle();
      expect(await h.store.getRow('pins', 'late'), isNotNull);
      expect(pullOverlapMs, greaterThanOrEqualTo(2000));
    });

    test('00 §8.2-2 Q60 (5) 보류 중인 내 수정이 있는 행은 더 높은 version 의 서버 행이 와도 내가 바꾼 필드가 로컬에 남는다', () async {
      h.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
      h.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '원래', version: 2));
      await h.engine.pull();
      await h.engine.idle();
      h.remote.updateGate = null;
      // 보내지 못하게 막는다: 네트워크 오류.
      h.remote.updateErrors.add(const RemoteException.network());
      await h.engine.updateTask('x', {'title': '내 제목'});
      await h.engine.idle();
      // 서버에서 다른 기기가 우선순위만 올렸다 (version 3).
      h.remote.serverTaskById('x')!
        ..['priority'] = 3
        ..['version'] = 3
        ..['changed_at'] = '2026-11-10T09:05:00.000000+00:00';
      await h.engine.pull();
      await h.engine.idle();
      final local = (await h.localTask('x'))!;
      expect(local['version'], 3, reason: '서버 행이 덮었다');
      expect(local['priority'], 3);
      expect(local['title'], '내 제목', reason: '보류 수정의 변경을 서버 행 위에 다시 입혔다');
    });
  });

  group('00 §8.2-3 묘비 (A14)', () {
    final tables = [for (final t in localTables) t];
    for (final table in tables) {
      test('00 §8.2-3 deletions 의 table_name 이 $table 이면 row_id 로 로컬 행이 사라진다', () async {
        final key = keyFor(table);
        final row = tableRow(table, key, changedAt: '2026-11-10T09:00:01.000000+00:00');
        await h.store.putRow(table, row);
        expect(await h.store.getRow(table, key), isNotNull);
        h.remote.addDeletion(serverDeletion(id: 'd-$table', changedAt: '2026-11-10T09:00:02.000000+00:00', tableName: table, rowId: key));
        await h.engine.pull();
        await h.engine.idle();
        expect(await h.store.getRow(table, key), isNull);
      });
    }

    test('00 §8.2-3 로컬에 없는 행의 묘비와 모르는 테이블 이름은 넘기고 다른 행은 건드리지 않는다', () async {
      await h.store.putRow('pins', tableRow('pins', 'keep', changedAt: '2026-11-10T09:00:01.000000+00:00'));
      h.remote.addDeletion(serverDeletion(id: 'd1', changedAt: '2026-11-10T09:00:02.000000+00:00', tableName: 'pins', rowId: 'nope'));
      h.remote.addDeletion(serverDeletion(id: 'd2', changedAt: '2026-11-10T09:00:03.000000+00:00', tableName: 'profiles', rowId: 'keep'));
      h.remote.addDeletion(serverDeletion(id: 'd3', changedAt: '2026-11-10T09:00:04.000000+00:00', tableName: 'storage.objects', rowId: 'keep'));
      await h.engine.pull();
      await h.engine.idle();
      expect(await h.store.getRow('pins', 'keep'), isNotNull);
    });
  });

  group('00 §2.2 Q59 자연 키: 로컬에서 먼저 쓴 행과 서버 행의 ID 가 달라도 1행이다 (A13)', () {
    test('00 §2.2 sort_orders: 같은 (view_key, task_id) 를 로컬에서 먼저 쓴 뒤 서버의 다른 id 행을 당겨오면 로컬에 1행이고 서버 행으로 바뀐다', () async {
      await h.engine.saveSortOrders('inbox', {'t1': 5.0});
      await h.engine.idle();
      expect((await h.store.allRows('sort_orders')).length, 1);
      // 서버 행: 다른 id. 보내기 전에(오프라인으로) 서버 값을 받는 경우를 만들려고 대기열 전송을 막는다.
      h.remote.upsertErrors.add(const RemoteException.network());
      await h.engine.saveSortOrders('inbox', {'t1': 6.0});
      h.remote.tables['sort_orders']!.clear();
      h.remote.tables['sort_orders']!.add(tableRow('sort_orders', 'server-id', changedAt: '2026-11-10T09:00:05.000000+00:00', version: 2, extra: {'view_key': 'inbox', 'task_id': 't1', 'sort_order': 1.0}));
      await h.engine.pull();
      await h.engine.idle();
      final rows = await h.store.allRows('sort_orders');
      expect(rows.length, 1);
      expect(rows.single['id'], 'server-id');
      expect(rows.single['sort_order'], 6.0, reason: '보류 중인 내 수정(upsert)을 서버 행 위에 다시 입혔다 (Q60 (5))');
      final pending = (await h.store.queueEntries()).single;
      expect(pending.rowIds, ['server-id'], reason: '자연 키로 upsert 하는 항목은 남고 대상 행 ID 만 서버 행으로 옮겨진다');
    });

    test('00 §2.2 tags: 이름을 소문자로 바꾼 값이 같으면(Work·work) 서버 행으로 바뀌어 1행이다', () async {
      await h.engine.createRow('tags', {'name': 'Work', 'color': null, 'sort_order': 0.0});
      await h.engine.idle();
      h.remote.tables['tags']!.clear(); // 서버가 아직 모르는 상태에서
      await h.engine.createRow('tags', {'name': 'Home', 'color': null, 'sort_order': 0.0});
      h.remote.insertRowErrors.add(const RemoteException.network());
      h.remote.tables['tags']!.add(tableRow('tags', 'srv-tag', changedAt: '2026-11-10T09:00:05.000000+00:00', extra: {'name': 'work'}));
      await h.engine.pull();
      await h.engine.idle();
      final names = [for (final r in await h.store.allRows('tags')) (r['name']! as String).toLowerCase()]..sort();
      expect(names, ['home', 'work']);
      expect((await h.store.getRow('tags', 'srv-tag'))!['name'], 'work');
    });

    test('00 §2.2 user_settings·entitlements: 사용자당 한 행이라 서버의 다른 id 행이 오면 한 행으로 남는다', () async {
      for (final table in ['user_settings', 'entitlements']) {
        await h.store.putRow(table, tableRow(table, 'local-$table', changedAt: '2026-11-10T08:00:00.000000+00:00'));
        h.remote.tables[table]!.add(tableRow(table, 'server-$table', changedAt: '2026-11-10T09:00:05.000000+00:00', version: 2));
      }
      await h.engine.pull();
      await h.engine.idle();
      for (final table in ['user_settings', 'entitlements']) {
        final rows = await h.store.allRows(table);
        expect(rows.length, 1, reason: table);
        expect(rows.single['id'], 'server-$table');
      }
    });
  });
}
