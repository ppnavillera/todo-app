@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/errors/error_codes.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';
import 'package:todo_app/features/task_list/rejection_text.dart';

import '../../support/fake_remote.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 서버 T3(알림 수)·T5(할 일 수)는 같은 `LIMIT_EXCEEDED` 를 쓴다. `limit` 값으로 가린다 (Q258).
class _LimitRemote extends FakeRemote {
  _LimitRemote(super.clock) : super(userId: 'user-a');

  int limit = 2;

  Never _refuse() => throw RemoteException(
    status: 422,
    message: 'LIMIT_EXCEEDED',
    details: jsonEncode({'limit': limit, 'attempted': limit + 1}),
  );

  @override
  Future<void> insertTask(JsonRow row) async => _refuse();

  @override
  Future<void> insertRow(String table, JsonRow row) async => _refuse();

  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) async => _refuse();
}

void main() {
  late SyncHarness h;
  late _LimitRemote remote;
  late List<SyncNotice> notices;

  setUp(() async {
    final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    remote = _LimitRemote(clock);
    h = SyncHarness.create(clock: clock, remote: remote);
    await h.seedInbox();
    for (final (plan, reminders, tasks) in [
      ('free', 2, 99),
      ('pro', 5, 999),
    ]) {
      remote.tables['plan_limits']!.add(
        tableRow(
          'plan_limits',
          plan,
          changedAt: '2026-11-10T08:00:05.000000+00:00',
          extra: {'max_reminders': reminders, 'max_tasks_per_list': tasks},
        ),
      );
    }
    remote.addTask(
      serverTask(id: 'x', changedAt: '2026-11-10T08:00:00.000000+00:00'),
    );
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  Future<String> lastText() async {
    await h.engine.idle();
    await pumpEventQueue();
    final n = notices.lastWhere((n) => n.kind == SyncNoticeKind.saveFailed);
    return rejectionTextFor(
      h.store,
      code: n.code,
      table: n.table,
      rowId: n.rowId,
    );
  }

  Future<void> edit() => h.engine.updateTask('x', {
    'reminders': ['-PT0S', '-PT5M', '-PT10M'],
  });

  test('§5.10.1 알림 수 때문에 거절되면 알림 한도 글', () async {
    await edit();
    expect(
      await lastText(),
      '죄송합니다. 알림의 개수 제한에 도달했습니다. 지금 업그레이드하여 할 일마다 최대 5개의 알림을 추가하세요.',
    );
  });

  test('§5.10.1 Pro 한도에서 거절되면 올리라는 말이 없다', () async {
    remote.limit = 5;
    await edit();
    expect(await lastText(), '죄송합니다. 알림의 개수 제한에 도달했습니다.');
  });

  test('§7.1 할 일 수 때문에 거절되면 할 일 한도 글 그대로', () async {
    remote.limit = 99;
    await edit();
    expect(await lastText(), contains('할일의 개수 제한'));
  });

  test('§7.1 할 일 수 한도 값이 알림 한도 값과 같으면 가리지 않는다', () async {
    final row = (await h.store.getRow('plan_limits', 'free'))!;
    await h.store.putRow('plan_limits', {...row, 'max_tasks_per_list': 2});
    await edit();
    expect(await lastText(), contains('할일의 개수 제한'));
  });

  test('§7.1 할 일이 아닌 쓰기의 거절은 알림 한도로 보지 않는다', () async {
    await h.engine.createList('목록');
    await h.engine.idle();
    await pumpEventQueue();
    expect(
      [for (final n in notices) n.code],
      everyElement(isNot(startsWith(reminderLimitCodePrefix))),
    );
  });

  test('§5.10.1 새 할 일이 알림 수로 거절돼 남은 줄도 알림 한도 글', () async {
    await h.engine.createTask('새 할 일');
    expect(await lastText(), contains('알림의 개수 제한'));
    final failed = await visibleSyncError(h.store);
    expect(
      await rejectionTextFor(
        h.store,
        code: failed!.errorCode,
        table: failed.rejectedTable,
        rowId: failed.rejectedRowId,
      ),
      contains('알림의 개수 제한'),
    );
  });
}
