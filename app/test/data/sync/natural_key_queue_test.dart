@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §2.2 Q59: 자연 키(`tags` 이름 등)가 서버의 다른 ID 행과 겹칠 때 대기열 머리를 막지 않는다 (스프린트 3 P2).
/// 결정: 서버 값을 따른다 — 로컬 행을 서버 행으로 바꾸고, 그 로컬 ID 만 가리키던 보류 넣기·수정·지우기 항목은 지운다.
/// 목록 그룹 지우기의 로컬 효과(P3, Q66)도 여기서 본다.
void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();

  group('00 §2.2 Q59 P2 보내기 쪽: 서버 유일 제약에 걸린 넣기', () {
    test('Q59 tags 일반 넣기가 서버의 같은 이름(다른 id) 행 때문에 유일 제약 위반(409, 코드 문자열 없음)이어도 대기열 머리를 막지 않고 뒤 항목이 나간다', () async {
      h.remote.tables['tags']!.add(tableRow('tags', 'srv-tag', changedAt: '2026-11-10T09:00:05.000000+00:00', extra: {'name': 'work'}));
      final localId = await h.engine.createRow('tags', {'name': 'Work', 'color': null, 'sort_order': 0.0});
      await h.engine.createTask('뒤 항목'); // 같은 대기열의 뒤 항목
      await h.engine.idle();

      expect(localId, isNot('srv-tag'));
      expect(h.remote.serverTasks.where((t) => t['title'] == '뒤 항목'), hasLength(1), reason: '머리가 막히지 않았다');
      expect(await entries(), isEmpty, reason: 'failed 도 보류도 아니다');
      expect(await h.store.watchSyncError().first, isNull);
      final tags = await h.store.allRows('tags');
      expect(tags.map((t) => t['id']).toList(), ['srv-tag'], reason: '서버 행으로 바뀐 1행');
      h.scheduler.advance(const Duration(seconds: 30));
      await h.engine.idle();
      expect(h.remote.insertedRows.where((r) => r.table == 'tags'), hasLength(1), reason: '재시도 없음');
    });
  });

  group('00 §2.2 Q59 P2 받기 쪽: 서버 행이 오면 로컬 행을 바꾼다', () {
    test('Q59 로컬에서 먼저 넣은 태그(보내지 못한 넣기·수정 보류)가 서버의 같은 이름 행으로 바뀌면 그 로컬 ID 의 보류 항목은 지워지고 다른 항목은 그대로 나간다', () async {
      h.remote.insertRowErrors.add(const RemoteException.network()); // 보내지 못한다
      final localId = await h.engine.createRow('tags', {'name': 'Work', 'color': null, 'sort_order': 0.0});
      await h.engine.updateRow('tags', localId, {'color': '#fff'}); // 같은 로컬 ID 의 보류 수정
      await h.engine.createTask('다른 행');
      await h.engine.idle();
      expect(await entries(), hasLength(3));

      h.remote.tables['tags']!.add(tableRow('tags', 'srv-tag', changedAt: '2026-11-10T09:00:05.000000+00:00', version: 2, extra: {'name': 'WORK'}));
      await h.engine.pull();
      await h.engine.idle();

      final left = await entries();
      expect(left.map((e) => e.kind).toList(), [queueInsertTask], reason: '로컬 ID 만 가리키던 넣기·수정이 지워졌다 (서버 값을 따른다)');
      expect((await h.store.allRows('tags')).map((t) => t['id']).toList(), ['srv-tag']);

      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs));
      await h.engine.idle();
      expect(await entries(), isEmpty, reason: '머리가 풀려 다른 행의 항목이 나갔다');
      expect(h.remote.serverTasks.where((t) => t['title'] == '다른 행'), hasLength(1));
      expect(h.remote.updateCalls.where((c) => c.table == 'tags'), isEmpty);
    });
  });

  group('00 §2.2 Q66 P3 목록 그룹 지우기의 로컬 효과', () {
    test('Q66 그룹을 지우면 로컬 lists.group_id 도 같이 비우고(다른 그룹은 그대로) 행 지우기가 서버로 나간다', () async {
      await h.store.putRow('list_groups', tableRow('list_groups', 'g1', changedAt: '2026-11-10T08:30:00.000000+00:00'));
      await h.store.putRow('list_groups', tableRow('list_groups', 'g2', changedAt: '2026-11-10T08:30:00.000000+00:00'));
      h.remote.tables['list_groups']!
        ..add(tableRow('list_groups', 'g1', changedAt: '2026-11-10T08:30:00.000000+00:00'))
        ..add(tableRow('list_groups', 'g2', changedAt: '2026-11-10T08:30:00.000000+00:00'));
      await h.store.putRow('lists', tableRow('lists', 'a', changedAt: '2026-11-10T08:31:00.000000+00:00', extra: {'group_id': 'g1'}));
      await h.store.putRow('lists', tableRow('lists', 'b', changedAt: '2026-11-10T08:31:00.000000+00:00', extra: {'group_id': 'g2'}));

      await h.engine.deleteListGroup('g1');

      expect((await h.store.getRow('lists', 'a'))!['group_id'], isNull, reason: '없는 그룹을 가리키지 않는다');
      expect((await h.store.getRow('lists', 'b'))!['group_id'], 'g2');
      expect(await h.store.getRow('list_groups', 'g1'), isNull);
      await h.engine.idle();
      expect(h.remote.deleteCalls.map((c) => '${c.table}/${c.id}'), ['list_groups/g1']);
      expect(await entries(), isEmpty);
    });
  });

  group('00 §8.1 Q33 (1) 삭제 중복 방지 (A30)', () {
    test('Q33 같은 행에 deleteTask 를 두 번 불러도 대기열의 trash_tasks 는 1건이고 이미 deleted_at 이 켜진 행에는 넣지 않는다', () async {
      h.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00', version: 1));
      await h.engine.pull();
      await h.engine.idle();
      h.remote.trashGate = null;
      h.remote.trashErrors.add(const RemoteException.network()); // 보류로 머문다
      await h.engine.deleteTask('x');
      await h.engine.deleteTask('x');
      await h.engine.idle();
      expect((await entries()).where((e) => e.kind == queueTrashTasks), hasLength(1));
      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs));
      await h.engine.idle();
      expect(h.remote.trashCalls, 2, reason: '실패 1번 + 재시도 1번');
      await h.engine.deleteTask('x'); // 이미 deleted_at 이 켜졌다
      await h.engine.idle();
      expect(h.remote.trashCalls, 2);
      expect(await entries(), isEmpty);
    });

    test('Q33 같은 DB 를 공유하는 두 엔진(탭 둘)이 같은 삭제를 동시에 불러도 trash_tasks 항목은 1건이고 failed 가 없다', () async {
      h.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00', version: 1));
      await h.engine.pull();
      await h.engine.idle();
      final second = SyncHarness.create(store: h.store, remote: h.remote, clock: h.clock);
      h.remote.trashErrors.add(const RemoteException.network());
      await Future.wait([h.engine.deleteTask('x'), second.engine.deleteTask('x')]);
      expect((await entries()).where((e) => e.kind == queueTrashTasks), hasLength(1));
      second.engine.dispose();
      await h.engine.flush(force: true);
      await h.engine.idle();
      expect(await h.store.watchSyncError().first, isNull);
      expect(h.remote.serverTaskById('x')!['deleted_at'], isNotNull);
      expect(await entries(), isEmpty);
    });
  });
}
