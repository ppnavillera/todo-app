import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 오프라인에서 「고치기 → 완료」가 쌓인 사이 다른 기기와 부딪힐 때, 뒤에 선 완료가 서버의 반복 할 일을 통째로 닫지 않는다
/// (§5.9.7 반복 할 일의 완료, 00 §8.3, 계약 5A A21, 검토 중1).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;
  var offline = false;

  const daily = <String, Object?>{
    'start_local': '2027-03-08T09:00:00',
    'due_local': '2027-03-08T11:00:00',
    'is_all_day': false,
    'is_floating': false,
    'time_zone': 'Asia/Seoul',
    'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1',
    'repeat_basis': 'preset',
    'repeat_first_date': '2027-03-08T09:00:00',
    'next_occurrence_at': '2027-03-09T00:00:00+00:00',
  };

  /// 날짜 화면에서 반복만 지운 것.
  const repeatRemoved = <String, Object?>{
    'repeat_rule': null,
    'repeat_basis': null,
    'repeat_first_date': null,
    'next_occurrence_at': null,
  };

  Future<void> setUpTask([Map<String, Object?> fields = const {}]) async {
    offline = false;
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.installSetTaskStatus();
    final setStatus = h.remote.rpcHandlers['set_task_status']!;
    h.remote.rpcHandlers['set_task_status'] = (args) {
      if (offline) {
        throw const RemoteException.network();
      }
      return setStatus(args);
    };
    h.remote.addTask({
      ...serverTask(
        id: 'x',
        changedAt: '2026-11-10T08:30:00.000000+00:00',
        title: '장보기',
      ),
      'content': '',
      'status': 'open',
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
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(
      (n) => n.kind == SyncNoticeKind.changedElsewhere ? notices.add(n) : null,
    );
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

  void goOffline() {
    offline = true;
    h.remote.rejectUpdateFor['x'] = const RemoteException.network();
  }

  Future<void> edit(Map<String, Object?> changes) async {
    await h.engine.updateTask('x', changes);
    await h.engine.idle();
  }

  Future<void> complete() async {
    expect(await h.engine.completeTask('x'), ['x']);
    await h.engine.idle();
  }

  Future<void> reconnect() async {
    offline = false;
    h.remote.rejectUpdateFor.clear();
    for (var i = 0; i < 2; i++) {
      h.clock.advance(const Duration(minutes: 5));
      await h.engine.flush(force: true);
      await h.engine.idle();
      await h.engine.pull();
      await h.engine.idle();
    }
  }

  /// 대기 중인 비동기 일을 한동안 흘려보낸다.
  Future<void> spin() async {
    for (var i = 0; i < 200; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> expectStillRepeating() async {
    expect(server()['status'], 'open');
    expect(server()['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1');
    expect((await local())['status'], 'open');
    expect((await local())['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1');
    expect(notices, isNotEmpty);
    expect(notices.every((n) => n.rowId == 'x'), isTrue);
    expect(await h.store.queueEntries(), isEmpty);
  }

  group('§5.9.7 §8.3 뒤에 선 완료와 서버의 반복 할 일', () {
    test('§5.9.7 내가 우선순위를 고치고 완료한 사이 다른 기기가 반복을 켜면 닫지 않고 안내한다', () async {
      await setUpTask();
      goOffline();
      await edit({'priority': 5});
      await complete();
      otherWrites(daily);

      await reconnect();

      await expectStillRepeating();
      expect(server()['priority'], 5, reason: '부딪히지 않은 값은 들어간다');
      await h.dispose();
    });

    test('§5.9.7 내가 반복을 지우고 완료한 사이 다른 기기가 날짜를 옮기면 닫지 않고 안내한다', () async {
      await setUpTask(daily);
      goOffline();
      await edit(repeatRemoved);
      await complete();
      otherWrites({
        'start_local': '2027-03-20T09:00:00',
        'due_local': '2027-03-20T11:00:00',
      });

      await reconnect();

      await expectStillRepeating();
      expect(server()['start_local'], '2027-03-20T09:00:00');
      await h.dispose();
    });

    test('§5.9.7 완료만 쌓였는데 다른 기기가 반복을 켜면 되돌리고 안내한다', () async {
      await setUpTask();
      goOffline();
      await complete();
      otherWrites(daily);

      await reconnect();

      await expectStillRepeating();
      expect(notices, hasLength(1));
      await h.dispose();
    });
  });

  group('§5.9.7 §8.3 반복이 아닌 할 일의 완료는 그대로다', () {
    Future<void> expectCompleted() async {
      expect(server()['status'], 'completed');
      expect(server()['repeat_rule'], isNull);
      expect((await local())['status'], 'completed');
      expect(await h.store.queueEntries(), isEmpty);
    }

    test('§8.3 고치고 완료하면 둘 다 들어간다', () async {
      await setUpTask();
      goOffline();
      await edit({'priority': 5});
      await complete();

      await reconnect();

      await expectCompleted();
      expect(server()['priority'], 5);
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§8.3 다른 기기가 제목만 바꿔도 뒤의 완료는 들어간다', () async {
      await setUpTask();
      goOffline();
      await edit({'priority': 5});
      await complete();
      otherWrites({'title': '남의 제목'});

      await reconnect();

      await expectCompleted();
      expect(server()['title'], '남의 제목');
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§5.9.7 반복을 지우고 완료하면 완료된다', () async {
      await setUpTask(daily);
      goOffline();
      await edit(repeatRemoved);
      await complete();

      await reconnect();

      await expectCompleted();
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§5.9.7 다른 값을 고친 뒤 반복을 지우고 완료해도 완료된다', () async {
      await setUpTask(daily);
      goOffline();
      await edit({'priority': 5});
      await edit(repeatRemoved);
      await complete();

      await reconnect();

      await expectCompleted();
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§8.3 반복을 지우고 완료했는데 다른 기기는 제목만 바꿨으면 완료된다', () async {
      await setUpTask(daily);
      goOffline();
      await edit(repeatRemoved);
      await complete();
      otherWrites({'title': '남의 제목'});

      await reconnect();

      await expectCompleted();
      expect(server()['title'], '남의 제목');
      expect(notices, isEmpty);
      await h.dispose();
    });
  });

  /// 체크리스트 할 일 `x`(항목 `i1`·`i2`)와 R9·R1. 오프라인이면 두 RPC 가 모두 끊긴다.
  Future<void> setUpChecklist({bool secondChecked = false}) async {
    await setUpTask({'kind': 'checklist'});
    h.remote.installChecklistRpcs();
    final check = h.remote.rpcHandlers['set_checklist_item_checked']!;
    h.remote.rpcHandlers['set_checklist_item_checked'] = (args) {
      if (offline) {
        throw const RemoteException.network();
      }
      return check(args);
    };
    await addServerItem(h, 'i1', 'x', order: 1);
    await addServerItem(h, 'i2', 'x', order: 2, checked: secondChecked);
  }

  /// 부모 `x` 와 하위 할 일 `c`.
  Future<void> setUpChild() async {
    await setUpTask();
    await addServerTask(h, 'c', parentId: 'x');
  }

  Future<void> check(String itemId) async {
    await h.engine.setChecklistItemChecked(itemId, checked: true);
    await h.engine.idle();
  }

  void childBecomesRepeating() {
    final row = h.remote.serverTaskById('c')!;
    row
      ..addAll(daily)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  /// 연결이 돌아온 뒤 보내기보다 당겨오기가 먼저인 순서.
  Future<void> reconnectPullingFirst() async {
    offline = false;
    h.remote.rejectUpdateFor.clear();
    await h.engine.pull();
    await h.engine.idle();
    await reconnect();
  }

  Future<void> expectChildStillRepeating() async {
    final child = h.remote.serverTaskById('c')!;
    expect(child['status'], 'open');
    expect(child['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1');
    expect((await h.localTask('c'))!['status'], 'open');
    expect(server()['status'], 'completed', reason: '부모의 완료는 들어간다');
    expect((await local())['status'], 'completed');
    expect(notices.map((n) => n.rowId), contains('c'));
    expect(await h.store.queueEntries(), isEmpty);
  }

  Future<QueueEntry> queuedRpc(String name, String status) async =>
      (await h.store.queueEntries()).singleWhere(
        (e) =>
            e.payload['name'] == name &&
            (e.payload['args']! as Map)['p_new_status'] == status,
      );

  group('§5.9.7 §8.3 앞의 다른 쓰기 뒤에 선 「완료」', () {
    test(
      '§5.9.7 §5.5 마지막이 아닌 항목을 체크하고 완료한 사이 다른 기기가 반복을 켜면 닫지 않고 안내한다',
      () async {
        await setUpChecklist();
        goOffline();
        await check('i1');
        await complete();
        otherWrites(daily);

        await reconnect();

        await expectStillRepeating();
        expect(
          h.remote.serverRow('checklist_items', 'i1')!['is_checked'],
          true,
        );
        await h.dispose();
      },
    );

    test(
      '§5.9.7 다시 보낸 체크리스트 전환이 반복이 된 행을 돌려주면 뒤의 완료 version 을 올리지 않는다',
      () async {
        await setUpTask({'content': '가\n나'});
        h.remote.installChecklistRpcs();
        final switchMode = h.remote.rpcHandlers['switch_task_to_checklist']!;
        var lost = false;
        h.remote.rpcHandlers['switch_task_to_checklist'] = (args) {
          if (offline) {
            throw const RemoteException.network();
          }
          final result = switchMode(args);
          if (!lost) {
            lost = true;
            throw const RemoteException.network(); // 반영됐고 응답만 잃었다
          }
          return result;
        };
        goOffline();
        expect(
          await h.engine.switchToChecklist('x'),
          ModeSwitchResult.switched,
        );
        await h.engine.idle();
        await complete();
        final asked = (await queuedRpc(
          'set_task_status',
          'completed',
        )).payload['args']!;
        offline = false;
        await h.engine.flush(force: true);
        await h.engine.idle();
        otherWrites(daily);
        // 전환은 다시 가고, 뒤의 본문 비우기는 끊긴다: 대기열에 남은 완료를 본다.
        await h.engine.flush(force: true);
        await h.engine.idle();

        expect(
          ((await queuedRpc('set_task_status', 'completed')).payload['args']!
              as Map)['p_expected_version'],
          (asked as Map)['p_expected_version'],
        );

        await reconnect();
        await expectStillRepeating();
        await h.dispose();
      },
    );

    test(
      '§5.9.7 함께 닫힌 하위 할 일이 그사이 반복이 되면 그 뒤에 선 완료의 version 을 올리지 않는다',
      () async {
        await setUpChild();
        final setStatus = h.remote.rpcHandlers['set_task_status']!;
        var calls = 0;
        h.remote.rpcHandlers['set_task_status'] = (args) {
          if (offline || ++calls > 1) {
            throw const RemoteException.network();
          }
          final result = setStatus(args);
          childBecomesRepeating(); // 내가 닫은 직후 다른 기기가 반복을 켰다
          return result;
        };
        goOffline();
        await h.engine.completeTask('x');
        await h.engine.idle();
        await h.engine.reopenTask('c');
        await h.engine.idle();
        await h.engine.completeTask('c');
        await h.engine.idle();
        final asked =
            ((await h.store.queueEntries()).last.payload['args']!
                as Map)['p_expected_version'];
        offline = false;
        h.remote.rejectUpdateFor.clear();
        await h.engine.flush(force: true);
        await h.engine.idle();

        final left = await h.store.queueEntries();
        expect(left, hasLength(2), reason: '하위의 되돌리기와 완료가 남았다');
        expect(
          (left.first.payload['args']! as Map)['p_expected_version'],
          h.remote.serverTaskById('c')!['version'],
          reason: '되돌리기는 새 version 으로 올린다',
        );
        expect(
          (left.last.payload['args']! as Map)['p_expected_version'],
          asked,
        );
        await h.dispose();
      },
    );
  });

  group('§5.9.7 §5.5 뒤에 선 마지막 항목 체크', () {
    test('§5.9.7 우선순위를 고치고 마지막 항목을 체크한 사이 반복이 켜지면 항목만 체크하고 안내한다', () async {
      await setUpChecklist(secondChecked: true);
      goOffline();
      await edit({'priority': 5});
      await check('i1');
      otherWrites(daily);

      await reconnect();

      await expectStillRepeating();
      expect(h.remote.serverRow('checklist_items', 'i1')!['is_checked'], true);
      await h.dispose();
    });

    test('§5.9.7 항목을 차례로 모두 체크한 사이 반복이 켜지면 닫지 않고 안내한다', () async {
      await setUpChecklist();
      goOffline();
      await check('i1');
      await check('i2');
      otherWrites(daily);

      await reconnect();

      await expectStillRepeating();
      expect(h.remote.serverRow('checklist_items', 'i2')!['is_checked'], true);
      await h.dispose();
    });

    test('§5.9.7 §8.3 뒤에 내 날짜 수정이 남아 있어도 항목 응답이 반복을 알려 주면 닫기를 뺀다', () async {
      await setUpChecklist();
      goOffline();
      await check('i1');
      await check('i2');
      await edit({
        'start_local': '2027-03-20T09:00:00',
        'due_local': '2027-03-20T11:00:00',
        'time_zone': 'Asia/Seoul',
      });
      otherWrites(daily);

      await reconnect();

      await expectStillRepeating();
      await h.dispose();
    });

    test('§5.9.7 당겨오기가 먼저 반복을 알려 주면 보내기 전에 닫기를 뺀다', () async {
      await setUpChecklist(secondChecked: true);
      goOffline();
      await check('i1');
      otherWrites(daily);

      await reconnectPullingFirst();

      await expectStillRepeating();
      expect(h.remote.serverRow('checklist_items', 'i1')!['is_checked'], true);
      await h.dispose();
    });

    test('§5.9.7 반복을 지우고 마지막 항목을 체크하면 완료된다', () async {
      await setUpChecklist(secondChecked: true);
      otherWrites(daily);
      await h.engine.pull();
      await h.engine.idle();
      goOffline();
      await edit({'priority': 5});
      await edit(repeatRemoved);
      await check('i1');

      await reconnect();

      expect(server()['status'], 'completed');
      expect(server()['repeat_rule'], isNull);
      expect((await local())['status'], 'completed');
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§8.3 다른 기기가 제목만 바꿔도 마지막 항목 체크는 완료시킨다', () async {
      await setUpChecklist();
      goOffline();
      await check('i1');
      await check('i2');
      otherWrites({'title': '남의 제목'});

      await reconnectPullingFirst();

      expect(server()['status'], 'completed');
      expect((await local())['status'], 'completed');
      expect(notices, isEmpty);
      await h.dispose();
    });
  });

  group('§5.9.7 §5.11.5 뒤에 선 부모 완료가 함께 닫는 하위 할 일', () {
    test('§5.9.7 하위를 고치고 부모를 완료한 사이 하위에 반복이 켜지면 하위는 닫지 않고 안내한다', () async {
      await setUpChild();
      goOffline();
      h.remote.rejectUpdateFor['c'] = const RemoteException.network();
      await h.engine.updateTask('c', {'priority': 5});
      await h.engine.idle();
      await h.engine.completeTask('x');
      await h.engine.idle();
      childBecomesRepeating();

      await reconnect();

      await expectChildStillRepeating();
      await h.dispose();
    });

    test('§5.9.7 당겨오기가 먼저 하위의 반복을 알려 주면 부모 완료에서 뺀다', () async {
      await setUpChild();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      childBecomesRepeating();

      await reconnectPullingFirst();

      await expectChildStillRepeating();
      await h.dispose();
    });

    test('§5.11.5 다른 기기가 하위의 제목만 바꾸면 함께 완료된다', () async {
      await setUpChild();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      final row = h.remote.serverTaskById('c')!;
      row
        ..['title'] = '남의 제목'
        ..['version'] = (row['version']! as int) + 1
        ..['changed_at'] = h.remote.nowText;

      await reconnectPullingFirst();

      expect(h.remote.serverTaskById('c')!['status'], 'completed');
      expect(server()['status'], 'completed');
      expect(notices, isEmpty);
      await h.dispose();
    });
  });

  /// `x` 아래 `c`, `c` 아래 `g` (§5.5 「반복 규칙이 있는 자손과 그 아래」).
  Future<void> setUpGrandchild() async {
    await setUpChild();
    await addServerTask(h, 'g', parentId: 'c');
  }

  Future<void> expectBelowRepeatingStillOpen() async {
    for (final id in ['c', 'g']) {
      expect(h.remote.serverTaskById(id)!['status'], 'open', reason: id);
      expect((await h.localTask(id))!['status'], 'open', reason: id);
    }
    expect(server()['status'], 'completed', reason: '부모의 완료는 들어간다');
    expect((await local())['status'], 'completed');
    expect(notices.map((n) => n.rowId), contains('c'));
    expect(await h.store.queueEntries(), isEmpty);
  }

  group('§5.5 A40 부모 완료는 반복이 된 하위의 아래도 닫지 않는다 (재3)', () {
    test('§5.5 A40 하위의 응답이 반복을 알려 주면 그 아래도 뺀다', () async {
      await setUpGrandchild();
      goOffline();
      h.remote.rejectUpdateFor['c'] = const RemoteException.network();
      await h.engine.updateTask('c', {'priority': 5});
      await h.engine.idle();
      await h.engine.completeTask('x');
      await h.engine.idle();
      childBecomesRepeating();

      await reconnect();

      await expectBelowRepeatingStillOpen();
      await h.dispose();
    });

    test('§5.5 A40 당겨오기가 먼저 반복을 알려 주면 그 아래도 뺀다', () async {
      await setUpGrandchild();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      childBecomesRepeating();

      await reconnectPullingFirst();

      await expectBelowRepeatingStillOpen();
      await h.dispose();
    });
  });

  group('§5.9.7 §8.3 닫은 뒤에 고친 날짜가 당겨온 반복을 가리지 않는다 (재4)', () {
    const moved = <String, Object?>{
      'start_local': '2027-03-20T09:00:00',
      'due_local': '2027-03-20T11:00:00',
      'time_zone': 'Asia/Seoul',
    };

    test('§5.9.7 마지막 항목 체크 뒤 날짜를 고쳐도 시리즈를 닫지 않는다', () async {
      await setUpChecklist(secondChecked: true);
      goOffline();
      await check('i1');
      expect((await local())['status'], 'completed');
      await edit(moved);
      otherWrites(daily);

      await reconnectPullingFirst();

      await expectStillRepeating();
      expect(h.remote.serverRow('checklist_items', 'i1')!['is_checked'], true);
      await h.dispose();
    });

    test('§5.9.7 부모 완료 뒤 닫힌 하위의 날짜를 고쳐도 하위 시리즈를 닫지 않는다', () async {
      await setUpChild();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      h.remote.rejectUpdateFor['c'] = const RemoteException.network();
      await h.engine.updateTask('c', moved);
      await h.engine.idle();
      childBecomesRepeating();

      await reconnectPullingFirst();

      await expectChildStillRepeating();
      await h.dispose();
    });
  });

  group('§5.9.7 §7.1 반복 지우기가 거절된 뒤의 완료 (재5)', () {
    Future<void> reconnectRejecting() async {
      offline = false;
      h.remote.rejectUpdateFor['x'] = const RemoteException(
        status: 400,
        message: 'VALIDATION',
      );
      for (var i = 0; i < 3; i++) {
        h.clock.advance(const Duration(minutes: 5));
        await h.engine.flush(force: true);
        await h.engine.idle();
      }
      await reconnect();
    }

    test('§5.9.7 완료를 보내지 않고 되돌린 뒤 안내한다', () async {
      await setUpTask(daily);
      goOffline();
      await edit(repeatRemoved);
      await complete();

      await reconnectRejecting();

      await expectStillRepeating();
      await h.dispose();
    });
  });

  group('§5.9.7 §8.3 내가 닫은 뒤 켠 반복은 닫기를 막지 않는다 (재6)', () {
    test('§5.9.7 완료한 뒤 내가 반복을 켜면 완료는 그대로 간다', () async {
      await setUpTask();
      goOffline();
      await complete();
      await edit(daily);

      await reconnect();

      expect(server()['status'], 'completed');
      expect(server()['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1');
      expect((await local())['status'], 'completed');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§5.9.7 §5.5 부모를 완료한 뒤 하위에 내가 반복을 켜도 하위의 완료는 간다', () async {
      await setUpChild();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      h.remote.rejectUpdateFor['c'] = const RemoteException.network();
      await h.engine.updateTask('c', daily);
      await h.engine.idle();

      await reconnect();

      expect(h.remote.serverTaskById('c')!['status'], 'completed');
      expect((await h.localTask('c'))!['status'], 'completed');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 반복 하위를 뺀 부모 완료의 응답을 잃고 다시 보내도 안내는 하위 것뿐이다', () async {
      await setUpChild();
      final setStatus = h.remote.rpcHandlers['set_task_status']!;
      var lost = false;
      h.remote.rpcHandlers['set_task_status'] = (args) {
        final result = setStatus(args);
        if (!lost) {
          lost = true;
          throw const RemoteException.network(); // 반영됐고 응답만 잃었다
        }
        return result;
      };
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      childBecomesRepeating();

      await reconnectPullingFirst();

      await expectChildStillRepeating();
      expect(notices.map((n) => n.rowId), everyElement('c'));
      await h.dispose();
    });

    test('§5.9.7 되돌리기 응답으로 version 만 받은 반복 할 일을 이어 눌러도 닫지 않는다', () async {
      await setUpTask({'status': 'completed'});
      final setStatus = h.remote.rpcHandlers['set_task_status']!;
      var first = true;
      h.remote.rpcHandlers['set_task_status'] = (args) {
        final result = setStatus(args)! as Map<String, Object?>;
        if (!first) {
          return result;
        }
        first = false;
        otherWrites(daily); // 내가 되돌린 직후 다른 기기가 반복을 켰다
        return {...result, 'task': Map<String, Object?>.from(server())};
      };
      h.remote.fetchErrors.addAll(
        List.filled(20, const RemoteException.network()),
      );
      expect(await h.engine.reopenTask('x'), isTrue);
      await h.engine.idle();
      expect((await local())['repeat_rule'], isNull, reason: '아직 받지 못했다');
      await h.engine.completeTask('x');
      await h.engine.idle();
      h.remote.fetchErrors.clear();

      await reconnect();

      await expectStillRepeating();
      await h.dispose();
    });
  });

  group('§5.9.7 §5.5 반복 할 일 아래의 완료는 그대로다 (재11)', () {
    /// `r`(매일) > `x` > `c`.
    Future<void> setUpUnderRepeating() async {
      await setUpChild();
      h.remote.addTask({
        ...h.remote.serverTaskById('x')!,
        'id': 'r',
        'title': '반복 부모',
        ...daily,
        'changed_at': '2026-11-10T09:00:03.000000+00:00',
      });
      server()
        ..['parent_id'] = 'r'
        ..['version'] = (server()['version']! as int) + 1
        ..['changed_at'] = '2026-11-10T09:00:04.000000+00:00';
      await h.engine.pull();
      await h.engine.idle();
      notices.clear();
    }

    Future<void> expectChildCompleted() async {
      expect(h.remote.serverTaskById('c')!['status'], 'completed');
      expect((await h.localTask('c'))!['status'], 'completed');
      expect(server()['status'], 'completed');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
    }

    test('§5.5 A40 반복 부모를 고친 뒤 하위를 완료하면 그 아래도 완료된다', () async {
      await setUpUnderRepeating();
      goOffline();
      h.remote.rejectUpdateFor['r'] = const RemoteException.network();
      await h.engine.updateTask('r', {'priority': 5});
      await h.engine.idle();
      await h.engine.completeTask('x');
      await h.engine.idle();

      await reconnect();

      await expectChildCompleted();
      await h.dispose();
    });

    test('§5.5 A40 다른 기기가 반복 부모의 제목만 바꿔 당겨와도 같다', () async {
      await setUpUnderRepeating();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      final r = h.remote.serverTaskById('r')!;
      r
        ..['title'] = '남의 제목'
        ..['version'] = (r['version']! as int) + 1
        ..['changed_at'] = h.remote.nowText;

      await reconnectPullingFirst();

      await expectChildCompleted();
      await h.dispose();
    });

    test('§5.5 A40 겹침으로 반복 부모를 다시 받아도 같다', () async {
      await setUpUnderRepeating();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();

      await reconnectPullingFirst();

      await expectChildCompleted();
      await h.dispose();
    });

    test('§5.5 A40 온라인에서 반복 부모의 수정을 보내는 사이 완료해도 같다', () async {
      await setUpUnderRepeating();
      final gate = Completer<void>();
      h.remote.updateGate = gate;
      await h.engine.updateTask('r', {'priority': 5});
      await spin();
      await h.engine.completeTask('x');
      await spin();
      h.remote.updateGate = null;
      gate.complete();
      await h.engine.idle();

      await reconnect();

      await expectChildCompleted();
      await h.dispose();
    });
  });

  group('§8.3 로컬을 다시 열 때 서버의 완료를 덮지 않는다 (재12)', () {
    Future<void> expectGrandchild(String status) async {
      expect(h.remote.serverTaskById('g')!['status'], status);
      expect((await h.localTask('g'))!['status'], status);
      expect(await h.store.queueEntries(), isEmpty);
    }

    test('§8.3 다른 기기가 아래 할 일을 완료하고 하위에 반복을 켠 경우', () async {
      await setUpGrandchild();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      h.clock.advance(const Duration(minutes: 1));
      final g = h.remote.serverTaskById('g')!;
      g
        ..['status'] = 'completed'
        ..['completed_at'] = h.remote.nowText
        ..['version'] = (g['version']! as int) + 1
        ..['changed_at'] = h.remote.nowText;
      h.clock.advance(const Duration(minutes: 1));
      childBecomesRepeating();

      await reconnectPullingFirst();

      await expectGrandchild('completed');
      await h.dispose();
    });

    test('§5.5 A40 이미 완료돼 목록에 없던 하위가 다시 열려 반복이 돼도 그 아래는 닫지 않는다', () async {
      await setUpGrandchild();
      final c = h.remote.serverTaskById('c')!;
      c
        ..['status'] = 'completed'
        ..['completed_at'] = h.remote.nowText
        ..['version'] = (c['version']! as int) + 1
        ..['changed_at'] = h.remote.nowText;
      await h.engine.pull();
      await h.engine.idle();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      h.clock.advance(const Duration(minutes: 1));
      c
        ..['status'] = 'open'
        ..['completed_at'] = null;
      childBecomesRepeating();

      await reconnectPullingFirst();

      await expectGrandchild('open');
      await h.dispose();
    });

    test('§8.3 부모 완료 뒤에 내가 다시 완료해 둔 아래 할 일은 로컬에서 열지 않는다', () async {
      await setUpGrandchild();
      goOffline();
      await h.engine.completeTask('x');
      await h.engine.idle();
      h.clock.advance(const Duration(minutes: 1));
      expect(await h.engine.reopenTask('g'), isTrue);
      await h.engine.completeTask('g');
      await h.engine.idle();
      childBecomesRepeating();

      await h.engine.pull();
      await h.engine.idle();

      expect((await h.localTask('g'))!['status'], 'completed');
      await reconnect();
      await expectGrandchild('completed');
      await h.dispose();
    });

    test('§8.3 내 완료의 응답을 잃은 뒤 다른 기기가 하위를 다시 열고 반복을 켠 경우', () async {
      await setUpGrandchild();
      final setStatus = h.remote.rpcHandlers['set_task_status']!;
      var lost = false;
      h.remote.rpcHandlers['set_task_status'] = (args) {
        final result = setStatus(args);
        if (!lost) {
          lost = true;
          throw const RemoteException.network();
        }
        return result;
      };
      await h.engine.completeTask('x');
      await h.engine.idle();
      goOffline();
      h.clock.advance(const Duration(minutes: 1));
      h.remote.serverTaskById('c')!
        ..['status'] = 'open'
        ..['completed_at'] = null;
      childBecomesRepeating();

      await reconnectPullingFirst();

      await expectGrandchild('completed');
      await h.dispose();
    });

    test('§8.3 앞서 내가 되돌린 아래 할 일은 부모 완료에서 빠지면 열린 채다', () async {
      await setUpGrandchild();
      final g = h.remote.serverTaskById('g')!;
      g
        ..['status'] = 'completed'
        ..['completed_at'] = h.remote.nowText
        ..['version'] = (g['version']! as int) + 1
        ..['changed_at'] = h.remote.nowText;
      await h.engine.pull();
      await h.engine.idle();
      goOffline();
      expect(await h.engine.reopenTask('g'), isTrue);
      await h.engine.idle();
      h.remote.rejectUpdateFor['c'] = const RemoteException.network();
      await h.engine.updateTask('c', {'priority': 5});
      await h.engine.idle();
      await h.engine.completeTask('x');
      await h.engine.idle();
      childBecomesRepeating();

      await reconnect();

      await expectGrandchild('open');
      await h.dispose();
    });
  });

  group('§5.9.7 §8.2 늦게 반영된 당겨오기가 내 완료를 취소하지 않는다 (재13)', () {
    /// 반복 체크리스트에서 반복을 지우고 [more] 를 한 뒤 마지막 항목을 체크한다. 당겨오기는 `tasks` 를 읽은 뒤 붙잡는다.
    Future<(Future<void>, Completer<void>)> holdPull({
      Map<String, Object?>? more,
    }) async {
      await setUpChecklist(secondChecked: true);
      otherWrites(daily);
      await h.engine.pull();
      await h.engine.idle();
      notices.clear();
      goOffline();
      await edit(repeatRemoved);
      if (more != null) {
        await edit(more);
      }
      await check('i1');
      offline = false;
      h.remote.rejectUpdateFor.clear();
      var seenTasks = false;
      final gate = Completer<void>();
      h.remote.onFetch = (table) {
        if (table == 'tasks') {
          seenTasks = true;
        } else if (seenTasks && !gate.isCompleted) {
          h.remote.fetchGate ??= gate;
        }
      };
      final pull = h.engine.pull();
      await spin();
      return (pull, gate);
    }

    Future<void> releasePull(Completer<void> gate) async {
      h.remote.fetchGate = null;
      gate.complete();
      await spin();
    }

    Future<void> expectCompletedQuietly() async {
      h.remote.onFetch = null;
      await reconnect();
      expect(server()['repeat_rule'], isNull);
      expect(server()['status'], 'completed');
      expect((await local())['status'], 'completed');
      expect(notices, isEmpty);
      expect(await h.store.queueEntries(), isEmpty);
    }

    test('§5.9.7 완료를 보내는 중에 옛 반복 행이 반영돼도 안내하지 않는다', () async {
      final (pull, gate) = await holdPull();
      final rpc = Completer<void>();
      h.remote.rpcGate = rpc;
      h.clock.advance(const Duration(minutes: 5));
      final flush = h.engine.flush(force: true);
      await spin();
      await releasePull(gate);
      h.remote.rpcGate = null;
      rpc.complete();
      await flush;
      await pull;
      await h.engine.idle();

      await expectCompletedQuietly();
      await h.dispose();
    });

    test('§5.9.7 완료를 보내기 전에 옛 반복 행이 반영돼도 완료한다', () async {
      final (pull, gate) = await holdPull(more: {'priority': 5});
      final update = Completer<void>();
      h.remote.afterUpdate = (_, _) {
        if (!update.isCompleted) {
          h.remote.updateGate = update;
        }
      };
      h.clock.advance(const Duration(minutes: 5));
      final flush = h.engine.flush(force: true);
      await spin();
      await releasePull(gate);
      h.remote.updateGate = null;
      h.remote.afterUpdate = null;
      update.complete();
      await flush;
      await pull;
      await h.engine.idle();

      await expectCompletedQuietly();
      await h.dispose();
    });
  });

  group('§5.9.7 §8.3 닫기를 뺀 뒤의 대기열 (재14)', () {
    test('§8.3 반복 지우기가 거절돼 체크의 닫기를 빼도 뒤의 삭제는 들어간다', () async {
      await setUpChecklist(secondChecked: true);
      otherWrites(daily);
      await h.engine.pull();
      await h.engine.idle();
      goOffline();
      await edit(repeatRemoved);
      await check('i1');
      await h.engine.deleteTask('x');
      await h.engine.idle();
      offline = false;
      h.remote.rejectUpdateFor['x'] = const RemoteException(
        status: 400,
        message: 'VALIDATION',
      );
      for (var i = 0; i < 3; i++) {
        h.clock.advance(const Duration(minutes: 5));
        await h.engine.flush(force: true);
        await h.engine.idle();
      }

      await reconnect();

      expect(server()['status'], 'open');
      expect(server()['deleted_at'], isNotNull);
      expect((await local())['deleted_at'], isNotNull);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§5.9.7 전환의 본문 비우기가 남의 본문·반복과 부딪히면 뒤의 마지막 항목 체크는 닫지 않는다', () async {
      await setUpTask({'content': '가'});
      h.remote.installChecklistRpcs();
      final switchMode = h.remote.rpcHandlers['switch_task_to_checklist']!;
      var first = true;
      h.remote.rpcHandlers['switch_task_to_checklist'] = (args) {
        if (offline) {
          throw const RemoteException.network();
        }
        final result = switchMode(args)! as Map<String, Object?>;
        if (!first) {
          return result;
        }
        first = false;
        final answered = {
          ...result,
          'task': Map<String, Object?>.from(server()),
        };
        // 전환 직후, 본문을 비우기 전에 다른 기기가 본문을 쓰고 반복을 켰다.
        otherWrites({...daily, 'content': '남의 본문'});
        return answered;
      };
      final checkItem = h.remote.rpcHandlers['set_checklist_item_checked']!;
      var holdCheck = true;
      h.remote.rpcHandlers['set_checklist_item_checked'] = (args) {
        if (offline || holdCheck) {
          throw const RemoteException.network();
        }
        return checkItem(args);
      };
      goOffline();
      await h.engine.switchToChecklist('x');
      await h.engine.idle();
      for (final item in await h.store.allRows('checklist_items')) {
        await check(item['id']! as String);
      }
      // 닫은 뒤의 날짜 수정이 로컬에서 반복을 가린다: 전환의 응답에서 본 서버 행만이 알려 준다.
      await edit({
        'start_local': '2027-03-20T09:00:00',
        'due_local': '2027-03-20T11:00:00',
        'time_zone': 'Asia/Seoul',
      });
      offline = false;
      h.remote.rejectUpdateFor.clear();

      // 당겨오기 없이 보내기만 한다(당겨오기도 반복을 알려 주므로 끊는다). 체크는 끊겨 대기열에 남는다.
      h.remote.fetchErrors.addAll(
        List.filled(20, const RemoteException.network()),
      );
      h.clock.advance(const Duration(minutes: 5));
      await h.engine.flush(force: true);
      await h.engine.idle();

      final left = (await h.store.queueEntries()).singleWhere(
        (e) => e.payload['name'] == 'set_checklist_item_checked',
      );
      expect((left.payload['args']! as Map)['p_task_status'], isNull);

      holdCheck = false;
      h.remote.fetchErrors.clear();
      await reconnect();
      await expectStillRepeating();
      await h.dispose();
    });
  });

  group('§5.9.7 응답으로 version 만 받은 반복 할 일', () {
    test('§5.9.7 항목 체크 직후 당겨오기가 끊겨도 이어 누른 완료가 시리즈를 닫지 않는다', () async {
      await setUpChecklist();
      otherWrites(daily);
      h.remote.fetchErrors.addAll(
        List.filled(20, const RemoteException.network()),
      );
      await check('i1');
      expect((await local())['repeat_rule'], isNull, reason: '아직 받지 못했다');
      await h.engine.completeTask('x');
      await h.engine.idle();
      h.remote.fetchErrors.clear();

      await reconnect();

      await expectStillRepeating();
      await h.dispose();
    });
  });
}
