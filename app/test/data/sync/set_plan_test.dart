import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 5A 계약 4.6 (결5·결15, spec §4.1·§7.4): R15 `set_plan` 은 대기열 없이 바로 부르고, 성공할 때만 로컬 plan 을 바꾼다.
void main() {
  Future<SyncHarness> open({bool withRow = true}) async {
    final h = SyncHarness.create();
    h.remote.installSetPlan();
    if (withRow) {
      h.remote.tables['entitlements']!.add(
        tableRow(
          'entitlements',
          'e1',
          changedAt: '2026-11-10T08:00:07.000000+00:00',
          extra: {'plan': 'free'},
        ),
      );
    }
    await h.seedInbox();
    h.remote.rpcCalls.clear();
    addTearDown(h.dispose);
    return h;
  }

  Future<List<Object?>> localPlans(SyncHarness h) async => [
    for (final row in await h.store.allRows('entitlements')) row['plan'],
  ];

  test(
    '§4.1 R15 켜면 set_plan(pro), 끄면 set_plan(free) 를 부르고 로컬을 바로 바꾼다',
    () async {
      final h = await open();

      expect(await h.engine.setPlan(pro: true), isTrue);
      expect(await localPlans(h), ['pro']);
      expect(await h.engine.setPlan(pro: false), isTrue);
      expect(await localPlans(h), ['free']);

      expect(h.remote.rpcCalls.map((c) => (c.name, c.args['p_new_plan'])), [
        ('set_plan', 'pro'),
        ('set_plan', 'free'),
      ]);
      await h.engine.idle();
      expect(await localPlans(h), ['free'], reason: '뒤따른 당겨오기도 같다');
    },
  );

  test('§4.1 R15 당겨온 행이 없어도 성공하면 로컬이 pro 다', () async {
    final h = await open(withRow: false);

    expect(await h.engine.setPlan(pro: true), isTrue);

    expect(await localPlans(h), ['pro']);
  });

  test('§4.1 R15 오프라인이면 false, 로컬은 그대로이고 대기열에 넣지 않아 나중에도 보내지 않는다', () async {
    final h = await open();
    h.remote.rpcErrors.add(const RemoteException.network('offline'));

    expect(await h.engine.setPlan(pro: true), isFalse);

    expect(await localPlans(h), ['free']);
    expect(await h.store.queueEntries(), isEmpty);
    await h.engine.flush(force: true);
    await h.engine.idle();
    expect(h.remote.rpcCalls, hasLength(1));
    expect(h.remote.tables['entitlements']!.single['plan'], 'free');
  });

  test('§4.1 R15 만료된 토큰(401)은 세션을 한 번 갱신하고 다시 부른다', () async {
    final h = await open();
    h.remote.rpcErrors.add(
      const RemoteException(status: 401, message: 'JWT expired'),
    );

    expect(await h.engine.setPlan(pro: true), isTrue);

    expect(h.refresher.refreshCount, 1);
    expect(await localPlans(h), ['pro']);
  });
}
