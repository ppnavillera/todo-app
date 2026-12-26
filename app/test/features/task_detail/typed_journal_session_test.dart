import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/run_presence.dart';
import 'package:todo_app/data/sync/sync_notice.dart';
import 'package:todo_app/data/sync/typed_journal.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 세션이 끊길 때의 치던 글 기록 (Q176, 사람 결정 2026-12-26): 스스로 로그아웃하거나 다른 계정으로 들어올 때만 지운다.
/// 다른 계정에는 앞 사람의 글이 보이지 않는다.
void main() {
  late JournalDisk disk;
  late File file;

  setUp(() {
    disk = JournalDisk();
    final dir = Directory.systemTemp.createTempSync('typed-session');
    addTearDown(() => dir.deleteSync(recursive: true));
    file = File('${dir.path}/db.sqlite');
  });

  DriftLocalStore openStore() =>
      DriftLocalStore(AppDatabase(NativeDatabase(file)));

  List<String> records() => [
    for (final MapEntry(:key, :value) in disk.data.entries)
      if (key.startsWith('todo.typed.v1|')) value,
  ];

  /// 닫힌 탭이 남긴 「항목 추가」 글.
  void deadRecord(String text, {String user = 'user-a'}) {
    final dead = disk.open();
    TypedJournal(
      storage: dead,
      userId: user,
      enabled: () => true,
    ).forTask('c1').typeAdd(text);
    disk.kill(dead);
  }

  Future<AppTestBed> open(
    WidgetTester tester, {
    void Function(AppTestBed bed)? before,
    Size size = const Size(1400, 900),
  }) => openChecklistApp(
    tester,
    size: size,
    store: openStore(),
    seed: (bed) {
      bed.openJournal = disk.open;
      seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']);
      before?.call(bed);
    },
  );

  List<String> serverItems(AppTestBed bed) => [
    for (final r in bed.harness.remote.tables['checklist_items']!)
      if (r['task_id'] == 'c1' && r['deleted_at'] == null) '${r['title']}',
  ];

  /// 당겨오기가 401 이고 갱신도 거절된다.
  void expire(AppTestBed bed) {
    bed.harness.refresher.result = false;
    bed.harness.remote.fetchErrors.addAll(
      List.filled(40, const RemoteException(status: 401, message: 'expired')),
    );
  }

  /// 같은 계정으로 다시 로그인한다. 앞 묶음이 닫은 엔진·DB 대신 같은 DB 파일로 새 것을 연다.
  Future<List<SyncNoticeKind>> signInAgain(
    WidgetTester tester,
    AppTestBed bed, {
    RunPresence? runs,
  }) async {
    final old = bed.harness;
    old.remote.fetchErrors.clear();
    var made = 0;
    bed.harness = SyncHarness.create(
      store: openStore(),
      remote: old.remote,
      clock: old.clock,
      scheduler: old.scheduler,
      newId: () => 'again-${++made}',
      runs: runs,
    );
    final notices = <SyncNoticeKind>[];
    bed.harness.engine.notices.listen((n) => notices.add(n.kind));
    await tester.runAsync(
      () => bed.auth.signIn(email: 'a@example.com', password: 'x'),
    );
    await settle(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester, rounds: 12);
    return notices;
  }

  testWidgets('§5.2 Q176 갱신이 거절돼 세션이 끊겨도 닫힌 탭의 기록은 남고, 다시 로그인하면 한 번 더한다', (
    tester,
  ) async {
    deadRecord('달걀 한 판');
    final bed = await open(tester, before: expire);
    expect(records(), hasLength(1), reason: '당겨오기 전에는 저장하지 않는다');
    bed.auth.signOutRemotely();
    await settle(tester, rounds: 12);
    expect(records(), hasLength(1), reason: '세션이 끊긴 것은 로그아웃이 아니다');

    final notices = await signInAgain(tester, bed);
    expect(serverItems(bed), ['우유', '빵', '달걀 한 판']);
    expect(records(), isEmpty);
    expect(notices, isEmpty);
    await closeApp(tester, bed);
  });

  // 좁은 화면의 상세 시트는 세션이 끊겨도 로그인 화면 위에 남는다(이번에 고친 것이 아니다). 닫고 다시 로그인한다.
  for (final (name, size) in const [
    ('넓은 화면', Size(1400, 900)),
    ('좁은 화면', Size(500, 900)),
  ]) {
    testWidgets('§5.2 Q176 $name: 열린 상세에서 치던 글은 세션이 끊겨 다시 로그인해도 한 번만 들어간다', (
      tester,
    ) async {
      final bed = await open(tester, size: size);
      await openRow(tester, '준비물');
      await tester.tap(itemFields.last);
      await tester.pump();
      await tester.enterText(itemFields.last, '달걀 한 판');
      await tester.pump();
      await tester.tap(detailBodyField);
      await tester.pump();
      await tester.enterText(detailBodyField, '저장 전 본문');
      await tester.pump();
      await settle(tester);
      bed.auth.signOutRemotely();
      await settle(tester, rounds: 12);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator.popUntil((route) => route.isFirst);
      await settle(tester, rounds: 12);
      await tester.pump(const Duration(seconds: 1));
      if (size.width >= 1200) {
        expect(records(), isEmpty, reason: '로컬에 저장된 글의 기록은 지운다');
      }

      final notices = await signInAgain(tester, bed);
      expect(serverItems(bed), ['우유', '빵', '달걀 한 판']);
      expect(bed.harness.remote.serverTaskById('c1')!['content'], '저장 전 본문');
      expect(records(), isEmpty);
      expect(notices, isEmpty);
      await closeApp(tester, bed);
    });
  }

  /// 다른 기기가 본문을 고친다.
  void otherWritesBody(AppTestBed bed, String text) {
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = bed.harness.remote.serverTaskById('c1')!;
    row
      ..['content'] = text
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
  }

  Future<List<Object?>> heldBodies(WidgetTester tester, AppTestBed bed) async =>
      (await tester.runAsync(
        () async => [
          for (final e in await bed.harness.store.queueEntries())
            if (e.status == queueHeld &&
                (e.payload['held']! as Map).containsKey('content'))
              (e.payload['held']! as Map)['content'],
        ],
      ))!;

  // 세션이 끊긴 사이 다른 기기가 같은 칸을 고쳤다. 새 실행이면 서버 값(00 §8.3 「다시 연 뒤」), 같은 탭(실행이 그대로)이면
  // 내 글이 이긴다. 어느 쪽이든 진 글은 한 번 보관하고 한 번 알린다.
  for (final samePage in [false, true]) {
    testWidgets(
      '§8.3 Q176 열린 상세에서 치던 글 · 끊긴 사이 남이 본문을 고침 · ${samePage ? '같은 탭' : '새 실행'}으로 로그인',
      (tester) async {
        final bed = await open(tester);
        await openRow(tester, '준비물');
        // 서버에 닿지 않는다: 닫으며 저장한 것은 대기열에 남는다.
        bed.harness.remote.updateErrors.addAll(
          List.filled(20, const RemoteException.network()),
        );
        bed.harness.remote.insertRowErrors.addAll(
          List.filled(20, const RemoteException.network()),
        );
        await tester.tap(itemFields.last);
        await tester.pump();
        await tester.enterText(itemFields.last, '달걀 한 판');
        await tester.pump();
        await tester.tap(detailBodyField);
        await tester.pump();
        await tester.enterText(detailBodyField, '내 본문');
        await tester.pump();
        await settle(tester);
        bed.auth.signOutRemotely();
        await settle(tester, rounds: 12);
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        expect(records(), isEmpty, reason: '로컬에 저장된 글의 기록은 지운다');

        otherWritesBody(bed, '남의 본문');
        bed.harness.remote.updateErrors.clear();
        bed.harness.remote.insertRowErrors.clear();
        final notices = await signInAgain(
          tester,
          bed,
          runs: samePage ? const _SamePage() : null,
        );

        expect(
          bed.harness.remote.serverTaskById('c1')!['content'],
          samePage ? '내 본문' : '남의 본문',
        );
        expect(await heldBodies(tester, bed), [samePage ? '남의 본문' : '내 본문']);
        expect(notices, [SyncNoticeKind.changedElsewhere]);
        expect(serverItems(bed), ['우유', '빵', '달걀 한 판']);
        expect(records(), isEmpty);
        await closeApp(tester, bed);
      },
    );
  }

  testWidgets('§8.3 Q176 탭을 닫았다 다시 열어 로그인: 그사이 남이 고친 본문은 두고 내 글은 보관·안내 1번', (
    tester,
  ) async {
    final dead = disk.open();
    TypedJournal(
      storage: dead,
      userId: 'user-a',
      enabled: () => true,
    ).forTask('c1').type(contentSlot, '내 본문', base: '');
    disk.kill(dead);
    final bed = AppTestBed(harness: SyncHarness.create(store: openStore()));
    bed.openJournal = disk.open;
    bed.harness.remote.addList(
      serverList(
        id: SyncHarness.inboxId,
        changedAt: '2026-11-10T08:00:00.000000+00:00',
      ),
    );
    seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']);
    otherWritesBody(bed, '남의 본문');
    final notices = <SyncNoticeKind>[];
    bed.harness.engine.notices.listen((n) => notices.add(n.kind));
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);
    expect(records(), hasLength(1), reason: '세션 없이 시작만 해서는 그대로다');

    await tester.runAsync(
      () => bed.auth.signIn(email: 'a@example.com', password: 'x'),
    );
    await settle(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester, rounds: 12);

    expect(bed.harness.remote.serverTaskById('c1')!['content'], '남의 본문');
    expect(await heldBodies(tester, bed), ['내 본문']);
    expect(notices, [SyncNoticeKind.changedElsewhere]);
    expect(records(), isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 Q176 탭을 닫았다 다시 열어 세션이 없으면 기록을 지우지 않는다', (tester) async {
    deadRecord('달걀 한 판');
    final bed = AppTestBed(harness: SyncHarness.create(store: openStore()));
    bed.openJournal = disk.open;
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);
    expect(records(), hasLength(1));
    await closeApp(tester, bed);
  });

  testWidgets('§1 Q176 스스로 로그아웃하면 지운다 (닫힌 탭의 것과 열린 상세의 것)', (tester) async {
    deadRecord('달걀 한 판');
    final bed = await open(
      tester,
      before: (bed) => bed.harness.remote.fetchErrors.add(
        const RemoteException(message: 'offline'),
      ),
    );
    // 첫 당겨오기가 실패해 아직 저장하지 못했다. 당겨와 화면을 채운 뒤 상세에서 더 친다.
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester);
    await openRow(tester, '준비물');
    await tester.tap(itemFields.last);
    await tester.pump();
    await tester.enterText(itemFields.last, '잼');
    await tester.pump();
    await settle(tester);
    expect(records(), isNotEmpty);
    await tester.tap(semantics('설정'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(semantics('로그아웃'));
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(records(), isEmpty);
    await closeApp(tester, bed);
  });

  /// 화면 없이 묶음만: 세션이 끝나고 새 묶음이 열린다.
  SyncSession session(SyncHarness h, String user) => SyncSession(
    userId: user,
    store: h.store,
    engine: h.engine,
    clock: h.clock,
    scheduler: h.scheduler,
    journalStorage: disk.open(),
  );

  Future<SyncHarness> checklistHarness() async {
    final h = SyncHarness.create(store: openStore());
    await h.seedInbox();
    h.remote.addTask({
      ...taskIn('c1', SyncHarness.inboxId, title: '준비물', kind: 'checklist'),
    });
    return h;
  }

  Future<void> drain(SyncHarness h) async {
    for (var i = 0; i < 3; i++) {
      await pumpEventQueue(times: 100);
      await h.engine.idle();
    }
  }

  test('§5.2 Q176 같은 탭에서 다시 로그인하면 앞 묶음이 저장하지 못한 기록을 저장한다', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final h = await checklistHarness();
    final first = session(h, 'user-a');
    first.journal!.forTask('c1').typeAdd('달걀 한 판');
    await first.dispose();
    expect(records(), hasLength(1));

    final next = SyncHarness.create(
      store: openStore(),
      remote: h.remote,
      clock: h.clock,
      scheduler: h.scheduler,
    );
    final second = session(next, 'user-a')..start();
    await drain(next);
    expect(
      [for (final r in h.remote.tables['checklist_items']!) r['title']],
      ['달걀 한 판'],
    );
    expect(records(), isEmpty);
    await second.dispose();
  });

  test(
    '§1 Q176 A 의 세션이 끊긴 뒤 B 가 로그인하면 A 의 기록은 보내기 전에 지워지고 B 에게 보이지 않는다',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final a = await checklistHarness();
      deadRecord('A 의 닫힌 탭 글');
      final first = session(a, 'user-a');
      first.journal!.forTask('c1').typeAdd('A 의 치던 글');
      await first.dispose();
      expect(records(), hasLength(2));

      final b = SyncHarness.create(userId: 'user-b');
      await b.seedInbox();
      final second = session(b, 'user-b')..start();
      await drain(b);
      expect(records(), isEmpty);
      expect(await b.store.queueEntries(), isEmpty);
      expect(await b.store.allRows('checklist_items'), isEmpty);
      expect(second.checklistAddDrafts, isEmpty);
      expect(b.remote.tables['checklist_items'], isEmpty);
      await second.dispose();
      await a.store.close();
    },
  );
}

/// 같은 탭: 실행 잠금은 페이지가 살아 있는 동안 그대로라, 앞 묶음이 친 글도 켜져 있는 실행의 것이다.
class _SamePage implements RunPresence {
  const _SamePage();

  @override
  String get runId => 'same-page';

  @override
  Future<bool> isAlive(String runId) async => true;
}
