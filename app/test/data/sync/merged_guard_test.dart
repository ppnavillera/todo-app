import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// main 의 「내가 올린 만큼」과 5A 의 일정 보호를 함께 남긴 곳 (00 §8.3). `sprint-5A-wire.md` 의 「main 을 합치기 전에 견준 것」
/// 표에서 다른 시험이 지키지 않던 줄이다: 서버가 돌려준 행에 남의 일정이 섞이면 뒤에 선 쓰기의 version 을 올리지 않는다.
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;
  late tz.Location seoul;

  setUpAll(() {
    ensureTimeZoneDatabase();
    seoul = tz.getLocation('Asia/Seoul');
  });

  const theirs = '2027-03-20T09:00:00';

  Future<void> setUpTask({String kind = 'checklist'}) async {
    h = await detailEngineHarness();
    h.remote.installRepeatScope();
    h.remote.addTask({
      ...serverTask(
        id: 'x',
        changedAt: '2026-11-10T08:30:00.000000+00:00',
        title: '장보기',
      ),
      'content': kind == 'text' ? '우유' : '',
      'kind': kind,
      'status': 'open',
      'completed_at': null,
      'progress': 0,
      'start_local': '2027-03-08T09:00:00',
      'due_local': null,
      'is_all_day': false,
      'time_zone': 'Asia/Seoul',
      'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1',
      'repeat_basis': 'preset',
      'repeat_first_date': '2027-03-08T09:00:00',
      'next_occurrence_at': '2027-03-09T00:00:00+00:00',
      'ex_dates': <String>[],
      'reminders': <String>[],
    });
    await h.engine.pull();
    await h.engine.idle();
    if (kind == 'checklist') {
      await addServerItem(h, 'gi1', 'x', order: 1);
      await addServerItem(h, 'gi2', 'x', order: 2);
    }
    notices = [];
    h.engine.notices.listen(notices.add);
  }

  Map<String, Object?> server() => h.remote.serverTaskById('x')!;

  Future<Map<String, Object?>> local() async => (await h.localTask('x'))!;

  void otherMoves() {
    h.clock.advance(const Duration(seconds: 1));
    server()
      ..['start_local'] = theirs
      ..['version'] = (server()['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  void offline() {
    for (final id in ['x', 'gi1']) {
      h.remote.rejectUpdateFor[id] = const RemoteException.network();
    }
    for (final name in [...h.remote.rpcHandlers.keys]) {
      final handler = h.remote.rpcHandlers[name]!;
      h.remote.rpcHandlers[name] = (args) {
        if (h.remote.rejectUpdateFor.isNotEmpty) {
          throw const RemoteException.network();
        }
        return handler(args);
      };
    }
  }

  Future<void> reconnect() async {
    h.remote.rejectUpdateFor.clear();
    for (var i = 0; i < 2; i++) {
      h.clock.advance(const Duration(minutes: 5));
      await h.engine.flush(force: true);
      await h.engine.idle();
      await h.engine.pull();
      await h.engine.idle();
    }
  }

  Future<void> skip() async {
    await h.engine.skipRepeat('x', seen: await local(), deviceZone: seoul);
    await h.engine.idle();
  }

  /// 남의 날짜가 남고, 내 건너뛰기가 버려진 것을 알린다.
  Future<void> expectTheirsKept() async {
    expect(server()['start_local'], startsWith('2027-03-20T09:00'));
    expect((await local())['start_local'], server()['start_local']);
    expect(
      notices.map((n) => n.kind),
      contains(SyncNoticeKind.changedElsewhere),
    );
    expect(await h.store.queueEntries(), isEmpty);
    await h.dispose();
  }

  test('§8.3 수정의 응답에 남의 일정이 섞이면 뒤의 건너뛰기를 올리지 않는다', () async {
    await setUpTask();
    offline();
    await h.engine.updateTask('x', {'title': '새'});
    await skip();
    var once = true;
    h.remote.afterUpdate = (table, row) {
      if (once) {
        once = false;
        otherMoves();
      }
    };
    await reconnect();

    await expectTheirsKept();
  });

  test('§8.3 항목 체크(R9)의 응답에 남의 일정이 섞이면 뒤의 건너뛰기를 올리지 않는다', () async {
    await setUpTask();
    offline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await skip();
    otherMoves();
    await reconnect();

    await expectTheirsKept();
  });

  test('§8.3 남의 일정과 충돌해 다시 보낸 전환(R10) 뒤의 건너뛰기를 올리지 않는다', () async {
    await setUpTask(kind: 'text');
    offline();
    await h.engine.switchToChecklist('x');
    await h.engine.idle();
    await skip();
    otherMoves();
    await reconnect();

    await expectTheirsKept();
  });

  test('§8.3 다시 보낸 전환(R10)이 남의 일정을 돌려주면 뒤의 건너뛰기를 올리지 않는다', () async {
    await setUpTask(kind: 'text');
    offline();
    await h.engine.switchToChecklist('x');
    await h.engine.idle();
    await skip();
    final switching = h.remote.rpcHandlers['switch_task_to_checklist']!;
    var lose = true;
    h.remote.rpcHandlers['switch_task_to_checklist'] = (args) {
      final result = switching(args);
      if (lose) {
        lose = false;
        otherMoves();
        throw const RemoteException.network('response lost');
      }
      return result;
    };
    await reconnect();

    await expectTheirsKept();
  });
}
