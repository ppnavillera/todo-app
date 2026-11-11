import 'package:supabase_flutter/supabase_flutter.dart';

import 'remote.dart';

/// [Remote] 의 Supabase 구현. 서버 오류를 [RemoteException] 으로 바꾼다.
class SupabaseRemote implements Remote {
  SupabaseRemote(this._client);

  final SupabaseClient _client;

  @override
  Future<void> insertTask(JsonRow row) => _guard(() async {
        // 같은 ID 는 무시한다: on_conflict=id + Prefer: resolution=ignore-duplicates (00 §5.3, §2.1).
        await _client.from('tasks').upsert(row, onConflict: 'id', ignoreDuplicates: true);
      });

  @override
  Future<void> trashTasks({required List<String> taskIds, required Map<String, int> expectedVersions}) =>
      _guard(() async {
        await _client.rpc<Object?>('trash_tasks', params: {
          'p_task_ids': taskIds,
          'p_expected_versions': expectedVersions,
        });
      });

  @override
  Future<List<JsonRow>> fetchChanges(
    String table, {
    String? changedAfter,
    String? afterChangedAt,
    String? afterId,
    required int limit,
  }) =>
      _guard(() async {
        var query = _client.from(table).select();
        if (changedAfter != null) {
          query = query.gt('changed_at', changedAfter);
        }
        if (afterChangedAt != null && afterId != null) {
          query = query.or('changed_at.gt.$afterChangedAt,and(changed_at.eq.$afterChangedAt,id.gt.$afterId)');
        }
        final rows = await query.order('changed_at', ascending: true).order('id', ascending: true).limit(limit);
        return [for (final row in rows) Map<String, Object?>.from(row)];
      });

  @override
  SignalSubscription subscribeSignals({required void Function() onSignal, required void Function() onConnected}) {
    final channel = _client.channel('sync-signals');
    for (final table in const ['lists', 'tasks', 'deletions']) {
      // 신호의 내용은 읽지 않는다 (00 §8.1). 변경이 있었다는 사실만 전달한다.
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => onSignal(),
      );
    }
    channel.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        onConnected();
      }
    });
    return _ChannelSubscription(_client, channel);
  }

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PostgrestException catch (e) {
      throw RemoteException(status: _statusOf(e), message: e.message);
    } on AuthException catch (e) {
      throw RemoteException(status: 401, message: e.message);
    } on Object catch (e) {
      // 소켓·시간 초과·연결 끊김 등 서버에 닿지 못한 모든 실패. 로그에 값을 남기지 않는다.
      throw RemoteException.network(e.runtimeType.toString());
    }
  }

  /// PostgREST 오류 코드에서 HTTP 상태를 뽑는다. 서버 오류 함수는 SQLSTATE `PT<상태>` 로 올린다 (스프린트 1).
  static int? _statusOf(PostgrestException e) {
    final code = e.code;
    if (code == null) {
      return null;
    }
    if (code.startsWith('PT')) {
      return int.tryParse(code.substring(2));
    }
    final numeric = int.tryParse(code);
    if (numeric != null) {
      return numeric;
    }
    if (code == 'PGRST301' || code == 'PGRST303') {
      return 401; // 만료되었거나 잘못된 JWT
    }
    if (code == '42501') {
      return 403; // 행 단위 보안 위반
    }
    return null;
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
