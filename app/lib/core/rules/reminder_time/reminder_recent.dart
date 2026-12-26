/// 최근 사용 알림 (§5.10.2, `user_settings.data.recentReminders`, D-75) — 시간 지정·종일을 따로 둔다.
library;

import 'reminder_time.dart';

/// 알림을 [before] 에서 [after] 로 저장한 뒤의 최근 목록. 새로 고른 것 가운데 고정 프리셋이 아닌 것만 앞에 넣는다
/// (프리셋은 늘 목록에 있어 「최근 사용」에 보이지 않는다). 최대 [recentReminderMax] 개. 바뀌지 않으면 [recent] 그대로.
List<String> recentRemindersAfter(
  List<String> recent, {
  required List<String> before,
  required List<String> after,
  required bool isAllDay,
}) {
  final presets = [
    for (final text in isAllDay ? allDayPresetTriggers : timedPresetTriggers)
      ReminderTrigger.parse(text),
  ];
  final added = <String>[];
  for (final text in after) {
    final trigger = ReminderTrigger.parse(text);
    bool same(String other) => ReminderTrigger.parse(other).sameAs(trigger);
    if (!presets.any(trigger.sameAs) && !before.any(same)) {
      added.add(text);
    }
  }
  if (added.isEmpty) {
    return recent;
  }
  final result = [...added];
  for (final text in recent) {
    final trigger = ReminderTrigger.parse(text);
    if (!result.any((r) => ReminderTrigger.parse(r).sameAs(trigger))) {
      result.add(text);
    }
  }
  return result.take(recentReminderMax).toList();
}
