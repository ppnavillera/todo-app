import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/focus/focus.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

void main() {
  group('§5.14.4 집중 설정 [확인]', () {
    test('§5.14.4 빈 설정은 기본값: 집중 25분 · 짧은 휴식 5분 · 긴 휴식 15분 · 주기 4 · 자동 연속 최대 4 · 하루 목표 4 · 꺼짐 3개', () {
      final s = FocusSettings.fromStored(null);
      expect([s.focusMinutes, s.shortBreakMinutes, s.longBreakMinutes, s.longBreakPeriod, s.autoMaxRounds, s.dailyGoal],
          [25, 5, 15, 4, 4, 4]);
      expect([s.autoBreak, s.autoNextFocus, s.keepScreenOn, s.needsUpdate], [false, false, false, false]);
      expect(FocusSettings.fromStored(const {}).focusMinutes, 25);
    });

    test('§5.14.4 저장된 값은 그대로 읽는다', () {
      final s = FocusSettings.fromStored(const {'focusMinutes': 50, 'autoBreak': true, 'dailyGoal': 8});
      expect([s.focusMinutes, s.autoBreak, s.dailyGoal, s.needsUpdate], [50, true, 8, false]);
    });

    test('§5.14.4 저장 집중 시간이 5분 미만이면 「갱신 필요」 표시 + 5분을 쓴다 (3분 → 5분)', () {
      final s = FocusSettings.fromStored(const {'focusMinutes': 3});
      expect(s.focusMinutes, 5);
      expect(s.needsUpdate, isTrue);
      expect(FocusSettings.fromStored(const {'focusMinutes': 5}).needsUpdate, isFalse);
    });

    test('§5.14.4 [미확인] 집중 시간 상한은 없다 (focusDurationMaxMinutes null) — 아주 큰 값도 그대로', () {
      expect(focusDurationMaxMinutes, isNull);
      expect(FocusSettings.fromStored(const {'focusMinutes': 100000}).focusMinutes, 100000);
    });
  });
}
