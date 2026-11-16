/// 종료 알림 판정 — spec.md §5.14.3 [확인] (집중 종료 / 휴식 종료로 갈 때).
library;

import 'package:timezone/timezone.dart' as tz;

import '../time/wall_clock.dart';

// §5.14.3 [확인] 복원 중에 알리는 시각 범위: 06시 이상 23시 미만 (policies 값과 무관).
const int _alertFromHour = 6;
const int _alertUntilHour = 23;

enum AlertKind { focusEnd, breakEnd }

/// 알릴지 판정한다.
/// - 시작하지 않은 집중(시작 시각 없음)이면 알리지 않는다.
/// - 알리는 조건: (복원 중이 아님 또는 지금이 06시 이상 23시 미만) **그리고** 상태가 실제로 바뀜. 「지금」의 시각은 기기 시간대 기준.
/// - 같은 집중을 두 번 알리지 않는다: 마지막으로 알린 집중 ID 와 같으면 알리지 않는다 (집중 종료와 휴식 종료를 따로).
bool shouldAlertEnd({
  required bool started,
  required bool restoring,
  required DateTime now,
  required tz.Location deviceZone,
  required bool stateChanged,
  required String focusId,
  String? lastAlertedId,
}) {
  if (!started || !stateChanged || focusId == lastAlertedId) {
    return false;
  }
  if (!restoring) {
    return true;
  }
  final hour = wallOf(now, deviceZone).hour;
  return hour >= _alertFromHour && hour < _alertUntilHour;
}

/// 집중 종료·휴식 종료를 따로 마지막으로 알린 집중 ID 를 기억하는 값.
class EndAlertLog {
  const EndAlertLog({this.lastFocusEnd, this.lastBreakEnd});

  final String? lastFocusEnd;
  final String? lastBreakEnd;

  String? last(AlertKind kind) =>
      kind == AlertKind.focusEnd ? lastFocusEnd : lastBreakEnd;

  EndAlertLog recorded(AlertKind kind, String focusId) =>
      kind == AlertKind.focusEnd
      ? EndAlertLog(lastFocusEnd: focusId, lastBreakEnd: lastBreakEnd)
      : EndAlertLog(lastFocusEnd: lastFocusEnd, lastBreakEnd: focusId);
}
