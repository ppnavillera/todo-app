import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/fake_remote.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 거절 처리·정리·다시 보내기가 글을 잃거나 옛 값을 되살리지 않는가 (00 §8.2-3·§8.3, 3C 2단계 자체 점검).
const _old = '2026-11-10T08:00:00.000000+00:00';

const _limit = RemoteException(status: 422, message: 'LIMIT_EXCEEDED');
const _rls = RemoteException(
  status: 403,
  code: '42501',
  message: 'new row violates row-level security policy',
);

/// 네트워크 끊기, 읽기 붙잡기, 휴지통 할 일 수정 거절(T2 `IN_TRASH`)·없는 목록(RLS)을 흉내 낸다.
class _Remote extends FakeRemote {
  _Remote(super.clock) : super(userId: 'user-a');

  bool offline = false;
  bool loseInsert = false;

  /// 이 할 일 읽기는 요청한 때의 행을 들고 이 Completer 를 기다린다 (한 번).
  String? holdId;
  Completer<void>? hold;

  void _check() {
    if (offline) {
      throw const RemoteException.network();
    }
  }

  @override
  Future<void> insertTask(JsonRow row) async {
    _check();
    if (serverTaskById(row['id']! as String) == null &&
        row['list_id'] != null &&
        serverListById('${row['list_id']}') == null) {
      throw _rls;
    }
    await super.insertTask(row);
    if (loseInsert) {
      loseInsert = false;
      offline = true;
      throw const RemoteException.network();
    }
  }

  @override
  Future<void> insertRow(String table, JsonRow row) async {
    _check();
    // 실제 서버: 없는 할 일의 체크 항목은 RLS 가 거절한다.
    if (table == 'checklist_items' &&
        serverTaskById('${row['task_id']}') == null) {
      throw _rls;
    }
    await super.insertRow(table, row);
  }

  @override
  Future<JsonRow?> fetchRow(String table, String id) async {
    _check();
    final row = await super.fetchRow(table, id);
    final gate = hold;
    if (table == 'tasks' && id == holdId && gate != null) {
      hold = null;
      await gate.future;
    }
    return row;
  }

  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) async {
    _check();
    if (table == 'tasks' && serverTaskById(id)?['deleted_at'] != null) {
      throw const RemoteException(status: 403, message: 'IN_TRASH');
    }
    return super.updateRow(
      table,
      id,
      expectedVersion: expectedVersion,
      changes: changes,
    );
  }
}

void main() {
  late _Remote r;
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

  setUp(() async {
    final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    r = _Remote(clock)..installPurgeTasks();
    h = SyncHarness.create(remote: r, clock: clock);
    notices = [];
    h.engine.notices.listen(notices.add);
    r
      ..addList(serverList(id: SyncHarness.inboxId, changedAt: _old))
      ..addList(
        serverList(id: 'l2', changedAt: _old, isInbox: false, name: '둘'),
      )
      ..addTask(serverTask(id: 'x', changedAt: _old, title: '처음'))
      ..addTask(serverTask(id: 'y', changedAt: _old, listId: 'l2'));
    await h.engine.pull();
    await h.engine.idle();
  });
  tearDown(() => h.dispose());

  Future<List<QueueEntry>> queue() => h.store.queueEntries();

  Future<List<Object?>> heldTexts() async => [
    for (final e in await queue())
      if (e.status == queueHeld) (e.payload['held']! as Map)['title'],
  ];

  Future<void> offline(Future<void> Function() edits) async {
    r.offline = true;
    await edits();
    await settle();
    r.offline = false;
  }

  /// x 의 제목 수정이 옛 코드의 `failed` 로 남은 상태.
  Future<void> legacyUpdate() async {
    await offline(() => h.engine.updateTask('x', {'title': '새'}));
    await h.store.markQueueEntryFailed(
      (await queue()).single.seq,
      'VALIDATION',
    );
  }

  group('§8.2-3 옛 failed 수정의 정리는 낡은 행을 넣지 않는다', () {
    Future<void> whileReading(Future<void> Function() elsewhere) async {
      final gate = Completer<void>();
      r
        ..holdId = 'x'
        ..hold = gate;
      final flushing = h.engine.flush(force: true);
      await pumpEventQueue(times: 100);
      expect(r.hold, isNull, reason: '정리의 읽기가 붙잡혀 있다');
      await elsewhere();
      await h.engine.pull();
      gate.complete();
      await flushing;
      await settle();
    }

    test('§8.2-3 읽는 사이 영구 삭제된 행은 되살리지 않는다', () async {
      await legacyUpdate();
      // 서버가 이미 같은 필드를 바꿨다: 다시 보낼 것이 없어 정리가 읽은 행을 넣고 끝난다.
      r.serverTaskById('x')!
        ..['title'] = '남'
        ..['version'] = 2
        ..['changed_at'] = '2026-11-10T09:02:00.000000+00:00';
      await whileReading(() async {
        r.tables['tasks']!.removeWhere((t) => t['id'] == 'x');
        r.addDeletion(
          serverDeletion(
            id: 'd1',
            changedAt: '2026-11-10T09:30:00.000000+00:00',
            tableName: 'tasks',
            rowId: 'x',
          ),
        );
        // 커서가 겹침 시간보다 뒤로 가, 다음 당겨오기가 d1 을 다시 받지 않는다.
        r.addDeletion(
          serverDeletion(
            id: 'd2',
            changedAt: '2026-11-10T09:40:00.000000+00:00',
            tableName: 'tasks',
            rowId: 'gone',
          ),
        );
      });
      await send();
      expect(await h.localTask('x'), isNull);
      expect(await heldTexts(), ['새']);
    });

    test('§8.2-3 읽는 사이 받은 더 새 행을 옛 행으로 덮지 않는다', () async {
      await legacyUpdate();
      void other(String title, int version) => r.serverTaskById('x')!
        ..['title'] = title
        ..['version'] = version
        ..['changed_at'] = '2026-11-10T09:0$version:00.000000+00:00';
      other('남', 2);
      await whileReading(() async {
        other('최신', 3);
        // 커서가 겹침 시간보다 뒤로 가, 다음 당겨오기가 x 를 다시 받지 않는다.
        r.serverTaskById('y')!
          ..['version'] = 2
          ..['changed_at'] = '2026-11-10T09:30:00.000000+00:00';
      });
      await send();
      expect((await h.localTask('x'))!['title'], '최신');
      expect(await heldTexts(), ['새']);
    });
  });

  group('§8.3 보관하는 글은 마지막에 친 글이다', () {
    Future<String> createdElsewherePurged() async {
      r.addDeletion(
        serverDeletion(
          id: 'd1',
          changedAt: '2026-11-10T08:30:00.000000+00:00',
          tableName: 'tasks',
          rowId: 'task-1',
        ),
      );
      late String id;
      await offline(() async {
        id = (await h.engine.createTask('처음 글', listId: 'l2'))!;
        await h.engine.updateTask(id, {'title': '고친 글', 'content': '본문'});
      });
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      return id;
    }

    test('§8.3 영구 삭제된 새 할 일', () async {
      final id = await createdElsewherePurged();
      await send();
      expect(await h.localTask(id), isNull);
      final held = (await queue()).singleWhere((e) => e.status == queueHeld);
      expect((held.payload['held']! as Map)['title'], '고친 글');
      expect((held.payload['held']! as Map)['content'], '본문');
    });

    test('§8.3 영구 삭제된 새 할 일의 체크 항목 글도 보관한다', () async {
      r.addDeletion(
        serverDeletion(
          id: 'd1',
          changedAt: '2026-11-10T08:30:00.000000+00:00',
          tableName: 'tasks',
          rowId: 'task-1',
        ),
      );
      await offline(() async {
        final id = (await h.engine.createTask('할 일', listId: 'l2'))!;
        await h.engine.updateTask(id, {'kind': 'checklist'});
        await h.engine.addChecklistItem(id, '우유');
      });
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      await send();
      expect(await heldTexts(), containsAll(['할 일', '우유']));
    });

    test('§8.3 할 일이 영구 삭제된 새 체크 항목', () async {
      await h.engine.updateTask('x', {'kind': 'checklist'});
      await send();
      await offline(() async {
        await h.engine.addChecklistItem('x', '우유');
        final item = (await h.store.allRows('checklist_items')).single;
        await h.engine.updateRow('checklist_items', item['id']! as String, {
          'title': '두유',
        });
        await settle();
        // 연결이 돌아오기 전에 다른 곳에서 할 일이 영구 삭제됐다.
        r.tables['tasks']!.removeWhere((t) => t['id'] == 'x');
      });
      await send();
      expect(await heldTexts(), contains('두유'));
      expect(await heldTexts(), isNot(contains('우유')));
    });
  });

  group('§8.3 응답을 잃은 다시 보내기의 차이 수정', () {
    Future<String> lost() async {
      r.insertErrors.add(_limit);
      final id = (await h.engine.createTask('글'))!;
      await send();
      await h.engine.updateTask(id, {'title': '둘째'});
      r.loseInsert = true;
      await h.engine.resendKept([id]);
      await settle();
      return id;
    }

    test('§8.3 차이 수정이 거절되면 고친 글을 버리지 않고 보관하고 안내한다', () async {
      final id = await lost();
      // 서버의 행은 넣은 그대로(version 1)인데 글이 우리보다 옛것이고, 그 수정은 서버가 거절한다. 뒤에 다른 수정은 없다.
      r.serverTaskById(id)!['title'] = '글';
      r.rejectUpdateFor[id] = const RemoteException(
        status: 400,
        message: 'VALIDATION',
      );
      notices.clear();
      r.offline = false;
      await send();
      expect(await heldTexts(), ['둘째']);
      expect(
        notices.where((n) => n.kind == SyncNoticeKind.saveFailed),
        isNotEmpty,
      );
      expect((await queue()).every((e) => e.status == queueHeld), isTrue);
      expect((await h.localTask(id))!['title'], '글');
    });

    test('§8.3 넣은 뒤 휴지통으로 간 행은 휴지통에 두고 다른 글은 보관한다', () async {
      final id = await lost();
      r.serverTaskById(id)!
        ..['title'] = '글'
        ..['deleted_at'] = r.nowText
        ..['version'] = 2
        ..['changed_at'] = r.nowText;
      r.offline = false;
      await send();
      expect(await heldTexts(), ['둘째']);
      expect((await queue()).every((e) => e.status == queueHeld), isTrue);
      expect((await h.localTask(id))!['deleted_at'], isNotNull);
    });

    test('§8.3 다시 만든 내용에서 비운 값(고정 해제)도 차이에 든다', () async {
      r.insertErrors.add(_limit);
      final id = (await h.engine.createTask('글'))!;
      await send();
      await h.engine.updateTask(id, {'title': '둘째'});
      r.loseInsert = true;
      await h.engine.resendKept([id]);
      await settle();
      // 서버에는 고정이 남아 있고, 다시 만든 내용에는 없다(비운 값은 넣기에 싣지 않는다).
      r.serverTaskById(id)!['pinned_at'] = r.nowText;
      r.offline = false;
      await send();
      expect(r.serverTaskById(id)!['pinned_at'], isNull);
      expect(await queue(), isEmpty);
    });
  });

  group('§8.3 응답을 잃은 뒤 다른 기기가 고친 행', () {
    test('§8.3 다시 보내며 다른 기기의 값을 덮지 않고 다른 글은 보관한다', () async {
      r.insertErrors.add(_limit);
      final id = (await h.engine.createTask('글'))!;
      await send();
      await h.engine.updateTask(id, {'title': '둘째'});
      r.loseInsert = true;
      await h.engine.resendKept([id]);
      await settle();
      r.serverTaskById(id)!
        ..['title'] = '남의 글'
        ..['due_local'] = '2026-11-12T00:00:00'
        ..['version'] = 2
        ..['changed_at'] = r.nowText;
      r.offline = false;
      await send();
      final server = r.serverTaskById(id)!;
      expect(server['title'], '남의 글');
      expect(server['due_local'], '2026-11-12T00:00:00');
      expect((await h.localTask(id))!['title'], '남의 글');
      expect((await h.localTask(id))!['due_local'], '2026-11-12T00:00:00');
      expect(await heldTexts(), ['둘째']);
      expect((await queue()).every((e) => e.status == queueHeld), isTrue);
    });
  });

  group('§8.3 받은편지함으로 옮길 때의 상위 연결', () {
    test('§8.3 E3 목록과 함께 부모가 휴지통에 갔으면 남은 하위의 연결을 비운다', () async {
      r.insertErrors.add(_limit);
      final id = (await h.engine.createTask(
        '하위',
        listId: 'l2',
        parentId: 'y',
      ))!;
      await send();
      r.tables['lists']!.removeWhere((l) => l['id'] == 'l2');
      r.serverTaskById('y')!
        ..['deleted_at'] = r.nowText
        ..['version'] = 2
        ..['changed_at'] = r.nowText;
      r.addDeletion(
        serverDeletion(
          id: 'd1',
          changedAt: '2026-11-10T09:30:00.000000+00:00',
          tableName: 'lists',
          rowId: 'l2',
        ),
      );
      await send();
      final row = (await h.localTask(id))!;
      expect([row['list_id'], row['parent_id']], [SyncHarness.inboxId, null]);
      expect(r.serverTaskById(id)!['parent_id'], isNull);
    });
  });

  group('§5.11.8 다시 보내는 부모를 지울 때', () {
    test('§5.11.8 센 하위는 함께 지워지고 서버에 올라가지 않는다', () async {
      r.insertErrors.add(_limit);
      final parent = (await h.engine.createTask('부모'))!;
      await send();
      await h.engine.updateTask(parent, {'title': '고친 부모'});
      r.offline = true;
      await h.engine.resendKept([parent]);
      await settle();
      final child = (await h.engine.createTask('하위', parentId: parent))!;
      await settle();
      expect((await h.engine.permanentDeleteOf(parent))?.count, 2);
      await h.engine.deleteTask(parent);
      r.offline = false;
      await send();
      expect(await h.localTask(child), isNull);
      expect(r.serverTaskById(child), isNull);
      expect(r.serverTaskById(parent), isNull);
      expect(await queue(), isEmpty);
    });

    test('§5.11.8 이미 지운 하위는 세지 않는다', () async {
      r.insertErrors.add(_limit);
      final parent = (await h.engine.createTask('부모'))!;
      await send();
      await h.engine.updateTask(parent, {'title': '고친 부모'});
      r.offline = true;
      await h.engine.resendKept([parent]);
      await settle();
      final child = (await h.engine.createTask('하위', parentId: parent))!;
      await h.engine.createTask('남길 하위', parentId: parent);
      await settle();
      await h.engine.deleteTask(child);
      await settle();
      expect((await h.engine.permanentDeleteOf(parent))?.count, 2);
      await h.engine.deleteTask(parent);
      r.offline = false;
      await send();
      expect(r.serverTaskById(child), isNull);
      expect(await h.localTask(child), isNull);
      expect(await queue(), isEmpty);
    });
  });
}
