@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/sync_harness.dart';

/// 상단 고정 (spec §4.5 pinnedAt, Q112 [미확인], 4B-1 A26): 자기와 모든 자손 · 해제는 정책 · 일부만 성공.
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = await detailEngineHarness();
    await addServerTask(h, 'p');
    await addServerTask(h, 'c1', parentId: 'p');
    await addServerTask(h, 'c2', parentId: 'p');
    await addServerTask(h, 'g', parentId: 'c1');
    await addServerTask(h, 'other');
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();
  Future<void> settleAll() async {
    await h.engine.idle();
    await pumpEventQueue();
    await h.engine.idle();
  }

  Object? pinned(String id) => h.remote.serverTaskById(id)!['pinned_at'];
  Future<Object?> localPinned(String id) async =>
      (await h.localTask(id))!['pinned_at'];

  test('§4.5 Q112 정책: 해제할 때 자손도 푼다 (unpinAlsoUnpinsDescendants, [미확인])', () {
    expect(unpinAlsoUnpinsDescendants, isTrue);
  });

  test(
    '§4.5 pinnedAt A26 고정하면 부모·하위·손자의 pinned_at 이 모두 채워진다 (서버도), 다른 할 일은 그대로',
    () async {
      final ids = await h.engine.pinTask('p');
      expect(ids.toSet(), {'p', 'c1', 'c2', 'g'});
      expect(ids.first, 'p', reason: '자기 → 자손 순서');
      expect(await localPinned('g'), isNotNull, reason: '로컬 먼저');
      await settleAll();
      expect(
        [
          pinned('p'),
          pinned('c1'),
          pinned('c2'),
          pinned('g'),
        ].every((v) => v != null),
        isTrue,
      );
      expect(pinned('other'), isNull);
      expect(await entries(), isEmpty);
    },
  );

  test('§4.5 A26 해제하면 정책대로 자손도 null 이 된다', () async {
    await h.engine.pinTask('p');
    await settleAll();
    final ids = await h.engine.unpinTask('p');
    expect(ids.toSet(), {'p', 'c1', 'c2', 'g'});
    await settleAll();
    expect(
      [pinned('p'), pinned('c1'), pinned('c2'), pinned('g')],
      [null, null, null, null],
    );
  });

  test('§4.5 삭제 표시된 자손은 고정하지 않는다. 휴지통의 할 일은 고정하지 않는다', () async {
    await addServerTask(
      h,
      'gone',
      parentId: 'p',
      extra: {'deleted_at': '2026-11-10T09:00:01.000000+00:00'},
    );
    await addServerTask(
      h,
      'trash',
      extra: {'deleted_at': '2026-11-10T09:00:01.000000+00:00'},
    );
    expect(await h.engine.pinTask('p'), isNot(contains('gone')));
    expect(await h.engine.pinTask('trash'), isEmpty);
  });

  test(
    '§4.5 일부만 성공(위험 5): 하위 c2 의 고정을 서버가 거절하면(LIST_CLOSED) 나머지는 고정되고 c2 만 로컬이 서버 상태(null)로 돌아오며 안내가 난다',
    () async {
      h.remote.rejectUpdateFor['c2'] = const RemoteException(
        status: 403,
        message: 'LIST_CLOSED',
      );
      await h.engine.pinTask('p');
      await settleAll();
      expect(
        [
          pinned('p') != null,
          pinned('c1') != null,
          pinned('g') != null,
          pinned('c2'),
        ],
        [true, true, true, null],
      );
      expect(await localPinned('c2'), isNull, reason: '로컬이 서버 상태로 돌아온다');
      expect(await localPinned('p'), isNotNull);
      expect(await entries(), isEmpty);
      expect(notices.map((n) => (n.kind, n.code, n.table, n.rowId)).toList(), [
        (SyncNoticeKind.saveFailed, 'LIST_CLOSED', 'tasks', 'c2'),
      ]);
    },
  );

  test(
    '§8.3 U1 일부만 성공: 하위 c1 을 다른 기기가 먼저 고정했으면(같은 필드 충돌) c1 은 서버 값을 따르고 「다른 기기에서 바뀜」 안내, 나머지는 고정된다',
    () async {
      serverEdit(h, 'tasks', 'c1', {
        'pinned_at': '2026-11-10T08:30:00.000000+00:00',
      });
      await h.engine.pinTask('p');
      await settleAll();
      expect(pinned('c1'), '2026-11-10T08:30:00.000000+00:00');
      expect(
        (await h.localTask('c1'))!['pinned_at'],
        '2026-11-10T08:30:00.000000+00:00',
      );
      expect(
        [pinned('p') != null, pinned('c2') != null, pinned('g') != null],
        [true, true, true],
      );
      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
    },
  );
}
