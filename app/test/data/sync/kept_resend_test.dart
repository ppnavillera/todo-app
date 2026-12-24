import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/local/storage_mode.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/fake_remote.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 화면에 남은 새 할 일·체크 항목을 다시 보내는 때 (00 §8.3, 3C C2·C3·C5. 계약 K9~K15).
const _old = '2026-11-10T08:00:00.000000+00:00';

const _limit = RemoteException(status: 422, message: 'LIMIT_EXCEEDED');

/// 넣기·읽기·수정의 네트워크를 끊을 수 있는 가짜 서버.
class _NetRemote extends FakeRemote {
  _NetRemote(super.clock) : super(userId: 'user-a');

  bool offline = false;

  /// 다음 넣기는 서버에 반영되고 응답만 잃는다. 그 뒤로는 끊긴 것으로 둔다.
  bool loseInsert = false;

  void _check() {
    if (offline) {
      throw const RemoteException.network();
    }
  }

  @override
  Future<void> insertTask(JsonRow row) async {
    _check();
    await super.insertTask(row);
    if (loseInsert) {
      loseInsert = false;
      offline = true;
      throw const RemoteException.network();
    }
  }

  @override
  Future<JsonRow?> fetchRow(String table, String id) async {
    _check();
    return super.fetchRow(table, id);
  }

  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) async {
    _check();
    return super.updateRow(
      table,
      id,
      expectedVersion: expectedVersion,
      changes: changes,
    );
  }
}

void main() {
  late _NetRemote r;
  late SyncHarness h;
  late List<SyncNotice> notices;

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

  Future<void> start({LocalStore? store}) async {
    final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    r = _NetRemote(clock)
      ..installSetTaskStatus()
      ..installPurgeTasks();
    h = SyncHarness.create(remote: r, clock: clock, store: store);
    notices = [];
    h.engine.notices.listen(notices.add);
    r
      ..addList(serverList(id: SyncHarness.inboxId, changedAt: _old))
      ..addList(
        serverList(id: 'l2', changedAt: _old, isInbox: false, name: '둘'),
      )
      ..addTask(serverTask(id: 'x', changedAt: _old));
    await h.engine.pull();
    await h.engine.idle();
  }

  setUp(start);
  tearDown(() => h.dispose());

  Future<List<QueueEntry>> queue() => h.store.queueEntries();

  Future<bool> hasError() async => await h.store.watchSyncError().first != null;

  /// 서버가 거절해 화면에 남은 새 할 일.
  Future<String> kept({
    String title = '글',
    String? listId,
    String? parentId,
  }) async {
    r.insertErrors.add(_limit);
    final id = (await h.engine.createTask(
      title,
      listId: listId,
      parentId: parentId,
    ))!;
    await send();
    return id;
  }

  Future<void> edit(String id, String title) async {
    await h.engine.updateTask(id, {'title': title}, autosave: true);
    await settle();
  }

  group('§8.3 C2 남은 할 일은 상세에서 빠질 때와 목록을 옮긴 때 한 번 다시 보낸다', () {
    test('§8.3 K9 고치며 자동 저장을 여러 번 해도 서버를 부르지 않는다', () async {
      final id = await kept();
      final inserts = r.insertCalls;
      final updates = r.updateCalls.length;
      for (final title in ['가', '가나', '가나다']) {
        await edit(id, title);
      }
      await send();
      expect(r.insertCalls, inserts);
      expect(r.updateCalls.length, updates);
    });

    test('§8.3 K10 고친 뒤 상세에서 빠지면 지금 내용으로 정확히 한 번 넣고, 성공하면 줄이 없어진다', () async {
      final id = await kept();
      await edit(id, '고친 글');
      await h.engine.completeTask(id);
      final inserts = r.insertCalls;
      await h.engine.resendKept([id]);
      await send();
      await h.engine.resendKept([id]);
      await send();
      expect(r.insertCalls, inserts + 1);
      expect(r.serverTaskById(id)!['title'], '고친 글');
      expect(r.serverTaskById(id)!['status'], 'completed');
      expect(await queue(), isEmpty);
      expect(await hasError(), isFalse);
    });

    test('§8.3 K11 고치지 않고 빠지면 보내지 않는다', () async {
      final id = await kept();
      final inserts = r.insertCalls;
      await h.engine.resendKept([id]);
      await send();
      expect(r.insertCalls, inserts);
      expect((await queue()).single.status, queueKept);
    });

    test('§8.3 K12 고친 채 앱을 다시 띄워도 그 전에는 보내지 않고, 빠질 때 보낸다', () async {
      final id = await kept();
      await edit(id, '고친 글');
      final inserts = r.insertCalls;
      h.engine.dispose();
      final again = SyncHarness.create(
        store: h.store,
        remote: r,
        clock: h.clock,
      );
      again.engine.start();
      await again.engine.idle();
      await again.engine.flush(force: true);
      await again.engine.idle();
      expect(r.insertCalls, inserts);
      await again.engine.resendKept([id]);
      await again.engine.flush(force: true);
      await again.engine.idle();
      await pumpEventQueue(times: 100);
      expect(r.insertCalls, inserts + 1);
      expect(r.serverTaskById(id)!['title'], '고친 글');
    });

    test('§8.3 다시 보낸 것이 또 거절되면 안내 없이 남고, 그 뒤에 고쳐야 다시 보낸다', () async {
      final id = await kept();
      await edit(id, '둘째');
      notices.clear();
      r.insertErrors.add(_limit);
      await h.engine.resendKept([id]);
      await send();
      expect(
        notices.where((n) => n.kind == SyncNoticeKind.saveFailed),
        isEmpty,
      );
      expect((await queue()).single.status, queueKept);
      expect(await hasError(), isTrue);
      final inserts = r.insertCalls;
      await h.engine.resendKept([id]);
      await send();
      expect(r.insertCalls, inserts);
      await edit(id, '셋째');
      await h.engine.resendKept([id]);
      await send();
      expect(r.serverTaskById(id)!['title'], '셋째');
    });

    test('§8.3 K10 남은 할 일의 목록을 옮기면 한 번 다시 보낸다', () async {
      final id = await kept();
      final inserts = r.insertCalls;
      await h.engine.moveTaskToList(id, 'l2');
      await send();
      expect(r.insertCalls, inserts + 1);
      expect(r.serverTaskById(id)!['list_id'], 'l2');
    });

    test('§8.3 C1 남은 하위만 빠져도 남은 부모부터 묶어 보낸다', () async {
      final parent = await kept(title: '부모');
      final child = (await h.engine.createTask('하위', parentId: parent))!;
      await send();
      await edit(child, '고친 하위');
      final from = r.callLog.length;
      await h.engine.resendKept([child]);
      await send();
      expect(r.callLog.skip(from).where((c) => c.startsWith('insert:')), [
        'insert:$parent',
        'insert:$child',
      ]);
      expect(r.serverTaskById(child)!['title'], '고친 하위');
      expect(r.serverTaskById(child)!['parent_id'], parent);
      expect(await queue(), isEmpty);
    });

    test('§8.3 4.2-5 남은 체크리스트의 항목과 정렬 값도 지금 내용으로 함께 보낸다', () async {
      final id = await kept();
      await h.engine.updateTask(id, {'kind': 'checklist'});
      await h.engine.addChecklistItem(id, '우유');
      await h.engine.addChecklistItem(id, '빵');
      await h.engine.saveSortOrders('v', {id: 1, 'x': 2});
      await send();
      expect(r.tables['checklist_items'], isEmpty);
      await h.engine.resendKept([id]);
      await send();
      expect(
        [for (final item in r.tables['checklist_items']!) item['title']],
        ['우유', '빵'],
      );
      expect(
        [
          for (final row in r.tables['sort_orders']!)
            if (row['task_id'] == id) row['sort_order'],
        ],
        [1],
      );
      expect(await queue(), isEmpty);
    });

    test('§8.3 넣기는 반영되고 응답만 잃은 뒤에 고친 글도 서버에 간다', () async {
      final id = await kept();
      await edit(id, '둘째');
      r.loseInsert = true;
      await h.engine.resendKept([id]);
      await settle();
      expect(await hasError(), isTrue, reason: '다시 보내는 동안 줄이 남는다');
      expect(r.serverTaskById(id)!['title'], '둘째');
      await edit(id, '셋째');
      r.offline = false;
      await send();
      expect(r.serverTaskById(id)!['title'], '셋째');
      expect(await queue(), isEmpty);
      expect(await hasError(), isFalse);
    });
  });

  group('§8.3 K13 다시 보내는 중에 지우기', () {
    Future<String> resending({required bool reached}) async {
      final id = await kept();
      await edit(id, '둘째');
      if (reached) {
        r.loseInsert = true;
      } else {
        r.offline = true;
      }
      await h.engine.resendKept([id]);
      await settle();
      expect(r.serverTaskById(id), reached ? isNotNull : isNull);
      return id;
    }

    for (final reached in [false, true]) {
      test(
        '§8.3 ${reached ? '요청이 서버에 닿은 뒤' : '닿기 전'} 지우면 확인을 묻고 서버에도 남지 않는다',
        () async {
          final id = await resending(reached: reached);
          expect(await h.engine.permanentDeleteOf(id), isNotNull);
          await h.engine.deleteTask(id);
          await send();
          expect(await h.localTask(id), isNull);
          expect(r.serverTaskById(id), isNull);
          expect(await queue(), isEmpty);
          expect(await hasError(), isFalse);
          expect(r.trashCalls, 0);
        },
      );
    }
  });

  group('§8.3 C3 담긴 목록이 지워지거나 보관되면 받은편지함으로 보낸다', () {
    Future<void> expectRehomed(String id) async {
      await send();
      expect(r.serverTaskById(id)?['list_id'], SyncHarness.inboxId);
      expect((await h.localTask(id))!['list_id'], SyncHarness.inboxId);
      expect((await h.localTask(id))!['deleted_at'], isNull);
      expect(await queue(), isEmpty);
      expect(
        notices.where((n) => n.kind == SyncNoticeKind.movedToInbox),
        hasLength(1),
      );
    }

    test('§8.3 K14 이 기기에서 목록을 지움', () async {
      r.rpcHandlers['delete_list'] = (args) {
        r.tables['lists']!.removeWhere((l) => l['id'] == args['p_list_id']);
        return null;
      };
      final id = await kept(listId: 'l2');
      await h.engine.deleteList('l2');
      await expectRehomed(id);
    });

    test('§8.3 K14 다른 기기에서 목록을 지움 (당겨온 삭제 기록)', () async {
      final id = await kept(listId: 'l2');
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      r.addDeletion(
        serverDeletion(
          id: 'd1',
          changedAt: '2026-11-10T09:30:00.000000+00:00',
          tableName: 'lists',
          rowId: 'l2',
        ),
      );
      await h.engine.pull();
      await expectRehomed(id);
    });

    test('§8.3 K14 목록 보관', () async {
      final id = await kept(listId: 'l2');
      await h.engine.archiveList('l2');
      await expectRehomed(id);
    });
  });

  group('§8.3 C4 메모리 DB 모드', () {
    test('§8.3 다시 보내기가 네트워크 실패여도 화면의 글을 지우지 않는다', () async {
      await h.dispose();
      await start(
        store: DriftLocalStore(
          AppDatabase(NativeDatabase.memory()),
          mode: LocalStorageMode(inMemory: true),
        ),
      );
      final id = await kept();
      await edit(id, '둘째');
      r.insertErrors.add(const RemoteException.network());
      await h.engine.resendKept([id]);
      await settle();
      expect((await h.localTask(id))!['title'], '둘째');
      expect((await queue()).single.status, queueKept);
      await h.engine.resendKept([id]);
      await send();
      expect(r.serverTaskById(id)!['title'], '둘째');
    });
  });

  group('§8.3 C5 거절된 새 체크 항목', () {
    late String item;

    Future<void> keptItem() async {
      await h.engine.updateTask('x', {'kind': 'checklist'});
      await h.engine.addChecklistItem('x', '우유');
      await send();
      r.insertRowErrors.add(_limit);
      await h.engine.addChecklistItem('x', '빵');
      await send();
      item = (await queue()).single.keptRowId!;
    }

    test('§8.3 K15 바뀐 것 없이 빠지면 보내지 않고, 다른 항목을 지우면 한 번 보낸다', () async {
      await keptItem();
      final from = r.callLog.length;
      await h.engine.resendKept(['x']);
      await send();
      expect(
        r.callLog.skip(from).where((c) => c.startsWith('insertRow')),
        isEmpty,
      );
      expect((await queue()).single.status, queueKept);

      final other = r.tables['checklist_items']!.single['id']! as String;
      await h.engine.deleteChecklistItem(other);
      await send();
      await h.engine.resendKept(['x']);
      await send();
      expect(r.serverRow('checklist_items', item)!['title'], '빵');
      expect(await queue(), isEmpty);
      expect(await hasError(), isFalse);
    });

    test('§8.3 K15 남은 항목의 이름을 바꾸고 빠지면 새 이름으로 보낸다', () async {
      await keptItem();
      await h.engine.updateRow('checklist_items', item, {'title': '호밀빵'});
      await send();
      await h.engine.resendKept(['x']);
      await send();
      expect(r.serverRow('checklist_items', item)!['title'], '호밀빵');
    });
  });
}
