import 'package:todo_app/data/local/local_store.dart';

import 'rows.dart';
import 'sync_harness.dart';

/// 상세 쓰기 엔진 테스트용 준비 (4B-1 단계 4·5): 받은편지함 + 한도 행(무료·Pro) + 요금제 행 + 서버 R9·R10 흉내.
/// 한도 기본값은 서버 값과 같다 (체크리스트 항목 무료 19·Pro 199, 목록당 할 일 무료 99·Pro 999).
Future<SyncHarness> detailEngineHarness({
  bool pro = false,
  int freeItems = 19,
  int proItems = 199,
  int freeTasks = 99,
  int proTasks = 999,
  bool seedInbox = true,
  LocalStore? store,
}) async {
  final h = SyncHarness.create(store: store);
  if (seedInbox) {
    await h.seedInbox();
  }
  h.remote.installChecklistRpcs(checklistLimit: freeItems, isPro: pro);
  h.remote.installSetTaskStatus();
  h.remote.tables['plan_limits']!
    ..add(
      tableRow(
        'plan_limits',
        'free',
        changedAt: '2026-11-10T08:00:05.000000+00:00',
        extra: {
          'max_checklist_items': freeItems,
          'max_tasks_per_list': freeTasks,
        },
      ),
    )
    ..add(
      tableRow(
        'plan_limits',
        'pro',
        changedAt: '2026-11-10T08:00:06.000000+00:00',
        extra: {
          'max_checklist_items': proItems,
          'max_tasks_per_list': proTasks,
        },
      ),
    );
  h.remote.tables['entitlements']!.add(
    tableRow(
      'entitlements',
      'e1',
      changedAt: '2026-11-10T08:00:07.000000+00:00',
      extra: {'plan': pro ? 'pro' : 'free'},
    ),
  );
  return h;
}

/// 서버에 할 일을 하나 더하고 당겨온다.
Future<void> addServerTask(
  SyncHarness h,
  String id, {
  String title = '제목',
  String content = '',
  String kind = 'text',
  String listId = SyncHarness.inboxId,
  String? parentId,
  String status = 'open',
  Map<String, Object?> extra = const {},
}) async {
  h.remote.addTask({
    ...serverTask(
      id: id,
      changedAt: '2026-11-10T09:00:01.000000+00:00',
      title: title,
      listId: listId,
    ),
    'content': content,
    'kind': kind,
    'parent_id': parentId,
    'status': status,
    ...extra,
  });
  await h.engine.pull();
  await h.engine.idle();
}

/// 서버에 체크리스트 항목을 넣고 당겨온다.
Future<void> addServerItem(
  SyncHarness h,
  String id,
  String taskId, {
  String title = '항목',
  bool checked = false,
  double order = 1,
}) async {
  h.remote.tables['checklist_items']!.add(
    tableRow(
      'checklist_items',
      id,
      changedAt: '2026-11-10T09:00:02.000000+00:00',
      extra: {
        'task_id': taskId,
        'title': title,
        'is_checked': checked,
        'sort_order': order,
      },
    ),
  );
  await h.engine.pull();
  await h.engine.idle();
}

/// 서버만 행을 먼저 고친다 (다른 기기). 아직 당겨오지 않았다.
void serverEdit(
  SyncHarness h,
  String table,
  String id,
  Map<String, Object?> fields,
) {
  final row = h.remote.serverRow(table, id)!;
  row
    ..addAll(fields)
    ..['version'] = (row['version']! as int) + 1
    ..['changed_at'] = h.remote.nowText;
}
