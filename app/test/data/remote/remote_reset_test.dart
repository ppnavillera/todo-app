@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/remote/supabase_remote.dart';

import '../../support/fake_http.dart';

/// 요청을 기록하고, [hang] 이면 응답하지 않고 끊기 신호(`Abortable.abortTrigger`)가 올 때만 끝나는 HTTP 클라이언트.
/// 실제 `IOClient` 도 끊기 신호에 소켓을 끊고 `RequestAbortedException` 을 낸다 (http 1.6).
class _ConnectionPool extends http.BaseClient {
  _ConnectionPool({required this.hang});

  final bool hang;
  final List<String> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add('${request.method} ${request.url.path}');
    if (hang) {
      final trigger = request is http.Abortable ? request.abortTrigger : null;
      await (trigger ?? Completer<void>().future); // 끊기 신호가 없으면 영영 끝나지 않는다
      throw http.RequestAbortedException(request.url);
    }
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode([
        {'id': 'x', 'version': 1},
      ]))),
      200,
      headers: {'content-type': 'application/json'},
      request: request,
    );
  }
}

/// 00 §8.1 연결 묶음 바꾸기 (Q74 (2)): `SupabaseRemote` 가 걸린 REST 요청을 끊고 새 REST 클라이언트로 바꾼다.
void main() {
  late FakeBackend main;
  late List<_ConnectionPool> pools;
  late SupabaseRemote remote;

  SupabaseClient newRestClient() {
    final pool = _ConnectionPool(hang: pools.isEmpty); // 처음 연결 묶음만 걸린다(끊기기 전에 열어 둔 연결)
    pools.add(pool);
    return SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: pool,
      accessToken: () async => null,
      authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
    );
  }

  setUp(() {
    main = FakeBackend();
    pools = [];
    remote = SupabaseRemote(main.client, newRestClient: newRestClient);
  });

  tearDown(() async {
    remote.close();
    await main.dispose();
  });

  Matcher isNetwork() => isA<RemoteException>().having((e) => e.isNetwork, 'isNetwork', isTrue);

  test('§8.1 Q74 REST 요청은 로그인 클라이언트가 아니라 따로 만든 REST 클라이언트(연결 묶음)로 나간다', () async {
    expect(pools, hasLength(1));
    final stuck = remote.fetchRow('tasks', 'x');
    await pumpEventQueue();
    expect(pools.single.requests, ['GET /rest/v1/tasks']);
    expect(main.requests, isEmpty);
    remote.resetConnections();
    await expectLater(stuck, throwsA(isNetwork()));
  });

  test('§8.1 Q74 resetConnections 는 걸린 요청을 끊어 일시 오류로 끝내고 새 연결 묶음을 만든다 — 그 뒤 요청은 새 연결 묶음으로만 나간다', () async {
    final stuck = remote.updateRow('tasks', 'x', expectedVersion: 1, changes: {'title': '값1'});
    await pumpEventQueue();
    expect(pools.single.requests, ['PATCH /rest/v1/tasks']);

    remote.resetConnections();
    await expectLater(stuck, throwsA(isNetwork()));
    expect(pools, hasLength(2), reason: '새 REST 클라이언트(새 HTTP 연결 묶음)');

    final row = await remote.updateRow('tasks', 'x', expectedVersion: 1, changes: {'title': '값1'});
    expect(row['id'], 'x');
    expect(pools[0].requests, ['PATCH /rest/v1/tasks'], reason: '옛 연결 묶음은 다시 쓰지 않는다');
    expect(pools[1].requests, ['PATCH /rest/v1/tasks']);
    expect(main.requests, isEmpty);
  });

  test('§8.1 Q74 RPC·변경분 읽기도 같은 끊기 신호를 받는다', () async {
    final rpc = remote.rpc('trash_tasks', {'p_task_ids': ['x']});
    final fetch = remote.fetchChanges('tasks', limit: 10);
    await pumpEventQueue();
    remote.resetConnections();
    await expectLater(rpc, throwsA(isNetwork()));
    await expectLater(fetch, throwsA(isNetwork()));
  });

  test('§8.1 Q74 close 뒤의 요청은 서버에 보내지 않고 일시 오류로 끝난다', () async {
    remote.close();
    await expectLater(remote.fetchRow('tasks', 'x'), throwsA(isNetwork()));
    expect(pools.single.requests, isEmpty);
    expect(main.requests, isEmpty);
  });

  test('§8.1 Q74 (대조) 새 REST 클라이언트를 만드는 함수가 없으면 REST 는 로그인 클라이언트로 나가고 끊기만 한다', () async {
    final plain = SupabaseRemote(main.client);
    await plain.fetchChanges('tasks', limit: 10);
    expect(main.requests, hasLength(1));
    plain.resetConnections();
    await plain.fetchChanges('tasks', limit: 10);
    expect(main.requests, hasLength(2));
  });
}
