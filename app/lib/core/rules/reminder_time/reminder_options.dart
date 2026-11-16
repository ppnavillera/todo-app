/// 알림 선택 목록 — spec.md §5.10.2 [확인].
///
/// 구성 순서: 머리 → 고정 프리셋 5개 → (시간 지정이고 설정이 켜지면) 끝 기준 정시 항목 → (조건부) 끝 기준 항목 1개 →
/// 머리 → 할 일의 기존 사용자 알림 → 머리 → 최근 사용 최대 2개.
library;

import '../policies/policies.dart';
import 'trigger.dart';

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

  /// 머리 항목은 `preset`·`existing`·`recent`, 그 밖은 화면 문구 키 (문구는 화면 몫).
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

/// 종일 할 일의 「n일 전 오전 9시」: 이전 방향, 일 = n−1, 시 = 15. n=0 → +9시간, n=1 → −15시간, n=2 → −1일 15시간 [확인] (산술).
ReminderTrigger allDayDaysBefore(int n) {
  if (n <= 0) {
    return const ReminderTrigger(hours: 9);
  }
  return ReminderTrigger(before: true, days: n == 1 ? null : n - 1, hours: 15);
}

/// 알림 선택 목록을 만든다.
///
/// - [existing]: 할 일에 이미 있는 알림(TRIGGER 문자열). 프리셋과 같으면(근사 밀리초 식별) 프리셋 자리에 체크하고 사용자 알림 칸에 다시 내지 않는다.
/// - [recent]: 최근 사용 알림 (종일·시간 지정 목록을 따로 쓴다). 이미 목록에 있는 것은 뺀다. 최대 2개.
/// - 2·3번의 설정 두 개는 policies 갈래 [미확인].
List<ReminderOption> buildReminderOptions({
  required bool isAllDay,
  required DateTime? start,
  required DateTime? due,
  List<String> existing = const [],
  List<String> recent = const [],
  bool endAnchorOnTimeSetting = reminderOptionsEndAnchorOnTimeSetting,
  bool forbidEndAnchorSetting = reminderOptionsForbidEndAnchorSetting,
  bool allDayEndAnchorByListCondition = allDayEndAnchorItemByListCondition,
}) {
  final options = <ReminderOption>[
    const ReminderOption(ReminderOptionKind.head, label: 'preset'),
  ];
  final existingTriggers = [for (final e in existing) ReminderTrigger.parse(e)];
  final matched = List<bool>.filled(existingTriggers.length, false);

  for (final text in isAllDay ? allDayPresetTriggers : timedPresetTriggers) {
    final trigger = ReminderTrigger.parse(text);
    var checked = false;
    for (var i = 0; i < existingTriggers.length; i++) {
      if (existingTriggers[i].sameAs(trigger)) {
        matched[i] = true;
        checked = true;
      }
    }
    options.add(
      ReminderOption(
        ReminderOptionKind.preset,
        trigger: trigger,
        checked: checked,
      ),
    );
  }

  ReminderOption endOption(ReminderOptionKind kind, ReminderTrigger trigger) {
    var checked = false;
    for (var i = 0; i < existingTriggers.length; i++) {
      if (existingTriggers[i].sameAs(trigger)) {
        matched[i] = true;
        checked = true;
      }
    }
    return ReminderOption(kind, trigger: trigger, checked: checked);
  }

  // 2. 시간 지정 일정이고 설정이 켜지면 끝 기준 정시 항목.
  if (!isAllDay && endAnchorOnTimeSetting) {
    options.add(
      endOption(
        ReminderOptionKind.endAnchorOnTime,
        const ReminderTrigger(seconds: 0, relatedEnd: true),
      ),
    );
  }
  // 3. (Q52 임시 처리: 시간 지정의 끝 기준 항목은 정시, 종일은 +9시간) 마감일이 있고, 마감 ≠ 시작이고, 아직 끝 기준 항목이 없고, 별도 금지 설정이 꺼져 있으면 끝 기준 항목 1개.
  //    종일이면 「끝 기준 +9시간」이고, 종일 길이가 정확히 하루면 넣지 않는다.
  final hasEndAnchorItem = options.any((o) => o.trigger?.relatedEnd ?? false);
  if (due != null &&
      due != start &&
      !hasEndAnchorItem &&
      !forbidEndAnchorSetting) {
    final oneDay =
        isAllDay &&
        start != null &&
        due.difference(start) == const Duration(days: 1);
    if (!oneDay) {
      final trigger = isAllDay
          ? const ReminderTrigger(hours: 9, relatedEnd: true)
          : const ReminderTrigger(seconds: 0, relatedEnd: true);
      options.add(endOption(ReminderOptionKind.endAnchor, trigger));
    }
  }
  // 4. 머리 → 할 일에 이미 있는 사용자 알림 (프리셋·끝 기준 항목과 같은 것은 뺀다).
  final custom = [
    for (var i = 0; i < existingTriggers.length; i++)
      if (!matched[i]) existingTriggers[i],
  ];
  if (custom.isNotEmpty) {
    options.add(
      const ReminderOption(ReminderOptionKind.head, label: 'existing'),
    );
    for (final t in custom) {
      options.add(
        ReminderOption(ReminderOptionKind.existing, trigger: t, checked: true),
      );
    }
  }
  // 5. 머리 → 최근 사용 알림 최대 2개. 이미 목록에 있는 것은 뺀다.
  final recentItems = <ReminderTrigger>[];
  for (final text in recent) {
    final t = ReminderTrigger.parse(text);
    final already =
        options.any((o) => o.trigger?.sameAs(t) ?? false) ||
        recentItems.any((r) => r.sameAs(t));
    if (!already) {
      recentItems.add(t);
    }
    if (recentItems.length == 2) {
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
