@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 정렬·그룹·완료 보이기 저장과 끌어 놓은 순서 저장 (spec §5.11.9·§4.10·§4.12, 00 §2.2·§5.3·§8.1·§8.3, 4A-2 계약 K1·A40·A41).
void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<void> seedSettings(Map<String, Object?> data) async {
    h.remote.tables['user_settings']!.add(
      tableRow('user_settings', 's1', changedAt: '2026-11-10T08:00:09.000000+00:00', extra: {'data': data}),
    );
    await h.engine.pull();
    await h.engine.idle();
  }

  group('§5.11.9 K1 일반 목록의 정렬·그룹·방향은 lists 열에 저장한다', () {
    test('§5.11.9 A40 setListViewSettings: 로컬 행에 바로 쓰고 update_row 한 건에 세 열이 담긴다 (저장 문자열은 N4)', () async {
      final write = viewSettingsWriteOf(
        MenuTarget.inbox,
        MenuInputs(
          lists: [
            MenuListRow(id: SyncHarness.inboxId, name: 'x', isInbox: true, createdAt: '2026-11-10T08:00:00.000000+00:00'),
          ],
          today: DateTime.utc(2026, 11, 10),
        ),
        const ListViewSettings(group: SortKey.none, sort: SortKey.priority, descending: true),
      )!;

      await h.engine.setListViewSettings(write.listId!, groupBy: write.groupBy, sortBy: write.sortBy, sortDir: write.sortDir);

      final row = (await h.store.getRow('lists', SyncHarness.inboxId))!;
      expect([row['group_by'], row['sort_by'], row['sort_dir']], ['none', 'priority', 'desc']);
      await h.engine.idle();
      final call = h.remote.updateCalls.single;
      expect(call.table, 'lists');
      expect(call.changes, {'sort_by': 'priority', 'sort_dir': 'desc'}, reason: '바뀐 열만 보낸다 (group_by 는 이미 none)');
    });

    test('§5.11.9 A40 다른 목록은 그대로다', () async {
      h.remote.addList(listRow('w', 'Work'));
      await h.engine.pull();
      await h.engine.idle();
      await h.engine.setListViewSettings(SyncHarness.inboxId, groupBy: 'none', sortBy: 'priority', sortDir: 'desc');
      await h.engine.idle();
      final other = (await h.store.getRow('lists', 'w'))!;
      expect(other['sort_by'], isNot('priority'));
    });

    test('§5.11.9 같은 값을 다시 저장하면 아무것도 보내지 않는다', () async {
      await h.engine.setListViewSettings(SyncHarness.inboxId, groupBy: 'none', sortBy: 'priority', sortDir: 'desc');
      await h.engine.idle();
      await h.engine.setListViewSettings(SyncHarness.inboxId, groupBy: 'none', sortBy: 'priority', sortDir: 'desc');
      await h.engine.idle();
      expect(h.remote.updateCalls, hasLength(1));
    });
  });

  group('§4.12 K1 (가) 그 밖의 보기는 user_settings.data.listView.views 에 저장한다', () {
    test('§4.12 A40 setViewSettings: 다른 설정 키·다른 보기 항목은 그대로 두고 그 보기 항목만 바꾼다', () async {
      await seedSettings({
        'smartListVisibility': {'week': 'show'},
        'listView': {
          'views': {
            'smart:all': {'groupBy': 'list', 'sortBy': 'title', 'sortDir': 'asc'},
          },
        },
      });

      await h.engine.setViewSettings('smart:today', groupBy: 'priority', sortBy: 'dueDate', sortDir: 'desc');

      final data = (await h.store.getRow('user_settings', 's1'))!['data']! as Map;
      expect(data['smartListVisibility'], {'week': 'show'});
      final views = (data['listView']! as Map)['views']! as Map;
      expect(views['smart:all'], {'groupBy': 'list', 'sortBy': 'title', 'sortDir': 'asc'});
      expect(views['smart:today'], {'groupBy': 'priority', 'sortBy': 'dueDate', 'sortDir': 'desc'});
      await h.engine.idle();
      expect(h.remote.updateCalls.single.table, 'user_settings');
    });

    test('§4.12 A40 listView 가 아직 없어도 만든다 (태그·폴더 보기 키는 ID)', () async {
      await seedSettings({'smartListVisibility': {}});

      await h.engine.setViewSettings('tag:t1', groupBy: 'list', sortBy: 'priority', sortDir: 'desc');
      await h.engine.setViewSettings('group:g1', groupBy: 'list', sortBy: 'title', sortDir: 'asc');

      final data = (await h.store.getRow('user_settings', 's1'))!['data']! as Map;
      final views = (data['listView']! as Map)['views']! as Map;
      expect(views.keys, containsAll(['tag:t1', 'group:g1']));
    });

    test('§4.12 Q87 setShowCompleted: data.showCompleted 만 바꾼다', () async {
      await seedSettings({'smartListVisibility': {'week': 'show'}});

      await h.engine.setShowCompleted(show: false);

      final data = (await h.store.getRow('user_settings', 's1'))!['data']! as Map;
      expect(data['showCompleted'], false);
      expect(data['smartListVisibility'], {'week': 'show'});
    });

    test('§4.12 서버 설정 행이 아직 로컬에 없으면 새로 넣는 쓰기로 보낸다', () async {
      await h.engine.setViewSettings('smart:today', groupBy: 'none', sortBy: 'title', sortDir: 'asc');
      final rows = await h.store.allRows('user_settings');
      expect(rows, hasLength(1));
      expect(((rows.single['data']! as Map)['listView']! as Map)['views'], isNotEmpty);
    });
  });

  group('§4.10 00 §5.3 끌어 놓은 순서는 sort_orders 한 요청으로 저장한다 (A41)', () {
    test('§4.10 saveSortOrders(list:{id}): 여러 행이 upsert 한 번으로 가고 view_key 는 list:{id}', () async {
      for (final id in ['a', 'b', 'c']) {
        h.remote.addTask(serverTask(id: id, changedAt: '2026-11-10T09:00:01.000000+00:00', listId: SyncHarness.inboxId, sortOrder: 0));
      }
      await h.engine.pull();
      await h.engine.idle();
      final values = sortOrdersAfterDrop(
        input: MenuInputs(
          lists: const [],
          today: DateTime.utc(2026, 11, 10),
          tasks: [
            for (final id in ['a', 'b', 'c'])
              MenuTaskRow(id: id, listId: SyncHarness.inboxId, title: id, createdAt: '2026-11-10T09:00:00.000000+00:00', modifiedAt: '2026-11-10T09:00:00.000000+00:00'),
          ],
        ),
        siblingIdsInNewOrder: ['c', 'a', 'b'],
        movedId: 'c',
        visibleIds: ['a', 'b', 'c'],
      );

      await h.engine.saveSortOrders(listViewKey(SyncHarness.inboxId), values);
      await h.engine.idle();

      final call = h.remote.upsertCallsLog.single;
      expect(call.table, 'sort_orders');
      expect(call.rows, hasLength(3), reason: '보이는 줄 전부가 한 요청이다 (값이 모두 같아 다시 매긴다)');
      expect({for (final r in call.rows) r['view_key']}, {'list:${SyncHarness.inboxId}'});
      final byTask = {for (final r in call.rows) r['task_id']: r['sort_order']};
      expect(byTask, {'c': 1.0, 'a': 2.0, 'b': 3.0});
    });
  });
}
