import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/schedule/schedule_save.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 알림 저장의 앞뒤에서 응답이 늦고 당겨오기가 먼저 온 때 (00 §8.3). 다른 기기의 알림·날짜가 안내 없이 덮이면 안 된다.
void main() {
  const at = '2026-11-10T08:30:00.000000+00:00';
  late SyncHarness h;
  late List<SyncNotice> notices;
  late tz.Location seoul;

  /// 당겨온 남의 값이 내 화면(로컬)에 보였는가. 보였으면 그 위에서 고친 것은 덮어도 된다.
  var seenTheirs = false;

  setUpAll(() {
    ensureTimeZoneDatabase();
    seoul = tz.getLocation('Asia/Seoul');
  });

  Future<void> tree({bool repeating = false}) async {
    h = await detailEngineHarness();
    h.remote.installRepeatScope();
    h.remote.rpcHandlers['rename_tag'] = (args) {
      for (final row in h.remote.tables['tasks']!) {
        if ((row['tags'] as List).contains(args['p_name'])) {
          row['tags'] = [args['p_new_name']];
          row['version'] = (row['version']! as int) + 1;
          row['changed_at'] = h.remote.nowText;
        }
      }
      return null;
    };
    for (final (id, parent) in [('p', null), ('k', 'p')]) {
      h.remote.addTask({
        ...serverTask(id: id, changedAt: at, title: id),
        'parent_id': parent,
        'content': '',
        'status': 'open',
        'completed_at': null,
        'tags': ['a'],
        'start_local': '2027-03-08T09:00:00',
        'due_local': null,
        'is_all_day': false,
        'time_zone': 'Asia/Seoul',
        'repeat_rule': repeating ? 'RRULE:FREQ=DAILY;INTERVAL=1' : null,
        'repeat_basis': repeating ? 'preset' : null,
        'repeat_first_date': repeating ? '2027-03-08T09:00:00' : null,
        'ex_dates': <String>[],
        'reminders': ['TRIGGER:PT0S'],
      });
    }
    h.remote.tables['tags']!.add(
      tableRow('tags', 'tg', changedAt: at, extra: {'name': 'a'}),
    );
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(notices.add);
  }

  Future<Map<String, Object?>> local() async => (await h.localTask('k'))!;

  Map<String, Object?> server() => h.remote.serverTaskById('k')!;

  Future<void> save(ScheduleDraft Function(ScheduleDraft) change) async {
    final row = await local();
    await h.engine.saveSchedule(
      'k',
      seen: row,
      draft: change(scheduleDraftFromRow(row)),
      appZoneName: 'Asia/Seoul',
      deviceZone: seoul,
    );
    await pumpEventQueue();
  }

  Future<void> remind(String trigger) =>
      save((draft) => draft.withReminders([trigger]));

  Future<void> move(int day) => save(
    (draft) => draft.withDate(
      DateSpec(start: DateTime.utc(2027, 3, day, 9), isAllDay: false),
    ),
  );

  void release() {
    for (final c in h.remote.hung) {
      if (!c.isCompleted) {
        c.complete();
      }
    }
  }

  Future<void> settle() async {
    release();
    h.remote.rejectUpdateFor.clear();
    for (var i = 0; i < 3; i++) {
      h.clock.advance(const Duration(minutes: 5));
      await h.engine.flush(force: true);
      await h.engine.idle();
      await h.engine.pull();
      await h.engine.idle();
    }
  }

  const theirReminder = 'TRIGGER:-P2D';
  const theirStart = '2027-03-20T09:00:00';

  Future<void> otherThenPull(Map<String, Object?> fields) async {
    h.clock.advance(const Duration(seconds: 1));
    serverEdit(h, 'tasks', 'k', fields);
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.pull();
    final row = await local();
    seenTheirs = [
      for (final MapEntry(:key, :value) in fields.entries)
        '${row[key]}'.contains(
          value is List ? '${value.first}' : '$value'.substring(0, 16),
        ),
    ].every((v) => v);
  }

  /// 남의 값이 남았거나 안내했다. 로컬은 서버와 같다.
  Future<void> expectNotSilent(String field, Object theirs) async {
    final kept = '${server()[field]}'.contains(
      theirs is List ? '${theirs.first}' : '$theirs'.substring(0, 16),
    );
    expect(
      kept || notices.isNotEmpty,
      isTrue,
      reason: '서버 $field=${server()[field]} 안내 없음',
    );
    expect('${(await local())['reminders']}', '${server()['reminders']}');
    expect(await h.store.queueEntries(), isEmpty);
    await h.dispose();
  }

  final firsts = <String, (bool, Future<void> Function())>{
    '알림 저장': (false, () => remind('TRIGGER:-PT5M')),
    '날짜 저장': (false, () => move(9)),
    '제목 저장': (false, () => h.engine.updateTask('k', {'title': '내 제목'})),
    '완료': (false, () => h.engine.completeTask('k')),
    '부모 완료': (false, () => h.engine.completeTask('p')),
    '태그 이름 바꾸기': (false, () => h.engine.renameTag('a', 'b')),
    '건너뛰기': (
      true,
      () async => h.engine.skipRepeat(
        'k',
        seen: await local(),
        deviceZone: seoul,
      ),
    ),
  };
  final theirChanges = <String, (Map<String, Object?>, String, Object)>{
    '알림': (
      {
        'reminders': [theirReminder],
      },
      'reminders',
      [theirReminder],
    ),
    '날짜': ({'start_local': theirStart}, 'start_local', theirStart),
  };

  for (final MapEntry(key: first, value: (repeating, run)) in firsts.entries) {
    for (final MapEntry(key: what, value: (fields, column, theirs))
        in theirChanges.entries) {
      for (final next in ['알림', '날짜']) {
        test('§8.3 $first 응답이 늦는 사이 남의 $what 를 당겨오고 $next 저장', () async {
          await tree(repeating: repeating);
          h.remote.applyThenHangUpdates = 1;
          h.remote.applyThenHangRpcs = 1;
          await run();
          await pumpEventQueue();
          h.remote.applyThenHangUpdates = 0;
          h.remote.applyThenHangRpcs = 0;
          await otherThenPull(fields);
          await (next == '알림' ? remind('TRIGGER:-PT10M') : move(12));
          await settle();

          // 안 보였던 남의 값만 지킨다.
          if (seenTheirs) {
            await h.dispose();
            return;
          }
          await expectNotSilent(column, theirs);
        });
      }
      test('§8.3 끊긴 채 $first, 남의 $what 를 당겨오고 알림 저장', () async {
        await tree(repeating: repeating);
        var offline = true;
        for (final name in [...h.remote.rpcHandlers.keys]) {
          final handler = h.remote.rpcHandlers[name]!;
          h.remote.rpcHandlers[name] = (args) {
            if (offline) {
              throw const RemoteException.network();
            }
            return handler(args);
          };
        }
        h.remote.rejectUpdateFor['k'] = const RemoteException.network();
        h.remote.rejectUpdateFor['p'] = const RemoteException.network();
        await run();
        await pumpEventQueue();
        await otherThenPull(fields);
        await remind('TRIGGER:-PT10M');
        offline = false;
        await settle();

        if (seenTheirs) {
          await h.dispose();
          return;
        }
        await expectNotSilent(column, theirs);
      });
    }
  }
}
