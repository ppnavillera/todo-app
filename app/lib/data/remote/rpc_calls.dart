/// 서버 함수(RPC) R1~R15 호출 이름과 인자 (00 §5.2, §7). 순수 Dart.
///
/// 함수 이름·인자 이름은 `supabase/migrations/*.sql` 의 최신 `create or replace function public.<이름>(…)` 선언과 같다.
/// 값이 없는(null) 인자는 보내지 않는다 (서버 기본값). 반복 관련 RPC 는 계산하지 않고 클라이언트가 계산한 결과를 통째로 받는다
/// (00 §5.1). 규칙 결과 ↔ `repeatResult` JSON 변환은 6단계(F8)가 맡는다 (Q56).
library;

import 'remote.dart';

/// RPC 한 번의 호출 내용.
class RpcCall {
  const RpcCall(this.name, this.args);

  final String name;
  final JsonRow args;
}

/// 함수 이름 → 인자 이름 목록 (마이그레이션 선언 그대로). 테스트와 평가 스크립트가 대조한다.
const Map<String, List<String>> rpcParameters = {
  'set_task_status': [
    'p_task_id',
    'p_expected_version',
    'p_new_status',
    'p_completed_at',
    'p_completed_child_ids',
    'p_repeat_result',
    'p_target_kind',
  ],
  'catch_up_task_repeat': [
    'p_task_id',
    'p_expected_version',
    'p_action',
    'p_occurrence_date',
    'p_processed_count',
    'p_repeat_result',
  ],
  'apply_repeat_scope': ['p_task_id', 'p_expected_version', 'p_scope', 'p_op', 'p_repeat_result'],
  'trash_tasks': ['p_task_ids', 'p_expected_versions'],
  'restore_tasks': ['p_task_ids', 'p_expected_versions'],
  'purge_tasks': ['p_task_ids', 'p_empty_trash', 'p_empty_task_only', 'p_skip_trash'],
  'delete_list': ['p_list_id', 'p_expected_version'],
  'bulk_tasks': ['p_task_ids', 'p_op', 'p_value', 'p_repeat_results'],
  'set_checklist_item_checked': [
    'p_item_id',
    'p_expected_version',
    'p_is_checked',
    'p_progress',
    'p_task_status',
    'p_repeat_result',
  ],
  'switch_task_to_checklist': ['p_task_id', 'p_expected_version', 'p_items'],
  'save_focus_record': [
    'p_id',
    'p_type',
    'p_start_at',
    'p_end_at',
    'p_paused_ms',
    'p_adjust_ms',
    'p_note',
    'p_segments',
    'p_discarded',
    'p_tz',
  ],
  'rename_tag': ['p_name', 'p_new_name'],
  'delete_tag': ['p_name'],
  'put_pins': ['p_items'],
  'search_parent_candidates': ['p_q', 'p_exclude_id', 'p_limit'],
  'set_plan': ['p_new_plan'],
};

JsonRow _args(Map<String, Object?> all) => {
      for (final entry in all.entries)
        if (entry.value != null) entry.key: entry.value,
    };

/// R1~R15 호출 만들기.
abstract final class Rpc {
  /// R1 할 일 상태 바꾸기 (완료·포기·되돌리기, 반복 포함). 반복 할 일의 완료는 [repeatResult] 의
  /// `completedInstance.id` 가 로컬 완료 사본 행의 `id` 와 같아야 한다 (서버 멱등이 이 키 경로에만 걸린다, 00 §5.1).
  static RpcCall setTaskStatus({
    required String taskId,
    required int expectedVersion,
    required String newStatus,
    String? completedAt,
    List<String>? completedChildIds,
    JsonRow? repeatResult,
    String targetKind = 'task',
  }) =>
      RpcCall('set_task_status', _args({
        'p_task_id': taskId,
        'p_expected_version': expectedVersion,
        'p_new_status': newStatus,
        'p_completed_at': completedAt,
        'p_completed_child_ids': completedChildIds,
        'p_repeat_result': repeatResult,
        'p_target_kind': targetKind,
      }));

  /// R2 지난 회차 정리 (모두 완료 / 모두 건너뛰기).
  static RpcCall catchUpTaskRepeat({
    required String taskId,
    required int expectedVersion,
    required String action,
    String? occurrenceDate,
    int? processedCount,
    JsonRow? repeatResult,
  }) =>
      RpcCall('catch_up_task_repeat', _args({
        'p_task_id': taskId,
        'p_expected_version': expectedVersion,
        'p_action': action,
        'p_occurrence_date': occurrenceDate,
        'p_processed_count': processedCount,
        'p_repeat_result': repeatResult,
      }));

  /// R3 반복 할 일 범위 처리.
  static RpcCall applyRepeatScope({
    required String taskId,
    required int expectedVersion,
    required String scope,
    required String op,
    JsonRow? repeatResult,
  }) =>
      RpcCall('apply_repeat_scope', _args({
        'p_task_id': taskId,
        'p_expected_version': expectedVersion,
        'p_scope': scope,
        'p_op': op,
        'p_repeat_result': repeatResult,
      }));

  /// R4 휴지통으로 보내기 확정 (여러 개). [expectedVersions] 는 id → 기대 version.
  static RpcCall trashTasks({required List<String> taskIds, Map<String, int>? expectedVersions}) =>
      RpcCall('trash_tasks', _args({'p_task_ids': taskIds, 'p_expected_versions': expectedVersions}));

  /// R5 휴지통 복원.
  static RpcCall restoreTasks({required List<String> taskIds, Map<String, int>? expectedVersions}) =>
      RpcCall('restore_tasks', _args({'p_task_ids': taskIds, 'p_expected_versions': expectedVersions}));

  /// R6 영구 삭제 (골라서 / 비우기 / 빈 할 일 정리 / 안내 없는 삭제).
  static RpcCall purgeTasks({
    List<String>? taskIds,
    bool emptyTrash = false,
    bool emptyTaskOnly = false,
    bool skipTrash = false,
  }) =>
      RpcCall('purge_tasks', _args({
        'p_task_ids': taskIds,
        'p_empty_trash': emptyTrash,
        'p_empty_task_only': emptyTaskOnly,
        'p_skip_trash': skipTrash,
      }));

  /// R7 목록 지우기.
  static RpcCall deleteList({required String listId, int? expectedVersion}) =>
      RpcCall('delete_list', _args({'p_list_id': listId, 'p_expected_version': expectedVersion}));

  /// R8 일괄 작업.
  static RpcCall bulkTasks({
    required List<String> taskIds,
    required String op,
    Object? value,
    JsonRow? repeatResults,
  }) =>
      RpcCall('bulk_tasks', _args({
        'p_task_ids': taskIds,
        'p_op': op,
        'p_value': value,
        'p_repeat_results': repeatResults,
      }));

  /// R9 체크리스트 항목 체크 바꾸기.
  static RpcCall setChecklistItemChecked({
    required String itemId,
    required int expectedVersion,
    required bool isChecked,
    int? progress,
    String? taskStatus,
    JsonRow? repeatResult,
  }) =>
      RpcCall('set_checklist_item_checked', _args({
        'p_item_id': itemId,
        'p_expected_version': expectedVersion,
        'p_is_checked': isChecked,
        'p_progress': progress,
        'p_task_status': taskStatus,
        'p_repeat_result': repeatResult,
      }));

  /// R10 체크리스트 모드로 바꾸기. [items] 는 본문을 나눈 항목 목록.
  static RpcCall switchTaskToChecklist({
    required String taskId,
    required int expectedVersion,
    required List<JsonRow> items,
  }) =>
      RpcCall('switch_task_to_checklist', _args({
        'p_task_id': taskId,
        'p_expected_version': expectedVersion,
        'p_items': items,
      }));

  /// R11 집중 기록 저장.
  static RpcCall saveFocusRecord({
    required String id,
    required String type,
    required String startAt,
    required String endAt,
    int pausedMs = 0,
    int? adjustMs,
    String? note,
    List<JsonRow> segments = const [],
    bool discarded = false,
    String? tz,
  }) =>
      RpcCall('save_focus_record', _args({
        'p_id': id,
        'p_type': type,
        'p_start_at': startAt,
        'p_end_at': endAt,
        'p_paused_ms': pausedMs,
        'p_adjust_ms': adjustMs,
        'p_note': note,
        'p_segments': segments,
        'p_discarded': discarded,
        'p_tz': tz,
      }));

  /// R12 태그 이름 바꾸기.
  static RpcCall renameTag({required String name, required String newName}) =>
      RpcCall('rename_tag', _args({'p_name': name, 'p_new_name': newName}));

  /// R12 태그 지우기.
  static RpcCall deleteTag({required String name}) => RpcCall('delete_tag', _args({'p_name': name}));

  /// R13 고정 항목 저장 (목록을 통째로 바꾼다).
  static RpcCall putPins({required List<JsonRow> items}) => RpcCall('put_pins', _args({'p_items': items}));

  /// R14 부모 후보 검색 (읽기 전용).
  static RpcCall searchParentCandidates({String q = '', String? excludeId, int? limit}) =>
      RpcCall('search_parent_candidates', _args({'p_q': q, 'p_exclude_id': excludeId, 'p_limit': limit}));

  /// R15 Pro 사용 바꾸기 (`free`/`pro`).
  static RpcCall setPlan({required String newPlan}) => RpcCall('set_plan', _args({'p_new_plan': newPlan}));
}
