@TestOn('vm')
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/id_generator.dart';

import '../../support/sync_harness.dart';

final RegExp _uuidV4 = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  group('00 §8.1 쓰기 — 로컬 먼저 (할 일 만들기)', () {
    test('§8.1 로컬 먼저: 원격 호출이 끝나기 전에 로컬 행과 대기열 insert_task 1건이 생긴다', () async {
      final gate = Completer<void>();
      h.remote.insertGate = gate;

      final id = await h.engine.createTask('첫 할 일');
      expect(id, 'task-1');

      final row = (await h.localTask('task-1'))!;
      expect(row['list_id'], SyncHarness.inboxId);
      expect(row['title'], '첫 할 일');
      expect(row['status'], 'open');
      expect(row['version'], 1);
      expect(row['deleted_at'], isNull);
      expect(row['created_at'], '2026-11-10T09:00:00.000000Z', reason: '시각은 주입한 Clock');
      expect(row['user_id'], 'user-a');

      final entries = await h.store.queueEntries();
      expect(entries, hasLength(1));
      expect(entries.single.kind, queueInsertTask);
      expect(entries.single.rowIds, ['task-1']);
      expect(entries.single.isPending, isTrue);
      expect(h.remote.serverTasks, isEmpty, reason: '서버는 아직 응답하지 않았다');

      gate.complete();
      await h.engine.idle();
      expect(h.remote.serverTasks, hasLength(1));
      expect(await h.store.queueEntries(), isEmpty);
    });

    test('§8.1 서버로 보내는 내용에 user_id 가 없고 클라이언트가 만든 ID 가 들어 있다', () async {
      await h.engine.createTask('보낼 내용');
      await h.engine.idle();
      final payload = h.remote.insertedPayloads.single;
      expect(payload.containsKey('user_id'), isFalse);
      expect(payload['id'], 'task-1');
      expect(payload['list_id'], SyncHarness.inboxId);
      expect(payload['title'], '보낼 내용');
      expect(h.remote.serverTaskById('task-1')!['user_id'], 'user-a', reason: '서버 기본값 = 로그인 사용자');
    });

    test('spec §7.1 ID 는 UUID v4 모양(8-4-4-4-12, 3번째 묶음 4, 4번째 묶음 8·9·a·b 로 시작)이고 두 번 만들면 서로 다르다', () async {
      final real = SyncHarness.create(store: h.store, remote: h.remote, clock: h.clock, newId: secureUuidGenerator());
      final first = await real.engine.createTask('하나');
      final second = await real.engine.createTask('둘');
      await real.engine.idle();
      expect(first, matches(_uuidV4));
      expect(second, matches(_uuidV4));
      expect(first, isNot(second));

      final rng = Random(7);
      for (var i = 0; i < 200; i++) {
        expect(uuidV4(rng), matches(_uuidV4));
      }
    });

    test('§8.1 받은편지함 행이 로컬에 아직 없으면 만들지 않는다 (행도 대기열도 없다)', () async {
      final empty = SyncHarness.create();
      addTearDown(empty.dispose);
      expect(await empty.engine.createTask('받은편지함 없음'), isNull);
      expect(await empty.localTasks(), isEmpty);
      expect(await empty.store.queueEntries(), isEmpty);
      expect(empty.remote.insertCalls, 0);
    });

    test('§8.1 제목은 앞뒤를 자르지 않고 그대로 저장한다 (Q34), 한글도 그대로', () async {
      await h.engine.createTask('  한글 제목 ');
      await h.engine.idle();
      expect((await h.localTask('task-1'))!['title'], '  한글 제목 ');
      expect(h.remote.serverTaskById('task-1')!['title'], '  한글 제목 ');
    });

    test('§8.1 성공하면 대기열이 비고, 이어서 서버 행 값이 로컬에 들어온다', () async {
      await h.engine.createTask('성공');
      await h.engine.idle();
      expect(await h.store.queueEntries(), isEmpty);
      final local = (await h.localTask('task-1'))!;
      expect(local['created_at'], h.remote.serverTaskById('task-1')!['created_at'], reason: '서버 값이 진실');
    });
  });

  group('00 §2.1 같은 ID 로 다시 넣으면 무시한다 (멱등)', () {
    test('§2.1 서버는 받아 저장했지만 응답이 끊긴 일시 오류 뒤 같은 ID 로 다시 보내면 서버에 행이 정확히 1개다', () async {
      h.remote.insertStoresBeforeError = true;
      h.remote.insertErrors.add(const RemoteException.network());

      await h.engine.createTask('응답이 끊김');
      await h.engine.idle();
      expect(h.remote.serverTasks, hasLength(1), reason: '서버는 이미 저장했다');
      expect((await h.store.queueEntries()).single.isPending, isTrue, reason: '응답을 못 받아 보류로 남는다');

      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs));
      await h.engine.idle();

      expect(h.remote.insertCalls, 2);
      expect(h.remote.serverTasks, hasLength(1), reason: '같은 ID 는 무시되어 중복이 없다');
      expect(await h.store.queueEntries(), isEmpty);
      expect((await h.localTask('task-1')), isNotNull);
    });

    test('§2.1 같은 ID 의 두 번째 호출을 서버가 오류 없이 무시한다고 가정한 가짜로도 failed 가 없다', () async {
      await h.engine.createTask('한 번');
      await h.engine.idle();
      // 같은 payload 를 한 번 더 보낸다 (재시도에서 일어나는 일).
      await h.remote.insertTask({'id': 'task-1', 'list_id': SyncHarness.inboxId, 'title': '한 번', 'status': 'open'});
      expect(h.remote.serverTasks, hasLength(1));
      expect((await h.store.queueEntries()).where((e) => !e.isPending), isEmpty);
    });
  });
}
