import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/focus/focus.dart';

import '../../../support/shared_cases.dart';

final t0 = DateTime.utc(2026, 10, 21, 9);
FocusSegment focus(Duration from, Duration to) =>
    FocusSegment(kind: SegmentKind.focus, start: t0.add(from), end: t0.add(to));

void main() {
  runCasesOnce('s5_14_7_stopwatch.json', '§5.14.7 스톱워치 끝내기 요청 (shared-testdata)', (c) {
    final sec = c.input['sumSec'] as int;
    final r = requestStopwatchEnd(
      state: StopwatchState.values.byName(c.input['state'] as String),
      endType: c.input['endType'] as int,
      sum: Duration(seconds: sec),
    );
    expect(r.action.name, c.expect['action']);
    if (c.expect['discard'] != null) {
      expect(r.discard, c.expect['discard']);
    }
    // 끝낸 뒤 저장 판정 (5분 이상·종료 ≥ 시작) — 버림이어도 길이 규칙은 따로 본다.
    final end = t0.add(Duration(seconds: sec));
    final d = decideStopwatchSave(now: end, segments: [focus(Duration.zero, Duration(seconds: sec))], start: t0, end: end);
    expect(d.saves, c.expect['saveAfter']);
  });

  group('§5.14.7 전환 표 6줄 [확인]', () {
    StopwatchTransition tr(StopwatchState from, StopwatchEvent e, {int type = 0, int sec = 0}) =>
        stopwatchTransition(from, e, endType: type, sum: Duration(seconds: sec));

    test('§5.14.7 전환 1 대기 → 진행: 시작. 구간·메모를 비우고 집중 구간을 연다', () {
      final r = tr(StopwatchState.idle, StopwatchEvent.start);
      expect([r.next, r.clearSegmentsAndMemo, r.openFocusSegment, r.saveAttempt], [StopwatchState.running, true, true, false]);
    });

    test('§5.14.7 전환 2 진행 → 일시정지: 일시정지 구간을 연다', () {
      final r = tr(StopwatchState.running, StopwatchEvent.pause);
      expect([r.next, r.openPauseSegment, r.ignored, r.saveAttempt], [StopwatchState.paused, true, false, false]);
    });

    test('§5.14.7 전환 2 이미 일시정지면 무시', () {
      final r = tr(StopwatchState.paused, StopwatchEvent.pause);
      expect([r.next, r.ignored, r.openPauseSegment], [StopwatchState.paused, true, false]);
    });

    test('§5.14.7 전환 3 일시정지 → 진행: 재개. 집중 구간을 연다', () {
      final r = tr(StopwatchState.paused, StopwatchEvent.resume);
      expect([r.next, r.openFocusSegment], [StopwatchState.running, true]);
    });

    test('§5.14.7 전환 4 일시정지 → 대기: 유형 2 이거나 집중 합이 30초 미만이면 버림, 아니면 끝냄. 저장 시도', () {
      expect(tr(StopwatchState.paused, StopwatchEvent.endFromPaused, type: 2, sec: 600).discard, isTrue);
      expect(tr(StopwatchState.paused, StopwatchEvent.endFromPaused, sec: 29).discard, isTrue);
      expect(tr(StopwatchState.paused, StopwatchEvent.endFromPaused, sec: 30).discard, isFalse);
      final r = tr(StopwatchState.paused, StopwatchEvent.endFromPaused, sec: 600);
      expect([r.next, r.discard, r.saveAttempt], [StopwatchState.idle, false, true]);
    });

    test('§5.14.7 전환 5 조정 → 대기: 끝냄. 저장 시도', () {
      final r = tr(StopwatchState.adjusting, StopwatchEvent.endFromAdjusting, sec: 7200);
      expect([r.next, r.discard, r.saveAttempt], [StopwatchState.idle, false, true]);
    });

    test('§5.14.7 전환 6 진행 → 대기: 같은 규칙의 버림/끝냄을 남기고 집중 합이 5분 이상일 때만 저장', () {
      expect(tr(StopwatchState.running, StopwatchEvent.endFromRunning, sec: 299).saveAttempt, isFalse);
      expect(tr(StopwatchState.running, StopwatchEvent.endFromRunning, sec: 300).saveAttempt, isTrue);
      expect(tr(StopwatchState.running, StopwatchEvent.endFromRunning, sec: 20).discard, isTrue);
      expect(tr(StopwatchState.running, StopwatchEvent.endFromRunning, type: 2, sec: 900).discard, isTrue);
    });

    test('§5.14.7 일어날 수 없는 전환은 valid=false (대기에서 일시정지, 진행에서 조정 끝내기 등)', () {
      expect(tr(StopwatchState.idle, StopwatchEvent.pause).valid, isFalse);
      expect(tr(StopwatchState.running, StopwatchEvent.endFromAdjusting).valid, isFalse);
      expect(tr(StopwatchState.running, StopwatchEvent.start).valid, isFalse);
    });

    test('§5.14.7 상태 값 0~3: 대기 · 진행 · 일시정지 · 조정', () {
      expect([for (final s in StopwatchState.values) s.value], [0, 1, 2, 3]);
    });
  });

  group('§5.14.7 12시간 자동 처리·조정 [확인]', () {
    test('§5.14.7 12시간 정각 직전은 스스로 끝내지 않고, 12시간 정각이면 끝내기를 요청해 조정 상태로 간다', () {
      expect(shouldAutoEnd(const Duration(hours: 11, minutes: 59, seconds: 59)), isFalse);
      expect(shouldAutoEnd(const Duration(hours: 12)), isTrue);
      expect(requestStopwatchEnd(state: StopwatchState.running, endType: 0, sum: const Duration(hours: 12)).action, EndRequestAction.adjust);
    });

    test('§5.14.7 12시간을 넘으면 12시간으로 자른다 (길이·저장)', () {
      final segs = [focus(Duration.zero, const Duration(hours: 13))];
      expect(stopwatchLength(segs, t0.add(const Duration(hours: 13))), const Duration(hours: 12));
      final d = decideStopwatchSave(now: t0, segments: segs, start: t0, end: t0.add(const Duration(hours: 13)));
      expect(d.length, const Duration(hours: 12));
    });

    test('§5.14.7 조정 목표로 구간 자르기: 앞에서부터 더해 목표에서 자르고 넘치는 만큼 마지막 구간 끝을 당긴다', () {
      final segs = [
        focus(Duration.zero, const Duration(minutes: 30)),
        focus(const Duration(minutes: 40), const Duration(minutes: 100)), // 60분
      ];
      final cut = adjustSegments(segs, const Duration(minutes: 50), t0.add(const Duration(hours: 3)));
      expect(cut.length, 2);
      expect(cut.last.end, t0.add(const Duration(minutes: 60))); // 40분 시작 + 남은 20분
      expect(focusSum(cut, t0.add(const Duration(hours: 3))), const Duration(minutes: 50));
    });

    test('§5.14.7 목표가 지금 길이와 같으면 자르지 않는다 (12시간이 아니면)', () {
      final segs = [focus(Duration.zero, const Duration(hours: 2))];
      expect(adjustSegments(segs, const Duration(hours: 2), t0.add(const Duration(hours: 3))), segs);
    });

    test('§5.14.7 Q40 (2) 목표가 지금 길이보다 크거나 0 이하면 자르지 않는다', () {
      final segs = [focus(Duration.zero, const Duration(hours: 2))];
      final now = t0.add(const Duration(hours: 3));
      expect(adjustSegments(segs, const Duration(hours: 3), now), segs);
      expect(adjustSegments(segs, Duration.zero, now), segs);
      expect(adjustSegments(segs, const Duration(minutes: -5), now), segs);
    });

    test('§5.14.7 목표가 구간 경계와 정확히 같으면 그 구간까지만 남긴다', () {
      final segs = [focus(Duration.zero, const Duration(minutes: 30)), focus(const Duration(minutes: 40), const Duration(minutes: 100))];
      final cut = adjustSegments(segs, const Duration(minutes: 30), t0.add(const Duration(hours: 3)));
      expect(cut.length, 1);
    });
  });

  group('§5.14.7 스톱워치 저장 [확인]', () {
    DateTime at(int minutes, [int seconds = 0]) => t0.add(Duration(minutes: minutes, seconds: seconds));
    StopwatchSaveDecision save({DateTime? last, int minutes = 10, DateTime? endOverride}) => decideStopwatchSave(
          now: at(minutes),
          lastSavedAt: last,
          segments: [focus(Duration.zero, Duration(minutes: minutes))],
          start: t0,
          end: endOverride ?? at(minutes),
        );

    test('§5.14.7 유형 = 스톱워치, 상태 = 0 고정 (뽀모 상태는 넣지 않는다)', () {
      final d = save();
      expect([d.saves, d.type, d.state], [true, 'stopwatch', 0]);
    });

    test('§5.14.7 5분 미만은 무효 표시 없이 저장을 건너뛴다 (4분 59초 · 정확히 5분)', () {
      expect(decideStopwatchSave(now: t0, segments: [focus(Duration.zero, const Duration(minutes: 4, seconds: 59))], start: t0, end: at(4, 59)).saves, isFalse);
      expect(decideStopwatchSave(now: t0, segments: [focus(Duration.zero, const Duration(minutes: 5))], start: t0, end: at(5)).saves, isTrue);
    });

    test('§5.14.7 종료 ≥ 시작일 때만 저장한다 (종료가 시작보다 이르면 건너뜀)', () {
      expect(save(endOverride: t0.subtract(const Duration(minutes: 1))).saves, isFalse);
    });

    test('§5.14.7 60초 중복 방지는 같지만 기존 ID 여부는 보지 않는다 (뽀모도로와 다름)', () {
      expect(save(last: at(10).subtract(const Duration(seconds: 59))).skipped, SaveSkip.duplicate);
      expect(save(last: at(10).subtract(const Duration(seconds: 60))).saves, isTrue); // Q46: 정확히 60초는 통과
      expect(save(last: at(10).subtract(const Duration(seconds: 61))).saves, isTrue);
      // 뽀모도로는 기존 ID 가 있으면 60초 안이어도 저장한다.
      final pomo = decidePomodoroSave(
        now: at(10),
        lastSavedAt: at(10).subtract(const Duration(seconds: 30)),
        existingId: 'r1',
        segments: [focus(Duration.zero, const Duration(minutes: 10))],
        start: t0,
        end: at(10),
        endType: 0,
      );
      expect(pomo.saves, isTrue);
    });
  });

  group('§5.14.7 끝내기 요청 경계', () {
    EndRequestAction act(int type, Duration sum, {StopwatchState s = StopwatchState.running}) =>
        requestStopwatchEnd(state: s, endType: type, sum: sum).action;

    test('§5.14.7 집중 합 5분 정각(포기 확인)과 5분 1초(포기 확인 없이 일반 끝내기)', () {
      expect(act(0, const Duration(minutes: 5)), EndRequestAction.confirmAbandon);
      expect(act(0, const Duration(minutes: 5, seconds: 1)), EndRequestAction.idle);
    });

    test('§5.14.7 집중 합 30초 정각(유형 5 는 버림 · 유형 0 은 포기 확인)과 29초(둘 다 일반 끝내기)', () {
      expect(act(5, const Duration(seconds: 30)), EndRequestAction.idle);
      expect(requestStopwatchEnd(state: StopwatchState.running, endType: 5, sum: const Duration(seconds: 30)).discard, isTrue);
      expect(act(0, const Duration(seconds: 30)), EndRequestAction.confirmAbandon);
      expect(act(0, const Duration(seconds: 29)), EndRequestAction.idle);
    });

    test('§5.14.7 59분 59초는 대기, 1시간 정각은 조정', () {
      expect(act(0, const Duration(minutes: 59, seconds: 59)), EndRequestAction.idle);
      expect(act(0, const Duration(hours: 1)), EndRequestAction.adjust);
    });

    test('§5.14.7 유형 4 는 일시정지 상태에서는 일시정지를 거치지 않고 일반 끝내기로 처리한다', () {
      expect(act(4, const Duration(minutes: 20), s: StopwatchState.paused), EndRequestAction.idle);
      expect(act(4, const Duration(minutes: 20)), EndRequestAction.pauseThenGeneralEnd);
    });
  });
}
