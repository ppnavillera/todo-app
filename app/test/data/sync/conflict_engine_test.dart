@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.3 일반 수정의 충돌 처리를 엔진·가짜 원격·가짜 시계로 끝까지 돌린다 (ITEM-104·105, A26~A28·A30).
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

  /// 다른 기기가 서버 행을 먼저 고쳤다 (아직 당겨오지 않았다).
  void serverEdits(Map<String, Object?> changes) {
    h.remote.serverTaskById('x')!
      ..addAll(changes)
      ..['version'] = (h.remote.serverTaskById('x')!['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  Future<List<QueueEntry>> entries() => h.store.queueEntries();

  test(
    '§8.3 U3 기기 1 은 title 가→나, 서버는 priority 0→3 으로 먼저 바꿨다: 결과 title 나·priority 3, 서버 version 에서 새 수정이 나가 서버·로컬이 같고 안내 없음',
    () async {
      serverEdits({'priority': 3});
      await h.engine.updateTask('x', {'title': '나'});
      await h.engine.idle();
      await pumpEventQueue();

      final server = h.remote.serverTaskById('x')!;
      final local = (await h.localTask('x'))!;
      expect(
        [server['title'], server['priority'], server['version']],
        ['나', 3, 3],
      );
      expect(
        [local['title'], local['priority'], local['version']],
        ['나', 3, 3],
      );
      expect(h.remote.updateCalls.map((c) => c.expectedVersion).toList(), [
        1,
        2,
      ], reason: '충돌 뒤 서버 행 version 으로 다시 보냈다');
      expect(await entries(), isEmpty);
      expect(notices, isEmpty);
    },
  );

  test(
    '§8.3 U1 둘 다 priority 를 고쳤다(내 0→1, 서버 0→3): 로컬·서버 모두 priority 3 이고 「다른 기기에서 바뀜」 안내가 정확히 1번, 충돌 뒤 수정 호출이 더 나가지 않는다',
    () async {
      serverEdits({'priority': 3});
      await h.engine.updateTask('x', {'priority': 1});
      await h.engine.idle();
      await pumpEventQueue();

      expect((await h.localTask('x'))!['priority'], 3);
      expect(h.remote.serverTaskById('x')!['priority'], 3);
      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
      expect(
        h.remote.updateCalls,
        hasLength(1),
        reason: '서버 값을 두는 갈래에서는 다시 보내지 않는다',
      );
      expect(await entries(), isEmpty);
      expect(await h.store.watchSyncError().first, isNull, reason: 'failed 아님');
    },
  );

  test('§8.3 Q60 (2) 서버 값이 내 값과 같으면(내 0→3, 서버 0→3) 안내 없이 끝난다', () async {
    serverEdits({'priority': 3});
    await h.engine.updateTask('x', {'priority': 3});
    await h.engine.idle();
    expect(notices, isEmpty);
    expect(h.remote.updateCalls, hasLength(1));
    expect(await entries(), isEmpty);
    expect((await h.localTask('x'))!['priority'], 3);
  });

  test(
    '§8.3 U2 다른 기기가 title 을 B 로 바꾼 사이 내가 autosave 로 C 를 쳤다: 로컬·서버 모두 C, 덮인 B 는 보관·안내 1번',
    () async {
      serverEdits({'title': 'B'});
      await h.engine.updateTask('x', {'title': 'C'}, autosave: true);
      await h.engine.idle();
      expect(h.remote.serverTaskById('x')!['title'], 'C');
      expect((await h.localTask('x'))!['title'], 'C');
      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
      expect(
        [
          for (final entry in await entries())
            if (entry.status == queueHeld)
              (entry.payload['held']! as Map)['title'],
        ],
        ['B'],
      );
    },
  );

  test(
    '§8.3 U2 같은 수정이 autosave 가 아니면 서버 값 B + 안내 (U1), content 도 같다',
    () async {
      serverEdits({'title': 'B', 'content': '서버 본문'});
      await h.engine.updateTask('x', {'title': 'C', 'content': '내 본문'});
      await h.engine.idle();
      expect(h.remote.serverTaskById('x')!['title'], 'B');
      expect((await h.localTask('x'))!['title'], 'B');
      expect((await h.localTask('x'))!['content'], '서버 본문');
      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
    },
  );

  test('§8.3 같은 값으로 고치면 아무것도 넣지 않는다', () async {
    await h.engine.updateTask('x', {'title': '가'});
    expect(await entries(), isEmpty);
    expect(h.remote.updateCalls, isEmpty);
  });

  test(
    '§8.3 Q60 (7) 다시 보낸 수정이 또 충돌하면 상한(conflictRetryMax)까지만 되풀이하고 넘으면 거절로 다뤄 서버 값을 두고 글을 보관한다',
    () async {
      // 서버가 우리 수정을 받을 때마다 다른 기기가 또 필드를 바꾸는 상황: 매번 낡은 version 으로 충돌시킨다.
      var calls = 0;
      h.remote.updateErrors.addAll(
        List.generate(conflictRetryMax + 5, (_) {
          calls++;
          return RemoteException(
            status: 409,
            message: 'VERSION_CONFLICT',
            details:
                '{"id":"x","version":${100 + calls},"title":"가","priority":0}',
          );
        }),
      );
      // 다른 기기가 고친 뒤의 서버 행: 위 오류들이 알리는 version 이상이다.
      h.remote.serverTaskById('x')!['version'] = 200;
      await h.engine.updateTask('x', {'title': '나'});
      await h.engine.idle();
      await pumpEventQueue();

      final entry = (await entries()).single;
      expect(entry.status, queueHeld);
      expect(entry.errorCode, 'VERSION_CONFLICT');
      expect((await h.localTask('x'))!['title'], '가');
      expect(
        h.remote.updateCalls.length,
        conflictRetryMax + 1,
        reason: '무한 반복하지 않는다',
      );
      h.scheduler.advance(const Duration(seconds: 30));
      await h.engine.idle();
      expect(
        h.remote.updateCalls.length,
        conflictRetryMax + 1,
        reason: '재시도 없음',
      );
    },
  );

  test(
    '§7 Q60 (3) 서버에 없는 행(영구 삭제)을 고치면 NOT_FOUND 거절: 되살리지 않고 글을 보관한다',
    () async {
      h.remote.tables['tasks']!.removeWhere(
        (r) => r['id'] == 'x',
      ); // 서버에서 안 보인다
      await h.engine.updateTask('x', {'title': '나'});
      await h.engine.idle();
      final entry = (await entries()).single;
      expect(entry.status, queueHeld);
      expect(entry.errorCode, 'NOT_FOUND');
      expect(await h.localTask('x'), isNull, reason: '영구 삭제된 것은 되살리지 않는다');
    },
  );

  test('§7 GET/PATCH /settings: 수정 응답 행(T7 보정 결과)이 로컬 행에 반영된다', () async {
    h.remote.tables['user_settings']!.add(
      tableRow(
        'user_settings',
        's1',
        changedAt: '2026-11-10T09:00:03.000000+00:00',
        extra: {
          'data': {'smartListVisibility': 'auto'},
        },
      ),
    );
    await h.engine.pull();
    await h.engine.idle();
    // 서버 트리거(T7)가 값을 보정해 돌려주는 것을 흉내 낸다.
    h.remote.afterUpdate = (table, row) =>
        row['data'] = {'smartListVisibility': 'show'};
    await h.engine.updateRow('user_settings', 's1', {
      'data': {'smartListVisibility': 'show', 'bogus': 1},
    });
    await h.engine.idle();
    expect((await h.store.getRow('user_settings', 's1'))!['data'], {
      'smartListVisibility': 'show',
    }, reason: '응답 행으로 보정됐다');
  });

  test(
    '§8.3 Q60 (5) 보류 중인 수정이 있는 동안 서버 행이 와도 화면이 되돌아가 보이지 않는다 (덧입히기)',
    () async {
      h.remote.updateErrors.add(const RemoteException.network());
      await h.engine.updateTask('x', {'title': '내 제목'});
      await h.engine.idle();
      serverEdits({'priority': 5});
      await h.engine.pull();
      await h.engine.idle();
      final local = (await h.localTask('x'))!;
      expect([local['title'], local['priority']], ['내 제목', 5]);
      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs));
      await h.engine.idle();
      expect(h.remote.serverTaskById('x')!['title'], '내 제목');
      expect(h.remote.serverTaskById('x')!['priority'], 5);
    },
  );
}
