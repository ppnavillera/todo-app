import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 일정 열은 한 묶음으로 병합한다 (00 §8.3, 계약 5A A20·A20b).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  Future<void> setUpTask({List<String> reminders = const []}) async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.addTask({
      ...serverTask(
        id: 'x',
        changedAt: '2026-11-10T08:30:00.000000+00:00',
        title: '장보기',
      ),
      'content': '',
      'start_local': '2027-03-08T09:00:00',
      'due_local': '2027-03-08T11:00:00',
      'is_all_day': false,
      'is_floating': false,
      'time_zone': 'Asia/Seoul',
      'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1',
      'repeat_basis': 'preset',
      'repeat_first_date': '2027-03-08T09:00:00',
      'ex_dates': <String>[],
      'next_occurrence_at': '2027-03-09T00:00:00+00:00',
      'reminders': reminders,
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

  const moved = <String, Object?>{
    'start_local': '2027-03-12T09:00',
    'due_local': '2027-03-12T11:00',
    'repeat_first_date': '2027-03-12T09:00',
    'next_occurrence_at': '2027-03-13T00:00:00.000Z',
  };

  const removed = <String, Object?>{
    'start_local': null,
    'due_local': null,
    'is_all_day': false,
    'repeat_rule': null,
    'repeat_basis': null,
    'repeat_first_date': null,
    'next_occurrence_at': null,
    'reminders': <String>[],
  };

  group('§8.3 일정 열 묶음', () {
    test('§8.3 A20b 다른 기기가 반복만 바꾸면 내 날짜도 서버 값이 되고 안내한다', () async {
      await setUpTask();
      offline();
      await h.engine.updateTask('x', moved);
      await h.engine.idle();
      expect((await local())['start_local'], '2027-03-12T09:00');
      otherWrites({'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});

      await reconnect();

      expect(server()['start_local'], '2027-03-08T09:00:00');
      expect(server()['repeat_rule'], 'RRULE:FREQ=WEEKLY;INTERVAL=1');
      expect((await local())['start_local'], '2027-03-08T09:00:00');
      expect((await local())['due_local'], '2027-03-08T11:00:00');
      expect((await local())['repeat_rule'], 'RRULE:FREQ=WEEKLY;INTERVAL=1');
      expect(notices, hasLength(1));
      expect(notices.single.rowId, 'x');
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 U3 다른 기기가 날짜 화면 밖의 값만 바꾸면 내 날짜가 들어가고 안내가 없다', () async {
      await setUpTask();
      offline();
      await h.engine.updateTask('x', moved);
      await h.engine.idle();
      otherWrites({'title': '남의 제목'});

      await reconnect();

      expect(server()['start_local'], '2027-03-12T09:00');
      expect(server()['title'], '남의 제목');
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§8.3 A20 날짜 옮김이 먼저면 내 날짜 지우기와 알림 비우기를 버린다', () async {
      await setUpTask(reminders: ['TRIGGER:PT0S']);
      offline();
      await h.engine.updateTask('x', removed);
      await h.engine.idle();
      otherWrites({'start_local': '2027-03-20T09:00:00'});

      await reconnect();

      expect(server()['start_local'], '2027-03-20T09:00:00');
      expect(server()['reminders'], ['TRIGGER:PT0S']);
      expect(server()['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1');
      expect((await local())['reminders'], ['TRIGGER:PT0S']);
      expect(notices, hasLength(1));
      await h.dispose();
    });

    test('§8.3 오프라인에서 두 번 바꾼 날짜는 함께 버린다', () async {
      await setUpTask();
      offline();
      await h.engine.updateTask('x', moved);
      await h.engine.updateTask('x', {'start_local': '2027-03-12T08:00'});
      await h.engine.idle();
      otherWrites({'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});

      await reconnect();

      expect(server()['start_local'], '2027-03-08T09:00:00');
      expect((await local())['start_local'], '2027-03-08T09:00:00');
      expect(notices, hasLength(1));
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 앞의 제목 수정이 먼저 충돌해도 뒤의 날짜가 남의 날짜를 덮지 않는다', () async {
      await setUpTask();
      offline();
      await h.engine.updateTask('x', {'title': '내 제목'});
      await h.engine.updateTask('x', moved);
      await h.engine.idle();
      otherWrites({
        'start_local': '2027-03-20T09:00:00',
        'due_local': '2027-03-20T11:00:00',
      });

      await reconnect();

      expect(server()['title'], '내 제목');
      expect(server()['start_local'], '2027-03-20T09:00:00');
      expect(server()['due_local'], '2027-03-20T11:00:00');
      expect((await local())['start_local'], '2027-03-20T09:00:00');
      expect(notices, hasLength(1));
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 응답만 잃은 날짜 저장은 안내하지 않는다 (시각 표기가 달라도)', () async {
      await setUpTask();
      h.remote.applyThenHangUpdates = 0;
      offline();
      await h.engine.updateTask('x', moved);
      await h.engine.idle();
      // 서버에는 반영됐고 서버 표기로 돌아온다.
      otherWrites({
        'start_local': '2027-03-12T09:00:00',
        'due_local': '2027-03-12T11:00:00',
        'repeat_first_date': '2027-03-12T09:00:00',
        'next_occurrence_at': '2027-03-13T00:00:00+00:00',
      });

      await reconnect();

      expect(notices, isEmpty);
      expect(server()['version'], 2);
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 일정 열 없이 알림만 바꾼 것은 필드 단위다', () async {
      await setUpTask();
      offline();
      await h.engine.updateTask('x', {
        'reminders': ['TRIGGER:PT0S'],
      });
      await h.engine.idle();
      otherWrites({'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});

      await reconnect();

      expect(server()['reminders'], ['TRIGGER:PT0S']);
      expect(server()['repeat_rule'], 'RRULE:FREQ=WEEKLY;INTERVAL=1');
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§8.3 보내기 전에 당겨와도 충돌하면 서버 값과 안내다', () async {
      await setUpTask();
      offline();
      await h.engine.updateTask('x', moved);
      await h.engine.idle();
      otherWrites({'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});
      await h.engine.pull();
      await h.engine.idle();
      // 보내기 전까지는 내가 고른 일정 묶음 전체가 보인다.
      expect((await local())['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1');
      await h.engine.updateTask('x', {'priority': 3});
      await h.engine.idle();

      await reconnect();

      expect(server()['start_local'], '2027-03-08T09:00:00');
      expect(server()['priority'], 3);
      expect((await local())['repeat_rule'], 'RRULE:FREQ=WEEKLY;INTERVAL=1');
      expect(notices, hasLength(1));
      await h.dispose();
    });
  });
}
