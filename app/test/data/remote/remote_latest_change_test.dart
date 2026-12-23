@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_http.dart';

void main() {
  test('00 §8.2-3 가장 최근 changed_at 읽기는 changed_at 내림차순 1행만 요청한다', () async {
    final backend = FakeBackend(
      (_) => FakeResponse.json(200, [
        {'changed_at': '2026-11-10T09:00:00.123401+00:00'},
      ]),
    );
    addTearDown(backend.dispose);

    final latest = await backend.remote.fetchLatestChangedAt('deletions');

    expect(latest, '2026-11-10T09:00:00.123401+00:00');
    expect(backend.requests, hasLength(1));
    expect(backend.last.method, 'GET');
    expect(backend.last.path, '/rest/v1/deletions');
    expect(backend.last.query, {
      'select': 'changed_at',
      'order': 'changed_at.desc.nullslast',
      'limit': '1',
    });
  });

  test('00 §8.2-3 행이 없으면 가장 최근 changed_at 은 null 이다', () async {
    final backend = FakeBackend();
    addTearDown(backend.dispose);

    expect(await backend.remote.fetchLatestChangedAt('deletions'), isNull);
  });
}
