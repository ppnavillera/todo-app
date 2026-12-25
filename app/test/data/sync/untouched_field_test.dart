import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 안 바꾼 칸을 함께 보내지 않기·남의 글을 지우지 않기 (00 §8.3, Q210·Q212 ①).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  Future<void> setUpTask({String content = '우유'}) async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.remote.installChecklistRpcs();
    h.remote.addTask({
      ...serverTask(
        id: 'x',
        changedAt: '2026-11-10T08:30:00.000000+00:00',
        title: '장보기',
      ),
      'content': content,
      'kind': 'text',
    });
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(
      (n) => n.kind == SyncNoticeKind.changedElsewhere ? notices.add(n) : null,
    );
  }

  Map<String, Object?> server() => h.remote.serverTaskById('x')!;

  void otherWrites(Map<String, Object?> fields) {
    h.clock.advance(const Duration(seconds: 1));
    final row = server();
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  Future<List<Object?>> held(String field) async => [
    for (final entry in await h.store.queueEntries())
      if (entry.status == queueHeld &&
          (entry.payload['held']! as Map).containsKey(field))
        (entry.payload['held']! as Map)[field],
  ];

  Future<void> retry() async {
    h.clock.advance(const Duration(minutes: 5));
    await h.engine.flush(force: true);
    await h.engine.idle();
  }

  group('§5.4 Q212 ① 체크리스트 전환 뒤 늦은 본문 비우기', () {
    test('§8.3 그 사이 다른 기기가 쓴 본문을 지우지 않고 알린다', () async {
      await setUpTask();
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await h.engine.switchToChecklist('x');
      await h.engine.idle();
      expect(server()['kind'], 'checklist');
      h.remote.rejectUpdateFor.clear();
      otherWrites({'content': '남의 본문'});

      await retry();

      expect(server()['content'], '남의 본문');
      expect((await h.localTask('x'))!['content'], '남의 본문');
      expect(notices, hasLength(1));
      expect(await h.store.queueEntries(), isEmpty);
      await h.dispose();
    });

    test('§8.3 전환 응답을 잃고 다시 보낼 때도 남의 본문을 지우지 않는다', () async {
      await setUpTask();
      final handler = h.remote.rpcHandlers['switch_task_to_checklist']!;
      var lost = true;
      h.remote.rpcHandlers['switch_task_to_checklist'] = (args) {
        final result = handler(args);
        if (lost) {
          lost = false;
          throw const RemoteException.network('response lost');
        }
        return result;
      };
      await h.engine.switchToChecklist('x');
      await h.engine.idle();
      otherWrites({'content': '남의 본문'});

      await retry();

      expect(server()['content'], '남의 본문');
      expect(notices, hasLength(1));
      await h.dispose();
    });

    test('§8.3 본문이 그대로면(다른 필드만 바뀜) 비운다', () async {
      await setUpTask();
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await h.engine.switchToChecklist('x');
      await h.engine.idle();
      h.remote.rejectUpdateFor.clear();
      otherWrites({'priority': 5});

      await retry();

      expect(server()['content'], '');
      expect(server()['priority'], 5);
      expect(notices, isEmpty);
      await h.dispose();
    });
  });

  group('§8.3 Q210 대기열에 남은 저장을 다시 연 뒤 보낸다', () {
    Future<void> restart() async {
      h.engine.dispose();
      h = SyncHarness.create(
        store: h.store,
        remote: h.remote,
        clock: h.clock,
        scheduler: h.scheduler,
      );
      h.engine.notices.listen(
        (n) =>
            n.kind == SyncNoticeKind.changedElsewhere ? notices.add(n) : null,
      );
    }

    test('§8.3 제목만 바꾼 저장은 남의 본문을 그대로 둔다', () async {
      await setUpTask();
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await h.engine.updateTask('x', {'title': '내 제목'}, autosave: true);
      await h.engine.idle();
      h.remote.rejectUpdateFor.clear();
      otherWrites({'content': '남의 본문'});
      await restart();

      await retry();

      expect(server()['title'], '내 제목');
      expect(server()['content'], '남의 본문');
      expect(notices, isEmpty);
      await h.dispose();
    });

    test('§8.3 두 칸이 함께 든 저장은 칸마다 판정한다 (바뀐 칸은 서버 값·보관)', () async {
      await setUpTask();
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await h.engine.updateTask('x', {
        'title': '내 제목',
        'content': '내 본문',
      }, autosave: true);
      await h.engine.idle();
      h.remote.rejectUpdateFor.clear();
      otherWrites({'content': '남의 본문'});
      await restart();

      await retry();

      expect(server()['title'], '내 제목');
      expect(server()['content'], '남의 본문');
      expect(await held('content'), ['내 본문']);
      expect(notices, hasLength(1));
      await h.dispose();
    });
  });

  test(
    '§8.3 Q210 당겨온 값이 있는 채 끊긴 저장은 다시 연 뒤에도 내 글이 서버에 간다(남의 글은 저장 때 보관)',
    () async {
      await setUpTask();
      otherWrites({'title': '남의 제목'});
      await h.engine.pull();
      await h.engine.idle();
      h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await h.engine.updateTask(
        'x',
        {'title': '내 제목'},
        autosave: true,
        seen: {'title': '장보기'},
      );
      await h.engine.idle();
      h.remote.rejectUpdateFor.clear();
      expect(await held('title'), ['남의 제목']);
      expect(notices, hasLength(1));

      await retry();

      expect(server()['title'], '내 제목');
      expect(notices, hasLength(1));
      await h.dispose();
    },
  );
}
