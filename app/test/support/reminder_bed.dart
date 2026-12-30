/// 알림 맞추기 시험의 받침: 메모리 DB·가짜 시계·가짜 알림. 기본 지금 = 2027-06-10 09:00 서울.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_time_zones.dart';
import 'package:todo_app/app/reminder_scheduler.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import 'fake_notifier.dart';
import 'sync_harness.dart';

const String reminderZone = 'Asia/Seoul';

/// 알림 「정각에」가 있는 할 일 행. [hour]:[minute] 는 서울의 2027-06-[day].
JsonRow reminderRow(
  String id, {
  int day = 10,
  int hour = 10,
  int minute = 0,
  String? title,
  List<String> reminders = const ['TRIGGER:PT0S'],
  String status = 'open',
}) => {
  'id': id,
  'user_id': 'user-a',
  'created_at': '2027-06-01T00:00:00.000000Z',
  'updated_at': '2027-06-01T00:00:00.000000Z',
  'changed_at': '2027-06-01T00:00:00.000000Z',
  'version': 1,
  'list_id': SyncHarness.inboxId,
  'title': title ?? '할 일 $id',
  'kind': 'text',
  'status': status,
  'start_local': formatWall(DateTime.utc(2027, 6, day, hour, minute)),
  'time_zone': reminderZone,
  'is_all_day': false,
  'reminders': reminders,
};

/// 서울 2027-06-10 [hour]:[minute] 의 시점.
DateTime seoul(int hour, [int minute = 0]) =>
    DateTime.utc(2027, 6, 10, hour - 9, minute);

class ReminderBed {
  ReminderBed._(this.clock, this.harness, this.notifier, this.zones);

  factory ReminderBed({LocalStore? store}) {
    ensureTimeZoneDatabase();
    final clock = FakeClock(seoul(9));
    final harness = SyncHarness.create(clock: clock, store: store);
    final zones = AppTimeZones(
      clock: clock,
      readName: () async => reminderZone,
    );
    return ReminderBed._(clock, harness, FakeNotifier(now: clock.now), zones);
  }

  final FakeClock clock;
  final SyncHarness harness;
  final FakeNotifier notifier;
  final AppTimeZones zones;
  final List<ReminderScheduler> _made = [];

  ReminderScheduler scheduler({String userId = 'user-a'}) {
    final made = ReminderScheduler(
      notifier: notifier,
      store: harness.store,
      userId: userId,
      clock: clock,
      scheduler: harness.scheduler,
      timeZones: zones,
    );
    _made.add(made);
    return made;
  }

  Future<void> put(JsonRow row) => harness.store.putRow('tasks', row);

  /// 모으는 지연을 넘기고 도는 일이 끝나게 한다.
  Future<void> drain() async {
    for (var i = 0; i < 3; i++) {
      await pumpEventQueue();
      harness.scheduler.advance(const Duration(seconds: 1));
    }
    await pumpEventQueue();
  }

  /// 걸린 알람의 (제목, 시점).
  List<(String, DateTime)> get alarms => [
    for (final id in notifier.alarms)
      (notifier.listed[id]!.title, notifier.listed[id]!.at!),
  ]..sort((a, b) => a.$2.compareTo(b.$2));

  Future<void> dispose() async {
    for (final s in _made) {
      await s.stop();
    }
    zones.dispose();
    await harness.dispose();
  }
}
