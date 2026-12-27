import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_services.dart';
import 'package:todo_app/app/home_shell.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/app/settings_route.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/app/unsaved_texts.dart';
import 'package:todo_app/core/rules/quick_add/draft.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/typed_journal.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/quick_add_steps.dart';
import '../../support/sync_harness.dart';

/// 로그아웃은 치던 글을 먼저 저장하고, 저장하지 못하면 알린 뒤 사용자가 정한다 (ITEM-116, spec §5.7, 사람 결정 2026-12-27).
/// 문구는 새로 정함. 웹·안드로이드 가운데 치던 글 기록이 없는 쪽(안드로이드)이 기본이다.
class GateStore extends DriftLocalStore {
  GateStore() : super(AppDatabase(NativeDatabase.memory()));

  /// 로그아웃한 뒤에도 로컬에 남은 것을 읽는다.
  @override
  Future<void> close() async {}

  /// 켜면 제목 쓰기가 실패한다.
  bool failTitle = false;

  /// 잡아 두면 다음 항목·할 일 쓰기가 이 때까지 기다린다.
  Completer<void>? gate;

  @override
  Future<void> putRow(String table, JsonRow row) async {
    await gate?.future;
    if (failTitle && table == 'tasks' && row['title'] == '새 제목') {
      throw StateError('저장 실패');
    }
    if (table == 'checklist_items' && row['title'] == '새 이름') {
      throw StateError('저장 실패');
    }
    return super.putRow(table, row);
  }
}

Finder get dialog => find.byType(AlertDialog);
Finder dialogText(String text) =>
    find.descendant(of: dialog, matching: find.textContaining(text));
Finder get confirmLogout => semantics('로그아웃하기');
Finder get cancelLogout => semantics('로그아웃 취소');

Future<void> pause(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester);
}

/// 로그아웃 뒤에도 읽을 수 있는 저장소로 연다. 기본 데이터는 [openDetailApp] 과 같다.
Future<(AppTestBed, GateStore)> open(
  WidgetTester tester, {
  Size size = const Size(500, 900),
  int freeItems = 19,
  void Function(AppTestBed bed)? seed,
}) async {
  final store = GateStore();
  final bed = await openChecklistApp(
    tester,
    size: size,
    freeItems: freeItems,
    seed: seed,
    store: store,
  );
  return (bed, store);
}

Future<void> openSettings(WidgetTester tester) async {
  if (semantics('설정').evaluate().isEmpty) {
    await tester.tap(semantics(str.a11yMenuOpen));
    await pause(tester);
  }
  await tester.tap(semantics('설정'));
  await pause(tester);
}

Future<void> tapLogout(WidgetTester tester) async {
  await tester.tap(semantics('로그아웃'));
  await pause(tester);
}

Future<List<Map<String, Object?>>> rows(
  WidgetTester tester,
  AppTestBed bed,
  String table,
) async => (await tester.runAsync(() => bed.harness.store.allRows(table)))!;

Future<Map<String, Object?>> draftsOf(
  WidgetTester tester,
  AppTestBed bed,
) async => (await tester.runAsync(() => bed.harness.store.drafts()))!;

void main() {
  Future<void> expectStays(WidgetTester tester, AppTestBed bed) async {
    expect(dialog, findsOneWidget);
    expect(bed.auth.signOutCalls, 0, reason: '묻는 동안은 로그아웃하지 않는다');
    await tester.tap(cancelLogout);
    await pause(tester);
    expect(dialog, findsNothing);
    expect(bed.auth.signOutCalls, 0);
    expect(semantics('로그아웃'), findsOneWidget, reason: '설정 화면에 남는다');
  }

  Future<void> expectConfirm(WidgetTester tester, AppTestBed bed) async {
    await tapLogout(tester);
    await tester.tap(confirmLogout);
    await pause(tester);
    expect(bed.auth.signOutCalls, 1);
    expect(semantics('이메일로 로그인'), findsOneWidget);
  }

  group('§5.7 빠른 추가에 치던 글', () {
    testWidgets('닫아 둔 글이 있으면 묻고, 취소하면 글이 그대로, 누르면 지우고 로그아웃', (tester) async {
      final (bed, _) = await open(tester);
      await openQuickAdd(tester);
      await quickAddText(tester, '장보기 더');
      await pause(tester);
      await closeQuickAddWithEsc(tester);
      await pause(tester);
      await openSettings(tester);
      await tapLogout(tester);

      expect(dialogText('저장하지 않은 글'), findsWidgets);
      expect(dialogText('빠른 추가'), findsOneWidget);
      await expectStays(tester, bed);
      expect((await draftsOf(tester, bed)).keys, contains('quick:general'));
      expect(await rows(tester, bed, 'tasks'), hasLength(3), reason: '만들지 않는다');

      await expectConfirm(tester, bed);
      expect(await draftsOf(tester, bed), isEmpty);
      await closeApp(tester, bed);
    });

    /// 창을 닫지 않고 그 위에 설정 화면을 연다 (날짜 창의 「설정 열기」와 같은 모양).
    Future<void> settingsOverWindow(WidgetTester tester) async {
      final context = tester.element(quickAddField);
      final home = tester.element(find.byType(HomeShell, skipOffstage: false));
      final session = ProviderScope.containerOf(
        home,
        listen: false,
      ).read(syncSessionProvider);
      unawaited(Navigator.of(context).push(settingsRoute(session)));
      await pause(tester);
    }

    testWidgets('창이 열려 있는 채: 칸의 글을 보고 묻는다', (tester) async {
      final (bed, _) = await open(tester);
      await openQuickAdd(tester);
      await quickAddText(tester, '장보기 더');
      await settingsOverWindow(tester);
      await tapLogout(tester);

      expect(dialogText('빠른 추가'), findsOneWidget);
      await expectStays(tester, bed);
      await closeApp(tester, bed);
    });

    testWidgets('보낸 글의 저장이 늦으면 기다렸다가 묻지 않는다', (tester) async {
      final (bed, store) = await open(tester);
      await openQuickAdd(tester);
      await quickAddText(tester, '장보기 더');
      await pause(tester);
      final gate = store.gate = Completer<void>();
      await sendQuickAdd(tester);
      await settingsOverWindow(tester);
      await tapLogout(tester);
      expect(bed.auth.signOutCalls, 0, reason: '저장이 끝나기를 기다린다');
      expect(dialog, findsNothing);

      gate.complete();
      store.gate = null;
      await pause(tester);
      await pause(tester);
      expect(dialog, findsNothing);
      expect(bed.auth.signOutCalls, 1);
      expect([
        for (final r in await rows(tester, bed, 'tasks')) r['title'],
      ], contains('장보기 더'));
      await closeApp(tester, bed);
    });

    testWidgets('치던 글이 없으면 묻지 않는다', (tester) async {
      final (bed, _) = await open(tester);
      await openQuickAdd(tester);
      await quickAddText(tester, '장보기 더');
      await quickAddText(tester, '');
      await pause(tester);
      await closeQuickAddWithEsc(tester);
      await pause(tester);
      await openSettings(tester);
      await tapLogout(tester);

      expect(dialog, findsNothing);
      expect(bed.auth.signOutCalls, 1);
      await closeApp(tester, bed);
    });
  });

  group('§5.3 「항목 추가」에 남은 글', () {
    testWidgets('한도라 더하지 못하면 묻고, 취소하면 다시 열 때 칸에 있다', (tester) async {
      final (bed, _) = await open(
        tester,
        freeItems: 2,
        seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['항목0', '항목1']),
      );
      await openRow(tester, '준비물');
      await pause(tester);
      await tester.enterText(
        find.descendant(
          of: semantics('항목 추가'),
          matching: find.byType(TextField),
        ),
        '계란',
      );
      await pause(tester);
      await pressEscape(tester);
      await pause(tester);
      await openSettings(tester);
      await tapLogout(tester);

      expect(dialogText('항목 추가'), findsOneWidget);
      await expectStays(tester, bed);
      expect((await draftsOf(tester, bed)).keys, contains('add:c1'));
      expect(await rows(tester, bed, 'checklist_items'), hasLength(2));
      await closeApp(tester, bed);
    });

    testWidgets('더할 수 있으면 로그아웃 전에 저장되고 묻지 않는다', (tester) async {
      final (bed, _) = await open(
        tester,
        size: const Size(1300, 900),
        seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['항목0']),
      );
      await openRow(tester, '준비물');
      await pause(tester);
      await tester.enterText(
        find.descendant(
          of: semantics('항목 추가'),
          matching: find.byType(TextField),
        ),
        '계란',
      );
      await pause(tester);
      await openSettings(tester);
      await tapLogout(tester);

      expect(dialog, findsNothing);
      expect(bed.auth.signOutCalls, 1);
      expect([
        for (final r in await rows(tester, bed, 'checklist_items')) r['title'],
      ], contains('계란'));
      await closeApp(tester, bed);
    });
  });

  group('§5.2 상세의 제목·항목 (폭 1200 이상: 옆 패널을 둔 채 설정)', () {
    testWidgets('끊긴 채 고친 제목은 저장되어 남고 묻지 않는다', (tester) async {
      final (bed, _) = await open(tester, size: const Size(1300, 900));
      final down = List.filled(100, const RemoteException.network());
      bed.harness.remote.updateErrors.addAll(down);
      await openRow(tester, '장보기');
      await tester.enterText(detailTitleField, '새 제목');
      await openSettings(tester);
      await tapLogout(tester);

      expect(dialog, findsNothing);
      expect(bed.auth.signOutCalls, 1);
      final task = (await rows(
        tester,
        bed,
        'tasks',
      )).firstWhere((r) => r['id'] == 't1');
      expect(task['title'], '새 제목');
      final queue = (await tester.runAsync(bed.harness.store.queueEntries))!;
      expect(queue, isNotEmpty, reason: '다음 로그인 때 보낸다');
      await closeApp(tester, bed);
    });

    testWidgets('제목 저장이 실패하면 묻고, 취소하면 칸의 글이 그대로, 저장이 되면 묻지 않는다', (
      tester,
    ) async {
      final (bed, store) = await open(tester, size: const Size(1300, 900));
      await openRow(tester, '장보기');
      store.failTitle = true;
      await tester.enterText(detailTitleField, '새 제목');
      await openSettings(tester);
      await tapLogout(tester);

      expect(dialogText('제목·본문'), findsOneWidget);
      await expectStays(tester, bed);
      await tester.tap(semantics(str.a11yBack));
      await pause(tester);
      expect(
        tester.widget<TextField>(detailTitleField).controller!.text,
        '새 제목',
      );

      store.failTitle = false;
      await openSettings(tester);
      await tapLogout(tester);
      expect(dialog, findsNothing);
      expect(bed.auth.signOutCalls, 1);
      expect(
        (await rows(
          tester,
          bed,
          'tasks',
        )).firstWhere((r) => r['id'] == 't1')['title'],
        '새 제목',
      );
      await closeApp(tester, bed);
    });

    testWidgets('항목 제목 저장이 실패하면 묻는다', (tester) async {
      final (bed, _) = await open(
        tester,
        size: const Size(1300, 900),
        seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['항목0']),
      );
      await openRow(tester, '준비물');
      await pause(tester);
      await tester.enterText(find.widgetWithText(TextField, '항목0'), '새 이름');
      await openSettings(tester);
      await tapLogout(tester);

      expect(dialogText('체크 항목'), findsOneWidget);
      await expectStays(tester, bed);
      await closeApp(tester, bed);
    });

    for (final web in [false, true]) {
      testWidgets('열어 둔 패널의 「항목 추가」가 한도면 묻는다 (${web ? '웹' : '안드로이드'})', (
        tester,
      ) async {
        final (bed, _) = await open(
          tester,
          size: const Size(1300, 900),
          freeItems: 1,
          seed: (bed) {
            if (web) {
              bed.openJournal = JournalDisk().open;
            }
            seedChecklistTask(bed, 'c1', '준비물', ['항목0']);
          },
        );
        await openRow(tester, '준비물');
        await pause(tester);
        await tester.enterText(
          find.descendant(
            of: semantics('항목 추가'),
            matching: find.byType(TextField),
          ),
          '계란',
        );
        await openSettings(tester);
        await tapLogout(tester);

        expect(dialogText('항목 추가'), findsOneWidget);
        await expectStays(tester, bed);
        await closeApp(tester, bed);
      });
    }

    testWidgets('태그 칸에 친 글이 있으면 묻는다', (tester) async {
      final (bed, _) = await open(tester, size: const Size(1300, 900));
      await openRow(tester, '장보기');
      await pause(tester);
      await tester.tap(semantics('태그 입력'));
      await pause(tester);
      await tester.enterText(
        find.descendant(
          of: semantics(str.a11yTagField),
          matching: find.byType(TextField),
        ),
        '급함',
      );
      await openSettings(tester);
      await tapLogout(tester);

      expect(dialogText('태그'), findsOneWidget);
      await expectStays(tester, bed);
      await closeApp(tester, bed);
    });
  });

  group('§5.7 저장하지 못하고 남는 곳을 세는 것', () {
    SyncSession session(SyncHarness h) => SyncSession(
      userId: 'user-a',
      store: h.store,
      engine: h.engine,
      clock: h.clock,
      scheduler: h.scheduler,
    );

    test('하위 할 일 창의 글과 저장하지 않고 닫힌 창의 글', () async {
      final h = SyncHarness.create();
      final s = session(h);
      expect(await s.saveTypedText(), isEmpty);
      s.quickAddDrafts.keep(QuickAddDraftKey.subtask, '하위 글');
      s.draft('tag-add').keep('새 태그');
      expect(await s.saveTypedText(), {TypedPlace.subtask, TypedPlace.window});
      await h.store.close();
    });

    test('읽어 오지 못한 채 로컬에 남은 지난 글', () async {
      final h = SyncHarness.create();
      final s = session(h);
      await h.store.applyDrafts(
        put: {
          'add:c1': {'text': '계란'},
          'quick:general': {'text': '장보기'},
        },
      );
      expect(await s.saveTypedText(), {TypedPlace.add, TypedPlace.quickAdd});
      expect(await h.store.drafts(), hasLength(2), reason: '지우지 않는다');
      await h.store.close();
    });

    testWidgets('저장이 끝나지 않으면 상한 뒤에 알린다', (tester) async {
      final h = SyncHarness.create();
      final s = session(h);
      s.addSaveHook(() => Completer<Set<TypedPlace>>().future);
      Set<TypedPlace>? left;
      unawaited(s.saveTypedText().then((v) => left = v));
      await tester.pump(const Duration(seconds: 4));
      expect(left, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(left, {TypedPlace.pending});
      await tester.runAsync(h.store.close);
    });
  });

  for (final web in [false, true]) {
    testWidgets('§5.2 닫자마자 로그아웃: 늦게 끝나는 저장을 기다린다 (${web ? '웹' : '안드로이드'})', (
      tester,
    ) async {
      final (bed, store) = await open(
        tester,
        seed: (bed) {
          if (web) {
            bed.openJournal = JournalDisk().open;
          }
        },
      );
      await openRow(tester, '장보기');
      await tester.enterText(detailTitleField, '새 제목');
      final gate = store.gate = Completer<void>();
      await pressEscape(tester);
      await openSettings(tester);
      await tapLogout(tester);
      expect(bed.auth.signOutCalls, 0, reason: '저장이 끝나기를 기다린다');
      expect(dialog, findsNothing);

      gate.complete();
      store.gate = null;
      await pause(tester);
      await pause(tester);
      expect(bed.auth.signOutCalls, 1);
      expect(
        (await rows(
          tester,
          bed,
          'tasks',
        )).firstWhere((r) => r['id'] == 't1')['title'],
        '새 제목',
      );
      await closeApp(tester, bed);
    });
  }

  testWidgets('§5.2 웹: 다른 탭에 치던 글이 있으면 묻고, 취소하면 기록이 남는다', (tester) async {
    final disk = JournalDisk();
    final (bed, _) = await open(
      tester,
      size: const Size(1300, 900),
      seed: (b) => b.openJournal = disk.open,
    );
    final other = TypedJournal(
      storage: disk.open(),
      userId: 'user-a',
      enabled: () => true,
    );
    other.forTask('t2').type(titleSlot, '다른 탭의 제목', base: '책 반납');
    await openSettings(tester);
    await tapLogout(tester);

    expect(dialogText('다른 탭'), findsOneWidget);
    await expectStays(tester, bed);
    expect(disk.data.values.join(), contains('다른 탭의 제목'));
    await expectConfirm(tester, bed);
    expect(disk.data.values.join(), isNot(contains('다른 탭의 제목')));
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 웹: 이 탭에도 남은 글이 있어도 다른 탭의 글을 함께 알린다', (tester) async {
    final disk = JournalDisk();
    final (bed, _) = await open(tester, seed: (b) => b.openJournal = disk.open);
    TypedJournal(
      storage: disk.open(),
      userId: 'user-a',
      enabled: () => true,
    ).forTask('t2').type(titleSlot, '다른 탭의 제목', base: '책 반납');
    await openQuickAdd(tester);
    await quickAddText(tester, '장보기 더');
    await pause(tester);
    await closeQuickAddWithEsc(tester);
    await pause(tester);
    await openSettings(tester);
    await tapLogout(tester);

    expect(dialogText('빠른 추가'), findsOneWidget);
    expect(dialogText('다른 탭'), findsOneWidget);
    await expectStays(tester, bed);
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 웹: 닫은 상세의 제목 저장이 실패한 것은 다른 탭의 글로 부르지 않는다', (tester) async {
    final disk = JournalDisk();
    final (bed, store) = await open(
      tester,
      seed: (b) => b.openJournal = disk.open,
    );
    await openRow(tester, '장보기');
    store.failTitle = true;
    await tester.enterText(detailTitleField, '새 제목');
    await pressEscape(tester);
    await openSettings(tester);
    await tapLogout(tester);

    expect(dialogText('저장이 끝나지 않은 글'), findsOneWidget);
    expect(dialogText('다른 탭'), findsNothing);
    await expectStays(tester, bed);
    expect(disk.data.values.join(), contains('새 제목'));
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 웹: 당겨오기가 끝나지 않아도 친 글이 없으면 묻지 않는다', (tester) async {
    final disk = JournalDisk();
    final (bed, _) = await open(tester, seed: (b) => b.openJournal = disk.open);
    final gate = bed.harness.remote.fetchGate = Completer<void>();
    unawaited(bed.harness.engine.pull());
    await openSettings(tester);
    await tapLogout(tester);

    expect(dialog, findsNothing);
    expect(bed.auth.signOutCalls, 1);
    gate.complete();
    bed.harness.remote.fetchGate = null;
    await pause(tester);
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 웹: 이 탭에서 저장까지 끝난 글은 묻지 않는다', (tester) async {
    final disk = JournalDisk();
    final (bed, _) = await open(
      tester,
      size: const Size(1300, 900),
      seed: (b) => b.openJournal = disk.open,
    );
    await openRow(tester, '장보기');
    await tester.enterText(detailTitleField, '새 제목');
    await advanceApp(tester, bed, const Duration(seconds: 3));
    await tester.enterText(detailBodyField, '우유와 빵');
    await openSettings(tester);
    await tapLogout(tester);

    expect(dialog, findsNothing);
    expect(bed.auth.signOutCalls, 1);
    await closeApp(tester, bed);
  });
}
