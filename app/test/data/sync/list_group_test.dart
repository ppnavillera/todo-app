@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 폴더(`list_groups`)·목록 만들기·보관·지우기 (spec §4.3, 00 §8.4·§2.2, 4A-2 계약 ITEM-124·126~128, A27·A29~A31).
void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<void> seedList(String id, {String name = 'Work'}) async {
    h.remote.addList(serverList(id: id, name: name, isInbox: false, changedAt: '2026-11-10T08:10:00.000000+00:00'));
    await h.engine.pull();
    await h.engine.idle();
  }

  group('§4.3 00 §8.4 폴더: 만들기·이름 바꾸기·지우기', () {
    test('§4.3 폴더를 만들면 로컬에 먼저 보이고 insert_row 한 건, 폴더에는 부모 열이 없다 (폴더 안 폴더 없음)', () async {
      final id = await h.engine.createListGroup('  Project ');
      final row = (await h.store.getRow('list_groups', id))!;
      expect(row['name'], 'Project', reason: '앞뒤 공백을 지운다');
      expect(row.containsKey('group_id'), isFalse);
      expect(row.containsKey('parent_id'), isFalse);
      await h.engine.idle();
      expect(h.remote.insertedRows.where((e) => e.table == 'list_groups').map((e) => e.row['name']), ['Project']);
    });

    test('§4.3 폴더 이름 바꾸기는 update_row 로 나가고 서버 행 이름이 바뀐다', () async {
      final id = await h.engine.createListGroup('Project');
      await h.engine.idle();
      await h.engine.renameListGroup(id, '프로젝트');
      expect((await h.store.getRow('list_groups', id))!['name'], '프로젝트');
      await h.engine.idle();
      expect(h.remote.tables['list_groups']!.single['name'], '프로젝트');
    });

    test('00 §8.4 A31 폴더를 지우면 안의 목록은 폴더 밖에 남고 group_id 가 비며 삭제 요청이 서버로 간다', () async {
      await seedList('l1');
      await seedList('l2', name: 'Personal');
      final g = await h.engine.createListGroup('Project');
      await h.engine.idle();
      await h.engine.updateRow('lists', 'l1', {'group_id': g});
      await h.engine.updateRow('lists', 'l2', {'group_id': g});
      await h.engine.idle();
      expect((await h.store.getRow('lists', 'l1'))!['group_id'], g);

      await h.engine.deleteListGroup(g);

      expect(await h.store.getRow('list_groups', g), isNull);
      expect((await h.store.getRow('lists', 'l1'))!['group_id'], isNull);
      expect((await h.store.getRow('lists', 'l2'))!['group_id'], isNull);
      expect(await h.store.getRow('lists', 'l1'), isNotNull, reason: '목록은 남는다');
      await h.engine.idle();
      expect(h.remote.deleteCalls.map((c) => (c.table, c.id)), [('list_groups', g)]);
    });
  });

  group('§4.2 ITEM-124 목록 만들기 (이름·색·폴더·스마트 목록 표시만 보낸다)', () {
    test('§4.2 A27 색·폴더·smart_list_mode 가 행에 있고 정렬 열(sort_by·group_by·sort_dir)은 보내지 않아 서버 기본값을 쓴다', () async {
      final g = await h.engine.createListGroup('Project');
      final id = await h.engine.createListWith(name: ' Work ', color: '#FF6161', groupId: g);
      await h.engine.idle();

      final sent = h.remote.insertedRows.lastWhere((e) => e.table == 'lists').row;
      expect(sent['name'], 'Work');
      expect(sent['color'], '#FF6161');
      expect(sent['group_id'], g);
      expect(sent['smart_list_mode'], 1);
      for (final column in ['sort_by', 'group_by', 'sort_dir', 'view_mode', 'is_closed', 'is_inbox']) {
        expect(sent.containsKey(column), isFalse, reason: column);
      }
      expect((await h.store.getRow('lists', id))!['color'], '#FF6161');
    });

    test('§4.2 색 「없음」·폴더 없음이면 color·group_id 열을 보내지 않는다', () async {
      await h.engine.createListWith(name: '빈 목록');
      await h.engine.idle();
      final sent = h.remote.insertedRows.lastWhere((e) => e.table == 'lists').row;
      expect(sent.containsKey('color'), isFalse);
      expect(sent.containsKey('group_id'), isFalse);
    });

    test('§4.2 A34 「표시하지 않음」(3)·「모든 작업」(1) 저장', () async {
      final id = await h.engine.createListWith(name: 'A', smartListMode: 3);
      await h.engine.idle();
      expect(h.remote.tables['lists']!.firstWhere((r) => r['id'] == id)['smart_list_mode'], 3);
      await h.engine.updateRow('lists', id, {'smart_list_mode': 1});
      await h.engine.idle();
      expect(h.remote.tables['lists']!.firstWhere((r) => r['id'] == id)['smart_list_mode'], 1);
    });
  });

  group('§5.11.12 ITEM-126·127 보관·삭제', () {
    test('§5.11.12 A29 보관은 is_closed 를 켠다 (목록 행은 그대로 남는다)', () async {
      await seedList('l1');
      await h.engine.archiveList('l1');
      expect((await h.store.getRow('lists', 'l1'))!['is_closed'], isTrue);
      await h.engine.idle();
      expect(h.remote.tables['lists']!.firstWhere((r) => r['id'] == 'l1')['is_closed'], isTrue);
    });

    test('R7 A30 목록을 지우면 안의 할 일은 부모 연결이 끊긴 채 휴지통으로 가고 목록 행은 지워진다 (받은편지함에 안 생긴다)', () async {
      await seedList('l1');
      h.remote.addTask(serverTask(id: 'p', listId: 'l1', changedAt: '2026-11-10T08:11:00.000000+00:00'));
      h.remote.addTask({...serverTask(id: 'c', listId: 'l1', changedAt: '2026-11-10T08:11:01.000000+00:00'), 'parent_id': 'p'});
      h.remote.addTask(serverTask(id: 'other', listId: 'list-inbox', changedAt: '2026-11-10T08:11:02.000000+00:00'));
      await h.engine.pull();
      await h.engine.idle();

      await h.engine.deleteList('l1');

      expect(await h.store.getRow('lists', 'l1'), isNull);
      final c = (await h.store.getRow('tasks', 'c'))!;
      expect(c['parent_id'], isNull);
      expect(c['deleted_at'], isNotNull);
      expect((await h.store.getRow('tasks', 'p'))!['deleted_at'], isNotNull);
      expect((await h.store.getRow('tasks', 'c'))!['list_id'], 'l1', reason: '받은편지함으로 옮기지 않는다');
      expect((await h.store.getRow('tasks', 'other'))!['deleted_at'], isNull);
      await h.engine.idle();
      expect(h.remote.rpcCalls.map((r) => r.name), contains('delete_list'));
      expect(h.remote.rpcCalls.firstWhere((r) => r.name == 'delete_list').args['p_list_id'], 'l1');
    });

    test('§5.11.12 받은편지함은 지우지 않는다 (요청도 나가지 않는다)', () async {
      await h.engine.deleteList('list-inbox');
      await h.engine.idle();
      expect(await h.store.getRow('lists', 'list-inbox'), isNotNull);
      expect(h.remote.rpcCalls.where((r) => r.name == 'delete_list'), isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
    });
  });
}
