import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 치는 중에 다른 기기가 지우거나 바꿔 그 칸을 저장할 수 없게 된 경우: 친 글은 버리지 않고 보관·안내한다
/// (00 §8.3, S18·P3, 사전 검토 A3·A4).
void main() {
  const changed = SyncNoticeKind.changedElsewhere;
  Duration d(int ms) => Duration(milliseconds: ms);
  late JournalDisk disk;
  late List<SyncNotice> notices;

  Future<AppTestBed> open(WidgetTester tester, {bool web = false}) async {
    disk = JournalDisk();
    final bed = await openChecklistApp(
      tester,
      size: const Size(1400, 900),
      seed: (bed) {
        if (web) {
          bed.journalStorage = disk.open();
        }
        seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']);
      },
    );
    await openRow(tester, '준비물');
    notices = [];
    bed.harness.engine.notices.listen(notices.add);
    return bed;
  }

  List<SyncNoticeKind> kinds() => [for (final n in notices) n.kind];

  void other(
    AppTestBed bed,
    String table,
    String id,
    Map<String, Object?> fields,
  ) {
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = bed.harness.remote.serverRow(table, id)!;
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
  }

  void otherDeletesItem(AppTestBed bed, String id) => other(
    bed,
    'checklist_items',
    id,
    {'deleted_at': bed.harness.remote.nowText},
  );

  void otherSwitchesToText(AppTestBed bed) {
    other(bed, 'tasks', 'c1', {'kind': 'text', 'content': '우유\n빵'});
    otherDeletesItem(bed, 'c1-i0');
    otherDeletesItem(bed, 'c1-i1');
  }

  void otherTrashes(AppTestBed bed) =>
      other(bed, 'tasks', 'c1', {'deleted_at': bed.harness.remote.nowText});

  Future<void> pull(WidgetTester tester, AppTestBed bed) async {
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester);
    await tester.pump(d(500));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester, AppTestBed bed) async {
    await pressEscape(tester);
    await advanceApp(tester, bed, d(5000));
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
    await settle(tester);
  }

  Future<List<Object?>> held(WidgetTester tester, AppTestBed bed) async =>
      (await tester.runAsync(
        () async => [
          for (final e in await bed.harness.store.queueEntries())
            if (e.status == queueHeld)
              for (final MapEntry(:key, :value)
                  in (e.payload['held']! as Map).entries)
                if (key != 'table' && key != 'id') value,
        ],
      ))!;

  Future<void> expectKept(
    WidgetTester tester,
    AppTestBed bed,
    String text,
  ) async {
    expect(await held(tester, bed), [text]);
    expect(kinds(), [changed]);
    expect(disk.data, isEmpty, reason: '보관한 뒤에는 웹 기록을 지운다');
  }

  for (final web in [false, true]) {
    final p = web ? '웹' : '안드로이드';

    testWidgets('§8.3 S18 치던 항목을 다른 기기가 지움 · $p: 바로 보관·안내', (tester) async {
      final bed = await open(tester, web: web);
      await type(tester, itemFields.first, '두유 세 팩');
      otherDeletesItem(bed, 'c1-i0');
      await pull(tester, bed);
      await expectKept(tester, bed, '두유 세 팩');
      await close(tester, bed);
      await expectKept(tester, bed, '두유 세 팩'); // 닫아도 한 번
      await closeApp(tester, bed);
    });

    testWidgets('§5.4 §8.3 치던 항목의 할 일을 다른 기기가 글 모드로 바꿈 · $p', (tester) async {
      final bed = await open(tester, web: web);
      await type(tester, itemFields.first, '두유 세 팩');
      otherSwitchesToText(bed);
      await pull(tester, bed);
      await close(tester, bed);
      await expectKept(tester, bed, '두유 세 팩');
      await closeApp(tester, bed);
    });

    testWidgets('§8.3 치던 항목의 할 일을 다른 기기가 휴지통으로 보냄 · $p', (tester) async {
      final bed = await open(tester, web: web);
      await type(tester, itemFields.first, '두유 세 팩');
      otherTrashes(bed);
      await pull(tester, bed);
      await close(tester, bed);
      await expectKept(tester, bed, '두유 세 팩');
      await closeApp(tester, bed);
    });

    testWidgets('§8.3 본문을 치는 중에 다른 기기가 영구 삭제 · $p', (tester) async {
      final bed = await open(tester, web: web);
      await type(tester, detailBodyField, '저장 전 본문');
      bed.harness.clock.advance(const Duration(seconds: 1));
      bed.harness.remote.tables['checklist_items']!.removeWhere(
        (r) => r['task_id'] == 'c1',
      );
      bed.harness.remote.tables['tasks']!.removeWhere((r) => r['id'] == 'c1');
      bed.harness.remote.addDeletion(
        serverDeletion(
          id: 'd1',
          changedAt: bed.harness.remote.nowText,
          tableName: 'tasks',
          rowId: 'c1',
        ),
      );
      await pull(tester, bed);
      await advanceApp(tester, bed, d(5000));
      await expectKept(tester, bed, '저장 전 본문');
      await closeApp(tester, bed);
    });

    testWidgets('§8.3 「항목 추가」를 치는 중에 다른 기기가 글 모드로 바꿈 · $p', (tester) async {
      final bed = await open(tester, web: web);
      await type(tester, itemFields.last, '달걀 한 판');
      otherSwitchesToText(bed);
      await pull(tester, bed);
      await close(tester, bed);
      await expectKept(tester, bed, '달걀 한 판');
      expect(bed.harness.remote.tables['checklist_items'], hasLength(2));
      await closeApp(tester, bed);
    });

    testWidgets('§8.3 「항목 추가」를 치는 중에 다른 기기가 휴지통으로 보냄 · $p', (tester) async {
      final bed = await open(tester, web: web);
      await type(tester, itemFields.last, '달걀 한 판');
      otherTrashes(bed);
      await pull(tester, bed);
      await close(tester, bed);
      await expectKept(tester, bed, '달걀 한 판');
      await closeApp(tester, bed);
    });
  }

  for (final web in [false, true]) {
    for (final enter in [true, false]) {
      final p = web ? '웹' : '안드로이드';
      final how = enter ? 'Enter' : '본문 칸 누르기';
      testWidgets('§5.1 §8.3 휴지통이 된 뒤 치던 항목에서 $how · $p: 보관·안내', (
        tester,
      ) async {
        final bed = await open(tester, web: web);
        await type(tester, itemFields.first, '두유 세 팩');
        otherTrashes(bed);
        await pull(tester, bed);
        if (enter) {
          await tester.testTextInput.receiveAction(TextInputAction.done);
        } else {
          await tester.tap(detailBodyField);
        }
        await settle(tester);
        await expectKept(tester, bed, '두유 세 팩');
        await close(tester, bed);
        await expectKept(tester, bed, '두유 세 팩');
        await closeApp(tester, bed);
      });
    }
  }

  testWidgets('§8.3 S18 글 모드가 된 뒤 앱이 가려지면 「항목 추가」 글을 바로 보관한다', (tester) async {
    final bed = await open(tester);
    await type(tester, itemFields.last, '달걀 한 판');
    otherSwitchesToText(bed);
    await pull(tester, bed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await settle(tester);
    expect(await held(tester, bed), ['달걀 한 판']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await close(tester, bed);
    expect(await held(tester, bed), ['달걀 한 판']);
    expect(kinds(), [changed]);
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 「항목 추가」 글은 앱을 다시 켠 뒤에도 남는다 · 안드로이드', (tester) async {
    final bed = await open(tester);
    await type(tester, itemFields.last, '달걀 한 판');
    other(bed, 'tasks', 'c1', {'kind': 'text', 'content': '우유'});
    await pull(tester, bed);
    await close(tester, bed);
    // 같은 DB 로 새로 켠 묶음: 메모리의 초안은 없고 보관한 글만 남는다.
    final h = SyncHarness.create(
      store: bed.harness.store,
      remote: bed.harness.remote,
      clock: bed.harness.clock,
    );
    final next = SyncSession(
      userId: 'user-a',
      store: h.store,
      engine: h.engine,
      clock: h.clock,
      scheduler: h.scheduler,
    );
    expect(next.checklistAddDrafts, isEmpty);
    expect(await held(tester, bed), ['달걀 한 판']);
    await closeApp(tester, bed);
  });

  for (final add in [false, true]) {
    final what = add ? '「항목 추가」 글' : '항목 이름';
    testWidgets('§8.3 내가 그 할 일을 지우면 치던 $what 은 안내 없이 보관한다', (tester) async {
      final bed = await open(tester);
      await type(tester, add ? itemFields.last : itemFields.first, '두유 세 팩');
      // 넓은 화면에서 목록 줄의 삭제 단추를 누른 것과 같다.
      await tester.runAsync(() => bed.harness.engine.deleteTask('c1'));
      await settle(tester);
      await close(tester, bed);
      expect(await held(tester, bed), ['두유 세 팩']);
      expect(notices, isEmpty);
      await closeApp(tester, bed);
    });
  }

  for (final web in [false, true]) {
    final p = web ? '웹' : '안드로이드';
    testWidgets('§8.3 끊긴 채 내가 지운 뒤 삭제가 취소돼도 「항목 추가」 글은 남는다 · $p', (
      tester,
    ) async {
      final bed = await open(tester, web: web);
      await type(tester, itemFields.last, '달걀 한 판');
      // 닫는 동안 예약 실행기가 다시 보내도 끊긴 채다.
      bed.harness.remote.trashErrors.addAll(
        List.filled(20, const RemoteException.network()),
      );
      await tester.runAsync(() => bed.harness.engine.deleteTask('c1'));
      await settle(tester);
      await close(tester, bed);
      expect(notices, isEmpty);
      // 그사이 남이 고쳐, 다시 연결되면 삭제가 취소된다.
      other(bed, 'tasks', 'c1', {'title': '남의 제목'});
      bed.harness.remote.trashErrors.clear();
      // 예약된 재시도가 다시 보낸다.
      await advanceApp(tester, bed, const Duration(minutes: 1));
      await settle(tester, rounds: 12);
      await pull(tester, bed);
      final task = await tester.runAsync(
        () => bed.harness.store.getRow('tasks', 'c1'),
      );
      expect(task!['deleted_at'], isNull);
      expect(await held(tester, bed), ['달걀 한 판']);
      expect(disk.data, isEmpty);
      await closeApp(tester, bed);
    });
  }

  testWidgets('§8.3 비운 항목을 남이 지우면 보관할 글이 없다', (tester) async {
    final bed = await open(tester);
    await type(tester, itemFields.first, '');
    otherDeletesItem(bed, 'c1-i0');
    await pull(tester, bed);
    await close(tester, bed);
    expect(await held(tester, bed), isEmpty);
    expect(notices, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 화면: 끊긴 채 항목을 체크하고 본문을 친 사이 남이 본문을 바꿈', (tester) async {
    final bed = await open(tester);
    for (var i = 0; i < 3; i++) {
      bed.harness.remote.rpcErrors.add(const RemoteException.network());
    }
    await tester.tap(semantics('우유 체크'));
    await settle(tester);
    await type(tester, detailBodyField, '내 메모');
    await advanceApp(tester, bed, d(1000));
    other(bed, 'tasks', 'c1', {'content': '남의 메모'});
    bed.harness.remote.rpcErrors.clear();
    await advanceApp(tester, bed, const Duration(minutes: 10));
    await tester.runAsync(() => bed.harness.engine.flush(force: true));
    await pull(tester, bed);
    expect(bed.harness.remote.serverTaskById('c1')!['content'], '내 메모');
    expect(await held(tester, bed), ['남의 메모']);
    expect(kinds(), [changed]);
    await closeApp(tester, bed);
  });
}
