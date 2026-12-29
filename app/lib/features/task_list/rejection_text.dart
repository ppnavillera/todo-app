import '../../core/errors/error_codes.dart';
import '../../core/errors/error_messages.dart';
import '../../core/rules/policies/policies.dart';
import '../../data/local/local_store.dart';
import '../reminder/reminder_strings.dart' as reminder_str;

/// 읽어 둔 `plan_limits` Pro 행의 목록당 할 일 한도 (spec §4.1). 아직 못 읽었으면 null — 문구에 숫자를 지어내지 않는다.
Future<int?> proTaskLimitOf(LocalStore store) async {
  final row = await store.getRow('plan_limits', 'pro');
  final value = row?['max_tasks_per_list'];
  return value is num ? value.toInt() : null;
}

/// 읽어 둔 `plan_limits` Pro 행의 할 일당 체크리스트 항목 한도 (spec §4.1). 못 읽었으면 null.
Future<int?> proChecklistLimitOf(LocalStore store) async {
  final value = (await store.getRow('plan_limits', 'pro'))?['max_checklist_items'];
  return value is num ? value.toInt() : null;
}

/// 영구 거절된 쓰기의 화면 문구 (4A-2 권장 수정 4). [code] 는 서버 오류 코드, [table]·[rowId] 는 그 쓰기의 대상이다.
/// 문구 표는 `core/errors/error_messages.dart` 한 곳이고, 이 함수는 표가 필요로 하는 값(Pro 한도, 노트인지)만 로컬에서 읽어 준다.
Future<String> rejectionTextFor(LocalStore store, {required String? code, String? table, String? rowId}) async {
  if (code != null && code.startsWith(reminderLimitCodePrefix)) {
    final pro = (await store.getRow('plan_limits', 'pro'))?['max_reminders'];
    return reminder_str.limitMessage(
      limit: int.parse(code.substring(reminderLimitCodePrefix.length)),
      proLimit: pro is num ? pro.toInt() : reminderLimitFallback.pro,
    );
  }
  final target = rejectedTargetOfTable(table);
  final known = ErrorCode.fromCode(code?.trim());
  int? limit;
  if (known == ErrorCode.limitExceeded && target == RejectedTarget.task) {
    limit = await proTaskLimitOf(store);
  }
  int? checklistLimit;
  if (known == ErrorCode.limitExceeded && target == RejectedTarget.checklistItem) {
    checklistLimit = await proChecklistLimitOf(store);
  }
  var isNote = false;
  if ((known == ErrorCode.listClosed || known == ErrorCode.inTrash) && target == RejectedTarget.task && rowId != null) {
    isNote = (await store.getRow('tasks', rowId))?['kind'] == 'note';
  }
  return serverRejectionText(code, target: target, isNote: isNote, proTaskLimit: limit, proChecklistLimit: checklistLimit);
}
