import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

void main() {
  group('00 §8 동기화 정책 상수 (Q31 임시 값)', () {
    test('§8.2 겹침 시간 5초 (명세 「예」)', () => expect(pullOverlapMs, 5000));
    test('§8.1 신호 모으기 300ms (명세 「예」)', () => expect(signalCollectMs, 300));
    test('§8.2 쪽 크기 500 (새로 정함)', () => expect(pullPageSize, 500));
    test('§8.1 재시도 간격 3000ms (새로 정함)', () => expect(syncRetryIntervalMs, 3000));
    test('§5.7 최소 입력 칸의 빈 제목 갈래는 만들지 않음 (Q34 임시)', () => expect(quickInputBlockBlankTitle, isTrue));
  });
}
