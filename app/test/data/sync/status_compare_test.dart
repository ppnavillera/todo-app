import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

/// 남이 바꾼 상태를 내 완료가 덮지 않는다 (00 §8.3, Q225, 사람 결정 2026-12-26): 덮기 전에 견줘, 서버 값을 두고 알린다.
void main() {
  late ConflictBed b;

  Future<void> start({String kind = 'text', bool child = false}) async {
    b = await ConflictBed.start(kind: kind);
    if (child) {
      b.h.remote.addTask({
        ...serverTask(id: 'k', changedAt: ConflictBed.at, title: '하위'),
        'parent_id': 'x',
        'content': '',
        'status': 'open',
        'completed_at': null,
      });
      await b.h.engine.pull();
      await b.h.engine.idle();
    }
  }

  /// 쓰기만 끊는다. 당겨오기는 된다.
  void offline() {
    final down = List.filled(200, const RemoteException.network());
    b.h.remote.rpcErrors.addAll(down);
    b.h.remote.updateErrors.addAll(down);
    b.h.remote.trashErrors.addAll(down);
  }

  Future<void> online() async {
    b.h.remote.rpcErrors.clear();
    b.h.remote.updateErrors.clear();
    b.h.remote.trashErrors.clear();
    for (var i = 0; i < 3; i++) {
      await b.online();
    }
  }

  Map<String, Object?> server(String id) => b.h.remote.serverTaskById(id)!;

  Future<Map<String, Object?>> local(String id) async =>
      (await b.h.localTask(id))!;

  Future<void> idle() => b.h.engine.idle();

  Future<void> title(String id, String text) async {
    final seen = (await local(id))['title'];
    await b.h.engine.updateTask(
      id,
      {'title': text},
      autosave: true,
      seen: {'title': seen},
    );
    await idle();
  }

  Future<void> complete(String id) async {
    await b.h.engine.completeTask(id);
    await idle();
  }

  Future<void> reopen(String id) async {
    await b.h.engine.reopenTask(id);
    await idle();
  }

  Future<void> delete(String id) async {
    await b.h.engine.deleteTask(id);
    await idle();
  }

  void abandon(String id) => b.other('tasks', id, {'status': 'abandoned'});

  /// 서버의 상태가 남고, 로컬이 같고, 알렸다.
  Future<void> expectStatus(
    String id,
    String status, {
    required bool noticed,
  }) async {
    expect(server(id)['status'], status, reason: '서버 $id');
    expect((await local(id))['status'], status, reason: '로컬 $id');
    expect(b.kinds, noticed ? isNotEmpty : isEmpty);
    expect(await b.h.store.queueEntries(), isEmpty);
  }

  Future<void> check(String id) async {
    await b.h.engine.setChecklistItemChecked(id, checked: true);
    await idle();
  }

  group('§8.3 Q225 끊긴 채 제목을 고치고 완료하는 사이 남이 포기', () {
    test('§8.3 서버의 포기가 남고 내 제목은 들어간다', () async {
      await start();
      offline();
      await title('x', '내 제목');
      await complete('x');
      abandon('x');
      await online();

      expect(server('x')['title'], '내 제목');
      await expectStatus('x', 'abandoned', noticed: true);
      await b.dispose();
    });

    test('§8.3 함께 닫은 하위도 서버 값으로 열린다', () async {
      await start(child: true);
      offline();
      await title('x', '내 제목');
      await complete('x');
      abandon('x');
      await online();

      await expectStatus('x', 'abandoned', noticed: true);
      await expectStatus('k', 'open', noticed: true);
      await b.dispose();
    });

    test('§8.3 제목을 두 번 고쳤어도 같다', () async {
      await start();
      offline();
      await title('x', '내 제목');
      await complete('x');
      await title('x', '내 둘째 제목');
      abandon('x');
      await online();

      expect(server('x')['title'], '내 둘째 제목');
      await expectStatus('x', 'abandoned', noticed: true);
      await b.dispose();
    });

    test('§8.3 되돌리기까지 눌렀어도 서버의 포기가 남는다', () async {
      await start();
      offline();
      await title('x', '내 제목');
      await complete('x');
      await reopen('x');
      abandon('x');
      await online();

      await expectStatus('x', 'abandoned', noticed: true);
      await b.dispose();
    });
  });

  group('§8.3 Q225 계속 들어가는 것', () {
    test('§5.5 하위 제목 수정, 부모 완료, 하위 되돌리기 (기기 하나)', () async {
      await start(child: true);
      offline();
      await title('k', '내 하위');
      await complete('x');
      await reopen('k');
      await online();

      await expectStatus('x', 'completed', noticed: false);
      await expectStatus('k', 'open', noticed: false);
      await b.dispose();
    });

    // 되돌리기가 본 「완료」는 아직 보내지 않은 내 부모 완료가 만든 것이다. 그것을 남의 변경으로 보면 되돌리기의 기대
    // version 이 뒤처진 채 남아, 로컬이 「가려짐」으로 보이고 뒤의 삭제가 거짓으로 취소된다.
    test('§8.3 하위 제목 수정, 부모 완료, 하위 되돌리기, 하위 삭제 (기기 하나)', () async {
      await start(child: true);
      offline();
      await title('k', '내 하위');
      await complete('x');
      await reopen('k');
      await delete('k');
      await online();

      expect(server('k')['deleted_at'], isNotNull);
      expect(b.kinds, isEmpty);
      expect(await b.h.store.queueEntries(), isEmpty);
      await b.dispose();
    });

    test('§8.3 같은 순서에서 제목 수정의 응답을 잃었다', () async {
      await start(child: true);
      var lost = false;
      b.h.remote.afterUpdate = (table, row) {
        if (!lost) {
          lost = true;
          throw const RemoteException.network('response lost');
        }
      };
      final down = List.filled(200, const RemoteException.network());
      b.h.remote.rpcErrors.addAll(down);
      b.h.remote.trashErrors.addAll(down);
      await title('k', '내 하위');
      await complete('x');
      await reopen('k');
      await delete('k');
      await online();

      expect(server('k')['deleted_at'], isNotNull);
      expect(b.kinds, isEmpty);
      expect(await b.h.store.queueEntries(), isEmpty);
      await b.dispose();
    });

    test('§5.5 제목 수정, 마지막 항목 체크, 되돌리기, 삭제 (기기 하나)', () async {
      await start(kind: 'checklist');
      offline();
      await title('x', '내 제목');
      await check('i0');
      await check('i1');
      await reopen('x');
      await delete('x');
      await online();

      expect(server('x')['deleted_at'], isNotNull);
      expect(b.kinds, isEmpty);
      expect(await b.h.store.queueEntries(), isEmpty);
      await b.dispose();
    });

    test('§5.5 제목 수정의 응답을 잃음, 체크 풀어 다시 열고 완료, 삭제 (기기 하나)', () async {
      await start(kind: 'checklist');
      await check('i0');
      await check('i1');
      await b.h.engine.flush(force: true);
      await idle();
      await b.h.engine.pull();
      await idle();
      expect(server('x')['status'], 'completed');
      var lost = false;
      b.h.remote.afterUpdate = (table, row) {
        if (!lost) {
          lost = true;
          throw const RemoteException.network('response lost');
        }
      };
      final down = List.filled(200, const RemoteException.network());
      b.h.remote.rpcErrors.addAll(down);
      b.h.remote.trashErrors.addAll(down);
      await title('x', '내 제목');
      await b.h.engine.setChecklistItemChecked('i0', checked: false);
      await idle();
      expect((await local('x'))['status'], 'open');
      await complete('x');
      await delete('x');
      await online();

      expect(server('x')['deleted_at'], isNotNull);
      expect(b.kinds, isEmpty);
      expect(await b.h.store.queueEntries(), isEmpty);
      await b.dispose();
    });

    test('§8.3 하위 제목 수정, 부모 완료, 하위 되돌리기, 남이 하위를 포기', () async {
      await start(child: true);
      offline();
      await title('k', '내 하위');
      await complete('x');
      await reopen('k');
      abandon('k');
      await online();

      expect(server('k')['title'], '내 하위');
      await expectStatus('k', 'abandoned', noticed: true);
      await b.dispose();
    });

    test('§8.3 포기가 보인 뒤에 되돌리기', () async {
      await start();
      offline();
      await title('x', '내 제목');
      abandon('x');
      await b.h.engine.pull();
      await idle();
      expect((await local('x'))['status'], 'abandoned');
      await reopen('x');
      await online();

      await expectStatus('x', 'open', noticed: false);
      await b.dispose();
    });

    test('§8.3 체크를 풀어 다시 연 뒤 완료, 남이 항목을 풀고 진행률을 바꾼 채 포기', () async {
      await start(kind: 'checklist');
      await check('i0');
      await check('i1');
      await online();
      expect(server('x')['status'], 'completed');
      offline();
      await b.h.engine.setChecklistItemChecked('i0', checked: false);
      await idle();
      await complete('x');
      // 다른 기기가 다른 항목을 풀어 다시 연 뒤 포기했다. 그래서 내 체크 풀기는 서버의 상태를 바꾸지 않는다.
      b.other('checklist_items', 'i1', {'is_checked': false});
      b.other('tasks', 'x', {'status': 'abandoned', 'progress': 0});
      await online();

      expect(server('x')['status'], 'abandoned');
      expect((await local('x'))['status'], 'abandoned');
      expect(b.kinds, isNotEmpty);
      expect(await b.h.store.queueEntries(), isEmpty);
      await b.dispose();
    });

    test('§8.3 남이 우선순위만 바꿨다', () async {
      await start();
      offline();
      await title('x', '내 제목');
      await complete('x');
      b.other('tasks', 'x', {'priority': 5});
      await online();

      expect(server('x')['priority'], 5);
      await expectStatus('x', 'completed', noticed: false);
      await b.dispose();
    });

    test('§8.3 남이 먼저 완료했으면 알리지 않고 완료 시각은 서버 값이다', () async {
      await start();
      offline();
      await title('x', '내 제목');
      await complete('x');
      b.other('tasks', 'x', {
        'status': 'completed',
        'completed_at': '2026-11-10T07:00:00.000000Z',
      });
      await online();

      expect(server('x')['completed_at'], '2026-11-10T07:00:00.000000Z');
      expect((await local('x'))['completed_at'], server('x')['completed_at']);
      await expectStatus('x', 'completed', noticed: false);
      await b.dispose();
    });
  });

  // 누를 때 화면의 상태가 낡을 수 있다 (보류 중인 상태 호출이 화면에서 잠깐 빠진 사이). 내 상태 호출이 들어가면 그 뒤의
  // 것이 견줄 상태는 내가 만든 그 상태다 (두 기기 무작위 「one」이 찾은 것).
  group('§8.3 Q225 내가 바꾼 상태는 남의 변경이 아니다', () {
    Future<void> expectQuiet(String id, String status) async {
      await expectStatus(id, status, noticed: false);
      await b.dispose();
    }

    Future<void> completedAndSynced({
      String kind = 'text',
      bool child = false,
    }) async {
      await start(kind: kind, child: child);
      await complete(child ? 'k' : 'x');
      await online();
      expect(server(child ? 'k' : 'x')['status'], 'completed');
    }

    test('§8.3 되돌리기가 빠져 보인 사이에 또 되돌리고 완료', () async {
      await completedAndSynced();
      offline();
      await reopen('x');
      await title('x', '내 제목');
      // 화면이 다시 「완료」로 보인다.
      final row = (await local('x'));
      await b.h.store.putRow('tasks', {...row, 'status': 'completed'});
      await reopen('x');
      await complete('x');
      await online();

      await expectQuiet('x', 'completed');
    });

    test('§5.5 되돌리고 완료한 뒤 체크를 풀어 다시 열고 완료', () async {
      await start(kind: 'checklist');
      await check('i0');
      await check('i1');
      await online();
      offline();
      await reopen('x');
      await complete('x');
      await b.h.engine.setChecklistItemChecked('i0', checked: false);
      await idle();
      await title('x', '내 제목');
      await complete('x');
      await online();

      await expectQuiet('x', 'completed');
    });

    test('§5.5 되돌린 뒤 항목을 모두 체크해 닫고 또 되돌림', () async {
      await start(kind: 'checklist');
      offline();
      await complete('x');
      await reopen('x');
      await check('i0');
      await check('i1');
      await reopen('x');
      await online();

      await expectQuiet('x', 'open');
    });

    test('§8.3 하위를 되돌리고 부모를 완료한 뒤 하위를 또 되돌림', () async {
      await completedAndSynced(child: true);
      offline();
      await reopen('k');
      await complete('x');
      await reopen('k');
      await online();

      await expectQuiet('k', 'open');
    });
  });

  group('§8.3 Q225 뒤에 선 부모 완료가 하위를 함께 닫는다', () {
    for (final kind in ['text', 'checklist']) {
      test('§8.3 하위 완료 → 되돌리기 → 부모 완료 → 하위 되돌리기 (기기 하나, $kind)', () async {
        await start(kind: kind, child: true);
        offline();
        await complete('k');
        await reopen('k');
        await complete('x');
        await reopen('k');
        await online();

        expect(server('x')['status'], 'completed');
        await expectStatus('k', 'open', noticed: false);
        await b.dispose();
      });
    }

    test('§8.3 부모 완료가 들어간 직후 남이 하위를 포기: 내 되돌리기가 덮지 않는다', () async {
      await start(child: true);
      offline();
      await complete('x');
      await reopen('k');
      var abandoned = false;
      // 서버가 하위를 닫고 답한 뒤, 앱이 하위 행을 읽기 전이다.
      final close = b.h.remote.rpcHandlers['set_task_status']!;
      b.h.remote.rpcHandlers['set_task_status'] = (args) {
        final result = close(args);
        if (!abandoned && server('k')['status'] == 'completed') {
          abandoned = true;
          abandon('k');
        }
        return result;
      };
      await online();

      expect(abandoned, isTrue);
      await expectStatus('k', 'abandoned', noticed: true);
      await b.dispose();
    });
  });

  group('§5.5 Q225 마지막 항목 체크로 닫히는 길', () {
    Future<void> checkAll() async {
      offline();
      await check('i0');
      await check('i1');
      expect((await local('x'))['status'], 'completed');
    }

    Future<void> expectChecked() async {
      for (final id in ['i0', 'i1']) {
        expect(
          b.h.remote.serverRow('checklist_items', id)!['is_checked'],
          isTrue,
        );
        expect(
          (await b.h.store.getRow('checklist_items', id))!['is_checked'],
          isTrue,
        );
      }
    }

    test('§8.3 남이 포기했으면 항목은 체크되고 할 일은 서버의 포기다', () async {
      await start(kind: 'checklist');
      await checkAll();
      abandon('x');
      await online();

      await expectChecked();
      await expectStatus('x', 'abandoned', noticed: true);
      await b.dispose();
    });

    test('§8.3 남의 변경이 없으면 완료되고 알리지 않는다', () async {
      await start(kind: 'checklist');
      await checkAll();
      await online();

      await expectChecked();
      await expectStatus('x', 'completed', noticed: false);
      await b.dispose();
    });

    test('§8.3 남이 우선순위만 바꿨으면 완료되고 알리지 않는다', () async {
      await start(kind: 'checklist');
      await checkAll();
      b.other('tasks', 'x', {'priority': 5});
      await online();

      await expectChecked();
      await expectStatus('x', 'completed', noticed: false);
      await b.dispose();
    });

    test('§8.3 남이 먼저 완료했으면 알리지 않고 완료 시각은 서버 값이다', () async {
      await start(kind: 'checklist');
      await checkAll();
      b.other('tasks', 'x', {
        'status': 'completed',
        'completed_at': '2026-11-10T07:00:00.000000Z',
      });
      await online();

      await expectChecked();
      expect(server('x')['completed_at'], '2026-11-10T07:00:00.000000Z');
      await expectStatus('x', 'completed', noticed: false);
      await b.dispose();
    });

    test('§8.3 보내기 직전에 할 일을 읽지 못하면 보내지 않고 다시 한다', () async {
      await start(kind: 'checklist');
      await checkAll();
      abandon('x');
      b.h.remote.rpcErrors.clear();
      b.h.remote.fetchErrorsByTable['tasks'] = List.filled(
        1,
        const RemoteException.network(),
      );
      await online();

      await expectChecked();
      await expectStatus('x', 'abandoned', noticed: true);
      await b.dispose();
    });
  });
}
