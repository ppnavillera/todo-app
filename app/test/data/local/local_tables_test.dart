@TestOn('vm')
library;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/table_keys.dart';

/// 00 §2.1 공통 열 6개 (모두 널 불가).
const List<String> _common = ['id', 'user_id', 'created_at', 'updated_at', 'changed_at', 'version'];

/// 00 §2.2 의 테이블별 열(공통 열 제외). 접미사 `?` 는 널 허용. 서버 마이그레이션 `…0001_tables.sql` 과 대조해 옮겼다.
const Map<String, List<String>> _extraColumns = {
  'checklist_items': ['task_id', 'title', 'is_checked', 'sort_order', 'is_all_day', 'start_local?', 'time_zone?', 'completed_at?', 'deleted_at?'],
  'attachments': ['task_id', 'file_name', 'mime_type?', 'size?', 'description?', 'storage_path?', 'deleted_at?'],
  'focus_records': ['task_id?', 'type', 'start_at', 'end_at', 'paused_ms', 'adjust_ms?', 'note', 'pomo_state?', 'state', 'duration_ms?', 'deleted_at?'],
  'focus_segments': ['record_id', 'start_at', 'end_at', 'task_id?'],
  'sort_orders': ['view_key', 'task_id', 'sort_order'],
  'pins': ['position', 'type', 'ref_id'],
  'tags': ['name', 'color?', 'sort_order'],
  'list_groups': ['name', 'sort_order'],
  'user_settings': ['data'],
  'entitlements': ['plan', 'pro_expires_at?', 'month_grid_trial_ends_at?'],
};

/// `plan_limits` 는 `id`·`user_id` 가 없고 키가 `plan` 이다 (Q22).
const List<String> _planLimitsColumns = [
  'plan', 'created_at', 'updated_at', 'changed_at', 'version', 'max_lists', 'max_tasks_per_list', 'max_checklist_items',
  'max_uploads_per_day', 'max_reminders', 'max_attachments', 'max_subtask_depth', 'max_attachment_bytes?', 'allowed_attachment_mime?',
];

void main() {
  late AppDatabase db;
  late DriftLocalStore store;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    store = DriftLocalStore(db);
  });
  tearDown(() => db.close());

  Future<Map<String, bool>> columns(String table) async {
    final rows = await db.customSelect('PRAGMA table_info($table)').get();
    return {for (final r in rows) r.read<String>('name'): r.read<int>('notnull') == 0};
  }

  group('00 §2.2 로컬 테이블 11개의 열 이름과 널 허용 (ITEM-100, A12)', () {
    for (final entry in _extraColumns.entries) {
      test('00 §2.2 ${entry.key}: 공통 열 6개 + 테이블별 열이 서버와 같은 이름·널 허용이다', () async {
        final expected = <String, bool>{
          for (final c in _common) c: false,
          for (final c in entry.value) c.replaceAll('?', ''): c.endsWith('?'),
        };
        expect(await columns(entry.key), expected);
      });
    }

    test('00 §2.2 Q22 plan_limits: id·user_id 가 없고 키가 plan 이다', () async {
      final expected = {for (final c in _planLimitsColumns) c.replaceAll('?', ''): c.endsWith('?')};
      expect(await columns('plan_limits'), expected);
      final info = await db.customSelect('PRAGMA table_info(plan_limits)').get();
      final pk = [for (final r in info) if (r.read<int>('pk') > 0) r.read<String>('name')];
      expect(pk, ['plan']);
    });

    test('00 §2.2 Q59 profiles 는 로컬 테이블이 아니다 (13개 테이블만 있다)', () async {
      final rows = await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'").get();
      final names = {for (final r in rows) r.read<String>('name')};
      expect(names.contains('profiles'), isFalse);
      // device_values 는 기기 전용 표다 (B-flutter §9.1, 5C 계약 D-카): 당겨오는 테이블이 아니다.
      expect(names, {...localTables, 'write_queue', 'sync_cursors', 'device_values'});
      expect(localTables.length, 13);
    });
  });

  group('00 §2.2 Q59 자연 키 유일 인덱스 (A12)', () {
    Future<void> insertSort(String id, String viewKey, String taskId) => db.customStatement(
        "INSERT INTO sort_orders (id, user_id, created_at, updated_at, changed_at, view_key, task_id) VALUES (?, 'u', 't', 't', 't', ?, ?)",
        [id, viewKey, taskId]);

    test('00 §2.2 sort_orders: 같은 (view_key, task_id) 는 id 가 달라도 한 행이다', () async {
      await insertSort('a', 'v', 't1');
      await insertSort('b', 'v', 't2');
      await insertSort('c', 'w', 't1');
      await expectLater(insertSort('d', 'v', 't1'), throwsA(anything));
    });

    test('00 §2.2 tags: 이름을 소문자로 바꾼 값이 같으면 한 행이다', () async {
      Future<void> insertTag(String id, String name) => db.customStatement(
          "INSERT INTO tags (id, user_id, created_at, updated_at, changed_at, name) VALUES (?, 'u', 't', 't', 't', ?)", [id, name]);
      await insertTag('a', 'Work');
      await expectLater(insertTag('b', 'work'), throwsA(anything));
      await insertTag('c', '집');
    });

    test('00 §2.2 user_settings·entitlements: 사용자당 한 행이다', () async {
      Future<void> insertSettings(String id) => db.customStatement(
          "INSERT INTO user_settings (id, user_id, created_at, updated_at, changed_at) VALUES (?, 'u', 't', 't', 't')", [id]);
      await insertSettings('a');
      await expectLater(insertSettings('b'), throwsA(anything));
      Future<void> insertEnt(String id) => db.customStatement(
          "INSERT INTO entitlements (id, user_id, created_at, updated_at, changed_at) VALUES (?, 'u', 't', 't', 't')", [id]);
      await insertEnt('a');
      await expectLater(insertEnt('b'), throwsA(anything));
    });

    test('Q59 putRow 는 자연 키가 겹치는 다른 행을 조용히 지우지 않고 오류를 낸다 (지우는 것은 서버 행으로 바꿀 때 엔진만)', () async {
      final base = {'user_id': 'u', 'created_at': 't', 'updated_at': 't', 'changed_at': 't', 'version': 1, 'name': 'Work', 'color': null, 'sort_order': 0.0};
      await store.putRow('tags', {...base, 'id': 'a'});
      await expectLater(store.putRow('tags', {...base, 'id': 'b', 'name': 'WORK'}), throwsA(anything));
      expect((await store.getRow('tags', 'a'))!['name'], 'Work', reason: '기존 행이 남아 있다');
      await store.putRow('tags', {...base, 'id': 'a', 'name': 'Home', 'version': 2}); // 같은 id 는 바뀐다
      expect((await store.getRow('tags', 'a'))!['version'], 2);
    });

    test('Q59 findByNaturalKey: 자연 키가 같은 행을 ID 가 달라도 찾고, 자연 키 없는 테이블은 null', () async {
      final tag = {'user_id': 'u', 'created_at': 't', 'updated_at': 't', 'changed_at': 't', 'version': 1, 'name': 'Work', 'color': null, 'sort_order': 0.0};
      await store.putRow('tags', {...tag, 'id': 'a'});
      expect((await store.findByNaturalKey('tags', {...tag, 'id': 'zzz', 'name': 'wORK'}))!['id'], 'a');
      expect(await store.findByNaturalKey('tags', {...tag, 'id': 'zzz', 'name': 'other'}), isNull);
      expect(await store.findByNaturalKey('lists', {'id': 'x'}), isNull);
    });
  });

  group('00 §2.2 §8.2 새 테이블 행 넣기·읽기·지우기 (ITEM-100)', () {
    final samples = <String, Map<String, Object?>>{
      'checklist_items': {'task_id': 't1', 'title': '항목', 'is_checked': true, 'sort_order': 1.5, 'is_all_day': false},
      'attachments': {'task_id': 't1', 'file_name': '사진.png', 'mime_type': 'image/png', 'size': 1234, 'storage_path': 'u/t1/a'},
      'focus_records': {'task_id': 't1', 'type': 'pomodoro', 'start_at': '2026-11-17T01:00:00.000000Z', 'end_at': '2026-11-17T01:25:00.000000Z', 'paused_ms': 0, 'state': 0, 'duration_ms': 1500000},
      'focus_segments': {'record_id': 'r1', 'start_at': '2026-11-17T01:00:00.000000Z', 'end_at': '2026-11-17T01:10:00.000000Z'},
      'sort_orders': {'view_key': 'inbox', 'task_id': 't1', 'sort_order': 2.0},
      'pins': {'position': 1, 'type': 'list', 'ref_id': 'l1'},
      'tags': {'name': '집', 'color': null, 'sort_order': 0.0},
      'list_groups': {'name': '그룹', 'sort_order': 3.0},
      'user_settings': {'data': {'smartListVisibility': 'auto'}},
      'entitlements': {'plan': 'pro', 'pro_expires_at': null, 'month_grid_trial_ends_at': null},
    };
    for (final entry in samples.entries) {
      test('00 §2.2 ${entry.key}: 넣고 읽으면 같은 값이고 지우면 사라진다', () async {
        final row = {
          'id': 'row-1',
          'user_id': 'u',
          'created_at': '2026-11-17T01:00:00.123456Z',
          'updated_at': '2026-11-17T01:00:00.123456Z',
          'changed_at': '2026-11-17T01:00:00.123456Z',
          'version': 3,
          ...entry.value,
        };
        await store.putRow(entry.key, row);
        final read = (await store.getRow(entry.key, 'row-1'))!;
        for (final item in row.entries) {
          expect(read[item.key], item.value, reason: '${entry.key}.${item.key}');
        }
        expect((await store.allRows(entry.key)).length, 1);
        await store.deleteRow(entry.key, 'row-1');
        expect(await store.getRow(entry.key, 'row-1'), isNull);
      });
    }

    test('00 §2.2 Q22 plan_limits: 키 plan 으로 넣고 읽고 지우며 배열 열은 목록으로 돌아온다', () async {
      final row = {
        'plan': 'free',
        'created_at': 't',
        'updated_at': 't',
        'changed_at': '2026-11-17T01:00:00.000001Z',
        'version': 1,
        'max_lists': 9,
        'max_tasks_per_list': 99,
        'max_checklist_items': 19,
        'max_uploads_per_day': 1,
        'max_reminders': 2,
        'max_attachments': 20,
        'max_subtask_depth': 5,
        'max_attachment_bytes': null,
        'allowed_attachment_mime': ['image/png'],
      };
      await store.putRow('plan_limits', row);
      expect(await store.getRow('plan_limits', 'free'), row);
      await store.putRow('plan_limits', {...row, 'version': 2, 'max_lists': 10});
      expect((await store.getRow('plan_limits', 'free'))!['max_lists'], 10);
      expect((await store.allRows('plan_limits')).length, 1);
      await store.deleteRow('plan_limits', 'free');
      expect(await store.getRow('plan_limits', 'free'), isNull);
    });

    test('00 §2.2 §8.2 키 대응: plan_limits 만 plan 이고 나머지는 id, 당겨오는 테이블은 14개이며 구독은 13개', () {
      expect(keyColumnOf('plan_limits'), 'plan');
      for (final t in localTables.where((t) => t != 'plan_limits')) {
        expect(keyColumnOf(t), 'id', reason: t);
      }
      expect(pulledTables.length, 14);
      expect(pulledTables.last, 'deletions');
      expect(signalTables.length, 13);
      expect(signalTables.contains('plan_limits'), isFalse);
      expect(signalTables.toSet(), pulledTables.where((t) => t != 'plan_limits').toSet());
    });
  });
}
