@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/native_options.dart';
import 'package:todo_app/data/sync/background_pull.dart';
import 'package:todo_app/data/sync/session_link.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.2 변경분 당겨오기 — 당겨오기 두 개가 겹칠 때 (Q150, 2026-12-24 사람 결정).
///
/// 늦은 쪽(L)이 읽어 둔 것을 반영하기 전에 먼저 쪽(F)이 반영하면 L 이 받은 것은 낡았을 수 있다.
/// 엔진 둘이 저장소 하나를 같이 쓰는 두 경로를 만든다.
/// - 웹의 다른 탭: 두 엔진이 연결 하나를 같이 쓴다 (drift 공유 작업자).
/// - 안드로이드 주기 작업: 같은 SQLite 파일을 두 연결이 연다. 주기 작업 쪽은 진입 함수 [runPeriodicPull] 을 그대로 부른다.
enum Topology { otherTab, periodicJob }

/// 반영 트랜잭션에 들어가기 **직전**에 끼어들 수 있는 저장소. 끼어드는 일은 트랜잭션 밖에서 한다(안에서 기다리면 F 가 막힌다).
class GatedStore extends DriftLocalStore {
  GatedStore(super.db);

  Future<void> Function()? beforeTransaction;

  /// 이 저장소로 들어온 트랜잭션 수 = 당겨오기가 반영을 시도한 회차 수 (L 은 당겨오기만 한다).
  int rounds = 0;

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    rounds++;
    await beforeTransaction?.call();
    return super.transaction(action);
  }
}

/// 한 번 멈추는 지점.
class Hold {
  final Completer<void> arrived = Completer<void>();
  final Completer<void> gate = Completer<void>();

  Future<void> wait() {
    arrived.complete();
    return gate.future;
  }
}

const _seedAt = '2026-11-10T08:00:00.000000+00:00';

/// 초 단위 서버 시각 (09:00:00 기준).
String at(int seconds) =>
    '2026-11-10T09:${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}.000000+00:00';

class Pair {
  Pair._(
    this.topology,
    this.late,
    this.lateStore,
    this._openFirstStore,
    this._dir,
  );

  final Topology topology;

  /// 늦은 쪽(L).
  final SyncHarness late;
  final GatedStore lateStore;

  /// F 가 쓸 저장소를 연다. 탭이면 L 과 같은 연결, 주기 작업이면 같은 파일의 새 연결이다.
  final DriftLocalStore Function() _openFirstStore;
  final Directory? _dir;

  late final SyncHarness _tab = SyncHarness.create(
    store: _openFirstStore(),
    remote: late.remote,
    clock: late.clock,
  );
  bool _tabUsed = false;

  static Future<Pair> create(Topology topology) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    late final GatedStore lateStore;
    late final DriftLocalStore Function() openFirst;
    Directory? dir;
    switch (topology) {
      case Topology.otherTab:
        final db = AppDatabase(NativeDatabase.memory());
        lateStore = GatedStore(db);
        openFirst = () => DriftLocalStore(db);
      case Topology.periodicJob:
        final created = dir = Directory.systemTemp.createTempSync(
          'pull_stale_',
        );
        AppDatabase open() => AppDatabase(
          driftDatabase(
            name: 'pull-stale',
            native: nativeDatabaseOptions(
              databasePath: () async => '${created.path}/todo.sqlite',
              tempDirectoryPath: () async => created.path,
            ),
          ),
        );
        lateStore = GatedStore(open());
        openFirst = () => DriftLocalStore(open());
    }
    final late = SyncHarness.create(store: lateStore);
    final pair = Pair._(topology, late, lateStore, openFirst, dir);
    late.remote
      ..addList(serverList(id: SyncHarness.inboxId, changedAt: _seedAt))
      ..addTask(serverTask(id: 'seed', changedAt: _seedAt))
      ..addDeletion(
        serverDeletion(
          id: 'd-old',
          changedAt: _seedAt,
          tableName: 'tasks',
          rowId: 'old',
        ),
      )
      ..tables['tags']!.add(
        tableRow(
          'tags',
          'tag-seed',
          changedAt: _seedAt,
          extra: {'name': 'seed'},
        ),
      );
    await pair.pullLate();
    lateStore.rounds = 0;
    late.remote.fetches.clear();
    return pair;
  }

  FakeRemoteAccess get remote => FakeRemoteAccess(late);

  Future<void> pullLate() async {
    await late.engine.pull();
    await late.engine.idle();
  }

  /// F 가 한 번 당겨온다.
  Future<void> pullFirst() async {
    switch (topology) {
      case Topology.otherTab:
        _tabUsed = true;
        await _tab.engine.pull();
        await _tab.engine.idle();
      case Topology.periodicJob:
        final result = await runPeriodicPull(
          obtainSession: () async => const SessionOutcome.granted(
            SessionTokens(
              userId: 'user-a',
              accessToken: 'token',
              expiresAtSeconds: 0,
            ),
          ),
          openStore: (_) async => _openFirstStore(),
          createRemote: (_) => late.remote,
          clock: late.clock,
          scheduler: late.scheduler,
          log: (_) {},
        );
        expect(result, BackgroundPullResult.pulled);
    }
  }

  Future<List<String>> localIds(String table) async =>
      [for (final row in await lateStore.allRows(table)) row['id']! as String]
        ..sort();

  Future<void> dispose() async {
    if (_tabUsed) {
      _tab.engine.dispose(); // 연결은 L 과 같다: 닫기는 아래 한 번만
    }
    await late.dispose();
    _dir?.deleteSync(recursive: true);
  }
}

/// 서버 상태를 바꾸는 편의.
class FakeRemoteAccess {
  FakeRemoteAccess(this.h);

  final SyncHarness h;

  void addTask(
    String id,
    String changedAt, {
    int version = 1,
    String title = '제목',
  }) => h.remote.addTask(
    serverTask(id: id, changedAt: changedAt, version: version, title: title),
  );

  void deletion(String rowId, String changedAt, {String table = 'tasks'}) =>
      h.remote.addDeletion(
        serverDeletion(
          id: 'd-$rowId',
          changedAt: changedAt,
          tableName: table,
          rowId: rowId,
        ),
      );

  void purge(String id, String changedAt) {
    h.remote.serverTasks.removeWhere((t) => t['id'] == id);
    deletion(id, changedAt);
  }

  /// [table] 읽기 요청을 서버가 답하기 전에 한 번 붙잡는다.
  Hold holdFetch(String table) {
    final hold = Hold();
    h.remote.onFetch = (name) {
      if (name != table) {
        return;
      }
      h.remote.onFetch = null;
      h.remote.fetchGate = hold.gate;
      hold.arrived.complete();
    };
    return hold;
  }

  /// [holdFetch] 로 붙잡힌 요청만 남기고 다른 요청은 지나가게 한다.
  void passOthers() => h.remote.fetchGate = null;
}

/// L 의 다음 반영 트랜잭션 직전에 한 번 멈춘다.
Hold holdApply(GatedStore store) {
  final hold = Hold();
  store.beforeTransaction = () {
    store.beforeTransaction = null;
    return hold.wait();
  };
  return hold;
}

void main() {
  for (final topology in Topology.values) {
    final label = switch (topology) {
      Topology.otherTab => '웹의 다른 탭',
      Topology.periodicJob => '안드로이드 주기 작업',
    };

    group('00 §8.2-3 Q150 겹친 당겨오기 — $label', () {
      late Pair pair;

      setUp(() async => pair = await Pair.create(topology));
      tearDown(() => pair.dispose());

      // z 가 x 의 삭제 기록보다 29초 뒤이면 다음 당겨오기도 x 를 못 지운다. 3초 뒤이면(겹침 5초 안) 다음에 지워진다.
      for (final (gap, zAt) in [(29, 30), (3, 4)]) {
        test(
          '§8.2-3 F 가 L 의 반영 직전에 반영: 영구 삭제한 행이 되살아나지 않는다 (다음 삭제 기록 $gap초 뒤)',
          () async {
            final server = pair.remote..addTask('x', at(0));
            final hold = holdApply(pair.lateStore);
            final late = pair.late.engine.pull();
            await hold.arrived.future;

            server
              ..purge('x', at(1))
              ..deletion('z', at(zAt));
            await pair.pullFirst();
            hold.gate.complete();
            await late;
            await pair.late.engine.idle();

            expect(await pair.localIds('tasks'), ['seed'], reason: '겹친 직후');
            await pair.pullLate();
            expect(await pair.localIds('tasks'), ['seed'], reason: '다음 당겨오기 뒤');
            expect(await pair.lateStore.cursor('deletions'), at(zAt));
          },
        );
      }

      test(
        '§8.2-3 F 가 L 의 tasks 받기와 deletions 읽기 사이에 반영해도 되살아나지 않는다',
        () async {
          final server = pair.remote..addTask('x', at(0));
          // tasks 는 이미 받았고 deletions 는 아직인 지점.
          final hold = server.holdFetch('checklist_items');
          final late = pair.late.engine.pull();
          await hold.arrived.future;
          server.passOthers();

          server
            ..purge('x', at(1))
            ..deletion('z', at(30));
          await pair.pullFirst(); // deletions 커서만 옮긴다
          expect(await pair.lateStore.cursor('tasks'), _seedAt);
          expect(await pair.lateStore.cursor('deletions'), at(30));
          hold.gate.complete();
          await late;
          await pair.late.engine.idle();

          expect(await pair.localIds('tasks'), ['seed']);
          await pair.pullLate();
          expect(await pair.localIds('tasks'), ['seed']);
        },
      );

      test('§8.2 F 가 반영했어도 커서를 옮기지 않았으면 L 은 버리지 않고 한 번에 반영한다', () async {
        pair.remote.addTask('x', at(0));
        await pair.pullFirst(); // x 와 커서를 먼저 반영
        final hold = holdApply(pair.lateStore);
        final late = pair.late.engine.pull();
        await hold.arrived.future;

        await pair.pullFirst(); // 새 것이 없다
        hold.gate.complete();
        await late;
        await pair.late.engine.idle();

        expect(pair.lateStore.rounds, 1);
        expect(await pair.localIds('tasks'), ['seed', 'x']);
      });

      test('§8.2 버린 회차에서만 본 새 할 일도 같은 당겨오기에서 들어온다', () async {
        final server = pair.remote..addTask('m', at(10));
        // F 가 m 까지 받고 반영 전에 멈춘다.
        final firstHold = server.holdFetch('checklist_items');
        final first = pair.pullFirst();
        await firstHold.arrived.future;
        server
          ..passOthers()
          ..addTask('n', at(20)); // F 는 못 본다
        final hold = holdApply(pair.lateStore);
        final late = pair.late.engine.pull();
        await hold.arrived.future;

        firstHold.gate.complete();
        await first;
        hold.gate.complete();
        await late;
        await pair.late.engine.idle();

        expect(await pair.localIds('tasks'), ['m', 'n', 'seed']);
        expect(pair.lateStore.rounds, 2);
        expect(await pair.lateStore.cursor('tasks'), at(20));
      });

      test('§8.2-2 L 이 받은 옛 판의 행이 F 가 반영한 새 판을 덮지 않는다', () async {
        final server = pair.remote..addTask('t', at(0), title: '옛 제목');
        final hold = holdApply(pair.lateStore);
        final late = pair.late.engine.pull();
        await hold.arrived.future;

        server.h.remote.serverTasks.removeWhere((t) => t['id'] == 't');
        server.addTask('t', at(10), version: 2, title: '새 제목');
        await pair.pullFirst();
        hold.gate.complete();
        await late;
        await pair.late.engine.idle();

        expect((await pair.lateStore.getRow('tasks', 't'))!['title'], '새 제목');
      });

      test('§8.2-2 자연 키가 같은 옛 태그가 F 가 반영한 새 태그를 밀어내지 않는다', () async {
        final tags = pair.late.remote.tables['tags']!;
        tags.add(
          tableRow('tags', 'tag-1', changedAt: at(0), extra: {'name': 'home'}),
        );
        final hold = holdApply(pair.lateStore);
        final late = pair.late.engine.pull();
        await hold.arrived.future;

        // 다른 곳에서: tag-1 의 이름을 바꾸고, 옛 이름을 쓰는 새 태그를 만들었다.
        tags
          ..removeWhere((t) => t['id'] == 'tag-1')
          ..add(
            tableRow(
              'tags',
              'tag-1',
              changedAt: at(10),
              extra: {'name': 'work', 'version': 2},
            ),
          )
          ..add(
            tableRow(
              'tags',
              'tag-2',
              changedAt: at(11),
              extra: {'name': 'home'},
            ),
          );
        await pair.pullFirst();
        hold.gate.complete();
        await late;
        await pair.late.engine.idle();

        final local = {
          for (final row in await pair.lateStore.allRows('tags'))
            row['id']: row['name'],
        };
        expect(local, {'tag-seed': 'seed', 'tag-1': 'work', 'tag-2': 'home'});
      });

      test('§8.2 읽는 동안 어느 표의 커서가 지워져도 버리고 그 표를 처음부터 다시 읽는다', () async {
        final tags = pair.late.remote.tables['tags']!;
        tags.add(
          tableRow('tags', 'tag-new', changedAt: at(0), extra: {'name': 'new'}),
        );
        final hold = holdApply(pair.lateStore);
        final late = pair.late.engine.pull();
        await hold.arrived.future;

        await pair.lateStore.deleteCursor(
          'tags',
        ); // 보내기의 자연 키 충돌 경로가 하는 일 (Q59 P2)
        hold.gate.complete();
        await late;
        await pair.late.engine.idle();

        expect(
          pair.late.remote.fetches
              .lastWhere((f) => f.table == 'tags')
              .changedAfter,
          isNull,
        );
        expect(pair.lateStore.rounds, 2);
      });

      test(
        '§8.2 겹침이 이어지면 상한에서 멈추고 낡은 것을 반영하지 않으며, 재시도 때 새 할 일을 가져온다',
        () async {
          final server = pair.remote..addTask('x1', at(10));
          final failures = <bool>[];
          final watch = pair.late.engine.pullFailedChanges.listen(failures.add);
          addTearDown(watch.cancel);
          var round = 0;
          // L 이 반영하려 할 때마다: 방금 받은 x 를 영구 삭제하고 F 가 반영한 뒤, F 가 못 본 새 할 일을 더한다.
          pair.lateStore.beforeTransaction = () async {
            round++;
            if (round > 10) {
              return; // 상한이 없는 잘못된 구현도 시험이 끝나게
            }
            server.purge('x$round', at(round * 10 + 1));
            await pair.pullFirst();
            server.addTask('x${round + 1}', at(round * 10 + 10));
          };

          await pair.pullLate();

          expect(pair.lateStore.rounds, pullStaleRetryMax + 1);
          expect(await pair.localIds('tasks'), ['seed']);
          expect(pair.late.engine.pullFailed, isFalse, reason: '통신 실패가 아니다');
          expect(failures, isEmpty);

          pair.lateStore.beforeTransaction = null;
          final newest = 'x${pair.lateStore.rounds + 1}';
          pair.late.scheduler.advance(
            const Duration(milliseconds: syncRetryIntervalMs),
          );
          await pair.late.engine.idle();
          expect(await pair.localIds('tasks'), ['seed', newest]);
        },
      );
    });
  }

  test(
    '§8.2-3 Q150 첫 당겨오기: 커서가 그대로여도 읽는 동안 로컬에 행이 생기면 버리고 보통 당겨오기를 한다',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase(NativeDatabase.memory());
      final store = GatedStore(db);
      final h = SyncHarness.create(store: store);
      addTearDown(h.dispose);
      h.remote
        ..addList(serverList(id: SyncHarness.inboxId, changedAt: _seedAt))
        ..addDeletion(
          serverDeletion(
            id: 'd-old',
            changedAt: _seedAt,
            tableName: 'tasks',
            rowId: 'old',
          ),
        );
      final hold = holdApply(store);
      final late = h.engine.pull();
      await hold.arrived.future;

      // 커서를 옮기지 않는 쓰기: 커서 비교로는 알 수 없고 첫 당겨오기의 재확인만 잡는다.
      await DriftLocalStore(
        db,
      ).putRow('tasks', serverTask(id: 'local', changedAt: _seedAt));
      hold.gate.complete();
      await late;
      await h.engine.idle();

      final deletions = h.remote.fetches
          .where((f) => f.table == 'deletions')
          .toList();
      expect(store.rounds, 2);
      expect(deletions.first.changedAfter, isNotNull, reason: '첫 회차는 기준점부터');
      expect(deletions.last.changedAfter, isNull, reason: '다시 읽을 때는 보통 당겨오기');
    },
  );

  group('00 §8.1·§8.2 Q150 주기 작업이 늦은 쪽일 때', () {
    late Pair pair;
    late Directory dir;
    late List<String> logs;
    late GatedStore jobStore;

    AppDatabase open() => AppDatabase(
      driftDatabase(
        name: 'pull-stale-job',
        native: nativeDatabaseOptions(
          databasePath: () async => '${dir.path}/todo.sqlite',
          tempDirectoryPath: () async => dir.path,
        ),
      ),
    );

    late SyncHarness app;

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      dir = Directory.systemTemp.createTempSync('pull_stale_job_');
      logs = [];
      app = SyncHarness.create(store: DriftLocalStore(open()));
      app.remote
        ..addList(serverList(id: SyncHarness.inboxId, changedAt: _seedAt))
        ..addTask(serverTask(id: 'seed', changedAt: _seedAt))
        ..addDeletion(
          serverDeletion(
            id: 'd-old',
            changedAt: _seedAt,
            tableName: 'tasks',
            rowId: 'old',
          ),
        );
      await app.engine.pull();
      await app.engine.idle();
      jobStore = GatedStore(open());
      pair = Pair._(Topology.periodicJob, app, jobStore, () => jobStore, null);
    });

    tearDown(() async {
      await app.dispose();
      dir.deleteSync(recursive: true);
    });

    Future<BackgroundPullResult> runJob() => runPeriodicPull(
      obtainSession: () async => const SessionOutcome.granted(
        SessionTokens(
          userId: 'user-a',
          accessToken: 'token',
          expiresAtSeconds: 0,
        ),
      ),
      openStore: (_) async => jobStore,
      createRemote: (_) => app.remote,
      clock: app.clock,
      scheduler: app.scheduler,
      log: logs.add,
    );

    Future<void> appPull() async {
      await app.engine.pull();
      await app.engine.idle();
    }

    Future<List<String>> localIds() async => [
      for (final row in await app.store.allRows('tasks')) row['id']! as String,
    ]..sort();

    test('§8.2-3 앱이 먼저 반영하면 주기 작업은 다시 읽고, 지운 행을 되살리지 않는다', () async {
      final server = pair.remote..addTask('x', at(0));
      final hold = holdApply(jobStore);
      final job = runJob();
      await hold.arrived.future;

      server
        ..purge('x', at(1))
        ..deletion('z', at(30));
      await appPull();
      hold.gate.complete();

      expect(await job, BackgroundPullResult.pulled);
      expect(jobStore.rounds, 2);
      expect(await localIds(), ['seed']);
    });

    test(
      '§8.2 겹침이 이어지면 주기 작업은 상한에서 멈추고 성공이 아닌 결과를 낸다 (다음 주기가 다시 한다, Q76)',
      () async {
        final server = pair.remote..addTask('x1', at(10));
        var round = 0;
        jobStore.beforeTransaction = () async {
          round++;
          if (round > 10) {
            return;
          }
          server.purge('x$round', at(round * 10 + 1));
          await appPull();
          server.addTask('x${round + 1}', at(round * 10 + 10));
        };

        expect(await runJob(), BackgroundPullResult.error);
        expect(round, pullStaleRetryMax + 1);
        expect(logs.last, '[sync-periodic-pull] end error StalePullException');
        expect(await localIds(), ['seed']);
      },
    );
  });
}
