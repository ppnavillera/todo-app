/// 알림 선택 목록 — spec.md §5.10.2 [확인].
///
/// 구성 순서: 머리 → 고정 프리셋 5개 (할 일의 사용자 알림은 프리셋 사이의 시간 순 자리에 체크해 넣는다 [확인: 원본 화면])
/// → (§5.10.4 조건일 때만) 끝 기준 항목 → 끝 기준 사용자 알림 → 머리 → 최근 사용 최대 2개.
library;

import '../policies/policies.dart';
import 'reminder_time.dart';

enum ReminderOptionKind {
  head,
  preset,
  endAnchorOnTime,
  endAnchor,
  existing,
  recent,
}

class ReminderOption {
  const ReminderOption(
    this.kind, {
    this.trigger,
    this.label,
    this.checked = false,
  });

  final ReminderOptionKind kind;
  final ReminderTrigger? trigger;

  /// 머리 항목의 이름 `preset`·`recent` (화면 문구는 화면 몫).
  final String? label;
  final bool checked;

  ReminderOption withChecked(bool value) =>
      ReminderOption(kind, trigger: trigger, label: label, checked: value);
}

/// 시간 지정 프리셋 5개 (웹 문구: 정각에 / 5분 일찍 / 30분 일찍 / 1시간 일찍 / 하루 일찍) [확인: 웹 기준].
const List<String> timedPresetTriggers = [
  'TRIGGER:PT0S',
  'TRIGGER:-PT5M',
  'TRIGGER:-PT30M',
  'TRIGGER:-PT1H',
  'TRIGGER:-P1D',
];

/// 종일 프리셋 5개: 당일 09:00 · 1일 전 · 2일 전 · 3일 전 · 7일 전 09:00 (산술 `PT9H`·`-PT15H`·`-P1DT15H`·`-P2DT15H`·`-P6DT15H`).
final List<String> allDayPresetTriggers = [
  for (final n in const [0, 1, 2, 3, 7]) allDayDaysBefore(n).format(),
];

/// 최근 사용 알림은 최대 2개 (§5.10.2 [확인]).
const int recentReminderMax = 2;

/// 종일 할 일의 「n일 전 오전 9시」: 이전 방향, 일 = n−1, 시 = 15. n=0 → +9시간, n=1 → −15시간, n=2 → −1일 15시간 [확인] (산술).
ReminderTrigger allDayDaysBefore(int n) {
  if (n <= 0) {
    return const ReminderTrigger(hours: 9);
  }
  return ReminderTrigger(before: true, days: n == 1 ? null : n - 1, hours: 15);
}

/// 알림 선택 목록을 만든다.
///
/// - [existing]: 할 일에 이미 있는 알림(TRIGGER 문자열). 프리셋·끝 기준 항목과 같으면(근사 밀리초 식별) 그 자리에 체크하고,
///   아니면 프리셋 사이의 시간 순 자리에 체크해 넣는다. 끝 기준인 것은 끝 기준 항목 뒤에 둔다.
/// - [recent]: 최근 사용 알림 (종일·시간 지정 목록을 따로 쓴다). 이미 목록에 있는 것은 뺀다. 최대 2개.
/// - 끝 기준 항목과 끝 기준 최근 알림은 §5.10.4 조건([endAnchorAllowed])일 때만 보인다 (새로 정함).
/// - 2·3번의 설정 두 개는 policies 갈래 [미확인].
List<ReminderOption> buildReminderOptions({
  required bool isAllDay,
  required DateTime? start,
  required DateTime? due,
  List<String> existing = const [],
  List<String> recent = const [],
  bool endAnchorOnTimeSetting = reminderOptionsEndAnchorOnTimeSetting,
  bool forbidEndAnchorSetting = reminderOptionsForbidEndAnchorSetting,
}) {
  final existingTriggers = [for (final e in existing) ReminderTrigger.parse(e)];
  final matched = List<bool>.filled(existingTriggers.length, false);

  ReminderOption item(ReminderOptionKind kind, ReminderTrigger trigger) {
    var checked = false;
    for (var i = 0; i < existingTriggers.length; i++) {
      if (existingTriggers[i].sameAs(trigger)) {
        matched[i] = true;
        checked = true;
      }
    }
    return ReminderOption(kind, trigger: trigger, checked: checked);
  }

  final presets = [
    for (final text in isAllDay ? allDayPresetTriggers : timedPresetTriggers)
      item(ReminderOptionKind.preset, ReminderTrigger.parse(text)),
  ];

  // 2·3. 끝 기준 항목. 시간 지정의 끝 기준 항목은 정시(Q52 임시 처리).
  ReminderOption? endLine;
  final endAllowed = endAnchorAllowed(
    start: start,
    due: due,
    isAllDay: isAllDay,
  );
  if (endAllowed) {
    const atEnd = ReminderTrigger(seconds: 0, relatedEnd: true);
    if (endAnchorOnTimeSetting) {
      endLine = item(ReminderOptionKind.endAnchorOnTime, atEnd);
    } else if (!forbidEndAnchorSetting) {
      endLine = item(ReminderOptionKind.endAnchor, atEnd);
    }
  }

  // 4. 사용자 알림. 같은 것이 두 번 있으면 한 줄만. 늦게 울리는 것이 위(프리셋의 순서와 같다).
  final custom = <ReminderTrigger>[];
  for (var i = 0; i < existingTriggers.length; i++) {
    final t = existingTriggers[i];
    if (!matched[i] && !custom.any(t.sameAs)) {
      custom.add(t);
    }
  }
  custom.sort((a, b) => b.approxMillis.compareTo(a.approxMillis));
  ReminderOption customItem(ReminderTrigger t) =>
      ReminderOption(ReminderOptionKind.existing, trigger: t, checked: true);

  final options = <ReminderOption>[
    const ReminderOption(ReminderOptionKind.head, label: 'preset'),
  ];
  final startCustom = [
    for (final t in custom)
      if (!t.relatedEnd) t,
  ];
  var next = 0;
  for (final preset in presets) {
    while (next < startCustom.length &&
        startCustom[next].approxMillis > preset.trigger!.approxMillis) {
      options.add(customItem(startCustom[next++]));
    }
    options.add(preset);
  }
  options.addAll(startCustom.skip(next).map(customItem));
  if (endLine != null) {
    options.add(endLine);
  }
  options.addAll([
    for (final t in custom)
      if (t.relatedEnd) customItem(t),
  ]);

  // 5. 머리 → 최근 사용 알림 최대 2개. 이미 목록에 있는 것은 뺀다.
  final recentItems = <ReminderTrigger>[];
  for (final text in recent) {
    final t = ReminderTrigger.parse(text);
    final already =
        options.any((o) => o.trigger?.sameAs(t) ?? false) ||
        recentItems.any(t.sameAs);
    if (!already && (endAllowed || !t.relatedEnd)) {
      recentItems.add(t);
    }
    if (recentItems.length == recentReminderMax) {
      break;
    }
  }
  if (recentItems.isNotEmpty) {
    options.add(const ReminderOption(ReminderOptionKind.head, label: 'recent'));
    for (final t in recentItems) {
      options.add(ReminderOption(ReminderOptionKind.recent, trigger: t));
    }
  }
  return options;
}

/// 선택 결과 (§5.10.2 「선택 결과를 만들 때 고르지 않은 항목은 빼고 정렬한다 [확인]」). 고르지 않은 항목(과 머리)을 뺀다.
/// 「정렬한다」의 기준은 명세에 없어(Q43) 정렬하지 않고 목록(구성) 순서를 그대로 유지한다.
List<ReminderTrigger> selectedReminders(List<ReminderOption> options) => [
  for (final o in options)
    if (o.kind != ReminderOptionKind.head && o.checked && o.trigger != null)
      o.trigger!,
];
