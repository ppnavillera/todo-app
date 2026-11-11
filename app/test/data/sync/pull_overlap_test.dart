@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/timestamps.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<void> pull() async {
    await h.engine.pull();
    await h.engine.idle();
  }

  group('00 §8.2 변경분 당겨오기 — 커서와 겹침 시간 (U6)', () {
    test('§8.2-1 U6 처음에는 커서가 없어 하한 없이 전부 읽는다', () async {
      final fresh = SyncHarness.create();
      addTearDown(fresh.dispose);
      fresh.remote.addTask(serverTask(id: 'old', changedAt: '2020-01-01T00:00:00.000000+00:00'));
      await fresh.engine.pull();
      await fresh.engine.idle();

      expect(fresh.remote.fetches.every((f) => f.changedAfter == null), isTrue);
      expect(await fresh.localTask('old'), isNotNull);
    });

    test('§8.2-1 U6 읽기 하한은 커서 − 5초(policies 상수)이고 커서는 받은 행 중 가장 큰 changed_at 이다', () async {
      h.remote.addTask(serverTask(id: 'a', changedAt: '2026-11-10T09:00:10.123401+00:00'));
      h.remote.addTask(serverTask(id: 'b', changedAt: '2026-11-10T09:00:09.000000+00:00'));
      await pull();
      expect(await h.store.cursor('tasks'), '2026-11-10T09:00:10.123401+00:00');

      h.remote.fetches.clear();
      await pull();
      final request = h.remote.fetches.firstWhere((f) => f.table == 'tasks');
      expect(request.changedAfter, pullLowerBound('2026-11-10T09:00:10.123401+00:00', overlapMs: pullOverlapMs));
      expect(request.changedAfter, '2026-11-10T09:00:05.123401Z');
      expect(request.limit, pullPageSize);
    });

    test('§8.2-2 U6 커밋이 늦어 changed_at 이 커서보다 앞선 행(T−3초, T−4.999초)은 받고 T−5초·T−6초는 범위 밖이다', () async {
      h.remote.addTask(serverTask(id: 'base', changedAt: '2026-11-10T09:00:10.000000+00:00'));
      await pull();

      h.remote.addTask(serverTask(id: 'late-3s', changedAt: '2026-11-10T09:00:07.000000+00:00', title: 'T−3초'));
      h.remote.addTask(serverTask(id: 'late-4999ms', changedAt: '2026-11-10T09:00:05.001000+00:00', title: 'T−4.999초'));
      h.remote.addTask(serverTask(id: 'late-5s', changedAt: '2026-11-10T09:00:05.000000+00:00', title: 'T−5초'));
      h.remote.addTask(serverTask(id: 'late-6s', changedAt: '2026-11-10T09:00:04.000000+00:00', title: 'T−6초'));
      await pull();

      expect(await h.localTask('late-3s'), isNotNull);
      expect(await h.localTask('late-4999ms'), isNotNull);
      expect(await h.localTask('late-5s'), isNull, reason: 'T−5초는 요청 범위 밖 (한계를 문서로 고정)');
      expect(await h.localTask('late-6s'), isNull);
      expect(await h.store.cursor('tasks'), '2026-11-10T09:00:10.000000+00:00', reason: '커서는 줄어들지 않는다');
    });

    test('§8.2-1 U6 실패한 당겨오기는 로컬도 커서도 바꾸지 않고, 재시도 간격 뒤 다시 한다', () async {
      h.remote.addList(serverList(id: 'l2', changedAt: '2026-11-10T09:30:00.000000+00:00', name: '다른 목록', isInbox: false));
      h.remote.addTask(serverTask(id: 'a', changedAt: '2026-11-10T09:30:01.000000+00:00'));
      h.remote.fetchErrorsByTable['tasks'] = [const RemoteException.network()];
      final listCursorBefore = await h.store.cursor('lists');

      await pull();

      expect(await h.localTask('a'), isNull);
      expect(await h.store.getRow('lists', 'l2'), isNull, reason: 'lists 를 읽은 뒤에 tasks 가 실패해도 아무것도 적용하지 않는다');
      expect(await h.store.cursor('lists'), listCursorBefore);
      expect(await h.store.cursor('tasks'), isNull);

      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs - 1));
      await h.engine.idle();
      expect(await h.localTask('a'), isNull, reason: '재시도 간격 전에는 다시 하지 않는다');
      h.scheduler.advance(const Duration(milliseconds: 1));
      await h.engine.idle();
      expect(await h.localTask('a'), isNotNull);
      expect(await h.store.getRow('lists', 'l2'), isNotNull);
    });

    test('§8.2-1 U6 로컬에서 만든 행의 시각은 커서에 영향이 없다', () async {
      h.remote.insertErrors.add(const RemoteException.network());
      await h.engine.createTask('오프라인에서 만듦');
      await h.engine.idle();
      await pull();

      expect(await h.localTask('task-1'), isNotNull);
      expect(await h.store.cursor('tasks'), isNull, reason: '서버가 준 tasks 행이 없으니 커서도 없다');
      expect(await h.store.cursor('lists'), '2026-11-10T08:00:00.000000+00:00');
    });

    test('§8.2 U6 같은 changed_at 의 행이 쪽 크기(500)보다 많아도 모두 받는다', () async {
      const count = 1200;
      for (var i = 0; i < count; i++) {
        h.remote.addTask(serverTask(id: 'same-${i.toString().padLeft(4, '0')}', changedAt: '2026-11-10T09:10:00.000000+00:00'));
      }
      await pull();

      expect((await h.localTasks()).length, count);
      expect(h.remote.fetchCount('tasks'), 3, reason: '500 + 500 + 200');
      final second = h.remote.fetches.where((f) => f.table == 'tasks').toList()[1];
      expect(second.afterChangedAt, '2026-11-10T09:10:00.000000+00:00');
      expect(second.afterId, 'same-0499');
    });

    test('§8.2 U6 밀리초가 같고 마이크로초만 다른 행이 쪽 경계에 걸려도 한 행도 빠지거나 되풀이되지 않는다', () async {
      const count = 1000;
      // 123000..123999 마이크로초 = 같은 밀리초(123ms) 안.
      String stamp(int i) => '2026-11-10T09:20:00.${(123000 + i).toString().padLeft(6, '0')}+00:00';
      for (var i = 0; i < count; i++) {
        h.remote.addTask(serverTask(id: 'micro-${i.toString().padLeft(4, '0')}', changedAt: stamp(i)));
      }
      await pull();

      final local = await h.localTasks();
      expect(local.length, count);
      final requests = h.remote.fetches.where((f) => f.table == 'tasks').toList();
      expect(requests.length, 3);
      expect(requests[1].afterChangedAt, stamp(499), reason: '쪽 경계 값이 마이크로초까지 그대로 다시 전송된다');
      expect(requests[1].afterId, 'micro-0499');
      expect(requests[2].afterChangedAt, stamp(999));
      expect(await h.store.cursor('tasks'), stamp(999));

      // 다음 당겨오기의 하한은 마이크로초까지 정확하다.
      h.remote.fetches.clear();
      await pull();
      expect(h.remote.fetches.firstWhere((f) => f.table == 'tasks').changedAfter, '2026-11-10T09:19:55.123999Z');
      expect((await h.localTasks()).length, count, reason: '겹쳐 읽어도 되풀이로 늘어나지 않는다');
    });

    test('§8.2 lists 도 같은 방식으로 읽는다 (별도 커서)', () async {
      h.remote.addList(serverList(id: 'l2', changedAt: '2026-11-10T09:40:00.000000+00:00', name: '두 번째', isInbox: false));
      await pull();
      expect(await h.store.cursor('lists'), '2026-11-10T09:40:00.000000+00:00');
      expect(await h.store.cursor('tasks'), isNull);
    });
  });
}
