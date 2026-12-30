/// 웹 알림 (탭 안 타이머) — 5C 계약 A37·A63, plan-5c U12. 브라우저 대신 가짜 [WebNotificationPort]·[WebShownRecord] 를 쓴다.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/platform/notifications/reminder_notifier.dart';
import 'package:todo_app/platform/notifications/web_reminder_notifier.dart';

class _FakeHandle implements WebNotificationHandle {
  _FakeHandle(this.title, this.tag, this.onClick);

  final String title;
  final String tag;
  final void Function() onClick;
  bool closed = false;

  @override
  void close() => closed = true;
}

class _FakePort implements WebNotificationPort {
  bool allowed = true;
  bool grantOnRequest = true;
  int requests = 0;
  bool fails = false;
  final List<_FakeHandle> created = [];

  @override
  bool get granted => allowed;

  @override
  Future<void> request() async {
    requests++;
    allowed = grantOnRequest;
  }

  @override
  WebNotificationHandle? create(
    String title, {
    required String tag,
    required void Function() onClick,
  }) {
    if (fails) {
      return null;
    }
    final handle = _FakeHandle(title, tag, onClick);
    created.add(handle);
    return handle;
  }
}

/// 탭들이 같이 쓰는 「띄운 기록」. 실제 구현처럼 한 번에 하나만 들어온다.
class _FakeRecord implements WebShownRecord {
  final Map<String, DateTime> shown = {};
  Future<void> _tail = Future<void>.value();
  Completer<void>? gate;

  @override
  Future<void> once(String key, DateTime now, bool Function() show) {
    final run = _tail.then((_) async {
      await gate?.future;
      if (!shown.containsKey(key) && show()) {
        shown[key] = now;
      }
    });
    _tail = run;
    return run;
  }
}

class _Tab {
  _Tab(this.record, this.clock) : scheduler = FakeScheduler(clock) {
    notifier = WebReminderNotifier(
      port: port,
      record: record,
      clock: clock,
      scheduler: scheduler,
    );
  }

  final _FakeRecord record;
  final FakeClock clock;
  final FakeScheduler scheduler;
  final port = _FakePort();
  late final WebReminderNotifier notifier;

  List<String> get titles => [for (final h in port.created) h.title];
}

final _start = DateTime.utc(2027, 6, 10, 0, 0);

String _payload(DateTime at, {String user = 'user-a'}) => ReminderPayload(
  userId: user,
  taskId: 't1',
  occurrenceStart: DateTime.utc(2027, 6, 10, 9),
  at: at,
  exact: true,
  actions: true,
).encode();

Future<void> _book(_Tab tab, int id, Duration after, {String? title}) {
  final at = _start.add(after);
  return tab.notifier.schedule(
    id: id,
    title: title ?? '할 일 $id',
    at: at,
    payload: _payload(at),
    actions: true,
  );
}

/// 시계만 돌리고(타이머는 멈춘 탭) 뒤에 타이머를 깨운다.
Future<void> _sleepAndWake(_Tab tab, Duration by) async {
  tab.clock.advance(by);
  tab.scheduler.advance(Duration.zero);
  await pumpEventQueue();
}

Future<void> _advance(_Tab tab, Duration by) async {
  tab.scheduler.advance(by);
  await pumpEventQueue();
}

void main() {
  late FakeClock clock;
  late _FakeRecord record;
  late _Tab tab;
  setUp(() {
    clock = FakeClock(_start);
    record = _FakeRecord();
    tab = _Tab(record, clock);
  });

  test('B §4.1 웹 구간은 다음 24시간', () {
    expect(tab.notifier.window, const Duration(hours: 24));
    expect(tab.notifier.window, reminderWebWindow);
  });

  test('B §4.1 ITEM-183 시각이 지난 뒤 1분 안에 제목만 띄우고 목록에서 지운다', () async {
    await _book(tab, 1, const Duration(minutes: 3, seconds: 30));
    await _advance(tab, const Duration(minutes: 3));
    expect(tab.titles, isEmpty);
    expect(await tab.notifier.pending(), hasLength(1));

    await _advance(tab, const Duration(minutes: 1, seconds: 30));
    expect(tab.titles, ['할 일 1']);
    expect(await tab.notifier.pending(), isEmpty);
  });

  test('B §4.1 지난 시각의 예약은 거절한다', () async {
    await expectLater(
      tab.notifier.schedule(id: 1, title: 'x', at: _start),
      throwsArgumentError,
    );
  });

  test('B §4.1 A63 멈췄다 깨어난 탭은 (마지막 확인, 지금] 의 알림을 띄운다', () async {
    await _book(tab, 1, const Duration(minutes: 10));
    await _book(tab, 2, const Duration(minutes: 40));
    await _book(tab, 3, const Duration(hours: 3));
    await _sleepAndWake(tab, const Duration(hours: 1));
    expect(tab.titles, ['할 일 1', '할 일 2']);
    expect((await tab.notifier.pending()).map((p) => p.id), [3]);
  });

  test('B §4.1 A63 새로 연 탭은 연 때보다 앞의 것을 띄우지 않는다', () async {
    await _advance(tab, const Duration(minutes: 5));
    expect(tab.titles, isEmpty);
    expect(await tab.notifier.pending(), isEmpty);
  });

  test('B §4.1 W1 탭 둘: 화면에는 하나이고, 닫아도 다른 탭이 다시 띄우지 않는다', () async {
    final second = _Tab(record, clock);
    await _book(tab, 1, const Duration(minutes: 1));
    await _book(second, 1, const Duration(minutes: 1));
    await _advance(tab, const Duration(minutes: 1));
    tab.port.created.single.close();
    second.scheduler.advance(Duration.zero);
    await pumpEventQueue();
    await _advance(second, const Duration(seconds: 70));
    await _advance(tab, const Duration(seconds: 70));
    expect(tab.titles, hasLength(1));
    expect(second.titles, isEmpty);
  });

  test('B §4.1 W1 같은 할 일이라도 시점이 바뀌면 다시 띄운다', () async {
    await _book(tab, 1, const Duration(minutes: 1));
    await _advance(tab, const Duration(minutes: 1));
    await _book(tab, 1, const Duration(minutes: 2));
    await _advance(tab, const Duration(minutes: 1));
    expect(tab.titles, hasLength(2));
  });

  test('B §4.1 태그는 계정과 알림 ID 로 정한다', () async {
    await _book(tab, 7, const Duration(minutes: 1));
    await _advance(tab, const Duration(minutes: 1));
    expect(tab.port.created.single.tag, contains('user-a'));
    expect(tab.port.created.single.tag, contains('7'));
  });

  test('B §4.1 권한이 없으면 띄우지 않고 기록도 남기지 않는다', () async {
    tab.port.allowed = false;
    await _book(tab, 1, const Duration(minutes: 1));
    await _advance(tab, const Duration(minutes: 2));
    expect(tab.titles, isEmpty);
    expect(record.shown, isEmpty);
    expect(await tab.notifier.canNotify(), isFalse);

    await tab.notifier.requestPermission();
    expect(tab.port.requests, 1);
    expect(await tab.notifier.canNotify(), isTrue);
  });

  test('B §4.1 만들 수 없는 브라우저면 기록을 남기지 않는다', () async {
    tab.port.fails = true;
    await _book(tab, 1, const Duration(minutes: 1));
    await _advance(tab, const Duration(minutes: 1));
    expect(record.shown, isEmpty);
  });

  test('B §4.1 누르면 본문 누름으로 알리고 알림을 닫는다', () async {
    final taps = <ReminderTap>[];
    tab.notifier.taps.listen(taps.add);
    await _book(tab, 1, const Duration(minutes: 1));
    await _advance(tab, const Duration(minutes: 1));
    tab.port.created.single.onClick();
    await pumpEventQueue();
    expect(taps.single.id, 1);
    expect(taps.single.done, isFalse); // 웹 알림에는 단추가 없다
    expect(ReminderPayload.tryParse(taps.single.payload)!.taskId, 't1');
    expect(tab.port.created.single.closed, isTrue);
    expect(await tab.notifier.launchTap(), isNull);
  });

  test('B §4.1 A36 취소하면 띄우지 않고, 로그아웃(cancelAll)은 떠 있는 것도 닫는다', () async {
    await _book(tab, 1, const Duration(minutes: 1));
    await _book(tab, 2, const Duration(minutes: 5));
    await _advance(tab, const Duration(minutes: 1));
    await tab.notifier.cancel(2);
    await _advance(tab, const Duration(minutes: 10));
    expect(tab.titles, ['할 일 1']);

    await _book(tab, 3, const Duration(minutes: 30));
    await tab.notifier.cancelAll();
    expect(tab.port.created.single.closed, isTrue);
    await _advance(tab, const Duration(hours: 1));
    expect(tab.titles, ['할 일 1']);
  });

  test('B §4.1 A54 잠금을 기다리는 동안 로그아웃하면 띄우지 않는다', () async {
    final gate = record.gate = Completer<void>();
    await _book(tab, 1, const Duration(minutes: 1));
    await _advance(tab, const Duration(minutes: 1));
    await tab.notifier.cancelAll();
    gate.complete();
    await pumpEventQueue();
    expect(tab.titles, isEmpty);
  });

  test('B §4.1 태그를 준 취소는 예약만 지우고 뒤이은 띄우기는 된다', () async {
    await _book(tab, 1, const Duration(minutes: 1));
    await tab.notifier.cancel(1, tag: 'pending-only');
    expect(await tab.notifier.pending(), isEmpty);
    await tab.notifier.show(id: 1, title: '할 일 1', body: '놓친 할일');
    expect(tab.titles, ['할 일 1']);
  });

  test('B §4.1 1분마다 다시 맞추라고 알린다', () async {
    var ticks = 0;
    tab.notifier.replanTicks.listen((_) => ticks++);
    await _advance(tab, const Duration(minutes: 3));
    expect(ticks, 3);
  });
}
