@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_http.dart';

void main() {
  test('00 §8.3 삭제 기록 확인(hasDeletion)은 table_name·row_id 로 1행만 읽는다', () async {
    var rows = <Map<String, Object?>>[];
    final backend = FakeBackend((_) => FakeResponse.json(200, rows));
    addTearDown(backend.dispose);
    expect(await backend.remote.hasDeletion('tasks', 't1'), isFalse);
    expect(backend.last.path, '/rest/v1/deletions');
    expect(backend.last.query['table_name'], 'eq.tasks');
    expect(backend.last.query['row_id'], 'eq.t1');
    expect(backend.last.query['limit'], '1');
    rows = [
      {'id': 'd1'},
    ];
    expect(await backend.remote.hasDeletion('tasks', 't1'), isTrue);
  });
}
