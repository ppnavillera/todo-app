import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 내 쓰기의 응답이 늦는 사이 다른 기기의 글이 당겨오는 경우 (00 §8.3, 3C C1). 결과는 「가」: 앱을 켠 동안이면 내 글이
/// 이기고 남의 글은 보관·안내 1번, 다시 켠 뒤에 보내는 것은 서버 값이다.
void main() {
  const changed = [SyncNoticeKind.changedElsewhere];

  /// 화면에 보이던 글([seen], 없으면 지금 로컬 행의 것) 위에 친 자동 저장.
  Future<void> save(
    ConflictBed b,
    String field,
    String text, {
    String? seen,
  }) async {
    final row = await b.h.store.getRow('tasks', 'x');
    await b.h.engine.updateTask(
      'x',
      {field: text},
      autosave: true,
      seen: {field: seen ?? '${row?[field] ?? ''}'},
    );
  }

  /// 첫 본문 저장이 서버에 반영되고 응답이 늦는다. 그 사이 다른 기기가 [field] 를 고치고 내가 당겨온다.
  Future<ConflictBed> heldResponse({
    String field = 'content',
    String theirs = '남의 글',
  }) async {
    final b = await ConflictBed.start(kind: 'text');
    b.h.remote.applyThenHangUpdates = 1;
    await save(b, 'content', '내 1');
    await pumpEventQueue();
    expect(b.serverValue('tasks', 'x', 'content'), '내 1');
    b.other('tasks', 'x', {field: theirs});
    await b.h.engine.pull();
    return b;
  }

  Future<void> answer(ConflictBed b) async {
    b.h.remote.hung.single.complete();
    await b.h.engine.idle();
  }

  Future<void> settle(ConflictBed b) async {
    await b.online();
    await b.online();
  }

  test('§8.3 응답이 늦는 사이 같은 칸: 내 글이 이기고 남의 글은 보관, 안내 1번', () async {
    final b = await heldResponse();
    await save(b, 'content', '내 2');
    await answer(b);
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '내 2');
    expect(await b.held('content'), ['남의 글']);
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 응답이 늦는 사이 다른 칸: 둘 다 남고 안내 없음', () async {
    final b = await heldResponse(field: 'title', theirs: '남의 제목');
    await save(b, 'content', '내 2');
    await answer(b);
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '내 2');
    expect(b.serverValue('tasks', 'x', 'title'), '남의 제목');
    expect(await b.held('content'), isEmpty);
    expect(await b.held('title'), isEmpty);
    expect(b.kinds, isEmpty);
    await b.dispose();
  });

  test('§8.3 응답이 늦는 사이 같은 글: 보관하지 않는다', () async {
    final b = await heldResponse(theirs: '내 2');
    await save(b, 'content', '내 2', seen: '내 1');
    await answer(b);
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '내 2');
    expect(await b.held('content'), isEmpty);
    expect(b.kinds, isEmpty);
    await b.dispose();
  });

  test('§8.3 뒤 수정을 보내기 전에 다시 켬 (응답은 왔다): 서버 값, 내 글은 보관', () async {
    final b = await heldResponse();
    await save(b, 'content', '내 2');
    b.h.remote.updateErrors.add(const RemoteException.network());
    await answer(b);
    b.restart();
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
    expect(await b.held('content'), ['내 2']);
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 뒤 수정을 보내기 전에 다시 켬 (응답 전): 서버 값, 내 글은 보관', () async {
    final b = await heldResponse();
    await save(b, 'content', '내 2');
    b.restart();
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
    expect(await b.held('content'), ['내 2']);
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 응답 뒤 다음 당겨오기 전에 친 글: 남의 글을 안내 없이 덮지 않는다', () async {
    final b = await heldResponse();
    // 응답 뒤의 당겨오기·다시 읽기가 되지 않는다 (막 끊겼다).
    b.h.remote.fetchErrors.addAll(
      List.filled(20, const RemoteException.network()),
    );
    b.h.remote.fetchRowErrors.addAll(
      List.filled(20, const RemoteException.network()),
    );
    await answer(b);
    await save(b, 'content', '내 2', seen: '내 1');
    await b.h.engine.idle();
    b.h.remote.fetchErrors.clear();
    b.h.remote.fetchRowErrors.clear();
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '내 2');
    expect(await b.held('content'), ['남의 글']);
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 응답 뒤 당겨오기가 남의 행을 다시 받지 않아도: 로컬이 서버와 같고, 치면 보관·안내', () async {
    final b = await ConflictBed.start();
    b.h.remote.applyThenHangUpdates = 1;
    await save(b, 'title', '내 1');
    await pumpEventQueue();
    b.other('tasks', 'x', {'title': '남의 제목'});
    // 그 뒤의 다른 변경이 겹침 시간(5초)보다 뒤라 커서가 남의 행을 지나간다.
    b.h.clock.advance(const Duration(seconds: 30));
    b.h.remote.addTask(
      serverTask(id: 'y', changedAt: b.h.remote.nowText, title: '다른 할 일'),
    );
    await b.h.engine.pull();
    await answer(b);
    await settle(b);

    expect((await b.h.localTask('x'))!['title'], '남의 제목');
    expect(b.kinds, isEmpty);
    await save(b, 'title', '내 2', seen: '내 1');
    await settle(b);
    expect(b.serverValue('tasks', 'x', 'title'), '내 2');
    expect(await b.held('title'), ['남의 제목']);
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 응답을 반영하고 대기열에서 빼기 전에 당겨와도: 남의 글을 안내 없이 덮지 않는다', () async {
    final store = _HookStore(AppDatabase(NativeDatabase.memory()));
    final h = SyncHarness.create(store: store);
    await h.seedInbox();
    h.remote.addTask({
      ...serverTask(id: 'x', changedAt: ConflictBed.at, title: '장보기'),
      'content': '우유',
      'kind': 'text',
    });
    await h.engine.pull();
    await h.engine.idle();
    final notices = <SyncNotice>[];
    h.engine.notices.listen(notices.add);
    Future<void> type(String text, String seen) => h.engine.updateTask(
      'x',
      {'content': text},
      autosave: true,
      seen: {'content': seen},
    );

    h.remote.applyThenHangUpdates = 1;
    await type('내 1', '우유');
    await pumpEventQueue();
    h.clock.advance(const Duration(seconds: 1));
    h.remote.serverTaskById('x')!
      ..['content'] = '남의 글'
      ..['version'] = 3
      ..['changed_at'] = h.remote.nowText;
    // 응답 트랜잭션 뒤, 바깥의 대기열 제거 직전에 당겨오기가 끼고 그 직후에 친다.
    store.beforeRemove = () async {
      await h.engine.pull();
      // 다음 당겨오기는 되지 않는다.
      h.remote.fetchErrors.addAll(
        List.filled(20, const RemoteException.network()),
      );
    };
    h.remote.hung.single.complete();
    await h.engine.idle();
    store.beforeRemove = null;
    final shown = '${(await h.localTask('x'))!['content']}';
    await type('내 2', shown == '남의 글' ? '내 1' : shown);
    h.remote.fetchErrors.clear();
    for (var i = 0; i < 2; i++) {
      h.clock.advance(const Duration(minutes: 5));
      await h.engine.flush(force: true);
      await h.engine.idle();
      await h.engine.pull();
      await h.engine.idle();
    }

    final held = [
      for (final e in await h.store.queueEntries())
        if (e.payload['held'] != null) (e.payload['held']! as Map)['content'],
    ];
    expect(h.remote.serverTaskById('x')!['content'], '내 2');
    expect(held, ['남의 글']);
    expect([for (final n in notices) n.kind], changed);
    await h.dispose();
  });

  // 항목 저장은 자동 저장이 아니어서 version 충돌이면 서버 값이 이긴다(계약 「남은 것」). 항목도 「가」를 따르게 하는 것은
  // 스프린트 6 이다 (Q215). 여기서는 안내 없이 덮지 않는 것만 본다.
  test(
    '§8.3 항목 이름의 응답이 늦는 사이 남이 바꾸고 이어서 바꿈: 서버 이름, 내 이름은 보관·안내 (Q215)',
    () async {
      final b = await ConflictBed.start();
      Future<void> rename(String title, String seen) =>
          b.h.engine.renameChecklistItem('i0', title, seen: seen);
      b.h.remote.applyThenHangUpdates = 1;
      await rename('내 항목 1', '항목 i0');
      await pumpEventQueue();
      b.other('checklist_items', 'i0', {'title': '남의 항목'});
      await b.h.engine.pull();
      await rename('내 항목 2', '내 항목 1');
      await answer(b);
      await settle(b);

      expect(b.serverValue('checklist_items', 'i0', 'title'), '남의 항목');
      expect(await b.held('title'), ['내 항목 2']);
      expect(b.kinds, changed);
      await b.dispose();
    },
  );

  test('§8.3 항목 추가의 응답이 늦는 사이 남이 이름을 바꾸고 이어서 바꿈: 안내 없이 덮지 않는다', () async {
    final b = await ConflictBed.start();
    b.h.remote.applyThenHangInsertRows = 1;
    final (_, added) = await b.h.engine.addChecklistItem('x', '내 새 항목');
    await pumpEventQueue();
    b.other('checklist_items', added!, {'title': '남의 이름'});
    await b.h.engine.pull();
    // 칸에는 아직 내가 친 이름이 보인다(치는 중): 그 위에 이어서 친다.
    await b.h.engine.renameChecklistItem(added, '내 새 이름', seen: '내 새 항목');
    await answer(b);
    await settle(b);

    final server = b.serverValue('checklist_items', added, 'title');
    final kept = [...await b.held('title')];
    expect([server, ...kept], containsAll(['남의 이름', '내 새 이름']));
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 응답 뒤 다시 읽지 못해도: 당겨와 보이던 남의 제목이 옛 값으로 돌아간 채 남지 않는다', () async {
    final b = await ConflictBed.start(kind: 'text');
    b.h.remote.applyThenHangUpdates = 1;
    await save(b, 'content', '내 1');
    await pumpEventQueue();
    b.other('tasks', 'x', {'title': '남의 제목'});
    b.h.clock.advance(const Duration(seconds: 30));
    b.h.remote.addTask(
      serverTask(id: 'y', changedAt: b.h.remote.nowText, title: '다른 할 일'),
    );
    await b.h.engine.pull();
    b.h.remote.fetchErrors.addAll(
      List.filled(4, const RemoteException.network()),
    );
    b.h.remote.fetchRowErrors.addAll(
      List.filled(4, const RemoteException.network()),
    );
    await answer(b);
    b.h.remote.fetchErrors.clear();
    b.h.remote.fetchRowErrors.clear();
    await settle(b);

    expect((await b.h.localTask('x'))!['title'], '남의 제목');
    expect((await b.h.localTask('x'))!['content'], '내 1');
    expect(b.kinds, isEmpty);
    await b.dispose();
  });

  test('§8.3 글 모드 전환의 응답이 늦는 사이 남이 본문을 고치고 이어서 침: 남의 본문은 보관·안내', () async {
    final b = await ConflictBed.start();
    b.h.remote.applyThenHangUpdates = 1;
    expect(await b.h.engine.switchToText('x'), isTrue);
    await pumpEventQueue();
    final joined = '${b.serverValue('tasks', 'x', 'content')}';
    b.other('tasks', 'x', {'content': '남의 본문'});
    await b.h.engine.pull();
    await save(b, 'content', '내 본문', seen: joined);
    await answer(b);
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '내 본문');
    expect(await b.held('content'), ['남의 본문']);
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 체크 응답이 늦는 사이 남이 본문을 고치고 이어서 침: 남의 본문은 보관·안내', () async {
    final b = await ConflictBed.start();
    b.h.remote.applyThenHangRpcs = 1;
    await b.h.engine.setChecklistItemChecked('i0', checked: true);
    await pumpEventQueue();
    await save(b, 'content', '내 1');
    b.other('tasks', 'x', {'content': '남의 글'});
    await b.h.engine.pull();
    await save(b, 'content', '내 2');
    await answer(b);
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '내 2');
    expect(await b.held('content'), ['남의 글']);
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 완료 응답이 늦는 사이 남이 본문을 고치고 이어서 침: 남의 본문은 보관·안내', () async {
    final b = await ConflictBed.start(kind: 'text');
    b.h.remote.applyThenHangRpcs = 1;
    await b.h.engine.completeTask('x');
    await pumpEventQueue();
    await save(b, 'content', '내 1');
    b.other('tasks', 'x', {'content': '남의 글'});
    await b.h.engine.pull();
    await save(b, 'content', '내 2');
    await answer(b);
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '내 2');
    expect(await b.held('content'), ['남의 글']);
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 체크리스트 전환의 본문 비우기 응답이 늦는 사이 남의 본문: 덮지 않고 거짓 안내 없음', () async {
    final b = await ConflictBed.start(kind: 'text');
    b.h.remote.applyThenHangUpdates = 1;
    await b.h.engine.switchToChecklist('x');
    await pumpEventQueue();
    b.other('tasks', 'x', {'content': '남의 글'});
    await b.h.engine.pull();
    await answer(b);
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
    expect((await b.h.localTask('x'))!['content'], '남의 글');
    expect(b.kinds, isEmpty);
    await b.dispose();
  });

  test('§8.3 목록 이름의 응답이 늦는 사이 남이 바꾸고 이어서 바꿈: 서버 값, 안내 1번', () async {
    final b = await ConflictBed.start();
    b.h.remote.applyThenHangUpdates = 1;
    await b.h.engine.updateRow('lists', SyncHarness.inboxId, {
      'name': '내 이름 1',
    });
    await pumpEventQueue();
    b.other('lists', SyncHarness.inboxId, {'name': '남의 이름'});
    await b.h.engine.pull();
    await b.h.engine.updateRow('lists', SyncHarness.inboxId, {
      'name': '내 이름 2',
    });
    await answer(b);
    await settle(b);

    // 목록 이름은 글이 아니다: 같은 칸을 둘 다 바꾸면 서버 값 + 안내 (00 §8.3).
    expect(b.serverValue('lists', SyncHarness.inboxId, 'name'), '남의 이름');
    expect(b.kinds, changed);
    await b.dispose();
  });

  test('§8.3 다른 기기 없이 응답이 늦는 사이 이어 쳐도 거짓 안내·보관 없음', () async {
    final b = await ConflictBed.start(kind: 'text');
    b.h.remote.applyThenHangUpdates = 1;
    await save(b, 'content', '내 1');
    await pumpEventQueue();
    await b.h.engine.pull();
    await save(b, 'content', '내 2');
    await save(b, 'title', '내 제목');
    await answer(b);
    await settle(b);

    expect(b.serverValue('tasks', 'x', 'content'), '내 2');
    expect(b.serverValue('tasks', 'x', 'title'), '내 제목');
    expect(await b.held('content'), isEmpty);
    expect(b.kinds, isEmpty);
    await b.dispose();
  });
}

/// 대기열에서 빼기 **직전**(트랜잭션 밖일 때만)에 끼어드는 자리를 둔 로컬 DB.
class _HookStore extends DriftLocalStore {
  _HookStore(super.db);

  static const _inside = #insideTransaction;
  Future<void> Function()? beforeRemove;

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      runZoned(() => super.transaction(action), zoneValues: {_inside: true});

  @override
  Future<void> removeQueueEntry(int seq) async {
    final hook = beforeRemove;
    if (hook != null && Zone.current[_inside] != true) {
      beforeRemove = null;
      await hook();
    }
    await super.removeQueueEntry(seq);
  }
}
