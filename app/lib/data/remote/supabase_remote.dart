import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../local/table_keys.dart';
import 'error_mapping.dart';
import 'realtime_system.dart';
import 'remote.dart';

/// [Remote] 의 Supabase 구현. 서버 오류를 [RemoteException] 으로 바꾼다 (상태·메시지·`details`·코드).
///
/// 행·RPC 요청(REST)은 [newRestClient] 가 만든 클라이언트로 보낸다. 그 클라이언트는 자기 HTTP 연결 묶음을 가지므로
/// [resetConnections] 때 새로 만들고 옛 것을 닫아, 끊기기 전에 열어 둔 연결을 다시 쓰지 않는다 (Q74). [newRestClient] 가 없으면
/// REST 도 [_client] 로 보내고 연결 묶음은 바꾸지 못한다(진행 중인 요청 끊기만 한다). 실시간 구독·탈퇴는 늘 [_client] 다.
class SupabaseRemote implements Remote {
  SupabaseRemote(this._client, {SupabaseClient Function()? newRestClient})
    : _newRestClient = newRestClient {
    _rest = newRestClient?.call() ?? _client;
  }

  final SupabaseClient _client;
  final SupabaseClient Function()? _newRestClient;

  /// 지금 REST 요청을 보내는 클라이언트 (연결 묶음 하나).
  late SupabaseClient _rest;

  /// 지금 세대의 끊기 신호. 모든 REST 요청에 붙인다 (`abortSignal`). [resetConnections] 가 끝내면 그 요청들이 끊긴다.
  Completer<void> _abort = Completer<void>();
  bool _closed = false;

  /// 첨부 비공개 버킷 이름 (00 §2.2·§3).
  static const String _attachmentsBucket = 'attachments';

  @override
  Future<void> uploadAttachmentObject(
    String path,
    Uint8List bytes,
    String contentType,
  ) => _guard(() async {
    // upsert: false — 버킷 정책에 update 가 없다 (00 §3). 같은 경로가 이미 있으면 거절된다.
    await _rest.storage
        .from(_attachmentsBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
  });

  @override
  Future<String> createAttachmentUrl(String path, int seconds) => _guard(
    () => _rest.storage.from(_attachmentsBucket).createSignedUrl(path, seconds),
  );

  @override
  Future<void> removeAttachmentObjects(List<String> paths) => _guard(() async {
    await _rest.storage.from(_attachmentsBucket).remove(paths);
  });

  @override
  void resetConnections() {
    _abortInFlight();
    final factory = _newRestClient;
    if (factory == null || _closed) {
      return;
    }
    final previous = _rest;
    _rest = factory();
    unawaited(_disposeQuietly(previous));
  }

  @override
  void close() {
    if (_closed) {
      return;
    }
    _closed = true;
    _abortInFlight();
    if (_newRestClient != null) {
      unawaited(_disposeQuietly(_rest));
    }
  }

  void _abortInFlight() {
    final previous = _abort;
    _abort = Completer<void>();
    previous.complete();
  }

  /// 옛 REST 클라이언트를 닫는다 — 자기가 만든 HTTP 클라이언트를 닫아 연결 묶음의 소켓을 모두 끊는다. 닫다 난 오류는 버린다.
  static Future<void> _disposeQuietly(SupabaseClient client) async {
    try {
      await client.dispose();
    } on Object {
      // 이미 끊긴 연결을 닫다 난 오류다. 새 클라이언트는 이미 쓰고 있다.
    }
  }

  /// REST 요청에 붙일 끊기 신호.
  Future<void> get _signal => _abort.future;

  /// 수정 본문에 넣지 않는 열: 서버가 정하거나(트리거) 바뀌면 안 되는 것 (00 §2.1, §5.3).
  static const Set<String> _serverOwnedColumns = {
    'id',
    'user_id',
    'version',
    'changed_at',
  };

  @override
  Future<JsonRow?> fetchRow(String table, String id) => _guard(() async {
    final row = await _rest
        .from(table)
        .select()
        .eq(keyColumnOf(table), id)
        .maybeSingle()
        .abortSignal(_signal);
    return row == null ? null : Map<String, Object?>.from(row);
  });

  @override
  Future<bool> hasDeletion(String table, String rowId) => _guard(() async {
    final rows = await _rest
        .from('deletions')
        .select('id')
        .eq('table_name', table)
        .eq('row_id', rowId)
        .limit(1)
        .abortSignal(_signal);
    return rows.isNotEmpty;
  });

  @override
  Future<JsonRow?> fetchProfile() => _guard(() async {
    // RLS 로 내 행만 보인다 (00 §3).
    final row = await _rest
        .from('profiles')
        .select()
        .limit(1)
        .maybeSingle()
        .abortSignal(_signal);
    return row == null ? null : Map<String, Object?>.from(row);
  });

  @override
  Future<void> insertRow(String table, JsonRow row) => _guard(() async {
    // 같은 ID 는 무시한다: on_conflict=id + Prefer: resolution=ignore-duplicates (00 §5.3, §2.1).
    await _rest
        .from(table)
        .upsert(row, onConflict: 'id', ignoreDuplicates: true)
        .abortSignal(_signal);
  });

  @override
  Future<void> insertTask(JsonRow row) => insertRow('tasks', row);

  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) => _guard(() async {
    final body = {
      for (final entry in changes.entries)
        if (!_serverOwnedColumns.contains(entry.key)) entry.key: entry.value,
    };
    final key = keyColumnOf(table);
    // version 조건 수정: PATCH …?id=eq.<id>&version=eq.<기대> + Prefer: return=representation (00 §5.3).
    final updated = await _rest
        .from(table)
        .update(body)
        .eq(key, id)
        .eq('version', expectedVersion)
        .select()
        .abortSignal(_signal);
    if (updated.isNotEmpty) {
      return Map<String, Object?>.from(updated.first);
    }
    // 0행: 같은 ID 를 다시 읽어 구분한다. 행이 보이면 충돌(서버 행 포함), 안 보이면 없음/남의 행 (00 §5.3, §7, Q60).
    final current = await _rest
        .from(table)
        .select()
        .eq(key, id)
        .maybeSingle()
        .abortSignal(_signal);
    if (current == null) {
      throw const RemoteException(
        status: 404,
        message: 'NOT_FOUND',
        code: 'PT404',
      );
    }
    throw RemoteException(
      status: 409,
      message: 'VERSION_CONFLICT',
      code: 'PT409',
      details: jsonEncode(current),
    );
  });

  @override
  Future<void> upsertRows(
    String table,
    List<JsonRow> rows, {
    required String onConflict,
  }) => _guard(() async {
    // 요청 한 번, resolution=merge-duplicates (기본), 본문에 id 를 넣지 않는다 (겹칠 때 서버 행 id 가 바뀌지 않게, Q59).
    final body = [
      for (final row in rows)
        {
          for (final entry in row.entries)
            if (entry.key != 'id') entry.key: entry.value,
        },
    ];
    await _rest
        .from(table)
        .upsert(body, onConflict: onConflict)
        .abortSignal(_signal);
  });

  @override
  Future<void> deleteRow(String table, String id) => _guard(() async {
    await _rest
        .from(table)
        .delete()
        .eq(keyColumnOf(table), id)
        .abortSignal(_signal);
  });

  @override
  Future<Object?> rpc(String name, JsonRow args) =>
      _guard(() => _rest.rpc<Object?>(name, params: args).abortSignal(_signal));

  @override
  Future<void> deleteAccount() => _guard(() async {
    // 서버 함수 이름은 임시 (Q64, 스프린트 9 에서 확정). 본문 없음.
    await _client.functions.invoke('delete-account');
  });

  @override
  Future<void> trashTasks({
    required List<String> taskIds,
    required Map<String, int> expectedVersions,
  }) => _guard(() async {
    await _rest
        .rpc<Object?>(
          'trash_tasks',
          params: {
            'p_task_ids': taskIds,
            'p_expected_versions': expectedVersions,
          },
        )
        .abortSignal(_signal);
  });

  @override
  Future<List<JsonRow>> fetchChanges(
    String table, {
    String? changedAfter,
    String? afterChangedAt,
    String? afterId,
    required int limit,
  }) => _guard(() async {
    var query = _rest.from(table).select();
    if (changedAfter != null) {
      query = query.gt('changed_at', changedAfter);
    }
    if (afterChangedAt != null && afterId != null) {
      final key = keyColumnOf(table);
      query = query.or(
        'changed_at.gt.$afterChangedAt,and(changed_at.eq.$afterChangedAt,$key.gt.$afterId)',
      );
    }
    final rows = await query
        .order('changed_at', ascending: true)
        .order(keyColumnOf(table), ascending: true)
        .limit(limit)
        .abortSignal(_signal);
    return [for (final row in rows) Map<String, Object?>.from(row)];
  });

  @override
  Future<String?> fetchLatestChangedAt(String table) => _guard(() async {
    final rows = await _rest
        .from(table)
        .select('changed_at')
        .order('changed_at', ascending: false)
        .limit(1)
        .abortSignal(_signal);
    return rows.isEmpty ? null : rows.first['changed_at'] as String;
  });

  @override
  SignalSubscription subscribeSignals({
    required void Function() onSignal,
    required void Function() onConnected,
    required void Function() onReady,
  }) {
    final channel = _client.channel('sync-signals');
    for (final table in signalTables) {
      // 신호의 내용은 읽지 않는다 (00 §8.1). 변경이 있었다는 사실만 전달한다.
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => onSignal(),
      );
    }
    // 가입 응답(subscribed)은 서버의 postgres 변경 구독 준비보다 먼저 온다. 준비 확인(system)을 따로 알린다 (Remote.subscribeSignals).
    // 채널마다 붙이므로 처음 구독·다시 보일 때의 새 구독·SDK 의 자동 재가입이 모두 같은 경로를 탄다.
    channel.onSystemEvents((payload) {
      if (isPostgresChangesReady(payload)) {
        onReady();
      }
    });
    channel.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        onConnected();
      }
    });
    return _ChannelSubscription(_client, channel);
  }

  Future<T> _guard<T>(Future<T> Function() call) async {
    if (_closed) {
      throw const RemoteException.network('closed');
    }
    try {
      return await call();
    } on RemoteException {
      rethrow;
    } on PostgrestException catch (e) {
      final details = e.details;
      throw RemoteException(
        status: statusOfPostgrestCode(e.code),
        message: e.message,
        code: e.code,
        details: details == null
            ? null
            : (details is String ? details : jsonEncode(details)),
      );
    } on StorageException catch (e) {
      // 메시지에는 경로·주소가 들어 있을 수 있어 버리고 상태만 남긴다 (서명 주소·토큰이 새지 않게, 4B-3 A24).
      throw RemoteException(
        status: int.tryParse(e.statusCode ?? ''),
        message: 'STORAGE_ERROR',
      );
    } on FunctionException catch (e) {
      throw RemoteException(
        status: e.status,
        message: e.reasonPhrase ?? 'FUNCTION_ERROR',
      );
    } on AuthException catch (e) {
      throw RemoteException(status: 401, message: e.message);
    } on Object catch (e) {
      // 소켓·시간 초과·연결 끊김·요청 끊기(`RequestAbortedException`, Q74) 등 서버에 닿지 못한 모든 실패. 로그에 값을 남기지 않는다.
      throw RemoteException.network(e.runtimeType.toString());
    }
  }
}

class _ChannelSubscription implements SignalSubscription {
  _ChannelSubscription(this._client, this._channel);

  final SupabaseClient _client;
  final RealtimeChannel _channel;

  @override
  Future<void> cancel() async {
    await _client.removeChannel(_channel);
  }
}
