@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 하위 할 일 접기와 새 할 일 맨 위 순서 값 (spec §4.5·§4.10, 00 §3 T1, 4A-2 계약 ITEM-132·138, A35·A42).
void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<void> seedTask(
    String id, {
    double sortOrder = 0,
    String listId = SyncHarness.inboxId,
  }) async {
    h.remote.addTask(
      serverTask(
        id: id,
        changedAt: '2026-11-10T09:00:01.000000+00:00',
        listId: listId,
        sortOrder: sortOrder,
      ),
    );
    await h.engine.pull();
    await h.engine.idle();
  }

  group('§4.5 00 §3 T1 접기 (ITEM-138)', () {
    test(
      '§4.5 접으면 로컬 행의 is_collapsed 만 바뀌고(updated_at 그대로) update_row 한 건에는 그 열 하나만 담긴다',
      () async {
        await seedTask('p');
        final before = (await h.store.getRow('tasks', 'p'))!;

        await h.engine.setTaskCollapsed('p', collapsed: true);

        final after = (await h.store.getRow('tasks', 'p'))!;
        expect(after['is_collapsed'], isTrue);
        expect(after['updated_at'], before['updated_at']);
        await h.engine.idle();
        final call = h.remote.updateCalls.single;
        expect(call.changes, {'is_collapsed': true});
      },
    );

    test('§4.5 같은 값으로 다시 접으면 아무것도 보내지 않는다', () async {
      await seedTask('p');
      await h.engine.setTaskCollapsed('p', collapsed: true);
      await h.engine.idle();
      await h.engine.setTaskCollapsed('p', collapsed: true);
      await h.engine.idle();
      expect(h.remote.updateCalls, hasLength(1));
    });

    test('§4.5 펼치면 is_collapsed 가 다시 false 가 되고 서버에도 반영된다', () async {
      await seedTask('p');
      await h.engine.setTaskCollapsed('p', collapsed: true);
      await h.engine.idle();
      await h.engine.setTaskCollapsed('p', collapsed: false);
      await h.engine.idle();
      expect(h.remote.serverTaskById('p')!['is_collapsed'], isFalse);
    });
  });

  group('§4.10 새 할 일은 목록 맨 위 (A35, Q83 4, D-20)', () {
    test(
      '§4.10 빈 목록의 첫 할 일은 sort_order 0, 다음 할 일은 가장 작은 값 − 1 (같은 트랜잭션에서 방금 넣은 것도 센다)',
      () async {
        final a = await h.engine.createTask('a', atTop: true);
        final b = await h.engine.createTask('b', atTop: true);
        expect((await h.store.getRow('tasks', a!))!['sort_order'], 0);
        expect((await h.store.getRow('tasks', b!))!['sort_order'], -1);
        await h.engine.idle();
        expect(h.remote.insertedPayloads.map((p) => p['sort_order']), [0, -1]);
      },
    );

    test('§4.10 이미 있는 줄의 가장 작은 값(1)보다 작게 정한다 (다른 목록의 값은 세지 않는다)', () async {
      h.remote.addList(
        serverList(
          id: 'l2',
          name: 'Other',
          isInbox: false,
          changedAt: '2026-11-10T08:10:00.000000+00:00',
        ),
      );
      await seedTask('x', sortOrder: 1);
      await seedTask('y', sortOrder: 2);
      await seedTask('z', sortOrder: -50, listId: 'l2');
      final id = await h.engine.createTask('new', atTop: true);
      expect((await h.store.getRow('tasks', id!))!['sort_order'], 0);
    });

    test(
      '§4.10 sort_orders 의 그 목록 보기 값이 있으면 그 값이 tasks.sort_order 를 이긴다 (값 합치기)',
      () async {
        await seedTask('x', sortOrder: 5);
        h.remote.tables['sort_orders']!.add(
          tableRow(
            'sort_orders',
            'so1',
            changedAt: '2026-11-10T09:10:00.000000+00:00',
            extra: {
              'view_key': 'list:${SyncHarness.inboxId}',
              'task_id': 'x',
              'sort_order': -3.0,
            },
          ),
        );
        await h.engine.pull();
        await h.engine.idle();
        final id = await h.engine.createTask('new', atTop: true);
        expect((await h.store.getRow('tasks', id!))!['sort_order'], -4);
      },
    );

    test('§4.10 atTop 를 끄면 sort_order 를 보내지 않는다 (서버 기본값)', () async {
      await h.engine.createTask('plain');
      await h.engine.idle();
      expect(
        h.remote.insertedPayloads.single.containsKey('sort_order'),
        isFalse,
      );
    });

    test('§4.10 완료·삭제된 줄은 맨 위 계산에 세지 않는다', () async {
      await seedTask('x', sortOrder: -9);
      await h.engine.deleteTask('x');
      final id = await h.engine.createTask('new', atTop: true);
      expect((await h.store.getRow('tasks', id!))!['sort_order'], 0);
    });
  });
}
