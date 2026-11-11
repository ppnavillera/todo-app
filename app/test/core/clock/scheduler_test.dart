import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';

void main() {
  late FakeClock clock;
  late FakeScheduler scheduler;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 11, 10));
    scheduler = FakeScheduler(clock);
  });

  group('00 §8.1 예약 실행기 (가짜 시계로 돌린다, 실제로 기다리지 않는다)', () {
    test('§8.1 예약 시각 전에는 실행하지 않고 시각이 되면 한 번만 실행한다', () {
      var calls = 0;
      scheduler.after(const Duration(milliseconds: 300), () => calls++);
      scheduler.advance(const Duration(milliseconds: 299));
      expect(calls, 0);
      scheduler.advance(const Duration(milliseconds: 1));
      expect(calls, 1);
      scheduler.advance(const Duration(seconds: 10));
      expect(calls, 1);
    });

    test('§8.1 취소하면 실행되지 않는다', () {
      var calls = 0;
      final task = scheduler.after(const Duration(seconds: 1), () => calls++);
      expect(task.isActive, isTrue);
      task.cancel();
      expect(task.isActive, isFalse);
      scheduler.advance(const Duration(seconds: 5));
      expect(calls, 0);
    });

    test('§8.1 여러 예약은 시각 순서로 실행하고 실행 시점의 시계는 그 예약 시각이다', () {
      final log = <String>[];
      scheduler.after(const Duration(seconds: 3), () => log.add('c ${clock.now().second}'));
      scheduler.after(const Duration(seconds: 1), () => log.add('a ${clock.now().second}'));
      scheduler.after(const Duration(seconds: 2), () => log.add('b ${clock.now().second}'));
      scheduler.advance(const Duration(seconds: 10));
      expect(log, ['a 1', 'b 2', 'c 3']);
      expect(clock.now(), DateTime.utc(2026, 11, 10, 0, 0, 10));
    });

    test('§8.1 실행 중에 새로 예약한 일이 구간 안이면 그것도 실행한다', () {
      final log = <String>[];
      scheduler.after(const Duration(seconds: 1), () {
        log.add('first');
        scheduler.after(const Duration(seconds: 1), () => log.add('second'));
      });
      scheduler.advance(const Duration(seconds: 5));
      expect(log, ['first', 'second']);
    });
  });
}
