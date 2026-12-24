@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/limits.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/sync_harness.dart';

/// 체크리스트 항목 한도 (spec §4.1, T6, Q7, 4B-1 A22): 로컬 미리 막기 + 서버 거절 되돌림.
void main() {
  late SyncHarness h;
  var opened = false;
  late List<SyncNotice> notices;

  /// 한도를 작게(무료 3·Pro 5) 두고 항목 [count] 개가 있는 체크리스트 할 일 `x`.
  Future<void> start({int count = 0, bool pro = false}) async {
    h = await detailEngineHarness(pro: pro, freeItems: 3, proItems: 5);
    opened = true;
    notices = [];
    h.engine.notices.listen(notices.add);
    await addServerTask(h, 'x', kind: 'checklist');
    for (var i = 1; i <= count; i++) {
      await addServerItem(h, 'i$i', 'x', order: i.toDouble());
    }
  }

  tearDown(() async {
    if (opened) {
      await h.dispose();
      opened = false;
    }
  });

  Future<List<QueueEntry>> entries() => h.store.queueEntries();
  Future<int> localCount() async => (await h.store.allRows(
    'checklist_items',
  )).where((i) => i['task_id'] == 'x' && i['deleted_at'] == null).length;

  group('§4.1 항목 한도 규칙 (checklistItemAddAllowed)', () {
    test(
      '§4.1 경계: 지금 항목 수가 한도보다 작아야 하나 더 넣을 수 있다 — 무료 18→19 가능, 19 에서 불가, Pro 198→199 가능, 199 불가',
      () {
        bool ok(int n, {required bool pro}) => checklistItemAddAllowed(
          itemCount: n,
          isPro: pro,
          freeLimit: 19,
          proLimit: 199,
        );
        expect(
          [
            ok(18, pro: false),
            ok(19, pro: false),
            ok(198, pro: true),
            ok(199, pro: true),
            ok(19, pro: true),
          ],
          [true, false, true, false, true],
        );
      },
    );
  });

  group('§4.1 로컬 미리 막기', () {
    test('§4.1 A22 한도 아래면 항목이 로컬에 바로 생기고 서버에도 같은 ID 로 간다', () async {
      await start(count: 2);
      final (result, id) = await h.engine.addChecklistItem('x', ' 셋째 ');
      expect(result, AddItemResult.added);
      expect(await localCount(), 3, reason: '로컬 먼저');
      await h.engine.idle();
      await pumpEventQueue();
      final server = h.remote.serverRow('checklist_items', id!)!;
      expect(
        [server['title'], server['task_id'], server['sort_order']],
        ['셋째', 'x', 3.0],
      );
    });

    test('§4.1 A22 한도에 닿으면(3개) 더 넣지 않는다: 항목이 생기지 않고 대기열·서버 호출 없음', () async {
      await start(count: 3);
      h.remote.insertedRows.clear();
      final (result, id) = await h.engine.addChecklistItem('x', '넷째');
      expect([result, id], [AddItemResult.limitReached, null]);
      expect(await localCount(), 3);
      expect(await entries(), isEmpty);
      expect(h.remote.insertedRows, isEmpty);
    });

    test('§4.1 Pro 는 Pro 한도로 본다: 무료 한도(3)를 넘겨도 들어가고 Pro 한도(5)에서 막힌다', () async {
      await start(count: 3, pro: true);
      expect(
        (await h.engine.addChecklistItem('x', '넷째')).$1,
        AddItemResult.added,
      );
      expect(
        (await h.engine.addChecklistItem('x', '다섯째')).$1,
        AddItemResult.added,
      );
      expect(
        (await h.engine.addChecklistItem('x', '여섯째')).$1,
        AddItemResult.limitReached,
      );
    });

    test(
      '§4.1 한도 값을 아직 못 읽었으면 막지 않고 서버가 판정한다. 빈 제목·체크리스트가 아닌 할 일은 넣지 않는다',
      () async {
        h = SyncHarness.create();
        opened = true;
        await h.seedInbox();
        await addServerTask(h, 'x', kind: 'checklist');
        await addServerTask(h, 'plain');
        expect(
          (await h.engine.addChecklistItem('x', '하나')).$1,
          AddItemResult.added,
        );
        expect(
          (await h.engine.addChecklistItem('x', '  ')).$1,
          AddItemResult.notAllowed,
        );
        expect(
          (await h.engine.addChecklistItem('plain', '하나')).$1,
          AddItemResult.notAllowed,
        );
      },
    );
  });

  group('§4.1 서버가 거절할 때 (T6, A22 서버 거절 경로)', () {
    test(
      '§4.1 로컬은 한도 아래인데 서버가 LIMIT_EXCEEDED 로 거절하면 항목을 화면에 남기고(kept) 거절 코드·대상(checklist_items)을 실은 안내가 난다',
      () async {
        await start(count: 1);
        h.remote.insertRowErrors.add(
          const RemoteException(status: 400, message: 'LIMIT_EXCEEDED'),
        );
        final (_, id) = await h.engine.addChecklistItem('x', '거절될 항목');
        expect(await localCount(), 2, reason: '거절 전에는 로컬 먼저');
        await h.engine.idle();
        await pumpEventQueue();
        expect(await localCount(), 2, reason: '사용자가 쓴 글은 남는다 (C5)');
        expect(await h.store.getRow('checklist_items', id!), isNotNull);
        expect((await entries()).single.status, queueKept);
        expect(await h.store.watchSyncError().first, 'LIMIT_EXCEEDED');
        expect(
          notices.map((n) => (n.kind, n.code, n.table, n.rowId)).toList(),
          [
            (
              SyncNoticeKind.saveFailed,
              'LIMIT_EXCEEDED',
              'checklist_items',
              id,
            ),
          ],
        );
      },
    );

    test('§4.1 항목을 연달아 더할 때(오프라인) 서버가 한 건을 거절해도 앞뒤 항목은 남는다', () async {
      await start();
      h.remote.insertRowErrors.add(
        const RemoteException(status: 400, message: 'LIMIT_EXCEEDED'),
      );
      final (_, a) = await h.engine.addChecklistItem('x', '가');
      final (_, b) = await h.engine.addChecklistItem('x', '나');
      await h.engine.idle();
      await pumpEventQueue();
      await h.engine.idle();
      expect(await h.store.getRow('checklist_items', a!), isNotNull);
      expect(h.remote.serverRow('checklist_items', a), isNull);
      expect(await h.store.getRow('checklist_items', b!), isNotNull);
      expect(h.remote.serverRow('checklist_items', b), isNotNull);
    });
  });

  group('§4.6 항목 고치기·지우기', () {
    test('§4.6 제목을 고치면 그 항목만 바뀌고, 비우면 삭제 표시한다 (서버 deleted_at)', () async {
      await start(count: 2);
      await h.engine.renameChecklistItem('i1', '  바뀜 ');
      expect((await h.store.getRow('checklist_items', 'i1'))!['title'], '바뀜');
      await h.engine.renameChecklistItem('i2', '   ');
      expect(
        (await h.store.getRow('checklist_items', 'i2'))!['deleted_at'],
        isNotNull,
      );
      await h.engine.idle();
      await pumpEventQueue();
      expect(h.remote.serverRow('checklist_items', 'i1')!['title'], '바뀜');
      expect(
        h.remote.serverRow('checklist_items', 'i2')!['deleted_at'],
        isNotNull,
      );
    });
  });
}
