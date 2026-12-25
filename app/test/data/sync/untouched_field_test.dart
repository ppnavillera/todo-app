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
      expect((await h.localTask('x'))!['content'], '남의 본문');
      expect(notices, hasLength(1));
      await h.dispose();
    });

    test('§8.3 응답을 잃은 전환 뒤에 쌓인 본문 저장은 남의 본문을 견주지 않고 덮지 않는다', () async {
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
      await h.engine.updateTask('x', {'content': '내 메모'});
      await h.engine.idle();
      otherWrites({'content': '남의 본문'});

      await retry();

      expect(server()['content'], '남의 본문');
      expect(await held('content'), ['내 메모']);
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
      await retry();

      expect(server()['title'], '내 제목');
      expect(notices, hasLength(1));
      await h.dispose();
    },
  );

  group('§8.3 Q210 체크 항목: version 충돌의 길', () {
    Future<void> setUpItem() async {
      await setUpTask(content: '');
      h.remote.tables['checklist_items']!.add(
        tableRow(
          'checklist_items',
          'i1',
          changedAt: '2026-11-10T08:30:01.000000+00:00',
          extra: {
            'task_id': 'x',
            'title': '우유',
            'is_checked': false,
            'sort_order': 1.0,
          },
        ),
      );
      otherWrites({'kind': 'checklist'});
      await h.engine.pull();
      await h.engine.idle();
      notices.clear();
    }

    Map<String, Object?> item() => h.remote.serverRow('checklist_items', 'i1')!;

    void otherChanges(Map<String, Object?> fields) {
      h.clock.advance(const Duration(seconds: 1));
      item()
        ..addAll(fields)
        ..['version'] = (item()['version']! as int) + 1
        ..['changed_at'] = h.remote.nowText;
    }

    test('§8.3 이름 바꾸기가 충돌하면 서버 제목이 남고 내 제목은 보관·안내', () async {
      await setUpItem();
      otherChanges({'title': '저지방 우유'});
      await h.engine.renameChecklistItem('i1', '두유', seen: '우유');
      await h.engine.idle();
      expect(item()['title'], '저지방 우유');
      expect(await held('title'), ['두유']);
      expect(notices, hasLength(1));
      await h.dispose();
    });

    test('§8.3 비워 지우는데 당겨오지 않은 남의 제목이 있으면 그 제목을 보관·안내', () async {
      await setUpItem();
      otherChanges({'title': '저지방 우유'});
      await h.engine.renameChecklistItem('i1', '', seen: '우유');
      await h.engine.idle();
      expect(item()['deleted_at'], isNotNull);
      expect(await held('title'), ['저지방 우유']);
      expect(notices, hasLength(1));
      await h.dispose();
    });

    test('§8.3 끊긴 채 이름을 바꾸고 지운 사이 남이 이름을 바꿨으면 그 제목을 보관한다', () async {
      await setUpItem();
      h.remote.rejectUpdateFor['i1'] = const RemoteException.network();
      await h.engine.renameChecklistItem('i1', '두유', seen: '우유');
      await h.engine.renameChecklistItem('i1', '', seen: '두유');
      await h.engine.idle();
      h.remote.rejectUpdateFor.clear();
      otherChanges({'title': '저지방 우유'});
      await retry();
      expect(await held('title'), contains('저지방 우유'));
      expect(notices, isNotEmpty);
      await h.dispose();
    });

    test('§5.4 글 모드로 바꿔 지우는 항목의 남의 제목도 보관·안내', () async {
      await setUpItem();
      otherChanges({'title': '저지방 우유'});
      await h.engine.switchToText('x');
      await h.engine.idle();
      expect(await held('title'), ['저지방 우유']);
      expect(notices, isNotEmpty);
      await h.dispose();
    });

    test('§8.3 남이 제목을 안 바꾼 항목을 지울 때는 보관·안내가 없다', () async {
      await setUpItem();
      otherChanges({'sort_order': 2.0});
      await h.engine.renameChecklistItem('i1', '', seen: '우유');
      await h.engine.idle();
      expect(item()['deleted_at'], isNotNull);
      expect(await held('title'), isEmpty);
      expect(notices, isEmpty);
      await h.dispose();
    });
  });

  test('§8.3 Q210 우선순위·태그·목록을 저장할 때 그 칸만 보낸다', () async {
    await setUpTask();
    otherWrites({'title': '남의 제목'});
    await h.engine.pull();
    await h.engine.idle();
    h.remote.updateCalls.clear();
    await h.engine.setTaskPriority('x', 5);
    await h.engine.idle();
    await h.engine.updateTask('x', {
      'tags': ['a'],
    });
    await h.engine.idle();
    await h.engine.updateTask('x', {'list_id': 'list-other'});
    await h.engine.idle();
    expect(
      [for (final call in h.remote.updateCalls) call.changes.keys.toList()],
      [
        ['priority'],
        ['tags'],
        ['list_id'],
      ],
    );
    expect(server()['title'], '남의 제목');
    await h.dispose();
  });
}
