import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/delete_journal.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/memory_local_store.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 6A: 삭제에서 글과 할 일이 안내 없이 사라지는 길과, 빼도 다른 시험이 통과하던 갈래 (00 §8.3·§8.5, spec §5.11.7).

/// 페이지가 죽어 로컬 쓰기가 끝나지 않는 것을 흉내 낸다.
class _DyingStore extends MemoryLocalStore {
  bool dead = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => dead
      ? Future<T>.error(StateError('page gone'))
      : super.transaction(action);
}

/// DB 가 닫혀 저장 전 글 쓰기가 실패하는 것을 흉내 낸다.
class _ClosingStore extends MemoryLocalStore {
  bool shut = false;

  @override
  Future<void> applyDrafts({
    Map<String, JsonRow> put = const {},
    Iterable<String> remove = const [],
  }) => shut
      ? Future<void>.error(StateError('closed'))
      : super.applyDrafts(put: put, remove: remove);
}

const _offline = RemoteException.network();
const _limit = RemoteException(status: 422, message: 'LIMIT_EXCEEDED');

Future<ConflictBed> _bed([Map<String, String?> extra = const {}]) async {
  final bed = await ConflictBed.start(kind: 'text');
  for (final MapEntry(key: id, value: parent) in extra.entries) {
    _add(bed, id, parent);
  }
  await _pull(bed);
  return bed;
}

void _add(ConflictBed bed, String id, [String? parent]) =>
    bed.h.remote.addTask({
      ...serverTask(id: id, changedAt: bed.h.remote.nowText, title: id),
      'parent_id': parent,
    });

Future<void> _pull(ConflictBed bed) async {
  await bed.h.engine.pull();
  await bed.h.engine.idle();
}

Future<DeletePlan> _plan(ConflictBed bed, List<String> ids) async =>
    (await bed.h.engine.planDelete(ids))!;

Future<void> _confirm(ConflictBed bed, DeletePlan plan) async {
  await bed.h.engine.confirmDelete(plan);
  await bed.h.engine.idle();
}

bool _trashed(ConflictBed bed, String id) =>
    bed.serverValue('tasks', id, 'deleted_at') != null;

/// 당겨오기는 됐지만 내 제목 저장의 답이 안 온 채 남의 본문이 보이지 않는 상태 (Q222).
Future<DeletePlan> _planUnseen(ConflictBed bed, List<String> ids) async {
  bed.h.remote.applyThenHangUpdates = 1;
  await bed.h.engine.updateTask('x', {'title': '내 제목'});
  await pumpEventQueue(times: 50);
  bed.other('tasks', 'x', {'content': '남의 본문'});
  await bed.h.engine.pull();
  return _plan(bed, ids);
}

Future<void> _answer(ConflictBed bed) async {
  for (final hung in bed.h.remote.hung) {
    if (!hung.isCompleted) {
      hung.complete();
    }
  }
  await bed.online();
}

void main() {
  test('§8.3 세션에 행이 안 보이면 NOT_FOUND 여도 지우지 않고 다시 보낸다', () async {
    final bed = await _bed({'c': 'x'});
    bed.h.remote.trashErrors.add(_offline);
    await _confirm(bed, await _plan(bed, ['x']));
    bed.h.remote.hideRows = true;
    bed.h.remote.trashErrors.add(
      const RemoteException(status: 404, message: 'NOT_FOUND'),
    );
    await bed.online();
    expect(await bed.h.localTask('x'), isNotNull);
    expect(await bed.h.localTask('c'), isNotNull);
    expect(await bed.h.store.queueEntries(), hasLength(1));
    bed.h.remote.hideRows = false;
    await bed.online();
    expect(_trashed(bed, 'x'), isTrue);
    expect(await bed.h.store.queueEntries(), isEmpty);
    await bed.dispose();
  });

  test('§8.3 충돌 뒤 다시 읽기에 행이 안 보여도 영구 삭제로 보지 않는다', () async {
    final bed = await _bed({'a': null, 'b': null});
    bed.other('tasks', 'x', {'title': '남'});
    bed.h.remote.hideRows = true;
    await _confirm(bed, await _plan(bed, ['x', 'a', 'b']));
    for (final id in ['x', 'a', 'b']) {
      expect(await bed.h.localTask(id), isNotNull, reason: id);
    }
    expect(await bed.h.store.queueEntries(), hasLength(1));
    await bed.dispose();
  });

  test('§8.3 대기 중 남이 만든 하위가 있는 할 일은 지우지 않고 안내한다', () async {
    final bed = await _bed({'a': null});
    final plan = await _plan(bed, ['x', 'a']);
    _add(bed, 'new', 'x');
    await _pull(bed);
    await _confirm(bed, plan);
    expect(_trashed(bed, 'x'), isFalse);
    expect(_trashed(bed, 'new'), isFalse);
    expect(_trashed(bed, 'a'), isTrue);
    expect((await bed.h.localTask('x'))!['deleted_at'], isNull);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§8.3 대기 중 남이 밑으로 옮겨 온 할 일이 있으면 지우지 않는다', () async {
    final bed = await _bed({'y': null});
    final plan = await _plan(bed, ['x']);
    bed.other('tasks', 'y', {'parent_id': 'x'});
    await _pull(bed);
    await _confirm(bed, plan);
    expect(_trashed(bed, 'x'), isFalse);
    expect(_trashed(bed, 'y'), isFalse);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§8.3 함께 지우던 것을 남이 다른 것 밑으로 옮기고 고쳤으면 위의 것도 남는다', () async {
    final bed = await _bed({'a': null, 'y': null, 'z': null});
    bed.other('tasks', 'y', {'parent_id': 'a', 'title': '남'});
    await _confirm(bed, await _plan(bed, ['a', 'y', 'z']));
    expect(_trashed(bed, 'a'), isFalse);
    expect(_trashed(bed, 'y'), isFalse);
    expect(_trashed(bed, 'z'), isTrue);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§8.3 Q222 R4 의 답을 잃어도 못 본 글 안내는 한 번 난다', () async {
    final bed = await _bed();
    bed.h.remote.loseTrashResponse = true;
    await bed.h.engine.confirmDelete(await _planUnseen(bed, ['x']));
    await _answer(bed);
    expect(_trashed(bed, 'x'), isTrue);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§8.3 Q222 일부가 이미 휴지통이라 빼고 다시 보낼 때도 그 못 본 글을 알린다', () async {
    final bed = await _bed({'a': null});
    final plan = await _planUnseen(bed, ['x', 'a']);
    bed.other('tasks', 'x', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.confirmDelete(plan);
    await _answer(bed);
    expect(_trashed(bed, 'a'), isTrue);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§8.3 Q222 충돌 안내가 있으면 못 본 글 안내를 겹쳐 내지 않는다', () async {
    final bed = await _bed({'a': null});
    final plan = await _planUnseen(bed, ['x', 'a']);
    bed.other('tasks', 'a', {'title': '남a'});
    await bed.h.engine.confirmDelete(plan);
    await _answer(bed);
    expect(_trashed(bed, 'x'), isTrue);
    expect(_trashed(bed, 'a'), isFalse);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  for (final answerFirst in [true, false]) {
    test('§8.3 기기 하나: 늦게 온 답이 내 글이면 안내가 없다 '
        '(${answerFirst ? '확정 전' : '확정 뒤'} 도착)', () async {
      final bed = await _bed();
      bed.h.remote.applyThenHangUpdates = 1;
      await bed.h.engine.updateTask('x', {'title': '내 제목'});
      await pumpEventQueue(times: 50);
      await bed.h.engine.pull();
      final plan = await _plan(bed, ['x']);
      if (answerFirst) {
        await _answer(bed);
        await _confirm(bed, plan);
      } else {
        await bed.h.engine.confirmDelete(plan);
      }
      await _answer(bed);
      expect(_trashed(bed, 'x'), isTrue);
      expect(bed.kinds, isEmpty);
      await bed.dispose();
    });
  }

  test('§5.11.7 확정이 실패한 뒤 ↶ 하면 동기 기록도 지운다. 시작된 확정은 못 막는다', () async {
    final disk = JournalDisk();
    final store = _DyingStore();
    final h = SyncHarness.create(store: store, deleteStorage: disk.open());
    await h.seedInbox();
    h.remote.addTask(serverTask(id: 'x', changedAt: ConflictBed.at));
    await h.engine.pull();
    await h.engine.idle();
    final plan = (await h.engine.planDelete(['x']))!;
    store.dead = true;
    await expectLater(h.engine.confirmDelete(plan), throwsStateError);
    store.dead = false;
    expect(disk.data, hasLength(1));
    expect(h.engine.discardDelete(plan), isTrue);
    expect(disk.data, isEmpty);
    final next = (await h.engine.planDelete(['x']))!;
    final running = h.engine.confirmDelete(next);
    expect(h.engine.discardDelete(next), isFalse);
    await running;
    expect(h.engine.discardDelete(next), isFalse);
    await h.dispose();
  });

  test('§5.11.7 새 엔진의 동기 기록이 앞 줄을 덮지 않는다', () {
    final page = JournalDisk().open();
    DeleteJournal(page, 'user-a').write({'a': 1});
    DeleteJournal(page, 'user-a').write({'b': 2});
    expect(page.keys(), hasLength(2));
  });

  test('00 §8.5 저장소를 같이 쓰는 다른 엔진이 내 저장을 보내도 삭제가 취소되지 않는다', () async {
    final bed = await _bed();
    bed.h.remote.updateErrors.add(_offline);
    await bed.h.engine.updateTask('x', {'title': '내 제목'});
    await bed.h.engine.idle();
    final plan = await _plan(bed, ['x']);
    final other = SyncHarness.create(
      store: bed.h.store,
      remote: bed.h.remote,
      clock: bed.h.clock,
    );
    await other.engine.flush(force: true);
    await other.engine.idle();
    expect(bed.serverValue('tasks', 'x', 'title'), '내 제목');
    await bed.h.engine.confirmDelete(plan);
    await bed.online();
    expect(_trashed(bed, 'x'), isTrue);
    expect(bed.kinds, isEmpty);
    other.engine.dispose();
    await bed.dispose();
  });

  test('§8.3 삭제가 취소되면 떼어 낸 남은 하위의 부모 연결이 돌아온다', () async {
    final bed = await _bed();
    bed.h.remote.insertErrors.addAll([_limit, _limit]);
    final child = (await bed.h.engine.createTask('남은 하위', parentId: 'x'))!;
    await bed.h.engine.idle();
    expect(
      (await bed.h.store.queueEntries()).single.status,
      queueKept,
      reason: '전제: 남은 것',
    );
    bed.other('tasks', 'x', {'title': '남'});
    await _confirm(bed, await _plan(bed, ['x']));
    expect((await bed.h.localTask('x'))!['deleted_at'], isNull);
    expect((await bed.h.localTask(child))!['parent_id'], 'x');
    await bed.dispose();
  });

  test('§5.11.7 끊긴 채 만든 하위의 부모를 지운 뒤 넣기가 거절되면 글을 보관하고 알린다', () async {
    final bed = await _bed();
    bed.h.remote.insertErrors.addAll([_offline, _limit, _limit]);
    await bed.h.engine.createTask('새 하위', parentId: 'x');
    await bed.h.engine.idle();
    await _confirm(bed, await _plan(bed, ['x']));
    await bed.online();
    await bed.online();
    expect(await bed.held('title'), ['새 하위']);
    expect(bed.kinds, [SyncNoticeKind.saveFailed]);
    await bed.dispose();
  });

  test('00 §8.3 대기 중에 태그 이름을 바꿔도 삭제가 반영된다', () async {
    final bed = await _bed();
    bed.h.remote.tables['tags']!.add(
      tableRow(
        'tags',
        'tg',
        changedAt: ConflictBed.at,
        extra: {'name': 'home'},
      ),
    );
    bed.other('tasks', 'x', {
      'tags': ['home'],
    });
    await _pull(bed);
    bed.h.remote.rpcHandlers['rename_tag'] = (args) {
      bed.h.remote.tables['tags']!.single['name'] = args['p_new_name'];
      bed.other('tasks', 'x', {
        'tags': [args['p_new_name']],
      });
      return null;
    };
    final plan = await _plan(bed, ['x']);
    await bed.h.engine.renameTag('home', 'work');
    await bed.h.engine.idle();
    await _confirm(bed, plan);
    expect(_trashed(bed, 'x'), isTrue);
    expect(bed.kinds, isEmpty);
    await bed.dispose();
  });

  test('§8.3 남의 글이 가려진 채 지운 행은 함께 닫은 완료가 올려 주지 않는다', () async {
    final bed = await _bed({'c': 'x'});
    bed.h.remote.updateErrors.add(_offline);
    await bed.h.engine.updateTask('c', {'title': '내 하위 제목'});
    await bed.h.engine.idle();
    await bed.h.engine.completeTask('x');
    await bed.h.engine.idle();
    bed.other('tasks', 'c', {'content': '남의 하위 본문'});
    await _pull(bed);
    final plan = await _plan(bed, ['c']);
    await bed.online();
    await _confirm(bed, plan);
    expect(bed.serverValue('tasks', 'c', 'content'), '남의 하위 본문');
    expect(_trashed(bed, 'c'), isFalse);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§5.11.7 다른 계정이 남긴 동기 기록은 넣지 않는다', () async {
    final disk = JournalDisk();
    final theirs = disk.open();
    final bed = await _bed();
    DeleteJournal(theirs, 'user-b').write({
      'selected': ['x'],
      'roots': {'x': 'x'},
      'versions': {'x': 1},
      'hidden': <String>[],
      'unseen': <String>[],
    });
    disk.kill(theirs);
    bed.h.engine.dispose();
    bed.h = SyncHarness.create(
      store: bed.h.store,
      remote: bed.h.remote,
      clock: bed.h.clock,
      deleteStorage: disk.open(),
    );
    await bed.h.engine.replayDeletes();
    await bed.h.engine.idle();
    expect(_trashed(bed, 'x'), isFalse);
    expect(disk.data, hasLength(1));
    await bed.dispose();
  });

  for (final later in [false, true]) {
    test('§8.3 목록 이동이 지면 함께 바꾼 부모 연결도 뺀다 '
        '(${later ? '뒤에 선 수정' : '같은 수정'})', () async {
      final bed = await _bed({'p': null});
      bed.other('tasks', 'x', {'parent_id': 'p'});
      await _pull(bed);
      bed.h.remote.updateErrors.add(_offline);
      await bed.h.engine.updateTask('x', {
        'list_id': 'mine',
        if (!later) 'parent_id': null,
      });
      await bed.h.engine.idle();
      if (later) {
        await bed.h.engine.updateTask('x', {
          'list_id': 'mine2',
          'parent_id': null,
        });
      }
      bed.other('tasks', 'x', {'list_id': 'theirs'});
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'list_id'), 'theirs');
      expect(bed.serverValue('tasks', 'x', 'parent_id'), 'p');
      await bed.dispose();
    });
  }

  for (final sent in [false, true]) {
    test('§8.3 ${sent ? '보낸 뒤 휴지통 행을 받아도' : '보낼 삭제가 있으면 살아 있는 행을 받아도'} '
        '내 삭제 표시는 남는다', () async {
      final bed = await _bed();
      if (!sent) {
        bed.h.remote.trashErrors.add(_offline);
      }
      await _confirm(bed, await _plan(bed, ['x']));
      bed.other('tasks', 'x', {'title': '남'});
      await _pull(bed);
      await bed.h.engine.keepTypedItem('x', '치던 글');
      await Future<void>.delayed(Duration.zero);
      expect(bed.kinds, isEmpty);
      await bed.dispose();
    });
  }

  for (final failedOnce in [false, true]) {
    test('§5.4 전환 뒤 남이 본문을 비운 것을 내 비우기로 보지 않는다 '
        '(${failedOnce ? '다시 보냄, 제목도 바뀜' : '첫 보냄'})', () async {
      final bed = await _bed();
      final handler = bed.h.remote.rpcHandlers['switch_task_to_checklist']!;
      bed.h.remote.rpcHandlers['switch_task_to_checklist'] = (args) {
        final result = handler(args);
        if (!failedOnce) {
          // 첫 응답에 남의 비우기가 섞여 온 것처럼 만든다.
          bed.other('tasks', 'x', {'content': ''});
        }
        return result;
      };
      if (failedOnce) {
        bed.loseFirstResponse('switch_task_to_checklist');
      } else {
        bed.h.remote.rpcGate = Completer<void>();
      }
      await bed.h.engine.switchToChecklist('x');
      await pumpEventQueue(times: 50);
      await bed.h.engine.deleteTask('x');
      if (failedOnce) {
        bed.other('tasks', 'x', {'content': '', 'title': '남의 제목'});
      }
      bed.h.remote.rpcGate?.complete();
      await bed.online();
      expect(_trashed(bed, 'x'), isFalse);
      expect(bed.kinds, contains(SyncNoticeKind.changedElsewhere));
      await bed.dispose();
    });
  }

  test('§5.11.7 준비 뒤 내가 만든 보류 중인 하위는 R4 에 더 싣지 않는다', () async {
    final bed = await _bed();
    final plan = await _plan(bed, ['x']);
    bed.h.remote.insertErrors.add(_offline);
    await bed.h.engine.createTask('내 하위', parentId: 'x');
    await bed.h.engine.idle();
    bed.h.remote.trashErrors.add(_offline);
    await _confirm(bed, plan);
    final trash = (await bed.h.store.queueEntries()).singleWhere(
      (e) => e.kind == queueTrashTasks,
    );
    expect(trash.payload['task_ids'], ['x']);
    await bed.dispose();
  });

  test('§8.3 Q222 못 본 글이 있는 것과 이미 휴지통인 것이 다르면 남은 것의 안내가 빠지지 않는다', () async {
    final bed = await _bed({'a': null});
    final plan = await _planUnseen(bed, ['x', 'a']);
    bed.other('tasks', 'a', {'deleted_at': bed.h.remote.nowText});
    await bed.h.engine.confirmDelete(plan);
    await _answer(bed);
    expect(_trashed(bed, 'x'), isTrue);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    expect(bed.notices.single.rowId, 'x');
    await bed.dispose();
  });

  for (final conflict in [false, true]) {
    test('§8.3 서버에도 삭제 기록에도 없는 ID 는 빼고 한 번 알린 뒤 나머지를 보낸다 '
        '(${conflict ? '충돌 길' : 'NOT_FOUND 길'})', () async {
      final bed = await _bed({'a': null, 'b': null, 'c': null});
      bed.h.remote.tables['tasks']!.removeWhere(
        (t) => t['id'] == 'b' || t['id'] == 'c',
      );
      if (conflict) {
        bed.h.remote.trashErrors.add(
          const RemoteException(status: 409, message: 'VERSION_CONFLICT'),
        );
      }
      await _confirm(bed, await _plan(bed, ['a', 'b', 'c']));
      await bed.h.engine.updateTask('x', {'title': '뒤의 쓰기'});
      await bed.h.engine.idle();
      await bed.online();
      expect(_trashed(bed, 'a'), isTrue);
      expect(bed.serverValue('tasks', 'x', 'title'), '뒤의 쓰기');
      expect(await bed.h.store.queueEntries(), isEmpty);
      expect(bed.kinds, [SyncNoticeKind.saveFailed]);
      await bed.dispose();
    });
  }

  test('§8.3 대기열에 넣은 뒤 당겨온 남의 하위가 있으면 보내기 직전에 그 뿌리를 뺀다', () async {
    final bed = await _bed({'a': null});
    bed.h.remote.trashErrors.add(_offline);
    await _confirm(bed, await _plan(bed, ['x', 'a']));
    _add(bed, 'new', 'x');
    await _pull(bed);
    await bed.online();
    expect(_trashed(bed, 'x'), isFalse);
    expect(_trashed(bed, 'new'), isFalse);
    expect(_trashed(bed, 'a'), isTrue);
    expect((await bed.h.localTask('x'))!['deleted_at'], isNull);
    expect((await bed.h.localTask('new'))!['deleted_at'], isNull);
    expect(await bed.h.store.queueEntries(), isEmpty);
    expect(bed.kinds, [SyncNoticeKind.changedElsewhere]);
    await bed.dispose();
  });

  test('§8.3 R4 가 거절되면 떼어 낸 남은 하위의 부모 연결이 돌아온다', () async {
    final bed = await _bed();
    bed.h.remote.insertErrors.addAll([_limit, _limit]);
    final child = (await bed.h.engine.createTask('남은 하위', parentId: 'x'))!;
    await bed.h.engine.idle();
    const refused = RemoteException(status: 400, message: 'VALIDATION');
    bed.h.remote.trashErrors.addAll([refused, refused]);
    await _confirm(bed, await _plan(bed, ['x']));
    await bed.online();
    expect((await bed.h.localTask('x'))!['deleted_at'], isNull);
    expect((await bed.h.localTask(child))!['parent_id'], 'x');
    await bed.dispose();
  });

  for (final web in [false, true]) {
    test('00 §8.5 시작할 때 주인 없는 대기 줄을 치운다 · ${web ? '웹' : '기록 없음'}', () async {
      final disk = JournalDisk();
      final first = disk.open();
      final bed = await _bed({'a': null});
      Future<int> rows() async => (await bed.h.store.drafts()).keys
          .where((k) => k.startsWith('delete-plan:'))
          .length;
      SyncHarness next(FakeJournalStorage? storage) => SyncHarness.create(
        store: bed.h.store,
        remote: bed.h.remote,
        clock: bed.h.clock,
        deleteStorage: storage,
      );
      final owner = next(web ? first : null);
      await owner.engine.planDelete(['x']);
      owner.engine.dispose();
      final second = next(web ? disk.open() : null);
      await second.engine.replayDeletes();
      if (web) {
        expect(await rows(), 1, reason: '산 탭의 줄은 둔다');
        disk.kill(first);
        await second.engine.replayDeletes();
      }
      expect(await rows(), 0);
      await second.engine.planDelete(['a']);
      await second.engine.replayDeletes();
      expect(await rows(), 1, reason: '내 대기 줄은 둔다');
      expect(_trashed(bed, 'x'), isFalse);
      second.engine.dispose();
      await bed.dispose();
    });
  }

  test('00 §8.5 DB 가 닫힌 뒤의 ↶ 는 잡히지 않는 오류를 내지 않는다', () async {
    final store = _ClosingStore();
    final h = SyncHarness.create(store: store);
    await h.seedInbox();
    h.remote.addTask(serverTask(id: 'x', changedAt: ConflictBed.at));
    await h.engine.pull();
    await h.engine.idle();
    final plan = (await h.engine.planDelete(['x']))!;
    store.shut = true;
    expect(h.engine.discardDelete(plan), isTrue);
    await pumpEventQueue();
    store.shut = false;
    await h.dispose();
  });

  test('§8.3 낡은 당겨오기가 지운 하위를 살려 보여도 서버에서 휴지통이면 남의 것으로 보지 않는다', () async {
    final bed = await _bed({'c': 'x'});
    await _confirm(bed, await _plan(bed, ['c']));
    bed.h.remote.trashErrors.add(_offline);
    await _confirm(bed, await _plan(bed, ['x']));
    final row = (await bed.h.localTask('c'))!;
    await bed.h.store.putRow('tasks', {...row, 'deleted_at': null});
    await bed.online();
    expect(_trashed(bed, 'x'), isTrue);
    expect(bed.kinds, isEmpty);
    await bed.dispose();
  });
}
