import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 부모 완료가 함께 닫은 하위의 version 은 뒤에 기다리는 쓰기가 없어도 로컬에 받는다 (§5.5, 00 §8.3). 두 기기 무작위 시험에서
/// 찾았다: version 이 뒤처진 채면 당겨오기 전에 누른 하위의 되돌리기가 충돌로 버려진다.
void main() {
  const at = '2026-11-10T08:30:00.000000+00:00';

  Future<SyncHarness> tree() async {
    final h = await detailEngineHarness();
    for (final (id, parent) in [('p', null), ('k', 'p')]) {
      h.remote.addTask({
        ...serverTask(id: id, changedAt: at, title: id),
        'parent_id': parent,
        'status': 'open',
        'completed_at': null,
      });
    }
    await h.engine.pull();
    await h.engine.idle();
    return h;
  }

  /// 당겨오기가 아직 오지 않은 상태로 둔다.
  void holdPulls(SyncHarness h) => h.remote.fetchErrors.addAll(
    List.filled(50, const RemoteException.network()),
  );

  Future<void> completeThenReopen(SyncHarness h) async {
    holdPulls(h);
    await h.engine.completeTask('p');
    await h.engine.idle();
    await h.engine.reopenTask('k');
    await h.engine.flush(force: true); // 당겨오기 실패의 재시도 시간을 기다리지 않는다
    await h.engine.idle();
  }

  test('§5.5 부모를 완료한 바로 뒤에 하위를 되돌리면 그대로 들어간다', () async {
    final h = await tree();
    final notices = <SyncNotice>[];
    h.engine.notices.listen(notices.add);

    await completeThenReopen(h);

    expect(h.remote.serverTaskById('k')!['status'], 'open');
    expect((await h.localTask('k'))!['status'], 'open');
    expect(
      (await h.localTask('k'))!['version'],
      h.remote.serverTaskById('k')!['version'],
    );
    expect(notices, isEmpty);
    expect(await h.store.queueEntries(), isEmpty);
    await h.dispose();
  });

  test('§8.3 그 사이 남이 하위의 제목을 바꿨으면 그 제목도 받는다', () async {
    final h = await tree();
    final complete = h.remote.rpcHandlers['set_task_status']!;
    var first = true;
    h.remote.rpcHandlers['set_task_status'] = (args) {
      if (first) {
        first = false;
        final row = h.remote.serverTaskById('k')!;
        row
          ..['title'] = '남의 제목'
          ..['version'] = (row['version']! as int) + 1
          ..['changed_at'] = h.remote.nowText;
      }
      return complete(args);
    };

    holdPulls(h);
    await h.engine.completeTask('p');
    await h.engine.idle();

    expect((await h.localTask('k'))!['title'], '남의 제목');
    expect(
      (await h.localTask('k'))!['version'],
      h.remote.serverTaskById('k')!['version'],
    );
    await h.dispose();
  });
}
