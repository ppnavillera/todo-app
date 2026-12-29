import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/data/local/table_keys.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/timestamps.dart';
import 'package:todo_app/data/sync/write_errors.dart';

import 'rows.dart';

/// `fetchChanges` 호출 한 번의 기록.
class FetchRequest {
  FetchRequest(
    this.table,
    this.changedAfter,
    this.afterChangedAt,
    this.afterId,
    this.limit,
  );

  final String table;
  final String? changedAfter;
  final String? afterChangedAt;
  final String? afterId;
  final int limit;
}

/// 메모리로 서버처럼 동작하는 가짜 원격 (sync-contract §1.3). 실제 네트워크를 쓰지 않는다.
/// - 넣기는 같은 ID 를 무시하고, R4 는 version 이 다르면 409 `VERSION_CONFLICT` 를 낸다.
/// - 변경분 읽기는 `changed_at > 하한`, `(changed_at, id)` 순서, 쪽 크기를 서버처럼 지킨다 (마이크로초 비교).
class FakeRemote implements Remote {
  FakeRemote(this._clock, {this.userId = 'user-a'});

  final Clock _clock;
  final String userId;

  /// 서버 테이블 14개 (당겨오는 것 전부, `table_keys.dart`).
  final Map<String, List<JsonRow>> tables = {
    for (final t in pulledTables) t: <JsonRow>[],
  };

  /// 서버가 새 행에 붙이는 ID 번호 (upsert 로 새로 생기는 행).
  int _serverIdCounter = 0;

  // ── 호출 기록 ────────────────────────────────────────────────────
  final List<JsonRow> insertedPayloads = [];
  int insertCalls = 0;
  int trashCalls = 0;
  final List<Map<String, int>> trashedVersions = [];
  final List<FetchRequest> fetches = [];

  /// 호출 순서 기록: `insert:<id>`, `trash:<id,...>`, `insertRow:<table>:<id>`, `update:<table>:<id>`, `upsert:<table>`,
  /// `delete:<table>:<id>`, `rpc:<이름>`, `fetchRow:<table>:<id>`.
  final List<String> callLog = [];

  // ── 3단계 새 호출 기록 ───────────────────────────────────────────
  final List<({String table, JsonRow row})> insertedRows = [];
  final List<({String table, String id, int expectedVersion, JsonRow changes})>
  updateCalls = [];
  final List<({String table, List<JsonRow> rows, String onConflict})>
  upsertCallsLog = [];
  final List<({String table, String id})> deleteCalls = [];
  final List<({String table, String id})> rowFetches = [];
  final List<({String name, JsonRow args})> rpcCalls = [];
  int deleteAccountCalls = 0;

  /// RPC 이름 → 서버 동작. 없으면 null 을 돌려준다. 던지면 그 오류가 그대로 나간다.
  final Map<String, Object? Function(JsonRow args)> rpcHandlers = {};

  /// 다음 RPC 호출들이 차례로 낼 오류 (한 호출에 하나, 서버가 처리하기 **전**).
  final List<RemoteException> rpcErrors = [];

  /// 서버가 RPC 를 처리한 **뒤** 응답이 유실되는 횟수 (네트워크 오류로 보인다).
  int rpcLoseResponses = 0;

  /// 다음 RPC 호출 몇 번은 서버가 처리한 **뒤** 응답이 오지 않는다. 걸린 호출은 [hung] 에 쌓인다.
  int applyThenHangRpcs = 0;
  final List<RemoteException> updateErrors = [];

  /// 서버 트리거가 값을 보정하는 것을 흉내 낸다 (T7 등): 수정을 반영한 직후 행에 적용한다.
  void Function(String table, JsonRow row)? afterUpdate;

  /// 이 ID 의 행에 대한 수정은 늘 이 오류로 거절한다 (일부만 성공하는 N 건 수정 시험용, 4B-1).
  final Map<String, RemoteException> rejectUpdateFor = {};
  final List<RemoteException> insertRowErrors = [];
  final List<RemoteException> upsertErrors = [];
  final List<RemoteException> fetchRowErrors = [];
  final List<RemoteException> deleteRowErrors = [];

  /// 설정하면 새 호출이 이 Completer 가 끝날 때까지 서버 응답을 기다린다.
  Completer<void>? rpcGate;
  Completer<void>? updateGate;

  /// 설정하면 해당 호출이 이 Completer 가 끝날 때까지 서버 응답을 기다린다 (응답 전 상태를 만들려고).
  Completer<void>? insertGate;
  Completer<void>? trashGate;

  /// 휴지통 보내기마다 서버가 받기 직전에 부른다 (그 사이 다른 기기의 쓰기를 넣으려고).
  void Function()? onTrash;

  /// 행 읽기가 아무것도 돌려주지 않는다 (세션에 행이 안 보인다).
  bool hideRows = false;

  /// 다음 휴지통 보내기는 서버에 반영되고 응답만 잃는다.
  bool loseTrashResponse = false;
  Completer<void>? fetchGate;

  // ── 오류 주입 ────────────────────────────────────────────────────
  /// 다음 넣기 호출들이 차례로 낼 오류 (한 호출에 하나씩 소비).
  final List<RemoteException> insertErrors = [];

  /// true 면 넣기 오류를 내기 전에 서버가 행을 저장한다 (「서버는 받았지만 응답이 끊김」).
  bool insertStoresBeforeError = false;
  final List<RemoteException> trashErrors = [];

  /// 다음 읽기 호출들이 차례로 낼 오류 (호출 한 번에 하나).
  final List<RemoteException> fetchErrors = [];

  /// 특정 테이블 읽기만 차례로 낼 오류.
  final Map<String, List<RemoteException>> fetchErrorsByTable = {};

  // ── 끝나지 않는 요청 (Q74) ────────────────────────────────────────
  /// 다음 수정 호출 몇 번은 서버에 닿기 **전에** 걸려 끝나지 않는다 (끊기기 전 연결에 걸린 요청). 걸린 호출의 Completer 는 [hung] 에 쌓인다.
  int hangUpdates = 0;

  /// 다음 수정 호출 몇 번은 서버가 반영한 **뒤** 응답이 오지 않는다 (「닿았지만 응답 없음」).
  int applyThenHangUpdates = 0;

  /// 다음 넣기(`insertTask`) 호출 몇 번은 서버가 저장한 **뒤** 응답이 오지 않는다.
  int applyThenHangInserts = 0;

  /// 다음 변경분 읽기 몇 번은 응답 전에 걸려 끝나지 않는다.
  int hangFetches = 0;

  /// 걸린 호출들의 Completer. 테스트가 끝내면 그 호출이 (늦게) 이어서 진행한다.
  final List<Completer<void>> hung = [];

  // ── 첨부 저장소 (4B-3) ───────────────────────────────────────────
  /// 서버 저장소 객체 (경로 → 바이트·종류). 올리기 성공 때만 생긴다.
  final Map<String, ({Uint8List bytes, String contentType})> storage = {};

  /// 올리기 시도한 경로의 순서(성공·실패 모두).
  final List<String> uploadAttempts = [];

  /// 만든 서명 주소 요청의 경로, 지운 객체 경로.
  final List<String> signedPaths = [];
  final List<String> removedPaths = [];

  /// 다음 올리기·서명·지우기가 낼 오류 (호출 하나에 하나).
  final List<RemoteException> uploadErrors = [];
  final List<RemoteException> signErrors = [];
  final List<RemoteException> removeObjectErrors = [];

  /// 설정하면 올리기·행 넣기가 이 Completer 가 끝날 때까지 기다린다 (올리는 도중 상태를 보려고).
  Completer<void>? uploadGate;
  Completer<void>? insertRowGate;

  /// 다음 행 넣기 몇 번은 서버가 저장한 **뒤** 응답이 오지 않는다 (시간 초과, 「서버엔 닿았다」).
  int applyThenHangInsertRows = 0;

  /// 표 이름 → 행을 넣기 **전**에 서버 트리거처럼 검사하는 함수 (거절은 던진다). `installAttachmentTriggers` 가 `attachments` 를 채운다.
  final Map<String, void Function(JsonRow row)> insertRowChecks = {};

  int _signCounter = 0;

  /// 서버 T6 를 흉내 낸다 (`20261110100002`): 할 일당 유효(삭제 표시 아닌) 첨부 [perTask] 개, 지난 [window] 안 업로드(삭제 표시 행도 센다) [perDay] 개.
  /// 넘으면 `LIMIT_EXCEEDED`(`limit`·`attempted`)로 거절한다. 서버는 두 한도에 같은 코드를 쓴다.
  void installAttachmentTriggers({
    int perTask = 20,
    int perDay = 1,
    Duration window = const Duration(hours: 24),
  }) {
    insertRowChecks['attachments'] = (row) {
      final valid = tables['attachments']!
          .where(
            (a) => a['task_id'] == row['task_id'] && a['deleted_at'] == null,
          )
          .length;
      if (valid + 1 > perTask) {
        throw RemoteException(
          status: 422,
          message: 'LIMIT_EXCEEDED',
          details: jsonEncode({'limit': perTask, 'attempted': valid + 1}),
        );
      }
      final since = parseTimestampMicros(nowText) - window.inMicroseconds;
      final today = tables['attachments']!
          .where((a) => parseTimestampMicros('${a['created_at']}') > since)
          .length;
      if (today + 1 > perDay) {
        throw RemoteException(
          status: 422,
          message: 'LIMIT_EXCEEDED',
          details: jsonEncode({'limit': perDay, 'attempted': today + 1}),
        );
      }
    };
  }

  /// 서버에 첨부 행(+객체)을 직접 넣는다 (다른 기기가 올린 것). 객체가 없는 행은 [withObject] 가 false.
  JsonRow addAttachment(
    String id,
    String taskId, {
    String fileName = 'a.png',
    String mimeType = 'image/png',
    int size = 4,
    bool withObject = true,
    String? createdAt,
    String? deletedAt,
  }) {
    final path = '$userId/$taskId/$id';
    final now = nowText;
    final row = <String, Object?>{
      'id': id,
      'user_id': userId,
      'created_at': createdAt ?? now,
      'updated_at': createdAt ?? now,
      'changed_at': now,
      'version': 1,
      'task_id': taskId,
      'file_name': fileName,
      'mime_type': mimeType,
      'size': size,
      'description': null,
      'storage_path': path,
      'deleted_at': deletedAt,
    };
    tables['attachments']!.add(row);
    if (withObject) {
      storage[path] = (bytes: Uint8List(size), contentType: mimeType);
    }
    return row;
  }

  /// [resetConnections]·[close] 호출 수.
  int resetCount = 0;
  int closeCount = 0;

  Future<void> _hang() {
    final gate = Completer<void>();
    hung.add(gate);
    return gate.future;
  }

  @override
  void resetConnections() => resetCount++;

  @override
  void close() => closeCount++;

  // ── 신호 ─────────────────────────────────────────────────────────
  int subscribeCount = 0;
  int activeSubscriptions = 0;
  void Function()? _onSignal;
  void Function()? _onConnected;
  void Function()? _onReady;

  /// 지금 구독의 [onReady] (해제 뒤에 늦게 온 확인을 흉내 내려고 테스트가 잡아 둔다).
  void Function()? get readyCallback => _onReady;

  /// 설정하면 `fetchChanges` 가 불릴 때마다(응답 전에) 테이블 이름으로 부른다 (당겨오는 도중의 서버 변경을 흉내 내려고).
  void Function(String table)? onFetch;

  /// true 면 구독하자마자 연결됐다고 알린다.
  bool autoConnect = false;

  bool get isSubscribed => activeSubscriptions > 0;

  /// 서버가 변경 신호를 보낸다. [data] 는 신호가 싣고 올 수 있는 행 값을 흉내 낼 뿐, 엔진은 받지 못한다.
  void emitSignal({Object? data}) => _onSignal?.call();

  void connect() => _onConnected?.call();

  /// 서버가 postgres 변경 구독을 확인했다(`system` 메시지)고 알린다.
  void ready() => _onReady?.call();

  // ── 서버 상태 편의 ───────────────────────────────────────────────
  String get nowText =>
      formatTimestampMicros(_clock.now().toUtc().microsecondsSinceEpoch);

  void addTask(JsonRow row) => tables['tasks']!.add(row);

  void addList(JsonRow row) => tables['lists']!.add(row);

  void addDeletion(JsonRow row) => tables['deletions']!.add(row);

  /// 서버 R6 `purge_tasks` 를 흉내 낸다 (4B-2): 넘긴 할 일을 서버에서 영구 삭제하고 `deletions` 에 묘비를 남긴다.
  /// `p_empty_task_only` 이면 제목·본문이 모두 비고 딸린 하위 할 일이 없는 행만 지운다 (아니면 건드리지 않는다).
  void installPurgeTasks() {
    rpcHandlers['purge_tasks'] = (args) {
      final ids = [
        for (final id in (args['p_task_ids'] as List? ?? const [])) '$id',
      ];
      final emptyOnly = args['p_empty_task_only'] == true;
      for (final id in ids) {
        final row = serverTaskById(id);
        if (row == null) {
          continue;
        }
        final isEmpty =
            '${row['title'] ?? ''}'.isEmpty &&
            '${row['content'] ?? ''}'.isEmpty;
        final hasChild = tables['tasks']!.any(
          (t) => t['parent_id'] == id && t['deleted_at'] == null,
        );
        if (emptyOnly && (!isEmpty || hasChild)) {
          continue;
        }
        tables['tasks']!.removeWhere((t) => t['id'] == id);
        final now = nowText;
        addDeletion({
          'id': 'del-$id',
          'user_id': userId,
          'created_at': now,
          'updated_at': now,
          'changed_at': now,
          'version': 1,
          'table_name': 'tasks',
          'row_id': id,
          'deleted_at': now,
        });
      }
      return null;
    };
  }

  /// 서버 R1 `set_task_status` 를 흉내 낸다: 기대 version 이 다르면 VERSION_CONFLICT(현재 행 포함), 맞으면 status·completed_at 을 바꾸고
  /// `p_completed_child_ids` 의 미완료 행도 닫은 뒤 `{task, completedChildIds}` 를 돌려준다. 열기(`open`)는 하위 할 일을 건드리지 않는다.
  /// [limitPerList] 가 있으면 되돌릴 때(서버 T5) 그 목록의 미완료 수가 한도 이상이면 `LIMIT_EXCEEDED` 로 거절한다.
  void installSetTaskStatus({int? limitPerList}) {
    rpcHandlers['set_task_status'] = (args) {
      final row = serverTaskById(args['p_task_id']! as String);
      if (row == null) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      if (row['version'] != args['p_expected_version']) {
        throw RemoteException(
          status: 409,
          message: 'VERSION_CONFLICT',
          details: jsonEncode(row),
        );
      }
      final status = args['p_new_status']! as String;
      if (status == 'open' && limitPerList != null) {
        final open = tables['tasks']!
            .where(
              (t) =>
                  t['list_id'] == row['list_id'] &&
                  t['status'] == 'open' &&
                  t['deleted_at'] == null,
            )
            .length;
        if (open >= limitPerList) {
          throw const RemoteException(status: 400, message: 'LIMIT_EXCEEDED');
        }
      }
      final now = nowText;
      row
        ..['status'] = status
        ..['completed_at'] = status == 'open'
            ? null
            : (args['p_completed_at'] ?? now)
        ..['version'] = (row['version']! as int) + 1
        ..['changed_at'] = now;
      // 진짜 서버(`close_children`)처럼 **실제로 닫은** 것만 돌려준다: 이미 닫혔거나 휴지통인 하위는 올리지 않는다.
      final children = <String>[];
      for (final id in (args['p_completed_child_ids'] as List?) ?? const []) {
        final child = serverTaskById(id as String);
        if (child != null &&
            child['status'] == 'open' &&
            child['deleted_at'] == null) {
          child
            ..['status'] = 'completed'
            ..['completed_at'] = args['p_completed_at'] ?? now
            ..['version'] = (child['version']! as int) + 1
            ..['changed_at'] = now;
          children.add(id);
        }
      }
      return {
        'task': Map<String, Object?>.from(row),
        'completedChildIds': children,
      };
    };
  }

  /// 서버 R9 `set_checklist_item_checked`·R10 `switch_task_to_checklist` 를 흉내 낸다 (마이그레이션 `…120011`·`…r10_pro_skips_t6` 와 같은 순서·검사):
  /// R9 = 항목 version 검사 → 휴지통(`IN_TRASH`)·닫힌 목록(`LIST_CLOSED`) → 체크·완료 시각 → 모든 항목이 완료였던 완료 할 일은 미완료로 → 진행률 → `p_task_status`.
  /// R10 = 첫 항목 ID 가 이미 있으면 저장된 결과(멱등) → 기대 version 검사 → 무료이면 `항목 수 − 1 ≥ [checklistLimit]` 이면 `LIMIT_EXCEEDED` → `kind=checklist` + 항목 넣기.
  /// [isPro] 는 R10 의 한도 검사를 건너뛴다.
  /// 서버 R3 `apply_repeat_scope` 를 흉내 낸다: 기대 version 이 다르면 VERSION_CONFLICT(현재 행 포함), 맞으면
  /// `repeatResult.task`·`checklistItems` 의 열을 그대로 쓰고 행마다 version 을 올린 뒤 `{task}` 를 돌려준다.
  void installRepeatScope() {
    rpcHandlers['apply_repeat_scope'] = (args) {
      final task = serverTaskById(args['p_task_id']! as String);
      if (task == null) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      if (task['version'] != args['p_expected_version']) {
        throw RemoteException(
          status: 409,
          message: 'VERSION_CONFLICT',
          details: jsonEncode(task),
        );
      }
      void patch(JsonRow row, Map<String, Object?> changes) => row
        ..addAll(changes)
        ..['version'] = (row['version']! as int) + 1
        ..['changed_at'] = nowText;

      final result = Map<String, Object?>.from(args['p_repeat_result']! as Map);
      patch(task, Map<String, Object?>.from(result['task']! as Map));
      for (final item in (result['checklistItems'] as List?) ?? const []) {
        final changes = Map<String, Object?>.from(item as Map);
        final id = changes.remove('id')! as String;
        patch(serverRow('checklist_items', id)!, changes);
      }
      return {'task': Map<String, Object?>.from(task)};
    };
  }

  /// 서버 R15 `set_plan` (마이그레이션 `…120012`): 내 `entitlements.plan` 을 바꾸고 version 을 올린다. 행이 없으면 만든다.
  void installSetPlan() {
    rpcHandlers['set_plan'] = (args) {
      final plan = args['p_new_plan']! as String;
      final rows = tables['entitlements']!;
      if (rows.isEmpty) {
        rows.add({
          'id': 'ent-new',
          'user_id': userId,
          'created_at': nowText,
          'updated_at': nowText,
          'changed_at': nowText,
          'version': 1,
          'plan': plan,
          'pro_expires_at': null,
          'month_grid_trial_ends_at': null,
        });
      } else {
        rows.single
          ..['plan'] = plan
          ..['version'] = (rows.single['version']! as int) + 1
          ..['changed_at'] = nowText;
      }
      return {'plan': plan};
    };
  }

  void installChecklistRpcs({int checklistLimit = 19, bool isPro = false}) {
    rpcHandlers['set_checklist_item_checked'] = (args) {
      final item = serverRow('checklist_items', args['p_item_id']! as String);
      if (item == null) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      if (args['p_expected_version'] != null &&
          item['version'] != args['p_expected_version']) {
        throw RemoteException(
          status: 409,
          message: 'VERSION_CONFLICT',
          details: jsonEncode(item),
        );
      }
      final task = serverTaskById(item['task_id']! as String)!;
      if (task['deleted_at'] != null) {
        throw const RemoteException(status: 403, message: 'IN_TRASH');
      }
      if (serverListById(task['list_id']! as String)?['is_closed'] == true) {
        throw const RemoteException(status: 403, message: 'LIST_CLOSED');
      }
      final siblings = tables['checklist_items']!
          .where((c) => c['task_id'] == task['id'] && c['deleted_at'] == null)
          .toList();
      final allBefore =
          siblings.isNotEmpty && siblings.every((c) => c['is_checked'] == true);
      final now = nowText;
      final checked = args['p_is_checked']! as bool;
      item
        ..['is_checked'] = checked
        ..['completed_at'] = checked ? now : null
        ..['version'] = (item['version']! as int) + 1
        ..['changed_at'] = now;
      // 서버는 부모를 고치는 UPDATE 마다 version 을 1 올린다 (T1): 되돌림·진행률·상태가 각각이다.
      var updates = 0;
      if (!checked && allBefore && task['status'] != 'open') {
        task
          ..['status'] = 'open'
          ..['completed_at'] = null;
        updates++;
      }
      if (args['p_progress'] != null &&
          task['progress'] != args['p_progress']) {
        task['progress'] = args['p_progress'];
        updates++;
      }
      if (args['p_task_status'] != null) {
        task
          ..['status'] = args['p_task_status']
          ..['completed_at'] = now;
        updates++;
      }
      final parentChanged = updates > 0;
      if (parentChanged) {
        task
          ..['version'] = (task['version']! as int) + updates
          ..['changed_at'] = now;
      }
      return {
        'item': Map<String, Object?>.from(item),
        if (parentChanged)
          (args['p_task_status'] != null ? 'task' : 'parentTask'):
              Map<String, Object?>.from(task),
      };
    };
    rpcHandlers['switch_task_to_checklist'] = (args) {
      final items = [
        for (final i in args['p_items']! as List)
          Map<String, Object?>.from(i as Map),
      ];
      final taskId = args['p_task_id']! as String;
      List<JsonRow> stored() => [
        for (final c in tables['checklist_items']!)
          if (c['task_id'] == taskId && c['deleted_at'] == null)
            Map<String, Object?>.from(c),
      ];
      final task = serverTaskById(taskId);
      if (task == null) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      if (items.isNotEmpty &&
          items.first['id'] != null &&
          serverRow('checklist_items', items.first['id']! as String) != null) {
        return {'task': Map<String, Object?>.from(task), 'items': stored()};
      }
      if (task['version'] != args['p_expected_version']) {
        throw RemoteException(
          status: 409,
          message: 'VERSION_CONFLICT',
          details: jsonEncode(task),
        );
      }
      if (!isPro && items.length - 1 >= checklistLimit) {
        throw RemoteException(
          status: 400,
          message: 'LIMIT_EXCEEDED',
          details: jsonEncode({
            'limit': checklistLimit,
            'attempted': items.length,
          }),
        );
      }
      final now = nowText;
      task
        ..['kind'] = 'checklist'
        ..['version'] = (task['version']! as int) + 1
        ..['changed_at'] = now;
      for (final item in items) {
        tables['checklist_items']!.add(
          _serverFields('checklist_items', {
            'is_checked': false,
            'is_all_day': false,
            'start_local': null,
            'time_zone': null,
            'completed_at': null,
            'deleted_at': null,
            ...item,
            'task_id': taskId,
          }),
        );
      }
      return {'task': Map<String, Object?>.from(task), 'items': stored()};
    };
  }

  JsonRow? serverTaskById(String id) {
    for (final row in tables['tasks']!) {
      if (row['id'] == id) {
        return row;
      }
    }
    return null;
  }

  JsonRow? serverListById(String id) {
    for (final row in tables['lists']!) {
      if (row['id'] == id) {
        return row;
      }
    }
    return null;
  }

  List<JsonRow> get serverTasks => tables['tasks']!;

  // ── 거절의 되풀이 (00 §8.3) ──────────────────────────────────────
  /// 서버의 거절은 정해진 것이라 같은 쓰기를 다시 보내면 같은 답이 온다. 엔진은 거절을 믿기 전에 같은 쓰기를 한 번 더 보내므로,
  /// 주입한 거절(끊김·일시 오류가 아닌 것)은 **같은 내용의 다음 호출에도 한 번** 낸다. 두 번째에는 통과해야 하는 시험만 끈다.
  bool rejectionsRepeat = true;
  final Map<String, RemoteException> _rejected = {};

  /// [signature] 호출에 낼 오류가 있으면 던진다 (되풀이할 거절 또는 [queue] 의 다음 것).
  RemoteException? _nextError(String signature, List<RemoteException> queue) {
    final again = _rejected.remove(signature);
    if (again != null) {
      return again;
    }
    if (queue.isEmpty) {
      return null;
    }
    final error = queue.removeAt(0);
    if (rejectionsRepeat &&
        error.message != 'VERSION_CONFLICT' &&
        classifyWriteFailure(error) == WriteFailure.reject) {
      _rejected[signature] = error;
    }
    return error;
  }

  int fetchCount(String table) => fetches.where((f) => f.table == table).length;

  @override
  Future<void> insertTask(JsonRow row) async {
    insertCalls++;
    callLog.add('insert:${row['id']}');
    insertedPayloads.add(Map<String, Object?>.from(row));
    await insertGate?.future;
    final error = _nextError('insert:${jsonEncode(row)}', insertErrors);
    final hangAfter = error == null && applyThenHangInserts > 0;
    if (hangAfter) {
      applyThenHangInserts--;
    }
    if (error == null || insertStoresBeforeError) {
      if (serverTaskById(row['id']! as String) == null) {
        final now = nowText;
        addTask(
          serverTask(
            id: row['id']! as String,
            changedAt: now,
            listId: row['list_id']! as String,
            title: row['title']! as String,
            userId: userId,
            createdAt: now,
            sortOrder: (row['sort_order'] as num?)?.toDouble() ?? 0,
          ),
        );
        // 4B-2: 새 행이 보내는 종류·부모·태그·날짜 값은 서버도 그대로 저장한다 (서버 기본값 위에 덮어쓴다).
        final saved = serverTaskById(row['id']! as String)!;
        for (final key in [
          'kind',
          'parent_id',
          'tags',
          'start_local',
          'is_all_day',
          'time_zone',
          'content',
          'status',
          'completed_at',
          'priority',
          'pinned_at',
        ]) {
          if (row.containsKey(key)) {
            saved[key] = row[key];
          }
        }
      }
    }
    if (error != null) {
      throw error;
    }
    if (hangAfter) {
      await _hang();
    }
  }

  @override
  Future<void> trashTasks({
    required List<String> taskIds,
    required Map<String, int> expectedVersions,
  }) async {
    trashCalls++;
    callLog.add('trash:${taskIds.join(',')}');
    trashedVersions.add(Map<String, int>.from(expectedVersions));
    await trashGate?.future;
    onTrash?.call();
    final error = _nextError(
      'trash:${taskIds.join(',')}:$expectedVersions',
      trashErrors,
    );
    if (error != null) {
      throw error;
    }
    for (final id in taskIds) {
      final row = serverTaskById(id);
      if (row == null) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      final expected = expectedVersions[id];
      if (expected != null && expected != row['version']) {
        // 서버 R4 는 VERSION_CONFLICT 의 detail 에 현재 행을 담는다 (app_internal.fail).
        throw RemoteException(
          status: 409,
          message: 'VERSION_CONFLICT',
          details: jsonEncode(row),
        );
      }
    }
    // 서버는 자손까지 휴지통에 넣는다 (R4).
    final tree = {...taskIds};
    var grew = true;
    while (grew) {
      grew = false;
      for (final row in tables['tasks']!) {
        if (tree.contains(row['parent_id']) && tree.add(row['id']! as String)) {
          grew = true;
        }
      }
    }
    for (final id in tree) {
      final row = serverTaskById(id)!;
      if (row['deleted_at'] != null) {
        continue;
      }
      row['deleted_at'] = nowText;
      row['version'] = (row['version']! as int) + 1;
      row['changed_at'] = nowText;
    }
    if (loseTrashResponse) {
      loseTrashResponse = false;
      throw const RemoteException.network('response lost');
    }
  }

  JsonRow _serverFields(String table, JsonRow row) {
    final now = nowText;
    return {
      ...row,
      if (keyColumnOf(table) == 'id') 'user_id': userId,
      'created_at': row['created_at'] ?? now,
      'updated_at': row['updated_at'] ?? now,
      'changed_at': now,
      'version': 1,
    };
  }

  JsonRow? serverRow(String table, String key) {
    for (final row in tables[table]!) {
      if (row[keyColumnOf(table)] == key) {
        return row;
      }
    }
    return null;
  }

  /// 서버의 자연 키 유일 제약: 같은 자연 키 다른 ID 가 있으면 그 행.
  JsonRow? _naturalKeyOwner(String table, JsonRow row) {
    final wanted = naturalKeyOf(table, row);
    if (wanted == null) {
      return null;
    }
    for (final other in tables[table]!) {
      if (other['id'] != row['id'] && naturalKeyOf(table, other) == wanted) {
        return other;
      }
    }
    return null;
  }

  @override
  Future<JsonRow?> fetchRow(String table, String id) async {
    callLog.add('fetchRow:$table:$id');
    rowFetches.add((table: table, id: id));
    if (fetchRowErrors.isNotEmpty) {
      throw fetchRowErrors.removeAt(0);
    }
    final row = hideRows ? null : serverRow(table, id);
    return row == null ? null : Map<String, Object?>.from(row);
  }

  @override
  Future<bool> hasDeletion(String table, String rowId) async {
    callLog.add('hasDeletion:$table:$rowId');
    if (fetchRowErrors.isNotEmpty) {
      throw fetchRowErrors.removeAt(0);
    }
    return tables['deletions']!.any(
      (row) => row['table_name'] == table && row['row_id'] == rowId,
    );
  }

  @override
  Future<JsonRow?> fetchProfile() async => null;

  @override
  Future<void> insertRow(String table, JsonRow row) async {
    callLog.add('insertRow:$table:${row['id']}');
    insertedRows.add((table: table, row: Map<String, Object?>.from(row)));
    await insertRowGate?.future;
    final error = _nextError(
      'insertRow:$table:${jsonEncode(row)}',
      insertRowErrors,
    );
    if (error != null) {
      throw error;
    }
    if (serverRow(table, row['id']! as String) != null) {
      return; // 같은 ID 는 무시한다
    }
    insertRowChecks[table]?.call(row);
    if (_naturalKeyOwner(table, row) != null) {
      throw const RemoteException(
        status: 409,
        code: '23505',
        message: 'duplicate key value violates unique constraint',
      );
    }
    tables[table]!.add(_serverFields(table, row));
    if (applyThenHangInsertRows > 0) {
      applyThenHangInsertRows--;
      await _hang();
    }
  }

  @override
  Future<void> uploadAttachmentObject(
    String path,
    Uint8List bytes,
    String contentType,
  ) async {
    callLog.add('upload:$path');
    uploadAttempts.add(path);
    await uploadGate?.future;
    if (uploadErrors.isNotEmpty) {
      throw uploadErrors.removeAt(0);
    }
    if (storage.containsKey(path)) {
      throw const RemoteException(
        status: 409,
        message: 'STORAGE_ERROR',
      ); // upsert: false — 같은 경로는 거절
    }
    storage[path] = (bytes: bytes, contentType: contentType);
  }

  @override
  Future<String> createAttachmentUrl(String path, int seconds) async {
    callLog.add('sign:$path');
    signedPaths.add(path);
    if (signErrors.isNotEmpty) {
      throw signErrors.removeAt(0);
    }
    if (!storage.containsKey(path)) {
      throw const RemoteException(
        status: 400,
        message: 'STORAGE_ERROR',
      ); // 없는 객체는 서명할 수 없다
    }
    return 'https://fake.test/storage/v1/object/sign/attachments/$path?token=fake-${++_signCounter}';
  }

  @override
  Future<void> removeAttachmentObjects(List<String> paths) async {
    callLog.add('removeObjects:${paths.join(',')}');
    removedPaths.addAll(paths);
    if (removeObjectErrors.isNotEmpty) {
      throw removeObjectErrors.removeAt(0);
    }
    paths.forEach(storage.remove);
  }

  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) async {
    callLog.add('update:$table:$id');
    updateCalls.add((
      table: table,
      id: id,
      expectedVersion: expectedVersion,
      changes: Map<String, Object?>.from(changes),
    ));
    await updateGate?.future;
    if (hangUpdates > 0) {
      hangUpdates--;
      await _hang();
    }
    final rejected = rejectUpdateFor[id];
    if (rejected != null) {
      throw rejected;
    }
    final error = _nextError(
      'update:$table:$id:$expectedVersion:${jsonEncode(changes)}',
      updateErrors,
    );
    if (error != null) {
      throw error;
    }
    final row = serverRow(table, id);
    if (row == null) {
      throw const RemoteException(status: 404, message: 'NOT_FOUND');
    }
    if (row['version'] != expectedVersion) {
      throw RemoteException(
        status: 409,
        message: 'VERSION_CONFLICT',
        details: jsonEncode(row),
      );
    }
    row
      ..addAll(changes)
      ..['version'] = expectedVersion + 1
      ..['changed_at'] = nowText;
    afterUpdate?.call(table, row);
    final result = Map<String, Object?>.from(row);
    if (applyThenHangUpdates > 0) {
      applyThenHangUpdates--;
      await _hang();
    }
    return result;
  }

  @override
  Future<void> upsertRows(
    String table,
    List<JsonRow> rows, {
    required String onConflict,
  }) async {
    callLog.add('upsert:$table');
    upsertCallsLog.add((
      table: table,
      rows: [for (final r in rows) Map<String, Object?>.from(r)],
      onConflict: onConflict,
    ));
    final error = _nextError('upsert:$table:${jsonEncode(rows)}', upsertErrors);
    if (error != null) {
      throw error;
    }
    for (final row in rows) {
      final existing =
          _naturalKeyOwner(table, row) ??
          (row['id'] == null ? null : serverRow(table, row['id']! as String));
      final wanted = naturalKeyOf(table, row);
      final match =
          existing ??
          tables[table]!.cast<JsonRow?>().firstWhere(
            (o) => naturalKeyOf(table, o!) == wanted,
            orElse: () => null,
          );
      if (match != null) {
        match
          ..addAll({
            for (final e in row.entries)
              if (e.key != 'id') e.key: e.value,
          })
          ..['version'] = (match['version']! as int) + 1
          ..['changed_at'] = nowText;
      } else {
        tables[table]!.add(
          _serverFields(table, {...row, 'id': 'srv-${++_serverIdCounter}'}),
        );
      }
    }
  }

  @override
  Future<void> deleteRow(String table, String id) async {
    callLog.add('delete:$table:$id');
    deleteCalls.add((table: table, id: id));
    final error = _nextError('delete:$table:$id', deleteRowErrors);
    if (error != null) {
      throw error;
    }
    final existed = serverRow(table, id) != null;
    tables[table]!.removeWhere((r) => r[keyColumnOf(table)] == id);
    if (existed) {
      // 서버 T9: 지운 행은 삭제 기록에 남는다 (00 §4). 지우기 전에 받아 둔 행이 반영돼도 다음 당겨오기가 지운다.
      addDeletion({
        'id': 'del-$id',
        'user_id': userId,
        'created_at': nowText,
        'updated_at': nowText,
        'changed_at': nowText,
        'version': 1,
        'table_name': table,
        'row_id': id,
        'deleted_at': nowText,
      });
    }
    if (table == 'list_groups') {
      // 서버 `lists.group_id ... on delete set null` (00 §2.2): 폴더를 지우면 안의 목록의 group_id 가 비고 행이 바뀐 것으로 올라온다.
      for (final list in tables['lists']!.where((r) => r['group_id'] == id)) {
        list
          ..['group_id'] = null
          ..['version'] = (list['version']! as int) + 1
          ..['changed_at'] = nowText;
      }
    }
  }

  @override
  Future<Object?> rpc(String name, JsonRow args) async {
    callLog.add('rpc:$name');
    rpcCalls.add((name: name, args: Map<String, Object?>.from(args)));
    await rpcGate?.future;
    final error = _nextError('rpc:$name:${jsonEncode(args)}', rpcErrors);
    if (error != null) {
      throw error;
    }
    final result = rpcHandlers[name]?.call(args);
    if (rpcLoseResponses > 0) {
      rpcLoseResponses--;
      throw const RemoteException.network('response lost');
    }
    if (applyThenHangRpcs > 0) {
      applyThenHangRpcs--;
      await _hang();
    }
    return result;
  }

  @override
  Future<void> deleteAccount() async {
    deleteAccountCalls++;
  }

  // ── 가장 최근 changed_at 읽기 (00 §8.2-3 첫 당겨오기 기준점) ──────────
  // 변경분 읽기(`fetches`·`fetchErrors`·`fetchGate`)와 따로 센다.
  final List<String> latestReads = [];

  /// 다음 읽기들이 차례로 낼 오류 (호출 한 번에 하나).
  final List<RemoteException> latestErrors = [];

  /// 설정하면 다음 읽기 **한 번**이 이 Completer 가 끝날 때까지 기다린다 (끝난 **뒤**의 서버 상태로 답한다).
  Completer<void>? latestGate;

  /// 다음 읽기 몇 번은 응답 전에 걸려 끝나지 않는다.
  int hangLatest = 0;

  @override
  Future<String?> fetchLatestChangedAt(String table) async {
    latestReads.add(table);
    final gate = latestGate;
    latestGate = null;
    await gate?.future;
    if (hangLatest > 0) {
      hangLatest--;
      await _hang();
    }
    if (latestErrors.isNotEmpty) {
      throw latestErrors.removeAt(0);
    }
    String? latest;
    for (final row in tables[table]!) {
      final changedAt = row['changed_at']! as String;
      if (latest == null || compareTimestamps(changedAt, latest) > 0) {
        latest = changedAt;
      }
    }
    return latest;
  }

  @override
  Future<List<JsonRow>> fetchChanges(
    String table, {
    String? changedAfter,
    String? afterChangedAt,
    String? afterId,
    required int limit,
  }) async {
    fetches.add(
      FetchRequest(table, changedAfter, afterChangedAt, afterId, limit),
    );
    onFetch?.call(table);
    await fetchGate?.future;
    if (hangFetches > 0) {
      hangFetches--;
      await _hang();
    }
    final byTable = fetchErrorsByTable[table];
    if (byTable != null && byTable.isNotEmpty) {
      throw byTable.removeAt(0);
    }
    if (fetchErrors.isNotEmpty) {
      throw fetchErrors.removeAt(0);
    }
    final lower = changedAfter == null
        ? null
        : parseTimestampMicros(changedAfter);
    final afterMicros = afterChangedAt == null
        ? null
        : parseTimestampMicros(afterChangedAt);
    final matching =
        tables[table]!.where((row) {
          final micros = parseTimestampMicros(row['changed_at']! as String);
          if (lower != null && micros <= lower) {
            return false;
          }
          if (afterMicros != null) {
            if (micros < afterMicros) {
              return false;
            }
            if (micros == afterMicros &&
                keyOf(table, row).compareTo(afterId!) <= 0) {
              return false;
            }
          }
          return true;
        }).toList()..sort((a, b) {
          final byTime = parseTimestampMicros(
            a['changed_at']! as String,
          ).compareTo(parseTimestampMicros(b['changed_at']! as String));
          return byTime != 0
              ? byTime
              : keyOf(table, a).compareTo(keyOf(table, b));
        });
    return [
      for (final row in matching.take(limit)) Map<String, Object?>.from(row),
    ];
  }

  @override
  SignalSubscription subscribeSignals({
    required void Function() onSignal,
    required void Function() onConnected,
    required void Function() onReady,
  }) {
    subscribeCount++;
    activeSubscriptions++;
    _onSignal = onSignal;
    _onConnected = onConnected;
    _onReady = onReady;
    if (autoConnect) {
      onConnected();
    }
    return _FakeSubscription(this);
  }
}

class _FakeSubscription implements SignalSubscription {
  _FakeSubscription(this._remote);

  final FakeRemote _remote;
  bool _cancelled = false;

  @override
  Future<void> cancel() async {
    if (_cancelled) {
      return;
    }
    _cancelled = true;
    _remote.activeSubscriptions--;
    _remote._onSignal = null;
    _remote._onConnected = null;
    _remote._onReady = null;
  }
}

/// 가짜 세션 갱신. [result] 가 갱신 성공 여부이고 [onRefresh] 로 호출 때 할 일(예: 서버가 다시 받아들이게)을 건다.
class FakeSessionRefresher implements SessionRefresher {
  int refreshCount = 0;
  bool result = true;
  void Function()? onRefresh;

  @override
  Future<bool> refreshSession() async {
    refreshCount++;
    onRefresh?.call();
    return result;
  }
}
