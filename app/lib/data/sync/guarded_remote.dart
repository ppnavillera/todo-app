import 'dart:async';
import 'dart:typed_data';

import '../../core/clock/scheduler.dart';
import '../../core/rules/policies/policies.dart';
import '../remote/remote.dart';

/// 원격 요청 하나하나에 시간 제한과 「복구 때 끊기」를 거는 [Remote] 감싸개 (00 §8.1, Q74). 엔진이 받은 원격을 이것으로 감싼다.
///
/// - 요청이 시간 제한(`remoteRequestTimeoutMs`) 안에 끝나지 않으면 그 요청을 일시 오류(`RemoteException.network`)로 끝내고
///   [resetConnections] 한다. 엔진은 이것을 다른 네트워크 오류처럼 다루어 재시도(`syncRetryIntervalMs`)를 탄다.
/// - [resetConnections] 는 안쪽 원격의 HTTP 연결 묶음을 새로 만들고(걸린 요청을 실제로 끊는다) 지금 진행 중인 요청을 모두
///   일시 오류로 끝낸다. 끊긴 요청의 늦은 결과·오류는 버린다. 그 요청이 서버에 닿았을 수는 있으므로, 다시 보낸 요청의 충돌은
///   엔진의 충돌 처리가 서버 행과 보내려던 값을 비교해 가른다 (Q60 (2)·(4), Q74).
/// - 요청 단위로 건다: 걸린 요청이 늦게 끝나도 그 결과로 로컬을 바꾸지 않는다(엔진은 이미 다음으로 넘어갔다).
///
/// 시간은 주입받은 [Scheduler] 로만 잰다 (CLAUDE.md §3). 가짜 시계로 기다리지 않고 시험할 수 있다.
class GuardedRemote implements Remote {
  GuardedRemote(
    this._inner, {
    required Scheduler scheduler,
    required Duration timeout,
    Duration uploadTimeout = const Duration(
      milliseconds: attachmentUploadTimeoutMs,
    ),
  }) : _scheduler = scheduler,
       _timeout = timeout,
       _uploadTimeout = uploadTimeout;

  final Remote _inner;
  final Scheduler _scheduler;
  final Duration _timeout;

  /// 첨부 올리기 한 번의 제한 (`attachmentUploadTimeoutMs`): 큰 파일이 표 요청 제한(15초)에 끊기지 않게 따로 둔다 (4B-3).
  final Duration _uploadTimeout;

  /// 지금 세대의 끊기 신호. [resetConnections]·[close] 가 끝내고 새 것으로 바꾼다.
  Completer<void> _abort = Completer<void>();

  @override
  void resetConnections() {
    _inner.resetConnections();
    _abortInFlight();
  }

  @override
  void close() {
    _abortInFlight();
    _inner.close();
  }

  void _abortInFlight() {
    final previous = _abort;
    _abort = Completer<void>();
    previous.complete();
  }

  /// [call] 을 시작하고, 끝남·시간 제한·끊기 신호 가운데 먼저 오는 것으로 끝낸다.
  Future<T> _run<T>(Future<T> Function() call, {Duration? timeout}) {
    final result = Completer<T>();
    final abort = _abort.future;
    ScheduledTask? timer;
    void finish(void Function() complete) {
      if (result.isCompleted) {
        return;
      }
      timer?.cancel();
      complete();
    }

    timer = _scheduler.after(timeout ?? _timeout, () {
      if (result.isCompleted) {
        return;
      }
      finish(
        () => result.completeError(const RemoteException.network('timeout')),
      );
      resetConnections(); // 걸린 요청을 실제로 끊고, 옛 연결을 다시 쓰지 않게 연결 묶음을 새로 만든다
    });
    unawaited(
      abort.then(
        (_) => finish(
          () => result.completeError(const RemoteException.network('aborted')),
        ),
      ),
    );
    unawaited(
      Future<T>.sync(call).then(
        (value) => finish(() => result.complete(value)),
        // 이미 끝낸(버린) 요청의 늦은 오류는 여기서 삼킨다 — 잡히지 않는 예외로 번지지 않게.
        onError: (Object error, StackTrace stack) =>
            finish(() => result.completeError(error, stack)),
      ),
    );
    return result.future;
  }

  @override
  Future<JsonRow?> fetchRow(String table, String id) =>
      _run(() => _inner.fetchRow(table, id));

  @override
  Future<bool> hasDeletion(String table, String rowId) =>
      _run(() => _inner.hasDeletion(table, rowId));

  @override
  Future<JsonRow?> fetchProfile() => _run(_inner.fetchProfile);

  @override
  Future<void> insertRow(String table, JsonRow row) =>
      _run(() => _inner.insertRow(table, row));

  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) => _run(
    () => _inner.updateRow(
      table,
      id,
      expectedVersion: expectedVersion,
      changes: changes,
    ),
  );

  @override
  Future<void> upsertRows(
    String table,
    List<JsonRow> rows, {
    required String onConflict,
  }) => _run(() => _inner.upsertRows(table, rows, onConflict: onConflict));

  @override
  Future<void> deleteRow(String table, String id) =>
      _run(() => _inner.deleteRow(table, id));

  @override
  Future<Object?> rpc(String name, JsonRow args) =>
      _run(() => _inner.rpc(name, args));

  @override
  Future<void> deleteAccount() => _run(_inner.deleteAccount);

  @override
  Future<void> insertTask(JsonRow row) => _run(() => _inner.insertTask(row));

  @override
  Future<void> trashTasks({
    required List<String> taskIds,
    required Map<String, int> expectedVersions,
  }) => _run(
    () =>
        _inner.trashTasks(taskIds: taskIds, expectedVersions: expectedVersions),
  );

  @override
  Future<List<JsonRow>> fetchChanges(
    String table, {
    String? changedAfter,
    String? afterChangedAt,
    String? afterId,
    required int limit,
  }) => _run(
    () => _inner.fetchChanges(
      table,
      changedAfter: changedAfter,
      afterChangedAt: afterChangedAt,
      afterId: afterId,
      limit: limit,
    ),
  );

  @override
  Future<String?> fetchLatestChangedAt(String table) =>
      _run(() => _inner.fetchLatestChangedAt(table));

  @override
  Future<void> uploadAttachmentObject(
    String path,
    Uint8List bytes,
    String contentType,
  ) => _run(
    () => _inner.uploadAttachmentObject(path, bytes, contentType),
    timeout: _uploadTimeout,
  );

  @override
  Future<String> createAttachmentUrl(String path, int seconds) =>
      _run(() => _inner.createAttachmentUrl(path, seconds));

  @override
  Future<void> removeAttachmentObjects(List<String> paths) =>
      _run(() => _inner.removeAttachmentObjects(paths));

  /// 실시간 구독은 감싸지 않는다 (한 번의 요청이 아니라 오래 열린 채널이다).
  @override
  SignalSubscription subscribeSignals({
    required void Function() onSignal,
    required void Function() onConnected,
    required void Function() onReady,
  }) => _inner.subscribeSignals(
    onSignal: onSignal,
    onConnected: onConnected,
    onReady: onReady,
  );
}
