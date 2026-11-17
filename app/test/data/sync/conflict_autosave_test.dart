import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/sync/conflict.dart';

/// 00 §8.3 「자동 저장 중인 제목·본문은 예외로 내 값을 다시 적용한다」 (순수 Dart — VM·Chrome). sync-contract U2, ITEM-105 (A28).
void main() {
  group('00 §8.3 U2 자동 저장 예외', () {
    test('§8.3 U2 다른 기기가 title 을 B 로 바꾼 사이 내가 autosave 로 C 를 쳤다 → 내 값 C 를 다시 적용하고 안내 없음', () {
      final server = {'title': 'B', 'version': 6};
      final result = resolveFieldConflict(base: {'title': 'A'}, mine: {'title': 'C'}, server: server, autosave: true);
      expect(result.resend, {'title': 'C'});
      expect(result.notice, isFalse);
      expect(result.localRow(server)['title'], 'C');
    });

    test('§8.3 U2 같은 수정이 autosave 가 아니면 서버 값 B + 안내 (U1)', () {
      final server = {'title': 'B', 'version': 6};
      final result = resolveFieldConflict(base: {'title': 'A'}, mine: {'title': 'C'}, server: server);
      expect(result.resend, isEmpty);
      expect(result.notice, isTrue);
      expect(result.localRow(server)['title'], 'B');
    });

    test('§8.3 U2 content 도 같다 (autosave 이면 내 본문, 아니면 서버 본문 + 안내)', () {
      final server = {'content': '서버 본문'};
      final auto = resolveFieldConflict(base: {'content': ''}, mine: {'content': '내 본문'}, server: server, autosave: true);
      expect(auto.resend, {'content': '내 본문'});
      expect(auto.notice, isFalse);
      final manual = resolveFieldConflict(base: {'content': ''}, mine: {'content': '내 본문'}, server: server);
      expect(manual.notice, isTrue);
    });

    test('§8.3 U2 예외는 제목·본문에만 적용된다: autosave 수정에 섞인 다른 필드는 같은 필드 충돌이면 서버 값 + 안내', () {
      final result = resolveFieldConflict(
        base: {'title': 'A', 'priority': 0},
        mine: {'title': 'C', 'priority': 1},
        server: {'title': 'B', 'priority': 3},
        autosave: true,
      );
      expect(result.resend, {'title': 'C'});
      expect(result.serverWins, {'priority'});
      expect(result.notice, isTrue);
    });
  });
}
