import 'package:todo_app/data/remote/remote.dart';

/// 서버가 돌려주는 `tasks` 행 모양 (00 §2.1·§2.3). 테스트용 기본값.
JsonRow serverTask({
  required String id,
  required String changedAt,
  int version = 1,
  String listId = 'list-inbox',
  String title = '제목',
  String? deletedAt,
  String userId = 'user-a',
  double sortOrder = 0,
  String createdAt = '2026-11-10T09:00:00.000000+00:00',
}) =>
    {
      'id': id,
      'user_id': userId,
      'created_at': createdAt,
      'updated_at': createdAt,
      'changed_at': changedAt,
      'version': version,
      'list_id': listId,
      'parent_id': null,
      'repeat_origin_id': null,
      'title': title,
      'content': '',
      'kind': 'text',
      'tags': <Object?>[],
      'priority': 0,
      'progress': 0,
      'start_local': null,
      'due_local': null,
      'time_zone': null,
      'is_all_day': false,
      'is_floating': false,
      'repeat_rule': null,
      'repeat_basis': null,
      'repeat_first_date': null,
      'ex_dates': <Object?>[],
      'reminders': <Object?>[],
      'next_occurrence_at': null,
      'status': 'open',
      'completed_at': null,
      'deleted_at': deletedAt,
      'is_collapsed': false,
      'pinned_at': null,
      'sort_order': sortOrder,
    };

/// 서버가 돌려주는 `lists` 행 모양 (00 §2.2).
JsonRow serverList({
  required String id,
  required String changedAt,
  int version = 1,
  String name = '받은편지함',
  bool isInbox = true,
  String userId = 'user-a',
  String createdAt = '2026-11-10T08:00:00.000000+00:00',
}) =>
    {
      'id': id,
      'user_id': userId,
      'created_at': createdAt,
      'updated_at': createdAt,
      'changed_at': changedAt,
      'version': version,
      'name': name,
      'color': null,
      'group_id': null,
      'is_closed': false,
      'is_inbox': isInbox,
      'view_mode': 'list',
      'smart_list_mode': 1,
      'group_by': 'none',
      'sort_by': 'custom',
      'sort_dir': 'asc',
      'sort_order': 0.0,
    };

/// 서버가 돌려주는 `deletions` 행 모양 (00 §2.2).
JsonRow serverDeletion({
  required String id,
  required String changedAt,
  required String tableName,
  required String rowId,
  String userId = 'user-a',
}) =>
    {
      'id': id,
      'user_id': userId,
      'created_at': changedAt,
      'updated_at': changedAt,
      'changed_at': changedAt,
      'version': 1,
      'table_name': tableName,
      'row_id': rowId,
      'deleted_at': changedAt,
    };

/// 새 테이블 11개(+`lists`·`tasks`)의 서버 행 (00 §2.2). 키는 `id` 이고 `plan_limits` 만 `plan` 이다.
/// 테이블마다 널 불가·기본값 없는 열만 채우고 [extra] 로 덮어쓴다.
JsonRow tableRow(
  String table,
  String key, {
  required String changedAt,
  int version = 1,
  String userId = 'user-a',
  Map<String, Object?> extra = const {},
}) {
  if (table == 'tasks') {
    return {...serverTask(id: key, changedAt: changedAt, version: version, userId: userId), ...extra};
  }
  const created = '2026-11-10T08:00:00.000000+00:00';
  final common = <String, Object?>{
    'created_at': created,
    'updated_at': created,
    'changed_at': changedAt,
    'version': version,
  };
  final specific = switch (table) {
    'checklist_items' => {'task_id': 't1', 'title': '항목', 'is_checked': false, 'sort_order': 0.0, 'is_all_day': false, 'start_local': null, 'time_zone': null, 'completed_at': null, 'deleted_at': null},
    'attachments' => {'task_id': 't1', 'file_name': 'a.png', 'mime_type': null, 'size': null, 'description': null, 'storage_path': null, 'deleted_at': null},
    'focus_records' => {'task_id': null, 'type': 'pomodoro', 'start_at': '2026-11-10T01:00:00.000000+00:00', 'end_at': '2026-11-10T01:25:00.000000+00:00', 'paused_ms': 0, 'adjust_ms': null, 'note': '', 'pomo_state': null, 'state': 0, 'duration_ms': 1500000, 'deleted_at': null},
    'focus_segments' => {'record_id': 'r1', 'start_at': '2026-11-10T01:00:00.000000+00:00', 'end_at': '2026-11-10T01:10:00.000000+00:00', 'task_id': null},
    'sort_orders' => {'view_key': 'inbox', 'task_id': 't1', 'sort_order': 0.0},
    'pins' => {'position': 0, 'type': 'list', 'ref_id': 'l1'},
    'tags' => {'name': 'tag-$key', 'color': null, 'sort_order': 0.0},
    'list_groups' => {'name': '그룹', 'sort_order': 0.0},
    'user_settings' => {'data': <String, Object?>{}},
    'entitlements' => {'plan': 'free', 'pro_expires_at': null, 'month_grid_trial_ends_at': null},
    'plan_limits' => {'max_lists': 9, 'max_tasks_per_list': 99, 'max_checklist_items': 19, 'max_uploads_per_day': 1, 'max_reminders': 2, 'max_attachments': 20, 'max_subtask_depth': 5, 'max_attachment_bytes': null, 'allowed_attachment_mime': null},
    'lists' => {'name': '목록', 'color': null, 'group_id': null, 'is_closed': false, 'is_inbox': false, 'view_mode': 'list', 'smart_list_mode': 1, 'group_by': 'none', 'sort_by': 'custom', 'sort_dir': 'asc', 'sort_order': 0.0},
    _ => throw ArgumentError.value(table),
  };
  final keyed = table == 'plan_limits' ? {'plan': key} : {'id': key, 'user_id': userId};
  return {...keyed, ...common, ...specific, ...extra};
}
