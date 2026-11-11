import 'dart:async';

import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/timestamps.dart';

import 'rows.dart';

/// `fetchChanges` 호출 한 번의 기록.
class FetchRequest {
  FetchRequest(this.table, this.changedAfter, this.afterChangedAt, this.afterId, this.limit);

  final String table;
  final String? changedAfter;
  final String? afterChangedAt;
  final String? afterId;
  final int limit;
}

/// 메모리로 서버처럼 동작하는 가짜 원격 (sync-contract §1.3). 실제 네트워크를 쓰지 않는다.
/// - 넣기는 같은 ID 를 무시하고, R4 는 version 이 다르면 409 `VERSION_CONFLICT` 를 낸다.
/// - 변경분 읽기는 `changed_at > 하한`, `(changed_at, id)` 순서, 쪽 크기를 서버처럼 지킨다 (마이크로초 비교).
class FakeRemote implements Remote {
  FakeRemote(this._clock, {this.userId = 'user-a'});

  final Clock _clock;
  final String userId;

  final Map<String, List<JsonRow>> tables = {'lists': [], 'tasks': [], 'deletions': []};

  // ── 호출 기록 ────────────────────────────────────────────────────
  final List<JsonRow> insertedPayloads = [];
  int insertCalls = 0;
  int trashCalls = 0;
  final List<Map<String, int>> trashedVersions = [];
  final List<FetchRequest> fetches = [];

  /// 호출 순서 기록: `insert:<id>`, `trash:<id,...>`.
  final List<String> callLog = [];

  /// 설정하면 해당 호출이 이 Completer 가 끝날 때까지 서버 응답을 기다린다 (응답 전 상태를 만들려고).
  Completer<void>? insertGate;
  Completer<void>? trashGate;
  Completer<void>? fetchGate;

  // ── 오류 주입 ────────────────────────────────────────────────────
  /// 다음 넣기 호출들이 차례로 낼 오류 (한 호출에 하나씩 소비).
  final List<RemoteException> insertErrors = [];

  /// true 면 넣기 오류를 내기 전에 서버가 행을 저장한다 (「서버는 받았지만 응답이 끊김」).
  bool insertStoresBeforeError = false;
  final List<RemoteException> trashErrors = [];

  /// 다음 읽기 호출들이 차례로 낼 오류 (호출 한 번에 하나).
  final List<RemoteException> fetchErrors = [];

  /// 특정 테이블 읽기만 차례로 낼 오류.
  final Map<String, List<RemoteException>> fetchErrorsByTable = {};

  // ── 신호 ─────────────────────────────────────────────────────────
  int subscribeCount = 0;
  int activeSubscriptions = 0;
  void Function()? _onSignal;
  void Function()? _onConnected;

  /// true 면 구독하자마자 연결됐다고 알린다.
  bool autoConnect = false;

  bool get isSubscribed => activeSubscriptions > 0;

  /// 서버가 변경 신호를 보낸다. [data] 는 신호가 싣고 올 수 있는 행 값을 흉내 낼 뿐, 엔진은 받지 못한다.
  void emitSignal({Object? data}) => _onSignal?.call();

  void connect() => _onConnected?.call();

  // ── 서버 상태 편의 ───────────────────────────────────────────────
  String get nowText => formatTimestampMicros(_clock.now().toUtc().microsecondsSinceEpoch);

  void addTask(JsonRow row) => tables['tasks']!.add(row);

  void addList(JsonRow row) => tables['lists']!.add(row);

  void addDeletion(JsonRow row) => tables['deletions']!.add(row);

  JsonRow? serverTaskById(String id) {
    for (final row in tables['tasks']!) {
      if (row['id'] == id) {
        return row;
      }
    }
    return null;
  }

  JsonRow? serverListById(String id) {
    for (final row in tables['lists']!) {
      if (row['id'] == id) {
        return row;
      }
    }
    return null;
  }

  List<JsonRow> get serverTasks => tables['tasks']!;

  int fetchCount(String table) => fetches.where((f) => f.table == table).length;

  @override
  Future<void> insertTask(JsonRow row) async {
    insertCalls++;
    callLog.add('insert:${row['id']}');
    insertedPayloads.add(Map<String, Object?>.from(row));
    await insertGate?.future;
    final error = insertErrors.isEmpty ? null : insertErrors.removeAt(0);
    if (error == null || insertStoresBeforeError) {
      if (serverTaskById(row['id']! as String) == null) {
        final now = nowText;
        addTask(
          serverTask(
            id: row['id']! as String,
            changedAt: now,
            listId: row['list_id']! as String,
            title: row['title']! as String,
            userId: userId,
            createdAt: now,
          ),
        );
      }
    }
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<void> trashTasks({required List<String> taskIds, required Map<String, int> expectedVersions}) async {
    trashCalls++;
    callLog.add('trash:${taskIds.join(',')}');
    trashedVersions.add(Map<String, int>.from(expectedVersions));
    await trashGate?.future;
    if (trashErrors.isNotEmpty) {
      throw trashErrors.removeAt(0);
    }
    for (final id in taskIds) {
      final row = serverTaskById(id);
      if (row == null) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      final expected = expectedVersions[id];
      if (expected != null && expected != row['version']) {
        throw const RemoteException(status: 409, message: 'VERSION_CONFLICT');
      }
    }
    for (final id in taskIds) {
      final row = serverTaskById(id)!;
      row['deleted_at'] = nowText;
      row['version'] = (row['version']! as int) + 1;
      row['changed_at'] = nowText;
    }
  }

  @override
  Future<List<JsonRow>> fetchChanges(
    String table, {
    String? changedAfter,
    String? afterChangedAt,
    String? afterId,
    required int limit,
  }) async {
    fetches.add(FetchRequest(table, changedAfter, afterChangedAt, afterId, limit));
    await fetchGate?.future;
    final byTable = fetchErrorsByTable[table];
    if (byTable != null && byTable.isNotEmpty) {
      throw byTable.removeAt(0);
    }
    if (fetchErrors.isNotEmpty) {
      throw fetchErrors.removeAt(0);
    }
    final lower = changedAfter == null ? null : parseTimestampMicros(changedAfter);
    final afterMicros = afterChangedAt == null ? null : parseTimestampMicros(afterChangedAt);
    final matching = tables[table]!.where((row) {
      final micros = parseTimestampMicros(row['changed_at']! as String);
      if (lower != null && micros <= lower) {
        return false;
      }
      if (afterMicros != null) {
        if (micros < afterMicros) {
          return false;
        }
        if (micros == afterMicros && (row['id']! as String).compareTo(afterId!) <= 0) {
          return false;
        }
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final byTime = parseTimestampMicros(a['changed_at']! as String).compareTo(parseTimestampMicros(b['changed_at']! as String));
        return byTime != 0 ? byTime : (a['id']! as String).compareTo(b['id']! as String);
      });
    return [for (final row in matching.take(limit)) Map<String, Object?>.from(row)];
  }

  @override
  SignalSubscription subscribeSignals({required void Function() onSignal, required void Function() onConnected}) {
    subscribeCount++;
    activeSubscriptions++;
    _onSignal = onSignal;
    _onConnected = onConnected;
    if (autoConnect) {
      onConnected();
    }
    return _FakeSubscription(this);
  }
}

class _FakeSubscription implements SignalSubscription {
  _FakeSubscription(this._remote);

  final FakeRemote _remote;
  bool _cancelled = false;

  @override
  Future<void> cancel() async {
    if (_cancelled) {
      return;
    }
    _cancelled = true;
    _remote.activeSubscriptions--;
    _remote._onSignal = null;
    _remote._onConnected = null;
  }
}

/// 가짜 세션 갱신. [result] 가 갱신 성공 여부이고 [onRefresh] 로 호출 때 할 일(예: 서버가 다시 받아들이게)을 건다.
class FakeSessionRefresher implements SessionRefresher {
  int refreshCount = 0;
  bool result = true;
  void Function()? onRefresh;

  @override
  Future<bool> refreshSession() async {
    refreshCount++;
    onRefresh?.call();
    return result;
  }
}
