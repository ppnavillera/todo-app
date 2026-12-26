import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/typed_journal.dart';
import 'package:todo_app/features/task_detail/checklist_section.dart';

import '../../support/app_harness.dart';
import '../../support/detail_engine.dart';
import '../../support/detail_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 상세의 글 칸이 치는 대로 기록되고, 저장되면 지워지는가 (spec §5.2·§5.5, Q176, 사람 결정 2026-12-25).
void main() {
  late JournalDisk disk;

  Future<void> pause(WidgetTester tester) async {
    await settle(tester, rounds: 10);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 10);
  }

  /// `c1` 「준비물」(본문 빔, 항목 우유·빵)의 상세를 넓은 화면에서 연다.
  Future<AppTestBed> open(WidgetTester tester, {int freeItems = 19}) async {
    disk = JournalDisk();
    final bed = await openChecklistApp(
      tester,
      size: const Size(1400, 900),
      freeItems: freeItems,
      seed: (bed) {
        bed.journalStorage = disk.open();
        seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']);
      },
    );
    await openRow(tester, '준비물');
    return bed;
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
    await settle(tester);
  }

  /// 칸 → 기록한 글.
  Map<String, String> noted() => {
    for (final MapEntry(:key, :value) in disk.data.entries)
      key.split('|').last.startsWith('add:') ? 'add' : key.split('|').last:
          (jsonDecode(value) as Map)['text'] as String,
  };

  List<String> serverItems(AppTestBed bed) => [
    for (final r in bed.harness.remote.tables['checklist_items']!)
      if (r['task_id'] == 'c1' && r['deleted_at'] == null) '${r['title']}',
  ];

  List<String> ids(AppTestBed bed) => [
    for (final r in bed.harness.remote.tables['checklist_items']!)
      r['id']! as String,
  ];

  testWidgets('§5.5 Q176 치던 항목 제목·「항목 추가」는 기록되고, 저장되면 지워진다', (tester) async {
    final bed = await open(tester);
    await type(tester, itemFields.first, '두유');
    expect(noted().values, ['두유']);
    await type(tester, itemFields.last, '잼');
    expect(noted().keys, ['add'], reason: '항목 칸은 벗어나며 저장됐다');
    final addKey = disk.data.keys.single;
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pause(tester);
    expect(disk.data, isEmpty);
    expect(serverItems(bed), ['두유', '빵', '잼']);
    expect(ids(bed).last, addKey.split('add:').last, reason: '기록한 ID 로 더한다');
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 Q176 제목·본문은 저장 전까지만 기록이 남는다', (tester) async {
    final bed = await open(tester);
    await type(tester, detailTitleField, '준비물 둘');
    await type(tester, detailBodyField, '메모');
    await advanceApp(tester, bed, const Duration(seconds: 5));
    await pause(tester);
    expect(bed.harness.remote.serverTaskById('c1')!['title'], '준비물 둘');
    expect(bed.harness.remote.serverTaskById('c1')!['content'], '메모');
    expect(disk.data, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 Q176 치던 채 닫으면 한 번 저장하고 기록을 지운다', (tester) async {
    final bed = await open(tester);
    await type(tester, itemFields.last, '잼');
    await pressEscape(tester);
    await pause(tester);
    expect(serverItems(bed), ['우유', '빵', '잼']);
    expect(disk.data, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 Q176 가려진 뒤 닫아도 두 번 더하지 않는다', (tester) async {
    final bed = await open(tester);
    await type(tester, itemFields.last, '잼');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await pressEscape(tester);
    await pause(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pause(tester);
    expect(serverItems(bed), ['우유', '빵', '잼']);
    expect(disk.data, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§4.1 Q176 한도에 걸려 남은 글은 기록도 남고, 지우면 사라진다', (tester) async {
    final bed = await open(tester, freeItems: 2);
    await type(tester, itemFields.last, '잼');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pause(tester);
    expect(noted(), {'add': '잼'});
    await type(tester, itemFields.last, '');
    expect(disk.data, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§1 Q176 세션이 끊길 때 열린 상세의 글은 로컬에 저장하고 그 기록을 지운다', (tester) async {
    final bed = await open(tester);
    await type(tester, itemFields.first, '두유');
    expect(disk.data, isNotEmpty);
    bed.auth.signOutRemotely();
    await pause(tester);
    expect(find.byType(ChecklistSection), findsNothing);
    expect(disk.data, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 Q176 기록 저장소가 없으면(안드로이드) 지금과 같다', (tester) async {
    final bed = await openChecklistApp(
      tester,
      size: const Size(1400, 900),
      seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['우유']),
    );
    await openRow(tester, '준비물');
    await type(tester, itemFields.last, '잼');
    await pressEscape(tester);
    await pause(tester);
    expect(serverItems(bed), ['우유', '잼']);
    await closeApp(tester, bed);
  });

  testWidgets('§4.3 Q176 메모리 DB 모드는 치던 글을 저장소에 적지 않는다', (tester) async {
    disk = JournalDisk();
    final bed = await openChecklistApp(
      tester,
      size: const Size(1400, 900),
      store: _VolatileStore(),
      seed: (bed) {
        bed.journalStorage = disk.open();
        seedChecklistTask(bed, 'c1', '준비물', ['우유']);
      },
    );
    await openRow(tester, '준비물');
    await type(tester, detailTitleField, '준비물 둘');
    await type(tester, itemFields.last, '잼');
    expect(disk.data, isEmpty);
    await pressEscape(tester);
    await pause(tester);
    expect(serverItems(bed), ['우유', '잼']);
    await closeApp(tester, bed);
  });

  test('§8.2 Q176 당겨오기에 성공하기 전에는 저장하지 않고, 성공하면 저장한다', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final h = await detailEngineHarness(seedInbox: false);
    h.remote.addList(
      serverList(
        id: SyncHarness.inboxId,
        changedAt: '2026-11-10T08:00:00.000000+00:00',
      ),
    );
    await h.store.putRow('tasks', {
      ...serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00'),
      'kind': 'checklist',
    });
    h.remote.addTask({
      ...serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00'),
      'kind': 'checklist',
    });
    final disk = JournalDisk();
    final dead = disk.open();
    TypedJournal(
      storage: dead,
      userId: 'user-a',
      enabled: () => true,
    ).forTask('x').typeAdd('빵');
    disk.kill(dead);
    h.remote.fetchErrors.add(const RemoteException(message: 'offline'));
    final session = SyncSession(
      userId: 'user-a',
      store: h.store,
      engine: h.engine,
      journalStorage: disk.open(),
      clock: h.clock,
      scheduler: h.scheduler,
    )..start();
    await pumpEventQueue(times: 200);
    await h.engine.idle();
    expect(await h.store.allRows('checklist_items'), isEmpty);
    expect(disk.data, hasLength(1));

    await h.engine.pull();
    await pumpEventQueue(times: 200);
    await h.engine.idle();
    expect([
      for (final r in await h.store.allRows('checklist_items')) r['title'],
    ], ['빵']);
    expect(disk.data, isEmpty);
    await session.dispose();
  });
}

/// 영속 저장이 막혀 메모리 DB 로 내려간 로컬 DB (B-flutter §4.3).
class _VolatileStore extends DriftLocalStore {
  _VolatileStore() : super(AppDatabase(NativeDatabase.memory()));

  @override
  bool get isPersistent => false;
}
