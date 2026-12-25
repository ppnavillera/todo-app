/// 알림 표현 — spec.md §5.10.1 [확인].
///
/// 알림 하나는 기준 시각에서 얼마나 떨어져 있는지(오프셋)를 담는다: 방향(이전/이후), 년·월·주·일·시·분·초(각각 없을 수 있음),
/// 기준(시작/끝). 저장 형식은 iCalendar TRIGGER 문자열이다 (`TRIGGER:-PT5M`, `TRIGGER:-P1DT9H`, `TRIGGER;RELATED=END:-PT30M`).
library;

class ReminderTrigger {
  const ReminderTrigger({
    this.before = false,
    this.years,
    this.months,
    this.weeks,
    this.days,
    this.hours,
    this.minutes,
    this.seconds,
    this.relatedEnd = false,
    this.explicitStart = false,
  });

  /// 이전 방향인가 (`-`).
  final bool before;
  final int? years;
  final int? months;
  final int? weeks;
  final int? days;
  final int? hours;
  final int? minutes;
  final int? seconds;

  /// 끝 기준 (`RELATED=END`).
  final bool relatedEnd;

  /// 시작을 명시 (`RELATED=START`).
  final bool explicitStart;

  /// 정시 = `TRIGGER:PT0S` (이후 방향, 0초) [확인].
  static const ReminderTrigger onTime = ReminderTrigger(seconds: 0);

  /// 읽는다. 대소문자를 가리지 않는다. 형식이 틀리면 「정시」로 처리한다. 숫자 칸이 비었거나 숫자가 아니면 그 단위는 없음, `"0"` 은 0.
  static ReminderTrigger parse(String? text) {
    final t = (text ?? '').trim().toUpperCase();
    final head = RegExp(
      r'^TRIGGER(?:;RELATED=(END|START))?:(-)?P(.*)$',
    ).firstMatch(t);
    if (head == null) {
      return onTime;
    }
    final related = head.group(1);
    final before = head.group(2) != null;
    final body = head.group(3)!;
    final values = <String, int?>{};
    var inTime = false;
    var number = '';
    for (var i = 0; i < body.length; i++) {
      final ch = body[i];
      if (ch == 'T') {
        if (inTime || number.isNotEmpty) return onTime;
        inTime = true;
        continue;
      }
      if ('YMWDHS'.contains(ch)) {
        final key = inTime ? 'T$ch' : ch;
        if (!const {'Y', 'M', 'W', 'D', 'TH', 'TM', 'TS'}.contains(key) ||
            values.containsKey(key)) {
          return onTime; // 모르는 단위 글자: 형식이 틀림
        }
        values[key] = int.tryParse(number); // 비었거나 숫자가 아니면 null → 그 단위는 없음
        number = '';
        continue;
      }
      number += ch;
    }
    if (number.isNotEmpty) {
      return onTime; // 단위 글자 없이 끝남
    }
    return ReminderTrigger(
      before: before,
      years: values['Y'],
      months: values['M'],
      weeks: values['W'],
      days: values['D'],
      hours: values['TH'],
      minutes: values['TM'],
      seconds: values['TS'],
      relatedEnd: related == 'END',
      explicitStart: related == 'START',
    );
  }

  /// `TRIGGER…` 문자열. 끝 기준이면 `TRIGGER;RELATED=END:`, 시작을 명시하면 `TRIGGER;RELATED=START:`, 아니면 `TRIGGER:`.
  /// 이전이면 `-`, 그다음 `P` + 년(Y)·월(M)·주(W)·일(D), 시·분·초가 하나라도 있으면 `T` + 시(H)·분(M)·초(S).
  /// 아무 단위도 없으면 `PT0S`.
  String format() {
    final prefix = relatedEnd
        ? 'TRIGGER;RELATED=END:'
        : (explicitStart ? 'TRIGGER;RELATED=START:' : 'TRIGGER:');
    final date =
        '${_u(years, 'Y')}${_u(months, 'M')}${_u(weeks, 'W')}${_u(days, 'D')}';
    final time = '${_u(hours, 'H')}${_u(minutes, 'M')}${_u(seconds, 'S')}';
    if (date.isEmpty && time.isEmpty) {
      return '$prefix${before ? '-' : ''}PT0S';
    }
    return '$prefix${before ? '-' : ''}P$date${time.isEmpty ? '' : 'T$time'}';
  }

  static String _u(int? v, String unit) => v == null ? '' : '$v$unit';

  /// 년 = 365일, 월 = 30일, 주 = 7일로 근사한 밀리초 (부호 포함). 알림 선택 목록에서 기존 알림과 프리셋을 같은 것으로 맞출 때(식별)와
  /// 사용자 알림의 자리를 정할 때(결17) 쓴다. 알림 시각 계산과 선택 결과의 정렬에는 쓰지 않는다 (§5.10.3,
  /// `approxMillisUsedForSorting`). 계획은 ID 를 계산한 시각으로 정하고, 펼칠 구간을 어림할 때만 이 값을 쓴다.
  int get approxMillis {
    const day = 86400000;
    final total =
        (years ?? 0) * 365 * day +
        (months ?? 0) * 30 * day + // 월 = 30일 근사 — §5.10.3 [확인], policies 값과 무관
        (weeks ?? 0) * 7 * day +
        (days ?? 0) * day +
        (hours ?? 0) * 3600000 +
        (minutes ?? 0) * 60000 +
        (seconds ?? 0) * 1000;
    return before ? -total : total;
  }

  /// 같은 알림인가 (근사 밀리초와 기준이 같으면 같다).
  bool sameAs(ReminderTrigger other) =>
      approxMillis == other.approxMillis && relatedEnd == other.relatedEnd;

  @override
  bool operator ==(Object other) =>
      other is ReminderTrigger && other.format() == format();

  @override
  int get hashCode => format().hashCode;

  @override
  String toString() => format();
}
