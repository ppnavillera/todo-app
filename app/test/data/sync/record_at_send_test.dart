import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 뒤에 선 완료·삭제를 올릴 때 견주는 version 은 RPC 를 **보내기 시작할 때**의 것이다 (00 §8.3, Q224 합9). 넣을 때 적은 값은
/// 앞의 내 쓰기나 당겨온 변경을 따라가지 못해, 남의 글이 없는데도 내 완료·삭제가 취소됐다.
void main() {
  const at = '2026-11-10T08:30:00.000000+00:00';
  late SyncHarness h;
  late List<SyncNotice> notices;

  Future<void> tree() async {
    h = await detailEngineHarness();
    // 진짜 서버처럼: 태그가 이미 없으면 NOT_FOUND (다시 보낸 호출).
    void retag(JsonRow args, List<String> Function(List<String>) change) {
      final tag = h.remote.tables['tags']!.where(
        (t) => t['name'] == args['p_name'],
      );
      if (tag.isEmpty) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      for (final row in h.remote.tables['tasks']!) {
        final tags = (row['tags'] as List).cast<String>();
        if (tags.contains(args['p_name'])) {
          row['tags'] = change(tags);
          row['version'] = (row['version']! as int) + 1;
          row['changed_at'] = h.remote.nowText;
        }
      }
    }

    h.remote.rpcHandlers['rename_tag'] = (args) {
      retag(args, (_) => [args['p_new_name']! as String]);
      for (final tag in h.remote.tables['tags']!) {
        if (tag['name'] == args['p_name']) {
          tag['name'] = args['p_new_name'];
          tag['changed_at'] = h.remote.nowText;
        }
      }
      return null;
    };
    h.remote.rpcHandlers['delete_tag'] = (args) {
      retag(args, (_) => []);
      h.remote.tables['tags']!.removeWhere((t) => t['name'] == args['p_name']);
      return null;
    };
    for (final (id, parent) in [('p', null), ('k', 'p'), ('m', 'p')]) {
      h.remote.addTask({
        ...serverTask(id: id, changedAt: at, title: id),
        'parent_id': parent,
        'content': '',
        'kind': 'text',
        'status': 'open',
        'completed_at': null,
        'tags': ['a'],
      });
    }
    h.remote.tables['tags']!.add(
      tableRow('tags', 'tg', changedAt: at, extra: {'name': 'a'}),
    );
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(notices.add);
  }

  /// 쓰기만 끊는다. 당겨오기는 된다.
  void offline() {
    final down = List.filled(200, const RemoteException.network());
    h.remote.rpcErrors.addAll(down);
    h.remote.updateErrors.addAll(down);
    h.remote.trashErrors.addAll(down);
  }

  void online() {
    h.remote.rpcErrors.clear();
    h.remote.updateErrors.clear();
    h.remote.trashErrors.clear();
  }

  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      h.clock.advance(const Duration(minutes: 5));
      await h.engine.flush(force: true);
      await h.engine.idle();
      await h.engine.pull();
      await h.engine.idle();
    }
  }

  Map<String, Object?> server(String id) => h.remote.serverTaskById(id)!;

  Future<Map<String, Object?>> local(String id) async =>
      (await h.localTask(id))!;

  void other(String id, Map<String, Object?> fields) {
    h.clock.advance(const Duration(seconds: 1));
    serverEdit(h, 'tasks', id, fields);
  }

  Future<void> pull() async {
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.pull();
    await h.engine.idle();
  }

  Future<void> idle() async {
    await h.engine.idle();
  }

  Future<void> typeTitle(String id, String title) async {
    final seen = (await local(id))['title'];
    await h.engine.updateTask(
      id,
      {'title': title},
      autosave: true,
      seen: {'title': seen},
    );
    await idle();
  }

  /// 제목 수정은 서버에 들어가고 응답만 잃는다.
  void loseNextUpdateResponse() {
    var lost = false;
    h.remote.afterUpdate = (table, row) {
      if (!lost) {
        lost = true;
        throw const RemoteException.network('response lost');
      }
    };
  }

  Future<void> complete(String id) async {
    await h.engine.completeTask(id);
    await idle();
  }

  Future<void> delete(String id) async {
    await h.engine.deleteTask(id);
    await idle();
  }

  Future<List<Object?>> held() async => [
    for (final e in await h.store.queueEntries())
      if (e.status == queueHeld) e.payload['held'],
  ];

  Future<void> expectCompleted(String id) async {
    expect(server(id)['status'], 'completed');
    expect((await local(id))['status'], 'completed');
    expect(notices, isEmpty);
    await h.dispose();
  }

  Future<void> expectDeleted(String id) async {
    expect(server(id)['deleted_at'], isNotNull);
    expect(notices, isEmpty);
    await h.dispose();
  }

  group('§8.3 합9 ㄱ 끊긴 채 하위 완료, 되돌리기, 부모 완료', () {
    test('§8.3 그 뒤 하위 삭제는 들어간다', () async {
      await tree();
      offline();
      await complete('k');
      await h.engine.reopenTask('k');
      await idle();
      await complete('p');
      await delete('k');
      online();
      await settle();

      await expectDeleted('k');
    });
  });

  group('§8.3 합9 ㄴ 제목 수정의 응답을 잃음, 태그 이름 바꾸기', () {
    for (final (name, then, check) in [
      ('완료', complete, expectCompleted),
      ('삭제', delete, expectDeleted),
    ]) {
      test('§8.3 그 뒤 $name 는 들어간다', () async {
        await tree();
        loseNextUpdateResponse();
        h.remote.rpcErrors.addAll(
          List.filled(200, const RemoteException.network()),
        );
        h.remote.trashErrors.addAll(
          List.filled(200, const RemoteException.network()),
        );
        await typeTitle('k', '내 제목');
        await h.engine.renameTag('a', 'b');
        await idle();
        await then('k');
        online();
        await settle();

        expect(server('k')['title'], '내 제목');
        await check('k');
      });
    }
  });

  group('§8.3 합9 ㄷ 끊긴 채 태그 작업·부모 완료, 남의 우선순위를 당겨옴', () {
    for (final (rpc, run) in [
      ('태그 이름 바꾸기', () => h.engine.renameTag('a', 'b')),
      ('부모 완료', () => h.engine.completeTask('p')),
    ]) {
      for (final (name, then, check) in [
        if (rpc == '태그 이름 바꾸기') ('완료', complete, expectCompleted),
        ('삭제', delete, expectDeleted),
      ]) {
        for (final tries in [1, 3]) {
          test('§8.3 $rpc 뒤 $name (끊긴 동안 $tries번 시도)', () async {
            await tree();
            offline();
            await run();
            await idle();
            for (var i = 1; i < tries; i++) {
              await h.engine.flush(force: true);
              await idle();
            }
            other('k', {'priority': 5});
            await pull();
            await then('k');
            online();
            await settle();

            expect(server('k')['priority'], 5);
            await check('k');
          });
        }
      }
    }
  });

  group('§8.3 합9 남의 글이 있으면 여전히 취소하고 알린다', () {
    Future<void> expectKept() async {
      expect(server('k')['deleted_at'], isNull);
      expect((await local('k'))['deleted_at'], isNull);
      final texts = await held();
      expect(
        server('k')['title'] == '남의 제목' || '$texts'.contains('남의 제목'),
        isTrue,
        reason: '서버 ${server('k')['title']}, 보관 $texts',
      );
      expect(notices, isNotEmpty);
      await h.dispose();
    }

    test('§8.3 태그 작업, 내 제목 수정, 남의 제목을 당겨옴(가려짐), 삭제', () async {
      await tree();
      offline();
      await h.engine.renameTag('a', 'b');
      await idle();
      await typeTitle('k', '내 제목');
      other('k', {'title': '남의 제목'});
      await pull();
      await delete('k');
      online();
      await settle();

      await expectKept();
    });

    test('§8.3 내 제목 수정, 태그 작업, 남의 제목을 당겨옴(가려짐), 삭제', () async {
      await tree();
      offline();
      await typeTitle('k', '내 제목');
      await h.engine.renameTag('a', 'b');
      await idle();
      other('k', {'title': '남의 제목'});
      await pull();
      await delete('k');
      online();
      await settle();

      await expectKept();
    });

    test('§8.3 태그 작업, 모드 전환, 남의 제목을 당겨옴, 삭제', () async {
      await tree();
      offline();
      await h.engine.renameTag('a', 'b');
      await idle();
      await h.engine.switchToChecklist('k');
      await idle();
      other('k', {'title': '남의 제목'});
      await pull();
      await delete('k');
      online();
      await settle();

      await expectKept();
    });

    test('§8.3 태그 RPC 가 반영됐고 응답을 잃음, 삭제, 남이 제목을 고침, 다시 보냄', () async {
      await tree();
      h.remote.rpcLoseResponses = 1;
      h.remote.trashErrors.addAll(
        List.filled(200, const RemoteException.network()),
      );
      await h.engine.renameTag('a', 'b');
      await idle();
      await delete('k');
      other('k', {'title': '남의 제목'});
      await pull();
      online();
      await settle();

      await expectKept();
    });

    test('§8.3 부모 완료의 응답을 기다리는 사이 삭제, 남이 제목을 고침', () async {
      await tree();
      h.remote.applyThenHangRpcs = 1;
      await h.engine.completeTask('p');
      await pumpEventQueue();
      await h.engine.deleteTask('k');
      await pumpEventQueue();
      other('k', {'title': '남의 제목'});
      for (final hung in h.remote.hung) {
        hung.complete();
      }
      await settle();

      await expectKept();
    });

    for (final (rpc, name, run) in [
      ('부모 완료', 'set_task_status', () => h.engine.completeTask('p')),
      ('태그 이름 바꾸기', 'rename_tag', () => h.engine.renameTag('a', 'b')),
    ]) {
      test('§8.3 $rpc 가 서버에 닿기 직전에 남이 하위 제목을 고침, 앞서 누른 삭제', () async {
        await tree();
        offline();
        await run();
        await idle();
        await delete('k');
        final handler = h.remote.rpcHandlers[name]!;
        h.remote.rpcHandlers[name] = (args) {
          other('k', {'title': '남의 제목'});
          return handler(args);
        };
        online();
        await settle();

        await expectKept();
      });
    }
  });
}
