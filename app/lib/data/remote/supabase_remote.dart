import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../local/table_keys.dart';
import 'error_mapping.dart';
import 'realtime_system.dart';
import 'remote.dart';

/// [Remote] 의 Supabase 구현. 서버 오류를 [RemoteException] 으로 바꾼다 (상태·메시지·`details`·코드).
class SupabaseRemote implements Remote {
  SupabaseRemote(this._client);

  final SupabaseClient _client;

  /// 수정 본문에 넣지 않는 열: 서버가 정하거나(트리거) 바뀌면 안 되는 것 (00 §2.1, §5.3).
  static const Set<String> _serverOwnedColumns = {'id', 'user_id', 'version', 'changed_at'};

  @override
  Future<JsonRow?> fetchRow(String table, String id) => _guard(() async {
        final row = await _client.from(table).select().eq(keyColumnOf(table), id).maybeSingle();
        return row == null ? null : Map<String, Object?>.from(row);
      });

  @override
  Future<JsonRow?> fetchProfile() => _guard(() async {
        // RLS 로 내 행만 보인다 (00 §3).
        final row = await _client.from('profiles').select().limit(1).maybeSingle();
        return row == null ? null : Map<String, Object?>.from(row);
      });

  @override
  Future<void> insertRow(String table, JsonRow row) => _guard(() async {
        // 같은 ID 는 무시한다: on_conflict=id + Prefer: resolution=ignore-duplicates (00 §5.3, §2.1).
        await _client.from(table).upsert(row, onConflict: 'id', ignoreDuplicates: true);
      });

  @override
  Future<void> insertTask(JsonRow row) => insertRow('tasks', row);

  @override
  Future<JsonRow> updateRow(String table, String id, {required int expectedVersion, required JsonRow changes}) =>
      _guard(() async {
        final body = {
          for (final entry in changes.entries)
            if (!_serverOwnedColumns.contains(entry.key)) entry.key: entry.value,
        };
        final key = keyColumnOf(table);
        // version 조건 수정: PATCH …?id=eq.<id>&version=eq.<기대> + Prefer: return=representation (00 §5.3).
        final updated = await _client.from(table).update(body).eq(key, id).eq('version', expectedVersion).select();
        if (updated.isNotEmpty) {
          return Map<String, Object?>.from(updated.first);
        }
        // 0행: 같은 ID 를 다시 읽어 구분한다. 행이 보이면 충돌(서버 행 포함), 안 보이면 없음/남의 행 (00 §5.3, §7, Q60).
        final current = await _client.from(table).select().eq(key, id).maybeSingle();
        if (current == null) {
          throw const RemoteException(status: 404, message: 'NOT_FOUND', code: 'PT404');
        }
        throw RemoteException(status: 409, message: 'VERSION_CONFLICT', code: 'PT409', details: jsonEncode(current));
      });

  @override
  Future<void> upsertRows(String table, List<JsonRow> rows, {required String onConflict}) => _guard(() async {
        // 요청 한 번, resolution=merge-duplicates (기본), 본문에 id 를 넣지 않는다 (겹칠 때 서버 행 id 가 바뀌지 않게, Q59).
        final body = [
          for (final row in rows)
            {
              for (final entry in row.entries)
                if (entry.key != 'id') entry.key: entry.value,
            },
        ];
        await _client.from(table).upsert(body, onConflict: onConflict);
      });

  @override
  Future<void> deleteRow(String table, String id) => _guard(() async {
        await _client.from(table).delete().eq(keyColumnOf(table), id);
      });

  @override
  Future<Object?> rpc(String name, JsonRow args) => _guard(() => _client.rpc<Object?>(name, params: args));

  @override
  Future<void> deleteAccount() => _guard(() async {
        // 서버 함수 이름은 임시 (Q64, 스프린트 9 에서 확정). 본문 없음.
        await _client.functions.invoke('delete-account');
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
          final key = keyColumnOf(table);
          query = query.or('changed_at.gt.$afterChangedAt,and(changed_at.eq.$afterChangedAt,$key.gt.$afterId)');
        }
        final rows =
            await query.order('changed_at', ascending: true).order(keyColumnOf(table), ascending: true).limit(limit);
        return [for (final row in rows) Map<String, Object?>.from(row)];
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
        details: details == null ? null : (details is String ? details : jsonEncode(details)),
      );
    } on FunctionException catch (e) {
      throw RemoteException(status: e.status, message: e.reasonPhrase ?? 'FUNCTION_ERROR');
    } on AuthException catch (e) {
      throw RemoteException(status: 401, message: e.message);
    } on Object catch (e) {
      // 소켓·시간 초과·연결 끊김 등 서버에 닿지 못한 모든 실패. 로그에 값을 남기지 않는다.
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
