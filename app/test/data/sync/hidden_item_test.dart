@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

/// Q220 (사람 결정 2026-12-26): 글 모드가 된 할 일에 다른 기기가 더한 항목이 남아 안 보이면 알리고 항목 글을 보관한다.
/// 본문에는 붙이지 않는다. 6A 계약 「Q220 (B2)」.
void main() {
  /// 다른 기기가 `x` 에 항목을 더했다.
  void otherAdds(
    ConflictBed bed,
    String id,
    String title, {
    String? deletedAt,
  }) {
    bed.h.clock.advance(const Duration(seconds: 1));
    bed.h.remote.tables['checklist_items']!.add(
      tableRow(
        'checklist_items',
        id,
        changedAt: bed.h.remote.nowText,
        extra: {'task_id': 'x', 'title': title, 'deleted_at': deletedAt},
      ),
    );
  }

  void offline(ConflictBed bed) {
    for (final id in const ['x', 'i0', 'i1']) {
      bed.h.remote.rejectUpdateFor[id] = const RemoteException.network();
    }
  }

  Future<void> pull(ConflictBed bed) async {
    bed.h.clock.advance(const Duration(minutes: 1));
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    await pumpEventQueue();
  }

  Future<void> reconnect(ConflictBed bed) async {
    bed.h.remote.rejectUpdateFor.clear();
    await bed.online();
    await pumpEventQueue();
  }

  List<String> hiddenNotices(ConflictBed bed) => [
    for (final n in bed.notices)
      if (n.kind == SyncNoticeKind.changedElsewhere &&
          n.table == 'checklist_items')
        n.rowId!,
  ];

  Object? body(ConflictBed bed) => bed.serverValue('tasks', 'x', 'content');

  Future<void> expectHidden(ConflictBed bed) async {
    expect(hiddenNotices(bed), ['i9']);
    expect(await bed.held('title'), ['두부']);
    expect('${body(bed)}', isNot(contains('두부')), reason: '본문에 붙이지 않는다');
    expect(
      bed.serverValue('checklist_items', 'i9', 'deleted_at'),
      isNull,
      reason: '서버의 항목은 지우지 않는다',
    );
  }

  test('§5.4 Q220 내가 글 모드로 바꾸는 사이 남이 더한 항목: 보낸 직후의 당겨오기에서 안내·보관', () async {
    final bed = await ConflictBed.start();
    offline(bed);
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    otherAdds(bed, 'i9', '두부');
    await reconnect(bed);
    expect(bed.serverValue('tasks', 'x', 'kind'), 'text');
    await expectHidden(bed);
    await bed.dispose();
  });

  test('§5.4 Q220 전환을 보내기 전에 당겨온 항목도 안내·보관', () async {
    final bed = await ConflictBed.start();
    offline(bed);
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    otherAdds(bed, 'i9', '두부');
    await pull(bed);
    expect(hiddenNotices(bed), ['i9']);
    await reconnect(bed);
    await expectHidden(bed);
    await bed.dispose();
  });

  test('§5.4 Q220 전환이 끝난 뒤의 당겨오기로 온 항목: 안내·보관, 다시 당겨와도 한 번', () async {
    final bed = await ConflictBed.start();
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    await pull(bed);
    otherAdds(bed, 'i9', '두부');
    await pull(bed);
    await pull(bed);
    await pull(bed);
    await expectHidden(bed);
    await bed.dispose();
  });

  test('§5.4 Q220 체크리스트로 되돌려도 안내와 보관이 다시 생기지 않는다', () async {
    final bed = await ConflictBed.start();
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    otherAdds(bed, 'i9', '두부');
    await pull(bed);
    await bed.h.engine.switchToChecklist('x');
    await bed.h.engine.idle();
    await pull(bed);
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    await pull(bed);
    expect(hiddenNotices(bed), ['i9']);
    expect(await bed.held('title'), ['두부']);
    await bed.dispose();
  });

  test('§5.4 Q220 내가 바꾸며 지운 항목·이미 알던 항목은 남이 더한 것으로 세지 않는다', () async {
    final bed = await ConflictBed.start();
    // 남이 먼저 더한 항목을 당겨와 알고 있다가 바꾼다.
    otherAdds(bed, 'i9', '두부');
    await pull(bed);
    offline(bed);
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    await pull(bed);
    await reconnect(bed);
    await pull(bed);
    expect(hiddenNotices(bed), isEmpty);
    expect(await bed.held('title'), isEmpty);
    await bed.dispose();
  });

  test('§5.4 Q220 남이 글 모드로 바꿨고 항목 삭제는 아직 안 온 사이: 알던 항목은 세지 않는다', () async {
    final bed = await ConflictBed.start();
    bed.other('tasks', 'x', {'kind': 'text', 'content': '우유\n항목 i0\n항목 i1'});
    await pull(bed);
    expect(hiddenNotices(bed), isEmpty);
    expect(await bed.held('title'), isEmpty);
    await bed.dispose();
  });

  test('§5.4 Q220 새로 온 항목의 글이 본문의 한 줄에 있으면 안 보이는 것이 아니다', () async {
    final bed = await ConflictBed.start();
    otherAdds(bed, 'i9', '두부');
    bed.other('tasks', 'x', {'kind': 'text', 'content': '우유\n두부'});
    await pull(bed);
    expect(hiddenNotices(bed), isEmpty);
    expect(await bed.held('title'), isEmpty);
    await bed.dispose();
  });

  test('§5.4 Q220 지워진 채로 온 항목·휴지통에 간 할 일의 항목은 세지 않는다', () async {
    final bed = await ConflictBed.start();
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    otherAdds(bed, 'i8', '지운 것', deletedAt: bed.h.remote.nowText);
    await pull(bed);
    otherAdds(bed, 'i9', '두부');
    bed.other('tasks', 'x', {'deleted_at': bed.h.remote.nowText});
    await pull(bed);
    expect(hiddenNotices(bed), isEmpty);
    expect(await bed.held('title'), isEmpty);
    await bed.dispose();
  });

  test('§5.4 Q220 읽는 사이 남이 체크리스트로 바꿨으면(서버가 체크리스트) 안내하지 않는다', () async {
    final bed = await ConflictBed.start();
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    await pull(bed);
    otherAdds(bed, 'i9', '두부');
    // 할 일 표를 읽은 뒤에 바뀐 것처럼: 서버는 체크리스트인데 이번 당겨오기의 할 일 행에는 없다.
    bed.h.remote.serverRow('tasks', 'x')!['kind'] = 'checklist';
    await pull(bed);
    expect(hiddenNotices(bed), isEmpty);
    expect(await bed.held('title'), isEmpty);
    await bed.dispose();
  });

  test('§5.4 Q220 확인 읽기가 끊기면 다음 당겨오기에서 한다', () async {
    final bed = await ConflictBed.start();
    await bed.h.engine.switchToText('x');
    await bed.h.engine.idle();
    await pull(bed);
    otherAdds(bed, 'i9', '두부');
    bed.h.remote.fetchRowErrors.add(const RemoteException.network());
    await pull(bed);
    expect(hiddenNotices(bed), isEmpty);
    await pull(bed);
    await expectHidden(bed);
    await bed.dispose();
  });

  // ── 반대 방향: 이 기기가 끊긴 채 더한 항목이 남의 글 모드 전환에 가려진다 (사람 결정 2026-12-30) ──

  group('§5.4 Q220 끊긴 채 더한 항목', () {
    void cut(ConflictBed bed) => bed.h.remote.insertRowErrors.addAll(
      List.filled(20, const RemoteException.network()),
    );

    Future<String> addOffline(ConflictBed bed, [String title = '계란']) async {
      cut(bed);
      final (_, id) = await bed.h.engine.addChecklistItem('x', title);
      await bed.h.engine.idle();
      return id!;
    }

    /// 다른 기기가 자기가 아는 항목만 본문에 붙이고 글 모드로 바꾼다.
    void otherSwitches(ConflictBed bed) {
      bed.other('tasks', 'x', {'kind': 'text', 'content': '우유\n항목 i0\n항목 i1'});
      for (final id in const ['i0', 'i1']) {
        bed.other('checklist_items', id, {'deleted_at': bed.h.remote.nowText});
      }
    }

    Future<void> back(ConflictBed bed) async {
      bed.h.remote.insertRowErrors.clear();
      await bed.online();
      await pumpEventQueue();
    }

    Future<void> expectTold(ConflictBed bed, String id) async {
      expect(hiddenNotices(bed), [id]);
      expect(await bed.held('title'), ['계란']);
      expect('${body(bed)}', isNot(contains('계란')));
      expect(bed.serverValue('checklist_items', id, 'deleted_at'), isNull);
    }

    test('보낸 뒤에 당겨와도 안내·보관, 다시 당겨와도 한 번', () async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      otherSwitches(bed);
      await back(bed);
      await pull(bed);
      await pull(bed);
      await expectTold(bed, id);
      await bed.dispose();
    });

    test('보내기 전에 당겨와도 안내·보관, 보낸 뒤에도 한 번', () async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      otherSwitches(bed);
      await pull(bed);
      expect(hiddenNotices(bed), [id]);
      await back(bed);
      await pull(bed);
      await expectTold(bed, id);
      await bed.dispose();
    });

    test('끊긴 채 앱을 다시 켜도 안내·보관, 또 켜도 다시 알리지 않는다', () async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      otherSwitches(bed);
      bed.restart();
      await back(bed);
      await expectTold(bed, id);
      bed.restart();
      await pull(bed);
      await pull(bed);
      expect(hiddenNotices(bed), isEmpty);
      expect(await bed.held('title'), ['계란']);
      await bed.dispose();
    });

    test('다른 기기가 더해 이 기기가 알던 항목은 더한 기기의 몫이라 알리지 않는다', () async {
      final bed = await ConflictBed.start();
      otherAdds(bed, 'i9', '두부');
      await pull(bed);
      otherSwitches(bed);
      await pull(bed);
      expect(hiddenNotices(bed), isEmpty);
      expect(await bed.held('title'), isEmpty);
      await bed.dispose();
    });

    test('남이 모드를 여러 번 바꿔도 한 번', () async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      otherSwitches(bed);
      await back(bed);
      for (var i = 0; i < 2; i++) {
        bed.other('tasks', 'x', {'kind': 'checklist'});
        // 같은 항목은 글이 달라져도 다시 알리지 않는다.
        bed.other('checklist_items', id, {'title': '계란 $i'});
        await pull(bed);
        bed.other('tasks', 'x', {'kind': 'text'});
        await pull(bed);
      }
      expect(hiddenNotices(bed), [id]);
      expect(await bed.held('title'), ['계란']);
      await bed.dispose();
    });

    test('내 제목 수정이 충돌해 서버 행을 받는 길로 알게 돼도 안내·보관', () async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      bed.h.remote.rejectUpdateFor['x'] = const RemoteException.network();
      await bed.h.engine.updateRow('tasks', 'x', {'title': '장 보기'});
      await bed.h.engine.idle();
      otherSwitches(bed);
      bed.h.remote.rejectUpdateFor.clear();
      await back(bed);
      await pull(bed);
      expect(hiddenNotices(bed), [id]);
      await bed.dispose();
    });

    test('내가 글 모드로 바꾸면 안내하지 않는다', () async {
      final bed = await ConflictBed.start();
      await addOffline(bed);
      await bed.h.engine.switchToText('x');
      await bed.h.engine.idle();
      await back(bed);
      await pull(bed);
      expect(hiddenNotices(bed), isEmpty);
      expect(await bed.held('title'), isEmpty);
      await bed.dispose();
    });

    test('내가 지운 항목은 남이 글 모드로 바꿔도 안내하지 않는다', () async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      await bed.h.engine.deleteChecklistItem(id);
      await bed.h.engine.idle();
      otherSwitches(bed);
      await back(bed);
      await pull(bed);
      expect(hiddenNotices(bed), isEmpty);
      expect(await bed.held('title'), isEmpty);
      await bed.dispose();
    });

    test('내가 체크리스트로 바꾸는 것을 보내기 전에 온 옛 글 모드 행은 남의 전환이 아니다', () async {
      final bed = await ConflictBed.start(kind: 'text', content: '우유\n계란');
      bed.h.remote.rpcErrors.addAll(
        List.filled(20, const RemoteException.network()),
      );
      await bed.h.engine.switchToChecklist('x');
      await bed.h.engine.idle();
      await addOffline(bed, '두부');
      bed.other('tasks', 'x', {'title': '장 보기'});
      await pull(bed);
      expect(hiddenNotices(bed), isEmpty);
      expect(await bed.held('title'), isEmpty);
      await bed.dispose();
    });

    test('거절돼 남은 항목이 남의 전환 뒤 다시 보내져 성공하면 안내·보관 한 번', () async {
      final bed = await ConflictBed.start();
      // 가짜 서버는 같은 쓰기의 다시 보내기에 같은 오류를 돌려준다.
      bed.h.remote.insertRowErrors.add(
        const RemoteException(status: 400, message: 'LIMIT_EXCEEDED'),
      );
      final (_, id) = await bed.h.engine.addChecklistItem('x', '계란');
      await bed.h.engine.idle();
      await bed.h.engine.flush(force: true);
      await bed.h.engine.idle();
      otherSwitches(bed);
      await pull(bed);
      await pull(bed);
      expect(hiddenNotices(bed), isEmpty);
      await bed.h.engine.resendKept(['x']);
      await bed.h.engine.idle();
      await bed.h.engine.flush(force: true);
      await bed.h.engine.idle();
      expect(bed.serverValue('checklist_items', id!, 'title'), '계란');
      await pumpEventQueue();
      await pull(bed);
      await pull(bed);
      await expectTold(bed, id);
      await bed.dispose();
    });

    test('알린 뒤에 고친 항목 글은 안내 없이 보관 글을 갱신한다', () async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      otherSwitches(bed);
      await pull(bed);
      await bed.h.engine.renameChecklistItem(id, '계란 열 개', autosave: true);
      await bed.h.engine.idle();
      await back(bed);
      await pull(bed);
      expect(hiddenNotices(bed), [id]);
      expect(await bed.held('title'), ['계란 열 개']);
      await bed.dispose();
    });

    test('알린 뒤에 화면이 맡긴 항목 글도 안내 없이 보관 글을 갱신한다', () async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      otherSwitches(bed);
      await pull(bed);
      final before = bed.kinds.length;
      await bed.h.engine.keepTypedItem('x', '계란 열 개', itemId: id);
      await pumpEventQueue();
      expect(bed.kinds.length, before);
      expect(await bed.held('title'), ['계란 열 개']);
      await bed.dispose();
    });

    test('내 체크리스트 전환이 거절되면 더한 항목 글은 보관하고 「다른 기기에서 바뀜」은 없다', () async {
      final bed = await ConflictBed.start(kind: 'text', content: '우유');
      bed.h.remote.rpcErrors.add(const RemoteException.network());
      await bed.h.engine.switchToChecklist('x');
      await bed.h.engine.idle();
      final id = await addOffline(bed);
      bed.h.remote.rpcErrors.add(
        const RemoteException(status: 400, message: 'LIMIT_EXCEEDED'),
      );
      await back(bed);
      await back(bed);
      expect(bed.kinds, [SyncNoticeKind.saveFailed]);
      expect(await bed.held('title'), ['계란']);
      expect(bed.serverValue('tasks', 'x', 'kind'), 'text');
      expect(id, isNotEmpty);
      await bed.dispose();
    });

    test('내 체크리스트 전환이 version 충돌로 버려져도 「다른 기기에서 바뀜」은 전환의 것 하나다', () async {
      final bed = await ConflictBed.start(kind: 'text', content: '우유');
      bed.h.remote.rpcErrors.add(const RemoteException.network());
      await bed.h.engine.switchToChecklist('x');
      await bed.h.engine.idle();
      await addOffline(bed);
      bed.other('tasks', 'x', {'title': '장 보기'});
      await back(bed);
      await back(bed);
      expect(hiddenNotices(bed), isEmpty);
      expect(await bed.held('title'), ['계란']);
      await bed.dispose();
    });

    test('가려진 항목의 보관 줄이 있어도 할 일 삭제는 그대로 확정된다', () async {
      final bed = await ConflictBed.start();
      await addOffline(bed);
      otherSwitches(bed);
      await back(bed);
      await pull(bed);
      expect(await bed.held('title'), ['계란']);
      await bed.h.engine.deleteTask('x');
      await bed.h.engine.idle();
      await back(bed);
      expect(bed.serverValue('tasks', 'x', 'deleted_at'), isNotNull);
      expect(await bed.held('title'), ['계란']);
      await bed.dispose();
    });

    /// 한 번 알린 뒤의 상태.
    Future<(ConflictBed, String)> told() async {
      final bed = await ConflictBed.start();
      final id = await addOffline(bed);
      otherSwitches(bed);
      await back(bed);
      await pull(bed);
      expect(hiddenNotices(bed), [id]);
      return (bed, id);
    }

    /// 체크리스트로 되돌려 항목이 다시 보인다.
    Future<void> shownAgain(ConflictBed bed) async {
      bed.other('tasks', 'x', {'kind': 'checklist', 'content': ''});
      await pull(bed);
    }

    Future<void> hiddenAgain(
      ConflictBed bed,
      String id, {
      required bool delete,
    }) async {
      bed.other('tasks', 'x', {'kind': 'text', 'content': '우유'});
      if (delete) {
        bed.other('checklist_items', id, {'deleted_at': bed.h.remote.nowText});
      }
      await pull(bed);
    }

    for (final delete in [true, false]) {
      final how = delete ? '지우며' : '두고';
      test('다시 보인 뒤 남이 항목을 $how 바꿀 때 치던 글은 보관·안내하고 앞 글은 둔다', () async {
        final (bed, id) = await told();
        await shownAgain(bed);
        await hiddenAgain(bed, id, delete: delete);
        expect(hiddenNotices(bed), [id], reason: '전환만으로는 다시 알리지 않는다');
        await bed.h.engine.keepTypedItem('x', '계란 열 개', itemId: id);
        await pumpEventQueue();
        expect(hiddenNotices(bed), [id, id]);
        expect(await bed.held('title'), ['계란', '계란 열 개']);
        await bed.dispose();
      });
    }

    test('가려진 채 지워진 항목에 치던 글도 보관·안내하고 앞 글은 둔다', () async {
      final (bed, id) = await told();
      bed.other('checklist_items', id, {'deleted_at': bed.h.remote.nowText});
      await pull(bed);
      await bed.h.engine.keepTypedItem('x', '계란 열 개', itemId: id);
      await pumpEventQueue();
      expect(hiddenNotices(bed), [id, id]);
      expect(await bed.held('title'), ['계란', '계란 열 개']);
      await bed.dispose();
    });

    test('다시 보인 뒤 지워진 항목의 이름 저장도 보관·안내하고 앞 글은 둔다', () async {
      final (bed, id) = await told();
      await shownAgain(bed);
      await hiddenAgain(bed, id, delete: true);
      await bed.h.engine.renameChecklistItem(
        id,
        '계란 열 개',
        seen: '계란',
        autosave: true,
      );
      await bed.h.engine.idle();
      await pumpEventQueue();
      expect(hiddenNotices(bed), [id, id]);
      expect(await bed.held('title'), ['계란', '계란 열 개']);
      await bed.dispose();
    });

    test('되돌림과 전환을 되풀이해도 다시 알리지 않는다 (다시 켜도)', () async {
      final (bed, id) = await told();
      for (var i = 0; i < 3; i++) {
        await shownAgain(bed);
        await hiddenAgain(bed, id, delete: false);
      }
      expect(hiddenNotices(bed), [id]);
      bed.restart();
      await shownAgain(bed);
      await hiddenAgain(bed, id, delete: false);
      expect(hiddenNotices(bed), isEmpty);
      expect(await bed.held('title'), ['계란']);
      await bed.dispose();
    });

    /// 내 전환이 거절돼 더한 항목이 안 보이게 된 상태.
    Future<(ConflictBed, String)> rejected() async {
      final bed = await ConflictBed.start(kind: 'text', content: '우유');
      bed.h.remote.rpcErrors.add(const RemoteException.network());
      await bed.h.engine.switchToChecklist('x');
      await bed.h.engine.idle();
      final id = await addOffline(bed);
      bed.h.remote.rpcErrors.add(
        const RemoteException(status: 400, message: 'LIMIT_EXCEEDED'),
      );
      await back(bed);
      await back(bed);
      expect(bed.kinds, [SyncNoticeKind.saveFailed]);
      return (bed, id);
    }

    test('내 전환이 거절된 뒤 다시 바꿔 성공하고 남이 글 모드로 바꾸면 한 번 알린다', () async {
      final (bed, id) = await rejected();
      bed.h.remote.rpcErrors.clear();
      await bed.h.engine.switchToChecklist('x');
      await bed.h.engine.idle();
      await back(bed);
      expect(bed.serverValue('tasks', 'x', 'kind'), 'checklist');
      expect(hiddenNotices(bed), isEmpty);
      await hiddenAgain(bed, id, delete: false);
      await pull(bed);
      expect(hiddenNotices(bed), [id]);
      expect(
        (await bed.held('title')).where((t) => t == '계란'),
        hasLength(1),
      );
      await shownAgain(bed);
      await hiddenAgain(bed, id, delete: false);
      expect(hiddenNotices(bed), [id]);
      await bed.dispose();
    });

    test('내 전환이 거듭 거절돼도 「다른 기기에서 바뀜」은 없다', () async {
      final (bed, _) = await rejected();
      bed.h.remote.rpcErrors
        ..clear()
        ..add(const RemoteException(status: 400, message: 'VALIDATION'));
      await bed.h.engine.switchToChecklist('x');
      await bed.h.engine.idle();
      await back(bed);
      await back(bed);
      expect(bed.serverValue('tasks', 'x', 'kind'), 'text');
      expect(hiddenNotices(bed), isEmpty);
      await bed.dispose();
    });
  });
}
