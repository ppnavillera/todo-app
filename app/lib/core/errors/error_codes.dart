/// spec §7.1 오류 코드 문자열. 서버(트리거·RPC)는 이 문자열을 오류 메시지로 올린다 (00 §7 「오류 대응」).
library;

/// 쓰기 대기열이 「영구 오류」로 보는 코드 (Q28 임시 처리). HTTP 상태가 아래 [permanentErrorStatuses] 이면서
/// 오류 메시지가 이 문자열일 때만 영구 오류다. 그 밖의 모든 것은 일시 오류로 두고 다시 시도한다.
const List<String> permanentErrorCodes = [
  'VALIDATION',
  'IN_TRASH',
  'LIST_CLOSED',
  'NOT_FOUND',
  'VERSION_CONFLICT',
  'LIMIT_EXCEEDED',
  'DEPTH_EXCEEDED',
  'INVALID_STATUS_CHANGE',
  'CANNOT_DELETE_INBOX',
];

/// spec §7.1 표에서 위 코드가 붙는 HTTP 상태 (400·403·404·409·422).
const List<int> permanentErrorStatuses = [400, 403, 404, 409, 422];
