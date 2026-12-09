@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 고정 항목 저장 R13 (00 §5.1·§8.5, spec §5.11.12·§7.5, 4A-1 계약 ITEM-122): 로컬 먼저, 통째로 바꾸기, 서버 행이 오면 로컬 임시 행은 정리.
void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<List<JsonRow>> localPins() async {
    final rows = await h.store.allRows('pins');
    rows.sort((a, b) => (a['position']! as num).compareTo(b['position']! as num));
    return rows;
  }

  group('§5.11.12 고정 저장 R13 [확인]', () {
    test('§5.11.12 로컬 pins 가 새 순서로 통째로 바뀌고 대기열에 put_pins 한 건이 서버를 기다리지 않고 들어간다', () async {
      h.remote.rpcErrors.add(const RemoteException.network());

      await h.engine.savePins([(type: 'smartList', id: 'today'), (type: 'list', id: 'work')]);

      final pins = await localPins();
      expect([for (final p in pins) (p['type'], p['ref_id'], p['position'])], [('smartList', 'today', 1), ('list', 'work', 2)]);
      expect(pins.every((p) => p['version'] == 0), isTrue, reason: '서버가 확정하기 전의 로컬 행 표시');
      await h.engine.idle();
      final entry = (await h.store.queueEntries()).single;
      expect(entry.kind, queueRpc);
      expect(entry.payload['name'], 'put_pins');
      expect((entry.payload['args']! as Map)['p_items'], [
        {'type': 'smartList', 'id': 'today'},
        {'type': 'list', 'id': 'work'},
      ]);
    });

    test('§5.11.12 연결이 되면 R13 이 저장된 순서 그대로 한 번 나가고 대기열이 비워진다', () async {
      await h.engine.savePins([(type: 'tag', id: 'home'), (type: 'listGroup', id: 'g1'), (type: 'smartList', id: 'week')]);
      await h.engine.idle();

      expect(h.remote.rpcCalls.map((c) => c.name), ['put_pins']);
      expect(h.remote.rpcCalls.single.args['p_items'], [
        {'type': 'tag', 'id': 'home'},
        {'type': 'listGroup', 'id': 'g1'},
        {'type': 'smartList', 'id': 'week'},
      ]);
      expect(await h.store.queueEntries(), isEmpty);
    });

    test('§5.11.12 다시 저장하면 앞의 로컬 고정 행은 모두 지워지고 새 목록만 남는다 (통째로 바꾸기), 빈 목록은 모두 해제', () async {
      await h.engine.savePins([(type: 'list', id: 'a'), (type: 'list', id: 'b')]);
      await h.engine.savePins([(type: 'list', id: 'b')]);
      expect([for (final p in await localPins()) p['ref_id']], ['b']);

      await h.engine.savePins(const []);
      expect(await localPins(), isEmpty);
      await h.engine.idle();
      expect(h.remote.rpcCalls.last.args['p_items'], isEmpty);
    });

    test('§5.11.12 서버가 새 ID 로 다시 만든 고정 행이 당겨져 오면 같은 대상의 로컬 임시 행은 지워지고 서버 행만 남는다', () async {
      await h.engine.savePins([(type: 'smartList', id: 'today'), (type: 'list', id: 'work')]);
      await h.engine.idle();
      h.remote.tables['pins']!
        ..add(tableRow('pins', 'srv-1', changedAt: '2026-11-10T09:00:10.000000+00:00', extra: {'position': 1, 'type': 'smartList', 'ref_id': 'today'}))
        ..add(tableRow('pins', 'srv-2', changedAt: '2026-11-10T09:00:11.000000+00:00', extra: {'position': 2, 'type': 'list', 'ref_id': 'work'}));

      await h.engine.pull();
      await h.engine.idle();

      final pins = await localPins();
      expect([for (final p in pins) p['id']], ['srv-1', 'srv-2']);
    });

    test('§5.11.12 아직 서버로 보내지 못한 임시 행은 당겨오기가 지우지 않는다 (같은 대상의 옛 서버 행이 와도)', () async {
      h.remote.rpcErrors.add(const RemoteException.network());
      await h.engine.savePins([(type: 'list', id: 'work')]);
      await h.engine.idle();
      h.remote.tables['pins']!.add(tableRow('pins', 'old', changedAt: '2026-11-10T09:00:10.000000+00:00', extra: {'position': 1, 'type': 'list', 'ref_id': 'work'}));

      await h.engine.pull();
      await h.engine.idle();

      expect((await localPins()).length, 2, reason: '보류 중인 저장의 행은 그대로 둔다');
    });
  });

  group('§5.11.12 이름만 있는 새 목록·태그 (4A-1 새로 만들기)', () {
    test('§5.11.12 새 목록은 앞뒤 공백을 지운 이름으로 로컬에 먼저 생기고 정렬 순서는 맨 뒤다', () async {
      final id1 = await h.engine.createList('  첫 목록 ');
      final id2 = await h.engine.createList('둘째');

      final first = (await h.store.getRow('lists', id1))!;
      final second = (await h.store.getRow('lists', id2))!;
      expect(first['name'], '첫 목록');
      expect(first['is_inbox'], isFalse);
      expect((second['sort_order']! as num) > (first['sort_order']! as num), isTrue);
      await h.engine.idle();
      expect(h.remote.insertedRows.map((e) => e.table), ['lists', 'lists']);
    });

    test('§5.11.12 같은 이름(대소문자 무시)의 태그는 새로 만들지 않고 있는 행의 ID 를 돌려준다', () async {
      final first = await h.engine.createTag('Home');
      final again = await h.engine.createTag(' home ');

      expect(again, first);
      expect(await h.store.allRows('tags'), hasLength(1));
    });
  });
}
