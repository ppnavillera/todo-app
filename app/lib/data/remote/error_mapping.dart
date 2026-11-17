/// 서버·인증 오류 → spec §7.1 오류 코드 (00 §7 「오류 대응」, 00 §6). 순수 Dart (Flutter·Supabase 무의존).
library;

import 'dart:convert';

import '../../core/errors/error_codes.dart';
import 'remote.dart';

/// 트리거·RPC 오류의 코드. 서버는 spec §7.1 코드 문자열을 오류 메시지로 올린다 (스프린트 1).
/// 네트워크 끊김이거나 모르는 문자열이면 null — 네트워크 끊김은 코드가 아니고 재시도 대상이다.
ErrorCode? errorCodeOf(RemoteException e) => e.isNetwork ? null : ErrorCode.fromCode(e.message.trim());

/// `LIMIT_EXCEEDED` 의 `limit`·`attempted` (오류 `details` 의 JSON). 다른 코드이거나 읽을 수 없으면 null.
LimitDetail? limitDetailOf(RemoteException e) =>
    errorCodeOf(e) == ErrorCode.limitExceeded ? LimitDetail.parse(e.details) : null;

/// `VERSION_CONFLICT` 의 `details` 에 담긴 현재 서버 행. 없거나 행 모양이 아니면 null.
/// (R4 `trash_tasks` 는 `to_jsonb(t)` 를 담고, 일반 수정은 클라이언트가 다시 읽은 행을 담는다.)
JsonRow? serverRowOf(RemoteException e) {
  final text = e.details;
  if (text == null || text.isEmpty) {
    return null;
  }
  try {
    final decoded = jsonDecode(text);
    if (decoded is Map && decoded.isNotEmpty) {
      return Map<String, Object?>.from(decoded);
    }
  } on FormatException {
    // JSON 이 아니다
  }
  return null;
}

/// 인증 SDK 오류를 spec §7.3 코드로 바꾼다 (00 §6).
/// - `invalid_credentials` → `INVALID_CREDENTIALS`
/// - 이미 가입된 이메일(`user_already_exists`·`email_exists`) → `EMAIL_TAKEN`
/// - 429·`over_request_rate_limit`·`over_email_send_rate_limit` → `RATE_LIMITED`
/// - 그 밖(네트워크 끊김 포함)은 코드 없음.
ErrorCode? authErrorCodeOf({String? code, int? status}) {
  switch (code) {
    case 'invalid_credentials':
      return ErrorCode.invalidCredentials;
    case 'user_already_exists':
    case 'email_exists':
      return ErrorCode.emailTaken;
    case 'over_request_rate_limit':
    case 'over_email_send_rate_limit':
      return ErrorCode.rateLimited;
  }
  if (status == ErrorCode.rateLimited.httpStatus) {
    return ErrorCode.rateLimited;
  }
  return null;
}

/// PostgREST 오류 코드에서 HTTP 상태를 뽑는다. 서버 오류 함수는 SQLSTATE `PT<상태>` 로 올린다 (스프린트 1).
/// PostgREST 가 SQLSTATE 를 상태로 바꾸는 것 중 쓰기에서 나올 수 있는 것을 같은 값으로 옮긴다
/// (유일·외래 키 위반 409, 검사·널 위반 400, 권한 403). 모르는 코드는 null.
int? statusOfPostgrestCode(String? code) {
  if (code == null) {
    return null;
  }
  if (code.startsWith('PT')) {
    return int.tryParse(code.substring(2));
  }
  if (code.length == 3) {
    final numeric = int.tryParse(code);
    if (numeric != null) {
      return numeric;
    }
  }
  switch (code) {
    case 'PGRST301':
    case 'PGRST303':
      return 401; // 만료되었거나 잘못된 JWT
    case '23505': // 유일 제약 위반 (자연 키가 겹침, Q59)
    case '23503': // 외래 키 위반
      return 409;
    case '23502': // 널 위반
    case '23514': // 검사 제약 위반
      return 400;
    case '42501': // 행 단위 보안 위반
      return 403;
  }
  return null;
}

/// 유일 제약 위반 SQLSTATE (자연 키 충돌, Q59).
const String uniqueViolationCode = '23505';
