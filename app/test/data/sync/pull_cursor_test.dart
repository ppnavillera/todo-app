// 이 파일은 VM 과 Chrome 둘 다에서 돈다 (drift·dart:io 를 가져오지 않는 순수 Dart, 마이크로초 정수 계산).
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/sync/timestamps.dart';

void main() {
  // 서버(PostgREST)가 주는 모양: 마이크로초, +00:00, 끝의 0 은 생략될 수 있다.
  const t = '2026-11-10T09:00:10.123401+00:00';

  group('00 §8.2-1 커서와 겹침 시간 (U6) — 마이크로초 정수 계산', () {
    test('§8.2 시각 문자열을 마이크로초까지 파싱한다 (같은 밀리초의 다른 마이크로초를 구분)', () {
      final a = parseTimestampMicros('2026-11-10T09:00:00.123401+00:00');
      final b = parseTimestampMicros('2026-11-10T09:00:00.123402+00:00');
      expect(b - a, 1);
      expect(compareTimestamps('2026-11-10T09:00:00.123401+00:00', '2026-11-10T09:00:00.123402Z'), lessThan(0));
    });

    test('§8.2 소수 자릿수·시간대 표기가 달라도 같은 시각은 같다 (소수 생략 가능, +09:00 반영)', () {
      expect(parseTimestampMicros('2026-11-10T09:00:00+00:00'), parseTimestampMicros('2026-11-10T09:00:00.000000Z'));
      expect(parseTimestampMicros('2026-11-10T09:00:00.5+00:00'), parseTimestampMicros('2026-11-10T09:00:00.500000Z'));
      expect(parseTimestampMicros('2026-11-10T18:00:00+09:00'), parseTimestampMicros('2026-11-10T09:00:00Z'));
    });

    test('§8.2 마이크로초 정수를 소수 6자리 문자열로 되돌려도 값이 그대로다', () {
      final micros = parseTimestampMicros(t);
      expect(formatTimestampMicros(micros), '2026-11-10T09:00:10.123401Z');
      expect(parseTimestampMicros(formatTimestampMicros(micros)), micros);
    });

    test('§8.2 U6 읽기 하한은 커서 − 겹침 시간(상수 5초)이고 마이크로초가 그대로다', () {
      expect(pullOverlapMs, 5000, reason: '하한은 policies 상수에서 온다');
      expect(pullLowerBound(t, overlapMs: pullOverlapMs), '2026-11-10T09:00:05.123401Z');
    });

    test('§8.2 U6 커서가 없으면(처음) 하한이 없어 전부 읽는다', () {
      expect(pullLowerBound(null, overlapMs: pullOverlapMs), isNull);
    });

    test('§8.2 U6 엄격한 > : T−4.999초는 범위 안, T−5초와 T−6초는 범위 밖', () {
      final cursor = parseTimestampMicros(t);
      final lower = parseTimestampMicros(pullLowerBound(t, overlapMs: pullOverlapMs)!);
      bool inRange(int microsBeforeCursor) => cursor - microsBeforeCursor > lower;
      expect(inRange(4999000), isTrue, reason: 'T−4.999초는 받는다');
      expect(inRange(5000000), isFalse, reason: 'T−5초는 요청 범위 밖(엄격 >)');
      expect(inRange(6000000), isFalse, reason: 'T−6초는 요청 범위 밖');
      expect(inRange(3000000), isTrue, reason: '커밋이 늦어 T−3초인 행도 받는다');
    });

    test('§8.2 U6 하한 계산은 밀리초 경계를 넘어도 마이크로초가 정확하다', () {
      // 같은 밀리초 안의 마이크로초가 하한에 그대로 반영되어야 한다 (웹 DateTime 은 밀리초까지라서 정수로 센다).
      expect(pullLowerBound('2026-11-10T09:00:10.000001+00:00', overlapMs: 5000), '2026-11-10T09:00:05.000001Z');
      expect(pullLowerBound('2026-11-10T09:00:04.999999+00:00', overlapMs: 5000), '2026-11-10T08:59:59.999999Z');
    });

    test('§8.2 U6 커서는 받은 행 중 가장 큰 changed_at 이고 줄어들지 않는다', () {
      expect(advanceCursor(null, ['2026-11-10T09:00:01.000002+00:00', '2026-11-10T09:00:01.000003+00:00']),
          '2026-11-10T09:00:01.000003+00:00');
      expect(advanceCursor('2026-11-10T09:00:09.000000+00:00', ['2026-11-10T09:00:01.000000+00:00']),
          '2026-11-10T09:00:09.000000+00:00');
      expect(advanceCursor('2026-11-10T09:00:09.000000+00:00', <String>[]), '2026-11-10T09:00:09.000000+00:00');
      expect(advanceCursor(null, <String>[]), isNull);
    });

    test('§8.2 U6 같은 밀리초에서 마이크로초만 다른 커서도 구분해 앞으로만 간다', () {
      expect(advanceCursor('2026-11-10T09:00:00.123401+00:00', ['2026-11-10T09:00:00.123402+00:00']),
          '2026-11-10T09:00:00.123402+00:00');
      expect(advanceCursor('2026-11-10T09:00:00.123402+00:00', ['2026-11-10T09:00:00.123401+00:00']),
          '2026-11-10T09:00:00.123402+00:00');
    });

    test('§8.2 모양이 다른 시각 문자열은 FormatException', () {
      expect(() => parseTimestampMicros('어제'), throwsFormatException);
    });
  });
}
