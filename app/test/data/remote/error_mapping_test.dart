import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_codes.dart';
import 'package:todo_app/data/remote/error_mapping.dart';
import 'package:todo_app/data/remote/remote.dart';

/// 00 §7 「오류 대응」·00 §6·spec §7.1: 서버·인증 오류 → 코드 (순수 Dart, VM·Chrome 둘 다).
void main() {
  group('spec §7.1 · 00 §7 오류 대응: 코드 문자열 15개가 각각 ErrorCode 가 된다', () {
    const codes = {
      'VALIDATION': ErrorCode.validation,
      'UNAUTHORIZED': ErrorCode.unauthorized,
      'LIST_CLOSED': ErrorCode.listClosed,
      'IN_TRASH': ErrorCode.inTrash,
      'PRO_REQUIRED': ErrorCode.proRequired,
      'NOT_FOUND': ErrorCode.notFound,
      'VERSION_CONFLICT': ErrorCode.versionConflict,
      'LIMIT_EXCEEDED': ErrorCode.limitExceeded,
      'DEPTH_EXCEEDED': ErrorCode.depthExceeded,
      'INVALID_STATUS_CHANGE': ErrorCode.invalidStatusChange,
      'FOCUS_TOO_SHORT': ErrorCode.focusTooShort,
      'RATE_LIMITED': ErrorCode.rateLimited,
      'EMAIL_TAKEN': ErrorCode.emailTaken,
      'INVALID_CREDENTIALS': ErrorCode.invalidCredentials,
      'CANNOT_DELETE_INBOX': ErrorCode.cannotDeleteInbox,
    };
    for (final entry in codes.entries) {
      test('spec §7.1 ${entry.key} → ${entry.value}', () {
        final e = ErrorCode.fromCode(entry.key);
        expect(e, entry.value);
        expect(errorCodeOf(RemoteException(status: e!.httpStatus, message: entry.key)), entry.value);
        // 서버는 메시지 앞뒤에 공백을 붙일 수 있다.
        expect(errorCodeOf(RemoteException(status: e.httpStatus, message: ' ${entry.key}\n')), entry.value);
      });
    }

    test('spec §7.1 모르는 문자열은 코드 없음이다 (오류 없이)', () {
      expect(errorCodeOf(const RemoteException(status: 400, message: 'invalid input syntax')), isNull);
      expect(errorCodeOf(const RemoteException(message: '')), isNull);
      expect(ErrorCode.fromCode(null), isNull);
    });

    test('00 §7 네트워크 끊김은 코드가 아니다 (재시도 대상)', () {
      expect(errorCodeOf(const RemoteException.network()), isNull);
      expect(errorCodeOf(const RemoteException(message: 'VALIDATION', isNetwork: true)), isNull);
    });
  });

  group('00 §7 LIMIT_EXCEEDED 의 details (Q23)', () {
    test('00 §7 details 의 limit·attempted 를 읽는다', () {
      final e = RemoteException(status: 422, message: 'LIMIT_EXCEEDED', details: '{"limit":9,"attempted":9}');
      final detail = limitDetailOf(e)!;
      expect([detail.limit, detail.attempted], [9, 9]);
    });

    test('00 §7 다른 코드이거나 details 가 없거나 JSON 이 아니면 null', () {
      expect(limitDetailOf(const RemoteException(status: 422, message: 'LIMIT_EXCEEDED')), isNull);
      expect(limitDetailOf(const RemoteException(status: 422, message: 'LIMIT_EXCEEDED', details: 'oops')), isNull);
      expect(limitDetailOf(const RemoteException(status: 409, message: 'VERSION_CONFLICT', details: '{"limit":1,"attempted":2}')), isNull);
    });
  });

  group('00 §5.1 §7 VERSION_CONFLICT 의 details = 현재 서버 행', () {
    test('00 §5.1 details JSON 객체를 행으로 읽는다', () {
      final e = RemoteException(status: 409, message: 'VERSION_CONFLICT', details: '{"id":"t1","version":4,"title":"서버"}');
      expect(serverRowOf(e), {'id': 't1', 'version': 4, 'title': '서버'});
    });

    test('00 §5.1 details 가 없거나 비었거나 JSON 객체가 아니면 null (다시 읽어야 한다)', () {
      expect(serverRowOf(const RemoteException(status: 409, message: 'VERSION_CONFLICT')), isNull);
      expect(serverRowOf(const RemoteException(status: 409, message: 'VERSION_CONFLICT', details: '{}')), isNull);
      expect(serverRowOf(const RemoteException(status: 409, message: 'VERSION_CONFLICT', details: '[1]')), isNull);
      expect(serverRowOf(const RemoteException(status: 409, message: 'VERSION_CONFLICT', details: 'x')), isNull);
    });
  });

  group('00 §6 인증 SDK 오류 → 코드', () {
    test('00 §6 invalid_credentials → INVALID_CREDENTIALS', () {
      expect(authErrorCodeOf(code: 'invalid_credentials', status: 400), ErrorCode.invalidCredentials);
    });

    test('00 §6 user_already_exists·email_exists → EMAIL_TAKEN', () {
      expect(authErrorCodeOf(code: 'user_already_exists', status: 422), ErrorCode.emailTaken);
      expect(authErrorCodeOf(code: 'email_exists', status: 422), ErrorCode.emailTaken);
    });

    test('00 §6 429·over_request_rate_limit·over_email_send_rate_limit → RATE_LIMITED', () {
      expect(authErrorCodeOf(status: 429), ErrorCode.rateLimited);
      expect(authErrorCodeOf(code: 'over_request_rate_limit', status: 429), ErrorCode.rateLimited);
      expect(authErrorCodeOf(code: 'over_email_send_rate_limit'), ErrorCode.rateLimited);
    });

    test('00 §6 그 밖(네트워크 끊김 포함)은 코드 없음', () {
      expect(authErrorCodeOf(), isNull);
      expect(authErrorCodeOf(code: 'weak_password', status: 422), isNull);
      expect(authErrorCodeOf(status: 500), isNull);
    });
  });

  group('00 §7 PostgREST 오류 코드 → HTTP 상태 (Q28·Q59)', () {
    test('00 §7 서버 오류 함수의 PT<상태> 코드는 그 상태다', () {
      expect(statusOfPostgrestCode('PT400'), 400);
      expect(statusOfPostgrestCode('PT404'), 404);
      expect(statusOfPostgrestCode('PT409'), 409);
      expect(statusOfPostgrestCode('PT422'), 422);
    });

    test('00 §7 상태 숫자 문자열(JSON 이 아닌 응답)은 그 숫자이고, PGRST301 은 401, 42501 은 403', () {
      expect(statusOfPostgrestCode('404'), 404);
      expect(statusOfPostgrestCode('PGRST301'), 401);
      expect(statusOfPostgrestCode('PGRST303'), 401);
      expect(statusOfPostgrestCode('42501'), 403);
    });

    test('Q59 유일 제약 위반 SQLSTATE 23505 는 HTTP 상태로 오해하지 않고 409 다', () {
      expect(statusOfPostgrestCode(uniqueViolationCode), 409);
      expect(statusOfPostgrestCode('23503'), 409);
      expect(statusOfPostgrestCode('23514'), 400);
    });

    test('00 §7 모르는 코드나 null 은 상태 없음', () {
      expect(statusOfPostgrestCode(null), isNull);
      expect(statusOfPostgrestCode('XX000'), isNull);
    });
  });
}
