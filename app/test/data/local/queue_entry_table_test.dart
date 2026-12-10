import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';

QueueEntry _entry(String kind, Map<String, Object?> payload) =>
    QueueEntry(seq: 1, kind: kind, rowIds: const ['x'], payload: payload, status: queueFailed, errorCode: 'LIMIT_EXCEEDED', attempts: 1);

void main() {
  group('§7.1 4A-2 K6 실패한 대기열 항목이 쓰려던 테이블 (화면 문구가 대상을 가린다)', () {
    test('§7.1 할 일 넣기·휴지통은 tasks', () {
      expect(_entry(queueInsertTask, const {}).rejectedTable, 'tasks');
      expect(_entry(queueTrashTasks, const {}).rejectedTable, 'tasks');
    });

    test('§7.1 행 넣기·수정·지우기·여러 행 upsert 는 내용의 table', () {
      for (final kind in [queueInsertRow, queueUpdateRow, queueDeleteRow, queueUpsertRows]) {
        expect(_entry(kind, const {'table': 'lists'}).rejectedTable, 'lists', reason: kind);
      }
    });

    test('§7.1 RPC 는 대상 행의 테이블, 대상이 없으면 null', () {
      expect(_entry(queueRpc, const {'target': {'table': 'tasks', 'id': 't1'}}).rejectedTable, 'tasks');
      expect(_entry(queueRpc, const {}).rejectedTable, isNull);
    });
  });
}
