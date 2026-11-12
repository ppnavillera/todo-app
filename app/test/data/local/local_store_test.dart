@TestOn('vm')
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/local/open_database.dart';

import '../../support/rows.dart';

/// 00 §2.1~§2.3 로컬 열 이름이 서버 열 이름과 같은지 볼 때 쓰는 기준 (공통 열 6개 + lists/tasks 열).
const _commonColumns = ['id', 'user_id', 'created_at', 'updated_at', 'changed_at', 'version'];
const _listColumns = [
  'name', 'color', 'group_id', 'is_closed', 'is_inbox', 'view_mode', 'smart_list_mode', 'group_by', 'sort_by', //
  'sort_dir', 'sort_order',
];
const _taskColumns = [
  'list_id', 'parent_id', 'repeat_origin_id', 'title', 'content', 'kind', 'tags', 'priority', 'progress', //
  'start_local', 'due_local', 'time_zone', 'is_all_day', 'is_floating', 'repeat_rule', 'repeat_basis',
  'repeat_first_date', 'ex_dates', 'reminders', 'next_occurrence_at', 'status', 'completed_at', 'deleted_at',
  'is_collapsed', 'pinned_at', 'sort_order',
];

Future<Set<String>> _columnsOf(AppDatabase db, String table) async {
  final rows = await db.customSelect('PRAGMA table_info($table)').get();
  return {for (final r in rows) r.read<String>('name')};
}

void main() {
  setUp(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('00 §2.1~§2.3 로컬 lists·tasks 열 이름이 서버 열 이름과 같다 (공통 열 6개 포함)', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    expect(await _columnsOf(db, 'lists'), {..._commonColumns, ..._listColumns});
    expect(await _columnsOf(db, 'tasks'), {..._commonColumns, ..._taskColumns});
  });

  test('00 §8.1 쓰기 대기열과 §8.2 커서 테이블이 있다', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    expect(await _columnsOf(db, 'write_queue'), {'seq', 'kind', 'row_ids', 'payload', 'status', 'error_code', 'attempts'});
    expect(await _columnsOf(db, 'sync_cursors'), {'sync_table', 'value'});
  });

  test('00 §2.3 서버 행을 넣고 읽으면 값이 그대로다 (시각 문자열은 마이크로초까지, 배열·불리언 포함)', () async {
    final store = DriftLocalStore(AppDatabase(NativeDatabase.memory()));
    addTearDown(store.close);

    final row = serverTask(id: 't1', changedAt: '2026-11-10T09:00:00.123401+00:00', title: '한글 제목')
      ..['tags'] = ['가', '나']
      ..['ex_dates'] = ['2026-11-11']
      ..['start_local'] = '2026-11-10T09:00:00'
      ..['is_all_day'] = true
      ..['sort_order'] = 2.5;
    await store.putRow('tasks', row);

    final read = await store.getRow('tasks', 't1');
    expect(read, row);
    expect(read!['changed_at'], '2026-11-10T09:00:00.123401+00:00');
    expect(read['start_local'], '2026-11-10T09:00:00', reason: '시간대 변환 없이 문자열 그대로');
  });

  test('00 §2.2 lists 행을 넣고 읽고, 받은편지함 행을 찾는다', () async {
    final store = DriftLocalStore(AppDatabase(NativeDatabase.memory()));
    addTearDown(store.close);

    expect(await store.inboxList(), isNull);
    await store.putRow('lists', serverList(id: 'l1', changedAt: '2026-11-10T08:00:00.000000+00:00'));
    await store.putRow('lists', serverList(id: 'l2', changedAt: '2026-11-10T08:00:01.000000+00:00', name: '다른 목록', isInbox: false));

    final inbox = await store.inboxList();
    expect(inbox!.id, 'l1');
    expect(inbox.name, '받은편지함');
    expect(await store.allRows('lists'), hasLength(2));
  });

  test('00 §8.1 쓰기 대기열: 넣은 순서대로 읽고, 실패 표시·보낸 횟수·지우기가 된다', () async {
    final store = DriftLocalStore(AppDatabase(NativeDatabase.memory()));
    addTearDown(store.close);

    final a = await store.enqueue(kind: queueInsertTask, rowIds: ['t1'], payload: {'id': 't1', 'title': '가'});
    final b = await store.enqueue(kind: queueTrashTasks, rowIds: ['t1'], payload: {'ids': ['t1']});
    expect(b, greaterThan(a));

    var entries = await store.queueEntries();
    expect(entries.map((e) => e.kind), [queueInsertTask, queueTrashTasks]);
    expect(entries.first.payload, {'id': 't1', 'title': '가'});
    expect(entries.every((e) => e.isPending && e.attempts == 0), isTrue);
    expect(await store.pendingRowIds(), {'t1'});

    await store.bumpQueueAttempts(a);
    await store.markQueueEntryFailed(a, 'VALIDATION');
    entries = await store.queueEntries();
    expect(entries.first.status, queueFailed);
    expect(entries.first.errorCode, 'VALIDATION');
    expect(entries.first.attempts, 1);
    expect(await store.pendingRowIds(), {'t1'}, reason: '뒤 항목이 아직 보류');

    await store.removeQueueEntry(b);
    expect(await store.pendingRowIds(), isEmpty, reason: 'failed 는 보류가 아니다');
    expect(await store.watchSyncError().first, 'VALIDATION');
  });

  test('00 §8.2-1 커서는 테이블 이름별로 저장되고 바뀐다', () async {
    final store = DriftLocalStore(AppDatabase(NativeDatabase.memory()));
    addTearDown(store.close);

    expect(await store.cursor('tasks'), isNull);
    await store.setCursor('tasks', '2026-11-10T09:00:00.123401+00:00');
    await store.setCursor('lists', '2026-11-10T08:00:00.000000+00:00');
    expect(await store.cursor('tasks'), '2026-11-10T09:00:00.123401+00:00');
    await store.setCursor('tasks', '2026-11-10T10:00:00.000000+00:00');
    expect(await store.cursor('tasks'), '2026-11-10T10:00:00.000000+00:00');
    expect(await store.cursor('lists'), '2026-11-10T08:00:00.000000+00:00');
  });

  test('00 §3 · §11.6 · Q32 사용자 ID 가 다른 로컬 DB 는 이름이 다르다', () {
    expect(localDatabaseName('user-a'), isNot(localDatabaseName('user-b')));
    expect(localDatabaseName('user-a'), contains('user-a'));
  });

  test('00 §3 · §11.6 · Q32 사용자 ID 가 다른 두 DB 는 서로의 행을 보지 못한다', () async {
    final dbA = DriftLocalStore(AppDatabase(NativeDatabase.memory()));
    final dbB = DriftLocalStore(AppDatabase(NativeDatabase.memory()));
    addTearDown(dbA.close);
    addTearDown(dbB.close);

    await dbA.putRow('tasks', serverTask(id: 'only-a', changedAt: '2026-11-10T09:00:00.000000+00:00'));
    expect(await dbA.getRow('tasks', 'only-a'), isNotNull);
    expect(await dbB.getRow('tasks', 'only-a'), isNull);
    expect(await dbB.allRows('tasks'), isEmpty);
  });

  test('00 §8.1, B-flutter §4.3 재시작해도 데이터·대기열·커서가 남는다 (같은 파일을 다시 연다)', () async {
    final dir = await Directory.systemTemp.createTemp('local_store_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/todo_user-a.sqlite');

    var store = DriftLocalStore(AppDatabase(NativeDatabase(file)));
    await store.putRow('tasks', serverTask(id: 't1', changedAt: '2026-11-10T09:00:00.000000+00:00', title: '남아야 함'));
    await store.enqueue(kind: queueInsertTask, rowIds: ['t1'], payload: {'id': 't1'});
    await store.setCursor('tasks', '2026-11-10T09:00:00.000000+00:00');
    await store.close();

    store = DriftLocalStore(AppDatabase(NativeDatabase(file)));
    addTearDown(store.close);
    expect((await store.getRow('tasks', 't1'))!['title'], '남아야 함');
    expect(await store.queueEntries(), hasLength(1));
    expect(await store.cursor('tasks'), '2026-11-10T09:00:00.000000+00:00');
  });

  test('00 §8.4 watchTasks 는 sort_order 오름차순, 같으면 created_at 오름차순으로 돌려준다', () async {
    final store = DriftLocalStore(AppDatabase(NativeDatabase.memory()));
    addTearDown(store.close);

    await store.putRow('tasks', serverTask(id: 'c', changedAt: 'x', createdAt: '2026-11-10T09:00:03.000000+00:00', title: '셋째'));
    await store.putRow('tasks', serverTask(id: 'a', changedAt: 'x', createdAt: '2026-11-10T09:00:01.000000+00:00', title: '첫째'));
    await store.putRow('tasks', serverTask(id: 'b', changedAt: 'x', createdAt: '2026-11-10T09:00:02.000000+00:00', title: '둘째', sortOrder: -1));
    await store.putRow('tasks', serverTask(id: 'z', changedAt: 'x', listId: 'other', title: '다른 목록'));

    final tasks = await store.watchTasks('list-inbox').first;
    expect(tasks.map((t) => t.title), ['둘째', '첫째', '셋째']);
  });
}
