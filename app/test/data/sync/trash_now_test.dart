@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '지울 할 일', version: 3));
    await h.engine.pull();
    await h.engine.idle();
  });

  tearDown(() => h.dispose());

  // 1T 예외: 삭제는 spec §5.11.7 과 다르게 즉시 R4 (6단계에서 00 §8.5 로 교체 예정).
  group('00 §5.2 R4 임시 삭제 버튼 (1T 예외)', () {
    test('§5.2 R4 삭제를 부르면 로컬 deleted_at 이 켜지고 status 는 그대로며 대기열에 trash_tasks(ID, 로컬 version) 1건이 생긴다', () async {
      final gate = Completer<void>();
      h.remote.trashGate = gate;

      await h.engine.deleteTask('x');

      final row = (await h.localTask('x'))!;
      expect(row['deleted_at'], isNotNull);
      expect(row['status'], 'open');
      final entry = (await h.store.queueEntries()).single;
      expect(entry.kind, queueTrashTasks);
      expect(entry.rowIds, ['x']);
      expect(entry.payload['task_ids'], ['x']);
      expect(entry.payload['expected_versions'], {'x': 3});

      gate.complete();
      await h.engine.idle();
    });

    test('§5.2 R4 되돌리기 대기 시간 없이 시계를 돌리지 않아도 바로 보낸다 (expected_versions 에 로컬 version)', () async {
      await h.engine.deleteTask('x');
      await h.engine.idle();
      expect(h.remote.trashCalls, 1);
      expect(h.remote.trashedVersions.single, {'x': 3});
      expect(await h.store.queueEntries(), isEmpty);
      expect(h.remote.serverTaskById('x')!['deleted_at'], isNotNull);
    });

    test('§5.2 R4 서버가 삭제를 받은 뒤 당겨오기로 서버 값(version 올라감, 삭제 표시)이 로컬에 들어온다', () async {
      await h.engine.deleteTask('x');
      await h.engine.idle();
      final row = (await h.localTask('x'))!;
      expect(row['version'], 4);
      expect(row['deleted_at'], isNotNull);
    });

    test('§5.11.7 Q29 서버 응답 전에 당겨오기가 돌아도(서버 행에는 삭제 표시 없음) 보류 항목이 있어 삭제 표시가 되살아나지 않는다', () async {
      final gate = Completer<void>();
      h.remote.trashGate = gate;
      await h.engine.deleteTask('x');
      await pumpEventQueue();
      expect(h.remote.trashCalls, 1);

      // 서버 행은 그대로(삭제 표시 없음) 같은 version 으로 한 번 더 온다.
      h.remote.serverTaskById('x')!['changed_at'] = '2026-11-10T09:00:03.000000+00:00';
      await h.engine.pull();
      expect((await h.localTask('x'))!['deleted_at'], isNotNull, reason: '보류 항목이 있어 덮이지 않는다');

      gate.complete();
      await h.engine.idle();
      expect((await h.localTask('x'))!['deleted_at'], isNotNull);
    });

    test('§5.2 R4 없는 행을 지우려 하면 대기열을 만들지 않는다', () async {
      await h.engine.deleteTask('no-such-task');
      await h.engine.idle();
      expect(await h.store.queueEntries(), isEmpty);
      expect(h.remote.trashCalls, 0);
    });
  });
}
