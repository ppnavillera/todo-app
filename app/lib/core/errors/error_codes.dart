/// spec §7.1 오류 코드 문자열. 서버(트리거·RPC)는 이 문자열을 오류 메시지로 올린다 (00 §7 「오류 대응」).
library;

import 'dart:convert';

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

/// spec §7.1 오류 코드 12개 + §7.3 `EMAIL_TAKEN`·`INVALID_CREDENTIALS` + §7.5 `CANNOT_DELETE_INBOX` (모두 [확인]).
///
/// HTTP 상태는 §7.1 표 그대로다. `VALIDATION` 은 §7.6·§7.10 본문의 422 와 어긋나지만 표대로 400 (Q23 임시 처리).
enum ErrorCode {
  validation('VALIDATION', 400),
  unauthorized('UNAUTHORIZED', 401),
  listClosed('LIST_CLOSED', 403),
  inTrash('IN_TRASH', 403),
  proRequired('PRO_REQUIRED', 403),
  notFound('NOT_FOUND', 404),
  versionConflict('VERSION_CONFLICT', 409),
  limitExceeded('LIMIT_EXCEEDED', 422),
  depthExceeded('DEPTH_EXCEEDED', 422),
  invalidStatusChange('INVALID_STATUS_CHANGE', 422),
  focusTooShort('FOCUS_TOO_SHORT', 422),
  rateLimited('RATE_LIMITED', 429),
  emailTaken('EMAIL_TAKEN', 409),
  invalidCredentials('INVALID_CREDENTIALS', 401),
  cannotDeleteInbox('CANNOT_DELETE_INBOX', 409);

  const ErrorCode(this.code, this.httpStatus);

  /// 서버가 오류 메시지로 올리는 문자열 (00 §7 「오류 대응」).
  final String code;

  /// spec §7.1·§7.3·§7.5 의 HTTP 상태.
  final int httpStatus;

  /// 코드 문자열 → 열거형. 모르는 문자열(null 포함)은 null (「알 수 없음」, 오류 없이).
  static ErrorCode? fromCode(String? text) {
    if (text == null) {
      return null;
    }
    for (final e in values) {
      if (e.code == text) {
        return e;
      }
    }
    return null;
  }
}

/// 알림 수 한도(T3)의 `LIMIT_EXCEEDED` 를 안내·대기열에 남길 때 쓰는 앱 안의 코드 (Q258). 뒤에 그때의 한도를 붙인다.
/// 서버는 할 일 수 한도(T5)에도 같은 코드를 써서 `limit` 값으로만 가릴 수 있다.
const String reminderLimitCodePrefix = 'REMINDER_LIMIT:';

/// `LIMIT_EXCEEDED` 의 detail (JSON 문자열, 00 §7·Q23): `{"limit":99,"attempted":99}`.
class LimitDetail {
  const LimitDetail({required this.limit, required this.attempted});

  final int limit;
  final int attempted;

  /// detail 에서 `limit`·`attempted` 를 읽는다. JSON 이 아니거나 두 값이 정수가 아니면 null.
  static LimitDetail? parse(String? detail) {
    if (detail == null) {
      return null;
    }
    try {
      final v = jsonDecode(detail);
      if (v is Map && v['limit'] is num && v['attempted'] is num) {
        return LimitDetail(limit: (v['limit'] as num).toInt(), attempted: (v['attempted'] as num).toInt());
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
