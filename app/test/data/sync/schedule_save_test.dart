import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/recurrence/preset.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/schedule/schedule_save.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 일정 저장(바꾼 열만)과 R3 「반복 건너뛰기」 (계약 5A A2·A4·A9·A18·A18b·A18c·A19·A20).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;
  late tz.Location seoul;
  var offline = false;

  setUpAll(() {
    ensureTimeZoneDatabase();
    seoul = tz.getLocation('Asia/Seoul');
  });

  DateTime wall(int y, int m, int d, [int h = 0, int min = 0]) =>
      DateTime.utc(y, m, d, h, min);

  Future<void> setUpTask(
    Map<String, Object?> fields, {
    DateTime? now,
    List<Map<String, Object?>> items = const [],
  }) async {
    offline = false;
    h = SyncHarness.create(
      clock: FakeClock(now ?? DateTime.utc(2027, 3, 1, 3)),
    );
    await h.seedInbox();
    h.remote.installRepeatScope();
    h.remote.installChecklistRpcs();
    final check = h.remote.rpcHandlers['set_checklist_item_checked']!;
    h.remote.rpcHandlers['set_checklist_item_checked'] = (args) {
      if (offline) {
        throw const RemoteException.network();
      }
      return check(args);
    };
    final repeatScope = h.remote.rpcHandlers['apply_repeat_scope']!;
    h.remote.rpcHandlers['apply_repeat_scope'] = (args) {
      if (offline) {
        throw const RemoteException.network();
      }
      return repeatScope(args);
    };
    h.remote.addTask({
      ...serverTask(
        id: 'x',
        changedAt: '2026-11-10T08:30:00.000000+00:00',
        title: '장보기',
      ),
      'content': '',
      'kind': items.isEmpty ? 'text' : 'checklist',
      'status': 'open',
      'progress': 0,
      'start_local': null,
      'due_local': null,
      'is_all_day': false,
      'is_floating': false,
      'time_zone': null,
      'repeat_rule': null,
      'repeat_basis': null,
      'repeat_first_date': null,
      'ex_dates': <String>[],
      'next_occurrence_at': null,
      'reminders': <String>[],
      ...fields,
    });
    for (final item in items) {
      h.remote.tables['checklist_items']!.add({
        'user_id': 'user-a',
        'created_at': '2026-11-10T08:30:00.000000+00:00',
        'updated_at': '2026-11-10T08:30:00.000000+00:00',
        'changed_at': '2026-11-10T08:30:00.000000+00:00',
        'version': 1,
        'task_id': 'x',
        'title': '항목',
        'sort_order': 0,
        'is_checked': false,
        'completed_at': null,
        'is_all_day': false,
        'start_local': null,
        'deleted_at': null,
        ...item,
      });
    }
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(
      (n) => n.kind == SyncNoticeKind.changedElsewhere ? notices.add(n) : null,
    );
  }

  Map<String, Object?> daily([Map<String, Object?> more = const {}]) => {
    'start_local': '2027-03-08T09:00:00',
    'due_local': '2027-03-08T11:00:00',
    'time_zone': 'Asia/Seoul',
    'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1',
    'repeat_basis': 'preset',
    'repeat_first_date': '2027-03-08T09:00:00',
    'next_occurrence_at': '2027-03-09T00:00:00+00:00',
    ...more,
  };

  Map<String, Object?> server() => h.remote.serverTaskById('x')!;

  Map<String, Object?> serverItem(String id) =>
      h.remote.serverRow('checklist_items', id)!;

  Future<Map<String, Object?>> local() async => (await h.localTask('x'))!;

  void otherWrites(Map<String, Object?> fields) {
    h.clock.advance(const Duration(seconds: 1));
    final row = server();
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  Future<void> reconnect() async {
    offline = false;
    h.remote.rejectUpdateFor.clear();
    h.clock.advance(const Duration(minutes: 5));
    await h.engine.flush(force: true);
    await h.engine.idle();
    await h.engine.pull();
    await h.engine.idle();
  }

  Future<ScheduleSaveResult> save(
    ScheduleDraft Function(ScheduleDraft) change, {
    Map<String, Object?>? seen,
    String? zone = 'Asia/Seoul',
  }) async {
    final opened = seen ?? await local();
    final result = await h.engine.saveSchedule(
      'x',
      seen: opened,
      draft: change(scheduleDraftFromRow(opened)),
      appZoneName: zone,
      deviceZone: seoul,
    );
    await h.engine.idle();
    return result;
  }

  Future<ScheduleSaveResult> skip([Map<String, Object?>? seen]) async {
    final result = await h.engine.skipRepeat(
      'x',
      seen: seen ?? await local(),
      deviceZone: seoul,
    );
    await h.engine.idle();
    return result;
  }

  Map<String, Object?> sent() => h.remote.updateCalls.single.changes;

  group('§5.9.4·00 §8.3 저장은 바꾼 열만', () {
    test('§5.6 A4 날짜 없는 할 일에 날짜를 주면 time_zone 과 함께 쓴다', () async {
      await setUpTask({});

      final result = await save(
        (d) => d.withDate(DateSpec(start: wall(2027, 3, 2), isAllDay: true)),
        zone: 'America/New_York',
      );

      expect(result, ScheduleSaveResult.saved);
      expect(sent(), {
        'start_local': '2027-03-02T00:00',
        'is_all_day': true,
        'time_zone': 'America/New_York',
      });
      await h.dispose();
    });

    test('00 §8.4 A2 이미 있는 time_zone 은 바꾸지 않고 보내지도 않는다', () async {
      await setUpTask(daily());

      await save((d) => d.pickDay(wall(2027, 3, 12)), zone: 'America/New_York');

      expect(sent().keys.toSet(), {
        'start_local',
        'due_local',
        'repeat_first_date',
        'next_occurrence_at',
      });
      expect(sent()['due_local'], '2027-03-12T11:00');
      expect(sent()['next_occurrence_at'], '2027-03-13T00:00:00.000000Z');
      await h.dispose();
    });

    test('§5.9.8 A19 날짜를 바꾸면 제외 날짜를 비운다', () async {
      await setUpTask(
        daily({
          'ex_dates': ['2027-03-10'],
        }),
      );

      await save((d) => d.pickDay(wall(2027, 3, 12)));

      expect(sent()['ex_dates'], isEmpty);
      await h.dispose();
    });

    test('§5.9.5 반복만 바꾸면 날짜 열은 보내지 않는다', () async {
      await setUpTask(daily());

      await save(
        (d) => d.withRepeat(
          'RRULE:FREQ=WEEKLY;INTERVAL=1',
          '2',
          today: wall(2027, 3, 1),
        ),
      );

      expect(sent().keys.toSet(), {'repeat_rule', 'next_occurrence_at'});
      await h.dispose();
    });

    for (final (name, change) in <(String, ScheduleDraft Function(ScheduleDraft))>[
      (
        '규칙만',
        (d) => d.withRepeat(
          'RRULE:FREQ=WEEKLY;INTERVAL=1',
          d.basis,
          today: DateTime.utc(2027, 3, 1),
        ),
      ),
      (
        '기준만',
        (d) => d.withRepeat(d.rule, '0', today: DateTime.utc(2027, 3, 1)),
      ),
    ]) {
      test('§5.9.8 $name 바꿔도 제외 날짜를 비운다', () async {
        await setUpTask(daily({'ex_dates': ['2027-03-15']}));

        expect(await save(change), ScheduleSaveResult.saved);

        expect(server()['ex_dates'], isEmpty);
        await h.dispose();
      });
    }

    test('§5.6 고른 값이 그대로면 쓰지 않는다', () async {
      await setUpTask(daily({'time_zone': null}));

      expect(await save((d) => d), ScheduleSaveResult.unchanged);

      expect(await h.store.queueEntries(), isEmpty);
      expect(h.remote.updateCalls, isEmpty);
      await h.dispose();
    });

    test('§5.6 A9 날짜를 지우면 반복·다음 발생일·알림도 지운다', () async {
      await setUpTask(
        daily({
          'reminders': ['TRIGGER:PT0S'],
        }),
      );

      await save(
        (d) => d
            .withRepeat(null, null, today: wall(2027, 3, 1))
            .withDate(const DateSpec()),
      );

      expect(sent()['start_local'], isNull);
      expect(sent()['due_local'], isNull);
      expect(sent()['repeat_rule'], isNull);
      expect(sent()['repeat_basis'], isNull);
      expect(sent()['repeat_first_date'], isNull);
      expect(sent()['next_occurrence_at'], isNull);
      expect(sent()['reminders'], isEmpty);
      expect(sent().containsKey('time_zone'), isFalse);
      await h.dispose();
    });

    test('§8.3 화면을 연 뒤 당겨온 반복 변경을 옛 값으로 덮지 않고 안내한다', () async {
      await setUpTask(daily());
      final opened = await local();
      otherWrites({'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});
      await h.engine.pull();
      await h.engine.idle();

      final result = await save(
        (d) => d.pickDay(wall(2027, 3, 12)),
        seen: opened,
      );

      expect(result, ScheduleSaveResult.conflict);
      expect(notices, hasLength(1));
      expect(await h.store.queueEntries(), isEmpty);
      expect(server()['start_local'], '2027-03-08T09:00:00');
      await h.dispose();
    });

    test('§8.3 화면을 연 뒤 제목만 바뀌었으면 저장한다', () async {
      await setUpTask(daily());
      final opened = await local();
      otherWrites({'title': '남의 제목'});
      await h.engine.pull();
      await h.engine.idle();

      final result = await save(
        (d) => d.pickDay(wall(2027, 3, 12)),
        seen: opened,
      );

      expect(result, ScheduleSaveResult.saved);
      expect(server()['title'], '남의 제목');
      expect(server()['start_local'], '2027-03-12T09:00');
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§4.5 읽지 못한 날짜가 있는 행은 저장하지 않는다', () async {
      await setUpTask(daily({'due_local': '알 수 없음'}));

      expect(
        await save((d) => d.pickDay(wall(2027, 3, 12))),
        ScheduleSaveResult.unavailable,
      );

      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });
  });

  group('§8.3 내 다른 쓰기가 올린 version 이 남의 날짜를 덮게 하지 않는다', () {
    test('§8.3 항목 체크(R9) 뒤에 쌓인 날짜 저장은 남의 날짜와 견준다', () async {
      await setUpTask(
        daily(),
        items: [
          {'id': 'i1'},
          {'id': 'i2'},
        ],
      );
      offline = true;
      await h.engine.setChecklistItemChecked('i1', checked: true);
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await save((d) => d.pickDay(wall(2027, 3, 12)));
      otherWrites({
        'start_local': '2027-03-20T09:00:00',
        'due_local': '2027-03-20T11:00:00',
      });

      await reconnect();

      expect(serverItem('i1')['is_checked'], true);
      expect(server()['start_local'], '2027-03-20T09:00:00');
      expect((await local())['start_local'], '2027-03-20T09:00:00');
      expect(notices, hasLength(1));
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    for (final lost in [false, true]) {
      test(
        '§8.3 체크리스트 전환(R10${lost ? ', 응답 유실' : ' 뒤 본문 비우기'}) 뒤의 날짜 저장은 남의 날짜와 견준다',
        () async {
          await setUpTask(daily({'content': '우유'}));
          final switchHandler =
              h.remote.rpcHandlers['switch_task_to_checklist']!;
          var others = false;
          h.remote.rpcHandlers['switch_task_to_checklist'] = (args) {
            if (offline) {
              throw const RemoteException.network();
            }
            final result = switchHandler(args);
            if (!others) {
              others = true;
              otherWrites({'start_local': '2027-03-20T09:00:00'});
            }
            return result;
          };
          offline = true;
          await h.engine.switchToChecklist('x');
          h.remote.rejectUpdateFor['x'] = const RemoteException.network();
          await save((d) => d.pickDay(wall(2027, 3, 12)));
          offline = false;
          h.remote.rpcLoseResponses = lost ? 1 : 0;

          await reconnect();
          await reconnect();

          expect(server()['start_local'], '2027-03-20T09:00:00');
          expect((await local())['start_local'], '2027-03-20T09:00:00');
          expect(notices, hasLength(1));
          expect(await h.store.queueEntries(), isEmpty);
          await h.dispose();
        },
      );
    }
  });

  group('§5.9.3 반복 건너뛰기 (R3)', () {
    test('§5.9.3 A18 COUNT 를 줄이지 않고 다음 회차로 옮긴다', () async {
      await setUpTask(
        daily({'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=3'}),
      );

      expect(await skip(), ScheduleSaveResult.saved);

      final call = h.remote.rpcCalls.single;
      expect(call.name, 'apply_repeat_scope');
      expect(call.args['p_scope'], 'this');
      expect(call.args['p_op'], 'delete');
      expect((call.args['p_repeat_result']! as Map)['task'], {
        'start_local': '2027-03-09T09:00',
        'due_local': '2027-03-09T11:00',
        'repeat_first_date': '2027-03-09T09:00',
        'next_occurrence_at': '2027-03-10T00:00:00.000000Z',
      });
      expect(server()['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=3');
      expect(h.remote.tables['tasks'], hasLength(1));
      expect(h.remote.insertCalls, 0);
      expect(h.remote.updateCalls, isEmpty);
      await h.dispose();
    });

    test('§5.9.3 A18 횟수 없는 규칙에 완료 회차 수를 더하지 않는다', () async {
      await setUpTask(daily());

      await skip();

      expect(server()['start_local'], '2027-03-09T09:00');
      expect(server()['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1');
      expect((await local())['start_local'], '2027-03-09T09:00');
      await h.dispose();
    });

    test('§5.9.3 A18 반복이 아니거나 COUNT=1 이면 건너뛰지 않는다', () async {
      await setUpTask(
        daily({'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=1'}),
      );
      expect(await skip(), ScheduleSaveResult.unavailable);
      await h.dispose();

      await setUpTask(daily({'repeat_rule': null, 'repeat_basis': null}));
      expect(await skip(), ScheduleSaveResult.unavailable);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§5.9.3 A18·Q214 규칙에 없는 시작일의 COUNT=1 은 저장 경로도 건너뛰지 않는다', () async {
      await setUpTask(
        daily({
          'start_local': '2027-03-13T09:00:00',
          'due_local': null,
          'repeat_rule':
              'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=MO,TU,WE,TH,FR;COUNT=1',
        }),
      );

      expect(await skip(), ScheduleSaveResult.unavailable);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§5.9.4 A18b 밀린 프리셋 반복은 오늘 이후 첫 발생일로 간다', () async {
      await setUpTask(
        daily({
          'start_local': '2027-03-01T09:00:00',
          'due_local': null,
          'repeat_first_date': '2027-03-01T09:00:00',
        }),
        now: DateTime.utc(2027, 3, 10, 3),
      );

      await skip();

      expect(server()['start_local'], '2027-03-10T09:00');
      await h.dispose();
    });

    test('§5.9.3 Q171 밀린 프리셋 + COUNT=3 은 다음 발생일이 없다', () async {
      await setUpTask(
        daily({
          'start_local': '2027-03-01T09:00:00',
          'due_local': null,
          'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=3',
        }),
        now: DateTime.utc(2027, 3, 10, 3),
      );

      expect(await skip(), ScheduleSaveResult.unavailable);
      await h.dispose();
    });

    for (final (preset, days) in [
      (Preset.officialWorkday, ['02-10']),
      (Preset.officialHoliday, ['02-06', '02-07', '02-08', '02-09']),
    ]) {
      // 2027-02-05(금) 뒤는 주말과 설 연휴(내장 공휴일 표)다.
      test(
        '§5.9.1·§5.9.3 A14 ${preset.name}: 건너뛸 때마다 ${days.join('·')}',
        () async {
          await setUpTask(
            daily({
              'start_local': '2027-02-05T00:00:00',
              'due_local': null,
              'is_all_day': true,
              'repeat_rule': presetRule(preset, start: wall(2027, 2, 5)),
              'repeat_first_date': '2027-02-05T00:00:00',
              'next_occurrence_at': null,
            }),
            now: DateTime.utc(2027, 2, 1, 3),
          );

          for (final day in days) {
            expect(await skip(), ScheduleSaveResult.saved);
            await h.engine.idle();
            expect(server()['start_local'], '2027-${day}T00:00');
          }
          await h.dispose();
        },
      );
    }

    List<Map<String, Object?>> twoItems() => [
      {'id': 'i1', 'is_checked': true, 'start_local': '2027-03-08T09:00:00'},
      {'id': 'i2', 'start_local': '2027-03-09T09:00:00'},
    ];

    test('§5.9.8 A18c 체크 항목은 풀리고 같은 만큼 옮겨지며 호출은 한 번이다', () async {
      await setUpTask(daily({'progress': 50}), items: twoItems());

      await skip();

      expect(h.remote.rpcCalls, hasLength(1));
      expect(serverItem('i1')['is_checked'], false);
      expect(serverItem('i1')['start_local'], '2027-03-09T09:00');
      expect(serverItem('i2')['start_local'], '2027-03-10T09:00');
      expect(server()['progress'], 0);
      await h.dispose();
    });

    test('§5.9.8 A18c 오프라인에서 두 번 건너뛰면 두 회차가 모두 반영된다', () async {
      await setUpTask(daily(), items: twoItems());
      offline = true;
      await skip();
      await skip();
      expect((await local())['start_local'], '2027-03-10T09:00');
      expect(server()['start_local'], '2027-03-08T09:00:00');

      await reconnect();

      expect(server()['start_local'], '2027-03-10T09:00');
      expect(serverItem('i1')['start_local'], '2027-03-10T09:00');
      expect(serverItem('i2')['start_local'], '2027-03-11T09:00');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('00 §8.3 A18c 응답만 끊기면 성공으로 보고 회차를 더 넘기지 않는다', () async {
      await setUpTask(daily(), items: twoItems());
      h.remote.rpcLoseResponses = 1;
      await skip();
      expect(server()['start_local'], '2027-03-09T09:00');

      await reconnect();

      expect(server()['start_local'], '2027-03-09T09:00');
      expect((await local())['start_local'], '2027-03-09T09:00');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('00 §8.3 A18c 첫 응답을 잃어도 두 번째 건너뛰기가 반영된다', () async {
      await setUpTask(daily(), items: twoItems());
      offline = true;
      await skip();
      await skip();
      offline = false;
      h.remote.rpcLoseResponses = 1;

      await reconnect();
      await reconnect();

      expect(server()['start_local'], '2027-03-10T09:00');
      expect(serverItem('i2')['start_local'], '2027-03-11T09:00');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 다른 기기가 바꿨으면 두 번의 건너뛰기를 버리고 서버 값과 안내다', () async {
      await setUpTask(daily(), items: twoItems());
      offline = true;
      await skip();
      await skip();
      otherWrites({'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});

      await reconnect();

      expect(server()['start_local'], '2027-03-08T09:00:00');
      expect((await local())['start_local'], '2027-03-08T09:00:00');
      expect(
        (await h.store.getRow('checklist_items', 'i1'))!['is_checked'],
        true,
      );
      expect(
        (await h.store.getRow('checklist_items', 'i2'))!['start_local'],
        '2027-03-09T09:00:00',
      );
      expect(notices, isNotEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 버리는 건너뛰기가 바꾼 체크 항목은 되돌린다 (당겨오기가 덮어 주지 않아도)', () async {
      // 더 늦게 바뀐 다른 할 일의 항목: 당겨오기의 겹침 구간에 x 의 항목이 들어오지 않게 한다.
      await setUpTask(
        daily(),
        items: [
          ...twoItems(),
          {
            'id': 'z1',
            'task_id': 'other',
            'changed_at': '2026-11-10T09:00:00.000000+00:00',
          },
        ],
      );
      offline = true;
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await save(
        (d) => d.pickDay(DateTime.utc(2027, 3, 20)),
      );
      await skip();
      otherWrites({'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});

      await reconnect();

      for (final id in ['i1', 'i2']) {
        final item = (await h.store.getRow('checklist_items', id))!;
        expect(item['is_checked'], serverItem(id)['is_checked'], reason: id);
        expect(item['start_local'], serverItem(id)['start_local'], reason: id);
      }
      expect((await h.store.getRow('checklist_items', 'i1'))!['is_checked'], true);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 앞의 날짜 저장이 지면 뒤의 건너뛰기도 버린다', () async {
      await setUpTask(daily(), items: twoItems());
      offline = true;
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await save((d) => d.pickDay(wall(2027, 3, 12)));
      await skip();
      otherWrites({'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});

      await reconnect();

      expect(server()['start_local'], '2027-03-08T09:00:00');
      expect((await local())['start_local'], '2027-03-08T09:00:00');
      expect(
        (await h.store.getRow('checklist_items', 'i1'))!['is_checked'],
        true,
      );
      expect(h.remote.rpcCalls, isEmpty);
      expect(notices, hasLength(1));
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 보내기 전에 당겨와도 건너뛴 값이 보인다', () async {
      await setUpTask(daily());
      offline = true;
      await skip();
      otherWrites({'title': '남의 제목'});
      await h.engine.pull();
      await h.engine.idle();

      expect((await local())['title'], '남의 제목');
      expect((await local())['start_local'], '2027-03-09T09:00');
      await h.dispose();
    });

    test('§8.3 건너뛴 뒤의 항목 체크는 내 건너뛰기와 부딪히지 않는다', () async {
      await setUpTask(daily(), items: twoItems());
      offline = true;
      await skip();
      await h.engine.setChecklistItemChecked('i2', checked: true);
      await h.engine.idle();

      await reconnect();

      expect(serverItem('i2')['is_checked'], true);
      expect(serverItem('i2')['start_local'], '2027-03-10T09:00');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    for (final status in ['completed', 'abandoned']) {
      test('§5.9.7 닫힌($status) 반복 할 일은 건너뛰지 않는다', () async {
        await setUpTask(daily({'status': status}));
        expect(
          skipPlan(
            await local(),
            const [],
            now: h.clock.now(),
            deviceZone: seoul,
          ),
          isNull,
        );
        expect(await skip(), ScheduleSaveResult.unavailable);
        expect(await h.store.queueEntries(), isEmpty);
        expect(server()['start_local'], '2027-03-08T09:00:00');
        await h.dispose();
      });
    }

    test('§5.9.7 §8.3 앞의 내 쓰기 뒤에 선 건너뛰기도 다른 기기가 완료했으면 버리고 안내한다', () async {
      await setUpTask(daily());
      offline = true;
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await h.engine.updateTask('x', {'priority': 5});
      await h.engine.idle();
      await skip();
      await h.engine.idle();
      otherWrites({
        'status': 'completed',
        'completed_at': '2026-11-10T09:30:00.000000+00:00',
      });

      await reconnect();

      expect(server()['status'], 'completed');
      expect(server()['start_local'], '2027-03-08T09:00:00');
      expect((await local())['start_local'], '2027-03-08T09:00:00');
      expect((await local())['status'], 'completed');
      expect(notices, hasLength(1));
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('00 §8.3 A18c 오프라인에서 체크·건너뛰기·다시 체크하면 마지막 체크가 남고 안내가 없다', () async {
      await setUpTask(daily(), items: twoItems());
      offline = true;
      await h.engine.setChecklistItemChecked('i2', checked: true);
      await skip();
      await h.engine.setChecklistItemChecked('i2', checked: true);
      await h.engine.idle();

      await reconnect();

      expect(serverItem('i2')['is_checked'], true);
      expect(
        (await h.store.getRow('checklist_items', 'i2'))!['is_checked'],
        true,
      );
      expect(serverItem('i2')['start_local'], '2027-03-10T09:00');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('00 §8.3 A18c 오프라인에서 항목 제목 수정·건너뛰기·체크면 체크가 남고 안내가 없다', () async {
      await setUpTask(daily(), items: twoItems());
      offline = true;
      h.remote.rejectUpdateFor['i2'] = const RemoteException.network();
      await h.engine.renameChecklistItem('i2', '새 제목');
      await skip();
      await h.engine.setChecklistItemChecked('i2', checked: true);
      await h.engine.idle();

      await reconnect();

      expect(serverItem('i2')['title'], '새 제목');
      expect(serverItem('i2')['is_checked'], true);
      expect(
        (await h.store.getRow('checklist_items', 'i2'))!['is_checked'],
        true,
      );
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 화면을 연 뒤 일정이 바뀌었으면 건너뛰지 않고 안내한다', () async {
      await setUpTask(daily());
      final opened = await local();
      otherWrites({'start_local': '2027-03-20T09:00:00'});
      await h.engine.pull();
      await h.engine.idle();

      expect(await skip(opened), ScheduleSaveResult.conflict);

      expect(await h.store.queueEntries(), isEmpty);
      expect(notices, hasLength(1));
      await h.dispose();
    });
  });
}
