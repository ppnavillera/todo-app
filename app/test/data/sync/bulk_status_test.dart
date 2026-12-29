import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/task_actions.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';

/// 선택 모드의 일괄 동작 (§5.11.6, 00 §8.3, 6A D9~D11·결A14, A31~A34·A37·A111).
void main() {
  late ConflictBed bed;
  late TaskActions actions;

  Future<void> start({
    int count = 3,
    Map<String, Map<String, Object?>> extra = const {},
  }) async {
    bed = await ConflictBed.start(kind: 'text');
    for (var i = 0; i < count; i++) {
      bed.h.remote.addTask(
        serverTask(id: 't$i', changedAt: ConflictBed.at, title: 't$i'),
      );
    }
    for (final entry in extra.entries) {
      bed.h.remote.addTask({
        ...serverTask(id: entry.key, changedAt: ConflictBed.at),
        ...entry.value,
      });
    }
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    actions = TaskActions(
      engine: bed.h.engine,
      store: bed.h.store,
      clock: bed.h.clock,
      scheduler: bed.h.scheduler,
      track: (_) {},
    );
  }

  tearDown(() async {
    actions.close();
    await bed.dispose();
  });

  Object? server(String id, String field) => bed.serverValue('tasks', id, field);
  Future<Object?> local(String id, String field) async =>
      (await bed.h.localTask(id))![field];

  Future<void> offline() async {
    bed.h.remote.rpcErrors.add(const RemoteException.network());
    bed.h.remote.updateErrors.add(const RemoteException.network());
  }

  Future<void> online() async {
    bed.h.remote.rpcErrors.clear();
    bed.h.remote.updateErrors.clear();
    await bed.online();
    await bed.online();
  }

  List<int?> bulkCounts() => [
    for (final n in bed.notices)
      if (n.kind == SyncNoticeKind.bulkFailed) n.count,
  ];

  test('§5.11.6 결A14 100개 일괄 완료에서 남이 고친 셋만 남고 실패 개수를 다 보낸 뒤 한 번 알린다', () async {
    await start(count: 100);
    final ids = [for (var i = 0; i < 100; i++) 't$i'];
    await offline();
    await actions.toggleStatus(ids);
    await bed.h.engine.idle();
    expect(bulkCounts(), isEmpty, reason: '아직 다 보내지 않았다');
    for (final id in ['t3', 't50', 't99']) {
      bed.other('tasks', id, {'title': '남 $id'});
    }
    await online();
    for (final id in ids) {
      final failed = const {'t3', 't50', 't99'}.contains(id);
      expect(server(id, 'status'), failed ? 'open' : 'completed', reason: id);
      expect(await local(id, 'status'), server(id, 'status'), reason: id);
    }
    expect(bulkCounts(), [3]);
    expect(bed.notices.last.kind, SyncNoticeKind.bulkFailed);
    expect(await bed.h.store.queueEntries(), isEmpty);
  });

  test('§5.11.6 결A14 모두 성공하면 실패 안내가 없다', () async {
    await start();
    await actions.toggleStatus(['t0', 't1', 't2']);
    await online();
    expect(server('t2', 'status'), 'completed');
    expect(bulkCounts(), isEmpty);
    expect(bed.notices, isEmpty);
  });

  test('§5.11.10 A111 끊긴 채 일괄 완료하고 날이 바뀌어 보내도 완료 시각은 누른 때다', () async {
    await start();
    await offline();
    await actions.toggleStatus(['t0', 't1']);
    final pressed = await local('t0', 'completed_at');
    bed.h.clock.advance(const Duration(days: 1));
    await online();
    expect(server('t0', 'completed_at'), pressed);
    expect(server('t1', 'completed_at'), pressed);
  });

  test('§5.11.6 A32 섞어 고르면 각각 뒤집고, ↶ 는 직전 상태와 원래 완료 시각으로 돌린다', () async {
    const at = '2026-11-01T00:00:00.000000+00:00';
    await start(
      extra: {
        'd': {'status': 'completed', 'completed_at': at},
        'a': {'status': 'abandoned', 'completed_at': at},
      },
    );
    await actions.toggleStatus(['t0', 't1', 'd', 'a']);
    await online();
    expect([server('t0', 'status'), server('t1', 'status')], [
      'completed',
      'completed',
    ]);
    expect([server('d', 'status'), server('a', 'status')], ['open', 'open']);
    expect(actions.canUndo, isTrue);
    await actions.undo();
    await online();
    expect([server('t0', 'status'), server('t1', 'status')], ['open', 'open']);
    expect(server('d', 'status'), 'completed');
    expect(server('d', 'completed_at'), at);
    expect(server('a', 'status'), 'abandoned');
    expect(server('a', 'completed_at'), at);
    expect(bed.notices, isEmpty);
  });

  test('§5.11.6 A31 끊긴 채 부모와 하위를 함께 완료하고 ↶ 하면 모두 미완료이고 안내가 없다', () async {
    await start(
      extra: {
        'p': {},
        'c': {'parent_id': 'p'},
        'g': {'parent_id': 'c'},
      },
    );
    await offline();
    await actions.toggleStatus(['p', 'c']);
    for (final id in ['p', 'c', 'g']) {
      expect(await local(id, 'status'), 'completed', reason: id);
    }
    await actions.undo();
    await online();
    expect(server('p', 'status'), 'open');
    expect(server('c', 'status'), 'open');
    // 고르지 않은 손자는 함께 닫힌 채 남는다 (Q85).
    expect(server('g', 'status'), 'completed');
    for (final id in ['p', 'c', 'g']) {
      expect(await local(id, 'status'), server(id, 'status'), reason: id);
    }
    expect(bed.notices, isEmpty);
  });

  test('§5.11.6 결A14 ↶ 는 실패한 것을 빼고 되돌린다 (남의 포기는 그대로)', () async {
    await start();
    await offline();
    await actions.toggleStatus(['t0', 't1', 't2']);
    bed.other('tasks', 't1', {'status': 'abandoned'});
    await online();
    expect(server('t1', 'status'), 'abandoned');
    await actions.undo();
    await online();
    expect(server('t0', 'status'), 'open');
    expect(server('t2', 'status'), 'open');
    expect(server('t1', 'status'), 'abandoned');
    expect(bulkCounts(), [1]);
  });

  test('§5.11.6 6A V5 반복 할 일은 그대로 두고 센다. 보통 할 일은 완료한다', () async {
    await start(
      extra: {
        'r': {
          'repeat_rule': 'RRULE:FREQ=DAILY',
          'start_local': '2026-11-10T00:00',
          'is_all_day': true,
        },
      },
    );
    final result = await actions.toggleStatus(['t0', 'r']);
    await online();
    expect(result, 1);
    expect(server('t0', 'status'), 'completed');
    expect(server('r', 'status'), 'open');
    expect(server('r', 'version'), 1);
    expect(bulkCounts(), isEmpty);
    await actions.undo();
    await online();
    expect(server('t0', 'status'), 'open');
  });

  test('§5.11.6 6A V5 반복만 고르면 아무것도 바뀌지 않고 ↶ 도 없다', () async {
    await start(
      extra: {
        'r': {
          'repeat_rule': 'RRULE:FREQ=DAILY',
          'start_local': '2026-11-10T00:00',
          'is_all_day': true,
        },
      },
    );
    expect(await actions.toggleStatus(['r']), 1);
    expect(actions.canUndo, isFalse);
    expect(await bed.h.store.queueEntries(), isEmpty);
  });

  test('§5.11.7 삭제 대기 중인 것과 그 하위는 일괄 동작이 건드리지 않는다', () async {
    await start(
      extra: {
        'p': {},
        'c': {'parent_id': 'p'},
      },
    );
    await actions.delete(['p']);
    await actions.toggleStatus(['p', 'c', 't0']);
    await actions.move(['p', 'c'], 'list-other');
    await online();
    expect(await local('p', 'status'), 'open');
    expect(await local('c', 'status'), 'open');
    expect(await local('t0', 'status'), 'completed');
  });

  test('§5.11.6 결A14 실패 개수는 고른 것만 센다 (함께 닫는 하위는 세지 않는다)', () async {
    await start(
      extra: {
        'p': {},
        'c': {'parent_id': 'p'},
        'g': {'parent_id': 'c'},
      },
    );
    await offline();
    await actions.toggleStatus(['p', 't0']);
    bed.other('tasks', 'p', {'title': '남p'});
    await online();
    expect(server('p', 'status'), 'open');
    expect(bulkCounts(), [1]);
  });

  group('§5.11.11 선택 이동', () {
    void otherList() => bed.h.remote.addList(
      listRow('list-other', '다른 목록'),
    );

    test('A34 고른 것과 그 하위가 대상 목록으로 가고, 남이 목록을 바꾼 것은 센다', () async {
      await start(
        extra: {
          'p': {},
          'c': {'parent_id': 'p'},
        },
      );
      otherList();
      bed.h.remote.addList(
        listRow('list-third', '셋째 목록'),
      );
      await bed.h.engine.pull();
      await bed.h.engine.idle();
      await offline();
      await actions.move(['p', 't0', 't1'], 'list-other');
      bed.other('tasks', 't1', {'list_id': 'list-third'});
      await online();
      for (final id in ['p', 'c', 't0']) {
        expect(server(id, 'list_id'), 'list-other', reason: id);
        expect(await local(id, 'list_id'), 'list-other', reason: id);
      }
      expect(server('t1', 'list_id'), 'list-third');
      expect(await local('t1', 'list_id'), 'list-third');
      expect(bulkCounts(), [1]);
    });

    test('목록 한도에 걸리면 하나도 옮기지 않는다', () async {
      await start();
      otherList();
      bed.h.remote.tables['plan_limits']!.addAll([
        tableRow(
          'plan_limits',
          'free',
          changedAt: ConflictBed.at,
          extra: {'max_tasks_per_list': 2},
        ),
        tableRow(
          'plan_limits',
          'pro',
          changedAt: ConflictBed.at,
          extra: {'max_tasks_per_list': 2},
        ),
      ]);
      await bed.h.engine.pull();
      await bed.h.engine.idle();
      final result = await actions.move(['t0', 't1', 't2'], 'list-other');
      expect(result, MoveResult.limitReached);
      expect(await bed.h.store.queueEntries(), isEmpty);
    });
  });

  test('§5.11.7 6A 겹친 삭제 준비: 먼저 끝난 쪽이 뒤의 표시를 풀지 않는다', () async {
    await start();
    final gates = <int, Completer<bool>>{};
    actions.addDeleteCloser((ids) {
      final gate = gates[ids.length] = Completer<bool>();
      return gate.future;
    });
    bool pending(String id) => actions.isPendingDelete(id, (_) => null);
    final one = actions.delete(['t0']);
    final two = actions.delete(['t0', 't1']);
    gates[1]!.complete(false); // [t0] 은 그만둔다
    await one;
    expect(pending('t0'), isTrue);
    expect(pending('t1'), isTrue);
    gates[2]!.complete(false);
    await two;
    expect(pending('t0'), isFalse);
    expect(pending('t1'), isFalse);
  });
}
