import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:todo_app/data/remote/supabase_remote.dart';

/// 가짜 HTTP 가 받은 요청 하나 (메서드·경로·쿼리·헤더·본문).
class RecordedRequest {
  RecordedRequest(this.method, this.uri, this.headers, this.body);

  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final String body;

  String get path => uri.path;
  Map<String, String> get query => uri.queryParameters;

  Object? get json => body.isEmpty ? null : jsonDecode(body);

  /// 본문(객체 또는 객체 목록)에 나온 키 전부.
  Set<String> get bodyKeys {
    final decoded = json;
    if (decoded is Map) {
      return decoded.keys.cast<String>().toSet();
    }
    if (decoded is List) {
      return {for (final item in decoded) ...(item as Map).keys.cast<String>()};
    }
    return {};
  }

  String get prefer => headers['prefer'] ?? '';

  @override
  String toString() => '$method $uri';
}

/// 가짜 응답.
class FakeResponse {
  const FakeResponse(this.status, [this.body = '[]']);

  FakeResponse.json(int status, Object? value) : this(status, jsonEncode(value));

  final int status;
  final String body;
}

/// 실제 네트워크 없이 요청을 기록하고 정해 둔 응답을 돌려주는 HTTP 클라이언트 (SupabaseClient 의 `httpClient`).
class FakeHttpClient extends http.BaseClient {
  FakeHttpClient([FakeResponse Function(RecordedRequest request)? handler])
      : handler = handler ?? ((_) => const FakeResponse(200));

  FakeResponse Function(RecordedRequest request) handler;
  final List<RecordedRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = request is http.Request ? request.body : '';
    final recorded = RecordedRequest(
      request.method,
      request.url,
      {for (final e in request.headers.entries) e.key.toLowerCase(): e.value},
      body,
    );
    requests.add(recorded);
    final response = handler(recorded);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.status,
      headers: {'content-type': 'application/json'},
      request: request,
    );
  }
}

/// 가짜 HTTP 를 꽂은 Supabase 클라이언트와 원격.
class FakeBackend {
  FakeBackend([FakeResponse Function(RecordedRequest request)? handler]) : http = FakeHttpClient(handler) {
    client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: http,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit), // PKCE 는 저장소가 필요하다
    );
    remote = SupabaseRemote(client);
  }

  final FakeHttpClient http;
  late final SupabaseClient client;
  late final SupabaseRemote remote;

  List<RecordedRequest> get requests => http.requests;

  RecordedRequest get last => http.requests.last;

  Future<void> dispose() => client.dispose();
}
