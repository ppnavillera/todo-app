import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';
import 'package:todo_app/data/sync/typed_journal.dart';
import 'package:todo_app/data/sync/typed_replay.dart';

import '../../support/detail_engine.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/sync_harness.dart';

/// 새로 고침·탭 닫기·창 닫기 전에 치던 글 (spec §5.2·§5.5, Q176, 사람 결정 2026-12-25): 페이지가 죽으면 저장하지 못한 글이
/// 브라우저 저장소에 남고, 다음 페이지가 기존 저장 경로로 저장한다. 다른 곳의 변경·삭제는 덮어쓰거나 되살리지 않는다.
void main() {
  late SyncHarness h;
  late JournalDisk disk;
  late FakeJournalStorage dead;
  late List<SyncNotice> notices;
  late Map<String, String> addDrafts;
  var ids = 0;

  TypedJournal journalFor(
    FakeJournalStorage page, {
    String user = 'user-a',
    bool persistent = true,
  }) => TypedJournal(
    storage: page,
    userId: user,
    enabled: () => persistent,
    clock: h.clock,
    newId: () => 'new-${++ids}',
  );

  /// `x`: 체크리스트(항목 `i1` 「우유」), 본문 「본문」. 죽을 페이지의 기록을 돌려준다.
  Future<TypedJournal> start({int freeItems = 3}) async {
    h = await detailEngineHarness(freeItems: freeItems);
    ids = 0;
    notices = [];
    addDrafts = {};
    h.engine.notices.listen(notices.add);
    await addServerTask(h, 'x', kind: 'checklist', title: '제목', content: '본문');
    await addServerItem(h, 'i1', 'x', title: '우유');
    disk = JournalDisk();
    dead = disk.open();
    return journalFor(dead);
  }

  tearDown(() => h.dispose());

  Future<void> send() async {
    await h.engine.flush(force: true);
    await h.engine.idle();
  }

  /// 페이지가 죽고 새 페이지가 열려 남은 글을 저장한다.
  Future<TypedJournal> reopen() async {
    disk.kill(dead);
    final next = journalFor(disk.open());
    await replayTypedText(
      journal: next,
      engine: h.engine,
      store: h.store,
      checklistAddDrafts: addDrafts,
    );
    await send();
    return next;
  }

  String serverText(String table, String id, String field) =>
      '${h.remote.serverRow(table, id)![field]}';

  List<String> serverItems() => [
    for (final r in h.remote.tables['checklist_items']!)
      if (r['deleted_at'] == null) '${r['title']}',
  ];

  Future<List<QueueEntry>> held() async => [
    for (final e in await h.store.queueEntries())
      if (e.status == queueHeld) e,
  ];

  group('§5.2·§5.5 Q176 죽은 페이지의 글을 저장한다', () {
    test('§5.5 치던 항목 제목', () async {
      final journal = await start();
      journal.forTask('x').type(itemSlot('i1'), '두유', base: '우유');
      await reopen();
      expect(serverItems(), ['두유']);
      expect(disk.data, isEmpty, reason: '저장이 끝난 글은 지운다');
    });

    test('§5.5 「항목 추가」 줄: 한 번만 더한다', () async {
      final journal = await start();
      journal.forTask('x').typeAdd('빵');
      await reopen();
      expect(serverItems(), ['우유', '빵']);
      expect(disk.data, isEmpty);
      await reopen();
      expect(serverItems(), ['우유', '빵']);
    });

    test('§5.5 더한 뒤 지우기 전에 죽었으면 같은 ID 라 다시 더하지 않는다', () async {
      final journal = await start();
      journal.forTask('x').typeAdd('빵');
      final id = journal.forTask('x').takeAdd();
      await h.engine.addChecklistItem('x', '빵', id: id);
      await send();
      final inserts = h.remote.insertedRows.length;
      await reopen();
      expect(serverItems(), ['우유', '빵']);
      expect(h.remote.insertedRows.length, inserts);
      expect(disk.data, isEmpty);
    });

    test('§5.5 더한 항목을 다른 기기가 지웠으면 되살리지 않는다', () async {
      final journal = await start();
      journal.forTask('x').typeAdd('빵');
      final id = journal.forTask('x').takeAdd()!;
      await h.engine.addChecklistItem('x', '빵', id: id);
      await send();
      serverEdit(h, 'checklist_items', id, {'deleted_at': h.remote.nowText});
      await h.engine.pull();
      await reopen();
      expect(serverItems(), ['우유']);
    });

    test('§5.2 제목·본문의 마지막 글자', () async {
      final journal = await start();
      final task = journal.forTask('x');
      task.type(titleSlot, '제목ㄱ', base: '제목');
      task.type(contentSlot, '본문 더', base: '본문');
      await reopen();
      expect(serverText('tasks', 'x', 'title'), '제목ㄱ');
      expect(serverText('tasks', 'x', 'content'), '본문 더');
      expect(disk.data, isEmpty);
    });

    test('§8.3 Q210 제목만 치던 글을 저장할 때 그 사이 바뀐 본문은 남는다', () async {
      final journal = await start();
      journal.forTask('x').type(titleSlot, '새 제목', base: '제목');
      h.remote.serverTaskById('x')!
        ..['content'] = '남의 본문'
        ..['version'] = 2
        ..['changed_at'] = h.remote.nowText;
      await h.engine.pull();
      await h.engine.idle();
      await reopen();
      expect(serverText('tasks', 'x', 'title'), '새 제목');
      expect(serverText('tasks', 'x', 'content'), '남의 본문');
      expect(await held(), isEmpty);
      expect(notices, isEmpty);
    });

    test('§8.3 Q210 본문만 치던 글을 저장할 때 그 사이 바뀐 제목은 남는다', () async {
      final journal = await start();
      journal.forTask('x').type(contentSlot, '새 본문', base: '본문');
      h.remote.serverTaskById('x')!
        ..['title'] = '남의 제목'
        ..['version'] = 2
        ..['changed_at'] = h.remote.nowText;
      await h.engine.pull();
      await h.engine.idle();
      await reopen();
      expect(serverText('tasks', 'x', 'content'), '새 본문');
      expect(serverText('tasks', 'x', 'title'), '남의 제목');
      expect(await held(), isEmpty);
      expect(notices, isEmpty);
    });

    test('§5.2 이 페이지가 저장하려던 값이 먼저 들어갔어도 마지막 글을 저장한다', () async {
      final journal = await start();
      final task = journal.forTask('x')..type(titleSlot, '제목ab', base: '제목');
      task.submitted(titleSlot, '제목ab');
      await h.engine.updateTask('x', {'title': '제목ab'}, autosave: true);
      await send();
      task.type(titleSlot, '제목abc', base: '제목');
      await reopen();
      expect(serverText('tasks', 'x', 'title'), '제목abc');
      expect(await held(), isEmpty);
    });

    test('§5.2 저장이 끝난 글은 남기지 않고, 그 뒤에 친 글만 남는다', () async {
      final journal = await start();
      final task = journal.forTask('x')..type(titleSlot, '제목a', base: '제목');
      task.submitted(titleSlot, '제목a');
      task.saved(titleSlot, '제목a');
      expect(disk.data, isEmpty);
      task.type(titleSlot, '제목ab', base: '제목a');
      task.submitted(titleSlot, '제목ab');
      task.type(titleSlot, '제목abc', base: '제목a');
      task.saved(titleSlot, '제목ab');
      expect(disk.data, hasLength(1));
    });

    test('§5.2 저장 중인 다른 값이 뒤에 있으면 지우지 않는다', () async {
      final journal = await start();
      final task = journal.forTask('x')..type(titleSlot, '제목ab', base: '제목');
      task.submitted(titleSlot, '제목ab');
      task.type(titleSlot, '제목abc', base: '제목');
      task.submitted(titleSlot, '제목abc');
      task.type(titleSlot, '제목ab', base: '제목');
      task.saved(titleSlot, '제목ab');
      expect(disk.data, hasLength(1));
    });

    test('§5.5 친 순서대로 더한다', () async {
      final journal = await start();
      final task = journal.forTask('x')..typeAdd('빵');
      task.takeAdd();
      h.clock.advance(const Duration(seconds: 1));
      task.typeAdd('잼');
      await reopen();
      expect(serverItems(), ['우유', '빵', '잼']);
    });
  });

  group('§5.5 Q176 적지 않는 것', () {
    test('§5.5 공백만 친 「항목 추가」·비운 항목 제목·되돌린 글', () async {
      final journal = await start();
      final task = journal.forTask('x')
        ..typeAdd('빵')
        ..typeAdd('   ')
        ..type(itemSlot('i1'), '  ', base: '우유')
        ..type(itemSlot('i1'), '두유', base: '우유')
        ..type(itemSlot('i1'), '우유', base: '우유');
      task.type(titleSlot, '제목', base: '제목');
      expect(disk.data, isEmpty);
      await reopen();
      expect(serverItems(), ['우유'], reason: '새로 고침이 항목을 지우지 않는다');
    });

    test('§4.3 메모리 DB 모드는 적지 않는다', () async {
      await start();
      journalFor(dead, persistent: false).forTask('x')
        ..typeAdd('빵')
        ..type(titleSlot, '새 제목', base: '제목');
      expect(disk.data, isEmpty);
    });

    test('§5.5 저장 공간이 모자라면 옛 글도 남기지 않는다', () async {
      final journal = await start();
      final task = journal.forTask('x')..type(titleSlot, '제목a', base: '제목');
      disk.full = true;
      task.type(titleSlot, '제목ab', base: '제목');
      expect(disk.data, isEmpty);
    });
  });

  group('§8.3 Q176 다른 곳의 변경·삭제를 덮어쓰거나 되살리지 않는다', () {
    Future<void> expectNotRestored(Future<void> Function() change) async {
      final journal = await start();
      journal.forTask('x')
        ..type(itemSlot('i1'), '내 항목', base: '우유')
        ..typeAdd('내 새 항목')
        ..type(titleSlot, '내 제목', base: '제목')
        ..type(contentSlot, '내 본문', base: '본문');
      await change();
      await h.engine.pull();
      await h.engine.idle();
      await reopen();
    }

    test('§8.3 다른 기기가 바꾼 이름·제목·본문은 남고 글은 보관한다', () async {
      await expectNotRestored(() async {
        serverEdit(h, 'checklist_items', 'i1', {'title': '남의 항목'});
        serverEdit(h, 'tasks', 'x', {'title': '남의 제목', 'content': '남의 본문'});
      });
      expect(serverItems(), ['남의 항목', '내 새 항목']);
      expect(serverText('tasks', 'x', 'title'), '남의 제목');
      expect(serverText('tasks', 'x', 'content'), '남의 본문');
      expect(await held(), hasLength(3));
      expect(
        notices.map((n) => n.kind),
        everyElement(SyncNoticeKind.changedElsewhere),
      );
      expect(notices, hasLength(3));
      expect(disk.data, isEmpty);
    });

    test('§5.11.7 휴지통에 간 할 일에는 아무것도 쓰지 않는다', () async {
      await expectNotRestored(() async {
        serverEdit(h, 'tasks', 'x', {'deleted_at': h.remote.nowText});
      });
      expect(serverItems(), ['우유']);
      expect(serverText('tasks', 'x', 'title'), '제목');
      expect(await held(), hasLength(4));
    });

    test('§5.11.7 영구 삭제된 할 일은 되살리지 않는다', () async {
      final journal = await start();
      journal.forTask('x')
        ..typeAdd('빵')
        ..type(titleSlot, '내 제목', base: '제목');
      await h.store.deleteRow('tasks', 'x');
      final writes = h.remote.insertedRows.length + h.remote.updateCalls.length;
      await reopen();
      expect(await h.store.getRow('tasks', 'x'), isNull);
      expect(
        h.remote.insertedRows.length + h.remote.updateCalls.length,
        writes,
      );
      expect(disk.data, isEmpty);
    });

    test('§5.11.8 닫힌 목록의 할 일은 그대로 둔다', () async {
      await expectNotRestored(() async {
        serverEdit(h, 'lists', SyncHarness.inboxId, {'is_closed': true});
      });
      expect(serverItems(), ['우유']);
      expect(serverText('tasks', 'x', 'title'), '제목');
    });

    test('§5.5 텍스트 모드로 바뀐 할 일에는 항목을 더하지 않는다', () async {
      await expectNotRestored(() async {
        serverEdit(h, 'tasks', 'x', {'kind': 'text'});
      });
      expect(serverItems(), ['우유']);
    });

    test('§5.5 다른 기기가 지운 항목은 되살리지 않는다', () async {
      final journal = await start();
      journal.forTask('x').type(itemSlot('i1'), '내 항목', base: '우유');
      serverEdit(h, 'checklist_items', 'i1', {'deleted_at': h.remote.nowText});
      await h.engine.pull();
      await reopen();
      expect(serverItems(), isEmpty);
      expect(await held(), hasLength(1));
    });

    test('§8.3 당겨온 뒤 보내기 전에 다른 기기가 바꿨어도 version 충돌에서 서버의 값이 남는다', () async {
      final journal = await start();
      journal.forTask('x')
        ..type(itemSlot('i1'), '내 항목', base: '우유')
        ..type(titleSlot, '내 제목', base: '제목')
        ..type(contentSlot, '내 본문', base: '본문');
      // 당겨오지 않았다: 로컬은 옛 값이다.
      serverEdit(h, 'checklist_items', 'i1', {'title': '남의 항목'});
      serverEdit(h, 'tasks', 'x', {'title': '남의 제목', 'content': '남의 본문'});
      await reopen();
      expect(serverItems(), ['남의 항목']);
      expect(serverText('tasks', 'x', 'title'), '남의 제목');
      expect(serverText('tasks', 'x', 'content'), '남의 본문');
    });
    test('§8.3 보내지 못한 이름 바꾸기가 남은 채 다른 기기가 바꿨으면, 복원이 덮지 않는다', () async {
      final journal = await start();
      final task = journal.forTask('x')
        ..type(itemSlot('i1'), '내 항목 1', base: '우유');
      task.submitted(itemSlot('i1'), '내 항목 1');
      h.remote.updateErrors.add(const RemoteException(message: 'offline'));
      await h.engine.renameChecklistItem('i1', '내 항목 1');
      await h.engine.idle();
      task.type(itemSlot('i1'), '내 항목 12', base: '우유');
      serverEdit(h, 'checklist_items', 'i1', {'title': '남의 항목'});
      await h.engine.pull();
      await h.engine.idle();
      await reopen();
      await send();
      expect(serverItems(), ['남의 항목']);
    });

    test('§8.3 이름 바꾸기를 아직 보낼 수 없으면 덧쌓지 않고 글을 남긴다', () async {
      final journal = await start();
      journal.forTask('x').type(itemSlot('i1'), '내 항목 12', base: '우유');
      const offline = RemoteException(message: 'offline');
      h.remote.updateErrors.addAll([offline, offline]);
      await h.engine.renameChecklistItem('i1', '우유 1');
      await h.engine.idle();
      final queued = (await h.store.queueEntries()).length;
      disk.kill(dead);
      final next = journalFor(disk.open());
      await replayTypedText(
        journal: next,
        engine: h.engine,
        store: h.store,
        checklistAddDrafts: addDrafts,
      );
      expect(await h.store.queueEntries(), hasLength(queued));
      expect(disk.data, hasLength(1));
      expect(await held(), isEmpty);
    });

    test('§8.3 보내지 못한 이름 바꾸기가 남아 있으면 마지막 글은 그것을 보낸 뒤에 저장한다', () async {
      final journal = await start();
      final task = journal.forTask('x')
        ..type(itemSlot('i1'), '내 항목 1', base: '우유');
      task.submitted(itemSlot('i1'), '내 항목 1');
      h.remote.updateErrors.add(const RemoteException(message: 'offline'));
      await h.engine.renameChecklistItem('i1', '내 항목 1');
      await h.engine.idle();
      task.type(itemSlot('i1'), '내 항목 12', base: '우유');
      await reopen();
      await send();
      expect(serverItems(), ['내 항목 12']);
      expect(disk.data, isEmpty);
    });
  });

  group('§4.1 Q176 항목 한도', () {
    test('§4.1 한도에 걸리면 안내를 내고 글을 남긴다. 자리가 나면 다음에 더한다', () async {
      final journal = await start(freeItems: 1);
      journal.forTask('x').typeAdd('빵');
      final second = await reopen();
      expect(serverItems(), ['우유']);
      expect(notices.single.code, 'LIMIT_EXCEEDED');
      expect(addDrafts, {'x': '빵'});
      expect(disk.data, hasLength(1));

      // 상세를 열어 칸의 글을 지우면 기록도 지워진다.
      second.forTask('x')
        ..resumeAdd()
        ..typeAdd('');
      expect(disk.data, isEmpty);
    });
  });

  group('§4.1 Q176 옮겨 둔 글', () {
    test('§4.1 칸에 넣기 전에 친 글이 옮겨 둔 글을 덮지 않는다', () async {
      final journal = await start(freeItems: 1);
      journal.forTask('x').typeAdd('빵');
      final second = await reopen();
      // 상세가 이미 열려 있어 칸이 비어 있다.
      second.forTask('x').typeAdd('잼');
      expect(
        disk.data.values.map((v) => (jsonDecode(v) as Map)['text']),
        unorderedEquals(['빵', '잼']),
      );
    });
  });

  group('§1 Q176 계정과 탭', () {
    Iterable<String> records() =>
        disk.data.keys.where((key) => key.startsWith('todo.typed.v1|'));

    test('§1 스스로 로그아웃하면 그 계정의 기록을 모두 지운다', () async {
      final journal = await start();
      journal.forTask('x').typeAdd('빵');
      journalFor(disk.open()).forTask('x').typeAdd('잼');
      journal.eraseForLogout();
      expect(records(), isEmpty);
    });

    test('§5.2 세션이 닫히면(close) 기록은 남고 더 적지 않으며 잠금을 놓는다', () async {
      final journal = await start();
      final task = journal.forTask('x')..typeAdd('빵');
      journal.close();
      expect(records(), hasLength(1));
      task
        ..typeAdd('빵 둘')
        ..type('title', '새 제목', base: '제목');
      expect(records(), hasLength(1));
      expect(disk.data.values.single, contains('"빵"'));
      expect(disk.alive, isNot(contains(dead.pageId)));
    });

    test('§5.2 닫힌 뒤에도 저장이 끝난 글의 기록은 지운다 (두 번 반영하지 않게)', () async {
      final journal = await start();
      final task = journal.forTask('x')
        ..type('title', '새 제목', base: '제목')
        ..type('item:i1', '두유', base: '우유')
        ..typeAdd('빵');
      final addId = task.takeAdd();
      task.submitted('title', '새 제목');
      journal.close();
      task
        ..saved('title', '새 제목')
        ..saved('item:i1', '두유')
        ..added(addId);
      expect(records(), isEmpty);
    });

    test('§8.1 탭 1 에서 로그아웃하면 탭 2 는 지운 뒤에 기록을 다시 쓰지 않는다', () async {
      final journal = await start();
      final second = journalFor(disk.open()).forTask('x')
        ..type('title', '탭 2 제목', base: '제목')
        ..typeAdd('탭 2 항목');
      journal.eraseForLogout();
      expect(records(), isEmpty);
      second
        ..submitted('title', '탭 2 제목')
        ..saved('title', '다른 값')
        ..type('title', '탭 2 제목 더', base: '제목')
        ..typeAdd('탭 2 항목 더')
        ..type('item:i1', '두유', base: '우유');
      expect(records(), isEmpty);
      // 다시 로그인한 묶음은 적는다.
      journalFor(disk.open()).forTask('x').typeAdd('새 글');
      expect(records(), hasLength(1));
    });

    test('§1 다른 계정으로 들어오면 그 전에 열린 앞 계정의 장치도 다시 적지 않는다', () async {
      final journal = await start();
      final task = journal.forTask('x')..type('title', '새 제목', base: '제목');
      journalFor(disk.open(), user: 'user-b').eraseOtherUsers();
      task
        ..submitted('title', '새 제목')
        ..type('title', '새 제목 더', base: '제목');
      expect(records(), isEmpty);
    });

    test('§1 다른 계정의 기록은 저장하지 않고, 계정을 바꾸면 지운다', () async {
      final journal = await start();
      journal.forTask('x').typeAdd('빵');
      disk.kill(dead);
      final other = journalFor(disk.open(), user: 'user-b');
      await replayTypedText(
        journal: other,
        engine: h.engine,
        store: h.store,
        checklistAddDrafts: addDrafts,
      );
      expect(await h.store.queueEntries(), isEmpty);
      expect(addDrafts, isEmpty);
      other.eraseOtherUsers();
      expect(records(), isEmpty);
    });

    test('§8.1 살아 있는 다른 탭의 글은 건드리지 않는다', () async {
      final journal = await start();
      journal.forTask('x').typeAdd('빵');
      final other = journalFor(disk.open());
      await replayTypedText(
        journal: other,
        engine: h.engine,
        store: h.store,
        checklistAddDrafts: addDrafts,
      );
      expect(await h.store.queueEntries(), isEmpty);
      expect(disk.data, hasLength(1));
    });
  });
}
