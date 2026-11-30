import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/realtime_system.dart';

/// 00 §8.1 구독 신호 — 서버의 postgres 변경 구독 확인(`system` 메시지) 해석 (3B 검수 1회차 필수 수정 1). 순수 함수라 VM·Chrome 둘 다.
void main() {
  group('00 §8.1 구독 신호: postgres 변경 구독 확인 메시지', () {
    test('00 §8.1 검수 1회차에 잡힌 프레임 그대로(status ok, extension postgres_changes) → 확인', () {
      expect(
        isPostgresChangesReady({
          'message': 'Subscribed to PostgreSQL',
          'status': 'ok',
          'extension': 'postgres_changes',
          'channel': 'sync-signals',
        }),
        isTrue,
      );
    });

    test('00 §8.1 문구는 보지 않는다: 다른 message 여도 status ok·extension postgres_changes 면 확인', () {
      expect(isPostgresChangesReady({'message': '', 'status': 'ok', 'extension': 'postgres_changes'}), isTrue);
    });

    test('00 §8.1 status 가 error 면 확인이 아니다 (SDK 가 채널 오류로 따로 알린다)', () {
      expect(
        isPostgresChangesReady({
          'message': '{:error, "Unable to subscribe to changes with given parameters"}',
          'status': 'error',
          'extension': 'postgres_changes',
          'channel': 'sync-signals',
        }),
        isFalse,
      );
    });

    test('00 §8.1 다른 extension(system 의 복제 연결 알림 등)은 확인이 아니다', () {
      expect(
        isPostgresChangesReady({'message': 'Replication connection established', 'status': 'ok', 'extension': 'system'}),
        isFalse,
      );
      expect(isPostgresChangesReady({'status': 'ok'}), isFalse);
    });

    test('00 §8.1 Map 이 아닌 값·null 은 확인이 아니다', () {
      expect(isPostgresChangesReady(null), isFalse);
      expect(isPostgresChangesReady('Subscribed to PostgreSQL'), isFalse);
      expect(isPostgresChangesReady(const ['ok', 'postgres_changes']), isFalse);
    });
  });
}
