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
}
