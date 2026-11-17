/// 로컬 DB·원격이 함께 쓰는 테이블별 키 대응 (00 §2.2, §8.2, Q59). 순수 Dart.
library;

import '../remote/remote.dart';

/// 당겨오는 테이블 14개 (00 §8.2-1, 테이블마다 커서가 따로). `deletions` 는 묘비라 로컬 테이블이 아니다.
/// `profiles` 는 당겨오지 않는다 (로컬에 두지 않음, Q59).
const List<String> pulledTables = [
  'lists',
  'tasks',
  'checklist_items',
  'attachments',
  'focus_records',
  'focus_segments',
  'sort_orders',
  'pins',
  'tags',
  'list_groups',
  'user_settings',
  'entitlements',
  'plan_limits',
  'deletions',
];

/// 로컬 DB 에 행을 두는 테이블 (= 당겨오는 테이블 − `deletions`).
final List<String> localTables = [for (final t in pulledTables) if (t != 'deletions') t];

/// 실시간 신호를 구독하는 테이블 = 서버 publication 에 있는 것 중 당겨오는 것 (13개, `plan_limits` 제외, Q59).
/// 마이그레이션 `20261109120003_rls_storage_realtime.sql` 의 publication 목록과 같다.
const List<String> signalTables = [
  'lists',
  'tasks',
  'checklist_items',
  'attachments',
  'focus_records',
  'focus_segments',
  'sort_orders',
  'pins',
  'tags',
  'list_groups',
  'user_settings',
  'entitlements',
  'deletions',
];

/// 기본 키 열 이름. `plan_limits` 만 `plan` 이고 나머지는 `id` (Q22, Q59).
String keyColumnOf(String table) => table == 'plan_limits' ? 'plan' : 'id';

/// 행의 기본 키 값.
String keyOf(String table, JsonRow row) => row[keyColumnOf(table)]! as String;

/// 서버에 유일 제약이 있는 자연 키 값 (00 §2.2). 자연 키가 없는 테이블은 null.
/// - `sort_orders`: (`view_key`, `task_id`) · `tags`: 이름을 소문자로 바꾼 값 · `user_settings`·`entitlements`: 사용자당 한 행.
String? naturalKeyOf(String table, JsonRow row) => switch (table) {
      'sort_orders' => '${row['view_key']}\u0000${row['task_id']}',
      'tags' => (row['name'] as String?)?.toLowerCase(),
      'user_settings' || 'entitlements' => 'one',
      _ => null,
    };
