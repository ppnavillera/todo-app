@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

const _retry = Duration(milliseconds: syncRetryIntervalMs);

void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();

  group('00 §8.1 쓰기 대기열 — 순서와 일시 오류 (Q28)', () {
    test('§8.1 대기열은 넣은 순서대로 하나씩 보낸다 (insert_task 다음 trash_tasks)', () async {
      h.remote.insertGate = null;
      await h.engine.createTask('가');
      await h.engine.idle();
      await h.engine.deleteTask('task-1');
      await h.engine.idle();
      expect(h.remote.callLog, ['insert:task-1', 'trash:task-1']);
    });

    test(
      '§8.1 앞 항목이 일시 오류(네트워크)면 뒤 항목은 보내지 않고 남기며, 재시도 간격 뒤 순서대로 모두 나간다',
      () async {
        h.remote.insertErrors.add(const RemoteException.network());
        await h.engine.createTask('가');
        await h.engine.deleteTask('task-1');
        await h.engine.idle();

        expect(h.remote.callLog, [
          'insert:task-1',
        ], reason: '뒤 항목(trash)은 보내지 않는다');
        expect((await entries()).map((e) => e.kind), [
          queueInsertTask,
          queueTrashTasks,
        ]);
        expect((await entries()).every((e) => e.isPending), isTrue);

        h.scheduler.advance(_retry - const Duration(milliseconds: 1));
        await h.engine.idle();
        expect(h.remote.callLog, [
          'insert:task-1',
        ], reason: '재시도 간격 전에는 다시 보내지 않는다');

        h.scheduler.advance(const Duration(milliseconds: 1));
        await h.engine.idle();
        expect(h.remote.callLog, [
          'insert:task-1',
          'insert:task-1',
          'trash:task-1',
        ]);
        expect(await entries(), isEmpty);
      },
    );

    for (final (label, error) in <(String, RemoteException)>[
      (
        '5xx',
        const RemoteException(status: 503, message: 'Service Unavailable'),
      ),
      ('429', const RemoteException(status: 429, message: 'RATE_LIMITED')),
      ('408', const RemoteException(status: 408, message: 'Request Timeout')),
      ('타임아웃', RemoteException.network('TimeoutException')),
    ]) {
      test(
        '§8.1 Q28 $label 은 일시 오류다: failed 가 되지 않고 로컬 행이 남으며 재시도로 나간다',
        () async {
          h.remote.insertErrors.add(error);
          await h.engine.createTask('일시 오류');
          await h.engine.idle();
          expect((await entries()).single.isPending, isTrue);
          expect(await h.localTask('task-1'), isNotNull);

          h.scheduler.advance(_retry);
          await h.engine.idle();
          expect(await entries(), isEmpty);
          expect(h.remote.serverTasks, hasLength(1));
        },
      );
    }

    test('§8.1 앱을 새로 띄워도(같은 DB) 보류 항목이 남아 있어 다시 보낸다', () async {
      h.remote.insertErrors.add(const RemoteException.network());
      await h.engine.createTask('앱이 꺼져도 남음');
      await h.engine.idle();
      expect(await entries(), hasLength(1));
      h.engine.dispose();

      final restarted = SyncHarness.create(
        store: h.store,
        remote: h.remote,
        clock: h.clock,
      );
      restarted.engine.start();
      await restarted.engine.idle();
      expect(await entries(), isEmpty);
      expect(h.remote.serverTasks, hasLength(1));
      restarted.engine.dispose();
    });

    test('§8.1 반복해서 일시 오류면 시도 횟수만 늘고 항목은 그대로다', () async {
      h.remote.insertErrors.addAll([
        const RemoteException.network(),
        const RemoteException.network(),
      ]);
      await h.engine.createTask('시도');
      await h.engine.idle();
      h.scheduler.advance(_retry);
      await h.engine.idle();
      expect((await entries()).single.attempts, 2);
      h.scheduler.advance(_retry);
      await h.engine.idle();
      expect(await entries(), isEmpty);
    });
  });

  group('00 §6, spec §6 접근 토큰 15분 — 401 (Q28)', () {
    test(
      '§6 401 을 받으면 failed 가 아니고 로컬 행이 남으며, 세션 갱신이 불린 뒤 같은 항목이 다시 나가 성공한다',
      () async {
        h.remote.insertErrors.add(
          const RemoteException(status: 401, message: 'JWT expired'),
        );
        await h.engine.createTask('만료된 토큰');
        await h.engine.idle();

        expect(h.refresher.refreshCount, 1);
        expect(h.remote.insertCalls, 2, reason: '같은 항목을 다시 보냈다');
        expect(await entries(), isEmpty);
        expect(h.remote.serverTasks, hasLength(1));
        expect(await h.localTask('task-1'), isNotNull);
      },
    );

    test('§6 세션 갱신이 실패하면 보류로 남고 재시도 간격 뒤 다시 시도한다', () async {
      h.refresher.result = false;
      h.remote.insertErrors.add(
        const RemoteException(status: 401, message: 'JWT expired'),
      );
      await h.engine.createTask('갱신 실패');
      await h.engine.idle();
      expect(h.refresher.refreshCount, 1);
      expect(h.remote.insertCalls, 1);
      expect((await entries()).single.isPending, isTrue);
      expect(await h.localTask('task-1'), isNotNull);

      h.refresher.result = true;
      h.scheduler.advance(_retry);
      await h.engine.idle();
      expect(await entries(), isEmpty);
    });

    test('§6 갱신 뒤에도 401 이면 무한 반복하지 않고 보류로 남긴다', () async {
      h.remote.insertErrors.addAll([
        const RemoteException(status: 401, message: 'JWT expired'),
        const RemoteException(status: 401, message: 'JWT expired'),
      ]);
      await h.engine.createTask('계속 401');
      await h.engine.idle();
      expect(h.refresher.refreshCount, 1);
      expect(h.remote.insertCalls, 2);
      expect((await entries()).single.isPending, isTrue);
    });
  });

  group(
    '00 §8.1 영구 오류 (Q28) — 상태가 400·403·404·409·422 이고 코드 문자열이 spec §7.1 의 것일 때만',
    () {
      for (final (status, code) in <(int, String)>[
        (400, 'VALIDATION'),
        (403, 'IN_TRASH'),
        (403, 'LIST_CLOSED'),
        (404, 'NOT_FOUND'),
        (409, 'VERSION_CONFLICT'),
        (422, 'LIMIT_EXCEEDED'),
        (422, 'DEPTH_EXCEEDED'),
      ]) {
        test(
          '§8.3 $status $code: 화면에 남기고(kept) 코드가 기록되며 확인하려고 한 번만 더 보내고 로컬 행은 남는다',
          () async {
            h.remote.insertErrors.add(
              RemoteException(status: status, message: code),
            );
            await h.engine.createTask('영구 오류');
            await h.engine.idle();

            final entry = (await entries()).single;
            expect(entry.status, queueKept);
            expect(entry.errorCode, code);
            expect(
              await h.localTask('task-1'),
              isNotNull,
              reason: '사용자가 만든 글을 잃지 않는다',
            );

            h.scheduler.advance(const Duration(seconds: 30));
            await h.engine.idle();
            // version 충돌은 서버가 답한 것이라 세션을 다시 확인하지 않는다.
            expect(
              h.remote.insertCalls,
              code == 'VERSION_CONFLICT' ? 1 : 2,
              reason: '그 뒤 재시도 없음',
            );
            expect(await h.store.watchSyncError().first, code);
          },
        );
      }

      test(
        '§8.3 올라가기 전에 지운 할 일이 거절되면 오류 줄 없이 버리고 글만 보관하며, 다른 행은 계속 보낸다',
        () async {
          h.remote.insertErrors.add(
            const RemoteException(status: 400, message: 'VALIDATION'),
          );
          await h.engine.createTask('실패할 것'); // task-1
          await h.engine.deleteTask('task-1'); // 같은 행에 걸린 뒤 항목
          await h.engine.createTask('다른 행'); // task-2
          await h.engine.idle();

          final left = (await entries()).single;
          expect((left.kind, left.status), (queueInsertTask, queueHeld));
          expect((left.payload['held']! as Map)['title'], '실패할 것');
          expect(await h.localTask('task-1'), isNull);
          expect(await h.store.watchSyncError().first, isNull);
          expect(h.remote.serverTaskById('task-2'), isNotNull);
          expect(h.remote.trashCalls, 0, reason: '서버에 없는 행의 삭제는 보내지 않는다');
        },
      );

      test('§8.1 Q28 실패한 insert_task 의 로컬 행은 지워지지 않고 당겨오기도 건드리지 않는다', () async {
        h.remote.insertErrors.add(
          const RemoteException(status: 400, message: 'VALIDATION'),
        );
        await h.engine.createTask('남아야 하는 글');
        await h.engine.idle();
        h.remote.addTask(
          serverTask(
            id: 'other',
            changedAt: '2026-11-10T09:30:00.000000+00:00',
          ),
        );
        await h.engine.pull();
        await h.engine.idle();
        final row = await h.localTask('task-1');
        expect(row, isNotNull);
        expect(row!['title'], '남아야 하는 글');
      });

      test(
        '§8.1 Q28 Q60 trash_tasks 가 409 VERSION_CONFLICT 를 받으면 failed 가 아니라 충돌 처리로 간다: 항목이 지워지고 로컬이 서버 값(삭제 표시 없음)으로 되돌아오며 안내가 난다',
        () async {
          await h.engine.createTask('지우려는 글');
          await h.engine.idle();
          expect((await h.localTask('task-1'))!['deleted_at'], isNull);

          final notices = <SyncNotice>[];
          final sub = h.engine.notices.listen(notices.add);
          h.remote.trashErrors.add(
            const RemoteException(status: 409, message: 'VERSION_CONFLICT'),
          );
          await h.engine.deleteTask('task-1');
          await h.engine.idle();
          await pumpEventQueue();

          expect(await entries(), isEmpty, reason: 'failed 로 남지 않고 끝난 것으로 지운다');
          expect(await h.store.watchSyncError().first, isNull);
          expect(h.remote.serverTaskById('task-1')!['deleted_at'], isNull);
          expect(
            (await h.localTask('task-1'))!['deleted_at'],
            isNull,
            reason: '서버 값으로 되돌아왔다',
          );
          expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
          await sub.cancel();
        },
      );
    },
  );

  group(
    '00 §8.1 표에 없는 상태·코드는 일시 오류로 취급한다 (Q28 — 지워질 수 있는 쪽으로 잘못 분류하지 않는다)',
    () {
      for (final (label, error) in <(String, RemoteException)>[
        (
          '코드 문자열 없는 403 (RLS 위반 42501)',
          const RemoteException(
            status: 403,
            message: 'new row violates row-level security policy',
          ),
        ),
        (
          '413',
          const RemoteException(status: 413, message: 'Payload Too Large'),
        ),
        (
          '400 이지만 spec §7.1 코드가 아닌 메시지',
          const RemoteException(status: 400, message: 'invalid input syntax'),
        ),
        (
          '422 FOCUS_TOO_SHORT (표에 없는 코드)',
          const RemoteException(status: 422, message: 'FOCUS_TOO_SHORT'),
        ),
        ('상태를 알 수 없는 오류', const RemoteException(message: 'unknown')),
        (
          '코드는 맞지만 상태가 표 밖(500)',
          const RemoteException(status: 500, message: 'VALIDATION'),
        ),
      ]) {
        test('§8.1 Q28 $label: failed 가 되지 않고 로컬 행이 남으며 재시도된다', () async {
          h.remote.insertErrors.add(error);
          await h.engine.createTask('표 밖 오류');
          await h.engine.idle();
          expect((await entries()).single.isPending, isTrue);
          expect(await h.localTask('task-1'), isNotNull);

          h.scheduler.advance(_retry);
          await h.engine.idle();
          expect(h.remote.insertCalls, 2);
          expect(await entries(), isEmpty);
        });
      }
    },
  );
}
