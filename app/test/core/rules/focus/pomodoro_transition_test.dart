import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/rules/focus/focus.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

void main() {
  group('§5.14.2 뽀모도로 상태 전이 [확인]', () {
    test('§5.14.2 상태 값 0~6: 대기 · 집중 진행 · 일시정지 · 집중 종료 대기 · 긴 휴식 · 짧은 휴식 · 휴식 종료', () {
      expect([for (final s in PomoState.values) s.value], [0, 1, 2, 3, 4, 5, 6]);
    });

    test('§5.14.2 사건 표: 시작 · 일시정지 · 다시 시작 · 시간이 다 됨 · 휴식 시작 · 자동 연속 한도 · 휴식 끝 · 종료·포기 · 미리 완료', () {
      expect(nextPomoState(PomoState.idle, PomoEvent.start), PomoState.focusing);
      expect(nextPomoState(PomoState.focusing, PomoEvent.pause), PomoState.paused);
      expect(nextPomoState(PomoState.paused, PomoEvent.resume), PomoState.focusing);
      expect(nextPomoState(PomoState.focusing, PomoEvent.timeUp), PomoState.focusEndWait);
      expect(nextPomoState(PomoState.focusEndWait, PomoEvent.startBreak, longBreak: true), PomoState.longBreak);
      expect(nextPomoState(PomoState.focusEndWait, PomoEvent.startBreak), PomoState.shortBreak);
      expect(nextPomoState(PomoState.focusEndWait, PomoEvent.autoLimit), PomoState.idle);
      expect(nextPomoState(PomoState.shortBreak, PomoEvent.breakEnd), PomoState.breakEnded);
      expect(nextPomoState(PomoState.longBreak, PomoEvent.breakEnd), PomoState.breakEnded);
      expect(nextPomoState(PomoState.paused, PomoEvent.earlyComplete), PomoState.focusEndWait);
      for (final s in PomoState.values) {
        expect(nextPomoState(s, PomoEvent.end), PomoState.idle);
      }
    });

    test('§5.14.2 일어날 수 없는 사건은 null (대기에서 일시정지 등)', () {
      expect(nextPomoState(PomoState.idle, PomoEvent.pause), isNull);
      expect(nextPomoState(PomoState.focusing, PomoEvent.start), isNull);
      expect(nextPomoState(PomoState.idle, PomoEvent.breakEnd), isNull);
    });

    test('§5.14.2 가짜 시계로 대기 → 집중 → 일시정지 → 집중 → 종료 대기 → 휴식 → 휴식 종료 → 대기', () {
      final clock = FakeClock(DateTime.utc(2026, 10, 21, 9));
      var state = PomoState.idle;
      final segments = <FocusSegment>[];
      state = nextPomoState(state, PomoEvent.start)!;
      segments.add(FocusSegment(kind: SegmentKind.focus, start: clock.now(), count: 1));
      clock.advance(const Duration(minutes: 10));
      state = nextPomoState(state, PomoEvent.pause)!;
      segments[0] = FocusSegment(kind: SegmentKind.focus, start: segments[0].start, end: clock.now(), count: 1);
      segments.add(FocusSegment(kind: SegmentKind.pause, start: clock.now()));
      clock.advance(const Duration(minutes: 2));
      state = nextPomoState(state, PomoEvent.resume)!;
      segments[1] = FocusSegment(kind: SegmentKind.pause, start: segments[1].start, end: clock.now());
      segments.add(FocusSegment(kind: SegmentKind.focus, start: clock.now()));
      clock.advance(const Duration(minutes: 15));
      state = nextPomoState(state, PomoEvent.timeUp)!;
      expect(state, PomoState.focusEndWait);
      expect(focusSum(segments, clock.now()), const Duration(minutes: 25));
      state = nextPomoState(state, PomoEvent.startBreak)!;
      expect(state, PomoState.shortBreak);
      state = nextPomoState(state, PomoEvent.breakEnd)!;
      expect(state, PomoState.breakEnded);
      state = nextPomoState(state, PomoEvent.end)!;
      expect(state, PomoState.idle);
    });

    test('§5.14.2 [추정] 휴식 끝 → 휴식 종료 정책은 breakEndToBreakFinishedAsGuessed (기본 true)', () {
      expect(breakEndToBreakFinishedAsGuessed, isTrue);
    });
  });

  group('§5.14.2 긴 휴식과 회차 세기', () {
    test('§5.14.2 긴 휴식은 (회차 mod 긴 휴식 주기) = 0: 주기 4 → 4·8·12번째 집중 뒤', () {
      for (var r = 1; r <= 12; r++) {
        expect(isLongBreak(r, 4), r == 4 || r == 8 || r == 12, reason: '$r번째');
      }
    });

    test('§5.14.2 종료 대기 1번: 회차 = (마지막 구간의 횟수, 없으면 1) + 누적 횟수 — 구간이 없을 때와 있을 때', () {
      expect(roundNumber(lastSegmentCount: null, accumulated: 0), 1);
      expect(roundNumber(lastSegmentCount: null, accumulated: 3), 4);
      expect(roundNumber(lastSegmentCount: 2, accumulated: 1), 3);
    });
  });

  group('§5.14.2 집중 종료 대기에 들어갈 때 자동 전환 (3번 갈래 전부)', () {
    EndWaitDecision decide({bool autoBreak = true, bool autoNext = false, bool restoring = false, int round = 1, int max = 4, int period = 4}) =>
        decideOnFocusEndWait(
            round: round, autoBreak: autoBreak, autoNextFocus: autoNext, restoring: restoring, autoMaxRounds: max, longBreakPeriod: period);

    test('§5.14.2 자동 휴식 시작이 꺼져 있으면 상태를 유지한다', () {
      expect(decide(autoBreak: false).outcome, EndWaitOutcome.stayWaiting);
    });

    test('§5.14.2 복원 중이면 자동 휴식 시작이 켜져 있어도 상태를 유지한다', () {
      expect(decide(restoring: true).outcome, EndWaitOutcome.stayWaiting);
    });

    test('§5.14.2 자동 휴식 켜짐 + 복원 아님 + 자동 다음 집중 꺼짐 → 휴식 (회차가 최대 이상이어도)', () {
      expect(decide(autoNext: false, round: 9).outcome, EndWaitOutcome.startBreak);
    });

    test('§5.14.2 자동 휴식 켜짐 + 자동 다음 집중 켜짐 + 회차 < 최대 → 휴식 (4회차는 긴 휴식)', () {
      expect(decide(autoNext: true, round: 3).outcome, EndWaitOutcome.startBreak);
      expect(decide(autoNext: true, round: 3).longBreak, isFalse);
    });

    test('§5.14.2 자동 휴식 켜짐 + 자동 다음 집중 켜짐 + 회차 ≥ 최대 → 휴식 없이 대기', () {
      expect(decide(autoNext: true, round: 4).outcome, EndWaitOutcome.backToIdle);
      expect(decide(autoNext: true, round: 5).outcome, EndWaitOutcome.backToIdle);
    });

    test('§5.14.2 휴식이 긴지 짧은지는 회차로 정한다 (주기 4, 4회차 → 긴 휴식)', () {
      expect(decide(autoNext: false, round: 4).longBreak, isTrue);
      expect(decide(autoNext: false, round: 5).longBreak, isFalse);
    });
  });

  group('§5.14.2 4번 집중 종료 대기를 떠날 때 누적 회차 초기화 (Q40 (4))', () {
    final base = DateTime.utc(2026, 10, 21, 12);

    test('§5.14.2 마지막 휴식 구간 시작과 지금이 1시간 넘게 차이 나면 초기화한다 (1시간 1초)', () {
      expect(shouldResetAccumulated(lastBreakStart: base, now: base.add(const Duration(hours: 1, seconds: 1))), isTrue);
    });

    test('§5.14.2 정확히 1시간은 초기화하지 않는다', () {
      expect(shouldResetAccumulated(lastBreakStart: base, now: base.add(const Duration(hours: 1))), isFalse);
    });

    test('§5.14.2 Q40 (4) 기준 시각(휴식 구간)이 없으면 초기화하지 않는다', () {
      expect(shouldResetAccumulated(lastBreakStart: null, now: base), isFalse);
    });

    test('§5.14.2 기준 시각은 구간 목록을 뒤에서부터 보아 처음 나오는 짧은·긴 휴식 구간의 시작', () {
      final segs = [
        FocusSegment(kind: SegmentKind.shortBreak, start: DateTime.utc(2026, 10, 21, 9)),
        FocusSegment(kind: SegmentKind.longBreak, start: DateTime.utc(2026, 10, 21, 10)),
        FocusSegment(kind: SegmentKind.focus, start: DateTime.utc(2026, 10, 21, 11)),
      ];
      expect(lastBreakStartOf(segs), DateTime.utc(2026, 10, 21, 10));
      expect(lastBreakStartOf([FocusSegment(kind: SegmentKind.focus, start: base)]), isNull);
    });
  });

  group('§5.14.6 기록 저장 시점 판정 (저장하는 때)', () {
    bool save(PomoState from, PomoState to, [int? type]) => shouldSavePomodoro(from: from, to: to, endType: type);

    test('§5.14.6 상태가 실제로 바뀔 때만 처리한다 (같은 상태면 저장 안 함)', () {
      expect(save(PomoState.focusEndWait, PomoState.focusEndWait), isFalse);
      expect(save(PomoState.idle, PomoState.idle), isFalse);
    });

    test('§5.14.6 집중 종료 대기로 바뀔 때는 늘 저장한다', () {
      expect(save(PomoState.focusing, PomoState.focusEndWait), isTrue);
      expect(save(PomoState.paused, PomoState.focusEndWait), isTrue);
    });

    test('§5.14.6 대기로 바뀔 때 직전이 일시정지면 저장한다 (종료 유형과 관계없이)', () {
      expect(save(PomoState.paused, PomoState.idle, 2), isTrue);
      expect(save(PomoState.paused, PomoState.idle), isTrue);
    });

    test('§5.14.6 대기로 바뀔 때 직전이 집중 진행이면 종료 유형이 1(확정)일 때만 저장한다', () {
      expect(save(PomoState.focusing, PomoState.idle, 1), isTrue);
      expect(save(PomoState.focusing, PomoState.idle, 2), isFalse);
      expect(save(PomoState.focusing, PomoState.idle, -1), isFalse);
      expect(save(PomoState.focusing, PomoState.idle), isFalse);
    });

    test('§5.14.6 휴식 등 다른 상태에서 대기로 가면 저장 판정 없음', () {
      expect(save(PomoState.shortBreak, PomoState.idle, 1), isFalse);
    });
  });

  group('§5.14.2 집중 합 [확인]', () {
    final t0 = DateTime.utc(2026, 10, 21, 9);

    test('§5.14.2 집중 합은 일시정지를 뺀 집중 구간 길이의 합 (진행 중인 구간은 지금까지)', () {
      final segs = [
        FocusSegment(kind: SegmentKind.focus, start: t0, end: t0.add(const Duration(minutes: 10))),
        FocusSegment(kind: SegmentKind.pause, start: t0.add(const Duration(minutes: 10)), end: t0.add(const Duration(minutes: 12))),
        FocusSegment(kind: SegmentKind.focus, start: t0.add(const Duration(minutes: 12))),
      ];
      expect(focusSum(segs, t0.add(const Duration(minutes: 20))), const Duration(minutes: 18));
    });

    test('§5.14.2 조정 값이 있으면 구간 합 대신 조정 값을 쓰고, 시작 전이면 0', () {
      expect(focusSum(const [], t0, adjust: const Duration(minutes: 7)), const Duration(minutes: 7));
      expect(focusSum(const [], t0), Duration.zero);
    });
  });

  test('§5.14.2 정책 상수: 집중 시간 상한 없음, 종료 유형과 버튼 연결은 policies 의 값', () {
    expect(focusDurationMaxMinutes, isNull);
    expect(pomodoroEndTypeByButton['notificationEnd'], 5);
  });
}
