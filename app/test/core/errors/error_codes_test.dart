import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_codes.dart';

void main() {
  group('§7.1 §7.3 §7.5 오류 코드', () {
    test('§7.1 §7.3 §7.5 열거형 15개와 HTTP 상태 (400·401·403·403·403·404·409·422·422·422·422·429·409·401·409)', () {
      expect(ErrorCode.values.length, 15);
      expect([for (final e in ErrorCode.values) e.httpStatus], [400, 401, 403, 403, 403, 404, 409, 422, 422, 422, 422, 429, 409, 401, 409]);
      expect([for (final e in ErrorCode.values) e.code], [
        'VALIDATION', 'UNAUTHORIZED', 'LIST_CLOSED', 'IN_TRASH', 'PRO_REQUIRED', 'NOT_FOUND', 'VERSION_CONFLICT',
        'LIMIT_EXCEEDED', 'DEPTH_EXCEEDED', 'INVALID_STATUS_CHANGE', 'FOCUS_TOO_SHORT', 'RATE_LIMITED',
        'EMAIL_TAKEN', 'INVALID_CREDENTIALS', 'CANNOT_DELETE_INBOX',
      ]);
    });

    test('§7.1 코드 문자열 → 열거형, 모르는 문자열은 오류 없이 null(알 수 없음)', () {
      expect(ErrorCode.fromCode('LIMIT_EXCEEDED'), ErrorCode.limitExceeded);
      expect(ErrorCode.fromCode('EMAIL_TAKEN'), ErrorCode.emailTaken);
      expect(ErrorCode.fromCode('SOMETHING_ELSE'), isNull);
      expect(ErrorCode.fromCode(null), isNull);
      expect(ErrorCode.fromCode('limit_exceeded'), isNull);
    });

    test('§7.1 Q23 VALIDATION 의 HTTP 상태는 표대로 400 (본문 422 와 어긋남)', () {
      expect(ErrorCode.validation.httpStatus, 400);
    });

    test('§7.1 LIMIT_EXCEEDED detail 에서 limit·attempted 를 읽는다 (00 §7)', () {
      final d = LimitDetail.parse('{"limit":99,"attempted":100}');
      expect(d?.limit, 99);
      expect(d?.attempted, 100);
      expect(LimitDetail.parse('{"limit":99}'), isNull);
      expect(LimitDetail.parse('not json'), isNull);
      expect(LimitDetail.parse(null), isNull);
    });

    test('§7.1 Q28 쓰기 대기열의 영구 오류 코드는 모두 열거형에 있다 (permanentErrorCodes 불변)', () {
      expect(permanentErrorCodes.length, 9);
      for (final c in permanentErrorCodes) {
        expect(ErrorCode.fromCode(c), isNotNull, reason: c);
      }
      expect(permanentErrorStatuses, [400, 403, 404, 409, 422]);
    });
  });
}
