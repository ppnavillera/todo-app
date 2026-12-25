/// 알림 선택 창에서 고르는 중인 값 — spec.md §5.10.1(개수 한도)·§5.10.2. 저장하지 않고 값만 바꾼다.
///
/// 손대지 않은 알림은 저장돼 있던 문자열 그대로 돌려준다 (`-PT60M` 이 프리셋 「1시간 일찍」에 체크돼도 바꿔 쓰지 않는다).
library;

import 'reminder_time.dart';

class ReminderSelection {
  ReminderSelection(List<String> current)
    : this._(current, const [], List.unmodifiable(current));

  const ReminderSelection._(this.current, this.added, this.selected);

  /// 창을 열 때의 알림.
  final List<String> current;

  /// 창에서 「사용자 설정」으로 새로 만든 알림 (체크를 풀어도 목록에 남는다).
  final List<String> added;

  /// 지금 체크된 알림.
  final List<String> selected;

  /// 목록에 줄이 있어야 하는 알림 ([buildReminderOptions] 의 `existing` 으로 넘긴다).
  List<String> get known => [...current, ...added];

  bool isChecked(ReminderTrigger trigger) =>
      selected.any((s) => ReminderTrigger.parse(s).sameAs(trigger));

  /// 체크를 바꾼다. 새로 체크하는데 이미 [limit] 개면 null (한도 안내).
  ReminderSelection? toggled(ReminderTrigger trigger, {required int limit}) {
    if (isChecked(trigger)) {
      return ReminderSelection._(current, added, [
        for (final s in selected)
          if (!ReminderTrigger.parse(s).sameAs(trigger)) s,
      ]);
    }
    if (selected.length >= limit) {
      return null;
    }
    final same = [
      for (final s in known)
        if (ReminderTrigger.parse(s).sameAs(trigger)) s,
    ];
    return ReminderSelection._(current, added, [
      ...selected,
      same.isEmpty ? trigger.format() : same.first,
    ]);
  }

  /// 「사용자 설정」에서 만든 알림을 체크해 넣는다. 이미 체크돼 있으면 그대로, 한도에 닿았으면 null.
  ReminderSelection? withCustom(ReminderTrigger trigger, {required int limit}) {
    if (isChecked(trigger)) {
      return this;
    }
    final next = toggled(trigger, limit: limit);
    if (next == null) {
      return null;
    }
    final isKnown = known.any((s) => ReminderTrigger.parse(s).sameAs(trigger));
    return isKnown
        ? next
        : ReminderSelection._(current, [
            ...added,
            trigger.format(),
          ], next.selected);
  }

  /// 「없음」.
  ReminderSelection cleared() => ReminderSelection._(current, added, const []);

  /// 열 때와 다른가 (순서는 보지 않는다).
  bool get changed {
    final rest = [...current];
    for (final s in selected) {
      if (!rest.remove(s)) {
        return true;
      }
    }
    return rest.isNotEmpty;
  }

  /// 「확인」의 결과. [options] 는 [known] 으로 만든 목록이다. 바꾸지 않았으면 [current] 그대로, 바꿨으면 목록에 놓인 순서대로다.
  /// 바꾼 결과가 [limit] 개를 넘으면 null (한도 안내). 바꾸지 않았으면 넘어도 그대로 돌려준다 — 서버 T3 는 `reminders` 가
  /// 바뀔 때만 한도를 본다.
  List<String>? confirmed(List<ReminderOption> options, {required int limit}) {
    if (!changed) {
      return current;
    }
    final rest = [...selected];
    final ordered = <String>[];
    for (final option in options) {
      final trigger = option.trigger;
      if (trigger == null) {
        continue;
      }
      bool same(String s) => ReminderTrigger.parse(s).sameAs(trigger);
      ordered.addAll(rest.where(same));
      rest.removeWhere(same);
    }
    ordered.addAll(rest);
    return ordered.length > limit ? null : ordered;
  }
}
