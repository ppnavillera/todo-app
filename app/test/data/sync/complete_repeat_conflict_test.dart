import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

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
}
