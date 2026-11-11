/// 서버 시각 문자열(`changed_at` 등)을 마이크로초 정수로 다루는 순수 Dart 보조 코드 (00 §8.2).
///
/// 서버는 마이크로초까지 쓰고 웹의 `DateTime` 은 밀리초까지라서, 커서와 쪽 경계 값은 `DateTime` 으로
/// 바꾸지 않고 서버가 준 문자열로 보관·전송한다. 하한 계산(−겹침 시간)과 크기 비교만 이 정수로 한다.
/// drift·Flutter 를 가져오지 않아 Chrome(웹)에서도 같은 결과가 나온다.
library;

final RegExp _timestamp = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,6})\d*)?(Z|z|[+-]\d{2}(?::?\d{2})?)?$',
);

/// 시각 문자열을 UTC 기준 epoch 마이크로초로 바꾼다. 시간대 표시가 없으면 UTC 로 본다.
/// 모양이 다르면 [FormatException].
int parseTimestampMicros(String text) {
  final m = _timestamp.firstMatch(text.trim());
  if (m == null) {
    throw FormatException('시각 형식이 아닙니다', text);
  }
  final millis = DateTime.utc(
    int.parse(m[1]!),
    int.parse(m[2]!),
    int.parse(m[3]!),
    int.parse(m[4]!),
    int.parse(m[5]!),
    int.parse(m[6]!),
  ).millisecondsSinceEpoch;
  final fraction = (m[7] ?? '').padRight(6, '0');
  final micros = fraction.isEmpty ? 0 : int.parse(fraction);
  var offsetMinutes = 0;
  final zone = m[8];
  if (zone != null && zone.length > 1 && zone != 'Z' && zone != 'z') {
    final sign = zone.startsWith('-') ? -1 : 1;
    final digits = zone.substring(1).replaceAll(':', '');
    final hours = int.parse(digits.substring(0, 2));
    final minutes = digits.length >= 4 ? int.parse(digits.substring(2, 4)) : 0;
    offsetMinutes = sign * (hours * 60 + minutes);
  }
  return millis * 1000 + micros - offsetMinutes * 60 * 1000000;
}

/// 마이크로초 정수를 `2026-11-10T12:00:00.123401Z` 모양(UTC, 소수 6자리)으로 바꾼다.
String formatTimestampMicros(int micros) {
  final millis = (micros / 1000).floor();
  final rest = micros - millis * 1000;
  final dt = DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  String two(int v) => v.toString().padLeft(2, '0');
  final fraction = (dt.millisecond * 1000 + rest).toString().padLeft(6, '0');
  final year = dt.year.toString().padLeft(4, '0');
  return '$year-${two(dt.month)}-${two(dt.day)}T${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}.${fraction}Z';
}

/// 두 시각 문자열의 크기 비교 (마이크로초까지).
int compareTimestamps(String a, String b) => parseTimestampMicros(a).compareTo(parseTimestampMicros(b));

/// 읽기 하한: `changed_at > 커서 − 겹침 시간` 에서 오른쪽 값. 커서가 없으면(처음) null = 전부 읽는다 (00 §8.2-1·2).
String? pullLowerBound(String? cursor, {required int overlapMs}) {
  if (cursor == null) {
    return null;
  }
  return formatTimestampMicros(parseTimestampMicros(cursor) - overlapMs * 1000);
}

/// 커서 갱신: 받은 시각 문자열 중 가장 큰 것. 현재 커서보다 작거나 같으면 커서를 줄이지 않는다.
String? advanceCursor(String? current, Iterable<String> received) {
  var best = current;
  for (final value in received) {
    if (best == null || compareTimestamps(value, best) > 0) {
      best = value;
    }
  }
  return best;
}
