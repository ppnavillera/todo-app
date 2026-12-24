@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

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

  Future<int> versionOf(String id) async =>
      ((await h.localTask(id))!['version']! as num).toInt();

  group('00 §8.2-2 같은 행을 두 번 받으면 version 이 큰 쪽만 남는다 (U5)', () {
    test('§8.2-2 U5 version 3 다음 4 로 받으면 로컬에 4 가 남는다', () async {
      h.remote.addTask(
        serverTask(
          id: 't',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          version: 3,
          title: 'v3',
        ),
      );
      await pull();
      expect(await versionOf('t'), 3);

      h.remote.serverTaskById('t')!
        ..['version'] = 4
        ..['title'] = 'v4'
        ..['changed_at'] = '2026-11-10T09:00:02.000000+00:00';
      await pull();
      expect(await versionOf('t'), 4);
      expect((await h.localTask('t'))!['title'], 'v4');
    });

    test('§8.2-2 U5 version 4 다음 3 으로 받아도 4 가 남는다', () async {
      h.remote.addTask(
        serverTask(
          id: 't',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          version: 4,
          title: 'v4',
        ),
      );
      await pull();

      h.remote.serverTaskById('t')!
        ..['version'] = 3
        ..['title'] = 'v3 (겹쳐 읽어 다시 온 옛 행)'
        ..['changed_at'] = '2026-11-10T09:00:02.000000+00:00';
      await pull();
      expect(await versionOf('t'), 4);
      expect((await h.localTask('t'))!['title'], 'v4');
    });

    test(
      '§8.2-2 U5 한 번의 당겨오기 안에서 같은 행이 두 번 와도(version 3 → 4) 큰 쪽이 남는다',
      () async {
        h.remote.addTask(
          serverTask(
            id: 't',
            changedAt: '2026-11-10T09:00:01.000000+00:00',
            version: 3,
            title: 'v3',
          ),
        );
        h.remote.addTask(
          serverTask(
            id: 't',
            changedAt: '2026-11-10T09:00:02.000000+00:00',
            version: 4,
            title: 'v4',
          ),
        );
        await pull();
        expect(await versionOf('t'), 4);
      },
    );

    test(
      '§8.2-2 U5 한 번의 당겨오기 안에서 같은 행이 두 번 와도(version 4 → 3) 큰 쪽이 남는다',
      () async {
        h.remote.addTask(
          serverTask(
            id: 't',
            changedAt: '2026-11-10T09:00:01.000000+00:00',
            version: 4,
            title: 'v4',
          ),
        );
        h.remote.addTask(
          serverTask(
            id: 't',
            changedAt: '2026-11-10T09:00:02.000000+00:00',
            version: 3,
            title: 'v3',
          ),
        );
        await pull();
        expect(await versionOf('t'), 4);
        expect((await h.localTask('t'))!['title'], 'v4');
      },
    );

    test('§8.2-2 U5 같은 version 이고 보류 항목이 없으면 서버 행으로 덮인다', () async {
      h.remote.addTask(
        serverTask(
          id: 't',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          version: 2,
          title: '처음',
        ),
      );
      await pull();
      h.remote.serverTaskById('t')!
        ..['title'] = '서버에서 바뀐 값'
        ..['changed_at'] = '2026-11-10T09:00:02.000000+00:00';
      await pull();
      expect((await h.localTask('t'))!['title'], '서버에서 바뀐 값');
    });
  });

  group('00 §8.2-2 서버 값이 진실 (Q27 (9)(10), 평가 확인 필요 6)', () {
    test(
      '§8.2-2 당겨온 행의 값이 로컬과 다르면(created_at·title) 보류 항목이 없을 때 서버 값으로 덮어쓴다',
      () async {
        await h.store.putRow(
          'tasks',
          serverTask(
            id: 't',
            changedAt: '2026-11-10T09:00:00.000000+00:00',
            title: '로컬 값',
            createdAt: '2026-11-10T08:00:00.000000Z',
          ),
        );
        h.remote.addTask(
          serverTask(
            id: 't',
            changedAt: '2026-11-10T09:00:01.000000+00:00',
            title: '서버 값',
            createdAt: '2026-11-10T08:59:59.999999+00:00',
          ),
        );
        await pull();
        final row = (await h.localTask('t'))!;
        expect(row['title'], '서버 값');
        expect(row['created_at'], '2026-11-10T08:59:59.999999+00:00');
      },
    );

    test('§8.2-2 Q27 (9) lists.is_inbox 도 서버 값으로 덮어쓴다', () async {
      h.remote.serverListById('list-inbox')!
        ..['is_inbox'] = false
        ..['changed_at'] = '2026-11-10T09:00:01.000000+00:00';
      await pull();
      expect((await h.store.getRow('lists', 'list-inbox'))!['is_inbox'], false);
    });

    test('§8.2-2 Q29 보류 항목이 있는 행은 같은 version 의 서버 행에 덮이지 않는다', () async {
      h.remote.insertErrors.add(const RemoteException.network());
      await h.engine.createTask('내가 만든 제목');
      await h.engine.idle();
      h.remote.addTask(
        serverTask(
          id: 'task-1',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          title: '서버의 다른 값',
        ),
      );
      await pull();
      expect((await h.localTask('task-1'))!['title'], '내가 만든 제목');
    });

    test('§8.2-2 Q29 보류 항목이 있어도 version 이 더 큰 서버 행에는 덮인다', () async {
      h.remote.insertErrors.add(const RemoteException.network());
      await h.engine.createTask('내가 만든 제목');
      await h.engine.idle();
      h.remote.addTask(
        serverTask(
          id: 'task-1',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          version: 2,
          title: '서버가 더 앞선 값',
        ),
      );
      await pull();
      final row = (await h.localTask('task-1'))!;
      expect(row['title'], '서버가 더 앞선 값');
      expect(row['version'], 2);
    });

    test('§8.2-2 Q29 남은(kept) 항목은 보류가 아니라서 서버 행으로 덮인다', () async {
      h.remote.insertErrors.add(
        const RemoteException(status: 400, message: 'VALIDATION'),
      );
      await h.engine.createTask('실패할 제목');
      await h.engine.idle();
      expect((await h.store.queueEntries()).single.status, queueKept);
      h.remote.addTask(
        serverTask(
          id: 'task-1',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          title: '서버 값',
        ),
      );
      await pull();
      expect((await h.localTask('task-1'))!['title'], '서버 값');
    });

    test('§8.2-2 서버가 모르는 로컬 행(실패한 넣기)은 당겨오기가 덮어쓰지도 지우지도 않는다', () async {
      h.remote.insertErrors.add(
        const RemoteException(status: 400, message: 'VALIDATION'),
      );
      await h.engine.createTask('서버에 없음');
      await h.engine.idle();
      h.remote.addTask(
        serverTask(id: 'other', changedAt: '2026-11-10T09:00:01.000000+00:00'),
      );
      await pull();
      expect((await h.localTask('task-1'))!['title'], '서버에 없음');
    });
  });
}
