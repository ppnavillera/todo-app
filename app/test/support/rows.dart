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
