/// 미루기 프리셋 라벨과 상대 시간 표기 — spec.md §5.6 [확인].
library;

/// 입력에서 숫자만 뽑아 **분**으로 읽고 라벨에 대응시킨다. 부호는 라벨에 반영되지 않는다(−10 도 「10분」).
/// 입력이 `-1` 이면 「사용자 지정」 라벨(연기). 표에 없는 숫자는 1일(1440분) 라벨. 라벨 문구는 원본 그대로이며
/// 한국어 기기에서도 영어로 보인다 [확인: 보조 도구(apktool)].
const Map<int, String> _labelByMinutes = {
  10: 'Postpone 10 mins',
  30: 'Postpone 30 mins',
  60: 'Postpone 1 hour',
  120: 'Postpone 2 hours',
  180: 'Postpone 3 hours',
  1440: 'Postpone 1 day',
  2880: 'Postpone 2 days',
  4320: 'Postpone 3 days',
  10080: 'Postpone 1 week',
  43200: 'Postpone 1 month',
};

/// 사용자 지정(−1)의 라벨 (§5.6 「연기」).
const String postponeCustomLabel = '연기';

String postponeLabel(String input) {
  final trimmed = input.trim();
  if (trimmed == '-1' || trimmed == '−1') {
    return postponeCustomLabel;
  }
  final digits = RegExp(r'\d+').allMatches(trimmed).map((m) => m.group(0)!).join();
  final minutes = digits.isEmpty ? null : int.tryParse(digits);
  return _labelByMinutes[minutes] ?? _labelByMinutes[1440]!;
}

/// 상대 시간 「부호 + 값 + 단위」 (예 `+10M`). 읽고 다시 쓰면 같다.
class RelativeTime {
  const RelativeTime(this.sign, this.value, this.unit);

  /// `+` 또는 `-`.
  final String sign;
  final int value;

  /// 단위 글자 (`M` = 분).
  final String unit;

  static final RegExp _pattern = RegExp(r'^([+-])(\d+)([A-Za-z]+)$');

  /// 읽는다. 형식이 아니면 null.
  static RelativeTime? tryParse(String text) {
    final m = _pattern.firstMatch(text.trim());
    if (m == null) {
      return null;
    }
    return RelativeTime(m.group(1)!, int.parse(m.group(2)!), m.group(3)!);
  }

  String format() => '$sign$value$unit';

  /// 분 단위로 환산 (단위가 `M` 일 때만. 그 밖의 단위는 명세에 없어 null).
  int? get minutes => unit == 'M' ? (sign == '-' ? -value : value) : null;
}
