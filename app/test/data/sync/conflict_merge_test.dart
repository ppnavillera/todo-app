import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/sync/conflict.dart';

/// 00 §8.3 version 충돌 병합 (순수 Dart — VM·Chrome 둘 다). sync-contract U1·U3, ITEM-104 (A26·A27).
void main() {
  group('00 §8.3 U3 다른 필드: 서버가 안 바꾼 필드는 내 값을 다시 적용한다 (A26)', () {
    test('§8.3 U3 기기 1 은 title 가→나, 서버는 priority 0→3 으로 먼저 바꿨다 → title 나 + priority 3, 안내 없음', () {
      final server = {'id': 't1', 'version': 4, 'title': '가', 'priority': 3};
      final result = resolveFieldConflict(base: {'title': '가'}, mine: {'title': '나'}, server: server);
      expect(result.resend, {'title': '나'});
      expect(result.notice, isFalse);
      expect(result.serverWins, isEmpty);
      expect(result.localRow(server), {'id': 't1', 'version': 4, 'title': '나', 'priority': 3});
    });

    test('§8.3 U3 내가 바꾼 필드가 여럿이고 서버가 그중 안 바꾼 것만 다시 적용된다', () {
      final server = {'title': '가', 'content': '서버 본문'};
      final result = resolveFieldConflict(
        base: {'title': '가', 'content': '옛 본문'},
        mine: {'title': '나', 'content': '내 본문'},
        server: server,
      );
      expect(result.resend, {'title': '나'});
      expect(result.serverWins, {'content'});
      expect(result.notice, isTrue);
    });
  });

  group('00 §8.3 U1 같은 필드: 서버 값을 두고 「다른 기기에서 바뀜」 안내 (A27)', () {
    test('§8.3 U1 내 priority 0→1, 서버 0→3 → 서버 값 3 을 두고 안내하며 그 필드는 다시 보내지 않는다', () {
      final server = {'version': 5, 'priority': 3};
      final result = resolveFieldConflict(base: {'priority': 0}, mine: {'priority': 1}, server: server);
      expect(result.resend, isEmpty, reason: '서버 값을 두는 갈래에서 다시 보내지 않는다');
      expect(result.serverWins, {'priority'});
      expect(result.notice, isTrue);
      expect(result.localRow(server)['priority'], 3);
    });

    test('§8.3 Q60 (2) 내 priority 0→3, 서버도 0→3 → 같은 값이라 안내 없이 끝난다', () {
      final result = resolveFieldConflict(base: {'priority': 0}, mine: {'priority': 3}, server: {'priority': 3});
      expect(result.resend, isEmpty);
      expect(result.notice, isFalse);
    });
  });

  group('00 §8.3 배열·객체 값은 안의 값으로 비교한다', () {
    test('§8.3 tags 목록이 같으면 같은 값이다 (서버가 안 바꿨다)', () {
      final result = resolveFieldConflict(
        base: {
          'tags': ['a', 'b'],
        },
        mine: {
          'tags': ['a', 'c'],
        },
        server: {
          'tags': ['a', 'b'],
        },
      );
      expect(result.resend, {
        'tags': ['a', 'c'],
      });
    });

    test('§8.3 deepEquals: 목록·객체·숫자·null', () {
      expect(deepEquals([1, 2], [1, 2]), isTrue);
      expect(deepEquals([1, 2], [2, 1]), isFalse);
      expect(deepEquals({'a': 1}, {'a': 1}), isTrue);
      expect(deepEquals({'a': 1}, {'a': 1, 'b': 2}), isFalse);
      expect(deepEquals(null, null), isTrue);
      expect(deepEquals(null, 0), isFalse);
      expect(deepEquals(1, 1.0), isTrue);
    });
  });
}
