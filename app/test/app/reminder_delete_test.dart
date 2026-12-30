/// 삭제 대기(6A)와 기기 알림(5C)이 만나는 길 — 6A·5C 병합 (§5.10.3, §5.11.7, 00 §8.5).
library;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/reminder_scheduler.dart';
import 'package:todo_app/app/reminder_tap.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/platform/notifications/reminder_notifier.dart';

import '../support/fake_journal_storage.dart';
import '../support/fake_notifier.dart';
import '../support/reminder_bed.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

/// 세션이 닫아도 내용을 볼 수 있는 DB. `MemoryLocalStore` 는 쓰지 않는다: 그 `watchRows` 는 구독 취소가 다음 변경까지
/// 끝나지 않아 알림 맞추기의 멈춤이 걸린다(실제 저장소에는 없는 일).
class _KeptStore extends DriftLocalStore {
  _KeptStore() : super(AppDatabase(NativeDatabase.memory()));

  @override
  Future<void> close() async {}
}

/// 확정하는 순간 죽은 페이지.
class _DyingStore extends _KeptStore {
  bool dead = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => dead
      ? Future<T>.error(StateError('page gone'))
      : super.transaction(action);
}

JsonRow _task(SyncHarness h, String id, {String? parentId}) => {
  ...serverTask(id: id, changedAt: h.remote.nowText, title: id),
  'parent_id': parentId,
  'start_local': '2027-06-10T10:00',
  'time_zone': reminderZone,
  'reminders': ['TRIGGER:PT0S'],
};

/// 알림이 할 일을 처음 읽을 때 엔진이 이미 구독을 걸었는지 적는다.
class _ReadOrderStore extends _KeptStore {
  int Function()? subscriptions;
  int? atFirstRead;

  @override
  Future<List<JsonRow>> allRows(String table) {
    if (table == 'tasks') {
      atFirstRead ??= subscriptions?.call();
    }
    return super.allRows(table);
  }
}

class _Bed {
  _Bed(this.h, this.session, this.notifier);

  final SyncHarness h;
  final SyncSession session;
  final FakeNotifier notifier;

  /// 모으는 지연(500ms)만 넘긴다: ↶ 유지 시간(3초)은 넘기지 않는다.
  Future<void> settle() async {
    await pumpEventQueue(times: 100);
    await h.engine.idle();
    h.scheduler.advance(const Duration(milliseconds: 600));
    await pumpEventQueue(times: 100);
  }

  /// 걸린 알람의 할 일 제목.
  List<String> get alarms =>
      [for (final id in notifier.alarms) notifier.listed[id]!.title]..sort();

  Future<void> close() async {
    session.end();
    await session.dispose();
  }
}

SyncHarness _harness({LocalStore? store, String userId = 'user-a'}) {
  ensureTimeZoneDatabase();
  return SyncHarness.create(
    store: store,
    userId: userId,
    clock: FakeClock(seoul(9)),
  );
}

SyncSession _session(
  SyncHarness h,
  FakeNotifier notifier, {
  String userId = 'user-a',
}) => SyncSession(
  userId: userId,
  store: h.store,
  engine: h.engine,
  clock: h.clock,
  scheduler: h.scheduler,
  reminderNotifier: notifier,
  readTimeZoneName: () async => reminderZone,
);

/// `x`(하위 `c`)와 `y` 가 모두 10:00 알림을 가진다.
Future<_Bed> _open({LocalStore? store}) async {
  final h = _harness(store: store);
  await h.seedInbox();
  h.remote
    ..addTask(_task(h, 'x'))
    ..addTask(_task(h, 'c', parentId: 'x'))
    ..addTask(_task(h, 'y'));
  final notifier = FakeNotifier(now: h.clock.now);
  final session = _session(h, notifier)..start();
  final bed = _Bed(h, session, notifier);
  await bed.settle();
  await bed.settle();
  expect(bed.alarms, ['c', 'x', 'y']);
  return bed;
}

/// 10:00 알림의 「완료」.
ReminderTap _done(String taskId) => ReminderTap(
  id: 7,
  done: true,
  payload: ReminderPayload(
    userId: 'user-a',
    taskId: taskId,
    occurrenceStart: DateTime.utc(2027, 6, 10, 1),
    at: DateTime.utc(2027, 6, 10, 1),
    exact: true,
    actions: true,
  ).encode(),
);

Future<void> _handle(
  _Bed bed,
  ReminderTapCenter center, {
  required bool replayable,
  Future<void>? restored,
}) => handleReminderTap(
  (tap: _done('y'), replayable: replayable),
  center: center,
  store: bed.h.store,
  engine: bed.h.engine,
  actions: bed.session.actions,
  restored: restored ?? bed.session.restored,
  scheduler: bed.h.scheduler,
  userId: 'user-a',
  alive: () => true,
  openDetail: (_) {},
  openToday: () {},
  gone: () {},
);

Future<Object?> _statusOfY(_Bed bed) async =>
    (await bed.h.store.getRow('tasks', 'y'))!['status'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('§5.11.7 §5.10.3 삭제 대기 중인 할 일과 자손의 알림은 예약에서 빠진다', () async {
    final bed = await _open();
    await bed.session.actions.delete(['x']);
    await bed.settle();
    expect(bed.alarms, ['y']);
    await bed.close();
  });

  test('§5.11.7 §5.10.3 대기 중에 당겨온 새 하위의 알림도 걸지 않는다', () async {
    final bed = await _open();
    await bed.session.actions.delete(['x']);
    await bed.settle();
    bed.h.remote.addTask(_task(bed.h, 'late', parentId: 'c'));
    await bed.h.engine.pull();
    await bed.settle();
    expect(bed.alarms, ['y']);
    await bed.close();
  });

  test('§5.11.7 §5.10.3 ↶ 하면 알림을 다시 건다', () async {
    final bed = await _open();
    await bed.session.actions.delete(['x']);
    await bed.settle();
    expect(bed.alarms, ['y']);
    expect(await bed.session.actions.undo(), isTrue);
    await bed.settle();
    expect(bed.alarms, ['c', 'x', 'y']);
    await bed.close();
  });

  test('§5.11.7 §5.10.3 확정한 뒤에도 알림은 없다', () async {
    final bed = await _open();
    await bed.session.actions.delete(['x']);
    bed.h.scheduler.advance(const Duration(seconds: 4));
    await bed.settle();
    await bed.settle();
    expect(bed.h.remote.serverTaskById('x')!['deleted_at'], isNotNull);
    expect(bed.alarms, ['y']);
    await bed.close();
  });

  test('§5.11.7 §1 삭제 대기 중 로그아웃: 삭제는 보내고 알림은 남거나 다시 걸리지 않는다', () async {
    final bed = await _open();
    await bed.session.actions.delete(['x']);
    await bed.settle();
    await bed.session.confirmDeletesForLogout();
    bed.session.eraseTypedText();
    bed.session.end();
    await bed.session.dispose();
    expect(bed.h.remote.serverTaskById('x')!['deleted_at'], isNotNull);
    expect(bed.notifier.listed, isEmpty);
    expect(bed.notifier.alarms, isEmpty);
    final last = bed.notifier.calls.lastIndexOf('cancelAll');
    expect(
      bed.notifier.calls.sublist(last).where((c) => c.startsWith('schedule')),
      isEmpty,
    );
  });

  test('§5.11.7 §1 삭제 대기 중 세션이 끊기면 삭제는 대기열에 들고 그 알림만 빠진다', () async {
    final bed = await _open(store: _KeptStore());
    await bed.session.actions.delete(['x']);
    bed.session.end(); // 대기 직후: 맞추기 전
    await bed.session.dispose();
    expect(bed.alarms, ['y']);
    expect(
      (await bed.h.store.queueEntries()).map((e) => e.kind),
      contains('trash_tasks'),
    );
  });

  test('§5.11.7 §1 삭제 대기 중 로그아웃하고 다른 계정으로 들어오면 앞 계정의 알림이 없다', () async {
    final bed = await _open(store: _KeptStore());
    await bed.session.actions.delete(['x']);
    await bed.session.confirmDeletesForLogout();
    bed.session.eraseTypedText();
    bed.session.end();
    await bed.session.dispose();

    final b = _harness(userId: 'user-b');
    await b.seedInbox();
    b.remote.addTask({..._task(b, 'z'), 'user_id': 'user-b'});
    final next = _session(b, bed.notifier, userId: 'user-b')
      ..clearReminders = true
      ..start();
    final other = _Bed(b, next, bed.notifier);
    await other.settle();
    await other.settle();
    expect(other.alarms, ['z']);
    await other.close();
  });

  test(
    '§5.11.7 D21 A16 앞 실행이 확정하다 만 삭제는 다시 넣은 뒤에 맞춘다: 그 알림을 한 번도 걸지 않는다',
    () async {
      final disk = JournalDisk();
      final store = _DyingStore();
      final first = disk.open();
      ensureTimeZoneDatabase();
      final before = SyncHarness.create(
        store: store,
        deleteStorage: first,
        clock: FakeClock(seoul(9)),
      );
      await before.seedInbox();
      before.remote
        ..addTask(_task(before, 'x'))
        ..addTask(_task(before, 'y'));
      await before.engine.pull();
      await before.engine.idle();
      final plan = (await before.engine.planDelete(['x']))!;
      store.dead = true;
      await expectLater(before.engine.confirmDelete(plan), throwsStateError);
      store.dead = false;
      before.engine.dispose();
      disk.kill(first);

      final page = disk.open();
      final next = SyncHarness.create(
        store: store,
        remote: before.remote,
        clock: before.clock,
        deleteStorage: page,
      );
      final notifier = FakeNotifier(now: next.clock.now);
      final booked = <String>{};
      notifier.onSchedule = () async =>
          booked.addAll([for (final n in notifier.listed.values) n.title]);
      final session = SyncSession(
        userId: 'user-a',
        store: store,
        engine: next.engine,
        clock: next.clock,
        scheduler: next.scheduler,
        journalStorage: page,
        reminderNotifier: notifier,
        readTimeZoneName: () async => reminderZone,
      )..start();
      final bed = _Bed(next, session, notifier);
      await bed.settle();
      await bed.settle();
      expect(booked, {'y'});
      expect(bed.alarms, ['y']);
      await bed.close();
    },
  );

  test('§5.11.6 5C A55 끊긴 세션을 닫을 때 이번 실행에서 뜬 알림을 지우지 않는다', () async {
    final h = _harness(store: _KeptStore(), userId: 'user-b');
    await h.seedInbox();
    h.remote
      ..addTask({..._task(h, 'z'), 'user_id': 'user-b'})
      ..addTask({..._task(h, 'w'), 'user_id': 'user-b'});
    final notifier = FakeNotifier(now: h.clock.now);
    final session = _session(h, notifier, userId: 'user-b')
      ..clearReminders = true
      ..start();
    final bed = _Bed(h, session, notifier);
    await bed.settle();
    await bed.settle();
    notifier.fire(notifier.listed.keys.first);
    expect(notifier.shown, hasLength(1));
    await bed.close();
    expect(notifier.shown, hasLength(1));
    expect(notifier.calls.where((c) => c == 'cancelAll'), hasLength(1));
  });

  test('§5.11.7 §5.10.3 맞추는 사이에 확정이 끝나도 지운 할 일의 알림을 다시 걸지 않는다', () async {
    final bed = await _open();
    await bed.session.actions.delete(['x']);
    await bed.settle();
    final booked = <String>{};
    bed.notifier.onSchedule = () async =>
        booked.addAll([for (final n in bed.notifier.listed.values) n.title]);
    final gate = bed.notifier.gate = Completer<void>();
    bed.h.remote.addTask(_task(bed.h, 'z'));
    await bed.h.engine.pull();
    await bed.settle();
    expect(bed.notifier.calls.last, 'pending'); // 행을 읽은 뒤에 섰다
    await bed.session.actions.confirmAll();
    await pumpEventQueue(times: 100);
    bed.notifier.gate = null;
    gate.complete();
    await bed.settle();
    await bed.settle();
    expect(booked, contains('z'));
    expect(booked, isNot(contains('x')));
    expect(booked, isNot(contains('c')));
    await bed.close();
  });

  test('§1 §5.11.7 D21 다시 넣기 전에 로그아웃하면 맞추기를 시작하지 않아 로그아웃 표시가 남는다', () async {
    final h = _harness(store: _KeptStore());
    final notifier = FakeNotifier(now: h.clock.now);
    final session = _session(h, notifier)..start();
    session.eraseTypedText();
    session.end();
    await session.dispose();
    expect(await h.store.deviceValue(deviceValueLoggedOut), '1');
  });

  test('§5.11.7 D21 다시 넣기 전에 끊겨도 저장된 할 일의 알림을 맞추고 닫는다', () async {
    final h = _harness(store: _KeptStore());
    await h.seedInbox();
    h.remote.addTask(_task(h, 'x'));
    await h.engine.pull();
    await h.engine.idle();
    final notifier = FakeNotifier(now: h.clock.now);
    final session = _session(h, notifier)..start();
    final bed = _Bed(h, session, notifier);
    await bed.close();
    expect(bed.alarms, ['x']);
  });

  test('00 §8.1 5C A56 알림 맞추기의 할 일 읽기는 당겨오기 시작보다 먼저다', () async {
    final store = _ReadOrderStore();
    final h = _harness(store: store);
    store.subscriptions = () => h.remote.subscribeCount;
    final notifier = FakeNotifier(now: h.clock.now);
    final session = _session(h, notifier)..start();
    await session.restored;
    await pumpEventQueue(times: 100);
    expect(store.atFirstRead, 0);
    expect(h.remote.subscribeCount, greaterThan(0));
    await _Bed(h, session, notifier).close();
  });

  test('§5.11.7 D21 알림 「완료」는 앞 실행의 삭제를 다시 넣은 뒤에 처리한다', () async {
    final bed = await _open();
    bed.h.remote.installSetTaskStatus();
    final restored = Completer<void>();
    final handled = _handle(
      bed,
      ReminderTapCenter(bed.notifier),
      replayable: false,
      restored: restored.future,
    );
    await bed.settle();
    expect(await _statusOfY(bed), 'open');
    restored.complete();
    await handled;
    expect(await _statusOfY(bed), 'completed');
    await bed.close();
  });

  for (final first in [true, false]) {
    test('§5.11.7 §5.11.6 삭제 대기에 걸린 「완료」(${first ? '앱을 켠' : '새'} 누름)는 다시 들어와도 '
        '↶ 뒤에 저절로 완료하지 않고, 새로 누르면 완료한다', () async {
      final bed = await _open();
      bed.h.remote.installSetTaskStatus();
      await bed.session.actions.delete(['y']);
      await _handle(bed, ReminderTapCenter(bed.notifier), replayable: first);
      expect(await bed.session.actions.undo(), isTrue);
      // 화면이 다시 만들어져 플러그인이 앱을 켠 누름으로 또 준다.
      await _handle(bed, ReminderTapCenter(bed.notifier), replayable: true);
      expect(await _statusOfY(bed), 'open');
      await _handle(bed, ReminderTapCenter(bed.notifier), replayable: false);
      expect(await _statusOfY(bed), 'completed');
      await bed.close();
    });
  }
}
