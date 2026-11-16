/// 집중 설정 — spec.md §5.14.4 [확인].
///
/// 기본값: 집중 25분 · 짧은 휴식 5분 · 긴 휴식 15분 · 긴 휴식 주기 4회마다 · 자동 연속 최대 4 · 하루 목표 4회 · 자동 휴식 시작/자동 다음 집중/화면 켜 두기 꺼짐.
/// 집중 시간이 **5분 미만**으로 저장돼 있으면 「갱신 필요」를 표시하고 5분을 쓴다. 집중 시간 상한은 없다 (`focusDurationMaxMinutes`, [미확인]).
library;

import '../policies/policies.dart';

// §5.14.4 [확인] 집중 시간 하한(분) — 저장값이 이보다 작으면 갱신 필요 (이 숫자는 policies 의 일수와 무관).
const int minFocusMinutes = 5;

const int defaultFocusMinutes = 25;
const int defaultShortBreakMinutes = 5;
const int defaultLongBreakMinutes = 15;
const int defaultLongBreakPeriod = 4;
const int defaultAutoMaxRounds = 4;
const int defaultDailyGoal = 4;

class FocusSettings {
  const FocusSettings({
    this.focusMinutes = defaultFocusMinutes,
    this.shortBreakMinutes = defaultShortBreakMinutes,
    this.longBreakMinutes = defaultLongBreakMinutes,
    this.longBreakPeriod = defaultLongBreakPeriod,
    this.autoMaxRounds = defaultAutoMaxRounds,
    this.dailyGoal = defaultDailyGoal,
    this.autoBreak = false,
    this.autoNextFocus = false,
    this.keepScreenOn = false,
    this.needsUpdate = false,
  });

  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int longBreakPeriod;
  final int autoMaxRounds;
  final int dailyGoal;
  final bool autoBreak;
  final bool autoNextFocus;
  final bool keepScreenOn;

  /// 저장된 집중 시간이 5분 미만이라 「갱신 필요」를 화면에 알려야 하는가.
  final bool needsUpdate;

  /// 저장된 값(없을 수 있음)에서 읽는다. 빈 설정은 기본값. 키: focusMinutes · shortBreakMinutes · longBreakMinutes ·
  /// longBreakPeriod · autoMaxRounds · dailyGoal · autoBreak · autoNextFocus · keepScreenOn.
  factory FocusSettings.fromStored(Map<String, Object?>? stored) {
    int intOf(String key, int fallback) {
      final v = stored?[key];
      return v is int ? v : fallback;
    }

    bool boolOf(String key) => stored?[key] == true;

    var focus = intOf('focusMinutes', defaultFocusMinutes);
    var needsUpdate = false;
    if (focus < minFocusMinutes) {
      needsUpdate = true;
      focus = minFocusMinutes;
    }
    final max = focusDurationMaxMinutes;
    if (max != null && focus > max) {
      focus = max;
    }
    return FocusSettings(
      focusMinutes: focus,
      shortBreakMinutes: intOf('shortBreakMinutes', defaultShortBreakMinutes),
      longBreakMinutes: intOf('longBreakMinutes', defaultLongBreakMinutes),
      longBreakPeriod: intOf('longBreakPeriod', defaultLongBreakPeriod),
      autoMaxRounds: intOf('autoMaxRounds', defaultAutoMaxRounds),
      dailyGoal: intOf('dailyGoal', defaultDailyGoal),
      autoBreak: boolOf('autoBreak'),
      autoNextFocus: boolOf('autoNextFocus'),
      keepScreenOn: boolOf('keepScreenOn'),
      needsUpdate: needsUpdate,
    );
  }
}
