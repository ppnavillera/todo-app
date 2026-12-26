import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/schedule/schedule_save.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 시각이 생기거나 없어질 때 알림이 안내 없이 사라지거나 중복되지 않는다 (5B 계약 A30·A47, §5.10, spec-ext §13.4,
/// 00 §8.3·D-76).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;
  late tz.Location seoul;

  const onTime = 'TRIGGER:PT0S';
  const five = 'TRIGGER:-PT5M';
  const half = 'TRIGGER:-PT30M';
  const dayBefore = 'TRIGGER:-PT15H';

  setUpAll(() {
    ensureTimeZoneDatabase();
    seoul = tz.getLocation('Asia/Seoul');
  });

  DateTime day(int d, [int hour = 0]) => DateTime.utc(2027, 3, d, hour);

  const Map<String, Object?> none = {
    'start_local': null,
    'due_local': null,
    'is_all_day': false,
  };
  const Map<String, Object?> allDay = {
    'start_local': '2027-03-08T00:00:00',
    'due_local': null,
    'is_all_day': true,
    'time_zone': 'Asia/Seoul',
  };
  const Map<String, Object?> timed = {
    'start_local': '2027-03-08T09:00:00',
    'due_local': '2027-03-08T11:00:00',
    'is_all_day': false,
    'time_zone': 'Asia/Seoul',
  };
  const Map<String, Object?> daily = {
    'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1',
    'repeat_basis': 'preset',
    'repeat_first_date': '2027-03-08T09:00:00',
    'next_occurrence_at': '2027-03-09T00:00:00+00:00',
  };

  void listen() {
    notices = [];
    h.engine.notices.listen(
      (n) => n.kind == SyncNoticeKind.changedElsewhere ? notices.add(n) : null,
    );
  }

  Future<void> setUpTask(
    Map<String, Object?> fields, {
    List<String> reminders = const [],
  }) async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.installRepeatScope();
    h.remote.installChecklistRpcs();
    h.remote.addTask({
      ...serverTask(
        id: 'x',
        changedAt: '2026-11-10T08:30:00.000000+00:00',
        title: '장보기',
      ),
      'content': '',
      'status': 'open',
      'progress': 0,
      'is_floating': false,
      'time_zone': null,
      'repeat_rule': null,
      'repeat_basis': null,
      'repeat_first_date': null,
      'ex_dates': <String>[],
      'next_occurrence_at': null,
      'reminders': reminders,
      ...fields,
    });
    await h.engine.pull();
    await h.engine.idle();
    listen();
  }

  Map<String, Object?> server() => h.remote.serverTaskById('x')!;

  Future<Map<String, Object?>> local() async => (await h.localTask('x'))!;

  void otherWrites(Map<String, Object?> fields) {
    h.clock.advance(const Duration(seconds: 1));
    final row = server();
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  void offline() =>
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();

  Future<void> reconnect() async {
    h.remote.rejectUpdateFor.clear();
    h.clock.advance(const Duration(minutes: 5));
    await h.engine.flush(force: true);
    await h.engine.idle();
    await h.engine.pull();
    await h.engine.idle();
  }

  Future<void> pull() async {
    await h.engine.pull();
    await h.engine.idle();
  }

  Future<ScheduleSaveResult> save(
    ScheduleDraft Function(ScheduleDraft) change, {
    Map<String, Object?>? seen,
  }) async {
    final opened = seen ?? await local();
    final result = await h.engine.saveSchedule(
      'x',
      seen: opened,
      draft: change(scheduleDraftFromRow(opened)),
      appZoneName: 'Asia/Seoul',
      deviceZone: seoul,
    );
    await h.engine.idle();
    return result;
  }

  ScheduleDraft at(ScheduleDraft draft, int hour) =>
      draft.withDate(DateSpec(start: day(8, hour), isAllDay: false));

  ScheduleDraft wholeDay(ScheduleDraft draft, [int d = 8]) =>
      draft.withDate(DateSpec(start: day(d), isAllDay: true));

  /// 서버와 로컬이 같고 [reminders] 다. 대기열은 비었다.
  Future<void> expectReminders(List<String> reminders) async {
    expect(server()['reminders'], reminders, reason: '서버');
    expect((await local())['reminders'], reminders, reason: '로컬');
    expect(await h.store.queueEntries(), isEmpty, reason: '대기열');
  }

  group('§5.10 A47 시각이 생기거나 없어질 때', () {
    for (final (name, fields, before) in [
      ('날짜 없음', none, <String>[]),
      ('종일(직접 고른 알림)', allDay, <String>[dayBefore]),
    ]) {
      test('§5.10 A47① $name → 시각: 「정각에」 하나', () async {
        await setUpTask(fields, reminders: before);

        await save((d) => at(d, 9));

        await expectReminders([onTime]);
        await h.dispose();
      });
    }

    test('§5.10 A47② 시각 → 종일: 직접 고른 것까지 모두 없어진다', () async {
      await setUpTask(timed, reminders: [five, half]);

      await save(wholeDay);

      await expectReminders([]);
      await h.dispose();
    });

    test('§5.10 A47③ 시각 → 다른 날: 그대로이고 보내지 않는다', () async {
      await setUpTask(timed, reminders: [five, half]);

      await save((d) => d.pickDay(day(12)));

      await expectReminders([five, half]);
      expect(h.remote.updateCalls.single.changes, isNot(contains('reminders')));
      await h.dispose();
    });

    test('§5.10 A47④ 날짜만 정하면 안 붙는다', () async {
      await setUpTask(none);

      await save(wholeDay);

      await expectReminders([]);
      await h.dispose();
    });

    test('§5.10 A47⑥⑦ 시각이 생긴 뒤 고친 값이 저장된다(덮지 않는다)', () async {
      await setUpTask(allDay);

      await save((d) => at(d, 9).withReminders([onTime, five]));
      await expectReminders([onTime, five]);

      await save(wholeDay);
      await save((d) => at(d, 9).withReminders([]));
      await expectReminders([]);
      await h.dispose();
    });

    test('§5.10.3 A30 날짜를 지우면 비고 종일 날짜를 다시 넣어도 비어 있다', () async {
      await setUpTask(timed, reminders: [five]);

      await save((d) => ScheduleDraft());
      await expectReminders([]);

      await save(wholeDay);
      await expectReminders([]);
      await h.dispose();
    });

    test('§5.9.8 A30 알림만 바꾸면 알림만 보낸다', () async {
      await setUpTask(
        {...timed, ...daily, 'next_occurrence_at': null},
        reminders: [onTime],
      );

      await save((d) => d.withReminders([five]));

      expect(h.remote.updateCalls.single.changes, {
        'reminders': [five],
      });
      await expectReminders([five]);
      await h.dispose();
    });

    for (final (name, start, reminders) in [
      ('시각', timed, [five, half]),
      ('종일', allDay, [dayBefore]),
    ]) {
      test('§5.9.3 A47 반복 건너뛰기($name)는 알림을 그대로 둔다', () async {
        await setUpTask({...start, ...daily}, reminders: reminders);

        await h.engine.skipRepeat('x', seen: await local(), deviceZone: seoul);
        await h.engine.idle();

        expect(server()['start_local'], startsWith('2027-03-09'));
        await expectReminders(reminders);
        await h.dispose();
      });
    }

    test('§5.10 A23 새 할 일의 시각에도 「정각에」가 함께 들어간다', () {
      final columns = newScheduleColumns(
        ScheduleDraft().withDate(DateSpec(start: day(8, 9), isAllDay: false)),
        appZoneName: 'Asia/Seoul',
        now: DateTime.utc(2027, 3, 1),
        deviceZone: seoul,
      );

      expect(columns['reminders'], [onTime]);
    });
  });

  group('§8.3 D-76 다른 기기의 변경과 겹침', () {
    for (final (name, before, theirs) in [
      ('알림을 더함', <String>[five], <String>[five, half]),
      ('빈 알림에 더함', <String>[], <String>[half]),
    ]) {
      test('§8.3 A47b 내가 시각을 지운 사이 남이 $name: 서버 값으로 두고 안내한다', () async {
        await setUpTask(timed, reminders: before);
        offline();
        await save(wholeDay);
        otherWrites({'reminders': theirs});

        await reconnect();

        expect(server()['is_all_day'], false);
        expect(notices, hasLength(1));
        await expectReminders(theirs);
        await h.dispose();
      });
    }

    for (final (name, before) in [
      ('알림이 있던', <String>[onTime]),
      ('알림이 없던', <String>[]),
    ]) {
      test('§8.3 $name 할 일: 남이 시각을 지운 사이 내가 알림을 더하면 종일에 얹지 않고 안내한다', () async {
        await setUpTask(timed, reminders: before);
        offline();
        await save((d) => d.withReminders([...before, five]));
        otherWrites({
          'start_local': '2027-03-08T00:00:00',
          'due_local': null,
          'is_all_day': true,
          'reminders': <String>[],
        });

        await reconnect();

        expect(notices, hasLength(1));
        await expectReminders([]);
        await h.dispose();
      });
    }

    test('§8.3 남이 시각을 넣은 사이 내가 종일 알림을 고르면 서버의 「정각에」를 둔다', () async {
      await setUpTask(allDay);
      offline();
      await save((d) => d.withReminders([dayBefore]));
      otherWrites({
        'start_local': '2027-03-08T09:00:00',
        'is_all_day': false,
        'reminders': [onTime],
      });

      await reconnect();

      expect(notices, hasLength(1));
      await expectReminders([onTime]);
      await h.dispose();
    });

    test('§8.3 남이 제목만 바꿨으면 시각과 알림이 함께 들어간다', () async {
      await setUpTask(allDay, reminders: [dayBefore]);
      offline();
      await save((d) => at(d, 9));
      otherWrites({'title': '남의 제목'});

      await reconnect();

      expect(notices, isEmpty);
      expect(server()['start_local'], '2027-03-08T09:00');
      expect(server()['title'], '남의 제목');
      await expectReminders([onTime]);
      await h.dispose();
    });

    test('§8.3 남이 알림만 바꾸고 내가 날짜만 옮기면 둘 다 남는다', () async {
      await setUpTask(timed, reminders: [onTime]);
      offline();
      await save((d) => d.pickDay(day(12)));
      otherWrites({
        'reminders': [onTime, five],
      });

      await reconnect();

      expect(notices, isEmpty);
      expect(server()['start_local'], '2027-03-12T09:00');
      await expectReminders([onTime, five]);
      await h.dispose();
    });

    test('§8.3 창을 연 뒤 당겨온 알림 변경을 시각 지우기로 덮지 않고 안내한다', () async {
      await setUpTask(timed, reminders: [onTime]);
      final opened = await local();
      otherWrites({
        'reminders': [onTime, five],
      });
      await pull();

      final result = await save(wholeDay, seen: opened);

      expect(result, ScheduleSaveResult.conflict);
      expect(notices, hasLength(1));
      await expectReminders([onTime, five]);
      await h.dispose();
    });

    test('§8.3 창을 연 뒤 당겨온 시각 지우기 위에 알림만 저장하지 않는다', () async {
      await setUpTask(timed);
      final opened = await local();
      otherWrites({
        'start_local': '2027-03-08T00:00:00',
        'due_local': null,
        'is_all_day': true,
      });
      await pull();

      final result = await save((d) => d.withReminders([five]), seen: opened);

      expect(result, ScheduleSaveResult.conflict);
      await expectReminders([]);
      await h.dispose();
    });

    test('§8.3 창을 연 뒤 당겨온 알림 변경이 있어도 날짜만 옮기는 저장은 된다', () async {
      await setUpTask(timed, reminders: [onTime]);
      final opened = await local();
      otherWrites({
        'reminders': [onTime, five],
      });
      await pull();

      final result = await save((d) => d.pickDay(day(12)), seen: opened);

      expect(result, ScheduleSaveResult.saved);
      expect(notices, isEmpty);
      await expectReminders([onTime, five]);
      await h.dispose();
    });

    test('§8.3 항목 체크(R9)가 올린 version 으로 남의 알림을 지우지 않는다', () async {
      await setUpTask({...timed, 'kind': 'checklist'});
      for (final id in ['i1', 'i2']) {
        h.remote.tables['checklist_items']!.add(
          tableRow(
            'checklist_items',
            id,
            changedAt: '2026-11-10T08:30:00.000000+00:00',
            extra: {'task_id': 'x', 'is_checked': false},
          ),
        );
      }
      await pull();
      final check = h.remote.rpcHandlers['set_checklist_item_checked']!;
      var down = true;
      h.remote.rpcHandlers['set_checklist_item_checked'] = (args) {
        if (down) {
          throw const RemoteException.network();
        }
        return check(args);
      };
      await h.engine.setChecklistItemChecked('i1', checked: true);
      offline();
      await save(wholeDay);
      otherWrites({
        'reminders': [half],
      });
      down = false;

      await reconnect();
      await reconnect();

      expect(notices, hasLength(1));
      await expectReminders([half]);
      await h.dispose();
    });

    test('§8.3 날짜 옮기기 뒤의 알림 저장만 남의 알림과 겹치면 옮기기는 남긴다', () async {
      await setUpTask(timed, reminders: [onTime]);
      offline();
      await save((d) => d.pickDay(day(12)));
      await save((d) => d.withReminders([onTime, five]));
      otherWrites({
        'reminders': [half],
      });

      await reconnect();

      expect(notices, hasLength(1));
      expect(server()['start_local'], '2027-03-12T09:00');
      await expectReminders([half]);
      await h.dispose();
    });

    test('§8.3 태그 이름 바꾸기(R12)가 올린 version 으로 남의 알림을 지우지 않는다', () async {
      await setUpTask({
        ...timed,
        'tags': ['집'],
      });
      h.remote.tables['tags']!.add(
        tableRow(
          'tags',
          'tag1',
          changedAt: '2026-11-10T08:30:00.000000+00:00',
          extra: {'name': '집'},
        ),
      );
      await pull();
      var down = true;
      h.remote.rpcHandlers['rename_tag'] = (args) {
        if (down) {
          throw const RemoteException.network();
        }
        server()['tags'] = ['우리집'];
        otherWrites({});
        return null;
      };
      await h.engine.renameTag('집', '우리집');
      offline();
      await save(wholeDay);
      otherWrites({
        'reminders': [half],
      });
      down = false;

      await reconnect();
      await reconnect();

      expect(notices, isNotEmpty);
      expect(server()['is_all_day'], false);
      await expectReminders([half]);
      await h.dispose();
    });

    /// 서버와 로컬의 시작이 [start] 이고 알림은 남의 것이며 한 번 안내했다.
    Future<void> expectMoved(String start, List<String> theirs) async {
      expect(server()['start_local'], start, reason: '서버');
      expect((await local())['start_local'], start, reason: '로컬');
      expect(notices, hasLength(1));
      await expectReminders(theirs);
    }

    test('§8.3 알림을 더한 뒤 날짜를 옮겼고 남이 알림만 바꿨으면 옮긴 날짜는 남는다', () async {
      await setUpTask(timed, reminders: [onTime]);
      offline();
      await save((d) => d.withReminders([onTime, five]));
      await save((d) => d.pickDay(day(12)));
      otherWrites({
        'reminders': [half],
      });

      await reconnect();

      await expectMoved('2027-03-12T09:00', [half]);
      await h.dispose();
    });

    test('§8.3 한 번의 저장에서 날짜와 알림을 바꿨으면 알림만 뺀다', () async {
      await setUpTask(timed, reminders: [onTime]);
      offline();
      await save((d) => d.pickDay(day(12)).withReminders([onTime, five]));
      otherWrites({
        'reminders': [half],
      });

      await reconnect();

      await expectMoved('2027-03-12T09:00', [half]);
      await h.dispose();
    });

    test('§8.3 알림 저장 뒤의 건너뛰기는 남이 알림만 바꿨으면 남는다', () async {
      await setUpTask({...timed, ...daily}, reminders: [onTime]);
      offline();
      await save((d) => d.withReminders([onTime, five]));
      await h.engine.skipRepeat('x', seen: await local(), deviceZone: seoul);
      await h.engine.idle();
      otherWrites({
        'reminders': [half],
      });

      await reconnect();

      expect(server()['start_local'], startsWith('2027-03-09'));
      expect(notices, hasLength(1));
      await expectReminders([half]);
      await h.dispose();
    });

    test('§8.3 시각을 지운 저장과 그 뒤의 것만 버리고 앞의 날짜 옮기기는 남긴다', () async {
      await setUpTask(timed, reminders: [onTime]);
      offline();
      await save((d) => d.pickDay(day(12)).withReminders([onTime, five]));
      await save((d) => wholeDay(d, 12));
      await save((d) => wholeDay(d, 15));
      otherWrites({
        'reminders': [half],
      });

      await reconnect();

      expect(server()['is_all_day'], false);
      await expectMoved('2027-03-12T09:00', [half]);
      await h.dispose();
    });

    test('§8.3 알림 없는 종일의 날짜를 지운 사이 남이 알림을 더하면 덮지 않고 안내한다', () async {
      await setUpTask(allDay);
      offline();
      await save((d) => ScheduleDraft());
      otherWrites({
        'reminders': [dayBefore],
      });

      await reconnect();

      await expectMoved('2027-03-08T00:00:00', [dayBefore]);
      await h.dispose();
    });

    test('§8.3 창을 연 뒤 당겨온 알림을 날짜 지우기로 덮지 않고 안내한다', () async {
      await setUpTask(allDay);
      final opened = await local();
      otherWrites({
        'reminders': [dayBefore],
      });
      await pull();

      final result = await save((d) => ScheduleDraft(), seen: opened);

      expect(result, ScheduleSaveResult.conflict);
      await expectMoved('2027-03-08T00:00:00', [dayBefore]);
      await h.dispose();
    });
  });

  group('§8.1 A20 outbox 순서·오프라인·앱 재시작', () {
    test('§8.1 오프라인에서 여러 번 바꾸면 순서대로 반영되고 마지막 값 하나만 남는다', () async {
      await setUpTask(allDay);
      offline();
      await save((d) => at(d, 9));
      await save((d) => d.withReminders([onTime, five]));
      await save(wholeDay);
      await save((d) => at(d, 10));

      await reconnect();

      expect(notices, isEmpty);
      expect(server()['start_local'], '2027-03-08T10:00');
      await expectReminders([onTime]);
      await h.dispose();
    });

    test('§8.3 알림을 바꾸고 시각을 지운 두 저장은 남이 제목만 바꿨을 때 둘 다 반영된다', () async {
      await setUpTask(timed, reminders: [onTime]);
      offline();
      await save((d) => d.withReminders([onTime, five]));
      await save(wholeDay);
      otherWrites({'title': '남의 제목'});

      await reconnect();

      expect(notices, isEmpty);
      expect(server()['is_all_day'], true);
      await expectReminders([]);
      await h.dispose();
    });

    test('§8.3 남이 날짜를 옮겼으면 뒤에 선 알림 저장까지 버리고 한 번 안내한다', () async {
      await setUpTask(allDay);
      offline();
      await save((d) => at(d, 9));
      await save((d) => d.withReminders([five]));
      otherWrites({'start_local': '2027-03-20T00:00:00'});

      await reconnect();

      expect(notices, hasLength(1));
      expect(server()['start_local'], '2027-03-20T00:00:00');
      await expectReminders([]);
      await h.dispose();
    });

    test('§8.1 앱을 다시 켜도 쌓인 시각·알림 변경이 한 번만 반영된다', () async {
      await setUpTask(allDay, reminders: [dayBefore]);
      offline();
      await save((d) => at(d, 9));
      await save((d) => d.withReminders([onTime, five]));
      await h.engine.idle();
      final first = h;
      h = SyncHarness.create(
        store: first.store,
        remote: first.remote,
        clock: first.clock,
      );
      listen();

      await reconnect();
      await reconnect();

      expect(notices, isEmpty);
      await expectReminders([onTime, five]);
      await h.dispose();
    });

    test('§8.3 보내기 전에 당겨와도 화면의 알림은 내가 고른 것이다', () async {
      await setUpTask(timed, reminders: [onTime]);
      offline();
      await save(wholeDay);
      otherWrites({'title': '남의 제목'});

      await pull();

      expect((await local())['reminders'], isEmpty);
      await h.dispose();
    });
  });
}
