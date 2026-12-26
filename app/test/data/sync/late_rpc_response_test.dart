import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// RPC 는 서버에 들어갔는데 응답(또는 그 뒤의 다시 읽기)이 늦고, 그 사이 당겨오기가 먼저 온 때 (00 §8.3).
/// 다른 기기의 제목이 안내 없이 덮이거나, 그 할 일이 안내 없이 지워지면 안 된다.
void main() {
  const at = '2026-11-10T08:30:00.000000+00:00';
  late SyncHarness h;
  late List<SyncNotice> notices;

  Future<void> tree({String kind = 'text'}) async {
    h = await detailEngineHarness();
    void retag(JsonRow args, List<String> Function(List<String>) change) {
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
      return null;
    };
    h.remote.rpcHandlers['delete_tag'] = (args) {
      retag(args, (_) => []);
      return null;
    };
    for (final (id, parent) in [('p', null), ('k', 'p')]) {
      h.remote.addTask({
        ...serverTask(id: id, changedAt: at, title: id),
        'parent_id': parent,
        'content': '',
        'kind': kind,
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
  }

  void release() {
    for (final c in h.remote.hung) {
      if (!c.isCompleted) {
        c.complete();
      }
    }
  }

  Future<void> typeTitle(String id, String title) async {
    final seen = (await local(id))['title'];
    await h.engine.updateTask(
      id,
      {'title': title},
      autosave: true,
      seen: {'title': seen},
    );
    await pumpEventQueue();
  }

  /// 남의 제목이 서버에 남았거나, 보관·안내됐다.
  Future<void> expectTheirTitleKept(String id, String theirs) async {
    final held = [
      for (final e in await h.store.queueEntries())
        if (e.status == queueHeld) e.payload['held'],
    ];
    if (server(id)['title'] != theirs) {
      expect('$held', contains(theirs));
      expect(notices, isNotEmpty);
    }
    expect((await local(id))['title'], server(id)['title']);
    await h.dispose();
  }

  group('§8.3 합2 부모 완료', () {
    test('§8.3 응답이 늦는 사이 당겨온 하위의 제목을 고치고 남도 고침', () async {
      await tree();
      h.remote.applyThenHangRpcs = 1;
      await h.engine.completeTask('p');
      await pumpEventQueue();
      await pull();
      await typeTitle('k', '내 제목');
      other('k', {'title': '남의 제목'});
      release();
      await h.engine.idle();
      await settle();

      await expectTheirTitleKept('k', '남의 제목');
    });

    test('§8.3 응답이 늦는 사이 하위를 지우고 남이 제목을 고치면 지우지 않는다', () async {
      await tree();
      h.remote.applyThenHangRpcs = 1;
      await h.engine.completeTask('p');
      await pumpEventQueue();
      await pull();
      await h.engine.deleteTask('k');
      await pumpEventQueue();
      other('k', {'title': '남의 제목'});
      release();
      await h.engine.idle();
      await settle();

      expect(server('k')['title'], '남의 제목');
      expect((await local('k'))['title'], '남의 제목');
      expect(server('k')['deleted_at'], isNull);
      expect(notices, isNotEmpty);
      await h.dispose();
    });

    test('§8.3 완료의 응답을 잃은 사이 하위를 지우고 남이 제목을 고치면 지우지 않는다', () async {
      await tree();
      h.remote.rpcLoseResponses = 1;
      await h.engine.completeTask('p');
      await pumpEventQueue();
      await pull();
      await h.engine.deleteTask('k');
      await pumpEventQueue();
      other('k', {'title': '남의 제목'});
      await settle();

      expect(server('k')['title'], '남의 제목');
      expect(server('k')['deleted_at'], isNull);
      expect((await local('k'))['title'], '남의 제목');
      expect(notices, isNotEmpty);
      await h.dispose();
    });

    test('§5.5 앞에 쌓인 내 제목 수정이 있어도 뒤의 하위 수정은 충돌 없이 들어간다', () async {
      await tree();
      h.remote.rejectUpdateFor['k'] = const RemoteException.network();
      await typeTitle('k', '첫 제목');
      await h.engine.completeTask('p');
      await h.engine.updateTask('k', {'content': '메모'});
      h.remote.rejectUpdateFor.clear();
      await settle();

      expect(server('k')['title'], '첫 제목');
      expect(server('k')['content'], '메모');
      expect(server('k')['status'], 'completed');
      expect(notices, isEmpty);
      await h.dispose();
    });
  });

  group('§8.3 합3 태그', () {
    for (final (name, run) in [
      ('이름 바꾸기', () => h.engine.renameTag('a', 'b')),
      ('지우기', () => h.engine.deleteTag('a')),
    ]) {
      test('§8.3 태그 $name 의 응답이 늦는 사이 당겨온 할 일의 제목을 고치고 남도 고침', () async {
        await tree();
        h.remote.applyThenHangRpcs = 1;
        await run();
        await pumpEventQueue();
        await pull();
        await typeTitle('k', '내 제목');
        other('k', {'title': '남의 제목'});
        release();
        await h.engine.idle();
        await settle();

        await expectTheirTitleKept('k', '남의 제목');
      });

      test('§8.3 태그 $name 의 응답이 늦는 사이 할 일을 지우고 남이 제목을 고치면 지우지 않는다', () async {
        await tree();
        h.remote.applyThenHangRpcs = 1;
        await run();
        await pumpEventQueue();
        await pull();
        await h.engine.deleteTask('k');
        await pumpEventQueue();
        other('k', {'title': '남의 제목'});
        release();
        await h.engine.idle();
        await settle();

        expect(server('k')['title'], '남의 제목');
        expect(server('k')['deleted_at'], isNull);
        expect((await local('k'))['title'], '남의 제목');
        expect(notices, isNotEmpty);
        await h.dispose();
      });

      test('§8.3 태그 $name 뒤에 이어 고친 제목은 안내 없이 들어간다', () async {
        await tree();
        h.remote.rejectUpdateFor['k'] = const RemoteException.network();
        await typeTitle('k', '첫 제목');
        await run();
        await typeTitle('k', '둘째 제목');
        h.remote.rejectUpdateFor.clear();
        await settle();

        expect(server('k')['title'], '둘째 제목');
        expect(notices, isEmpty);
        await h.dispose();
      });
    }
  });

  group('§8.3 다른 RPC 의 늦은 응답', () {
    for (final (name, run) in [
      ('완료', () => h.engine.completeTask('k')),
      ('전환', () => h.engine.switchToChecklist('k')),
      ('목록 삭제 아닌 휴지통', () => h.engine.deleteTask('p')),
    ]) {
      test('§8.3 $name: 당겨온 제목을 고치고 남도 고침', () async {
        await tree();
        h.remote.applyThenHangRpcs = 1;
        await run();
        await pumpEventQueue();
        await pull();
        final id = name == '목록 삭제 아닌 휴지통' ? 'p' : 'k';
        if (name != '목록 삭제 아닌 휴지통') {
          await typeTitle(id, '내 제목');
        }
        other(id, {'title': '남의 제목'});
        release();
        await h.engine.idle();
        await settle();

        await expectTheirTitleKept(id, '남의 제목');
      });
    }

    test('§8.3 항목 체크(R9): 당겨온 항목의 이름을 고치고 남도 고침', () async {
      await tree(kind: 'checklist');
      await addServerItem(h, 'gi1', 'k', order: 1);
      await addServerItem(h, 'gi2', 'k', order: 2);
      h.remote.applyThenHangRpcs = 1;
      await h.engine.setChecklistItemChecked('gi1', checked: true);
      await pumpEventQueue();
      await pull();
      await h.engine.renameChecklistItem(
        'gi1',
        '내 항목',
        seen:
            (await h.store.getRow('checklist_items', 'gi1'))!['title']
                as String,
      );
      await pumpEventQueue();
      h.clock.advance(const Duration(seconds: 1));
      serverEdit(h, 'checklist_items', 'gi1', {'title': '남의 항목'});
      release();
      await h.engine.idle();
      await settle();

      final title = h.remote.serverRow('checklist_items', 'gi1')!['title'];
      if (title != '남의 항목') {
        expect(
          '${[for (final e in await h.store.queueEntries()) e.payload]}',
          contains('남의 항목'),
        );
        expect(notices, isNotEmpty);
      }
      await h.dispose();
    });
  });
}
