/// 맞추기를 세션에 이은 곳 — 5C 계약 「세션 끝과 시작」, plan-5c-check S12~S17.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/core/rules/quick_add/initial_values.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/schedule/schedule_save.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/features/quick_add/quick_add_create.dart';

import '../support/app_harness.dart' show FakeBackgroundSync;
import '../support/reminder_bed.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ReminderBed bed;
  late FakeBackgroundSync periodic;

  setUp(() {
    bed = ReminderBed();
    periodic = FakeBackgroundSync();
  });
  tearDown(() => bed.zones.dispose());

  SyncSession session({Future<String?> Function()? readName}) => SyncSession(
    userId: 'user-a',
    store: bed.harness.store,
    engine: bed.harness.engine,
    clock: bed.clock,
    scheduler: bed.harness.scheduler,
    backgroundSync: periodic,
    reminderNotifier: bed.notifier,
    readTimeZoneName: readName ?? () async => reminderZone,
  );

  test('00 §8.1 M3 S12 큰 당겨오기가 DB 를 잡고 있어도 켠 직후 다시 건다', () async {
    await bed.put(reminderRow('t1'));
    final name = Completer<String?>();
    final opened = session(readName: () => name.future)..start();
    // 앞 실행의 삭제를 다시 넣은 뒤(맞추기가 할 일 읽기를 건 직후)부터 당겨오기가 시작될 수 있다.
    await opened.restored;
    final started = Completer<void>();
    final release = Completer<void>();
    final pull = bed.harness.store.transaction(() async {
      started.complete();
      await release.future;
    });
    await started.future;
    name.complete(reminderZone);
    await pumpEventQueue();
    expect(bed.alarms, [('할 일 t1', seoul(10))]);
    release.complete();
    await pull;
    await opened.dispose();
  });

  test('§1 A36 S14 signOut 이 던졌어도 세션이 지워졌으면 알림과 주기 작업이 남지 않는다', () async {
    await bed.put(reminderRow('t1'));
    await bed.put(reminderRow('t2', hour: 11));
    final opened = session()..start();
    await bed.drain();
    bed.notifier.fire(bed.notifier.listed.keys.first);
    final gate = bed.notifier.gate = Completer<void>();
    await bed.put(reminderRow('t2', hour: 12));
    await pumpEventQueue();
    bed.harness.scheduler.advance(const Duration(seconds: 1));
    opened.eraseTypedText();
    opened.end();
    opened.logoutFailed();
    bed.notifier.gate = null;
    gate.complete();
    await opened.dispose();
    expect(bed.notifier.listed, isEmpty);
    expect(bed.notifier.alarms, isEmpty);
    expect(bed.notifier.shown, isEmpty);
    expect(periodic.cancels, 1);
  });

  test('§1 A46 M4 S17 세션이 끊기면 예약을 남기고, 끊길 때 저장된 제목까지 맞춘다', () async {
    await bed.put(reminderRow('t1'));
    final opened = session()..start();
    await bed.drain();
    opened.addEndHook(() => bed.put(reminderRow('t1', title: '고친 제목')));
    opened.end();
    await opened.dispose();
    final calls = bed.notifier.calls.length;
    await pumpEventQueue();
    bed.harness.scheduler.advance(const Duration(seconds: 10));
    await pumpEventQueue();
    expect(bed.alarms, [('고친 제목', seoul(10))]);
    expect(bed.notifier.calls.where((c) => c.startsWith('cancel')), isEmpty);
    expect(bed.notifier.calls, hasLength(calls), reason: '닫힌 뒤에는 부르지 않는다');
    expect(periodic.cancels, 0);
  });

  test('§1 A36 앞 묶음이 다른 계정이었으면 떠 있는 것까지 지운 뒤 건다', () async {
    await bed.notifier.schedule(id: 7, title: '옛', at: seoul(10));
    bed.notifier.fire(7);
    await bed.put(reminderRow('t1'));
    final opened = session()
      ..clearReminders = true
      ..start();
    await bed.drain();
    expect(bed.notifier.shown, isEmpty);
    expect(bed.alarms, [('할 일 t1', seoul(10))]);
    await opened.dispose();
  });

  test('00 §8.3 E6 S13 서버가 시각 수정을 거절하면 되돌아온 시각으로 울린다', () async {
    final remote = bed.harness.remote;
    await bed.harness.seedInbox();
    remote.addTask({
      ...serverTask(id: 't1', changedAt: '2026-11-10T09:00:01.000000+00:00'),
      'start_local': '2027-06-10T10:00',
      'time_zone': reminderZone,
      'reminders': ['TRIGGER:PT0S'],
    });
    await bed.harness.engine.pull();
    final opened = session()..start();
    await bed.drain();
    expect(bed.alarms, [('제목', seoul(10))]);

    remote.rejectUpdateFor['t1'] = const RemoteException.network();
    final seen = (await bed.harness.localTask('t1'))!;
    await bed.harness.engine.saveSchedule(
      't1',
      seen: seen,
      draft: scheduleDraftFromRow(seen).withDate(
        DateSpec(start: DateTime.utc(2027, 6, 10, 11), isAllDay: false),
      ),
      appZoneName: reminderZone,
      deviceZone: bed.zones.zones.deviceZone,
    );
    await bed.drain();
    expect(bed.alarms, [('제목', seoul(11))]);

    remote.rejectUpdateFor['t1'] = const RemoteException(
      status: 400,
      message: 'value too long',
      code: '22001',
    );
    bed.clock.advance(const Duration(minutes: 5));
    await bed.harness.engine.flush(force: true);
    await bed.harness.engine.idle();
    await bed.drain();
    expect(bed.alarms, [('제목', seoul(10))]);
    await opened.dispose();
  });

  test('§5.7·§5.10.3 A65 되살려 보낸 글은 미리 정한 ID 와 일정으로 만들고 예약이 하나 걸린다', () async {
    await bed.harness.seedInbox();
    // 가짜 원격은 보낸 일정 열을 돌려주지 않는다: 보내기가 닿지 않는 동안을 본다.
    bed.harness.remote.insertErrors.addAll(
      List.filled(5, const RemoteException.network()),
    );
    final opened = session()..start();
    await bed.drain();
    final taskId = opened.quickAddDrafts.newId!();
    final created = await createFromQuickAdd(
      opened,
      '우유',
      initial: QuickAddInitial(listId: SyncHarness.inboxId),
      schedule: ScheduleDraft(
        date: DateSpec(start: DateTime.utc(2027, 6, 10, 10)),
        reminders: const ['TRIGGER:PT0S'],
      ),
      taskId: taskId,
    );
    await bed.drain();
    expect(created, taskId);
    expect((await bed.harness.localTask(taskId))?['title'], '우유');
    expect(bed.alarms, [('우유', seoul(10))]);
    final sent = (await bed.harness.store.queueEntries()).single.payload;
    expect(sent['id'], taskId);
    expect(sent['start_local'], '2027-06-10T10:00');
    expect(sent['reminders'], ['TRIGGER:PT0S']);
    await opened.dispose();
  });
}
