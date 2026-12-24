@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/fake_remote.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.1·§8.3 「내 수정이 내 삭제를 취소하지 않는다」 (3C 후속 H3).
/// 삭제의 기대 version 은 **내 쓰기가 올린 만큼만** 올라간다. 그 사이 다른 기기가 고쳤으면 삭제는 취소된다.

/// 끊기([down])와 「서버는 반영했는데 응답만 유실」([loseUpdates])을 흉내 낸다.
class NetRemote extends FakeRemote {
  NetRemote(super.clock) : super(userId: 'user-a');

  bool down = false;
  int loseUpdates = 0;

  void _check() {
    if (down) {
      throw const RemoteException.network();
    }
  }

  @override
  Future<void> insertTask(JsonRow row) async {
    _check();
    await super.insertTask(row);
  }

  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) async {
    _check();
    final row = await super.updateRow(
      table,
      id,
      expectedVersion: expectedVersion,
      changes: changes,
    );
    if (loseUpdates > 0) {
      loseUpdates--;
      throw const RemoteException.network('response lost');
    }
    return row;
  }

  @override
  Future<void> trashTasks({
    required List<String> taskIds,
    required Map<String, int> expectedVersions,
  }) async {
    _check();
    await super.trashTasks(
      taskIds: taskIds,
      expectedVersions: expectedVersions,
    );
  }

  @override
  Future<Object?> rpc(String name, JsonRow args) async {
    _check();
    return super.rpc(name, args);
  }

  @override
  Future<JsonRow?> fetchRow(String table, String id) async {
    _check();
    return super.fetchRow(table, id);
  }

  /// 서버 R12 `rename_tag`·`delete_tag`: 태그가 붙은 할 일마다 version 이 1 오른다.
  void installTagRpcs() {
    void touch(JsonRow row) => row
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = nowText;
    rpcHandlers['rename_tag'] = (args) {
      final from = args['p_name']! as String;
      final to = args['p_new_name']! as String;
      final tag = tables['tags']!.where((t) => t['name'] == from).firstOrNull;
      if (tag == null) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      tag['name'] = to;
      touch(tag);
      for (final task in tables['tasks']!) {
        final tags = [for (final t in (task['tags'] as List? ?? [])) '$t'];
        if (tags.contains(from)) {
          task['tags'] = [for (final t in tags) t == from ? to : t];
          touch(task);
        }
      }
      return null;
    };
    rpcHandlers['delete_tag'] = (args) {
      final name = args['p_name']! as String;
      tables['tags']!.removeWhere((t) => t['name'] == name);
      for (final task in tables['tasks']!) {
        final tags = [for (final t in (task['tags'] as List? ?? [])) '$t'];
        if (tags.contains(name)) {
          task['tags'] = [
            for (final t in tags)
              if (t != name) t,
          ];
          touch(task);
        }
      }
      return null;
    };
  }
}

const old = '2026-11-10T08:00:00.000000+00:00';

void main() {
  late NetRemote r;
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    r = NetRemote(clock)
      ..installSetTaskStatus()
      ..installChecklistRpcs()
      ..installTagRpcs();
    h = SyncHarness.create(remote: r, clock: clock);
    notices = [];
    h.engine.notices.listen(notices.add);
    r
      ..addList(serverList(id: SyncHarness.inboxId, changedAt: old))
      ..addTask(serverTask(id: 'x', changedAt: old))
      ..addTask({
        ...serverTask(id: 'tagged', changedAt: old),
        'tags': ['home'],
      })
      ..addTask(serverTask(id: 'parent', changedAt: old))
      ..addTask({
        ...serverTask(id: 'child', changedAt: old),
        'parent_id': 'parent',
      })
      ..addTask({
        ...serverTask(id: 'check', changedAt: old),
        'kind': 'checklist',
      });
    r.tables['tags']!.add(
      tableRow('tags', 'tg', changedAt: old, extra: {'name': 'home'}),
    );
    for (final (id, order) in [('i1', 1.0), ('i2', 2.0)]) {
      r.tables['checklist_items']!.add(
        tableRow(
          'checklist_items',
          id,
          changedAt: old,
          extra: {
            'task_id': 'check',
            'title': id,
            'is_checked': false,
            'sort_order': order,
          },
        ),
      );
    }
    await h.engine.pull();
    await h.engine.idle();
  });
  tearDown(() => h.dispose());

  Future<void> settle() async {
    await h.engine.idle();
    await pumpEventQueue(times: 100);
    await h.engine.idle();
  }

  Future<void> sendAll() async {
    r.down = false;
    for (var i = 0; i < 3; i++) {
      await h.engine.flush(force: true);
      await settle();
      await h.engine.pull();
      await settle();
    }
    expect(await h.store.queueEntries(), isEmpty, reason: '전제: 다 보냈다');
  }

  Future<bool> localDeleted(String id) async =>
      (await h.localTask(id))!['deleted_at'] != null;

  Future<void> expectTrashed(String id, {bool noNotice = true}) async {
    await sendAll();
    expect(
      [r.serverTaskById(id)!['deleted_at'] != null, await localDeleted(id)],
      [true, true],
      reason: '삭제가 풀렸다 [서버, 로컬]',
    );
    if (noNotice) {
      expect(notices, isEmpty);
    }
  }

  Future<void> expectCancelled(String id) async {
    await sendAll();
    expect(
      [r.serverTaskById(id)!['deleted_at'] != null, await localDeleted(id)],
      [false, false],
      reason: '다른 기기가 고친 것을 삭제했다 [서버, 로컬]',
    );
    expect(
      notices.map((n) => n.kind),
      contains(SyncNoticeKind.changedElsewhere),
    );
  }

  /// 다른 기기의 수정 한 번.
  void elsewhere(String id, JsonRow changes) {
    final row = r.serverTaskById(id)!;
    row
      ..addAll(changes)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = r.nowText;
  }

  group('§8.3 H3 평가자 재현', () {
    test('§8.1 E1 끊긴 동안 제목을 고치고 지운 뒤 다시 이어짐', () async {
      r.down = true;
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      await h.engine.deleteTask('x');
      await expectTrashed('x');
    });
    test('§8.1 E2 (대조) 고친 것이 다 보내진 뒤 지움', () async {
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      await h.engine.pull();
      await h.engine.deleteTask('x');
      await expectTrashed('x');
    });
    test('§8.1 E3 온라인에서 고치자마자 지움', () async {
      await h.engine.updateTask('x', {'title': '새'});
      await h.engine.deleteTask('x');
      await expectTrashed('x');
    });
    test('§8.1 E4 끊긴 동안 두 번 고치고 지움', () async {
      r.down = true;
      await h.engine.updateTask('x', {'priority': 5});
      await settle();
      await h.engine.updateTask('x', {'title': '셋'});
      await h.engine.deleteTask('x');
      await expectTrashed('x');
    });
  });

  group('§8.3 H3 내 쓰기 뒤의 삭제', () {
    test('§8.1 H3-a 끊긴 채 만들기 → 고치기 → 지우기 → 연결', () async {
      r.down = true;
      final id = (await h.engine.createTask('새 일'))!;
      await settle();
      await h.engine.updateTask(id, {'title': '고친 일'});
      await h.engine.deleteTask(id);
      await expectTrashed(id);
    });

    test('§8.1 H3-b 수정 응답이 온 뒤에도 보내기 전 삭제는 로컬에 남는다', () async {
      r.updateGate = Completer<void>();
      r.trashGate = Completer<void>();
      await h.engine.updateTask('x', {'title': '새'});
      await pumpEventQueue(times: 50);
      await h.engine.deleteTask('x');
      r.updateGate!.complete();
      await pumpEventQueue(times: 100);
      expect(r.trashCalls, 1, reason: '전제: 삭제를 보내는 중');
      expect(await localDeleted('x'), isTrue);
      r.trashGate!.complete();
      await expectTrashed('x');
    });

    for (final offline in [true, false]) {
      final name = offline ? '끊긴 채' : '온라인';
      test('§8.1 H3-c $name 완료 → 지우기', () async {
        r.down = offline;
        await h.engine.completeTask('x');
        await h.engine.deleteTask('x');
        await expectTrashed('x');
        expect(r.serverTaskById('x')!['status'], 'completed');
      });

      test('§8.1 H3-d $name 태그 이름 바꾸기 → 지우기', () async {
        r.down = offline;
        await h.engine.renameTag('home', 'work');
        await h.engine.deleteTask('tagged');
        await expectTrashed('tagged');
        expect(r.serverTaskById('tagged')!['tags'], ['work']);
      });

      test('§8.1 H3-d $name 태그 지우기 → 지우기', () async {
        r.down = offline;
        await h.engine.deleteTag('home');
        await h.engine.deleteTask('tagged');
        await expectTrashed('tagged');
      });

      test('§8.1 H3-d $name 태그 이름 바꾸기 → 완료 (둘 다 반영)', () async {
        r.down = offline;
        await h.engine.renameTag('home', 'work');
        await h.engine.completeTask('tagged');
        await sendAll();
        expect(r.serverTaskById('tagged')!['status'], 'completed');
        expect(r.serverTaskById('tagged')!['tags'], ['work']);
        expect(notices, isEmpty);
      });

      test('§8.1 H3-d $name 태그 이름 두 번 → 제목 고치기 → 지우기', () async {
        r.down = offline;
        await h.engine.renameTag('home', 'work');
        await h.engine.updateTask('tagged', {'title': '새'});
        await h.engine.renameTag('work', 'desk');
        await h.engine.deleteTask('tagged');
        await expectTrashed('tagged');
        expect(r.serverTaskById('tagged')!['title'], '새');
        expect(r.serverTaskById('tagged')!['tags'], ['desk']);
      });

      test('§8.1 H3-e $name 부모 완료(하위 함께) → 하위 지우기', () async {
        r.down = offline;
        await h.engine.completeTask('parent');
        await h.engine.deleteTask('child');
        await expectTrashed('child');
        expect(r.serverTaskById('child')!['status'], 'completed');
      });

      test('§8.1 H3-f $name 항목 체크(진행률) → 할 일 지우기', () async {
        r.down = offline;
        await h.engine.setChecklistItemChecked('i1', checked: true);
        await h.engine.deleteTask('check');
        await expectTrashed('check');
      });

      test('§8.1 H3-f $name 마지막 항목까지 체크(자동 완료) → 지우기', () async {
        r.down = offline;
        await h.engine.setChecklistItemChecked('i1', checked: true);
        await h.engine.setChecklistItemChecked('i2', checked: true);
        await h.engine.deleteTask('check');
        await expectTrashed('check');
        expect(r.serverTaskById('check')!['status'], 'completed');
      });

      test('§8.1 H3 $name 체크리스트로 전환 → 지우기', () async {
        r.serverTaskById('x')!['content'] = '한 줄';
        await h.engine.pull();
        r.down = offline;
        await h.engine.switchToChecklist('x');
        await h.engine.deleteTask('x');
        await expectTrashed('x');
      });
    }

    test('§8.2 H3-g 삭제가 보류인 채 더 높은 version 의 행을 받아도 로컬 삭제는 남는다', () async {
      r.down = true;
      await h.engine.deleteTask('x');
      await settle();
      elsewhere('x', {'title': '남이 바꿈'});
      r.down = false;
      r.trashGate = Completer<void>();
      await h.engine.pull();
      expect(await localDeleted('x'), isTrue);
      r.trashGate!.complete();
    });
  });

  group('§8.3 H3 응답만 잃은 내 쓰기', () {
    test('§8.1 H3-h 제목 수정이 반영되고 응답만 유실 → 지우기 → 재전송', () async {
      r.loseUpdates = 1;
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      await h.engine.deleteTask('x');
      await expectTrashed('x');
    });

    test('§8.1 H3-h 응답 유실 뒤 두 번째 수정과 삭제', () async {
      r.loseUpdates = 1;
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      await h.engine.updateTask('x', {'priority': 3});
      await h.engine.deleteTask('x');
      await expectTrashed('x');
    });

    test('§8.1 H3-i 완료가 반영되고 응답만 유실 → 지우기 → 재전송', () async {
      r.rpcLoseResponses = 1;
      await h.engine.completeTask('x');
      await settle();
      await h.engine.deleteTask('x');
      await expectTrashed('x');
    });

    test('§8.1 H3-i 부모 완료 응답 유실 → 하위 지우기', () async {
      r.rpcLoseResponses = 1;
      await h.engine.completeTask('parent');
      await settle();
      await h.engine.deleteTask('child');
      await expectTrashed('child');
    });

    test('§8.1 H3-i 항목 체크 응답 유실 → 할 일 지우기', () async {
      r.rpcLoseResponses = 1;
      await h.engine.setChecklistItemChecked('i1', checked: true);
      await settle();
      await h.engine.deleteTask('check');
      // R9 재전송은 지금처럼 충돌로 읽혀 안내가 난다. 삭제는 남아야 한다.
      await expectTrashed('check', noNotice: false);
    });
  });

  group('§8.3 H3 대조: 다른 기기가 고쳤으면 삭제가 취소된다', () {
    test('§8.3 U1 다른 기기가 먼저 고침 → 내 삭제', () async {
      r.down = true;
      await h.engine.deleteTask('x');
      await settle();
      elsewhere('x', {'title': '남'});
      await expectCancelled('x');
    });

    test('§8.3 U3 내 수정 → 다른 기기 수정(다른 필드) → 내 삭제', () async {
      r.down = true;
      await h.engine.updateTask('x', {'priority': 3});
      await settle();
      await h.engine.deleteTask('x');
      elsewhere('x', {'title': '남'});
      await expectCancelled('x');
    });

    test('§8.3 수정 응답 유실 → 다른 기기 수정 → 내 삭제', () async {
      r.loseUpdates = 1;
      await h.engine.updateTask('x', {'title': '새'});
      await settle();
      await h.engine.deleteTask('x');
      elsewhere('x', {'priority': 5});
      await expectCancelled('x');
    });

    test('§8.3 완료 응답 유실 → 다른 기기 수정 → 내 삭제', () async {
      r.rpcLoseResponses = 1;
      await h.engine.completeTask('x');
      await settle();
      await h.engine.deleteTask('x');
      elsewhere('x', {'title': '남'});
      await expectCancelled('x');
    });

    test('§8.3 다른 기기 수정 → 태그 이름 바꾸기 → 내 삭제', () async {
      r.down = true;
      await h.engine.renameTag('home', 'work');
      await h.engine.deleteTask('tagged');
      elsewhere('tagged', {'title': '남'});
      await expectCancelled('tagged');
    });

    test('§8.3 다른 기기가 태그를 떼며 제목을 고침 → 태그 지우기 → 내 삭제', () async {
      r.down = true;
      await h.engine.deleteTag('home');
      await h.engine.deleteTask('tagged');
      elsewhere('tagged', {'title': '남', 'tags': <String>[]});
      await expectCancelled('tagged');
    });

    test('§8.3 태그 이름 바꾸기 반영 뒤 다른 기기 수정 → 내 삭제', () async {
      final rename = r.rpcHandlers['rename_tag']!;
      r.rpcHandlers['rename_tag'] = (args) {
        rename(args);
        elsewhere('tagged', {'title': '남'});
        return null;
      };
      await h.engine.renameTag('home', 'work');
      await h.engine.deleteTask('tagged');
      await expectCancelled('tagged');
    });

    test('§8.3 다른 기기가 하위를 고침 → 부모 완료 → 하위 삭제', () async {
      r.down = true;
      await h.engine.completeTask('parent');
      await h.engine.deleteTask('child');
      elsewhere('child', {'title': '남'});
      await expectCancelled('child');
    });

    test('§8.3 다른 기기가 할 일을 고침 → 항목 체크 → 할 일 삭제', () async {
      r.down = true;
      await h.engine.setChecklistItemChecked('i1', checked: true);
      await h.engine.deleteTask('check');
      elsewhere('check', {'title': '남'});
      await expectCancelled('check');
    });
  });
}
