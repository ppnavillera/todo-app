@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/fake_remote.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 서버가 거절한 쓰기 (00 §8.3, 3C 후속 — 계약 `sprint-3C-fix-sync.md` 2.4~2.6·3·4).
/// 고치기 전 실패 로그: `harness/checks/artifacts/sprint-3C-fix-h1-h2-d2-before.log`.

const old = '2026-11-10T08:00:00.000000+00:00';

const _rlsError = RemoteException(
  status: 403,
  code: '42501',
  message: 'new row violates row-level security policy',
);

/// 서버의 RLS(42501)·외래 참조를 흉내 낸다.
class RlsRemote extends FakeRemote {
  RlsRemote(super.clock) : super(userId: 'user-a');

  /// 다른 계정의 토큰: 내 행이 하나도 보이지 않는다.
  bool foreignSession = false;

  static const _rls = _rlsError;

  bool _missingList(Object? id) => id != null && serverListById('$id') == null;
  bool _missingTask(Object? id) => id != null && serverTaskById('$id') == null;

  bool _missingGroup(String table, Object? id) =>
      table == 'lists' && id != null && serverRow('list_groups', '$id') == null;

  @override
  Future<void> insertTask(JsonRow row) async {
    if (serverTaskById(row['id']! as String) == null &&
        (_missingList(row['list_id']) || _missingTask(row['parent_id']))) {
      callLog.add('insert:${row['id']}');
      throw _rls;
    }
    await super.insertTask(row);
  }

  @override
  Future<void> insertRow(String table, JsonRow row) async {
    if (_missingGroup(table, row['group_id']) ||
        table == 'checklist_items' && _missingTask(row['task_id'])) {
      throw _rls;
    }
    await super.insertRow(table, row);
  }

  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) async {
    if (foreignSession) {
      throw const RemoteException(status: 404, message: 'NOT_FOUND');
    }
    // 서버의 t2_guard: 휴지통의 할 일은 되살리기(list_id·deleted_at 만) 말고는 어떤 수정도 거절한다.
    if (table == 'tasks' &&
        serverTaskById(id)?['deleted_at'] != null &&
        !(changes.containsKey('deleted_at') &&
            changes['deleted_at'] == null &&
            changes.keys.every(const {'list_id', 'deleted_at'}.contains))) {
      throw const RemoteException(status: 403, message: 'IN_TRASH');
    }
    if (_missingGroup(table, changes['group_id']) ||
        table == 'tasks' &&
            ((serverTaskById(id)?['deleted_at'] == null &&
                    _missingList(changes['list_id'])) ||
                _missingTask(changes['parent_id']))) {
      throw _rls;
    }
    return super.updateRow(
      table,
      id,
      expectedVersion: expectedVersion,
      changes: changes,
    );
  }

  /// 이 테이블의 행 읽기는 네트워크가 끊긴다.
  String? failFetchOf;

  @override
  Future<JsonRow?> fetchRow(String table, String id) async {
    if (table == failFetchOf) {
      throw const RemoteException.network();
    }
    return foreignSession ? null : super.fetchRow(table, id);
  }

  @override
  Future<void> upsertRows(
    String table,
    List<JsonRow> rows, {
    required String onConflict,
  }) async {
    if (table == 'sort_orders' && rows.any((r) => _missingTask(r['task_id']))) {
      throw _rls;
    }
    await super.upsertRows(table, rows, onConflict: onConflict);
  }

  void installNameRpcs() {
    void touch(JsonRow row) => row
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = nowText;
    JsonRow tagNamed(String name) =>
        tables['tags']!.where((t) => t['name'] == name).firstOrNull ??
        (throw const RemoteException(status: 404, message: 'NOT_FOUND'));
    rpcHandlers['rename_tag'] = (args) {
      final from = args['p_name']! as String;
      tagNamed(from)
        ..['name'] = args['p_new_name']
        ..['version'] = 2
        ..['changed_at'] = nowText;
      for (final task in tables['tasks']!) {
        final tags = [for (final t in (task['tags'] as List? ?? [])) '$t'];
        if (tags.contains(from)) {
          task['tags'] = [
            for (final t in tags) t == from ? args['p_new_name'] : t,
          ];
          touch(task);
        }
      }
      return null;
    };
    rpcHandlers['delete_tag'] = (args) {
      final tag = tagNamed(args['p_name']! as String);
      tables['tags']!.remove(tag);
      return null;
    };
    rpcHandlers['delete_list'] = (args) {
      final id = args['p_list_id']! as String;
      final list =
          serverListById(id) ??
          (throw const RemoteException(status: 404, message: 'NOT_FOUND'));
      tables['lists']!.remove(list);
      for (final task in tables['tasks']!) {
        if (task['list_id'] == id) {
          task['deleted_at'] ??= nowText;
          touch(task);
        }
      }
      return null;
    };
  }
}

void main() {
  late RlsRemote r;
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    r = RlsRemote(clock)
      ..installNameRpcs()
      ..installSetTaskStatus()
      ..installPurgeTasks();
    r.rpcHandlers['purge_tasks'] ??= (_) => null;
    h = SyncHarness.create(remote: r, clock: clock);
    notices = [];
    h.engine.notices.listen(notices.add);
    r
      ..addList(serverList(id: SyncHarness.inboxId, changedAt: old))
      ..addList(serverList(id: 'l2', changedAt: old, isInbox: false, name: '둘'))
      ..addTask({
        ...serverTask(id: 'x', changedAt: old),
        'tags': ['home'],
      })
      ..addTask(serverTask(id: 'y', changedAt: old));
    r.tables['tags']!.add(
      tableRow('tags', 'tg', changedAt: old, extra: {'name': 'home'}),
    );
    await h.engine.pull();
    await h.engine.idle();
  });
  tearDown(() => h.dispose());

  Future<void> settle() async {
    await h.engine.idle();
    await pumpEventQueue(times: 100);
    await h.engine.idle();
  }

  Future<void> send() async {
    for (var i = 0; i < 3; i++) {
      await h.engine.flush(force: true);
      await settle();
      await h.engine.pull();
      await settle();
    }
  }

  Future<List<QueueEntry>> queue() => h.store.queueEntries();

  Future<List<String>> statuses() async => [
    for (final e in await queue()) e.status,
  ];

  /// 「대기열이 막히지 않았다」: 그 뒤에 만든 무관한 할 일이 서버에 간다.
  Future<void> expectNotBlocked() async {
    final id = (await h.engine.createTask('무관'))!;
    await send();
    expect(r.serverTaskById(id), isNotNull, reason: '뒤의 쓰기가 막혔다');
  }

  group('§8.1 H1 없어진 것을 가리키는 쓰기', () {
    test('§8.1 H1-a 목록이 지워진 새 할 일 → 받은편지함', () async {
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      final id = (await h.engine.createTask('글', listId: 'l2'))!;
      await expectNotBlocked();
      expect(r.serverTaskById(id)?['list_id'], SyncHarness.inboxId);
      expect((await h.localTask(id))?['list_id'], SyncHarness.inboxId);
      expect(
        notices.where((n) => n.kind == SyncNoticeKind.movedToInbox),
        hasLength(1),
      );
    });

    test('§8.1 H1-b 새 목록이 한도로 거절 + 그 안의 새 할 일 → 받은편지함', () async {
      r.insertRowErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      final list = await h.engine.createList('셋');
      final id = (await h.engine.createTask('글', listId: list))!;
      await expectNotBlocked();
      expect(r.serverTaskById(id)?['list_id'], SyncHarness.inboxId);
    });

    test('§8.1 H1-c 부모가 영구 삭제된 새 하위 할 일 → 부모 연결을 비워 보냄', () async {
      r.tables['tasks']!.removeWhere((t) => t['id'] == 'y');
      final id = (await h.engine.createTask('글', parentId: 'y'))!;
      await expectNotBlocked();
      expect(r.serverTaskById(id), isNotNull);
      expect(r.serverTaskById(id)?['parent_id'], isNull);
    });

    test('§8.1 H1-e 삭제 기록에 있는 ID 는 되살리지 않고 글을 보관한다', () async {
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      r.addDeletion(
        serverDeletion(
          id: 'd1',
          changedAt: '2026-11-10T08:30:00.000000+00:00',
          tableName: 'tasks',
          rowId: 'task-1',
        ),
      );
      final id = (await h.engine.createTask('글', listId: 'l2'))!;
      await expectNotBlocked();
      expect(r.serverTaskById(id), isNull);
      expect(await statuses(), contains('held'));
    });

    test('§8.1 H1-f 받은편지함도 한도면 남기고 대기열은 계속', () async {
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      r.insertErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      final id = (await h.engine.createTask('글', listId: 'l2'))!;
      await expectNotBlocked();
      expect((await h.localTask(id))?['list_id'], SyncHarness.inboxId);
      expect(await h.store.watchSyncError().first, isNotNull);
    });

    test('§8.1 H1-g 기존 할 일을 없어진 목록으로 옮김 → 원래 목록, 다른 변경은 보냄', () async {
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      await h.engine.updateRow('tasks', 'x', {'list_id': 'l2', 'title': '새'});
      await expectNotBlocked();
      expect(r.serverTaskById('x')!['list_id'], SyncHarness.inboxId);
      expect(r.serverTaskById('x')!['title'], '새');
    });

    test('§8.1 H1-h 수동 정렬 묶음에 없는 할 일 하나 → 그 줄만 뺀다', () async {
      r.tables['tasks']!.removeWhere((t) => t['id'] == 'y');
      await h.engine.saveSortOrders('v', {'x': 1, 'y': 2});
      await expectNotBlocked();
      expect([for (final s in r.tables['sort_orders']!) s['task_id']], ['x']);
    });

    test('§8.1 H1-i 영구 삭제된 할 일의 항목 넣기 → 글 보관, 대기열 계속', () async {
      await h.engine.updateRow('tasks', 'y', {'kind': 'checklist'});
      await send();
      r.tables['tasks']!.removeWhere((t) => t['id'] == 'y');
      await h.engine.addChecklistItem('y', '우유');
      await expectNotBlocked();
      expect(await statuses(), contains('held'));
    });

    test('§8.1 H1-j 기존 할 일을 한도로 거절된 새 목록으로 옮김 → 원래 목록', () async {
      r.insertRowErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      final list = await h.engine.createList('셋');
      await h.engine.moveTaskToList('x', list);
      await expectNotBlocked();
      expect((await h.localTask('x'))!['list_id'], SyncHarness.inboxId);
      expect(await queue(), isEmpty);
    });

    test('§8.3 목록이 없어진 새 하위 할 일은 옮겨 간 부모의 목록으로 간다', () async {
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      final id = (await h.engine.createTask('글', listId: 'l2', parentId: 'y'))!;
      await expectNotBlocked();
      expect(
        [r.serverTaskById(id)?['list_id'], r.serverTaskById(id)?['parent_id']],
        [SyncHarness.inboxId, 'y'],
      );
      expect(
        notices.where((n) => n.kind == SyncNoticeKind.movedToInbox),
        isEmpty,
      );
    });

    test('§8.3 3.3-15 진단 읽기가 끊기면 아무것도 바꾸지 않고, 이어지면 처리한다', () async {
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      // 받은편지함 확인 읽기 뒤의 읽기가 끊긴다.
      r.failFetchOf = 'tasks';
      final id = (await h.engine.createTask('글', listId: 'l2'))!;
      await settle();
      expect(await statuses(), ['pending']);
      expect((await h.localTask(id))?['list_id'], 'l2');
      r.failFetchOf = null;
      await send();
      expect(r.serverTaskById(id)?['list_id'], SyncHarness.inboxId);
    });

    test('§8.3 목록·부모가 다 있는데 RLS 로 거절되면 거절로 보지 않고 넘긴다', () async {
      r.insertErrors.add(_rlsError);
      final id = (await h.engine.createTask('글', listId: 'l2'))!;
      await settle();
      expect(await statuses(), ['pending']);
      expect(await h.store.watchSyncError().first, isNull);
      expect(notices, isEmpty);
      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs));
      await settle();
      expect(r.serverTaskById(id)?['list_id'], 'l2');
    });

    test('§8.3 원래 목록도 옮길 목록도 없으면 받은편지함으로 보낸다', () async {
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      r.serverTaskById('x')!['list_id'] = 'gone';
      await h.engine.updateRow('tasks', 'x', {'list_id': 'l2'});
      await expectNotBlocked();
      expect(r.serverTaskById('x')!['list_id'], SyncHarness.inboxId);
      expect(
        notices.where((n) => n.kind == SyncNoticeKind.movedToInbox),
        hasLength(1),
      );
    });

    test('§8.3 이미 휴지통에 있는 할 일은 휴지통에 둔다', () async {
      // 원래 목록과 함께 휴지통으로 간 할 일(R7)을 없어진 목록으로 옮기며 제목을 고쳤다.
      r.serverTaskById('x')!
        ..['deleted_at'] = r.nowText
        ..['version'] = 2;
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      await h.engine.updateRow('tasks', 'x', {'list_id': 'l2', 'title': '새'});
      await expectNotBlocked();
      expect(r.serverTaskById('x')!['deleted_at'], isNotNull);
      expect((await h.localTask('x'))!['deleted_at'], isNotNull);
      // 서버는 휴지통의 할 일에 수정을 받지 않는다: 안내하고 고친 글은 보관한다.
      expect(r.serverTaskById('x')!['title'], isNot('새'));
      final held = await queue();
      expect([for (final e in held) e.status], [queueHeld]);
      expect((held.single.payload['held']! as Map)['title'], '새');
      expect(
        [for (final n in notices) n.kind],
        [SyncNoticeKind.saveFailed],
        reason: '고친 글은 남는다',
      );
    });

    test('§8.3 지워진 폴더를 가리키는 새 목록은 폴더 없이 저장한다', () async {
      r.tables['list_groups']!.add(
        tableRow('list_groups', 'g', changedAt: old),
      );
      await h.engine.pull();
      await settle();
      r.tables['list_groups']!.clear();
      final list = await h.engine.createRow('lists', {
        'name': '셋',
        'sort_order': 9,
        'group_id': 'g',
      });
      await expectNotBlocked();
      expect(r.serverListById(list)?['group_id'], isNull);
      expect(r.serverListById(list), isNotNull);
    });

    test('§8.3 기존 목록을 지워진 폴더로 옮기면 폴더 없이 저장한다', () async {
      await h.engine.updateRow('lists', 'l2', {'group_id': 'g', 'name': '새 둘'});
      await expectNotBlocked();
      expect(r.serverListById('l2')?['group_id'], isNull);
      expect(r.serverListById('l2')?['name'], '새 둘');
      expect(await queue(), isEmpty);
    });
  });

  group('§8.3 H2 응답을 잃은 이름 바꾸기·지우기', () {
    for (final (name, act) in <(String, Future<void> Function(SyncHarness))>[
      ('H2-a 태그 이름 바꾸기', (h) => h.engine.renameTag('home', 'work')),
      ('H2-b 태그 지우기', (h) => h.engine.deleteTag('home')),
      ('H2-c 목록 지우기', (h) => h.engine.deleteList('l2')),
    ]) {
      test('§8.3 $name: 다시 보내 NOT_FOUND 여도 성공, 다음 수정이 간다', () async {
        r.rpcLoseResponses = 1;
        await act(h);
        await send();
        expect(await queue(), isEmpty);
        expect(notices, isEmpty);
        await h.engine.updateTask('x', {'priority': 5});
        await send();
        expect(r.serverTaskById('x')!['priority'], 5);
      });
    }

    test('§8.3 H2-d 태그 이름 바꾸기 VALIDATION → 태그·할 일·고정 되돌림', () async {
      await h.engine.savePins([(type: 'tag', id: 'home')]);
      await send();
      r.rpcErrors.add(
        const RemoteException(status: 400, message: 'VALIDATION'),
      );
      await h.engine.renameTag('home', 'work');
      await send();
      expect((await h.store.getRow('tags', 'tg'))!['name'], 'home');
      expect((await h.localTask('x'))!['tags'], ['home']);
      expect(
        [for (final p in await h.store.allRows('pins')) p['ref_id']],
        ['home'],
      );
      expect(notices, isNotEmpty);
      await h.engine.updateTask('x', {'priority': 5});
      await send();
      expect(r.serverTaskById('x')!['priority'], 5);
    });

    for (final code in ['LIMIT_EXCEEDED', 'LIST_CLOSED', 'IN_TRASH']) {
      test('§8.3 H2-e 완료가 $code → 서버 상태로 되돌리고 다음 수정이 간다', () async {
        r.rpcErrors.add(RemoteException(status: 422, message: code));
        await h.engine.completeTask('x');
        await send();
        expect((await h.localTask('x'))!['status'], 'open');
        await h.engine.updateTask('x', {'priority': 5});
        await send();
        expect(r.serverTaskById('x')!['priority'], 5);
      });
    }

    test('§8.3 H2-f put_pins VALIDATION → 서버 고정으로 되돌림', () async {
      r.tables['pins']!.add(
        tableRow(
          'pins',
          'p1',
          changedAt: old,
          extra: {'type': 'list', 'ref_id': 'l2', 'position': 1},
        ),
      );
      await h.engine.pull();
      r.rpcErrors.add(
        const RemoteException(status: 400, message: 'VALIDATION'),
      );
      await h.engine.savePins([(type: 'list', id: 'nope')]);
      await send();
      expect(
        [for (final p in await h.store.allRows('pins')) p['ref_id']],
        ['l2'],
      );
      expect(await queue(), isEmpty);
    });

    test('§8.3 H2-g (대조) NOT_FOUND 인데 태그 ID 는 다른 이름으로 남음 → 성공이 아니다', () async {
      r.tables['tags']!.single['name'] = 'other';
      await h.engine.renameTag('home', 'work');
      await send();
      expect((await h.store.getRow('tags', 'tg'))!['name'], isNot('work'));
    });
  });

  group('§8.1 오류 분류', () {
    test('§8.1 3.3-6 다른 계정 토큰의 NOT_FOUND 는 거절이 아니다', () async {
      r.foreignSession = true;
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      expect(await statuses(), ['pending']);
      expect((await h.localTask('x'))!['title'], '새');
      r.foreignSession = false;
      await send();
      expect(r.serverTaskById('x')!['title'], '새');
    });
  });

  group('§5.3 D2 거절된 새 할 일', () {
    Future<String> rejected({String? parentId}) async {
      r.insertErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      final id = (await h.engine.createTask('글', parentId: parentId))!;
      await send();
      return id;
    }

    test('§5.3 K1 (b) kept 가 섞인 수동 정렬: 나머지 줄은 저장된다', () async {
      final id = await rejected();
      await h.engine.saveSortOrders('v', {'x': 1, id: 2});
      await send();
      expect([for (final s in r.tables['sort_orders']!) s['task_id']], ['x']);
    });

    test('§5.3 K1 (c) kept 하위가 있는 부모의 완료: 부모는 저장된다', () async {
      final id = await rejected(parentId: 'y');
      await h.engine.completeTask('y');
      await send();
      expect(r.serverTaskById('y')!['status'], 'completed', reason: id);
    });

    test('§5.3 K3 kept 를 지우면 로컬에서 지워지고 줄도 없어진다', () async {
      final id = await rejected();
      await h.engine.deleteTask(id);
      await send();
      expect(await h.localTask(id), isNull);
      expect(await queue(), isEmpty);
      expect(await h.store.watchSyncError().first, isNull);
      expect(r.trashCalls, 0);
    });

    test('§8.3 K4 서버에 있던 할 일의 거절된 수정: 되돌리고 안내, 글 보관', () async {
      r.updateErrors.add(
        const RemoteException(status: 400, message: 'VALIDATION'),
      );
      await h.engine.updateTask('x', {'title': '새 글'});
      await send();
      expect(
        (await h.localTask('x'))!['title'],
        r.serverTaskById('x')!['title'],
      );
      expect(notices, isNotEmpty);
      expect(await statuses(), ['held']);
      expect(await h.store.watchSyncError().first, isNull);
    });

    test('§5.3 K7 빈 새 행에 글을 친 뒤 거절되면 행과 글이 남는다', () async {
      r.insertErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      final id = (await h.engine.createTask('', revertOnReject: true))!;
      await h.engine.updateTask(id, {'title': '친 글'}, autosave: true);
      await send();
      expect((await h.localTask(id))?['title'], '친 글');
    });

    test('§8.3 K8 전송 전 새 부모에 연결한 뒤 거절 → 기존 할 일의 연결이 되돌아간다', () async {
      r.insertErrors.add(const RemoteException.network());
      final parent = (await h.engine.createTask('부모'))!;
      await settle();
      await h.engine.updateRow('tasks', 'x', {'parent_id': parent});
      r.insertErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      await send();
      expect((await h.localTask('x'))!['parent_id'], isNull);
      expect((await statuses()).where((s) => s == 'pending'), isEmpty);
    });
  });

  group('§8.3 3.3 「다시 보냄」으로 남는다', () {
    const rls = RemoteException(
      status: 403,
      code: '42501',
      message: 'new row violates row-level security policy',
    );
    const denied = RemoteException(
      status: 403,
      code: '42501',
      message: 'permission denied for table tasks',
    );

    Future<void> retry() async {
      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs));
      await settle();
    }

    /// 되돌리지 않고, 남기거나 보관하지 않고, 로컬 글이 그대로이며, 원인이 풀리면 나간다.
    Future<void> expectStaysAndGoes() async {
      expect(await statuses(), ['pending']);
      expect((await h.localTask('x'))!['title'], '새');
      expect(await h.store.watchSyncError().first, isNull);
      expect(notices, isEmpty);
      await retry();
      await send();
      expect(r.serverTaskById('x')!['title'], '새');
      expect(await queue(), isEmpty);
    }

    Future<void> edit() async {
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
    }

    test('§8.3 3.3-1 네트워크 끊김', () async {
      r.updateErrors.add(const RemoteException.network());
      await edit();
      await expectStaysAndGoes();
    });

    test('§8.3 3.3-2 요청 시간 초과 (GuardedRemote)', () async {
      r.hangUpdates = 1;
      await h.engine.updateTask('x', {'title': '새'});
      await pumpEventQueue(times: 100);
      h.scheduler.advance(const Duration(milliseconds: remoteRequestTimeoutMs));
      await settle();
      await expectStaysAndGoes();
    });

    test('§8.3 3.3-3 401 은 세션을 갱신하고 다시 보낸다', () async {
      r.updateErrors.add(
        const RemoteException(status: 401, message: 'JWT expired'),
      );
      await edit();
      expect(h.refresher.refreshCount, 1);
      expect(await queue(), isEmpty);
      expect(r.serverTaskById('x')!['title'], '새');
    });

    test('§8.3 3.3-4 401 + 세션 갱신 실패', () async {
      h.refresher.result = false;
      r.updateErrors.add(
        const RemoteException(status: 401, message: 'JWT expired'),
      );
      await edit();
      await expectStaysAndGoes();
    });

    test('§8.3 3.3-5 세션 없음: permission denied 는 거절이 아니다', () async {
      r.updateErrors.add(denied);
      await edit();
      await expectStaysAndGoes();
    });

    test('§8.3 3.3-7 갱신 중: RLS 42501 이지만 확인 읽기가 401', () async {
      r
        ..updateErrors.add(rls)
        ..fetchRowErrors.add(
          const RemoteException(status: 401, message: 'JWT expired'),
        );
      r.rejectionsRepeat = false;
      await edit();
      await expectStaysAndGoes();
    });

    for (final (name, error) in <(String, RemoteException)>[
      (
        '3.3-8 429',
        const RemoteException(status: 429, message: 'RATE_LIMITED'),
      ),
      ('3.3-9 500', const RemoteException(status: 500, message: 'error')),
      ('3.3-10 503', const RemoteException(status: 503, message: 'error')),
      ('3.3-11 408', const RemoteException(status: 408, message: 'timeout')),
      ('3.3-12 57014', const RemoteException(code: '57014', message: 'cancel')),
      ('3.3-13 40001', const RemoteException(code: '40001', message: 'retry')),
      (
        '3.3-14 PGRST002',
        const RemoteException(code: 'PGRST002', message: 'no connection'),
      ),
    ]) {
      test('§8.3 $name', () async {
        r.updateErrors.add(error);
        await edit();
        await expectStaysAndGoes();
      });
    }

    test('§8.3 3.3-16 PGRST202 는 그 쓰기만 넘기고 다른 쓰기는 간다', () async {
      r.rejectUpdateFor['x'] = const RemoteException(
        code: 'PGRST202',
        message: 'no function',
      );
      await h.engine.updateTask('x', {'title': '새'});
      final other = (await h.engine.createTask('다른 것'))!;
      await settle();
      expect(r.serverTaskById(other), isNotNull);
      expect(await statuses(), ['pending']);
      r.rejectUpdateFor.clear();
      await expectStaysAndGoes();
    });

    test('§8.3 3.3-17 확인 뒤 다시 보낸 쓰기가 성공하면 되돌리지 않는다', () async {
      r.rejectionsRepeat = false;
      r.updateErrors.add(rls);
      await edit();
      expect(await queue(), isEmpty);
      expect(r.serverTaskById('x')!['title'], '새');
      expect(notices, isEmpty);
    });

    test('§8.3 3.3-6b 확인 읽기가 되고 두 번째 오류가 다르면 거절로 보지 않는다', () async {
      r.rejectionsRepeat = false;
      r.updateErrors.addAll([
        rls,
        const RemoteException(status: 400, message: 'VALIDATION'),
      ]);
      await edit();
      await expectStaysAndGoes();
    });

    test('§8.3 건너뛴 쓰기가 있어도 새 쓰기는 곧바로 나가고, 원인이 풀리면 앱을 다시 켜지 않아도 나간다', () async {
      r.updateErrors.add(denied);
      await edit();
      final other = (await h.engine.createTask('새 것'))!;
      // 시간을 보내지 않았다: 건너뛴 항목의 재시도 예약이 새 쓰기를 막지 않는다. 건너뛴 항목도 이때 다시 시도된다.
      await settle();
      expect(r.serverTaskById(other), isNotNull);
    });

    test('§8.3 건너뛴 쓰기는 재시도 간격 뒤 저절로 다시 나간다', () async {
      r.updateErrors.add(denied);
      await edit();
      expect(await statuses(), ['pending']);
      await retry();
      expect(await queue(), isEmpty);
      expect(r.serverTaskById('x')!['title'], '새');
    });

    test('§8.3 건너뛴 행에 기대는 뒤 쓰기는 함께 넘긴다 (순서가 뒤바뀌지 않는다)', () async {
      r.rejectUpdateFor['x'] = denied;
      await h.engine.updateTask('x', {'title': '새'});
      await h.engine.updateTask('x', {'priority': 3});
      await settle();
      expect(
        r.updateCalls.where((c) => c.changes.containsKey('priority')),
        isEmpty,
      );
      expect(await statuses(), ['pending', 'pending']);
      r.rejectUpdateFor.clear();
      await retry();
      expect(await queue(), isEmpty);
      expect(
        [r.serverTaskById('x')!['title'], r.serverTaskById('x')!['priority']],
        ['새', 3],
      );
    });
  });

  group('§5.3 남은(kept) 할 일의 규칙', () {
    Future<String> rejected({String title = '글', String? parentId}) async {
      r.insertErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      final id = (await h.engine.createTask(title, parentId: parentId))!;
      await send();
      return id;
    }

    test('§5.3 K1 (a)·K2 다른 쓰기를 막지 않고, 다시 켜고 당겨와도 글과 줄이 남는다', () async {
      final id = await rejected();
      expect((await queue()).single.status, queueKept);
      await expectNotBlocked();
      await h.engine.updateTask('x', {'priority': 3});
      await send();
      expect(r.serverTaskById('x')!['priority'], 3);
      h.engine.dispose();
      final again = SyncHarness.create(
        store: h.store,
        remote: r,
        clock: h.clock,
      );
      again.engine.start();
      await again.engine.idle();
      expect((await again.localTask(id))!['title'], '글');
      expect(await h.store.watchSyncError().first, 'LIMIT_EXCEEDED');
      again.engine.dispose();
    });

    test('§5.3 K5 남은 할 일을 고쳐도 서버에 보내지 않고 로컬에 반영된다', () async {
      final id = await rejected();
      final updates = r.updateCalls.length;
      final rpcs = r.rpcCalls.length;
      final inserts = r.insertCalls;
      await h.engine.updateTask(id, {'title': '고친 글'});
      await h.engine.completeTask(id);
      await h.engine.pinTask(id);
      await h.engine.saveSortOrders('list:${SyncHarness.inboxId}', {id: 1.0});
      await h.engine.updateRow('tasks', id, {'kind': 'checklist'});
      await h.engine.addChecklistItem(id, '우유');
      await send();
      expect(await h.store.allRows('sort_orders'), hasLength(1));
      expect(await h.store.allRows('checklist_items'), hasLength(1));
      expect(r.tables['sort_orders'], isEmpty);
      expect(r.tables['checklist_items'], isEmpty);
      final row = (await h.localTask(id))!;
      expect([row['title'], row['status']], ['고친 글', 'completed']);
      expect(row['pinned_at'], isNotNull);
      expect(r.updateCalls.length, updates);
      expect(r.rpcCalls.length, rpcs);
      expect(r.insertCalls, inserts);
      expect((await queue()).single.status, queueKept);
    });

    test('§5.3 C1 남은 할 일의 새 하위도 남고, 부모를 지우면 함께 지워진다', () async {
      final parent = await rejected();
      final child = (await h.engine.createTask('하위', parentId: parent))!;
      await send();
      expect(await statuses(), [queueKept, queueKept]);
      expect(r.serverTaskById(child), isNull);
      await h.engine.deleteTask(parent);
      await send();
      expect(await h.localTask(parent), isNull);
      expect(await h.localTask(child), isNull);
      expect(await queue(), isEmpty);
      expect(r.trashCalls, 0);
    });

    test('§5.3 X9 서버의 부모를 지우면 남은 하위는 뿌리 줄로 남는다', () async {
      final child = await rejected(title: '하위', parentId: 'y');
      await h.engine.deleteTask('y');
      await send();
      expect(r.serverTaskById('y')!['deleted_at'], isNotNull);
      final row = (await h.localTask(child))!;
      expect(
        [row['title'], row['parent_id'], row['deleted_at']],
        ['하위', null, null],
      );
    });

    test('§5.11.5 K6 남은 할 일은 완료 해제의 한도에 세지 않고, 자기 해제는 검사하지 않는다', () async {
      r.tables['plan_limits']!.addAll([
        tableRow(
          'plan_limits',
          'free',
          changedAt: old,
          extra: {'max_tasks_per_list': 3},
        ),
        tableRow(
          'plan_limits',
          'pro',
          changedAt: old,
          extra: {'max_tasks_per_list': 3},
        ),
      ]);
      await h.engine.pull();
      final id = await rejected();
      await h.engine.completeTask('y');
      await send();
      // 받은편지함: x(미완료) + 남은 것 1. 서버에 있는 미완료는 1개라 y 를 되돌려 2개가 된다.
      await h.engine.createTask('셋째');
      await send();
      expect(await h.engine.reopenTask('y'), isFalse, reason: '서버 행 2개 + 1');
      await h.engine.completeTask(id);
      expect(await h.engine.reopenTask(id), isTrue);
    });
  });

  group('§5.4 남은(kept) 체크 항목 (C5)', () {
    late String kept;

    setUp(() async {
      r.installChecklistRpcs();
      await h.engine.updateRow('tasks', 'x', {'kind': 'checklist'});
      await h.engine.addChecklistItem('x', '우유');
      await send();
      r.insertRowErrors.add(
        const RemoteException(status: 400, message: 'LIMIT_EXCEEDED'),
      );
      kept = (await h.engine.addChecklistItem('x', '남는 것')).$2!;
      await send();
      expect((await queue()).single.status, queueKept);
      notices.clear();
    });

    test('§5.4 C5 체크·이름 바꾸기를 보내지 않고 할 일의 진행률·상태를 바꾸지 않는다', () async {
      final updates = r.updateCalls.length;
      final rpcs = r.rpcCalls.length;
      final before = Map.of((await h.localTask('x'))!);
      await h.engine.setChecklistItemChecked(kept, checked: true);
      await h.engine.renameChecklistItem(kept, '고친 것');
      await send();
      final item = (await h.store.getRow('checklist_items', kept))!;
      expect([item['title'], item['is_checked']], ['고친 것', true]);
      final task = (await h.localTask('x'))!;
      expect(
        [task['status'], task['progress']],
        [before['status'], before['progress']],
      );
      expect(r.updateCalls.length, updates);
      expect(r.rpcCalls.length, rpcs);
    });

    test('§5.4 C5 비우면 로컬에서 지워지고 줄이 없어진다', () async {
      await h.engine.renameChecklistItem(kept, '  ');
      await send();
      expect(await h.store.getRow('checklist_items', kept), isNull);
      expect(await queue(), isEmpty);
      expect(await h.store.watchSyncError().first, isNull);
    });

    test('§5.4 C5 「텍스트로」면 본문에 들어가 저장되고 줄이 없어진다', () async {
      await h.engine.switchToText('x');
      await send();
      expect('${r.serverTaskById('x')!['content']}', contains('남는 것'));
      expect(await h.store.getRow('checklist_items', kept), isNull);
      expect(await queue(), isEmpty);
    });

    test('§5.4 C5 할 일을 지우거나 목록이 보관되면 글은 남고 줄은 세지 않는다', () async {
      await h.engine.updateRow('lists', SyncHarness.inboxId, {
        'is_closed': true,
      });
      expect(await h.store.watchSyncError().first, isNull);
      await h.engine.updateRow('lists', SyncHarness.inboxId, {
        'is_closed': false,
      });
      expect(await h.store.watchSyncError().first, isNotNull);
      await h.engine.deleteTask('x');
      await send();
      expect(await h.store.watchSyncError().first, isNull);
      expect(await h.store.getRow('checklist_items', kept), isNotNull);
    });

    test('§5.4 C5 할 일이 다른 곳에서 영구 삭제되면 글은 보관하고 줄이 없어진다', () async {
      r.tables['tasks']!.removeWhere((t) => t['id'] == 'x');
      r.addDeletion(
        serverDeletion(
          id: 'd9',
          changedAt: '2026-11-10T09:30:00.000000+00:00',
          tableName: 'tasks',
          rowId: 'x',
        ),
      );
      await h.engine.pull();
      await send();
      expect(await h.store.watchSyncError().first, isNull);
      expect(await statuses(), [queueHeld]);
      expect(((await queue()).single.payload['held']! as Map)['title'], '남는 것');
      expect(await h.store.getRow('checklist_items', kept), isNull);
    });
  });

  group('§8.1 2.6 이미 failed 로 남은 항목의 정리', () {
    Future<void> fail(String kind) async {
      final entry = (await queue()).where((e) => e.kind == kind).first;
      await h.store.markQueueEntryFailed(entry.seq, 'VALIDATION');
    }

    Future<void> expectClean() async {
      await send();
      expect((await statuses()).where((s) => s == 'failed'), isEmpty);
      expect(await h.store.watchSyncError().first, isNull);
    }

    test('§8.1 2.6 서버에 간 적 없는 새 할 일은 다시 보낸다', () async {
      r.insertErrors.add(const RemoteException.network());
      final id = (await h.engine.createTask('글'))!;
      await settle();
      await fail('insert_task');
      await expectClean();
      expect(r.serverTaskById(id)?['title'], '글');
    });

    test('§8.1 2.6 사용자가 지운 새 할 일은 보내지 않고 치운다', () async {
      r.insertErrors.add(const RemoteException.network());
      final id = (await h.engine.createTask('글'))!;
      await settle();
      await h.engine.deleteTask(id);
      await fail('insert_task');
      await fail('trash_tasks');
      await expectClean();
      expect(r.serverTaskById(id), isNull);
      expect(await h.localTask(id), isNull);
    });

    test('§8.3 2.6 서버가 안 바꾼 필드의 failed 수정은 다시 보낸다', () async {
      r.updateErrors.add(const RemoteException.network());
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      await fail('update_row');
      await expectClean();
      expect(r.serverTaskById('x')!['title'], '새');
    });

    test('§8.3 2.6 서버가 바꾼 필드는 서버 값을 두고 글을 보관한다', () async {
      r.updateErrors.add(const RemoteException.network());
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      await fail('update_row');
      r.serverTaskById('x')!
        ..['title'] = '남'
        ..['version'] = 2
        ..['changed_at'] = r.nowText;
      await expectClean();
      expect((await h.localTask('x'))!['title'], '남');
      expect(await statuses(), ['held']);
    });

    test('§8.3 2.6 failed 삭제는 다시 실행하지 않고 서버 상태로', () async {
      r.trashErrors.add(const RemoteException.network());
      await h.engine.deleteTask('x');
      await settle();
      await fail('trash_tasks');
      final calls = r.trashCalls;
      await expectClean();
      expect(r.trashCalls, calls);
      expect((await h.localTask('x'))!['deleted_at'], isNull);
    });

    test('§8.3 2.6 확인 읽기가 끊기면 아무것도 바꾸지 않고, 이어지면 정리한다', () async {
      r.insertErrors.add(const RemoteException.network());
      final id = (await h.engine.createTask('글'))!;
      await settle();
      await h.engine.deleteTask(id);
      await fail('insert_task');
      await fail('trash_tasks');
      r.failFetchOf = 'lists';
      await h.engine.flush(force: true);
      await settle();
      expect(await statuses(), ['failed', 'failed']);
      r.failFetchOf = 'tasks';
      await h.engine.flush(force: true);
      await settle();
      expect(await statuses(), [
        'failed',
        'failed',
      ], reason: '지운 글이 되살아나면 안 된다');
      r.failFetchOf = null;
      await expectClean();
      expect(r.serverTaskById(id), isNull);
      expect(await h.localTask(id), isNull);
    });

    test('§8.1 2.6 서버에 이미 있는 새 할 일의 넣기는 지운다', () async {
      r
        ..insertStoresBeforeError = true
        ..insertErrors.add(const RemoteException.network());
      final id = (await h.engine.createTask('글'))!;
      await settle();
      await fail('insert_task');
      final inserts = r.insertCalls;
      await expectClean();
      expect(r.insertCalls, inserts);
      expect(await queue(), isEmpty);
      expect((await h.localTask(id))!['title'], '글');
    });

    test('§8.3 2.6 다시 보냈는데 또 거절되면 화면에 남는다', () async {
      r.insertErrors.add(const RemoteException.network());
      final id = (await h.engine.createTask('글'))!;
      await settle();
      await h.engine.updateTask(id, {'title': '고친 글'});
      await settle();
      await fail('insert_task');
      r.insertErrors
        ..clear()
        ..add(const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'));
      await send();
      expect(await statuses(), [queueKept]);
      expect((await h.localTask(id))!['title'], '고친 글');
      expect(await h.store.watchSyncError().first, isNotNull);
    });

    test('§8.3 2.6 failed 새 체크 항목은 지금 글로 다시 보낸다', () async {
      await h.engine.updateTask('y', {'kind': 'checklist'});
      await send();
      r.insertRowErrors.addAll(const [
        RemoteException.network(),
        RemoteException.network(),
      ]);
      await h.engine.addChecklistItem('y', '우유');
      await settle();
      await fail('insert_row');
      await expectClean();
      expect(
        [for (final item in r.tables['checklist_items']!) item['title']],
        ['우유'],
      );
    });

    test('§8.3 2.6 영구 삭제된 할 일의 failed 수정은 로컬 행을 지우고 글을 보관한다', () async {
      r.updateErrors.add(const RemoteException.network());
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      await fail('update_row');
      r.tables['tasks']!.removeWhere((t) => t['id'] == 'x');
      await expectClean();
      expect(await h.localTask('x'), isNull);
      expect(await statuses(), ['held']);
    });

    test('§8.3 2.6 failed RPC 는 다시 실행하지 않고 서버 이름으로 되돌린다', () async {
      r.rpcErrors.add(const RemoteException.network());
      await h.engine.renameTag('home', 'work');
      await settle();
      await fail(queueRpc);
      final calls = r.rpcCalls.length;
      await expectClean();
      expect(r.rpcCalls.length, calls);
      expect((await h.store.getRow('tags', 'tg'))!['name'], 'home');
      expect((await h.localTask('x'))!['tags'], ['home']);
      expect(await queue(), isEmpty);
    });

    test('§8.3 2.6 failed 정렬 저장은 다시 보내지 않고 로컬에서 거둔다', () async {
      r.upsertErrors.add(const RemoteException.network());
      await h.engine.saveSortOrders('list:${SyncHarness.inboxId}', {'x': 1.0});
      await settle();
      await fail(queueUpsertRows);
      final calls = r.upsertCallsLog.length;
      await expectClean();
      expect(r.upsertCallsLog.length, calls);
      expect(await h.store.allRows('sort_orders'), isEmpty);
      expect(await queue(), isEmpty);
    });

    test('§8.3 2.6 failed 행 지우기는 다시 실행하지 않고 서버 행을 되살린다', () async {
      r.tables['list_groups']!.add(
        tableRow('list_groups', 'g', changedAt: old),
      );
      await h.engine.pull();
      await settle();
      r.deleteRowErrors.add(const RemoteException.network());
      await h.engine.deleteListGroup('g');
      await settle();
      await fail(queueDeleteRow);
      final calls = r.deleteCalls.length;
      await expectClean();
      expect(r.deleteCalls.length, calls);
      expect(await h.store.getRow('list_groups', 'g'), isNotNull);
      expect(await queue(), isEmpty);
    });

    test('§8.3 2.6 사용자가 지운 failed 새 체크 항목은 보내지 않고 치운다', () async {
      await h.engine.updateTask('y', {'kind': 'checklist'});
      await send();
      r.insertRowErrors.addAll(const [
        RemoteException.network(),
        RemoteException.network(),
      ]);
      await h.engine.addChecklistItem('y', '우유');
      await settle();
      final item = (await h.store.allRows('checklist_items')).single;
      r.updateErrors.add(const RemoteException.network());
      await h.engine.deleteChecklistItem(item['id']! as String);
      await settle();
      await fail(queueInsertRow);
      final inserts = r.insertedRows.length;
      await expectClean();
      expect(r.insertedRows.length, inserts);
      expect(r.tables['checklist_items'], isEmpty);
      expect(await h.store.allRows('checklist_items'), isEmpty);
      expect(await queue(), isEmpty);
    });
  });
}
