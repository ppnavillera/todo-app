import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/autosave/autosave_controller.dart';

void main() {
  late FakeClock clock;
  late FakeScheduler scheduler;
  late List<(String, String)> saved;
  late AutosaveController controller;

  AutosaveController make({bool savesValueAtRunTime = true}) => AutosaveController(
        clock: clock,
        scheduler: scheduler,
        save: (t, b) => saved.add((t, b)),
        savesValueAtRunTime: savesValueAtRunTime,
      );

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 11, 2, 9));
    scheduler = FakeScheduler(clock);
    saved = [];
    controller = make();
  });

  group('§5.2 자동 저장 예약 [확인]', () {
    test('§5.2 제목·본문이 실제로 바뀐 요청만 예약한다 (같은 값이면 예약하지 않음)', () {
      controller.onEdited('', '');
      expect(scheduler.pendingCount, 0);
      controller.onEdited('a', '');
      expect(scheduler.pendingCount, 1);
    });

    test('§5.2 첫 요청은 150ms 뒤에 저장한다 (가짜 시계, 실제로 기다리지 않음)', () {
      controller.onEdited('a', '');
      scheduler.advance(const Duration(milliseconds: 149));
      expect(saved, isEmpty);
      scheduler.advance(const Duration(milliseconds: 1));
      expect(saved, [('a', '')]);
    });

    test('§5.2 이미 예약된 저장이 있으면 새로 예약하지 않는다 (예약 수가 늘지 않음)', () {
      controller.onEdited('a', '');
      clock.advance(const Duration(milliseconds: 50));
      controller.onEdited('ab', '');
      clock.advance(const Duration(milliseconds: 50));
      controller.onEdited('abc', '');
      expect(scheduler.pendingCount, 1);
    });

    test('§5.2 예약된 작업은 값을 들고 있지 않고 실행 시점의 최신 값을 저장한다 (autosaveSavesValueAtRunTime)', () {
      controller.onEdited('a', '');
      clock.advance(const Duration(milliseconds: 50));
      controller.onEdited('abc', '본문');
      scheduler.advance(const Duration(seconds: 3));
      expect(saved, [('abc', '본문')]);
    });

    test('§5.2 [추정] 반대 갈래: 예약할 때의 값을 저장한다', () {
      controller = make(savesValueAtRunTime: false);
      controller.onEdited('a', '');
      clock.advance(const Duration(milliseconds: 50));
      controller.onEdited('abc', '');
      scheduler.advance(const Duration(seconds: 3));
      expect(saved, [('a', '')]);
    });

    test('§5.2 Q1 새로 예약하지 않은 요청도 간격 계산에 든다 (두 번째 요청이 300ms 로 이어짐)', () {
      controller.onEdited('a', ''); // 지연 150
      clock.advance(const Duration(milliseconds: 100));
      controller.onEdited('ab', ''); // 예약 있음 → 새로 예약 안 함, 지연 계산은 300 으로 올라간다
      scheduler.advance(const Duration(milliseconds: 100)); // 저장 실행 (t=150 → 첫 예약)
      expect(saved.length, 1);
      clock.advance(const Duration(milliseconds: 100));
      controller.onEdited('abc', ''); // 직전 요청과 100ms: 지연 600
      scheduler.advance(const Duration(milliseconds: 599));
      expect(saved.length, 1);
      scheduler.advance(const Duration(milliseconds: 1));
      expect(saved.length, 2);
    });

    test('§5.2 저장이 끝난 뒤 500ms 를 넘게 쉬고 다시 치면 150ms 로 복귀', () {
      controller.onEdited('a', '');
      scheduler.advance(const Duration(milliseconds: 150));
      clock.advance(const Duration(milliseconds: 600));
      controller.onEdited('ab', '');
      scheduler.advance(const Duration(milliseconds: 150));
      expect(saved.length, 2);
    });

    test('§5.2 dispose 하면 예약이 취소된다', () {
      controller.onEdited('a', '');
      controller.dispose();
      scheduler.advance(const Duration(seconds: 3));
      expect(saved, isEmpty);
    });
  });

  group('§5.2 Q108 닫을 때·다른 할 일로 바뀔 때 예약된 저장을 바로 실행 (closeFlushesPendingAutosave)', () {
    test('§5.2 Q108 예약된 저장이 있으면 지연을 기다리지 않고 바로 최신 값으로 저장하고 예약을 비운다', () {
      controller.onEdited('a', '');
      clock.advance(const Duration(milliseconds: 50));
      controller.onEdited('abc', '본문');
      expect(saved, isEmpty);
      expect(controller.flushNow(), isTrue);
      expect(saved, [('abc', '본문')]);
      expect(controller.hasPending, isFalse);
      scheduler.advance(const Duration(seconds: 3));
      expect(saved, hasLength(1), reason: '취소된 예약이 다시 저장하지 않는다');
    });

    test('§5.2 Q108 예약이 없으면 아무것도 저장하지 않는다 (커서 이동·같은 값 입력은 예약이 없다)', () {
      controller.onEdited('', '');
      expect(controller.flushNow(), isFalse);
      expect(saved, isEmpty);
    });

    test('§5.2 Q108 [추정] 반대 갈래(enabled=false): 바로 저장하지 않고 예약을 그대로 둔다', () {
      controller.onEdited('a', '');
      expect(controller.flushNow(enabled: false), isFalse);
      expect(saved, isEmpty);
      expect(controller.hasPending, isTrue);
    });
  });

  group('§5.2 Q210 다른 곳의 값을 받은 칸', () {
    test('§5.2 rebase 는 예약하지 않고, 걸려 있던 저장은 새 값을 쓴다', () {
      controller.rebase('a', '남의 본문');
      expect(scheduler.pendingCount, 0);
      controller.onEdited('ab', '남의 본문');
      controller.rebase('ab', '또 다른 본문');
      scheduler.advance(const Duration(seconds: 3));
      expect(saved, [('ab', '또 다른 본문')]);
    });

    test('§5.2 rebase 뒤에 옛 값을 다시 치면 바뀐 것으로 보고 예약한다', () {
      controller.onEdited('a', '우유');
      scheduler.advance(const Duration(seconds: 3));
      controller.rebase('a', '남의 본문');
      controller.onEdited('a', '우유');
      scheduler.advance(const Duration(seconds: 3));
      expect(saved.last, ('a', '우유'));
      expect(saved, hasLength(2));
    });
  });
}
