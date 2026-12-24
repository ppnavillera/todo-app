/// 보내기 실패의 분류 (00 §8.3, 3C 계약 3절). 순수 Dart — 원격 호출도 저장소 쓰기도 하지 않는다.
library;

import '../../core/errors/error_codes.dart';
import '../../core/rules/policies/policies.dart';
import '../local/local_store.dart';
import '../remote/remote.dart';

/// 보내기가 실패한 쓰기를 어떻게 할지.
enum WriteFailure {
  /// 멈추고 잠시 뒤 처음부터 다시 보낸다 (끊김·로그인 만료·429·5xx).
  resend,

  /// 이번 회차만 넘긴다: 이 쓰기와 거기에 기대는 쓰기를 두고 나머지를 보낸다. 거절인지 알 수 없는 오류.
  skip,

  /// 서버가 거절했다. 세션을 확인하고 한 번 더 보내 같은 오류일 때만 거절로 다룬다.
  reject,
}

/// [e] 를 분류한다.
WriteFailure classifyWriteFailure(RemoteException e) {
  if (e.isNetwork) {
    return WriteFailure.resend;
  }
  final status = e.status;
  final code = e.code ?? '';
  if ((status != null && resendErrorStatuses.contains(status)) ||
      resendErrorCodes.contains(code)) {
    return WriteFailure.resend;
  }
  final message = e.message.trim();
  if (status != null &&
      permanentErrorStatuses.contains(status) &&
      permanentErrorCodes.contains(message)) {
    return WriteFailure.reject;
  }
  if (code == '42501') {
    // 권한 설정 자체가 없다는 답은 세션이나 서버 설정 문제일 수 있다: 되돌리지 않는다.
    return message.contains('permission denied')
        ? WriteFailure.skip
        : WriteFailure.reject;
  }
  if (rejectingSqlStates.contains(code) ||
      (code.length == 5 && code.startsWith('22'))) {
    return WriteFailure.reject;
  }
  return WriteFailure.skip;
}

/// 다른 행을 가리키는 열 이름. 대기열의 `rowIds` 에는 대부분 들어 있지 않다.
const List<String> _referenceColumns = [
  'list_id',
  'parent_id',
  'group_id',
  'task_id',
  'record_id',
];

/// [entry] 가 쓰거나 가리키는 ID. 건너뛴 쓰기에 기대는 뒤 쓰기를 고를 때 쓴다 (`rowIds` 와 겹치면 함께 건너뛴다).
/// RPC 인자는 문자열을 모두 모은다 (ID 가 아닌 값이 섞여도 행 ID 와 겹치지 않는다).
Set<String> referencedIds(QueueEntry entry) {
  final ids = <String>{...entry.rowIds};
  void addAll(Object? value) {
    if (value is String) {
      ids.add(value);
    } else if (value is List) {
      value.forEach(addAll);
    } else if (value is Map) {
      value.values.forEach(addAll);
    }
  }

  void columns(Object? row) {
    if (row is Map) {
      for (final column in _referenceColumns) {
        addAll(row[column]);
      }
    }
  }

  final payload = entry.payload;
  switch (entry.kind) {
    case queueInsertTask:
      columns(payload);
    case queueInsertRow:
      columns(payload['row']);
    case queueUpdateRow:
      columns(payload['changes']);
    case queueRpc:
      addAll(payload['args']);
    case queueTrashTasks:
      addAll(payload['task_ids']);
    case queueUpsertRows:
      final rows = payload['rows'];
      if (rows is List) {
        rows.forEach(columns);
      }
  }
  return ids;
}
