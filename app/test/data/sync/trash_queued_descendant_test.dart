import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/task_actions.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 뒤에 선 휴지통 항목이 로컬에 입힌 `deleted_at` 은 서버의 삭제가 아니다: 부모의 삭제를 보낼 때 그런 하위도 서버에서
/// 확인한다 (00 §8.3·§8.5, spec §5.11.7). `p` > `c` > `g`, 따로 `z`.
void main() {
  late ConflictBed bed;

  Future<void> start({bool withG = true}) async {
    bed = await ConflictBed.start(kind: 'text');
    for (final (id, parent) in [
      ('p', null),
      ('c', 'p'),
      if (withG) ('g', 'c'),
      ('z', null),
    ]) {
      bed.h.remote.addTask({
        ...serverTask(id: id, changedAt: ConflictBed.at, title: id),
        'parent_id': parent,
      });
    }
    await bed.h.engine.pull();
    await bed.h.engine.idle();
  }

  tearDown(() => bed.dispose());

  bool trashed(String id) =>
      bed.h.remote.serverTaskById(id)!['deleted_at'] != null;
  String title(String id) => '${bed.h.remote.serverTaskById(id)!['title']}';
  List<String?> noticed() => [
    for (final n in bed.notices)
      if (n.kind == SyncNoticeKind.changedElsewhere) n.rowId,
  ];

  void offline() =>
      bed.h.remote.trashErrors.add(const RemoteException.network());

  Future<void> online() async {
    bed.h.remote.trashErrors.clear();
    await bed.online();
    await bed.online();
  }

  /// `c` 의 삭제를 보내지 못한 사이 다른 기기가 `c` 밑에 `g` 를 만들고, 그것을 [second] 가 지운다.
  Future<void> deleteParentThenNewChild(SyncEngine Function() second) async {
    await start(withG: false);
    offline();
    await bed.h.engine.confirmDelete((await bed.h.engine.planDelete(['c']))!);
    await bed.h.engine.idle();
    bed.h.remote.addTask({
      ...serverTask(id: 'g', changedAt: ConflictBed.at, title: 'g'),
      'parent_id': 'c',
    });
    offline();
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    offline();
    final engine = second();
    await engine.confirmDelete((await engine.planDelete(['g']))!);
    await engine.idle();
  }

  test('§8.3 뒤 항목이 가린 하위를 남이 고쳤으면 부모의 삭제를 빼고 알린다', () async {
    await deleteParentThenNewChild(() => bed.h.engine);
    bed.other('tasks', 'g', {'title': '남g'});
    await online();
    expect(trashed('g'), isFalse);
    expect(title('g'), '남g');
    expect(trashed('c'), isFalse);
    expect(noticed(), containsAll(['c', 'g']));
    expect((await bed.h.localTask('g'))!['deleted_at'], isNull);
  });

  test('§8.3 남이 고치지 않았으면 하위 → 부모 순서의 삭제는 그대로 간다', () async {
    await deleteParentThenNewChild(() => bed.h.engine);
    await online();
    expect(trashed('c'), isTrue);
    expect(trashed('g'), isTrue);
    expect(noticed(), isEmpty);
    expect(await bed.h.store.queueEntries(), isEmpty);
  });

  test('§8.3 다른 탭(같은 저장소)이 넣은 뒤 항목의 하위도 서버에서 확인한다', () async {
    SyncHarness? other;
    await deleteParentThenNewChild(() {
      other = SyncHarness.create(
        store: bed.h.store,
        remote: bed.h.remote,
        clock: bed.h.clock,
      );
      return other!.engine;
    });
    bed.other('tasks', 'g', {'title': '남g'});
    await online();
    expect(trashed('g'), isFalse);
    expect(trashed('c'), isFalse);
    other!.engine.dispose();
  });

  test('§8.3 다시 켠 뒤에 보내도 대기열의 뒤 항목에 든 하위를 서버에서 확인한다', () async {
    await deleteParentThenNewChild(() => bed.h.engine);
    bed.other('tasks', 'g', {'title': '남g'});
    bed.restart();
    await online();
    expect(trashed('g'), isFalse);
    expect(trashed('c'), isFalse);
  });

  for (final both in [true, false]) {
    test(
      '§5.11.7 A13·A14 화면의 연달은 삭제와 끊김: 남이 고친 손자는 부모의 삭제에 쓸려 가지 않는다 (${both ? '둘' : '하나'} 먼저)',
      () async {
        await start();
        final actions = TaskActions(
          engine: bed.h.engine,
          store: bed.h.store,
          clock: bed.h.clock,
          scheduler: bed.h.scheduler,
          track: (_) {},
        );
        addTearDown(actions.close);
        const ms = Duration(milliseconds: 1);
        if (both) {
          bed.other('tasks', 'z', {'title': '남z'});
        }
        bed.other('tasks', 'g', {'title': '남g'});
        var blockC = true;
        bed.h.remote.onTrash = () {
          if (blockC && bed.h.remote.callLog.last == 'trash:c') {
            offline();
          }
        };
        Future<void> later(int milliseconds) async {
          bed.h.scheduler.advance(ms * milliseconds);
          await pumpEventQueue(times: 60);
        }

        await actions.delete(both ? ['z', 'g'] : ['g']);
        bed.h.scheduler.advance(ms * 300);
        await actions.delete(['c']);
        bed.h.scheduler.advance(ms * 2500);
        await actions.delete(['p']);
        offline();
        await later(200);
        await later(300);
        for (var i = 0; i < 9; i++) {
          await later(250);
        }
        final sending = bed.h.engine.flush(force: true);
        for (var i = 0; i < 400; i++) {
          if ((await bed.h.store.queueEntries()).length == 1) {
            bed.h.remote.fetchRowErrors.addAll([
              for (var k = 0; k < 3; k++) const RemoteException.network(),
            ]);
            break;
          }
          await Future<void>.value();
        }
        await sending;
        await bed.h.engine.idle();
        await later(300);
        blockC = false;
        bed.h.remote.fetchRowErrors.clear();
        await online();
        expect(trashed('g'), isFalse, reason: '${bed.h.remote.callLog}');
        expect(title('g'), '남g');
        expect((await bed.h.localTask('g'))!['deleted_at'], isNull);
        expect(noticed(), isNotEmpty);
      },
    );
  }
}
