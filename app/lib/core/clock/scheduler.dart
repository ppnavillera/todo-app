import 'dart:async';

import 'clock.dart';

/// 예약한 일. [cancel] 하면 실행되지 않는다.
abstract interface class ScheduledTask {
  bool get isActive;

  void cancel();
}

/// 일정 시간 뒤에 한 번 실행할 일을 맡기는 인터페이스 (`Timer` 직접 사용 금지, CLAUDE.md §3).
///
/// 동기화 엔진은 `Timer`·`Future.delayed` 대신 이것을 받는다. 테스트는 [FakeScheduler] 로 시계를 돌려 실행한다.
abstract interface class Scheduler {
  ScheduledTask after(Duration delay, void Function() action);
}

/// 실제 구현 (`Timer`). 기기 시간으로 기다린다.
class SystemScheduler implements Scheduler {
  const SystemScheduler();

  @override
  ScheduledTask after(Duration delay, void Function() action) {
    final task = _SystemTask();
    task._timer = Timer(delay, () {
      task._done = true;
      action();
    });
    return task;
  }
}

class _SystemTask implements ScheduledTask {
  Timer? _timer;
  bool _done = false;

  @override
  bool get isActive => !_done && (_timer?.isActive ?? false);

  @override
  void cancel() => _timer?.cancel();
}

/// 테스트용 예약 실행기. [FakeClock] 과 함께 쓴다. [advance] 하면 시계를 앞으로 돌리며 시각이 된 일을 순서대로 실행한다.
/// 실제로 기다리지 않는다.
class FakeScheduler implements Scheduler {
  FakeScheduler(this.clock);

  final FakeClock clock;
  final _tasks = <_FakeTask>[];
  var _sequence = 0;

  /// 아직 실행되지 않은 예약 수.
  int get pendingCount => _tasks.where((t) => t.isActive).length;

  @override
  ScheduledTask after(Duration delay, void Function() action) {
    final task = _FakeTask(clock.now().add(delay), _sequence++, action);
    _tasks.add(task);
    return task;
  }

  /// 시계를 [by] 만큼 앞으로 돌린다. 도중에 시각이 된 일은 시각 순서(같으면 예약 순서)로 실행하고,
  /// 실행 중에 새로 예약된 일이 구간 안이면 그것도 실행한다.
  void advance(Duration by) {
    final target = clock.now().add(by);
    while (true) {
      _FakeTask? next;
      for (final task in _tasks) {
        if (!task.isActive || task.due.isAfter(target)) {
          continue;
        }
        if (next == null ||
            task.due.isBefore(next.due) ||
            (task.due == next.due && task.sequence < next.sequence)) {
          next = task;
        }
      }
      if (next == null) {
        break;
      }
      if (next.due.isAfter(clock.now())) {
        clock.setTo(next.due);
      }
      next.run();
    }
    clock.setTo(target);
    _tasks.removeWhere((t) => !t.isActive);
  }
}

class _FakeTask implements ScheduledTask {
  _FakeTask(this.due, this.sequence, this._action);

  final DateTime due;
  final int sequence;
  final void Function() _action;
  bool _active = true;

  @override
  bool get isActive => _active;

  @override
  void cancel() => _active = false;

  void run() {
    _active = false;
    _action();
  }
}
