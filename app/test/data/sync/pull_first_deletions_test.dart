@TestOn('vm')
library;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/local/table_keys.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/timestamps.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 2026-11-09 의 [hour]시 [second]초 (옛 삭제 기록).
String _old(int second, {int hour = 8}) => formatTimestampMicros(
  DateTime.utc(
    2026,
    11,
    9,
    hour,
  ).add(Duration(seconds: second)).microsecondsSinceEpoch,
);

/// 2026-11-[day] 00:00 에서 [second]초 뒤.
String _day(int day, [int second = 0]) => formatTimestampMicros(
  DateTime.utc(2026, 11, day, 0, 0, second).microsecondsSinceEpoch,
);

/// 첫 당겨오기 도중과 그 뒤의 시각. 둘의 사이는 겹침 시간(5초)보다 멀어야 늦게 잡은 기준점이 앞의 것을 놓친다.
const String _t1 = '2026-11-10T09:00:01.000000+00:00';
const String _t2 = '2026-11-10T09:00:30.000000+00:00';

/// 반영 트랜잭션 도중에 한 번 실패하는 저장소 (앱이 죽어 트랜잭션이 되돌아가는 것).
class _FailOnceStore extends DriftLocalStore {
  _FailOnceStore(super.db);

  String? failOnPut;

  @override
  Future<void> putRow(String table, JsonRow row) async {
    if (table == failOnPut) {
      failOnPut = null;
      throw StateError('앱이 죽었다');
    }
    await super.putRow(table, row);
  }
}

/// 로컬 DB 의 모든 행과 커서.
Future<Map<String, Object?>> _snapshot(LocalStore store) async => {
  for (final table in localTables) table: await store.allRows(table),
  for (final table in pulledTables) 'cursor:$table': await store.cursor(table),
};

void main() {
  late SyncHarness h;

  setUp(() => h = SyncHarness.create());

  tearDown(() => h.dispose());

  Future<void> pull([SyncHarness? other]) async {
    final target = other ?? h;
    await target.engine.pull();
    await target.engine.idle();
  }

  void seedServerInbox() => h.remote.addList(
    serverList(
      id: SyncHarness.inboxId,
      changedAt: '2026-11-10T08:00:00.000000+00:00',
    ),
  );

  void addServerTasks(List<String> ids) {
    for (final id in ids) {
      h.remote.addTask(
        serverTask(id: id, changedAt: '2026-11-10T08:00:01.000000+00:00'),
      );
    }
  }

  /// 다른 기기의 영구 삭제: 서버에서 행을 없애고 삭제 기록을 남긴다.
  void purgeOnServer(String taskId, String at) {
    h.remote.serverTasks.removeWhere((t) => t['id'] == taskId);
    h.remote.addDeletion(
      serverDeletion(
        id: 'del-$taskId',
        changedAt: at,
        tableName: 'tasks',
        rowId: taskId,
      ),
    );
  }

  Future<List<Object?>> localTaskIds() async => [
    for (final row in await h.localTasks()) row['id'],
  ];

  List<String?> deletionRequests() => [
    for (final f in h.remote.fetches)
      if (f.table == 'deletions') f.changedAfter,
  ];

  group('00 §8.2-3 로컬이 빈 첫 당겨오기에서는 옛 삭제 기록을 받지 않는다', () {
    test('§8.2-3 첫 당겨오기는 가장 최근 삭제 기록 − 겹침 시간부터만 요청한다', () async {
      seedServerInbox();
      // 옛 삭제 기록이 두 쪽이 넘게 쌓인 계정.
      for (var i = 0; i < pullPageSize + 100; i++) {
        h.remote.addDeletion(
          serverDeletion(
            id: 'old-${'$i'.padLeft(4, '0')}',
            changedAt: _old(i),
            tableName: 'tasks',
            rowId: 'x-$i',
          ),
        );
      }
      final latest = _old(0, hour: 20);
      h.remote.addDeletion(
        serverDeletion(
          id: 'latest',
          changedAt: latest,
          tableName: 'tasks',
          rowId: 'y',
        ),
      );

      await pull();

      expect(deletionRequests(), [
        pullLowerBound(latest, overlapMs: pullOverlapMs),
      ]);
      expect(await h.store.cursor('deletions'), latest);
    });

    for (final hasOld in [true, false]) {
      final account = hasOld ? '옛 삭제 기록이 있는 계정' : '삭제 기록이 0개인 계정';
      test('§8.2-3 첫 당겨오기 도중에 다른 기기가 영구 삭제한 행이 되살아나지 않는다 ($account)', () async {
        seedServerInbox();
        addServerTasks(['x', 'kept']);
        if (hasOld) {
          purgeOnServer('long-gone', _old(0));
        }
        var purged = false;
        h.remote.onFetch = (table) {
          // `tasks` 는 이미 받았다(x 가 들어 있다).
          if (table == 'checklist_items' && !purged) {
            purged = true;
            purgeOnServer('x', _t1);
            purgeOnServer('other', _t2);
          }
        };

        await pull();

        expect(purged, isTrue);
        expect(await localTaskIds(), ['kept']);
        expect(await h.store.cursor('deletions'), _t2);
      });
    }

    test('§8.2-3 삭제 기록이 0개인 계정도 이후의 삭제를 놓치지 않는다', () async {
      seedServerInbox();
      addServerTasks(['x', 'y', 'kept']);
      await pull();
      expect(await h.store.cursor('deletions'), isNull);

      purgeOnServer('x', _day(12));
      purgeOnServer('y', _day(13));
      h.remote.fetches.clear();
      await pull();

      expect(await localTaskIds(), ['kept']);
      expect(deletionRequests(), [null]);
    });

    for (final cut in ['가운데 표 읽기', '삭제 기록 읽기', '반영 트랜잭션']) {
      test('§8.2-3 첫 당겨오기가 $cut 에서 끊겼다 다시 시작해도 처음 받는 기기와 결과가 같다', () async {
        seedServerInbox();
        addServerTasks(['x', 'kept']);
        purgeOnServer('long-gone', _old(0));
        final store = _FailOnceStore(AppDatabase(NativeDatabase.memory()));
        SyncHarness open() => SyncHarness.create(
          store: store,
          remote: h.remote,
          clock: h.clock,
          scheduler: h.scheduler,
        );
        final first = open();
        switch (cut) {
          case '가운데 표 읽기':
            h.remote.fetchErrorsByTable['sort_orders'] = [
              const RemoteException.network(),
            ];
          case '삭제 기록 읽기':
            h.remote.fetchErrorsByTable['deletions'] = [
              const RemoteException.network(),
            ];
          default:
            store.failOnPut = 'tasks'; // lists 를 넣은 뒤
        }

        await pull(first);
        expect(first.engine.pullFailed, isTrue);
        final afterCut = await _snapshot(store);
        first.engine.dispose();

        // 다시 시작하기 전에 다른 기기가 지운다.
        purgeOnServer('x', _t1);
        purgeOnServer('other', _t2);
        final restarted = open();
        addTearDown(restarted.dispose);
        await pull(restarted);
        await pull(); // 끊긴 적 없는 새 기기

        expect(await _snapshot(store), await _snapshot(h.store));
        expect(await localTaskIds(), ['kept']);
        // 끊긴 시도는 행도 커서도 남기지 않았다.
        for (final entry in afterCut.entries) {
          expect(entry.value, anyOf(isNull, isEmpty), reason: entry.key);
        }
      });
    }

    for (final hadCursor in [true, false]) {
      final device = hadCursor ? '삭제 기록을 받아 본 기기' : '삭제 기록을 받은 적 없는 기기';
      test('§8.2-3 이미 쓰던 기기는 오래 꺼져 있었어도 모든 삭제 기록을 받는다 ($device)', () async {
        seedServerInbox();
        addServerTasks(['x', 'y', 'kept']);
        if (hadCursor) {
          purgeOnServer('long-gone', _old(0));
        }
        await pull();
        final cursor = await h.store.cursor('deletions');
        expect(cursor, hadCursor ? _old(0) : isNull);

        // 몇 주 동안 꺼져 있었다. 지울 할 일의 기록이 가장 오래된 쪽에 있고 그 뒤로 여러 쪽이 쌓였다.
        purgeOnServer('x', _day(12));
        purgeOnServer('y', _day(13));
        for (var i = 0; i < pullPageSize; i++) {
          purgeOnServer('z-$i', _day(20, i));
        }
        h.remote.fetches.clear();
        await pull();

        expect(await localTaskIds(), ['kept']);
        expect(deletionRequests(), hasLength(2));
        expect(
          deletionRequests().first,
          pullLowerBound(cursor, overlapMs: pullOverlapMs),
        );
        expect(await h.store.cursor('deletions'), _day(20, pullPageSize - 1));
      });
    }

    for (final failed in [false, true]) {
      final kind = failed ? '실패' : '보류';
      test(
        '§8.2-3 보내지 못한 로컬 변경($kind 항목)이 있으면 「로컬이 빈 첫 당겨오기」로 보지 않는다',
        () async {
          seedServerInbox();
          purgeOnServer('long-gone', _old(0));
          purgeOnServer('later', _old(0, hour: 20));
          final seq = await h.store.enqueue(
            kind: queueDeleteRow,
            rowIds: ['g'],
            payload: {'table': 'list_groups', 'id': 'g'},
          );
          if (failed) {
            await h.store.markQueueEntryFailed(seq, 'NOT_FOUND');
          }

          await pull();

          expect(h.remote.latestReads, isEmpty);
          expect(deletionRequests(), [null], reason: '보통 당겨오기는 처음부터 읽는다');
          expect(await h.store.queueEntries(), hasLength(1));
        },
      );
    }

    test('§8.2-3 커서가 없어도 로컬에 행이 있으면 「로컬이 빈 첫 당겨오기」로 보지 않는다', () async {
      seedServerInbox();
      purgeOnServer('long-gone', _old(0));
      await h.store.putRow(
        'lists',
        serverList(
          id: 'local-only',
          changedAt: _old(0),
          name: '로컬 목록',
          isInbox: false,
        ),
      );

      await pull();

      expect(h.remote.latestReads, isEmpty);
      expect(deletionRequests(), [null]);
    });

    test('§8.2-3 첫 당겨오기 두 개가 겹쳐도 그 사이 지워진 행이 남지 않는다', () async {
      seedServerInbox();
      addServerTasks(['x', 'kept']);
      purgeOnServer('long-gone', _old(0));
      // 같은 로컬 DB 를 쓰는 두 번째 엔진 (백그라운드 작업·웹의 다른 탭).
      final other = SyncHarness.create(
        store: h.store,
        remote: h.remote,
        clock: h.clock,
        scheduler: h.scheduler,
      );
      addTearDown(other.engine.dispose);

      // 나중 쪽: 첫 당겨오기로 판정한 뒤 기준점을 읽기 전에 멈춘다.
      final gate = Completer<void>();
      h.remote.latestGate = gate;
      final late = other.engine.pull();
      await pumpEventQueue();
      expect(h.remote.latestReads, hasLength(1));

      // 먼저 쪽이 끝까지 가서 x 를 넣는다. 그 뒤 x 가 영구 삭제되고 더 뒤의 삭제 기록이 생긴다.
      await pull();
      expect(await localTaskIds(), ['kept', 'x']);
      purgeOnServer('x', _t1);
      purgeOnServer('other', _t2);

      gate.complete();
      await late;
      await other.engine.idle();

      expect(await localTaskIds(), ['kept']);
      expect(await h.store.cursor('deletions'), _t2);
      expect(other.engine.pullFailed, isFalse, reason: '실패가 아니라 다시 읽는다');
    });
  });

  group('00 §8.2-3 기준점 읽기도 다른 읽기와 같은 길을 지난다', () {
    const expired = RemoteException(status: 401, message: 'JWT expired');

    test('§8.2-3 기준점 읽기의 401 은 세션을 갱신하고 다시 읽는다', () async {
      seedServerInbox();
      h.remote.latestErrors.add(expired);

      await pull();

      expect(h.refresher.refreshCount, 1);
      expect(h.remote.latestReads, hasLength(2));
      expect(h.engine.pullFailed, isFalse);
      expect(await h.store.getRow('lists', SyncHarness.inboxId), isNotNull);
    });

    test('§8.2-3 세션 갱신은 기준점과 표 읽기를 합쳐 당겨오기 한 번에 한 번이다', () async {
      seedServerInbox();
      h.remote.latestErrors.add(expired);
      h.remote.fetchErrors.add(expired);

      await h.engine.pull();

      expect(h.refresher.refreshCount, 1);
      expect(h.engine.pullFailed, isTrue);
      expect(await h.store.allRows('lists'), isEmpty);
    });

    test('§8.1 걸린 기준점 읽기는 시간 제한에 끊고 재시도한다', () async {
      seedServerInbox();
      h.remote.hangLatest = 1;
      final pulling = h.engine.pull();
      await pumpEventQueue();
      expect(h.remote.fetches, isEmpty, reason: '기준점 전에는 다른 표를 읽지 않는다');

      h.scheduler.advance(const Duration(milliseconds: remoteRequestTimeoutMs));
      await pulling;
      expect(h.engine.pullFailed, isTrue);

      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs));
      await h.engine.idle();
      expect(h.engine.pullFailed, isFalse);
      expect(await h.store.getRow('lists', SyncHarness.inboxId), isNotNull);
    });
  });
}
