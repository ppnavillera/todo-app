@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/sync_harness.dart';

/// 텍스트 ↔ 체크리스트 변환 (spec §5.4, Q106, R10, 4B-1 A17·C7).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  Future<void> start({bool pro = false}) async {
    h = await detailEngineHarness(pro: pro);
    notices = [];
    h.engine.notices.listen(notices.add);
  }

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();
  String lines(int n) => [for (var i = 1; i <= n; i++) '줄$i'].join('\n');
  List<JsonRow> serverItems(String taskId) => [
    for (final c in h.remote.tables['checklist_items']!)
      if (c['task_id'] == taskId) c,
  ];
  Future<List<JsonRow>> localItems(String taskId) async => [
    for (final c in await h.store.allRows('checklist_items'))
      if (c['task_id'] == taskId) c,
  ];

  group('§5.4 텍스트 → 체크리스트 (R10)', () {
    test(
      '§5.4 A17 본문 5줄 → 항목 5개, 로컬 먼저(모드·항목·본문 비움)이고 서버에도 같은 ID 로 항목 5행·kind=checklist·본문 빈 문자열',
      () async {
        await start();
        await addServerTask(h, 'x', content: lines(5));
        expect(
          await h.engine.switchToChecklist('x'),
          ModeSwitchResult.switched,
        );

        final local = (await h.localTask('x'))!;
        expect(
          [local['kind'], local['content']],
          ['checklist', ''],
          reason: '로컬 먼저',
        );
        final items = await localItems('x');
        expect(items.map((i) => i['title']).toList(), [
          '줄1',
          '줄2',
          '줄3',
          '줄4',
          '줄5',
        ]);

        await h.engine.idle();
        await pumpEventQueue();
        final server = h.remote.serverTaskById('x')!;
        expect([server['kind'], server['content']], ['checklist', '']);
        expect(
          serverItems('x').map((i) => i['id']).toSet(),
          items.map((i) => i['id']).toSet(),
          reason: '항목 ID 는 클라이언트가 만들어 서버가 그대로 쓴다',
        );
        expect(await entries(), isEmpty);
      },
    );

    test(
      '§5.4 순서: 본문 저장은 화면이 먼저 하고, 엔진은 R10(본문을 받지 않음) → R10 성공 뒤 본문 비우기 한 번 순서로 보낸다',
      () async {
        await start();
        await addServerTask(h, 'x', content: lines(2));
        await h.engine.switchToChecklist('x');
        await h.engine.idle();
        await pumpEventQueue();
        expect(
          h.remote.callLog
              .where((c) => c.startsWith('rpc:') || c.startsWith('update:'))
              .toList(),
          ['rpc:switch_task_to_checklist', 'update:tasks:x'],
        );
        expect(
          h.remote.rpcCalls.single.args.containsKey('p_content'),
          isFalse,
          reason: 'R10 은 본문을 받지 않는다',
        );
        expect(h.remote.updateCalls.single.changes, {'content': ''});
        expect(
          h.remote.updateCalls.single.expectedVersion,
          2,
          reason: 'R10 이 올린 version 으로 보낸다',
        );
      },
    );

    test(
      '§5.4 경계: 항목 19개(19줄)는 바뀌고, 20줄은 「하위 할일의 개수 제한」으로 막혀 아무것도 쓰지 않는다 (모드·본문 그대로, 대기열·호출 없음)',
      () async {
        await start();
        await addServerTask(h, 'ok19', content: lines(19));
        await addServerTask(h, 'no20', content: lines(20));
        expect(
          await h.engine.switchToChecklist('ok19'),
          ModeSwitchResult.switched,
        );
        await h.engine.idle();
        h.remote.rpcCalls.clear();

        expect(
          await h.engine.switchToChecklist('no20'),
          ModeSwitchResult.limitReached,
        );
        final local = (await h.localTask('no20'))!;
        expect(
          [local['kind'], local['content']],
          ['text', lines(20)],
          reason: '본문 보존(C7)',
        );
        expect(await localItems('no20'), isEmpty);
        expect(await entries(), isEmpty);
        expect(h.remote.rpcCalls, isEmpty);
      },
    );

    test(
      '§5.4 경계: 1줄·5줄·빈 본문(0줄)은 모두 바뀐다. 빈 본문은 비울 것이 없어 R10 하나만 나간다',
      () async {
        await start();
        for (final (id, n) in [('a', 1), ('b', 5), ('c', 0)]) {
          await addServerTask(h, id, content: n == 0 ? '' : lines(n));
          expect(
            await h.engine.switchToChecklist(id),
            ModeSwitchResult.switched,
            reason: id,
          );
        }
        await h.engine.idle();
        await pumpEventQueue();
        expect(
          [
            for (final id in ['a', 'b', 'c']) serverItems(id).length,
          ],
          [1, 5, 0],
        );
        expect(h.remote.updateCalls.map((c) => c.id).toList(), [
          'a',
          'b',
        ], reason: '빈 본문은 본문 비우기 수정이 없다');
      },
    );

    test('§5.4 Pro 는 한도를 검사하지 않는다 (R15 → pro): 20줄이 바뀐다', () async {
      await start(pro: true);
      await addServerTask(h, 'x', content: lines(20));
      expect(await h.engine.switchToChecklist('x'), ModeSwitchResult.switched);
      await h.engine.idle();
      await pumpEventQueue();
      expect(serverItems('x'), hasLength(20));
    });

    test(
      '§5.4 C7 서버가 R10 을 거절하면(LIMIT_EXCEEDED) 로컬의 모드·항목·본문이 모두 되돌아가고 안내가 난다 (본문이 지워진 채 모드만 그대로인 상태 없음)',
      () async {
        await start();
        await addServerTask(h, 'x', content: lines(3));
        h.remote.rpcErrors.add(
          const RemoteException(status: 400, message: 'LIMIT_EXCEEDED'),
        );
        await h.engine.switchToChecklist('x');
        expect(
          (await h.localTask('x'))!['kind'],
          'checklist',
          reason: '거절 전에는 로컬 먼저',
        );
        await h.engine.idle();
        await pumpEventQueue();

        final local = (await h.localTask('x'))!;
        expect([local['kind'], local['content']], ['text', lines(3)]);
        expect(await localItems('x'), isEmpty, reason: '유령 항목 없음');
        expect(await entries(), isEmpty);
        expect(
          h.remote.updateCalls,
          isEmpty,
          reason: 'R10 이 거절되면 본문 비우기도 보내지 않는다',
        );
        expect(
          notices.map((n) => (n.kind, n.code, n.table, n.rowId)).toList(),
          [
            (
              SyncNoticeKind.saveFailed,
              'LIMIT_EXCEEDED',
              'checklist_items',
              'x',
            ),
          ],
        );
      },
    );

    test(
      '§5.4 R10 은 성공했는데 본문 비우기가 네트워크로 실패하면 다시 보내도 항목이 두 번 생기지 않는다 (R10 멱등: 첫 항목 ID)',
      () async {
        await start();
        await addServerTask(h, 'x', content: lines(3));
        h.remote.updateErrors.add(const RemoteException.network());
        await h.engine.switchToChecklist('x');
        await h.engine.idle();
        expect((await entries()).single.isPending, isTrue);
        expect(serverItems('x'), hasLength(3));

        h.scheduler.advance(const Duration(seconds: 60));
        await h.engine.idle();
        await pumpEventQueue();
        expect(serverItems('x'), hasLength(3), reason: '다시 보내도 항목은 3개');
        expect(h.remote.serverTaskById('x')!['content'], '');
        expect(await entries(), isEmpty);
      },
    );

    test('§5.4 노트·이미 체크리스트·휴지통의 할 일은 바꿀 수 없다 (notAllowed)', () async {
      await start();
      await addServerTask(h, 'note', kind: 'note', content: lines(2));
      await addServerTask(h, 'chk', kind: 'checklist');
      await addServerTask(
        h,
        'del',
        content: 'a',
        extra: {'deleted_at': '2026-11-10T09:00:01.000000+00:00'},
      );
      for (final id in ['note', 'chk', 'del']) {
        expect(
          await h.engine.switchToChecklist(id),
          ModeSwitchResult.notAllowed,
          reason: id,
        );
      }
      expect(await entries(), isEmpty);
    });
  });

  group('§5.4 체크리스트 → 텍스트 (Q106 [추정], 확인 없이 바로)', () {
    test(
      '§5.4 Q106 항목 제목이 줄바꿈으로 본문 뒤에 붙고 항목은 삭제 표시된다 (서버 content·deleted_at 도 반영)',
      () async {
        await start();
        await addServerTask(h, 'x', kind: 'checklist', content: '메모');
        await addServerItem(h, 'i1', 'x', title: '가', order: 1);
        await addServerItem(h, 'i2', 'x', title: '나', order: 2);
        expect(await h.engine.switchToText('x'), isTrue);
        final local = (await h.localTask('x'))!;
        expect([local['kind'], local['content']], ['text', '메모\n가\n나']);
        await h.engine.idle();
        await pumpEventQueue();
        expect(
          [
            h.remote.serverTaskById('x')!['kind'],
            h.remote.serverTaskById('x')!['content'],
          ],
          ['text', '메모\n가\n나'],
        );
        expect(serverItems('x').every((i) => i['deleted_at'] != null), isTrue);
        expect(await entries(), isEmpty);
      },
    );

    test('§5.4 Q106 본문이 비어 있으면 항목 제목만이 본문이 된다. 텍스트 할 일에는 아무 일도 없다', () async {
      await start();
      await addServerTask(h, 'x', kind: 'checklist');
      await addServerItem(h, 'i1', 'x', title: '가');
      await addServerTask(h, 'plain');
      expect(await h.engine.switchToText('x'), isTrue);
      expect((await h.localTask('x'))!['content'], '가');
      expect(await h.engine.switchToText('plain'), isFalse);
    });
  });
}
