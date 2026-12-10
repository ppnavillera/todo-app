@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 태그 이름 바꾸기·지우기 R12 와 고정 다시 저장 R13 (spec §4.4·§4.11, 00 §5.2, Q88, 4A-2 계약 ITEM-129·130, A32·A33).
void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.tables['tags']!.addAll([
      tableRow('tags', 'tg-work', changedAt: '2026-11-10T08:10:00.000000+00:00', extra: {'name': 'Work', 'color': null, 'sort_order': 1.0}),
      tableRow('tags', 'tg-home', changedAt: '2026-11-10T08:10:01.000000+00:00', extra: {'name': 'home', 'color': null, 'sort_order': 2.0}),
    ]);
    h.remote.addTask({
      ...serverTask(id: 't1', changedAt: '2026-11-10T08:11:00.000000+00:00'),
      'tags': ['Work', 'home'],
    });
    h.remote.addTask({
      ...serverTask(id: 't2', changedAt: '2026-11-10T08:11:01.000000+00:00'),
      'tags': ['Work'],
    });
    await h.engine.pull();
    await h.engine.idle();
  });

  tearDown(() => h.dispose());

  Future<List<Object?>> tagsOf(String id) async => ((await h.store.getRow('tasks', id))!['tags']! as List<Object?>);

  group('§4.4 R12 이름 바꾸기 (A33: 두 할 일에 반영)', () {
    test('R12 태그 행 이름과 두 할 일의 태그 배열이 로컬에 먼저 바뀌고 rename_tag 한 건이 나간다', () async {
      await h.engine.renameTag('Work', 'Job');

      expect((await h.store.getRow('tags', 'tg-work'))!['name'], 'Job');
      expect(await tagsOf('t1'), ['Job', 'home']);
      expect(await tagsOf('t2'), ['Job']);
      await h.engine.idle();
      final call = h.remote.rpcCalls.singleWhere((c) => c.name == 'rename_tag');
      expect(call.args, {'p_name': 'Work', 'p_new_name': 'Job'});
    });

    test('R12 찾을 때 대소문자를 가리지 않는다 (work → Job)', () async {
      await h.engine.renameTag('work', 'Job');
      expect(await tagsOf('t2'), ['Job']);
    });

    test('R12 서버가 이름 바꾸기를 거절하면(VALIDATION) 로컬이 서버 값으로 되돌아온다', () async {
      h.remote.rpcErrors.add(const RemoteException(status: 400, message: 'VALIDATION'));
      await h.engine.renameTag('Work', 'Job');
      await h.engine.idle();
      expect((await h.store.getRow('tags', 'tg-work'))!['name'], 'Work');
      expect(await tagsOf('t2'), ['Work']);
    });
  });

  group('§4.11 Q88 K5 (가) 고정한 태그의 이름을 바꾸면 앱이 이어서 R13 으로 새 이름의 고정을 저장한다 (임시)', () {
    test('Q88 고정한 태그: put_pins 가 새 이름으로 나가고 다른 고정은 순서 그대로', () async {
      await h.engine.savePins([(type: 'smartList', id: 'today'), (type: 'tag', id: 'Work'), (type: 'list', id: 'l1')]);
      await h.engine.idle();
      h.remote.rpcCalls.clear();

      await h.engine.renameTag('Work', 'Job');
      await h.engine.idle();

      expect(h.remote.rpcCalls.map((c) => c.name), ['rename_tag', 'put_pins']);
      expect(h.remote.rpcCalls.last.args['p_items'], [
        {'type': 'smartList', 'id': 'today'},
        {'type': 'tag', 'id': 'Job'},
        {'type': 'list', 'id': 'l1'},
      ]);
      final pins = await h.store.allRows('pins');
      expect(pins.map((p) => p['ref_id']), containsAll(['today', 'Job', 'l1']));
      expect(pins.map((p) => p['ref_id']), isNot(contains('Work')));
    });

    test('Q88 고정하지 않은 태그: put_pins 를 보내지 않는다', () async {
      await h.engine.savePins([(type: 'tag', id: 'home')]);
      await h.engine.idle();
      h.remote.rpcCalls.clear();

      await h.engine.renameTag('Work', 'Job');
      await h.engine.idle();

      expect(h.remote.rpcCalls.map((c) => c.name), ['rename_tag']);
    });
  });

  group('§4.4 R12 지우기 (A33)', () {
    test('R12 태그 행이 지워지고 두 할 일의 태그 배열에서 빠지며 delete_tag 가 나간다', () async {
      await h.engine.deleteTag('Work');

      expect(await h.store.getRow('tags', 'tg-work'), isNull);
      expect(await tagsOf('t1'), ['home']);
      expect(await tagsOf('t2'), isEmpty);
      await h.engine.idle();
      expect(h.remote.rpcCalls.singleWhere((c) => c.name == 'delete_tag').args, {'p_name': 'Work'});
    });

    test('R13 고정한 태그를 지우면 고정에서도 빠진다', () async {
      await h.engine.savePins([(type: 'tag', id: 'Work'), (type: 'list', id: 'l1')]);
      await h.engine.idle();
      h.remote.rpcCalls.clear();

      await h.engine.deleteTag('Work');
      await h.engine.idle();

      expect(h.remote.rpcCalls.last.name, 'put_pins');
      expect(h.remote.rpcCalls.last.args['p_items'], [
        {'type': 'list', 'id': 'l1'},
      ]);
    });

    test('R12 없는 태그를 지우거나 바꾸려 하면 아무것도 보내지 않는다', () async {
      await h.engine.deleteTag('nope');
      await h.engine.renameTag('nope', 'x');
      await h.engine.idle();
      expect(h.remote.rpcCalls, isEmpty);
    });
  });
}
