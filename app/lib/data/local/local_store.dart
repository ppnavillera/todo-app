/// 로컬 DB 인터페이스. 동기화 엔진과 모든 단위 테스트는 이것만 쓴다 (drift 를 직접 가져오지 않는다).
/// 실제 구현은 `drift_local_store.dart`.
library;

import '../remote/remote.dart';

/// 쓰기 대기열 항목 종류. `insert_task`·`trash_tasks` 는 스프린트 1T 부터 있었고 나머지는 스프린트 3 (00 §8.1, ITEM-102).
const String queueInsertTask = 'insert_task';
const String queueTrashTasks = 'trash_tasks';

/// 일반 넣기 (같은 ID 무시, 모든 사용자 테이블). 내용: `{table, row}`.
const String queueInsertRow = 'insert_row';

/// `version` 조건 수정. 내용: `{table, id, expected_version, changes, base, autosave}`.
const String queueUpdateRow = 'update_row';

/// RPC 호출. 내용: `{name, args, target, effect, goal}` (로컬 효과와 충돌 처리에 필요한 것).
const String queueRpc = 'rpc';

/// 여러 행 upsert (수동 정렬). 내용: `{table, on_conflict, rows, created, previous}`.
const String queueUpsertRows = 'upsert_rows';

/// 행 지우기. 내용: `{table, id}`.
const String queueDeleteRow = 'delete_row';

/// 쓰기 대기열 항목 상태.
const String queuePending = 'pending';
const String queueFailed = 'failed';

/// 서버에 간 적 없는 새 할 일·체크 항목의 넣기가 거절됐다: 행은 화면에 남고 「동기화 오류」를 보인다 (00 §8.3, 3C).
const String queueKept = 'kept';

/// 서버에 있던 행의 거절된 수정: 서버 상태로 되돌렸고 사용자가 쓴 글만 보관한다 (00 §8.3, 3C).
const String queueHeld = 'held';

/// 저장 전 글 (E5, Q235, 사람 결정 2026-12-26). 서버에 보내지 않고 [LocalStore.queueEntries] 에도 나오지 않는다. 앱이 꺼져도
/// 남아야 하는 치던 글을 열쇠마다 한 줄씩 둔다.
const String queueDraft = 'draft';

/// 남은 것에서 다시 만든 넣기의 `payload` 표시 (00 §8.3, 3C C2). `_` 로 시작하므로 서버로 가지 않는다.
const String fromKeptKey = '_from_kept';

/// 화면이 읽는 목록 한 줄.
class LocalList {
  const LocalList({
    required this.id,
    required this.name,
    required this.isInbox,
  });

  final String id;
  final String name;
  final bool isInbox;
}

/// 화면이 읽는 할 일 한 줄 (1T 는 제목 목록만 필요하다).
class LocalTask {
  const LocalTask({
    required this.id,
    required this.listId,
    required this.title,
    required this.status,
    required this.version,
    required this.deletedAt,
    required this.sortOrder,
    required this.createdAt,
  });

  final String id;
  final String listId;
  final String title;
  final String status;
  final int version;

  /// 삭제 표시 (00 §2.3 `deleted_at`). null 이면 켜져 있지 않다.
  final DateTime? deletedAt;
  final double sortOrder;

  /// 서버 시각 문자열 (또는 로컬에서 만든 같은 모양의 문자열).
  final String createdAt;
}

/// 쓰기 대기열 항목 (00 §8.1 쓰기).
class QueueEntry {
  const QueueEntry({
    required this.seq,
    required this.kind,
    required this.rowIds,
    required this.payload,
    required this.status,
    required this.errorCode,
    required this.attempts,
  });

  /// 순서 번호. 작은 것부터 보낸다.
  final int seq;
  final String kind;
  final List<String> rowIds;
  final JsonRow payload;
  final String status;

  /// 서버 오류 코드(spec §7.1). `failed` 일 때만.
  final String? errorCode;
  final int attempts;

  bool get isPending => status == queuePending;

  /// 서버에 간 적 없는 행의 ID: 거절돼 남은(`kept`, 옛 `failed`) 새 할 일·체크 항목의 넣기. 아니면 null.
  /// 남은 것을 다시 보내는 중인가 ([fromKeptKey]). 「동기화 오류」 줄과 지우기 확인을 유지한다.
  bool get isResending => isPending && payload[fromKeptKey] == true;

  String? get keptRowId {
    if (status != queueKept && status != queueFailed) {
      return null;
    }
    if (kind == queueInsertTask) {
      return payload['id'] as String?;
    }
    if (kind == queueInsertRow && payload['table'] == 'checklist_items') {
      return (payload['row'] as Map?)?['id'] as String?;
    }
    return null;
  }

  /// 이 항목이 쓰려던 테이블 (화면 문구가 대상을 가리는 데 쓴다, 4A-2 권장 수정 4). 모르면 null.
  /// 할 일 넣기·휴지통은 `tasks`, 행 넣기·수정·지우기·여러 행 upsert 는 내용의 `table`, RPC 는 대상 행의 테이블이다.
  String? get rejectedTable {
    switch (kind) {
      case queueInsertTask || queueTrashTasks:
        return 'tasks';
      case queueRpc:
        final override = payload['notice_table'];
        if (override is String) {
          return override;
        }
        final target = payload['target'];
        return target is Map ? target['table'] as String? : null;
      default:
        final table = payload['table'];
        return table is String ? table : null;
    }
  }

  /// 이 항목이 쓰려던 행의 ID (안내가 어느 행 일인지, 4B-1 열려 있는 상세가 자기 것인지 알아보려고). 모르면 null.
  String? get rejectedRowId {
    switch (kind) {
      case queueRpc:
        final override = payload['notice_row_id'];
        if (override is String) {
          return override;
        }
        final target = payload['target'];
        return target is Map ? target['id'] as String? : null;
      case queueUpdateRow || queueDeleteRow:
        return payload['id'] as String?;
      case queueInsertRow:
        final row = payload['row'];
        return row is Map ? row['id'] as String? : null;
      case queueInsertTask:
        return payload['id'] as String?;
      default:
        return null;
    }
  }
}

abstract interface class LocalStore {
  /// 한 번의 로컬 트랜잭션. 안에서 예외가 나면 모두 되돌린다.
  Future<T> transaction<T>(Future<T> Function() action);

  /// 테이블(`lists`·`tasks`)의 한 행. 서버 열 이름 그대로의 맵(시각은 문자열, 배열은 리스트, 불리언은 bool).
  Future<JsonRow?> getRow(String table, String id);

  /// 행을 통째로 넣거나 바꾼다.
  Future<void> putRow(String table, JsonRow row);

  Future<void> deleteRow(String table, String id);

  /// [deleteRow] 를 여러 ID 에 한 번에 한다 (00 §8.2-3 묘비). 없는 ID 는 넘어가고, 목록이 비면 아무것도 하지 않는다.
  Future<void> deleteRows(String table, List<String> ids);

  Future<List<JsonRow>> allRows(String table);

  /// 테이블의 모든 행 (`allRows` 와 같은 모양). 그 테이블이 바뀔 때마다 새 목록을 내보낸다. 메뉴가 쓴다 (4A-1 단계 3).
  Stream<List<JsonRow>> watchRows(String table);

  /// 서버에 유일 제약이 있는 자연 키(`table_keys.dart` 의 `naturalKeyOf`)가 [row] 와 같은 **로컬 행**(ID 가 달라도). 없으면 null (Q59).
  Future<JsonRow?> findByNaturalKey(String table, JsonRow row);

  /// 로컬 저장이 영속인가. 웹에서 저장소가 막혀 메모리 DB 로 내려갔으면 false (B-flutter §4.3, Q62).
  bool get isPersistent;

  /// [isPersistent] 가 바뀔 때(DB 가 열리며 알게 됨)의 새 값.
  Stream<bool> watchPersistent();

  /// DB 가 열릴 때까지 기다린다 (열린 뒤에야 [isPersistent] 가 확정된다).
  Future<void> ensureOpen();

  /// 쓰기 대기열이 바뀔 때마다 하나씩 내보낸다 (같은 DB 를 쓰는 다른 탭이 넣은 항목 포함, Q63).
  Stream<void> watchQueue();

  /// 테이블의 커서를 지운다 (다음 당겨오기가 처음부터 다시 읽는다).
  Future<void> deleteCursor(String table);

  /// 받은편지함 목록(`is_inbox = true`). 아직 당겨오기 전이면 null.
  Future<LocalList?> inboxList();

  Stream<LocalList?> watchInbox();

  /// 목록의 할 일 줄들 (삭제 표시가 켜진 것도 포함, 거르기는 공통 규칙이 한다). `sort_order`, `created_at` 오름차순.
  Stream<List<LocalTask>> watchTasks(String listId);

  /// 대기열 맨 뒤에 넣고 순서 번호를 돌려준다.
  Future<int> enqueue({
    required String kind,
    required List<String> rowIds,
    required JsonRow payload,
  });

  /// 순서 번호 오름차순 전체. 저장 전 글([queueDraft])은 뺀다.
  Future<List<QueueEntry>> queueEntries();

  /// 저장 전 글을 [put] 으로 바꿔 두고 [remove] 를 지운다. **한 번에** 된다: 글을 한 줄에서 다른 줄로 옮기는 사이 앱이 죽어도
  /// 어느 한쪽에는 남는다. [transaction] 을 거치지 않는다: 보내는 쓰기와 따로 먼저 남긴다.
  Future<void> applyDrafts({
    Map<String, JsonRow> put = const {},
    Iterable<String> remove = const [],
  });

  /// 저장 전 글 모두 (열쇠 → 내용). 넣은 순서다.
  Future<Map<String, JsonRow>> drafts();

  /// 항목의 내용이나 대상 행 ID 를 바꾼다 (기대 version 올리기, 충돌 뒤 다시 보낼 필드 정하기, 자연 키 교체 때 ID 옮기기).
  /// 넘기지 않은 쪽은 그대로다.
  Future<void> replaceQueueEntry(
    int seq, {
    List<String>? rowIds,
    JsonRow? payload,
  });

  Future<void> removeQueueEntry(int seq);

  /// 항목의 상태를 바꾼다 (`kept`·`held`·다시 `pending`).
  Future<void> markQueueEntry(int seq, String status, {String? errorCode});

  Future<void> markQueueEntryFailed(int seq, String errorCode);

  /// 보낸 횟수를 1 올린다.
  Future<void> bumpQueueAttempts(int seq);

  /// 보류(`pending`) 항목이 걸린 행 ID 들. `failed` 는 보류가 아니다 (Q29).
  Future<Set<String>> pendingRowIds();

  /// `failed` 항목 중 가장 앞의 서버 오류 코드. 없으면 null (화면의 「동기화 오류」 줄).
  Stream<String?> watchSyncError();

  /// 기기에만 두는 값 ([key] 하나에 값 하나). 서버와 상관없다.
  Future<String?> deviceValue(String key);

  Future<void> setDeviceValue(String key, String value);

  Future<String?> cursor(String table);

  /// 모든 테이블의 커서를 **조회 한 번**으로 읽는다 (00 §8.2). 커서가 없는 테이블은 맵에 없다.
  Future<Map<String, String>> cursors();

  Future<void> setCursor(String table, String value);

  /// 같은 DB 파일을 연 **다른 엔진**(안드로이드 백그라운드 주기 작업)이 행을 바꿨을 수 있으니 관찰 스트림(`watch*`)이 다시 읽게 한다.
  /// 다른 엔진의 쓰기는 이 연결의 `watch` 에 알림이 오지 않는다 — 앱이 앞으로 올 때 부른다 (Q71 (2)).
  Future<void> notifyExternalChanges();

  Future<void> close();
}

/// 화면의 「동기화 오류」 줄이 가리키는 항목: 거절돼 남은(`kept`, 아직 정리하지 않은 옛 `failed`) 것 가운데 첫 것. 없으면 null.
/// 체크 항목은 그 할 일이 휴지통에 있거나 목록이 보관됐거나 없으면 세지 않는다 (글은 남는다, 3C C5).
Future<QueueEntry?> visibleSyncError(LocalStore store) async {
  for (final entry in await store.queueEntries()) {
    if (entry.status != queueKept &&
        entry.status != queueFailed &&
        !entry.isResending) {
      continue;
    }
    if (entry.kind == queueInsertRow &&
        entry.payload['table'] == 'checklist_items') {
      final row = entry.payload['row'] as Map?;
      final task = await store.getRow('tasks', '${row?['task_id']}');
      if (task == null || task['deleted_at'] != null) {
        continue;
      }
      final list = await store.getRow('lists', '${task['list_id']}');
      if (list == null || list['is_closed'] == true) {
        continue;
      }
    }
    return entry;
  }
  return null;
}
