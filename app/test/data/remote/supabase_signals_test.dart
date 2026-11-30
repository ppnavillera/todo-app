@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:stream_channel/stream_channel.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:todo_app/data/remote/supabase_remote.dart';
// ignore: depend_on_referenced_packages
import 'package:web_socket_channel/web_socket_channel.dart';

/// 가짜 실시간 서버 소켓 (실제 네트워크 없음). 받은 프레임을 기록하고, 테스트가 서버 프레임을 넣는다.
/// 프레임은 실시간 프로토콜 2.0.0 의 배열 `[join_ref, ref, topic, event, payload]` 이다.
class _FakeSocket with StreamChannelMixin<dynamic> implements WebSocketChannel {
  final _fromServer = StreamController<dynamic>();
  final List<List<Object?>> sent = [];
  late final _FakeSink _sink = _FakeSink(this);

  @override
  String? get protocol => null;

  @override
  int? get closeCode => null;

  @override
  String? get closeReason => null;

  @override
  Future<void> get ready => Future.value();

  @override
  Stream<dynamic> get stream => _fromServer.stream;

  @override
  WebSocketSink get sink => _sink;

  void serverSends(List<Object?> frame) => _fromServer.add(jsonEncode(frame));

  /// 마지막으로 받은 `phx_join` 프레임 (topic 으로). 없으면 null.
  List<Object?>? lastJoin(String topic) {
    final joins = sent.where((f) => f[2] == topic && f[3] == 'phx_join');
    return joins.isEmpty ? null : joins.last;
  }
}

class _FakeSink implements WebSocketSink {
  _FakeSink(this._socket);

  final _FakeSocket _socket;
  final _done = Completer<void>();

  @override
  void add(Object? data) =>
      _socket.sent.add((jsonDecode(data! as String) as List).cast<Object?>());

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<Object?> stream) => stream.forEach(add);

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    if (!_done.isCompleted) {
      _done.complete();
    }
    await _socket._fromServer.close();
  }

  @override
  Future<void> get done => _done.future;
}

/// 00 §8.1 구독 신호 — `SupabaseRemote.subscribeSignals` 가 실제 SDK 채널에서 가입 응답과 postgres 변경 구독 확인을
/// 따로 알리는지 (3B 검수 1회차 필수 수정 1). 실시간 전송만 가짜 소켓으로 바꾼다.
void main() {
  const topic = 'realtime:sync-signals';
  late _FakeSocket socket;
  late SupabaseClient client;
  late SupabaseRemote remote;
  var connected = 0;
  var ready = 0;
  var signals = 0;

  setUp(() {
    connected = 0;
    ready = 0;
    signals = 0;
    socket = _FakeSocket();
    client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
        autoRefreshToken: false,
      ),
      realtimeClientOptions: RealtimeClientOptions(
        transport: (url, headers) => socket,
      ),
    );
    remote = SupabaseRemote(client);
  });

  tearDown(() async {
    await client.removeAllChannels();
    await client.dispose();
  });

  /// 서버처럼 가입 요청에 답한다: 받은 postgres_changes 필터마다 서버 id 를 붙여 돌려준다.
  Future<void> replyToJoin() async {
    await pumpEventQueue();
    final join = socket.lastJoin(topic);
    expect(join, isNotNull, reason: '가입 요청을 보냈다');
    final config = ((join![4]! as Map)['config'] as Map);
    final filters = [
      for (final (i, f) in (config['postgres_changes'] as List).indexed)
        {...(f as Map), 'id': i + 1},
    ];
    socket.serverSends([
      join[0],
      join[1],
      topic,
      'phx_reply',
      {
        'status': 'ok',
        'response': {'postgres_changes': filters},
      },
    ]);
    await pumpEventQueue();
  }

  void systemMessage(Map<String, Object?> payload) =>
      socket.serverSends([null, null, topic, 'system', payload]);

  const subscribedToPostgres = {
    'message': 'Subscribed to PostgreSQL',
    'status': 'ok',
    'extension': 'postgres_changes',
    'channel': 'sync-signals',
  };

  test(
    '00 §8.1 가입 응답 때는 onConnected 만, 서버의 「Subscribed to PostgreSQL」 system 메시지 때 onReady 를 부른다',
    () async {
      final sub = remote.subscribeSignals(
        onSignal: () => signals++,
        onConnected: () => connected++,
        onReady: () => ready++,
      );
      await replyToJoin();
      expect(connected, 1, reason: '가입 응답');
      expect(ready, 0, reason: '아직 서버가 변경 구독을 확인하지 않았다');

      systemMessage(subscribedToPostgres);
      await pumpEventQueue();
      expect(ready, 1);
      expect(connected, 1);
      expect(signals, 0, reason: 'system 메시지는 변경 신호가 아니다');
      await sub.cancel();
    },
  );

  test('00 §8.1 status error 인 system 메시지는 onReady 를 부르지 않는다', () async {
    final sub = remote.subscribeSignals(
      onSignal: () => signals++,
      onConnected: () => connected++,
      onReady: () => ready++,
    );
    await replyToJoin();
    systemMessage({
      ...subscribedToPostgres,
      'status': 'error',
      'message': 'Unable to subscribe to changes',
    });
    await pumpEventQueue();
    expect(ready, 0);
    await sub.cancel();
  });

  test('00 §8.1 해제한 뒤 새로 구독한 채널(다시 보임)에서도 구독 확인을 onReady 로 알린다', () async {
    final first = remote.subscribeSignals(
      onSignal: () => signals++,
      onConnected: () => connected++,
      onReady: () => ready++,
    );
    await replyToJoin();
    systemMessage(subscribedToPostgres);
    await pumpEventQueue();
    await first.cancel();
    await pumpEventQueue();

    final second = remote.subscribeSignals(
      onSignal: () => signals++,
      onConnected: () => connected++,
      onReady: () => ready++,
    );
    await replyToJoin();
    expect(connected, 2);
    expect(ready, 1, reason: '새 채널은 아직 확인 전');
    systemMessage(subscribedToPostgres);
    await pumpEventQueue();
    expect(ready, 2);
    await second.cancel();
  });
}
