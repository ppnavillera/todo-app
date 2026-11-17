@TestOn('vm')
library;

import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';

import '../../support/sync_harness.dart';

/// 웹의 원격 실행기를 흉내 낸다: 열기 요청은 [openGate] 가 풀려야 끝나고,
/// 그 전에 연결이 닫히면 `Channel was closed before receiving a response` 처럼 실패한다.
class _SlowOpenExecutor extends QueryExecutor {
  _SlowOpenExecutor() : _inner = NativeDatabase.memory();

  final QueryExecutor _inner;
  final Completer<void> openGate = Completer<void>();
  bool closed = false;
  Future<bool>? _opened;

  @override
  SqlDialect get dialect => _inner.dialect;

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) => _opened ??= () async {
        await openGate.future;
        if (closed) {
          throw StateError('Channel was closed before receiving a response');
        }
        return _inner.ensureOpen(user);
      }();

  @override
  Future<List<Map<String, Object?>>> runSelect(String statement, List<Object?> args) {
    if (closed) {
      throw StateError('Channel was closed before receiving a response');
    }
    return _inner.runSelect(statement, args);
  }

  @override
  Future<int> runInsert(String statement, List<Object?> args) => _inner.runInsert(statement, args);

  @override
  Future<int> runUpdate(String statement, List<Object?> args) => _inner.runUpdate(statement, args);

  @override
  Future<int> runDelete(String statement, List<Object?> args) => _inner.runDelete(statement, args);

  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) => _inner.runCustom(statement, args);

  @override
  Future<void> runBatched(BatchedStatements statements) => _inner.runBatched(statements);

  @override
  TransactionExecutor beginTransaction() => _inner.beginTransaction();

  @override
  QueryExecutor beginExclusive() => _inner.beginExclusive();

  @override
  Future<void> close() async {
    closed = true;
    await _inner.close();
  }
}

void main() {
  setUp(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('00 §6 · 계약 A29: DB 가 열리는 중에 닫아도 열기를 기다리던 읽기가 오류 없이 끝나고 닫기도 끝난다', () async {
    final executor = _SlowOpenExecutor();
    final store = DriftLocalStore(AppDatabase(executor));

    final reading = store.queueEntries(); // 열기 요청이 걸린 읽기
    await pumpEventQueue();
    final closing = store.close(); // 열리는 중에 닫기
    await pumpEventQueue();
    expect(executor.closed, isFalse, reason: '열기가 끝나기 전에는 연결을 닫지 않는다');

    executor.openGate.complete();
    expect(await reading, isEmpty);
    await closing;
    expect(executor.closed, isTrue);
  });

  test('00 §8.1 Q61 1T 권장 수정 2: 열기가 영영 끝나지 않으면 localStoreCloseWaitMs − 1ms 까지는 close() 가 끝나지 않고 상한에서 끝난다', () async {
    final executor = _SlowOpenExecutor(); // openGate 를 풀지 않는다
    final clock = FakeClock(DateTime.utc(2026, 11, 17));
    final scheduler = FakeScheduler(clock);
    final store = DriftLocalStore(AppDatabase(executor), scheduler: scheduler);

    var closed = false;
    final closing = store.close().then((_) => closed = true);
    await pumpEventQueue();
    scheduler.advance(const Duration(milliseconds: localStoreCloseWaitMs - 1));
    await pumpEventQueue();
    expect(closed, isFalse);
    expect(executor.closed, isFalse);

    scheduler.advance(const Duration(milliseconds: 1));
    await closing;
    expect(closed, isTrue);
    expect(executor.closed, isTrue, reason: '기다리기를 멈추고 닫기를 이어 했다');
  });

  test('00 §6 · 계약 A29: 열기가 실패했어도 닫기는 끝난다', () async {
    final executor = _SlowOpenExecutor();
    executor.closed = true; // 열기 요청이 끝나면 실패한다
    final store = DriftLocalStore(AppDatabase(executor));

    final closing = store.close();
    executor.openGate.complete();
    await closing;
  });

  test('00 §6 · 계약 A29: 엔진을 닫은 뒤 걸려 있던 전송이 DB 닫힘으로 실패해도 잡히지 않는 예외가 없다', () async {
    final errors = <Object>[];
    await runZonedGuarded(() async {
      final gate = Completer<void>();
      final harness = SyncHarness.create(store: _FailingAfterGateStore(gate.future));
      harness.engine.start(); // 대기열 읽기가 걸린다
      await pumpEventQueue();
      harness.engine.dispose();
      gate.complete(); // DB 가 닫혀 걸려 있던 읽기가 실패한다
      await pumpEventQueue();
      await harness.store.close();
    }, (error, stack) => errors.add(error));
    expect(errors, isEmpty);
  });

  test('00 §6 · 계약 A29: 닫는 중이 아닐 때의 전송 오류는 숨기지 않는다', () async {
    final errors = <Object>[];
    await runZonedGuarded(() async {
      final gate = Completer<void>();
      final harness = SyncHarness.create(store: _FailingAfterGateStore(gate.future));
      harness.engine.start();
      await pumpEventQueue();
      gate.complete();
      await pumpEventQueue();
      harness.engine.dispose();
      await harness.store.close();
    }, (error, stack) => errors.add(error));
    expect(errors, isNotEmpty);
  });
}

/// 대기열 읽기가 [gate] 가 풀리면 DB 닫힘 오류로 실패하는 저장소.
class _FailingAfterGateStore extends DriftLocalStore {
  _FailingAfterGateStore(this.gate) : super(AppDatabase(NativeDatabase.memory()));

  final Future<void> gate;

  @override
  Future<List<QueueEntry>> queueEntries() async {
    await gate;
    throw StateError('Channel was closed before receiving a response');
  }
}
