@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_messages.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 4B-1 상세 편집이 보내는 쓰기(제목·본문 자동 저장)를 엔진·가짜 원격·가짜 시계로 끝까지 돌린다 (ITEM-140·141, A8·A11).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.addTask(
      serverTask(
        id: 'x',
        changedAt: '2026-11-10T09:00:01.000000+00:00',
        title: '가',
        version: 1,
      ),
    );
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();

  void serverEdits(Map<String, Object?> changes) {
    h.remote.serverTaskById('x')!
      ..addAll(changes)
      ..['version'] = (h.remote.serverTaskById('x')!['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  group('§7.1 당겨오기 전에 고친 값이 서버에서 거절될 때 (T2·R9, A11)', () {
    for (final (code, status) in [('LIST_CLOSED', 403), ('IN_TRASH', 403)]) {
      test(
        '§7.1 $code: 제목 자동 저장이 거절되면 로컬을 서버 행으로 되돌리고 대기열을 비우며 거절 코드를 실은 안내를 낸다',
        () async {
          h.remote.updateErrors.add(
            RemoteException(status: status, message: code),
          );
          await h.engine.updateTask('x', {
            'title': '고친 제목',
            'content': '고친 본문',
          }, autosave: true);
          expect((await h.localTask('x'))!['title'], '고친 제목', reason: '로컬 먼저');
          await h.engine.idle();
          await pumpEventQueue();

          final local = (await h.localTask('x'))!;
          expect(
            [local['title'], local['content']],
            ['가', ''],
            reason: '서버 값으로 되돌림',
          );
          final left = (await entries()).single;
          expect(left.status, queueHeld, reason: '실패 항목이 아니라 보관한 글이다');
          expect(left.payload['held'], {
            'table': 'tasks',
            'id': 'x',
            'title': '고친 제목',
            'content': '고친 본문',
          });
          expect(
            notices.map((n) => (n.kind, n.code, n.table, n.rowId)).toList(),
            [(SyncNoticeKind.saveFailed, code, 'tasks', 'x')],
          );
        },
      );
    }

    test('§7.1 안내 코드는 할 일/노트 문구로 바뀐다 (보관 · 휴지통)', () {
      expect(serverRejectionText('LIST_CLOSED'), '보관된 목록의 작업은 편집할 수 없습니다.');
      expect(
        serverRejectionText('LIST_CLOSED', isNote: true),
        '보관된 목록의 메모는 편집할 수 없습니다.',
      );
      expect(serverRejectionText('IN_TRASH'), '휴지통의 작업은 편집할 수 없습니다.');
      expect(
        serverRejectionText('IN_TRASH', isNote: true),
        '휴지통의 노트는 편집할 수 없습니다.',
      );
    });

    test('§7.1 다른 거절(VALIDATION)도 서버 값으로 되돌리고 안내하며 글은 보관한다', () async {
      h.remote.updateErrors.add(
        const RemoteException(status: 400, message: 'VALIDATION'),
      );
      await h.engine.updateTask('x', {'title': '고친 제목'}, autosave: true);
      await h.engine.idle();
      await pumpEventQueue();
      expect((await h.localTask('x'))!['title'], '가');
      expect((await entries()).single.status, queueHeld);
      expect(notices.map((n) => (n.kind, n.code)), [
        (SyncNoticeKind.saveFailed, 'VALIDATION'),
      ]);
    });
  });

  group('§8.3 상세 저장 경로의 충돌 (U1·U2·U3)', () {
    test(
      '§8.3 U2 제목·본문을 한꺼번에 자동 저장하는 사이 다른 기기가 둘 다 고쳤다 → 내 값을 다시 적용하고, 덮인 글은 보관·안내 1번',
      () async {
        serverEdits({'title': 'B', 'content': '서버 본문'});
        await h.engine.updateTask('x', {
          'title': 'C',
          'content': '내 본문',
        }, autosave: true);
        await h.engine.idle();
        await pumpEventQueue();
        final server = h.remote.serverTaskById('x')!;
        expect([server['title'], server['content']], ['C', '내 본문']);
        expect(
          [
            (await h.localTask('x'))!['title'],
            (await h.localTask('x'))!['content'],
          ],
          ['C', '내 본문'],
        );
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
        final held = [
          for (final entry in await h.store.queueEntries())
            if (entry.status == queueHeld) entry.payload['held']! as Map,
        ];
        expect(
          [for (final text in held) (text['title'], text['content'])],
          [('B', '서버 본문')],
        );
      },
    );

    test('§8.3 U1 같은 수정이 자동 저장이 아니면 서버 값 + 「다른 기기에서 바뀜」 안내 한 번', () async {
      serverEdits({'title': 'B'});
      await h.engine.updateTask('x', {'title': 'C'});
      await h.engine.idle();
      await pumpEventQueue();
      expect(h.remote.serverTaskById('x')!['title'], 'B');
      expect((await h.localTask('x'))!['title'], 'B');
      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
    });

    test('§8.3 U3 서버는 우선순위, 나는 본문을 고쳤다(다른 필드) → 둘 다 남고 안내 없음', () async {
      serverEdits({'priority': 3});
      await h.engine.updateTask('x', {'content': '내 본문'}, autosave: true);
      await h.engine.idle();
      await pumpEventQueue();
      final server = h.remote.serverTaskById('x')!;
      expect([server['content'], server['priority']], ['내 본문', 3]);
      expect(
        [
          (await h.localTask('x'))!['content'],
          (await h.localTask('x'))!['priority'],
        ],
        ['내 본문', 3],
      );
      expect(notices, isEmpty);
    });
  });
}
