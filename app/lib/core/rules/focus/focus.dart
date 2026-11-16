/// 집중 — spec.md §5.14.2~§5.14.7. B-flutter.md §2.
///
/// 뽀모도로 상태 전이(§5.14.2)·종료 알림(§5.14.3)·설정(§5.14.4)·기록 저장 판정(§5.14.6)·스톱워치(§5.14.7). 1초 타이머, 알람·알림 채널,
/// 배경음은 만들지 않는다(8단계). 집중 규칙은 시각 기록(주입한 시각 인자)으로 계산하는 순수 판정이다.
library;

export 'end_alert.dart';
export 'focus_segments.dart';
export 'focus_settings.dart';
export 'pomodoro.dart';
export 'pomodoro_save.dart';
export 'stopwatch.dart';
